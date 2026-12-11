-- Sistem pancing LX Fishing + Toko Pancing (Pak Joran) + ikan sebagai item + auto fishing
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local InsertService = game:GetService("InsertService")
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")

local LX = RS:WaitForChild("LX_Fishing")
local Fishing = require(LX:WaitForChild("API"))
local Settings = require(LX:WaitForChild("Settings"))
local Catalog = require(LX:WaitForChild("Internal"):WaitForChild("Catalog"))
local FishSize = require(RS:WaitForChild("LXFishSize"))
local Database = require(SSS:WaitForChild("DatabaseModule"))

-- ===== Harga (bisa diubah) =====
local HARGA_ROD = {
	Driftwood = 0, Ember = 500, Frost = 1200, Bloom = 2500, Venom = 4500,
	Gale = 7000, Storm = 11000, Midas = 18000, Comet = 27000, Abyss = 40000,
}
local HARGA_IKAN = {
	Common = 8,
	Uncommon = 20,
	Rare = 50,
	Epic = 120,
	Legendary = 350,
	Mythic = 900,
	Secret = 2500,
	Monsters = 6500,
}
local MAKS_TAS = 150 -- lebih dari ini, ikan langsung dijual otomatis

-- ===== Daftar Ikan Tambahan (Asset ID) =====
local IKAN_TAMBAHAN_IDS = {
	130843005739076,
	14483146825,
	9171712297,
	14486972808,
}

-- ===== Remote =====
local folder = Instance.new("Folder")
folder.Name = "LX_Toko"
folder.Parent = RS
local aksi = Instance.new("RemoteFunction")
aksi.Name = "Aksi"
aksi.Parent = folder
local buka = Instance.new("RemoteEvent")
buka.Name = "BukaToko"
buka.Parent = folder
local kabar = Instance.new("RemoteEvent")
kabar.Name = "Kabar"
kabar.Parent = folder

-- ===== Data =====
local store = DataStoreService:GetDataStore("LXTokoIkan_v1")
local data: { [Player]: any } = {}

local function muat(p)
	local ok, d = pcall(function() return store:GetAsync("u" .. p.UserId) end)
	if not ok or type(d) ~= "table" then d = {} end
	d.rods = type(d.rods) == "table" and d.rods or {}
	d.ikan = type(d.ikan) == "table" and d.ikan or {}
	d.rods.Driftwood = true
	return d
end
local function simpan(p)
	local d = data[p]
	if d then pcall(function() store:SetAsync("u" .. p.UserId, d) end) end
end

local function koin(p)
	local akun = Database.Get(p.UserId)
	return akun and tonumber(akun.coins) or 0
end
local function ubahKoin(p, n)
	if not Database.AddCoins(p.UserId, n) then return false end
	if _G.DanauPushState then pcall(_G.DanauPushState, p) else Database.SyncAttributes(p) end
	return true
end

local infoIkan = {}
local function segarkanInfoIkan()
	table.clear(infoIkan)
	for _, f in Settings.fish do
		infoIkan[f.name] = f
	end
end
segarkanInfoIkan()

-- Klasifikasi ukuran -> tier, berat, dan tarikan:
-- Kecil (< 3.5 stud): Common, Uncommon, Rare, sampai Epic (tarikan gampang)
-- Sedang (3.5 - < 9.0 stud): Legendary, Mythic, sampai Secret (tarikan sedang-berat)
-- Besar (>= 9.0 stud): Monsters (tarikan berat, dipegang dua tangan ke atas)
local function klasifikasiDariUkuran(panjangStud: number): (string, string, number, number, number, number)
	if panjangStud < 1.2 then
		return "Kecil", "Common", 0.4, 1.8, 0.55, 4
	elseif panjangStud < 2.0 then
		return "Kecil", "Uncommon", 1.2, 4.5, 0.72, 6
	elseif panjangStud < 2.7 then
		return "Kecil", "Rare", 3, 10, 0.92, 8
	elseif panjangStud < 3.5 then
		return "Kecil", "Epic", 8, 28, 1.1, 10
	elseif panjangStud < 5.2 then
		return "Sedang", "Legendary", 18, 65, 1.3, 13
	elseif panjangStud < 7.0 then
		return "Sedang", "Mythic", 35, 120, 1.48, 16
	elseif panjangStud < 9.0 then
		return "Sedang", "Secret", 60, 210, 1.62, 18
	else
		local ekstra = math.max(0, panjangStud - 9)
		local power = 1.85 + math.min(0.4, ekstra * 0.015)
		local seconds = 21 + math.min(7, math.floor(ekstra * 0.25))
		local minW = math.round(180 + math.min(400, ekstra * 10))
		local maxW = math.round(minW * 3.5)
		return "Besar", "Monsters", minW, maxW, power, seconds
	end
end

local function rapikanNamaIkan(raw: string): string
	local s = raw:gsub("_+", " "):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
	return s
end

-- Pisahkan isi asset satu per satu (jika asset berupa pack/Folder/Model berisi banyak ikan)
local function kumpulkanModelSatuan(root: Instance, out: { { model: Model, label: string } })
	local function proses(inst: Instance)
		if inst:IsA("Folder") then
			for _, c in inst:GetChildren() do
				proses(c)
			end
		elseif inst:IsA("Model") then
			local hasDirectPart = false
			local childModels = {}
			local childFolders = {}
			for _, c in inst:GetChildren() do
				if c:IsA("BasePart") then
					hasDirectPart = true
				elseif c:IsA("Model") then
					table.insert(childModels, c)
				elseif c:IsA("Folder") then
					table.insert(childFolders, c)
				end
			end
			if not hasDirectPart and (#childModels >= 2 or #childFolders >= 1) then
				for _, c in inst:GetChildren() do
					proses(c)
				end
			else
				table.insert(out, { model = inst, label = rapikanNamaIkan(inst.Name) })
			end
		elseif inst:IsA("BasePart") then
			local m = Instance.new("Model")
			m.Name = inst.Name
			local clonePart = inst:Clone()
			clonePart.Parent = m
			m.PrimaryPart = clonePart
			table.insert(out, { model = m, label = rapikanNamaIkan(inst.Name) })
		end
	end
	for _, c in root:GetChildren() do
		proses(c)
	end
end

local function bersihkanModelSatuan(srcModel: Model, kode: string): Model?
	local model = srcModel:Clone()
	for _, d in model:GetDescendants() do
		if d:IsA("LuaSourceContainer")
			or d:IsA("ProximityPrompt")
			or d:IsA("ClickDetector")
			or d:IsA("Humanoid")
			or d:IsA("Seat")
			or d:IsA("VehicleSeat")
			or d:IsA("JointInstance")
			or d:IsA("Constraint")
			or d:IsA("BodyMover")
			or d:IsA("ForceField")
		then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = false
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Massless = true
		end
	end

	local firstPart: BasePart? = model:FindFirstChildWhichIsA("BasePart", true)
	if not firstPart then
		model:Destroy()
		return nil
	end
	model.PrimaryPart = firstPart
	model.Name = kode
	return model
end

-- Muat 4 asset ikan tambahan di server lalu pisahkan satu per satu ke LX_Fishing/Fish
task.spawn(function()
	local fishFolder = LX:FindFirstChild("Fish")
	if not fishFolder then
		fishFolder = Instance.new("Folder")
		fishFolder.Name = "Fish"
		fishFolder.Parent = LX
	end

	local sudahAdaNama = {}
	for _, f in Settings.fish do
		sudahAdaNama[f.name] = true
	end

	for _, assetId in IKAN_TAMBAHAN_IDS do
		local ok, container = pcall(function()
			return InsertService:LoadAsset(assetId)
		end)
		if not ok or not container then
			warn("[LX Fishing] Gagal memuat asset ikan " .. tostring(assetId) .. ": " .. tostring(container))
			continue
		end

		local daftarModel: { { model: Model, label: string } } = {}
		kumpulkanModelSatuan(container, daftarModel)

		for idx, item in daftarModel do
			local label = item.label
			if label == "" or label == "Model" or label == "Part" or label == "Folder" then
				label = "Ikan " .. tostring(assetId) .. (#daftarModel > 1 and (" #" .. idx) or "")
			end
			local safeSlug = label:gsub("[^%w]+", "_")
			local kode = string.format("Ikan_%d_%d_%s", assetId, idx, safeSlug)
			local cleaned = bersihkanModelSatuan(item.model, kode)
			if not cleaned then
				continue
			end

			local lama = fishFolder:FindFirstChild(kode)
			if lama then lama:Destroy() end
			cleaned.Parent = fishFolder

			local ext = cleaned:GetExtentsSize()
			local panjangAsli = math.max(ext.X, ext.Y, ext.Z)
			local kategori, rarity, minW, maxW, power, seconds = klasifikasiDariUkuran(panjangAsli)

			if not sudahAdaNama[kode] then
				sudahAdaNama[kode] = true
				table.insert(Settings.fish, {
					name = kode,
					label = label,
					assetId = assetId,
					rarity = rarity,
					min = minW,
					max = maxW,
					power = power,
					seconds = seconds,
					sizeCategory = kategori,
					modelStuds = panjangAsli,
				})
			end
		end

		container:Destroy()
		segarkanInfoIkan()
	end
end)

local function nilaiIkan(e)
	local f = infoIkan[e.f] or {}
	local lo, hi = f.min or 1, f.max or (f.min or 1) * 3
	local frac = hi > lo and math.clamp((e.w - lo) / (hi - lo), 0, 1) or 0.5
	local n = (HARGA_IKAN[e.r] or 8) * (0.6 + 0.9 * frac)
	if e.m then n *= 2 end
	return math.max(1, math.floor(n))
end

-- ===== Ikan jadi item yang bisa dipegang =====
local function buatTool(e)
	local tool = Instance.new("Tool")
	tool.Name = e.l
	tool.CanBeDropped = false
	tool.ToolTip = string.format("%s · %.1f lb · %d Koin", e.r, e.w, nilaiIkan(e))
	tool:SetAttribute("IkanId", e.id)
	tool:SetAttribute("Rarity", e.r)
	tool:SetAttribute("Berat", e.w)
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.4, 0.4, 0.4)
	handle.Transparency = 1
	handle.CanCollide = false
	handle.CanQuery = false
	handle.CanTouch = false
	handle.Massless = true
	handle.Parent = tool
	tool.Grip = CFrame.new(0, -0.15, 0)
	local tinggiIkan = 0.5

	local f = infoIkan[e.f] or {}
	local panjangAkhir = f.modelStuds or 1.5
	local kategoriUkuran = f.sizeCategory
	if not kategoriUkuran then
		if e.r == "Monsters" or panjangAkhir >= 9.0 then
			kategoriUkuran = "Besar"
		elseif e.r == "Legendary" or e.r == "Mythic" or e.r == "Secret" or panjangAkhir >= 3.5 then
			kategoriUkuran = "Sedang"
		else
			kategoriUkuran = "Kecil"
		end
	end

	local model = Catalog.spawn(e.f, e.m)
	if model then
		for _, d in model:GetDescendants() do
			if d:IsA("LuaSourceContainer") then d:Destroy() end
		end
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = false
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
				d.Massless = true
			end
		end
		local lo, hi = f.min or 1, f.max or 3
		local size = model:GetExtentsSize()
		local panjang = math.max(size.X, size.Y, size.Z)
		local target = FishSize.studs(e.f, e.w, lo, hi)
		-- Spesies tambahan/mutasi yang tidak ada di tabel tetap memakai proporsi model aslinya,
		-- namun dibatasi agar ikan raksasa tetap muat dipegang di atas kepala tanpa menutupi seluruh map.
		if target and panjang > 0 then
			model:ScaleTo(model:GetScale() * target / panjang)
		elseif panjang > 11 then
			model:ScaleTo(model:GetScale() * 11 / panjang)
		end
		local box, scaled = model:GetBoundingBox()
		tinggiIkan = scaled.Y
		local length = math.max(scaled.X, scaled.Y, scaled.Z)
		panjangAkhir = length
		if e.r == "Monsters" or length >= 4.5 then
			kategoriUkuran = "Besar"
		elseif length >= 2.2 and kategoriUkuran == "Kecil" then
			kategoriUkuran = "Sedang"
		end

		local support
		if kategoriUkuran == "Besar" then
			-- Kedua tangan diangkat ke atas kepala: ikan berada melintang di atas kedua tangan.
			support = handle.CFrame * CFrame.new(-0.85, -(scaled.Y / 2 + 0.45), -0.15)
				* CFrame.Angles(math.rad(180), math.rad(90), 0)
		else
			-- Tangan menyangga perut dekat ekor; ikan melintang di depan, bukan keluar dari kepalan.
			support = handle.CFrame * CFrame.new(-length * 0.18, scaled.Y / 2 + 0.08, -0.45)
				* CFrame.Angles(0, math.rad(90), 0)
		end
		model:PivotTo(support * box:ToObjectSpace(model:GetPivot()))
		local cm = FishSize.centimeters(e.f, e.w, lo, hi)
		if cm then
			tool:SetAttribute("PanjangCm", cm)
			tool.ToolTip ..= string.format(" · %.0f cm", cm)
		end
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				local w = Instance.new("WeldConstraint")
				w.Part0, w.Part1 = handle, d
				w.Parent = d
			end
		end
		model.Parent = tool
	end

	tool:SetAttribute("UkuranKategori", kategoriUkuran)
	tool:SetAttribute("PeganganDuaTangan", kategoriUkuran == "Besar")

	-- papan nama di atas ikan saat dipegang
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(200, 48)
	bb.StudsOffset = Vector3.new(0, tinggiIkan + 0.9, 0)
	bb.MaxDistance = 45
	bb.Adornee = handle
	bb.Parent = handle
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.GothamBold
	t.TextScaled = true
	t.TextColor3 = Color3.new(1, 1, 1)
	t.TextStrokeTransparency = 0.25
	if e.r == "Monsters" then
		t.Font = Enum.Font.FredokaOne
		t.TextColor3 = Color3.new(1, 1, 1)
		t.TextStrokeColor3 = Color3.fromRGB(22, 0, 32)
		t.TextStrokeTransparency = 0
		t.Text = string.format("☠ %s ☠\n%.1f lb · MONSTERS", e.l, e.w)
		local grad = Instance.new("UIGradient")
		grad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(135, 8, 28)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(78, 8, 110)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(155, 12, 48)),
		})
		grad.Rotation = 18
		grad.Parent = t
	else
		t.Text = string.format("%s\n%.1f lb · %s", e.l, e.w, e.r)
	end
	t.Parent = bb
	return tool
end

-- Tool ikan darurat kalau model ikannya gagal dibuat, supaya ikan tetap masuk tas
local function buatToolAman(e)
	local ok, tool = pcall(buatTool, e)
	if ok and tool then return tool end
	warn("[Toko] gagal membuat tool ikan " .. tostring(e.l) .. ": " .. tostring(tool))
	local t = Instance.new("Tool")
	t.Name = e.l
	t.CanBeDropped = false
	t.RequiresHandle = false
	t.ToolTip = string.format("%s · %.1f lb · %d Koin", e.r, e.w, nilaiIkan(e))
	t:SetAttribute("IkanId", e.id)
	t:SetAttribute("Rarity", e.r)
	t:SetAttribute("Berat", e.w)
	t:SetAttribute("UkuranKategori", e.r == "Monsters" and "Besar" or "Kecil")
	t:SetAttribute("PeganganDuaTangan", e.r == "Monsters")
	return t
end

-- Samakan isi tas dengan data: tambahkan tool untuk ikan yang belum punya tool.
-- Aman dipanggil berulang (tidak membuat dobel) dan memberi jeda supaya ratusan ikan tidak membuat server macet.
local sedangSinkron: { [Player]: boolean } = {}
local function isiTas(p)
	if sedangSinkron[p] then return end
	local d = data[p]
	local bp = p:FindFirstChild("Backpack")
	if not d or not bp then return end
	sedangSinkron[p] = true
	local ada = {}
	for _, wadah in { bp, p.Character } do
		if wadah then
			for _, c in wadah:GetChildren() do
				local id = c:IsA("Tool") and c:GetAttribute("IkanId")
				if id then ada[id] = true end
			end
		end
	end
	local dibuat = 0
	for _, e in table.clone(d.ikan) do
		if not ada[e.id] then
			local bpSekarang = p:FindFirstChild("Backpack")
			if not bpSekarang or data[p] ~= d then break end
			if not table.find(d.ikan, e) then continue end -- sudah terjual selagi menunggu
			buatToolAman(e).Parent = bpSekarang
			dibuat += 1
			if dibuat % 8 == 0 then task.wait() end
		end
	end
	sedangSinkron[p] = nil
end

local function hapusTool(p, id)
	for _, wadah in { p:FindFirstChild("Backpack"), p.Character } do
		if wadah then
			for _, c in wadah:GetChildren() do
				if c:IsA("Tool") and c:GetAttribute("IkanId") == id then c:Destroy() end
			end
		end
	end
end

local function beriRod(p)
	local d = data[p]
	if not d then return end
	for rod in d.rods do
		if HARGA_ROD[rod] then pcall(Fishing.give, p, rod) end
	end
end

Players.PlayerAdded:Connect(function(p)
	data[p] = muat(p)
	p:SetAttribute("LX_Auto", false)
	beriRod(p)
	p.CharacterAdded:Connect(function()
		p:WaitForChild("Backpack", 10)
		task.wait(0.5)
		isiTas(p)
	end)
	if p.Character then task.spawn(isiTas, p) end
end)
for _, p in Players:GetPlayers() do
	if not data[p] then
		data[p] = muat(p)
		beriRod(p)
		task.spawn(isiTas, p)
	end
end
Players.PlayerRemoving:Connect(function(p)
	simpan(p)
	data[p] = nil
	sedangSinkron[p] = nil
end)
game:BindToClose(function()
	for _, p in Players:GetPlayers() do simpan(p) end
end)
-- Jaring pengaman: ikan yang tersimpan di data tapi belum punya tool (mis. saat respawn/tas belum siap) ditambahkan lagi
task.spawn(function()
	while true do
		task.wait(4)
		for _, p in Players:GetPlayers() do
			if data[p] and p:FindFirstChild("Backpack") then task.spawn(isiTas, p) end
		end
	end
end)
task.spawn(function()
	while true do
		task.wait(120)
		for _, p in Players:GetPlayers() do simpan(p) end
	end
end)

-- ===== Tangkapan masuk ke tas =====
Fishing.caught:Connect(function(p, catch)
	local d = data[p]
	if not d then return end
	local e = {
		id = HttpService:GenerateGUID(false),
		f = catch.fish, l = catch.label, r = catch.rarity or "Common",
		w = tonumber(catch.weight) or 1, m = catch.mutation,
	}
	if #d.ikan >= MAKS_TAS then
		local n = nilaiIkan(e)
		ubahKoin(p, n)
		kabar:FireClient(p, "Tas penuh! " .. e.l .. " langsung dijual +" .. n .. " Koin")
		return
	end
	table.insert(d.ikan, e)
	local bp = p:FindFirstChild("Backpack")
	if bp then buatToolAman(e).Parent = bp end
end)

-- ===== Aksi toko =====
local function ringkas(p)
	local d = data[p]
	local rods = {}
	for name, st in Settings.rods do
		table.insert(rods, { nama = name, urut = st.order, harga = HARGA_ROD[name] or 0, punya = d.rods[name] == true,
			luck = st.luck, lure = st.lure, power = st.power })
	end
	table.sort(rods, function(a, b) return a.urut < b.urut end)
	local ikan, total = {}, 0
	for _, e in d.ikan do
		local n = nilaiIkan(e)
		total += n
		table.insert(ikan, { id = e.id, nama = e.l, rarity = e.r, berat = e.w, harga = n })
	end
	return { koin = koin(p), rods = rods, ikan = ikan, total = total, auto = p:GetAttribute("LX_Auto") == true }
end

local jeda: { [Player]: number } = {}
aksi.OnServerInvoke = function(p, apa, arg)
	local d = data[p]
	if not d then return nil end
	if jeda[p] and os.clock() - jeda[p] < 0.2 then return ringkas(p) end
	jeda[p] = os.clock()
	if apa == "beli" and type(arg) == "string" and HARGA_ROD[arg] and not d.rods[arg] then
		local h = HARGA_ROD[arg]
		if koin(p) >= h and ubahKoin(p, -h) then
			d.rods[arg] = true
			pcall(Fishing.give, p, arg)
			kabar:FireClient(p, "Kamu membeli joran " .. arg .. "!")
		else
			kabar:FireClient(p, "Koin tidak cukup")
		end
	elseif apa == "jualSatu" and type(arg) == "string" then
		for i, e in d.ikan do
			if e.id == arg then
				table.remove(d.ikan, i)
				hapusTool(p, e.id)
				local n = nilaiIkan(e)
				ubahKoin(p, n)
				kabar:FireClient(p, "Terjual " .. e.l .. " +" .. n .. " Koin")
				break
			end
		end
	elseif apa == "jualSemua" then
		local total = 0
		for _, e in d.ikan do
			total += nilaiIkan(e)
		end
		if total > 0 then
			for _, wadah in { p:FindFirstChild("Backpack"), p.Character } do
				if wadah then
					for _, c in wadah:GetChildren() do
						if c:IsA("Tool") and c:GetAttribute("IkanId") then c:Destroy() end
					end
				end
			end
			table.clear(d.ikan)
			ubahKoin(p, total)
			kabar:FireClient(p, "Semua ikan terjual +" .. total .. " Koin")
		end
	elseif apa == "auto" then
		p:SetAttribute("LX_Auto", arg == true)
	end
	return ringkas(p)
end

-- ===== Bangunan toko + penjaga (Pak Joran) =====
local POS_TOKO = Vector3.new(-24, 0, 2) -- tepi dermaga, geser angka ini untuk memindahkan toko
local HADAP = Vector3.new(1, 0, 0)       -- arah toko menghadap

task.spawn(function()
	task.wait(3) -- tunggu peta selesai dibangun
	local params = RaycastParams.new()
	params.IgnoreWater = true
	local hit = workspace:Raycast(POS_TOKO + Vector3.new(0, 200, 0), Vector3.new(0, -400, 0), params)
	local y = hit and hit.Position.Y or 0
	local dasar = CFrame.lookAt(Vector3.new(POS_TOKO.X, y, POS_TOKO.Z), Vector3.new(POS_TOKO.X, y, POS_TOKO.Z) + HADAP)

	local toko = Instance.new("Model")
	toko.Name = "TokoPancing"
	local function blok(nama, ukuran, cf, warna, bahan)
		local b = Instance.new("Part")
		b.Name = nama
		b.Anchored = true
		b.Size = ukuran
		b.CFrame = dasar * cf
		b.Color = warna
		b.Material = bahan or Enum.Material.WoodPlanks
		b.TopSurface, b.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		b.Parent = toko
		return b
	end
	local kayu = Color3.fromRGB(120, 82, 52)
	local gelap = Color3.fromRGB(78, 52, 34)
	blok("Lantai", Vector3.new(14, 0.6, 10), CFrame.new(0, 0.3, 1), gelap)
	blok("Meja", Vector3.new(10, 3, 2), CFrame.new(0, 2.1, -2.5), kayu)
	blok("MejaAtas", Vector3.new(10.6, 0.3, 2.6), CFrame.new(0, 3.75, -2.5), gelap)
	for _, x in { -6.5, 6.5 } do
		for _, z in { -4, 5.5 } do
			blok("Tiang", Vector3.new(0.7, 10, 0.7), CFrame.new(x, 5.3, z), gelap, Enum.Material.Wood)
		end
	end
	blok("Atap", Vector3.new(15.5, 0.5, 12.5), CFrame.new(0, 10.5, 0.75) * CFrame.Angles(math.rad(-8), 0, 0), Color3.fromRGB(176, 60, 48), Enum.Material.Fabric)
	blok("Dinding", Vector3.new(13, 9.4, 0.4), CFrame.new(0, 5.3, 5.5), kayu)
	local papan = blok("Papan", Vector3.new(9, 2, 0.3), CFrame.new(0, 12.2, -4.2), gelap)
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.PixelsPerStud = 40
	sg.Parent = papan
	local tl = Instance.new("TextLabel")
	tl.Size = UDim2.fromScale(1, 1)
	tl.BackgroundTransparency = 1
	tl.Font = Enum.Font.FredokaOne
	tl.TextScaled = true
	tl.TextColor3 = Color3.fromRGB(255, 214, 120)
	tl.Text = "TOKO PANCING"
	tl.Parent = sg
	-- Model joran LX lengkap: gagang, reel, ruas dan cincin, bukan Tool yang bisa diambil.
	blok("RakJoran", Vector3.new(11, 0.2, 0.8), CFrame.new(0, 3.5, 4.8), gelap)
	local templates = LX:WaitForChild("Rods")
	for i, name in { "Driftwood", "Ember", "Frost", "Bloom", "Abyss" } do
		local source = templates:FindFirstChild(name)
		if source and source:IsA("Model") then
			local display = source:Clone()
			display.Name = "Pajangan_" .. name
			display:SetAttribute("PajanganSaja", true)
			for _, d in display:GetDescendants() do
				if d:IsA("LuaSourceContainer") or d:IsA("ProximityPrompt") or d:IsA("ClickDetector") then
					d:Destroy()
				elseif d:IsA("BasePart") then
					d.Anchored = true
					d.CanCollide, d.CanTouch, d.CanQuery = false, false, false
				end
			end
			-- Bobber (pelampung) tidak perlu di rak; ikut dihitung malah membuat ukuran/arah joran melenceng.
			for _, c in display:GetChildren() do
				if c.Name == "Bobber" and c:IsA("Model") then c:Destroy() end
			end
			local size = display:GetExtentsSize()
			local longest = math.max(size.X, size.Y, size.Z)
			if longest > 7.2 then display:ScaleTo(display:GetScale() * 7.2 / longest) end

			-- 1) Putar joran supaya tegak: arah dari gagang (Handle) ke ruas paling ujung (Seg*) menghadap ke atas.
			--    Model aslinya menunjuk ke depan (tidur), jadi tidak bisa memakai arah bawaan modelnya.
			local gagang = display:FindFirstChild("Handle", true)
			local ujung, jauh = nil, -1
			if gagang and gagang:IsA("BasePart") then
				for _, hanyaSeg in { true, false } do
					for _, d in display:GetDescendants() do
						if d:IsA("BasePart") and d ~= gagang and (not hanyaSeg or d.Name:match("^Seg%d+$")) then
							local jarak = (d.Position - gagang.Position).Magnitude
							if jarak > jauh then ujung, jauh = d, jarak end
						end
					end
					if ujung then break end
				end
			end
			if gagang and ujung and jauh > 0.01 then
				local arah = (ujung.Position - gagang.Position).Unit
				local atas = dasar.UpVector
				local sumbu = arah:Cross(atas)
				local putar
				if sumbu.Magnitude < 1e-4 then
					putar = if arah:Dot(atas) > 0 then CFrame.new() else CFrame.Angles(math.pi, 0, 0)
				else
					putar = CFrame.fromAxisAngle(sumbu.Unit, math.acos(math.clamp(arah:Dot(atas), -1, 1)))
				end
				local pivot = display:GetPivot()
				display:PivotTo(CFrame.new(pivot.Position) * putar * pivot.Rotation)
			end
			-- 2) Miring sedikit bersandar di rak (sumbu Z toko)
			do
				local pivot = display:GetPivot()
				local miring = dasar.Rotation * CFrame.Angles(0, 0, math.rad(-6)) * dasar.Rotation:Inverse()
				display:PivotTo(CFrame.new(pivot.Position) * miring * pivot.Rotation)
			end
			-- 3) Letakkan: pangkal gagang menyentuh rak, tengahnya tepat di slot masing-masing
			local lo = Vector3.new(math.huge, math.huge, math.huge)
			local hi = -lo
			for _, d in display:GetDescendants() do
				if d:IsA("BasePart") then
					local h = d.Size / 2
					for _, sx in { -1, 1 } do
						for _, sy in { -1, 1 } do
							for _, sz in { -1, 1 } do
								local pt = dasar:PointToObjectSpace((d.CFrame * CFrame.new(h.X * sx, h.Y * sy, h.Z * sz)).Position)
								lo = Vector3.new(math.min(lo.X, pt.X), math.min(lo.Y, pt.Y), math.min(lo.Z, pt.Z))
								hi = Vector3.new(math.max(hi.X, pt.X), math.max(hi.Y, pt.Y), math.max(hi.Z, pt.Z))
							end
						end
					end
				end
			end
			if lo.X < math.huge then
				local tujuan = Vector3.new(-5.4 + i * 1.8, 3.7, 4.8)
				local sekarang = Vector3.new((lo.X + hi.X) / 2, lo.Y, (lo.Z + hi.Z) / 2)
				display:PivotTo(display:GetPivot() + dasar:VectorToWorldSpace(tujuan - sekarang))
			end
			display.Parent = toko
		end
	end
	-- ember ikan di meja
	blok("Ember", Vector3.new(1.4, 1.2, 1.4), CFrame.new(3.5, 4.5, -2.5), Color3.fromRGB(70, 110, 150), Enum.Material.Metal)
	toko.Parent = workspace

	-- penjaga toko
	local desc = Instance.new("HumanoidDescription")
	desc.HeadColor = Color3.fromRGB(204, 142, 105)
	desc.LeftArmColor, desc.RightArmColor = desc.HeadColor, desc.HeadColor
	desc.LeftLegColor, desc.RightLegColor, desc.TorsoColor = Color3.fromRGB(70, 60, 50), Color3.fromRGB(70, 60, 50), Color3.fromRGB(46, 110, 80)
	local ok, npc = pcall(function() return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15) end)
	if not ok or not npc then
		npc = Instance.new("Model")
		local badan = Instance.new("Part")
		badan.Name = "HumanoidRootPart"
		badan.Size = Vector3.new(2, 5, 1)
		badan.Color = Color3.fromRGB(46, 110, 80)
		badan.Parent = npc
		npc.PrimaryPart = badan
		Instance.new("Humanoid").Parent = npc
	end
	npc.Name = "Pak Joran"
	local root = npc:FindFirstChild("HumanoidRootPart") :: BasePart
	for _, d in npc:GetDescendants() do
		if d:IsA("BasePart") then d.Anchored = true end
	end
	local hum = npc:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayName = "Pak Joran · Penjaga Toko"
		hum.NameDisplayDistance = 40
	end
	local tinggi = hum and hum.HipHeight + root.Size.Y / 2 or 2.5
	npc:PivotTo(dasar * CFrame.new(0, 0.6 + tinggi, -0.8))
	npc.Parent = toko

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Buka Toko"
	prompt.ObjectText = "Pak Joran"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = root
	prompt.Triggered:Connect(function(p)
		buka:FireClient(p)
	end)
end)
