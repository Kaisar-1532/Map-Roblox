--!strict
-- Remove legacy bucket tools and make caught fish enter inventory without a modal.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local function removeBucketTool(container: Instance)
	for _, item in ipairs(container:GetChildren()) do
		if item:IsA("Tool") and (item:GetAttribute("IsFishingBucketTool") == true or string.find(string.lower(item.Name), "ember ikan", 1, true)) then
			item:Destroy()
		end
	end
end

local function monitorCharacter(character: Model)
	local backpack = player:WaitForChild("Backpack")
	removeBucketTool(backpack)
	removeBucketTool(character)
	backpack.ChildAdded:Connect(function(child)
		task.defer(function()
			if child.Parent == backpack then removeBucketTool(backpack) end
		end)
	end)
	character.ChildAdded:Connect(function(child)
		task.defer(function()
			if child.Parent == character then removeBucketTool(character) end
		end)
	end)
end

local function removeBucketUi()
	local fishingGui = playerGui:FindFirstChild("FishingGui")
	if not fishingGui then return end
	for _, item in ipairs(fishingGui:GetDescendants()) do
		if item:IsA("TextButton") or item:IsA("TextLabel") then
			local text = string.lower(item.Text)
			if string.find(text, "ember", 1, true) or string.find(text, "kg", 1, true) then
				item.Visible = false
			end
		end
	end
	-- The legacy results dialog has unnamed instances, so identify it by title.
	for _, frame in ipairs(fishingGui:GetDescendants()) do
		if frame:IsA("Frame") then
			local hasCatchTitle = false
			for _, descendant in ipairs(frame:GetDescendants()) do
				if descendant:IsA("TextLabel") and string.find(string.upper(descendant.Text), "TANGKAPAN BERHASIL", 1, true) then
					hasCatchTitle = true
					break
				end
			end
			if hasCatchTitle and not frame:GetAttribute("AutoKeepBound") then
				frame:SetAttribute("AutoKeepBound", true)
				local keepButton: GuiButton? = nil
				for _, descendant in ipairs(frame:GetDescendants()) do
					if descendant:IsA("TextButton") and string.find(string.lower(descendant.Text), "simpan", 1, true) then
						keepButton = descendant
					elseif descendant:IsA("TextButton") then
						descendant.Visible = false
					end
				end
				if keepButton then
					keepButton.Visible = false
					frame:GetPropertyChangedSignal("Visible"):Connect(function()
						if frame.Visible then
							task.defer(function()
								if frame.Parent and frame.Visible then
									keepButton:Activate()
									task.delay(0.35, function()
										if frame.Parent then frame.Visible = false end
									end)
								end
							end)
						end
					end)
				end
			end
		end
	end
end

if player.Character then monitorCharacter(player.Character) end
player.CharacterAdded:Connect(monitorCharacter)
playerGui.DescendantAdded:Connect(function() task.defer(removeBucketUi) end)
task.defer(removeBucketUi)
