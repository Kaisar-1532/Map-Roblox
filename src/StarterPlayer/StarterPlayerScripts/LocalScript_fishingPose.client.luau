--!strict
-- Fishing posture overlay. Applies only during actual fishing actions; outside
-- those states it leaves Animate/Animator Motor6D transforms completely alone.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local player = Players.LocalPlayer
local character: Model? = nil
local motors: { [string]: Motor6D } = {}
local phase = 0

local function findMotor(model: Model, names: { string }): Motor6D?
	for _, name in ipairs(names) do
		local found = model:FindFirstChild(name, true)
		if found and found:IsA("Motor6D") then return found end
	end
	return nil
end

local function bind(model: Model)
	character = model
	motors = {}
	local humanoid = model:WaitForChild("Humanoid", 8)
	if not humanoid or not humanoid:IsA("Humanoid") then return end
	if humanoid.RigType == Enum.HumanoidRigType.R15 then
		motors.RightShoulder = findMotor(model, { "RightShoulder" })
		motors.LeftShoulder = findMotor(model, { "LeftShoulder" })
		motors.RightElbow = findMotor(model, { "RightElbow" })
		motors.LeftElbow = findMotor(model, { "LeftElbow" })
		motors.Waist = findMotor(model, { "Waist" })
	else
		motors.RightShoulder = findMotor(model, { "Right Shoulder" })
		motors.LeftShoulder = findMotor(model, { "Left Shoulder" })
	end
end

local function getActiveFishingState(): string
	local model = character
	if not model then return "none" end
	local hasRod = false
	for _, item in ipairs(model:GetChildren()) do
		if item:IsA("Tool") and item:GetAttribute("IsFishingRodTool") then hasRod = true break end
	end
	if not hasRod then return "none" end
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	local fishingGui = playerGui and playerGui:FindFirstChild("FishingGui")
	if not fishingGui then return "none" end
	for _, item in ipairs(fishingGui:GetDescendants()) do
		if item:IsA("TextButton") then
			local text = string.upper(item.Text)
			if string.find(text, "LEPASKAN UNTUK LEMPAR", 1, true) then return "charging" end
			if string.find(text, "IKAN MENYAMBAR", 1, true) then return "bite" end
			if string.find(text, "KLIK GULUNG", 1, true) then return "fighting" end
			if string.find(text, "MENUNGGU GIGITAN", 1, true) then return "waiting" end
		end
	end
	-- Holding the rod by itself is not a fishing action: do not modify idle pose.
	return "none"
end

local function offsetFor(name: string, state: string, t: number): CFrame
	local right = string.sub(name, 1, 5) == "Right"
	local side = right and 1 or -1
	local tug = math.sin(t * 2.2)
	if name == "Waist" then
		if state == "fighting" then return CFrame.Angles(math.rad(-1.5), math.rad(tug * 1.1), math.rad(-tug * 0.7)) end
		return CFrame.new()
	end
	if string.find(name, "Shoulder", 1, true) then
		if state == "charging" then return CFrame.Angles(math.rad(-12), math.rad(side * 2), math.rad(side * 3)) end
		if state == "bite" then return CFrame.Angles(math.rad(-15), math.rad(side * 1), math.rad(side * 2)) end
		if state == "fighting" then return CFrame.Angles(math.rad(-10 - tug * 1.5), math.rad(side * 1.5), math.rad(side * 2.5)) end
		if state == "waiting" then return CFrame.Angles(math.rad(-8), math.rad(side * 1.5), math.rad(side * 2)) end
	end
	if string.find(name, "Elbow", 1, true) then
		if state == "fighting" then return CFrame.Angles(math.rad(-7 - math.max(0, tug) * 3), 0, 0) end
		if state == "charging" or state == "bite" or state == "waiting" then return CFrame.Angles(math.rad(-6), 0, 0) end
	end
	return CFrame.new()
end

player.CharacterAdded:Connect(bind)
if player.Character then task.spawn(bind, player.Character) end

RunService.PreSimulation:Connect(function(dt)
	dt = math.min(dt, 0.05)
	local state = getActiveFishingState()
	if state == "none" then
		-- Do not write Motor6D.Transform while idle; Animator owns all normal poses.
		return
	end
	phase += dt
	for name, motor in pairs(motors) do
		if motor.Parent then
			-- Animator has evaluated its normal animation for this frame; this tiny
			-- additive correction is limited to the active fishing state only.
			motor.Transform = motor.Transform * offsetFor(name, state, phase)
		end
	end
end)
