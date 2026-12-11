--!strict
-- Continuous automatic weather cycle for the fishing system.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local folder = ReplicatedStorage:WaitForChild("CuacaMancing", 30)
if not folder then return end
local value = folder:WaitForChild("Cuaca", 10)
if not value or not value:IsA("StringValue") then return end

local weatherNames = { "Cerah", "Berawan", "Hujan", "Kabut", "Badai", "Senja", "Malam" }
local random = Random.new()
local previous = value.Value

local function setWeather(name: string)
	value.Value = name
	for _, player in ipairs(Players:GetPlayers()) do
		player:SetAttribute("CuacaSuasana", name)
	end
end

Players.PlayerAdded:Connect(function(player)
	player:SetAttribute("CuacaSuasana", value.Value)
end)
for _, player in ipairs(Players:GetPlayers()) do
	player:SetAttribute("CuacaSuasana", value.Value)
end

task.spawn(function()
	while true do
		task.wait(150)
		local nextWeather = previous
		for _ = 1, 8 do
			nextWeather = weatherNames[random:NextInteger(1, #weatherNames)]
			if nextWeather ~= previous then break end
		end
		previous = nextWeather
		setWeather(nextWeather)
	end
end)
