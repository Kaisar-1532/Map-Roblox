-- LocalScript: taruh di StarterPlayer > StarterPlayerScripts
-- Menampilkan panel tombol donasi (10 / 20 / 50 / 100 / 500 Robux) saat pemain menekan
-- tombol "Donasi" pada toples pemain lain, plus pesan singkat.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
 
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local remote = ReplicatedStorage:WaitForChild("DonasiEvent")
 
local lama = playerGui:FindFirstChild("DonasiGui")
if lama then
    lama:Destroy()
end
 
local gui = Instance.new("ScreenGui")
gui.Name = "DonasiGui"
gui.ResetOnSpawn = false
gui.DisplayOrder = 8
gui.Parent = playerGui
 
local function sudut(o, r)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, r)
    c.Parent = o
end
 
local function teks(parent, isi, pos, ukuran, warna, huruf)
    local t = Instance.new("TextLabel")
    t.BackgroundTransparency = 1
    t.Position = pos
    t.Size = ukuran
    t.Text = isi
    t.TextColor3 = warna or Color3.new(1, 1, 1)
    t.Font = huruf or Enum.Font.GothamBold
    t.TextScaled = true
    t.Parent = parent
    local b = Instance.new("UITextSizeConstraint")
    b.MaxTextSize = 22
    b.MinTextSize = 8
    b.Parent = t
    return t
end
 
-- ===== Panel =====
local panel = Instance.new("Frame")
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.Position = UDim2.new(0.5, 0, 0.5, 0)
panel.Size = UDim2.new(0, 360, 0, 250)
panel.BackgroundColor3 = Color3.fromRGB(24, 24, 30)
panel.BorderSizePixel = 0
panel.Visible = false
panel.Active = true
panel.Parent = gui
sudut(panel, 14)
local batasPanel = Instance.new("UISizeConstraint")
batasPanel.MaxSize = Vector2.new(360, 250)
batasPanel.Parent = panel
local skala = Instance.new("UIScale")
skala.Parent = panel
 
local judul = teks(panel, "Donasi", UDim2.new(0.05, 0, 0.04, 0), UDim2.new(0.75, 0, 0.14, 0), Color3.fromRGB(255, 225, 140))
judul.TextXAlignment = Enum.TextXAlignment.Left
local keterangan = teks(panel, "Pilih jumlah Robux (butuh Roblox Plus)", UDim2.new(0.05, 0, 0.19, 0), UDim2.new(0.9, 0, 0.1, 0), Color3.fromRGB(190, 190, 200))
keterangan.TextXAlignment = Enum.TextXAlignment.Left
 
local tutupBtn = Instance.new("TextButton")
tutupBtn.Position = UDim2.new(0.86, 0, 0.04, 0)
tutupBtn.Size = UDim2.new(0.11, 0, 0.14, 0)
tutupBtn.BackgroundColor3 = Color3.fromRGB(150, 60, 60)
tutupBtn.Text = "X"
tutupBtn.TextColor3 = Color3.new(1, 1, 1)
tutupBtn.Font = Enum.Font.GothamBold
tutupBtn.TextScaled = true
tutupBtn.BorderSizePixel = 0
tutupBtn.Parent = panel
sudut(tutupBtn, 8)
 
local pemilikAktif = nil
local daftarTombol = {}
 
local function tutupPanel()
    panel.Visible = false
    pemilikAktif = nil
end
tutupBtn.Activated:Connect(tutupPanel)
 
local function bangunTombol(daftar)
    for _, b in ipairs(daftarTombol) do
        b:Destroy()
    end
    daftarTombol = {}
    local perBaris = 4
    for i, n in ipairs(daftar) do
        local baris = math.floor((i - 1) / perBaris)
        local kol = (i - 1) % perBaris
        local b = Instance.new("TextButton")
        b.Position = UDim2.new(0.05 + kol * 0.2375, 0, 0.34 + baris * 0.3, 0)
        b.Size = UDim2.new(0.2125, 0, 0.26, 0)
        b.BackgroundColor3 = Color3.fromRGB(214, 140, 60)
        b.Text = "R$ " .. n
        b.TextColor3 = Color3.new(1, 1, 1)
        b.Font = Enum.Font.GothamBold
        b.TextScaled = true
        b.BorderSizePixel = 0
        b.Parent = panel
        sudut(b, 10)
        local bt = Instance.new("UITextSizeConstraint")
        bt.MaxTextSize = 24
        bt.MinTextSize = 8
        bt.Parent = b
        b.Activated:Connect(function()
            if pemilikAktif then
                remote:FireServer("donasi", pemilikAktif, n)
                tutupPanel() -- lanjut di jendela resmi Roblox
            end
        end)
        table.insert(daftarTombol, b)
    end
end
 
-- ===== Pesan singkat =====
local toast = Instance.new("TextLabel")
toast.AnchorPoint = Vector2.new(0.5, 0)
toast.Position = UDim2.new(0.5, 0, 0, 52)
toast.Size = UDim2.new(0, 320, 0, 34)
toast.BackgroundColor3 = Color3.fromRGB(18, 18, 22)
toast.BackgroundTransparency = 0.2
toast.TextColor3 = Color3.fromRGB(255, 235, 170)
toast.Font = Enum.Font.GothamBold
toast.TextScaled = true
toast.Visible = false
toast.BorderSizePixel = 0
toast.Parent = gui
sudut(toast, 8)
local bt2 = Instance.new("UITextSizeConstraint")
bt2.MaxTextSize = 16
bt2.MinTextSize = 8
bt2.Parent = toast
local versiToast = 0
local function tampilPesan(isi)
    versiToast += 1
    local saya = versiToast
    toast.Text = isi
    toast.Visible = true
    task.delay(3.5, function()
        if versiToast == saya then
            toast.Visible = false
        end
    end)
end
 
remote.OnClientEvent:Connect(function(aksi, a, b, c)
    if aksi == "buka" then
        pemilikAktif = a
        judul.Text = "Donasi ke " .. tostring(b)
        bangunTombol(c)
        panel.Visible = true
    elseif aksi == "tutup" then
        if pemilikAktif == a then
            tutupPanel()
        end
    elseif aksi == "pesan" then
        tampilPesan(tostring(a))
    end
end)
 
-- tutup otomatis bila pemain menjauh dari pemilik toples
task.spawn(function()
    while true do
        task.wait(0.5)
        if pemilikAktif then
            local pemilik = Players:GetPlayerByUserId(pemilikAktif)
            local char = player.Character
            local hrp1 = char and char:FindFirstChild("HumanoidRootPart")
            local c2 = pemilik and pemilik.Character
            local hrp2 = c2 and c2:FindFirstChild("HumanoidRootPart")
            if not hrp1 or not hrp2 or (hrp1.Position - hrp2.Position).Magnitude > 30 then
                tutupPanel()
            end
        end
    end
end)
