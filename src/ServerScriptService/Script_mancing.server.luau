--!strict
-- Script: ServerScriptService > Script_mancing
-- Server otoritatif sistem memancing:
--  1) Toko Peralatan, Meja Rakit 5 Komponen, & Meja Jual Ikan (wajib berada di Pondok Toko Pancing)
--  2) Inventory Ember Ikan dengan kapasitas berat maksimal (kg) + Tool 3D "Ember Ikan"
--  3) Tool 3D "Joran Pancing" (muncul setelah 5 komponen lengkap dirakit)
--  4) Tool 3D "Ikan" yang bisa dipegang dengan besar-kecil sesuai berat nyatanya (kg)
--  5) Cuaca mengikuti pilihan Suasana pemain (CuacaSuasana) + koin DatabaseModule peta.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local DataStoreService = game:GetService("DataStoreService")

local FishingCatalog = require(ReplicatedStorage:WaitForChild("FishingCatalog"))
local FishModelBuilder = require(ReplicatedStorage:WaitForChild("FishModelBuilder"))

local DatabaseModule: any = nil
do
	local mod = ServerScriptService:FindFirstChild("DatabaseModule")
	if mod and mod:IsA("ModuleScript") then
		local ok, res = pcall(require, mod)
		if ok then
			DatabaseModule = res
		end
	end
end

local fishingStore = nil
pcall(function()
	fishingStore = DataStoreService:GetDataStore("DanauMancing_v1")
end)

local TOKO_POS = Vector3.new(-25, 2.6, 2)
local TOKO_MAX_RANGE = 34

local remotes = ReplicatedStorage:FindFirstChild("FishingRemotes")
if not remotes then
	remotes = Instance.new("Folder")
	remotes.Name = "FishingRemotes"
	remotes.Parent = ReplicatedStorage
end

local function ensureRemote(name: string): RemoteEvent
	local existing = remotes:FindFirstChild(name)
	if existing and existing:IsA("RemoteEvent") then
		return existing
	end
	if existing then
		existing:Destroy()
	end
	local r = Instance.new("RemoteEvent")
	r.Name = name
	r.Parent = remotes
	return r
end

local shopAction = ensureRemote("ShopAction")
local rigAction = ensureRemote("RigAction")
local fishingAction = ensureRemote("FishingAction")
local stateSync = ensureRemote("StateSync")

local profiles = {} :: { [number]: any }
local activeCasts = {} :: { [number]: any }
local heldFishCache = {} :: { [number]: any }
local fallbackCoins = {} :: { [number]: number }
local dirty = {} :: { [number]: boolean }

local function createDefaultProfile()
	return {
		ownedRods = {},
		ownedReels = {},
		ownedLines = {},
		ownedHooks = {},
		ownedBuckets = { "bucket_pemula" },
		baitInventory = {},
		durability = {},
		rig = {
			rodId = nil,
			reelId = nil,
			lineId = nil,
			hookId = nil,
			baitId = nil,
		},
		bucketId = "bucket_pemula",
		keepnet = {},
		fishpedia = {},
		totalCatches = 0,
	}
end

local function reconcileProfile(raw: any)
	local def = createDefaultProfile()
	if type(raw) ~= "table" then
		return def
	end
	for k, v in pairs(def) do
		if raw[k] == nil then
			raw[k] = v
		end
	end
	if type(raw.rig) ~= "table" then
		raw.rig = def.rig
	end
	if type(raw.ownedBuckets) ~= "table" or #raw.ownedBuckets == 0 then
		raw.ownedBuckets = { "bucket_pemula" }
	end
	if not raw.bucketId or not FishingCatalog.BUCKETS_BY_ID[raw.bucketId] then
		raw.bucketId = "bucket_pemula"
	end
	if type(raw.durability) ~= "table" then
		raw.durability = {}
	end
	for _, id in ipairs(raw.ownedRods) do
		if raw.durability[id] == nil then raw.durability[id] = FishingCatalog.GetMaxDurability("rod", id) end
	end
	for _, id in ipairs(raw.ownedReels) do
		if raw.durability[id] == nil then raw.durability[id] = FishingCatalog.GetMaxDurability("reel", id) end
	end
	for _, id in ipairs(raw.ownedLines) do
		if raw.durability[id] == nil then raw.durability[id] = FishingCatalog.GetMaxDurability("line", id) end
	end
	return raw
end

local function isNearToko(player: Player): boolean
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then
		return false
	end
	return (hrp.Position - TOKO_POS).Magnitude <= TOKO_MAX_RANGE
end

local function getCoins(player: Player): number
	if DatabaseModule then
		local d = DatabaseModule.Get(player.UserId)
		if d then
			return tonumber(d.coins) or 0
		end
	end
	if fallbackCoins[player.UserId] == nil then
		fallbackCoins[player.UserId] = tonumber(player:GetAttribute("Coins")) or 50
	end
	return fallbackCoins[player.UserId]
end

local function addCoins(player: Player, delta: number): number
	if DatabaseModule and DatabaseModule.Get(player.UserId) then
		local newBal = DatabaseModule.AddCoins(player.UserId, delta)
		if _G.DanauPushState then
			pcall(_G.DanauPushState, player)
		else
			DatabaseModule.SyncAttributes(player)
		end
		return newBal or getCoins(player)
	end
	local cur = getCoins(player)
	local nextVal = math.max(0, math.floor(cur + delta))
	fallbackCoins[player.UserId] = nextVal
	player:SetAttribute("Coins", nextVal)
	return nextVal
end

local function clearToolsWithAttr(player: Player, attrName: string)
	local bp = player:FindFirstChild("Backpack")
	if bp then
		for _, ch in ipairs(bp:GetChildren()) do
			if ch:IsA("Tool") and ch:GetAttribute(attrName) then
				ch:Destroy()
			end
		end
	end
	if player.Character then
		for _, ch in ipairs(player.Character:GetChildren()) do
			if ch:IsA("Tool") and ch:GetAttribute(attrName) then
				ch:Destroy()
			end
		end
	end
end

local function isToolEquipped(player: Player, attrName: string): boolean
	if player.Character then
		for _, ch in ipairs(player.Character:GetChildren()) do
			if ch:IsA("Tool") and ch:GetAttribute(attrName) then
				return true
			end
		end
	end
	return false
end

local function syncRodTool(player: Player, profile: any, ready: boolean)
	local wasEquipped = isToolEquipped(player, "IsFishingRodTool")
	clearToolsWithAttr(player, "IsFishingRodTool")
	if not ready then
		return
	end

	local rodSpec = profile.rig.rodId and FishingCatalog.RODS_BY_ID[profile.rig.rodId]
	local reelSpec = profile.rig.reelId and FishingCatalog.REELS_BY_ID[profile.rig.reelId]
	local lineSpec = profile.rig.lineId and FishingCatalog.LINES_BY_ID[profile.rig.lineId]
	if not rodSpec or not reelSpec then
		return
	end

	local tool = Instance.new("Tool")
	tool.Name = "🎣 Joran Pancing"
	tool.RequiresHandle = true
	tool.CanBeDropped = false
	tool:SetAttribute("IsFishingRodTool", true)
	tool:SetAttribute("LineColor", lineSpec and lineSpec.color or Color3.fromRGB(210, 234, 245))
	tool.Grip = CFrame.new(0, -0.1, 0.35) * CFrame.Angles(math.rad(-25), 0, 0)

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.18, 0.18, 1.4)
	handle.Color = Color3.fromRGB(142, 98, 60)
	handle.Material = Enum.Material.Wood
	handle.CanCollide = false
	handle.Massless = true
	handle.Parent = tool

	local function weldToHandle(p: BasePart, cf: CFrame)
		local w = Instance.new("Weld")
		w.Part0 = handle
		w.Part1 = p
		w.C0 = cf
		w.Parent = p
	end

	local shaftLen = 4.8 + (rodSpec.tier - 1) * 0.65
	local shaft = Instance.new("Part")
	shaft.Name = "BatangJoran"
	shaft.Size = Vector3.new(0.08, 0.08, shaftLen)
	shaft.Color = rodSpec.color
	shaft.Material = Enum.Material.SmoothPlastic
	shaft.CanCollide = false
	shaft.Massless = true
	shaft.Parent = tool
	weldToHandle(shaft, CFrame.new(0, 0.04, -(0.7 + shaftLen / 2)))

	local tip = Instance.new("Part")
	tip.Name = "UjungJoran"
	tip.Size = Vector3.new(0.06, 0.06, 0.14)
	tip.Color = Color3.fromRGB(255, 110, 75)
	tip.Material = Enum.Material.Neon
	tip.CanCollide = false
	tip.Massless = true
	tip.Parent = tool
	weldToHandle(tip, CFrame.new(0, 0.04, -(0.7 + shaftLen + 0.06)))

	local tipAtt = Instance.new("Attachment")
	tipAtt.Name = "TipAttachment"
	tipAtt.Parent = tip

	local reelBody = Instance.new("Part")
	reelBody.Name = "ReelBody"
	reelBody.Shape = Enum.PartType.Cylinder
	reelBody.Size = Vector3.new(0.28, 0.34, 0.34)
	reelBody.Color = reelSpec.color
	reelBody.Material = Enum.Material.Metal
	reelBody.CanCollide = false
	reelBody.Massless = true
	reelBody.Parent = tool
	weldToHandle(reelBody, CFrame.new(0, -0.22, -0.45))

	local crank = Instance.new("Part")
	crank.Name = "ReelCrank"
	crank.Size = Vector3.new(0.24, 0.06, 0.06)
	crank.Color = Color3.fromRGB(230, 234, 240)
	crank.Material = Enum.Material.Metal
	crank.CanCollide = false
	crank.Massless = true
	crank.Parent = tool
	local cw = Instance.new("Weld")
	cw.Name = "CrankWeld"
	cw.Part0 = reelBody
	cw.Part1 = crank
	cw.C0 = CFrame.new(0.18, 0, 0)
	cw.Parent = crank

	local bp = player:FindFirstChild("Backpack")
	if wasEquipped and player.Character then
		tool.Parent = player.Character
	elseif bp then
		tool.Parent = bp
	end
end

local function syncBucketTool(player: Player, profile: any)
	local wasEquipped = isToolEquipped(player, "IsFishingBucketTool")
	clearToolsWithAttr(player, "IsFishingBucketTool")

	local bucketSpec = FishingCatalog.BUCKETS_BY_ID[profile.bucketId] or FishingCatalog.BUCKETS[1]
	local model, gripPart = FishModelBuilder.BuildBucketModel(bucketSpec, profile.keepnet)

	local tool = Instance.new("Tool")
	tool.Name = "🪣 Ember Ikan"
	tool.RequiresHandle = true
	tool.CanBeDropped = false
	tool:SetAttribute("IsFishingBucketTool", true)
	tool.Grip = CFrame.new(0, -0.05, 0) * CFrame.Angles(0, math.rad(90), 0)

	for _, ch in ipairs(model:GetChildren()) do
		ch.Parent = tool
	end
	model:Destroy()
	gripPart.Name = "Handle"

	local bp = player:FindFirstChild("Backpack")
	if wasEquipped and player.Character then
		tool.Parent = player.Character
	elseif bp then
		tool.Parent = bp
	end
end

local function giveHoldableFishTool(player: Player, fishEntry: any)
	clearToolsWithAttr(player, "IsHeldFishTool")
	if not fishEntry then
		heldFishCache[player.UserId] = nil
		return
	end
	local fishSpec = FishingCatalog.FISH_BY_ID[fishEntry.id]
	if not fishSpec then
		return
	end
	local wKg = tonumber(fishEntry.weightKg) or 1.0
	local s = FishModelBuilder.GetScaleForWeight(fishSpec, wKg)
	local model, body = FishModelBuilder.BuildFishModel(fishSpec, wKg, false)

	local tool = Instance.new("Tool")
	tool.Name = string.format("🐟 %s (%.1fkg)", fishSpec.name, wKg)
	tool.RequiresHandle = true
	tool.CanBeDropped = false
	tool:SetAttribute("IsHeldFishTool", true)
	tool:SetAttribute("HeldFishWeightKg", wKg)
	-- Posisi pegangan nyaman di tangan sesuai skala ukuran ikan
	tool.Grip = CFrame.new(0, -0.15 * s, 0.25 * s) * CFrame.Angles(math.rad(-15), math.rad(90), 0)

	for _, ch in ipairs(model:GetChildren()) do
		ch.Parent = tool
	end
	model:Destroy()
	body.Name = "Handle"

	heldFishCache[player.UserId] = fishEntry
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local bp = player:FindFirstChild("Backpack")
	if hum and bp then
		tool.Parent = bp
		pcall(function()
			hum:EquipTool(tool)
		end)
	elseif bp then
		tool.Parent = bp
	end
end

local function getBucketCapacity(profile: any): (any, number, number)
	local bucketSpec = FishingCatalog.BUCKETS_BY_ID[profile.bucketId] or FishingCatalog.BUCKETS[1]
	local maxW = tonumber(bucketSpec.maxWeightKg) or 15.0
	local curW = FishingCatalog.ComputeKeepnetWeight(profile.keepnet)
	return bucketSpec, curW, maxW
end


local function ensureItemDurability(profile: any, category: string, itemId: string?): number
	if not itemId then return 0 end
	local maxD = FishingCatalog.GetMaxDurability(category, itemId)
	if profile.durability[itemId] == nil then
		profile.durability[itemId] = maxD
	end
	return math.clamp(tonumber(profile.durability[itemId]) or maxD, 0, maxD)
end

local function applyGearWear(profile: any, rodLoss: number, reelLoss: number, lineLoss: number): { string }
	local newlyBroken = {}
	local checks = {
		{ cat = "rod", id = profile.rig.rodId, loss = rodLoss, label = "Tongkat Pancing" },
		{ cat = "reel", id = profile.rig.reelId, loss = reelLoss, label = "Reel" },
		{ cat = "line", id = profile.rig.lineId, loss = lineLoss, label = "Tali Pancing" },
	}
	for _, c in ipairs(checks) do
		if c.id and c.loss > 0 then
			local prev = ensureItemDurability(profile, c.cat, c.id)
			local nxt = math.max(0, math.round((prev - c.loss) * 10) / 10)
			profile.durability[c.id] = nxt
			if prev > 0 and nxt <= 0 then
				table.insert(newlyBroken, c.label)
			end
		end
	end
	return newlyBroken
end

local function pushProfile(player: Player, notice: string?, noticeType: string?, refreshTools: boolean?)
	local profile = profiles[player.UserId]
	if not profile then
		return
	end
	local ready, missing = FishingCatalog.CheckRigStatus(profile.rig, profile.baitInventory, profile.durability)
	local bucketSpec, curW, maxW = getBucketCapacity(profile)

	player:SetAttribute("FishingRigReady", ready)
	player:SetAttribute("FishingRodId", profile.rig.rodId or "")
	player:SetAttribute("FishingReelId", profile.rig.reelId or "")
	player:SetAttribute("FishingLineId", profile.rig.lineId or "")
	player:SetAttribute("FishingHookId", profile.rig.hookId or "")
	player:SetAttribute("FishingBaitId", profile.rig.baitId or "")

	if refreshTools then
		syncRodTool(player, profile, ready)
		syncBucketTool(player, profile)
	end

	stateSync:FireClient(player, {
		coins = getCoins(player),
		profile = profile,
		rigReady = ready,
		missingParts = missing,
		bucketWeightKg = curW,
		bucketMaxKg = maxW,
		bucketName = bucketSpec.name,
		notice = notice,
		noticeType = noticeType,
	})
end

local function loadProfile(player: Player)
	local loaded = nil
	if fishingStore then
		local ok, res = pcall(function()
			return fishingStore:GetAsync("player_" .. tostring(player.UserId))
		end)
		if ok then
			loaded = res
		end
	end
	local profile = reconcileProfile(loaded)
	profiles[player.UserId] = profile
	dirty[player.UserId] = false

	player.CharacterAdded:Connect(function()
		task.wait(0.6)
		if player.Parent and profiles[player.UserId] then
			pushProfile(player, nil, nil, true)
		end
	end)

	if DatabaseModule and not DatabaseModule.Get(player.UserId) then
		task.spawn(function()
			for _ = 1, 20 do
				task.wait(0.25)
				if not player.Parent or DatabaseModule.Get(player.UserId) then
					break
				end
			end
			if player.Parent then
				pushProfile(player, nil, nil, true)
			end
		end)
	end

	pushProfile(player, nil, nil, true)
end

local function saveProfile(userId: number)
	local profile = profiles[userId]
	if not profile or not fishingStore or not dirty[userId] then
		return
	end
	local ok = pcall(function()
		fishingStore:SetAsync("player_" .. tostring(userId), profile)
	end)
	if ok then
		dirty[userId] = false
	end
end

Players.PlayerAdded:Connect(loadProfile)
for _, p in ipairs(Players:GetPlayers()) do
	task.spawn(loadProfile, p)
end

Players.PlayerRemoving:Connect(function(player)
	saveProfile(player.UserId)
	profiles[player.UserId] = nil
	activeCasts[player.UserId] = nil
	heldFishCache[player.UserId] = nil
	fallbackCoins[player.UserId] = nil
	dirty[player.UserId] = nil
end)

game:BindToClose(function()
	for userId in pairs(profiles) do
		saveProfile(userId)
	end
end)

task.spawn(function()
	while true do
		task.wait(90)
		for userId in pairs(profiles) do
			saveProfile(userId)
		end
	end
end)

local function hasInList(list: { string }, id: string): boolean
	for _, v in ipairs(list) do
		if v == id then
			return true
		end
	end
	return false
end

local function getPlayerWeather(player: Player): string
	local pWeather = player:GetAttribute("CuacaSuasana")
	if type(pWeather) == "string" and FishingCatalog.WEATHERS[pWeather] then
		return pWeather
	end
	local f = ReplicatedStorage:FindFirstChild("CuacaMancing")
	local c = f and f:FindFirstChild("Cuaca")
	if c and c:IsA("StringValue") and FishingCatalog.WEATHERS[c.Value] then
		return c.Value
	end
	return "Senja"
end

-- ===== TOKO PERALATAN & PENJUALAN DI PONDOK TOKO PANCING =====
shopAction.OnServerEvent:Connect(function(player, action: string, categoryOrId: any, itemIdMaybe: any)
	local profile = profiles[player.UserId]
	if not profile then
		return
	end

	if action == "RequestSync" then
		pushProfile(player, nil, nil, false)
		return
	end

	if action == "DiscardKeepnetOne" then
		local idx = math.floor(tonumber(categoryOrId) or 0)
		local entry = profile.keepnet[idx]
		if not entry then
			return
		end
		table.remove(profile.keepnet, idx)
		dirty[player.UserId] = true
		pushProfile(player, "Melepaskan " .. tostring(entry.name) .. " kembali ke danau.", "info", true)
		return
	end

	if action == "HoldFishFromKeepnet" then
		local idx = math.floor(tonumber(categoryOrId) or 0)
		local entry = profile.keepnet[idx]
		if not entry then
			return
		end
		giveHoldableFishTool(player, entry)
		pushProfile(player, "Memegang " .. tostring(entry.name) .. " (" .. string.format("%.2f", tonumber(entry.weightKg) or 0) .. " kg)!", "success", false)
		return
	end

	if action == "StowHeldFish" then
		clearToolsWithAttr(player, "IsHeldFishTool")
		heldFishCache[player.UserId] = nil
		pushProfile(player, "Ikan disimpan kembali.", "info", false)
		return
	end

	-- Aksi Toko / Penjualan wajib berada di Pondok Toko Pancing!
	if not isNearToko(player) then
		pushProfile(player, "Datangi Pondok Toko Pancing di sebelah kiri dermaga untuk transaksi ini!", "error", false)
		return
	end

	if action == "BuyItem" then
		local category = tostring(categoryOrId)
		local itemId = tostring(itemIdMaybe)

		if category == "bucket" then
			local bSpec = FishingCatalog.BUCKETS_BY_ID[itemId]
			if not bSpec then
				return
			end
			if hasInList(profile.ownedBuckets, itemId) then
				profile.bucketId = itemId
				dirty[player.UserId] = true
				pushProfile(player, "Menggunakan " .. bSpec.name .. "!", "success", true)
				return
			end
			local bal = getCoins(player)
			if bal < bSpec.price then
				pushProfile(player, "Koin tidak cukup! Butuh " .. bSpec.price .. " Sen.", "error", false)
				return
			end
			addCoins(player, -bSpec.price)
			table.insert(profile.ownedBuckets, itemId)
			profile.bucketId = itemId
			dirty[player.UserId] = true
			pushProfile(player, "Membeli & memakai " .. bSpec.name .. "!", "success", true)
			return
		end

		if category == "bait" then
			local spec = FishingCatalog.BAITS_BY_ID[itemId]
			if not spec then
				return
			end
			local bal = getCoins(player)
			if bal < spec.price then
				pushProfile(player, "Koin tidak cukup! Butuh " .. spec.price .. " Sen.", "error", false)
				return
			end
			addCoins(player, -spec.price)
			local curQty = tonumber(profile.baitInventory[itemId]) or 0
			profile.baitInventory[itemId] = curQty + (spec.packQty or 5)
			if not profile.rig.baitId then
				profile.rig.baitId = itemId
			end
			dirty[player.UserId] = true
			pushProfile(player, "Membeli " .. spec.name .. " (+" .. tostring(spec.packQty) .. ")!", "success", true)
			return
		end

		local spec = nil
		local listTarget = nil
		local slotKey = nil
		if category == "rod" then
			spec = FishingCatalog.RODS_BY_ID[itemId]
			listTarget = profile.ownedRods
			slotKey = "rodId"
		elseif category == "reel" then
			spec = FishingCatalog.REELS_BY_ID[itemId]
			listTarget = profile.ownedReels
			slotKey = "reelId"
		elseif category == "line" then
			spec = FishingCatalog.LINES_BY_ID[itemId]
			listTarget = profile.ownedLines
			slotKey = "lineId"
		elseif category == "hook" then
			spec = FishingCatalog.HOOKS_BY_ID[itemId]
			listTarget = profile.ownedHooks
			slotKey = "hookId"
		end

		if not spec or not listTarget or not slotKey then
			return
		end
		if hasInList(listTarget, itemId) then
			profile.rig[slotKey] = itemId
			dirty[player.UserId] = true
			pushProfile(player, spec.name .. " sudah dimiliki & dipasang.", "info", true)
			return
		end

		local bal = getCoins(player)
		if bal < spec.price then
			pushProfile(player, "Koin tidak cukup! Butuh " .. spec.price .. " Sen.", "error", false)
			return
		end
		addCoins(player, -spec.price)
		table.insert(listTarget, itemId)
		profile.durability[itemId] = FishingCatalog.GetMaxDurability(category, itemId)
		if not profile.rig[slotKey] then
			profile.rig[slotKey] = itemId
		end
		dirty[player.UserId] = true
		pushProfile(player, "Berhasil membeli " .. spec.name .. "!", "success", true)
		return
	end

	if action == "SellKeepnetOne" then
		local idx = math.floor(tonumber(categoryOrId) or 0)
		local entry = profile.keepnet[idx]
		if not entry then
			return
		end
		local val = tonumber(entry.value) or 10
		table.remove(profile.keepnet, idx)
		addCoins(player, val)
		dirty[player.UserId] = true
		pushProfile(player, "Menjual " .. tostring(entry.name) .. " +" .. val .. " Sen!", "success", true)
		return
	end

	if action == "SellKeepnetAll" then
		if #profile.keepnet == 0 then
			pushProfile(player, "Ember ikan masih kosong.", "info", false)
			return
		end
		local totalVal = 0
		local count = #profile.keepnet
		for _, entry in ipairs(profile.keepnet) do
			totalVal += (tonumber(entry.value) or 10)
		end
		profile.keepnet = {}
		addCoins(player, totalVal)
		dirty[player.UserId] = true
		pushProfile(player, "Menjual " .. count .. " ikan di Ember seharga +" .. totalVal .. " Sen!", "success", true)
		return
	end

	if action == "RepairItem" then
		local category = tostring(categoryOrId)
		local itemId = tostring(itemIdMaybe)
		if category ~= "rod" and category ~= "reel" and category ~= "line" then
			return
		end
		local spec = FishingCatalog.GetItemSpec(category, itemId)
		if not spec then return end
		local maxD = tonumber(spec.maxDurability) or 100
		local curD = ensureItemDurability(profile, category, itemId)
		if curD >= maxD then
			pushProfile(player, spec.name .. " masih dalam kondisi 100%.", "info", false)
			return
		end
		local cost = FishingCatalog.GetRepairCost(category, itemId, curD)
		local bal = getCoins(player)
		if bal < cost then
			pushProfile(player, "Koin tidak cukup untuk servis! Butuh " .. cost .. " Sen.", "error", false)
			return
		end
		addCoins(player, -cost)
		profile.durability[itemId] = maxD
		dirty[player.UserId] = true
		pushProfile(player, "Berhasil memperbaiki " .. spec.name .. " (-" .. cost .. " Sen)!", "success", true)
		return
	end

	if action == "RepairAll" then
		local totalCost = 0
		local toRepair = {}
		local groups = {
			{ cat = "rod", list = profile.ownedRods },
			{ cat = "reel", list = profile.ownedReels },
			{ cat = "line", list = profile.ownedLines },
		}
		for _, g in ipairs(groups) do
			for _, id in ipairs(g.list) do
				local maxD = FishingCatalog.GetMaxDurability(g.cat, id)
				local curD = ensureItemDurability(profile, g.cat, id)
				if curD < maxD then
					local c = FishingCatalog.GetRepairCost(g.cat, id, curD)
					totalCost += c
					table.insert(toRepair, { cat = g.cat, id = id, maxD = maxD })
				end
			end
		end
		if #toRepair == 0 then
			pushProfile(player, "Semua peralatan masih 100% prima.", "info", false)
			return
		end
		local bal = getCoins(player)
		if bal < totalCost then
			pushProfile(player, "Koin tidak cukup untuk servis semua! Butuh " .. totalCost .. " Sen.", "error", false)
			return
		end
		addCoins(player, -totalCost)
		for _, r in ipairs(toRepair) do
			profile.durability[r.id] = r.maxD
		end
		dirty[player.UserId] = true
		pushProfile(player, "Semua peralatan berhasil diservis (-" .. totalCost .. " Sen)!", "success", true)
		return
	end
end)

-- ===== MEJA RAKIT PANCING (WAJIB DI TOKO PANCING) =====
rigAction.OnServerEvent:Connect(function(player, action: string, slot: any, itemId: any)
	local profile = profiles[player.UserId]
	if not profile then
		return
	end
	if not isNearToko(player) then
		pushProfile(player, "Kunjungi Meja Rakit di Pondok Toko Pancing untuk merakit joran!", "error", false)
		return
	end

	if action == "EquipPart" then
		local s = tostring(slot)
		local id = if itemId == nil or itemId == "" then nil else tostring(itemId)
		if s == "rod" then
			if id and not hasInList(profile.ownedRods, id) then return end
			profile.rig.rodId = id
		elseif s == "reel" then
			if id and not hasInList(profile.ownedReels, id) then return end
			profile.rig.reelId = id
		elseif s == "line" then
			if id and not hasInList(profile.ownedLines, id) then return end
			profile.rig.lineId = id
		elseif s == "hook" then
			if id and not hasInList(profile.ownedHooks, id) then return end
			profile.rig.hookId = id
		elseif s == "bait" then
			if id and (tonumber(profile.baitInventory[id]) or 0) <= 0 then
				pushProfile(player, "Stok umpan ini habis! Beli di Konter Toko.", "error", false)
				return
			end
			profile.rig.baitId = id
		else
			return
		end

		dirty[player.UserId] = true
		local ready = FishingCatalog.CheckRigStatus(profile.rig, profile.baitInventory, profile.durability)
		pushProfile(player, if ready then "Joran lengkap dirakit! Equip '🎣 Joran Pancing' untuk memancing." else "Komponen pancing diperbarui.", if ready then "success" else "info", true)
	elseif action == "AutoEquipBest" then
		local function bestOwned(catalogList: { any }, ownedList: { string }, checkDurCat: string?)
			local bestHealthyId, bestHealthyTier = nil, -1
			local bestAnyId, bestAnyTier = nil, -1
			for _, id in ipairs(ownedList) do
				for _, spec in ipairs(catalogList) do
					if spec.id == id then
						local dur = checkDurCat and ensureItemDurability(profile, checkDurCat, id) or 100
						if dur > 0 and spec.tier > bestHealthyTier then
							bestHealthyId = id
							bestHealthyTier = spec.tier
						end
						if spec.tier > bestAnyTier then
							bestAnyId = id
							bestAnyTier = spec.tier
						end
					end
				end
			end
			return bestHealthyId or bestAnyId
		end
		profile.rig.rodId = bestOwned(FishingCatalog.RODS, profile.ownedRods, "rod")
		profile.rig.reelId = bestOwned(FishingCatalog.REELS, profile.ownedReels, "reel")
		profile.rig.lineId = bestOwned(FishingCatalog.LINES, profile.ownedLines, "line")
		profile.rig.hookId = bestOwned(FishingCatalog.HOOKS, profile.ownedHooks, nil)
		for _, b in ipairs(FishingCatalog.BAITS) do
			if (tonumber(profile.baitInventory[b.id]) or 0) > 0 then
				profile.rig.baitId = b.id
				break
			end
		end
		dirty[player.UserId] = true
		local ready, missing = FishingCatalog.CheckRigStatus(profile.rig, profile.baitInventory, profile.durability)
		if ready then
			pushProfile(player, "Joran terbaik dirakit! Equip '🎣 Joran Pancing' di hotbar.", "success", true)
		else
			pushProfile(player, "Belum lengkap! Beli dulu: " .. table.concat(missing, ", "), "error", true)
		end
	end
end)

-- ===== AKSI MEMANCING =====
fishingAction.OnServerEvent:Connect(function(player, action: string, payload: any)
	local profile = profiles[player.UserId]
	if not profile then
		return
	end

	if action == "Cast" then
		local ready, missing, parts = FishingCatalog.CheckRigStatus(profile.rig, profile.baitInventory, profile.durability)
		if not ready then
			fishingAction:FireClient(player, "CastRejected", {
				missing = missing,
				message = "Belum lengkap dirakit (" .. table.concat(missing, ", ") .. "). Kunjungi Toko Pancing!",
			})
			pushProfile(player, nil, nil, true)
			return
		end

		local dist = math.clamp(tonumber(payload and payload.distanceM) or 15, 4, (parts.rod and parts.rod.maxCastDistance or 30) + 5)
		local baitId = profile.rig.baitId
		profile.baitInventory[baitId] = math.max(0, (tonumber(profile.baitInventory[baitId]) or 1) - 1)
		dirty[player.UserId] = true

		local weatherId = getPlayerWeather(player)
		local weatherCfg = FishingCatalog.WEATHERS[weatherId] or FishingCatalog.WEATHERS.Senja
		local fishSpec, weightKg, value = FishingCatalog.RollFishForConditions(dist, weatherId, parts)

		local baitSpeed = (parts.bait and parts.bait.biteSpeedMultiplier) or 1.0
		local biteDelay = math.clamp((math.random(42, 105) / 10) / (baitSpeed * (weatherCfg.biteMultiplier or 1)), 2.2, 10.5)

		applyGearWear(profile, 0.5, 0.3, 0.7)
		activeCasts[player.UserId] = {
			distanceM = dist,
			weatherId = weatherId,
			fishSpec = fishSpec,
			weightKg = weightKg,
			value = value,
			wearApplied = false,
		}

		fishingAction:FireClient(player, "CastAccepted", {
			biteDelay = biteDelay,
			fish = {
				id = fishSpec.id,
				name = fishSpec.name,
				rarity = fishSpec.rarity,
				weightKg = weightKg,
				value = value,
				fightStrength = fishSpec.fightStrength,
				stamina = fishSpec.stamina,
				color = { math.round(fishSpec.color.R * 255), math.round(fishSpec.color.G * 255), math.round(fishSpec.color.B * 255) },
				sizeScale = fishSpec.sizeScale,
			},
		})
		pushProfile(player, nil, nil, false)
		return
	end

	if action == "ResolveCatch" then
		local cast = activeCasts[player.UserId]
		if not cast then
			return
		end

		local outcome = payload and payload.outcome
		if outcome ~= "caught" then
			local broken = {}
			if not cast.wearApplied then
				cast.wearApplied = true
				if outcome == "snapped" then
					broken = applyGearWear(profile, 3.5, 3.0, 26.0)
				else
					broken = applyGearWear(profile, 1.2, 1.0, 2.0)
				end
				dirty[player.UserId] = true
			end
			activeCasts[player.UserId] = nil
			local reason = tostring(payload and payload.reason or "Ikan terlepas.")
			if #broken > 0 then
				reason = reason .. " 💥 " .. table.concat(broken, ", ") .. " rusak (0%)! Servis di Toko."
			end
			local ready = FishingCatalog.CheckRigStatus(profile.rig, profile.baitInventory, profile.durability)
			pushProfile(player, reason, "error", not ready)
			return
		end
		if not cast.wearApplied then
			cast.wearApplied = true
			local peakTension = math.clamp(tonumber(payload and payload.peakTension) or 45, 0, 100)
			local stress = 1 + (peakTension / 100) * 1.35
			local wKg = tonumber(cast.weightKg) or 1.0
			local broken = applyGearWear(
				profile,
				(0.8 + wKg * 0.32) * stress,
				(0.8 + wKg * 0.35) * stress,
				(1.1 + wKg * 0.45) * stress
			)
			cast.brokenDuringCatch = broken
			dirty[player.UserId] = true
		end

		local fishSpec = cast.fishSpec
		local weightKg = cast.weightKg
		local value = cast.value

		local mode = tostring(payload and payload.mode or "keep")
		local bucketSpec, curW, maxW = getBucketCapacity(profile)

		if mode == "keep" and (curW + weightKg > maxW) then
			-- Jangan hapus activeCasts agar pemain masih bisa memilih Pegang / Lepas / Kosongkan Ember!
			fishingAction:FireClient(player, "BucketFull", {
				curWeightKg = curW,
				maxWeightKg = maxW,
				fishWeightKg = weightKg,
				bucketName = bucketSpec.name,
			})
			pushProfile(player, string.format("Ember penuh! (%.2f + %.2f > %.1f kg). Lepas ikan atau pegang!", curW, weightKg, maxW), "error", false)
			return
		end

		activeCasts[player.UserId] = nil
		profile.totalCatches = (tonumber(profile.totalCatches) or 0) + 1
		local prevRec = profile.fishpedia[fishSpec.id]
		local isNewSpecies = prevRec == nil
		local isNewRecord = (prevRec == nil) or (weightKg > (tonumber(prevRec.bestWeightKg) or 0))
		profile.fishpedia[fishSpec.id] = {
			count = ((prevRec and tonumber(prevRec.count)) or 0) + 1,
			bestWeightKg = isNewRecord and weightKg or prevRec.bestWeightKg,
		}

		local readyAfter = FishingCatalog.CheckRigStatus(profile.rig, profile.baitInventory, profile.durability)
		local brokenNote = (cast.brokenDuringCatch and #cast.brokenDuringCatch > 0) and (" ⚠️ " .. table.concat(cast.brokenDuringCatch, ", ") .. " rusak (0%)! Servis di Toko.") or ""

		if mode == "release" then
			dirty[player.UserId] = true
			pushProfile(player, fishSpec.name .. " dilepaskan kembali ke danau." .. brokenNote, #brokenNote > 0 and "error" or "info", not readyAfter)
		elseif mode == "hold" then
			local entry = {
				id = fishSpec.id,
				name = fishSpec.name,
				rarity = fishSpec.rarity,
				weightKg = weightKg,
				value = value,
				caughtAt = os.time(),
			}
			if curW + weightKg <= maxW then
				table.insert(profile.keepnet, entry)
			end
			dirty[player.UserId] = true
			giveHoldableFishTool(player, entry)
			pushProfile(player, string.format("Memegang %s (%.2f kg)!%s", fishSpec.name, weightKg, brokenNote), "success", true)
		else
			-- mode == "keep"
			table.insert(profile.keepnet, {
				id = fishSpec.id,
				name = fishSpec.name,
				rarity = fishSpec.rarity,
				weightKg = weightKg,
				value = value,
				caughtAt = os.time(),
			})
			dirty[player.UserId] = true
			local tag = isNewSpecies and " [SPESIES BARU!]" or (isNewRecord and " [REKOR!]" or "")
			pushProfile(player, string.format("%s (%.2f kg) masuk ke Ember!%s%s", fishSpec.name, weightKg, tag, brokenNote), #brokenNote > 0 and "error" or "success", true)
		end
		return
	end

	if action == "CancelCast" then
		activeCasts[player.UserId] = nil
		local ready = FishingCatalog.CheckRigStatus(profile.rig, profile.baitInventory, profile.durability)
		if not ready then
			pushProfile(player, "Peralatan rusak atau umpan habis! Periksa di Toko Pancing.", "error", true)
		end
	end
end)
