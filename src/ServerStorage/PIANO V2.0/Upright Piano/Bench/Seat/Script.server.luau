local AllowedDrivers = {"minionluke24"} -- List of allowed usernames
local GamePassID = 6565657  -- Replace with your actual GamePass ID

local Players = game:GetService("Players")
local MarketplaceService = game:GetService("MarketplaceService")
local StarterGui = game:GetService("StarterGui")

script.Parent.Changed:Connect(function(property)
	if property == "Occupant" and script.Parent.Occupant then
		local character = script.Parent.Occupant.Parent
		local player = Players:GetPlayerFromCharacter(character)

		if player then
			local driverName = player.Name
			local allowed = false

			-- Check if username is allowed
			for _, allowedDriver in ipairs(AllowedDrivers) do
				if driverName == allowedDriver then
					allowed = true
					break
				end
			end

			-- Check if player owns the gamepass
			if not allowed then
				local success, hasPass = pcall(function()
					return MarketplaceService:UserOwnsGamePassAsync(player.UserId, GamePassID)
				end)

				if success and hasPass then
					allowed = true
				end
			end

			-- If not allowed, notify and remove them from the seat
			if not allowed then
				wait(0.1)
				script.Parent.Occupant = nil  -- Forces them out of the seat

				-- Send Roblox notification
				StarterGui:SetCore("SendNotification", {
					Title = "Access Denied",
					Text = "You need the piano access gamepass to use this piano!",
					Duration = 3,  -- Notification lasts 3 seconds
				})
			end
		end
	end
end)

