-- MonsterCarryPose.server.luau
-- Saat memegang ikan tier Monsters, kedua lengan diangkat untuk menopang ikan besar.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local function findShoulder(character, side)
	local upper = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")
	if not upper then return nil end
	return upper:FindFirstChild(side .. "Shoulder")
end

local function bindCharacter(character)
	local right = findShoulder(character, "Right")
	local left = findShoulder(character, "Left")
	if not right or not left then return end

	local baseRight, baseLeft = right.Transform, left.Transform
	local holding = false
	local connection
	connection = RunService.Heartbeat:Connect(function()
		if not character.Parent then
			connection:Disconnect()
			return
		end
		local tool = character:FindFirstChildOfClass("Tool")
		local monster = tool and tool:GetAttribute("IsMonsterFish") == true
		if monster then
			-- Lengan maju dan terangkat; telapak tangan berada di bawah badan ikan.
			right.Transform = CFrame.Angles(math.rad(-125), 0, math.rad(24))
			left.Transform = CFrame.Angles(math.rad(-125), 0, math.rad(-24))
			holding = true
		elseif holding then
			right.Transform = baseRight
			left.Transform = baseLeft
			holding = false
		end
	end)

	character.AncestryChanged:Connect(function(_, parent)
		if not parent then
			if connection then connection:Disconnect() end
		end
	end)
end

local function onPlayer(player)
	player.CharacterAdded:Connect(bindCharacter)
	if player.Character then task.spawn(bindCharacter, player.Character) end
end

Players.PlayerAdded:Connect(onPlayer)
for _, player in ipairs(Players:GetPlayers()) do onPlayer(player) end
