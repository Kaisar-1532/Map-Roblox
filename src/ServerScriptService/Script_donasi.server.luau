-- Script biasa KETIGA: taruh di ServerScriptService (di samping ScriptServer_Peta & ScriptServer_Alam).
-- Setiap pemain yang masuk mendapat item "Toples Donasi" di Backpack.
-- Saat toples dikeluarkan (di-equip), pemain lain bisa mendekat lalu menekan tombol "Donasi";
-- panel tombol 10 / 20 / 50 / 100 / 500 Robux muncul di layar pendonor.
--
-- Memakai fitur resmi Roblox "Robux Transfers":
--   * pendonor harus pelanggan Roblox Plus
--   * 10 sampai 500 Robux per kiriman
--   * 90% untuk pemilik toples, 10% untuk pembuat game
-- Konfirmasi dan pemindahan Robux sepenuhnya diurus jendela resmi Roblox.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MarketplaceService = game:GetService("MarketplaceService")

-- ===== PENGATURAN =====
local JUMLAH_DONASI = {10, 20, 50, 100, 500} -- batas Roblox: 10 sampai 500
local JARAK_MAKS = 25         -- jarak maksimum pendonor ke pemilik toples (stud)
-- =======================

local sah = {}
for _, n in ipairs(JUMLAH_DONASI) do
    sah[n] = true
end

local remote = ReplicatedStorage:FindFirstChild("DonasiEvent")
if remote then
    remote:Destroy()
end
remote = Instance.new("RemoteEvent")
remote.Name = "DonasiEvent"
remote.Parent = ReplicatedStorage

local NAMA_ALAT = "Toples Donasi"
local terakhir = {} -- anti-spam per pemain
local menunggu = {} -- kiriman yang belum dikonfirmasi: menunggu[id] = data

local function formatAngka(n)
    local s = tostring(n)
    local hasil = s:reverse():gsub("(%d%d%d)", "%1."):reverse()
    if hasil:sub(1, 1) == "." then
        hasil = hasil:sub(2)
    end
    return hasil
end

local function bangunToples()
    local alat = Instance.new("Tool")
    alat.Name = NAMA_ALAT
    alat.ToolTip = "Keluarkan toples agar pemain lain bisa berdonasi"
    alat.CanBeDropped = false
    alat.RequiresHandle = true
    alat.Grip = CFrame.new(0, -0.3, 0) * CFrame.Angles(0, 0, math.pi / 2)
    
    local handle = Instance.new("Part")
    handle.Name = "Handle"
    handle.Shape = Enum.PartType.Cylinder
    handle.Size = Vector3.new(1.9, 1.5, 1.5) -- sumbu panjang = X, nanti diputar tegak oleh Grip
    handle.Color = Color3.fromRGB(190, 225, 240)
    handle.Material = Enum.Material.Glass
    handle.Transparency = 0.45
    handle.CanCollide = false
    handle.Parent = alat
    
    local function tempel(p, offset)
        p.CFrame = handle.CFrame * offset
        p.CanCollide = false
        p.Massless = true
        p.Anchored = false
        p.Parent = alat
        local w = Instance.new("WeldConstraint")
        w.Part0 = handle
        w.Part1 = p
        w.Parent = p
    end
    
    -- tutup toples
    local tutup = Instance.new("Part")
    tutup.Name = "Tutup"
    tutup.Shape = Enum.PartType.Cylinder
    tutup.Size = Vector3.new(0.35, 1.7, 1.7)
    tutup.Color = Color3.fromRGB(214, 150, 60)
    tutup.Material = Enum.Material.Metal
    tempel(tutup, CFrame.new(1.1, 0, 0))
    
    -- koin di dalam
    for i = 1, 5 do
        local koin = Instance.new("Part")
        koin.Name = "Koin"
        koin.Shape = Enum.PartType.Cylinder
        koin.Size = Vector3.new(0.12, 0.7, 0.7)
        koin.Color = Color3.fromRGB(255, 205, 90)
        koin.Material = Enum.Material.Metal
        tempel(koin, CFrame.new(-0.7 + i * 0.22, ((i % 2) - 0.5) * 0.3, ((i % 3) - 1) * 0.25) * CFrame.Angles(math.random() * 0.8, 0, math.random() * 0.8))
    end
    
    -- label di atas kepala pemilik (hanya muncul saat toples dikeluarkan)
    local bb = Instance.new("BillboardGui")
    bb.Name = "LabelToples"
    bb.Size = UDim2.new(0, 200, 0, 46)
    bb.StudsOffset = Vector3.new(0, 3.6, 0)
    bb.MaxDistance = 60
    bb.AlwaysOnTop = true
    bb.Enabled = false
    bb.Parent = handle
    local tl = Instance.new("TextLabel")
    tl.Name = "Teks"
    tl.Size = UDim2.new(1, 0, 1, 0)
    tl.BackgroundTransparency = 0.35
    tl.BackgroundColor3 = Color3.fromRGB(20, 20, 24)
    tl.TextColor3 = Color3.fromRGB(255, 225, 140)
    tl.Font = Enum.Font.GothamBold
    tl.TextScaled = true
    tl.Text = "Toples Donasi"
    tl.Parent = bb
    local uc = Instance.new("UICorner")
    uc.CornerRadius = UDim.new(0, 8)
    uc.Parent = tl
    
    -- tombol "Donasi" untuk pemain lain
    local pp = Instance.new("ProximityPrompt")
    pp.Name = "PromptDonasi"
    pp.ActionText = "Donasi"
    pp.ObjectText = NAMA_ALAT
    pp.HoldDuration = 0
    pp.MaxActivationDistance = 14
    pp.RequiresLineOfSight = false
    pp.Enabled = false
    pp.Parent = handle
    
    return alat, handle, bb, tl, pp
end

local function terkumpul(pemain)
    local ls = pemain:FindFirstChild("leaderstats")
    return ls and ls:FindFirstChild("Donasi")
end

local function tokoPemegang(pemain)
    -- toples sedang dikeluarkan jika ada di Character
    local char = pemain.Character
    return char and char:FindFirstChild(NAMA_ALAT)
end

local function berikanToples(pemain)
    local lama = pemain.Backpack:FindFirstChild(NAMA_ALAT)
    if lama then
        lama:Destroy()
    end
    local char = pemain.Character
    if char then
        local dipegang = char:FindFirstChild(NAMA_ALAT)
        if dipegang then
            dipegang:Destroy()
        end
    end
    
    local alat, handle, bb, tl, pp = bangunToples()
    local donasi = terkumpul(pemain)
    
    local function segarkan()
        if donasi then
            tl.Text = pemain.DisplayName .. "  •  Donasi: " .. formatAngka(donasi.Value)
        end
    end
    segarkan()
    if donasi then
        donasi.Changed:Connect(segarkan)
    end
    
    alat.Equipped:Connect(function()
        bb.Enabled = true
        pp.Enabled = true
        segarkan()
    end)
    alat.Unequipped:Connect(function()
        bb.Enabled = false
        pp.Enabled = false
        remote:FireAllClients("tutup", pemain.UserId)
    end)
    
    pp.Triggered:Connect(function(pendonor)
        if pendonor == pemain then
            remote:FireClient(pendonor, "pesan", "Ini toples milikmu. Minta pemain lain berdonasi!")
            return
        end
        remote:FireClient(pendonor, "buka", pemain.UserId, pemain.DisplayName, JUMLAH_DONASI)
    end)
    
    alat.Parent = pemain.Backpack
end

remote.OnServerEvent:Connect(function(pendonor, aksi, idPemilik, jumlah)
    if aksi ~= "donasi" or typeof(idPemilik) ~= "number" or typeof(jumlah) ~= "number" then
        return
    end
    if not sah[jumlah] then
        return
    end
    local sekarang = os.clock()
    if terakhir[pendonor] and sekarang - terakhir[pendonor] < 2 then
        return
    end
    terakhir[pendonor] = sekarang
    
    local pemilik = Players:GetPlayerByUserId(idPemilik)
    if not pemilik or pemilik == pendonor then
        remote:FireClient(pendonor, "pesan", "Pemain tidak ditemukan.")
        return
    end
    if not tokoPemegang(pemilik) then
        remote:FireClient(pendonor, "tutup", idPemilik)
        remote:FireClient(pendonor, "pesan", "Toples sudah disimpan.")
        return
    end
    local c1 = pendonor.Character and pendonor.Character:FindFirstChild("HumanoidRootPart")
    local c2 = pemilik.Character and pemilik.Character:FindFirstChild("HumanoidRootPart")
    if not c1 or not c2 or (c1.Position - c2.Position).Magnitude > JARAK_MAKS then
        remote:FireClient(pendonor, "tutup", idPemilik)
        remote:FireClient(pendonor, "pesan", "Terlalu jauh dari pemilik toples.")
        return
    end
    -- buka jendela konfirmasi resmi Roblox
    local ok, hasil = pcall(function()
        return MarketplaceService:PromptRobuxTransferAsync(pendonor, pemilik.UserId, jumlah)
    end)
    if ok and hasil then
        menunggu[hasil] = {pendonor = pendonor.UserId, pemilik = pemilik.UserId, jumlah = jumlah}
    else
        warn("[Donasi] gagal membuka kiriman Robux: " .. tostring(hasil))
        remote:FireClient(pendonor, "pesan", "Gagal. Kirim Robux butuh Roblox Plus.")
    end
end)

-- Dipanggil Roblox setelah Robux benar-benar terkirim
local function pasangResi(jenis, fungsi)
    local ok, err = pcall(function()
        MarketplaceService:BindReceiptHandler(jenis, fungsi)
    end)
    if not ok then
        warn("[Donasi] gagal memasang penerima resi: " .. tostring(err))
    end
end

pasangResi(Enum.ReceiptType.RobuxTransferSender, function(resi)
    local data = menunggu[resi.TransferRequestId]
    if data then
        menunggu[resi.TransferRequestId] = nil
        local pendonor = Players:GetPlayerByUserId(data.pendonor)
        local pemilik = Players:GetPlayerByUserId(data.pemilik)
        local namaPendonor = pendonor and pendonor.DisplayName or "Seseorang"
        if pemilik then
            local masuk = terkumpul(pemilik)
            if masuk then
                masuk.Value += data.jumlah
            end
            remote:FireClient(pemilik, "pesan", namaPendonor .. " mengirim " .. formatAngka(data.jumlah) .. " Robux padamu!")
        end
        if pendonor then
            remote:FireClient(pendonor, "pesan", "Donasi " .. formatAngka(data.jumlah) .. " Robux terkirim!")
        end
    end
    return Enum.ReceiptDecision.Processed
end)

pasangResi(Enum.ReceiptType.RobuxTransferReceiver, function()
    return Enum.ReceiptDecision.Processed -- angka sudah dicatat lewat resi pengirim
end)

local function pemainMasuk(p)
    local ls = p:FindFirstChild("leaderstats") or Instance.new("Folder")
    ls.Name = "leaderstats"
    local donasi = Instance.new("IntValue")
    donasi.Name = "Donasi"
    donasi.Value = 0
    donasi.Parent = ls
    ls.Parent = p
    
    -- toples dibagikan tiap kali karakter muncul (juga setelah mati)
    p.CharacterAdded:Connect(function()
        task.wait(0.5)
        if p.Parent then
            berikanToples(p)
        end
    end)
    if p.Character then
        task.spawn(berikanToples, p)
    end
    
end

Players.PlayerAdded:Connect(pemainMasuk)
for _, p in ipairs(Players:GetPlayers()) do
    task.spawn(pemainMasuk, p)
end
Players.PlayerRemoving:Connect(function(p)
    terakhir[p] = nil
end)

