-- LocalScript: taruh di StarterPlayer > StarterPlayerScripts. Beri nama "LocalScript_ItemJahil".
-- Mengurus:
--  1) Titik bidik (+) & Auto-Target tahan tombol tembak untuk Basoka (PC & HP)
--  2) 5 Animasi khas tiap Item Jahil (kompatibel R6 & R15)
--  3) Layar gelap total untuk korban Karung (DisplayOrder rendah agar tombol gerak/UI lain tetap bisa ditekan!) + efek suara cempreng

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local SoundService = game:GetService("SoundService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local remotes = ReplicatedStorage:WaitForChild("DanauRemotes", 20)
local prankEvent = remotes:WaitForChild("PrankEvent")

-- ===== UI BIDIK BASOKA & TOMBOL TEMBAK =====
for _, n in ipairs({"ItemJahilGui", "KarungGelapGui"}) do
    local old = playerGui:FindFirstChild(n)
    if old then
        old:Destroy()
    end
end

local gui = Instance.new("ScreenGui")
gui.Name = "ItemJahilGui"
gui.ResetOnSpawn = false
gui.DisplayOrder = 11
gui.Parent = playerGui

-- Titik bidik tengah layar (POV Crosshair)
local reticle = Instance.new("Frame")
reticle.AnchorPoint = Vector2.new(0.5, 0.5)
reticle.Position = UDim2.new(0.5, 0, 0.5, 0)
reticle.Size = UDim2.new(0, 32, 0, 32)
reticle.BackgroundTransparency = 1
reticle.Visible = false
reticle.Parent = gui

local dot = Instance.new("Frame")
dot.AnchorPoint = Vector2.new(0.5, 0.5)
dot.Position = UDim2.new(0.5, 0, 0.5, 0)
dot.Size = UDim2.new(0, 6, 0, 6)
dot.BackgroundColor3 = Color3.fromRGB(255, 230, 120)
dot.BorderSizePixel = 0
dot.Parent = reticle
local dc = Instance.new("UICorner")
dc.CornerRadius = UDim.new(1, 0)
dc.Parent = dot

local ringStroke = Instance.new("UIStroke")
ringStroke.Thickness = 2
ringStroke.Color = Color3.fromRGB(255, 255, 255)
ringStroke.Parent = reticle
local rc = Instance.new("UICorner")
rc.CornerRadius = UDim.new(1, 0)
rc.Parent = reticle

local function makeTick(pos, size)
    local t = Instance.new("Frame")
    t.AnchorPoint = Vector2.new(0.5, 0.5)
    t.Position = pos
    t.Size = size
    t.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    t.BorderSizePixel = 0
    t.Parent = reticle
end
makeTick(UDim2.new(0.5, 0, 0, -4), UDim2.new(0, 2, 0, 8))
makeTick(UDim2.new(0.5, 0, 1, 4), UDim2.new(0, 2, 0, 8))
makeTick(UDim2.new(0, -4, 0.5, 0), UDim2.new(0, 8, 0, 2))
makeTick(UDim2.new(1, 4, 0.5, 0), UDim2.new(0, 8, 0, 2))

local lockBadge = Instance.new("TextLabel")
lockBadge.AnchorPoint = Vector2.new(0.5, 0)
lockBadge.Position = UDim2.new(0.5, 0, 0.5, 28)
lockBadge.Size = UDim2.new(0, 270, 0, 28)
lockBadge.BackgroundColor3 = Color3.fromRGB(20, 20, 26)
lockBadge.BackgroundTransparency = 0.25
lockBadge.TextColor3 = Color3.fromRGB(255, 210, 100)
lockBadge.Font = Enum.Font.GothamBlack
lockBadge.TextSize = 12
lockBadge.Text = "POV Bidik Aktif — Tahan tembak = Auto-Target"
lockBadge.Visible = false
lockBadge.Parent = gui
local lc = Instance.new("UICorner")
lc.CornerRadius = UDim.new(0, 8)
lc.Parent = lockBadge

-- Tombol tembak/pakai khusus untuk perangkat sentuh (HP) agar tahan-bidik mudah
local btnTembakHP = Instance.new("TextButton")
btnTembakHP.AnchorPoint = Vector2.new(1, 1)
btnTembakHP.Position = UDim2.new(1, -24, 1, -110)
btnTembakHP.Size = UDim2.new(0, 74, 0, 74)
btnTembakHP.BackgroundColor3 = Color3.fromRGB(220, 88, 35)
btnTembakHP.TextColor3 = Color3.new(1, 1, 1)
btnTembakHP.Font = Enum.Font.GothamBlack
btnTembakHP.TextSize = 14
btnTembakHP.Text = "TEMBAK"
btnTembakHP.Visible = false
btnTembakHP.Parent = gui
local bc = Instance.new("UICorner")
bc.CornerRadius = UDim.new(1, 0)
bc.Parent = btnTembakHP

-- ===== LAYAR GELAP KARUNG (DisplayOrder = 1 agar tombol gerak, suara, & HUD lain tetap berfungsi!) =====
local karungGui = Instance.new("ScreenGui")
karungGui.Name = "KarungGelapGui"
karungGui.ResetOnSpawn = false
karungGui.IgnoreGuiInset = true
karungGui.DisplayOrder = 1 -- Tetap DI BAWAH CoreGui & tombol kontrol!
karungGui.Enabled = false
karungGui.Parent = playerGui

local blackBlindfold = Instance.new("Frame")
blackBlindfold.Size = UDim2.new(1, 0, 1, 0)
blackBlindfold.BackgroundColor3 = Color3.new(0, 0, 0)
blackBlindfold.BackgroundTransparency = 0
blackBlindfold.Active = false -- Jangan blokir klik tombol lain
blackBlindfold.Parent = karungGui

local karungNote = Instance.new("TextLabel")
karungNote.AnchorPoint = Vector2.new(0.5, 0)
karungNote.Position = UDim2.new(0.5, 0, 0, 64)
karungNote.Size = UDim2.new(0, 340, 0, 32)
karungNote.BackgroundTransparency = 1
karungNote.TextColor3 = Color3.fromRGB(160, 145, 120)
karungNote.Font = Enum.Font.GothamBold
karungNote.TextSize = 13
karungNote.Text = "Kepalamu ditutup karung! Kamu masih bisa bergerak & bersuara..."
karungNote.Parent = blackBlindfold

-- ===== LOGIKA BIDIK POV & AUTO-TARGET BASOKA =====
local function equippedToolName()
    local char = player.Character
    if not char then
        return nil
    end
    local tool = char:FindFirstChildOfClass("Tool")
    return tool and tool.Name or nil
end

local function findBestAimTarget()
    local cam = workspace.CurrentCamera
    if not cam then
        return nil
    end
    local best, bestAngle = nil, math.rad(16) -- kerucut bidik ~16 derajat
    local camPos = cam.CFrame.Position
    local look = cam.CFrame.LookVector
    
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= player and p.Character then
            local r = p.Character:FindFirstChild("HumanoidRootPart")
            local hum = p.Character:FindFirstChildOfClass("Humanoid")
            if r and hum and hum.Health > 0 then
                local toTarget = r.Position - camPos
                if toTarget.Magnitude < 320 and toTarget.Magnitude > 1 then
                    local cosA = math.clamp(look:Dot(toTarget.Unit), -1, 1)
                    local angle = math.acos(cosA)
                    if angle < bestAngle then
                        bestAngle = angle
                        best = p
                    end
                end
            end
        end
    end
    return best
end

local holdingBasoka = false
local holdStart = 0
local lockedTarget = nil

-- Status kamera POV saat memakai Basoka
local povActive = false
local povExitToken = 0
local savedCamMode = nil
local savedMinZoom = nil
local savedMaxZoom = nil
local savedZoomDistance = 12

local function setBazookaPOV(enable)
    if enable == povActive then
        return
    end
    povActive = enable
    local cam = workspace.CurrentCamera
    if enable then
        povExitToken += 1
        savedCamMode = (player.CameraMode ~= Enum.CameraMode.LockFirstPerson) and player.CameraMode or Enum.CameraMode.Classic
        savedMinZoom = player.CameraMinZoomDistance
        savedMaxZoom = player.CameraMaxZoomDistance
        if cam then
            local dist = (cam.CFrame.Position - cam.Focus.Position).Magnitude
            savedZoomDistance = (dist > 2) and math.clamp(dist, 8, 40) or 12
        else
            savedZoomDistance = 12
        end
        player.CameraMode = Enum.CameraMode.LockFirstPerson
        player.CameraMinZoomDistance = 0.5
        player.CameraMaxZoomDistance = 0.5
        if cam then
            cam.FieldOfView = 64
        end
    else
        holdingBasoka = false
        lockedTarget = nil
        povExitToken += 1
        local token = povExitToken
        local minZ = savedMinZoom or 0.5
        local maxZ = savedMaxZoom or 128
        local restoreDist = math.clamp(savedZoomDistance or 12, math.max(minZ, 8), maxZ)
        
        player.CameraMode = savedCamMode or Enum.CameraMode.Classic
        UserInputService.MouseBehavior = Enum.MouseBehavior.Default
        if cam then
            cam.FieldOfView = 70
        end
        -- Paksa kamera langsung mundur ke jarak awal (tidak perlu zoom out manual)
        player.CameraMinZoomDistance = restoreDist
        player.CameraMaxZoomDistance = restoreDist
        task.spawn(function()
            RunService.RenderStepped:Wait()
            RunService.RenderStepped:Wait()
            if not povActive and povExitToken == token then
                player.CameraMinZoomDistance = minZ
                player.CameraMaxZoomDistance = maxZ
            end
        end)
    end
end

player.CharacterRemoving:Connect(function()
    setBazookaPOV(false)
end)

local function fireEquippedItem()
    local toolName = equippedToolName()
    if not toolName then
        return
    end
    local cam = workspace.CurrentCamera
    local dir = cam and cam.CFrame.LookVector or Vector3.new(0, 0, -1)
    
    if toolName == "Basoka" then
        prankEvent:FireServer("UseBasoka", {
        direction = dir,
        targetUserId = lockedTarget and lockedTarget.UserId or nil,
        })
    elseif toolName == "Panci" then
        prankEvent:FireServer("UsePanci", {})
    elseif toolName == "SarungTinju" then
        prankEvent:FireServer("UseSarungTinju", {})
    elseif toolName == "Karung" then
        prankEvent:FireServer("UseKarung", {})
    elseif toolName == "Balon" then
        prankEvent:FireServer("UseBalon", {})
    end
end

local function startHold()
    local toolName = equippedToolName()
    if toolName == "Basoka" then
        holdingBasoka = true
        holdStart = os.clock()
        lockedTarget = nil
    elseif toolName == "Panci" or toolName == "SarungTinju" or toolName == "Karung" or toolName == "Balon" then
        fireEquippedItem()
    end
end

local function endHold()
    if holdingBasoka then
        holdingBasoka = false
        fireEquippedItem()
        lockedTarget = nil
    end
end

UserInputService.InputBegan:Connect(function(input, processed)
    if processed then
        return
    end
    if input.UserInputType == Enum.UserInputType.MouseButton1 then
        startHold()
    end
end)
UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 then
    endHold()
    end
    end)
        
        btnTembakHP.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
                startHold()
            end
        end)
        btnTembakHP.InputEnded:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
            endHold()
            end
            end)
                
                -- ===== ANIMASI 5 ITEM JAHIL (R6 & R15) =====
                local NAMA_SENDI = {
                RootJoint = "akar", Root = "akar", Neck = "leher",
                ["Right Shoulder"] = "lenganKa", RightShoulder = "lenganKa",
                ["Left Shoulder"] = "lenganKi", LeftShoulder = "lenganKi",
                ["Right Hip"] = "kakiKa", RightHip = "kakiKa",
                ["Left Hip"] = "kakiKi", LeftHip = "kakiKi",
                }
                
                local sendiCache = setmetatable({}, {__mode = "k"})
                local function ambilSendi(char)
                    if sendiCache[char] then
                        return sendiCache[char]
                    end
                    local s = {}
                    for _, d in ipairs(char:GetDescendants()) do
                        local k = NAMA_SENDI[d.Name]
                        if k and d:IsA("Motor6D") then
                            s[k] = d
                        end
                    end
                    sendiCache[char] = s
                    return s
                end
                
                -- Efek suara ringan saat terkena item jahil
                local function playPrankSfx(targetPlayer, state)
                    local char = targetPlayer.Character
                    local root = char and char:FindFirstChild("HumanoidRootPart")
                    if not root then
                        return
                    end
                    local s = Instance.new("Sound")
                    s.Volume = 0.8
                    s.RollOffMaxDistance = 85
                    if state == "Panci" then
                        s.SoundId = "rbxassetid://9114221580" -- BONK logam
                    elseif state == "SarungTinju" then
                        s.SoundId = "rbxassetid://9114224721" -- pukulan keras
                    elseif state == "Balon" then
                        s.SoundId = "rbxassetid://9114222045" -- tiup / mengembang
                    elseif state == "Basoka" then
                        s.SoundId = "rbxassetid://9114224056"
                    else
                        return
                    end
                    s.Parent = root
                    s:Play()
                    game:GetService("Debris"):AddItem(s, 3)
                end
                
                prankEvent.OnClientEvent:Connect(function(kind, payload)
                    if kind == "VictimFX" and type(payload) == "table" then
                        local tp = Players:GetPlayerByUserId(tonumber(payload.targetUserId))
                        if tp then
                            playPrankSfx(tp, payload.state)
                        end
                    end
                end)
                
                -- Cek karung lokal untuk suara cempreng & layar gelap
                local localPitchFx = nil
                local function updateLocalKarung(active)
                    karungGui.Enabled = active
                    if active then
                        if not localPitchFx then
                            localPitchFx = Instance.new("PitchShiftSoundEffect")
                            localPitchFx.Name = "KarungCemprengLokal"
                            localPitchFx.Octave = 1.72
                            localPitchFx.Parent = SoundService
                        end
                    else
                        if localPitchFx then
                            localPitchFx:Destroy()
                            localPitchFx = nil
                        end
                    end
                end
                
                RunService.Stepped:Connect(function()
                    local myTool = equippedToolName()
                    local isBasoka = (myTool == "Basoka")
                    setBazookaPOV(isBasoka)
                    
                    reticle.Visible = isBasoka
                    lockBadge.Visible = isBasoka
                    btnTembakHP.Visible = UserInputService.TouchEnabled and (myTool == "Basoka" or myTool == "Panci" or myTool == "SarungTinju" or myTool == "Karung" or myTool == "Balon")
                    
                    if isBasoka then
                        local cam = workspace.CurrentCamera
                        if cam then
                            local targetFov = holdingBasoka and 54 or 64
                            cam.FieldOfView = cam.FieldOfView + (targetFov - cam.FieldOfView) * 0.2
                        end
                        if holdingBasoka then
                            local heldTime = os.clock() - holdStart
                            if heldTime >= 0.35 then
                                local cand = findBestAimTarget()
                                if cand then
                                    lockedTarget = cand
                                end
                            end
                            if lockedTarget then
                                ringStroke.Color = Color3.fromRGB(255, 65, 65)
                                dot.BackgroundColor3 = Color3.fromRGB(255, 65, 65)
                                lockBadge.Text = "🎯 AUTO-TARGET TERKUNCI: " .. lockedTarget.DisplayName
                                lockBadge.TextColor3 = Color3.fromRGB(255, 110, 110)
                            else
                                ringStroke.Color = Color3.fromRGB(255, 195, 60)
                                lockBadge.Text = "Mencari target di titik bidik..."
                                lockBadge.TextColor3 = Color3.fromRGB(255, 225, 140)
                            end
                        else
                            ringStroke.Color = Color3.new(1, 1, 1)
                            dot.BackgroundColor3 = Color3.fromRGB(255, 230, 120)
                            lockBadge.Text = "POV Bidik • Tahan tembak = Auto-Target"
                            lockBadge.TextColor3 = Color3.fromRGB(220, 230, 245)
                        end
                    end
                    
                    -- Animasi karakter korban 5 item jahil
                    local t = os.clock()
                    local localChar = player.Character
                    local localKarung = localChar and localChar:GetAttribute("PrankState") == "Karung"
                    updateLocalKarung(localKarung == true)
                    
                    for _, p in ipairs(Players:GetPlayers()) do
                        local char = p.Character
                        if char then
                            local state = char:GetAttribute("PrankState")
                            local s = ambilSendi(char)
                            
                            if state == "Basoka" then
                                -- 1) Animasi terpental berputar di udara selama efek ledakan
                                if s.akar then
                                    s.akar.Transform = CFrame.Angles(t * 7, t * 5, t * 4)
                                end
                                if s.lenganKa then s.lenganKa.Transform = CFrame.Angles(0, 0, 2.2) end
                                if s.lenganKi then s.lenganKi.Transform = CFrame.Angles(0, 0, -2.2) end
                                
                            elseif state == "Panci" then
                                -- 2) Animasi karakter menjadi gepeng di tanah
                                if s.akar then
                                    s.akar.Transform = CFrame.new(0, -1.8, 0) * CFrame.Angles(-math.pi / 2, 0, math.sin(t * 14) * 0.15)
                                end
                                for _, d in ipairs(char:GetDescendants()) do
                                    if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then
                                        if d:GetAttribute("OrigSize") == nil then
                                            d:SetAttribute("OrigSize", d.Size)
                                            d.Size = Vector3.new(d.Size.X * 1.45, math.max(0.25, d.Size.Y * 0.22), d.Size.Z * 1.45)
                                        end
                                    end
                                end
                                
                            elseif state == "SarungTinju" then
                                -- 3) Animasi terpental lalu terkapar rata di tanah selama 30 detik
                                if s.akar then
                                    s.akar.Transform = CFrame.new(0, -2.0, 0) * CFrame.Angles(-math.pi / 2, 0, 0.25)
                                end
                                if s.lenganKa then s.lenganKa.Transform = CFrame.Angles(0.3, 0, 1.3) end
                                if s.lenganKi then s.lenganKi.Transform = CFrame.Angles(-0.2, 0, -1.4) end
                                if s.kakiKa then s.kakiKa.Transform = CFrame.Angles(0, 0, 0.22) end
                                if s.kakiKi then s.kakiKi.Transform = CFrame.Angles(0, 0, -0.25) end
                                
                            elseif state == "Karung" then
                                -- 4) Animasi panik meraba-raba karung di kepala sambil berjalan
                                if s.leher then s.leher.Transform = CFrame.Angles(math.sin(t * 9) * 0.25, math.cos(t * 6) * 0.35, 0) end
                                if s.lenganKa then s.lenganKa.Transform = CFrame.Angles(2.3 + math.sin(t * 11) * 0.3, 0, -0.4) end
                                if s.lenganKi then s.lenganKi.Transform = CFrame.Angles(2.3 + math.cos(t * 11) * 0.3, 0, 0.4) end
                                
                            elseif state == "Balon" then
                                -- 5) Animasi melayang merengek ingin turun (kaki mengayuh panik, tangan melambai, kepala menunduk)
                                if s.akar then
                                    s.akar.Transform = CFrame.Angles(0.15 + math.sin(t * 5) * 0.1, 0, math.sin(t * 3.5) * 0.18)
                                end
                                if s.leher then s.leher.Transform = CFrame.Angles(-0.55, math.sin(t * 7) * 0.3, 0) end
                                if s.lenganKa then s.lenganKa.Transform = CFrame.Angles(2.4, 0, 0.45 + math.sin(t * 14) * 0.5) end
                                if s.lenganKi then s.lenganKi.Transform = CFrame.Angles(2.4, 0, -0.45 - math.sin(t * 14) * 0.5) end
                                if s.kakiKa then s.kakiKa.Transform = CFrame.Angles(math.sin(t * 15) * 0.7, 0, 0.1) end
                                if s.kakiKi then s.kakiKi.Transform = CFrame.Angles(-math.sin(t * 15) * 0.7, 0, -0.1) end
                                
                            else
                                -- Pulihkan ukuran tubuh jika baru selesai efek Panci
                                for _, d in ipairs(char:GetDescendants()) do
                                    if d:IsA("BasePart") then
                                        local orig = d:GetAttribute("OrigSize")
                                        if typeof(orig) == "Vector3" then
                                            d.Size = orig
                                            d:SetAttribute("OrigSize", nil)
                                        end
                                    end
                                end
                            end
                        end
                    end
                end)
