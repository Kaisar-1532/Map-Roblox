--!strict
-- Replaces the legacy catch-result dialog with a short catch notification.
-- Catches are automatically kept in the player's fish inventory.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local remoteFolder = ReplicatedStorage:WaitForChild("FishingRemotes")
local fishingAction = remoteFolder:WaitForChild("FishingAction") :: RemoteEvent

local toastGui = Instance.new("ScreenGui")
toastGui.Name = "FishingCatchToastGui"
toastGui.ResetOnSpawn = false
toastGui.DisplayOrder = 40
toastGui.IgnoreGuiInset = true
toastGui.Parent = playerGui

local toast = Instance.new("TextLabel")
toast.Name = "CatchToast"
toast.AnchorPoint = Vector2.new(0.5, 0)
toast.Position = UDim2.new(0.5, 0, 0, 72)
toast.Size = UDim2.new(0, 360, 0, 54)
toast.BackgroundColor3 = Color3.fromRGB(17, 26, 34)
toast.BackgroundTransparency = 0.08
toast.BorderSizePixel = 0
toast.TextColor3 = Color3.fromRGB(242, 248, 255)
toast.TextSize = 14
toast.TextWrapped = true
toast.Font = Enum.Font.GothamBold
toast.Visible = false
toast.ZIndex = 2
toast.Parent = toastGui
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 10)
corner.Parent = toast
local stroke = Instance.new("UIStroke")
stroke.Color = Color3.fromRGB(91, 190, 143)
stroke.Thickness = 1.5
stroke.Parent = toast

local toastToken = 0
local function showToast(message: string)
	toastToken += 1
	local token = toastToken
	toast.Text = message
	toast.Visible = true
	task.delay(4, function()
		if toastToken == token and toast.Parent then
			toast.Visible = false
		end
	end)
end

local function findCatchDialog(root: Instance): Frame?
	for _, item in ipairs(root:GetDescendants()) do
		if item:IsA("Frame") and item.Visible then
			for _, child in ipairs(item:GetDescendants()) do
				if child:IsA("TextLabel") and string.find(string.upper(child.Text), "TANGKAPAN BERHASIL", 1, true) then
					return item
				end
			end
		end
	end
	return nil
end

local function extractCatchDetails(dialog: Frame): (string, string, string)
	local fishName = "Ikan"
	local rarity = "Tidak diketahui"
	local weight = "?"
	for _, item in ipairs(dialog:GetDescendants()) do
		if item:IsA("TextLabel") then
			local text = item.Text
			local rarityValue = string.match(text, "[Kk]elangkaan:%s*([^\n\r]+)")
			if rarityValue then rarity = string.gsub(rarityValue, "%s+$", "") end
			local weightValue = string.match(text, "[Bb]erat:%s*([%d%.]+)%s*[Kk][Gg]")
			if weightValue then weight = weightValue end
			if string.find(string.lower(text), "kelangkaan:", 1, true) then
				local firstLine = string.match(text, "^([^\n\r]+)")
				if firstLine and firstLine ~= "" then fishName = firstLine end
			end
		end
	end
	return fishName, rarity, weight
end

local handledDialogs: { [Instance]: boolean } = {}
local scanClock = 0
RunService.Heartbeat:Connect(function(dt)
	scanClock += dt
	if scanClock < 0.08 then return end
	scanClock = 0
	local legacyGui = playerGui:FindFirstChild("FishingGui")
	if not legacyGui then return end
	local dialog = findCatchDialog(legacyGui)
	if not dialog then return end

	if not handledDialogs[dialog] then
		handledDialogs[dialog] = true
		local fishName, rarity, weight = extractCatchDetails(dialog)
		showToast(string.format("🎣 %s tertangkap!\nKelangkaan: %s • Ukuran: %s kg", fishName, rarity, weight))
		-- Resolve server-side as keep; the inventory has no capacity limit.
		fishingAction:FireServer("ResolveCatch", { outcome = "caught", mode = "keep", peakTension = 50 })
	end

	-- Destroy, rather than merely hide, the troublesome modal so it cannot block input.
	dialog:Destroy()
end)
