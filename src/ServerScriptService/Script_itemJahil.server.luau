-- Script: taruh di ServerScriptService. Beri nama "ScriptServer_ItemJahil".
-- Mengurus 4 Item Jahil Spesial (HANYA bisa didapat lewat pemberian Admin + tersimpan permanen di DataStore):
--  1) Basoka     -> model 6662031389, roket 3D dengan ekor cahaya (Trail) mengejar target + terpental & gosong 60 detik
--  2) Panci      -> memukul & membuat Avatar/karakter target menjadi 2D (tetap bisa berjalan & bersuara) + suara cempreng 15 detik
--  3) SarungTinju-> terpental & terkapar rata di tanah selama 30 detik
--  4) Balon      -> balon terikat & menarik target pelan ke atas 30 detik
--  + Api Unggun (TitikApi): jika terkena api unggun, gosong ringan hanya 20 detik (tidak pernah menimpa gosong Basoka 60 detik)
--  + Perlindungan Piano: pemain yang sedang duduk bermain di BangkuPiano kebal dari seluruh item jahil.
 
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local StarterPack = game:GetService("StarterPack")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local InsertService = game:GetService("InsertService")
local Debris = game:GetService("Debris")
 
local DatabaseModule = require(ServerScriptService:WaitForChild("DatabaseModule"))
 
local remotes = ReplicatedStorage:WaitForChild("DanauRemotes", 15)
if not remotes then
    remotes = Instance.new("Folder")
    remotes.Name = "DanauRemotes"
    remotes.Parent = ReplicatedStorage
end
 
local prankEvent = remotes:FindFirstChild("PrankEvent")
if not prankEvent then
    prankEvent = Instance.new("RemoteEvent")
    prankEvent.Name = "PrankEvent"
    prankEvent.Parent = remotes
end
 
local BAZOOKA_ASSET_ID = 6662031389
 
local ITEM_SPECS = {
Basoka = {tip = "Otomatis mode POV bidik! Klik/tahan tembak untuk kunci target"},
Panci = {tip = "Klik untuk membuat avatar pemain lain jadi 2D & bersuara cempreng!"},
SarungTinju = {tip = "Pukul pemain agar terpental & terkapar 30 detik"},
Balon = {tip = "Ikat balon ke target agar terbang ke atas 30 detik"},
}
 
local function makePart(size, color, material, shape)
    local p = Instance.new("Part")
    p.Size = size
    p.Color = color
    p.Material = material or Enum.Material.SmoothPlastic
    p.Shape = shape or Enum.PartType.Block
    p.CanCollide = false
    p.Massless = true
    return p
end
 
local function weldPart(root, part)
    local w = Instance.new("WeldConstraint")
    w.Part0 = root
    w.Part1 = part
    w.Parent = part
end
 
-- Cache model Basoka: utamakan model hasil impor Studio Lite bernama "ModelBasoka"
local cachedBazookaAsset = nil
local triedInsertService = false
 
local function findManualBazookaModel()
    -- 1. Cek di ReplicatedStorage atau ServerStorage ("Basoka" atau "ModelBasoka")
    for _, container in ipairs({ReplicatedStorage, ServerStorage}) do
        local found = container:FindFirstChild("ModelBasoka") or container:FindFirstChild("Basoka")
        if found then
            return found
        end
    end
    -- 2. Cek jika user menaruh model impor di Workspace atau StarterPack dengan nama "ModelBasoka" atau "Basoka"
    for _, name in ipairs({"ModelBasoka", "Basoka"}) do
        local wsFound = workspace:FindFirstChild(name)
        if wsFound and not Players:GetPlayerFromCharacter(wsFound) and (wsFound:IsA("Model") or wsFound:IsA("Tool") or wsFound:IsA("BasePart")) then
            wsFound.Name = "ModelBasoka"
            wsFound.Parent = ServerStorage -- Simpan aman di ServerStorage agar tidak mengambang di map
            return wsFound
        end
        local spFound = StarterPack:FindFirstChild(name)
        if spFound then
            spFound.Name = "ModelBasoka"
            spFound.Parent = ServerStorage -- Amankan agar hanya Admin / penerima izin yang mendapatkannya
            return spFound
        end
    end
    return nil
end
 
local function getBazookaTemplate()
    local manual = findManualBazookaModel()
    if manual then
        return manual
    end
    if triedInsertService then
        return cachedBazookaAsset
    end
    triedInsertService = true
    local ok, loaded = pcall(function()
        return InsertService:LoadAsset(BAZOOKA_ASSET_ID)
    end)
    if ok and loaded then
        cachedBazookaAsset = loaded
    else
        warn("[ScriptServer_ItemJahil] Gagal memuat asset Basoka " .. BAZOOKA_ASSET_ID .. ". Taruh model impor bernama 'Basoka' atau 'ModelBasoka' di ReplicatedStorage/Workspace, atau pakai model cadangan.")
    end
    return cachedBazookaAsset
end
 
local function sanitizeCatalogParts(container)
    for _, d in ipairs(container:GetDescendants()) do
        if d:IsA("Script") or d:IsA("LocalScript") or d:IsA("ModuleScript") then
            d:Destroy()
        elseif d:IsA("BasePart") then
            d.Anchored = false
            d.CanCollide = false
            d.Massless = true
        end
    end
    if container:IsA("BasePart") then
        container.Anchored = false
        container.CanCollide = false
        container.Massless = true
    end
end
 
local function buildBazookaTool()
    local template = getBazookaTemplate()
    if template then
        local clone = template:Clone()
        sanitizeCatalogParts(clone)
        
        local existingTool = clone:IsA("Tool") and clone or clone:FindFirstChildWhichIsA("Tool", true)
        if existingTool then
            existingTool.Name = "Basoka"
            existingTool.ToolTip = ITEM_SPECS.Basoka.tip
            existingTool.CanBeDropped = false
            existingTool.RequiresHandle = true
            existingTool.Parent = nil
            local handle = existingTool:FindFirstChild("Handle") or existingTool:FindFirstChildWhichIsA("BasePart", true)
            if handle then
                handle.Name = "Handle"
                handle.Parent = existingTool
                for _, p in ipairs(existingTool:GetDescendants()) do
                    if p:IsA("BasePart") and p ~= handle then
                        weldPart(handle, p)
                    end
                end
                if existingTool ~= clone then
                    clone:Destroy()
                end
                return existingTool
            end
        end
        
        local firstPart = clone:IsA("BasePart") and clone
        or clone:FindFirstChild("Handle", true)
        or clone:FindFirstChildWhichIsA("BasePart", true)
        if firstPart then
            local tool = Instance.new("Tool")
            tool.Name = "Basoka"
            tool.ToolTip = ITEM_SPECS.Basoka.tip
            tool.CanBeDropped = false
            tool.RequiresHandle = true
            tool.GripPos = Vector3.new(0, -0.2, 0.7)
            
            firstPart.Name = "Handle"
            firstPart.Parent = tool
            if not clone:IsA("BasePart") then
                for _, child in ipairs(clone:GetChildren()) do
                    child.Parent = tool
                end
                clone:Destroy()
            end
            for _, p in ipairs(tool:GetDescendants()) do
                if p:IsA("BasePart") and p ~= firstPart then
                    weldPart(firstPart, p)
                end
            end
            return tool
        end
        clone:Destroy()
    end
    
    -- Model cadangan terperinci jika InsertService dibatasi izin Creator
    local tool = Instance.new("Tool")
    tool.Name = "Basoka"
    tool.ToolTip = ITEM_SPECS.Basoka.tip
    tool.CanBeDropped = false
    tool.RequiresHandle = true
    tool.GripPos = Vector3.new(0, -0.25, 0.9)
    
    local handle = makePart(Vector3.new(0.68, 0.68, 3.8), Color3.fromRGB(54, 78, 58), Enum.Material.Metal, Enum.PartType.Cylinder)
    handle.Name = "Handle"
    handle.CFrame = CFrame.Angles(0, math.pi / 2, 0)
    handle.Parent = tool
    
    local muzzle = makePart(Vector3.new(0.45, 0.9, 0.9), Color3.fromRGB(220, 110, 35), Enum.Material.Metal, Enum.PartType.Cylinder)
    muzzle.CFrame = handle.CFrame * CFrame.new(1.9, 0, 0)
    muzzle.Parent = tool
    weldPart(handle, muzzle)
    
    local sight = makePart(Vector3.new(0.18, 0.34, 0.55), Color3.fromRGB(28, 32, 38), Enum.Material.Metal)
    sight.CFrame = CFrame.new(0.45, 0.48, -0.3)
    sight.Parent = tool
    weldPart(handle, sight)
    
    return tool
end
 
local function buildToolVisual(name)
    if name == "Basoka" then
        return buildBazookaTool()
    end
    
    local tool = Instance.new("Tool")
    tool.Name = name
    tool.ToolTip = ITEM_SPECS[name].tip
    tool.CanBeDropped = false
    tool.RequiresHandle = true
    
    local handle = makePart(Vector3.new(0.8, 0.8, 0.8), Color3.fromRGB(70, 75, 85), Enum.Material.Metal)
    handle.Name = "Handle"
    handle.Parent = tool
    
    if name == "Panci" then
        handle.Size = Vector3.new(0.28, 0.25, 1.4)
        handle.Color = Color3.fromRGB(90, 62, 42)
        tool.GripPos = Vector3.new(0, 0, 0.5)
        local pan = makePart(Vector3.new(0.3, 1.9, 1.9), Color3.fromRGB(36, 38, 44), Enum.Material.Metal, Enum.PartType.Cylinder)
        pan.CFrame = handle.CFrame * CFrame.new(0, 0, -1.45) * CFrame.Angles(0, 0, math.pi / 2)
        pan.Parent = tool
        weldPart(handle, pan)
    elseif name == "SarungTinju" then
        handle.Size = Vector3.new(1.15, 1.15, 1.35)
        handle.Color = Color3.fromRGB(205, 36, 36)
        handle.Shape = Enum.PartType.Ball
        handle.Material = Enum.Material.Leather
    elseif name == "Balon" then
        handle.Size = Vector3.new(0.25, 0.9, 0.25)
        handle.Color = Color3.fromRGB(230, 230, 235)
        local orb = makePart(Vector3.new(1.3, 1.5, 1.3), Color3.fromRGB(236, 72, 153), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
        orb.CFrame = handle.CFrame * CFrame.new(0, 1.35, 0)
        orb.Parent = tool
        weldPart(handle, orb)
    end
    
    return tool
end
 
-- Memberikan tool ke pemain dengan proteksi anti-duplikat
local function givePrankTool(player, itemName)
    if not ITEM_SPECS[itemName] then
        return false
    end
    local bp = player:FindFirstChild("Backpack") or player:WaitForChild("Backpack", 10)
    if not bp then
        return false
    end
    if bp:FindFirstChild(itemName) or (player.Character and player.Character:FindFirstChild(itemName)) then
        return false -- sudah ada, jangan duplikat!
    end
    local t = buildToolVisual(itemName)
    t.Parent = bp
    return true
end
_G.DanauGivePrankTool = givePrankTool
 
local function removeLegacyKarung(player)
    for _, container in ipairs({player:FindFirstChild("Backpack"), player.Character}) do
        if container then
            local oldKarung = container:FindFirstChild("Karung")
            if oldKarung and oldKarung:IsA("Tool") then
                oldKarung:Destroy()
            end
        end
    end
end
 
local function syncPlayerSavedItems(player)
    removeLegacyKarung(player)
    local d = DatabaseModule.Get(player.UserId) or DatabaseModule.LoadPlayer(player)
    if not d or type(d.items) ~= "table" then
        return
    end
    for _, itemName in ipairs(d.items) do
        if ITEM_SPECS[itemName] then
            givePrankTool(player, itemName)
        end
    end
end
 
-- ===== PEMBANTU EFEK JAHIL =====
local prankToken = setmetatable({}, {__mode = "k"}) -- [char] = number untuk membatalkan reset lama jika terkena lagi
local panciDescConn = setmetatable({}, {__mode = "k"})
local panciVoiceRestore = setmetatable({}, {__mode = "k"})
 
local function isPlayingPiano(targetPlayer)
    local char = targetPlayer and targetPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    local seat = hum and hum.SeatPart
    return seat ~= nil and seat.Name == "BangkuPiano"
end
 
local function isImmune(targetPlayer)
    if not targetPlayer then
        return true
    end
    if targetPlayer:GetAttribute("IsGodMode") == true then
        return true
    end
    if isPlayingPiano(targetPlayer) then
        return true
    end
    local char = targetPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    return not char or not hum or hum.Health <= 0
end
 
local function ejectFromSeat(char)
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not hum then
        return
    end
    local seat = hum.SeatPart
    if seat and seat.Name ~= "BangkuPiano" then
        local weld = seat:FindFirstChild("SeatWeld")
        if weld then
            weld:Destroy()
        end
        hum.Sit = false
        local root = char:FindFirstChild("HumanoidRootPart")
        if root then
            root.CFrame = root.CFrame + Vector3.new(0, 2.4, 0)
        end
    end
end
 
local function clearVoicePitch(char)
    if panciDescConn[char] then
        panciDescConn[char]:Disconnect()
        panciDescConn[char] = nil
    end
    local restores = panciVoiceRestore[char]
    if restores then
        for _, entry in ipairs(restores) do
            pcall(function()
                if entry.wire and entry.wire.Parent and entry.origTarget and entry.origTarget.Parent then
                    entry.wire.TargetInstance = entry.origTarget
                end
                if entry.shifter and entry.shifter.Parent then
                    entry.shifter:Destroy()
                end
            end)
        end
        panciVoiceRestore[char] = nil
    end
end
 
local function attachSoundPitch(soundObj)
    if not soundObj or not soundObj:IsA("Sound") then
        return
    end
    if soundObj:FindFirstChild("SuaraCemprengPanci") then
        return
    end
    local ps = Instance.new("PitchShiftSoundEffect")
    ps.Name = "SuaraCemprengPanci"
    ps.Octave = 1.72
    ps.Parent = soundObj
end
 
local function applyVoicePitch(targetPlayer, char)
    clearVoicePitch(char)
    for _, desc in ipairs(char:GetDescendants()) do
        if desc:IsA("Sound") then
            attachSoundPitch(desc)
        end
    end
    panciDescConn[char] = char.DescendantAdded:Connect(function(desc)
        if char:GetAttribute("PrankState") == "Panci" and desc:IsA("Sound") then
            attachSoundPitch(desc)
        end
    end)
 
    -- Dukungan Roblox Spatial Voice Chat Audio API (AudioDeviceInput -> AudioPitchShifter -> AudioEmitter)
    pcall(function()
        local restores = {}
        local searchRoots = {targetPlayer, char}
        for _, container in ipairs(searchRoots) do
            if container then
                for _, obj in ipairs(container:GetDescendants()) do
                    if obj:IsA("Wire") and obj.SourceInstance and obj.TargetInstance then
                        local isVoiceWire = obj.SourceInstance:IsA("AudioDeviceInput")
                        or (obj.TargetInstance:IsA("AudioEmitter") and obj.TargetInstance:IsDescendantOf(char))
                        if isVoiceWire and not obj.TargetInstance:IsA("AudioPitchShifter") then
                            local origTarget = obj.TargetInstance
                            local shifter = Instance.new("AudioPitchShifter")
                            shifter.Name = "SuaraCemprengPanciVoice"
                            shifter.Pitch = 1.65
                            shifter.Parent = char
 
                            local outWire = Instance.new("Wire")
                            outWire.SourceInstance = shifter
                            outWire.TargetInstance = origTarget
                            outWire.Parent = shifter
 
                            obj.TargetInstance = shifter
                            table.insert(restores, {wire = obj, origTarget = origTarget, shifter = shifter})
                        end
                    end
                end
            end
        end
        if #restores > 0 then
            panciVoiceRestore[char] = restores
        end
    end)
end
 
local function clearPrankVisuals(char)
    clearVoicePitch(char)
    for _, obj in ipairs(char:GetChildren()) do
        if obj.Name == "EfekBalon" or obj.Name == "AsapGosong" or obj.Name == "BintangPusing" or obj.Name == "SuaraCemprengPanciVoice" then
            obj:Destroy()
        end
    end
    for _, d in ipairs(char:GetDescendants()) do
        if d.Name == "AsapGosong" or d.Name == "SuaraCemprengPanciVoice" then
            d:Destroy()
        elseif d:IsA("BasePart") then
            local origCol = d:GetAttribute("OrigPrankColor")
            if typeof(origCol) == "Color3" then
                d.Color = origCol
                d:SetAttribute("OrigPrankColor", nil)
            end
        elseif d:IsA("PitchShiftSoundEffect") and d.Name == "SuaraCemprengPanci" then
            d:Destroy()
        end
    end
    local root = char:FindFirstChild("HumanoidRootPart")
    if root then
        for _, c in ipairs(root:GetChildren()) do
            if c.Name == "BalonLiftLV" or c.Name == "BalonLiftAtt" then
                c:Destroy()
            end
        end
    end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if hum then
        local origDepth = hum:GetAttribute("OrigBodyDepthScale")
        if typeof(origDepth) == "number" then
            local bds = hum:FindFirstChild("BodyDepthScale")
            if bds and bds:IsA("NumberValue") then
                bds.Value = origDepth
            end
            hum:SetAttribute("OrigBodyDepthScale", nil)
        end
        if char:GetAttribute("Terbang") ~= true then
            hum.PlatformStand = false
        end
    end
end
 
local function watchCharacterPianoProtection(player, char)
    local hum = char:WaitForChild("Humanoid", 10)
    if not hum then
        return
    end
    local function checkSeat()
        if isPlayingPiano(player) then
            local cur = char:GetAttribute("PrankState")
            if cur and cur ~= "" then
                prankToken[char] = (prankToken[char] or 0) + 1
                clearPrankVisuals(char)
                char:SetAttribute("PrankState", "")
                char:SetAttribute("PrankStart", 0)
                char:SetAttribute("PrankUntil", 0)
            end
        end
    end
    hum:GetPropertyChangedSignal("SeatPart"):Connect(checkSeat)
    checkSeat()
end
 
local function hookPlayer(player)
    player.CharacterAdded:Connect(function(char)
        task.spawn(watchCharacterPianoProtection, player, char)
        task.wait(0.8)
        if player.Parent then
            syncPlayerSavedItems(player)
        end
    end)
    if player.Character then
        task.spawn(watchCharacterPianoProtection, player, player.Character)
        task.spawn(syncPlayerSavedItems, player)
    end
end
 
Players.PlayerAdded:Connect(hookPlayer)
for _, p in ipairs(Players:GetPlayers()) do
    task.spawn(hookPlayer, p)
end
 
-- Efek gosong rapi dengan ParticleEmitter tipis (BUKAN Smoke hitam raksasa yang menutupi kamera!)
local function applyCharredVisual(char)
    for _, d in ipairs(char:GetDescendants()) do
        if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then
            if d:GetAttribute("OrigPrankColor") == nil then
                d:SetAttribute("OrigPrankColor", d.Color)
            end
            d.Color = Color3.fromRGB(28, 24, 24)
        end
    end
    local torso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso") or char:FindFirstChild("HumanoidRootPart")
    if torso then
        local pe = Instance.new("ParticleEmitter")
        pe.Name = "AsapGosong"
        pe.Color = ColorSequence.new(Color3.fromRGB(55, 52, 52), Color3.fromRGB(35, 35, 38))
        pe.Size = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.35),
        NumberSequenceKeypoint.new(1, 1.05),
        })
        pe.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.62),
        NumberSequenceKeypoint.new(1, 1),
        })
        pe.Speed = NumberRange.new(1.2, 3.0)
        pe.SpreadAngle = Vector2.new(25, 25)
        pe.Rate = 8
        pe.Lifetime = NumberRange.new(0.45, 0.9)
        pe.Parent = torso
    end
end
 
local function setPrankState(targetPlayer, stateName, durationSec, applyFn, fxExtra)
    if isImmune(targetPlayer) then
        return false
    end
    local char = targetPlayer.Character
    if not char then
        return false
    end
    clearPrankVisuals(char)
    local tok = (prankToken[char] or 0) + 1
    prankToken[char] = tok
    
    local now = workspace:GetServerTimeNow()
    char:SetAttribute("PrankState", stateName)
    char:SetAttribute("PrankStart", now)
    char:SetAttribute("PrankUntil", now + durationSec)
    
    if applyFn then
        applyFn(char)
    end
    
    local payload = {
    targetUserId = targetPlayer.UserId,
    state = stateName,
    duration = durationSec,
    }
    if type(fxExtra) == "table" then
        for k, v in pairs(fxExtra) do
            payload[k] = v
        end
    end
    prankEvent:FireAllClients("VictimFX", payload)
    
    task.delay(durationSec, function()
        if prankToken[char] == tok and char.Parent then
            clearPrankVisuals(char)
            char:SetAttribute("PrankState", "")
            char:SetAttribute("PrankStart", 0)
            char:SetAttribute("PrankUntil", 0)
        end
    end)
    return true
end
 
-- ===== PANTAU API UNGGUN (TitikApi) -> GOSONG HANYA 20 DETIK =====
task.spawn(function()
    local cachedFirePart = nil
    while true do
        task.wait(0.25)
        if not cachedFirePart or not cachedFirePart.Parent then
            cachedFirePart = workspace:FindFirstChild("TitikApi", true)
        end
        if cachedFirePart then
            local firePos = cachedFirePart.Position
            local now = workspace:GetServerTimeNow()
            for _, p in ipairs(Players:GetPlayers()) do
                if not isImmune(p) then
                    local char = p.Character
                    local root = char and char:FindFirstChild("HumanoidRootPart")
                    if root then
                        local horiz = Vector2.new(root.Position.X - firePos.X, root.Position.Z - firePos.Z).Magnitude
                        local vert = math.abs(root.Position.Y - firePos.Y)
                        if horiz <= 3.5 and vert <= 4.8 then
                            local curState = char:GetAttribute("PrankState")
                            local curUntil = tonumber(char:GetAttribute("PrankUntil") or 0) or 0
                            -- Jangan timpa gosong Basoka (60s) dengan gosong api unggun (20s)
                            if curState == "Basoka" and curUntil > now + 20 then
                                continue
                            end
                            -- Refresh gosong api unggun 20 detik (jeda agar tidak berkedip tiap 0.25s)
                            if curState ~= "GosongApi" or (curUntil - now) < 16 then
                                setPrankState(p, "GosongApi", 20, function(c)
                                    ejectFromSeat(c)
                                    applyCharredVisual(c)
                                    local hum = c:FindFirstChildOfClass("Humanoid")
                                    if hum then
                                        hum.Jump = true
                                    end
                                end)
                            end
                        end
                    end
                end
            end
        end
    end
end)
 
-- ===== MODEL AMUNISI RUDAL 3D + EKOR CAHAYA (TRAIL) UNTUK BASOKA =====
local function buildMissileModel(origin, initialDir)
    local model = Instance.new("Model")
    model.Name = "RudalBasoka"
    
    local core = Instance.new("Part")
    core.Name = "Core"
    core.Size = Vector3.new(0.5, 0.5, 2.2)
    core.Transparency = 1
    core.Anchored = true
    core.CanCollide = false
    core.CanTouch = false
    core.CanQuery = false
    core.CFrame = CFrame.lookAt(origin, origin + initialDir)
    core.Parent = model
    model.PrimaryPart = core
    
    local visualParts = {}
    local function addPart(size, color, mat, shape, localCF)
        local p = makePart(size, color, mat, shape)
        p.CanTouch = false
        p.CanQuery = false
        p.CFrame = core.CFrame * localCF
        p.Parent = model
        weldPart(core, p)
        table.insert(visualParts, p)
        return p
    end
    
    -- Badan rudal silinder metalik mengarah ke -Z
    addPart(
    Vector3.new(1.55, 0.52, 0.52),
    Color3.fromRGB(58, 66, 78),
    Enum.Material.Metal,
    Enum.PartType.Cylinder,
    CFrame.new(0, 0, 0.05) * CFrame.Angles(0, math.pi / 2, 0)
    )
    -- Cincin aksen kuning-oranye
    addPart(
    Vector3.new(0.24, 0.56, 0.56),
    Color3.fromRGB(245, 158, 11),
    Enum.Material.Metal,
    Enum.PartType.Cylinder,
    CFrame.new(0, 0, -0.35) * CFrame.Angles(0, math.pi / 2, 0)
    )
    -- Hulu ledak runcing bertingkat + ujung neon panas di depan (-Z)
    addPart(
    Vector3.new(0.45, 0.36, 0.36),
    Color3.fromRGB(220, 48, 38),
    Enum.Material.Metal,
    Enum.PartType.Cylinder,
    CFrame.new(0, 0, -0.85) * CFrame.Angles(0, math.pi / 2, 0)
    )
    addPart(
    Vector3.new(0.28, 0.22, 0.22),
    Color3.fromRGB(255, 130, 40),
    Enum.Material.Neon,
    Enum.PartType.Ball,
    CFrame.new(0, 0, -1.06)
    )
    -- 4 Sirip penstabil di bagian ekor (+Z)
    addPart(Vector3.new(0.06, 0.92, 0.44), Color3.fromRGB(185, 38, 38), Enum.Material.Metal, Enum.PartType.Block, CFrame.new(0, 0, 0.68))
    addPart(Vector3.new(0.92, 0.06, 0.44), Color3.fromRGB(185, 38, 38), Enum.Material.Metal, Enum.PartType.Block, CFrame.new(0, 0, 0.68))
    -- Nosel roket & inti cahaya pendorong di belakang
    addPart(
    Vector3.new(0.3, 0.4, 0.4),
    Color3.fromRGB(36, 38, 44),
    Enum.Material.Metal,
    Enum.PartType.Cylinder,
    CFrame.new(0, 0, 0.92) * CFrame.Angles(0, math.pi / 2, 0)
    )
    local exhaust = addPart(
    Vector3.new(0.28, 0.28, 0.28),
    Color3.fromRGB(255, 240, 165),
    Enum.Material.Neon,
    Enum.PartType.Ball,
    CFrame.new(0, 0, 1.06)
    )
    
    local glow = Instance.new("PointLight")
    glow.Color = Color3.fromRGB(255, 180, 80)
    glow.Range = 16
    glow.Brightness = 2.4
    glow.Parent = exhaust
    
    -- Ekor Cahaya (Trail silang vertikal + horizontal agar tampak bercahaya dari segala sudut, tanpa kabut!)
    local function attachTrailRibbon(offsetA, offsetB)
        local a0 = Instance.new("Attachment")
        a0.Position = offsetA
        a0.Parent = core
        local a1 = Instance.new("Attachment")
        a1.Position = offsetB
        a1.Parent = core
        
        local tr = Instance.new("Trail")
        tr.Attachment0 = a0
        tr.Attachment1 = a1
        tr.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 252, 225)),
        ColorSequenceKeypoint.new(0.35, Color3.fromRGB(255, 185, 65)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 80, 20)),
        })
        tr.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0),
        NumberSequenceKeypoint.new(0.55, 0.2),
        NumberSequenceKeypoint.new(1, 1),
        })
        tr.WidthScale = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 1.15),
        NumberSequenceKeypoint.new(1, 0),
        })
        tr.LightEmission = 1
        tr.LightInfluence = 0
        tr.Lifetime = 0.85
        tr.MinLength = 0.05
        tr.Parent = core
    end
    
    attachTrailRibbon(Vector3.new(0, 0.24, 1.08), Vector3.new(0, -0.24, 1.08))
    attachTrailRibbon(Vector3.new(0.24, 0, 1.08), Vector3.new(-0.24, 0, 1.08))
    
    -- Percikan cahaya halus (bukan kabut asap)
    local sparks = Instance.new("ParticleEmitter")
    sparks.Color = ColorSequence.new(Color3.fromRGB(255, 235, 140), Color3.fromRGB(255, 120, 40))
    sparks.Size = NumberSequence.new(0.22, 0)
    sparks.LightEmission = 1
    sparks.Speed = NumberRange.new(2, 6)
    sparks.SpreadAngle = Vector2.new(25, 25)
    sparks.Rate = 45
    sparks.Lifetime = NumberRange.new(0.25, 0.5)
    sparks.Parent = exhaust
    
    model.Parent = workspace
    return model, core, visualParts, sparks, glow
end
 
-- ===== 1. BASOKA (Roket auto-target makin lama makin cepat + terpental & gosong 60 detik) =====
local function spawnBazookaRocket(shooter, origin, initialDir, lockedPlayer)
    local missile, core, visualParts, sparks, glow = buildMissileModel(origin, initialDir)
    
    local rayParams = RaycastParams.new()
    rayParams.FilterType = Enum.RaycastFilterType.Exclude
    rayParams.FilterDescendantsInstances = shooter.Character and {shooter.Character, missile} or {missile}
    
    local startClock = os.clock()
    local pos = origin
    local dir = initialDir.Magnitude > 0.01 and initialDir.Unit or Vector3.new(0, 0, -1)
    local exploded = false
    
    local function explode(hitPos, directTargetPlayer)
        if exploded then
            return
        end
        exploded = true
        for _, vp in ipairs(visualParts) do
            vp.Transparency = 1
        end
        sparks.Enabled = false
        glow.Enabled = false
        Debris:AddItem(missile, 0.9) -- Tahan sebentar agar ekor cahaya pudar halus
        
        local exp = Instance.new("Explosion")
        exp.Position = hitPos
        exp.BlastRadius = 11
        exp.BlastPressure = 0 -- kendali terpental kita atur rapi agar karakter tidak hancur mati
        exp.DestroyJointRadiusPercent = 0
        exp.Parent = workspace
        
        for _, p in ipairs(Players:GetPlayers()) do
            local c = p.Character
            local r = c and c:FindFirstChild("HumanoidRootPart")
            if r and not isImmune(p) then
                local dist = (r.Position - hitPos).Magnitude
                if p == directTargetPlayer or dist <= 13 then
                    local away = (r.Position - hitPos)
                    away = away.Magnitude > 0.1 and away.Unit or Vector3.new(0, 1, 0)
                    local kb = Vector3.new(away.X * 72, 68, away.Z * 72)
                    local ang = Vector3.new(8, 12, 6)
                    setPrankState(p, "Basoka", 60, function(char)
                        -- Lepas kursi (kecuali piano yang sudah dilindungi isImmune) lalu gosong 60 detik
                        ejectFromSeat(char)
                        applyCharredVisual(char)
                        r.AssemblyLinearVelocity = kb
                        r.AssemblyAngularVelocity = ang
                    end, {knockback = kb, angularVelocity = ang})
                end
            end
        end
    end
    
    local conn
    conn = RunService.Heartbeat:Connect(function(dt)
        if exploded or not missile.Parent then
            if conn then
                conn:Disconnect()
            end
            return
        end
        local elapsed = os.clock() - startClock
        if elapsed > 12 then
            conn:Disconnect()
            missile:Destroy()
            return
        end
        
        -- Kecepatan mulai sedang (32 stud/d) lalu terus meningkat cepat mengejar target terbang
        local speed = math.min(340, 32 + 58 * elapsed + 14 * elapsed * elapsed)
        
        if lockedPlayer and lockedPlayer.Character then
            local targetRoot = lockedPlayer.Character:FindFirstChild("HumanoidRootPart")
            if targetRoot then
                local desired = (targetRoot.Position - pos)
                if desired.Magnitude <= math.max(5.5, speed * dt * 1.2) then
                    conn:Disconnect()
                    explode(targetRoot.Position, lockedPlayer)
                    return
                end
                dir = dir:Lerp(desired.Unit, math.clamp(dt * 12, 0, 1)).Unit
            end
        end
        
        local step = dir * speed * dt
        local hit = workspace:Raycast(pos, step, rayParams)
        if hit then
            conn:Disconnect()
            local hitPlr = nil
            local model = hit.Instance:FindFirstAncestorOfClass("Model")
            if model then
                hitPlr = Players:GetPlayerFromCharacter(model)
            end
            explode(hit.Position, hitPlr)
            return
        end
        
        pos += step
        missile:PivotTo(CFrame.lookAt(pos, pos + dir))
    end)
end
 
-- ===== PEMBANTU CARI TARGET DI DEPAN PENYERANG =====
local function findMeleeTarget(attacker, range)
    local char = attacker.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not root then
        return nil
    end
    local best, bestDist = nil, range
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= attacker and not isImmune(p) then
            local r = p.Character:FindFirstChild("HumanoidRootPart")
            if r then
                local diff = r.Position - root.Position
                local dist = diff.Magnitude
                if dist < 0.01 or (dist < bestDist and root.CFrame.LookVector:Dot(diff / dist) > 0.15) then
                    best, bestDist = p, dist
                end
            end
        end
    end
    return best
end
 
local lastFire = {}
Players.PlayerRemoving:Connect(function(p)
    lastFire[p] = nil
end)
 
prankEvent.OnServerEvent:Connect(function(player, action, data)
    local d = DatabaseModule.Get(player.UserId)
    if not d then
        return
    end
    -- Pemain yang sedang main piano atau sedang terkapar SarungTinju tidak bisa memakai item jahil
    local attackerChar = player.Character
    local attackerHum = attackerChar and attackerChar:FindFirstChildOfClass("Humanoid")
    if not attackerChar or not attackerHum or attackerHum.Health <= 0 then
        return
    end
    if isPlayingPiano(player) or attackerChar:GetAttribute("PrankState") == "SarungTinju" then
        return
    end
    if type(data) ~= "table" then
        data = {}
    end
    
    local now = os.clock()
    if lastFire[player] and now - lastFire[player] < 0.45 then
        return
    end
    lastFire[player] = now
    
    if action == "UseBasoka" then
        if not DatabaseModule.HasItem(player.UserId, "Basoka") then
            return
        end
        local root = attackerChar:FindFirstChild("HumanoidRootPart")
        if not root then
            return
        end
        local dir = root.CFrame.LookVector
        if typeof(data.direction) == "Vector3" and data.direction.Magnitude > 0.01 then
            local candidate = data.direction.Unit
            if candidate.X == candidate.X and candidate.Y == candidate.Y and candidate.Z == candidate.Z then
                dir = candidate
            end
        end
        local origin = root.Position + Vector3.new(0, 1.5, 0) + dir * 3.5
        local lockedPlr = data.targetUserId and Players:GetPlayerByUserId(tonumber(data.targetUserId)) or nil
        if lockedPlr and isImmune(lockedPlr) then
            lockedPlr = nil
        end
        spawnBazookaRocket(player, origin, dir, lockedPlr)
        
    elseif action == "UsePanci" then
        if not DatabaseModule.HasItem(player.UserId, "Panci") then
            return
        end
        local target = findMeleeTarget(player, 10)
        if target then
            setPrankState(target, "Panci", 15, function(char)
                -- Panci hanya mengubah Avatar menjadi 2D & suara cempreng; pemain tetap bisa berjalan, loncat, duduk, atau terbang!
                local hum = char:FindFirstChildOfClass("Humanoid")
                if hum and hum.RigType == Enum.HumanoidRigType.R15 then
                    local bds = hum:FindFirstChild("BodyDepthScale")
                    if bds and bds:IsA("NumberValue") then
                        if hum:GetAttribute("OrigBodyDepthScale") == nil then
                            hum:SetAttribute("OrigBodyDepthScale", bds.Value)
                        end
                        bds.Value = 0.06
                    end
                end
                applyVoicePitch(target, char)
            end)
        end
        
    elseif action == "UseSarungTinju" then
        if not DatabaseModule.HasItem(player.UserId, "SarungTinju") then
            return
        end
        local target = findMeleeTarget(player, 10)
        if target then
            local attRoot = attackerChar:FindFirstChild("HumanoidRootPart")
            local tRoot = target.Character and target.Character:FindFirstChild("HumanoidRootPart")
            local dir = attRoot and attRoot.CFrame.LookVector or Vector3.new(0, 0, -1)
            if attRoot and tRoot then
                local rawDir = tRoot.Position - attRoot.Position
                rawDir = Vector3.new(rawDir.X, 0, rawDir.Z)
                if rawDir.Magnitude > 0.1 then
                    dir = rawDir.Unit
                end
            end
            local kb = dir * 82 + Vector3.new(0, 44, 0)
            setPrankState(target, "SarungTinju", 30, function(char)
                ejectFromSeat(char)
                local hum = char:FindFirstChildOfClass("Humanoid")
                if hum then
                    hum.PlatformStand = true
                end
                local r = char:FindFirstChild("HumanoidRootPart")
                if r then
                    r.AssemblyLinearVelocity = kb
                end
            end, {knockback = kb})
        end
        
    elseif action == "UseBalon" then
        if not DatabaseModule.HasItem(player.UserId, "Balon") then
            return
        end
        local target = findMeleeTarget(player, 16)
        if target then
            setPrankState(target, "Balon", 30, function(char)
                ejectFromSeat(char)
                local root = char:FindFirstChild("HumanoidRootPart")
                local torso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso") or root
                if not root or not torso then
                    return
                end
                local model = Instance.new("Model")
                model.Name = "EfekBalon"
                model.Parent = char
                
                local colors = {
                Color3.fromRGB(236, 72, 153),
                Color3.fromRGB(56, 189, 248),
                Color3.fromRGB(250, 204, 21),
                }
                for i, offset in ipairs({Vector3.new(-1.1, 4.6, 0.2), Vector3.new(0, 5.2, -0.3), Vector3.new(1.1, 4.7, 0.2)}) do
                    local bal = makePart(Vector3.new(1.7, 2.0, 1.7), colors[i], Enum.Material.SmoothPlastic, Enum.PartType.Ball)
                    bal.CFrame = torso.CFrame * CFrame.new(offset)
                    bal.Parent = model
                    local w = Instance.new("WeldConstraint")
                    w.Part0, w.Part1, w.Parent = torso, bal, bal
                    
                    local stringPart = makePart(Vector3.new(0.06, 3.6, 0.06), Color3.fromRGB(240, 240, 240), Enum.Material.SmoothPlastic)
                    stringPart.CFrame = torso.CFrame * CFrame.new(offset * 0.5 + Vector3.new(0, 0.5, 0))
                    stringPart.Parent = model
                    local ws = Instance.new("WeldConstraint")
                    ws.Part0, ws.Part1, ws.Parent = torso, stringPart, stringPart
                end
                
                local att = Instance.new("Attachment")
                att.Name = "BalonLiftAtt"
                att.Parent = root
                local lv = Instance.new("LinearVelocity")
                lv.Name = "BalonLiftLV"
                lv.Attachment0 = att
                lv.RelativeTo = Enum.ActuatorRelativeTo.World
                local okPerAxis = pcall(function()
                    lv.ForceLimitMode = Enum.ForceLimitMode.PerAxis
                    lv.MaxAxesForce = Vector3.new(0, 1e6, 0)
                end)
                if not okPerAxis then
                    lv.MaxForce = 1e6
                end
                lv.VectorVelocity = Vector3.new(0, 7.2, 0) -- naik perlahan ke atas
                lv.Parent = root
            end)
        end
    end
end)

