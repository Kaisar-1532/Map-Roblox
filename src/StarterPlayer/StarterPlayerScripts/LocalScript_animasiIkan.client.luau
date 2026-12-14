-- Animasi memegang ikan untuk R15 dan R6 + orientasi ikan di tangan.
-- Ikan kecil: satu tangan kanan. Sedang: dua tangan di depan. Besar: kedua lengan diangkat membentuk V (\\ ↑ /) dan ikan di atas tangan seperti sedang berenang (menghadap depan, punggung ke atas).
-- Badan ikan selalu melintang (->) tegak lurus arah hadap pemain, punggung di atas (berdiri, bukan rebahan).
if _G.__LXAnimasiIkanLoaded then
	return
end
_G.__LXAnimasiIkanLoaded = true

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local okFA, FishAnimator = pcall(function() return require(RS:WaitForChild("FishAnimator", 15)) end)
if not okFA then FishAnimator = nil end
-- animasi bawaan paket (Swim dll.) untuk ikan yang dipegang; [Tool] = animator atau false (tidak ber-rig)
local animator: { [Tool]: any } = setmetatable({}, { __mode = "k" })

local JOINT_NAMES = {
	"Waist",
	"RightShoulder", "RightElbow", "LeftShoulder", "LeftElbow",
	"Right Shoulder", "Left Shoulder",
}

type State = {
	motors: { [string]: any },
	written: { [any]: CFrame },
	weight: number,
	mode: string,
	isR6: boolean,
}

local states: { [Model]: State } = {}

local function getFishMode(character: Model): string
	for _, child in character:GetChildren() do
		if child:IsA("Tool") and child:GetAttribute("IkanId") ~= nil then
			if child:GetAttribute("PeganganDuaTangan") == true or child:GetAttribute("UkuranKategori") == "Besar" then
				return "Besar"
			end
			local kat = child:GetAttribute("UkuranKategori")
			if kat == "Sedang" then
				return "Sedang"
			end
			return "Kecil"
		end
	end
	return "none"
end

local function equippedFish(character: Model): Tool?
	for _, child in character:GetChildren() do
		if child:IsA("Tool") and child:GetAttribute("IkanId") ~= nil then
			return child
		end
	end
	return nil
end

local fishInfo: { [Tool]: any } = {}

local function measureFish(tool: Tool)
	local cached = fishInfo[tool]
	if cached then return cached end
	local model: Model? = nil
	for _, c in tool:GetChildren() do
		if c:IsA("Model") then model = c; break end
	end
	local handle = tool:FindFirstChild("Handle")
	if not (model and handle) then return nil end
	local root = model.PrimaryPart
	if not root or not root:IsA("BasePart") then
		root = model:FindFirstChildWhichIsA("BasePart", true)
	end
	local motor = handle:FindFirstChild("FishHold")
	if not (root and motor and motor:IsA("Motor6D")) then return nil end

	local pivot = model:GetPivot()
	local inv = pivot:Inverse()
	local lo = Vector3.new(math.huge, math.huge, math.huge)
	local hi = -lo
	local ada = false
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			ada = true
			local h = d.Size / 2
			for _, sx in { -1, 1 } do
				for _, sy in { -1, 1 } do
					for _, sz in { -1, 1 } do
						local pt = inv:PointToWorldSpace((d.CFrame * CFrame.new(h.X * sx, h.Y * sy, h.Z * sz)).Position)
						lo = Vector3.new(math.min(lo.X, pt.X), math.min(lo.Y, pt.Y), math.min(lo.Z, pt.Z))
						hi = Vector3.new(math.max(hi.X, pt.X), math.max(hi.Y, pt.Y), math.max(hi.Z, pt.Z))
					end
				end
			end
		end
	end
	if not ada then return nil end
	local ext = hi - lo
	local center = (lo + hi) / 2
	local axes = {
		{ v = Vector3.new(1, 0, 0), n = ext.X },
		{ v = Vector3.new(0, 1, 0), n = ext.Y },
		{ v = Vector3.new(0, 0, 1), n = ext.Z },
	}
	table.sort(axes, function(a, b) return a.n > b.n end)
	local lengthAxis, upAxis = axes[1].v, axes[2].v
	local panjang, tinggi = axes[1].n, axes[2].n
	-- arah kepala & atas yang sebenarnya (ditulis MonsterModels.spawn); tanpa ini ikan lebar seperti paus tertidur miring
	local hd, up2 = model:GetAttribute("HeadLocal"), model:GetAttribute("UpLocal")
	if typeof(hd) == "Vector3" and typeof(up2) == "Vector3" then
		lengthAxis, upAxis = hd.Unit, up2.Unit
		panjang = math.abs(ext.X * lengthAxis.X) + math.abs(ext.Y * lengthAxis.Y) + math.abs(ext.Z * lengthAxis.Z)
		tinggi = math.abs(ext.X * upAxis.X) + math.abs(ext.Y * upAxis.Y) + math.abs(ext.Z * upAxis.Z)
	end
	local info = {
		model = model, root = root, handle = handle, motor = motor,
		panjang = panjang, tinggi = tinggi,
		lengthAxis = lengthAxis, upAxis = upAxis,
		centerOffset = center,
		pivotOffset = root.CFrame:ToObjectSpace(pivot),
	}
	fishInfo[tool] = info
	tool.AncestryChanged:Connect(function(_, parent)
		if not parent then fishInfo[tool] = nil end
	end)
	return info
end

local function orientFish(character: Model, st: State, dt: number)
	local tool = equippedFish(character)
	if not tool then return end
	local info = measureFish(tool)
	if not info then return end
	local anim = animator[tool]
	if anim == nil then
		anim = false
		if FishAnimator and tool:GetAttribute("Berig") == true then
			anim = FishAnimator.create(info.model, tostring(tool:GetAttribute("Spesies")))
				or FishAnimator.create(info.model, info.model.Name:gsub("^Fish_", ""))
				or false
		end
		animator[tool] = anim
	end
	local rootCf = CFrame.identity
	if anim then
		-- ikan hidup di tangan: berenang terus, sesekali memakai gerak khasnya (menggigit dsb.)
		if anim.klip == "Swim" and #anim.sign > 0 and math.random() < dt / 7 then
			anim:main(anim.sign[math.random(1, #anim.sign)], 1, 0.15)
		elseif anim.klip == "Swim" or anim.klip == nil then
			anim:main("Swim", 1.6)
		end
		local kam = workspace.CurrentCamera
		local jarak = kam and (info.root.Position - kam.CFrame.Position).Magnitude or 0
		-- hemat: ikan milik pemain lain diperbarui 15x/detik, dan tidak dianimasikan kalau jauh (>110 stud)
		anim.interval = (character == Players.LocalPlayer.Character) and (1 / 30) or (1 / 15)
		if jarak < 110 then
			anim:step(dt)
		end
		rootCf = anim:geserAkar()
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root then return end

	local rv = root.CFrame.RightVector
	local right = Vector3.new(rv.X, 0, rv.Z)
	if right.Magnitude < 1e-3 then right = Vector3.new(1, 0, 0) end
	right = right.Unit
	local up = Vector3.new(0, 1, 0)

	local function grip(handName: string, armName: string): Vector3?
		local h = character:FindFirstChild(handName)
		if h and h:IsA("BasePart") then return h.Position end
		local a = character:FindFirstChild(armName)
		if a and a:IsA("BasePart") then return (a.CFrame * CFrame.new(0, -1, 0)).Position end
		return nil
	end
	local rGrip = grip("RightHand", "Right Arm")
	local lGrip = grip("LeftHand", "Left Arm")

	local center: Vector3
	if st.mode == "Kecil" then
		if not rGrip then return end
		center = rGrip + up * (info.tinggi / 2 + 0.05) + right * (info.panjang * 0.18)
	elseif st.mode == "Besar" then
		if not (rGrip and lGrip) then return end
		-- ikan besar di atas kedua tangan yang terangkat, badan sejajar arah hadap (seperti berenang)
		center = (rGrip + lGrip) / 2 + up * (info.tinggi / 2 + 0.4)
	else
		if rGrip and lGrip then
			center = (rGrip + lGrip) / 2 + up * (info.tinggi / 2 + 0.06)
		elseif rGrip then
			center = rGrip + up * (info.tinggi / 2 + 0.06)
		else
			return
		end
	end

	local L, U = info.lengthAxis, info.upAxis
	local T = L:Cross(U)
	if st.mode == "Besar" then
		-- panjang ikan searah hadap pemain (kepala di depan)
		right = -right:Cross(up)
	end
	local back = right:Cross(up)
	local function img(v: Vector3): Vector3
		return right * v:Dot(L) + up * v:Dot(U) + back * v:Dot(T)
	end
	local rot = CFrame.fromMatrix(Vector3.zero,
		img(Vector3.new(1, 0, 0)), img(Vector3.new(0, 1, 0)), img(Vector3.new(0, 0, 1)))
	-- animasi berenang saat dipegang: ekor mengibas (yaw), badan berguling pelan, naik-turun halus
	local tt = os.clock()
	local amp = (anim and 0.25 or 1) * math.clamp(3 / math.max(info.panjang, 1), 0.25, 1)
	local goyang = CFrame.Angles(0, math.sin(tt * 5.5) * 0.22 * amp + 0.05, 0)
		* CFrame.Angles(0, 0, math.sin(tt * 3.1) * 0.07)
	rot = goyang * rot
	center += up * (math.sin(tt * 2.2) * 0.12)
	local pivotPos = center - rot:VectorToWorldSpace(info.centerOffset)
	local desiredPivot = CFrame.new(pivotPos) * rot
	local desiredRoot = desiredPivot * info.pivotOffset:Inverse()
	info.motor.C0 = info.handle.CFrame:ToObjectSpace(desiredRoot)
	info.motor.Transform = rootCf
end

local function trackCharacter(character: Model)
	if states[character] then return end
	local motors: { [string]: any } = {}
	for _, d in character:GetDescendants() do
		if table.find(JOINT_NAMES, d.Name) and (d:IsA("Motor6D") or d:IsA("AnimationConstraint")) then
			motors[d.Name] = d
		end
	end
	local hum = character:FindFirstChildOfClass("Humanoid")
	local isR6 = (hum and hum.RigType == Enum.HumanoidRigType.R6)
		or (character:FindFirstChild("Torso") ~= nil and character:FindFirstChild("UpperTorso") == nil)

	local st: State = {
		motors = motors, written = {}, weight = 0,
		mode = getFishMode(character), isR6 = isR6,
	}
	states[character] = st

	local function refreshMode()
		if states[character] then states[character].mode = getFishMode(character) end
	end
	character.ChildAdded:Connect(function(c) if c:IsA("Tool") then refreshMode() end end)
	character.ChildRemoved:Connect(function(c) if c:IsA("Tool") then refreshMode() end end)
	character.DescendantAdded:Connect(function(d)
		if table.find(JOINT_NAMES, d.Name) and (d:IsA("Motor6D") or d:IsA("AnimationConstraint")) then
			st.motors[d.Name] = d
		end
	end)
	character.AncestryChanged:Connect(function(_, parent)
		if not parent then states[character] = nil end
	end)
end

local function watchPlayer(p: Player)
	p.CharacterAdded:Connect(trackCharacter)
	if p.Character then trackCharacter(p.Character) end
end

Players.PlayerAdded:Connect(watchPlayer)
for _, p in Players:GetPlayers() do watchPlayer(p) end

local function applyPose(st: State, targets: { [string]: CFrame }, alpha: number)
	local touched: { [any]: boolean } = {}
	for jointName, targetCf in targets do
		local motor = st.motors[jointName]
		if motor and motor.Parent then
			touched[motor] = true
			local base = motor.Transform
			if st.written[motor] == base then base = CFrame.identity end
			local result = base:Lerp(targetCf, alpha)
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

RunService.PreSimulation:Connect(function(dt: number)
	local t = os.clock()
	for character, st in states do
		if not character.Parent then states[character] = nil; continue end
		local targetWeight = if st.mode ~= "none" then 1 else 0
		local step = dt / 0.2
		if st.weight < targetWeight then
			st.weight = math.min(st.weight + step, targetWeight)
		elseif st.weight > targetWeight then
			st.weight = math.max(st.weight - step, targetWeight)
		end
		if st.weight <= 0.001 then
			for motor, last in st.written do
				st.written[motor] = nil
				if motor.Transform == last then motor.Transform = CFrame.identity end
			end
			continue
		end
		local k = st.weight * st.weight * (3 - 2 * st.weight)
		local targets: { [string]: CFrame } = {}
		if st.mode == "Besar" then
			local sway = math.sin(t * 2.2) * math.rad(2.5)
			if st.isR6 then
				targets["Right Shoulder"] = CFrame.Angles(0, 0, math.rad(150) + sway)
				targets["Left Shoulder"] = CFrame.Angles(0, 0, math.rad(-150) - sway)
			else
				-- lengan terangkat ke atas sedikit membuka keluar: \ ↑ /
				targets["Waist"] = CFrame.Angles(math.rad(-4), 0, 0)
				targets["RightShoulder"] = CFrame.Angles(math.rad(165) + sway, 0, math.rad(-24))
				targets["RightElbow"] = CFrame.Angles(math.rad(8), 0, 0)
				targets["LeftShoulder"] = CFrame.Angles(math.rad(165) + sway, 0, math.rad(24))
				targets["LeftElbow"] = CFrame.Angles(math.rad(8), 0, 0)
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
		applyPose(st, targets, k)
		orientFish(character, st, dt)
	end
end)
