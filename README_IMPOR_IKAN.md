# Memasang model asli 34 ikan (cara pasti, tanpa merusak model)

Mesh game hanya bisa tampil sempurna di semua pemain kalau sudah diunggah ke Roblox. Caranya (sekali saja, di Studio):

1. Buka place di Studio. Menu **Home > Import 3D** (atau Asset Manager > Bulk Import), pilih SEMUA file `.glb`
   (folder `assets/FishPack/` di proyek ini, atau `Models.zip` dari paket). Biarkan opsi unggah (upload) menyala, lalu Import.
   Model muncul di Workspace; tiap model memakai nama file-nya (mis. `GreatWhite`, `Lionfish`, `GoldenArowana`).
2. Pilih semua model hasil impor (klik di Explorer), lalu jalankan di **Command Bar**:

```lua
local RS = game:GetService("ReplicatedStorage")
local f = RS:FindFirstChild("FishAssets") or Instance.new("Folder")
f.Name = "FishAssets"; f.Parent = RS
for _, m in game:GetService("Selection"):Get() do m.Parent = f end
```

3. Simpan/sinkron proyek (rustudio) dan publish. Selesai: game otomatis memakai model ini untuk 34 ikan.
   `Lionfish` dan `GoldenArowana` otomatis dipakai oleh `LionfishPack` dan `GoldenArowanaPack`.

Catatan: kalau ikan terlihat menghadap mundur saat dipegang, ubah `IMPOR_YAW = 90` menjadi `-90` di `MonsterModels.luau`.
Mesh yang berawalan `rbxtemp://` (impor sementara) tidak dihitung valid; pastikan hasil unggahnya `rbxassetid://`.
