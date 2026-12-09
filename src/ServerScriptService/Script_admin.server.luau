-- Script: taruh di ServerScriptService. Beri nama "ScriptServer_Admin".
-- Tools Admin lengkap & otorisasi ketat sisi server:
-- User biasa TIDAK akan bisa mendapat Custom Title maupun Item Spesial tanpa pemberian Admin.
 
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
 
local adminAction = ensureRemote("RemoteEvent", "AdminAction")
local adminFeedback = ensureRemote("RemoteEvent", "AdminFeedback")
local saveCustomTitle = ensureRemote("RemoteEvent", "SaveCustomTitle")
local globalAnnounce = ensureRemote("RemoteEvent", "GlobalAnnounce")
local adminFetchPlayers = ensureRemote("RemoteFunction", "AdminFetchPlayers")
 
local VALID_FONTS = {
GothamBlack = true,
Antique = true,
IndieFlower = true,
Arcade = true,
Bangers = true,
Code = true,
FredokaOne = true,
Oswald = true,
SciFi = true,
Fondamento = true,
}
 
local SPECIAL_ITEMS = {"Basoka", "Panci", "SarungTinju", "Balon"}
local VALID_ITEMS_MAP = {}
for _, n in ipairs(SPECIAL_ITEMS) do
    VALID_ITEMS_MAP[n] = true
end
 
local function notifyAdmin(player, ok, message)
    adminFeedback:FireClient(player, ok, message)
end
 
local function push(player)
    if _G.DanauPushState then
        _G.DanauPushState(player)
    else
        DatabaseModule.SyncAttributes(player)
    end
end
 
local function giveToolToCharacter(player, itemName)
    if _G.DanauGivePrankTool then
        return _G.DanauGivePrankTool(player, itemName)
    end
    return false
end
 
local function removeToolFromPlayer(player, itemName)
    local removed = false
    for _, container in ipairs({player:FindFirstChild("Backpack"), player.Character}) do
        if container then
            for _, child in ipairs(container:GetChildren()) do
                if child:IsA("Tool") and child.Name == itemName then
                    child:Destroy()
                    removed = true
                end
            end
        end
    end
    return removed
end
 
-- Mengirim daftar pemain beserta data hak & item untuk panel Admin
adminFetchPlayers.OnServerInvoke = function(player)
    if not DatabaseModule.IsAdmin(player) then
        return nil
    end
    local list = {}
    for _, p in ipairs(Players:GetPlayers()) do
        local d = DatabaseModule.Get(p.UserId)
        if d then
            local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
            table.insert(list, {
            userId = p.UserId,
            name = p.Name,
            displayName = p.DisplayName,
            adminRank = d.adminRank or 0,
            coins = d.coins or 0,
            items = d.items or {},
            canCustomTitle = d.canCustomTitle == true,
            customTitle = d.customTitle or "",
            subTitle = d.subTitle or "",
            subTitles = d.subTitles or {},
            walkSpeed = hum and math.floor(hum.WalkSpeed) or 16,
            isGod = p:GetAttribute("IsGodMode") == true,
            isFrozen = p:GetAttribute("IsFrozen") == true,
            isInvisible = p:GetAttribute("IsInvisible") == true,
            })
        end
    end
    return list
end
 
-- Menyimpan Custom Title milik diri sendiri (HANYA jika Admin atau sudah diberi izin Admin!)
saveCustomTitle.OnServerEvent:Connect(function(player, titleText, fontName, colorArr)
    local d = DatabaseModule.Get(player.UserId)
    if not d then
        return
    end
    if not DatabaseModule.IsAdmin(player) and not d.canCustomTitle then
        notifyAdmin(player, false, "Akses ditolak: Kamu belum diberi izin Custom Title oleh Admin.")
        return
    end
    
    local cleanText = tostring(titleText or ""):gsub("[\r\n]", " "):sub(1, 24)
    local cleanFont = VALID_FONTS[fontName] and fontName or "GothamBlack"
    local r, g, b = 255, 225, 140
    if type(colorArr) == "table" and #colorArr >= 3 then
        r = math.clamp(math.floor(tonumber(colorArr[1]) or 255), 0, 255)
        g = math.clamp(math.floor(tonumber(colorArr[2]) or 225), 0, 255)
        b = math.clamp(math.floor(tonumber(colorArr[3]) or 140), 0, 255)
    end
    
    d.customTitle = cleanText
    d.customTitleFont = cleanFont
    d.customTitleColor = {r, g, b}
    DatabaseModule.MarkDirty(player.UserId)
    DatabaseModule.SavePlayer(player.UserId, true)
    push(player)
    notifyAdmin(player, true, "Title custom berhasil disimpan secara permanen.")
end)
 
local function setInvisible(char, hidden)
    if not char then
        return
    end
    for _, desc in ipairs(char:GetDescendants()) do
        if desc:IsA("BasePart") or desc:IsA("Decal") then
            if desc.Name ~= "HumanoidRootPart" then
                if hidden then
                    if desc:GetAttribute("OrigTrans") == nil then
                        desc:SetAttribute("OrigTrans", desc.Transparency)
                    end
                    desc.Transparency = 1
                else
                    local orig = desc:GetAttribute("OrigTrans")
                    if orig ~= nil then
                        desc.Transparency = orig
                        desc:SetAttribute("OrigTrans", nil)
                    end
                end
            end
        end
    end
end
 
adminAction.OnServerEvent:Connect(function(admin, action, payload)
    if not DatabaseModule.IsAdmin(admin) then
        warn("[Admin] Akses tidak sah dari " .. admin.Name)
        return
    end
    if type(payload) ~= "table" then
        payload = {}
    end
    
    local target = nil
    if payload.targetUserId then
        target = Players:GetPlayerByUserId(tonumber(payload.targetUserId))
    end
    
    if action == "TPTo" and target and target.Character and admin.Character then
        local root = target.Character:FindFirstChild("HumanoidRootPart")
        if root then
            admin.Character:PivotTo(root.CFrame * CFrame.new(0, 2, 4))
            notifyAdmin(admin, true, "Teleport ke " .. target.DisplayName)
        end
        
    elseif action == "Bring" and target and target.Character and admin.Character then
        local root = admin.Character:FindFirstChild("HumanoidRootPart")
        if root then
            target.Character:PivotTo(root.CFrame * CFrame.new(0, 2, -4))
            notifyAdmin(admin, true, "Memanggil " .. target.DisplayName)
        end
        
    elseif action == "Freeze" and target and target.Character then
        local freezeVal = payload.value ~= false
        target:SetAttribute("IsFrozen", freezeVal)
        local root = target.Character:FindFirstChild("HumanoidRootPart")
        if root then
            root.Anchored = freezeVal
        end
        notifyAdmin(admin, true, (freezeVal and "Membekukan " or "Mencairkan ") .. target.DisplayName)
        
    elseif action == "Speed" and target and target.Character then
        local hum = target.Character:FindFirstChildOfClass("Humanoid")
        local val = math.clamp(tonumber(payload.value) or 16, 4, 150)
        if hum then
            hum.WalkSpeed = val
            notifyAdmin(admin, true, "WalkSpeed " .. target.DisplayName .. " -> " .. val)
        end
        
    elseif action == "Jump" and target and target.Character then
        local hum = target.Character:FindFirstChildOfClass("Humanoid")
        local val = math.clamp(tonumber(payload.value) or 50, 0, 200)
        if hum then
            hum.UseJumpPower = true
            hum.JumpPower = val
            notifyAdmin(admin, true, "JumpPower " .. target.DisplayName .. " -> " .. val)
        end
        
    elseif action == "Heal" and target and target.Character then
        local hum = target.Character:FindFirstChildOfClass("Humanoid")
        if hum then
            hum.Health = hum.MaxHealth
            notifyAdmin(admin, true, "Memulihkan " .. target.DisplayName)
        end
        
    elseif action == "Respawn" and target then
        target:LoadCharacter()
        notifyAdmin(admin, true, "Respawn " .. target.DisplayName)
        
    elseif action == "Invisible" and target then
        local val = not (target:GetAttribute("IsInvisible") == true)
        target:SetAttribute("IsInvisible", val)
        setInvisible(target.Character, val)
        notifyAdmin(admin, true, (val and "Mode Hantu AKTIF untuk " or "Mode Hantu NONAKTIF untuk ") .. target.DisplayName)
        
    elseif action == "GodMode" and target then
        local val = not (target:GetAttribute("IsGodMode") == true)
        target:SetAttribute("IsGodMode", val)
        local hum = target.Character and target.Character:FindFirstChildOfClass("Humanoid")
        if hum and val then
            hum.MaxHealth = math.huge
            hum.Health = math.huge
        elseif hum then
            hum.MaxHealth = 100
            hum.Health = 100
        end
        notifyAdmin(admin, true, (val and "God Mode AKTIF untuk " or "God Mode NONAKTIF untuk ") .. target.DisplayName)
        
    elseif action == "Kick" and target then
        if DatabaseModule.IsOwner(target) and not DatabaseModule.IsOwner(admin) then
            notifyAdmin(admin, false, "Tidak bisa kick Owner.")
            return
        end
        local reason = tostring(payload.reason or "Dikeluarkan oleh Admin.")
        target:Kick(reason)
        notifyAdmin(admin, true, target.DisplayName .. " telah di-kick.")
        
    elseif action == "Ban" then
        local uid = tonumber(payload.targetUserId)
        if not uid then
            return
        end
        if target and DatabaseModule.IsOwner(target) then
            notifyAdmin(admin, false, "Owner tidak bisa di-ban.")
            return
        end
        local reason = tostring(payload.reason or "Melanggar aturan peta.")
        local ok, msg = DatabaseModule.UpdateOfflineUser(uid, function(d)
            d.banned = true
            d.banReason = reason
        end)
        if target then
            target:Kick("Kamu di-ban permanen dari peta ini.\nAlasan: " .. reason)
        end
        notifyAdmin(admin, ok, ok and ("Ban permanen tersimpan untuk ID " .. uid) or ("Gagal ban: " .. tostring(msg)))
        
    elseif action == "Unban" then
        local uid = tonumber(payload.targetUserId)
        if not uid then
            return
        end
        local ok, msg = DatabaseModule.UpdateOfflineUser(uid, function(d)
            d.banned = false
            d.banReason = ""
        end)
        notifyAdmin(admin, ok, ok and ("Unban permanen untuk ID " .. uid) or ("Gagal unban: " .. tostring(msg)))
        
    elseif action == "GrantItem" and target then
        local itemName = tostring(payload.itemName or "")
        if not VALID_ITEMS_MAP[itemName] then
            notifyAdmin(admin, false, "Item tidak dikenal.")
            return
        end
        -- Cek anti-duplikat di DataStore & tas pemain
        local ok, err = DatabaseModule.GrantItem(target.UserId, itemName)
        if not ok then
            notifyAdmin(admin, false, err)
            return
        end
        giveToolToCharacter(target, itemName)
        DatabaseModule.SavePlayer(target.UserId, true)
        push(target)
        notifyAdmin(admin, true, "Item '" .. itemName .. "' diberikan permanen ke " .. target.DisplayName)
        
    elseif action == "RevokeItem" and target then
        local itemName = tostring(payload.itemName or "")
        DatabaseModule.RevokeItem(target.UserId, itemName)
        removeToolFromPlayer(target, itemName)
        DatabaseModule.SavePlayer(target.UserId, true)
        push(target)
        notifyAdmin(admin, true, "Item '" .. itemName .. "' dicabut dari " .. target.DisplayName)
        
    elseif action == "AdminEquipAllItems" then
        local addedCount = 0
        for _, itemName in ipairs(SPECIAL_ITEMS) do
            local ok = DatabaseModule.GrantItem(admin.UserId, itemName)
            if ok then
                addedCount += 1
            end
            if not DatabaseModule.HasItem(admin.UserId, itemName) or ok then
                giveToolToCharacter(admin, itemName)
            end
        end
        DatabaseModule.SavePlayer(admin.UserId, true)
        push(admin)
        notifyAdmin(admin, true, "Akses penuh item siap (" .. addedCount .. " item baru ditambahkan ke akun).")
        
    elseif action == "GrantCustomTitlePerm" and target then
        local d = DatabaseModule.Get(target.UserId)
        if d then
            d.canCustomTitle = payload.value ~= false
            if not d.canCustomTitle then
                d.customTitle = ""
            end
            DatabaseModule.MarkDirty(target.UserId)
            DatabaseModule.SavePlayer(target.UserId, true)
            push(target)
            notifyAdmin(admin, true, (d.canCustomTitle and "Izin Custom Title diberikan ke " or "Izin Custom Title dicabut dari ") .. target.DisplayName)
        end
        
    elseif action == "SetTargetCustomTitle" and target then
        local d = DatabaseModule.Get(target.UserId)
        if d then
            d.canCustomTitle = true
            d.customTitle = tostring(payload.title or ""):sub(1, 24)
            if VALID_FONTS[payload.font] then
                d.customTitleFont = payload.font
            end
            DatabaseModule.MarkDirty(target.UserId)
            DatabaseModule.SavePlayer(target.UserId, true)
            push(target)
            notifyAdmin(admin, true, "Custom Title " .. target.DisplayName .. " diubah.")
        end
        
    elseif action == "ToggleSubTitle" and target then
        local sub = tostring(payload.subTitle or ""):gsub("[\r\n|]", " "):match("^%s*(.-)%s*$")
        sub = (sub or ""):sub(1, 22)
        if sub ~= "" then
            local ok, added = DatabaseModule.ToggleSubTitle(target.UserId, sub)
            if ok then
                DatabaseModule.SavePlayer(target.UserId, true)
                push(target)
                notifyAdmin(
                admin,
                true,
                (added and "Menambahkan Sub-Title '" or "Melepas Sub-Title '")
                .. sub .. "' untuk " .. target.DisplayName
                )
            end
        end
        
    elseif action == "ClearSubTitles" and target then
        if DatabaseModule.ClearSubTitles(target.UserId) then
            DatabaseModule.SavePlayer(target.UserId, true)
            push(target)
            notifyAdmin(admin, true, "Semua Sub-Title " .. target.DisplayName .. " dihapus.")
        end
        
    elseif action == "SetSubTitle" and target then
        local d = DatabaseModule.Get(target.UserId)
        if d then
            local sub = tostring(payload.subTitle or ""):gsub("[\r\n|]", " "):sub(1, 22)
            if sub == "" then
                DatabaseModule.ClearSubTitles(target.UserId)
            else
                DatabaseModule.ToggleSubTitle(target.UserId, sub)
            end
            DatabaseModule.SavePlayer(target.UserId, true)
            push(target)
            notifyAdmin(admin, true, "Sub-Title " .. target.DisplayName .. " -> " .. (d.subTitle ~= "" and d.subTitle or "(Dihapus)"))
        end
        
    elseif action == "AddCoins" then
        local receiver = target or admin
        local delta = math.floor(tonumber(payload.amount) or 0)
        local total = DatabaseModule.AddCoins(receiver.UserId, delta)
        if total ~= nil then
            DatabaseModule.SavePlayer(receiver.UserId, true)
            push(receiver)
            notifyAdmin(admin, true, string.format("Koin %s: %+d Sen (Total: %d Sen)", receiver.DisplayName, delta, total))
        end
        
    elseif action == "Announce" then
        local msg = tostring(payload.message or ""):sub(1, 140)
        if msg ~= "" then
            globalAnnounce:FireAllClients(admin.DisplayName, msg)
            notifyAdmin(admin, true, "Pengumuman dikirim ke seluruh server.")
        end
        
    elseif action == "LockServer" then
        local lockVal = ReplicatedStorage:FindFirstChild("ServerTerkunci")
        if lockVal then
            lockVal.Value = not lockVal.Value
            globalAnnounce:FireAllClients("Sistem Server", lockVal.Value and "Server dikunci sementara oleh Admin." or "Server dibuka kembali.")
            notifyAdmin(admin, true, lockVal.Value and "Server DIKUNCI." or "Server DIBUKA.")
        end
        
    elseif action == "ResetBoats" then
        local count = 0
        for _, obj in ipairs(workspace:GetDescendants()) do
            if obj:IsA("Model") and (obj.Name:lower():find("perahu") or obj.Name:lower():find("boat")) then
                local home = obj:GetAttribute("PosisiAwal")
                if typeof(home) == "CFrame" then
                    obj:PivotTo(home)
                    count += 1
                end
            end
        end
        notifyAdmin(admin, true, "Perahu direset (" .. count .. " perahu dikembalikan ke dermaga).")
        
    elseif action == "SetAdminRank" and target then
        if not DatabaseModule.IsOwner(admin) then
            notifyAdmin(admin, false, "Hanya Owner yang bisa mengangkat / mencabut Admin.")
            return
        end
        if DatabaseModule.IsOwner(target) then
            notifyAdmin(admin, false, "Pangkat Owner tidak bisa diubah.")
            return
        end
        local d = DatabaseModule.Get(target.UserId)
        if d then
            local newRank = (tonumber(payload.rank) == 1) and 1 or 0
            d.adminRank = newRank
            if newRank == 1 then
                d.canCustomTitle = true
            end
            DatabaseModule.MarkDirty(target.UserId)
            DatabaseModule.SavePlayer(target.UserId, true)
            push(target)
            notifyAdmin(admin, true, target.DisplayName .. (newRank == 1 and " diangkat menjadi ADMIN permanen." or " dicabut dari Admin."))
        end
    end
end)

