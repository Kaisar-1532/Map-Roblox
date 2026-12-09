-- BAGIAN 1 dari 3 (ScriptServer_Peta1): taruh di ServerScriptService. Pasang juga Peta2, Peta3, Alam.
-- Isi bagian ini: pengaturan, spawn, pencahayaan, terrain, batas peta, dek piano (jauh dari dermaga), dermaga + paviliun.
-- (hapus Script peta yang lama; jangan pasang ScriptServer_Peta lama bersamaan)
-- PETA "DANAU BERKABUT": dek piano terbuka di tepi danau pegunungan, air terjun di seberang danau,
-- api unggun, kunang-kunang, hutan pinus & birch. Suasana (senja / malam / hujan / kabut pagi)
-- diatur oleh LocalScript_Suasana (tiap pemain bisa memilih sendiri).
-- Pohon & tumbuhan ditanam oleh Script KEDUA: ScriptServer_Alam (pasang keduanya di ServerScriptService).
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local InsertService = game:GetService("InsertService")
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local terrain = workspace.Terrain
 
-- ===== PENGATURAN =====
local RINGAN = true                 -- true = ringan di HP. false = lebih rimbun
local DEK_POS = Vector3.new(0, 0, 50)    -- TENGAH dek piano (X dan Z). Jauh dari dermaga; geser angkanya untuk memindahkan seluruh dek
local PIANO_LOKAL = Vector3.new(0, 0, -3)  -- posisi tuts piano di dalam dek (relatif ke tengah dek)
local PIANO_POS = DEK_POS + PIANO_LOKAL    -- titik TENGAH TUTS piano di dunia - dibaca juga oleh Peta2
local ATAS_PANGGUNG = 1.6           -- tinggi permukaan dek
local API_UNGGUN = Vector3.new(30, 0, 24)  -- tengah api unggun (harus sama dengan Peta3)
local R_CINCIN = 9.8                -- jari-jari setapak yang melingkari api unggun (harus sama dengan Peta3)
local JALAN_PENGHUBUNG = false      -- setapak lurus dek->api unggun & halaman->dek (yang membentuk panah/segitiga). false = dihapus. HARUS SAMA dengan Peta3
local CINCIN_API = true             -- cincin batu di sekeliling api unggun. false = dihapus juga. HARUS SAMA dengan Peta3
local AIR_TERJUN_Z = -288           -- letak tebing + mulut goa air terjun di ujung danau
local PUSAT_PULAU = Vector3.new(0, 0, -110)
local RADIUS_PULAU = 540            -- jari-jari pulau (stud). Besarkan = pulau lebih luas (maks sekitar 560)
local SPAWN_POS = Vector3.new(0, 0.5, 12)   -- di halaman tengah, antara dermaga dan dek piano
local PERPANJANG_DERMAGA = 40        -- tambahan panjang dermaga (stud). Paviliun di ujung ikut maju. 0 = seperti semula
local TINGGI_LENTERA = 7            -- tinggi tiang lentera di dek piano
local TINGGI_LENTERA_DERMAGA = 11   -- tinggi tiang lentera di dermaga (dulu 7)
local TINGGI_GERBANG = 20           -- tinggi tiang gerbang lampion (dulu 13)
local TINGGI_PAVILIUN = 23          -- tinggi tiang paviliun, atap ikut naik (dulu 14)
 
-- ======================
 
local langkah = "mulai"
 
-- ===== Penghubung agar pemain lain ikut mendengar =====
local event = Instance.new("RemoteEvent")
event.Name = "NadaPiano"
event.Parent = ReplicatedStorage
 
local batasKirim = {}
Players.PlayerRemoving:Connect(function(p)
    batasKirim[p] = nil
end)
 
event.OnServerEvent:Connect(function(pengirim, midi, mode)
    if typeof(midi) ~= "number" or typeof(mode) ~= "number" then
        return
    end
    local sekarang = os.clock()
    local b = batasKirim[pengirim]
    if not b or sekarang - b.t >= 1 then
        b = {t = sekarang, n = 0}
        batasKirim[pengirim] = b
    end
    b.n += 1
    if b.n > 160 then
        return
    end
    midi = math.clamp(math.floor(midi), 21, 108)
    mode = math.clamp(math.floor(mode), 1, 20)
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= pengirim then
            event:FireClient(p, midi, mode)
        end
    end
end)
 
local function aman(nama, f)
    langkah = nama
    local ok, err = pcall(f)
    if not ok then
        warn("[Peta] gagal di '" .. nama .. "': " .. tostring(err))
    end
end
 
local function bangunDunia()
    langkah = "persiapan"
    local acak = Random.new(11)
    local AT = ATAS_PANGGUNG
    
    for _, obj in ipairs(workspace:GetChildren()) do
        if obj.Name == "Baseplate" or obj:IsA("SpawnLocation") or obj.Name == "Pemandangan" or obj.Name == "LantaiSementara" then
            obj:Destroy()
        end
    end
    
    local dunia = Instance.new("Folder")
    dunia.Name = "Pemandangan"
    dunia.Parent = workspace
    
    local geserZ = 0 -- dipakai untuk menggeser bangunan ujung dermaga ke depan (semua benda dibuat lewat buat/silinder)
    local function buat(ukuran, cf, warna, bahan, bentuk)
        local p = Instance.new("Part")
        p.Shape = bentuk or Enum.PartType.Block
        p.Size = ukuran
        p.CFrame = cf + Vector3.new(0, 0, geserZ)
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
        p.CFrame = CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.pi / 2, 0) + Vector3.new(0, 0, geserZ)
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
    
    -- ===== DATA TATA LETAK =====
    -- Dek piano di (0,0). Danau membentang ke arah -Z (di depan pemain yang duduk di piano),
    -- dermaga lurus ke danau. Air terjun ada di seberang danau, api unggun di kanan, hutan di belakang.
    local H_RATA = 0.4
    -- {x, z, radius penuh, tinggi, lebar peralihan}
    local ZONA_RATA = {
    {0, 8, 50, H_RATA, 24},
    {DEK_POS.X, DEK_POS.Z, 26, H_RATA, 16},   -- tanah rata di bawah dek piano
    }
    local DANAU = {x = 0, z = -166, rx = 150, rz = 150} -- rx = jari-jari rata-rata danau. HARUS SAMA di Peta1/2/3 & Alam
    local AIR = -1.5
    
    -- tepi danau tidak bulat sempurna: ada teluk & tanjung (sisi dermaga dan air terjun tetap)
    local function radiusDanau(sdt)
        local c, s = math.cos(sdt), math.sin(sdt)
        local f = 1 + 0.34 * math.noise(c * 1.7 + 3.1, s * 1.7 + 8.4) + 0.14 * math.noise(c * 4.5 + 1.3, s * 4.5 + 6.2)
        local tetap = math.clamp((math.abs(s) - 0.8) / 0.18, 0, 1)
        return DANAU.rx * (f + (1 - f) * tetap)
    end
    
    local function faktorDanau(x, z)
        local dx, dz = x - DANAU.x, z - DANAU.z
        local dd = math.sqrt(dx * dx + dz * dz) / radiusDanau(math.atan2(dz, dx))
        return 1 - halus((dd - 0.75) / 0.35), dd
    end
    
    -- area TANPA rumput: kotak dek piano + setapak (dek -> api unggun, halaman -> dek) + cincin setapak api unggun
    local depanDek = Vector3.new(DEK_POS.X, 0, DEK_POS.Z - 16.5)
    local arahApi = math.atan2(depanDek.Z - API_UNGGUN.Z, depanDek.X - API_UNGGUN.X)
    local masukCincin = Vector3.new(API_UNGGUN.X + math.cos(arahApi) * R_CINCIN, 0, API_UNGGUN.Z + math.sin(arahApi) * R_CINCIN)
    local SEGMEN_JALAN = JALAN_PENGHUBUNG and {
    {depanDek.X, depanDek.Z, masukCincin.X, masukCincin.Z},
    {SPAWN_POS.X, SPAWN_POS.Z, depanDek.X, depanDek.Z},
    } or {}
    local function jarakKeSegmen(x, z, sg)
        local dx, dz = sg[3] - sg[1], sg[4] - sg[2]
        local t = math.clamp(((x - sg[1]) * dx + (z - sg[2]) * dz) / (dx * dx + dz * dz), 0, 1)
        local qx, qz = sg[1] + dx * t, sg[2] + dz * t
        return math.sqrt((x - qx) ^ 2 + (z - qz) ^ 2)
    end
    
    local function tanpaRumput(x, z)
        if math.abs(x - DEK_POS.X) < 21 and z > DEK_POS.Z - 18 and z < DEK_POS.Z + 20 then
            return true
        end
        for _, sg in ipairs(SEGMEN_JALAN) do
            if jarakKeSegmen(x, z, sg) < 4 then
                return true
            end
        end
        local rc = math.sqrt((x - API_UNGGUN.X) ^ 2 + (z - API_UNGGUN.Z) ^ 2)
        return CINCIN_API and rc > R_CINCIN - 3.5 and rc < R_CINCIN + 3.5
    end
    
    -- ===== SPAWN + LANTAI SEMENTARA =====
    langkah = "spawn"
    local lantaiSementara = Instance.new("Part")
    lantaiSementara.Name = "LantaiSementara"
    lantaiSementara.Size = Vector3.new(160, 1, 160)
    lantaiSementara.Position = Vector3.new(0, -0.5, 0)
    lantaiSementara.Anchored = true
    lantaiSementara.Transparency = 1
    lantaiSementara.Parent = workspace
    
    local spawnPoint = Instance.new("SpawnLocation")
    spawnPoint.Name = "TitikSpawn"
    spawnPoint.Size = Vector3.new(6, 0.2, 6)
    spawnPoint.Position = SPAWN_POS + Vector3.new(0, 0.1, 0)
    spawnPoint.Anchored = true
    spawnPoint.Neutral = true
    spawnPoint.Duration = 0
    spawnPoint.Transparency = 1
    spawnPoint.CanCollide = false
    spawnPoint.Parent = workspace
    
    local function keSpawn(char)
        task.spawn(function()
            local hrp = char:WaitForChild("HumanoidRootPart", 10)
            if hrp and char.Parent and spawnPoint.Parent then
                char:PivotTo(spawnPoint.CFrame * CFrame.new(0, 3.5, 0))
            end
        end)
    end
    
    local function aturPemain(p)
        p.RespawnLocation = spawnPoint
        p.CharacterAdded:Connect(keSpawn)
        if p.Character then
            keSpawn(p.Character)
        end
    end
    
    Players.PlayerAdded:Connect(aturPemain)
    for _, p in ipairs(Players:GetPlayers()) do
        aturPemain(p)
    end
    
    -- ===== SUASANA AWAL (senja). Pilihan suasana lain ada di LocalScript_Suasana =====
    aman("pencahayaan", function()
        for _, k in ipairs(Lighting:GetChildren()) do
            if k:IsA("Sky") or k:IsA("Atmosphere") or k:IsA("PostEffect") then
                k:Destroy()
            end
        end
        
        Lighting.GeographicLatitude = 20
        Lighting.ClockTime = 17.6
        Lighting.Brightness = 3
        Lighting.Ambient = Color3.fromRGB(80, 62, 72)
        Lighting.OutdoorAmbient = Color3.fromRGB(120, 95, 100)
        Lighting.ColorShift_Top = Color3.fromRGB(255, 175, 110)
        Lighting.ColorShift_Bottom = Color3.fromRGB(120, 95, 140)
        Lighting.EnvironmentDiffuseScale = 0.8
        Lighting.EnvironmentSpecularScale = 0.7
        Lighting.GlobalShadows = true
        Lighting.ExposureCompensation = 0.1
        
        local langit = Instance.new("Sky")
        langit.SunAngularSize = 16
        langit.MoonAngularSize = 12
        langit.StarCount = 3000
        langit.Parent = Lighting
        
        local atm = Instance.new("Atmosphere")
        atm.Density = 0.32
        atm.Offset = 0.25
        atm.Color = Color3.fromRGB(255, 200, 160)
        atm.Decay = Color3.fromRGB(255, 140, 90)
        atm.Glare = 0.6
        atm.Haze = 2.2
        atm.Parent = Lighting
        
        local bloom = Instance.new("BloomEffect")
        bloom.Intensity = 0.6
        bloom.Size = 32
        bloom.Threshold = 1.05
        bloom.Parent = Lighting
        
        local warnaLayar = Instance.new("ColorCorrectionEffect")
        warnaLayar.Brightness = 0.02
        warnaLayar.Contrast = 0.1
        warnaLayar.Saturation = 0.2
        warnaLayar.TintColor = Color3.fromRGB(255, 236, 222)
        warnaLayar.Parent = Lighting
        
        if not RINGAN then
            local sinar = Instance.new("SunRaysEffect")
            sinar.Intensity = 0.2
            sinar.Spread = 0.8
            sinar.Parent = Lighting
            
            local dof = Instance.new("DepthOfFieldEffect")
            dof.FarIntensity = 0.18
            dof.FocusDistance = 60
            dof.InFocusRadius = 80
            dof.NearIntensity = 0
            dof.Parent = Lighting
        end
        
        local awan = terrain:FindFirstChildOfClass("Clouds") or Instance.new("Clouds")
        awan.Cover = 0.5
        awan.Density = 0.5
        awan.Color = Color3.fromRGB(255, 185, 160)
        awan.Parent = terrain
        
        pcall(function()
            workspace.GlobalWind = Vector3.new(5, 0, 2)
        end)
    end)
    
    -- ===== TERRAIN: pulau pegunungan dengan danau bulat, dikelilingi laut =====
    local RES = 4
    local N = 320                      -- kolom daratan (320 x 4 = 1280 stud)
    local X0, Z0 = -640, -752
    local Y0 = -24
    local TINGGI_VOXEL = 44            -- sampai ketinggian 152
    local LAUT_SETENGAH = 1152         -- air laut asli (terrain) sejauh ini dari pusat pulau
    
    -- {x, z, jari-jari, tinggi}
    local GUNUNG = {
    {0, -440, 235, 132},     -- gunung utama (sumber air terjun)
    {-320, -220, 175, 94},
    {330, -250, 165, 86},
    {-265, 150, 145, 56},
    {275, 190, 140, 62},
    }
    
    -- ===== SUNGAI dari danau ke laut (berkelok, cukup lebar untuk perahu) =====
    local TITIK_SUNGAI = {
    {100, -160}, {190, -150}, {245, -105}, {300, -60}, {372, -62},
    {432, -12}, {498, 24}, {580, 30}, {700, 46},
    }
    local sungai = {} -- titik halus {x, z, setengahLebar}
    do
    local n = #TITIK_SUNGAI
    for i = 1, n - 1 do
        local p0, p1 = TITIK_SUNGAI[math.max(i - 1, 1)], TITIK_SUNGAI[i]
        local p2, p3 = TITIK_SUNGAI[i + 1], TITIK_SUNGAI[math.min(i + 2, n)]
        for s = 0, 7 do
            local t = s / 8
            local function cr(k)
                return 0.5 * (2 * p1[k] + (p2[k] - p0[k]) * t + (2 * p0[k] - 5 * p1[k] + 4 * p2[k] - p3[k]) * t * t
                + (3 * p1[k] - p0[k] - 3 * p2[k] + p3[k]) * t * t * t)
            end
            local x, z = cr(1), cr(2)
            local lebar = 23 + math.noise(x * 0.03 + 4.2, z * 0.03 + 1.7) * 7 + math.max(x - 450, 0) * 0.14 -- muara melebar
            table.insert(sungai, {x, z, lebar})
        end
    end
end
 
local function jarakSungai(x, z)
    if x < 60 or z < -230 or z > 130 then
        return math.huge, 23
    end
    local terbaik, lebar = math.huge, 23
    for i = 1, #sungai - 1 do
        local a, b = sungai[i], sungai[i + 1]
        local dx, dz = b[1] - a[1], b[2] - a[2]
        local t = math.clamp(((x - a[1]) * dx + (z - a[2]) * dz) / (dx * dx + dz * dz), 0, 1)
        local d = math.sqrt((x - a[1] - dx * t) ^ 2 + (z - a[2] - dz * t) ^ 2)
        if d < terbaik then
            terbaik, lebar = d, a[3]
        end
    end
    return terbaik, lebar
end
 
local function tinggiTanah(x, z)
    local d = math.sqrt(x * x + z * z)
    local n1 = math.noise(x * 0.012 + 11.3, z * 0.012 + 7.7)
    local n2 = math.noise(x * 0.04 + 3.1, z * 0.04 + 9.2)
    local bukit = halus((d - 45) / 70) * math.max(5 + n1 * 18, 0)
    -- gunung: bentuk dibengkokkan + punggungan tajam, supaya tidak seperti kerucut / kotak
    local bx = x + math.noise(x * 0.011 + 2.4, z * 0.011 + 5.1) * 60
    local bz = z + math.noise(x * 0.011 + 8.8, z * 0.011 + 0.6) * 60
    local punggung = 1 - math.min(math.abs(math.noise(bx * 0.019 + 7.3, bz * 0.019 + 2.9)) * 2, 1)
    local gunung = 0
    for _, g in ipairs(GUNUNG) do
        local t = 1 - math.sqrt((bx - g[1]) ^ 2 + (bz - g[2]) ^ 2) / g[3]
        if t > 0 then
            gunung = math.max(gunung, t ^ 1.45 * g[4] * (0.82 + 0.5 * punggung + n2 * 0.16))
        end
    end
    local h = bukit + gunung + n2 * 1.2 * halus((d - 30) / 30)
    
    for _, r in ipairs(ZONA_RATA) do
        local dz = math.sqrt((x - r[1]) ^ 2 + (z - r[2]) ^ 2)
        h = lerp(h, r[4], 1 - halus((dz - r[3]) / r[5]))
    end
    
    -- danau: tepian bergelombang, makin ke tengah makin dalam
    local fd, dd = faktorDanau(x, z)
    local tepian = H_RATA
    if z < -60 then
        tepian += math.max(math.noise(x * 0.05 + 1.9, z * 0.05 + 4.4), 0) * 5
    end
    h = lerp(h, tepian, 1 - halus((dd - 1.03) / 0.35))
    h = lerp(h, -3 - 5 * halus((0.95 - dd) / 0.4), fd)
    
    -- jurang air terjun: cekungan melengkung di kaki gunung, dindingnya tidak rata
    local tz = AIR_TERJUN_Z
    if z < tz + 14 then
        local ex = (x + math.noise(z * 0.07 + 3.3, x * 0.02) * 9) / 46 -- 46 = setengah lebar jurang
        local ez = math.min(z - tz, 0) / 26
        local q = math.sqrt(ex * ex + ez * ez)
        local depan = halus((tz + 14 - z) / 18)
        if q > 0.95 then
            local puncak = 74 + math.noise(x * 0.035 + 6.1, z * 0.035 + 2.2) * 26 + punggung * 10
            local dinding = puncak * halus((q - 0.95) / 0.36) * halus((3.1 - q) / 2.1) * depan
            h = math.max(h, dinding)
        elseif z < tz - 1 then
            h = 16 -- teras batu: air jatuh ke sini dulu, lalu ke danau
        end
    end
    
    -- garis pantai: pulau utuh, melandai ke pasir lalu ke dasar laut
    local px, pz = x - PUSAT_PULAU.X, z - PUSAT_PULAU.Z
    local jarak = math.sqrt(px * px + pz * pz)
    local sdt = math.atan2(pz, px)
    local tepi = RADIUS_PULAU * (1 + 0.14 * math.noise(math.cos(sdt) * 2.3 + 5.5, math.sin(sdt) * 2.3 + 2.5))
    local masuk = tepi - jarak -- positif = di daratan
    if masuk < 0 then
        h = lerp(-0.8, -20, halus(-masuk / 55))
    elseif masuk < 30 then
        h = lerp(-0.8, 1.4, masuk / 30)
    elseif masuk < 130 then
        h = lerp(1.4, h, halus((masuk - 30) / 100))
    end
    
    -- sungai memotong daratan sampai ke laut
    local js, lebar = jarakSungai(x, z)
    if js < lebar + 60 then
        local alur
        if js <= lebar then
            alur = lerp(-7, -2.2, halus((js - lebar * 0.55) / (lebar * 0.45)))
        else
            alur = lerp(-2.2, math.max(h, 0.6), halus((js - lebar) / 60) ^ 1.3)
            alur = math.min(alur, lerp(-2.2, 0.8, (js - lebar) / 8) + math.max(js - lebar - 8, 0) * 0.9)
        end
        h = math.min(h, alur)
    end
    
    local tepiAir = fd > 0.02 or js < lebar + 14
    return math.clamp(h, -22, 148), masuk, tepiAir
end
 
aman("terrain", function()
    pcall(function()
        terrain:SetMaterialColor(Enum.Material.Grass, Color3.fromRGB(96, 128, 56))
        terrain:SetMaterialColor(Enum.Material.LeafyGrass, Color3.fromRGB(80, 112, 46))
        terrain:SetMaterialColor(Enum.Material.Ground, Color3.fromRGB(106, 86, 62))
        terrain:SetMaterialColor(Enum.Material.Rock, Color3.fromRGB(112, 106, 102))
        terrain:SetMaterialColor(Enum.Material.Sand, Color3.fromRGB(214, 194, 150))
        terrain:SetMaterialColor(Enum.Material.Mud, Color3.fromRGB(70, 56, 44))
    end)
    pcall(function()
        terrain.Decoration = false
    end)
    terrain.WaterColor = Color3.fromRGB(38, 92, 108)
    terrain.WaterTransparency = 0.8
    terrain.WaterReflectance = 0.85
    terrain.WaterWaveSize = 0.08
    terrain.WaterWaveSpeed = 6
    
    terrain:Clear()
    pcall(function()
        game:GetService("StarterGui").ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor -- pemain baru langsung landscape
    end)
    
    local grid, pantai, basah = {}, {}, {}
    pcall(function()
        terrain:SetMaterialColor(Enum.Material.Slate, Color3.fromRGB(98, 94, 88))
    end)
    for i = 0, N + 1 do
        grid[i], pantai[i], basah[i] = {}, {}, {}
        local wx = X0 + (i - 1) * RES + RES / 2
        for k = 0, N + 1 do
            grid[i][k], pantai[i][k], basah[i][k] = tinggiTanah(wx, Z0 + (k - 1) * RES + RES / 2)
        end
        if i % 10 == 0 then
            task.wait()
        end
    end
    
    for i0 = 1, N, 16 do
        local ci = math.min(16, N - i0 + 1)
        local mat, occ = {}, {}
        for a = 1, ci do
            local i = i0 + a - 1
            mat[a], occ[a] = {}, {}
            for j = 1, TINGGI_VOXEL do
                mat[a][j], occ[a][j] = {}, {}
            end
            local wx = X0 + (i - 1) * RES + RES / 2
            for k = 1, N do
                local wz = Z0 + (k - 1) * RES + RES / 2
                local h = grid[i][k]
                local hx = grid[i + 1][k] - grid[i - 1][k]
                local hz = grid[i][k + 1] - grid[i][k - 1]
                local lereng = math.sqrt(hx * hx + hz * hz) / (2 * RES)
                local fd = faktorDanau(wx, wz)
                
                local atas = Enum.Material.Grass
                local acakW = math.noise(wx * 0.035 + 3.7, wz * 0.035 + 9.1)
                if h < AIR - 0.2 then
                    atas = (h > -4 or fd < 0.02) and Enum.Material.Sand or Enum.Material.Mud
                elseif basah[i][k] and h < 1.8 then
                    -- tepi danau & sungai: campuran pasir, batu, tanah, rumput
                    if acakW > 0.08 then
                        atas = Enum.Material.Sand
                    elseif acakW < -0.22 then
                        atas = Enum.Material.Slate
                    elseif acakW < -0.08 then
                        atas = Enum.Material.Mud
                    end
                elseif wz < AIR_TERJUN_Z + 6 and wz > AIR_TERJUN_Z - 30 and math.abs(wx) < 48 and h < 24 then
                    atas = acakW > 0 and Enum.Material.Slate or Enum.Material.Rock -- teras air terjun
                elseif pantai[i][k] < 34 then
                    atas = Enum.Material.Sand
                elseif h > 110 + acakW * 20 then
                    atas = Enum.Material.Snow
                elseif lereng > 0.95 + acakW * 0.4 or h > 66 + acakW * 18 then
                    if lereng < 0.6 and acakW > 0.02 then
                        atas = Enum.Material.LeafyGrass
                    elseif math.noise(wx * 0.06, wz * 0.06 + 4.5) > 0.12 then
                        atas = Enum.Material.Slate
                    else
                        atas = Enum.Material.Rock
                    end
                else
                    local bercak = math.noise(wx * 0.045 + 21.7, wz * 0.045 + 8.3)
                    -- halaman di sekitar dermaga & spawn: rumput penuh, tanpa bercak tanah gundul
                    local halamanDermaga = math.abs(wx) < 48 and wz > -28 and wz < 40
                    if bercak > 0.3 then
                        atas = Enum.Material.LeafyGrass
                    elseif bercak < -0.32 and not halamanDermaga then
                        atas = Enum.Material.Ground
                    end
                    if h > 30 and math.noise(wx * 0.03 + 50, wz * 0.03 + 50) > 0.3 then
                        atas = Enum.Material.Rock
                    end
                    -- tanah padat di sekitar api unggun
                    if math.sqrt((wx - 30) ^ 2 + (wz - 24) ^ 2) < 8 then
                        atas = Enum.Material.Ground
                    end
                end
                
                if (atas == Enum.Material.Grass or atas == Enum.Material.LeafyGrass) and tanpaRumput(wx, wz) then
                    atas = Enum.Material.Ground
                end
                
                for j = 1, TINGGI_VOXEL do
                    local bawah = Y0 + (j - 1) * RES
                    local o = math.clamp((h - bawah) / RES, 0, 1)
                    if o > 0 then
                        if h - bawah > RES * 1.5 then
                            local tebing = h > 38 or lereng > 0.8
                            mat[a][j][k] = tebing and Enum.Material.Rock or Enum.Material.Ground
                        else
                            mat[a][j][k] = atas
                        end
                        occ[a][j][k] = o
                    else
                        local w = math.clamp((AIR - bawah) / RES, 0, 1)
                        if w > 0 then
                            mat[a][j][k] = Enum.Material.Water
                            occ[a][j][k] = w
                        else
                            mat[a][j][k] = Enum.Material.Air
                            occ[a][j][k] = 0
                        end
                    end
                end
            end
        end
        local daerah = Region3.new(
        Vector3.new(X0 + (i0 - 1) * RES, Y0, Z0),
        Vector3.new(X0 + (i0 - 1 + ci) * RES, Y0 + TINGGI_VOXEL * RES, Z0 + N * RES)
        )
        terrain:WriteVoxels(daerah, RES, mat, occ)
        task.wait()
    end
end)
 
-- ===== LAUT di sekeliling daratan (air asli, bisa direnangi) =====
aman("laut", function()
    local LAPIS = 6 -- dari Y -24 sampai 0
    local function isiLaut(xa, xb, za, zb)
        for x = xa, xb - 1, 128 do
            for z = za, zb - 1, 128 do
                local lx, lz = math.min(128, xb - x), math.min(128, zb - z)
                local mat, occ = {}, {}
                for a = 1, lx / RES do
                    mat[a], occ[a] = {}, {}
                    for j = 1, LAPIS do
                        mat[a][j], occ[a][j] = {}, {}
                        local bawah = Y0 + (j - 1) * RES
                        local m, o = Enum.Material.Water, math.clamp((AIR - bawah) / RES, 0, 1)
                        if j == 1 then
                            m, o = Enum.Material.Sand, 1
                        end
                        for k = 1, lz / RES do
                            mat[a][j][k], occ[a][j][k] = m, o
                        end
                    end
                end
                terrain:WriteVoxels(Region3.new(Vector3.new(x, Y0, z), Vector3.new(x + lx, Y0 + LAPIS * RES, z + lz)), RES, mat, occ)
            end
            task.wait()
        end
    end
    local xMin, xMax = -LAUT_SETENGAH, LAUT_SETENGAH
    local zMin, zMax = -112 - LAUT_SETENGAH, -112 + LAUT_SETENGAH
    local zAkhir = Z0 + N * RES
    isiLaut(xMin, X0, zMin, zMax)
    isiLaut(X0 + N * RES, xMax, zMin, zMax)
    isiLaut(X0, X0 + N * RES, zMin, Z0)
    isiLaut(X0, X0 + N * RES, zAkhir, zMax)
end)
 
-- ===== LAUTAN SAMPAI CAKRAWALA (lempeng air jauh, tetap tampil walau StreamingEnabled) =====
aman("cakrawala", function()
    local laut = Instance.new("Model")
    laut.Name = "LautanJauh"
    pcall(function()
        laut.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
    end)
    local function lempeng(x1, x2, z1, z2)
        local p = Instance.new("Part")
        p.Size = Vector3.new(x2 - x1, 1, z2 - z1)
        p.Position = Vector3.new((x1 + x2) / 2, AIR - 1.3, (z1 + z2) / 2)
        p.Color = Color3.fromRGB(38, 92, 108)
        p.Material = Enum.Material.Glass
        p.Reflectance = 0.15
        p.Anchored = true
        p.CanCollide = false
        p.CanTouch = false
        p.CanQuery = false
        p.CastShadow = false
        p.Parent = laut
    end
    local cx, cz, U = PUSAT_PULAU.X, PUSAT_PULAU.Z, 2048
    for i = -3, 3 do
        for k = -3, 3 do
            if i ~= 0 or k ~= 0 then
                lempeng(cx + i * U - U / 2, cx + i * U + U / 2, cz + k * U - U / 2, cz + k * U + U / 2)
            end
        end
    end
    -- petak tengah: berlubang bulat seukuran pulau
    local R = RADIUS_PULAU * 1.2
    for z = -U / 2, U / 2 - 1, 64 do
        local dekat = (z <= 0 and z + 64 >= 0) and 0 or math.min(math.abs(z), math.abs(z + 64))
        if dekat >= R then
            lempeng(cx - U / 2, cx + U / 2, cz + z, cz + z + 64)
        else
            local w = math.sqrt(R * R - dekat * dekat)
            lempeng(cx - U / 2, cx - w, cz + z, cz + z + 64)
            lempeng(cx + w, cx + U / 2, cz + z, cz + z + 64)
        end
    end
    laut.Parent = dunia
end)
 
-- ===== GOA SUMBER AIR + teras air terjun (lebar) =====
aman("goa", function()
    local tz = AIR_TERJUN_Z
    local g = Random.new(41)
    -- bagian dalam goa dibuat gelap (basalt) sebelum dilubangi
    terrain:FillBlock(CFrame.new(0, 44, tz - 56), Vector3.new(52, 24, 36), Enum.Material.Basalt)
    -- mulut goa lebar dan tidak beraturan, makin ke dalam makin sempit
    for i = 0, 9 do
        local setengah = 14 - i * 1.1
        for _, f in ipairs({-1, -0.5, 0, 0.5, 1}) do
            local pusat = Vector3.new(f * setengah + g:NextNumber(-2, 2), 41 + g:NextNumber(-0.5, 2.5) - math.abs(f) * 2, tz - 26 - i * 4)
            terrain:FillBall(pusat, g:NextNumber(7.5, 11), Enum.Material.Air)
        end
    end
    terrain:FillBlock(CFrame.new(0, 23, tz - 44), Vector3.new(48, 18, 44), Enum.Material.Rock)  -- lantai goa + dinding di bawahnya
    terrain:FillBlock(CFrame.new(0, 34, tz - 42), Vector3.new(32, 4, 36), Enum.Material.Water) -- air sumber
    -- kolam lebar di teras
    terrain:FillBlock(CFrame.new(0, 14, tz - 12), Vector3.new(48, 4, 20), Enum.Material.Water)
    -- bongkahan batu tidak beraturan
    local function bongkah(x, y, z, r)
        local m = g:NextNumber() < 0.5 and Enum.Material.Rock or Enum.Material.Slate
        terrain:FillBall(Vector3.new(x, y, z), r, m)
        terrain:FillBall(Vector3.new(x + g:NextNumber(-r, r) * 0.7, y - r * 0.4, z + g:NextNumber(-r, r) * 0.7), r * 0.75, m)
    end
    for _, sisi in ipairs({-1, 1}) do
        -- bingkai mulut goa
        bongkah(sisi * 25, 34, tz - 27, 6.5)
        bongkah(sisi * 26, 43, tz - 30, 5.5)
        bongkah(sisi * 20, 53, tz - 32, 6)
        bongkah(sisi * 9, 56, tz - 33, 4.5)
        bongkah(sisi * 28, 24, tz - 24, 7)
        -- pinggir teras
        bongkah(sisi * 29, 16, tz - 12, 6)
        bongkah(sisi * 30, 13, tz - 2, 6.5)
        bongkah(sisi * 31, 4, tz + 2, 7)
        -- kaki air terjun
        bongkah(sisi * 33, -2, tz + 11, 5)
        bongkah(sisi * 42, -2, tz + 14, 3.5)
    end
    -- batu di bibir & dasar yang membelah aliran (membuat air terbagi alami)
    bongkah(-8, 33, tz - 25, 2.8)
    bongkah(11, 32.5, tz - 25, 2.4)
    bongkah(-13, 14, tz - 3, 3.2)
    bongkah(7, 14.5, tz - 3, 2.6)
    bongkah(-19, -1, tz + 8, 3.5)
    bongkah(3, -2.5, tz + 13, 2.8)
    bongkah(20, -1.5, tz + 9, 3.8)
end)
 
do -- jalur sungai dipakai ScriptServer_Alam untuk menaruh batu di tepinya
local data = {}
for i = 1, #sungai, 2 do
    local p = sungai[i]
    table.insert(data, {math.floor(p[1]), math.floor(p[2]), math.floor(p[3])})
end
dunia:SetAttribute("Sungai", HttpService:JSONEncode(data))
end
 
-- Dinding tak terlihat di tepi peta
aman("batas peta", function()
    local sisi, pz = 1020, PUSAT_PULAU.Z -- jauh di tengah laut
    for _, s in ipairs({
        {Vector3.new(2048, 400, 4), Vector3.new(0, 150, pz + sisi)},
        {Vector3.new(2048, 400, 4), Vector3.new(0, 150, pz - sisi)},
        {Vector3.new(4, 400, 2048), Vector3.new(sisi, 150, pz)},
        {Vector3.new(4, 400, 2048), Vector3.new(-sisi, 150, pz)},
        }) do
        local w = buat(s[1], CFrame.new(s[2]), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic)
        w.Name = "BatasPeta"
        w.Transparency = 1
        w.CastShadow = false
    end
end)
 
-- ===== ALAT BANTU PENEMPATAN =====
langkah = "alat bantu"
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
 
 
-- ===== WARNA & LAMPU =====
local kayuGelap = Color3.fromRGB(70, 48, 36)
local kayuTua = Color3.fromRGB(104, 72, 48)
local batuTua = Color3.fromRGB(128, 124, 118)
local hitamTua = Color3.fromRGB(28, 24, 24)
 
-- Kedipan lampu dikerjakan di client (LocalScript_Suasana) lewat tag
local function lampuKedip(cahaya, dasar)
    cahaya:SetAttribute("Dasar", dasar)
    CollectionService:AddTag(cahaya, "LampuKedip")
end
 
-- Lentera kertas (chochin), boleh bercahaya
local function chochin(x, y, z, besar, bercahaya)
    besar = besar or 1
    local badan = elips(Vector3.new(1.6, 2.1, 1.6) * besar, CFrame.new(x, y, z), Color3.fromRGB(255, 150, 96), Enum.Material.SmoothPlastic)
    badan.Transparency = 0.2
    tanpaFisika(buat(Vector3.new(0.9, 0.25, 0.9) * besar, CFrame.new(x, y + 1.05 * besar, z), hitamTua))
    tanpaFisika(buat(Vector3.new(0.9, 0.25, 0.9) * besar, CFrame.new(x, y - 1.05 * besar, z), hitamTua))
    tanpaFisika(buat(Vector3.new(0.08, 0.8, 0.08), CFrame.new(x, y + 1.5 * besar, z), hitamTua))
    if bercahaya then
        local c = Instance.new("PointLight")
        c.Color = Color3.fromRGB(255, 170, 100)
        c.Range = 20
        c.Brightness = 1.4
        c.Shadows = false
        c.Parent = badan
        lampuKedip(c, 1.4)
    end
end
 
-- Tiang kayu dengan lentera kaca di puncaknya
local function tiangLampu(x, y, z, tinggi)
    tinggi = tinggi or 5
    buat(Vector3.new(0.6, tinggi, 0.6), CFrame.new(x, y + tinggi / 2, z), kayuGelap, Enum.Material.Wood)
    tanpaFisika(buat(Vector3.new(1.3, 0.5, 1.3), CFrame.new(x, y + 0.25, z), hitamTua))
    tanpaFisika(buat(Vector3.new(1.3, 0.18, 1.3), CFrame.new(x, y + tinggi + 0.1, z), hitamTua))
    tanpaFisika(buat(Vector3.new(1.3, 0.18, 1.3), CFrame.new(x, y + tinggi - 1.25, z), hitamTua))
    local kaca = tanpaFisika(buat(Vector3.new(0.85, 1.2, 0.85), CFrame.new(x, y + tinggi - 0.6, z), Color3.fromRGB(255, 205, 130), Enum.Material.Neon))
    kaca.Transparency = 0.12
    for _, sx in ipairs({-0.5, 0.5}) do
        for _, sz in ipairs({-0.5, 0.5}) do
            tanpaFisika(buat(Vector3.new(0.1, 1.2, 0.1), CFrame.new(x + sx, y + tinggi - 0.6, z + sz), hitamTua))
        end
    end
    local c = Instance.new("PointLight")
    c.Color = Color3.fromRGB(255, 185, 110)
    c.Range = 26
    c.Brightness = 1.8
    c.Shadows = false
    c.Parent = kaca
    lampuKedip(c, 1.8)
end
 
-- Pagar kayu lurus (sejajar sumbu X atau Z)
local function pagar(x1, z1, x2, z2)
    local panjang = math.max(math.abs(x2 - x1), math.abs(z2 - z1))
    local jumlah = math.max(1, math.ceil(panjang / 3.5))
    for i = 0, jumlah do
        local f = i / jumlah
        buat(Vector3.new(0.45, 2.3, 0.45), CFrame.new(lerp(x1, x2, f), AT + 1.15, lerp(z1, z2, f)), kayuGelap, Enum.Material.Wood)
    end
    for _, dy in ipairs({1.2, 1.95}) do
        local pusatX, pusatZ = (x1 + x2) / 2, (z1 + z2) / 2
        if math.abs(x2 - x1) > math.abs(z2 - z1) then
            buat(Vector3.new(panjang, 0.22, 0.28), CFrame.new(pusatX, AT + dy, pusatZ), kayuTua, Enum.Material.Wood)
        else
            buat(Vector3.new(0.28, 0.22, panjang), CFrame.new(pusatX, AT + dy, pusatZ), kayuTua, Enum.Material.Wood)
        end
    end
end
 
-- ===== KURSI UKURAN R6 =====
-- Karakter R6 tinggi ~5 stud, lebar badan 2. Permukaan duduk 1.6 stud dari lantai.
local TINGGI_DUDUK = 1.6
 
-- Bangku taman 2 orang (lebar 5, dalam 2.2) menghadap arah 'sudut'
local function buatBangkuTaman(x, z, sudut)
    local dasar = CFrame.new(x, AT, z) * CFrame.Angles(0, sudut, 0)
    local kayu = Color3.fromRGB(104, 72, 48)
    local s = Instance.new("Seat")
    s.Name = "KursiTaman"
    s.Size = Vector3.new(5, 0.4, 2.2)
    s.CFrame = dasar * CFrame.new(0, TINGGI_DUDUK - 0.2, 0) + Vector3.new(0, 0, geserZ)
    s.Color = kayu
    s.Material = Enum.Material.Wood
    s.Anchored = true
    s.TopSurface = Enum.SurfaceType.Smooth
    s.BottomSurface = Enum.SurfaceType.Smooth
    s.Parent = dunia
    -- sandaran
    buat(Vector3.new(5, 1.8, 0.3), dasar * CFrame.new(0, TINGGI_DUDUK + 0.9, 1.0), kayuGelap, Enum.Material.Wood)
    -- kaki
    for _, dx in ipairs({-2.2, 2.2}) do
        buat(Vector3.new(0.4, TINGGI_DUDUK - 0.4, 1.9), dasar * CFrame.new(dx, (TINGGI_DUDUK - 0.4) / 2, 0), kayuGelap, Enum.Material.Wood)
    end
end
 
-- ===== DEK KAYU TERBUKA =====
-- semua benda yang dibuat oleh blok dek dikumpulkan, lalu digeser ke DEK_POS setelah selesai
local bagianDek = {}
local sambungDek = dunia.ChildAdded:Connect(function(c)
    table.insert(bagianDek, c)
end)
aman("dek", function()
    -- alas dan papan
    buat(Vector3.new(30, AT + 0.1, 24), CFrame.new(0, (AT - 0.5) / 2, 0), kayuGelap, Enum.Material.Wood)
    local warnaPapan = {Color3.fromRGB(150, 104, 66), Color3.fromRGB(138, 94, 58), Color3.fromRGB(160, 112, 70), Color3.fromRGB(146, 100, 62)}
    for i = 0, 9 do
        buat(Vector3.new(2.92, 0.2, 24), CFrame.new(-13.5 + i * 3, AT - 0.1, 0), variasi(warnaPapan[i % 4 + 1], 0.02), Enum.Material.Wood)
    end
    -- bingkai tepi
    for _, sz in ipairs({-12.1, 12.1}) do
        buat(Vector3.new(30.6, 0.5, 0.6), CFrame.new(0, AT - 0.2, sz), kayuGelap, Enum.Material.Wood)
    end
    for _, sx in ipairs({-15.1, 15.1}) do
        buat(Vector3.new(0.6, 0.5, 24.6), CFrame.new(sx, AT - 0.2, 0), kayuGelap, Enum.Material.Wood)
    end
    
    -- tangga depan (menuju halaman)
    buat(Vector3.new(10, 0.6, 2.4), CFrame.new(0, 0.7, 13.3), kayuTua, Enum.Material.Wood)
    -- tangga sisi halaman (menghadap dermaga & api unggun)
    buat(Vector3.new(10, 0.6, 2.4), CFrame.new(0, 0.7, -13.3), kayuTua, Enum.Material.Wood)
    
    -- pagar rendah, terbuka di kedua tangga
    pagar(-14.7, -11.8, -14.7, 11.8)
    pagar(14.7, -11.8, 14.7, 11.8)
    pagar(-14.7, -11.8, -7, -11.8)
    pagar(7, -11.8, 14.7, -11.8)
    pagar(-14.7, 11.8, -5.2, 11.8)
    pagar(5.2, 11.8, 14.7, 11.8)
    
    -- tiang lentera di sudut dek (tanpa atap, supaya piano tidak terhalang)
    for _, sx in ipairs({-13.5, 13.5}) do
        for _, sz in ipairs({-10.5, 10.5}) do
            tiangLampu(sx, AT, sz, TINGGI_LENTERA)
        end
    end
    
    -- bangku taman (Seat asli, ukuran pas untuk R6) di tepi kiri & kanan dek
    buatBangkuTaman(-12.2, 0, -math.pi / 2)
    buatBangkuTaman(12.2, 0, math.pi / 2)
    
    -- karpet di bawah piano
    local alas = buat(Vector3.new(15, 0.08, 12), CFrame.new(PIANO_LOKAL.X, AT + 0.04, PIANO_LOKAL.Z + 1), Color3.fromRGB(104, 36, 40), Enum.Material.Fabric)
    tanpaFisika(alas)
    local tepi = buat(Vector3.new(15.9, 0.07, 12.9), CFrame.new(PIANO_LOKAL.X, AT + 0.035, PIANO_LOKAL.Z + 1), Color3.fromRGB(196, 168, 112), Enum.Material.Fabric)
    tanpaFisika(tepi)
    
    -- daun gugur & kelopak di dek
    local daun = {Color3.fromRGB(214, 98, 42), Color3.fromRGB(228, 142, 48), Color3.fromRGB(236, 186, 72), Color3.fromRGB(180, 150, 60)}
    for _ = 1, RINGAN and 18 or 34 do
        tanpaFisika(buat(
        Vector3.new(acak:NextNumber(0.6, 1), 0.04, acak:NextNumber(0.4, 0.8)),
        CFrame.new(acak:NextNumber(-14, 14), AT + 0.02, acak:NextNumber(-11, 11)) * CFrame.Angles(0, acak:NextNumber(0, math.pi * 2), 0),
        daun[acak:NextInteger(1, #daun)],
        Enum.Material.Fabric
        ))
    end
end)
 
sambungDek:Disconnect()
for _, c in ipairs(bagianDek) do
    if c:IsA("BasePart") then
        c.CFrame = c.CFrame + DEK_POS
    end
end
 
-- ===== DERMAGA KOKOH + PAVILIUN TINGGI DI UJUNG =====
aman("dermaga", function()
    local kayuPapan = {Color3.fromRGB(150, 106, 68), Color3.fromRGB(136, 94, 60), Color3.fromRGB(158, 112, 72), Color3.fromRGB(128, 88, 56)}
    local balokGelap = Color3.fromRGB(78, 54, 40)
    local merahTua = Color3.fromRGB(150, 52, 40)
    local TEBAL = 0.6 -- tebal papan lantai (dulu 0.25)
    
    -- tiang pancang tebal sampai dasar danau, puncaknya tepat di bawah papan
    local function tiang(x, z)
        local pos = diTanah(x, z + geserZ)
        local dasar = (pos and pos.Y or -8) - 1
        local atasTiang = AT - TEBAL
        silV(Vector3.new(x, (atasTiang + dasar) / 2, z), atasTiang - dasar, 1.1, balokGelap, Enum.Material.Wood)
        silV(Vector3.new(x, AIR + 0.9, z), 0.35, 1.3, Color3.fromRGB(176, 150, 104), Enum.Material.Fabric) -- ikatan tali
    end
    
    -- papan melintang (sejajar X) dari z1 ke z2 (z1 > z2); tiap papan tebal & ada celah tipis
    local nomorPapan = 0
    local function lantaiPapan(lebar, x, z1, z2)
        local panjang = z1 - z2
        local jumlah = math.max(1, math.floor(panjang / 1.2 + 0.5))
        local ukuranPapan = panjang / jumlah
        for i = 0, jumlah - 1 do
            nomorPapan += 1
            buat(Vector3.new(lebar, TEBAL, ukuranPapan - 0.07),
            CFrame.new(x, AT - TEBAL / 2, z1 - (i + 0.5) * ukuranPapan),
            variasi(kayuPapan[nomorPapan % 4 + 1], 0.02), Enum.Material.Wood)
        end
    end
    
    -- balok penopang di bawah papan
    local function balokPanjang(x, z1, z2)
        buat(Vector3.new(0.9, 0.8, z1 - z2), CFrame.new(x, AT - TEBAL - 0.4, (z1 + z2) / 2), balokGelap, Enum.Material.Wood)
    end
    local function balokLintang(lebar, x, z)
        buat(Vector3.new(lebar, 0.7, 0.9), CFrame.new(x, AT - TEBAL - 0.5, z), balokGelap, Enum.Material.Wood)
    end
    
    -- ---------- jalan utama selebar 14 ----------
    local Z_AWAL, Z_UJUNG = -12.4, -70.1
    local Z_JALAN = Z_UJUNG - PERPANJANG_DERMAGA -- ujung jalan utama; lantai ujung & paviliun digeser sejauh itu
    lantaiPapan(14, 0, Z_AWAL, Z_JALAN)
    -- tangga di pangkal dermaga (dek piano sudah jauh, jadi dermaga butuh tangga sendiri dari halaman)
    buat(Vector3.new(12, 0.6, 2.4), CFrame.new(0, 0.7, Z_AWAL + 1.2), kayuTua, Enum.Material.Wood)
    for _, sx in ipairs({-6.8, -3.4, 0, 3.4, 6.8}) do
        balokPanjang(sx, Z_AWAL, Z_JALAN)
    end
    -- papan tepi (fascia) yang lebih tebal
    for _, sx in ipairs({-7.15, 7.15}) do
        buat(Vector3.new(0.5, 0.9, Z_AWAL - Z_JALAN), CFrame.new(sx, AT - 0.35, (Z_AWAL + Z_JALAN) / 2), balokGelap, Enum.Material.Wood)
    end
    -- karpet merah di tengah
    tanpaFisika(buat(Vector3.new(4, 0.06, Z_AWAL - Z_JALAN - 1), CFrame.new(0, AT + 0.03, (Z_AWAL + Z_JALAN) / 2), Color3.fromRGB(128, 44, 46), Enum.Material.Fabric))
    
    -- tiang pancang tiap 7.5 stud + balok lintang
    for zz = -15, Z_JALAN + 1, -7.5 do
        balokLintang(15, 0, zz)
        for _, sx in ipairs({-7.2, 7.2}) do
            tiang(sx, zz)
        end
    end
    for zz = -24, Z_JALAN + 4, -15 do
        for _, sx in ipairs({-7.2, 7.2}) do
            tiangLampu(sx, AT, zz, TINGGI_LENTERA_DERMAGA)
        end
    end
    
    -- pagar, terbuka di tempat naik perahu
    -- (celah pagar sejajar tempat naik perahu: kanan -78, kiri -92; di air yang dalam, bukan di tepi pantai)
    pagar(-7, -13.4, -7, -89.4)
    pagar(-7, -94.6, -7, Z_JALAN)
    pagar(7, -13.4, 7, -75.4)
    pagar(7, -80.6, 7, Z_JALAN)
    
    -- ---------- tempat naik perahu ----------
    for _, p in ipairs({{1, -78}, {-1, -92}}) do
        local xc, zc = p[1] * 9.6, p[2]
        lantaiPapan(5, xc, zc + 2.25, zc - 2.25)
        balokPanjang(xc - 2.1, zc + 2.25, zc - 2.25)
        balokPanjang(xc + 2.1, zc + 2.25, zc - 2.25)
        for _, dz in ipairs({-2, 2}) do
            tiang(xc + p[1] * 2.3, zc + dz)
        end
        -- tiang tambat untuk tali perahu
        for _, dz in ipairs({-1.6, 1.6}) do
            silV(Vector3.new(xc + p[1] * 2, AT + 0.5, zc + dz), 1, 0.7, balokGelap, Enum.Material.Wood)
            silV(Vector3.new(xc + p[1] * 2, AT + 1.05, zc + dz), 0.2, 0.95, Color3.fromRGB(176, 150, 104), Enum.Material.Wood)
        end
    end
    
    -- ---------- gerbang lampion (tinggi = TINGGI_GERBANG) ----------
    local G = TINGGI_GERBANG
    for _, gz in ipairs({-16, Z_JALAN + 6}) do
        for _, sx in ipairs({-6.6, 6.6}) do
            silV(Vector3.new(sx, AT + 0.4, gz), 0.8, 2.1, batuTua, Enum.Material.Slate)
            buat(Vector3.new(1, G, 1), CFrame.new(sx, AT + G / 2, gz), merahTua, Enum.Material.Wood)
        end
        buat(Vector3.new(15.5, 0.8, 1), CFrame.new(0, AT + G - 2.2, gz), merahTua, Enum.Material.Wood)
        buat(Vector3.new(18.5, 0.8, 1.3), CFrame.new(0, AT + G + 0.2, gz), merahTua, Enum.Material.Wood)
        buat(Vector3.new(20, 0.45, 1.8), CFrame.new(0, AT + G + 0.8, gz), hitamTua, Enum.Material.Wood)
        for _, lx in ipairs({-3.8, 0, 3.8}) do
            chochin(lx, AT + G - 3.6, gz, 0.9, lx == 0)
        end
    end
    
    -- ---------- lantai ujung 30 x 18 (digeser ke depan sejauh PERPANJANG_DERMAGA) ----------
    geserZ = -PERPANJANG_DERMAGA
    local Z_UJUNG2 = -88.2
    lantaiPapan(30, 0, Z_UJUNG, Z_UJUNG2)
    for _, sx in ipairs({-14, -9.3, -4.7, 0, 4.7, 9.3, 14}) do
        balokPanjang(sx, Z_UJUNG, Z_UJUNG2)
    end
    for _, zz in ipairs({-71, -75.5, -80, -84.5, -87.6}) do
        balokLintang(30.4, 0, zz)
    end
    for _, sx in ipairs({-14.6, -7.3, 0, 7.3, 14.6}) do
        for _, sz in ipairs({-70.8, -79.5, -87.6}) do
            tiang(sx, sz)
        end
    end
    for _, sz in ipairs({Z_UJUNG, Z_UJUNG2}) do
        buat(Vector3.new(30.8, 0.9, 0.5), CFrame.new(0, AT - 0.35, sz), balokGelap, Enum.Material.Wood)
    end
    pagar(-14.8, -88, 14.8, -88)
    pagar(-14.8, -70.2, -14.8, -88)
    pagar(14.8, -70.2, 14.8, -88)
    pagar(-14.8, -70.2, -7, -70.2)
    pagar(7, -70.2, 14.8, -70.2)
    
    -- ---------- paviliun beratap pelana, TINGGI ----------
    local zc = -79.5            -- tengah paviliun
    local TIANG_T = TINGGI_PAVILIUN
    local px, pzA, pzB = 10, -73.5, -85.5
    local y0 = AT + TIANG_T + 0.3   -- ketinggian bibir atap
    local h = 11                -- setengah kedalaman atap (mendatar)
    local naik = 6.5            -- tinggi puncak atap dari bibir
    local PANJANG = 28          -- panjang atap searah X
    local sudutAtap = math.atan2(naik, h)
    
    for _, sx in ipairs({-px, px}) do
        for _, sz in ipairs({pzA, pzB}) do
            silV(Vector3.new(sx, AT + 0.35, sz), 0.7, 2.2, batuTua, Enum.Material.Slate)  -- alas batu
            buat(Vector3.new(1.1, TIANG_T, 1.1), CFrame.new(sx, AT + TIANG_T / 2, sz), kayuGelap, Enum.Material.Wood)
            buat(Vector3.new(1.5, 0.5, 1.5), CFrame.new(sx, AT + TIANG_T - 0.25, sz), hitamTua, Enum.Material.Wood) -- kepala tiang
            chochin(sx * 0.86, AT + TIANG_T - 5, sz, 0.9, sz == pzB)
        end
    end
    -- balok keliling atas & penguat tengah
    for _, yb in ipairs({AT + TIANG_T - 0.7, AT + TIANG_T - 3.4}) do
        for _, sz in ipairs({pzA, pzB}) do
            buat(Vector3.new(px * 2 + 1.2, 0.8, 0.8), CFrame.new(0, yb, sz), kayuTua, Enum.Material.Wood)
        end
        for _, sx in ipairs({-px, px}) do
            buat(Vector3.new(0.8, 0.8, pzA - pzB + 1.2), CFrame.new(sx, yb, (pzA + pzB) / 2), kayuTua, Enum.Material.Wood)
        end
    end
    -- gording (balok melintang penyangga atap)
    for _, sx in ipairs({-8, -4, 0, 4, 8}) do
        buat(Vector3.new(0.5, 0.5, h * 2 - 0.5), CFrame.new(sx, y0 + naik - 0.5 - 0.2, zc), kayuGelap, Enum.Material.Wood)
    end
    
    -- dua bidang atap miring + tag "Atap" (hujan berhenti di bawahnya)
    local panjangMiring = math.sqrt(h * h + naik * naik) + 1.2
    for _, s in ipairs({-1, 1}) do
        local atap = buat(Vector3.new(PANJANG, 0.7, panjangMiring),
        CFrame.new(0, y0 + naik / 2, zc + s * h / 2) * CFrame.Angles(s * sudutAtap, 0, 0),
        Color3.fromRGB(116, 46, 40), Enum.Material.WoodPlanks)
        CollectionService:AddTag(atap, "Atap")
        -- papan tepi di bibir atap
        buat(Vector3.new(PANJANG + 0.4, 0.8, 0.5), CFrame.new(0, y0 - 0.1, zc + s * (h + 0.5)), hitamTua, Enum.Material.Wood)
    end
    -- bubungan (puncak) atap
    buat(Vector3.new(PANJANG + 1, 1.3, 1.3), CFrame.new(0, y0 + naik + 0.1, zc), hitamTua, Enum.Material.Wood, Enum.PartType.Cylinder)
    -- dinding segitiga di kedua ujung (disusun bertingkat)
    for _, sx in ipairs({-PANJANG / 2 + 1, PANJANG / 2 - 1}) do
        for k = 0, 6 do
            local f = (k + 0.5) / 7
            buat(Vector3.new(0.5, naik / 7 + 0.03, math.max(h * 2 * (1 - f) - 1.4, 0.6)),
            CFrame.new(sx, y0 + f * naik - 0.15, zc), Color3.fromRGB(88, 58, 44), Enum.Material.Wood)
        end
    end
    -- lampion gantung di tengah
    chochin(0, AT + TIANG_T - 5, zc, 1.1, true)
    -- tali panjang dari bubungan atap ke lampion tengah
    local bawahTali, atasTali = AT + TIANG_T - 3.4, y0 + naik - 0.4
    tanpaFisika(buat(Vector3.new(0.1, atasTali - bawahTali, 0.1), CFrame.new(0, (atasTali + bawahTali) / 2, zc), hitamTua))
    
    -- tempat duduk: menghadap danau dan saling berhadapan
    buatBangkuTaman(-4.5, -85, 0)
    buatBangkuTaman(4.5, -85, 0)
    buatBangkuTaman(-12.5, -79, -math.pi / 2)
    buatBangkuTaman(12.5, -79, math.pi / 2)
    
    -- peti & tong di ujung dermaga
    for i, p in ipairs({{-11.6, -72.4}, {-9.6, -72.2}}) do
        buat(Vector3.new(1.8, 1.8, 1.8), CFrame.new(p[1], AT + 0.9 + (i - 1) * 0.0, p[2]) * CFrame.Angles(0, 0.2 * i, 0), variasi(Color3.fromRGB(150, 108, 70), 0.03), Enum.Material.Wood)
    end
    buat(Vector3.new(1.7, 1.7, 1.7), CFrame.new(-10.6, AT + 2.65, -72.3) * CFrame.Angles(0, 0.5, 0), Color3.fromRGB(138, 98, 62), Enum.Material.Wood)
    for _, p in ipairs({{11.4, -72.4}, {9.8, -72.6}}) do
        silV(Vector3.new(p[1], AT + 1.05, p[2]), 2.1, 1.8, Color3.fromRGB(110, 76, 52), Enum.Material.Wood)
        silV(Vector3.new(p[1], AT + 1.6, p[2]), 0.18, 1.88, hitamTua, Enum.Material.Metal)
    end
    
    -- pot bunga
    local bunga = {Color3.fromRGB(255, 150, 170), Color3.fromRGB(255, 225, 120), Color3.fromRGB(170, 130, 230)}
    for i, p in ipairs({{-13.4, -86.6}, {13.4, -86.6}, {-5.6, -13.8}, {5.6, -13.8}}) do
        geserZ = (p[2] < -50) and -PERPANJANG_DERMAGA or 0 -- pot di pangkal dermaga tidak ikut bergeser
        silV(Vector3.new(p[1], AT + 0.6, p[2]), 1.2, 1.5, Color3.fromRGB(150, 90, 60), Enum.Material.Slate)
        elips(Vector3.new(1.9, 1.2, 1.9), CFrame.new(p[1], AT + 1.5, p[2]), Color3.fromRGB(66, 108, 48), Enum.Material.LeafyGrass)
        for k = 0, 4 do
            local t = k / 5 * math.pi * 2
            tanpaFisika(buat(Vector3.new(0.45, 0.45, 0.45),
            CFrame.new(p[1] + math.cos(t) * 0.6, AT + 2, p[2] + math.sin(t) * 0.6),
            bunga[i % 3 + 1], Enum.Material.SmoothPlastic, Enum.PartType.Ball))
        end
    end
    geserZ = 0
end)
 
langkah = "selesai bagian 1"
end
 
local ok, err = pcall(bangunDunia)
if not ok then
    warn("Gagal membangun dunia (Bagian 1) pada langkah '" .. langkah .. "':", err)
end
 
-- Selalu dijalankan (walau ada langkah yang gagal): buang lantai sementara dan beri tanda ke bagian berikutnya
local sementara = workspace:FindFirstChild("LantaiSementara")
if sementara then
    sementara:Destroy()
end
local duniaAkhir = workspace:FindFirstChild("Pemandangan")
if duniaAkhir then
    duniaAkhir:SetAttribute("Ringan", RINGAN)
    duniaAkhir:SetAttribute("AtasPanggung", ATAS_PANGGUNG)
    duniaAkhir:SetAttribute("AirTerjunZ", AIR_TERJUN_Z)
    duniaAkhir:SetAttribute("PianoPos", PIANO_POS)
    duniaAkhir:SetAttribute("DekPos", DEK_POS)
    duniaAkhir:SetAttribute("SpawnPos", SPAWN_POS)
    duniaAkhir:SetAttribute("Bagian1", true)
end

