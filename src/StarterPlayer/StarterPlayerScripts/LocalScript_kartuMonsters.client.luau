-- Kartu tangkapan tier Monsters (kartu "CatchCard" milik LX Fishing) dibuat jauh lebih spesial:
-- banner "MONSTER TERTANGKAP", judul gradien merah darah -> ungu, aura gelap berdenyut, bara api melayang,
-- bingkai garis berdenyut, dan vinyet merah-ungu di tepi layar. Hanya berlaku untuk rarity Monsters;
-- kartu lain tidak diubah. File .rbxm LX tidak diedit; kartu didekorasi setelah muncul.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

local MERAH = Color3.fromRGB(150, 0, 28)
local MERAH_TERANG = Color3.fromRGB(230, 20, 60)
local UNGU = Color3.fromRGB(96, 10, 150)
local UNGU_TERANG = Color3.fromRGB(170, 70, 255)
local HITAM = Color3.fromRGB(10, 0, 16)

local function gradien(parent, c0, c1, c2, rot)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, c0),
		ColorSequenceKeypoint.new(0.5, c1),
		ColorSequenceKeypoint.new(1, c2),
	})
	g.Rotation = rot or 0
	g.Parent = parent
	return g
end

local function teks(parent, nama, isi, ukuran, pos, size)
	local t = Instance.new("TextLabel")
	t.Name = nama
	t.BackgroundTransparency = 1
	t.Text = isi
	t.Font = Enum.Font.GothamBlack
	t.TextSize = ukuran
	t.TextColor3 = Color3.new(1, 1, 1)
	t.Position = pos
	t.Size = size
	t.ZIndex = 5
	t.Parent = parent
	local st = Instance.new("UIStroke")
	st.Color = HITAM
	st.Thickness = 2.5
	st.Parent = t
	return t
end

local function hias(kartu)
	local gui = kartu:FindFirstAncestorOfClass("ScreenGui")
	local rarity = kartu:WaitForChild("Rarity", 2)
	if not rarity or not rarity:IsA("TextLabel") or string.upper(rarity.Text) ~= "MONSTERS" then
		return
	end
	if kartu:GetAttribute("MonsterDihias") then return end
	kartu:SetAttribute("MonsterDihias", true)

	local hidup = true
	kartu.AncestryChanged:Connect(function(_, p) if not p then hidup = false end end)
	local objek = {}

	-- warna judul: tulisan nama + tulisan rarity jadi gradien merah darah -> ungu
	rarity.Text = "☠ MONSTERS ☠"
	gradien(rarity, MERAH_TERANG, UNGU_TERANG, MERAH_TERANG, 0)
	for _, nm in ipairs({ "Name", "Weight" }) do
		local t = kartu:FindFirstChild(nm)
		if t and t:IsA("TextLabel") then
			t.TextColor3 = Color3.new(1, 1, 1)
			gradien(t, MERAH_TERANG, Color3.fromRGB(190, 40, 190), UNGU_TERANG, 0)
			local e = t:FindFirstChild("Edge")
			if e then e.Color = HITAM end
		end
	end
	local garis = kartu:FindFirstChild("Line")
	if garis then
		garis.BackgroundColor3 = Color3.new(1, 1, 1)
		gradien(garis, MERAH, UNGU_TERANG, MERAH, 0)
	end

	-- aura gelap di belakang kartu (berdenyut)
	local aura = Instance.new("Frame")
	aura.Name = "AuraMonster"
	aura.AnchorPoint = Vector2.new(0.5, 0.5)
	aura.Position = UDim2.new(0.5, 0, 0.5, -10)
	aura.Size = UDim2.new(1.35, 0, 1.5, 0)
	aura.BackgroundColor3 = Color3.new(1, 1, 1)
	aura.BackgroundTransparency = 0.25
	aura.BorderSizePixel = 0
	aura.ZIndex = -5
	aura.Parent = kartu
	local ac = Instance.new("UICorner")
	ac.CornerRadius = UDim.new(0.5, 0)
	ac.Parent = aura
	local ag = Instance.new("UIGradient")
	ag.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, MERAH),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(40, 0, 60)),
		ColorSequenceKeypoint.new(1, UNGU),
	})
	ag.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.25, 0.55),
		NumberSequenceKeypoint.new(0.5, 0.35),
		NumberSequenceKeypoint.new(0.75, 0.55),
		NumberSequenceKeypoint.new(1, 1),
	})
	ag.Parent = aura

	-- banner di atas kartu
	local banner = teks(kartu, "BannerMonster", "☠ MONSTER TERTANGKAP ☠", 30,
		UDim2.new(0.5, 0, 0, -44), UDim2.new(1, -16, 0, 36))
	banner.AnchorPoint = Vector2.new(0.5, 0)
	banner.TextScaled = true   -- selalu muat di lebar kartu, tidak terpotong di layar sempit/PC/tablet
	local batas = Instance.new("UITextSizeConstraint")
	batas.MaxTextSize = 30
	batas.Parent = banner
	local bg = gradien(banner, MERAH_TERANG, UNGU_TERANG, MERAH_TERANG, 0)
	local sub = teks(kartu, "SubMonster", "MAKHLUK LEGENDA DASAR LAUT", 13,
		UDim2.new(0.5, 0, 0, -8), UDim2.new(1, -16, 0, 16))
	sub.AnchorPoint = Vector2.new(0.5, 0)
	sub.TextScaled = true
	local batas2 = Instance.new("UITextSizeConstraint")
	batas2.MaxTextSize = 14
	batas2.Parent = sub
	sub.TextColor3 = Color3.fromRGB(235, 200, 255)
	sub.Font = Enum.Font.GothamBold

	-- garis bingkai atas & bawah berdenyut
	local bingkai = {}
	for _, y in ipairs({ -50, 268 }) do
		local f = Instance.new("Frame")
		f.Name = "BingkaiMonster"
		f.AnchorPoint = Vector2.new(0.5, 0)
		f.Position = UDim2.new(0.5, 0, 0, y)
		f.Size = UDim2.new(1.15, 0, 0, 3)
		f.BackgroundColor3 = Color3.new(1, 1, 1)
		f.BorderSizePixel = 0
		f.ZIndex = 4
		f.Parent = kartu
		local g = gradien(f, MERAH, UNGU_TERANG, MERAH, 0)
		g.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0),
			NumberSequenceKeypoint.new(0.8, 0), NumberSequenceKeypoint.new(1, 1),
		})
		table.insert(bingkai, f)
	end

	-- bara api / roh melayang naik dari bawah kartu
	local function bara()
		if not hidup then return end
		local b = Instance.new("Frame")
		b.Name = "BaraMonster"
		b.BackgroundColor3 = (math.random() < 0.5) and MERAH_TERANG or UNGU_TERANG
		local d = math.random(4, 9)
		b.Size = UDim2.fromOffset(d, d)
		b.Position = UDim2.new(math.random() * 1.2 - 0.1, 0, 0, 270)
		b.BorderSizePixel = 0
		b.ZIndex = 6
		b.Parent = kartu
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(1, 0)
		c.Parent = b
		local dur = 1.6 + math.random() * 1.4
		local tw = TweenService:Create(b, TweenInfo.new(dur, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
			Position = UDim2.new(b.Position.X.Scale + (math.random() - 0.5) * 0.15, 0, 0, -30 - math.random(0, 60)),
			BackgroundTransparency = 1,
		})
		tw:Play()
		tw.Completed:Connect(function() b:Destroy() end)
	end

	-- vinyet merah-ungu di tepi layar
	local vinyet = {}
	if gui then
		local sisi = {
			{ UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 0.28, 0), 90 },
			{ UDim2.new(0, 0, 0.72, 0), UDim2.new(1, 0, 0.28, 0), 270 },
			{ UDim2.new(0, 0, 0, 0), UDim2.new(0.22, 0, 1, 0), 0 },
			{ UDim2.new(0.78, 0, 0, 0), UDim2.new(0.22, 0, 1, 0), 180 },
		}
		for _, s in ipairs(sisi) do
			local v = Instance.new("Frame")
			v.Name = "VinyetMonster"
			v.Position, v.Size = s[1], s[2]
			v.BackgroundColor3 = Color3.new(1, 1, 1)
			v.BorderSizePixel = 0
			v.ZIndex = -10
			v.Parent = gui
			local g = gradien(v, Color3.fromRGB(120, 0, 30), Color3.fromRGB(60, 0, 90), Color3.fromRGB(20, 0, 40), s[3])
			g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
			g.Rotation = s[3]
			table.insert(vinyet, v)
			table.insert(objek, v)
		end
	end

	-- kalau banner di atas kartu keluar dari layar (layar pendek), pindahkan ke dalam area kartu
	task.defer(function()
		task.wait(0.1)
		if not kartu.Parent or not gui then return end
		local sk = kartu.AbsoluteSize.Y / 284
		if kartu.AbsolutePosition.Y - 52 * sk < 6 then
			banner.Position = UDim2.new(0.5, 0, 0, 2)
			sub.Position = UDim2.new(0.5, 0, 0, 38)
			bingkai[1].Position = UDim2.new(0.5, 0, 0, 0)
		end
	end)

	local mulai = os.clock()
	local akhir
	akhir = RunService.RenderStepped:Connect(function()
		if not hidup or not kartu.Parent then
			akhir:Disconnect()
			for _, o in ipairs(objek) do o:Destroy() end
			return
		end
		local t = os.clock() - mulai
		local denyut = 0.5 + 0.5 * math.sin(t * 5)
		aura.BackgroundTransparency = 0.15 + 0.2 * (1 - denyut)
		aura.Size = UDim2.new(1.35 + 0.05 * denyut, 0, 1.5 + 0.05 * denyut, 0)
		bg.Offset = Vector2.new(math.sin(t * 2) * 0.35, 0)
		for _, f in ipairs(bingkai) do f.BackgroundTransparency = 0.1 + 0.5 * (1 - denyut) end
		for _, v in ipairs(vinyet) do
			-- muncul cepat lalu mengikuti denyut; menghilang bersama kartu
			v.BackgroundTransparency = math.clamp(0.15 + 0.25 * (1 - denyut) + math.max(0, t - 3.2) * 4, 0, 1)
		end
		if math.random() < 0.55 then bara() end
	end)
end

local function pantau(o)
	if o:IsA("Frame") and o.Name == "CatchCard" then
		task.spawn(hias, o)
	end
end
playerGui.DescendantAdded:Connect(pantau)
for _, o in ipairs(playerGui:GetDescendants()) do pantau(o) end
