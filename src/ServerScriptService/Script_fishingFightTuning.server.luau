--!strict
-- Slightly shortens the fish fight phase so reeling feels responsive without
-- removing the need to manage tension and reel drag.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local catalog = require(ReplicatedStorage:WaitForChild("FishingCatalog"))

local multiplier = 0.72
for _, fish in ipairs(catalog.FISH) do
	fish.stamina = math.max(12, (tonumber(fish.stamina) or 40) * multiplier)
end
