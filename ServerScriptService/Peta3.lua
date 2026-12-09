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
    
    -- ===== AIR TERJUN di ujung danau (menghadap pemain piano) =====
    aman("air terjun", function()
        local ZA = AIR_TERJUN_Z
        local yAtas = 36      -- mulut goa
        local yTeras = 16     -- kolam di teras
        local function urut(...)
            local t = {...}
            local k = {}
            for i = 1, #t, 2 do
                table.insert(k, NumberSequenceKeypoint.new(t[i], t[i + 1]))
            end
            return NumberSequence.new(k)
        end
        local warnaAir = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(208, 247, 255)),
        ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 255, 255)),
        ColorSequenceKeypoint.new(0.4, Color3.fromRGB(163, 187, 202)),
        ColorSequenceKeypoint.new(0.75, Color3.fromRGB(214, 229, 248)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 255, 255)),
        })
        local biruPutih = ColorSequence.new(Color3.fromRGB(189, 246, 255), Color3.new(1, 1, 1))
        
        local function kotak(nama, ukuran, pos)
            local p = Instance.new("Part")
            p.Name = nama
            p.Size = ukuran
            p.Position = pos
            p.Anchored = true
            p.CanCollide = false
            p.CanQuery = false
            p.CanTouch = false
            p.Transparency = 1
            p.Parent = dunia
            return p
        end
        
        local induk = kotak("AirTerjun", Vector3.new(1, 1, 1), Vector3.new(0, 18, ZA))
        
        -- Air dibuat dari banyak aliran tipis yang saling menumpuk, bukan lembaran lebar:
        --   * ujung atas & bawah memudar lembut (tidak ada garis potong keras di bibir tebing)
        --   * aliran lebih rapat di tengah, jarang di pinggir (tepi tidak berbentuk persegi)
        --   * tidak ada lagi lengkungan tipis "rembesan" di sisi yang tampak seperti garis aneh
        local function pudar(redup)
            return urut(0, 1, 0.06, 0.5 + redup * 0.5, 0.2, 0.16 + redup, 0.75, 0.12 + redup, 0.93, 0.55 + redup * 0.5, 1, 1)
        end
        
        local function tirai(dari, ke, lebarAtas, lebarBawah, kecepatan, ulang, z0, redup)
            local a0 = Instance.new("Attachment")
            local a1 = Instance.new("Attachment")
            a0.Parent = induk
            a1.Parent = induk
            -- sumbu X attachment menentukan arah lengkungan
            a0.WorldCFrame = CFrame.fromMatrix(dari, Vector3.zAxis, Vector3.yAxis)
            a1.WorldCFrame = CFrame.fromMatrix(ke, -Vector3.yAxis, Vector3.zAxis)
            local tinggi = dari.Y - ke.Y
            local b = Instance.new("Beam")
            b.Attachment0 = a0
            b.Attachment1 = a1
            b.CurveSize0 = tinggi * acak:NextNumber(0.18, 0.3)
            b.CurveSize1 = tinggi * acak:NextNumber(0.45, 0.62)
            b.Width0 = lebarAtas
            b.Width1 = lebarBawah
            b.Segments = 16
            b.FaceCamera = true
            b.Texture = "rbxassetid://16808804567"
            b.TextureMode = Enum.TextureMode.Stretch
            b.TextureLength = ulang
            b.TextureSpeed = kecepatan
            b.ZOffset = z0
            b.Color = warnaAir
            b.Transparency = pudar(redup or 0)
            b.LightEmission = 0.25
            b.LightInfluence = 0.7
            b.Parent = induk
        end
        
        -- sebaran miring ke tengah (jumlah dua angka acak): aliran paling rapat di tengah
        local function sebar(setengah)
            return setengah * (acak:NextNumber() + acak:NextNumber() - 1)
        end
        
        local function tingkat(yDari, zDari, yKe, zKe, setengah, jumlah)
            -- tiga lembar dasar yang samar, hanya di tengah, supaya tidak ada celah bolong
            for k = -1, 1 do
                local x = k * setengah * 0.4
                tirai(Vector3.new(x, yDari - 0.2, zDari - 0.5), Vector3.new(x * 1.08, yKe, zKe - 1),
                setengah * 0.55, setengah * 0.7, acak:NextNumber(0.7, 0.9), 1.3, -1, 0.35)
            end
            -- aliran-aliran air: lebar, kecepatan, awal & akhirnya berbeda-beda
            for k = 1, jumlah do
                local x = sebar(setengah)
                local tengah = 1 - math.abs(x) / setengah       -- 1 di tengah, 0 di pinggir
                local w = acak:NextNumber(1.6, 3.2) + tengah * acak:NextNumber(0.5, 3)
                tirai(Vector3.new(x, yDari + acak:NextNumber(-0.6, 0.3), zDari + acak:NextNumber(-1.2, 1.2)),
                Vector3.new(x * 1.12 + acak:NextNumber(-1.2, 1.2), yKe + acak:NextNumber(0, 1.2), zKe + acak:NextNumber(-1, 2)),
                w, w * acak:NextNumber(1.25, 1.7), acak:NextNumber(1.0, 1.8), acak:NextNumber(1.2, 2.2), k % 3 - 1,
                (1 - tengah) * 0.3 + acak:NextNumber(0, 0.08))
            end
        end
        tingkat(yAtas, ZA - 23, yTeras, ZA - 13, 14, 16)      -- dari goa ke teras
        tingkat(yTeras, ZA - 1, AIR, ZA + 7, 21, 26)          -- dari teras ke danau
        
        local function emitor(part, tekstur, d)
            local e = Instance.new("ParticleEmitter")
            e.Texture = tekstur
            e.Color = biruPutih
            e.LightEmission = 0.4
            e.LightInfluence = 0.3
            for k, v in pairs(d) do
                e[k] = v
            end
            e.Parent = part
            return e
        end
        
        -- buih yang ikut jatuh (dua tingkat)
        for _, t in ipairs({{yAtas, ZA - 23, 0.95, 28}, {yTeras, ZA - 1, 0.9, 42}}) do
            local sumber = kotak("SumberAir", Vector3.new(t[4], 0.5, 0.5), Vector3.new(0, t[1], t[2]))
            emitor(sumber, "rbxassetid://16808075391", {
            Rate = RINGAN and 38 or 65, Lifetime = NumberRange.new(t[3], t[3] + 0.15), Speed = NumberRange.new(5, 7),
            EmissionDirection = Enum.NormalId.Back, SpreadAngle = Vector2.new(5, 5), Acceleration = Vector3.new(0, -35, 0),
            Rotation = NumberRange.new(-45, 45), RotSpeed = NumberRange.new(-40, 40), ZOffset = 1,
            Size = urut(0, 1.2, 1, 4), Transparency = urut(0, 1, 0.15, 0.4, 0.7, 0.65, 1, 1),
            })
        end
        local teras = kotak("PercikanTeras", Vector3.new(28, 0.4, 4), Vector3.new(0, yTeras + 0.3, ZA - 12))
        emitor(teras, "rbxassetid://16830667309", {
        Rate = RINGAN and 14 or 24, Lifetime = NumberRange.new(1.2, 2), Speed = NumberRange.new(3, 6), Drag = 1,
        SpreadAngle = Vector2.new(45, 45), Rotation = NumberRange.new(-180, 180),
        Size = urut(0, 3, 1, 7), Transparency = urut(0, 1, 0.2, 0.7, 1, 1),
        })
        
        -- dasar: percikan, riak buih, kabut
        local kaki = kotak("KabutAirTerjun", Vector3.new(44, 0.4, 5), Vector3.new(0, AIR + 0.3, ZA + 7.5))
        emitor(kaki, "rbxassetid://16829556885", {
        Rate = RINGAN and 60 or 100, Lifetime = NumberRange.new(0.3, 0.5), Speed = NumberRange.new(14, 26),
        SpreadAngle = Vector2.new(50, 50), Acceleration = Vector3.new(0, -40, 0),
        Rotation = NumberRange.new(-45, 45), Size = urut(0, 1.8, 1, 5.5), Transparency = urut(0, 1, 0.5, 0.18, 1, 1),
        })
        emitor(kaki, "rbxassetid://17082061238", {
        Rate = RINGAN and 30 or 50, Lifetime = NumberRange.new(0.2, 0.6), Speed = NumberRange.new(14, 24),
        SpreadAngle = Vector2.new(50, 50), Acceleration = Vector3.new(0, -40, 0),
        Size = urut(0, 1.8, 1, 8), Transparency = urut(0, 1, 0.1, 0.06, 0.45, 0.06, 1, 1),
        })
        emitor(kaki, "rbxassetid://16811365086", {
        Rate = RINGAN and 18 or 30, Lifetime = NumberRange.new(0.8, 1.3), Speed = NumberRange.new(0.01, 0.02),
        Orientation = Enum.ParticleOrientation.VelocityPerpendicular, Rotation = NumberRange.new(0, 360),
        Size = urut(0, 5, 1, 16), Transparency = urut(0, 1, 0.15, 0.15, 0.65, 0.2, 1, 1),
        })
        emitor(kaki, "rbxassetid://16830667309", {
        Rate = RINGAN and 14 or 24, Lifetime = NumberRange.new(3, 4), Speed = NumberRange.new(3, 7), Drag = 1,
        SpreadAngle = Vector2.new(40, 40), Rotation = NumberRange.new(-180, 180), RotSpeed = NumberRange.new(-10, 10),
        Size = urut(0, 7, 1, 14), Transparency = urut(0, 1, 0.2, 0.75, 1, 1),
        })
        
        local cahaya = Instance.new("PointLight")
        cahaya.Color = Color3.fromRGB(170, 210, 240)
        cahaya.Range = 55
        cahaya.Brightness = 0.8
        cahaya.Shadows = false
        cahaya.Parent = kaki
        
        -- cahaya kebiruan & uap dari dalam goa (sumber air)
        local dalam = kotak("SumberGoa", Vector3.new(24, 0.4, 16), Vector3.new(0, 36.5, ZA - 40))
        local sinarGoa = Instance.new("PointLight")
        sinarGoa.Color = Color3.fromRGB(120, 200, 225)
        sinarGoa.Range = 22
        sinarGoa.Brightness = 0.9
        sinarGoa.Shadows = false
        sinarGoa.Parent = dalam
        emitor(dalam, "rbxassetid://16830667309", {
        Rate = RINGAN and 3 or 6, Lifetime = NumberRange.new(2.5, 3.5), Speed = NumberRange.new(0.5, 1.5),
        Size = urut(0, 3, 1, 6), Transparency = urut(0, 1, 0.3, 0.85, 1, 1),
        })
        
        -- tumbuhan menjuntai di dinding jurang: rumpun daun kecil pipih (bukan bola)
        local jumlah, coba = 0, 0
        local target = RINGAN and 60 or 110
        while jumlah < target and coba < 1200 do
            coba += 1
            local asal = Vector3.new(acak:NextNumber(-18, 18), acak:NextNumber(4, 70), ZA + 8)
            local arahSinar = Vector3.new(acak:NextNumber(-1, 1), acak:NextNumber(-0.2, 0.35), acak:NextNumber(-1, 0.2)).Unit
            local hit = workspace:Raycast(asal, arahSinar * 90, rp)
            -- jangan menutupi mulut goa & jalur air
            if hit and not (math.abs(hit.Position.X) < 26 and hit.Position.Y < 56) then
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
