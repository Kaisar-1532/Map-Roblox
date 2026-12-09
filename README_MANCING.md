# Fitur Memancing Danau Berkabut (Gaya Fishing Planet)

Fitur memancing lengkap ini telah ditambahkan ke proyek Rojo/Rustudio (`src/`) tanpa mengubah skrip map, piano, perahu, maupun database yang sudah ada.

## File yang Ditambahkan
- `src/ReplicatedStorage/FishingCatalog.luau` (+ `.meta.json`): Katalog 5 kategori peralatan (Tongkat, Reel, Tali, Kail, Umpan), 12 spesies ikan Nusantara, preset cuaca dinamis, ID audio, dan fungsi kalkulasi tangkapan.
- `src/ServerScriptService/Script_mancing.server.luau` (+ `.meta.json`): Server otoritatif Toko Peralatan, Meja Rakit wajib 5 komponen, konsumsi umpan, roll ikan berbasis cuaca/umpan/jarak, Keramba & Fishpedia, terhubung langsung dengan Koin (`Sen`) milik `DatabaseModule`.
- `src/ServerScriptService/Script_cuacaMancing.server.luau` (+ `.meta.json`): Siklus cuaca dinamis (`Cerah`, `Berawan`, `Hujan`, `Kabut`, `Badai`) dengan ombak air terrain, serta membangun **Pondok Toko & Meja Rakit Pancing** di sebelah kiri pangkal dermaga (`X=-22, Z=-4`) + **Keramba Dermaga**.
- `src/StarterPlayer/StarterPlayerScripts/LocalScript_mancing.client.luau` (+ `.meta.json`): GUI lengkap (`Toko`, `Rakit Pancing`, `Keramba`, `Jenis Ikan`, HUD `Tegangan Tali`, `Beban Joran`, `Stamina Ikan`, `Rem Reel`), model 3D joran/reel/tali `Beam`/pelampung/ikan berenang, lenturan joran saat tarikan, efek hujan & petir, serta suara air & reel.

## Cara Sinkronisasi ke Roblox Studio (`My-Piano.rbxl`)
1. Buka proyek folder repo ini di **Rustudio** atau jalankan `rojo serve` lalu hubungkan plugin **Rojo** di Roblox Studio saat membuka `My-Piano.rbxl`.
2. Seluruh skrip baru di `ReplicatedStorage`, `ServerScriptService`, dan `StarterPlayerScripts` akan otomatis masuk dan siap dimainkan!
3. *(Opsional)* Jika ingin mengganti efek suara dengan audio milikmu di Creator Store, ubah angka pada `FishingCatalog.SOUND_IDS` di `src/ReplicatedStorage/FishingCatalog.luau`.

## Cara Bermain
1. Buka **Toko** (atau hampiri Pondok Toko di sebelah kiri dermaga) untuk membeli **Tongkat**, **Reel**, **Tali**, **Kail**, dan **Umpan** (set pemula total hanya 35 Sen; pemain baru mulai dengan 50 Sen).
2. Buka **Meja Rakit** dan pastikan kelima komponen terpasang.
3. Hadap ke danau/laut, tahan **[F]** (atau klik tahan tombol memancing) untuk mengisi daya lempar, lalu lepaskan.
4. Saat ikan menyambar, tekan **[F]** / **Tarik**, lalu tahan **[F]** untuk menggulung sambil mengatur **Rem Reel (`Q` / `E`)** agar **Tegangan Tali** tidak menyentuh 100%.
