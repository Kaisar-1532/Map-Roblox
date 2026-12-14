-- Model ikan paket LihFolk: tier Monsters / Secret / Mythic (dipakai server, preview Buku Ikan, dan tampilan tarik ikan).
-- Letak file: ReplicatedStorage/MonsterModels (harus di ReplicatedStorage supaya server DAN client bisa memuatnya).
-- Urutan pemilihan model (spawn):
--   1. Model GLB di ReplicatedStorage/FishAssets (nama: Fish_<NamaIkan>) KALAU mesh-nya valid (rbxassetid). Mesh
--      "rbxtemp" (hasil impor sementara, hanya hidup di editor) tidak dihitung valid.
--   2. Rekonstruksi dari geometri asli file GLB (ReplicatedStorage/FishMeshData + FishMeshBuilder): bentuk, warna,
--      gigi, sirip, umpan, dll. sama dengan GLB, tanpa perlu upload aset. Kalau EditableMesh tidak tersedia, dipakai
--      rakitan Part yang di-fit dari geometri GLB yang sama.
--   3. Ikan "bola lonjong" sederhana (cadangan terakhir kalau data GLB tidak ada).
local RS = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local M = {}

-- Data ikan dari ReplicatedStorage/FishPack (dihasilkan tools/glb_to_luau.py dari paket ikan LihFolk).
-- DATA[id] = { panjang (X), tinggi (Y), lebar (Z) dalam stud, warna badan, warna cahaya, target = sisi terpanjang tampil }
-- Dipakai untuk menskalakan model dan untuk ikan cadangan "bola lonjong".
local DATA = {}
do
	local modul = RS:FindFirstChild("FishPack")
	local ok, daftar = false, nil
	if modul then ok, daftar = pcall(require, modul) end
	if ok and type(daftar) == "table" then
		for _, f in ipairs(daftar) do
			local k = f.hold / math.max(f.size[1], f.size[2], f.size[3])
			DATA[f.id] = { f.size[1] * k, f.size[2] * k, f.size[3] * k, f.body, f.glow, target = math.max(2.5, math.min(12.0, 1.6 * f.length ^ 0.62)) }  -- ukuran DI KAIL (kecil, seperti semula); ukuran pegang diatur buatTool
		end
	else
		warn("[MonsterModels] ReplicatedStorage/FishPack tidak ditemukan: " .. tostring(daftar))
	end
end

local function siapkan(model)
	for _, d in model:GetDescendants() do
		if d:IsA("LuaSourceContainer") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CastShadow = false   -- ikan tidak perlu menjatuhkan bayangan (hemat GPU di HP)
			if d:IsA("MeshPart") then
				d.RenderFidelity = Enum.RenderFidelity.Performance
				d.CollisionFidelity = Enum.CollisionFidelity.Box
			end
		end
	end
end

local sudahDilapor = {}
local function lapor(id, pesan)
	if sudahDilapor[id] then return end
	sudahDilapor[id] = true
	warn("[MonsterModels] Fish_" .. id .. ": " .. pesan)
end

-- Mesh dianggap valid kalau berupa aset Roblox. "rbxtemp://..." hanya ada di editor dan tidak tampil di game.
local function meshValid(part)
	local ok, id = pcall(function() return part.MeshId end)
	if not ok or type(id) ~= "string" then return false end
	return id:match("^rbxassetid://%d") ~= nil or id:match("^https?://") ~= nil or id:match("^rbxasset://") ~= nil
end

-- Hasil impor GLB paket LihFolk diberi nama file-nya; dua ikan paket diganti id-nya agar tidak bentrok dengan ikan LX.
local NAMA_IMPOR = { LionfishPack = "Lionfish", GoldenArowanaPack = "GoldenArowana" }

-- Arah kepala hasil impor: GLB paket menghadap +Z, sedangkan kode tampil/pegang memakai kepala di +X.
-- Kalau ikan impor terlihat menghadap mundur saat dipegang, ubah 90 menjadi -90.
local IMPOR_YAW = -90  -- dibalik dari 90: hasil uji di game menunjukkan ikan menghadap mundur (kepala di -X)

local function cariSumber(id)
	local nama = "Fish_" .. id
	local asli = NAMA_IMPOR[id] or id
	local assets = RS:FindFirstChild("FishAssets")
	local src
	if assets then
		-- cari di anak langsung dulu (nama mesh di dalam model bisa sama dengan nama ikannya)
		src = assets:FindFirstChild(nama) or assets:FindFirstChild(id) or assets:FindFirstChild(asli)
			or assets:FindFirstChild(nama, true) or assets:FindFirstChild(id, true) or assets:FindFirstChild(asli, true)
	end
	if not src and RunService:IsServer() then
		local SS = game:GetService("ServerStorage")
		src = SS:FindFirstChild(nama, true) or SS:FindFirstChild(asli, true)
	end
	return src
end

-- Model yang diunggah ke Roblox (tools/upload_fish_pack.py -> FishAssetIds). Server memuatnya lewat InsertService
-- sekali lalu menaruhnya di ReplicatedStorage/FishAssets/Fish_<id>, sehingga klien ikut menerimanya lewat replikasi.
local IDS = {}
do
	local m = RS:FindFirstChild("FishAssetIds")
	if m then
		local ok, t = pcall(require, m)
		if ok and type(t) == "table" then IDS = t end
	end
end

local sedangMuat = {}
local function muatDariCloud(id)
	local assetId = IDS[id]
	if not assetId or not RunService:IsServer() then return nil end
	local assets = RS:FindFirstChild("FishAssets")
	if not assets then
		assets = Instance.new("Folder")
		assets.Name = "FishAssets"
		assets.Parent = RS
	end
	local ada = assets:FindFirstChild("Fish_" .. id)
	if ada then return ada end
	if sedangMuat[id] then
		while sedangMuat[id] do task.wait() end
		return assets:FindFirstChild("Fish_" .. id)
	end
	sedangMuat[id] = true
	local ok, hasil = pcall(function() return game:GetService("InsertService"):LoadAsset(assetId) end)
	sedangMuat[id] = nil
	if not ok or not hasil then
		lapor(id, "gagal memuat asset " .. tostring(assetId) .. ": " .. tostring(hasil) .. " (cek kepemilikan/moderasi asset)")
		return nil
	end
	local isi = hasil:GetChildren()
	local model = hasil
	if #isi == 1 and isi[1]:IsA("Model") then
		model = isi[1]
		model.Parent = nil
		hasil:Destroy()
	end
	model.Name = "Fish_" .. id
	model.Parent = assets
	return model
end

-- Model GLB hasil impor, diskalakan ke panjang yang wajar. nil kalau tidak ada atau mesh-nya belum valid.
local function dariAssets(id)
	local src = cariSumber(id)
	if src and src:IsA("Model") then
		-- impor lokal (rbxtemp) tidak valid; coba versi yang diunggah
		local adaValid = false
		for _, d in src:GetDescendants() do
			if d:IsA("MeshPart") and meshValid(d) then adaValid = true break end
		end
		if not adaValid then src = nil end
	end
	if not src then src = muatDariCloud(id) end
	if not src then
		return nil
	end
	local model
	if src:IsA("Model") then
		model = src:Clone()
	else
		model = Instance.new("Model")
		if src:IsA("BasePart") then
			src:Clone().Parent = model
		else
			for _, c in src:GetChildren() do c:Clone().Parent = model end
		end
	end
	local adaBagian, adaMesh, meshOk = false, false, false
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			adaBagian = true
			if d:IsA("MeshPart") then
				adaMesh = true
				if meshValid(d) then meshOk = true end
			end
		end
	end
	if not adaBagian or (adaMesh and not meshOk) then
		model:Destroy()
		return nil -- mesh belum valid (rbxtemp); dilanjutkan ke rekonstruksi dari data GLB
	end
	siapkan(model)
	-- putar sekeliling pusatnya: kepala (+Z di GLB) -> +X
	local pusat = model:GetBoundingBox().Position
	model:PivotTo(CFrame.new(pusat) * CFrame.Angles(0, math.rad(IMPOR_YAW), 0) * CFrame.new(-pusat) * model:GetPivot())
	local _, ukuran = model:GetBoundingBox()
	local panjang = math.max(ukuran.X, ukuran.Y, ukuran.Z)
	if panjang > 0 then
		model:ScaleTo(model:GetScale() * (DATA[id] and DATA[id].target or 5) / panjang)
	end
	model.Name = "Fish_" .. id
	return model
end

-- Rekonstruksi dari geometri asli GLB (FishMeshBuilder). Template dibuat sekali lalu di-cache; di sini hanya Clone.
-- Bisa yield sekali saat pertama kali spesies dipakai (membuat MeshPart).
local builder
local builderSudahDicoba = false
local function ambilBuilder()
	if builderSudahDicoba then return builder end
	builderSudahDicoba = true
	local modul = RS:FindFirstChild("FishMeshBuilder") or RS:WaitForChild("FishMeshBuilder", 10)
	if not modul then
		warn("[MonsterModels] ReplicatedStorage/FishMeshBuilder tidak ditemukan; ikan memakai model sederhana.")
		return nil
	end
	local ok, hasil = pcall(require, modul)
	if not ok then
		warn("[MonsterModels] FishMeshBuilder gagal dimuat: " .. tostring(hasil))
		return nil
	end
	builder = hasil
	return builder
end

local function dariGLB(id)
	if not DATA[id] then return nil end
	local b = ambilBuilder()
	if not b then return nil end
	local ok, model, info = pcall(b.create, id)
	if not ok then
		lapor(id, "FishMeshBuilder error: " .. tostring(model))
		return nil
	end
	if not model then
		lapor(id, "rekonstruksi GLB gagal (" .. tostring(info) .. "); memakai ikan sederhana.")
		return nil
	end
	siapkan(model)
	local _, ukuran = model:GetBoundingBox()
	local panjang = math.max(ukuran.X, ukuran.Y, ukuran.Z)
	if panjang > 0 then
		model:ScaleTo(model:GetScale() * DATA[id].target / panjang)
	end
	model.Name = "Fish_" .. id
	if info == "part" and RunService:IsServer() then
		-- Model server berupa rakitan Part; klien menggantinya dengan mesh asli (LocalScript_fishMeshUpgrade).
		model:SetAttribute("FishMeshId", id)
		CollectionService:AddTag(model, "FishMeshModel")
	end
	return model
end

local function bagian(model, nama, ukuran, pos, warna, neon)
	local p = Instance.new("Part")
	p.Name = nama
	p.Size = ukuran
	p.CFrame = CFrame.new(pos)
	p.Color = warna
	p.Material = neon and Enum.Material.Neon or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	local m = Instance.new("SpecialMesh")
	m.MeshType = Enum.MeshType.Sphere
	m.Parent = p
	p.Parent = model
	return p
end

-- Ikan sederhana: badan lonjong, ekor, sirip punggung, pita cahaya, dua mata. Kepala di sumbu +X.
local function sederhana(id)
	local d = DATA[id]
	if not d then return nil end
	local L, H, W = d[1], d[2], d[3]
	local badan = Color3.fromRGB(d[4][1], d[4][2], d[4][3])
	local cahaya = Color3.fromRGB(d[5][1], d[5][2], d[5][3])
	local model = Instance.new("Model")
	model.Name = "Fish_" .. id
	local b = bagian(model, "Body", Vector3.new(L * 0.72, H * 0.62, W * 0.8), Vector3.new(L * 0.08, 0, 0), badan, false)
	bagian(model, "Tail", Vector3.new(L * 0.3, H * 0.95, W * 0.12), Vector3.new(-L * 0.42, 0, 0), badan, false)
	bagian(model, "Dorsal", Vector3.new(L * 0.32, H * 0.42, W * 0.1), Vector3.new(0, H * 0.42, 0), badan, false)
	bagian(model, "Glow", Vector3.new(L * 0.46, H * 0.12, W * 0.84), Vector3.new(L * 0.04, H * 0.02, 0), cahaya, true)
	bagian(model, "EyeL", Vector3.new(W * 0.14, W * 0.14, W * 0.14), Vector3.new(L * 0.33, H * 0.1, W * 0.3), cahaya, true)
	bagian(model, "EyeR", Vector3.new(W * 0.14, W * 0.14, W * 0.14), Vector3.new(L * 0.33, H * 0.1, -W * 0.3), cahaya, true)
	model.PrimaryPart = b
	return model
end

-- Muat semua model unggahan di latar belakang saat server mulai, supaya tangkapan pertama tidak menunggu.
if RunService:IsServer() and next(IDS) then
	task.spawn(function()
		for id in pairs(IDS) do
			pcall(muatDariCloud, id)
			task.wait(0.3)
		end
	end)
end

-- Mengembalikan model baru (aman diubah pemanggil), atau nil kalau id bukan ikan Monsters.
function M.spawn(id: string): Model?
	local model = dariAssets(id) or dariGLB(id) or sederhana(id)
	if model then
		-- arah kepala (+X) dan atas (+Y) dunia, ditulis dalam ruang pivot model. Pivot bisa berputar (mis. IMPOR_YAW),
		-- jadi skrip animasi memakai atribut ini, bukan menebak dari ukuran.
		local pv = model:GetPivot()
		model:SetAttribute("HeadLocal", pv:VectorToObjectSpace(Vector3.xAxis))
		model:SetAttribute("UpLocal", pv:VectorToObjectSpace(Vector3.yAxis))
	end
	return model
end

return M
