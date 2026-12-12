-- ModuleScript: taruh di ServerScriptService. Beri nama PERSIS "DatabaseModule".
-- Menyimpan seluruh data akun secara permanen di Roblox DataStoreService
-- agar pembaruan script, item, atau title tidak pernah menghapus progres pemain.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local DatabaseModule = {}

-- ===== DAFTAR OWNER TAMBAHAN =====
-- Game Creator (pemilik map) OTOMATIS menjadi Owner (AdminRank = 2).
-- Tambahkan UserId teman dekat/co-owner di dalam tabel ini bila perlu:
DatabaseModule.OWNER_IDS = {
    10112751829, -- Owner experience
}

DatabaseModule.SCHEMA_VERSION = 2
local STORE_NAME = "DanauBerkabut_AccountDB_v1"

local okStore, accountStore = pcall(function()
    return DataStoreService:GetDataStore(STORE_NAME)
end)

if not okStore then
    warn("[DatabaseModule] DataStore belum aktif (aktifkan 'Enable Studio Access to API Services' di Game Settings). Berjalan dalam mode sementara.")
    accountStore = nil
end

local cache = {} -- [userId] = dataTable
local dirty = {} -- [userId] = boolean

local function isOwnerId(userId)
    if game.CreatorId > 0 and userId == game.CreatorId then
        return true
    end
    if RunService:IsStudio() and game.CreatorId == 0 then
        return true -- Solo playtest di Studio lokal
    end
    for _, id in ipairs(DatabaseModule.OWNER_IDS) do
        if id == userId then
            return true
        end
    end
    return false
end

local function cloneArray(arr)
    local out = {}
    if type(arr) == "table" then
        for _, v in ipairs(arr) do
            table.insert(out, v)
        end
    end
    return out
end

local function createDefaultData(userId)
    local owner = isOwnerId(userId)
    return {
    schemaVersion = DatabaseModule.SCHEMA_VERSION,
    adminRank = owner and 2 or 0, -- 0 = User Biasa, 1 = Admin, 2 = Owner
    coins = owner and 10000 or 50, -- dalam satuan Sen (100 Sen = 1 Yen)
    items = {}, -- daftar nama tool permanen ("Basoka", "Panci", "SarungTinju", "Balon")
    canCustomTitle = owner,
    customTitle = owner and "Owner" or "",
    customTitleFont = "GothamBlack",
    customTitleColor = {255, 225, 140},
    subTitle = "", -- gabungan string untuk kompatibilitas, mis. "Pianis | VIP | Co-Admin"
    subTitles = {}, -- daftar bertumpuk pemberian admin
    unlockedSubTitles = {},
    bio = "Menikmati senja di Danau Berkabut.",
    likes = 0,
    likedBy = {}, -- [tostring(likerUserId)] = true
    comments = {}, -- array {authorId, authorName, text, coins, timestamp}
    banned = false,
    banReason = "",
    lastSaved = os.time(),
    }
end

local function reconcileData(raw, userId)
    local def = createDefaultData(userId)
    if type(raw) ~= "table" then
        return def
    end
    for k, v in pairs(def) do
        if raw[k] == nil then
            raw[k] = v
        end
    end
    if type(raw.items) ~= "table" then
        raw.items = {}
    else
        local filteredItems = {}
        for _, itemName in ipairs(raw.items) do
            if itemName ~= "Karung" then
                table.insert(filteredItems, itemName)
            end
        end
        raw.items = filteredItems
    end
    if type(raw.subTitles) ~= "table" then
        raw.subTitles = {}
    end
    -- Migrasi otomatis subTitle tunggal lama ke array subTitles
    if #raw.subTitles == 0 and type(raw.subTitle) == "string" and raw.subTitle ~= "" then
        for part in string.gmatch(raw.subTitle, "[^|]+") do
            local trimmed = part:match("^%s*(.-)%s*$")
            if trimmed and trimmed ~= "" then
                table.insert(raw.subTitles, trimmed)
            end
        end
    end
    raw.subTitle = table.concat(raw.subTitles, " | ")
    if type(raw.unlockedSubTitles) ~= "table" then
        raw.unlockedSubTitles = {}
    end
    if type(raw.likedBy) ~= "table" then
        raw.likedBy = {}
    end
    if type(raw.comments) ~= "table" then
        raw.comments = {}
    end
    if type(raw.customTitleColor) ~= "table" or #raw.customTitleColor < 3 then
        raw.customTitleColor = {255, 225, 140}
    end
    if isOwnerId(userId) then
        raw.adminRank = 2
        raw.canCustomTitle = true
    end
    raw.schemaVersion = DatabaseModule.SCHEMA_VERSION
    return raw
end

function DatabaseModule.LoadPlayer(player)
    local userId = player.UserId
    if cache[userId] then
        return cache[userId]
    end
    local key = "player_" .. tostring(userId)
    local loaded = nil
    if accountStore then
        local ok, res = pcall(function()
            return accountStore:GetAsync(key)
        end)
        if ok then
            loaded = res
        else
            warn("[DatabaseModule] Gagal membaca data " .. player.Name .. ": " .. tostring(res))
        end
    end
    local data = reconcileData(loaded, userId)
    cache[userId] = data
    return data
end

function DatabaseModule.Get(userId)
    return cache[userId]
end

function DatabaseModule.MarkDirty(userId)
    dirty[userId] = true
end

function DatabaseModule.SavePlayer(userId, force)
    local data = cache[userId]
    if not data or not accountStore then
        return false
    end
    if not force and not dirty[userId] then
        return true
    end
    dirty[userId] = nil
    data.lastSaved = os.time()
    local key = "player_" .. tostring(userId)
    local ok, err = pcall(function()
        accountStore:UpdateAsync(key, function(old)
            local merged = reconcileData(old, userId)
            -- Salin seluruh status terbaru dari cache agar tidak ada perubahan yang hilang
            for k, v in pairs(data) do
                if type(v) == "table" then
                    if k == "items" or k == "subTitles" or k == "unlockedSubTitles" or k == "comments" or k == "customTitleColor" then
                        merged[k] = cloneArray(v)
                    else
                        local copy = {}
                        for tk, tv in pairs(v) do
                            copy[tk] = tv
                        end
                        merged[k] = copy
                    end
                else
                    merged[k] = v
                end
            end
            return merged
        end)
    end)
    if not ok then
        dirty[userId] = true
        warn("[DatabaseModule] Gagal menyimpan " .. tostring(userId) .. ": " .. tostring(err))
        return false
    end
    return true
end

-- Menyimpan data untuk pemain offline (mis. Ban/Unban by UserId)
function DatabaseModule.UpdateOfflineUser(userId, mutator)
    if cache[userId] then
        local ok, msg = mutator(cache[userId])
        if ok ~= false then
            dirty[userId] = true
            DatabaseModule.SavePlayer(userId, true)
        end
        return ok ~= false, msg
    end
    if not accountStore then
        return false, "DataStore tidak tersedia."
    end
    local key = "player_" .. tostring(userId)
    local ok, err = pcall(function()
        accountStore:UpdateAsync(key, function(old)
            local data = reconcileData(old, userId)
            mutator(data)
            data.lastSaved = os.time()
            return data
        end)
    end)
    return ok, err and tostring(err) or "Berhasil"
end

function DatabaseModule.ReleasePlayer(userId)
    DatabaseModule.SavePlayer(userId, true)
    cache[userId] = nil
    dirty[userId] = nil
end

function DatabaseModule.IsAdmin(player)
    if not player then
        return false
    end
    if isOwnerId(player.UserId) then
        return true
    end
    local d = cache[player.UserId]
    return d ~= nil and (d.adminRank or 0) >= 1
end

function DatabaseModule.IsOwner(player)
    if not player then
        return false
    end
    if isOwnerId(player.UserId) then
        return true
    end
    local d = cache[player.UserId]
    return d ~= nil and (d.adminRank or 0) >= 2
end

function DatabaseModule.HasItem(userId, itemName)
    local d = cache[userId]
    if not d then
        return false
    end
    for _, n in ipairs(d.items) do
        if n == itemName then
            return true
        end
    end
    local plr = Players:GetPlayerByUserId(userId)
    if plr then
        local bp = plr:FindFirstChild("Backpack")
        if bp and bp:FindFirstChild(itemName) then
            return true
        end
        if plr.Character and plr.Character:FindFirstChild(itemName) then
            return true
        end
    end
    return false
end

function DatabaseModule.GrantItem(userId, itemName)
    local d = cache[userId]
    if not d then
        return false, "Data pemain belum dimuat."
    end
    if DatabaseModule.HasItem(userId, itemName) then
        return false, "Pemain sudah memiliki item '" .. itemName .. "' (dicegah agar tidak bertumpuk)."
    end
    table.insert(d.items, itemName)
    dirty[userId] = true
    return true
end

function DatabaseModule.RevokeItem(userId, itemName)
    local d = cache[userId]
    if not d then
        return false
    end
    local removed = false
    for i = #d.items, 1, -1 do
        if d.items[i] == itemName then
            table.remove(d.items, i)
            removed = true
        end
    end
    if removed then
        dirty[userId] = true
    end
    return removed
end

function DatabaseModule.ToggleSubTitle(userId, subName)
    local d = cache[userId]
    if not d then
        return false, false
    end
    if type(d.subTitles) ~= "table" then
        d.subTitles = {}
    end
    local idx = nil
    for i, v in ipairs(d.subTitles) do
        if v == subName then
            idx = i
            break
        end
    end
    local added = false
    if idx then
        table.remove(d.subTitles, idx)
    else
        table.insert(d.subTitles, subName)
        added = true
        local inUnlocked = false
        for _, u in ipairs(d.unlockedSubTitles) do
            if u == subName then
                inUnlocked = true
                break
            end
        end
        if not inUnlocked then
            table.insert(d.unlockedSubTitles, subName)
        end
    end
    d.subTitle = table.concat(d.subTitles, " | ")
    dirty[userId] = true
    return true, added
end

function DatabaseModule.ClearSubTitles(userId)
    local d = cache[userId]
    if not d then
        return false
    end
    d.subTitles = {}
    d.subTitle = ""
    dirty[userId] = true
    return true
end

function DatabaseModule.AddCoins(userId, delta)
    local d = cache[userId]
    if not d then
        return nil
    end
    d.coins = math.max(0, math.floor((d.coins or 0) + delta))
    dirty[userId] = true
    return d.coins
end

function DatabaseModule.SyncAttributes(player)
    local d = cache[player.UserId]
    if not d then
        return
    end
    if type(d.subTitles) ~= "table" then
        d.subTitles = {}
    end
    local joinedSubs = table.concat(d.subTitles, " | ")
    d.subTitle = joinedSubs
    player:SetAttribute("AdminRank", d.adminRank or 0)
    player:SetAttribute("Coins", d.coins or 0)
    player:SetAttribute("CanCustomTitle", d.canCustomTitle == true)
    player:SetAttribute("CustomTitle", d.customTitle or "")
    player:SetAttribute("CustomTitleFont", d.customTitleFont or "GothamBlack")
    local col = d.customTitleColor or {255, 225, 140}
    player:SetAttribute("CustomTitleColor", Color3.fromRGB(col[1] or 255, col[2] or 225, col[3] or 140))
    player:SetAttribute("SubTitle", joinedSubs)
    player:SetAttribute("SubTitles", joinedSubs)
    player:SetAttribute("Bio", d.bio or "")
    player:SetAttribute("Likes", d.likes or 0)
end

return DatabaseModule

