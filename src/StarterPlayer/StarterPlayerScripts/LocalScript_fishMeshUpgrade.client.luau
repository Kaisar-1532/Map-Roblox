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
	local detail, mode = Builder.create(id)
	if not detail then return end
	if mode ~= "editable" or not model:IsDescendantOf(game) then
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
	-- Buang rakitan Part di sisi klien ini (hanya lokal; server tidak terpengaruh). Sebelumnya memakai
	-- LocalTransparencyModifier, tetapi nilainya bisa ditimpa engine sehingga kotak-kotak muncul lagi.
	for _, d in model:GetChildren() do
		if d:IsA("BasePart") and d ~= root then
			d:Destroy()
		end
	end
	folder.Parent = model
end

local function pantau(model)
	task.spawn(upgrade, model)
	model.AncestryChanged:Connect(function()
		task.spawn(upgrade, model) -- mis. Tool baru dipegang -> masuk workspace
	end)
end

for _, m in CollectionService:GetTagged(TAG) do pantau(m) end
CollectionService:GetInstanceAddedSignal(TAG):Connect(pantau)
