-- Script: taruh di ServerScriptService. Beri nama "ScriptServer_Database".
-- Memuat data akun permanen, menjaga agar pemain yang di-ban tidak bisa masuk,
-- memberi koin AFK otomatis, dan menyinkronkan status ke client.
 
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
 
local DatabaseModule = require(ServerScriptService:WaitForChild("DatabaseModule"))
 
-- Folder Remote terpusat agar rapi & tidak bentrok dengan remote peta yang sudah ada
local remotes = ReplicatedStorage:FindFirstChild("DanauRemotes")
if not remotes then
    remotes = Instance.new("Folder")
    remotes.Name = "DanauRemotes"
    remotes.Parent = ReplicatedStorage
end
 
local function ensureRemote(className, name)
    local existing = remotes:FindFirstChild(name)
    if existing and existing.ClassName == className then
        return existing
    end
    if existing then
        existing:Destroy()
    end
    local r = Instance.new(className)
    r.Name = name
    r.Parent = remotes
    return r
end
 
local stateSync = ensureRemote("RemoteEvent", "StateSync")
local getMyState = ensureRemote("RemoteFunction", "GetMyState")
local serverLockValue = ReplicatedStorage:FindFirstChild("ServerTerkunci")
if not serverLockValue then
    serverLockValue = Instance.new("BoolValue")
    serverLockValue.Name = "ServerTerkunci"
    serverLockValue.Value = false
    serverLockValue.Parent = ReplicatedStorage
end
 
local function serializeForClient(player)
    local d = DatabaseModule.Get(player.UserId)
    if not d then
        return nil
    end
    return {
    adminRank = d.adminRank,
    coins = d.coins,
    items = d.items,
    canCustomTitle = d.canCustomTitle,
    customTitle = d.customTitle,
    customTitleFont = d.customTitleFont,
    customTitleColor = d.customTitleColor,
    subTitle = d.subTitle,
    subTitles = d.subTitles,
    unlockedSubTitles = d.unlockedSubTitles,
    bio = d.bio,
    likes = d.likes,
    }
end
 
local function pushState(player)
    DatabaseModule.SyncAttributes(player)
    local payload = serializeForClient(player)
    if payload then
        stateSync:FireClient(player, payload)
    end
end
 
_G.DanauPushState = pushState
 
getMyState.OnServerInvoke = function(player)
    local d = DatabaseModule.Get(player.UserId) or DatabaseModule.LoadPlayer(player)
    DatabaseModule.SyncAttributes(player)
    return serializeForClient(player)
end
 
local function onPlayerAdded(player)
    local d = DatabaseModule.LoadPlayer(player)
    if d.banned then
        player:Kick("Akun kamu di-ban permanen dari peta ini.\nAlasan: " .. (d.banReason ~= "" and d.banReason or "Melanggar aturan peta."))
        return
    end
    if serverLockValue.Value and not DatabaseModule.IsAdmin(player) then
        player:Kick("Server sedang dikunci sementara oleh Admin.")
        return
    end
 
    pushState(player)
end
 
Players.PlayerAdded:Connect(onPlayerAdded)
for _, p in ipairs(Players:GetPlayers()) do
    task.spawn(onPlayerAdded, p)
end
 
Players.PlayerRemoving:Connect(function(player)
    DatabaseModule.ReleasePlayer(player.UserId)
end)
 
-- ===== Sistem Koin AFK Otomatis (+15 Sen/Koin setiap 30 detik di dalam peta) =====
task.spawn(function()
    while true do
        task.wait(30)
        for _, player in ipairs(Players:GetPlayers()) do
            local d = DatabaseModule.Get(player.UserId)
            if d then
                DatabaseModule.AddCoins(player.UserId, 15)
                pushState(player)
            end
        end
    end
end)
 
-- ===== Autosave periodik setiap 90 detik & BindToClose =====
task.spawn(function()
    while true do
        task.wait(90)
        for _, player in ipairs(Players:GetPlayers()) do
            DatabaseModule.SavePlayer(player.UserId, false)
        end
    end
end)
 
game:BindToClose(function()
    for _, player in ipairs(Players:GetPlayers()) do
        DatabaseModule.SavePlayer(player.UserId, true)
    end
end)

