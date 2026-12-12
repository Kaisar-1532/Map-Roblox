-- Luck Fishing lintas-server: semua server aktif menerima konfigurasi yang sama.
-- Hanya Owner/Admin yang dapat mengubah multiplier dan durasi.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local DataStoreService = game:GetService("DataStoreService")
local MessagingService = game:GetService("MessagingService")

local Database = require(SSS:WaitForChild("DatabaseModule"))
local LX = RS:WaitForChild("LX_Fishing")
local Settings = require(LX:WaitForChild("Settings"))

local CONFIG_STORE = DataStoreService:GetDataStore("LX_LuckFishing_Global_v1")
local CONFIG_KEY = "CurrentConfig"
local TOPIC = "LX_LuckFishing_Global_v1"
local MAX_MULTIPLIER = 100
local MAX_MINUTES = 180

local folder = RS:FindFirstChild("LX_LuckFishing") or Instance.new("Folder")
folder.Name = "LX_LuckFishing"
folder.Parent = RS
local remote = folder:FindFirstChild("Aksi") or Instance.new("RemoteFunction")
remote.Name = "Aksi"
remote.Parent = folder

local originalLuck = {}
for rodName, rod in pairs(Settings.rods or {}) do
	if type(rod) == "table" then
		originalLuck[rodName] = tonumber(rod.luck) or 1
	end
end

local announceRemote = folder:FindFirstChild("Pengumuman") or Instance.new("RemoteEvent")
announceRemote.Name = "Pengumuman"
announceRemote.Parent = folder

local state = { active = false, multiplier = 1, endsAt = 0, updatedBy = "" }

local function announceState(previousActive, previousMultiplier, previousEndsAt)
    local changed = previousActive ~= state.active
        or previousMultiplier ~= state.multiplier
        or previousEndsAt ~= state.endsAt
    if not changed then return end
    local message
    if state.active then
        local minutes = math.max(1, math.ceil((state.endsAt - os.time()) / 60))
        message = string.format("🎣 LUCK FISHING GLOBAL AKTIF! Luck x%d selama %d menit. Selamat memancing!", state.multiplier, minutes)
    elseif previousActive then
        message = "🎣 Event LUCK FISHING GLOBAL telah berakhir. Terima kasih sudah memancing!"
    else
        message = "🎣 LUCK FISHING GLOBAL dinonaktifkan oleh Admin."
    end
    announceRemote:FireAllClients({
        active = state.active,
        multiplier = state.multiplier,
        endsAt = state.endsAt,
        message = message,
    })
end

local function applyConfig(config, shouldAnnounce)
	if type(config) ~= "table" then return end
    local oldActive, oldMultiplier, oldEndsAt = state.active, state.multiplier, state.endsAt
	state.active = config.active == true and (tonumber(config.endsAt) or 0) > os.time()
	state.multiplier = state.active and math.clamp(tonumber(config.multiplier) or 1, 1, MAX_MULTIPLIER) or 1
	state.endsAt = state.active and (tonumber(config.endsAt) or 0) or 0
	state.updatedBy = tostring(config.updatedBy or "")
	for rodName, base in pairs(originalLuck) do
		local rod = Settings.rods and Settings.rods[rodName]
		if type(rod) == "table" then
			rod.luck = state.active and (base * state.multiplier) or base
		end
	end
    if shouldAnnounce then
        announceState(oldActive, oldMultiplier, oldEndsAt)
    end
end

local function snapshot(player)
	local remaining = state.active and math.max(0, math.ceil(state.endsAt - os.time())) or 0
	return {
		active = state.active,
		multiplier = state.multiplier,
		remaining = remaining,
		admin = Database.IsAdmin(player),
		owner = Database.IsOwner(player),
		updatedBy = state.updatedBy,
	}
end

-- Terima perubahan dari server lain.
task.spawn(function()
	local ok, err = pcall(function()
		MessagingService:SubscribeAsync(TOPIC, function(message)
			applyConfig(message.Data, true)
		end)
	end)
	if not ok then warn("[LuckFishing] Gagal subscribe MessagingService: " .. tostring(err)) end
end)

-- Muat konfigurasi terakhir agar server baru mengikuti event global yang sedang berjalan.
task.spawn(function()
	local ok, config = pcall(function() return CONFIG_STORE:GetAsync(CONFIG_KEY) end)
	if ok and type(config) == "table" then
		applyConfig(config, false)
	elseif not ok then
		warn("[LuckFishing] Gagal memuat konfigurasi global: " .. tostring(config))
	end
end)

local function saveAndBroadcast(config)
	local saved, saveErr = pcall(function()
		CONFIG_STORE:SetAsync(CONFIG_KEY, config)
	end)
	if not saved then
		return false, "Gagal menyimpan pengaturan global: " .. tostring(saveErr)
	end
	applyConfig(config, true)
	local sent, sendErr = pcall(function()
		MessagingService:PublishAsync(TOPIC, config)
	end)
	if not sent then
		warn("[LuckFishing] Publish lintas-server gagal: " .. tostring(sendErr))
		return true, "Pengaturan tersimpan, tetapi sinkronisasi ke server lain tertunda."
	end
	return true
end

remote.OnServerInvoke = function(player, action, payload)
	if action == "status" then
		if state.active and os.time() >= state.endsAt then
			applyConfig({ active = false, multiplier = 1, endsAt = 0, updatedBy = state.updatedBy }, true)
		end
		return snapshot(player)
	end

	if action ~= "set" and action ~= "off" then
		return { ok = false, message = "Aksi tidak dikenal.", status = snapshot(player) }
	end
	if not Database.IsAdmin(player) then
		return { ok = false, message = "Hanya Owner/Admin yang boleh mengatur Luck Fishing.", status = snapshot(player) }
	end

	local config
	if action == "off" then
		config = { active = false, multiplier = 1, endsAt = 0, updatedBy = player.DisplayName }
	else
		if type(payload) ~= "table" then
			return { ok = false, message = "Pengaturan tidak valid.", status = snapshot(player) }
		end
		local multiplier, minutes = tonumber(payload.multiplier), tonumber(payload.minutes)
		if not multiplier or not minutes then
			return { ok = false, message = "Isi multiplier dan durasi dengan angka.", status = snapshot(player) }
		end
		multiplier = math.clamp(multiplier, 1, MAX_MULTIPLIER)
		minutes = math.clamp(math.floor(minutes), 1, MAX_MINUTES)
		config = {
			active = multiplier > 1,
			multiplier = multiplier,
			endsAt = multiplier > 1 and (os.time() + minutes * 60) or 0,
			updatedBy = player.DisplayName,
		}
	end

	local ok, message = saveAndBroadcast(config)
	if not ok then
		return { ok = false, message = message, status = snapshot(player) }
	end
	local resultMessage = message or (config.active
		and ("Luck Fishing x" .. config.multiplier .. " aktif selama " .. math.floor((config.endsAt - os.time()) / 60) .. " menit di seluruh server.")
		or "Luck Fishing dinonaktifkan di seluruh server.")
	return { ok = true, message = resultMessage, status = snapshot(player) }
end

task.spawn(function()
	while true do
		task.wait(1)
		if state.active and os.time() >= state.endsAt then
			applyConfig({ active = false, multiplier = 1, endsAt = 0, updatedBy = state.updatedBy }, true)
		end
	end
end)
