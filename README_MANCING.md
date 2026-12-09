# Fitur Memancing Danau Berkabut (Gaya Fishing Planet)

Sistem memancing lengkap yang terintegrasi langsung dengan map **Danau Berkabut** (`Suasana`, `DatabaseModule`, dermaga, dan perahu).

## Pembaruan & File di `src/`
- `src/ReplicatedStorage/FishingCatalog.luau` (+ `.meta.json`): Katalog Tongkat, Reel, Tali, Kail, Umpan, kapasitas **Ember Ikan** (`15 kg` – `80 kg`), 12 spesies ikan Nusantara, serta konfigurasi cuaca & audio.
- `src/ReplicatedStorage/FishModelBuilder.luau` (+ `.meta.json`): Pembangun model 3D ikan detail (mata, sirip punggung, sirip dada, ekor bercabang bergerak, kumis/corak, ukuran sesuai berat nyata `kg`) serta model 3D **Ember Ikan** berisi miniatur ikan tangkapan.
- `src/StarterPlayer/StarterPlayerScripts/LocalScript_suasana.client.luau`: Menambahkan preset cuaca **Cerah** dan **Badai** (hujan deras miring, kilat petir 3D + suara guntur, ombak besar), terhubung ke peluang ikan, serta tombol **Mute / Unmute Suara Cuaca** di menu Suasana (`🌅`).
- `src/ServerScriptService/Script_cuacaMancing.server.luau`: Menyinkronkan cuaca pemain dan membangun gedung besar **Toko Pancing, Rakit & Timbangan Ikan** di tepi kiri dermaga (`X=-25, Z=2`) dengan 3 konter interaksi (`Toko Peralatan & Ember`, `Meja Rakit 5 Komponen`, dan `Meja Timbang & Jual Ikan`).
- `src/ServerScriptService/Script_mancing.server.luau`: Server otoritatif toko, rakit wajib 5 komponen, kapasitas berat maksimal Ember Ikan, serta `Tool` 3D **🎣 Joran Pancing**, **🪣 Ember Ikan**, dan **🐟 Ikan yang bisa dipegang** dengan ukuran sesuai beratnya (`kg`).
- `src/StarterPlayer/StarterPlayerScripts/LocalScript_mancing.client.luau`: HUD bersih di atas hotbar (hanya tampil saat memegang Joran), kontrol lempar/reel (`[F]` / tombol), animasi karakter R6/R15 lengkap saat memancing & memegang ikan, model ikan 3D bertarung di air, dan inventory Ember Ikan.

- **Ketahanan Peralatan (Durability & Servis)**: Tongkat pancing, Reel, dan Tali pancing berkurang ketahanannya setiap kali melempar dan bertarung melawan ikan (makin cepat aus saat tegangan tinggi atau tali putus). Jika ketahanan mencapai **0% (Rusak)**, alat tidak bisa digunakan dan harus diservis di **Toko Pancing**.
