-- Kartu tangkapan tier Monsters dan Secret (kartu "CatchCard" milik LX Fishing) didekorasi supaya terasa spesial.
--   Monsters: merah gelap + ungu gelap, banner tengkorak, bara api, vinyet.
--   Secret:   hijau tua + emas tua.
-- Semua dekorasi hidup di dalam kartu atau di ScreenGui sendiri yang menutupi SELURUH layar (ScreenInsets = None),
-- jadi tidak ada sisi yang terpotong. File .rbxm LX tidak diedit; kartu didekorasi setelah muncul.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

local HITAM = Color3.fromRGB(10, 0, 16)

local TEMA = {
	MONSTERS = {
		rarity = "☠ MONSTERS ☠",
		banner = "☠ MONSTER TERTANGKAP ☠",
		sub = "MAKHLUK LEGENDA DASAR LAUT",
		terang1 = Color3.fromRGB(230, 20, 60), terang2 = Color3.fromRGB(170, 70, 255),
		tengah = Color3.fromRGB(190, 40, 190),
		gelap1 = Color3.fromRGB(150, 0, 28), gelap2 = Color3.fromRGB(96, 10, 150),
		vinyet = { Color3.fromRGB(120, 0, 30), Color3.fromRGB(60, 0, 90), Color3.fromRGB(20, 0, 40) },
		tepi = HITAM, penuh = true,
	},
	SECRET = {
		rarity = "✦ SECRET ✦",
		banner = "✦ HARTA RAHASIA ✦",
		sub = "TEMUAN LANGKA",
		terang1 = Color3.fromRGB(46, 150, 80), terang2 = Color3.fromRGB(214, 168, 44),
		tengah = Color3.fromRGB(120, 150, 56),
		gelap1 = Color3.fromRGB(18, 84, 44), gelap2 = Color3.fromRGB(150, 110, 22),
		vinyet = { Color3.fromRGB(20, 80, 40), Color3.fromRGB(70, 80, 20), Color3.fromRGB(10, 30, 16) },
		tepi = Color3.fromRGB(6, 22, 10), penuh = false,
	},
}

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

local function teks(parent, nama, isi, ukuran, pos, size, tepi)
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
	st.Color = tepi
	st.Thickness = 2.5
	st.Parent = t
	return t
end

local function hias(kartu)
	local rarity = kartu:WaitForChild("Rarity", 2)
	if not rarity or not rarity:IsA("TextLabel") then return end
	local kode = string.upper(rarity.Text)
	local tema = TEMA[kode]
	if not tema then return end
	if kartu:GetAttribute("Dihias") then return end
	kartu:SetAttribute("Dihias", true)

	local hidup = true
	kartu.AncestryChanged:Connect(function(_, p) if not p then hidup = false end end)
	local objek = {}

	-- judul: tulisan rarity, nama, dan berat jadi gradien
	rarity.Text = tema.rarity
	gradien(rarity, tema.terang1, tema.terang2, tema.terang1, 0)
	for _, nm in ipairs({ "Name", "Weight" }) do
		local t = kartu:FindFirstChild(nm)
		if t and t:IsA("TextLabel") then
			t.TextColor3 = Color3.new(1, 1, 1)
			gradien(t, tema.terang1, tema.tengah, tema.terang2, 0)
			local e = t:FindFirstChild("Edge")
			if e then e.Color = tema.tepi end
		end
	end
	local garis = kartu:FindFirstChild("Line")
	if garis then
		garis.BackgroundColor3 = Color3.new(1, 1, 1)
		gradien(garis, tema.gelap1, tema.terang2, tema.gelap1, 0)
	end

	-- banner di atas kartu
	local banner = teks(kartu, "BannerDekor", tema.banner, 30, UDim2.new(0.5, 0, 0, -44), UDim2.new(1, -16, 0, 36), tema.tepi)
	banner.AnchorPoint = Vector2.new(0.5, 0)
	banner.TextScaled = true   -- selalu muat di lebar kartu
	local batas = Instance.new("UITextSizeConstraint")
	batas.MaxTextSize = 30
	batas.Parent = banner
	local bg = gradien(banner, tema.terang1, tema.terang2, tema.terang1, 0)
	local sub = teks(kartu, "SubDekor", tema.sub, 13, UDim2.new(0.5, 0, 0, -8), UDim2.new(1, -16, 0, 16), tema.tepi)
	sub.AnchorPoint = Vector2.new(0.5, 0)
	sub.TextScaled = true
	sub.Font = Enum.Font.GothamBold
	sub.TextColor3 = Color3.fromRGB(240, 235, 210)
	local batas2 = Instance.new("UITextSizeConstraint")
	batas2.MaxTextSize = 14
	batas2.Parent = sub

	-- garis bingkai atas & bawah berdenyut (memudar di kedua ujung, tidak ada tepi keras)
	local bingkai = {}
	for _, y in ipairs({ -50, 268 }) do
		local f = Instance.new("Frame")
		f.Name = "BingkaiDekor"
		f.AnchorPoint = Vector2.new(0.5, 0)
		f.Position = UDim2.new(0.5, 0, 0, y)
		f.Size = UDim2.new(1.0, 0, 0, 3)
		f.BackgroundColor3 = Color3.new(1, 1, 1)
		f.BorderSizePixel = 0
		f.ZIndex = 4
		f.Parent = kartu
		local g = gradien(f, tema.gelap1, tema.terang2, tema.gelap1, 0)
		g.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0),
			NumberSequenceKeypoint.new(0.8, 0), NumberSequenceKeypoint.new(1, 1),
		})
		table.insert(bingkai, f)
	end

	-- bara melayang naik dari bawah kartu
	local function bara()
		if not hidup then return end
		local b = Instance.new("Frame")
		b.Name = "BaraDekor"
		b.BackgroundColor3 = (math.random() < 0.5) and tema.terang1 or tema.terang2
		local d = math.random(4, 9)
		b.Size = UDim2.fromOffset(d, d)
		b.Position = UDim2.new(math.random() * 0.9 + 0.05, 0, 0, 270)
		b.BorderSizePixel = 0
		b.ZIndex = 6
		b.Parent = kartu
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(1, 0)
		c.Parent = b
		local dur = 1.6 + math.random() * 1.4
		local tw = TweenService:Create(b, TweenInfo.new(dur, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
			Position = UDim2.new(b.Position.X.Scale + (math.random() - 0.5) * 0.15, 0, 0, 20 - math.random(0, 60)),
			BackgroundTransparency = 1,
		})
		tw:Play()
		tw.Completed:Connect(function() b:Destroy() end)
	end

	-- vinyet tepi layar: ScreenGui sendiri, menutupi seluruh layar sampai ke tepi fisik
	local vinyet = {}
	local layar = Instance.new("ScreenGui")
	layar.Name = "VinyetKartu"
	layar.IgnoreGuiInset = true
	layar.ScreenInsets = Enum.ScreenInsets.None
	layar.ResetOnSpawn = false
	layar.DisplayOrder = 19
	layar.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	layar.Parent = playerGui
	table.insert(objek, layar)
	local sisi = {
		{ UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 0.3, 0), 90 },
		{ UDim2.new(0, 0, 0.7, 0), UDim2.new(1, 0, 0.3, 0), 270 },
		{ UDim2.new(0, 0, 0, 0), UDim2.new(0.22, 0, 1, 0), 0 },
		{ UDim2.new(0.78, 0, 0, 0), UDim2.new(0.22, 0, 1, 0), 180 },
	}
	for _, sd in ipairs(sisi) do
		local v = Instance.new("Frame")
		v.Name = "Vinyet"
		v.Position, v.Size = sd[1], sd[2]
		v.BackgroundColor3 = Color3.new(1, 1, 1)
		v.BorderSizePixel = 0
		v.Parent = layar
		local g = gradien(v, tema.vinyet[1], tema.vinyet[2], tema.vinyet[3], sd[3])
		g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
		g.Rotation = sd[3]
		table.insert(vinyet, v)
	end

	-- kalau banner di atas kartu keluar dari layar (layar pendek), pindahkan ke dalam area kartu
	task.defer(function()
		task.wait(0.1)
		if not kartu.Parent then return end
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
		bg.Offset = Vector2.new(math.sin(t * 2) * 0.35, 0)
		for _, f in ipairs(bingkai) do f.BackgroundTransparency = 0.1 + 0.5 * (1 - denyut) end
		for _, v in ipairs(vinyet) do
			v.BackgroundTransparency = math.clamp(0.25 + 0.2 * (1 - denyut) + math.max(0, t - 3.2) * 4, 0, 1)
		end
		if math.random() < (tema.penuh and 0.55 or 0.25) then bara() end
	end)
end

local function pantau(o)
	if o:IsA("Frame") and o.Name == "CatchCard" then
		task.spawn(hias, o)
	end
end
playerGui.DescendantAdded:Connect(pantau)
for _, o in ipairs(playerGui:GetDescendants()) do pantau(o) end
