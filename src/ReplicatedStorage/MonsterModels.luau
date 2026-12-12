-- Model ikan Monsters (dipakai server, preview Buku Ikan, dan tampilan tarik ikan).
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

-- panjang (X), tinggi (Y), lebar (Z) dalam stud; warna badan; warna cahaya
local DATA = {
	ArmoredPuffer = { 3.87, 3.52, 3.22, { 38, 8, 0 }, { 242, 70, 10 } },
	CrystalPrismTrout = { 5.67, 2.95, 0.92, { 46, 48, 66 }, { 206, 49, 242 } },
	DeepSeaAnglerfish = { 4.14, 3.36, 2.57, { 43, 51, 64 }, { 4, 166, 217 } },
	EmeraldBass = { 5.73, 3.25, 1.84, { 43, 64, 59 }, { 130, 227, 33 } },
	MagmaSawshark = { 5.86, 2.98, 1.53, { 46, 48, 56 }, { 246, 74, 12 } },
	ReefClownfin = { 3.76, 4.32, 1.54, { 143, 56, 54 }, { 246, 42, 60 } },
	RoyalLanternKoi = { 6.32, 2.67, 1.6, { 145, 5, 5 }, { 246, 133, 4 } },
	VoidLeviathan = { 6.75, 2.27, 1.89, { 44, 48, 59 }, { 10, 130, 240 } },
}

local function siapkan(model)
	for _, d in model:GetDescendants() do
		if d:IsA("LuaSourceContainer") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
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

local function cariSumber(id)
	local nama = "Fish_" .. id
	local assets = RS:FindFirstChild("FishAssets")
	local src = assets and (assets:FindFirstChild(nama, true) or assets:FindFirstChild(id, true))
	if not src and RunService:IsServer() then
		local SS = game:GetService("ServerStorage")
		src = SS:FindFirstChild(nama, true)
	end
	return src
end

-- Model GLB hasil impor, diskalakan ke panjang yang wajar. nil kalau tidak ada atau mesh-nya belum valid.
local function dariAssets(id)
	local src = cariSumber(id)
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
	local _, ukuran = model:GetBoundingBox()
	local panjang = math.max(ukuran.X, ukuran.Y, ukuran.Z)
	if panjang > 0 then
		model:ScaleTo(model:GetScale() * (DATA[id] and DATA[id][1] or 5) / panjang)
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
		model:ScaleTo(model:GetScale() * DATA[id][1] / panjang)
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

-- Mengembalikan model baru (aman diubah pemanggil), atau nil kalau id bukan ikan Monsters.
function M.spawn(id: string): Model?
	return dariAssets(id) or dariGLB(id) or sederhana(id)
end

return M
