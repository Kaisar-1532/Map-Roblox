--!strict
-- Procedural species silhouettes and natural color/pattern treatment for caught fish.
-- Fish face -Z, tail +Z. This is the single builder used by inventory tools and previews.

local FishModelBuilder = {}

local PROFILES = {
	nila_merah = { width = 0.67, height = 0.78, length = 1.65, head = 0.92, tail = 0.84, fin = 0.86, body = Color3.fromRGB(191, 82, 69), belly = Color3.fromRGB(215, 177, 152), stripe = true },
	lele_dumbo = { width = 0.63, height = 0.62, length = 1.92, head = 1.24, tail = 0.72, fin = 0.76, body = Color3.fromRGB(64, 69, 76), belly = Color3.fromRGB(105, 105, 102), whiskers = true, tailRound = true },
	mas_koki = { width = 0.90, height = 1.05, length = 1.35, head = 0.94, tail = 1.35, fin = 1.3, body = Color3.fromRGB(226, 130, 48), belly = Color3.fromRGB(245, 196, 128), tailRound = true, spots = true },
	gurame_raksasa = { width = 0.82, height = 1.02, length = 1.48, head = 0.84, tail = 0.92, fin = 1.18, body = Color3.fromRGB(105, 119, 82), belly = Color3.fromRGB(184, 176, 132), longDorsal = true },
	patin_sungai = { width = 0.64, height = 0.67, length = 1.95, head = 1.18, tail = 0.80, fin = 0.82, body = Color3.fromRGB(143, 157, 169), belly = Color3.fromRGB(207, 205, 190), whiskers = true, tailFork = true },
	bawal_emas = { width = 0.62, height = 1.28, length = 1.22, head = 0.72, tail = 0.92, fin = 1.0, body = Color3.fromRGB(192, 154, 77), belly = Color3.fromRGB(224, 206, 163), longDorsal = true, tailFork = true, scales = true },
	kakap_putih = { width = 0.70, height = 0.88, length = 1.72, head = 1.05, tail = 1.05, fin = 1.0, body = Color3.fromRGB(172, 190, 197), belly = Color3.fromRGB(220, 219, 205), tailFork = true, darkBack = true },
	baung_malam = { width = 0.65, height = 0.72, length = 1.82, head = 1.18, tail = 0.86, fin = 0.85, body = Color3.fromRGB(89, 105, 78), belly = Color3.fromRGB(170, 161, 130), whiskers = true, tailFork = true },
	toman_loreng = { width = 0.70, height = 0.74, length = 1.86, head = 1.14, tail = 0.9, fin = 0.94, body = Color3.fromRGB(54, 91, 77), belly = Color3.fromRGB(159, 166, 127), bars = true, tailRound = true },
	sidat_kilat = { width = 0.42, height = 0.47, length = 2.45, head = 1.12, tail = 0.52, fin = 0.54, body = Color3.fromRGB(54, 82, 125), belly = Color3.fromRGB(133, 153, 177), eel = true },
	arwana_emas = { width = 0.57, height = 0.70, length = 2.05, head = 1.18, tail = 1.05, fin = 0.9, body = Color3.fromRGB(207, 159, 51), belly = Color3.fromRGB(231, 205, 125), scales = true, tailFork = true },
	raja_arapaima = { width = 0.78, height = 0.96, length = 2.12, head = 1.18, tail = 0.98, fin = 1.0, body = Color3.fromRGB(139, 62, 57), belly = Color3.fromRGB(190, 142, 113), bars = true, tailRound = true },
}

function FishModelBuilder.GetScaleForWeight(fishSpec: any, weightKg: number): number
	local w = math.max(0.2, tonumber(weightKg) or 1)
	local raw = 0.52 + (w ^ 0.34) * 0.64
	local speciesMod = (fishSpec and tonumber(fishSpec.sizeScale)) or 1
	return math.clamp(raw * (0.72 + speciesMod * 0.16), 0.72, 3.4)
end

local function part(parent: Instance, name: string, size: Vector3, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.Massless = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function ball(parent: Instance, name: string, size: Vector3, color: Color3, material: Enum.Material?): Part
	local p = part(parent, name, size, color, material)
	p.Shape = Enum.PartType.Ball
	return p
end

local function weld(root: BasePart, child: BasePart, offset: CFrame): Weld
	local w = Instance.new("Weld")
	w.Part0 = root
	w.Part1 = child
	w.C0 = offset
	w.Parent = child
	return w
end

local function addFin(model: Model, body: BasePart, name: string, size: Vector3, color: Color3, cf: CFrame, flip: boolean?)
	local fin = part(model, name, size, color)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Wedge
	mesh.Parent = fin
	weld(body, fin, cf * (flip and CFrame.Angles(0, 0, math.pi) or CFrame.new()))
	return fin
end

function FishModelBuilder.BuildFishModel(fishSpec: any, weightKg: number, anchored: boolean): (Model, Part, Weld)
	local id = fishSpec and fishSpec.id or ""
	local profile = PROFILES[id] or { width = 0.66, height = 0.8, length = 1.7, head = 1, tail = 1, fin = 1 }
	local s = FishModelBuilder.GetScaleForWeight(fishSpec, weightKg)
	-- Species profile is authoritative; catalog color previously overrode these
	-- values and made every fish look almost identical.
	local baseColor = profile.body or (fishSpec and typeof(fishSpec.color) == "Color3" and fishSpec.color) or Color3.fromRGB(135, 145, 128)
	local bellyColor = profile.belly or baseColor:Lerp(Color3.fromRGB(236, 231, 213), 0.68)
	local finColor = baseColor:Lerp(Color3.fromRGB(225, 209, 166), 0.28)
	local darkColor = baseColor:Lerp(Color3.fromRGB(25, 30, 31), 0.48)

	local model = Instance.new("Model")
	model.Name = "ModelIkan3D"
	local bodySize = Vector3.new(0.58 * s * profile.width, 0.73 * s * profile.height, 1.48 * s * profile.length)
	local body = part(model, "Body", bodySize, baseColor, Enum.Material.SmoothPlastic)
	body.Anchored = anchored
	body.Reflectance = profile.scales and 0.1 or 0.025
	local bodyMesh = Instance.new("SpecialMesh")
	bodyMesh.MeshType = Enum.MeshType.Sphere
	bodyMesh.Scale = Vector3.new(1, 0.94, profile.eel and 1.05 or 0.88)
	bodyMesh.Parent = body

	local belly = ball(model, "Belly", Vector3.new(bodySize.X * 0.67, bodySize.Y * 0.47, bodySize.Z * 0.72), bellyColor)
	weld(body, belly, CFrame.new(0, -bodySize.Y * 0.17, bodySize.Z * 0.025))

	local headZ = -bodySize.Z * 0.34
	local head = ball(model, "Head", Vector3.new(bodySize.X * 0.76 * profile.head, bodySize.Y * 0.70, 0.42 * s * profile.head), baseColor:Lerp(darkColor, 0.12))
	weld(body, head, CFrame.new(0, -0.015 * s, headZ))
	local snoutLength = profile.eel and 0.30 or (id == "bawal_emas" and 0.16 or 0.24)
	local snout = ball(model, "Snout", Vector3.new(bodySize.X * 0.34, bodySize.Y * 0.25, snoutLength * s), baseColor:Lerp(darkColor, 0.08))
	weld(body, snout, CFrame.new(0, -0.08 * s, headZ - 0.22 * s * profile.head))
	local mouth = part(model, "Mouth", Vector3.new(bodySize.X * 0.22, 0.025 * s, 0.065 * s), darkColor)
	weld(body, mouth, CFrame.new(0, -0.15 * s, headZ - (0.22 * profile.head + snoutLength * 0.42) * s))

	for _, side in ipairs({ -1, 1 }) do
		local gill = part(model, "GillPlate", Vector3.new(0.018 * s, bodySize.Y * 0.38, 0.025 * s), baseColor:Lerp(darkColor, 0.30))
		weld(body, gill, CFrame.new(side * bodySize.X * 0.47, 0.015 * s, headZ + 0.22 * s))
		local eye = ball(model, "Eye", Vector3.new(0.065 * s, 0.065 * s, 0.065 * s), Color3.fromRGB(228, 205, 139))
		weld(body, eye, CFrame.new(side * bodySize.X * 0.45, 0.105 * s * profile.height, headZ - 0.08 * s))
		local pupil = ball(model, "Pupil", Vector3.new(0.035 * s, 0.04 * s, 0.04 * s), Color3.fromRGB(18, 19, 18))
		weld(eye, pupil, CFrame.new(side * 0.012 * s, 0, -0.02 * s))
	end

	if profile.whiskers then
		for _, side in ipairs({ -1, 1 }) do
			local barbel = part(model, "Barbel", Vector3.new(0.018 * s, 0.018 * s, 0.42 * s), darkColor)
			weld(body, barbel, CFrame.new(side * bodySize.X * 0.16, -0.13 * s, headZ - 0.31 * s) * CFrame.Angles(math.rad(-12), side * math.rad(25), 0))
		end
	end

	local dorsalLen = profile.longDorsal and 0.92 or 0.58
	addFin(model, body, "DorsalFin", Vector3.new(0.045 * s, 0.28 * s * profile.fin, dorsalLen * s * profile.length), finColor, CFrame.new(0, bodySize.Y * 0.47, -0.02 * s) * CFrame.Angles(0, math.pi, 0))
	addFin(model, body, "AnalFin", Vector3.new(0.045 * s, 0.22 * s * profile.fin, (profile.longDorsal and 0.76 or 0.38) * s * profile.length), finColor, CFrame.new(0, -bodySize.Y * 0.39, 0.16 * s), true)
	for _, side in ipairs({ -1, 1 }) do
		addFin(model, body, "PectoralFin", Vector3.new(0.25 * s, 0.035 * s, 0.28 * s * profile.fin), finColor, CFrame.new(side * bodySize.X * 0.48, -0.04 * s, -0.18 * s * profile.length) * CFrame.Angles(0, -side * math.rad(28), -side * math.rad(22)))
		addFin(model, body, "PelvicFin", Vector3.new(0.13 * s, 0.03 * s, 0.19 * s), finColor, CFrame.new(side * 0.10 * s, -bodySize.Y * 0.33, 0.05 * s))
	end

	local caudal = ball(model, "CaudalPeduncle", Vector3.new(bodySize.X * 0.43, bodySize.Y * 0.36, 0.30 * s), baseColor)
	local tailWeld = weld(body, caudal, CFrame.new(0, 0, bodySize.Z * 0.45))
	local fork = profile.tailFork and 0.20 or 0.12
	for _, side in ipairs({ -1, 1 }) do
		local lobe = addFin(model, caudal, "CaudalLobe", Vector3.new(0.035 * s, 0.27 * s * profile.tail, 0.38 * s * profile.tail), finColor, CFrame.new(0, side * fork * s, 0.17 * s) * CFrame.Angles(side * math.rad(-18), 0, 0))
		if profile.tailRound then
			local mesh = lobe:FindFirstChildOfClass("SpecialMesh")
			if mesh then mesh.MeshType = Enum.MeshType.Sphere end
		end
	end

	if profile.bars or profile.stripe then
		local markingColor = id == "raja_arapaima" and Color3.fromRGB(194, 109, 76) or baseColor:Lerp(Color3.fromRGB(32, 38, 31), 0.28)
		for i = -2, 2 do
			local mark = ball(model, "NaturalMarking", Vector3.new(bodySize.X * 0.72, bodySize.Y * 0.72, 0.035 * s), markingColor)
			mark.Transparency = 0.34
			weld(body, mark, CFrame.new(0, 0.015 * s, i * bodySize.Z * 0.15))
		end
	end
	if profile.spots then
		for _, side in ipairs({ -1, 1 }) do
			for i = 1, 7 do
				local spot = ball(model, "NaturalSpot", Vector3.new(0.018 * s, 0.035 * s, 0.035 * s), Color3.fromRGB(239, 179, 84))
				weld(body, spot, CFrame.new(side * bodySize.X * 0.48, ((i % 3) - 1) * 0.12 * s, (i - 4) * 0.11 * s))
			end
		end
	end
	if profile.scales then
		local scaleColor = baseColor:Lerp(Color3.fromRGB(255, 227, 155), 0.28)
		for _, side in ipairs({ -1, 1 }) do
			for row = -2, 2 do
				for col = -3, 3 do
					local scale = ball(model, "ScaleDetail", Vector3.new(0.012 * s, 0.038 * s, 0.05 * s), scaleColor)
					scale.Reflectance = 0.08
					weld(body, scale, CFrame.new(side * bodySize.X * 0.48, row * 0.12 * s, col * 0.13 * s))
				end
			end
		end
	end

	model.PrimaryPart = body
	return model, body, tailWeld
end

-- Legacy placeholder retained only to avoid errors in older scripts. It has no
-- Tool creation path in the current inventory implementation.
function FishModelBuilder.BuildBucketModel(_bucketSpec: any, _keepnet: { any }): (Model, Part)
	local model = Instance.new("Model")
	model.Name = "DisabledBucketModel"
	local handle = part(model, "Handle", Vector3.new(0.1, 0.1, 0.1), Color3.new(1, 1, 1))
	handle.Transparency = 1
	handle.Anchored = false
	model.PrimaryPart = handle
	return model, handle
end

return FishModelBuilder
