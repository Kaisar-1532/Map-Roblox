-- Script: taruh di ServerScriptService. Beri nama "ScriptServer_ProfilTrack".
-- Mengurus sistem Profil Pemain (Bio, Jumlah Like, Title, Komentar Berbayar Koin Jepang),
-- serta memicu animasi + suara meriah ke semua pemain untuk komentar 500 & 1000 Koin.
 
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
 
local DatabaseModule = require(ServerScriptService:WaitForChild("DatabaseModule"))
 
local remotes = ReplicatedStorage:WaitForChild("DanauRemotes", 15)
if not remotes then
    remotes = Instance.new("Folder")
    remotes.Name = "DanauRemotes"
    remotes.Parent = ReplicatedStorage
end
 
local function ensureRemote(className, name)
    local r = remotes:FindFirstChild(name)
    if r and r.ClassName == className then
        return r
    end
    if r then
        r:Destroy()
    end
    r = Instance.new(className)
    r.Name = name
    r.Parent = remotes
    return r
end
 
local getProfile = ensureRemote("RemoteFunction", "GetProfile")
local updateBio = ensureRemote("RemoteEvent", "UpdateBio")
local toggleLike = ensureRemote("RemoteFunction", "ToggleLike")
local postComment = ensureRemote("RemoteFunction", "PostComment")
local celebrationEffect = ensureRemote("RemoteEvent", "CelebrationEffect")
 
local VALID_TIERS = {
[10] = "Basic",
[50] = "Biasa",
[100] = "Lumayan Bagus",
[500] = "Luar Biasa",
[1000] = "Sangat Luar Biasa",
}
 
local function push(player)
    if _G.DanauPushState then
        _G.DanauPushState(player)
    else
        DatabaseModule.SyncAttributes(player)
    end
end
 
getProfile.OnServerInvoke = function(requester, targetUserId)
    local uid = tonumber(targetUserId) or requester.UserId
    local targetPlr = Players:GetPlayerByUserId(uid)
    local d = DatabaseModule.Get(uid)
    if not d then
        return nil
    end
    local subJoined = (type(d.subTitles) == "table" and #d.subTitles > 0)
    and table.concat(d.subTitles, " | ")
    or (d.subTitle or "")
    return {
    userId = uid,
    displayName = targetPlr and targetPlr.DisplayName or ("User #" .. uid),
    username = targetPlr and targetPlr.Name or "",
    customTitle = d.customTitle or "",
    customTitleFont = d.customTitleFont or "GothamBlack",
    subTitle = subJoined,
    subTitles = d.subTitles or {},
    adminRank = d.adminRank or 0,
    bio = d.bio or "",
    likes = d.likes or 0,
    likedByMe = d.likedBy[tostring(requester.UserId)] == true,
    comments = d.comments or {},
    }
end
 
updateBio.OnServerEvent:Connect(function(player, newBio)
    local d = DatabaseModule.Get(player.UserId)
    if not d then
        return
    end
    local clean = tostring(newBio or ""):gsub("[\r\n]", " "):sub(1, 140)
    d.bio = clean
    DatabaseModule.MarkDirty(player.UserId)
    DatabaseModule.SavePlayer(player.UserId, true)
    push(player)
end)
 
toggleLike.OnServerInvoke = function(player, targetUserId)
    local uid = tonumber(targetUserId)
    if not uid then
        return false, "Target tidak ditemukan."
    end
    if uid == player.UserId then
        return false, "Tidak bisa like profil sendiri."
    end
    local d = DatabaseModule.Get(uid)
    if not d then
        return false, "Data profil target tidak ditemukan."
    end
    local key = tostring(player.UserId)
    if d.likedBy[key] then
        d.likedBy[key] = nil
        d.likes = math.max(0, (d.likes or 1) - 1)
    else
        d.likedBy[key] = true
        d.likes = (d.likes or 0) + 1
    end
    DatabaseModule.MarkDirty(uid)
    DatabaseModule.SavePlayer(uid, true)
    local targetPlr = Players:GetPlayerByUserId(uid)
    if targetPlr then
        push(targetPlr)
    end
    return true, {likes = d.likes, likedByMe = d.likedBy[key] == true}
end
 
postComment.OnServerInvoke = function(sender, targetUserId, text, coinCost)
    local uid = tonumber(targetUserId)
    local cost = tonumber(coinCost)
    if not uid or not VALID_TIERS[cost] then
        return false, "Nominal koin komentar tidak valid (pilih 10, 50, 100, 500, atau 1000)."
    end
    local cleanText = tostring(text or ""):gsub("[\r\n]", " "):sub(1, 120)
    if cleanText == "" then
        return false, "Tulis isi komentar terlebih dahulu."
    end
    
    local senderData = DatabaseModule.Get(sender.UserId)
    local targetData = DatabaseModule.Get(uid)
    if not senderData or not targetData then
        return false, "Data akun belum siap."
    end
    if (senderData.coins or 0) < cost then
        return false, "Koin tidak cukup! Kumpulkan koin dengan AFK di peta."
    end
    
    -- Potong koin pengirim secara permanen
    DatabaseModule.AddCoins(sender.UserId, -cost)
    DatabaseModule.SavePlayer(sender.UserId, true)
    push(sender)
    
    local commentEntry = {
    authorId = sender.UserId,
    authorName = sender.DisplayName,
    text = cleanText,
    coins = cost,
    tier = VALID_TIERS[cost],
    timestamp = os.time(),
    }
    table.insert(targetData.comments, 1, commentEntry)
    while #targetData.comments > 40 do
        table.remove(targetData.comments)
    end
    DatabaseModule.MarkDirty(uid)
    DatabaseModule.SavePlayer(uid, true)
    
    -- Jika komentar 500 atau 1000 Koin -> Picu animasi pemberi & penerima + suara meriah ke seluruh server!
    if cost >= 500 then
        celebrationEffect:FireAllClients({
        giverUserId = sender.UserId,
        giverName = sender.DisplayName,
        receiverUserId = uid,
        receiverName = (Players:GetPlayerByUserId(uid) and Players:GetPlayerByUserId(uid).DisplayName) or ("User #" .. uid),
        coins = cost,
        tier = VALID_TIERS[cost],
        text = cleanText,
        })
    end
    
    return true, commentEntry
end
