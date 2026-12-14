-- Script biasa KEDUA: taruh di ServerScriptService, di samping ScriptServer_Peta.
-- Menanam pohon, tumbuhan, batu, bunga, dan partikel setelah Script utama selesai membangun terrain.
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local terrain = workspace.Terrain
 
-- tunggu peta selesai (Peta1, Peta2, Peta3). Bila Peta3 tidak ada/macet, lanjut setelah 150 detik
local dunia
local mulaiTunggu = os.clock()
repeat
task.wait(0.5)
local d = workspace:FindFirstChild("Pemandangan")
if d and d:GetAttribute("Siap") then
    dunia = d
elseif d and d:GetAttribute("Bagian1") and os.clock() - mulaiTunggu > 150 then
    warn("[Alam] peta belum ditandai SIAP setelah 150 detik (cek apakah ScriptServer_Peta3 terpasang). Pohon tetap ditanam.")
    dunia = d
end
until dunia
 
local RINGAN = dunia:GetAttribute("Ringan") ~= false
local JUMLAH_PINUS = RINGAN and 140 or 260   -- kurangi bila HP terasa berat
local JUMLAH_BIRCH = RINGAN and 30 or 56
local JUMLAH_MAPLE = RINGAN and 48 or 90   -- pohon berdaun warna-warni (sakura, ginkgo, jacaranda, maple, dll.)
local JUMLAH_SEMAK = RINGAN and 44 or 84
local JUMLAH_BATU = RINGAN and 50 or 90
local JUMLAH_BUNGA = RINGAN and 24 or 48
local JUMLAH_ALANG = RINGAN and 26 or 50
local SKALA_POHON = 2                -- 1 = ukuran asli, 2 = semua pohon (pinus, birch, maple, dedalu) 2x lebih besar & tinggi
local TAMBAH_JUNTAI_DEDALU = false   -- true = dedalu punya tali-tali hijau menjuntai (terlihat seperti tongkat). false = dihapus
local TAMBAH_ALANG_ALANG = false     -- true = batang alang-alang di tepi danau (terlihat seperti tongkat hijau). false = dihapus
 
local langkah = "mulai"
local function aman(nama, f)
    langkah = nama
    local ok, err = pcall(f)
    if not ok then
        warn("[Alam] gagal di '" .. nama .. "': " .. tostring(err))
    end
end
 
local function bangunAlam()
    local acak = Random.new(23)
    local hitamTua = Color3.fromRGB(28, 24, 24)
    local DANAU = {x = 0, z = -166, rx = 150, rz = 150} -- rx = jari-jari rata-rata danau. HARUS SAMA di Peta1/2/3 & Alam
    local AIR = -1.5
    -- tepi danau tidak bulat sempurna: ada teluk & tanjung (sisi dermaga dan air terjun tetap)
    local function radiusDanau(sdt)
        local c, s = math.cos(sdt), math.sin(sdt)
        local f = 1 + 0.34 * math.noise(c * 1.7 + 3.1, s * 1.7 + 8.4) + 0.14 * math.noise(c * 4.5 + 1.3, s * 4.5 + 6.2)
        local tetap = math.clamp((math.abs(s) - 0.8) / 0.18, 0, 1)
        return DANAU.rx * (f + (1 - f) * tetap)
    end
 
    local function buat(ukuran, cf, warna, bahan, bentuk)
        local p = Instance.new("Part")
        p.Shape = bentuk or Enum.PartType.Block
        p.Size = ukuran
        p.CFrame = cf
        p.Color = warna
        p.Material = bahan or Enum.Material.SmoothPlastic
        p.Anchored = true
        p.CanTouch = false   -- dekorasi tidak perlu event sentuh
        p.TopSurface = Enum.SurfaceType.Smooth
        p.BottomSurface = Enum.SurfaceType.Smooth
        p.Parent = dunia
        return p
    end
 
    local function halus(t)
        t = math.clamp(t, 0, 1)
        return t * t * (3 - 2 * t)
    end
 
    local function lerp(a, b, t)
        return a + (b - a) * t
    end
 
    -- Bola gepeng (elipsoid) untuk tajuk pohon, semak, batu
    local function elips(ukuran, cf, warna, bahan)
        local p = buat(ukuran, cf, warna, bahan)
        p.CanCollide = false
        p.CastShadow = false
        local m = Instance.new("SpecialMesh")
        m.MeshType = Enum.MeshType.Sphere
        m.Parent = p
        return p
    end
 
    -- Silinder tegak (tiang / cakram)
    local function silV(pusat, tinggi, diameter, warna, bahan)
        return buat(
        Vector3.new(tinggi, diameter, diameter),
        CFrame.new(pusat) * CFrame.Angles(0, 0, math.pi / 2),
        warna,
        bahan,
        Enum.PartType.Cylinder
        )
    end
 
    -- Silinder miring dari titik a ke titik b
    local function silinder(a, b, tebal, warna, bahan)
        local panjang = (b - a).Magnitude
        local p = Instance.new("Part")
        p.Shape = Enum.PartType.Cylinder
        p.Size = Vector3.new(panjang, tebal, tebal)
        p.CFrame = CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.pi / 2, 0)
        p.Color = warna
        p.Material = bahan
        p.Anchored = true
        p.TopSurface = Enum.SurfaceType.Smooth
        p.BottomSurface = Enum.SurfaceType.Smooth
        p.Parent = dunia
        return p
    end
 
    local function variasi(c, a)
        a = a or 0.05
        return Color3.new(
        math.clamp(c.R + acak:NextNumber(-a, a), 0, 1),
        math.clamp(c.G + acak:NextNumber(-a, a), 0, 1),
        math.clamp(c.B + acak:NextNumber(-a, a), 0, 1)
        )
    end
 
    local function tanpaFisika(p)
        p.CanCollide = false
        p.CastShadow = false
        return p
    end
 
    local rp = RaycastParams.new()
    rp.FilterType = Enum.RaycastFilterType.Include
    rp.FilterDescendantsInstances = {terrain}
    rp.IgnoreWater = true
 
    local function tanahDi(x, z)
        return workspace:Raycast(Vector3.new(x, 300, z), Vector3.new(0, -400, 0), rp)
    end
 
    local ok0, dataJalan = pcall(function()
        return HttpService:JSONDecode(dunia:GetAttribute("Jalan") or "[]")
    end)
    local jalan = ok0 and dataJalan or {}
    local terisi = {}  -- benda yang sudah ditanam {x, z, radius}
    local DEK = dunia:GetAttribute("DekPos") or Vector3.new(0, 0, 50)
    local SPAWN = dunia:GetAttribute("SpawnPos") or Vector3.new(0, 0.5, 12)
    local ZONA_BEBAS = {{30, 24, 18}, {0, (dunia:GetAttribute("AirTerjunZ") or -288), 72}, {SPAWN.X, SPAWN.Z, 4}}
 
    local function terlarang(x, z)
        -- Jangan menanam pohon, semak, bunga atau rumpun rumput di toko LX dan halamannya.
        if math.abs(x + 24) < 17 and math.abs(z - 2) < 17 then return true end
        -- area dek piano (ikut posisi dek)
        if math.abs(x - DEK.X) < 30 and z > DEK.Z - 26 and z < DEK.Z + 27 then
            return true
        end
        -- tidak ada rumput / tanaman di dekat dermaga
        if math.abs(x) < 17 and z <= -4 and z > -140 then
            return true
        end
        for _, c in ipairs(ZONA_BEBAS) do
            if (x - c[1]) ^ 2 + (z - c[2]) ^ 2 < c[3] * c[3] then
                return true
            end
        end
        for _, p in ipairs(jalan) do
            if (x - p[1]) ^ 2 + (z - p[2]) ^ 2 < 20 then
                return true
            end
        end
        return false
    end
 
    -- Cari titik tanam yang cocok. r = jari-jari ruang yang dipakai benda itu.
    local function cari(x, z, r, normalMin)
        if terlarang(x, z) then
            return nil
        end
        for _, t in ipairs(terisi) do
            local m = r + t[3]
            if (x - t[1]) ^ 2 + (z - t[2]) ^ 2 < m * m then
                return nil
            end
        end
        local hit = tanahDi(x, z)
        if hit and hit.Position.Y > 0.3 and hit.Normal.Y > (normalMin or 0.88) and hit.Material ~= Enum.Material.Sand and hit.Material ~= Enum.Material.Snow then
            table.insert(terisi, {x, z, r})
            return hit.Position
        end
        return nil
    end
 
    -- ===== POHON & TUMBUHAN =====
    local warnaMaple = {
    Color3.fromRGB(214, 98, 42),   -- jingga maple
    Color3.fromRGB(228, 142, 48),
    Color3.fromRGB(186, 58, 40),   -- merah
    Color3.fromRGB(236, 186, 72),  -- kuning ginkgo
    Color3.fromRGB(244, 150, 190), -- merah muda sakura
    Color3.fromRGB(252, 196, 214), -- sakura pucat
    Color3.fromRGB(160, 110, 214), -- ungu jacaranda
    Color3.fromRGB(120, 80, 190),
    Color3.fromRGB(244, 214, 70),  -- emas
    Color3.fromRGB(90, 190, 170),  -- hijau kebiruan
    Color3.fromRGB(230, 90, 120),  -- merah jambu tua
    }
 
    -- Batang melengkung ringan; mengembalikan titik puncak
    local function batang(dasar, tinggi, skala, kulit, tebal, miringMaks)
        local sdt = acak:NextNumber(0, math.pi * 2)
        local miring = Vector3.new(math.cos(sdt), 0, math.sin(sdt)) * acak:NextNumber(0.5, 1) * miringMaks * skala
        local titik = {}
        for s = 0, 3 do
            local f = s / 3
            titik[#titik + 1] = dasar + Vector3.new(0, -1.5 + (tinggi + 1.5) * f, 0) + miring * f * f
        end
        for s = 1, 3 do
            silinder(titik[s], titik[s + 1], tebal * skala * (1 - 0.18 * (s - 1)), kulit, Enum.Material.Wood)
        end
        return titik[4]
    end
 
    local function cabang(puncak, skala, jumlah, panjang, kulit)
        local daftar = {}
        for _ = 1, jumlah do
            local sdt = acak:NextNumber(0, math.pi * 2)
            local arah = Vector3.new(math.cos(sdt), acak:NextNumber(0.2, 0.6), math.sin(sdt)).Unit
            local mulai = puncak - Vector3.new(0, acak:NextNumber(0.5, 2.5) * skala, 0)
            local ujung = mulai + arah * panjang * skala * acak:NextNumber(0.7, 1.2)
            silinder(mulai, ujung, 0.6 * skala, kulit, Enum.Material.Wood)
            table.insert(daftar, ujung)
        end
        return daftar
    end
 
    local function gumpal(p, w, warna, bahan, tipis)
        return elips(
        Vector3.new(w, w * (tipis or acak:NextNumber(0.55, 0.7)), w * acak:NextNumber(0.8, 1)),
        CFrame.new(p) * CFrame.Angles(0, acak:NextNumber(0, math.pi), 0),
        variasi(warna, 0.03),
        bahan or Enum.Material.Fabric
        )
    end
 
    -- Pinus: batang tinggi, tajuk berlapis-lapis meruncing (elipsoid bergeser & berputar)
    local function pinus(dasar, skala)
        skala = skala * SKALA_POHON
        -- lebih tinggi dari sebelumnya, dan daun baru mulai di bagian atas batang (batang bawah dibiarkan polos)
        local tinggi = acak:NextNumber(34, 48) * skala
        silV(dasar + Vector3.new(0, tinggi / 2 - 1.5, 0), tinggi + 3, 1.3 * skala, Color3.fromRGB(88, 60, 44), Enum.Material.Wood)
        local hijau = Color3.fromRGB(acak:NextInteger(24, 38), acak:NextInteger(66, 88), acak:NextInteger(40, 54))
        local lapis = 8   -- lapisan tajuk dikurangi (hemat jumlah part)
        for i = 0, lapis - 1 do
            local f = i / (lapis - 1)
            local y = dasar.Y + tinggi * (0.42 + 0.56 * f)
            local r = (1 - f) ^ 0.9 * tinggi * 0.13 + 0.9 * skala
            local warna = variasi(hijau:Lerp(Color3.fromRGB(70, 118, 60), f * 0.45), 0.02)
            local gelap = Color3.new(warna.R * 0.75, warna.G * 0.75, warna.B * 0.75)
            local geser = Vector3.new(acak:NextNumber(-0.4, 0.4), 0, acak:NextNumber(-0.4, 0.4)) * skala
            local putar = CFrame.Angles(acak:NextNumber(-0.07, 0.07), acak:NextNumber(0, math.pi), acak:NextNumber(-0.07, 0.07))
            elips(Vector3.new(r * 2, 1.8 * skala + r * 0.2, r * 2), CFrame.new(dasar.X + geser.X, y, dasar.Z + geser.Z) * putar, warna, Enum.Material.LeafyGrass)
            elips(Vector3.new(r * 1.45, 1.3 * skala + r * 0.12, r * 1.45), CFrame.new(dasar.X, y + 0.7 * skala, dasar.Z) * putar, gelap, Enum.Material.LeafyGrass)
        end
    end

    -- Birch: batang putih ramping, tajuk kuning-hijau ringan
    local function birch(dasar, skala)
        skala = skala * SKALA_POHON
        local kulit = Color3.fromRGB(226, 222, 212)
        local puncak = batang(dasar, acak:NextNumber(10, 14) * skala, skala, kulit, 1.1, 2)
        local ujung = cabang(puncak, skala, 3, 4.5, kulit)
        local dasarW = (acak:NextNumber() < 0.5) and Color3.fromRGB(222, 176, 64) or Color3.fromRGB(150, 172, 62)
        for _, u in ipairs(ujung) do
            gumpal(u + Vector3.new(0, 1 * skala, 0), acak:NextNumber(5, 7) * skala, dasarW)
        end
        for _ = 1, 3 do
            gumpal(puncak + Vector3.new(acak:NextNumber(-1.8, 1.8) * skala, acak:NextNumber(0.5, 3) * skala, acak:NextNumber(-1.8, 1.8) * skala), acak:NextNumber(5.5, 7.5) * skala, dasarW)
        end
        -- garis hitam khas kulit birch
        for _ = 1, 4 do
            local y = dasar.Y + acak:NextNumber(1.5, 7) * skala
            tanpaFisika(buat(Vector3.new(0.5 * skala, 0.14, 0.5 * skala), CFrame.new(dasar.X, y, dasar.Z), hitamTua))
        end
    end
 
    -- Maple musim gugur
    local function maple(dasar, skala)
        skala = skala * SKALA_POHON
        local kulit = Color3.fromRGB(88, 66, 52)
        local puncak = batang(dasar, acak:NextNumber(8, 11) * skala, skala, kulit, 2.0, 1.2)
        local ujung = cabang(puncak, skala, 4, 5, kulit)
        local dasarW = warnaMaple[acak:NextInteger(1, #warnaMaple)]
        local kedua = variasi(dasarW:Lerp(Color3.new(1, 1, 1), 0.25), 0.04)   -- sedikit gumpalan lebih terang agar tajuk berlapis
        for _, u in ipairs(ujung) do
            gumpal(u + Vector3.new(0, 1.2 * skala, 0), acak:NextNumber(7, 10) * skala, (acak:NextNumber() < 0.3) and kedua or dasarW)
        end
        for _ = 1, 3 do
            gumpal(puncak + Vector3.new(acak:NextNumber(-2.5, 2.5) * skala, acak:NextNumber(1, 3.5) * skala, acak:NextNumber(-2.5, 2.5) * skala), acak:NextNumber(8, 11) * skala, (acak:NextNumber() < 0.3) and kedua or dasarW)
        end
    end
 
    -- Dedalu menangis di tepi danau
    local function dedalu(dasar, skala)
        skala = skala * SKALA_POHON
        local kulit = Color3.fromRGB(78, 62, 50)
        local puncak = batang(dasar, 7.5 * skala, skala, kulit, 1.9, 1.5)
        local hijau = Color3.fromRGB(130, 156, 70)
        for _ = 1, 4 do
            gumpal(puncak + Vector3.new(acak:NextNumber(-2.5, 2.5) * skala, acak:NextNumber(0, 2.5) * skala, acak:NextNumber(-2.5, 2.5) * skala), acak:NextNumber(8, 11) * skala, hijau)
        end
        for _ = 1, TAMBAH_JUNTAI_DEDALU and 20 or 0 do
            local sdt = acak:NextNumber(0, math.pi * 2)
            local r = acak:NextNumber(3.5, 6) * skala
            local mulai = puncak + Vector3.new(math.cos(sdt) * r, acak:NextNumber(-0.5, 1), math.sin(sdt) * r)
            local ujung = mulai + Vector3.new(acak:NextNumber(-0.5, 0.5), -acak:NextNumber(5, 8.5) * skala, acak:NextNumber(-0.5, 0.5))
            tanpaFisika(silinder(mulai, ujung, 0.16, variasi(Color3.fromRGB(128, 156, 72), 0.04), Enum.Material.Fabric))
        end
    end
 
    -- Alang-alang & ekor kucing di air dangkal
    local function alang(dasar)
        for _ = 1, acak:NextInteger(4, 6) do
            local mulai = dasar + Vector3.new(acak:NextNumber(-0.9, 0.9), -0.4, acak:NextNumber(-0.9, 0.9))
            local arah = Vector3.new(acak:NextNumber(-0.5, 0.5), 1, acak:NextNumber(-0.5, 0.5)).Unit
            local panjang = acak:NextNumber(3, 5)
            local ujung = mulai + arah * panjang
            tanpaFisika(silinder(mulai, ujung, 0.13, variasi(Color3.fromRGB(96, 120, 60), 0.04), Enum.Material.Fabric))
            if acak:NextNumber() < 0.4 then
                tanpaFisika(silinder(ujung - arah * 0.9, ujung, 0.32, Color3.fromRGB(92, 60, 40), Enum.Material.Fabric))
            end
        end
    end
 
    -- Batu besar berlumut
    local function batuBesar(pos, d)
        local g = acak:NextInteger(98, 128)
        local b = elips(
        Vector3.new(d, d * 0.65, d * 0.85),
        CFrame.new(pos + Vector3.new(0, d * 0.14, 0)) * CFrame.Angles(acak:NextNumber(-0.25, 0.25), acak:NextNumber(0, math.pi), acak:NextNumber(-0.25, 0.25)),
        Color3.fromRGB(g, g - 4, g - 8),
        Enum.Material.Slate
        )
        b.CanCollide = true
        if acak:NextNumber() < 0.6 then
            elips(Vector3.new(d * 0.7, d * 0.2, d * 0.6), CFrame.new(pos + Vector3.new(0, d * 0.14 + d * 0.26, 0)), Color3.fromRGB(70, 100, 45), Enum.Material.LeafyGrass)
        end
    end
 
    -- 1) Pinus: hutan lebat di lereng & lingkar luar, dikelompokkan oleh noise
    aman("hutan pinus", function()
        local jumlah, coba = 0, 0
        while jumlah < JUMLAH_PINUS and coba < 12000 do
            coba += 1
            local x, z = acak:NextNumber(-520, 520), acak:NextNumber(-620, 400)
            local d = math.sqrt(x * x + z * z)
            if d > 55 and math.noise(x * 0.02 + 40, z * 0.02 + 40) > -0.15 then
                local pos = cari(x, z, 11, 0.8)   -- jarak antar pinus diperlebar supaya tajuk tidak berdempetan
                if pos then
                    pinus(pos, d > 110 and acak:NextNumber(1.1, 1.5) or acak:NextNumber(0.85, 1.15))
                    jumlah += 1
                    if jumlah % 3 == 0 then
                        task.wait()
                    end
                end
            end
            if coba % 200 == 0 then
                task.wait()
            end
        end
    end)
 
    -- 2) Birch: rumpun di padang sekitar danau
    aman("birch", function()
        local jumlah, coba = 0, 0
        while jumlah < JUMLAH_BIRCH and coba < 2500 do
            coba += 1
            local x, z = acak:NextNumber(-200, 200), acak:NextNumber(-80, 180)
            local d = math.sqrt(x * x + z * z)
            if d > 34 and math.noise(x * 0.03 + 9, z * 0.03 + 3) > 0 then
                local pos = cari(x, z, 3.5, 0.9)
                if pos then
                    birch(pos, acak:NextNumber(0.9, 1.2))
                    jumlah += 1
                    if jumlah % 4 == 0 then
                        task.wait()
                    end
                end
            end
        end
    end)
 
    -- 3) Maple: sedikit warna musim gugur
    aman("maple", function()
        local jumlah, coba = 0, 0
        while jumlah < JUMLAH_MAPLE and coba < 6000 do
            coba += 1
            local x, z = acak:NextNumber(-340, 340), acak:NextNumber(-260, 300)
            if math.sqrt(x * x + z * z) > 32 then
                local pos = cari(x, z, 8, 0.9)
                if pos then
                    maple(pos, acak:NextNumber(0.95, 1.25))
                    jumlah += 1
                    if jumlah % 3 == 0 then
                        task.wait()
                    end
                end
            end
        end
    end)
 
    -- 4) Dedalu menangis di tepi danau
    aman("dedalu", function()
        for _, t in ipairs({{-36, -18}, {38, -18}, {-66, -30}, {64, -32}}) do
            for _ = 1, 8 do
                local pos = cari(t[1] + acak:NextNumber(-5, 5), t[2] + acak:NextNumber(-5, 5), 6, 0.85)
                if pos then
                    dedalu(pos, acak:NextNumber(1, 1.2))
                    break
                end
            end
            task.wait()
        end
    end)
 
    -- 5) Alang-alang di tepi danau
    aman("alang-alang", function()
        local jumlah, coba = 0, 0
        while TAMBAH_ALANG_ALANG and jumlah < JUMLAH_ALANG and coba < 600 do
            coba += 1
            local t = acak:NextNumber(0, math.pi * 2)
            local x = DANAU.x + radiusDanau(t) * 0.98 * math.cos(t)
            local z = DANAU.z + radiusDanau(t) * 0.98 * math.sin(t)
            if not (math.abs(x) < 16 and z > -135) and not (math.abs(x) < 32 and z < DANAU.z - 90) then
                local hit = tanahDi(x, z)
                if hit and hit.Position.Y > -1.3 and hit.Position.Y < 0.5 then
                    alang(hit.Position)
                    jumlah += 1
                end
            end
            if coba % 50 == 0 then
                task.wait()
            end
        end
    end)
 
    -- 6) Teratai di perairan dangkal
    aman("teratai", function()
        local jumlah, coba = 0, 0
        while jumlah < 16 and coba < 400 do
            coba += 1
            local t = acak:NextNumber(0, math.pi * 2)
            local f = acak:NextNumber(0.72, 0.9)
            local x = DANAU.x + radiusDanau(t) * f * math.cos(t)
            local z = DANAU.z + radiusDanau(t) * f * math.sin(t)
            if not (math.abs(x) < 18 and z > -135) and not (math.abs(x) < 32 and z < DANAU.z - 90) then
                local hit = tanahDi(x, z)
                if hit and hit.Position.Y < AIR - 0.4 and hit.Position.Y > -5 then
                    for _ = 1, acak:NextInteger(2, 4) do
                        local px, pz = x + acak:NextNumber(-2.5, 2.5), z + acak:NextNumber(-2.5, 2.5)
                        tanpaFisika(silV(Vector3.new(px, AIR + 0.06, pz), 0.08, acak:NextNumber(1.6, 2.6), variasi(Color3.fromRGB(64, 120, 58), 0.04), Enum.Material.Fabric))
                    end
                    if acak:NextNumber() < 0.5 then
                        local bunga = tanpaFisika(buat(Vector3.new(0.7, 0.45, 0.7), CFrame.new(x, AIR + 0.25, z), Color3.fromRGB(255, 190, 210), Enum.Material.SmoothPlastic, Enum.PartType.Ball))
                        bunga.Name = "Teratai"
                    end
                    jumlah += 1
                end
            end
        end
    end)
 
    -- 7) Batu besar berlumut (lereng, padang, tepi danau)
    aman("batu", function()
        local jumlah, coba = 0, 0
        while jumlah < JUMLAH_BATU and coba < 1500 do
            coba += 1
            local x, z = acak:NextNumber(-450, 450), acak:NextNumber(-500, 350)
            if math.sqrt(x * x + z * z) > 28 then
                local d = acak:NextNumber(2, 5)
                local pos = cari(x, z, d * 0.7, 0.7)
                if pos then
                    batuBesar(pos, d)
                    jumlah += 1
                end
            end
        end
        -- batu di tepi danau
        for _ = 1, 12 do
            local t = acak:NextNumber(0, math.pi * 2)
            local x = DANAU.x + radiusDanau(t) * 1.03 * math.cos(t)
            local z = DANAU.z + radiusDanau(t) * 1.03 * math.sin(t)
            if not (math.abs(x) < 16 and z > -135) and not (math.abs(x) < 32 and z < DANAU.z - 90) then
                local d = acak:NextNumber(1.8, 3.6)
                local pos = cari(x, z, d * 0.7, 0.6)
                if pos then
                    batuBesar(pos, d)
                end
            end
        end
    end)
 
    -- 7b) Batu & semak di tepi sungai
    aman("tepi sungai", function()
        local ok1, titik = pcall(function()
            return HttpService:JSONDecode(dunia:GetAttribute("Sungai") or "[]")
        end)
        if not ok1 then
            return
        end
        for i = 2, #titik - 1 do
            local a, b = titik[i - 1], titik[i + 1]
            local arah = Vector3.new(b[1] - a[1], 0, b[2] - a[2]).Unit
            local tegak = Vector3.new(-arah.Z, 0, arah.X)
            for _, sisi in ipairs({-1, 1}) do
                local jarak = titik[i][3] + acak:NextNumber(3, 12)
                local p = Vector3.new(titik[i][1], 0, titik[i][2]) + tegak * sisi * jarak + arah * acak:NextNumber(-4, 4)
                local hit = tanahDi(p.X, p.Z)
                if hit and hit.Position.Y > -1 and hit.Position.Y < 12 and acak:NextNumber() < 0.6 then
                    if acak:NextNumber() < 0.55 then
                        batuBesar(hit.Position, acak:NextNumber(1.5, 4))
                    else
                        for _ = 1, 3 do
                            local d = acak:NextNumber(2, 3.5)
                            elips(Vector3.new(d, d * 0.6, d * 0.85),
                            CFrame.new(hit.Position + Vector3.new(acak:NextNumber(-1.5, 1.5), d * 0.2, acak:NextNumber(-1.5, 1.5))),
                            Color3.fromRGB(acak:NextInteger(48, 80), acak:NextInteger(96, 124), acak:NextInteger(34, 50)),
                            Enum.Material.LeafyGrass)
                        end
                    end
                end
            end
            if i % 6 == 0 then
                task.wait()
            end
        end
    end)
 
    -- 8) Semak & pakis di tepi hutan
    aman("semak", function()
        local jumlah, coba = 0, 0
        while jumlah < JUMLAH_SEMAK and coba < 1500 do
            coba += 1
            local x, z = acak:NextNumber(-260, 260), acak:NextNumber(-80, 250)
            if math.sqrt(x * x + z * z) > 26 then
                local pos = cari(x, z, 3, 0.85)
                if pos then
                    for _ = 1, acak:NextInteger(2, 4) do
                        local d = acak:NextNumber(2.2, 3.8)
                        elips(
                        Vector3.new(d, d * 0.6, d * 0.85),
                        CFrame.new(pos + Vector3.new(acak:NextNumber(-1.8, 1.8), d * 0.2, acak:NextNumber(-1.8, 1.8))) * CFrame.Angles(0, acak:NextNumber(0, math.pi), 0),
                        Color3.fromRGB(acak:NextInteger(40, 66), acak:NextInteger(90, 120), acak:NextInteger(34, 52)),
                        Enum.Material.LeafyGrass
                        )
                    end
                    jumlah += 1
                end
            end
        end
    end)
 
    -- 9) Bunga liar di padang
    aman("bunga", function()
        local warnaBunga = {
        Color3.fromRGB(255, 255, 255),
        Color3.fromRGB(255, 225, 120),
        Color3.fromRGB(255, 150, 170),
        Color3.fromRGB(170, 130, 230),
        }
        local jumlah, coba = 0, 0
        while jumlah < JUMLAH_BUNGA and coba < 1500 do
            coba += 1
            local x, z = acak:NextNumber(-80, 80), acak:NextNumber(-22, 70)
            local pos = cari(x, z, 2.5, 0.9)
            if pos then
                local w = warnaBunga[acak:NextInteger(1, #warnaBunga)]
                for _ = 1, acak:NextInteger(5, 9) do
                    local d = acak:NextNumber(0.45, 0.8)
                    tanpaFisika(buat(
                    Vector3.new(d, d, d),
                    CFrame.new(pos + Vector3.new(acak:NextNumber(-2, 2), d * 0.5 + 0.4, acak:NextNumber(-2, 2))),
                    w, Enum.Material.SmoothPlastic, Enum.PartType.Ball
                    ))
                end
                jumlah += 1
            end
        end
    end)
 
    -- 10) Batang tumbang berlumut & jamur
    -- 9b) Rumpun rumput liar (dikembalikan). Tidak ditanam dekat bangunan: area terlarang() = dek, dermaga, api unggun, jalan.
    aman("rumput liar", function()
        local target = RINGAN and 170 or 330
        local jumlah, coba = 0, 0
        local hijau = {Color3.fromRGB(88, 130, 52), Color3.fromRGB(104, 146, 58), Color3.fromRGB(74, 118, 46), Color3.fromRGB(122, 158, 66)}
        while jumlah < target and coba < 4000 do
            coba += 1
            local x, z = acak:NextNumber(-220, 220), acak:NextNumber(-30, 240)
            local pos = cari(x, z, 2.2, 0.85)
            if pos then
                local warna = hijau[acak:NextInteger(1, #hijau)]
                for _ = 1, RINGAN and 5 or 8 do
                    local tinggi = acak:NextNumber(1.6, 3.2)
                    local sdt = acak:NextNumber(0, math.pi * 2)
                    local r = acak:NextNumber(0, 1.1)
                    local dasar = pos + Vector3.new(math.cos(sdt) * r, tinggi / 2 - 0.15, math.sin(sdt) * r)
                    local bilah = buat(Vector3.new(0.14, tinggi, 0.3), CFrame.new(dasar)
                        * CFrame.Angles(acak:NextNumber(-0.28, 0.28), acak:NextNumber(0, math.pi), acak:NextNumber(-0.28, 0.28)),
                        warna, Enum.Material.Grass)
                    bilah.CanCollide, bilah.CanQuery, bilah.CanTouch, bilah.CastShadow = false, false, false, false
                end
                jumlah += 1
                if jumlah % 20 == 0 then
                    task.wait()
                end
            end
        end
    end)

    
    -- 9c) Rumpun bambu: bikin suasana seperti hutan
    local warnaDaunBambu = {Color3.fromRGB(96, 142, 52), Color3.fromRGB(116, 156, 60), Color3.fromRGB(84, 128, 48)}
    local function bambu(dasar, skala)
        local jumlah = acak:NextInteger(RINGAN and 4 or 6, RINGAN and 6 or 10)
        for _ = 1, jumlah do
            local sdt = acak:NextNumber(0, math.pi * 2)
            local r = acak:NextNumber(0, 2.4)
            local pangkal = dasar + Vector3.new(math.cos(sdt) * r, -0.5, math.sin(sdt) * r)
            local tinggi = acak:NextNumber(13, 22) * skala
            local cond = Vector3.new(acak:NextNumber(-1, 1), 0, acak:NextNumber(-1, 1)) * tinggi * 0.1
            local batangW = acak:NextNumber(0, 1) < 0.25 and Color3.fromRGB(168, 164, 70) or Color3.fromRGB(100, 142, 56)
            batangW = variasi(batangW, 0.03)
            local ruas = variasi(Color3.fromRGB(70, 100, 40), 0.03)
            local tebal = acak:NextNumber(0.45, 0.7) * skala
            local titik = {}
            for s = 0, 3 do
                local f = s / 3
                titik[s + 1] = pangkal + Vector3.new(0, tinggi * f, 0) + cond * f * f
            end
            for s = 1, 3 do
                tanpaFisika(silinder(titik[s], titik[s + 1], tebal * (1 - 0.12 * (s - 1)), batangW, Enum.Material.Wood))
                if s < 3 then
                    -- buku bambu (sambungan ruas)
                    tanpaFisika(silinder(titik[s + 1] - Vector3.new(0, 0.14, 0), titik[s + 1] + Vector3.new(0, 0.14, 0), tebal * 1.35, ruas, Enum.Material.Wood))
                end
            end
            -- daun di puncak
            local puncak = titik[4]
            for _ = 1, RINGAN and 3 or 5 do
                local d = acak:NextNumber(2.4, 3.8) * skala
                tanpaFisika(elips(
                Vector3.new(d, 0.12, d * 0.2),
                CFrame.new(puncak + Vector3.new(acak:NextNumber(-1, 1), acak:NextNumber(-3, 0), acak:NextNumber(-1, 1)))
                * CFrame.Angles(acak:NextNumber(-0.4, 0.4), acak:NextNumber(0, math.pi), acak:NextNumber(-0.5, 0.5)),
                variasi(warnaDaunBambu[acak:NextInteger(1, #warnaDaunBambu)], 0.03),
                Enum.Material.Fabric
                ))
            end
        end
    end
    aman("bambu", function()
        local target = RINGAN and 22 or 42
        local jumlah, coba = 0, 0
        while jumlah < target and coba < 3000 do
            coba += 1
            local x, z = acak:NextNumber(-130, 130), acak:NextNumber(-70, 150)
            local d = math.sqrt(x * x + (z - 12) ^ 2)
            if d > 24 and d < 130 then
                local pos = cari(x, z, 3.4, 0.88)
                if pos then
                    bambu(pos, acak:NextNumber(0.9, 1.25))
                    jumlah += 1
                    task.wait()
                end
            end
            if coba % 100 == 0 then
                task.wait()
            end
        end
    end)
 
    aman("batang tumbang", function()
        local jumlah, coba = 0, 0
        while jumlah < 7 and coba < 800 do
            coba += 1
            local x, z = acak:NextNumber(-120, 120), acak:NextNumber(-40, 110)
            local pos = cari(x, z, 4, 0.92)
            if pos then
                local sdt = acak:NextNumber(0, math.pi)
                local a = pos + Vector3.new(0, 0.55, 0)
                local b = a + Vector3.new(math.cos(sdt), 0.05, math.sin(sdt)) * acak:NextNumber(4, 6.5)
                silinder(a, b, 1.2, Color3.fromRGB(86, 62, 46), Enum.Material.Wood)
                elips(Vector3.new(2.6, 0.35, 0.9), CFrame.new((a + b) / 2 + Vector3.new(0, 0.55, 0)) * CFrame.Angles(0, -sdt, 0), Color3.fromRGB(70, 104, 44), Enum.Material.LeafyGrass)
                for _ = 1, 3 do
                    local mp = a + (b - a) * acak:NextNumber(0.1, 0.9) + Vector3.new(acak:NextNumber(-0.6, 0.6), -0.3, acak:NextNumber(-0.6, 0.6))
                    tanpaFisika(silV(mp + Vector3.new(0, 0.3, 0), 0.6, 0.18, Color3.fromRGB(230, 222, 205), Enum.Material.SmoothPlastic))
                    elips(Vector3.new(0.7, 0.35, 0.7), CFrame.new(mp + Vector3.new(0, 0.65, 0)), Color3.fromRGB(196, 62, 48), Enum.Material.SmoothPlastic)
                end
                jumlah += 1
            end
        end
    end)
 
    -- ===== PARTIKEL: kunang-kunang, daun gugur, kabut danau =====
    local function areaPartikel(nama, pos, ukuran)
        local area = Instance.new("Part")
        area.Name = nama
        area.Size = ukuran
        area.Position = pos
        area.Anchored = true
        area.CanCollide = false
        area.CanQuery = false
        area.CanTouch = false
        area.Transparency = 1
        area.Parent = dunia
        return area
    end
 
    aman("partikel", function()
        -- kunang-kunang (jumlahnya diatur client sesuai suasana)
        local area = areaPartikel("AreaKunangKunang", Vector3.new(0, 6, 0), Vector3.new(150, 10, 100))
        local kk = Instance.new("ParticleEmitter")
        kk.Rate = RINGAN and 14 or 24
        kk.Lifetime = NumberRange.new(5, 9)
        kk.Speed = NumberRange.new(0.3, 1.2)
        kk.SpreadAngle = Vector2.new(180, 180)
        kk.Size = NumberSequence.new(0.2)
        kk.Color = ColorSequence.new(Color3.fromRGB(255, 225, 120))
        kk.LightEmission = 1
        kk.LightInfluence = 0
        kk.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 1),
        NumberSequenceKeypoint.new(0.2, 0.2),
        NumberSequenceKeypoint.new(0.8, 0.2),
        NumberSequenceKeypoint.new(1, 1),
        })
        pcall(function()
            kk.Shape = Enum.ParticleEmitterShape.Box
            kk.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
        end)
        kk:SetAttribute("RateDasar", kk.Rate)
        CollectionService:AddTag(kk, "Kunang")
        kk.Parent = area
 
        -- daun jatuh pelan
        local atasDaun = areaPartikel("DaunJatuh", Vector3.new(0, 24, 10), Vector3.new(100, 2, 80))
        local dj = Instance.new("ParticleEmitter")
        dj.Rate = RINGAN and 4 or 8
        dj.Lifetime = NumberRange.new(8, 12)
        dj.Speed = NumberRange.new(1, 3)
        dj.EmissionDirection = Enum.NormalId.Bottom
        dj.SpreadAngle = Vector2.new(25, 25)
        dj.Acceleration = Vector3.new(2, -1.5, 1)
        dj.Rotation = NumberRange.new(0, 360)
        dj.RotSpeed = NumberRange.new(-80, 80)
        dj.Size = NumberSequence.new(0.5)
        dj.Color = ColorSequence.new(Color3.fromRGB(226, 150, 60))
        dj.LightInfluence = 0.6
        dj.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 1),
        NumberSequenceKeypoint.new(0.1, 0),
        NumberSequenceKeypoint.new(0.9, 0),
        NumberSequenceKeypoint.new(1, 1),
        })
        dj.Parent = atasDaun
 
        -- kabut tipis di permukaan danau
        local akabut = areaPartikel("KabutDanau", Vector3.new(0, 0.5, -166), Vector3.new(200, 1, 200))
        local kb = Instance.new("ParticleEmitter")
        kb.Texture = "rbxasset://textures/particles/smoke_main.dds"
        kb.Rate = RINGAN and 2 or 4
        kb.Lifetime = NumberRange.new(14, 20)
        kb.Speed = NumberRange.new(0.5, 1.5)
        kb.EmissionDirection = Enum.NormalId.Top
        kb.SpreadAngle = Vector2.new(10, 180)
        kb.Rotation = NumberRange.new(0, 360)
        kb.RotSpeed = NumberRange.new(-4, 4)
        kb.Size = NumberSequence.new(28, 40)
        kb.Color = ColorSequence.new(Color3.fromRGB(235, 232, 238))
        kb.LightInfluence = 1
        kb.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 1),
        NumberSequenceKeypoint.new(0.25, 0.84),
        NumberSequenceKeypoint.new(0.75, 0.84),
        NumberSequenceKeypoint.new(1, 1),
        })
        pcall(function()
            kb.Shape = Enum.ParticleEmitterShape.Box
            kb.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
        end)
        kb:SetAttribute("RateDasar", kb.Rate)
        CollectionService:AddTag(kb, "Kabut")
        kb.Parent = akabut
    end)
 
end
 
local ok, err = pcall(bangunAlam)
if not ok then
    warn("Gagal menanam alam pada langkah '" .. langkah .. "':", err)
end

