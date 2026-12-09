--!strict
-- Adapts the legacy fishing system to an unlimited Backpack fish inventory,
-- hides old bucket/release controls, compacts the fishing HUD and runs automatic
-- weather visuals. Fish Tools are rebuilt from the server-saved catch profile.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local Terrain = workspace.Terrain

local player = Players.LocalPlayer
local catalog = require(ReplicatedStorage:WaitForChild("FishingCatalog"))
local builder = require(ReplicatedStorage:WaitForChild("FishModelBuilder"))
local remotes = ReplicatedStorage:WaitForChild("FishingRemotes")
local stateSync = remotes:WaitForChild("StateSync") :: RemoteEvent
local fishingAction = remotes:WaitForChild("FishingAction") :: RemoteEvent

pcall(function()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, true)
end)

local gui = player:WaitForChild("PlayerGui")
local ownedTools: { [string]: Tool } = {}
local activeWeather = "Senja"
local rainEmitter: ParticleEmitter? = nil
local weatherAnchor: Part? = nil
local weatherClock = 0

local function getFishKey(entry: any, index: number): string
	return table.concat({ tostring(entry.id), tostring(entry.caughtAt or index), string.format("%.2f", tonumber(entry.weightKg) or 0) }, "_")
end

local function makeFishTool(entry: any, key: string): Tool?
	local spec = catalog.FISH_BY_ID[entry.id]
	if not spec then return nil end
	local weight = tonumber(entry.weightKg) or 1
	local model, body = builder.BuildFishModel(spec, weight, false)
	local tool = Instance.new("Tool")
	tool.Name = string.format("🐟 %s • %.2f kg", spec.name, weight)
	tool.RequiresHandle = true
	tool.CanBeDropped = false
	tool.ToolTip = string.format("%s — %s — %.2f kg", spec.name, tostring(entry.rarity or spec.rarity), weight)
	tool:SetAttribute("IsInventoryFishTool", true)
	tool:SetAttribute("FishInventoryKey", key)
	tool:SetAttribute("FishId", entry.id)
	tool:SetAttribute("FishWeightKg", weight)
	tool:SetAttribute("FishValue", tonumber(entry.value) or 0)
	for _, child in ipairs(model:GetChildren()) do
		child.Parent = tool
	end
	model:Destroy()
	body.Name = "Handle"
	body.Anchored = false
	tool.Grip = CFrame.new(0, -0.1, 0.15) * CFrame.Angles(math.rad(-90), math.rad(90), 0)
	return tool
end

local function syncFishInventory(profile: any)
	if type(profile) ~= "table" or type(profile.keepnet) ~= "table" then return end
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not backpack then return end
	local present: { [string]: boolean } = {}
	for index, entry in ipairs(profile.keepnet) do
		if type(entry) == "table" and entry.id then
			local key = getFishKey(entry, index)
			present[key] = true
			if not ownedTools[key] or ownedTools[key].Parent == nil then
				local tool = makeFishTool(entry, key)
				if tool then
					ownedTools[key] = tool
					tool.Parent = backpack
				end
			end
		end
	end
	for key, tool in pairs(ownedTools) do
		if not present[key] then
			tool:Destroy()
			ownedTools[key] = nil
		end
	end
end

-- Hide the old bucket shortcuts and release/discard actions. Catching defaults to
-- keeping the fish; the resulting Tool appears in Roblox Backpack/hotbar.
local function applyHud(guiObject: Instance)
	local status = guiObject:FindFirstChildWhichIsA("Frame")
	local fishingGui = guiObject:FindFirstChild("FishingGui")
	if not fishingGui then return end
	local topCard = fishingGui:FindFirstChildWhichIsA("Frame")
	if topCard then
		for _, child in ipairs(topCard:GetChildren()) do
			if child:IsA("TextButton") then child.Visible = false end
		end
		local durability = topCard:FindFirstChild("TextLabel")
		if durability and durability:IsA("TextLabel") then
			durability.Visible = true
			durability.Position = UDim2.new(0, 6, 0, 6)
			durability.Size = UDim2.new(1, -12, 0, 25)
			durability.TextSize = 11
			topCard.Size = UDim2.new(0, 228, 0, 38)
		end
	end
	for _, item in ipairs(fishingGui:GetDescendants()) do
		if item:IsA("TextButton") then
			local text = string.lower(item.Text)
			if string.find(text, "lepas", 1, true) or string.find(text, "buang", 1, true) then
				item.Visible = false
			end
		elseif item:IsA("Frame") then
			if item.Name == "fightPanel" then
				item.Size = UDim2.new(0, 300, 0, 126)
				item.Position = UDim2.new(0.5, 0, 1, -142)
			elseif item.Name == "powerBarBg" then
				item.Size = UDim2.new(0, 220, 0, 18)
			end
		end
	end
	local catchModal = fishingGui:FindFirstChild("catchModal")
	if catchModal and catchModal:IsA("Frame") then
		local keepButton = catchModal:FindFirstChild("btnCatchKeep")
		local releaseButton = catchModal:FindFirstChild("btnCatchRelease")
		local holdButton = catchModal:FindFirstChild("btnCatchHold")
		if releaseButton and releaseButton:IsA("GuiObject") then releaseButton.Visible = false end
		if holdButton and holdButton:IsA("GuiObject") then holdButton.Visible = false end
		if keepButton and keepButton:IsA("GuiButton") then
			keepButton.Size = UDim2.new(1, -32, 0, 40)
			keepButton.Position = UDim2.new(0, 16, 1, -52)
		end
		catchModal:GetPropertyChangedSignal("Visible"):Connect(function()
			if catchModal.Visible and keepButton and keepButton:IsA("GuiButton") then
				task.defer(function()
					if catchModal.Parent and catchModal.Visible then
						keepButton:Activate()
					end
				end)
			end
		end)
	end
end

local function showFishingOnlyWhenRodEquipped()
	local fishingGui = gui:FindFirstChild("FishingGui")
	if not fishingGui then return end
	local character = player.Character
	local hasRod = false
	if character then
		for _, child in ipairs(character:GetChildren()) do
			if child:IsA("Tool") and child:GetAttribute("IsFishingRodTool") then hasRod = true end
		end
	end
	local card = fishingGui:FindFirstChildWhichIsA("Frame")
	if card then
		card.Visible = hasRod
		for _, child in ipairs(card:GetChildren()) do
			if child:IsA("TextLabel") then
				child.Visible = hasRod
				if string.find(child.Text, "Ketahanan:", 1, true) then
					local profile = player:GetAttribute("FishingRigReady")
					child.Text = profile and ("Ketahanan peralatan • " .. child.Text:gsub("Ketahanan: ", "")) or "Ketahanan peralatan"
				end
			end
		end
	end
end

gui.ChildAdded:Connect(function(child)
	if child.Name == "FishingGui" then
		task.defer(function()
			applyHud(gui)
			showFishingOnlyWhenRodEquipped()
		end)
	end
end)
task.defer(function()
	applyHud(gui)
	showFishingOnlyWhenRodEquipped()
end)

player.CharacterAdded:Connect(function(character)
	character.ChildAdded:Connect(function() task.defer(showFishingOnlyWhenRodEquipped) end)
	character.ChildRemoved:Connect(function() task.defer(showFishingOnlyWhenRodEquipped) end)
	task.defer(showFishingOnlyWhenRodEquipped)
end)
if player.Character then
	player.Character.ChildAdded:Connect(function() task.defer(showFishingOnlyWhenRodEquipped) end)
	player.Character.ChildRemoved:Connect(function() task.defer(showFishingOnlyWhenRodEquipped) end)
end

stateSync.OnClientEvent:Connect(function(data)
	if type(data) == "table" and data.profile then
		syncFishInventory(data.profile)
	end
end)

-- Keep fish in inventory rather than releasing them into the lake.
fishingAction.OnClientEvent:Connect(function(kind, payload)
	if kind == "BucketFull" then
		fishingAction:FireServer("ResolveCatch", { outcome = "caught", mode = "keep", peakTension = 55 })
	end
end)

-- Random global weather is synced by the server, no user weather controls required.
local function setupRain()
	if rainEmitter then return end
	local camera = workspace.CurrentCamera
	if not camera then return end
	weatherAnchor = Instance.new("Part")
	weatherAnchor.Name = "FishingWeatherAnchor"
	weatherAnchor.Size = Vector3.one
	weatherAnchor.Anchored = true
	weatherAnchor.Transparency = 1
	weatherAnchor.CanCollide = false
	weatherAnchor.CanQuery = false
	weatherAnchor.Parent = workspace
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "AutomaticRain"
	emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	emitter.Color = ColorSequence.new(Color3.fromRGB(190, 211, 228))
	emitter.LightEmission = 0.1
	emitter.Lifetime = NumberRange.new(0.55, 0.8)
	emitter.Speed = NumberRange.new(70, 90)
	emitter.Rate = 0
	emitter.SpreadAngle = Vector2.new(7, 7)
	emitter.Acceleration = Vector3.new(0, -30, 0)
	emitter.Size = NumberSequence.new(0.06)
	emitter.Parent = weatherAnchor
	rainEmitter = emitter
end

local weatherValue = ReplicatedStorage:WaitForChild("CuacaMancing", 20)
local weatherName = weatherValue and weatherValue:FindFirstChild("Cuaca")
local function updateWeather()
	if not weatherName or not weatherName:IsA("StringValue") then return end
	local value = weatherName.Value
	if not catalog.WEATHERS[value] then return end
	activeWeather = value
	player:SetAttribute("CuacaSuasana", value)
	local config = catalog.WEATHERS[value]
	Terrain.WaterWaveSize = config.waveSize or 0.08
	Terrain.WaterWaveSpeed = config.waveSpeed or 6
	local cloud = Terrain:FindFirstChildOfClass("Clouds")
	if cloud then
		cloud.Cover = config.cloudCover or 0.4
		cloud.Density = config.cloudDensity or 0.4
	end
	setupRain()
	if rainEmitter then
		rainEmitter.Rate = (value == "Hujan" and 120 or (value == "Badai" and 260 or 0))
	end
	local clock = ({ Cerah = 11.5, Senja = 17.8, Malam = 22, Berawan = 14, Hujan = 15, Badai = 16, Kabut = 6.5 })[value]
	if clock then Lighting.ClockTime = clock end
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmosphere then
		atmosphere.Density = value == "Kabut" and 0.58 or (value == "Badai" and 0.48 or (value == "Hujan" and 0.38 or 0.22))
	end
end
if weatherName and weatherName:IsA("StringValue") then
	weatherName:GetPropertyChangedSignal("Value"):Connect(updateWeather)
	updateWeather()
end
RunService.Heartbeat:Connect(function(dt)
	weatherClock += dt
	if weatherAnchor and workspace.CurrentCamera then
		weatherAnchor.CFrame = workspace.CurrentCamera.CFrame * CFrame.new(0, 12, -8)
	end
	if weatherClock >= 2.5 then
		weatherClock = 0
		updateWeather()
	end
end)
