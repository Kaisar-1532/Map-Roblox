# Map Roblox — v26

## Cara paling aman
1. Ekstrak ZIP ini.
2. Di Roblox Studio, pilih **Open from File** dan buka `My-Piano.rbxl` dari ZIP v26. File ini sudah berisi skrip, model, dan aset map; tidak perlu menambahkan LX lagi secara terpisah.
3. Uji dengan Play sebelum menggantikan tempat yang dipublikasikan. Untuk menyimpan inventori, aktifkan akses API Studio di pengaturan game yang dipublikasikan.

## Jika tetap menggunakan tempat Studio lama
1. Hentikan Play.
2. Buka View → Command Bar.
3. Salin seluruh isi `BERSIHKAN_STUDIO_LAMA.luau` ke Command Bar dan jalankan sekali. Ini menghapus skrip pancing lama dari tempat asli, bukan hanya menyembunyikan tombol saat Play.
4. Pasang/sync seluruh folder `src` versi ini, termasuk pengganti `ReplicatedStorage/LX_Fishing.rbxm`. Jangan hanya menambahkan skrip toko.
5. Simpan tempat lalu mulai Play ulang; sesi Play yang masih berjalan dapat menyimpan sambungan dari skrip lama.

## Perubahan
- Tombol CAST sentuh berdiameter 112 piksel, terpisah dari tombol lompat. Tetap tahan untuk mengisi lemparan dan lepas untuk melempar; saat menyambar/menarik tetap menggunakan kendali LX.
- Buku dan tampilan log tangkapan LX dihapus; ikan tetap masuk Backpack/inventori Roblox.
- Skrip, tombol Auto/Ikan/Rakit/Setel/Umpan/Toko lama, joran lama, dan remote lama dibersihkan secara terarah. Tidak menghapus sayap, piano, cuaca, atau data uang.
- Pajangan toko memakai model joran LX lengkap. Bukan Tool, tidak bisa diambil, tidak memiliki tombol interaksi, dan tidak dapat digunakan memancing.
- Rumput terrain dan tanaman yang ditanam tidak muncul di area toko dan halamannya; rumput map di tempat lain tetap ada.
- Tangan menyangga perut ikan dekat ekor, dan ikan diletakkan melintang di depan tangan. Papan nama menyesuaikan tinggi ikan.
- Panjang mengikuti perkiraan ukuran spesies, lalu meningkat sesuai berat tangkapan dengan hubungan berat/panjang kubik: Sardine 15–30 cm, Perch 18–45 cm, Clownfish 8–15 cm, Lionfish 20–38 cm, Swordfish 150–300 cm, Golden Arowana 45–90 cm. Konversi 1 stud = 28 cm. Ini perkiraan rentang nyata, bukan pengukuran pasti setiap ikan; ukuran ikan besar tidak lagi disamakan dengan ikan kecil. Spesies tambahan di luar tabel tetap mengikuti model aslinya.
- Harga, uang, batas inventori, auto-fishing dan penalti luck tidak diubah dalam versi ini.

## Pemeriksaan
100 skrip berhasil diperiksa sintaksnya. Pengujian ukuran spesies, kendali sentuh tekan/lepas, pembersihan skrip dan item lama, perlindungan item bukan pancing, penghapusan buku dan penonaktifan tap pemancing ikan lulus.

Roblox Studio tidak tersedia di lingkungan pengerjaan. Tampilan toko, pegangan pada avatar R6/R15, tombol saat bermain, dan penyimpanan perlu diuji di Studio; pemeriksaan ini bukan pengganti pengujian permainan langsung.

Sumber tersedia di `src`; pengujian tersedia di `tests/v26.luau` dan dapat dijalankan dengan Lune dari folder ini.
