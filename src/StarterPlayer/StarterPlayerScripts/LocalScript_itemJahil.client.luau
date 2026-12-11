-- LocalScript: taruh di StarterPlayer > StarterPlayerScripts. Beri nama "LocalScript_ItemJahil".
-- Mengurus:
--  1) Titik bidik (+) & Auto-Target tahan tombol tembak untuk Basoka (PC & HP)
--  2) 4 Animasi khas Item Jahil (kompatibel R6 & R15), termasuk Panci 2D (tetap bisa berjalan & bersuara cempreng)
--  3) Sinkronisasi knockback client-owner & perlindungan pemain yang sedang bermain piano
 
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local SoundService = game:GetService("SoundService")
 
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
 
local remotes = ReplicatedStorage:WaitForChild("DanauRemotes", 20)
local prankEvent = remotes:WaitForChild("PrankEvent")
 
-- Bersihkan GUI lama (termasuk KarungGelapGui yang sudah dihapus)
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
 
-- ===== LOGIKA BIDIK POV & AUTO-TARGET BASOKA =====
local function equippedToolName()
    local char = player.Character
    if not char then
        return nil
    end
    local tool = char:FindFirstChildOfClass("Tool")
    return tool and tool.Name or nil
end
 
local function isPlayingPiano(targetPlayer)
    local char = targetPlayer and targetPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    local seat = hum and hum.SeatPart
    return seat ~= nil and seat.Name == "BangkuPiano"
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
        if p ~= player and p.Character and p:GetAttribute("IsGodMode") ~= true and not isPlayingPiano(p) then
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
local zoomDipaksa = false -- true selama zoom sementara dipaksa saat keluar POV
 
-- ===== VIEWMODEL BASOKA (POV) =====
-- Di mode POV, basoka asli milik karakter ikut posisi badan sehingga tampak miring / menyamping saat kamera menoleh.
-- Solusi: salinan basoka (plus tangan) ditempel ke KAMERA, selalu di kanan-bawah layar dan laras lurus ke depan.
-- Basoka asli dan lengan avatar disembunyikan hanya untuk pemain sendiri selama mode POV.
local VM_OFFSET = CFrame.new(1.5, -1.2, -3.3) -- kanan, bawah, depan kamera (stud)
local VM_ROT = CFrame.Angles(0, math.rad(-2.5), 0) -- laras sedikit condong ke titik bidik
local VM_TANGAN = true -- tampilkan tangan di viewmodel
local NAMA_LENGAN = {
    "RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperArm", "LeftLowerArm", "LeftHand", "Right Arm", "Left Arm",
}
local BUANG_ANAK = {
    "JointInstance", "WeldConstraint", "LuaSourceContainer", "Constraint", "ParticleEmitter", "Fire", "Smoke",
    "Sparkles", "Trail", "Beam", "Light", "Sound", "ForceField",
}

local vm = nil -- {model, bagian = {{part, rel}}, tangan = {...}, tool, lengan = {...}}
local vmRecoil, vmBob = 0, 0
local vmSwayYaw, vmSwayPitch = 0, 0
local vmCamAsal = nil

local function bersihkanSalinan(part)
    for _, c in ipairs(part:GetChildren()) do
        local buang = false
        for _, kelas in ipairs(BUANG_ANAK) do
            if c:IsA(kelas) then
                buang = true
                break
            end
        end
        if buang then
            c:Destroy()
        end
    end
    part.Anchored = true
    part.CanCollide = false
    part.CanTouch = false
    part.CanQuery = false
    part.Massless = true
    part.CastShadow = false
    part.LocalTransparencyModifier = 0
end

local function blokTangan(model, ukuran, warna)
    local b = Instance.new("Part")
    b.Name = "TanganVM"
    b.Size = ukuran
    b.Color = warna
    b.Material = Enum.Material.SmoothPlastic
    b.TopSurface = Enum.SurfaceType.Smooth
    b.BottomSurface = Enum.SurfaceType.Smooth
    b.Anchored, b.CanCollide, b.CanTouch, b.CanQuery, b.CastShadow, b.Massless = true, false, false, false, false, true
    b.Parent = model
    return b
end

local function sembunyiAsli(aktif)
    if not vm then
        return
    end
    local nilai = aktif and 1 or 0
    for _, d in ipairs(vm.tool:GetDescendants()) do
        if d:IsA("BasePart") then
            d.LocalTransparencyModifier = nilai
        end
    end
    local char = player.Character
    if char then
        for _, nama in ipairs(NAMA_LENGAN) do
            local l = char:FindFirstChild(nama)
            if l and l:IsA("BasePart") then
                l.LocalTransparencyModifier = nilai
                for _, anak in ipairs(l:GetDescendants()) do
                    if anak:IsA("BasePart") then
                        anak.LocalTransparencyModifier = nilai
                    end
                end
            end
        end
    end
end

local function hancurkanViewmodel()
    pcall(function()
        RunService:UnbindFromRenderStep("BasokaViewmodel")
    end)
    if vm then
        sembunyiAsli(false)
        vm.model:Destroy()
        vm = nil
    end
    vmCamAsal = nil
end

local function perbaruiViewmodel(dt)
    local cam = workspace.CurrentCamera
    if not (vm and cam) then
        return
    end
    if not (vm.tool and vm.tool.Parent) then
        return
    end
    sembunyiAsli(true)

    local char = player.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    local v = root and root.AssemblyLinearVelocity or Vector3.zero
    local laju = Vector3.new(v.X, 0, v.Z).Magnitude
    local amp = math.clamp(laju / 16, 0, 1)
    vmBob += dt * (3 + laju * 0.45)
    local bobX = math.sin(vmBob) * 0.05 * amp
    local bobY = -math.abs(math.cos(vmBob)) * 0.06 * amp + math.sin(os.clock() * 1.4) * 0.012

    -- ayunan: basoka sedikit tertinggal saat kamera menoleh, lalu kembali ke tengah
    local cf = cam.CFrame
    if vmCamAsal then
        local rel = vmCamAsal:ToObjectSpace(cf)
        local rx, ry = rel:ToEulerAnglesYXZ()
        vmSwayYaw = math.clamp((vmSwayYaw - ry * 0.9) * math.exp(-dt * 7), -0.12, 0.12)
        vmSwayPitch = math.clamp((vmSwayPitch - rx * 0.9) * math.exp(-dt * 7), -0.1, 0.1)
    end
    vmCamAsal = cf
    vmRecoil *= math.exp(-dt * 9)

    local dasar = cf * CFrame.Angles(vmSwayPitch, vmSwayYaw, 0) * CFrame.new(bobX, bobY, 0)
    local senjata = dasar * VM_OFFSET * VM_ROT * CFrame.new(0, 0, vmRecoil * 0.55) * CFrame.Angles(vmRecoil * 0.12, 0, 0)
    for _, b in ipairs(vm.bagian) do
        b.part.CFrame = senjata * b.rel
    end
    for _, t in ipairs(vm.tangan) do
        t.part.CFrame = senjata * t.rel
    end
end

local function bangunViewmodel()
    hancurkanViewmodel()
    local char = player.Character
    local cam = workspace.CurrentCamera
    local tool = char and char:FindFirstChild("Basoka")
    local handle = tool and (tool:FindFirstChild("Handle") or tool:FindFirstChildWhichIsA("BasePart", true))
    if not (cam and tool and handle) then
        return
    end

    local model = Instance.new("Model")
    model.Name = "BasokaViewmodel"
    local bagian = {}
    for _, d in ipairs(tool:GetDescendants()) do
        if d:IsA("BasePart") then
            local salinan = d:Clone()
            bersihkanSalinan(salinan)
            salinan.Parent = model
            table.insert(bagian, {part = salinan, rel = handle.CFrame:ToObjectSpace(d.CFrame)})
        end
    end
    if #bagian == 0 then
        model:Destroy()
        return
    end

    local tangan = {}
    if VM_TANGAN then
        local badan = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
        local kepala = char:FindFirstChild("Head")
        local lengan = badan and badan.Color or Color3.fromRGB(40, 40, 46)
        local kulit = kepala and kepala.Color or Color3.fromRGB(224, 172, 128)
        local function tambah(ukuran, warna, rel)
            local b = blokTangan(model, ukuran, warna)
            table.insert(tangan, {part = b, rel = rel})
        end
        -- tangan kanan memegang gagang (belakang), tangan kiri menopang laras (depan)
        tambah(Vector3.new(0.85, 0.85, 2.8), lengan, CFrame.new(0.55, -0.85, 2.0) * CFrame.Angles(math.rad(-4), math.rad(-12), 0))
        tambah(Vector3.new(0.7, 0.7, 0.8), kulit, CFrame.new(0.12, -0.55, 0.7))
        tambah(Vector3.new(0.8, 0.8, 2.4), lengan, CFrame.new(-1.05, -0.95, 0.4) * CFrame.Angles(math.rad(-4), math.rad(26), 0))
        tambah(Vector3.new(0.65, 0.65, 0.75), kulit, CFrame.new(-0.15, -0.6, -0.9))
    end

    model.Parent = cam
    vm = {model = model, bagian = bagian, tangan = tangan, tool = tool}
    vmRecoil, vmBob, vmSwayYaw, vmSwayPitch, vmCamAsal = 0, 0, 0, 0, nil
    RunService:BindToRenderStep("BasokaViewmodel", Enum.RenderPriority.Camera.Value + 2, perbaruiViewmodel)
end

-- Batas zoom bawaan pemain (dipakai bila nilai tersimpan rusak, mis. ikut terkunci 0.5 dari mode POV)
local function zoomBawaan()
    local minZ, maxZ = 0.5, 128
    pcall(function()
        minZ = game:GetService("StarterPlayer").CameraMinZoomDistance
        maxZ = game:GetService("StarterPlayer").CameraMaxZoomDistance
    end)
    if minZ >= 8 then minZ = 0.5 end
    if maxZ < 8 then maxZ = 128 end
    return minZ, maxZ
end

local function setBazookaPOV(enable)
    if enable == povActive then
        return
    end
    povActive = enable
    local cam = workspace.CurrentCamera
    if enable then
        povExitToken += 1
        savedCamMode = (player.CameraMode ~= Enum.CameraMode.LockFirstPerson) and player.CameraMode or Enum.CameraMode.Classic
        -- jangan menyimpan zoom sementara (hasil paksaan keluar POV) sebagai zoom asli
        if not zoomDipaksa then
            local dMin, dMax = zoomBawaan()
            local curMin, curMax = player.CameraMinZoomDistance, player.CameraMaxZoomDistance
            -- hanya simpan nilai yang masuk akal; kalau sedang terkunci dekat (<8) pakai nilai bawaan
            savedMinZoom = (curMin < 8) and curMin or dMin
            savedMaxZoom = (curMax >= 8) and curMax or dMax
        end
        zoomDipaksa = false
        if cam then
            local dist = (cam.CFrame.Position - cam.Focus.Position).Magnitude
            savedZoomDistance = (dist > 2) and math.clamp(dist, 8, 40) or 12
        else
            savedZoomDistance = 12
        end
        -- first person cukup dengan mengunci zoom di 0.5 (tanpa mengganti CameraMode, sumber kamera nyangkut sebelumnya)
        player.CameraMinZoomDistance = 0.5
        player.CameraMaxZoomDistance = 0.5
        if cam then
            cam.FieldOfView = 64
        end
        bangunViewmodel()
    else
        hancurkanViewmodel()
        holdingBasoka = false
        lockedTarget = nil
        povExitToken += 1
        local token = povExitToken
        local dMin, dMax = zoomBawaan()
        local minZ = (savedMinZoom and savedMinZoom < 8) and savedMinZoom or dMin
        local maxZ = (savedMaxZoom and savedMaxZoom >= 8) and savedMaxZoom or dMax
        local restoreDist = math.clamp(savedZoomDistance or 12, math.max(minZ, 8), maxZ)
        
        if player.CameraMode == Enum.CameraMode.LockFirstPerson then
            player.CameraMode = Enum.CameraMode.Classic
        end
        UserInputService.MouseBehavior = Enum.MouseBehavior.Default
        if cam then
            cam.FieldOfView = 70
        end
        -- pastikan kamera mengikuti karakter lagi (kecuali sedang sinema tangkapan ikan)
        if cam and not player:GetAttribute("Sinema") then
            local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
            if cam.CameraType ~= Enum.CameraType.Custom then cam.CameraType = Enum.CameraType.Custom end
            if hum and cam.CameraSubject ~= hum then cam.CameraSubject = hum end
        end
        -- Kamera ditarik mundur dari first person ke jarak awal secara bertahap (0.3 detik). Jarak diperintahkan TIAP FRAME
        -- lewat min = max = jarak saat itu, jadi tidak bergantung pada satu kali pengaturan yang bisa tertahan.
        zoomDipaksa = true
        task.spawn(function()
            local mulai = 0.5
            local t0 = os.clock()
            local DURASI = 0.3
            while not povActive and povExitToken == token do
                local f = math.clamp((os.clock() - t0) / DURASI, 0, 1)
                f = 1 - (1 - f) ^ 3
                local d = mulai + (restoreDist - mulai) * f
                player.CameraMinZoomDistance = d
                player.CameraMaxZoomDistance = d
                if f >= 1 then
                    break
                end
                RunService.RenderStepped:Wait()
            end
            if not povActive and povExitToken == token then
                -- lepas kunci zoom: pemain bebas mengatur zoom lagi
                player.CameraMinZoomDistance = minZ
                player.CameraMaxZoomDistance = maxZ
                zoomDipaksa = false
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
        vmRecoil = 1
        prankEvent:FireServer("UseBasoka", {
        direction = dir,
        targetUserId = lockedTarget and lockedTarget.UserId or nil,
        })
    elseif toolName == "Panci" then
        prankEvent:FireServer("UsePanci", {})
    elseif toolName == "SarungTinju" then
        prankEvent:FireServer("UseSarungTinju", {})
    elseif toolName == "Balon" then
        prankEvent:FireServer("UseBalon", {})
    end
end
 
local function startHold()
    if isPlayingPiano(player) then
        return
    end
    local char = player.Character
    if char and char:GetAttribute("PrankState") == "SarungTinju" then
        return
    end
    local toolName = equippedToolName()
    if toolName == "Basoka" then
        holdingBasoka = true
        holdStart = os.clock()
        lockedTarget = nil
    elseif toolName == "Panci" or toolName == "SarungTinju" or toolName == "Balon" then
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
                
                -- ===== ANIMASI 4 ITEM JAHIL (R6 & R15) =====
                local NAMA_SENDI = {
                RootJoint = "akar", Root = "akar", Neck = "leher",
                ["Right Shoulder"] = "lenganKa", RightShoulder = "lenganKa",
                ["Left Shoulder"] = "lenganKi", LeftShoulder = "lenganKi",
                ["Right Hip"] = "kakiKa", RightHip = "kakiKa",
                ["Left Hip"] = "kakiKi", LeftHip = "kakiKi",
                }
                
                local STANDARD_LIMBS = {
                Head = true, Torso = true, UpperTorso = true, LowerTorso = true,
                ["Left Arm"] = true, ["Right Arm"] = true, ["Left Leg"] = true, ["Right Leg"] = true,
                LeftUpperArm = true, LeftLowerArm = true, LeftHand = true,
                RightUpperArm = true, RightLowerArm = true, RightHand = true,
                LeftUpperLeg = true, LeftLowerLeg = true, LeftFoot = true,
                RightUpperLeg = true, RightLowerLeg = true, RightFoot = true,
                }
                
                local sendiCache = setmetatable({}, {__mode = "k"})
                local function ambilSendi(char)
                    local cached = sendiCache[char]
                    if cached and cached.akar then
                        return cached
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
                
                local function resetSendi(s)
                    for _, m in pairs(s) do
                        if m and m.Parent then
                            m.Transform = CFrame.identity
                        end
                    end
                end
                
                local function getDepthAxis(part, root)
                    if STANDARD_LIMBS[part.Name] or not root then
                        return "Z"
                    end
                    local cached = part:GetAttribute("OrigDepthAxis")
                    if cached == "X" or cached == "Y" or cached == "Z" then
                        return cached
                    end
                    local lv = part.CFrame:VectorToObjectSpace(root.CFrame.LookVector)
                    local ax, ay, az = math.abs(lv.X), math.abs(lv.Y), math.abs(lv.Z)
                    local axis = "Z"
                    if ax >= ay and ax >= az then
                        axis = "X"
                    elseif ay >= ax and ay >= az then
                        axis = "Y"
                    end
                    part:SetAttribute("OrigDepthAxis", axis)
                    return axis
                end
                
                local function flattenVecByAxis(vec, axis, factor, minVal)
                    if axis == "X" then
                        return Vector3.new(math.max(minVal, vec.X * factor), vec.Y, vec.Z)
                    elseif axis == "Y" then
                        return Vector3.new(vec.X, math.max(minVal, vec.Y * factor), vec.Z)
                    else
                        return Vector3.new(vec.X, vec.Y, math.max(minVal, vec.Z * factor))
                    end
                end
                
                local function applyPanci2DAndSound(char)
                    local hum = char:FindFirstChildOfClass("Humanoid")
                    local root = char:FindFirstChild("HumanoidRootPart")
                    local usesBodyDepth = hum and hum.RigType == Enum.HumanoidRigType.R15 and hum:FindFirstChild("BodyDepthScale") ~= nil
                    
                    for _, d in ipairs(char:GetDescendants()) do
                        if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then
                            if not usesBodyDepth then
                                local axis = getDepthAxis(d, root)
                                if d:GetAttribute("OrigSize") == nil then
                                    d:SetAttribute("OrigSize", d.Size)
                                    d.Size = flattenVecByAxis(d.Size, axis, 0.06, 0.05)
                                end
                                for _, m in ipairs(d:GetChildren()) do
                                    if m:IsA("SpecialMesh") and m:GetAttribute("OrigMeshScale") == nil then
                                        m:SetAttribute("OrigMeshScale", m.Scale)
                                        m.Scale = flattenVecByAxis(m.Scale, axis, 0.06, 0.04)
                                    end
                                end
                            end
                        elseif d:IsA("Sound") then
                            if not d:FindFirstChild("SuaraCemprengPanciClient") and not d:FindFirstChild("SuaraCemprengPanci") then
                                local ps = Instance.new("PitchShiftSoundEffect")
                                ps.Name = "SuaraCemprengPanciClient"
                                ps.Octave = 1.72
                                ps.Parent = d
                            end
                        end
                    end
                end
                
                local function clearPanci2DAndSound(char)
                    for _, d in ipairs(char:GetDescendants()) do
                        if d:IsA("BasePart") then
                            local orig = d:GetAttribute("OrigSize")
                            if typeof(orig) == "Vector3" then
                                d.Size = orig
                                d:SetAttribute("OrigSize", nil)
                            end
                            if d:GetAttribute("OrigDepthAxis") ~= nil then
                                d:SetAttribute("OrigDepthAxis", nil)
                            end
                        elseif d:IsA("SpecialMesh") then
                            local origScale = d:GetAttribute("OrigMeshScale")
                            if typeof(origScale) == "Vector3" then
                                d.Scale = origScale
                                d:SetAttribute("OrigMeshScale", nil)
                            end
                        elseif d:IsA("PitchShiftSoundEffect") and d.Name == "SuaraCemprengPanciClient" then
                            d:Destroy()
                        end
                    end
                end
                
                -- Efek suara ringan saat terkena item jahil + sinkronisasi knockback milik client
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
                            -- Terapkan fisika knockback di client pemilik jaringan (Network Owner) agar akurat saat melompat/terbang/duduk!
                            if tp == player then
                                local char = player.Character
                                local root = char and char:FindFirstChild("HumanoidRootPart")
                                local hum = char and char:FindFirstChildOfClass("Humanoid")
                                if hum and payload.state == "SarungTinju" then
                                    hum.PlatformStand = true
                                    hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
                                elseif hum and payload.state == "Basoka" then
                                    hum:ChangeState(Enum.HumanoidStateType.Freefall)
                                end
                                if root and typeof(payload.knockback) == "Vector3" then
                                    root.AssemblyLinearVelocity = payload.knockback
                                end
                                if root and typeof(payload.angularVelocity) == "Vector3" then
                                    root.AssemblyAngularVelocity = payload.angularVelocity
                                end
                            end
                        end
                    end
                end)
                
                local prevStateByChar = setmetatable({}, {__mode = "k"})
                
                RunService.Stepped:Connect(function()
                    local myTool = equippedToolName()
                    local playingPiano = isPlayingPiano(player)
                    local isBasoka = (myTool == "Basoka") and not playingPiano
                    setBazookaPOV(isBasoka)
                    if not isBasoka then
                        holdingBasoka = false
                        lockedTarget = nil
                        -- jaring pengaman: di luar mode POV kamera tidak boleh tertinggal di first person / zoom terkunci
                        if not povActive and not zoomDipaksa then
                            if player.CameraMode == Enum.CameraMode.LockFirstPerson then
                                player.CameraMode = Enum.CameraMode.Classic
                            end
                            if player.CameraMaxZoomDistance < 8 or player.CameraMinZoomDistance >= 8 then
                                local dMin, dMax = zoomBawaan()
                                player.CameraMinZoomDistance, player.CameraMaxZoomDistance = dMin, dMax
                            end
                        end
                    end
                    
                    reticle.Visible = isBasoka
                    lockBadge.Visible = isBasoka
                    btnTembakHP.Visible = UserInputService.TouchEnabled and not playingPiano
                    and (myTool == "Basoka" or myTool == "Panci" or myTool == "SarungTinju" or myTool == "Balon")
                    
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
                    
                    -- Animasi karakter korban item jahil
                    local t = os.clock()
                    local serverNow = workspace:GetServerTimeNow()
                    
                    for _, p in ipairs(Players:GetPlayers()) do
                        local char = p.Character
                        if char then
                            local state = char:GetAttribute("PrankState") or ""
                            local prev = prevStateByChar[char] or ""
                            local s = ambilSendi(char)
                            
                            if prev ~= state then
                                prevStateByChar[char] = state
                                resetSendi(s)
                                if prev == "Panci" and state ~= "Panci" then
                                    clearPanci2DAndSound(char)
                                end
                                if p == player and prev == "SarungTinju" and state ~= "SarungTinju" then
                                    local hum = char:FindFirstChildOfClass("Humanoid")
                                    if hum then
                                        local piano = isPlayingPiano(player)
                                        hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, not piano)
                                        if char:GetAttribute("Terbang") ~= true then
                                            hum.PlatformStand = false
                                            if not hum.SeatPart then
                                                hum:ChangeState(Enum.HumanoidStateType.GettingUp)
                                            end
                                        end
                                    end
                                end
                            end
                            
                            if state == "Basoka" then
                                -- 1) Animasi terpental berputar hanya selama 2.2 detik awal ledakan; sisa 58 detik hanya gosong & bisa berjalan normal!
                                local startAt = tonumber(char:GetAttribute("PrankStart")) or 0
                                local elapsed = serverNow - startAt
                                if elapsed >= 0 and elapsed < 2.2 then
                                    if s.akar then
                                        s.akar.Transform = CFrame.Angles(t * 7, t * 5, t * 4)
                                    end
                                    if s.lenganKa then s.lenganKa.Transform = CFrame.Angles(0, 0, 2.2) end
                                    if s.lenganKi then s.lenganKi.Transform = CFrame.Angles(0, 0, -2.2) end
                                elseif not char:GetAttribute("BasokaLandedReset") then
                                    char:SetAttribute("BasokaLandedReset", true)
                                    resetSendi(s)
                                end
                                
                            elseif state == "Panci" then
                                -- 2) Panci: Avatar/karakter menjadi 2D + suara cempreng, tetap bisa berjalan/loncat/duduk/terbang normal!
                                if char:GetAttribute("BasokaLandedReset") then
                                    char:SetAttribute("BasokaLandedReset", nil)
                                end
                                applyPanci2DAndSound(char)
                                
                            elseif state == "SarungTinju" then
                                -- 3) Animasi terpental lalu terkapar rata di tanah selama 30 detik
                                if char:GetAttribute("BasokaLandedReset") then
                                    char:SetAttribute("BasokaLandedReset", nil)
                                end
                                if p == player then
                                    local hum = char:FindFirstChildOfClass("Humanoid")
                                    if hum and not hum.PlatformStand then
                                        hum.PlatformStand = true
                                    end
                                end
                                local root = char:FindFirstChild("HumanoidRootPart")
                                if s.akar then
                                    if root and root.CFrame.UpVector.Y > 0.5 then
                                        s.akar.Transform = CFrame.new(0, -1.75, 0) * CFrame.Angles(-math.pi / 2, 0, 0.25)
                                    else
                                        s.akar.Transform = CFrame.identity
                                    end
                                end
                                if s.lenganKa then s.lenganKa.Transform = CFrame.Angles(0.3, 0, 1.3) end
                                if s.lenganKi then s.lenganKi.Transform = CFrame.Angles(-0.2, 0, -1.4) end
                                if s.kakiKa then s.kakiKa.Transform = CFrame.Angles(0, 0, 0.22) end
                                if s.kakiKi then s.kakiKi.Transform = CFrame.Angles(0, 0, -0.25) end
                                
                            elseif state == "Balon" then
                                -- 4) Animasi melayang merengek ingin turun (kaki mengayuh panik, tangan melambai, kepala menunduk)
                                if char:GetAttribute("BasokaLandedReset") then
                                    char:SetAttribute("BasokaLandedReset", nil)
                                end
                                if s.akar then
                                    s.akar.Transform = CFrame.Angles(0.15 + math.sin(t * 5) * 0.1, 0, math.sin(t * 3.5) * 0.18)
                                end
                                if s.leher then s.leher.Transform = CFrame.Angles(-0.55, math.sin(t * 7) * 0.3, 0) end
                                if s.lenganKa then s.lenganKa.Transform = CFrame.Angles(2.4, 0, 0.45 + math.sin(t * 14) * 0.5) end
                                if s.lenganKi then s.lenganKi.Transform = CFrame.Angles(2.4, 0, -0.45 - math.sin(t * 14) * 0.5) end
                                if s.kakiKa then s.kakiKa.Transform = CFrame.Angles(math.sin(t * 15) * 0.7, 0, 0.1) end
                                if s.kakiKi then s.kakiKi.Transform = CFrame.Angles(-math.sin(t * 15) * 0.7, 0, -0.1) end
                                
                            else
                                if char:GetAttribute("BasokaLandedReset") then
                                    char:SetAttribute("BasokaLandedReset", nil)
                                end
                                clearPanci2DAndSound(char)
                            end
                        end
                    end
                end)

