--!strict
-- LocalScript: StarterPlayerScripts > LocalScript_fishingPose
-- Procedural animation overlay for both R6 and R15. Uses Motor6D.Transform so the
-- default Animate tracks remain active and the pose blends with the avatar's rig.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local character: Model? = nil
local rigMotors: { [string]: Motor6D } = {}
local pose = "none"
local elapsed = 0
local blend = 0

local function findMotor(model: Model, names: { string }): Motor6D?
	for _, name in ipairs(names) do
		local found = model:FindFirstChild(name, true)
		if found and found:IsA("Motor6D") then
			return found
		end
	end
	return nil
end

local function bindCharacter(model: Model)
	character = model
	rigMotors = {}
	local humanoid = model:WaitForChild("Humanoid", 8)
	if not humanoid or not humanoid:IsA("Humanoid") then
		return
	end

	if humanoid.RigType == Enum.HumanoidRigType.R15 then
		rigMotors.RightShoulder = findMotor(model, { "RightShoulder" })
		rigMotors.LeftShoulder = findMotor(model, { "LeftShoulder" })
		rigMotors.RightElbow = findMotor(model, { "RightElbow" })
		rigMotors.LeftElbow = findMotor(model, { "LeftElbow" })
		rigMotors.Waist = findMotor(model, { "Waist" })
	else
		rigMotors.RightShoulder = findMotor(model, { "Right Shoulder" })
		rigMotors.LeftShoulder = findMotor(model, { "Left Shoulder" })
	end
end

local function getRod(): Tool?
	local model = character
	if not model then
		return nil
	end
	for _, item in ipairs(model:GetChildren()) do
		if item:IsA("Tool") and item:GetAttribute("IsFishingRodTool") == true then
			return item
		end
	end
	return nil
end

-- The existing fishing HUD exposes the active action in its button copy. Reading
-- it keeps this overlay synchronized with charge, cast, bite and reeling states.
local function getFishingPose(): string
	if not getRod() then
		return "none"
	end
	local gui = player:FindFirstChildOfClass("PlayerGui")	
	local fishingGui = gui and gui:FindFirstChild("FishingGui")
	if fishingGui then
		for _, item in ipairs(fishingGui:GetDescendants()) do
			if item:IsA("TextButton") then
				local text = string.upper(item.Text)
				if string.find(text, "LEPASKAN UNTUK LEMPAR", 1, true) then
					return "charging"
				elseif string.find(text, "IKAN MENYAMBAR", 1, true) then
					return "bite"
				elseif string.find(text, "KLIK GULUNG", 1, true) then
					return "fighting"
				elseif string.find(text, "MENUNGGU GIGITAN", 1, true) then
					return "waiting"
				end
			end
		end
	end
	return "hold"
end

local function getTarget(motorName: string, state: string, t: number): CFrame
	local right = string.sub(motorName, 1, 5) == "Right"
	local side = right and 1 or -1
	local tug = math.sin(t * 3.2)

	if motorName == "Waist" then
		if state == "fighting" then
			return CFrame.Angles(math.rad(-4), math.rad(tug * 3), math.rad(-tug * 2))
		elseif state == "casting" then
			return CFrame.Angles(math.rad(5), math.rad(-5), math.rad(3))
		end
		return CFrame.new()
	end

	if string.find(motorName, "Shoulder", 1, true) then
		if state == "charging" then
			return CFrame.Angles(math.rad(-48), math.rad(side * 7), math.rad(side * 12))
		elseif state == "casting" then
			return CFrame.Angles(math.rad(-70), math.rad(side * 9), math.rad(side * 8))
		elseif state == "bite" then
			return CFrame.Angles(math.rad(-62), math.rad(side * 5), math.rad(side * 9))
		elseif state == "fighting" then
			return CFrame.Angles(math.rad(-52 - tug * 5), math.rad(side * 7), math.rad(side * (10 + tug * 2)))
		elseif state == "waiting" then
			return CFrame.Angles(math.rad(-40), math.rad(side * 6), math.rad(side * 10))
		end
		-- A relaxed two-handed grip, with the supporting arm slightly forward.
		return CFrame.Angles(math.rad(right and -43 or -49), math.rad(side * 5), math.rad(side * 11))
	end

	if string.find(motorName, "Elbow", 1, true) then
		if state == "casting" then
			return CFrame.Angles(math.rad(-24), 0, math.rad(side * 3))
		elseif state == "fighting" then
			return CFrame.Angles(math.rad(-55 - math.max(0, tug) * 9), 0, math.rad(side * 2))
		end
		return CFrame.Angles(math.rad(right and -38 or -48), 0, math.rad(side * 2))
	end

	return CFrame.new()
end

player.CharacterAdded:Connect(bindCharacter)
if player.Character then
	task.spawn(bindCharacter, player.Character)
end

RunService.PreSimulation:Connect(function(dt)
	dt = math.min(dt, 0.05)
	elapsed += dt
	local newPose = getFishingPose()
	if newPose ~= pose then
		pose = newPose
	end
	local targetBlend = pose == "none" and 0 or 1
	blend += (targetBlend - blend) * (1 - math.exp(-dt * 9))

	for name, motor in pairs(rigMotors) do
		if motor.Parent then
			local target = getTarget(name, pose, elapsed)
			motor.Transform = CFrame.new():Lerp(target, blend)
		end
	end
end)
