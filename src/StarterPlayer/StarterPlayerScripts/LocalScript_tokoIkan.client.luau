-- Toko Pancing (beli joran, jual ikan) dan tombol Auto Mancing
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")

local player = Players.LocalPlayer
local folder = RS:WaitForChild("LX_Toko")
local aksi = folder:WaitForChild("Aksi")
local buka = folder:WaitForChild("BukaToko")
local kabar = folder:WaitForChild("Kabar")

local WARNA_RARITY = {
	Common = Color3.fromRGB(200, 200, 200), Uncommon = Color3.fromRGB(110, 220, 120), Rare = Color3.fromRGB(90, 160, 255),
	Epic = Color3.fromRGB(190, 110, 255), Legendary = Color3.fromRGB(255, 190, 60), Mythic = Color3.fromRGB(255, 90, 120),
	Secret = Color3.fromRGB(255, 255, 255), Monsters = Color3.fromRGB(145, 15, 65),
}

local gui = Instance.new("ScreenGui")
gui.Name = "TokoIkan"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 12 -- di atas hotbar tas (9), di bawah menu admin/profil
gui.Parent = player:WaitForChild("PlayerGui")

local function sudut(o, r)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or 10)
	c.Parent = o
end
local function teks(parent, t, size, pos, warna, font)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = size
	l.Position = pos or UDim2.new()
	l.Font = font or Enum.Font.GothamBold
	l.TextScaled = true
	l.TextColor3 = warna or Color3.new(1, 1, 1)
	l.Text = t
	l.Parent = parent
	return l
end
local function tombol(parent, t, size, pos, warna)
	local b = Instance.new("TextButton")
	b.Size = size
	b.Position = pos or UDim2.new()
	b.BackgroundColor3 = warna or Color3.fromRGB(60, 140, 90)
	b.Font = Enum.Font.GothamBold
	b.TextScaled = true
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Text = t
	b.AutoButtonColor = true
	b.Parent = parent
	sudut(b, 8)
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 4), UDim.new(0, 4)
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 6), UDim.new(0, 6)
	pad.Parent = b
	return b
end

-- ===== Pesan singkat =====
local pesan = teks(gui, "", UDim2.new(0.6, 0, 0, 34), UDim2.new(0.2, 0, 0.12, 0), Color3.fromRGB(255, 230, 150))
pesan.TextStrokeTransparency = 0.2
pesan.Visible = false
local nomorPesan = 0
local function tampilPesan(t)
	nomorPesan += 1
	local n = nomorPesan
	pesan.Text = t
	pesan.Visible = true
	task.delay(2.5, function()
		if n == nomorPesan then pesan.Visible = false end
	end)
end
kabar.OnClientEvent:Connect(tampilPesan)

-- ===== Tombol Auto Mancing =====
local tAuto = tombol(gui, "AUTO: MATI", UDim2.fromOffset(88, 24), UDim2.new(1, -170, 1, -198), Color3.fromRGB(110, 110, 110))
tAuto.AnchorPoint = Vector2.new(1, 1) -- rata kanan dengan tombol CAST (lihat LocalScript_ukuranTombol), tepat di atasnya
tAuto.TextScaled = false
tAuto.TextSize = 12
tAuto.BackgroundTransparency = 0.15
for _, c in tAuto:GetChildren() do
	if c:IsA("UIPadding") then c:Destroy() end
end
local function segarkanAuto()
	local on = player:GetAttribute("LX_Auto") == true
	tAuto.Text = on and "AUTO: NYALA" or "AUTO: MATI"
	tAuto.BackgroundColor3 = on and Color3.fromRGB(40, 170, 90) or Color3.fromRGB(110, 110, 110)
end
player:GetAttributeChangedSignal("LX_Auto"):Connect(segarkanAuto)
segarkanAuto()
tAuto.MouseButton1Click:Connect(function()
	local on = not (player:GetAttribute("LX_Auto") == true)
	aksi:InvokeServer("auto", on)
	if on then
		tampilPesan("Auto Mancing nyala: pegang joran dan berdiri di dekat air. Lebih lambat & luck turun.")
	end
end)

-- ===== Jendela toko =====
local jendela = Instance.new("Frame")
local LEBAR, TINGGI = 500, 340
jendela.Size = UDim2.new(0, LEBAR, 0, TINGGI)
jendela.AnchorPoint = Vector2.new(0.5, 0)
jendela.Position = UDim2.new(0.5, 0, 0, 64)
jendela.BackgroundColor3 = Color3.fromRGB(34, 28, 24)
jendela.Visible = false
jendela.Parent = gui
sudut(jendela, 14)
local batas = Instance.new("UISizeConstraint")
batas.MaxSize = Vector2.new(LEBAR, TINGGI)
batas.Parent = jendela
local skala = Instance.new("UIScale")
skala.Parent = jendela
local function sesuaikan()
	-- Letakkan jendela di bawah topbar Roblox (ikon di atas layar) dan skalakan agar selalu muat di layar HP.
	local ukuran = gui.AbsoluteSize
	if ukuran.X < 10 then
		local cam = workspace.CurrentCamera
		ukuran = cam and cam.ViewportSize or Vector2.new(1280, 720)
	end
	local atas = 58
	local ok, inset = pcall(function() return GuiService.TopbarInset end)
	if ok and inset and inset.Max.Y > 0 then atas = inset.Max.Y end
	atas += 6
	jendela.Position = UDim2.new(0.5, 0, 0, atas)
	skala.Scale = math.clamp(math.min((ukuran.X - 24) / LEBAR, (ukuran.Y - atas - 8) / TINGGI), 0.4, 1)
end
sesuaikan()
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(sesuaikan)
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(sesuaikan)

teks(jendela, "Toko Pancing · Pak Joran", UDim2.new(1, -80, 0, 28), UDim2.fromOffset(16, 8), Color3.fromRGB(255, 214, 120))
local lKoin = teks(jendela, "", UDim2.new(0, 200, 0, 20), UDim2.new(0, 16, 0, 38), Color3.fromRGB(255, 240, 200), Enum.Font.Gotham)
lKoin.TextXAlignment = Enum.TextXAlignment.Left
local tTutup = tombol(jendela, "X", UDim2.fromOffset(34, 34), UDim2.new(1, -46, 0, 8), Color3.fromRGB(170, 60, 60))
local tabJoran = tombol(jendela, "Beli Joran", UDim2.fromOffset(130, 32), UDim2.fromOffset(16, 66), Color3.fromRGB(200, 130, 50))
local tabIkan = tombol(jendela, "Jual Ikan", UDim2.fromOffset(130, 32), UDim2.fromOffset(154, 66), Color3.fromRGB(90, 90, 90))
local tJualSemua = tombol(jendela, "Jual Semua", UDim2.fromOffset(170, 32), UDim2.new(1, -186, 0, 66), Color3.fromRGB(40, 150, 90))

local daftar = Instance.new("ScrollingFrame")
daftar.Size = UDim2.new(1, -32, 1, -112)
daftar.Position = UDim2.fromOffset(16, 104)
daftar.BackgroundTransparency = 1
daftar.ScrollBarThickness = 6
daftar.AutomaticCanvasSize = Enum.AutomaticSize.Y
daftar.CanvasSize = UDim2.new()
daftar.Parent = jendela
local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0, 6)
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Parent = daftar

local tab = "joran"
local terakhir = nil
local TAMPIL_AWAL, TAMBAH = 40, 40
local tampilIkan = TAMPIL_AWAL -- jumlah ikan yang digambar; sisanya lewat "Muat lebih banyak"

local function baris(urut)
	local f = Instance.new("Frame")
	f.Size = UDim2.new(1, -8, 0, 48)
	f.BackgroundColor3 = Color3.fromRGB(52, 44, 38)
	f.LayoutOrder = urut
	f.Parent = daftar
	sudut(f, 8)
	return f
end

local gambar
local function kirim(apa, arg)
	local ok, hasil = pcall(function() return aksi:InvokeServer(apa, arg) end)
	if ok and hasil then
		terakhir = hasil
		gambar()
	end
end

function gambar()
	for _, c in daftar:GetChildren() do
		if c:IsA("Frame") or c:IsA("TextLabel") or c:IsA("TextButton") then c:Destroy() end
	end
	local d = terakhir
	if not d then return end
	lKoin.Text = "Koin: " .. tostring(d.koin)
	tabJoran.BackgroundColor3 = tab == "joran" and Color3.fromRGB(200, 130, 50) or Color3.fromRGB(90, 90, 90)
	tabIkan.BackgroundColor3 = tab == "ikan" and Color3.fromRGB(200, 130, 50) or Color3.fromRGB(90, 90, 90)
	tJualSemua.Visible = tab == "ikan" and #d.ikan > 0
	tJualSemua.Text = "Jual Semua (" .. d.total .. ")"
	if tab == "joran" then
		for i, r in d.rods do
			local f = baris(i)
			local n = teks(f, r.nama, UDim2.new(0.5, 0, 0, 24), UDim2.fromOffset(10, 4))
			n.TextXAlignment = Enum.TextXAlignment.Left
			local s = teks(f, string.format("Luck x%.1f · Umpan x%.2f · Tarik x%.2f", r.luck, r.lure, r.power), UDim2.new(0.62, 0, 0, 18), UDim2.fromOffset(10, 29), Color3.fromRGB(200, 190, 170), Enum.Font.Gotham)
			s.TextXAlignment = Enum.TextXAlignment.Left
			if r.punya then
				local b = tombol(f, "Dimiliki", UDim2.fromOffset(130, 36), UDim2.new(1, -140, 0, 8), Color3.fromRGB(80, 80, 80))
				b.AutoButtonColor = false
			else
				local b = tombol(f, "Beli " .. r.harga, UDim2.fromOffset(130, 36), UDim2.new(1, -140, 0, 8), d.koin >= r.harga and Color3.fromRGB(40, 150, 90) or Color3.fromRGB(120, 70, 60))
				b.MouseButton1Click:Connect(function() kirim("beli", r.nama) end)
			end
		end
	else
		if #d.ikan == 0 then
			local l = teks(daftar, "Belum ada ikan. Pergi memancing dulu!", UDim2.new(1, -8, 0, 30), nil, Color3.fromRGB(200, 190, 170), Enum.Font.Gotham)
			l.LayoutOrder = 1
		end
		for i, e in d.ikan do
			if i > tampilIkan then break end
			local f = baris(i)
			local n = teks(f, e.nama, UDim2.new(0.55, 0, 0, 24), UDim2.fromOffset(10, 4), e.rarity == "Monsters" and Color3.new(1, 1, 1) or WARNA_RARITY[e.rarity])
			n.TextXAlignment = Enum.TextXAlignment.Left
			if e.rarity == "Monsters" then
				n.TextStrokeColor3 = Color3.fromRGB(22, 0, 32)
				n.TextStrokeTransparency = 0
				local grad = Instance.new("UIGradient")
				grad.Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(135, 8, 28)),
					ColorSequenceKeypoint.new(0.5, Color3.fromRGB(78, 8, 110)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(155, 12, 48)),
				})
				grad.Parent = n
			end
			local s = teks(f, string.format("%s · %.1f lb", e.rarity, e.berat), UDim2.new(0.55, 0, 0, 18), UDim2.fromOffset(10, 29), Color3.fromRGB(200, 190, 170), Enum.Font.Gotham)
			s.TextXAlignment = Enum.TextXAlignment.Left
			local b = tombol(f, "Jual " .. e.harga, UDim2.fromOffset(130, 36), UDim2.new(1, -140, 0, 8), Color3.fromRGB(40, 150, 90))
			b.MouseButton1Click:Connect(function() kirim("jualSatu", e.id) end)
		end
		if #d.ikan > tampilIkan then
			local lagi = tombol(daftar, string.format("Muat lebih banyak (%d lagi)", #d.ikan - tampilIkan), UDim2.new(1, -8, 0, 34), nil, Color3.fromRGB(90, 90, 90))
			lagi.LayoutOrder = #d.ikan + 1
			lagi.MouseButton1Click:Connect(function()
				tampilIkan += TAMBAH
				gambar()
			end)
		end
	end
end

tabJoran.MouseButton1Click:Connect(function() tab = "joran"; gambar() end)
tabIkan.MouseButton1Click:Connect(function() tab = "ikan"; tampilIkan = TAMPIL_AWAL; gambar() end)
tJualSemua.MouseButton1Click:Connect(function() kirim("jualSemua") end)
tTutup.MouseButton1Click:Connect(function() jendela.Visible = false end)

buka.OnClientEvent:Connect(function()
	tampilIkan = TAMPIL_AWAL
	jendela.Visible = true
	sesuaikan()
	kirim("data")
end)

-- tutup kalau pemain menjauh dari toko
task.spawn(function()
	while true do
		task.wait(0.5)
		if jendela.Visible then
			local toko = workspace:FindFirstChild("TokoPancing")
			local npc = toko and toko:FindFirstChild("Pak Joran")
			local char = player.Character
			local root = char and char:FindFirstChild("HumanoidRootPart")
			if npc and root and (npc:GetPivot().Position - root.Position).Magnitude > 20 then
				jendela.Visible = false
			end
		end
	end
end)

-- Cadangan animasi memegang ikan jika LocalScript_animasiIkan belum ada di tempat Studio
if not _G.__LXAnimasiIkanLoaded then
	_G.__LXAnimasiIkanLoaded = true
	local JOINT_NAMES = {
		"Waist",
		"RightShoulder", "RightElbow", "LeftShoulder", "LeftElbow",
		"Right Shoulder", "Left Shoulder",
	}
	local states = {}
	local function getFishMode(character)
		for _, child in character:GetChildren() do
			if child:IsA("Tool") and child:GetAttribute("IkanId") ~= nil then
				if child:GetAttribute("PeganganDuaTangan") == true or child:GetAttribute("UkuranKategori") == "Besar" then
					return "Besar"
				end
				if child:GetAttribute("UkuranKategori") == "Sedang" then
					return "Sedang"
				end
				return "Kecil"
			end
		end
		return "none"
	end
	local function trackCharacter(character)
		if states[character] then return end
		local motors = {}
		for _, d in character:GetDescendants() do
			if table.find(JOINT_NAMES, d.Name) and (d:IsA("Motor6D") or d:IsA("AnimationConstraint")) then
				motors[d.Name] = d
			end
		end
		local hum = character:FindFirstChildOfClass("Humanoid")
		local isR6 = (hum and hum.RigType == Enum.HumanoidRigType.R6)
			or (character:FindFirstChild("Torso") ~= nil and character:FindFirstChild("UpperTorso") == nil)
		local st = { motors = motors, written = {}, weight = 0, mode = getFishMode(character), isR6 = isR6 }
		states[character] = st
		local function refresh()
			if states[character] then states[character].mode = getFishMode(character) end
		end
		character.ChildAdded:Connect(function(c) if c:IsA("Tool") then refresh() end end)
		character.ChildRemoved:Connect(function(c) if c:IsA("Tool") then refresh() end end)
		character.DescendantAdded:Connect(function(d)
			if table.find(JOINT_NAMES, d.Name) and (d:IsA("Motor6D") or d:IsA("AnimationConstraint")) then
				st.motors[d.Name] = d
			end
		end)
		character.AncestryChanged:Connect(function(_, parent) if not parent then states[character] = nil end end)
	end
	local function watchPlayer(p)
		p.CharacterAdded:Connect(trackCharacter)
		if p.Character then trackCharacter(p.Character) end
	end
	Players.PlayerAdded:Connect(watchPlayer)
	for _, p in Players:GetPlayers() do watchPlayer(p) end
	RunService.PreSimulation:Connect(function(dt)
		local t = os.clock()
		for character, st in states do
			if not character.Parent then states[character] = nil; continue end
			local targetWeight = if st.mode ~= "none" then 1 else 0
			local step = dt / 0.2
			st.weight = if st.weight < targetWeight then math.min(st.weight + step, targetWeight) else math.max(st.weight - step, targetWeight)
			if st.weight <= 0.001 then
				for motor, last in st.written do
					st.written[motor] = nil
					if motor.Transform == last then motor.Transform = CFrame.identity end
				end
				continue
			end
			local k = st.weight * st.weight * (3 - 2 * st.weight)
			local targets = {}
			if st.mode == "Besar" then
				local sway = math.sin(t * 2.2) * math.rad(3.2)
				local tilt = math.cos(t * 1.4) * math.rad(2.0)
				if st.isR6 then
					targets["Right Shoulder"] = CFrame.Angles(math.rad(-18), tilt, math.rad(166) + sway)
					targets["Left Shoulder"] = CFrame.Angles(math.rad(-18), -tilt, math.rad(-166) - sway)
				else
					targets["Waist"] = CFrame.Angles(math.rad(-6) + sway * 0.4, 0, tilt * 0.5)
					targets["RightShoulder"] = CFrame.Angles(math.rad(166) + sway, 0, math.rad(-18) + tilt)
					targets["RightElbow"] = CFrame.Angles(math.rad(20), 0, math.rad(-8))
					targets["LeftShoulder"] = CFrame.Angles(math.rad(166) + sway, 0, math.rad(18) + tilt)
					targets["LeftElbow"] = CFrame.Angles(math.rad(20), 0, math.rad(8))
				end
			elseif st.mode == "Sedang" then
				local bob = math.sin(t * 2.8) * math.rad(2.5)
				if st.isR6 then
					targets["Right Shoulder"] = CFrame.Angles(math.rad(-8), 0, math.rad(68) + bob)
					targets["Left Shoulder"] = CFrame.Angles(math.rad(-22), 0, math.rad(-54) - bob)
				else
					targets["RightShoulder"] = CFrame.Angles(math.rad(64) + bob, 0, math.rad(-10))
					targets["RightElbow"] = CFrame.Angles(math.rad(26), 0, 0)
					targets["LeftShoulder"] = CFrame.Angles(math.rad(52) + bob, 0, math.rad(26))
					targets["LeftElbow"] = CFrame.Angles(math.rad(34), 0, 0)
				end
			else
				local bob = math.sin(t * 3.2) * math.rad(3.0)
				if st.isR6 then
					targets["Right Shoulder"] = CFrame.Angles(0, 0, math.rad(56) + bob)
				else
					targets["RightShoulder"] = CFrame.Angles(math.rad(54) + bob, 0, math.rad(-4))
					targets["RightElbow"] = CFrame.Angles(math.rad(28), 0, 0)
				end
			end
			local touched = {}
			for jointName, targetCf in targets do
				local motor = st.motors[jointName]
				if motor and motor.Parent then
					touched[motor] = true
					local base = motor.Transform
					if st.written[motor] == base then base = CFrame.identity end
					local result = base:Lerp(targetCf, k)
					motor.Transform = result
					st.written[motor] = result
				end
			end
			for motor, last in st.written do
				if not touched[motor] then
					st.written[motor] = nil
					if motor.Transform == last then motor.Transform = CFrame.identity end
				end
			end
		end
	end)
end
