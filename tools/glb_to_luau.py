#!/usr/bin/env python3
"""
Ubah model ikan .glb menjadi modul data Luau (ReplicatedStorage/FishMeshData/<Spesies>.luau).

Kenapa: mesh hasil impor GLB di FishAssets/*.model.json memakai "rbxtemp://", yang hanya hidup di editor dan
tidak bisa dimuat saat game berjalan. Data geometri asli GLB (posisi, normal, indeks segitiga, warna, bahan,
tekstur badan yang dibakar menjadi warna vertex) ditanam ke skrip supaya FishMeshBuilder bisa membuat ulang
MeshPart lewat EditableMesh tanpa upload aset ke Roblox.

Pemakaian (dari folder Map-Roblox-main, butuh numpy + Pillow):
    python3 tools/glb_to_luau.py                 # semua file di assets/FishGLB
    python3 tools/glb_to_luau.py assets/FishGLB/Fish_EmeraldBass.glb
"""
import base64
import io
import json
import math
import os
import struct
import sys

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GLB_DIR = os.path.join(ROOT, "assets", "FishGLB")
OUT_DIR = os.path.join(ROOT, "src", "ReplicatedStorage", "FishMeshData")

CT = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
NC = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}

SLICES = 14            # jumlah irisan elips untuk badan pada model cadangan (Part)
TEX_SAMPLE = 96        # tekstur badan diperkecil ke sekian piksel sebelum diambil warnanya
MAX_PART_TRIS = 9000   # batas segitiga per MeshPart (dipakai builder; ditulis ke data)


# ---------------------------------------------------------------- baca GLB
def load_glb(path):
    b = open(path, "rb").read()
    off, js, bn = 12, None, None
    while off < len(b):
        cl, ct = struct.unpack("<II", b[off:off + 8])
        data = b[off + 8:off + 8 + cl]
        off += 8 + cl
        if ct == 0x4E4F534A:
            js = json.loads(data)
        elif ct == 0x004E4942:
            bn = data
    return js, bn


def accessor(js, bn, i):
    a = js["accessors"][i]
    bv = js["bufferViews"][a["bufferView"]]
    n = NC[a["type"]]
    dt = np.dtype(CT[a["componentType"]])
    off = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
    stride = bv.get("byteStride", 0) or n * dt.itemsize
    if stride == n * dt.itemsize:
        arr = np.frombuffer(bn, dtype=dt, count=a["count"] * n, offset=off).reshape(a["count"], n)
    else:
        arr = np.zeros((a["count"], n), dt)
        for k in range(a["count"]):
            arr[k] = np.frombuffer(bn, dtype=dt, count=n, offset=off + k * stride)
    return arr.copy()


def quat_to_mat(q):
    x, y, z, w = q
    return np.array([
        [1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
        [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
        [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])


def node_matrix(n):
    if "matrix" in n:
        return np.array(n["matrix"], dtype=np.float64).reshape(4, 4).T
    S = np.diag(list(n.get("scale", [1, 1, 1])) + [1.0])
    R = np.eye(4)
    R[:3, :3] = quat_to_mat(n.get("rotation", [0, 0, 0, 1]))
    T = np.eye(4)
    T[:3, 3] = n.get("translation", [0, 0, 0])
    return T @ R @ S


def collect_instances(js):
    inst = []

    def walk(ni, parent):
        n = js["nodes"][ni]
        M = parent @ node_matrix(n)
        if "mesh" in n:
            for pi, pr in enumerate(js["meshes"][n["mesh"]]["primitives"]):
                inst.append(dict(name=n.get("name", "?"), key=(n["mesh"], pi), M=M, mat=pr.get("material")))
        for c in n.get("children", []):
            walk(c, M)

    for r in js["scenes"][js.get("scene", 0)]["nodes"]:
        walk(r, np.eye(4))
    return inst


def load_prim(js, bn, key):
    pr = js["meshes"][key[0]]["primitives"][key[1]]
    P = accessor(js, bn, pr["attributes"]["POSITION"]).astype(np.float64)
    N = accessor(js, bn, pr["attributes"]["NORMAL"]).astype(np.float64)
    UV = accessor(js, bn, pr["attributes"]["TEXCOORD_0"]).astype(np.float64) if "TEXCOORD_0" in pr["attributes"] else None
    if "indices" in pr:
        I = accessor(js, bn, pr["indices"]).reshape(-1).astype(np.int64)
    else:
        I = np.arange(len(P), dtype=np.int64)
    return P, N, UV, I.reshape(-1, 3)


# ---------------------------------------------------------------- bahan
def lin2srgb(c):
    c = max(0.0, min(1.0, c))
    return 12.92 * c if c <= 0.0031308 else 1.055 * (c ** (1 / 2.4)) - 0.055


def material_info(js, mi):
    if mi is None:
        return dict(c=[160, 160, 160], neon=False, tr=0.0, tex=None)
    m = js["materials"][mi]
    pb = m.get("pbrMetallicRoughness", {})
    bc = pb.get("baseColorFactor", [1, 1, 1, 1])
    em = m.get("emissiveFactor", [0, 0, 0])
    strength = m.get("extensions", {}).get("KHR_materials_emissive_strength", {}).get("emissiveStrength", 1.0)
    neon = max(em) * strength > 0.05
    col = em if neon else bc[:3]          # bahan menyala: pakai warna emisif (Material Neon)
    tex = pb.get("baseColorTexture")
    return dict(
        c=[int(round(lin2srgb(x) * 255)) for x in col],
        neon=bool(neon),
        tr=round(1.0 - bc[3], 3) if m.get("alphaMode") == "BLEND" else 0.0,
        tex=None if tex is None else js["textures"][tex["index"]]["source"],
    )


def load_image(js, bn, idx):
    im = js["images"][idx]
    bv = js["bufferViews"][im["bufferView"]]
    off = bv.get("byteOffset", 0)
    return Image.open(io.BytesIO(bn[off:off + bv["byteLength"]])).convert("RGB")


# ---------------------------------------------------------------- pengkodean
def b64(raw: bytes) -> str:
    raw = raw + b"\0" * (-len(raw) % 3)        # kelipatan 3 byte -> base64 tanpa "="
    return base64.b64encode(raw).decode("ascii")


def fnum(x, nd=5):
    s = ("%." + str(nd) + "f") % x
    s = s.rstrip("0").rstrip(".") if "." in s else s
    return "0" if s in ("-0", "") else s


def octa_encode(N):
    """Normal satuan -> 2 byte int8 (oktahedral). Dekode ada di FishMeshBuilder.luau."""
    N = N / (np.linalg.norm(N, axis=1, keepdims=True) + 1e-12)
    p = N[:, :2] / (np.abs(N).sum(1, keepdims=True) + 1e-12)
    neg = N[:, 2] < 0
    sgn = np.where(p >= 0, 1.0, -1.0)
    flipped = (1.0 - np.abs(p[:, ::-1])) * sgn
    p = np.where(neg[:, None], flipped, p)
    return np.clip(np.rint(p * 127), -127, 127).astype(np.int8)


def encode_mesh(P, N, UV, I, vcol=None):
    n = len(P)
    lo = P.min(0)
    size = P.max(0) - lo
    size_safe = np.where(size < 1e-9, 1.0, size)
    small = n <= 256                      # mesh kecil: posisi 8-bit (galat < 0.4% ukuran bagian itu)
    if small:
        q = np.rint((P - lo) / size_safe * 255).astype(np.uint8)
        pbytes = q.tobytes()
    else:
        q = np.rint((P - lo) / size_safe * 65535).astype(np.uint16)
        pbytes = q.astype("<u2").tobytes()
    idx_dt = np.uint8 if small else np.uint16
    d = dict(
        n=n, t=len(I),
        b=[float(x) for x in lo] + [float(x) for x in size_safe],
        pw=1 if small else 2,
        p=b64(pbytes),
        m=b64(octa_encode(N).tobytes()),
        i=b64(I.reshape(-1).astype(idx_dt).tobytes()),
    )
    if vcol is not None:
        d["c"] = b64(vcol.astype(np.uint8).tobytes())
    return d


def luau_value(v, indent=0):
    pad = "\t" * indent
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, (int, np.integer)):
        return str(int(v))
    if isinstance(v, (float, np.floating)):
        return fnum(float(v), 6)
    if isinstance(v, str):
        return '"' + v.replace("\\", "\\\\").replace('"', '\\"') + '"'
    if isinstance(v, (list, tuple)):
        if all(isinstance(x, (int, float, np.floating, np.integer)) and not isinstance(x, bool) for x in v):
            return "{" + ", ".join(luau_value(x) for x in v) + "}"
        inner = ",\n".join(pad + "\t" + luau_value(x, indent + 1) for x in v)
        return "{\n" + inner + ",\n" + pad + "}"
    if isinstance(v, dict):
        inner = ",\n".join(pad + "\t" + k + " = " + luau_value(x, indent + 1) for k, x in v.items())
        return "{\n" + inner + ",\n" + pad + "}"
    raise TypeError(type(v))


def has_open_edges(P, I):
    """True kalau permukaan punya tepi bebas (mis. selaput sirip satu lembar). Titik kembar digabung dulu."""
    ids = {}
    m = np.array([ids.setdefault(tuple(np.round(v, 5)), len(ids)) for v in P])
    count = {}
    for a, b, c in I:
        for u, v in ((a, b), (b, c), (c, a)):
            u, v = m[u], m[v]
            if u != v:
                k = (min(u, v), max(u, v))
                count[k] = count.get(k, 0) + 1
    return any(c == 1 for c in count.values())


# ---------------------------------------------------------------- model cadangan (Part)
def occupancy(proj2, lo, hi, cells=10):
    """Fraksi sel grid (cells x cells) pada bidang 2D yang terisi titik: cincin ~rendah, selaput sirip ~tinggi."""
    span = np.maximum(hi - lo, 1e-9)
    ij = np.clip(((proj2 - lo) / span * cells).astype(int), 0, cells - 1)
    return len({(a, b) for a, b in ij}) / float(cells * cells)


def obb_part(world_pts, tri_pts=None):
    """Kotak berarah (PCA) yang membungkus titik; kembalikan (cframe12, size3, bentuk) atau None kalau dibuang."""
    c0 = world_pts.mean(0)
    X = world_pts - c0
    if len(X) < 4:
        return None
    w, V = np.linalg.eigh(np.cov(X.T) + np.eye(3) * 1e-12)
    V = V[:, np.argsort(w)[::-1]]
    if np.linalg.det(V) < 0:
        V[:, 2] *= -1
    proj = X @ V
    mn, mx = proj.min(0), proj.max(0)
    center = c0 + V @ ((mn + mx) / 2)
    d = np.maximum(mx - mn, 0.02)
    d1, d2, d3 = d
    if d3 < 0.25 * d2 and d2 > 0.35 * d1:
        shape = "block"                       # lembaran tipis (sirip, selaput)
        samples = tri_pts if tri_pts is not None else world_pts
        occ = occupancy(((samples - c0) @ V)[:, :2], mn[:2], mx[:2])
        if occ < 0.22:
            return None                       # cincin/lengkung tipis: kotak penuh akan terlihat salah, buang
    elif d1 > 2.2 * d2:
        shape = "rod"                         # duri, gigi, kumis
        d2 = d3 = max((d2 + d3) / 2, 0.02)
    else:
        shape = "ball"
    if shape == "rod":
        # Part silinder Roblox bersumbu X lokal -> X lokal = sumbu panjang
        R = V
    else:
        R = V
    cf = [float(x) for x in center] + [float(R[r, c]) for r in range(3) for c in range(3)]
    return cf, [float(d1), float(d2), float(d3)], shape


def body_slices(world_pts, colors_rgb):
    x0, x1 = world_pts[:, 0].min(), world_pts[:, 0].max()
    edges = np.linspace(x0, x1, SLICES + 1)
    out = []
    for k in range(SLICES):
        m = (world_pts[:, 0] >= edges[k] - 1e-9) & (world_pts[:, 0] <= edges[k + 1] + 1e-9)
        if m.sum() < 3:
            continue
        pts = world_pts[m]
        lo, hi = pts.min(0), pts.max(0)
        col = colors_rgb[m].mean(0) if colors_rgb is not None else np.array([150, 150, 150])
        dx = (edges[k + 1] - edges[k])
        out.append([float((edges[k] + edges[k + 1]) / 2), float((lo[1] + hi[1]) / 2), float((lo[2] + hi[2]) / 2),
                    float(dx * 2.3), float(max(hi[1] - lo[1], 0.04)), float(max(hi[2] - lo[2], 0.04)),
                    int(col[0]), int(col[1]), int(col[2])])
    return out


# ---------------------------------------------------------------- satu ikan
def build(path):
    js, bn = load_glb(path)
    inst = collect_instances(js)

    # pusatkan model: titik tengah kotak pembatas = titik asal
    cache = {}
    world_all = []
    for it in inst:
        if it["key"] not in cache:
            cache[it["key"]] = load_prim(js, bn, it["key"])
        P = cache[it["key"]][0]
        world_all.append((it["M"][:3, :3] @ P.T).T + it["M"][:3, 3])
    allp = np.concatenate(world_all)
    center = (allp.min(0) + allp.max(0)) / 2
    for it in inst:
        it["M"] = it["M"].copy()
        it["M"][:3, 3] -= center

    # bahan yang dipakai
    mat_ids = sorted({it["mat"] for it in inst if it["mat"] is not None})
    if any(it["mat"] is None for it in inst):
        mat_ids.append(None)
    infos = {mi: material_info(js, mi) for mi in mat_ids}
    mat_index = {mi: k + 1 for k, mi in enumerate(mat_ids)}

    # tekstur badan -> warna vertex
    images = {}
    mesh_tex = {}
    for it in inst:
        t = infos[it["mat"]]["tex"]
        if t is not None:
            mesh_tex[it["key"]] = t
            if t not in images:
                im = load_image(js, bn, t).resize((TEX_SAMPLE, TEX_SAMPLE), Image.LANCZOS)
                images[t] = np.asarray(im).astype(np.float64)

    meshes, mesh_id, tint = [], {}, {}
    vcols = {}
    for key, (P, N, UV, I) in cache.items():
        if key in mesh_tex and UV is not None:
            img = images[mesh_tex[key]]
            h, w = img.shape[:2]
            u = np.clip(UV[:, 0], 0, 1) * (w - 1)
            v = np.clip(UV[:, 1], 0, 1) * (h - 1)
            x0, y0 = np.floor(u).astype(int), np.floor(v).astype(int)
            x1, y1 = np.minimum(x0 + 1, w - 1), np.minimum(y0 + 1, h - 1)
            fx, fy = (u - x0)[:, None], (v - y0)[:, None]
            col = (img[y0, x0] * (1 - fx) * (1 - fy) + img[y0, x1] * fx * (1 - fy) +
                   img[y1, x0] * (1 - fx) * fy + img[y1, x1] * fx * fy)
            A = np.percentile(col, 92, axis=0)       # warna dasar Part; vertex = tekstur / A (<=1)
            A = np.maximum(A, 8.0)
            vc = np.clip(col / A * 255.0, 0, 255)
            vcols[key] = (col, A)
            meshes.append(encode_mesh(P, N, UV, I, vc))
            tint[len(meshes)] = [int(round(x)) for x in A]
        else:
            meshes.append(encode_mesh(P, N, UV, I))
        mesh_id[key] = len(meshes)
        # lembaran tipis / mesh terbuka? (builder juga membuat sisi belakangnya supaya terlihat dari dua sisi)
        ext = np.sort(P.max(0) - P.min(0))[::-1]
        thin = bool(ext[2] < 0.10 * ext[1] and ext[1] > 0.30 * ext[0])
        meshes[-1]["th"] = bool(len(I) > 0 and (thin or has_open_edges(P, I)))

    inst_rows, approx = [], []
    for it, wp in zip(inst, world_all):
        key, M = it["key"], it["M"]
        row = [mesh_id[key], mat_index[it["mat"]]]
        row += [float(M[r, c]) for r in range(3) for c in range(3)] + [float(M[r, 3]) for r in range(3)]
        inst_rows.append([round(x, 6) if isinstance(x, float) else x for x in row])

    # cadangan Part
    approx_parts, approx_body = [], []
    total_len = float(np.ptp(np.concatenate(world_all), axis=0).max())
    for it, wp, in zip(inst, world_all):
        wp_c = wp - center
        key = it["key"]
        mi = mat_index[it["mat"]]
        P, N, UV, I = cache[key]
        # titik sampel: titik sudut + titik tengah segitiga (lebih mewakili bentuk dibanding titik sudut saja)
        tri_pts = np.concatenate([wp_c, wp_c[I].mean(1)]) if len(I) else wp_c
        extent_x = float(np.ptp(wp_c[:, 0]))
        row_extra = []
        if key in mesh_tex:
            col, A = vcols[key]
            if extent_x >= 0.25 * total_len:
                approx_body += body_slices(wp_c, col)   # badan & rahang besar: irisan elips berwarna
                continue
            row_extra = [int(round(x)) for x in col.mean(0)]   # bagian kecil bertekstur: warna rata-rata
        r = obb_part(wp_c, tri_pts)
        if r is None:
            continue
        cf, size, shape = r
        approx_parts.append([mi, {"block": 1, "rod": 2, "ball": 3}[shape]] +
                            [round(x, 4) for x in cf] + [round(x, 4) for x in size] + row_extra)

    mats = []
    for mi in mat_ids:
        info = infos[mi]
        row = dict(c=info["c"], neon=info["neon"], tr=info["tr"])
        mats.append(row)
    for k, mi in enumerate(mat_ids):
        textured_mesh = [mid for key, mid in mesh_id.items() if key in mesh_tex and
                         any(i["key"] == key and i["mat"] == mi for i in inst)]
        if textured_mesh:
            mats[k]["c"] = tint[textured_mesh[0]]
            mats[k]["vc"] = True

    bb = np.concatenate(world_all) - center
    data = dict(
        v=1,
        size=[float(x) for x in (bb.max(0) - bb.min(0))],
        maxTris=MAX_PART_TRIS,
        mats=mats,
        meshes=meshes,
        inst=inst_rows,
        body=approx_body,
        approx=approx_parts,
    )
    return data


def write_module(name, data, out_dir):
    os.makedirs(out_dir, exist_ok=True)
    header = (
        "-- DIHASILKAN OTOMATIS oleh tools/glb_to_luau.py dari assets/FishGLB/%s.glb. Jangan diubah manual.\n"
        "-- Isi: geometri asli GLB (posisi uint16 terkuantisasi per mesh, normal int8, indeks, warna vertex badan),\n"
        "-- bahan, dan transformasi tiap bagian. Dipakai FishMeshBuilder untuk membuat MeshPart lewat EditableMesh.\n"
        % name
    )
    text = header + "return " + luau_value(data) + "\n"
    path = os.path.join(out_dir, name + ".luau")
    with open(path, "w", newline="\n") as f:
        f.write(text)
    return path, len(text)


def main(argv):
    files = argv[1:] or sorted(
        os.path.join(GLB_DIR, f) for f in os.listdir(GLB_DIR) if f.lower().endswith(".glb"))
    for p in files:
        name = os.path.splitext(os.path.basename(p))[0]
        data = build(p)
        out, size = write_module(name, data, OUT_DIR)
        print("%-28s %7.1f KB  meshes=%d inst=%d approx=%d" % (
            name, size / 1024, len(data["meshes"]), len(data["inst"]), len(data["approx"])))


if __name__ == "__main__":
    main(sys.argv)
