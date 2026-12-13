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
GLB_DIR = os.path.join(ROOT, "assets", "FishPack")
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


# Paket LihFolk: kepala menghadap +Z. Repo ini memakai kepala di +X -> putar (x,y,z) -> (z,y,-x).
PRE = np.eye(4)
PRE[:3, :3] = np.array([[0, 0, 1], [0, 1, 0], [-1, 0, 0]], dtype=np.float64)


def collect_instances(js):
    inst = []

    def walk(ni, parent):
        n = js["nodes"][ni]
        M = parent @ node_matrix(n)
        if "mesh" in n:
            # glTF: transform node yang ber-skin diabaikan; pose bind (matriks sendi x IBM = identitas) -> posisi mentah
            Mi = np.eye(4) if "skin" in n else M
            for pi, pr in enumerate(js["meshes"][n["mesh"]]["primitives"]):
                inst.append(dict(name=n.get("name", "?"), key=(n["mesh"], pi), M=PRE @ Mi, mat=pr.get("material")))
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
    if tex is None and neon and m.get("emissiveTexture") is not None:
        tex = m["emissiveTexture"]            # bahan menyala bertekstur: warna diambil dari tekstur emisif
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
                im = load_image(js, bn, t)
                if max(im.size) > 512:                       # tekstur besar diperkecil; palet kecil dipakai apa adanya
                    im = im.resize((TEX_SAMPLE, TEX_SAMPLE), Image.LANCZOS)
                images[t] = np.asarray(im).astype(np.float64)

    # warna vertex dari tekstur; satu warna dasar (A) per tekstur supaya semua mesh yang berbagi bahan konsisten
    meshes, mesh_id = [], {}
    vcols = {}
    tex_nearest = {}
    for m in js.get("textures", []):
        smp = js.get("samplers", [{}])[m["sampler"]] if "sampler" in m and js.get("samplers") else {}
        tex_nearest[m["source"]] = smp.get("magFilter") == 9728
    for key, (P, N, UV, I) in cache.items():
        if key in mesh_tex and UV is not None:
            img = images[mesh_tex[key]]
            h, w = img.shape[:2]
            u = np.clip(UV[:, 0], 0, 1) * (w - 1)
            v = np.clip(UV[:, 1], 0, 1) * (h - 1)
            if tex_nearest.get(mesh_tex[key], False):
                # sampler NEAREST (tekstur palet): ambil piksel terdekat, sama seperti yang dilihat di Studio
                uu = np.clip(UV[:, 0], 0, 1) * w
                vv = np.clip(UV[:, 1], 0, 1) * h
                vcols[key] = img[np.minimum(vv.astype(int), h - 1), np.minimum(uu.astype(int), w - 1)]
            else:
                x0, y0 = np.floor(u).astype(int), np.floor(v).astype(int)
                x1, y1 = np.minimum(x0 + 1, w - 1), np.minimum(y0 + 1, h - 1)
                fx, fy = (u - x0)[:, None], (v - y0)[:, None]
                vcols[key] = (img[y0, x0] * (1 - fx) * (1 - fy) + img[y0, x1] * fx * (1 - fy) +
                              img[y1, x0] * (1 - fx) * fy + img[y1, x1] * fx * fy)
    tex_cols = {}
    for key, col in vcols.items():
        tex_cols.setdefault(mesh_tex[key], []).append(col)
    # warna dasar = nilai maks per kanal (jangan persentil: warna terang minoritas seperti putih akan terpotong)
    tex_A = {t: np.maximum(np.concatenate(c).max(axis=0), 8.0) for t, c in tex_cols.items()}
    tint = {}
    for key, (P, N, UV, I) in cache.items():
        if key in vcols:
            A = tex_A[mesh_tex[key]]
            vc = np.clip(vcols[key] / A * 255.0, 0, 255)
            vcols[key] = (vcols[key], A)
            meshes.append(encode_mesh(P, N, UV, I, vc))
            tint[len(meshes)] = [int(round(x)) for x in A]
        else:
            meshes.append(encode_mesh(P, N, UV, I))
        mesh_id[key] = len(meshes)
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
        if key in vcols:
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
    # warna rata-rata & warna cahaya (hanya untuk ikan cadangan "bola lonjong"); tidak ditulis ke modul data
    if vcols:
        allc = np.concatenate([c for c, _ in vcols.values()])
        sat = (allc.max(1) - allc.min(1)) / (allc.max(1) + 1.0) * allc.max(1)
        body_rgb = [int(round(x)) for x in allc.mean(0)]
        glow_rgb = [int(round(x)) for x in allc[sat >= np.percentile(sat, 97)].mean(0)]
    else:
        body_rgb = glow_rgb = [120, 120, 120]
    data = dict(
        _body=body_rgb,
        _glow=glow_rgb,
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


LIMIT_CHARS = 330_000      # batas aman ukuran satu ModuleScript; data lebih besar dipecah ke Fish_<id>_p2, _p3, ...

# id ikan paket yang bentrok dengan ikan LX_Fishing bawaan (Lionfish = Rare, GoldenArowana = Legendary)
RENAME = {"Lionfish": "LionfishPack", "GoldenArowana": "GoldenArowanaPack"}


def write_module(name, data, out_dir):
    os.makedirs(out_dir, exist_ok=True)
    mod = "Fish_" + name
    header = (
        "-- DIHASILKAN OTOMATIS oleh tools/glb_to_luau.py dari assets/FishPack/%s.glb. Jangan diubah manual.\n"
        "-- Isi: geometri asli GLB (posisi uint16 terkuantisasi per mesh, normal int8, indeks, warna vertex badan),\n"
        "-- bahan, dan transformasi tiap bagian. Dipakai FishMeshBuilder untuk membuat MeshPart lewat EditableMesh.\n"
    )
    # pecah daftar mesh bila terlalu besar (urutan indeks tetap: bagian berikutnya ditambahkan di belakang)
    groups, cur, cur_n = [], [], 0
    for m in data["meshes"]:
        n = len(luau_value(m))
        if cur and cur_n + n > LIMIT_CHARS:
            groups.append(cur)
            cur, cur_n = [], 0
        cur.append(m)
        cur_n += n
    groups.append(cur)
    main = {k: v for k, v in data.items() if not k.startswith("_")}
    main["meshes"] = groups[0]
    if len(groups) > 1:
        main["more"] = ["%s_p%d" % (mod, k + 2) for k in range(len(groups) - 1)]
    total = 0
    for k, grp in enumerate(groups):
        fname = mod if k == 0 else "%s_p%d" % (mod, k + 1)
        body = main if k == 0 else grp
        text = (header % name) + "return " + luau_value(body) + "\n"
        with open(os.path.join(out_dir, fname + ".luau"), "w", newline="\n") as f:
            f.write(text)
        total += len(text)
        if len(text) > 900_000:
            print("PERINGATAN: %s terlalu besar (%d)" % (fname, len(text)))
    return os.path.join(out_dir, mod + ".luau"), total, len(groups)


# ---------------------------------------------------------------- tier & katalog
# Tier ditentukan UKURAN ikan (panjang sisi terpanjang model, stud): makin besar makin tinggi.
TIER_MIN_LENGTH = {"Monsters": 40.0, "Secret": 13.9}      # di bawah 13.9 stud -> Mythic
TIER_MIN_WEIGHT = {"Monsters": 1000.0, "Secret": 800.0, "Mythic": 300.0}   # berat minimum (lb) tiap tier
TIER_CHANCE_TOTAL = {"Monsters": 0.04, "Secret": 0.35, "Mythic": 1.2}   # jumlah peluang per tier (bobot LX: Common 50 ... Legendary 2.5)
LABELS = {
    "AbyssLeviathan": "Abyss Leviathan", "CosmicVoidWhale": "Cosmic Void Whale", "MagmaDunkleosteus": "Magma Dunkleosteus",
    "Mechalodon": "Mechalodon", "Megalodon": "Megalodon", "WhaleShark": "Titan Whale Shark",
    "DragonKoi": "Dragon Koi", "GreatWhite": "Great White Shark", "Oarfish": "Giant Oarfish", "CrystalManta": "Crystal Manta",
    "Hammerhead": "Hammerhead Shark", "AbyssalAngler": "Abyssal Angler", "ThresherShark": "Thresher Shark", "Sawfish": "Sawfish",
    "ThunderSwordfish": "Thunder Swordfish", "Stingray": "Stingray", "TigerShark": "Tiger Shark", "ElectricEel": "Electric Eel",
    "GoblinShark": "Goblin Shark", "OceanSunfish": "Ocean Sunfish",
    "MakoShark": "Mako Shark", "MorayEel": "Moray Eel", "Coelacanth": "Coelacanth", "GoldenArowanaPack": "Imperial Golden Arowana",
    "Barracuda": "Barracuda", "Viperfish": "Viperfish", "BettaFish": "Betta Fish", "EmberPuffer": "Ember Puffer",
    "LionfishPack": "Plume Lionfish", "FlyingFish": "Flying Fish", "Seahorse": "Seahorse", "BlueTang": "Blue Tang",
    "ReefClownfish": "Reef Clownfish", "BloodPiranha": "Blood Piranha",
}


def tier_of(length):
    for t in ("Monsters", "Secret"):
        if length >= TIER_MIN_LENGTH[t]:
            return t
    return "Mythic"


def write_catalog(entries, out_path):
    """entries: [(id, size[x,y,z], body_rgb, glow_rgb)] -> ReplicatedStorage/FishPack.luau"""
    rows = []
    for fid, size, body, glow in entries:
        L = max(size)
        rows.append(dict(id=fid, L=L, size=size, tier=tier_of(L), body=body, glow=glow))
    inv = {}
    for r in rows:
        inv.setdefault(r["tier"], 0.0)
        inv[r["tier"]] += r["L"] ** -0.7
    rank = {}
    for t in ("Monsters", "Secret", "Mythic"):
        ls = [r["L"] for r in rows if r["tier"] == t]
        rank[t] = (min(ls), max(ls))
    lines = [
        "-- DIHASILKAN OTOMATIS oleh tools/glb_to_luau.py (paket ikan LihFolk, 34 ikan). Jangan diubah manual;",
        "-- ubah TIER_MIN_LENGTH / TIER_CHANCE_TOTAL / LABELS di tools/glb_to_luau.py lalu jalankan ulang.",
        "-- Tier mengikuti ukuran ikan: besar = Monsters, sedang = Secret, lebih kecil = Mythic.",
        "-- length = sisi terpanjang model asli (stud); min/max = berat (lb); chance = bobot peluang LX;",
        "-- hold = panjang ikan saat dipegang/dipamerkan (stud); size = ukuran asli model (x panjang, y tinggi, z lebar).",
        "return {",
    ]
    for r in sorted(rows, key=lambda r: (-r["L"])):
        L = r["L"]
        lo_l, hi_l = rank[r["tier"]]
        frac = (L - lo_l) / max(hi_l - lo_l, 1e-6)
        wmin = TIER_MIN_WEIGHT[r["tier"]] * (1 + 0.5 * frac)   # Monsters >=1000 lb, Secret >=800 lb, Mythic >=300 lb
        wmax = wmin * 3
        chance = TIER_CHANCE_TOTAL[r["tier"]] * (L ** -0.7) / inv[r["tier"]]
        hold = {"Monsters": min(max(L * 1.0, 55.0), 100.0), "Secret": min(max(L * 1.6, 24.0), 50.0), "Mythic": min(max(L * 2.2, 14.0), 30.0)}[r["tier"]]  # panjang pegang/di kail (stud)
        lines.append(
            '\t{ id = "%s", label = "%s", rarity = "%s", length = %.1f, min = %.2f, max = %.2f, chance = %.4f, hold = %.1f,'
            ' size = { %.2f, %.2f, %.2f }, body = { %d, %d, %d }, glow = { %d, %d, %d } },'
            % (r["id"], LABELS[r["id"]], r["tier"], L, wmin, wmax, chance, hold,
               *r["size"], *r["body"], *r["glow"]))
    lines.append("}")
    with open(out_path, "w", newline="\n") as f:
        f.write("\n".join(lines) + "\n")
    return rows


def main(argv):
    files = argv[1:] or sorted(
        os.path.join(GLB_DIR, f) for f in os.listdir(GLB_DIR) if f.lower().endswith(".glb"))
    catalog = []
    for p in files:
        name = os.path.splitext(os.path.basename(p))[0]
        name = RENAME.get(name, name)
        data = build(p)
        out, size, parts = write_module(name, data, OUT_DIR)
        catalog.append((name, data["size"], data["_body"], data["_glow"]))
        print("%-28s %7.1f KB x%d  meshes=%d inst=%d approx=%d" % (
            name, size / 1024, parts, len(data["meshes"]), len(data["inst"]), len(data["approx"])))

    if len(files) > 1:
        rows = write_catalog(catalog, os.path.join(ROOT, "src", "ReplicatedStorage", "FishPack.luau"))
        for t in ("Monsters", "Secret", "Mythic"):
            print(t, [r["id"] for r in rows if r["tier"] == t])


if __name__ == "__main__":
    main(sys.argv)
