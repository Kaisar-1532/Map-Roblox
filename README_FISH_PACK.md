# Paket ikan LihFolk (34 ikan) - tier Monsters / Secret / Mythic

Ikan Monsters lama (8 ikan) dihapus. Diganti 34 ikan dari paket LihFolk. Tier ditentukan UKURAN ikan:

| Tier | Ukuran model (stud) | Jumlah | Peluang total |
|---|---|---|---|
| Monsters | >= 40 | 6 | 0.04 |
| Secret | 13.9 - 40 | 14 | 0.35 |
| Mythic | < 13.9 | 14 | 1.2 |

Daftar lengkap (id, nama, berat, peluang, ukuran pegang): `src/ReplicatedStorage/FishPack.luau`.
Id `Lionfish` dan `GoldenArowana` dari paket diganti `LionfishPack` (Plume Lionfish) dan `GoldenArowanaPack`
(Imperial Golden Arowana) agar tidak bentrok dengan ikan LX Fishing bawaan.

## Mengubah tier / peluang / nama
Edit `TIER_MIN_LENGTH`, `TIER_CHANCE_TOTAL`, `LABELS` di `tools/glb_to_luau.py`, lalu: `python3 tools/glb_to_luau.py`
(membaca `assets/FishPack/*.glb`, menulis `FishMeshData/Fish_<id>*.luau` dan `FishPack.luau`).

## Catatan
- Model statis (pose bind); animasi paket butuh rig Motor6D sehingga tidak dipakai.
- Modul data besar dipecah otomatis (`Fish_<id>_p2`, ...) agar tiap ModuleScript < 350 KB.
- Ikan Monsters lama yang sudah ada di tas pemain tetap bisa dijual (harga lama), tapi tidak bisa ditangkap lagi.
- Belum diuji di Roblox Studio (tidak ada runtime Luau di sini); verifikasi dilakukan dengan port Python.

## Animasi bawaan paket (v12)
- `src/ReplicatedStorage/FishKit/` = `FishPlayer` + klip `<Ikan>Anim` dari paket LihFolk (lisensi bebas pakai; kredit "LihFolk" dihargai).
- `FishAnimator` menggerakkan Motor6D hasil impor GLB. Dipakai untuk ikan yang dipegang dan ikan di kail.
- Kalau Output menampilkan `[FishAnimator] <ikan>: model tidak punya Motor6D`, aset yang diunggah tidak ber-rig; ikan tetap tampil tetapi pakai gerak cadangan.
