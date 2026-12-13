#!/usr/bin/env python3
"""Unggah massal 34 GLB paket LihFolk ke Roblox (Open Cloud Assets API) dari Termux/PC.

Hasil: src/ReplicatedStorage/FishAssetIds.luau  (id ikan -> assetId). Game memuat model asli itu lewat
InsertService (lihat MonsterModels.luau), jadi semua pemain melihat model GLB utuh tanpa EditableMesh.

Hanya butuh Python 3 (tanpa pip). Persiapan:
  1. https://create.roblox.com/dashboard/credentials -> Create API Key
       Access Permissions: tambah API System "Assets" dengan operasi Read dan Write
       Accepted IP Addresses: 0.0.0.0/0   (IP Termux berubah-ubah)
  2. export ROBLOX_API_KEY="kunci_anda"
     export ROBLOX_USER_ID="angka_user_id_anda"      # atau ROBLOX_GROUP_ID untuk aset milik grup
  3. python tools/upload_fish_pack.py
Aman dijalankan ulang: ikan yang sudah ada di FishAssetIds.luau dilewati. Opsi: --dry-run, --only GreatWhite,Megalodon
"""
import argparse, glob, json, os, re, sys, time, urllib.error, urllib.request, uuid

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GLB_DIR = os.path.join(ROOT, "assets", "FishPack")
OUT = os.path.join(ROOT, "src", "ReplicatedStorage", "FishAssetIds.luau")
BASE = os.environ.get("ROBLOX_ASSETS_URL", "https://apis.roblox.com/assets/v1").rstrip("/")
# id di game untuk ikan yang namanya bentrok dengan ikan LX bawaan (sama dengan RENAME di glb_to_luau.py)
RENAME = {"Lionfish": "LionfishPack", "GoldenArowana": "GoldenArowanaPack"}


def http(method, url, headers, body=None, retries=6):
    for attempt in range(retries):
        req = urllib.request.Request(url, data=body, headers=headers, method=method)
        try:
            with urllib.request.urlopen(req, timeout=120) as r:
                return r.status, json.loads(r.read().decode() or "{}")
        except urllib.error.HTTPError as e:
            text = e.read().decode(errors="replace")
            if e.code in (429, 500, 502, 503, 504) and attempt < retries - 1:
                wait = float(e.headers.get("Retry-After") or 0) or min(60, 3 * 2 ** attempt)
                print("   server sibuk (%d), tunggu %.0f dtk..." % (e.code, wait))
                time.sleep(wait)
                continue
            return e.code, {"_error": text}
        except (urllib.error.URLError, TimeoutError, ConnectionError) as e:
            if attempt < retries - 1:
                time.sleep(min(60, 3 * 2 ** attempt))
                continue
            return 0, {"_error": str(e)}
    return 0, {"_error": "gagal"}


def multipart(request_json, filename, data):
    b = "----fish" + uuid.uuid4().hex
    parts = [
        ("--%s\r\nContent-Disposition: form-data; name=\"request\"\r\n\r\n%s\r\n" % (b, request_json)).encode(),
        ("--%s\r\nContent-Disposition: form-data; name=\"fileContent\"; filename=\"%s\"\r\n"
         "Content-Type: model/gltf-binary\r\n\r\n" % (b, filename)).encode(), data, b"\r\n",
        ("--%s--\r\n" % b).encode(),
    ]
    return "multipart/form-data; boundary=" + b, b"".join(parts)


def baca_ids():
    if not os.path.exists(OUT):
        return {}
    return {k: int(v) for k, v in re.findall(r"(\w+)\s*=\s*(\d+)", open(OUT, encoding="utf-8").read())}


def tulis_ids(ids):
    lines = ["-- DIHASILKAN OTOMATIS oleh tools/upload_fish_pack.py. id ikan -> assetId Model yang diunggah ke Roblox.",
             "-- Dipakai MonsterModels (InsertService:LoadAsset). Kosongkan/hapus baris untuk mengunggah ulang ikan itu.", "return {"]
    lines += ["\t%s = %d," % (k, ids[k]) for k in sorted(ids)]
    lines.append("}")
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines) + "\n")


def unggah(path, game_id, key, creator):
    nama = os.path.basename(path)
    req = json.dumps({
        "assetType": "Model", "displayName": "LihFolk_" + game_id[:40],
        "description": "LihFolk Fish Pack - " + game_id, "creationContext": {"creator": creator}})
    ctype, body = multipart(req, nama, open(path, "rb").read())
    st, js = http("POST", BASE + "/assets", {"x-api-key": key, "Content-Type": ctype}, body)
    if st != 200 or "path" not in js:
        return None, "unggah gagal (HTTP %s): %s" % (st, str(js)[:300])
    op = js["path"]                       # "operations/<id>"
    for _ in range(90):
        time.sleep(2)
        st, js = http("GET", "%s/operations/%s" % (BASE, op.split("/")[-1]), {"x-api-key": key})
        if st == 200 and js.get("done"):
            resp = js.get("response") or {}
            if resp.get("assetId"):
                mod = (resp.get("moderationResult") or {}).get("moderationState", "?")
                return int(resp["assetId"]), "moderasi=" + str(mod)
            return None, "operasi selesai tanpa assetId: " + str(js)[:300]
        if st not in (200, 0) and st != 404:
            return None, "cek status gagal (HTTP %s): %s" % (st, str(js)[:200])
    return None, "timeout menunggu operasi " + op


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--only", help="nama ikan dipisah koma, mis. GreatWhite,Megalodon")
    a = ap.parse_args()
    key = os.environ.get("ROBLOX_API_KEY", "")
    uid, gid = os.environ.get("ROBLOX_USER_ID"), os.environ.get("ROBLOX_GROUP_ID")
    files = sorted(glob.glob(os.path.join(GLB_DIR, "*.glb")))
    if not files:
        sys.exit("Tidak ada file .glb di " + GLB_DIR)
    if a.only:
        want = {x.strip() for x in a.only.split(",")}
        files = [f for f in files if os.path.basename(f)[:-4] in want]
    if not a.dry_run:
        if not key or not (uid or gid):
            sys.exit("Isi dulu: export ROBLOX_API_KEY=... dan ROBLOX_USER_ID=... (atau ROBLOX_GROUP_ID=...)")
    creator = {"groupId": gid} if gid else {"userId": uid}
    ids = baca_ids()
    ok = gagal = lewat = 0
    for i, f in enumerate(files, 1):
        asli = os.path.basename(f)[:-4]
        gid_game = RENAME.get(asli, asli)
        tag = "[%d/%d] %s" % (i, len(files), gid_game)
        if gid_game in ids:
            print(tag, "sudah ada (%d), lewati" % ids[gid_game]); lewat += 1; continue
        if os.path.getsize(f) > 20 * 1024 * 1024:
            print(tag, "GAGAL: file > 20 MB"); gagal += 1; continue
        if a.dry_run:
            print(tag, "akan diunggah (%.1f MB)" % (os.path.getsize(f) / 1048576)); continue
        print(tag, "mengunggah...", flush=True)
        aid, info = unggah(f, gid_game, key, creator)
        if aid:
            ids[gid_game] = aid
            tulis_ids(ids)                # simpan tiap ikan, aman kalau terputus
            print(tag, "OK assetId=%d (%s)" % (aid, info)); ok += 1
        else:
            print(tag, "GAGAL:", info); gagal += 1
        time.sleep(1)
    print("\nSelesai: %d berhasil, %d dilewati, %d gagal. Total terdaftar: %d" % (ok, lewat, gagal, len(ids)))
    if gagal:
        print("Jalankan ulang skrip yang sama untuk mencoba yang gagal (yang berhasil tidak diulang).")


if __name__ == "__main__":
    main()
