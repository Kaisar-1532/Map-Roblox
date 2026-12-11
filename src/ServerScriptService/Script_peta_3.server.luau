-- BAGIAN 3 dari 3 (ScriptServer_Peta3): taruh di ServerScriptService, di samping Peta1, Peta2, Peta3, Alam.
-- Isi bagian ini: jalan setapak (melingkari api unggun + ke dek piano), api unggun, air terjun, lalu menandai peta SIAP untuk ScriptServer_Alam.
-- Menunggu bagian sebelumnya selesai, jadi urutan penempatan tidak penting.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local InsertService = game:GetService("InsertService")
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local terrain = workspace.Terrain
 
-- tunggu bagian sebelumnya
local dunia
local mulaiTunggu = os.clock()
repeat
task.wait(0.5)
local d = workspace:FindFirstChild("Pemandangan")
if d and d:GetAttribute("Bagian2") then
    dunia = d
elseif d and os.clock() - mulaiTunggu > 120 then
    warn("[Peta] bagian sebelumnya (Bagian2) tidak selesai dalam 120 detik; lanjut tanpa menunggu. Pastikan semua script Peta1, Peta2, Peta3 terpasang.")
    dunia = d
end
until dunia
 
-- ===== PENGATURAN =====
local TINGGI_DUDUK_KAYU = 1.45      -- tinggi duduk batang kayu api unggun (kecilkan bila masih melayang)
-- dibaca dari Bagian 1
local RINGAN = dunia:GetAttribute("Ringan") ~= false
local ATAS_PANGGUNG = dunia:GetAttribute("AtasPanggung") or 1.6
local AIR_TERJUN_Z = dunia:GetAttribute("AirTerjunZ") or -288
local PIANO_POS = dunia:GetAttribute("PianoPos") or Vector3.new(0, 0, 47)
local DEK_POS = dunia:GetAttribute("DekPos") or Vector3.new(0, 0, 50)
local SPAWN_POS = dunia:GetAttribute("SpawnPos") or Vector3.new(0, 0.5, 12)
local API_X, API_Z = 30, 24             -- tengah api unggun (harus sama dengan Peta1)
local R_CINCIN = 9.8                    -- jari-jari setapak yang melingkari api unggun (harus sama dengan Peta1)
local JALAN_PENGHUBUNG = false          -- setapak lurus dek->api unggun & halaman->dek (panah/segitiga). false = dihapus. HARUS SAMA dengan Peta1
local CINCIN_API = true                 -- cincin batu di sekeliling api unggun. false = dihapus juga. HARUS SAMA dengan Peta1
-- ======================
 
local langkah = "mulai"
local function aman(nama, f)
    langkah = nama
    local ok, err = pcall(f)
    if not ok then
        warn("[Peta3] gagal di '" .. nama .. "': " .. tostring(err))
    end
end
 
local jalan = {}   -- titik jalan setapak {x, z}
 
local function bangunDunia()
    langkah = "persiapan"
    local acak = Random.new(13)
    local AT = ATAS_PANGGUNG
 
    local function buat(ukuran, cf, warna, bahan, bentuk)
        local p = Instance.new("Part")
        p.Shape = bentuk or Enum.PartType.Block
        p.Size = ukuran
        p.CFrame = cf
        p.Color = warna
        p.Material = bahan or Enum.Material.SmoothPlastic
        p.Anchored = true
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
 
    -- Bola gepeng (elipsoid) untuk batu, semak, dll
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
 
    -- danau (sama dengan Bagian 1)
    local DANAU = {x = 0, z = -166, rx = 150, rz = 150} -- rx = jari-jari rata-rata danau. HARUS SAMA di Peta1/2/3 & Alam
    local AIR = -1.5
 
    local function faktorDanau(x, z)
        local dd = math.sqrt(((x - DANAU.x) / DANAU.rx) ^ 2 + ((z - DANAU.z) / DANAU.rz) ^ 2)
        return 1 - halus((dd - 0.75) / 0.35), dd
    end
 
    local rp = RaycastParams.new()
    rp.FilterType = Enum.RaycastFilterType.Include
    rp.FilterDescendantsInstances = {terrain}
    rp.IgnoreWater = true
 
    local function tanahDi(x, z)
        return workspace:Raycast(Vector3.new(x, 300, z), Vector3.new(0, -400, 0), rp)
    end
 
    local function diTanah(x, z)
        local r = tanahDi(x, z)
        if r then
            return r.Position
        end
        return nil
    end
 
    local kayuGelap = Color3.fromRGB(70, 48, 36)
    local kayuTua = Color3.fromRGB(104, 72, 48)
    local batuTua = Color3.fromRGB(128, 124, 118)
    local hitamTua = Color3.fromRGB(28, 24, 24)
 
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
 
    -- Kedipan lampu dikerjakan di client (LocalScript_Suasana) lewat tag
    local function lampuKedip(cahaya, dasar)
        cahaya:SetAttribute("Dasar", dasar)
        CollectionService:AddTag(cahaya, "LampuKedip")
    end
 
    -- ===== JALAN SETAPAK BATU =====
    local function buatJalan(titik)
        for s = 1, #titik - 1 do
            local a, b = titik[s], titik[s + 1]
            local dx, dz = b[1] - a[1], b[2] - a[2]
            local pj = math.max(math.sqrt(dx * dx + dz * dz), 0.001)
            local n = math.max(1, math.floor(pj / 2.5))
            for k = 0, n - 1 do
                local f = k / n
                local x = lerp(a[1], b[1], f)
                local z = lerp(a[2], b[2], f)
                local goyang = 0
                x += (-dz / pj) * goyang + acak:NextNumber(-0.15, 0.15)
                z += (dx / pj) * goyang + acak:NextNumber(-0.15, 0.15)
                local pos = diTanah(x, z)
                if pos and pos.Y > 0.1 then
                    table.insert(jalan, {x, z})
                    local g = acak:NextInteger(104, 140)
                    local d = acak:NextNumber(1.9, 2.7)
                    elips(
                    Vector3.new(d, 0.3, d * acak:NextNumber(0.75, 0.95)),
                    CFrame.new(pos.X, pos.Y + 0.04, pos.Z) * CFrame.Angles(0, acak:NextNumber(0, math.pi), 0),
                    Color3.fromRGB(g, g - 3, g - 9),
                    Enum.Material.Slate
                    )
                end
            end
        end
    end
 
    aman("jalan setapak", function()
        -- titik depan tangga dek (sisi halaman) dan titik masuk cincin yang paling dekat ke dek
        local depanX, depanZ = DEK_POS.X, DEK_POS.Z - 16.5
        local arah = math.atan2(depanZ - API_Z, depanX - API_X)
        local masukX, masukZ = API_X + math.cos(arah) * R_CINCIN, API_Z + math.sin(arah) * R_CINCIN
 
        -- 1) cincin setapak yang MELINGKARI api unggun (24 batu)
        local cincin = {}
        local N = 24
        for k = 0, N do
            local a = arah + k / N * math.pi * 2
            table.insert(cincin, {API_X + math.cos(a) * R_CINCIN, API_Z + math.sin(a) * R_CINCIN})
        end
        if CINCIN_API then
            buatJalan(cincin)
        end
 
        -- 2) dari tangga dek ke cincin api unggun
        if JALAN_PENGHUBUNG then
            buatJalan({{depanX, depanZ}, {masukX, masukZ}})
        end
 
        -- 3) dari halaman tengah (spawn) ke tangga dek
        if JALAN_PENGHUBUNG then
            buatJalan({{SPAWN_POS.X, SPAWN_POS.Z}, {depanX, depanZ}})
        end
    end)
 
    -- ===== API UNGGUN =====
    aman("api unggun", function()
        local pos = diTanah(30, 24)
        if not pos then
            return
        end
        local x, y, z = pos.X, pos.Y, pos.Z
        for i = 0, 8 do
            local sdt = i / 9 * math.pi * 2
            elips(Vector3.new(1.4, 1.1, 1.3), CFrame.new(x + math.cos(sdt) * 2, y + 0.4, z + math.sin(sdt) * 2), variasi(Color3.fromRGB(105, 100, 96), 0.04), Enum.Material.Slate)
        end
        local kayuBakar = Color3.fromRGB(70, 46, 32)
        tanpaFisika(buat(Vector3.new(3, 0.6, 0.6), CFrame.new(x, y + 0.4, z) * CFrame.Angles(0, 0.5, 0), kayuBakar, Enum.Material.Wood, Enum.PartType.Cylinder))
        tanpaFisika(buat(Vector3.new(3, 0.6, 0.6), CFrame.new(x, y + 0.7, z) * CFrame.Angles(0, -0.7, 0), kayuBakar, Enum.Material.Wood, Enum.PartType.Cylinder))
        tanpaFisika(buat(Vector3.new(3, 0.6, 0.6), CFrame.new(x, y + 1.0, z) * CFrame.Angles(0, 1.6, 0), kayuBakar, Enum.Material.Wood, Enum.PartType.Cylinder))
 
        local api = Instance.new("Part")
        api.Name = "TitikApi"
        api.Size = Vector3.new(1, 1, 1)
        api.Position = Vector3.new(x, y + 1, z)
        api.Anchored = true
        api.CanCollide = false
        api.Transparency = 1
        api.Parent = dunia
        local f = Instance.new("Fire")
        f.Size = 6
        f.Heat = 8
        f.Color = Color3.fromRGB(255, 150, 60)
        f.SecondaryColor = Color3.fromRGB(255, 80, 30)
        f.Parent = api
        local cahaya = Instance.new("PointLight")
        cahaya.Color = Color3.fromRGB(255, 150, 80)
        cahaya.Range = 30
        cahaya.Brightness = 2.2
        cahaya.Shadows = false
        cahaya.Parent = api
        lampuKedip(cahaya, 2.2)
 
        local asap = Instance.new("Smoke")
        asap.Size = 3
        asap.Opacity = 0.12
        asap.RiseVelocity = 3
        asap.Color = Color3.fromRGB(120, 112, 108)
        asap.Parent = api
 
        local bara = Instance.new("ParticleEmitter")
        bara.Rate = 6
        bara.Lifetime = NumberRange.new(1.5, 3)
        bara.Speed = NumberRange.new(3, 7)
        bara.SpreadAngle = Vector2.new(25, 25)
        bara.EmissionDirection = Enum.NormalId.Top
        bara.Acceleration = Vector3.new(0.5, 1, 0)
        bara.Size = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.18), NumberSequenceKeypoint.new(1, 0)})
        bara.Color = ColorSequence.new(Color3.fromRGB(255, 170, 70), Color3.fromRGB(255, 80, 30))
        bara.LightEmission = 1
        bara.LightInfluence = 0
        bara.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1)})
        bara.Parent = api
 
        -- batang kayu untuk duduk, melingkar
        for i = 0, 3 do
            local sdt = i / 4 * math.pi * 2 + 0.4
            local px, pz = x + math.cos(sdt) * 6.2, z + math.sin(sdt) * 6.2
            local alas = diTanah(px, pz)
            local py = alas and alas.Y or y
            local rotLog = CFrame.new(px, py, pz) * CFrame.Angles(0, -sdt + math.pi / 2, 0)
            local balok = buat(
            Vector3.new(5, 1.4, 1.4),
            rotLog * CFrame.new(0, TINGGI_DUDUK_KAYU - 0.75, 0),
            variasi(Color3.fromRGB(96, 66, 46), 0.03),
            Enum.Material.Wood,
            Enum.PartType.Cylinder
            )
            balok.CanCollide = true
            -- permukaan duduk rata di atas batang, menghadap api
            local dudukan = Instance.new("Seat")
            dudukan.Name = "KursiApiUnggun"
            dudukan.Size = Vector3.new(4.6, 0.2, 1.1)
            dudukan.CFrame = rotLog * CFrame.new(0, TINGGI_DUDUK_KAYU - 0.1, 0)
            dudukan.Color = Color3.fromRGB(150, 108, 72)
            dudukan.Material = Enum.Material.Wood
            dudukan.TopSurface = Enum.SurfaceType.Smooth
            dudukan.BottomSurface = Enum.SurfaceType.Smooth
            dudukan.Anchored = true
            dudukan.Parent = dunia
        end
    end)
 
    -- (Bangunan Toko Pancing dihapus: pembelian lewat tombol Toko di layar)

    -- ===== AIR TERJUN (dua tingkat) =====
    -- Tingkat 1: bibir lantai goa -> telaga teras. Tingkat 2: bibir teras -> danau di kaki tebing.
    -- Bentuk air MENGIKUTI permukaan tanah yang sebenarnya (diukur dengan raycast per kolom), jadi tidak ada
    -- bilah yang melayang / terbenam di batu. Gerak air & kabut = ParticleEmitter (dihitung di client, ringan).
    aman("air terjun", function()
        local tz = AIR_TERJUN_Z
        local Koleksi = game:GetService("CollectionService")
        local ASAP = "rbxasset://textures/particles/smoke_main.dds"

        local folder = Instance.new("Folder")
        folder.Name = "AirTerjun"
        folder.Parent = dunia

        local function dudukan(pos, ukuran)
            local p = Instance.new("Part")
            p.Size, p.CFrame, p.Transparency = ukuran or Vector3.new(0.2, 0.2, 0.2), CFrame.new(pos), 1
            p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
            p.Parent = folder
            return p
        end

        -- untai air: Beam parabola. Guratan turunnya dianimasikan client (tag "UntaiAir"),
        -- jadi tetap terlihat mengalir walau grafik paling rendah.
        local function untai(induk, awal, jauh, turun, w0, w1, warna, dasar, amp, ulang, tekstur)
            local akhir = awal + Vector3.new(0, -turun, jauh)
            local function titik(pos, kanan)
                local at = Instance.new("Attachment")
                at.CFrame = CFrame.fromMatrix(pos - induk.Position, kanan, kanan:Cross(Vector3.xAxis).Unit)
                at.Parent = induk
                return at
            end
            local arah = Vector3.new(0, -turun * 2 / 3, jauh / 3)
            local b = Instance.new("Beam")
            b.Attachment0 = titik(awal, Vector3.zAxis)
            b.Attachment1 = titik(akhir, arah.Unit)
            b.CurveSize0, b.CurveSize1 = jauh / 3, arah.Magnitude
            b.Segments, b.FaceCamera = 20, true
            b.Width0, b.Width1 = w0, w1
            b.Color = ColorSequence.new(warna)
            b.Transparency = NumberSequence.new(dasar + amp / 2)
            b.LightInfluence, b.LightEmission = 0.8, 0.18
            if tekstur then
                b.Texture, b.TextureMode = ASAP, Enum.TextureMode.Static
                b.TextureLength, b.TextureSpeed = acak:NextNumber(3, 6), acak:NextNumber(1.8, 3)
            end
            b:SetAttribute("Dasar", dasar)
            b:SetAttribute("Amp", amp)
            b:SetAttribute("Ulang", ulang)
            b:SetAttribute("Fase", acak:NextNumber())
            b:SetAttribute("Laju", acak:NextNumber(0.75, 1.05))
            b.Parent = induk
            Koleksi:AddTag(b, "UntaiAir")
        end

        local BIRU = Color3.fromRGB(140, 185, 198)
        local PUTIH = Color3.fromRGB(236, 244, 246)

        local function airTerjun(z, yAtas, yBawah, lebar, cx)
            cx = cx or 0
            local turun, jauh = yAtas - yBawah, 9
            local induk = dudukan(Vector3.new(cx, (yAtas + yBawah) / 2, z + jauh / 2))
            -- 1) badan air tipis (batu masih samar terlihat)
            local n = math.floor(lebar / 2.2)
            for i = 0, n do
                local x = cx - lebar / 2 + i * lebar / n + acak:NextNumber(-0.8, 0.8)
                untai(induk, Vector3.new(x, yAtas, z), jauh + acak:NextNumber(-1.5, 0.5), turun,
                    4.5, acak:NextNumber(5, 7), BIRU, 0.3, 0.25, acak:NextNumber(1.2, 2), false)
            end
            -- 2) guratan putih tak beraturan: tebal-tipis, jatuh tidak serempak
            for i = 1, math.floor(lebar * (RINGAN and 1.1 or 1.5)) do
                local x = cx + acak:NextNumber(-lebar / 2, lebar / 2)
                local tengah = 1 - math.abs(x - cx) / (lebar / 2)
                untai(induk, Vector3.new(x, yAtas + acak:NextNumber(0, 0.5), z + acak:NextNumber(-0.3, 0.8)),
                    jauh + acak:NextNumber(-1.8, 2.2), turun - acak:NextNumber(0, 1),
                    acak:NextNumber(0.25, 0.8), acak:NextNumber(0.7, 2.2), PUTIH,
                    0.3 - 0.25 * tengah, 0.7, acak:NextNumber(1.6, 3.5), false)
            end
            -- air yang benar-benar jatuh: butiran memanjang dari bibir mengikuti lengkung tirai
            local waktuJatuh = math.sqrt(2 * turun / 40)
            local bibir = dudukan(Vector3.new(cx, yAtas, z), Vector3.new(lebar, 0.4, 0.6))
            local jatuh = Instance.new("ParticleEmitter")
            jatuh.Texture, jatuh.Color = ASAP, ColorSequence.new(PUTIH)
            jatuh.EmissionDirection = Enum.NormalId.Back -- ke arah +Z (depan tebing)
            jatuh.Rate = lebar * (RINGAN and 3 or 5)
            jatuh.Lifetime = NumberRange.new(waktuJatuh)
            jatuh.Speed = NumberRange.new(jauh / waktuJatuh * 0.85, jauh / waktuJatuh * 1.1)
            jatuh.Acceleration = Vector3.new(0, -40, 0)
            jatuh.Orientation = Enum.ParticleOrientation.VelocityParallel
            jatuh.Squash = NumberSequence.new(1.2)
            jatuh.Size = NumberSequence.new(1.6, 3)
            jatuh.Transparency = NumberSequence.new(0.25, 0.55)
            jatuh.LightInfluence = 0.8
            jatuh.Parent = bibir
            -- 3) buih menggumpal di kaki (terlihat di semua grafik)
            for i = 1, math.floor(lebar / 2.2) do
                local x = cx - lebar / 2 + i * 2.2 + acak:NextNumber(-1, 1)
                untai(induk, Vector3.new(x, yBawah + acak:NextNumber(2.5, 5.5), z + jauh + acak:NextNumber(-1, 1)),
                    acak:NextNumber(1, 4), acak:NextNumber(3, 6), 2, acak:NextNumber(5, 8), PUTIH, 0.3, 0.4, 1, true)
            end
            -- 4) percikan & kabut (bertambah di grafik tinggi)
            local kaki = dudukan(Vector3.new(cx, yBawah + 0.3, z + jauh), Vector3.new(lebar + 4, 0.4, 6))
            local function partikel(laju, umur, cepat, awal, akhir, bening, gravitasi)
                local e = Instance.new("ParticleEmitter")
                e.Texture, e.Color = ASAP, ColorSequence.new(PUTIH)
                e.Rate, e.Lifetime, e.Speed = laju, NumberRange.new(umur * 0.7, umur), NumberRange.new(cepat * 0.5, cepat)
                e.SpreadAngle, e.Acceleration = Vector2.new(45, 45), Vector3.new(0, gravitasi, 0)
                e.Size = NumberSequence.new(awal, akhir)
                e.Transparency = NumberSequence.new(bening, 1)
                e.Parent = kaki
            end
            partikel(60, 0.9, 14, 0.8, 0.2, 0.1, -34)
            partikel(18, 3, 3, 4, 11, 0.65, 0.5)
        end

        -- air terjun asli tidak berupa satu lembar rata: dipecah batu jadi beberapa aliran beda lebar,
        -- bibirnya sedikit beda tinggi, dan ada celah batu di antaranya
        for _, a in ipairs({{-10.5, 9, 0}, {0.5, 6, -0.3}, {7.5, 3, 0.1}, {12.5, 4, -0.2}}) do
            airTerjun(tz - 30, 52.2 + a[3], 24, a[2], a[1])   -- tingkat 1: telaga puncak -> kolam teras
        end
        for _, a in ipairs({{-15, 9, 0}, {-3, 11, -0.2}, {9, 7, 0.1}, {17, 5, -0.3}}) do
            airTerjun(tz - 2, 24.2 + a[3], -1.5, a[2], a[1])    -- tingkat 2: kolam teras -> danau
        end

        -- permukaan air yang terlihat & mengalir (sungai goa, kolam, luapan)
        local function permukaan(y, z, lebar, panjang)
            local p = dudukan(Vector3.new(0, y, z), Vector3.new(lebar, 0.3, panjang))
            p.Color, p.Material, p.Transparency = Color3.fromRGB(96, 178, 200), Enum.Material.Glass, 0.25
            for i, petak in ipairs({6, 11}) do
                local t = Instance.new("Texture")
                t.Face = Enum.NormalId.Top
                t.Texture = ASAP
                t.StudsPerTileU, t.StudsPerTileV = petak * 0.5, petak
                t.Transparency = 0.2 + i * 0.15
                t:SetAttribute("Laju", 3 + i * 2)
                t.Parent = p
                Koleksi:AddTag(t, "AirMengalir")
            end
        end
        -- (lempeng permukaan dihapus: kolam memakai air terrain asli supaya tidak terlihat seperti kotak)

    end)

    -- ===== Tumbuhan di dinding tebing =====
    aman("tebing telaga", function()
        local ZA = AIR_TERJUN_Z
        -- tumbuhan menjuntai di dinding jurang: rumpun daun kecil pipih (bukan bola)
        local jumlah, coba = 0, 0
        local target = RINGAN and 60 or 110
        while jumlah < target and coba < 1200 do
            coba += 1
            local asal = Vector3.new(acak:NextNumber(-18, 18), acak:NextNumber(4, 70), ZA + 8)
            local arahSinar = Vector3.new(acak:NextNumber(-1, 1), acak:NextNumber(-0.2, 0.35), acak:NextNumber(-1, 0.2)).Unit
            local hit = workspace:Raycast(asal, arahSinar * 90, rp)
            -- jangan menutupi mulut goa & jalur air
            if hit and not (math.abs(hit.Position.X) < 34 and hit.Position.Y < 74) then
                local hijau = Color3.fromRGB(acak:NextInteger(54, 92), acak:NextInteger(92, 126), acak:NextInteger(34, 52))
                local pangkal = hit.Position + hit.Normal * 0.5
                for _ = 1, RINGAN and 7 or 11 do
                    local pj = acak:NextNumber(1.1, 2.4)
                    local geser = Vector3.new(acak:NextNumber(-1.8, 1.8), acak:NextNumber(-3.5, 0.8), acak:NextNumber(-0.8, 0.8))
                    elips(Vector3.new(pj * 0.45, pj, 0.18),
                    CFrame.new(pangkal + geser) * CFrame.Angles(acak:NextNumber(-0.7, 0.7), acak:NextNumber(0, 6.28), acak:NextNumber(-0.9, 0.9)),
                    variasi(hijau, 0.04), Enum.Material.Grass)
                end
                jumlah += 1
            end
        end
    end)
 
    langkah = "selesai"
end
 
local ok, err = pcall(bangunDunia)
if not ok then
    warn("Gagal membangun dunia (Bagian 3) pada langkah '" .. langkah .. "':", err)
end
 
-- Selalu dijalankan: serahkan data ke ScriptServer_Alam yang menanam pohon & tumbuhan
local sementara = workspace:FindFirstChild("LantaiSementara")
if sementara then
    sementara:Destroy()
end
pcall(function()
    dunia:SetAttribute("Jalan", HttpService:JSONEncode(jalan))
end)
dunia:SetAttribute("Ringan", RINGAN)
dunia:SetAttribute("Siap", true)

