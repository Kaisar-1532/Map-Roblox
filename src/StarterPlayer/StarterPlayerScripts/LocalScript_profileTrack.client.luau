-- LocalScript: taruh di StarterPlayer > StarterPlayerScripts. Beri nama "LocalScript_ProfilTrack".
-- Mengurus:
--  1) HUD Saldo Uang Jepang (1 Sen hingga ¥10.000) di pojok kiri bawah (rapi & tidak bertabrakan dengan hotbar/topbar)
--  2) Tombol Lacak & Profil Pemain 👥 di kanan atas (-216) dengan Foto Avatar Roblox
--  3) Sistem Lacak (Beam + jarak) & Berhenti Lacak
--  4) Modal Profil Responsif (Foto Avatar, Bio, Like, Title bertumpuk, Komentar berwarna 10/50/100/500/1000)
--  5) Animasi Pemberi & Penerima + Suara Meriah untuk komentar 500 & 1000 Sen
 
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")
 
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
 
local remotes = ReplicatedStorage:WaitForChild("DanauRemotes", 20)
local getProfile = remotes:WaitForChild("GetProfile")
local updateBio = remotes:WaitForChild("UpdateBio")
local toggleLike = remotes:WaitForChild("ToggleLike")
local postComment = remotes:WaitForChild("PostComment")
local celebrationEffect = remotes:WaitForChild("CelebrationEffect")
 
local GELAP = Color3.fromRGB(18, 20, 26)
local ABU = Color3.fromRGB(38, 42, 52)
local AKSEN = Color3.fromRGB(214, 140, 60)
 
-- ===== FORMAT MATA UANG JEPANG (1 Sen hingga ¥10.000) =====
local PECAHAN_JEPANG = {
{nama = "¥10.000", nilai = 1000000},
{nama = "¥5.000", nilai = 500000},
{nama = "¥2.000", nilai = 200000},
{nama = "¥1.000", nilai = 100000},
{nama = "¥500", nilai = 50000},
{nama = "¥100", nilai = 10000},
{nama = "¥50", nilai = 5000},
{nama = "¥10", nilai = 1000},
{nama = "¥5", nilai = 500},
{nama = "¥1", nilai = 100},
{nama = "50 Sen", nilai = 50},
{nama = "10 Sen", nilai = 10},
{nama = "5 Sen", nilai = 5},
{nama = "1 Sen", nilai = 1},
}
 
local function formatYenSen(totalSen)
    totalSen = math.max(0, math.floor(tonumber(totalSen) or 0))
    local yen = math.floor(totalSen / 100)
    local sen = totalSen % 100
    if yen > 0 and sen > 0 then
        return string.format("¥%d · %d Sen", yen, sen)
    elseif yen > 0 then
        return string.format("¥%d", yen)
    else
        return string.format("%d Sen", sen)
    end
end
 
local function rincianPecahan(totalSen)
    local rem = math.max(0, math.floor(tonumber(totalSen) or 0))
    local lines = {}
    for _, p in ipairs(PECAHAN_JEPANG) do
        if rem >= p.nilai then
            local cnt = math.floor(rem / p.nilai)
            rem = rem % p.nilai
            table.insert(lines, p.nama .. " x" .. cnt)
        end
    end
    return #lines > 0 and table.concat(lines, "  •  ") or "0 Sen"
end
 
local TIER_WARNA = {
[10] = {nama = "Basic", warna = Color3.fromRGB(220, 228, 240), latar = Color3.fromRGB(48, 54, 66)},
[50] = {nama = "Biasa", warna = Color3.fromRGB(110, 231, 183), latar = Color3.fromRGB(22, 66, 52)},
[100] = {nama = "Lumayan Bagus", warna = Color3.fromRGB(125, 211, 252), latar = Color3.fromRGB(24, 58, 86)},
[500] = {nama = "Luar Biasa", warna = Color3.fromRGB(240, 130, 255), latar = Color3.fromRGB(78, 26, 92)},
[1000] = {nama = "Sangat Luar Biasa", warna = Color3.fromRGB(250, 204, 21), latar = Color3.fromRGB(92, 68, 16)},
}
 
for _, n in ipairs({"ProfilTrackGui", "SaldoAtasGui"}) do
    local old = playerGui:FindFirstChild(n)
    if old then
        old:Destroy()
    end
end
 
local gui = Instance.new("ScreenGui")
gui.Name = "ProfilTrackGui"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false -- Area aman di bawah Topbar Roblox agar modal tidak terpotong di atas layar
gui.DisplayOrder = 13
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = playerGui
 
local function corner(o, r)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, r or 8)
    c.Parent = o
end
 
local function loadAvatarThumb(imgLabel, uid)
    task.spawn(function()
        local ok, url = pcall(function()
            return Players:GetUserThumbnailAsync(uid, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size150x150)
        end)
        if ok and url and imgLabel.Parent then
            imgLabel.Image = url
        end
    end)
end
 
-- ===== 1. HUD SALDO UANG JEPANG POJOK KIRI BAWAH (KEMBALI KE POSISI ASAL YANG RAPI) =====
local walletBtn = Instance.new("TextButton")
walletBtn.Name = "SaldoPojokKiri"
walletBtn.AnchorPoint = Vector2.new(0, 1)
walletBtn.Position = UDim2.new(0, 12, 1, -12)
walletBtn.Size = UDim2.new(0, 168, 0, 44)
walletBtn.BackgroundColor3 = GELAP
walletBtn.BackgroundTransparency = 0.08
walletBtn.BorderSizePixel = 0
walletBtn.Text = ""
walletBtn.Parent = gui
corner(walletBtn, 10)
local wStroke = Instance.new("UIStroke")
wStroke.Color = AKSEN
wStroke.Transparency = 0.45
wStroke.Parent = walletBtn
 
local walletTitle = Instance.new("TextLabel")
walletTitle.Position = UDim2.new(0, 10, 0, 4)
walletTitle.Size = UDim2.new(1, -20, 0, 13)
walletTitle.BackgroundTransparency = 1
walletTitle.Text = "💴 UANG JEPANG"
walletTitle.TextColor3 = Color3.fromRGB(165, 180, 205)
walletTitle.Font = Enum.Font.GothamBold
walletTitle.TextSize = 10
walletTitle.TextXAlignment = Enum.TextXAlignment.Left
walletTitle.Parent = walletBtn
 
local walletValue = Instance.new("TextLabel")
walletValue.Position = UDim2.new(0, 10, 0, 17)
walletValue.Size = UDim2.new(1, -20, 0, 22)
walletValue.BackgroundTransparency = 1
walletValue.Text = "50 Sen"
walletValue.TextColor3 = Color3.fromRGB(253, 224, 71)
walletValue.Font = Enum.Font.GothamBlack
walletValue.TextSize = 14
walletValue.TextXAlignment = Enum.TextXAlignment.Left
walletValue.TextTruncate = Enum.TextTruncate.AtEnd
walletValue.Parent = walletBtn
 
local walletPopover = Instance.new("TextLabel")
walletPopover.AnchorPoint = Vector2.new(0, 1)
walletPopover.Position = UDim2.new(0, 12, 1, -90)
walletPopover.Size = UDim2.new(0, 278, 0, 62)
walletPopover.BackgroundColor3 = GELAP
walletPopover.BackgroundTransparency = 0.06
walletPopover.TextColor3 = Color3.new(1, 1, 1)
walletPopover.Font = Enum.Font.GothamSemibold
walletPopover.TextSize = 12
walletPopover.TextWrapped = true
walletPopover.Visible = false
walletPopover.Parent = gui
corner(walletPopover, 10)
local wpStroke = Instance.new("UIStroke")
wpStroke.Color = AKSEN
wpStroke.Transparency = 0.45
wpStroke.Parent = walletPopover
local function syncWallet()
    local c = tonumber(player:GetAttribute("Coins") or 0) or 0
    walletValue.Text = formatYenSen(c)
    walletPopover.Text = "Rincian Uang Jepang (1 Sen - ¥10.000):\n" .. rincianPecahan(c)
end
syncWallet()
player:GetAttributeChangedSignal("Coins"):Connect(syncWallet)

-- ===== STATUS LUCK GLOBAL DI ATAS SALDO UANG =====
local luckFolder = ReplicatedStorage:WaitForChild("LX_LuckFishing", 20)
local luckStatusRemote = luckFolder and luckFolder:WaitForChild("Aksi", 10)
local luckAnnouncement = luckFolder and luckFolder:WaitForChild("Pengumuman", 10)
local luckHud = Instance.new("TextLabel")
luckHud.Name = "LuckGlobalStatus"
luckHud.AnchorPoint = Vector2.new(0, 1)
luckHud.Position = UDim2.new(0, 12, 1, -62)
luckHud.Size = UDim2.new(0, 190, 0, 24)
luckHud.BackgroundColor3 = Color3.fromRGB(35, 85, 58)
luckHud.BackgroundTransparency = 0.08
luckHud.BorderSizePixel = 0
luckHud.TextColor3 = Color3.fromRGB(220, 255, 225)
luckHud.Font = Enum.Font.GothamBlack
luckHud.TextSize = 10
luckHud.Text = "🍀 LUCK x1"
luckHud.Visible = true
luckHud.Text = "🍀 LUCK FISHING x1 • MEMUAT..."
luckHud.Parent = gui
corner(luckHud, 7)

-- Bersihkan tombol Luck Fishing mengambang dari versi lama.
-- Kontrol yang benar tetap berada di dalam Panel Admin.
task.defer(function()
	local adminGui = playerGui:FindFirstChild("AdminTitleGui")
	for _, item in ipairs(playerGui:GetDescendants()) do
		if item:IsA("TextButton") and not (adminGui and item:IsDescendantOf(adminGui)) then
			local label = string.lower((item.Name or "") .. " " .. (item.Text or ""))
			if string.find(label, "luckfishingbutton", 1, true)
				or string.find(label, "luck fishing", 1, true)
				or string.find(label, "tombol luck", 1, true) then
				item:Destroy()
			end
		end
	end
end)

local luckEndsAt = 0
local luckMultiplierNow = 1
local function updateLuckHud(status)
    if type(status) ~= "table" then return end
    luckMultiplierNow = tonumber(status.multiplier) or 1
    local remaining = tonumber(status.remaining) or 0
    luckEndsAt = os.time() + remaining
    luckHud.Visible = true
    if status.active == true and remaining > 0 then
        local mins = math.floor(remaining / 60)
        local secs = remaining % 60
        luckHud.Text = string.format("🍀 LUCK FISHING x%d • %02d:%02d", luckMultiplierNow, mins, secs)
        luckHud.BackgroundColor3 = Color3.fromRGB(35, 105, 62)
    else
        luckHud.Text = "🍀 LUCK FISHING x1 • NONAKTIF"
        luckHud.BackgroundColor3 = Color3.fromRGB(55, 60, 68)
    end
end

if luckStatusRemote then
    task.spawn(function()
        local ok, status = pcall(function()
            return luckStatusRemote:InvokeServer("status")
        end)
        if ok then updateLuckHud(status) end
    end)
end

local luckToast = Instance.new("TextLabel")
luckToast.Name = "LuckGlobalAnnouncement"
luckToast.AnchorPoint = Vector2.new(0.5, 0)
luckToast.Position = UDim2.new(0.5, 0, 0, 4)
luckToast.Size = UDim2.new(0.88, 0, 0, 48)
luckToast.BackgroundColor3 = Color3.new(0, 0, 0)
luckToast.BackgroundTransparency = 0.45
luckToast.BorderSizePixel = 0
luckToast.TextColor3 = Color3.new(1, 1, 1)
luckToast.TextStrokeTransparency = 1
luckToast.Font = Enum.Font.GothamBlack
luckToast.TextSize = 14
luckToast.TextWrapped = true
luckToast.Visible = false
luckToast.ZIndex = 50
luckToast.Parent = gui
corner(luckToast, 10)
local luckToastId = 0
if luckAnnouncement then
    luckAnnouncement.OnClientEvent:Connect(function(info)
        if type(info) ~= "table" then return end
        if info.active then
            local left = math.max(0, (tonumber(info.endsAt) or os.time()) - os.time())
            updateLuckHud({active = true, multiplier = info.multiplier, remaining = left})
        else
            updateLuckHud({active = false, multiplier = 1, remaining = 0})
        end
        luckToastId += 1
        local thisToast = luckToastId
        luckToast.Text = tostring(info.message or "Luck Fishing diperbarui.")
        luckToast.Visible = true
        task.delay(6, function()
            if luckToast.Parent and luckToastId == thisToast then luckToast.Visible = false end
        end)
    end)
end

task.spawn(function()
    while gui.Parent do
        task.wait(1)
        if luckHud.Visible then
            local remaining = math.max(0, luckEndsAt - os.time())
            if remaining <= 0 then
                luckMultiplierNow = 1
                luckHud.Visible = true
                luckHud.Text = "🍀 LUCK FISHING x1 • NONAKTIF"
                luckHud.BackgroundColor3 = Color3.fromRGB(55, 60, 68)
            else
                luckHud.Text = string.format("🍀 LUCK FISHING x%d • %02d:%02d", luckMultiplierNow, math.floor(remaining / 60), remaining % 60)
            end
        end
    end
end)
 
walletBtn.Activated:Connect(function()
    walletPopover.Visible = not walletPopover.Visible
end)
 
-- ===== 2. TOMBOL PEMAIN / TRACK / PROFIL DI KANAN ATAS (-216) =====
task.spawn(function()
    local guiAtas = playerGui:WaitForChild("FiturAtasGui", 20)
    if not guiAtas then
        return
    end
    local btnTrack = Instance.new("TextButton")
    btnTrack.AnchorPoint = Vector2.new(1, 1)
    btnTrack.Position = UDim2.new(1, -216, 1, -2)
    btnTrack.Size = UDim2.new(0, 44, 0, 44)
    btnTrack.BackgroundColor3 = Color3.fromRGB(18, 18, 21)
    btnTrack.BackgroundTransparency = 0.08
    btnTrack.BorderSizePixel = 0
    btnTrack.Text = "👥"
    btnTrack.TextSize = 22
    btnTrack.TextColor3 = Color3.new(1, 1, 1)
    btnTrack.Parent = guiAtas
    corner(btnTrack, 999)
 
    local bukaMenu = player:WaitForChild("BukaMenu", 10)
    btnTrack.Activated:Connect(function()
        if bukaMenu then
            bukaMenu.Value = (bukaMenu.Value == "pemain") and "" or "pemain"
        end
    end)
end)
 
-- ===== 3. SISTEM LACAK (BEAM 3D + BAR STATUS) =====
local trackedUserId = nil
local trackBeam, trackAtt0, trackAtt1
 
local trackPill = Instance.new("Frame")
trackPill.AnchorPoint = Vector2.new(0.5, 0)
trackPill.Position = UDim2.new(0.5, 0, 0, 8)
trackPill.Size = UDim2.new(0, 310, 0, 36)
trackPill.BackgroundColor3 = GELAP
trackPill.BackgroundTransparency = 0.12
trackPill.Visible = false
trackPill.Parent = gui
corner(trackPill, 10)
 
local trackLbl = Instance.new("TextLabel")
trackLbl.Position = UDim2.new(0, 10, 0, 0)
trackLbl.Size = UDim2.new(1, -110, 1, 0)
trackLbl.BackgroundTransparency = 1
trackLbl.TextColor3 = Color3.fromRGB(125, 211, 252)
trackLbl.Font = Enum.Font.GothamBold
trackLbl.TextSize = 12
trackLbl.TextXAlignment = Enum.TextXAlignment.Left
trackLbl.Parent = trackPill
 
local btnStopTrack = Instance.new("TextButton")
btnStopTrack.AnchorPoint = Vector2.new(1, 0.5)
btnStopTrack.Position = UDim2.new(1, -6, 0.5, 0)
btnStopTrack.Size = UDim2.new(0, 96, 0, 26)
btnStopTrack.BackgroundColor3 = Color3.fromRGB(160, 48, 48)
btnStopTrack.TextColor3 = Color3.new(1, 1, 1)
btnStopTrack.Font = Enum.Font.GothamBold
btnStopTrack.TextSize = 11
btnStopTrack.Text = "Berhenti Lacak"
btnStopTrack.Parent = trackPill
corner(btnStopTrack, 6)
 
local function stopTracking()
    trackedUserId = nil
    trackPill.Visible = false
    if trackBeam then trackBeam:Destroy() trackBeam = nil end
    if trackAtt0 then trackAtt0:Destroy() trackAtt0 = nil end
    if trackAtt1 then trackAtt1:Destroy() trackAtt1 = nil end
end
btnStopTrack.Activated:Connect(stopTracking)
 
local function startTracking(uid)
    stopTracking()
    if uid == player.UserId then
        return
    end
    trackedUserId = uid
    trackPill.Visible = true
end
 
RunService.Heartbeat:Connect(function()
    if not trackedUserId then
        return
    end
    local targetPlr = Players:GetPlayerByUserId(trackedUserId)
    local myRoot = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
    local tRoot = targetPlr and targetPlr.Character and targetPlr.Character:FindFirstChild("HumanoidRootPart")
    if not targetPlr then
        stopTracking()
        return
    end
    if myRoot and tRoot then
        local dist = math.floor((tRoot.Position - myRoot.Position).Magnitude)
        trackLbl.Text = "📍 Melacak " .. targetPlr.DisplayName .. " (" .. dist .. " stud)"
        if not trackAtt0 or trackAtt0.Parent ~= myRoot then
            if trackAtt0 then trackAtt0:Destroy() end
            trackAtt0 = Instance.new("Attachment")
            trackAtt0.Parent = myRoot
        end
        if not trackAtt1 or trackAtt1.Parent ~= tRoot then
            if trackAtt1 then trackAtt1:Destroy() end
            trackAtt1 = Instance.new("Attachment")
            trackAtt1.Parent = tRoot
        end
        if not trackBeam then
            trackBeam = Instance.new("Beam")
            trackBeam.Width0 = 0.35
            trackBeam.Width1 = 0.35
            trackBeam.FaceCamera = true
            trackBeam.Color = ColorSequence.new(Color3.fromRGB(56, 189, 248))
            trackBeam.LightEmission = 1
            trackBeam.Parent = gui
        end
        trackBeam.Attachment0 = trackAtt0
        trackBeam.Attachment1 = trackAtt1
    else
        trackLbl.Text = "📍 Menunggu karakter " .. targetPlr.DisplayName .. "..."
    end
end)
 
-- ===== 4. PANEL DAFTAR PEMAIN + MODAL PROFIL (FOTO AVATAR ROBLOX & RESPONSIF HP) =====
local panelList = Instance.new("Frame")
panelList.AnchorPoint = Vector2.new(1, 0)
panelList.Position = UDim2.new(1, -10, 0, 6)
panelList.Size = UDim2.new(0, 336, 0.80, 0)
panelList.BackgroundColor3 = GELAP
panelList.BackgroundTransparency = 0.06
panelList.Visible = false
panelList.Active = true
panelList.Parent = gui
corner(panelList, 12)
local listLimit = Instance.new("UISizeConstraint")
listLimit.MaxSize = Vector2.new(360, 440)
listLimit.MinSize = Vector2.new(250, 180)
listLimit.Parent = panelList
 
local listHdr = Instance.new("TextLabel")
listHdr.Position = UDim2.new(0, 12, 0, 8)
listHdr.Size = UDim2.new(1, -50, 0, 26)
listHdr.BackgroundTransparency = 1
listHdr.Text = "👥 Daftar Pemain & Lacak"
listHdr.TextColor3 = Color3.fromRGB(255, 225, 140)
listHdr.Font = Enum.Font.GothamBlack
listHdr.TextSize = 15
listHdr.TextXAlignment = Enum.TextXAlignment.Left
listHdr.Parent = panelList
 
local listClose = Instance.new("TextButton")
listClose.AnchorPoint = Vector2.new(1, 0)
listClose.Position = UDim2.new(1, -8, 0, 6)
listClose.Size = UDim2.new(0, 28, 0, 28)
listClose.BackgroundColor3 = ABU
listClose.Text = "✕"
listClose.TextColor3 = Color3.new(1, 1, 1)
listClose.Font = Enum.Font.GothamBold
listClose.TextSize = 13
listClose.Parent = panelList
corner(listClose, 6)
listClose.Activated:Connect(function()
    local bukaMenu = player:FindFirstChild("BukaMenu")
    if bukaMenu then
        bukaMenu.Value = ""
    end
end)
 
local listScroll = Instance.new("ScrollingFrame")
listScroll.Position = UDim2.new(0, 10, 0, 40)
listScroll.Size = UDim2.new(1, -20, 1, -50)
listScroll.BackgroundTransparency = 1
listScroll.ScrollBarThickness = 4
listScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
listScroll.CanvasSize = UDim2.new()
listScroll.Parent = panelList
local listLayout = Instance.new("UIListLayout")
listLayout.Padding = UDim.new(0, 8)
listLayout.Parent = listScroll
 
-- Modal Profil Lengkap (Terpusat aman di area layar di bawah Topbar, tidak pernah terpotong di HP)
local profileModal = Instance.new("Frame")
profileModal.AnchorPoint = Vector2.new(0.5, 0.5)
profileModal.Position = UDim2.new(0.5, 0, 0.5, 0)
profileModal.Size = UDim2.new(0.86, 0, 0.86, 0)
profileModal.BackgroundColor3 = GELAP
profileModal.BackgroundTransparency = 0.03
profileModal.Visible = false
profileModal.Active = true
profileModal.Parent = gui
corner(profileModal, 14)
local modalLimit = Instance.new("UISizeConstraint")
modalLimit.MaxSize = Vector2.new(470, 410)
modalLimit.MinSize = Vector2.new(270, 180)
modalLimit.Parent = profileModal
 
local pStroke = Instance.new("UIStroke")
pStroke.Color = Color3.fromRGB(90, 105, 130)
pStroke.Transparency = 0.4
pStroke.Parent = profileModal
 
local pClose = Instance.new("TextButton")
pClose.AnchorPoint = Vector2.new(1, 0)
pClose.Position = UDim2.new(1, -10, 0, 8)
pClose.Size = UDim2.new(0, 30, 0, 30)
pClose.BackgroundColor3 = ABU
pClose.Text = "✕"
pClose.TextColor3 = Color3.new(1, 1, 1)
pClose.Font = Enum.Font.GothamBold
pClose.TextSize = 14
pClose.ZIndex = 3
pClose.Parent = profileModal
corner(pClose, 8)
pClose.Activated:Connect(function()
    profileModal.Visible = false
end)
 
-- Foto Profil Avatar Roblox User
local pAvatarImg = Instance.new("ImageLabel")
pAvatarImg.Position = UDim2.new(0, 12, 0, 8)
pAvatarImg.Size = UDim2.new(0, 48, 0, 48)
pAvatarImg.BackgroundColor3 = ABU
pAvatarImg.BorderSizePixel = 0
pAvatarImg.Parent = profileModal
corner(pAvatarImg, 999)
local avStroke = Instance.new("UIStroke")
avStroke.Color = Color3.fromRGB(255, 225, 140)
avStroke.Thickness = 1.5
avStroke.Transparency = 0.35
avStroke.Parent = pAvatarImg
 
local pNameLbl = Instance.new("TextLabel")
pNameLbl.Position = UDim2.new(0, 68, 0, 8)
pNameLbl.Size = UDim2.new(1, -114, 0, 20)
pNameLbl.BackgroundTransparency = 1
pNameLbl.TextColor3 = Color3.new(1, 1, 1)
pNameLbl.Font = Enum.Font.GothamBlack
pNameLbl.TextSize = 15
pNameLbl.TextXAlignment = Enum.TextXAlignment.Left
pNameLbl.TextTruncate = Enum.TextTruncate.AtEnd
pNameLbl.Parent = profileModal
 
local pUsernameLbl = Instance.new("TextLabel")
pUsernameLbl.Position = UDim2.new(0, 68, 0, 27)
pUsernameLbl.Size = UDim2.new(1, -114, 0, 14)
pUsernameLbl.BackgroundTransparency = 1
pUsernameLbl.TextColor3 = Color3.fromRGB(160, 175, 198)
pUsernameLbl.Font = Enum.Font.Gotham
pUsernameLbl.TextSize = 11
pUsernameLbl.TextXAlignment = Enum.TextXAlignment.Left
pUsernameLbl.TextTruncate = Enum.TextTruncate.AtEnd
pUsernameLbl.Parent = profileModal
 
local pTitleLbl = Instance.new("TextLabel")
pTitleLbl.Position = UDim2.new(0, 68, 0, 41)
pTitleLbl.Size = UDim2.new(1, -114, 0, 16)
pTitleLbl.BackgroundTransparency = 1
pTitleLbl.TextColor3 = Color3.fromRGB(255, 225, 140)
pTitleLbl.Font = Enum.Font.GothamBold
pTitleLbl.TextSize = 11
pTitleLbl.TextXAlignment = Enum.TextXAlignment.Left
pTitleLbl.TextTruncate = Enum.TextTruncate.AtEnd
pTitleLbl.Parent = profileModal
 
-- Konten Tengah Scrollable (Bio + Like/Lacak + Daftar Komentar)
local bodyScroll = Instance.new("ScrollingFrame")
bodyScroll.Position = UDim2.new(0, 12, 0, 62)
bodyScroll.Size = UDim2.new(1, -24, 1, -156)
bodyScroll.BackgroundTransparency = 1
bodyScroll.BorderSizePixel = 0
bodyScroll.ScrollBarThickness = 4
bodyScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
bodyScroll.CanvasSize = UDim2.new()
bodyScroll.Parent = profileModal
local bodyLayout = Instance.new("UIListLayout")
bodyLayout.Padding = UDim.new(0, 6)
bodyLayout.SortOrder = Enum.SortOrder.LayoutOrder
bodyLayout.Parent = bodyScroll
 
local bioRow = Instance.new("Frame")
bioRow.LayoutOrder = 1
bioRow.Size = UDim2.new(1, -6, 0, 36)
bioRow.BackgroundTransparency = 1
bioRow.Parent = bodyScroll
 
local pBioBox = Instance.new("TextBox")
pBioBox.Size = UDim2.new(1, -80, 1, 0)
pBioBox.BackgroundColor3 = ABU
pBioBox.TextColor3 = Color3.fromRGB(235, 240, 248)
pBioBox.Font = Enum.Font.Gotham
pBioBox.TextSize = 12
pBioBox.TextWrapped = true
pBioBox.ClearTextOnFocus = false
pBioBox.Parent = bioRow
corner(pBioBox, 8)
 
local pSaveBioBtn = Instance.new("TextButton")
pSaveBioBtn.AnchorPoint = Vector2.new(1, 0)
pSaveBioBtn.Position = UDim2.new(1, 0, 0, 0)
pSaveBioBtn.Size = UDim2.new(0, 74, 1, 0)
pSaveBioBtn.BackgroundColor3 = AKSEN
pSaveBioBtn.TextColor3 = Color3.new(1, 1, 1)
pSaveBioBtn.Font = Enum.Font.GothamBold
pSaveBioBtn.TextSize = 12
pSaveBioBtn.Text = "Simpan"
pSaveBioBtn.Parent = bioRow
corner(pSaveBioBtn, 8)
 
local actionRow = Instance.new("Frame")
actionRow.LayoutOrder = 2
actionRow.Size = UDim2.new(1, -6, 0, 28)
actionRow.BackgroundTransparency = 1
actionRow.Parent = bodyScroll
 
local pLikeBtn = Instance.new("TextButton")
pLikeBtn.Size = UDim2.new(0, 142, 1, 0)
pLikeBtn.BackgroundColor3 = ABU
pLikeBtn.TextColor3 = Color3.fromRGB(255, 150, 175)
pLikeBtn.Font = Enum.Font.GothamBold
pLikeBtn.TextSize = 12
pLikeBtn.Parent = actionRow
corner(pLikeBtn, 8)
 
local pTrackInModal = Instance.new("TextButton")
pTrackInModal.Position = UDim2.new(0, 150, 0, 0)
pTrackInModal.Size = UDim2.new(0, 142, 1, 0)
pTrackInModal.BackgroundColor3 = Color3.fromRGB(36, 98, 138)
pTrackInModal.TextColor3 = Color3.new(1, 1, 1)
pTrackInModal.Font = Enum.Font.GothamBold
pTrackInModal.TextSize = 12
pTrackInModal.Parent = actionRow
corner(pTrackInModal, 8)
 
local commentBoxWrap = Instance.new("Frame")
commentBoxWrap.LayoutOrder = 3
commentBoxWrap.Size = UDim2.new(1, -6, 0, 0)
commentBoxWrap.AutomaticSize = Enum.AutomaticSize.Y
commentBoxWrap.BackgroundColor3 = Color3.fromRGB(14, 15, 20)
commentBoxWrap.BorderSizePixel = 0
commentBoxWrap.Parent = bodyScroll
corner(commentBoxWrap, 10)
local cLayout = Instance.new("UIListLayout")
cLayout.Padding = UDim.new(0, 6)
cLayout.Parent = commentBoxWrap
 
-- Bar Bawah Tersemat: Pilih Tier Sen + Input Komentar
local selectedCoinCost = 10
local tierRow = Instance.new("Frame")
tierRow.AnchorPoint = Vector2.new(0, 1)
tierRow.Position = UDim2.new(0, 12, 1, -56)
tierRow.Size = UDim2.new(1, -24, 0, 26)
tierRow.BackgroundTransparency = 1
tierRow.Parent = profileModal
local tLayout = Instance.new("UIListLayout")
tLayout.FillDirection = Enum.FillDirection.Horizontal
tLayout.Padding = UDim.new(0.015, 0)
tLayout.Parent = tierRow
 
local tierButtons = {}
local COIN_TIERS = {10, 50, 100, 500, 1000}
local function refreshTierButtons()
    for cost, btn in pairs(tierButtons) do
        local info = TIER_WARNA[cost]
        btn.BackgroundColor3 = (cost == selectedCoinCost) and info.latar or ABU
        btn.TextColor3 = info.warna
    end
end
 
for _, cost in ipairs(COIN_TIERS) do
    local tb = Instance.new("TextButton")
    tb.Size = UDim2.new(0.188, 0, 1, 0)
    tb.BackgroundColor3 = ABU
    tb.Font = Enum.Font.GothamBlack
    tb.TextSize = 11
    tb.Text = tostring(cost) .. " Sen"
    tb.Parent = tierRow
    corner(tb, 6)
    tierButtons[cost] = tb
    tb.Activated:Connect(function()
        selectedCoinCost = cost
        refreshTierButtons()
    end)
end
refreshTierButtons()
 
local commentInput = Instance.new("TextBox")
commentInput.AnchorPoint = Vector2.new(0, 1)
commentInput.Position = UDim2.new(0, 12, 1, -20)
commentInput.Size = UDim2.new(1, -116, 0, 32)
commentInput.BackgroundColor3 = ABU
commentInput.TextColor3 = Color3.new(1, 1, 1)
commentInput.Font = Enum.Font.Gotham
commentInput.TextSize = 12
commentInput.PlaceholderText = "Tulis komentar untuk pemain ini..."
commentInput.Text = ""
commentInput.Parent = profileModal
corner(commentInput, 8)
 
local btnSendComment = Instance.new("TextButton")
btnSendComment.AnchorPoint = Vector2.new(1, 1)
btnSendComment.Position = UDim2.new(1, -12, 1, -20)
btnSendComment.Size = UDim2.new(0, 94, 0, 32)
btnSendComment.BackgroundColor3 = AKSEN
btnSendComment.TextColor3 = Color3.new(1, 1, 1)
btnSendComment.Font = Enum.Font.GothamBlack
btnSendComment.TextSize = 12
btnSendComment.Text = "Kirim Hadiah"
btnSendComment.Parent = profileModal
corner(btnSendComment, 8)
 
local commentErrLbl = Instance.new("TextLabel")
commentErrLbl.AnchorPoint = Vector2.new(0, 1)
commentErrLbl.Position = UDim2.new(0, 12, 1, -2)
commentErrLbl.Size = UDim2.new(1, -24, 0, 16)
commentErrLbl.BackgroundTransparency = 1
commentErrLbl.TextColor3 = Color3.fromRGB(248, 113, 113)
commentErrLbl.Font = Enum.Font.GothamBold
commentErrLbl.TextSize = 11
commentErrLbl.Text = ""
commentErrLbl.Parent = profileModal
 
local activeProfileId = nil
 
local function openProfile(uid)
    activeProfileId = uid
    commentErrLbl.Text = ""
    local bukaMenu = player:FindFirstChild("BukaMenu")
    if bukaMenu then
        bukaMenu.Value = "" -- Tutup Daftar Pemain di belakang modal
    end
 
    local ok, data = pcall(function()
        return getProfile:InvokeServer(uid)
    end)
    if not ok or not data then
        return
    end
    profileModal.Visible = true
    pAvatarImg.Image = ""
    loadAvatarThumb(pAvatarImg, uid)
 
    pNameLbl.Text = data.displayName
    pUsernameLbl.Text = (data.username ~= "" and ("@" .. data.username) or ("ID: " .. uid))
    local titleLine = (data.customTitle ~= "" and data.customTitle or "Warga Danau")
    .. (data.subTitle ~= "" and ("  •  " .. data.subTitle) or "")
    pTitleLbl.Text = titleLine
 
    local isSelf = (uid == player.UserId)
    pBioBox.Text = data.bio
    pBioBox.TextEditable = isSelf
    pBioBox.Size = isSelf and UDim2.new(1, -80, 1, 0) or UDim2.new(1, 0, 1, 0)
    pSaveBioBtn.Visible = isSelf
 
    pLikeBtn.Text = (data.likedByMe and "❤️ Disukai (" or "🤍 Like (") .. tostring(data.likes) .. ")"
    pTrackInModal.Visible = not isSelf
    pTrackInModal.Text = (trackedUserId == uid) and "Berhenti Lacak" or "📍 Lacak Pemain"
 
    for _, c in ipairs(commentBoxWrap:GetChildren()) do
        if c:IsA("GuiObject") then
            c:Destroy()
        end
    end
    if #data.comments == 0 then
        local empty = Instance.new("TextLabel")
        empty.Size = UDim2.new(1, -12, 0, 44)
        empty.BackgroundTransparency = 1
        empty.Text = "Belum ada komentar. Jadilah yang pertama memberi komentar!"
        empty.TextColor3 = Color3.fromRGB(150, 160, 180)
        empty.Font = Enum.Font.Gotham
        empty.TextSize = 12
        empty.Parent = commentBoxWrap
    else
        for _, cm in ipairs(data.comments) do
            local tier = TIER_WARNA[cm.coins] or TIER_WARNA[10]
            local card = Instance.new("Frame")
            card.Size = UDim2.new(1, 0, 0, 50)
            card.BackgroundColor3 = tier.latar
            card.Parent = commentBoxWrap
            corner(card, 8)
            local txt = Instance.new("TextLabel")
            txt.Position = UDim2.new(0, 10, 0, 4)
            txt.Size = UDim2.new(1, -20, 1, -8)
            txt.BackgroundTransparency = 1
            txt.TextXAlignment = Enum.TextXAlignment.Left
            txt.TextYAlignment = Enum.TextYAlignment.Top
            txt.TextWrapped = true
            txt.Font = Enum.Font.GothamBold
            txt.TextSize = 12
            txt.TextColor3 = tier.warna
            txt.Text = string.format("%s [%s · %d Sen]\n%s", cm.authorName, tier.nama, cm.coins, cm.text)
            txt.Parent = card
        end
    end
end
 
pSaveBioBtn.Activated:Connect(function()
    if activeProfileId == player.UserId then
        updateBio:FireServer(pBioBox.Text)
        commentErrLbl.TextColor3 = Color3.fromRGB(110, 231, 183)
        commentErrLbl.Text = "Bio tersimpan!"
    end
end)
 
pLikeBtn.Activated:Connect(function()
    if not activeProfileId or activeProfileId == player.UserId then
        return
    end
    local ok, res = toggleLike:InvokeServer(activeProfileId)
    if ok and type(res) == "table" then
        pLikeBtn.Text = (res.likedByMe and "❤️ Disukai (" or "🤍 Like (") .. tostring(res.likes) .. ")"
    end
end)
 
pTrackInModal.Activated:Connect(function()
    if not activeProfileId then
        return
    end
    if trackedUserId == activeProfileId then
        stopTracking()
        pTrackInModal.Text = "📍 Lacak Pemain"
    else
        startTracking(activeProfileId)
        pTrackInModal.Text = "Berhenti Lacak"
    end
end)
 
btnSendComment.Activated:Connect(function()
    if not activeProfileId then
        return
    end
    local ok, res = postComment:InvokeServer(activeProfileId, commentInput.Text, selectedCoinCost)
    if ok then
        commentInput.Text = ""
        openProfile(activeProfileId)
    else
        commentErrLbl.TextColor3 = Color3.fromRGB(248, 113, 113)
        commentErrLbl.Text = tostring(res)
    end
end)
 
local function rebuildPlayerList()
    for _, c in ipairs(listScroll:GetChildren()) do
        if c:IsA("GuiObject") then
            c:Destroy()
        end
    end
    for _, p in ipairs(Players:GetPlayers()) do
        local row = Instance.new("Frame")
        row.Size = UDim2.new(1, -6, 0, 56)
        row.BackgroundColor3 = ABU
        row.Parent = listScroll
        corner(row, 8)
 
        local av = Instance.new("ImageLabel")
        av.Position = UDim2.new(0, 8, 0.5, -20)
        av.Size = UDim2.new(0, 40, 0, 40)
        av.BackgroundColor3 = GELAP
        av.BorderSizePixel = 0
        av.Parent = row
        corner(av, 999)
        loadAvatarThumb(av, p.UserId)
 
        local nameLbl = Instance.new("TextLabel")
        nameLbl.Position = UDim2.new(0, 56, 0, 4)
        nameLbl.Size = UDim2.new(1, -194, 0, 48)
        nameLbl.BackgroundTransparency = 1
        nameLbl.TextXAlignment = Enum.TextXAlignment.Left
        nameLbl.TextColor3 = Color3.new(1, 1, 1)
        nameLbl.Font = Enum.Font.GothamBold
        nameLbl.TextSize = 12
        nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
        local sub = tostring(p:GetAttribute("SubTitles") or p:GetAttribute("SubTitle") or "")
        nameLbl.Text = p.DisplayName .. " (@" .. p.Name .. ")" .. (sub ~= "" and ("\n" .. sub) or "")
        nameLbl.Parent = row
 
        local btnProf = Instance.new("TextButton")
        btnProf.AnchorPoint = Vector2.new(1, 0.5)
        btnProf.Position = UDim2.new(1, p == player and -8 or -72, 0.5, 0)
        btnProf.Size = UDim2.new(0, 58, 0, 32)
        btnProf.BackgroundColor3 = AKSEN
        btnProf.TextColor3 = Color3.new(1, 1, 1)
        btnProf.Font = Enum.Font.GothamBold
        btnProf.TextSize = 12
        btnProf.Text = "Profil"
        btnProf.Parent = row
        corner(btnProf, 6)
        btnProf.Activated:Connect(function()
            openProfile(p.UserId)
        end)
 
        if p ~= player then
            local isTracked = (trackedUserId == p.UserId)
            local btnLacak = Instance.new("TextButton")
            btnLacak.AnchorPoint = Vector2.new(1, 0.5)
            btnLacak.Position = UDim2.new(1, -8, 0.5, 0)
            btnLacak.Size = UDim2.new(0, 58, 0, 32)
            btnLacak.BackgroundColor3 = isTracked and Color3.fromRGB(160, 48, 48) or Color3.fromRGB(38, 108, 148)
            btnLacak.TextColor3 = Color3.new(1, 1, 1)
            btnLacak.Font = Enum.Font.GothamBold
            btnLacak.TextSize = 11
            btnLacak.Text = isTracked and "Stop" or "Lacak"
            btnLacak.Parent = row
            corner(btnLacak, 6)
            btnLacak.Activated:Connect(function()
                if trackedUserId == p.UserId then
                    stopTracking()
                else
                    startTracking(p.UserId)
                end
                rebuildPlayerList()
            end)
        end
    end
end
 
task.spawn(function()
    local bukaMenu = player:WaitForChild("BukaMenu", 15)
    if not bukaMenu then
        return
    end
    bukaMenu.Changed:Connect(function(val)
        panelList.Visible = (val == "pemain")
        if val == "pemain" then
            rebuildPlayerList()
        end
    end)
end)
 
-- ===== 5. ANIMASI & SUARA MERIAH UNTUK KOMENTAR 500 & 1000 KOIN =====
local celebrateBanner = Instance.new("TextLabel")
celebrateBanner.AnchorPoint = Vector2.new(0.5, 0)
celebrateBanner.Position = UDim2.new(0.5, 0, 0, 10)
celebrateBanner.Size = UDim2.new(0.86, 0, 0, 50)
celebrateBanner.BackgroundColor3 = Color3.fromRGB(120, 52, 168)
celebrateBanner.TextColor3 = Color3.fromRGB(254, 240, 138)
celebrateBanner.Font = Enum.Font.GothamBlack
celebrateBanner.TextSize = 14
celebrateBanner.TextWrapped = true
celebrateBanner.Visible = false
celebrateBanner.Parent = gui
corner(celebrateBanner, 12)
local celLimit = Instance.new("UISizeConstraint")
celLimit.MaxSize = Vector2.new(480, 60)
celLimit.Parent = celebrateBanner
 
local function spawnSparkleBurst(char, colorSeq)
    local torso = char and (char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso") or char:FindFirstChild("HumanoidRootPart"))
    if not torso then
        return
    end
    local pe = Instance.new("ParticleEmitter")
    pe.Color = colorSeq
    pe.Size = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 0)})
    pe.Speed = NumberRange.new(10, 22)
    pe.SpreadAngle = Vector2.new(180, 180)
    pe.Rate = 55
    pe.Lifetime = NumberRange.new(0.8, 1.5)
    pe.LightEmission = 1
    pe.Parent = torso
    task.delay(3.5, function()
        pe.Enabled = false
        Debris:AddItem(pe, 2)
    end)
 
    -- Gerakan melompat meriah pada karakter pemberi & penerima
    local hum = char:FindFirstChildOfClass("Humanoid")
    if hum then
        task.spawn(function()
            for _ = 1, 3 do
                hum.Jump = true
                task.wait(0.65)
            end
        end)
    end
end
 
celebrationEffect.OnClientEvent:Connect(function(info)
    if type(info) ~= "table" then
        return
    end
    local isGrand = (tonumber(info.coins) or 0) >= 1000
    celebrateBanner.BackgroundColor3 = isGrand and Color3.fromRGB(162, 106, 16) or Color3.fromRGB(120, 42, 148)
    celebrateBanner.Text = string.format(
    "✨ %s memberi %s komentar %s (%d Sen)!\n\"%s\"",
    tostring(info.giverName),
    tostring(info.receiverName),
    tostring(info.tier),
    tonumber(info.coins) or 500,
    tostring(info.text)
    )
    celebrateBanner.Visible = true
    task.delay(6, function()
        celebrateBanner.Visible = false
    end)
 
    -- Suara meriah
    local sfx = Instance.new("Sound")
    sfx.SoundId = isGrand and "rbxassetid://9125402735" or "rbxassetid://9120386436"
    sfx.Volume = 0.75
    sfx.Parent = gui
    sfx:Play()
    Debris:AddItem(sfx, 6)
 
    local col = isGrand
    and ColorSequence.new(Color3.fromRGB(250, 204, 21), Color3.fromRGB(255, 255, 255))
    or ColorSequence.new(Color3.fromRGB(232, 121, 249), Color3.fromRGB(125, 211, 252))
 
    local giver = Players:GetPlayerByUserId(tonumber(info.giverUserId))
    local receiver = Players:GetPlayerByUserId(tonumber(info.receiverUserId))
    if giver and giver.Character then
        spawnSparkleBurst(giver.Character, col)
    end
    if receiver and receiver.Character and receiver ~= giver then
        spawnSparkleBurst(receiver.Character, col)
    end
end)

