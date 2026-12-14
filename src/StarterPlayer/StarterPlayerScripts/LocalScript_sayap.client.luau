-- LocalScript: taruh di StarterPlayer > StarterPlayerScripts. Beri nama "LocalScript_Fitur".
-- PERBAIKAN BARU:
--  1) Kecepatan terbang sayap dipercepat (TERBANG_CEPAT = 78, TERBANG_NAIK = 42).
--  2) FIX BUG FREECAM & REKAMAN ROBLOX PC:
--     - ScreenOrientation hanya dipaksa pada perangkat sentuh (bukan PC).
--     - Mode Rekam Aman (📷 / F2) hanya menyembunyikan HUD map sendiri tanpa mematikan GUI "Freecam" ataupun tombol Media/Captures Roblox!
--     - Tersedia FreeCam bawaan peta (F3 / tombol di panel kamera) + Mode Screenshot Bersih Total.
 
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local UserInputService = game:GetService("UserInputService")
local StarterGui = game:GetService("StarterGui")
 
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
 
-- Paksa landscape HANYA di HP/tablet agar viewport PC tidak terganggu
if UserInputService.TouchEnabled then
    pcall(function()
        playerGui.ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor
    end)
end
 
local TERBANG_CEPAT = 78   -- kecepatan maju dipercepat agar lebih seru (dan menantang Basoka)
local TERBANG_NAIK = 42    -- kecepatan naik / turun
local TINGGI_MAKS = 240
 
local GELAP = Color3.fromRGB(18, 18, 22)
local ABU = Color3.fromRGB(40, 40, 48)
local JINGGA = Color3.fromRGB(214, 140, 60)
 
for _, nama in ipairs({"FiturAtasGui", "FiturGui", "FotoGui"}) do
    local lama = playerGui:FindFirstChild(nama)
    if lama then
        lama:Destroy()
    end
end
 
local function layar(nama, atas)
    local g = Instance.new("ScreenGui")
    g.Name = nama
    g.ResetOnSpawn = false
    g.DisplayOrder = 9
    g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    if atas then
        pcall(function()
            g.ScreenInsets = Enum.ScreenInsets.TopbarSafeInsets
        end)
    end
    g.Parent = playerGui
    return g
end
 
local guiAtas = layar("FiturAtasGui", true)
local gui = layar("FiturGui", false)
 
local function sudut(o, r)
    local c = Instance.new("UICorner")
    c.CornerRadius = r or UDim.new(0, 8)
    c.Parent = o
end
 
local function tombol(induk, teks, pos, ukuran, warna)
    local b = Instance.new("TextButton")
    b.Position = pos
    b.Size = ukuran
    b.BackgroundColor3 = warna or ABU
    b.BorderSizePixel = 0
    b.Text = teks
    b.TextColor3 = Color3.new(1, 1, 1)
    b.Font = Enum.Font.GothamBold
    b.TextSize = 15
    b.Parent = induk
    sudut(b)
    return b
end
 
local function tombolBulat(ikon, geser)
    local b = tombol(guiAtas, ikon, UDim2.new(1, geser, 1, -2), UDim2.new(0, 44, 0, 44), Color3.fromRGB(18, 18, 21))
    b.AnchorPoint = Vector2.new(1, 1)
    b.BackgroundTransparency = 0.08
    b.TextSize = 22
    b:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(1, 0)
    return b
end
 
-- Urutan kanan ke kiri: Suasana (-8), Tas (-60), Server (-112), Kamera (-164), Track/Profil (-216), Admin (-268), Title (-320)
local btnServer = tombolBulat("🌐", -112)
local btnTas = tombolBulat("🎒", -60)
local btnFoto = tombolBulat("📷", -164)
 
local bukaMenu = player:FindFirstChild("BukaMenu")
if not bukaMenu then
    bukaMenu = Instance.new("StringValue")
    bukaMenu.Name = "BukaMenu"
    bukaMenu.Parent = player
end
 
local function panel(judul)
    local f = Instance.new("Frame")
    f.AnchorPoint = Vector2.new(1, 0)
    f.Position = UDim2.new(1, -8, 0, 4)
    f.Size = UDim2.new(0, 280, 0.65, 0)
    f.BackgroundColor3 = GELAP
    f.BackgroundTransparency = 0.1
    f.BorderSizePixel = 0
    f.Visible = false
    f.Active = true
    f.ZIndex = 1
    f.Parent = gui
    sudut(f, UDim.new(0, 12))
    local j = Instance.new("TextLabel")
    j.BackgroundTransparency = 1
    j.Position = UDim2.new(0, 10, 0, 4)
    j.Size = UDim2.new(1, -20, 0, 26)
    j.Text = judul
    j.TextColor3 = Color3.fromRGB(255, 225, 140)
    j.Font = Enum.Font.GothamBold
    j.TextSize = 16
    j.TextXAlignment = Enum.TextXAlignment.Left
    j.Parent = f
    local isi = Instance.new("ScrollingFrame")
    isi.Position = UDim2.new(0, 8, 0, 34)
    isi.Size = UDim2.new(1, -16, 1, -42)
    isi.BackgroundTransparency = 1
    isi.BorderSizePixel = 0
    isi.ScrollBarThickness = 4
    isi.CanvasSize = UDim2.new()
    isi.AutomaticCanvasSize = Enum.AutomaticSize.Y
    isi.Parent = f
    local urut = Instance.new("UIListLayout")
    urut.Padding = UDim.new(0, 6)
    urut.SortOrder = Enum.SortOrder.LayoutOrder
    urut.Parent = isi
    return f, isi
end
 
local function kosongkan(isi)
    for _, o in ipairs(isi:GetChildren()) do
        if o:IsA("GuiObject") then
            o:Destroy()
        end
    end
end
 
local function baris(isi, teks, tinggi, warna, urutan)
    local b = tombol(isi, teks, UDim2.new(), UDim2.new(1, -6, 0, tinggi), warna)
    b.LayoutOrder = urutan or 0
    b.TextWrapped = true
    b.TextSize = 13
    return b
end
 
local panelServer, isiServer = panel("Pindah Server")
 
-- ===== Server =====
local function muatServer()
    kosongkan(isiServer)
    baris(isiServer, "Memuat...", 32)
    task.spawn(function()
        local daftar = ReplicatedStorage:WaitForChild("DaftarServer", 10)
        local pindah = ReplicatedStorage:WaitForChild("PindahServer", 10)
        if not daftar or not pindah then
            return
        end
        local ok, hasil, pesan = pcall(function()
            return daftar:InvokeServer()
        end)
        kosongkan(isiServer)
        if not ok or not hasil then
            baris(isiServer, (ok and pesan) or "Gagal memuat daftar server.", 52)
        else
            for _, s in ipairs(hasil) do
                local teks = "Server " .. s.nomor .. "  •  " .. s.isi .. "/" .. s.maks
                if s.ini then
                    teks = teks .. "  (kamu di sini)"
                end
                if #s.teman > 0 then
                    teks = teks .. "\n⭐ Teman: " .. table.concat(s.teman, ", ")
                end
                if #s.nama > 0 then
                    teks = teks .. "\n" .. table.concat(s.nama, ", ")
                end
                local warna = s.ini and JINGGA or (#s.teman > 0 and Color3.fromRGB(48, 110, 70) or ABU)
                local b = baris(isiServer, teks, 62, warna, #s.teman > 0 and s.nomor or 100 + s.nomor)
                b.TextTruncate = Enum.TextTruncate.AtEnd
                b.Activated:Connect(function()
                    if s.ini then
                        return
                    end
                    if s.isi >= s.maks then
                        b.Text = "Server " .. s.nomor .. " penuh."
                        return
                    end
                    b.Text = "Pindah ke Server " .. s.nomor .. "..."
                    pindah:FireServer(s.id)
                end)
            end
        end
        if ok and hasil and #hasil <= 1 then
            baris(isiServer, "Belum ada server lain.", 44, GELAP, 500)
        end
        baris(isiServer, "🔄 Muat ulang", 32, ABU, 999).Activated:Connect(muatServer)
    end)
end
 
task.spawn(function()
    local pindah = ReplicatedStorage:WaitForChild("PindahServer", 30)
    if pindah then
        pindah.OnClientEvent:Connect(function(pesan)
            kosongkan(isiServer)
            baris(isiServer, tostring(pesan), 40)
            baris(isiServer, "🔄 Muat ulang", 32, ABU, 999).Activated:Connect(muatServer)
        end)
    end
end)
 
-- ===== Tas: hotbar + inventaris =====
task.spawn(function()
    for _ = 1, 20 do
        if pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.Backpack, false) then
            break
        end
        task.wait(0.5)
    end
end)
 
local JUMLAH_SLOT = 5
local slot = {}
local disimpan = {}
local dikenal = {}
local tasTerbuka = false
 
local hotbar = Instance.new("Frame")
hotbar.AnchorPoint = Vector2.new(0.5, 1)
hotbar.Position = UDim2.new(0.5, 0, 1, -8)
hotbar.Size = UDim2.new(0, JUMLAH_SLOT * 60, 0, 56)
hotbar.BackgroundTransparency = 1
hotbar.Parent = gui
local susunHotbar = Instance.new("UIListLayout")
susunHotbar.FillDirection = Enum.FillDirection.Horizontal
susunHotbar.HorizontalAlignment = Enum.HorizontalAlignment.Center
susunHotbar.Padding = UDim.new(0, 4)
susunHotbar.SortOrder = Enum.SortOrder.LayoutOrder
susunHotbar.Parent = hotbar
 
local inventaris = Instance.new("Frame")
inventaris.AnchorPoint = Vector2.new(0.5, 1)
inventaris.Position = UDim2.new(0.5, 0, 1, -70)
inventaris.Size = UDim2.new(0, 310, 0, 190)
inventaris.BackgroundColor3 = GELAP
inventaris.BackgroundTransparency = 0.2
inventaris.BorderSizePixel = 0
inventaris.Visible = false
inventaris.Active = true
inventaris.Parent = gui
sudut(inventaris)
 
local cari = Instance.new("TextBox")
cari.Position = UDim2.new(0, 8, 0, 8)
cari.Size = UDim2.new(1, -16, 0, 30)
cari.BackgroundColor3 = Color3.fromRGB(90, 90, 96)
cari.BorderSizePixel = 0
cari.PlaceholderText = "Cari"
cari.Text = ""
cari.ClearTextOnFocus = false
cari.TextColor3 = Color3.new(1, 1, 1)
cari.Font = Enum.Font.Gotham
cari.TextSize = 16
cari.Parent = inventaris
sudut(cari, UDim.new(0, 6))
 
local petunjuk = Instance.new("TextLabel")
petunjuk.Position = UDim2.new(0, 8, 1, -22)
petunjuk.Size = UDim2.new(1, -16, 0, 18)
petunjuk.BackgroundTransparency = 1
petunjuk.Text = "Geser barang ke kotak bar (atau ketuk barang, lalu ketuk kotak bar / tekan 1-5)"
petunjuk.TextColor3 = Color3.fromRGB(190, 190, 200)
petunjuk.Font = Enum.Font.Gotham
petunjuk.TextSize = 11
petunjuk.TextWrapped = true
petunjuk.Parent = inventaris
 
local kisi = Instance.new("ScrollingFrame")
kisi.Position = UDim2.new(0, 8, 0, 46)
kisi.Size = UDim2.new(1, -16, 1, -72)
kisi.BackgroundTransparency = 1
kisi.BorderSizePixel = 0
kisi.ScrollBarThickness = 4
kisi.CanvasSize = UDim2.new()
kisi.AutomaticCanvasSize = Enum.AutomaticSize.Y
kisi.Parent = inventaris
local susunKisi = Instance.new("UIGridLayout")
susunKisi.CellSize = UDim2.new(0, 68, 0, 68)
susunKisi.CellPadding = UDim2.new(0, 5, 0, 5)
susunKisi.Parent = kisi
 
local function semuaBarang()
    -- Barang bernama sama (mis. banyak ikan Swordfish) ditumpuk jadi satu kotak dengan angka jumlah.
    -- Alat yang sedang dipegang (Character) didahulukan supaya kotak itu tetap menunjuk alat yang dipakai.
    local peta, daftar, jumlah = {}, {}, {}
    for _, wadah in ipairs({player.Character, player:FindFirstChild("Backpack")}) do
        if wadah then
            for _, o in ipairs(wadah:GetChildren()) do
                if o:IsA("Tool") then
                    if not peta[o.Name] then
                        peta[o.Name] = o
                        table.insert(daftar, o.Name)
                    end
                    jumlah[o.Name] = (jumlah[o.Name] or 0) + 1
                end
            end
        end
    end
    table.sort(daftar)
    return peta, daftar, jumlah
end

local function lencanaJumlah(kotak, n)
    if not n or n <= 1 then
        return
    end
    local l = Instance.new("TextLabel")
    l.Name = "Jumlah"
    l.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
    l.BackgroundTransparency = 0.35
    l.AnchorPoint = Vector2.new(1, 1)
    l.Position = UDim2.new(1, -2, 1, -2)
    l.Size = UDim2.new(0, 0, 0, 14)
    l.AutomaticSize = Enum.AutomaticSize.X
    l.Text = " x" .. n .. " "
    l.TextColor3 = Color3.fromRGB(255, 225, 140)
    l.Font = Enum.Font.GothamBold
    l.TextSize = 11
    l.ZIndex = 3
    l.Parent = kotak
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, 4)
    c.Parent = l
end
 
local function dipakai(alat)
    if alat.Name == "Sayap" then
        return player.Character ~= nil and player.Character:FindFirstChild("SayapTerbang") ~= nil
    end
    return alat.Parent == player.Character
end
 
local function diHotbar(nama)
    for i = 1, JUMLAH_SLOT do
        if slot[i] == nama then
            return i
        end
    end
    return nil
end
 
local function humanoid()
    return player.Character and player.Character:FindFirstChildOfClass("Humanoid")
end
 
local tandaTerakhir = ""
local gambarTas
 
-- ===== Gambar barang: foto (TextureId) atau pratinjau 3D bagian alat di ViewportFrame =====
local function bagianTampak(alat, templatJoran)
    local model
    for _, c in ipairs(alat:GetChildren()) do
        if c:IsA("Model") then model = c break end
    end
    local sumber = Instance.new("Model")
    local hitung = 0
    local function ambil(o)
        local k = o:Clone()
        for _, d in ipairs(k:GetDescendants()) do
            if d:IsA("LuaSourceContainer") or d:IsA("JointInstance") or d:IsA("Constraint") or d:IsA("BillboardGui")
                or d:IsA("Sound") or d:IsA("ParticleEmitter") or d:IsA("Light") then
                d:Destroy()
            end
        end
        k.Parent = sumber
    end
    if templatJoran then
        ambil(templatJoran)
        local bob = sumber:FindFirstChild("Bobber", true)
        if bob then bob:Destroy() end
    elseif model then
        ambil(model)
    else
        for _, c in ipairs(alat:GetChildren()) do
            if c:IsA("BasePart") and c.Transparency < 0.9 then
                ambil(c)
            elseif c:IsA("Model") or c:IsA("Folder") then
                ambil(c)
            end
        end
    end
    for _, d in ipairs(sumber:GetDescendants()) do
        if d:IsA("BasePart") then
            d.Anchored = true
            d.CanCollide = false
            hitung += 1
        end
    end
    if hitung == 0 then
        sumber:Destroy()
        return nil, model ~= nil
    end
    return sumber, model ~= nil
end

local function pasangGambar(kotak, alat)
    -- joran LX: tampilkan model joran yang sama dengan yang dipegang (bukan ikon seni "cincin")
    local templatJoran
    local namaJoran = alat:GetAttribute("LX_FishRod")
    if type(namaJoran) == "string" then
        local lx = ReplicatedStorage:FindFirstChild("LX_Fishing")
        local rods = lx and lx:FindFirstChild("Rods")
        templatJoran = rods and rods:FindFirstChild(namaJoran)
    end
    if alat.TextureId ~= "" and not templatJoran then
        local img = Instance.new("ImageLabel")
        img.Name = "Gambar"
        img.BackgroundTransparency = 1
        img.Image = alat.TextureId
        img.AnchorPoint = Vector2.new(0.5, 0)
        img.Position = UDim2.new(0.5, 0, 0, 3)
        img.Size = UDim2.new(0.7, 0, 0.7, 0)
        img.ScaleType = Enum.ScaleType.Fit
        img.Parent = kotak
        return true
    end
    local ok, sumber, ikan = pcall(bagianTampak, alat, templatJoran)
    if not ok or not sumber then
        return false
    end
    local vp = Instance.new("ViewportFrame")
    vp.Name = "Gambar"
    vp.BackgroundTransparency = 1
    vp.AnchorPoint = Vector2.new(0.5, 0)
    vp.Position = UDim2.new(0.5, 0, 0, 2)
    vp.Size = UDim2.new(1, -6, 0.72, 0)
    vp.Ambient = Color3.fromRGB(190, 190, 190)
    vp.LightColor = Color3.new(1, 1, 1)
    vp.LightDirection = Vector3.new(-0.5, -1, -0.6)
    vp.Parent = kotak
    if ikan then
        -- ikan: putar ke bingkai kanonik (kepala +X, atas +Y) memakai atribut dari MonsterModels
        local m = sumber:FindFirstChildWhichIsA("Model")
        local h, u = m and m:GetAttribute("HeadLocal"), m and m:GetAttribute("UpLocal")
        if m and typeof(h) == "Vector3" and typeof(u) == "Vector3" then
            local B = CFrame.fromMatrix(Vector3.zero, h.Unit, u.Unit, h.Unit:Cross(u.Unit))
            m:PivotTo(CFrame.new(0, 0, 0) * B:Inverse())
        end
    end
    sumber.Parent = vp
    local pusat, besar = sumber:GetBoundingBox()
    local sisi = math.max(besar.X, besar.Y, besar.Z, 0.1)
    local kamera = Instance.new("Camera")
    kamera.FieldOfView = 30
    local jarak = sisi / 2 / math.tan(math.rad(15)) * 1.15
    local arah = ikan and Vector3.new(0.15, 0.25, 1).Unit or Vector3.new(0.7, 0.5, 1).Unit
    if templatJoran then arah = Vector3.new(1, 0.4, 0.8).Unit end
    kamera.CFrame = CFrame.lookAt(pusat.Position + arah * jarak, pusat.Position)
    kamera.Parent = vp
    vp.CurrentCamera = kamera
    return true
end

local function kotakBarang(induk, teks, warna, urutan, alat)
    local b = tombol(induk, teks, UDim2.new(), UDim2.new(0, 56, 0, 56), warna)
    b.LayoutOrder = urutan or 0
    b.TextSize = 12
    b.TextWrapped = true
    b.BackgroundTransparency = 0.15
    if alat and teks ~= "" then
        local adaGambar = pasangGambar(b, alat)
        if adaGambar then
            b.Text = ""
        else
            b.Text = teks -- tanpa pratinjau: nama saja
        end
        local nama = Instance.new("TextLabel")
        nama.Name = "Nama"
        nama.BackgroundTransparency = 1
        nama.AnchorPoint = Vector2.new(0.5, 1)
        nama.Position = UDim2.new(0.5, 0, 1, adaGambar and -1 or 0)
        nama.Size = UDim2.new(1, -4, 0, adaGambar and 22 or 0)
        nama.Visible = adaGambar
        nama.Text = teks
        nama.TextColor3 = Color3.new(1, 1, 1)
        nama.TextStrokeTransparency = 0.3
        nama.Font = Enum.Font.GothamBold
        nama.TextSize = 9
        nama.TextWrapped = true
        nama.TextYAlignment = Enum.TextYAlignment.Bottom
        nama.ZIndex = 2
        nama.Parent = b
        local berat = alat:GetAttribute("Berat")
        if type(berat) == "number" then
            local w = Instance.new("TextLabel")
            w.Name = "Berat"
            w.BackgroundColor3 = Color3.new(0, 0, 0)
            w.BackgroundTransparency = 0.4
            w.AnchorPoint = Vector2.new(0.5, 0)
            w.Position = UDim2.new(0.5, 0, 0, 1)
            w.Size = UDim2.new(0, 0, 0, 12)
            w.AutomaticSize = Enum.AutomaticSize.X
            w.Text = string.format(" %.1f lb ", berat)
            w.TextColor3 = Color3.fromRGB(190, 255, 150)
            w.Font = Enum.Font.GothamBold
            w.TextSize = 10
            w.ZIndex = 3
            w.Parent = b
            local c = Instance.new("UICorner")
            c.CornerRadius = UDim.new(0, 4)
            c.Parent = w
        end
    end
    return b
end
 
local function nomorKecil(kotak, i)
    local n = Instance.new("TextLabel")
    n.Name = "Nomor"
    n.BackgroundTransparency = 1
    n.Position = UDim2.new(0, 4, 0, 1)
    n.Size = UDim2.new(0, 14, 0, 14)
    n.Text = tostring(i)
    n.TextColor3 = Color3.fromRGB(255, 225, 140)
    n.Font = Enum.Font.GothamBold
    n.TextSize = 13
    n.Parent = kotak
end
 

-- ===== Geser (drag) barang antara hotbar <-> inventaris, dan pilih-lalu-tekan angka =====
local pilihan = { nama = nil }      -- barang inventaris yang dipilih (ketuk), menunggu kotak bar / tombol 1-5
local terakhirSeret = 0
local function baruSeret()
    return os.clock() - terakhirSeret < 0.2
end

local function taruhDiSlot(nama, i)
    -- masukkan barang inventaris `nama` ke kotak bar i; isi lama kotak itu pindah ke inventaris
    local lama = slot[i]
    local j = diHotbar(nama)
    if j then
        slot[j] = lama            -- sudah di bar: tukar tempat
    elseif lama then
        disimpan[lama] = true
    end
    slot[i] = nama
    disimpan[nama] = nil
    pilihan.nama = nil
    gambarTas()
end

local function kembaliKeInventaris(i)
    local nama = slot[i]
    if nama then
        local hum = humanoid()
        local alat = semuaBarang()[nama]
        if hum and alat and alat.Parent == player.Character then
            hum:UnequipTools()
        end
        slot[i] = nil
        disimpan[nama] = true
    end
    gambarTas()
end

local function dalamKotak(gobj, pos)
    local a, u = gobj.AbsolutePosition, gobj.AbsoluteSize
    return pos.X >= a.X and pos.X <= a.X + u.X and pos.Y >= a.Y and pos.Y <= a.Y + u.Y
end

local function seretan(kotak, sumber)
    kotak.InputBegan:Connect(function(input)
        if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then
            return
        end
        local mulai = Vector2.new(input.Position.X, input.Position.Y)
        local hantu, gerak, akhir
        local function bersih()
            if gerak then gerak:Disconnect() end
            if akhir then akhir:Disconnect() end
            if hantu then hantu:Destroy() end
            kisi.ScrollingEnabled = true
        end
        gerak = UserInputService.InputChanged:Connect(function(i2)
            if i2.UserInputType ~= Enum.UserInputType.MouseMovement and i2.UserInputType ~= Enum.UserInputType.Touch then
                return
            end
            local pos = Vector2.new(i2.Position.X, i2.Position.Y)
            if not hantu and (pos - mulai).Magnitude > 10 then
                hantu = Instance.new("TextLabel")
                hantu.Size = UDim2.fromOffset(56, 56)
                hantu.AnchorPoint = Vector2.new(0.5, 0.5)
                hantu.BackgroundColor3 = JINGGA
                hantu.BackgroundTransparency = 0.2
                hantu.BorderSizePixel = 0
                hantu.Text = sumber.nama or ""
                hantu.TextColor3 = Color3.new(1, 1, 1)
                hantu.Font = Enum.Font.GothamBold
                hantu.TextSize = 12
                hantu.TextWrapped = true
                hantu.ZIndex = 50
                hantu.Parent = gui
                sudut(hantu)
                kisi.ScrollingEnabled = false
            end
            if hantu then
                local inset = gui.AbsolutePosition
                hantu.Position = UDim2.fromOffset(pos.X - inset.X, pos.Y - inset.Y)
            end
        end)
        akhir = UserInputService.InputEnded:Connect(function(i2)
            if i2 ~= input and i2.UserInputType ~= Enum.UserInputType.MouseButton1 then
                return
            end
            local sedangSeret = hantu ~= nil
            local pos = Vector2.new(i2.Position.X, i2.Position.Y)
            bersih()
            if not sedangSeret then
                return
            end
            terakhirSeret = os.clock()
            local tujuan
            for _, b in ipairs(hotbar:GetChildren()) do
                local n = b:GetAttribute("Slot")
                if n and dalamKotak(b, pos) then
                    tujuan = n
                    break
                end
            end
            if sumber.tipe == "inv" then
                if tujuan then
                    taruhDiSlot(sumber.nama, tujuan)
                end
            else
                if tujuan and tujuan ~= sumber.i then
                    slot[sumber.i], slot[tujuan] = slot[tujuan], slot[sumber.i]
                    gambarTas()
                elseif not tujuan and dalamKotak(inventaris, pos) then
                    kembaliKeInventaris(sumber.i)
                end
            end
        end)
    end)
end

gambarTas = function()
    if not player.Character then
        return
    end
    local peta, daftar, jumlah = semuaBarang()
    -- Barang BARU (belum pernah terlihat) otomatis mengisi kotak bar yang kosong. Barang lama yang sudah ada tidak
    -- diisikan lagi otomatis; kalau tidak, kotak yang baru dikosongkan akan langsung terisi barang inventaris
    -- dan pemain harus memindahkan satu per satu sampai habis.
    for _, nama in ipairs(daftar) do
        if not dikenal[nama] then
            dikenal[nama] = true
            if not disimpan[nama] and not diHotbar(nama) then
                for i = 1, JUMLAH_SLOT do
                    if not slot[i] then
                        slot[i] = nama
                        break
                    end
                end
            end
        end
    end
    
    do
        local ada = {}
        for _, nama in ipairs(daftar) do ada[nama] = true end
        for nama in pairs(dikenal) do
            if not ada[nama] then dikenal[nama] = nil end   -- barang hilang (dijual dll.): kalau muncul lagi dianggap baru
        end
    end
    local tanda = tostring(tasTerbuka) .. cari.Text .. tostring(pilihan.nama)
    for i = 1, JUMLAH_SLOT do
        tanda = tanda .. "|" .. tostring(slot[i])
    end
    for _, nama in ipairs(daftar) do
        tanda = tanda .. "," .. nama .. "x" .. jumlah[nama] .. tostring(dipakai(peta[nama]))
    end
    if tanda == tandaTerakhir then
        return
    end
    tandaTerakhir = tanda
    kosongkan(hotbar)
    kosongkan(kisi)
    
    for i = 1, JUMLAH_SLOT do
        local alat = slot[i] and peta[slot[i]]
        if alat or tasTerbuka then
            local warna = (alat and dipakai(alat)) and JINGGA or GELAP
            local b = kotakBarang(hotbar, alat and alat.Name or "", warna, i, alat)
            if UserInputService.KeyboardEnabled then
                nomorKecil(b, i)
            end
            local namaAlat = alat and alat.Name
            b:SetAttribute("Slot", i)
            if namaAlat then
                lencanaJumlah(b, jumlah[namaAlat])
                if tasTerbuka then
                    seretan(b, { tipe = "slot", i = i, nama = namaAlat })
                end
            end
            b.Activated:Connect(function()
                if baruSeret() then
                    return
                end
                if pilihan.nama and tasTerbuka then
                    taruhDiSlot(pilihan.nama, i)
                    return
                end
                local hum = humanoid()
                -- ambil alat TERBARU menurut nama (server bisa mengganti objek alat, mis. Joran dirakit ulang),
                -- jangan memakai referensi lama yang sudah terhapus
                local alat = namaAlat and semuaBarang()[namaAlat]
                if not alat or not hum then
                    gambarTas()
                    return
                end
                if tasTerbuka then
                    if alat.Parent == player.Character then
                        hum:UnequipTools()
                    end
                    slot[i] = nil
                    disimpan[alat.Name] = true
                elseif alat.Parent == player.Character then
                    hum:UnequipTools()
                else
                    hum:EquipTool(alat)
                end
                gambarTas()
            end)
        end
    end
    
    local kata = string.lower(cari.Text)
    for _, nama in ipairs(daftar) do
        if not diHotbar(nama) and (kata == "" or string.find(string.lower(nama), kata, 1, true)) then
            local kotak = kotakBarang(kisi, nama, ABU, nil, peta[nama])
            lencanaJumlah(kotak, jumlah[nama])
            seretan(kotak, { tipe = "inv", nama = nama })
            if pilihan.nama == nama then
                local g = Instance.new("UIStroke")
                g.Color = JINGGA
                g.Thickness = 3
                g.Parent = kotak
            end
            kotak.Activated:Connect(function()
                if baruSeret() then
                    return
                end
                local kosong
                for i = 1, JUMLAH_SLOT do
                    if not slot[i] then
                        kosong = i
                        break
                    end
                end
                if kosong then
                    taruhDiSlot(nama, kosong)
                else
                    -- bar penuh: pilih barang ini, lalu ketuk kotak bar atau tekan 1-5 untuk menukar
                    pilihan.nama = (pilihan.nama == nama) and nil or nama
                    gambarTas()
                end
            end)
        end
    end
end
 
cari:GetPropertyChangedSignal("Text"):Connect(gambarTas)
task.spawn(function()
    while true do
        task.wait(0.25)
        if player:FindFirstChild("Backpack") then
            gambarTas()
        end
        local hum = humanoid()
        local seat = hum and hum.SeatPart
        hotbar.Visible = not (seat and seat.Name == "BangkuPiano") and not player:GetAttribute("Sinema")
    end
end)
 
btnServer.Activated:Connect(function()
    bukaMenu.Value = (bukaMenu.Value == "server") and "" or "server"
end)
btnTas.Activated:Connect(function()
    bukaMenu.Value = (bukaMenu.Value == "tas") and "" or "tas"
end)
 
-- ===== Terbang =====
local btnTerbang = tombol(gui, "🕊️ TERBANG", UDim2.new(1, -124, 0.2, 0), UDim2.new(0, 116, 0, 40), JINGGA)
local btnNaik = tombol(gui, "▲", UDim2.new(1, -124, 0.2, 46), UDim2.new(0, 56, 0, 44))
local btnTurun = tombol(gui, "▼", UDim2.new(1, -64, 0.2, 46), UDim2.new(0, 56, 0, 44))
btnTerbang.Visible, btnNaik.Visible, btnTurun.Visible = false, false, false
 
local terbang = nil
local arahNaik = 0
 
local function pasangTahan(b, nilai)
    b.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then
            arahNaik = nilai
            i.Changed:Connect(function()
                if i.UserInputState == Enum.UserInputState.End and arahNaik == nilai then
                    arahNaik = 0
                end
            end)
        end
    end)
end
pasangTahan(btnNaik, 1)
pasangTahan(btnTurun, -1)
 
local function kirimStatus(aktif)
    local r = ReplicatedStorage:FindFirstChild("StatusTerbang")
    if r then
        r:FireServer(aktif)
    end
end
 
local function berhenti()
    if not terbang then
        return
    end
    terbang.lv:Destroy()
    terbang.ao:Destroy()
    terbang.att:Destroy()
    if terbang.hum.Parent then
        terbang.hum.PlatformStand = false
        terbang.hum:ChangeState(Enum.HumanoidStateType.Freefall)
    end
    terbang = nil
    arahNaik = 0
    kirimStatus(false)
    workspace.CurrentCamera.FieldOfView = 70
    btnTerbang.Text = "🕊️ TERBANG"
    btnNaik.Visible, btnTurun.Visible = false, false
end
 
local function mulai()
    local char = player.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not hum or not root or hum.Health <= 0 or hum.SeatPart then
        return
    end
    local prank = char:GetAttribute("PrankState")
    if prank == "SarungTinju" or prank == "Balon" then
        return
    end
    if prank == "Basoka" then
        local elapsed = workspace:GetServerTimeNow() - (tonumber(char:GetAttribute("PrankStart")) or 0)
        if elapsed >= 0 and elapsed < 2.2 then
            return
        end
    end
    local att = Instance.new("Attachment")
    att.Parent = root
    local lv = Instance.new("LinearVelocity")
    lv.Attachment0 = att
    lv.RelativeTo = Enum.ActuatorRelativeTo.World
    lv.MaxForce = 1e6
    lv.VectorVelocity = Vector3.new(0, 12, 0)
    lv.Parent = root
    local ao = Instance.new("AlignOrientation")
    ao.Mode = Enum.OrientationAlignmentMode.OneAttachment
    ao.Attachment0 = att
    ao.MaxTorque = 1e6
    ao.Responsiveness = 20
    ao.CFrame = root.CFrame.Rotation
    ao.Parent = root
    hum.PlatformStand = true
    terbang = {hum = hum, root = root, lv = lv, ao = ao, att = att}
    btnTerbang.Text = "MENDARAT"
    kirimStatus(true)
    btnNaik.Visible, btnTurun.Visible = true, true
end
 
btnTerbang.Activated:Connect(function()
    if terbang then
        berhenti()
    else
        mulai()
    end
end)
 
local kontrol
task.spawn(function()
    local modul = player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule", 15)
    if modul then
        kontrol = require(modul):GetControls()
    end
end)
 
RunService.RenderStepped:Connect(function(dt)
    local char = player.Character
    local punya = char ~= nil and char:FindFirstChild("SayapTerbang") ~= nil
    btnTerbang.Visible = punya
    if not terbang then
        return
    end
    local prank = char and char:GetAttribute("PrankState")
    local prankBlocksFlight = (prank == "SarungTinju" or prank == "Balon")
    if prank == "Basoka" then
        local elapsed = workspace:GetServerTimeNow() - (tonumber(char:GetAttribute("PrankStart")) or 0)
        if elapsed >= 0 and elapsed < 2.2 then
            prankBlocksFlight = true
        end
    end
    if not punya or prankBlocksFlight or terbang.root.Parent ~= char or terbang.hum.Health <= 0 or terbang.hum.SeatPart then
        berhenti()
        return
    end
    local kamera = workspace.CurrentCamera
    local gerak = kontrol and kontrol:GetMoveVector() or Vector3.zero
    local depan = Vector3.new(kamera.CFrame.LookVector.X, 0, kamera.CFrame.LookVector.Z)
    depan = depan.Magnitude > 0.01 and depan.Unit or Vector3.new(0, 0, -1)
    local kanan = depan:Cross(Vector3.yAxis)
    local datar = depan * -gerak.Z + kanan * gerak.X
    local naik = arahNaik
    if not UserInputService:GetFocusedTextBox() then
        if UserInputService:IsKeyDown(Enum.KeyCode.Space) or UserInputService:IsKeyDown(Enum.KeyCode.E) then
            naik = 1
        elseif UserInputService:IsKeyDown(Enum.KeyCode.Q) then
            naik = -1
        end
    end
    if terbang.root.Position.Y > TINGGI_MAKS and naik > 0 then
        naik = 0
    end
    local tujuan = datar * TERBANG_CEPAT + Vector3.new(0, naik * TERBANG_NAIK, 0)
    local halus = 1 - math.exp(-5 * dt)
    terbang.lv.VectorVelocity = terbang.lv.VectorVelocity:Lerp(tujuan, halus)
    kamera.FieldOfView += (70 + 16 * math.min(datar.Magnitude, 1) - kamera.FieldOfView) * halus
    terbang.ao.CFrame = CFrame.lookAt(Vector3.zero, depan)
end)
 
-- ===== Animasi terbang (tubuh + sayap) =====
local NAMA_SENDI = {
RootJoint = "akar", Root = "akar", Neck = "leher",
["Right Shoulder"] = "lenganKa", RightShoulder = "lenganKa",
["Left Shoulder"] = "lenganKi", LeftShoulder = "lenganKi",
["Right Hip"] = "kakiKa", RightHip = "kakiKa",
["Left Hip"] = "kakiKi", LeftHip = "kakiKi",
RightKnee = "lututKa", LeftKnee = "lututKi",
}
local pose = {}
local bobotAsli = setmetatable({}, {__mode = "k"})
 
local function cariSendi(char)
    local hasil = {}
    for _, d in ipairs(char:GetDescendants()) do
        local kunci = NAMA_SENDI[d.Name]
        if kunci and (d:IsA("Motor6D") or d.ClassName == "AnimationConstraint") then
            hasil[kunci] = d
        end
    end
    return hasil
end
 
local function redamAnimasi(char, redam)
    local hum = char:FindFirstChildOfClass("Humanoid")
    local animator = hum and hum:FindFirstChildOfClass("Animator")
    if not animator then
        return
    end
    for _, tr in ipairs(animator:GetPlayingAnimationTracks()) do
        if redam then
            if bobotAsli[tr] == nil then
                bobotAsli[tr] = math.max(tr.WeightTarget, 0.01)
            end
            tr:AdjustWeight(0.001, 0)
        elseif bobotAsli[tr] then
            tr:AdjustWeight(bobotAsli[tr], 0.2)
            bobotAsli[tr] = nil
        end
    end
end
 
local function putar(sendi, rot, kuat)
    if not sendi then
        return
    end
    local dasar
    if sendi:IsA("Motor6D") then
        dasar = sendi.C0.Rotation
    elseif sendi.Attachment0 then
        dasar = sendi.Attachment0.CFrame.Rotation
    else
        return
    end
    local target = dasar:Inverse() * rot * dasar
    sendi.Transform = CFrame.identity:Lerp(target, kuat)
end
 
RunService.Stepped:Connect(function(_, dt)
    dt = math.min(dt, 0.1)
    local halus = 1 - math.exp(-6 * dt)
    for _, p in ipairs(Players:GetPlayers()) do
        local char = p.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")
        if root then
            -- Jangan timpa animasi jahil jika sedang terkena item jahil (kecuali Panci karena avatar hanya 2D)
            local kenaJahil = char:GetAttribute("PrankState")
            local aktif = char:GetAttribute("Terbang") == true and (not kenaJahil or kenaJahil == "" or kenaJahil == "Panci")
            local d = pose[char]
            if aktif and not d then
                d = {sendi = cariSendi(char), kuat = 0, maju = 0, miring = 0, naik = 0, fase = 0, faseKayuh = 0}
                pose[char] = d
            end
            if d then
                redamAnimasi(char, true)
                d.kuat += ((aktif and 1 or 0) - d.kuat) * halus
                local v = root.CFrame:VectorToObjectSpace(root.AssemblyLinearVelocity)
                d.maju += (math.clamp(-v.Z / TERBANG_CEPAT, 0, 1) - d.maju) * halus
                d.miring += (math.clamp(v.X / TERBANG_CEPAT, -1, 1) - d.miring) * halus
                d.naik += (math.clamp(v.Y / TERBANG_NAIK, -1, 1) - d.naik) * halus
                d.fase += dt * 2.4
                d.faseKayuh += dt * (2.4 + 5 * d.maju)
                local m = d.maju
                local diam = 1 - m
                local ayun = math.sin(d.fase)
                local s = d.sendi
                local k = d.kuat
                putar(s.akar, CFrame.new(0, ayun * 0.25 * diam, 0) * CFrame.Angles(-1.25 * m - 0.08, 0, -0.6 * d.miring), k)
                putar(s.leher, CFrame.Angles(0.85 * m, 0, 0), k)
                local rentang = 0.75 * diam + 0.3 * m - 0.25 * d.naik + ayun * 0.12 * diam
                putar(s.lenganKa, CFrame.Angles(0.15 * diam - 0.25 * m, 0, rentang), k)
                putar(s.lenganKi, CFrame.Angles(0.15 * diam - 0.25 * m, 0, -rentang), k)
                local kayuh = math.sin(d.faseKayuh) * (0.18 * diam + 0.1 * m)
                putar(s.kakiKa, CFrame.Angles(-0.15 + kayuh, 0, 0.05), k)
                putar(s.kakiKi, CFrame.Angles(0.2 * diam - 0.15 - kayuh, 0, -0.05), k)
                putar(s.lututKa, CFrame.Angles(-0.25 - 0.4 * diam, 0, 0), k)
                putar(s.lututKi, CFrame.Angles(-0.15, 0, 0), k)
                if not aktif and d.kuat < 0.03 then
                    for _, sendi in pairs(s) do
                        sendi.Transform = CFrame.new()
                    end
                    redamAnimasi(char, false)
                    pose[char] = nil
                end
            end
        end
    end
    for char in pairs(pose) do
        if not char.Parent then
            pose[char] = nil
        end
    end
end)
 
local faseSayap = setmetatable({}, {__mode = "k"})
RunService.RenderStepped:Connect(function(dt)
    dt = math.min(dt, 0.1)
    local halus = 1 - math.exp(-6 * dt)
    for _, p in ipairs(Players:GetPlayers()) do
        local char = p.Character
        if char then
            local f = faseSayap[char]
            if not f then
                f = {fase = 0, laju = 1.8, besar = 0.1}
                faseSayap[char] = f
            end
            local aktif = char:GetAttribute("Terbang") == true
            f.laju += ((aktif and 7.5 or 1.8) - f.laju) * halus
            f.besar += ((aktif and 0.55 or 0.1) - f.besar) * halus
            f.fase += dt * f.laju
        end
    end
    for _, m in ipairs(CollectionService:GetTagged("EngselSayap")) do
        local poros = m.Part1
        local model = poros and poros.Parent
        local char = model and model.Parent
        local awal = m:GetAttribute("C0Awal")
        local f = char and faseSayap[char]
        if char and awal and f then
            local aktif = char:GetAttribute("Terbang") == true
            local sisi = m:GetAttribute("Sisi") or 1
            local kepak = math.sin(f.fase)
            m.C0 = awal * CFrame.Angles(0, sisi * (-0.25 - kepak * f.besar * 0.6), sisi * kepak * f.besar)
            local kerlip = poros:FindFirstChild("Kerlip")
            if not kerlip then
                kerlip = Instance.new("ParticleEmitter")
                kerlip.Name = "Kerlip"
                kerlip.Rate = 12
                kerlip.Lifetime = NumberRange.new(0.6, 1.1)
                kerlip.Speed = NumberRange.new(0.5, 2)
                kerlip.SpreadAngle = Vector2.new(180, 180)
                kerlip.Size = NumberSequence.new(0.35, 0)
                kerlip.Color = ColorSequence.new(Color3.fromRGB(190, 230, 255))
                kerlip.LightEmission = 1
                kerlip.Parent = poros
            end
            kerlip.Enabled = aktif
        end
    end
end)
 
-- ===== FIX KAMERA, MODE REKAM AMAN, DAN BUILT-IN FREECAM =====
-- Mengatasi bug:
--  1) GUI bawaan "Freecam" & tombol Media/Captures Roblox TIDAK lagi hilang saat Mode Rekam Aman dipakai.
--  2) Built-in FreeCam (F3) menjaga agar bebas atur sudut rekam tanpa mengganggu viewport.
local fotoGui = Instance.new("ScreenGui")
fotoGui.Name = "FotoGui"
fotoGui.ResetOnSpawn = false
fotoGui.DisplayOrder = 50
fotoGui.Parent = playerGui
 
local menuKamera = Instance.new("Frame")
menuKamera.AnchorPoint = Vector2.new(1, 0)
menuKamera.Position = UDim2.new(1, -8, 0, 54)
menuKamera.Size = UDim2.new(0, 240, 0, 160)
menuKamera.BackgroundColor3 = GELAP
menuKamera.BackgroundTransparency = 0.08
menuKamera.Visible = false
menuKamera.Active = true
menuKamera.Parent = gui
sudut(menuKamera, UDim.new(0, 12))
 
local kmJudul = Instance.new("TextLabel")
kmJudul.Position = UDim2.new(0, 10, 0, 6)
kmJudul.Size = UDim2.new(1, -20, 0, 22)
kmJudul.BackgroundTransparency = 1
kmJudul.Text = "📷 Kamera & Rekam Aman"
kmJudul.TextColor3 = Color3.fromRGB(255, 225, 140)
kmJudul.Font = Enum.Font.GothamBold
kmJudul.TextSize = 14
kmJudul.TextXAlignment = Enum.TextXAlignment.Left
kmJudul.Parent = menuKamera
 
local btnRekamAman = tombol(menuKamera, "🎥 Rekam Aman (F2)", UDim2.new(0, 10, 0, 34), UDim2.new(1, -20, 0, 34), Color3.fromRGB(48, 110, 74))
local btnFotoTotal = tombol(menuKamera, "🖼️ Mode Foto Bersih Total", UDim2.new(0, 10, 0, 74), UDim2.new(1, -20, 0, 34), ABU)
local btnFreeCam = tombol(menuKamera, "🕊️ FreeCam Peta (F3)", UDim2.new(0, 10, 0, 114), UDim2.new(1, -20, 0, 34), ABU)
btnRekamAman.TextSize = 13
btnFotoTotal.TextSize = 13
btnFreeCam.TextSize = 13
 
-- Daftar ScreenGui milik MAP yang boleh disembunyikan (JANGAN pernah sentuh "Freecam" atau CoreGui Captures!)
local MAP_HUD_NAMES = {
FiturAtasGui = true,
FiturGui = true,
SuasanaGui = true,
SuasanaMenuGui = true,
ProfilTrackGui = true,
SaldoAtasGui = true,
AdminTitleGui = true,
DonasiGui = true,
PianoGui = true,
}
 
local modeFoto = "off" -- "off" | "safe" | "clean"
local guiTersembunyi = {}
local coreAsli = {}
 
local fotoInfo = Instance.new("TextLabel")
fotoInfo.AnchorPoint = Vector2.new(0.5, 0)
fotoInfo.Position = UDim2.new(0.5, 0, 0, 12)
fotoInfo.Size = UDim2.new(0, 380, 0, 34)
fotoInfo.BackgroundColor3 = GELAP
fotoInfo.BackgroundTransparency = 0.2
fotoInfo.BorderSizePixel = 0
fotoInfo.TextColor3 = Color3.new(1, 1, 1)
fotoInfo.Font = Enum.Font.GothamBold
fotoInfo.TextSize = 13
fotoInfo.Text = "Mode Rekam Aman aktif — Media Roblox & FreeCam tetap berfungsi (F2 keluar)"
fotoInfo.Visible = false
fotoInfo.Parent = fotoGui
sudut(fotoInfo)
 
local fotoKeluar = Instance.new("TextButton")
fotoKeluar.AnchorPoint = Vector2.new(0, 1)
fotoKeluar.Position = UDim2.new(0, 12, 1, -12)
fotoKeluar.Size = UDim2.new(0, 126, 0, 34)
fotoKeluar.BackgroundColor3 = GELAP
fotoKeluar.BackgroundTransparency = 0.45
fotoKeluar.BorderSizePixel = 0
fotoKeluar.TextColor3 = Color3.new(1, 1, 1)
fotoKeluar.Font = Enum.Font.GothamBold
fotoKeluar.Text = "📷 Keluar (F2)"
fotoKeluar.TextSize = 13
fotoKeluar.Visible = false -- tampil di PC maupun HP agar selalu mudah keluar!
fotoKeluar.Parent = fotoGui
sudut(fotoKeluar, UDim.new(0, 10))
 
local function sembunyikanHudMap()
    for _, g in ipairs(playerGui:GetChildren()) do
        if g:IsA("ScreenGui") and MAP_HUD_NAMES[g.Name] and g.Enabled then
            guiTersembunyi[g] = true
            g.Enabled = false
        end
    end
end
 
local function aturModeFoto(modeBaru)
    if modeBaru == modeFoto then
        modeBaru = "off"
    end
    modeFoto = modeBaru
    
    if modeFoto ~= "off" then
        bukaMenu.Value = ""
        sembunyikanHudMap()
        if modeFoto == "clean" then
            -- Mode Foto Bersih Total: menyembunyikan Topbar, namun TETAP menjaga "Freecam" & Captures jika tersedia
            for _, t in ipairs(Enum.CoreGuiType:GetEnumItems()) do
                if t ~= Enum.CoreGuiType.All then
                    local ok, v = pcall(StarterGui.GetCoreGuiEnabled, StarterGui, t)
                    if ok then
                        coreAsli[t] = v
                        pcall(StarterGui.SetCoreGuiEnabled, StarterGui, t, false)
                    end
                end
            end
            pcall(StarterGui.SetCore, StarterGui, "TopbarEnabled", false)
            fotoInfo.Text = "Mode Foto Bersih Total aktif (F2 untuk kembali)"
        else
            -- Mode Rekam Aman: JANGAN matikan Topbar atau CoreGui agar Media/Record/Captures Roblox tetap aman!
            fotoInfo.Text = "Mode Rekam Aman aktif — Media Roblox & FreeCam tetap tampil (F2 keluar)"
        end
        fotoKeluar.Visible = true
        fotoInfo.Visible = true
        task.delay(3.5, function()
            fotoInfo.Visible = false
        end)
    else
        for g in pairs(guiTersembunyi) do
            if g.Parent then
                g.Enabled = true
            end
        end
        guiTersembunyi = {}
        for t, v in pairs(coreAsli) do
            pcall(StarterGui.SetCoreGuiEnabled, StarterGui, t, v)
        end
        coreAsli = {}
        pcall(StarterGui.SetCore, StarterGui, "TopbarEnabled", true)
        fotoKeluar.Visible = false
        fotoInfo.Visible = false
    end
end
 
btnRekamAman.Activated:Connect(function() aturModeFoto("safe") end)
    btnFotoTotal.Activated:Connect(function() aturModeFoto("clean") end)
        fotoKeluar.Activated:Connect(function() aturModeFoto("off") end)
            
            bukaMenu.Changed:Connect(function(nilai)
                panelServer.Visible = nilai == "server"
                tasTerbuka = nilai == "tas"
                inventaris.Visible = tasTerbuka
                menuKamera.Visible = nilai == "kamera"
                if nilai == "server" then
                    muatServer()
                end
                gambarTas()
            end)
            
            btnFoto.Activated:Connect(function()
                bukaMenu.Value = (bukaMenu.Value == "kamera") and "" or "kamera"
            end)
            
            -- ===== Built-in Smooth FreeCam (F3) tanpa mengganggu karakter atau Media Roblox =====
            local freecamAktif = false
            local fcYaw, fcPitch = 0, 0
            local fcPos = Vector3.zero
            local fcSavedType, fcSavedWalk, fcSavedJump
            
            local function toggleFreeCam()
                freecamAktif = not freecamAktif
                local cam = workspace.CurrentCamera
                local char = player.Character
                local hum = char and char:FindFirstChildOfClass("Humanoid")
                
                if freecamAktif then
                    bukaMenu.Value = ""
                    fcSavedType = cam.CameraType
                    cam.CameraType = Enum.CameraType.Scriptable
                    fcPos = cam.CFrame.Position
                    local rx, ry = cam.CFrame:ToEulerAnglesYXZ()
                    fcPitch, fcYaw = rx, ry
                    if hum then
                        fcSavedWalk = hum.WalkSpeed
                        fcSavedJump = hum.JumpPower
                        hum.WalkSpeed = 0
                        hum.JumpPower = 0
                    end
                    btnFreeCam.BackgroundColor3 = JINGGA
                    btnFreeCam.Text = "🕊️ Matikan FreeCam (F3)"
                else
                    cam.CameraType = fcSavedType or Enum.CameraType.Custom
                    UserInputService.MouseBehavior = Enum.MouseBehavior.Default
                    if hum then
                        hum.WalkSpeed = fcSavedWalk or 16
                        hum.JumpPower = fcSavedJump or 50
                    end
                    btnFreeCam.BackgroundColor3 = ABU
                    btnFreeCam.Text = "🕊️ FreeCam Peta (F3)"
                end
            end
            
            btnFreeCam.Activated:Connect(toggleFreeCam)
            
            local fcDragging = false
            UserInputService.InputBegan:Connect(function(input)
                if freecamAktif and input.UserInputType == Enum.UserInputType.MouseButton2 then
                    fcDragging = true
                    UserInputService.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition
                end
            end)
            UserInputService.InputEnded:Connect(function(input)
                if input.UserInputType == Enum.UserInputType.MouseButton2 then
                    fcDragging = false
                    UserInputService.MouseBehavior = Enum.MouseBehavior.Default
                end
            end)
            UserInputService.InputChanged:Connect(function(input)
                if freecamAktif and (fcDragging or input.UserInputType == Enum.UserInputType.Touch) and input.UserInputType ~= Enum.UserInputType.Keyboard then
                    if input.Delta.Magnitude < 80 then
                        fcYaw -= input.Delta.X * 0.004
                        fcPitch = math.clamp(fcPitch - input.Delta.Y * 0.004, -1.45, 1.45)
                    end
                end
            end)
            
            RunService.RenderStepped:Connect(function(dt)
                if not freecamAktif then
                    return
                end
                local cam = workspace.CurrentCamera
                local rot = CFrame.fromEulerAnglesYXZ(fcPitch, fcYaw, 0)
                local dir = Vector3.zero
                if not UserInputService:GetFocusedTextBox() then
                    if UserInputService:IsKeyDown(Enum.KeyCode.W) then dir += rot.LookVector end
                    if UserInputService:IsKeyDown(Enum.KeyCode.S) then dir -= rot.LookVector end
                    if UserInputService:IsKeyDown(Enum.KeyCode.D) then dir += rot.RightVector end
                    if UserInputService:IsKeyDown(Enum.KeyCode.A) then dir -= rot.RightVector end
                    if UserInputService:IsKeyDown(Enum.KeyCode.E) or UserInputService:IsKeyDown(Enum.KeyCode.Space) then dir += Vector3.yAxis end
                    if UserInputService:IsKeyDown(Enum.KeyCode.Q) then dir -= Vector3.yAxis end
                end
                local speed = UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) and 110 or 44
                if dir.Magnitude > 0.01 then
                    fcPos += dir.Unit * speed * dt
                end
                cam.CFrame = CFrame.new(fcPos) * rot
            end)
            
            -- ===== Pintasan keyboard PC =====
            local KODE_SLOT = {
            [Enum.KeyCode.One] = 1, [Enum.KeyCode.Two] = 2, [Enum.KeyCode.Three] = 3,
            [Enum.KeyCode.Four] = 4, [Enum.KeyCode.Five] = 5,
            }
            
            local function dudukDiPiano()
                local hum = humanoid()
                local seat = hum and hum.SeatPart
                return seat ~= nil and seat.Name == "BangkuPiano"
            end
            
            local function pakaiSlot(i)
                local hum = humanoid()
                if not hum or hum.Health <= 0 then
                    return
                end
                if tasTerbuka and pilihan.nama then
                    taruhDiSlot(pilihan.nama, i)
                    return
                end
                local peta = semuaBarang()
                local alat = slot[i] and peta[slot[i]]
                if not alat then
                    return
                end
                if alat.Parent == player.Character then
                    hum:UnequipTools()
                else
                    hum:EquipTool(alat)
                end
                gambarTas()
            end
            
            UserInputService.InputBegan:Connect(function(input, diproses)
                if input.UserInputType ~= Enum.UserInputType.Keyboard then
                    return
                end
                if UserInputService:GetFocusedTextBox() then
                    return
                end
                if input.KeyCode == Enum.KeyCode.F2 then
                    aturModeFoto((modeFoto == "off") and "safe" or "off")
                    return
                elseif input.KeyCode == Enum.KeyCode.F3 then
                    toggleFreeCam()
                    return
                end
                if diproses or dudukDiPiano() or freecamAktif then
                    return
                end
                local nomor = KODE_SLOT[input.KeyCode]
                if nomor then
                    pakaiSlot(nomor)
                elseif input.KeyCode == Enum.KeyCode.F then
                    local char = player.Character
                    if terbang then
                        berhenti()
                    elseif char and char:FindFirstChild("SayapTerbang") then
                        mulai()
                    end
                end
            end)

