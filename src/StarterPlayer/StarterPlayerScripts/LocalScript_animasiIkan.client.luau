-- Animasi memegang ikan untuk R15 dan R6 (1 tangan / 2 tangan ke atas untuk ikan besar)
if _G.__LXAnimasiIkanLoaded then
	return
end
_G.__LXAnimasiIkanLoaded = true

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local JOINT_NAMES = {
	"Waist",
	"RightShoulder", "RightElbow", "LeftShoulder", "LeftElbow",
	"Right Shoulder", "Left Shoulder",
}

type State = {
	motors: { [string]: any },
	written: { [any]: CFrame },
	weight: number,
	mode: string, -- "none" | "Kecil" | "Sedang" | "Besar"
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
		motors = motors,
		written = {},
		weight = 0,
		mode = getFishMode(character),
		isR6 = isR6,
	}
	states[character] = st

	local function refreshMode()
		if states[character] then
			states[character].mode = getFishMode(character)
		end
	end
	character.ChildAdded:Connect(function(c)
		if c:IsA("Tool") then
			refreshMode()
		end
	end)
	character.ChildRemoved:Connect(function(c)
		if c:IsA("Tool") then
			refreshMode()
		end
	end)
	character.DescendantAdded:Connect(function(d)
		if table.find(JOINT_NAMES, d.Name) and (d:IsA("Motor6D") or d:IsA("AnimationConstraint")) then
			st.motors[d.Name] = d
		end
	end)
	character.AncestryChanged:Connect(function(_, parent)
		if not parent then
			states[character] = nil
		end
	end)
end

local function watchPlayer(p: Player)
	p.CharacterAdded:Connect(trackCharacter)
	if p.Character then
		trackCharacter(p.Character)
	end
end

Players.PlayerAdded:Connect(watchPlayer)
for _, p in Players:GetPlayers() do
	watchPlayer(p)
end

local function applyPose(st: State, targets: { [string]: CFrame }, alpha: number)
	local touched: { [any]: boolean } = {}
	for jointName, targetCf in targets do
		local motor = st.motors[jointName]
		if motor and motor.Parent then
			touched[motor] = true
			local base = motor.Transform
			if st.written[motor] == base then
				base = CFrame.identity
			end
			local result = base:Lerp(targetCf, alpha)
			motor.Transform = result
			st.written[motor] = result
		end
	end
	for motor, last in st.written do
		if not touched[motor] then
			st.written[motor] = nil
			if motor.Transform == last then
				motor.Transform = CFrame.identity
			end
		end
	end
end

RunService.PreSimulation:Connect(function(dt: number)
	local t = os.clock()
	for character, st in states do
		if not character.Parent then
			states[character] = nil
			continue
		end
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
				if motor.Transform == last then
					motor.Transform = CFrame.identity
				end
			end
			continue
		end

		local k = st.weight * st.weight * (3 - 2 * st.weight)
		local targets: { [string]: CFrame } = {}

		if st.mode == "Besar" then
			-- Pegang dengan dua tangan ke atas kepala + gerakan napas berat
			local sway = math.sin(t * 2.2) * math.rad(3.2)
			local tilt = math.cos(t * 1.4) * math.rad(2.0)
			if st.isR6 then
				targets["Right Shoulder"] = CFrame.Angles(math.rad(-18), tilt, math.rad(166) + sway)
				targets["Left Shoulder"] = CFrame.Angles(math.rad(-18), -tilt, math.rad(-166) - sway)
			else
				targets["Waist"] = CFrame.Angles(math.rad(-6) + sway * 0.4, 0, tilt * 0.5)
				targets["RightShoulder"] = CFrame.Angles(math.rad(166) + sway, 0, math.rad(-18) + tilt)
				targets["RightElbow"] = CFrame.Angles(math.rad(20), 0, math.rad(-8))
				targets["LeftShoulder"] = CFrame.Angles(math.rad(166) + sway, 0, math.rad(18) + tilt)
				targets["LeftElbow"] = CFrame.Angles(math.rad(20), 0, math.rad(8))
			end
		elseif st.mode == "Sedang" then
			-- Pegang di depan dengan kedua tangan menyangga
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
			-- Ikan kecil: pegang santai dengan tangan kanan + ayunan ringan
			local bob = math.sin(t * 3.2) * math.rad(3.0)
			if st.isR6 then
				targets["Right Shoulder"] = CFrame.Angles(0, 0, math.rad(56) + bob)
			else
				targets["RightShoulder"] = CFrame.Angles(math.rad(54) + bob, 0, math.rad(-4))
				targets["RightElbow"] = CFrame.Angles(math.rad(28), 0, 0)
			end
		end

		applyPose(st, targets, k)
	end
end)
