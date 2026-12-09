--!strict
-- Script: taruh di ServerScriptService > Script_mancing
-- Server otoritatif sistem memancing:
--  1) Toko Peralatan (Tongkat, Reel, Tali, Kail, Umpan) terhubung dengan Koin DatabaseModule peta
--  2) Meja Rakit 5 Komponen (wajib lengkap & ada umpan sebelum bisa melempar kail)
--  3) Validasi lemparan, pengurangan umpan, penentuan ikan sesuai cuaca/umpan/jarak, Keramba & Fishpedia
--  4) Penyimpanan DataStore (DanauMancing_v1) dengan fallback aman untuk Studio lokal.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local DataStoreService = game:GetService("DataStoreService")

local FishingCatalog = require(ReplicatedStorage:WaitForChild("FishingCatalog"))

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

-- Buat Folder & RemoteEvent secara otomatis agar client selalu siap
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
local fallbackCoins = {} :: { [number]: number }
local dirty = {} :: { [number]: boolean }

local function createDefaultProfile()
	return {
		ownedRods = {},
		ownedReels = {},
		ownedLines = {},
		ownedHooks = {},
		baitInventory = {},
		rig = {
			rodId = nil,
			reelId = nil,
			lineId = nil,
			hookId = nil,
			baitId = nil,
		},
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
	return raw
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

local function syncRigAttributes(player: Player, profile: any)
	local ready, missing = FishingCatalog.CheckRigStatus(profile.rig, profile.baitInventory)
	player:SetAttribute("FishingRigReady", ready)
	player:SetAttribute("FishingRodId", profile.rig.rodId or "")
	player:SetAttribute("FishingReelId", profile.rig.reelId or "")
	player:SetAttribute("FishingLineId", profile.rig.lineId or "")
	player:SetAttribute("FishingHookId", profile.rig.hookId or "")
	player:SetAttribute("FishingBaitId", profile.rig.baitId or "")
	return ready, missing
end

local function pushProfile(player: Player, notice: string?, noticeType: string?)
	local profile = profiles[player.UserId]
	if not profile then
		return
	end
	local ready, missing = syncRigAttributes(player, profile)
	stateSync:FireClient(player, {
		coins = getCoins(player),
		profile = profile,
		rigReady = ready,
		missingParts = missing,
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

	-- Pastikan DatabaseModule sempat memuat koin pemain
	if DatabaseModule and not DatabaseModule.Get(player.UserId) then
		task.spawn(function()
			for _ = 1, 20 do
				task.wait(0.25)
				if not player.Parent or DatabaseModule.Get(player.UserId) then
					break
				end
			end
			if player.Parent then
				pushProfile(player)
			end
		end)
	end

	pushProfile(player)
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

local function getCurrentWeather(): string
	local f = ReplicatedStorage:FindFirstChild("CuacaMancing")
	local c = f and f:FindFirstChild("Cuaca")
	if c and c:IsA("StringValue") and FishingCatalog.WEATHERS[c.Value] then
		return c.Value
	end
	return "Cerah"
end

-- ===== TOKO PERALATAN & PENJUALAN KERAMBA =====
shopAction.OnServerEvent:Connect(function(player, action: string, categoryOrId: any, itemIdMaybe: any)
	local profile = profiles[player.UserId]
	if not profile then
		return
	end

	if action == "RequestSync" then
		pushProfile(player)
		return
	end

	if action == "BuyItem" then
		local category = tostring(categoryOrId)
		local itemId = tostring(itemIdMaybe)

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
		elseif category == "bait" then
			spec = FishingCatalog.BAITS_BY_ID[itemId]
			if not spec then
				return
			end
			local bal = getCoins(player)
			if bal < spec.price then
				pushProfile(player, "Koin tidak cukup! Butuh " .. spec.price .. " Sen.", "error")
				return
			end
			addCoins(player, -spec.price)
			local curQty = tonumber(profile.baitInventory[itemId]) or 0
			profile.baitInventory[itemId] = curQty + (spec.packQty or 5)
			if not profile.rig.baitId then
				profile.rig.baitId = itemId
			end
			dirty[player.UserId] = true
			pushProfile(player, "Membeli " .. spec.name .. " (+" .. tostring(spec.packQty) .. ")!", "success")
			return
		end

		if not spec or not listTarget or not slotKey then
			return
		end
		if hasInList(listTarget, itemId) then
			profile.rig[slotKey] = itemId
			dirty[player.UserId] = true
			pushProfile(player, spec.name .. " sudah dimiliki & dipasang.", "info")
			return
		end

		local bal = getCoins(player)
		if bal < spec.price then
			pushProfile(player, "Koin tidak cukup! Butuh " .. spec.price .. " Sen.", "error")
			return
		end

		addCoins(player, -spec.price)
		table.insert(listTarget, itemId)
		if not profile.rig[slotKey] then
			profile.rig[slotKey] = itemId
		end
		dirty[player.UserId] = true
		pushProfile(player, "Berhasil membeli " .. spec.name .. "!", "success")
		return
	end

	if action == "SellKeepnetOne" then
		local idx = tonumber(categoryOrId)
		if not idx then
			return
		end
		idx = math.floor(idx)
		local entry = profile.keepnet[idx]
		if not entry then
			return
		end
		local val = tonumber(entry.value) or 10
		table.remove(profile.keepnet, idx)
		addCoins(player, val)
		dirty[player.UserId] = true
		pushProfile(player, "Menjual " .. tostring(entry.name) .. " seharga +" .. val .. " Sen!", "success")
		return
	end

	if action == "SellKeepnetAll" then
		if #profile.keepnet == 0 then
			pushProfile(player, "Keramba masih kosong.", "info")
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
		pushProfile(player, "Menjual " .. count .. " ikan di keramba seharga +" .. totalVal .. " Sen!", "success")
		return
	end
end)

-- ===== MEJA RAKIT PANCING =====
rigAction.OnServerEvent:Connect(function(player, action: string, slot: any, itemId: any)
	local profile = profiles[player.UserId]
	if not profile then
		return
	end

	if action == "EquipPart" then
		local s = tostring(slot)
		local id = if itemId == nil or itemId == "" then nil else tostring(itemId)

		if s == "rod" then
			if id and not hasInList(profile.ownedRods, id) then
				pushProfile(player, "Kamu belum membeli tongkat pancing ini.", "error")
				return
			end
			profile.rig.rodId = id
		elseif s == "reel" then
			if id and not hasInList(profile.ownedReels, id) then
				pushProfile(player, "Kamu belum membeli reel ini.", "error")
				return
			end
			profile.rig.reelId = id
		elseif s == "line" then
			if id and not hasInList(profile.ownedLines, id) then
				pushProfile(player, "Kamu belum membeli tali pancing ini.", "error")
				return
			end
			profile.rig.lineId = id
		elseif s == "hook" then
			if id and not hasInList(profile.ownedHooks, id) then
				pushProfile(player, "Kamu belum membeli kail pancing ini.", "error")
				return
			end
			profile.rig.hookId = id
		elseif s == "bait" then
			if id and (tonumber(profile.baitInventory[id]) or 0) <= 0 then
				pushProfile(player, "Stok umpan ini habis! Beli di Toko dulu.", "error")
				return
			end
			profile.rig.baitId = id
		else
			return
		end

		dirty[player.UserId] = true
		local ready = FishingCatalog.CheckRigStatus(profile.rig, profile.baitInventory)
		pushProfile(player, if ready then "Pancing lengkap dirakit & siap lempar!" else "Komponen pancing diperbarui.", if ready then "success" else "info")
	elseif action == "AutoEquipBest" then
		local function bestOwned(catalogList: { any }, ownedList: { string })
			local bestId, bestTier = nil, -1
			for _, id in ipairs(ownedList) do
				for _, spec in ipairs(catalogList) do
					if spec.id == id and spec.tier > bestTier then
						bestId = id
						bestTier = spec.tier
					end
				end
			end
			return bestId
		end
		profile.rig.rodId = bestOwned(FishingCatalog.RODS, profile.ownedRods)
		profile.rig.reelId = bestOwned(FishingCatalog.REELS, profile.ownedReels)
		profile.rig.lineId = bestOwned(FishingCatalog.LINES, profile.ownedLines)
		profile.rig.hookId = bestOwned(FishingCatalog.HOOKS, profile.ownedHooks)
		for _, b in ipairs(FishingCatalog.BAITS) do
			if (tonumber(profile.baitInventory[b.id]) or 0) > 0 then
				profile.rig.baitId = b.id
				break
			end
		end
		dirty[player.UserId] = true
		local ready, missing = FishingCatalog.CheckRigStatus(profile.rig, profile.baitInventory)
		if ready then
			pushProfile(player, "Semua komponen terbaik berhasil dirakit!", "success")
		else
			pushProfile(player, "Belum lengkap! Kurang: " .. table.concat(missing, ", "), "error")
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
		local ready, missing, parts = FishingCatalog.CheckRigStatus(profile.rig, profile.baitInventory)
		if not ready then
			fishingAction:FireClient(player, "CastRejected", {
				missing = missing,
				message = "Rakit pancing dulu! Belum lengkap: " .. table.concat(missing, ", "),
			})
			pushProfile(player)
			return
		end

		local dist = math.clamp(tonumber(payload and payload.distanceM) or 15, 4, (parts.rod and parts.rod.maxCastDistance or 30) + 5)
		local baitId = profile.rig.baitId
		profile.baitInventory[baitId] = math.max(0, (tonumber(profile.baitInventory[baitId]) or 1) - 1)
		dirty[player.UserId] = true

		local weatherId = getCurrentWeather()
		local weatherCfg = FishingCatalog.WEATHERS[weatherId] or FishingCatalog.WEATHERS.Cerah
		local fishSpec, weightKg, value = FishingCatalog.RollFishForConditions(dist, weatherId, parts)

		local baitSpeed = (parts.bait and parts.bait.biteSpeedMultiplier) or 1.0
		local biteDelay = math.clamp((math.random(45, 110) / 10) / (baitSpeed * (weatherCfg.biteMultiplier or 1)), 2.2, 11.0)

		activeCasts[player.UserId] = {
			startedAt = os.clock(),
			distanceM = dist,
			weatherId = weatherId,
			fishSpec = fishSpec,
			weightKg = weightKg,
			value = value,
			landed = false,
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
		pushProfile(player)
		return
	end

	if action == "ResolveCatch" then
		local cast = activeCasts[player.UserId]
		if not cast then
			return
		end
		activeCasts[player.UserId] = nil

		local outcome = payload and payload.outcome
		if outcome ~= "caught" then
			local reason = tostring(payload and payload.reason or "Ikan terlepas.")
			pushProfile(player, reason, "error")
			return
		end

		local fishSpec = cast.fishSpec
		local weightKg = cast.weightKg
		local value = cast.value

		profile.totalCatches = (tonumber(profile.totalCatches) or 0) + 1
		local prevRec = profile.fishpedia[fishSpec.id]
		local isNewSpecies = prevRec == nil
		local isNewRecord = (prevRec == nil) or (weightKg > (tonumber(prevRec.bestWeightKg) or 0))
		profile.fishpedia[fishSpec.id] = {
			count = ((prevRec and tonumber(prevRec.count)) or 0) + 1,
			bestWeightKg = isNewRecord and weightKg or prevRec.bestWeightKg,
		}

		local mode = payload and payload.mode or "keep"
		if mode == "sell" then
			addCoins(player, value)
			dirty[player.UserId] = true
			pushProfile(player, "Menjual " .. fishSpec.name .. " (" .. string.format("%.2f", weightKg) .. " kg) +" .. value .. " Sen!", "success")
		else
			if #profile.keepnet >= 25 then
				addCoins(player, value)
				dirty[player.UserId] = true
				pushProfile(player, "Keramba penuh (25/25)! " .. fishSpec.name .. " otomatis terjual +" .. value .. " Sen.", "info")
			else
				table.insert(profile.keepnet, {
					id = fishSpec.id,
					name = fishSpec.name,
					rarity = fishSpec.rarity,
					weightKg = weightKg,
					value = value,
					caughtAt = os.time(),
				})
				dirty[player.UserId] = true
				local tag = isNewSpecies and " [SPESIES BARU!]" or (isNewRecord and " [REKOR BERAT!]" or "")
				pushProfile(player, fishSpec.name .. " disimpan ke Keramba!" .. tag, "success")
			end
		end
		return
	end

	if action == "CancelCast" then
		activeCasts[player.UserId] = nil
	end
end)
