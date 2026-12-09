--!strict
-- ModuleScript: ReplicatedStorage > FishModelBuilder
-- Membangun model 3D ikan detail (kepala, mata, sirip punggung, sirip dada, sirip ekor bercabang,
-- kumis untuk lele/baung/arwana, proporsi ukuran asli sesuai berat kg) serta model 3D Ember Ikan.

local FishModelBuilder = {}

-- Hitung faktor skala fisik berdasarkan berat nyata ikan (kg)
function FishModelBuilder.GetScaleForWeight(fishSpec: any, weightKg: number): number
	local w = math.max(0.2, tonumber(weightKg) or 1.0)
	-- Kurva akar pangkat tiga halus:
	-- 0.4 kg -> ~0.78 | 2 kg -> ~1.18 | 8 kg -> ~1.72 | 20 kg -> ~2.25 | 34 kg -> ~2.65
	local raw = 0.52 + (w ^ 0.34) * 0.64
	local speciesMod = (fishSpec and tonumber(fishSpec.sizeScale)) or 1.0
	return math.clamp(raw * (0.72 + speciesMod * 0.16), 0.72, 3.4)
end

local function makePart(parent: Instance, name: string, size: Vector3, color: Color3, mat: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
	p.CanCollide = false
	p.Massless = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function weldParts(a: BasePart, b: BasePart, c0: CFrame): Weld
	local w = Instance.new("Weld")
	w.Part0 = a
	w.Part1 = b
	w.C0 = c0
	w.Parent = b
	return w
end

-- Bangun model 3D ikan lengkap; mengembalikan (model, bodyPrimary, tailWeld)
function FishModelBuilder.BuildFishModel(fishSpec: any, weightKg: number, anchored: boolean): (Model, Part, Weld)
	local s = FishModelBuilder.GetScaleForWeight(fishSpec, weightKg)
	local baseCol: Color3 = (fishSpec and typeof(fishSpec.color) == "Color3" and fishSpec.color) or Color3.fromRGB(220, 110, 75)
	if fishSpec and type(fishSpec.color) == "table" then
		baseCol = Color3.fromRGB(fishSpec.color[1] or 220, fishSpec.color[2] or 110, fishSpec.color[3] or 75)
	end
	local bellyCol = baseCol:Lerp(Color3.fromRGB(246, 244, 236), 0.55)
	local finCol = baseCol:Lerp(Color3.fromRGB(255, 226, 175), 0.32)
	local darkCol = baseCol:Lerp(Color3.fromRGB(22, 26, 32), 0.55)

	local id = (fishSpec and fishSpec.id) or ""
	local isEel = (id == "sidat_kilat")
	local isCatfish = (id == "lele_dumbo" or id == "baung_malam" or id == "patin_sungai")
	local isFlatWide = (id == "gurame_raksasa" or id == "bawal_emas" or id == "mas_koki")

	local widthFactor = isEel and 0.55 or (isFlatWide and 0.72 or 0.65)
	local heightFactor = isEel and 0.55 or (isFlatWide and 1.15 or 0.85)
	local lenFactor = isEel and 2.5 or (isFlatWide and 1.45 or 1.75)

	local model = Instance.new("Model")
	model.Name = "ModelIkan3D"

	-- Badan utama (elipsoid lewat SpecialMesh)
	local body = makePart(model, "Body", Vector3.new(0.56 * s * widthFactor, 0.78 * s * heightFactor, 1.5 * s * lenFactor), baseCol, Enum.Material.SmoothPlastic)
	body.Anchored = anchored
	local bm = Instance.new("SpecialMesh")
	bm.MeshType = Enum.MeshType.Sphere
	bm.Parent = body

	-- Perut terang
	local belly = makePart(model, "Belly", Vector3.new(0.42 * s * widthFactor, 0.44 * s * heightFactor, 1.22 * s * lenFactor), bellyCol)
	local belm = Instance.new("SpecialMesh")
	belm.MeshType = Enum.MeshType.Sphere
	belm.Parent = belly
	weldParts(body, belly, CFrame.new(0, -0.18 * s * heightFactor, 0.03 * s))

	-- Kepala & Moncong (-Z = depan)
	local headZ = -0.58 * s * lenFactor
	local head = makePart(model, "Head", Vector3.new(0.48 * s * widthFactor, 0.60 * s * heightFactor, 0.65 * s), baseCol:Lerp(darkCol, 0.15))
	local hm = Instance.new("SpecialMesh")
	hm.MeshType = Enum.MeshType.Sphere
	hm.Parent = head
	weldParts(body, head, CFrame.new(0, -0.02 * s, headZ))

	-- Corak loreng/bintik untuk ikan tertentu (Toman, Arapaima, Arwana)
	if id == "toman_loreng" or id == "raja_arapaima" or id == "arwana_emas" then
		local stripeCol = (id == "raja_arapaima") and Color3.fromRGB(235, 72, 62) or ((id == "arwana_emas") and Color3.fromRGB(255, 224, 96) or darkCol)
		for idx = -1, 1 do
			local band = makePart(model, "Corak" .. tostring(idx), Vector3.new(0.58 * s * widthFactor, 0.64 * s * heightFactor, 0.14 * s), stripeCol)
			local cm = Instance.new("SpecialMesh")
			cm.MeshType = Enum.MeshType.Sphere
			cm.Parent = band
			weldParts(body, band, CFrame.new(0, 0.04 * s, idx * 0.34 * s * lenFactor))
		end
	end

	-- Sepasang Mata (putih + pupil hitam)
	for _, side in ipairs({ -1, 1 }) do
		local eyeX = side * 0.21 * s * widthFactor
		local eyeY = 0.09 * s * heightFactor
		local eyeZ = headZ - 0.12 * s
		local sclera = makePart(model, "EyeWhite", Vector3.new(0.11 * s, 0.14 * s, 0.14 * s), Color3.fromRGB(248, 248, 240))
		sclera.Shape = Enum.PartType.Ball
		weldParts(body, sclera, CFrame.new(eyeX, eyeY, eyeZ))

		local pupil = makePart(model, "EyePupil", Vector3.new(0.08 * s, 0.09 * s, 0.09 * s), Color3.fromRGB(16, 18, 24))
		pupil.Shape = Enum.PartType.Ball
		weldParts(sclera, pupil, CFrame.new(side * 0.03 * s, 0, -0.02 * s))
	end

	-- Kumis panjang untuk Lele, Baung, Patin, Arwana
	if isCatfish or id == "arwana_emas" then
		for _, side in ipairs({ -1, 1 }) do
			local barbel = makePart(model, "Kumis", Vector3.new(0.035 * s, 0.035 * s, 0.45 * s), darkCol)
			weldParts(body, barbel, CFrame.new(side * 0.16 * s * widthFactor, -0.1 * s, headZ - 0.32 * s) * CFrame.Angles(math.rad(-14), side * math.rad(28), 0))
		end
	end

	-- Sirip Punggung (Dorsal Fin)
	local dorsal = makePart(model, "DorsalFin", Vector3.new(0.06 * s, 0.36 * s * heightFactor, 0.78 * s * lenFactor), finCol)
	local dm = Instance.new("SpecialMesh")
	dm.MeshType = Enum.MeshType.Wedge
	dm.Parent = dorsal
	weldParts(body, dorsal, CFrame.new(0, 0.42 * s * heightFactor, 0.08 * s) * CFrame.Angles(0, math.pi, 0))

	-- Sirip Dada Kiri & Kanan (Pectoral Fins)
	for _, side in ipairs({ -1, 1 }) do
		local pec = makePart(model, "PectoralFin", Vector3.new(0.32 * s, 0.05 * s, 0.36 * s), finCol)
		weldParts(body, pec, CFrame.new(side * 0.30 * s * widthFactor, -0.08 * s, -0.25 * s * lenFactor) * CFrame.Angles(0, -side * math.rad(35), -side * math.rad(20)))
	end

	-- Pangkal Ekor + Sirip Ekor Bercabang (beranimasi lewat tailWeld)
	local tailPivot = makePart(model, "TailPivot", Vector3.new(0.14 * s, 0.24 * s, 0.26 * s), baseCol)
	local tpm = Instance.new("SpecialMesh")
	tpm.MeshType = Enum.MeshType.Sphere
	tpm.Parent = tailPivot
	local tailWeld = weldParts(body, tailPivot, CFrame.new(0, 0, 0.72 * s * lenFactor))

	for _, up in ipairs({ -1, 1 }) do
		local lobe = makePart(model, "TailLobe", Vector3.new(0.05 * s, 0.38 * s * heightFactor, 0.46 * s), finCol)
		weldParts(tailPivot, lobe, CFrame.new(0, up * 0.15 * s * heightFactor, 0.24 * s) * CFrame.Angles(up * math.rad(-26), 0, 0))
	end

	model.PrimaryPart = body
	return model, body, tailWeld
end

-- Bangun model 3D Ember Ikan (diisi miniatur ikan sesuai jumlah di ember)
function FishModelBuilder.BuildBucketModel(bucketSpec: any, keepnet: { any }): (Model, Part)
	local tier = (bucketSpec and bucketSpec.tier) or 1
	local bucketCol = (bucketSpec and bucketSpec.color) or Color3.fromRGB(168, 114, 64)
	local rimCol = (tier >= 3) and Color3.fromRGB(235, 190, 72) or Color3.fromRGB(96, 108, 120)

	local model = Instance.new("Model")
	model.Name = "EmberIkan3D"

	-- Pegangan (Handle untuk Tool grip)
	local grip = makePart(model, "Handle", Vector3.new(0.14, 0.14, 0.8), Color3.fromRGB(58, 44, 34), Enum.Material.Wood)
	grip.Anchored = false

	-- Busur kawat gagang ember
	local armL = makePart(model, "GagangKiri", Vector3.new(0.06, 0.72, 0.06), rimCol, Enum.Material.Metal)
	weldParts(grip, armL, CFrame.new(0, -0.36, -0.58))
	local armR = makePart(model, "GagangKanan", Vector3.new(0.06, 0.72, 0.06), rimCol, Enum.Material.Metal)
	weldParts(grip, armR, CFrame.new(0, -0.36, 0.58))

	-- Badan ember silinder
	local bodyScale = (tier == 3) and 1.25 or ((tier == 2) and 1.12 or 1.0)
	local tub = makePart(model, "BadanEmber", Vector3.new(1.15 * bodyScale, 1.15 * bodyScale, 1.15 * bodyScale), bucketCol, tier == 1 and Enum.Material.WoodPlanks or Enum.Material.Metal)
	tub.Shape = Enum.PartType.Cylinder
	weldParts(grip, tub, CFrame.new(0, -1.18, 0) * CFrame.Angles(0, 0, math.pi / 2))

	-- Ring logam bibir ember
	local rim = makePart(model, "RingAtas", Vector3.new(0.12, 1.24 * bodyScale, 1.24 * bodyScale), rimCol, Enum.Material.Metal)
	rim.Shape = Enum.PartType.Cylinder
	weldParts(tub, rim, CFrame.new(0.52 * bodyScale, 0, 0))

	-- Permukaan air di dalam ember
	local water = makePart(model, "AirEmber", Vector3.new(0.08, 1.06 * bodyScale, 1.06 * bodyScale), Color3.fromRGB(56, 154, 186), Enum.Material.Glass)
	water.Shape = Enum.PartType.Cylinder
	water.Transparency = 0.25
	weldParts(tub, water, CFrame.new(0.36 * bodyScale, 0, 0))

	-- Tampilkan hingga 4 miniatur ikan di dalam air ember!
	local shown = math.min(4, #keepnet)
	for i = 1, shown do
		local entry = keepnet[i]
		local miniCol = Color3.fromRGB(230, 120, 75)
		if entry.id == "lele_dumbo" then miniCol = Color3.fromRGB(72, 78, 86)
		elseif entry.id == "arwana_emas" then miniCol = Color3.fromRGB(244, 194, 62)
		elseif entry.id == "raja_arapaima" then miniCol = Color3.fromRGB(186, 56, 62)
		elseif entry.id == "toman_loreng" then miniCol = Color3.fromRGB(58, 96, 86)
		elseif entry.id == "bawal_emas" then miniCol = Color3.fromRGB(224, 186, 86)
		end

		local angle = (i / math.max(1, shown)) * math.pi * 2
		local mini = makePart(model, "IkanDiEmber" .. i, Vector3.new(0.18, 0.24, 0.56), miniCol)
		local mm = Instance.new("SpecialMesh")
		mm.MeshType = Enum.MeshType.Sphere
		mm.Parent = mini
		weldParts(tub, mini, CFrame.new(0.42 * bodyScale, math.cos(angle) * 0.24 * bodyScale, math.sin(angle) * 0.24 * bodyScale) * CFrame.Angles(0, angle, math.rad(16)))
	end

	model.PrimaryPart = grip
	return model, grip
end

return FishModelBuilder
