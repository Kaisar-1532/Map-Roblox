--!strict
-- LocalScript: StarterPlayer > StarterPlayerScripts > LocalScript_mancing
-- Sistem Memancing gaya Fishing Planet yang terintegrasi penuh dengan Suasana & Toko Pancing:
--  1) HUD rapi anti-tabrakan dengan Hotbar & tombol HP (Kontrol lempar/reel hanya muncul saat memegang Joran)
--  2) Toko Peralatan (termasuk upgrade Ember), Meja Rakit 5 Komponen, & Meja Jual Ikan hanya terbuka di Pondok Toko Pancing
--  3) Inventory Ember Ikan dengan kapasitas berat maksimal (kg) + Tool 3D Ember & Ikan bisa dipegang (skala sesuai kg)
--  4) Model Ikan 3D detail (FishModelBuilder) berenang/berontak + Animasi karakter R6/R15 lengkap saat memancing

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ProximityPromptService = game:GetService("ProximityPromptService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local FishingCatalog = require(ReplicatedStorage:WaitForChild("FishingCatalog", 20))
local FishModelBuilder = require(ReplicatedStorage:WaitForChild("FishModelBuilder", 20))

local remotes = ReplicatedStorage:WaitForChild("FishingRemotes", 20)
local shopAction = remotes:WaitForChild("ShopAction") :: RemoteEvent
local rigAction = remotes:WaitForChild("RigAction") :: RemoteEvent
local fishingAction = remotes:WaitForChild("FishingAction") :: RemoteEvent
local stateSync = remotes:WaitForChild("StateSync") :: RemoteEvent

local TOKO_POS = Vector3.new(-25, 2.6, 2)

local bukaMenu = player:FindFirstChild("BukaMenu") :: StringValue?
if not bukaMenu then
	bukaMenu = player:WaitForChild("BukaMenu", 5) :: StringValue?
end
if not bukaMenu then
	local sv = Instance.new("StringValue")
	sv.Name = "BukaMenu"
	sv.Value = ""
	sv.Parent = player
	bukaMenu = sv
end

-- ===== STATE LOKAL =====
local currentCoins = tonumber(player:GetAttribute("Coins")) or 50
local currentProfile: any = nil
local isRigReady = false
local missingParts: { string } = { "Tongkat Pancing", "Reel", "Tali Pancing", "Kail Pancing", "Umpan" }
local bucketWeightKg = 0
local bucketMaxKg = 15.0
local bucketName = "Ember Kayu Pemula (15 kg)"

-- "idle" | "charging" | "casting" | "waiting" | "bite" | "fighting" | "result"
local fishState = "idle"
local castAnimTimer = 0
local chargePower = 0
local chargeDir = 1
local isHoldingAction = false

local castOriginWorld = Vector3.zero
local bobberPos = Vector3.zero
local pendingFish: any = nil
local fightData = {
	distanceM = 15,
	maxDistanceM = 20,
	tension = 0,
	rodLoad = 0,
	dragPct = 50,
	stamina = 50,
	maxStamina = 50,
	mood = "Menarik",
	moodTimer = 2.0,
	biteDeadline = 0,
	peakTension = 0,
}

-- ===== SFX MEMANCING =====
local audioFolder = Instance.new("Folder")
audioFolder.Name = "FishingSfx"
audioFolder.Parent = workspace

local sounds = {} :: { [string]: Sound }
local function createSfx(name: string, id: string, vol: number): Sound
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = id
	s.Volume = vol
	s.Parent = audioFolder
	sounds[name] = s
	return s
end

createSfx("Splash", FishingCatalog.SOUND_IDS.Splash, 0.45)
createSfx("ReelClick", FishingCatalog.SOUND_IDS.ReelClick, 0.32)
createSfx("CastWhoosh", FishingCatalog.SOUND_IDS.CastWhoosh, 0.4)
createSfx("LineSnap", FishingCatalog.SOUND_IDS.LineSnap, 0.5)
createSfx("BiteChime", FishingCatalog.SOUND_IDS.BiteChime, 0.5)
createSfx("CatchFanfare", FishingCatalog.SOUND_IDS.CatchFanfare, 0.55)

local function playOneShot(name: string, pitch: number?, volOverride: number?)
	if player:GetAttribute("MuteSuaraCuaca") == true then
		return
	end
	local s = sounds[name]
	if not s then
		return
	end
	pcall(function()
		s.PlaybackSpeed = pitch or 1
		if volOverride then
			s.Volume = volOverride
		end
		s:Play()
	end)
end

-- ===== HELPER TOOL AKTIF DI TANGAN =====
local function getEquippedRodTool(): Tool?
	local char = player.Character
	if not char then return nil end
	for _, ch in ipairs(char:GetChildren()) do
		if ch:IsA("Tool") and ch:GetAttribute("IsFishingRodTool") then
			return ch
		end
	end
	return nil
end

local function getEquippedHeldFish(): Tool?
	local char = player.Character
	if not char then return nil end
	for _, ch in ipairs(char:GetChildren()) do
		if ch:IsA("Tool") and ch:GetAttribute("IsHeldFishTool") then
			return ch
		end
	end
	return nil
end

-- ===== CLEAN OLD GUI =====
local oldGui = playerGui:FindFirstChild("FishingGui")
if oldGui then
	oldGui:Destroy()
end

local gui = Instance.new("ScreenGui")
gui.Name = "FishingGui"
gui.ResetOnSpawn = false
gui.DisplayOrder = 14
gui.Parent = playerGui

local function addCorner(inst: GuiObject, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = inst
	return c
end

local function addStroke(inst: GuiObject, color: Color3, thickness: number?, trans: number?)
	local st = Instance.new("UIStroke")
	st.Color = color
	st.Thickness = thickness or 1.2
	st.Transparency = trans or 0.3
	st.Parent = inst
	return st
end

-- ===== TOAST NOTIFIKASI =====
local toastLbl = Instance.new("TextLabel")
toastLbl.AnchorPoint = Vector2.new(0.5, 0)
toastLbl.Position = UDim2.new(0.5, 0, 0, 56)
toastLbl.Size = UDim2.new(0, 420, 0, 38)
toastLbl.BackgroundColor3 = Color3.fromRGB(16, 22, 30)
toastLbl.BackgroundTransparency = 0.08
toastLbl.TextColor3 = Color3.fromRGB(240, 248, 255)
toastLbl.Font = Enum.Font.GothamBold
toastLbl.TextSize = 13
toastLbl.TextWrapped = true
toastLbl.Visible = false
toastLbl.ZIndex = 30
toastLbl.Parent = gui
addCorner(toastLbl, 10)
local toastStroke = addStroke(toastLbl, Color3.fromRGB(80, 175, 220), 1.5, 0.2)

local toastId = 0
local function showToast(msg: string, kind: string?)
	toastId += 1
	local myId = toastId
	toastLbl.Text = msg
	if kind == "error" then
		toastStroke.Color = Color3.fromRGB(235, 85, 85)
		toastLbl.TextColor3 = Color3.fromRGB(255, 195, 195)
	elseif kind == "success" then
		toastStroke.Color = Color3.fromRGB(75, 215, 145)
		toastLbl.TextColor3 = Color3.fromRGB(210, 255, 228)
	else
		toastStroke.Color = Color3.fromRGB(85, 180, 230)
		toastLbl.TextColor3 = Color3.fromRGB(235, 245, 255)
	end
	toastLbl.Visible = true
	task.delay(3.8, function()
		if toastId == myId then
			toastLbl.Visible = false
		end
	end)
end

-- ===== PANEL STATUS KIRI ATAS (DI BAWAH FPS BAR, TIDAK MENUTUPI HOTBAR / TOMBOL HP) =====
local topLeftCard = Instance.new("Frame")
topLeftCard.Position = UDim2.new(0, 14, 0, 88)
topLeftCard.Size = UDim2.new(0, 242, 0, 96)
topLeftCard.BackgroundColor3 = Color3.fromRGB(14, 20, 28)
topLeftCard.BackgroundTransparency = 0.14
topLeftCard.Parent = gui
addCorner(topLeftCard, 10)
addStroke(topLeftCard, Color3.fromRGB(70, 145, 190), 1.2, 0.35)

local rigStatusBtn = Instance.new("TextButton")
rigStatusBtn.Position = UDim2.new(0, 6, 0, 6)
rigStatusBtn.Size = UDim2.new(1, -12, 0, 28)
rigStatusBtn.BackgroundColor3 = Color3.fromRGB(108, 52, 42)
rigStatusBtn.TextColor3 = Color3.fromRGB(255, 215, 185)
rigStatusBtn.Font = Enum.Font.GothamBold
rigStatusBtn.TextSize = 11
rigStatusBtn.Text = "📍 Ke Toko Pancing (Rakit 0/5)"
rigStatusBtn.Parent = topLeftCard
addCorner(rigStatusBtn, 7)

local btnEmber = Instance.new("TextButton")
btnEmber.Position = UDim2.new(0, 6, 0, 38)
btnEmber.Size = UDim2.new(0.57, 0, 0, 30)
btnEmber.BackgroundColor3 = Color3.fromRGB(40, 112, 82)
btnEmber.TextColor3 = Color3.fromRGB(242, 252, 246)
btnEmber.Font = Enum.Font.GothamBold
btnEmber.TextSize = 11
btnEmber.Text = "🪣 0.0 / 15 kg"
btnEmber.Parent = topLeftCard
addCorner(btnEmber, 7)

local btnIkan = Instance.new("TextButton")
btnIkan.AnchorPoint = Vector2.new(1, 0)
btnIkan.Position = UDim2.new(1, -6, 0, 38)
btnIkan.Size = UDim2.new(0.38, 0, 0, 30)
btnIkan.BackgroundColor3 = Color3.fromRGB(62, 82, 132)
btnIkan.TextColor3 = Color3.fromRGB(240, 246, 255)
btnIkan.Font = Enum.Font.GothamBold
btnIkan.TextSize = 11
btnIkan.Text = "📖 Ikan"
btnIkan.Parent = topLeftCard
addCorner(btnIkan, 7)

local durStatusLbl = Instance.new("TextLabel")
durStatusLbl.Position = UDim2.new(0, 6, 0, 72)
durStatusLbl.Size = UDim2.new(1, -12, 0, 18)
durStatusLbl.BackgroundColor3 = Color3.fromRGB(22, 30, 42)
durStatusLbl.TextColor3 = Color3.fromRGB(185, 215, 238)
durStatusLbl.Font = Enum.Font.GothamBold
durStatusLbl.TextSize = 10
durStatusLbl.Text = "Ketahanan: Joran -% • Reel -% • Tali -%"
durStatusLbl.Parent = topLeftCard
addCorner(durStatusLbl, 5)

-- Panduan Beam menuju Pondok Toko Pancing saat tombol status diklik
local guideBeam: Beam? = nil
local guidePart: Part? = nil
local function toggleTokoGuide()
	if guideBeam then
		guideBeam:Destroy()
		guideBeam = nil
		if guidePart then guidePart:Destroy() guidePart = nil end
		showToast("Penunjuk arah ke Toko Pancing dimatikan.", "info")
		return
	end
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then return end

	local a0 = Instance.new("Attachment")
	a0.Parent = hrp

	local gp = Instance.new("Part")
	gp.Name = "TokoGuideTarget"
	gp.Size = Vector3.new(1, 1, 1)
	gp.Position = TOKO_POS + Vector3.new(0, 2, 0)
	gp.Anchored = true
	gp.CanCollide = false
	gp.CanQuery = false
	gp.Transparency = 1
	gp.Parent = workspace

	local a1 = Instance.new("Attachment")
	a1.Parent = gp

	local bm = Instance.new("Beam")
	bm.Attachment0 = a0
	bm.Attachment1 = a1
	bm.Width0 = 0.45
	bm.Width1 = 0.45
	bm.Color = ColorSequence.new(Color3.fromRGB(255, 212, 85))
	bm.FaceCamera = true
	bm.Parent = gp

	guidePart = gp
	guideBeam = bm
	showToast("Ikuti garis emas ke Pondok Toko Pancing di sebelah kiri dermaga!", "info")
	task.delay(14, function()
		if guideBeam == bm then
			bm:Destroy()
			gp:Destroy()
			a0:Destroy()
			guideBeam = nil
			guidePart = nil
		end
	end)
end

rigStatusBtn.Activated:Connect(toggleTokoGuide)

-- ===== KONTROL MEMANCING DI ATAS HOTBAR (Y = -92) =====
local fightPanel = Instance.new("Frame")
fightPanel.AnchorPoint = Vector2.new(0.5, 1)
fightPanel.Position = UDim2.new(0.5, 0, 1, -152)
fightPanel.Size = UDim2.new(0, 356, 0, 150)
fightPanel.BackgroundColor3 = Color3.fromRGB(14, 19, 27)
fightPanel.BackgroundTransparency = 0.08
fightPanel.Visible = false
fightPanel.Parent = gui
addCorner(fightPanel, 12)
addStroke(fightPanel, Color3.fromRGB(70, 165, 215), 1.4, 0.25)

local fightHeader = Instance.new("TextLabel")
fightHeader.Position = UDim2.new(0, 12, 0, 6)
fightHeader.Size = UDim2.new(1, -135, 0, 22)
fightHeader.BackgroundTransparency = 1
fightHeader.TextColor3 = Color3.fromRGB(255, 226, 135)
fightHeader.Font = Enum.Font.GothamBlack
fightHeader.TextSize = 13
fightHeader.TextXAlignment = Enum.TextXAlignment.Left
fightHeader.Text = "🐟 Ikan Menyambar!"
fightHeader.Parent = fightPanel

local moodLbl = Instance.new("TextLabel")
moodLbl.AnchorPoint = Vector2.new(1, 0)
moodLbl.Position = UDim2.new(1, -12, 0, 6)
moodLbl.Size = UDim2.new(0, 118, 0, 22)
moodLbl.BackgroundTransparency = 1
moodLbl.TextColor3 = Color3.fromRGB(255, 120, 120)
moodLbl.Font = Enum.Font.GothamBold
moodLbl.TextSize = 11
moodLbl.TextXAlignment = Enum.TextXAlignment.Right
moodLbl.Text = "MENARIK!"
moodLbl.Parent = fightPanel

local function createMeter(yPos: number, title: string, fillColor: Color3, hasDangerTick: boolean?)
	local lbl = Instance.new("TextLabel")
	lbl.Position = UDim2.new(0, 12, 0, yPos)
	lbl.Size = UDim2.new(0.55, 0, 0, 16)
	lbl.BackgroundTransparency = 1
	lbl.TextColor3 = Color3.fromRGB(198, 214, 228)
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 11
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Text = title
	lbl.Parent = fightPanel

	local valLbl = Instance.new("TextLabel")
	valLbl.AnchorPoint = Vector2.new(1, 0)
	valLbl.Position = UDim2.new(1, -12, 0, yPos)
	valLbl.Size = UDim2.new(0.35, 0, 0, 16)
	valLbl.BackgroundTransparency = 1
	valLbl.TextColor3 = Color3.fromRGB(240, 246, 255)
	valLbl.Font = Enum.Font.GothamBold
	valLbl.TextSize = 11
	valLbl.TextXAlignment = Enum.TextXAlignment.Right
	valLbl.Text = "0%"
	valLbl.Parent = fightPanel

	local track = Instance.new("Frame")
	track.Position = UDim2.new(0, 12, 0, yPos + 17)
	track.Size = UDim2.new(1, -24, 0, 10)
	track.BackgroundColor3 = Color3.fromRGB(32, 40, 52)
	track.BorderSizePixel = 0
	track.Parent = fightPanel
	addCorner(track, 5)

	local fill = Instance.new("Frame")
	fill.Size = UDim2.new(0, 0, 1, 0)
	fill.BackgroundColor3 = fillColor
	fill.BorderSizePixel = 0
	fill.Parent = track
	addCorner(fill, 5)

	if hasDangerTick then
		local danger = Instance.new("Frame")
		danger.Position = UDim2.new(0.85, 0, 0, -1)
		danger.Size = UDim2.new(0, 2, 1, 2)
		danger.BackgroundColor3 = Color3.fromRGB(255, 80, 80)
		danger.BorderSizePixel = 0
		danger.ZIndex = 3
		danger.Parent = track
	end

	return fill, valLbl
end

local tensionFill, tensionValLbl = createMeter(30, "Tegangan Tali (Putus 100%)", Color3.fromRGB(70, 210, 130), true)
local rodLoadFill, rodLoadValLbl = createMeter(60, "Beban Joran", Color3.fromRGB(95, 175, 245), false)
local staminaFill, staminaValLbl = createMeter(90, "Stamina Ikan", Color3.fromRGB(245, 186, 68), false)

local dragRow = Instance.new("Frame")
dragRow.Position = UDim2.new(0, 12, 0, 121)
dragRow.Size = UDim2.new(1, -24, 0, 24)
dragRow.BackgroundTransparency = 1
dragRow.Parent = fightPanel

local btnDragDown = Instance.new("TextButton")
btnDragDown.Size = UDim2.new(0, 80, 1, 0)
btnDragDown.BackgroundColor3 = Color3.fromRGB(48, 62, 82)
btnDragDown.TextColor3 = Color3.new(1, 1, 1)
btnDragDown.Font = Enum.Font.GothamBold
btnDragDown.TextSize = 11
btnDragDown.Text = "Q: Rem -"
btnDragDown.Parent = dragRow
addCorner(btnDragDown, 6)

local dragLbl = Instance.new("TextLabel")
dragLbl.Position = UDim2.new(0, 84, 0, 0)
dragLbl.Size = UDim2.new(1, -168, 1, 0)
dragLbl.BackgroundTransparency = 1
dragLbl.TextColor3 = Color3.fromRGB(235, 245, 255)
dragLbl.Font = Enum.Font.GothamBold
dragLbl.TextSize = 12
dragLbl.Text = "Rem Reel: 50%"
dragLbl.Parent = dragRow

local btnDragUp = Instance.new("TextButton")
btnDragUp.AnchorPoint = Vector2.new(1, 0)
btnDragUp.Position = UDim2.new(1, 0, 0, 0)
btnDragUp.Size = UDim2.new(0, 80, 1, 0)
btnDragUp.BackgroundColor3 = Color3.fromRGB(48, 62, 82)
btnDragUp.TextColor3 = Color3.new(1, 1, 1)
btnDragUp.Font = Enum.Font.GothamBold
btnDragUp.TextSize = 11
btnDragUp.Text = "E: Rem +"
btnDragUp.Parent = dragRow
addCorner(btnDragUp, 6)

-- Power Charge Bar
local powerBarBg = Instance.new("Frame")
powerBarBg.AnchorPoint = Vector2.new(0.5, 1)
powerBarBg.Position = UDim2.new(0.5, 0, 1, -148)
powerBarBg.Size = UDim2.new(0, 260, 0, 22)
powerBarBg.BackgroundColor3 = Color3.fromRGB(16, 22, 30)
powerBarBg.Visible = false
powerBarBg.Parent = gui
addCorner(powerBarBg, 8)
addStroke(powerBarBg, Color3.fromRGB(255, 210, 95), 1.5, 0.2)

local powerBarFill = Instance.new("Frame")
powerBarFill.Size = UDim2.new(0, 0, 1, 0)
powerBarFill.BackgroundColor3 = Color3.fromRGB(78, 214, 140)
powerBarFill.BorderSizePixel = 0
powerBarFill.Parent = powerBarBg
addCorner(powerBarFill, 8)

local powerBarText = Instance.new("TextLabel")
powerBarText.Size = UDim2.fromScale(1, 1)
powerBarText.BackgroundTransparency = 1
powerBarText.TextColor3 = Color3.new(1, 1, 1)
powerBarText.Font = Enum.Font.GothamBlack
powerBarText.TextSize = 11
powerBarText.Text = "DAYA LEMPAR: 0%"
powerBarText.ZIndex = 2
powerBarText.Parent = powerBarBg

-- Tombol Aksi Memancing (Tepat DI ATAS Hotbar, hanya tampil saat memegang Joran Pancing!)
local mainActionBtn = Instance.new("TextButton")
mainActionBtn.AnchorPoint = Vector2.new(0.5, 1)
mainActionBtn.Position = UDim2.new(0.5, 0, 1, -92)
mainActionBtn.Size = UDim2.new(0, 270, 0, 48)
mainActionBtn.BackgroundColor3 = Color3.fromRGB(28, 126, 152)
mainActionBtn.TextColor3 = Color3.new(1, 1, 1)
mainActionBtn.Font = Enum.Font.GothamBlack
mainActionBtn.TextSize = 13
mainActionBtn.Text = "🎣 TAHAN [F] / KLIK LEMPAR"
mainActionBtn.Visible = false
mainActionBtn.Parent = gui
addCorner(mainActionBtn, 12)
addStroke(mainActionBtn, Color3.fromRGB(145, 225, 255), 1.5, 0.35)

-- ===== MODAL CONTAINER =====
local modalFrame = Instance.new("Frame")
modalFrame.AnchorPoint = Vector2.new(0.5, 0.5)
modalFrame.Position = UDim2.new(0.5, 0, 0.5, -14)
modalFrame.Size = UDim2.new(0, 580, 0, 400)
modalFrame.BackgroundColor3 = Color3.fromRGB(15, 21, 30)
modalFrame.BackgroundTransparency = 0.04
modalFrame.Visible = false
modalFrame.ZIndex = 20
modalFrame.Parent = gui
addCorner(modalFrame, 14)
addStroke(modalFrame, Color3.fromRGB(76, 164, 215), 1.6, 0.2)

local modalTitle = Instance.new("TextLabel")
modalTitle.Position = UDim2.new(0, 16, 0, 10)
modalTitle.Size = UDim2.new(1, -180, 0, 28)
modalTitle.BackgroundTransparency = 1
modalTitle.TextColor3 = Color3.fromRGB(255, 224, 130)
modalTitle.Font = Enum.Font.GothamBlack
modalTitle.TextSize = 16
modalTitle.TextXAlignment = Enum.TextXAlignment.Left
modalTitle.ZIndex = 21
modalTitle.Parent = modalFrame

local modalCoins = Instance.new("TextLabel")
modalCoins.AnchorPoint = Vector2.new(1, 0)
modalCoins.Position = UDim2.new(1, -50, 0, 12)
modalCoins.Size = UDim2.new(0, 126, 0, 24)
modalCoins.BackgroundColor3 = Color3.fromRGB(32, 48, 40)
modalCoins.TextColor3 = Color3.fromRGB(145, 245, 175)
modalCoins.Font = Enum.Font.GothamBold
modalCoins.TextSize = 12
modalCoins.Text = "💰 50 Sen"
modalCoins.ZIndex = 21
modalCoins.Parent = modalFrame
addCorner(modalCoins, 7)

local modalCloseBtn = Instance.new("TextButton")
modalCloseBtn.AnchorPoint = Vector2.new(1, 0)
modalCloseBtn.Position = UDim2.new(1, -12, 0, 10)
modalCloseBtn.Size = UDim2.new(0, 30, 0, 28)
modalCloseBtn.BackgroundColor3 = Color3.fromRGB(175, 58, 58)
modalCloseBtn.TextColor3 = Color3.new(1, 1, 1)
modalCloseBtn.Font = Enum.Font.GothamBlack
modalCloseBtn.TextSize = 14
modalCloseBtn.Text = "✕"
modalCloseBtn.ZIndex = 21
modalCloseBtn.Parent = modalFrame
addCorner(modalCloseBtn, 7)

local subBar = Instance.new("Frame")
subBar.Position = UDim2.new(0, 14, 0, 44)
subBar.Size = UDim2.new(1, -28, 0, 34)
subBar.BackgroundTransparency = 1
subBar.ZIndex = 21
subBar.Parent = modalFrame

local modalScroll = Instance.new("ScrollingFrame")
modalScroll.Position = UDim2.new(0, 14, 0, 84)
modalScroll.Size = UDim2.new(1, -28, 1, -98)
modalScroll.BackgroundColor3 = Color3.fromRGB(11, 16, 24)
modalScroll.BorderSizePixel = 0
modalScroll.ScrollBarThickness = 6
modalScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
modalScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
modalScroll.ZIndex = 21
modalScroll.Parent = modalFrame
addCorner(modalScroll, 10)

local scrollList = Instance.new("UIListLayout")
scrollList.Padding = UDim.new(0, 8)
scrollList.Parent = modalScroll

local scrollPad = Instance.new("UIPadding")
scrollPad.PaddingTop = UDim.new(0, 8)
scrollPad.PaddingBottom = UDim.new(0, 8)
scrollPad.PaddingLeft = UDim.new(0, 8)
scrollPad.PaddingRight = UDim.new(0, 8)
scrollPad.Parent = modalScroll

-- ===== MODAL HASIL TANGKAPAN =====
local catchModal = Instance.new("Frame")
catchModal.AnchorPoint = Vector2.new(0.5, 0.5)
catchModal.Position = UDim2.new(0.5, 0, 0.5, -10)
catchModal.Size = UDim2.new(0, 390, 0, 246)
catchModal.BackgroundColor3 = Color3.fromRGB(16, 24, 34)
catchModal.Visible = false
catchModal.ZIndex = 25
catchModal.Parent = gui
addCorner(catchModal, 14)
local catchStroke = addStroke(catchModal, Color3.fromRGB(255, 200, 75), 2, 0.1)

local catchTitle = Instance.new("TextLabel")
catchTitle.Position = UDim2.new(0, 16, 0, 10)
catchTitle.Size = UDim2.new(1, -32, 0, 26)
catchTitle.BackgroundTransparency = 1
catchTitle.TextColor3 = Color3.fromRGB(255, 224, 120)
catchTitle.Font = Enum.Font.GothamBlack
catchTitle.TextSize = 16
catchTitle.Text = "🎉 TANGKAPAN BERHASIL!"
catchTitle.ZIndex = 26
catchTitle.Parent = catchModal

local catchInfo = Instance.new("TextLabel")
catchInfo.Position = UDim2.new(0, 16, 0, 42)
catchInfo.Size = UDim2.new(1, -32, 0, 122)
catchInfo.BackgroundColor3 = Color3.fromRGB(22, 32, 46)
catchInfo.TextColor3 = Color3.fromRGB(240, 248, 255)
catchInfo.Font = Enum.Font.GothamBold
catchInfo.TextSize = 13
catchInfo.TextWrapped = true
catchInfo.ZIndex = 26
catchInfo.Parent = catchModal
addCorner(catchInfo, 10)

local btnCatchKeep = Instance.new("TextButton")
btnCatchKeep.Position = UDim2.new(0, 16, 1, -56)
btnCatchKeep.Size = UDim2.new(0.32, 0, 0, 42)
btnCatchKeep.BackgroundColor3 = Color3.fromRGB(40, 148, 92)
btnCatchKeep.TextColor3 = Color3.new(1, 1, 1)
btnCatchKeep.Font = Enum.Font.GothamBlack
btnCatchKeep.TextSize = 12
btnCatchKeep.Text = "🪣 Simpan"
btnCatchKeep.ZIndex = 26
btnCatchKeep.Parent = catchModal
addCorner(btnCatchKeep, 9)

local btnCatchHold = Instance.new("TextButton")
btnCatchHold.AnchorPoint = Vector2.new(0.5, 0)
btnCatchHold.Position = UDim2.new(0.5, 0, 1, -56)
btnCatchHold.Size = UDim2.new(0.31, 0, 0, 42)
btnCatchHold.BackgroundColor3 = Color3.fromRGB(54, 124, 184)
btnCatchHold.TextColor3 = Color3.new(1, 1, 1)
btnCatchHold.Font = Enum.Font.GothamBlack
btnCatchHold.TextSize = 12
btnCatchHold.Text = "✋ Pegang"
btnCatchHold.ZIndex = 26
btnCatchHold.Parent = catchModal
addCorner(btnCatchHold, 9)

local btnCatchRelease = Instance.new("TextButton")
btnCatchRelease.AnchorPoint = Vector2.new(1, 0)
btnCatchRelease.Position = UDim2.new(1, -16, 1, -56)
btnCatchRelease.Size = UDim2.new(0.28, 0, 0, 42)
btnCatchRelease.BackgroundColor3 = Color3.fromRGB(108, 72, 62)
btnCatchRelease.TextColor3 = Color3.new(1, 1, 1)
btnCatchRelease.Font = Enum.Font.GothamBlack
btnCatchRelease.TextSize = 12
btnCatchRelease.Text = "🌊 Lepas"
btnCatchRelease.ZIndex = 26
btnCatchRelease.Parent = catchModal
addCorner(btnCatchRelease, 9)

-- ===== RENDER MODAL =====
local activeShopTab = "rod"
local activeModalKind = ""

local function clearChildren(parent: Instance, keepClasses: { string }?)
	for _, ch in ipairs(parent:GetChildren()) do
		local keep = false
		if keepClasses then
			for _, cls in ipairs(keepClasses) do
				if ch:IsA(cls) then
					keep = true
					break
				end
			end
		end
		if not keep then
			ch:Destroy()
		end
	end
end

local function hasOwned(list: { string }?, id: string): boolean
	if not list then return false end
	for _, v in ipairs(list) do
		if v == id then return true end
	end
	return false
end


local function getDurInfo(cat: string, itemId: string?): (number, number, number)
	if not itemId or not currentProfile or not currentProfile.durability then
		local maxD = itemId and FishingCatalog.GetMaxDurability(cat, itemId) or 100
		return maxD, maxD, 100
	end
	local maxD = FishingCatalog.GetMaxDurability(cat, itemId)
	local cur = currentProfile.durability[itemId]
	if cur == nil then
		cur = maxD
	end
	cur = math.clamp(tonumber(cur) or maxD, 0, maxD)
	local pct = math.clamp(math.round((cur / math.max(1, maxD)) * 100), 0, 100)
	return cur, maxD, pct
end

local function computeTotalRepairCost(): number
	if not currentProfile then return 0 end
	local total = 0
	local groups = {
		{ cat = "rod", list = currentProfile.ownedRods },
		{ cat = "reel", list = currentProfile.ownedReels },
		{ cat = "line", list = currentProfile.ownedLines },
	}
	for _, g in ipairs(groups) do
		for _, id in ipairs(g.list or {}) do
			local cur, maxD = getDurInfo(g.cat, id)
			if cur < maxD then
				total += FishingCatalog.GetRepairCost(g.cat, id, cur)
			end
		end
	end
	return total
end

local function renderModalContent()
	modalCoins.Text = "💰 " .. tostring(currentCoins) .. " Sen"
	clearChildren(subBar)
	clearChildren(modalScroll, { "UIListLayout", "UIPadding" })

	if not currentProfile then return end

	if activeModalKind == "mancing_toko" then
		modalTitle.Text = "🛒 Toko Peralatan, Umpan & Ember"
		local lay = Instance.new("UIListLayout")
		lay.FillDirection = Enum.FillDirection.Horizontal
		lay.Padding = UDim.new(0, 5)
		lay.Parent = subBar

		local tabs = {
			{ id = "rod", label = "Tongkat" },
			{ id = "reel", label = "Reel" },
			{ id = "line", label = "Tali" },
			{ id = "hook", label = "Kail" },
			{ id = "bait", label = "Umpan" },
			{ id = "bucket", label = "Ember" },
		}
		for _, t in ipairs(tabs) do
			local tb = Instance.new("TextButton")
			tb.Size = UDim2.new(0.156, 0, 1, 0)
			tb.BackgroundColor3 = (activeShopTab == t.id) and Color3.fromRGB(48, 148, 188) or Color3.fromRGB(30, 40, 54)
			tb.TextColor3 = Color3.new(1, 1, 1)
			tb.Font = Enum.Font.GothamBold
			tb.TextSize = 11
			tb.Text = t.label
			tb.ZIndex = 22
			tb.Parent = subBar
			addCorner(tb, 7)
			tb.Activated:Connect(function()
				activeShopTab = t.id
				renderModalContent()
			end)
		end

		local catalog = FishingCatalog.RODS
		local ownedList = currentProfile.ownedRods
		local equippedId = currentProfile.rig.rodId
		if activeShopTab == "reel" then
			catalog = FishingCatalog.REELS
			ownedList = currentProfile.ownedReels
			equippedId = currentProfile.rig.reelId
		elseif activeShopTab == "line" then
			catalog = FishingCatalog.LINES
			ownedList = currentProfile.ownedLines
			equippedId = currentProfile.rig.lineId
		elseif activeShopTab == "hook" then
			catalog = FishingCatalog.HOOKS
			ownedList = currentProfile.ownedHooks
			equippedId = currentProfile.rig.hookId
		elseif activeShopTab == "bait" then
			catalog = FishingCatalog.BAITS
			ownedList = nil
			equippedId = currentProfile.rig.baitId
		elseif activeShopTab == "bucket" then
			catalog = FishingCatalog.BUCKETS
			ownedList = currentProfile.ownedBuckets
			equippedId = currentProfile.bucketId
		end

		for _, item in ipairs(catalog) do
			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, 0, 0, 74)
			row.BackgroundColor3 = Color3.fromRGB(22, 30, 42)
			row.ZIndex = 22
			row.Parent = modalScroll
			addCorner(row, 9)

			local statText = ""
			if activeShopTab == "rod" then
				statText = string.format("Lempar Maks: %dm • Kekuatan: %dkg", item.maxCastDistance, item.maxLineWeightKg)
			elseif activeShopTab == "reel" then
				statText = string.format("Max Drag: %.1fkg • Kecepatan: %.1fx", item.maxDragKg, item.retrieveSpeed)
			elseif activeShopTab == "line" then
				statText = string.format("Daya Tahan Putus: %.1fkg", item.breakStrengthKg)
			elseif activeShopTab == "hook" then
				statText = string.format("Ikan: %.1f–%.1fkg • Hook +%d%%", item.minFishWeight, item.maxFishWeight, math.round(item.hookSetBonus * 100))
			elseif activeShopTab == "bucket" then
				statText = string.format("Kapasitas Maks: %.0f kg", item.maxWeightKg)
			else
				local qty = tonumber(currentProfile.baitInventory[item.id]) or 0
				statText = string.format("Isi +%d • Stok: %d • Langka +%d%%", item.packQty, qty, math.round(item.rarityBonus * 100))
			end

			local title = Instance.new("TextLabel")
			title.Position = UDim2.new(0, 12, 0, 6)
			title.Size = UDim2.new(1, -148, 0, 20)
			title.BackgroundTransparency = 1
			title.TextColor3 = Color3.fromRGB(245, 250, 255)
			title.Font = Enum.Font.GothamBlack
			title.TextSize = 13
			title.TextXAlignment = Enum.TextXAlignment.Left
			title.Text = item.name .. "  [" .. statText .. "]"
			title.TextTruncate = Enum.TextTruncate.AtEnd
			title.ZIndex = 23
			title.Parent = row

			local desc = Instance.new("TextLabel")
			desc.Position = UDim2.new(0, 12, 0, 28)
			desc.Size = UDim2.new(1, -148, 0, 38)
			desc.BackgroundTransparency = 1
			desc.TextColor3 = Color3.fromRGB(172, 190, 210)
			desc.Font = Enum.Font.Gotham
			desc.TextSize = 11
			desc.TextWrapped = true
			desc.TextXAlignment = Enum.TextXAlignment.Left
			desc.TextYAlignment = Enum.TextYAlignment.Top
			desc.Text = item.desc
			desc.ZIndex = 23
			desc.Parent = row

			local hasDurCat = (activeShopTab == "rod" or activeShopTab == "reel" or activeShopTab == "line")
			local ownedItem = hasDurCat and hasOwned(ownedList, item.id) or false
			local curD, maxD, durPct = getDurInfo(activeShopTab, item.id)
			local repairCost = ownedItem and FishingCatalog.GetRepairCost(activeShopTab, item.id, curD) or 0

			if ownedItem then
				title.Size = UDim2.new(1, -210, 0, 20)
				desc.Size = UDim2.new(1, -210, 0, 38)
				local durTag = (durPct <= 0) and " [💥 RUSAK 0%]" or (" [Ketahanan: " .. tostring(durPct) .. "%]")
				title.Text = item.name .. durTag .. "  [" .. statText .. "]"
				if durPct <= 0 then
					title.TextColor3 = Color3.fromRGB(255, 115, 115)
				elseif durPct < 30 then
					title.TextColor3 = Color3.fromRGB(255, 200, 105)
				end
			end

			if ownedItem and repairCost > 0 then
				local repBtn = Instance.new("TextButton")
				repBtn.AnchorPoint = Vector2.new(1, 0.5)
				repBtn.Position = UDim2.new(1, -124, 0.5, 0)
				repBtn.Size = UDim2.new(0, 80, 0, 40)
				repBtn.BackgroundColor3 = (durPct <= 0) and Color3.fromRGB(196, 66, 54) or Color3.fromRGB(178, 122, 34)
				repBtn.TextColor3 = Color3.new(1, 1, 1)
				repBtn.Font = Enum.Font.GothamBold
				repBtn.TextSize = 10
				repBtn.TextWrapped = true
				repBtn.Text = string.format("🔧 Servis\n(%d Sen)", repairCost)
				repBtn.ZIndex = 23
				repBtn.Parent = row
				addCorner(repBtn, 8)
				repBtn.Activated:Connect(function()
					shopAction:FireServer("RepairItem", activeShopTab, item.id)
				end)
			end

			local actBtn = Instance.new("TextButton")
			actBtn.AnchorPoint = Vector2.new(1, 0.5)
			actBtn.Position = UDim2.new(1, -10, 0.5, 0)
			actBtn.Size = UDim2.new(0, (ownedItem and repairCost > 0) and 108 or 124, 0, 40)
			actBtn.TextColor3 = Color3.new(1, 1, 1)
			actBtn.Font = Enum.Font.GothamBold
			actBtn.TextSize = 12
			actBtn.ZIndex = 23
			actBtn.Parent = row
			addCorner(actBtn, 8)

			if activeShopTab == "bait" then
				actBtn.BackgroundColor3 = Color3.fromRGB(42, 138, 92)
				actBtn.Text = string.format("Beli +%d (%d Sen)", item.packQty, item.price)
				actBtn.Activated:Connect(function()
					shopAction:FireServer("BuyItem", "bait", item.id)
				end)
			else
				local owned = hasOwned(ownedList, item.id)
				if owned and equippedId == item.id then
					if hasDurCat and durPct <= 0 then
						actBtn.BackgroundColor3 = Color3.fromRGB(132, 46, 46)
						actBtn.Text = "💥 Rusak (0%)"
					else
						actBtn.BackgroundColor3 = Color3.fromRGB(54, 72, 92)
						actBtn.Text = "✅ Dipakai"
					end
				elseif owned then
					actBtn.BackgroundColor3 = Color3.fromRGB(52, 122, 178)
					actBtn.Text = activeShopTab == "bucket" and "Pakai Ember" or "Pasang"
					actBtn.Activated:Connect(function()
						if activeShopTab == "bucket" then
							shopAction:FireServer("BuyItem", "bucket", item.id)
						else
							rigAction:FireServer("EquipPart", activeShopTab, item.id)
						end
					end)
				else
					actBtn.BackgroundColor3 = Color3.fromRGB(196, 130, 38)
					actBtn.Text = string.format("Beli (%d Sen)", item.price)
					actBtn.Activated:Connect(function()
						shopAction:FireServer("BuyItem", activeShopTab, item.id)
					end)
				end
			end
		end

	elseif activeModalKind == "mancing_rakit" then
		modalTitle.Text = "🔧 Meja Rakit Joran (5 Komponen Wajib)"
		local totalRep = computeTotalRepairCost()
		local banner = Instance.new("TextLabel")
		banner.Size = UDim2.new(totalRep > 0 and 0.44 or 0.66, 0, 1, 0)
		banner.BackgroundColor3 = isRigReady and Color3.fromRGB(32, 96, 66) or Color3.fromRGB(118, 56, 42)
		banner.TextColor3 = Color3.new(1, 1, 1)
		banner.Font = Enum.Font.GothamBold
		banner.TextSize = 11
		banner.Text = isRigReady and "✅ Joran lengkap! Pilih '🎣 Joran Pancing' di hotbar bawah." or ("⚠️ Kurang: " .. table.concat(missingParts, ", "))
		banner.TextWrapped = true
		banner.ZIndex = 22
		banner.Parent = subBar
		addCorner(banner, 7)

		if totalRep > 0 then
			local repAllBtn = Instance.new("TextButton")
			repAllBtn.AnchorPoint = Vector2.new(1, 0)
			repAllBtn.Position = UDim2.new(0.73, 0, 0, 0)
			repAllBtn.Size = UDim2.new(0.27, 0, 1, 0)
			repAllBtn.BackgroundColor3 = Color3.fromRGB(192, 98, 38)
			repAllBtn.TextColor3 = Color3.new(1, 1, 1)
			repAllBtn.Font = Enum.Font.GothamBold
			repAllBtn.TextSize = 10
			repAllBtn.TextWrapped = true
			repAllBtn.Text = string.format("🛠️ Servis Semua (%d)", totalRep)
			repAllBtn.ZIndex = 22
			repAllBtn.Parent = subBar
			addCorner(repAllBtn, 7)
			repAllBtn.Activated:Connect(function()
				shopAction:FireServer("RepairAll")
			end)
		end

		local autoBtn = Instance.new("TextButton")
		autoBtn.AnchorPoint = Vector2.new(1, 0)
		autoBtn.Position = UDim2.new(1, 0, 0, 0)
		autoBtn.Size = UDim2.new(totalRep > 0 and 0.25 or 0.32, 0, 1, 0)
		autoBtn.BackgroundColor3 = Color3.fromRGB(50, 134, 184)
		autoBtn.TextColor3 = Color3.new(1, 1, 1)
		autoBtn.Font = Enum.Font.GothamBold
		autoBtn.TextSize = 11
		autoBtn.Text = "⚡ Rakit Otomatis"
		autoBtn.ZIndex = 22
		autoBtn.Parent = subBar
		addCorner(autoBtn, 7)
		autoBtn.Activated:Connect(function()
			rigAction:FireServer("AutoEquipBest")
		end)

		local slots = {
			{ key = "rod", label = "1. Tongkat Pancing", map = FishingCatalog.RODS_BY_ID, owned = currentProfile.ownedRods, curId = currentProfile.rig.rodId },
			{ key = "reel", label = "2. Reel Pancing", map = FishingCatalog.REELS_BY_ID, owned = currentProfile.ownedReels, curId = currentProfile.rig.reelId },
			{ key = "line", label = "3. Tali Pancing", map = FishingCatalog.LINES_BY_ID, owned = currentProfile.ownedLines, curId = currentProfile.rig.lineId },
			{ key = "hook", label = "4. Kail Pancing", map = FishingCatalog.HOOKS_BY_ID, owned = currentProfile.ownedHooks, curId = currentProfile.rig.hookId },
			{ key = "bait", label = "5. Umpan", map = FishingCatalog.BAITS_BY_ID, owned = nil, curId = currentProfile.rig.baitId },
		}

		for _, sl in ipairs(slots) do
			local card = Instance.new("Frame")
			card.Size = UDim2.new(1, 0, 0, 70)
			card.BackgroundColor3 = Color3.fromRGB(22, 30, 42)
			card.ZIndex = 22
			card.Parent = modalScroll
			addCorner(card, 9)

			local equippedSpec = sl.curId and sl.map[sl.curId] or nil
			local baitQty = (sl.key == "bait" and sl.curId) and (tonumber(currentProfile.baitInventory[sl.curId]) or 0) or 0
			local hasDur = (sl.key == "rod" or sl.key == "reel" or sl.key == "line")
			local _, _, slotDurPct = getDurInfo(sl.key, sl.curId)
			local isBroken = (equippedSpec ~= nil) and hasDur and (slotDurPct <= 0)
			local okSlot = (equippedSpec ~= nil) and (sl.key ~= "bait" or baitQty > 0) and (not isBroken)

			local lbl = Instance.new("TextLabel")
			lbl.Position = UDim2.new(0, 12, 0, 8)
			lbl.Size = UDim2.new(1, -152, 0, 20)
			lbl.BackgroundTransparency = 1
			lbl.TextColor3 = isBroken and Color3.fromRGB(255, 110, 110) or (okSlot and Color3.fromRGB(130, 240, 175) or Color3.fromRGB(255, 170, 140))
			lbl.Font = Enum.Font.GothamBlack
			lbl.TextSize = 13
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			local durSuffix = (equippedSpec and hasDur) and string.format(" (Ketahanan %d%%)", slotDurPct) or ""
			lbl.Text = sl.label .. (isBroken and " — 💥 RUSAK (0%)" or ((okSlot and " — TERPASANG" or " — KOSONG") .. durSuffix))
			lbl.ZIndex = 23
			lbl.Parent = card

			local curTxt = Instance.new("TextLabel")
			curTxt.Position = UDim2.new(0, 12, 0, 32)
			curTxt.Size = UDim2.new(1, -152, 0, 30)
			curTxt.BackgroundTransparency = 1
			curTxt.TextColor3 = Color3.fromRGB(206, 222, 238)
			curTxt.Font = Enum.Font.Gotham
			curTxt.TextSize = 12
			curTxt.TextXAlignment = Enum.TextXAlignment.Left
			if equippedSpec then
				curTxt.Text = (sl.key == "bait") and (equippedSpec.name .. " (Sisa: " .. baitQty .. ")") or equippedSpec.name
			else
				curTxt.Text = "Beli dulu di Konter Toko di sebelah kiri meja rakit."
			end
			curTxt.ZIndex = 23
			curTxt.Parent = card

			local choices = {}
			if sl.key == "bait" then
				for _, b in ipairs(FishingCatalog.BAITS) do
					if (tonumber(currentProfile.baitInventory[b.id]) or 0) > 0 then
						table.insert(choices, b.id)
					end
				end
			else
				choices = sl.owned or {}
			end

			local swapBtn = Instance.new("TextButton")
			swapBtn.AnchorPoint = Vector2.new(1, 0.5)
			swapBtn.Position = UDim2.new(1, -10, 0.5, 0)
			swapBtn.Size = UDim2.new(0, 128, 0, 38)
			swapBtn.TextColor3 = Color3.new(1, 1, 1)
			swapBtn.Font = Enum.Font.GothamBold
			swapBtn.TextSize = 11
			swapBtn.ZIndex = 23
			swapBtn.Parent = card
			addCorner(swapBtn, 8)

			if #choices == 0 then
				swapBtn.BackgroundColor3 = Color3.fromRGB(120, 74, 48)
				swapBtn.Text = "Belum Ada (Ke Toko)"
			else
				swapBtn.BackgroundColor3 = Color3.fromRGB(64, 96, 138)
				swapBtn.Text = okSlot and (#choices > 1 and "🔄 Ganti Lain" or "✓ Terpasang") or "🔧 Pasang"
				swapBtn.Activated:Connect(function()
					local nextId = choices[1]
					if sl.curId then
						for i, cid in ipairs(choices) do
							if cid == sl.curId then
								nextId = choices[(i % #choices) + 1]
								break
							end
						end
					end
					rigAction:FireServer("EquipPart", sl.key, nextId)
				end)
			end
		end

	elseif activeModalKind == "mancing_jual" or activeModalKind == "mancing_ember" then
		local isAtShop = (activeModalKind == "mancing_jual")
		modalTitle.Text = isAtShop and "⚖️ Timbang & Jual Ikan (Toko Pancing)" or ("🪣 Inventory " .. bucketName)

		local totalVal = 0
		for _, f in ipairs(currentProfile.keepnet) do
			totalVal += (tonumber(f.value) or 0)
		end

		local summary = Instance.new("TextLabel")
		summary.Size = UDim2.new(0.62, 0, 1, 0)
		summary.BackgroundTransparency = 1
		summary.TextColor3 = Color3.fromRGB(205, 224, 240)
		summary.Font = Enum.Font.GothamBold
		summary.TextSize = 12
		summary.TextXAlignment = Enum.TextXAlignment.Left
		summary.Text = string.format("Berat Ember: %.2f / %.1f kg (%d ekor) • Nilai: %d Sen", bucketWeightKg, bucketMaxKg, #currentProfile.keepnet, totalVal)
		summary.ZIndex = 22
		summary.Parent = subBar

		if isAtShop then
			local sellAllBtn = Instance.new("TextButton")
			sellAllBtn.AnchorPoint = Vector2.new(1, 0)
			sellAllBtn.Position = UDim2.new(1, 0, 0, 0)
			sellAllBtn.Size = UDim2.new(0.36, 0, 1, 0)
			sellAllBtn.BackgroundColor3 = Color3.fromRGB(40, 148, 92)
			sellAllBtn.TextColor3 = Color3.new(1, 1, 1)
			sellAllBtn.Font = Enum.Font.GothamBold
			sellAllBtn.TextSize = 12
			sellAllBtn.Text = "💰 Jual Semua (+" .. totalVal .. " Sen)"
			sellAllBtn.ZIndex = 22
			sellAllBtn.Parent = subBar
			addCorner(sellAllBtn, 7)
			sellAllBtn.Activated:Connect(function()
				shopAction:FireServer("SellKeepnetAll")
			end)
		else
			local infoTip = Instance.new("TextLabel")
			infoTip.AnchorPoint = Vector2.new(1, 0)
			infoTip.Position = UDim2.new(1, 0, 0, 0)
			infoTip.Size = UDim2.new(0.36, 0, 1, 0)
			infoTip.BackgroundColor3 = Color3.fromRGB(36, 52, 72)
			infoTip.TextColor3 = Color3.fromRGB(215, 232, 248)
			infoTip.Font = Enum.Font.GothamBold
			infoTip.TextSize = 10
			infoTip.Text = "Jual ikan di Meja Timbang Toko Pancing"
			infoTip.TextWrapped = true
			infoTip.ZIndex = 22
			infoTip.Parent = subBar
			addCorner(infoTip, 7)
		end

		if #currentProfile.keepnet == 0 then
			local empty = Instance.new("TextLabel")
			empty.Size = UDim2.new(1, 0, 0, 80)
			empty.BackgroundTransparency = 1
			empty.TextColor3 = Color3.fromRGB(165, 185, 205)
			empty.Font = Enum.Font.Gotham
			empty.TextSize = 13
			empty.Text = "Ember ikan masih kosong. Rakit joran di Toko lalu mancing di danau!"
			empty.ZIndex = 22
			empty.Parent = modalScroll
		else
			for idx, item in ipairs(currentProfile.keepnet) do
				local row = Instance.new("Frame")
				row.Size = UDim2.new(1, 0, 0, 56)
				row.BackgroundColor3 = Color3.fromRGB(22, 30, 42)
				row.ZIndex = 22
				row.Parent = modalScroll
				addCorner(row, 9)

				local rColor = FishingCatalog.RARITY_COLORS[item.rarity] or Color3.fromRGB(220, 230, 240)
				local lbl = Instance.new("TextLabel")
				lbl.Position = UDim2.new(0, 12, 0, 6)
				lbl.Size = UDim2.new(1, -210, 0, 44)
				lbl.BackgroundTransparency = 1
				lbl.TextColor3 = rColor
				lbl.Font = Enum.Font.GothamBold
				lbl.TextSize = 12
				lbl.TextXAlignment = Enum.TextXAlignment.Left
				lbl.Text = string.format("%s [%s] — %.2f kg (%d Sen)", item.name, item.rarity, tonumber(item.weightKg) or 0, tonumber(item.value) or 0)
				lbl.ZIndex = 23
				lbl.Parent = row

				local holdBtn = Instance.new("TextButton")
				holdBtn.AnchorPoint = Vector2.new(1, 0.5)
				holdBtn.Position = UDim2.new(1, -106, 0.5, 0)
				holdBtn.Size = UDim2.new(0, 86, 0, 34)
				holdBtn.BackgroundColor3 = Color3.fromRGB(54, 122, 182)
				holdBtn.TextColor3 = Color3.new(1, 1, 1)
				holdBtn.Font = Enum.Font.GothamBold
				holdBtn.TextSize = 11
				holdBtn.Text = "✋ Pegang"
				holdBtn.ZIndex = 23
				holdBtn.Parent = row
				addCorner(holdBtn, 7)
				holdBtn.Activated:Connect(function()
					shopAction:FireServer("HoldFishFromKeepnet", idx)
					modalFrame.Visible = false
					if bukaMenu then bukaMenu.Value = "" end
				end)

				local rightBtn = Instance.new("TextButton")
				rightBtn.AnchorPoint = Vector2.new(1, 0.5)
				rightBtn.Position = UDim2.new(1, -10, 0.5, 0)
				rightBtn.Size = UDim2.new(0, 90, 0, 34)
				rightBtn.TextColor3 = Color3.new(1, 1, 1)
				rightBtn.Font = Enum.Font.GothamBold
				rightBtn.TextSize = 11
				rightBtn.ZIndex = 23
				rightBtn.Parent = row
				addCorner(rightBtn, 7)

				if isAtShop then
					rightBtn.BackgroundColor3 = Color3.fromRGB(40, 138, 86)
					rightBtn.Text = "Jual +" .. tostring(item.value)
					rightBtn.Activated:Connect(function()
						shopAction:FireServer("SellKeepnetOne", idx)
					end)
				else
					rightBtn.BackgroundColor3 = Color3.fromRGB(132, 68, 56)
					rightBtn.Text = "🌊 Lepas"
					rightBtn.Activated:Connect(function()
						shopAction:FireServer("DiscardKeepnetOne", idx)
					end)
				end
			end
		end

	elseif activeModalKind == "mancing_ikan" then
		modalTitle.Text = "📖 Jenis Ikan Danau Berkabut (12 Spesies)"
		local discovered = 0
		for _, fish in ipairs(FishingCatalog.FISH) do
			if currentProfile.fishpedia[fish.id] then
				discovered += 1
			end
		end

		local info = Instance.new("TextLabel")
		info.Size = UDim2.new(1, 0, 1, 0)
		info.BackgroundTransparency = 1
		info.TextColor3 = Color3.fromRGB(195, 220, 242)
		info.Font = Enum.Font.GothamBold
		info.TextSize = 12
		info.TextXAlignment = Enum.TextXAlignment.Left
		info.Text = string.format("Koleksi Ditemukan: %d / 12 Spesies • Total Tangkapan: %d", discovered, tonumber(currentProfile.totalCatches) or 0)
		info.ZIndex = 22
		info.Parent = subBar

		for _, fish in ipairs(FishingCatalog.FISH) do
			local rec = currentProfile.fishpedia[fish.id]
			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, 0, 0, 68)
			row.BackgroundColor3 = Color3.fromRGB(22, 30, 42)
			row.ZIndex = 22
			row.Parent = modalScroll
			addCorner(row, 9)

			local rColor = FishingCatalog.RARITY_COLORS[fish.rarity] or Color3.new(1, 1, 1)
			local title = Instance.new("TextLabel")
			title.Position = UDim2.new(0, 12, 0, 6)
			title.Size = UDim2.new(1, -24, 0, 20)
			title.BackgroundTransparency = 1
			title.TextColor3 = rColor
			title.Font = Enum.Font.GothamBlack
			title.TextSize = 13
			title.TextXAlignment = Enum.TextXAlignment.Left
			if rec then
				title.Text = string.format("%s [%s] — Rekor %.2f kg (%dx)", fish.name, fish.rarity, tonumber(rec.bestWeightKg) or 0, tonumber(rec.count) or 0)
			else
				title.Text = string.format("??? [%s] (Belum Ditangkap)", fish.rarity)
			end
			title.ZIndex = 23
			title.Parent = row

			local baitNames = {}
			for _, bid in ipairs(fish.preferredBaits) do
				local bs = FishingCatalog.BAITS_BY_ID[bid]
				if bs then table.insert(baitNames, bs.name) end
			end

			local sub = Instance.new("TextLabel")
			sub.Position = UDim2.new(0, 12, 0, 28)
			sub.Size = UDim2.new(1, -24, 0, 34)
			sub.BackgroundTransparency = 1
			sub.TextColor3 = Color3.fromRGB(170, 188, 208)
			sub.Font = Enum.Font.Gotham
			sub.TextSize = 11
			sub.TextWrapped = true
			sub.TextXAlignment = Enum.TextXAlignment.Left
			sub.Text = string.format("Umpan Favorit: %s • Cuaca: %s • Jarak min: %dm", table.concat(baitNames, ", "), table.concat(fish.preferredWeathers, "/"), fish.minDistanceM)
			sub.ZIndex = 23
			sub.Parent = row
		end
	end
end

local function openModal(kind: string)
	activeModalKind = kind
	if bukaMenu then
		bukaMenu.Value = kind
	end
	modalFrame.Visible = true
	renderModalContent()
end

local function closeModal()
	modalFrame.Visible = false
	activeModalKind = ""
	if bukaMenu and string.sub(bukaMenu.Value, 1, 8) == "mancing_" then
		bukaMenu.Value = ""
	end
end

if bukaMenu then
	bukaMenu.Changed:Connect(function(val)
		if string.sub(val, 1, 8) == "mancing_" then
			activeModalKind = val
			modalFrame.Visible = true
			renderModalContent()
		else
			modalFrame.Visible = false
		end
	end)
end

modalCloseBtn.Activated:Connect(closeModal)
btnEmber.Activated:Connect(function()
	if modalFrame.Visible and activeModalKind == "mancing_ember" then
		closeModal()
	else
		openModal("mancing_ember")
	end
end)
btnIkan.Activated:Connect(function()
	if modalFrame.Visible and activeModalKind == "mancing_ikan" then
		closeModal()
	else
		openModal("mancing_ikan")
	end
end)

-- Interaksi 3D Prompt di Pondok Toko Pancing
ProximityPromptService.PromptTriggered:Connect(function(prompt, plr)
	if plr ~= player then return end
	if prompt.Name == "MancingTokoPrompt" then
		openModal("mancing_toko")
	elseif prompt.Name == "MancingRakitPrompt" then
		openModal("mancing_rakit")
	elseif prompt.Name == "MancingJualPrompt" then
		openModal("mancing_jual")
	end
end)

-- ===== VISUAL 3D PELAMPUNG, TALI BEAM, & IKAN =====
local bobberPart: Part? = nil
local lineBeam: Beam? = nil
local fish3DModel: Model? = nil
local fishTailWeld: Weld? = nil
local splashEmitter: ParticleEmitter? = nil

local function destroyCastVisuals()
	if lineBeam then lineBeam:Destroy() lineBeam = nil end
	if bobberPart then bobberPart:Destroy() bobberPart = nil end
	splashEmitter = nil
	if fish3DModel then fish3DModel:Destroy() fish3DModel = nil end
	fishTailWeld = nil
end

local function spawnBobberAndLine(targetPos: Vector3)
	destroyCastVisuals()

	local bob = Instance.new("Part")
	bob.Name = "PelampungPancing"
	bob.Shape = Enum.PartType.Ball
	bob.Size = Vector3.new(0.55, 0.55, 0.55)
	bob.Color = Color3.fromRGB(242, 74, 58)
	bob.Material = Enum.Material.SmoothPlastic
	bob.Anchored = true
	bob.CanCollide = false
	bob.Position = targetPos
	bob.Parent = workspace

	local cap = Instance.new("Part")
	cap.Size = Vector3.new(0.22, 0.45, 0.22)
	cap.Color = Color3.fromRGB(248, 248, 248)
	cap.Material = Enum.Material.SmoothPlastic
	cap.Anchored = false
	cap.CanCollide = false
	cap.Parent = bob
	local capW = Instance.new("Weld")
	capW.Part0 = bob
	capW.Part1 = cap
	capW.C0 = CFrame.new(0, 0.35, 0)
	capW.Parent = cap

	local bAtt = Instance.new("Attachment")
	bAtt.Parent = bob

	local splash = Instance.new("ParticleEmitter")
	splash.Rate = 0
	splash.Lifetime = NumberRange.new(0.35, 0.7)
	splash.Speed = NumberRange.new(4, 10)
	splash.SpreadAngle = Vector2.new(55, 55)
	splash.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 0.05) })
	splash.Color = ColorSequence.new(Color3.fromRGB(220, 244, 255))
	splash.Acceleration = Vector3.new(0, -24, 0)
	splash.Parent = bob

	local rodTool = getEquippedRodTool()
	local ujung = rodTool and rodTool:FindFirstChild("UjungJoran")
	local rodTipAtt = ujung and ujung:FindFirstChild("TipAttachment")
	if rodTipAtt and rodTipAtt:IsA("Attachment") then
		local beam = Instance.new("Beam")
		beam.Attachment0 = rodTipAtt
		beam.Attachment1 = bAtt
		beam.Width0 = 0.038
		beam.Width1 = 0.038
		beam.Segments = 14
		beam.CurveSize0 = -1.2
		beam.CurveSize1 = -0.6
		local col = rodTool:GetAttribute("LineColor")
		beam.Color = ColorSequence.new(typeof(col) == "Color3" and col or Color3.fromRGB(215, 238, 250))
		beam.FaceCamera = true
		beam.Parent = bob
		lineBeam = beam
	end

	bobberPart = bob
	splashEmitter = splash
	splash:Emit(16)
end

local function spawnFightingFish3D(fishInfo: any)
	if fish3DModel then fish3DModel:Destroy() end
	local fm, body, tailWeld = FishModelBuilder.BuildFishModel(fishInfo, tonumber(fishInfo.weightKg) or 1.0, true)
	body.Position = bobberPos - Vector3.new(0, 0.9, 0)
	fm.Parent = workspace
	fish3DModel = fm
	fishTailWeld = tailWeld
end

-- ===== ANIMASI KARAKTER R6 & R15 SAAT MEMANCING & MEMEGANG IKAN =====
local animRig = nil :: { char: Model, isR15: boolean, joints: { [string]: { m: Motor6D, base: CFrame } } }?

local function restoreAnimJoints()
	if not animRig then return end
	for _, info in pairs(animRig.joints) do
		if info.m and info.m.Parent then
			info.m.C0 = info.base
		end
	end
end

local function ensureAnimRig(char: Model)
	if animRig and animRig.char == char then
		return animRig
	end
	restoreAnimJoints()
	animRig = nil

	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum then return nil end

	local joints = {}
	local function add(key: string, m: Instance?)
		if m and m:IsA("Motor6D") then
			joints[key] = { m = m, base = m.C0 }
		end
	end

	local isR15 = (hum.RigType == Enum.HumanoidRigType.R15)
	if isR15 then
		local uTorso = char:FindFirstChild("UpperTorso")
		local rUpper = char:FindFirstChild("RightUpperArm")
		local lUpper = char:FindFirstChild("LeftUpperArm")
		local rLow = char:FindFirstChild("RightLowerArm")
		local lLow = char:FindFirstChild("LeftLowerArm")
		add("Waist", uTorso and uTorso:FindFirstChild("Waist"))
		add("RShoulder", rUpper and rUpper:FindFirstChild("RightShoulder"))
		add("LShoulder", lUpper and lUpper:FindFirstChild("LeftShoulder"))
		add("RElbow", rLow and rLow:FindFirstChild("RightElbow"))
		add("LElbow", lLow and lLow:FindFirstChild("LeftElbow"))
	else
		local torso = char:FindFirstChild("Torso")
		add("RShoulder", torso and torso:FindFirstChild("Right Shoulder"))
		add("LShoulder", torso and torso:FindFirstChild("Left Shoulder"))
	end

	animRig = { char = char, isR15 = isR15, joints = joints }
	return animRig
end

local function applyPose(char: Model, poseName: string, extraVal: number?)
	local rig = ensureAnimRig(char)
	if not rig then return end
	local j = rig.joints
	local t = os.clock()

	if poseName == "none" then
		restoreAnimJoints()
		return
	end

	local rPitch, rRoll, lPitch, lRoll, waistPitch = 0, 0, 0, 0, 0
	if poseName == "holdRod" then
		rPitch = math.rad(38 + math.sin(t * 1.8) * 2)
		lPitch = math.rad(16)
	elseif poseName == "charging" then
		local p = (extraVal or 50) / 100
		rPitch = math.rad(135 * p + 25)
		waistPitch = math.rad(14 * p)
		lPitch = math.rad(28)
	elseif poseName == "casting" then
		rPitch = math.rad(15)
		waistPitch = math.rad(-16)
	elseif poseName == "bite" then
		rPitch = math.rad(95)
		waistPitch = math.rad(18)
	elseif poseName == "fighting" then
		local load = (extraVal or 30) / 100
		local pump = math.sin(t * 7.5) * math.rad(8 + load * 10)
		rPitch = math.rad(55 + load * 28) + pump
		lPitch = math.rad(45 + load * 22) + pump * 0.6
		rRoll = math.rad(12)
		lRoll = math.rad(-16)
		waistPitch = math.rad(14 + load * 12)
	elseif poseName == "holdFish" then
		local w = extraVal or 1
		if w >= 5 then
			-- Ikan besar: pegang tinggi bangga pakai kedua tangan!
			rPitch = math.rad(68)
			lPitch = math.rad(68)
			rRoll = math.rad(16)
			lRoll = math.rad(-16)
		else
			rPitch = math.rad(52)
			rRoll = math.rad(8)
		end
	end

	if rig.isR15 then
		if j.RShoulder then j.RShoulder.m.C0 = j.RShoulder.base * CFrame.Angles(rPitch, 0, -rRoll) end
		if j.LShoulder then j.LShoulder.m.C0 = j.LShoulder.base * CFrame.Angles(lPitch, 0, -lRoll) end
		if j.RElbow then j.RElbow.m.C0 = j.RElbow.base * CFrame.Angles(math.rad(24), 0, 0) end
		if j.LElbow then j.LElbow.m.C0 = j.LElbow.base * CFrame.Angles(math.rad(20), 0, 0) end
		if j.Waist then j.Waist.m.C0 = j.Waist.base * CFrame.Angles(waistPitch, 0, 0) end
	else
		if j.RShoulder then j.RShoulder.m.C0 = j.RShoulder.base * CFrame.Angles(0, 0, rPitch) end
		if j.LShoulder then j.LShoulder.m.C0 = j.LShoulder.base * CFrame.Angles(0, 0, -lPitch) end
	end
end

-- ===== DETEKSI AIR DANAU / LAUT =====
local function findWaterLandingPoint(distStuds: number): (boolean, Vector3)
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then return false, Vector3.zero end

	local forward = Vector3.new(hrp.CFrame.LookVector.X, 0, hrp.CFrame.LookVector.Z)
	if forward.Magnitude < 0.01 then forward = Vector3.new(0, 0, -1) end
	forward = forward.Unit

	local targetXZ = hrp.Position + forward * distStuds
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances = { char }
	rp.IgnoreWater = false

	local hit = workspace:Raycast(Vector3.new(targetXZ.X, hrp.Position.Y + 25, targetXZ.Z), Vector3.new(0, -80, 0), rp)
	if hit and hit.Material == Enum.Material.Water then
		return true, Vector3.new(hit.Position.X, hit.Position.Y + 0.05, hit.Position.Z)
	end
	if hit == nil or hit.Position.Y < -1.2 then
		return true, Vector3.new(targetXZ.X, -1.45, targetXZ.Z)
	end
	return false, hit.Position
end

-- ===== UI STATE UPDATE =====
local function updateActionVisibility()
	local holdingRod = getEquippedRodTool() ~= nil
	local showMain = (holdingRod and isRigReady) or (fishState ~= "idle" and fishState ~= "result")
	mainActionBtn.Visible = showMain

	if not isRigReady then
		rigStatusBtn.BackgroundColor3 = Color3.fromRGB(116, 52, 42)
		rigStatusBtn.TextColor3 = Color3.fromRGB(255, 205, 180)
		rigStatusBtn.Text = "📍 Ke Toko Pancing (Rakit " .. tostring(5 - #missingParts) .. "/5)"
	else
		local baitId = currentProfile and currentProfile.rig and currentProfile.rig.baitId
		local qty = (baitId and currentProfile.baitInventory and tonumber(currentProfile.baitInventory[baitId])) or 0
		rigStatusBtn.BackgroundColor3 = Color3.fromRGB(28, 92, 62)
		rigStatusBtn.TextColor3 = Color3.fromRGB(175, 255, 210)
		rigStatusBtn.Text = holdingRod and ("🎣 Umpan: x" .. tostring(qty) .. " • Siap") or ("✅ Joran Siap • Equip di Hotbar")
	end

	btnEmber.Text = string.format("🪣 %.1f / %.0f kg", bucketWeightKg, bucketMaxKg)

	if currentProfile and currentProfile.rig then
		local r = currentProfile.rig
		local _, _, rodPct = getDurInfo("rod", r.rodId)
		local _, _, reelPct = getDurInfo("reel", r.reelId)
		local _, _, linePct = getDurInfo("line", r.lineId)
		local rodStr = r.rodId and (rodPct .. "%") or "-"
		local reelStr = r.reelId and (reelPct .. "%") or "-"
		local lineStr = r.lineId and (linePct .. "%") or "-"
		durStatusLbl.Text = string.format("Ketahanan: Joran %s • Reel %s • Tali %s", rodStr, reelStr, lineStr)
		local anyBroken = (r.rodId and rodPct <= 0) or (r.reelId and reelPct <= 0) or (r.lineId and linePct <= 0)
		local anyLow = (r.rodId and rodPct < 30) or (r.reelId and reelPct < 30) or (r.lineId and linePct < 30)
		if anyBroken then
			durStatusLbl.TextColor3 = Color3.fromRGB(255, 120, 120)
		elseif anyLow then
			durStatusLbl.TextColor3 = Color3.fromRGB(255, 205, 110)
		else
			durStatusLbl.TextColor3 = Color3.fromRGB(185, 220, 240)
		end
	end

	if fishState == "idle" then
		mainActionBtn.BackgroundColor3 = Color3.fromRGB(26, 132, 162)
		mainActionBtn.Text = "🎣 TAHAN [F] / KLIK LEMPAR"
	elseif fishState == "charging" then
		mainActionBtn.BackgroundColor3 = Color3.fromRGB(214, 146, 42)
		mainActionBtn.Text = "⚡ LEPASKAN UNTUK LEMPAR!"
	elseif fishState == "waiting" or fishState == "casting" then
		mainActionBtn.BackgroundColor3 = Color3.fromRGB(54, 72, 96)
		mainActionBtn.Text = "⏳ MENUNGGU GIGITAN... (Klik Batal)"
	elseif fishState == "bite" then
		mainActionBtn.BackgroundColor3 = Color3.fromRGB(224, 68, 52)
		mainActionBtn.Text = "⚡ IKAN MENYAMBAR! TARIK [F]"
	elseif fishState == "fighting" then
		mainActionBtn.BackgroundColor3 = Color3.fromRGB(40, 148, 92)
		mainActionBtn.Text = "🔄 TAHAN [F] / KLIK GULUNG"
	end
end

local function adjustDrag(delta: number)
	fightData.dragPct = math.clamp(fightData.dragPct + delta, 10, 100)
	dragLbl.Text = string.format("Rem Reel: %d%%", fightData.dragPct)
end

btnDragDown.Activated:Connect(function() adjustDrag(-10) end)
btnDragUp.Activated:Connect(function() adjustDrag(10) end)

local function resetToIdle()
	fishState = "idle"
	isHoldingAction = false
	powerBarBg.Visible = false
	fightPanel.Visible = false
	destroyCastVisuals()
	updateActionVisibility()
end

local function startCastWithPower(pct: number)
	if not isRigReady or not currentProfile or not currentProfile.rig then
		showToast("Kunjungi Toko Pancing untuk melengkapi & merakit 5 komponen!", "error")
		resetToIdle()
		return
	end
	if not getEquippedRodTool() then
		showToast("Pegang '🎣 Joran Pancing' dari hotbar bawah terlebih dahulu!", "error")
		resetToIdle()
		return
	end

	local rodSpec = FishingCatalog.RODS_BY_ID[currentProfile.rig.rodId]
	local maxDist = rodSpec and rodSpec.maxCastDistance or 28
	local castDistM = math.max(5, math.round(maxDist * math.clamp(pct / 100, 0.2, 1.0)))
	local castStuds = castDistM * 2.2

	local isWater, landPos = findWaterLandingPoint(castStuds)
	if not isWater then
		showToast("Umpan jatuh di darat! Hadap ke arah danau atau laut lalu lempar lagi.", "error")
		resetToIdle()
		return
	end

	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	castOriginWorld = hrp and hrp.Position or landPos
	bobberPos = landPos

	fishState = "casting"
	castAnimTimer = 0.35
	playOneShot("CastWhoosh", 1.05, 0.4)
	updateActionVisibility()

	task.delay(0.32, function()
		if fishState == "casting" or fishState == "waiting" then
			fishState = "waiting"
			playOneShot("Splash", 1.0, 0.45)
			spawnBobberAndLine(bobberPos)
			updateActionVisibility()
		end
	end)

	fishingAction:FireServer("Cast", { distanceM = castDistM })
end

local function startFightWithPendingFish()
	if not pendingFish or not currentProfile or not currentProfile.rig then
		resetToIdle()
		return
	end
	fishState = "fighting"
	fightData.distanceM = math.max(8, (bobberPos - castOriginWorld).Magnitude / 2.2)
	fightData.maxDistanceM = fightData.distanceM
	fightData.tension = 22
	fightData.rodLoad = 28
	fightData.stamina = tonumber(pendingFish.stamina) or 45
	fightData.maxStamina = fightData.stamina
	fightData.mood = "Menarik"
	fightData.moodTimer = 2.2
	fightData.peakTension = 22

	spawnFightingFish3D(pendingFish)
	if splashEmitter then splashEmitter:Emit(24) end
	playOneShot("Splash", 0.85, 0.55)

	fightPanel.Visible = true
	fightHeader.Text = string.format("🐟 %s — %.1f m", pendingFish.name, fightData.distanceM)
	updateActionVisibility()
end

local function pressActionStart()
	if modalFrame.Visible or catchModal.Visible then return end
	if not getEquippedRodTool() and fishState == "idle" then
		return
	end
	if not isRigReady then
		showToast("Kunjungi Toko Pancing di sebelah kiri dermaga untuk merakit joran!", "error")
		return
	end

	if fishState == "idle" then
		fishState = "charging"
		chargePower = 15
		chargeDir = 1
		isHoldingAction = true
		powerBarBg.Visible = true
		updateActionVisibility()
	elseif fishState == "waiting" or fishState == "casting" then
		fishingAction:FireServer("CancelCast")
		showToast("Lemparan ditarik kembali.", "info")
		resetToIdle()
	elseif fishState == "bite" then
		isHoldingAction = true
		startFightWithPendingFish()
	elseif fishState == "fighting" then
		isHoldingAction = true
	end
end

local function pressActionEnd()
	isHoldingAction = false
	if fishState == "charging" then
		powerBarBg.Visible = false
		startCastWithPower(chargePower)
	end
end

mainActionBtn.MouseButton1Down:Connect(pressActionStart)
mainActionBtn.MouseButton1Up:Connect(pressActionEnd)

UserInputService.InputBegan:Connect(function(input, gp)
	if gp then return end
	if input.KeyCode == Enum.KeyCode.F then
		pressActionStart()
	elseif input.KeyCode == Enum.KeyCode.Q then
		if fishState == "fighting" then adjustDrag(-10) end
	elseif input.KeyCode == Enum.KeyCode.E then
		if fishState == "fighting" then adjustDrag(10) end
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.F then
		pressActionEnd()
	end
end)

btnCatchKeep.Activated:Connect(function()
	fishingAction:FireServer("ResolveCatch", { outcome = "caught", mode = "keep", peakTension = fightData.peakTension })
	catchModal.Visible = false
	pendingFish = nil
	resetToIdle()
end)

btnCatchHold.Activated:Connect(function()
	fishingAction:FireServer("ResolveCatch", { outcome = "caught", mode = "hold", peakTension = fightData.peakTension })
	catchModal.Visible = false
	pendingFish = nil
	resetToIdle()
end)

btnCatchRelease.Activated:Connect(function()
	fishingAction:FireServer("ResolveCatch", { outcome = "caught", mode = "release", peakTension = fightData.peakTension })
	catchModal.Visible = false
	pendingFish = nil
	resetToIdle()
end)

-- ===== SYNC SERVER =====
stateSync.OnClientEvent:Connect(function(data)
	if type(data) ~= "table" then return end
	if data.coins ~= nil then currentCoins = tonumber(data.coins) or currentCoins end
	if data.profile then currentProfile = data.profile end
	isRigReady = data.rigReady == true
	missingParts = data.missingParts or {}
	bucketWeightKg = tonumber(data.bucketWeightKg) or 0
	bucketMaxKg = tonumber(data.bucketMaxKg) or 15.0
	bucketName = tostring(data.bucketName or bucketName)

	updateActionVisibility()
	if modalFrame.Visible then
		renderModalContent()
	end
	if data.notice and data.notice ~= "" then
		showToast(data.notice, data.noticeType)
	end
end)

fishingAction.OnClientEvent:Connect(function(kind: string, payload: any)
	if kind == "CastRejected" then
		showToast(tostring(payload and payload.message or "Rakit pancing dulu di Toko Pancing!"), "error")
		resetToIdle()
	elseif kind == "BucketFull" then
		-- Buka kembali modal hasil agar pemain bisa pilih Pegang / Lepas, atau buka Ember
		if pendingFish then
			fishState = "result"
			catchModal.Visible = true
		end
	elseif kind == "CastAccepted" then
		pendingFish = payload.fish
		local delaySec = tonumber(payload.biteDelay) or 4.0
		task.delay(delaySec, function()
			if (fishState == "waiting" or fishState == "casting") and pendingFish then
				fishState = "bite"
				fightData.biteDeadline = os.clock() + 4.5
				playOneShot("BiteChime", 1.15, 0.55)
				playOneShot("Splash", 1.1, 0.4)
				if splashEmitter then splashEmitter:Emit(18) end
				showToast("⚡ GIGITAN! Segera tekan [F] / TARIK!", "info")
				updateActionVisibility()
			end
		end)
	end
end)

player:GetAttributeChangedSignal("Coins"):Connect(function()
	currentCoins = tonumber(player:GetAttribute("Coins")) or currentCoins
	if modalFrame.Visible then
		modalCoins.Text = "💰 " .. tostring(currentCoins) .. " Sen"
	end
end)

-- Awasi perubahan Tool yang dipegang di karakter
local function hookCharacter(char: Model)
	char.ChildAdded:Connect(function(ch)
		if ch:IsA("Tool") then
			updateActionVisibility()
		end
	end)
	char.ChildRemoved:Connect(function(ch)
		if ch:IsA("Tool") then
			if ch:GetAttribute("IsFishingRodTool") and fishState ~= "idle" and fishState ~= "result" then
				fishingAction:FireServer("CancelCast")
				resetToIdle()
			else
				updateActionVisibility()
			end
		end
	end)
	updateActionVisibility()
end

if player.Character then
	hookCharacter(player.Character)
end
player.CharacterAdded:Connect(function(char)
	task.wait(0.3)
	hookCharacter(char)
	resetToIdle()
end)

-- ===== LOOP REAL-TIME (CHARGE, FIGHT PHYSICS, ANIMASI R6/R15, LENTURAN JORAN, MODEL IKAN) =====
local reelSfxTimer = 0
local splashFightTimer = 0

RunService.RenderStepped:Connect(function(dt)
	dt = math.min(dt, 0.05)
	local char = player.Character
	local rodTool = getEquippedRodTool()
	local heldFishTool = getEquippedHeldFish()

	-- 1) Animasi karakter R6/R15 berdasarkan state
	if char then
		if fishState == "charging" then
			applyPose(char, "charging", chargePower)
		elseif fishState == "casting" then
			castAnimTimer -= dt
			applyPose(char, "casting")
		elseif fishState == "bite" then
			applyPose(char, "bite")
		elseif fishState == "fighting" then
			applyPose(char, "fighting", fightData.rodLoad)
		elseif rodTool then
			applyPose(char, "holdRod")
		elseif heldFishTool then
			local w = tonumber(heldFishTool:GetAttribute("HeldFishWeightKg")) or 1
			applyPose(char, "holdFish", w)
		else
			applyPose(char, "none")
		end
	end

	-- 2) Charge lempar
	if fishState == "charging" then
		chargePower += chargeDir * dt * 95
		if chargePower >= 100 then
			chargePower = 100
			chargeDir = -1
		elseif chargePower <= 10 then
			chargePower = 10
			chargeDir = 1
		end
		powerBarFill.Size = UDim2.new(chargePower / 100, 0, 1, 0)
		powerBarFill.BackgroundColor3 = chargePower > 80 and Color3.fromRGB(245, 194, 65) or Color3.fromRGB(78, 214, 140)
		powerBarText.Text = string.format("DAYA LEMPAR: %d%%", math.round(chargePower))
	end

	-- 3) Pelampung menunggu / menyambar
	if bobberPart and (fishState == "waiting" or fishState == "bite") then
		local t = os.clock()
		local bobY = math.sin(t * 3.2) * 0.08
		if fishState == "bite" then
			bobY = -0.35 + math.sin(t * 22) * 0.14
			if os.clock() > fightData.biteDeadline then
				fishingAction:FireServer("ResolveCatch", { outcome = "escaped", reason = "Terlambat menarik! Ikan memakan umpan lalu kabur." })
				pendingFish = nil
				resetToIdle()
				return
			end
		end
		bobberPart.Position = bobberPos + Vector3.new(0, bobY, 0)
	end

	-- 4) Pertarungan Ikan & Tegangan Tali
	if fishState == "fighting" and pendingFish and currentProfile and currentProfile.rig then
		local reelSpec = FishingCatalog.REELS_BY_ID[currentProfile.rig.reelId]
		local lineSpec = FishingCatalog.LINES_BY_ID[currentProfile.rig.lineId]

		local _, _, reelDurPct = getDurInfo("reel", currentProfile.rig.reelId)
		local _, _, lineDurPct = getDurInfo("line", currentProfile.rig.lineId)
		local lineWearFactor = (lineDurPct < 30) and (0.72 + 0.28 * (lineDurPct / 30)) or 1.0
		local reelWearFactor = (reelDurPct < 30) and (0.75 + 0.25 * (reelDurPct / 30)) or 1.0
		local lineBreakKg = ((lineSpec and lineSpec.breakStrengthKg) or 4.0) * lineWearFactor
		local reelMaxDragKg = (reelSpec and reelSpec.maxDragKg) or 4.5
		local reelSpeed = ((reelSpec and reelSpec.retrieveSpeed) or 1.0) * reelWearFactor
		local fishForceKg = tonumber(pendingFish.fightStrength) or 3.0

		fightData.moodTimer -= dt
		if fightData.moodTimer <= 0 then
			local r = math.random()
			if fightData.stamina > fightData.maxStamina * 0.2 and r < 0.35 then
				fightData.mood = "Berontak"
				fightData.moodTimer = 1.6 + math.random() * 1.4
			elseif fightData.stamina < fightData.maxStamina * 0.35 or r > 0.72 then
				fightData.mood = "Lelah"
				fightData.moodTimer = 2.0 + math.random() * 1.5
			else
				fightData.mood = "Menarik"
				fightData.moodTimer = 2.2 + math.random() * 1.5
			end
		end

		local moodMult = (fightData.mood == "Berontak") and 1.55 or ((fightData.mood == "Lelah") and 0.45 or 1.0)
		local effectiveDragKg = reelMaxDragKg * (fightData.dragPct / 100)
		local activePullKg = fishForceKg * moodMult * (0.75 + 0.25 * math.sin(os.clock() * 5))
		if isHoldingAction then
			activePullKg += effectiveDragKg * 0.65
		end

		local targetTension = math.clamp((activePullKg / lineBreakKg) * 95, 4, 115)
		fightData.tension += (targetTension - fightData.tension) * math.min(1, dt * 4.5)
		fightData.peakTension = math.max(fightData.peakTension, fightData.tension)
		fightData.rodLoad = math.clamp(fightData.tension * 0.92, 0, 100)

		if isHoldingAction then
			local pullGain = math.max(-1.2, (effectiveDragKg * 1.35 * reelSpeed - fishForceKg * moodMult * 0.55) * 0.95)
			fightData.distanceM -= pullGain * dt
			fightData.stamina = math.max(0, fightData.stamina - (3.5 + fightData.dragPct * 0.06) * dt)

			reelSfxTimer += dt
			if reelSfxTimer >= 0.22 then
				reelSfxTimer = 0
				playOneShot("ReelClick", 0.95 + (fightData.tension / 200), 0.28)
			end
			if rodTool then
				local reelBody = rodTool:FindFirstChild("ReelBody")
				local crank = rodTool:FindFirstChild("ReelCrank")
				local cw = crank and crank:FindFirstChild("CrankWeld")
				if cw and cw:IsA("Weld") then
					cw.C0 = cw.C0 * CFrame.Angles(dt * 14, 0, 0)
				end
			end
		else
			if fightData.mood == "Berontak" and effectiveDragKg < fishForceKg * moodMult then
				fightData.distanceM += 1.6 * dt
			end
		end

		if fightData.tension >= 100 then
			playOneShot("LineSnap", 1.0, 0.55)
			fishingAction:FireServer("ResolveCatch", { outcome = "snapped", reason = "💥 TALI PUTUS! Kurangi Rem Reel (Q) saat ikan berontak!" })
			pendingFish = nil
			resetToIdle()
			return
		end

		if fightData.distanceM <= 1.2 then
			playOneShot("CatchFanfare", 1.0, 0.55)
			fightPanel.Visible = false
			destroyCastVisuals()
			fishState = "result"
			updateActionVisibility()

			local rCol = FishingCatalog.RARITY_COLORS[pendingFish.rarity] or Color3.fromRGB(255, 210, 90)
			catchStroke.Color = rCol
			local nextTotal = bucketWeightKg + (tonumber(pendingFish.weightKg) or 0)
			catchInfo.Text = string.format(
				"%s\nKelangkaan: %s\nBerat: %.2f kg (Nilai Toko: %d Sen)\nEmber: %.2f / %.1f kg",
				pendingFish.name,
				pendingFish.rarity,
				tonumber(pendingFish.weightKg) or 0,
				tonumber(pendingFish.value) or 0,
				nextTotal,
				bucketMaxKg
			)
			catchModal.Visible = true
			return
		end

		local frac = math.clamp(fightData.distanceM / math.max(1, fightData.maxDistanceM), 0.08, 1)
		local sideSwim = math.sin(os.clock() * (fightData.mood == "Berontak" and 6.5 or 2.2)) * (2.5 * frac)
		local dir = (bobberPos - castOriginWorld)
		local flatDir = Vector3.new(dir.X, 0, dir.Z)
		local normDir = flatDir.Magnitude > 0.1 and flatDir.Unit or Vector3.new(0, 0, -1)
		local rightVec = Vector3.new(-normDir.Z, 0, normDir.X)

		local curWaterPos = castOriginWorld + normDir * (fightData.distanceM * 2.2) + rightVec * sideSwim
		curWaterPos = Vector3.new(curWaterPos.X, bobberPos.Y, curWaterPos.Z)

		if bobberPart then
			bobberPart.Position = curWaterPos + Vector3.new(0, fightData.mood == "Berontak" and -0.25 or 0.05, 0)
		end
		if lineBeam then
			local sag = (1 - math.clamp(fightData.tension / 100, 0, 1)) * -1.4
			lineBeam.CurveSize0 = sag
			lineBeam.CurveSize1 = sag * 0.5
		end
		if fish3DModel and fish3DModel.PrimaryPart then
			local depth = (fightData.distanceM < 10) and -0.35 or -1.1
			local fishPos = curWaterPos + Vector3.new(0, depth, 0)
			local targetLook = fishPos + rightVec * math.cos(os.clock() * 2) - normDir * 0.5
			fish3DModel:PivotTo(CFrame.lookAt(fishPos, targetLook))
			if fishTailWeld then
				local wag = math.sin(os.clock() * (fightData.mood == "Berontak" and 24 or 12)) * 0.45
				local s = FishModelBuilder.GetScaleForWeight(pendingFish, tonumber(pendingFish.weightKg) or 1)
				local id = pendingFish.id
				local lenF = (id == "sidat_kilat") and 2.5 or ((id == "gurame_raksasa" or id == "bawal_emas" or id == "mas_koki") and 1.45 or 1.75)
				fishTailWeld.C0 = CFrame.new(0, 0, 0.72 * s * lenF) * CFrame.Angles(0, wag, 0)
			end
			if fightData.mood == "Berontak" then
				splashFightTimer += dt
				if splashFightTimer >= 0.45 then
					splashFightTimer = 0
					if splashEmitter then splashEmitter:Emit(10) end
					playOneShot("Splash", 1.15, 0.25)
				end
			end
		end

		fightHeader.Text = string.format("🐟 %s — %.1f m", pendingFish.name, fightData.distanceM)
		moodLbl.Text = (fightData.mood == "Berontak") and "🔥 BERONTAK!" or ((fightData.mood == "Lelah") and "😮 LELAH" or "💨 MENARIK")
		moodLbl.TextColor3 = (fightData.mood == "Berontak") and Color3.fromRGB(255, 95, 95) or ((fightData.mood == "Lelah") and Color3.fromRGB(130, 235, 165) or Color3.fromRGB(255, 210, 110))

		tensionFill.Size = UDim2.new(math.clamp(fightData.tension / 100, 0, 1), 0, 1, 0)
		tensionFill.BackgroundColor3 = fightData.tension >= 85 and Color3.fromRGB(245, 70, 70) or (fightData.tension >= 60 and Color3.fromRGB(245, 190, 65) or Color3.fromRGB(70, 210, 130))
		tensionValLbl.Text = string.format("%d%%", math.round(fightData.tension))

		rodLoadFill.Size = UDim2.new(math.clamp(fightData.rodLoad / 100, 0, 1), 0, 1, 0)
		rodLoadValLbl.Text = string.format("%d%%", math.round(fightData.rodLoad))

		local stamPct = math.clamp(fightData.stamina / math.max(1, fightData.maxStamina), 0, 1)
		staminaFill.Size = UDim2.new(stamPct, 0, 1, 0)
		staminaValLbl.Text = string.format("%d%%", math.round(stamPct * 100))
	end

	-- 5) Lenturan & Getaran Grip Tool Joran
	if rodTool then
		local bendRad = 0
		local shakeRad = 0
		if fishState == "charging" then
			bendRad = math.rad(16 * (chargePower / 100))
		elseif fishState == "fighting" then
			bendRad = -math.rad(24 * (fightData.rodLoad / 100))
			if fightData.mood == "Berontak" then
				shakeRad = math.sin(os.clock() * 38) * math.rad(4)
			end
		end
		rodTool.Grip = CFrame.new(0, -0.1, 0.35) * CFrame.Angles(math.rad(-25) + bendRad, shakeRad, 0)
	end
end)

shopAction:FireServer("RequestSync")
