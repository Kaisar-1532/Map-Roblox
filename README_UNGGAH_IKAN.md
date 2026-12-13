# Unggah massal 34 ikan ke Roblox (Termux)

Mesh yang tampil di game harus berupa aset Roblox. Skrip `tools/upload_fish_pack.py` mengunggah 34 GLB sebagai Model
lewat Open Cloud, lalu game memuatnya otomatis (InsertService) dan semua pemain melihat model GLB utuh.

## Langkah (Termux)
1. `pkg install python` (sekali saja). Masuk ke folder proyek (hasil ekstrak zip), mis. `cd ~/Map-Roblox-main`.
2. Buat API key: https://create.roblox.com/dashboard/credentials -> **Create API Key**
   - Access Permissions: **Assets** -> tambah, centang **Read** dan **Write**
   - Accepted IP Addresses: `0.0.0.0/0` (IP Termux berubah-ubah)
   - Salin key-nya (jangan ditempel di chat!).
3. Cari User ID: angka di URL profil Roblox Anda (roblox.com/users/ANGKA/profile).
4. Jalankan:
```
export ROBLOX_API_KEY="isi_key_anda"
export ROBLOX_USER_ID="angka_user_id"
python tools/upload_fish_pack.py
```
   Tes dulu satu ikan: `python tools/upload_fish_pack.py --only GreatWhite`. Boleh diulang kapan saja (yang sudah terunggah dilewati).
5. Skrip menulis `src/ReplicatedStorage/FishAssetIds.luau`. Sinkronkan proyek ke rustudio/Studio lalu **publish place**.
6. Aset harus milik akun yang sama dengan pemilik game (atau grup: pakai `ROBLOX_GROUP_ID`). Moderasi Roblox bisa
   memerlukan beberapa menit sebelum aset bisa dimuat; kalau Output server memuat `[MonsterModels] ... gagal memuat asset`, tunggu lalu coba lagi.

Setelah selesai, hapus API key di dashboard (atau batasi). Kalau ikan menghadap mundur saat dipegang:
ubah `IMPOR_YAW = 90` jadi `-90` di `MonsterModels.luau`.
