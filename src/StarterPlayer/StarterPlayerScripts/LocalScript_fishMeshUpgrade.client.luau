-- Ikan Monsters dari server berupa rakitan Part (replikasi aman). Di sini tiap klien membuat mesh asli GLB
-- (FishMeshBuilder, EditableMesh) lalu menempelkannya di ikan itu dan membuang rakitan Part (hanya lokal).
local CollectionService = game:GetService("CollectionService")
local RS = game:GetService("ReplicatedStorage")

local okB, Builder = pcall(function()
	return require(RS:WaitForChild("FishMeshBuilder", 15))
end)
if not okB then
	warn("[fishMeshUpgrade] FishMeshBuilder gagal dimuat: " .. tostring(Builder))
	return
end

local TAG = "FishMeshModel"
local sudah = setmetatable({}, { __mode = "k" })

local function upgrade(model)
	if sudah[model] or not model:IsDescendantOf(workspace) then return end
	sudah[model] = true
	local id = model:GetAttribute("FishMeshId")
	local root = model:WaitForChild("Root", 10)
	if not id or not root or not root:IsA("BasePart") then return end
	local detail, mode = Builder.create(id, true)
	if not detail then
		warn("[fishMeshUpgrade] " .. tostring(id) .. ": Builder.create gagal: " .. tostring(mode) .. " (rakitan Part tetap dipakai)")
		return
	end
	if mode ~= "editable" or not model:IsDescendantOf(game) then
		print("[fishMeshUpgrade] " .. tostring(id) .. ": mode=" .. tostring(mode) .. " -> rakitan Part dari server dipakai")
		detail:Destroy()
		return
	end
	detail:ScaleTo(root.Size.X / 0.2) -- Root bawaan 0.2 stud; ukurannya ikut skala yang dipasang server
	detail:PivotTo(root.CFrame)
	local folder = Instance.new("Folder")
	folder.Name = "DetailGLB"
	for _, d in detail:GetChildren() do
		if d:IsA("BasePart") and d ~= detail.PrimaryPart then
			d.Anchored = false
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Massless = true
			local w = Instance.new("WeldConstraint")
			w.Part0, w.Part1 = root, d
			w.Parent = d
			d.Parent = folder
		end
	end
	detail:Destroy()
	local jumlah = #folder:GetChildren()
	if jumlah == 0 then
		warn("[fishMeshUpgrade] " .. tostring(id) .. ": tidak ada MeshPart yang jadi; rakitan Part tetap dipakai")
		return
	end
	folder.Parent = model
	print(string.format("[fishMeshUpgrade] %s: %d MeshPart terpasang (root %.2f stud)", tostring(id), jumlah, root.Size.X))
	-- Rakitan Part dibuang hanya kalau MeshPart asli bertahan 1 detik di ikan ini (kalau hilang, Part cadangan tetap tampil).
	local cadangan = {}
	for _, d in model:GetChildren() do
		if d:IsA("BasePart") and d ~= root then table.insert(cadangan, d) end
	end
	task.delay(1, function()
		if not folder.Parent then
			warn("[fishMeshUpgrade] " .. tostring(id) .. ": MeshPart asli hilang; rakitan Part dipertahankan")
			return
		end
		for _, d in cadangan do d:Destroy() end
	end)
end

local function pantau(model)
	task.spawn(upgrade, model)
	model.AncestryChanged:Connect(function()
		task.spawn(upgrade, model) -- mis. Tool baru dipegang -> masuk workspace
	end)
end

for _, m in CollectionService:GetTagged(TAG) do pantau(m) end
CollectionService:GetInstanceAddedSignal(TAG):Connect(pantau)
