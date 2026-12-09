-- LocalScript: taruh di StarterPlayer > StarterPlayerScripts (nama bebas, mis. "Suasana")
-- Mengatur suasana (Senja / Malam / Hujan / Kabut) SECARA LOKAL: tiap pemain memilih suasananya sendiri
-- tanpa mengubah pemain lain. Juga mengurus kedipan lampu, kunang-kunang, kabut danau, dan hujan.
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
 
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local terrain = workspace.Terrain
 
-- ===== SUARA LATAR (opsional) =====
-- Isi dengan ID audio (angka) dari Creator Store bila ingin suara latar. 0 = tidak dipakai.
-- Contoh yang cocok: hujan di atap, riak danau, api unggun berderak, jangkrik malam, kicau burung pagi.
local ID_SUARA = {
hujan = 0,
danau = 0,
api = 0,
jangkrik = 0,
burung = 0,
}
-- volume tiap suara pada tiap suasana (urutan sama dengan nama suasana di bawah)
local VOLUME_SUARA = {
Senja = {danau = 0.25, api = 0.35, burung = 0.15},
Malam = {danau = 0.2, api = 0.4, jangkrik = 0.35},
Hujan = {hujan = 0.55, danau = 0.1, api = 0.2},
Kabut = {danau = 0.3, burung = 0.35},
}
 
-- ===== PRESET SUASANA =====
local SUASANA = {
{
nama = "Senja", jam = 17.6, terang = 3,
ambient = Color3.fromRGB(80, 62, 72), luar = Color3.fromRGB(120, 95, 100),
geserAtas = Color3.fromRGB(255, 175, 110), eksposur = 0.1,
atm = {Density = 0.32, Offset = 0.25, Color = Color3.fromRGB(255, 200, 160), Decay = Color3.fromRGB(255, 140, 90), Glare = 0.6, Haze = 2.2},
warna = {Brightness = 0.02, Contrast = 0.1, Saturation = 0.2, TintColor = Color3.fromRGB(255, 236, 222)},
bloom = {Intensity = 0.6, Threshold = 1.05},
awan = {Cover = 0.5, Density = 0.5, Color = Color3.fromRGB(255, 185, 160)},
lampu = 1, kunang = 0.6, kabut = 0.6, hujan = false,
},
{
nama = "Malam", jam = 21.4, terang = 1.2,
ambient = Color3.fromRGB(30, 36, 64), luar = Color3.fromRGB(48, 58, 98),
geserAtas = Color3.fromRGB(120, 140, 220), eksposur = 0.3,
atm = {Density = 0.35, Offset = 0, Color = Color3.fromRGB(110, 130, 190), Decay = Color3.fromRGB(50, 60, 110), Glare = 0, Haze = 1.2},
warna = {Brightness = 0.03, Contrast = 0.12, Saturation = 0, TintColor = Color3.fromRGB(205, 220, 255)},
bloom = {Intensity = 1.0, Threshold = 0.8},
awan = {Cover = 0.35, Density = 0.4, Color = Color3.fromRGB(70, 80, 120)},
lampu = 1.7, kunang = 2.2, kabut = 0.9, hujan = false,
},
{
nama = "Hujan", jam = 15, terang = 1.4,
ambient = Color3.fromRGB(90, 98, 108), luar = Color3.fromRGB(110, 120, 132),
geserAtas = Color3.fromRGB(0, 0, 0), eksposur = -0.1,
atm = {Density = 0.5, Offset = 0, Color = Color3.fromRGB(150, 160, 170), Decay = Color3.fromRGB(110, 120, 135), Glare = 0, Haze = 4},
warna = {Brightness = -0.02, Contrast = 0.05, Saturation = -0.15, TintColor = Color3.fromRGB(225, 235, 245)},
bloom = {Intensity = 0.3, Threshold = 1.1},
awan = {Cover = 1, Density = 0.8, Color = Color3.fromRGB(110, 115, 125)},
lampu = 1.3, kunang = 0, kabut = 1.4, hujan = true,
},
{
nama = "Kabut", jam = 6.3, terang = 2,
ambient = Color3.fromRGB(110, 105, 115), luar = Color3.fromRGB(150, 140, 150),
geserAtas = Color3.fromRGB(255, 205, 170), eksposur = 0.05,
atm = {Density = 0.55, Offset = 0.1, Color = Color3.fromRGB(225, 215, 225), Decay = Color3.fromRGB(200, 170, 170), Glare = 0.3, Haze = 7},
warna = {Brightness = 0.03, Contrast = 0, Saturation = -0.05, TintColor = Color3.fromRGB(255, 245, 240)},
bloom = {Intensity = 0.5, Threshold = 1.05},
awan = {Cover = 0.6, Density = 0.5, Color = Color3.fromRGB(255, 225, 215)},
lampu = 0.5, kunang = 0.4, kabut = 2.4, hujan = false,
},
}
 
local DURASI = 3
local IKON = {Senja = "🌅", Malam = "🌙", Hujan = "🌧️", Kabut = "🌫️"}
 
-- ===== Objek suasana (dibuat oleh script server) =====
local atmosfer = Lighting:WaitForChild("Atmosphere", 30)
local koreksi = Lighting:FindFirstChildOfClass("ColorCorrectionEffect") or Lighting:WaitForChild("ColorCorrection", 10)
local bloom = Lighting:FindFirstChildOfClass("BloomEffect")
local awan = terrain:FindFirstChildOfClass("Clouds")
 
local lampuSkala = 1
local kunangSkala = 0.6
local kabutSkala = 0.6
local sedangHujan = false
local suasanaAktif = nil
local versiPindah = 0
 
local function tween(obj, props)
    if obj then
        TweenService:Create(obj, TweenInfo.new(DURASI, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), props):Play()
    end
end
 
local function jarakJam(dari, ke)
    return ((ke - dari + 12) % 24) - 12 -- jalur terpendek
end
 
-- ===== Lampu berkedip =====
local daftarLampu = {}
local function daftarkanLampu(l)
    if l:IsA("PointLight") then
        daftarLampu[l] = {dasar = l:GetAttribute("Dasar") or l.Brightness, bibit = math.random() * 100}
    end
end
for _, l in ipairs(CollectionService:GetTagged("LampuKedip")) do
    daftarkanLampu(l)
end
CollectionService:GetInstanceAddedSignal("LampuKedip"):Connect(daftarkanLampu)
CollectionService:GetInstanceRemovedSignal("LampuKedip"):Connect(function(l)
    daftarLampu[l] = nil
end)
 
local waktuKedip = 0
RunService.Heartbeat:Connect(function(dt)
    waktuKedip += dt
    if waktuKedip < 0.1 then
        return
    end
    waktuKedip = 0
    local t = os.clock()
    for l, d in pairs(daftarLampu) do
        if l.Parent then
            local n = math.clamp(math.noise(t * 2.2, d.bibit), -0.5, 0.5)
            l.Brightness = d.dasar * lampuSkala * (1 + n * 0.5)
        else
            daftarLampu[l] = nil
        end
    end
end)
 
-- ===== Kunang-kunang & kabut =====
local function aturEmitter(tag, skala)
    for _, e in ipairs(CollectionService:GetTagged(tag)) do
        if e:IsA("ParticleEmitter") then
            e.Rate = (e:GetAttribute("RateDasar") or 10) * skala
        end
    end
end
CollectionService:GetInstanceAddedSignal("Kunang"):Connect(function()
    aturEmitter("Kunang", kunangSkala)
end)
CollectionService:GetInstanceAddedSignal("Kabut"):Connect(function()
    aturEmitter("Kabut", kabutSkala)
end)
 
-- ===== HUJAN: tetesan, riak cipratan, dan genangan becek (semua lokal) =====
local JUMLAH_TETES = 420      -- banyaknya garis hujan. HP berat: kecilkan (mis. 250)
local JARI_HUJAN = 45         -- hujan turun sejauh ini di sekitar kamera
local KECEPATAN_TETES = 85
local JUMLAH_RIAK = 70
local MAKS_GENANGAN = 70
 
local folderHujan = Instance.new("Folder")
folderHujan.Name = "HujanLokal"
folderHujan.Parent = workspace
 
local acak = Random.new()
local paramHujan = RaycastParams.new()
paramHujan.FilterType = Enum.RaycastFilterType.Exclude
 
local function segarkanSaringan()
    local abaikan = {folderHujan}
    for _, p in ipairs(Players:GetPlayers()) do
        if p.Character then
            table.insert(abaikan, p.Character)
        end
    end
    paramHujan.FilterDescendantsInstances = abaikan
end
 
local function bagianHujan(ukuran, warna, bahan, bentuk)
    local p = Instance.new("Part")
    p.Shape = bentuk or Enum.PartType.Block
    p.Size = ukuran
    p.Color = warna
    p.Material = bahan
    p.Anchored = true
    p.CanCollide = false
    p.CanTouch = false
    p.CanQuery = false
    p.CastShadow = false
    p.Transparency = 1
    p.CFrame = CFrame.new(0, -500, 0)
    p.Parent = folderHujan
    return p
end
 
local tetes, riak = {}, {}
local bagianTetes, posisiTetes = {}, {}
local nomorRiak = 0
local aktifSebelumnya = false
 
local function siapkanHujan()
    if #tetes > 0 then
        return
    end
    for i = 1, JUMLAH_TETES do
        local p = bagianHujan(Vector3.new(0.07, acak:NextNumber(1.8, 3.2), 0.07), Color3.fromRGB(205, 220, 238), Enum.Material.SmoothPlastic)
        tetes[i] = {p = p, x = 0, y = -500, z = 0, dasar = 0, baru = true}
        bagianTetes[i] = p
    end
    for i = 1, JUMLAH_RIAK do
        local p = bagianHujan(Vector3.new(0.04, 0.2, 0.2), Color3.fromRGB(220, 232, 245), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
        riak[i] = {p = p, umur = 1}
    end
end
 
local function buatRiak(pos)
    nomorRiak = nomorRiak % #riak + 1
    local r = riak[nomorRiak]
    r.umur = 0
    r.pos = pos
end
 
local function ulangTetes(d, pusat, awal)
    local sdt = acak:NextNumber(0, math.pi * 2)
    local r = math.sqrt(acak:NextNumber()) * JARI_HUJAN
    d.x, d.z = pusat.X + math.cos(sdt) * r, pusat.Z + math.sin(sdt) * r
    local atas = pusat.Y + 30
    local hit = workspace:Raycast(Vector3.new(d.x, atas, d.z), Vector3.new(0, -120, 0), paramHujan) -- berhenti di atap / tanah / air
    d.dasar = hit and hit.Position.Y or atas - 90
    d.y = awal and acak:NextNumber(math.min(d.dasar, atas - 1), atas) or atas + acak:NextNumber(0, 8)
end
 
-- ----- genangan becek -----
local genangan = {} -- [kunci petak] = {bagian, x, z, r, y}
local jumlahGenangan = 0
local basah = 0     -- 0 = kering, 1 = becek penuh
 
local function buatGenangan(kunci, x, z, atas)
    local hit = workspace:Raycast(Vector3.new(x, atas, z), Vector3.new(0, -60, 0), paramHujan)
    local g = {bagian = {}, x = x, z = z, r = 0, y = 0}
    genangan[kunci] = g
    if not hit or hit.Material == Enum.Material.Water or hit.Normal.Y < 0.95 or hit.Position.Y < -0.8 then
        return
    end
    local diKayu = hit.Instance ~= terrain
    if diKayu and (hit.Instance.Size.X < 2 or hit.Instance.Size.Z < 1) then
        return
    end
    local warna = diKayu and Color3.fromRGB(120, 135, 150) or Color3.fromRGB(78, 66, 54)
    local sb = hit.Normal:Cross(Vector3.xAxis).Unit
    local dasar = CFrame.fromMatrix(hit.Position, hit.Normal, sb) -- sumbu silinder tegak lurus permukaan
    local besar = diKayu and acak:NextNumber(1, 2.2) or acak:NextNumber(2.5, 5.5)
    g.r, g.y = besar, hit.Position.Y
    for i = 1, 3 do
        local d = besar * (i == 1 and 1 or acak:NextNumber(0.45, 0.75))
        local p = bagianHujan(Vector3.new(0.06, d, d), warna, Enum.Material.Glass, Enum.PartType.Cylinder)
        p.Reflectance = 0.22
        local geser = i == 1 and Vector3.zero or Vector3.new(acak:NextNumber(-0.4, 0.4) * besar, 0, acak:NextNumber(-0.4, 0.4) * besar)
        p.CFrame = dasar + geser + hit.Normal * (0.04 + i * 0.006)
        table.insert(g.bagian, p)
    end
    jumlahGenangan += 1
end
 
local function hapusGenangan(kunci)
    local g = genangan[kunci]
    if g then
        if #g.bagian > 0 then
            jumlahGenangan -= 1
        end
        for _, p in ipairs(g.bagian) do
            p:Destroy()
        end
        genangan[kunci] = nil
    end
end
 
local PETAK = 11
local function aturGenangan(pusat)
    for kunci, g in pairs(genangan) do
        if (g.x - pusat.X) ^ 2 + (g.z - pusat.Z) ^ 2 > 75 * 75 then
            hapusGenangan(kunci)
        end
    end
    if not sedangHujan then
        return
    end
    local cx, cz = math.floor(pusat.X / PETAK), math.floor(pusat.Z / PETAK)
    for i = -5, 5 do
        for k = -5, 5 do
            local gx, gz = cx + i, cz + k
            local kunci = gx .. "_" .. gz
            if not genangan[kunci] and jumlahGenangan < MAKS_GENANGAN then
                local g = Random.new(gx * 7919 + gz * 104729 + 17) -- tempat genangan selalu sama
                if g:NextNumber() < 0.5 then
                    buatGenangan(kunci, (gx + g:NextNumber()) * PETAK, (gz + g:NextNumber()) * PETAK, pusat.Y + 6)
                end
            end
        end
    end
end
 
-- tanah menjadi lebih gelap saat basah
local WARNA_TANAH = {Enum.Material.Grass, Enum.Material.LeafyGrass, Enum.Material.Ground, Enum.Material.Sand, Enum.Material.Rock, Enum.Material.Slate, Enum.Material.Mud}
local warnaKering = {}
local basahTerpasang = 0
local function gelapkanTanah()
    if math.abs(basah - basahTerpasang) < 0.1 and not (basah == 0 and basahTerpasang ~= 0) then
        return
    end
    basahTerpasang = basah
    pcall(function()
        for _, m in ipairs(WARNA_TANAH) do
            warnaKering[m] = warnaKering[m] or terrain:GetMaterialColor(m)
            terrain:SetMaterialColor(m, warnaKering[m]:Lerp(Color3.new(0, 0, 0), 0.28 * basah))
        end
    end)
end
 
local waktuGenangan, waktuInjak = 0, 0
RunService.RenderStepped:Connect(function(dt)
    local kamera = workspace.CurrentCamera
    if not kamera then
        return
    end
    dt = math.min(dt, 0.05)
    local char = player.Character
    local akar = char and char:FindFirstChild("HumanoidRootPart")
    local pusat = kamera.CFrame.Position
 
    if sedangHujan then
        siapkanHujan()
        basah = math.min(1, basah + dt / 8)
    else
        basah = math.max(0, basah - dt / 20)
    end
 
    -- tetesan
    if sedangHujan then
        local mulai = not aktifSebelumnya
        if mulai then
            segarkanSaringan()
        end
        local miring = CFrame.Angles(0, 0, 0.1)
        for i, d in ipairs(tetes) do
            d.y -= KECEPATAN_TETES * dt
            d.x += KECEPATAN_TETES * 0.1 * dt
            local jauh = (d.x - pusat.X) ^ 2 + (d.z - pusat.Z) ^ 2 > (JARI_HUJAN + 15) ^ 2
            if mulai or jauh then
                ulangTetes(d, pusat, true)
            elseif d.y <= d.dasar then
                if i % 3 == 0 and d.dasar > pusat.Y - 40 then
                    buatRiak(Vector3.new(d.x, d.dasar + 0.08, d.z))
                end
                ulangTetes(d, pusat, false)
            end
            d.p.Transparency = 0.35
            posisiTetes[i] = miring + Vector3.new(d.x, d.y, d.z)
        end
        workspace:BulkMoveTo(bagianTetes, posisiTetes, Enum.BulkMoveMode.FireCFrameChanged)
    elseif aktifSebelumnya then
        for _, d in ipairs(tetes) do
            d.p.Transparency = 1
        end
    end
    aktifSebelumnya = sedangHujan
 
    -- riak cipratan melebar lalu hilang
    for _, r in ipairs(riak) do
        if r.umur < 1 then
            r.umur += dt * 3
            local u = math.min(r.umur, 1)
            local d = 0.25 + u * 1.3
            r.p.Size = Vector3.new(0.04, d, d)
            r.p.CFrame = CFrame.new(r.pos) * CFrame.Angles(0, 0, math.pi / 2)
            r.p.Transparency = 0.45 + u * 0.55
        end
    end
 
    -- genangan muncul pelan-pelan, mengering setelah hujan berhenti
    waktuGenangan += dt
    if waktuGenangan > 0.5 then
        waktuGenangan = 0
        segarkanSaringan()
        aturGenangan(akar and akar.Position or pusat)
        for kunci, g in pairs(genangan) do
            if basah == 0 then
                hapusGenangan(kunci)
            else
                for _, p in ipairs(g.bagian) do
                    p.Transparency = 1 - 0.7 * basah
                end
            end
        end
        gelapkanTanah()
    end
 
    -- cipratan saat berjalan di genangan
    waktuInjak += dt
    if waktuInjak > 0.18 and basah > 0.3 and akar and akar.AssemblyLinearVelocity.Magnitude > 4 and #riak > 0 then
        waktuInjak = 0
        for _, g in pairs(genangan) do
            local dy = akar.Position.Y - g.y
            if g.r > 0 and dy > 0 and dy < 5 and (g.x - akar.Position.X) ^ 2 + (g.z - akar.Position.Z) ^ 2 < (g.r * 0.7) ^ 2 then
                for _ = 1, 3 do
                    buatRiak(Vector3.new(akar.Position.X + acak:NextNumber(-1, 1), g.y + 0.15, akar.Position.Z + acak:NextNumber(-1, 1)))
                end
                break
            end
        end
    end
end)
 
-- ===== Suara latar =====
local suara = {}
for nama, id in pairs(ID_SUARA) do
    if id and id ~= 0 then
        local s = Instance.new("Sound")
        s.Name = "Latar_" .. nama
        s.SoundId = "rbxassetid://" .. tostring(id)
        s.Looped = true
        s.Volume = 0
        s.Parent = workspace
        s:Play()
        suara[nama] = s
    end
end
 
-- ===== Terapkan suasana =====
local tombolSuasana = {}
 
local function terapkan(p, langsung)
    suasanaAktif = p.nama
    versiPindah += 1
    local saya = versiPindah
 
    lampuSkala = p.lampu
    kunangSkala = p.kunang
    kabutSkala = p.kabut
    sedangHujan = p.hujan
    aturEmitter("Kunang", kunangSkala)
    aturEmitter("Kabut", kabutSkala)
 
    for nama, s in pairs(suara) do
        local v = (VOLUME_SUARA[p.nama] and VOLUME_SUARA[p.nama][nama]) or 0
        TweenService:Create(s, TweenInfo.new(langsung and 0 or DURASI), {Volume = v}):Play()
    end
 
    local propsLight = {
    Brightness = p.terang, Ambient = p.ambient, OutdoorAmbient = p.luar,
    ColorShift_Top = p.geserAtas, ExposureCompensation = p.eksposur,
    }
    if langsung then
        Lighting.ClockTime = p.jam
        for k, v in pairs(propsLight) do
            Lighting[k] = v
        end
        for k, v in pairs(p.atm) do
            atmosfer[k] = v
        end
        for k, v in pairs(p.warna) do
            koreksi[k] = v
        end
        if bloom then
            for k, v in pairs(p.bloom) do
                bloom[k] = v
            end
        end
        if awan then
            for k, v in pairs(p.awan) do
                awan[k] = v
            end
        end
    else
        tween(Lighting, propsLight)
        tween(atmosfer, p.atm)
        tween(koreksi, p.warna)
        tween(bloom, p.bloom)
        tween(awan, p.awan)
        -- jam bergerak lewat jalur terpendek supaya tidak "melompati" siang
        task.spawn(function()
            local mulai = Lighting.ClockTime
            local selisih = jarakJam(mulai, p.jam)
            local t0 = os.clock()
            while os.clock() - t0 < DURASI and versiPindah == saya do
                local a = TweenService:GetValue((os.clock() - t0) / DURASI, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
                Lighting.ClockTime = (mulai + selisih * a) % 24
                RunService.Heartbeat:Wait()
            end
            if versiPindah == saya then
                Lighting.ClockTime = p.jam
            end
        end)
    end
 
    for nama, b in pairs(tombolSuasana) do
        b.BackgroundColor3 = (nama == p.nama) and Color3.fromRGB(214, 140, 60) or Color3.fromRGB(40, 40, 48)
    end
end
 
-- ===== Tombol suasana di kanan atas, sejajar tombol Roblox =====
for _, nama in ipairs({"SuasanaGui", "SuasanaMenuGui"}) do
    local lama = playerGui:FindFirstChild(nama)
    if lama then
        lama:Destroy()
    end
end
 
local function sudut(o, r)
    local c = Instance.new("UICorner")
    c.CornerRadius = r
    c.Parent = o
end
 
local gui = Instance.new("ScreenGui")
gui.Name = "SuasanaGui"
gui.ResetOnSpawn = false
gui.DisplayOrder = 9
pcall(function()
    gui.ScreenInsets = Enum.ScreenInsets.TopbarSafeInsets
end)
gui.Parent = playerGui
 
local tombolUtama = Instance.new("TextButton")
tombolUtama.AnchorPoint = Vector2.new(1, 1)
tombolUtama.Position = UDim2.new(1, -8, 1, -2)
tombolUtama.Size = UDim2.new(0, 44, 0, 44)
tombolUtama.BackgroundColor3 = Color3.fromRGB(18, 18, 21)
tombolUtama.BackgroundTransparency = 0.08
tombolUtama.BorderSizePixel = 0
tombolUtama.TextSize = 22
tombolUtama.TextColor3 = Color3.new(1, 1, 1)
tombolUtama.Text = IKON.Senja
tombolUtama.Parent = gui
sudut(tombolUtama, UDim.new(1, 0))
 
-- daftar pilihan muncul di bawah tombol
local guiMenu = Instance.new("ScreenGui")
guiMenu.Name = "SuasanaMenuGui"
guiMenu.ResetOnSpawn = false
guiMenu.DisplayOrder = 10
guiMenu.Parent = playerGui
 
local menu = Instance.new("Frame")
menu.AnchorPoint = Vector2.new(1, 0)
menu.Position = UDim2.new(1, -8, 0, 4)
menu.Size = UDim2.new(0, 130, 0, #SUASANA * 40 + 6)
menu.BackgroundColor3 = Color3.fromRGB(18, 18, 22)
menu.BackgroundTransparency = 0.15
menu.BorderSizePixel = 0
menu.Visible = false
menu.Parent = guiMenu
sudut(menu, UDim.new(0, 10))
 
-- hanya satu menu terbuka (menu Server & Tas memakai sinyal yang sama)
local bukaMenu = player:FindFirstChild("BukaMenu")
if not bukaMenu then
    bukaMenu = Instance.new("StringValue")
    bukaMenu.Name = "BukaMenu"
    bukaMenu.Parent = player
end
bukaMenu.Changed:Connect(function(nilai)
    menu.Visible = nilai == "suasana"
end)
tombolUtama.Activated:Connect(function()
    bukaMenu.Value = (bukaMenu.Value == "suasana") and "" or "suasana"
end)
 
for i, p in ipairs(SUASANA) do
    local b = Instance.new("TextButton")
    b.Name = p.nama
    b.Position = UDim2.new(0, 6, 0, 6 + (i - 1) * 40)
    b.Size = UDim2.new(1, -12, 0, 34)
    b.BackgroundColor3 = Color3.fromRGB(40, 40, 48)
    b.TextColor3 = Color3.new(1, 1, 1)
    b.Font = Enum.Font.GothamBold
    b.TextSize = 15
    b.Text = IKON[p.nama] .. "  " .. p.nama
    b.BorderSizePixel = 0
    b.Parent = menu
    sudut(b, UDim.new(0, 7))
    tombolSuasana[p.nama] = b
    b.Activated:Connect(function()
        if suasanaAktif ~= p.nama then
            terapkan(p, false)
        end
        tombolUtama.Text = IKON[p.nama]
        bukaMenu.Value = ""
    end)
end
 
if atmosfer and koreksi then
    terapkan(SUASANA[1], true)
end

