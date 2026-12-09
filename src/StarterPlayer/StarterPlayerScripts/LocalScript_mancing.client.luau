--!strict
-- LocalScript: taruh di StarterPlayer > StarterPlayerScripts > LocalScript_mancing
-- Sistem Memancing Lengkap gaya Fishing Planet untuk Danau Berkabut:
--  1) GUI Toko Peralatan, Meja Rakit 5 Komponen (wajib lengkap sebelum lempar), Keramba, Jenis Ikan
--  2) Mekanik Lempar (Power Bar), Gigitan, Tarik & Rem Reel (Drag), Tegangan Tali & Beban Joran
--  3) Model 3D Tongkat + Reel + Tali Beam + Pelampung + Ikan berenang & berontak + Lenturan Joran
--  4) Suara air danau dinamis, efek hujan/badai petir, cipratan, reel klik, dan lagu hasil tangkapan

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local FishingCatalog = require(ReplicatedStorage:WaitForChild("FishingCatalog", 20))
local remotes = ReplicatedStorage:WaitForChild("FishingRemotes", 20)
local shopAction = remotes:WaitForChild("ShopAction") :: RemoteEvent
local rigAction = remotes:WaitForChild("RigAction") :: RemoteEvent
local fishingAction = remotes:WaitForChild("FishingAction") :: RemoteEvent
local stateSync = remotes:WaitForChild("StateSync") :: RemoteEvent

local cuacaFolder = ReplicatedStorage:WaitForChild("CuacaMancing", 20)
local cuacaValue = cuacaFolder:WaitForChild("Cuaca") :: StringValue
local autoCycleValue = cuacaFolder:WaitForChild("AutoCycle") :: BoolValue
local setWeatherEvent = cuacaFolder:WaitForChild("SetWeather") :: RemoteEvent

-- BukaMenu shared coordination dengan script peta lainnya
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
local isMuted = false
local fishingModeActive = true

-- State sesi memancing: "idle" | "charging" | "waiting" | "bite" | "fighting" | "result"
local fishState = "idle"
local chargePower = 0
local chargeDir = 1
local isHoldingAction = false

local castOriginWorld = Vector3.zero
local bobberPos = Vector3.zero
local pendingFish: any = nil
local fightData = {
	distanceM = 15,
	maxDistanceM = 20,
	tension = 0,       -- 0..100 (100 = putus)
	rodLoad = 0,       -- 0..100
	dragPct = 50,      -- 10..100
	stamina = 50,
	maxStamina = 50,
	mood = "Menarik",  -- "Menarik" | "Berontak" | "Lelah"
	moodTimer = 2.0,
	surgePhase = 0,
	biteDeadline = 0,
}

-- ===== AUDIO SYSTEM (AMAN & TAHAN ERROR) =====
local audioFolder = Instance.new("Folder")
audioFolder.Name = "FishingAudio"
audioFolder.Parent = workspace

local sounds = {} :: { [string]: Sound }
local function createSound(name: string, id: string, looped: boolean, vol: number): Sound
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = id
	s.Looped = looped
	s.Volume = vol
	s.Parent = audioFolder
	sounds[name] = s
	return s
end

createSound("WaterAmbience", FishingCatalog.SOUND_IDS.WaterAmbience, true, 0)
createSound("RainLoop", FishingCatalog.SOUND_IDS.RainLoop, true, 0)
createSound("Thunder", FishingCatalog.SOUND_IDS.Thunder, false, 0.55)
createSound("Splash", FishingCatalog.SOUND_IDS.Splash, false, 0.45)
createSound("ReelClick", FishingCatalog.SOUND_IDS.ReelClick, false, 0.35)
createSound("CastWhoosh", FishingCatalog.SOUND_IDS.CastWhoosh, false, 0.4)
createSound("LineSnap", FishingCatalog.SOUND_IDS.LineSnap, false, 0.5)
createSound("BiteChime", FishingCatalog.SOUND_IDS.BiteChime, false, 0.5)
createSound("CatchFanfare", FishingCatalog.SOUND_IDS.CatchFanfare, false, 0.55)

task.spawn(function()
	task.wait(1)
	if sounds.WaterAmbience then
		pcall(function() sounds.WaterAmbience:Play() end)
	end
	if sounds.RainLoop then
		pcall(function() sounds.RainLoop:Play() end)
	end
end)

local function playOneShot(name: string, pitch: number?, volOverride: number?)
	if isMuted then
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
	task.delay(3.5, function()
		if toastId == myId then
			toastLbl.Visible = false
		end
	end)
end

-- ===== DOCK KANAN BAWAH (TOKO, RAKIT, KERAMBA, IKAN, CUACA, AUDIO) =====
local dockFrame = Instance.new("Frame")
dockFrame.AnchorPoint = Vector2.new(1, 1)
dockFrame.Position = UDim2.new(1, -14, 1, -14)
dockFrame.Size = UDim2.new(0, 310, 0, 92)
dockFrame.BackgroundColor3 = Color3.fromRGB(14, 20, 28)
dockFrame.BackgroundTransparency = 0.12
dockFrame.Parent = gui
addCorner(dockFrame, 12)
addStroke(dockFrame, Color3.fromRGB(64, 130, 175), 1.3, 0.35)

local statusTop = Instance.new("Frame")
statusTop.Position = UDim2.new(0, 8, 0, 6)
statusTop.Size = UDim2.new(1, -16, 0, 30)
statusTop.BackgroundTransparency = 1
statusTop.Parent = dockFrame

local rigStatusLbl = Instance.new("TextLabel")
rigStatusLbl.Size = UDim2.new(0.58, 0, 1, 0)
rigStatusLbl.BackgroundColor3 = Color3.fromRGB(32, 42, 56)
rigStatusLbl.TextColor3 = Color3.fromRGB(255, 210, 120)
rigStatusLbl.Font = Enum.Font.GothamBold
rigStatusLbl.TextSize = 11
rigStatusLbl.Text = "⚠️ Belum Rakit (0/5)"
rigStatusLbl.Parent = statusTop
addCorner(rigStatusLbl, 7)

local weatherBtn = Instance.new("TextButton")
weatherBtn.Position = UDim2.new(0.60, 0, 0, 0)
weatherBtn.Size = UDim2.new(0.28, 0, 1, 0)
weatherBtn.BackgroundColor3 = Color3.fromRGB(26, 46, 68)
weatherBtn.TextColor3 = Color3.fromRGB(220, 240, 255)
weatherBtn.Font = Enum.Font.GothamBold
weatherBtn.TextSize = 11
weatherBtn.Text = "☀️ Cerah"
weatherBtn.Parent = statusTop
addCorner(weatherBtn, 7)

local muteBtn = Instance.new("TextButton")
muteBtn.Position = UDim2.new(0.90, 0, 0, 0)
muteBtn.Size = UDim2.new(0.10, 0, 1, 0)
muteBtn.BackgroundColor3 = Color3.fromRGB(28, 36, 48)
muteBtn.TextColor3 = Color3.new(1, 1, 1)
muteBtn.Font = Enum.Font.GothamBold
muteBtn.TextSize = 13
muteBtn.Text = "🔊"
muteBtn.Parent = statusTop
addCorner(muteBtn, 7)

local dockBtns = Instance.new("Frame")
dockBtns.Position = UDim2.new(0, 8, 0, 42)
dockBtns.Size = UDim2.new(1, -16, 0, 42)
dockBtns.BackgroundTransparency = 1
dockBtns.Parent = dockFrame

local dockLayout = Instance.new("UIListLayout")
dockLayout.FillDirection = Enum.FillDirection.Horizontal
dockLayout.Padding = UDim.new(0, 6)
dockLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
dockLayout.Parent = dockBtns

local function makeDockBtn(text: string, bg: Color3): TextButton
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(0.235, 0, 1, 0)
	b.BackgroundColor3 = bg
	b.TextColor3 = Color3.fromRGB(245, 250, 255)
	b.Font = Enum.Font.GothamBold
	b.TextSize = 11
	b.TextWrapped = true
	b.Text = text
	b.Parent = dockBtns
	addCorner(b, 8)
	return b
end

local btnToko = makeDockBtn("🛒 Toko", Color3.fromRGB(38, 108, 138))
local btnRakit = makeDockBtn("🔧 Rakit", Color3.fromRGB(168, 104, 34))
local btnKeramba = makeDockBtn("🧺 Keramba", Color3.fromRGB(44, 122, 86))
local btnIkan = makeDockBtn("📖 Ikan", Color3.fromRGB(68, 86, 136))

-- ===== KONTROL MANCING TENGAH BAWAH (LEMPAR / GIGITAN / FIGHT HUD) =====
local fightPanel = Instance.new("Frame")
fightPanel.AnchorPoint = Vector2.new(0.5, 1)
fightPanel.Position = UDim2.new(0.5, 0, 1, -86)
fightPanel.Size = UDim2.new(0, 360, 0, 152)
fightPanel.BackgroundColor3 = Color3.fromRGB(14, 19, 27)
fightPanel.BackgroundTransparency = 0.08
fightPanel.Visible = false
fightPanel.Parent = gui
addCorner(fightPanel, 12)
addStroke(fightPanel, Color3.fromRGB(70, 165, 215), 1.4, 0.25)

local fightHeader = Instance.new("TextLabel")
fightHeader.Position = UDim2.new(0, 12, 0, 6)
fightHeader.Size = UDim2.new(1, -24, 0, 22)
fightHeader.BackgroundTransparency = 1
fightHeader.TextColor3 = Color3.fromRGB(255, 226, 135)
fightHeader.Font = Enum.Font.GothamBlack
fightHeader.TextSize = 13
fightHeader.TextXAlignment = Enum.TextXAlignment.Left
fightHeader.Text = "🐟 Ikan Menyambar! — 15.0 m"
fightHeader.Parent = fightPanel

local moodLbl = Instance.new("TextLabel")
moodLbl.AnchorPoint = Vector2.new(1, 0)
moodLbl.Position = UDim2.new(1, -12, 0, 6)
moodLbl.Size = UDim2.new(0, 120, 0, 22)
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
	lbl.Size = UDim2.new(0.45, 0, 0, 16)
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
	valLbl.Size = UDim2.new(0.45, 0, 0, 16)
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

-- Rem Reel (Drag Control)
local dragRow = Instance.new("Frame")
dragRow.Position = UDim2.new(0, 12, 0, 122)
dragRow.Size = UDim2.new(1, -24, 0, 24)
dragRow.BackgroundTransparency = 1
dragRow.Parent = fightPanel

local btnDragDown = Instance.new("TextButton")
btnDragDown.Size = UDim2.new(0, 84, 1, 0)
btnDragDown.BackgroundColor3 = Color3.fromRGB(48, 62, 82)
btnDragDown.TextColor3 = Color3.new(1, 1, 1)
btnDragDown.Font = Enum.Font.GothamBold
btnDragDown.TextSize = 11
btnDragDown.Text = "Q: Rem -"
btnDragDown.Parent = dragRow
addCorner(btnDragDown, 6)

local dragLbl = Instance.new("TextLabel")
dragLbl.Position = UDim2.new(0, 90, 0, 0)
dragLbl.Size = UDim2.new(1, -180, 1, 0)
dragLbl.BackgroundTransparency = 1
dragLbl.TextColor3 = Color3.fromRGB(235, 245, 255)
dragLbl.Font = Enum.Font.GothamBold
dragLbl.TextSize = 12
dragLbl.Text = "Rem Reel (Drag): 50%"
dragLbl.Parent = dragRow

local btnDragUp = Instance.new("TextButton")
btnDragUp.AnchorPoint = Vector2.new(1, 0)
btnDragUp.Position = UDim2.new(1, 0, 0, 0)
btnDragUp.Size = UDim2.new(0, 84, 1, 0)
btnDragUp.BackgroundColor3 = Color3.fromRGB(48, 62, 82)
btnDragUp.TextColor3 = Color3.new(1, 1, 1)
btnDragUp.Font = Enum.Font.GothamBold
btnDragUp.TextSize = 11
btnDragUp.Text = "E: Rem +"
btnDragUp.Parent = dragRow
addCorner(btnDragUp, 6)

-- Power Charge Bar (muncul saat tahan lempar)
local powerBarBg = Instance.new("Frame")
powerBarBg.AnchorPoint = Vector2.new(0.5, 1)
powerBarBg.Position = UDim2.new(0.5, 0, 1, -78)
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

-- Tombol Utama Memancing (Bawah Tengah)
local mainActionBtn = Instance.new("TextButton")
mainActionBtn.AnchorPoint = Vector2.new(0.5, 1)
mainActionBtn.Position = UDim2.new(0.5, 0, 1, -16)
mainActionBtn.Size = UDim2.new(0, 260, 0, 52)
mainActionBtn.BackgroundColor3 = Color3.fromRGB(28, 126, 152)
mainActionBtn.TextColor3 = Color3.new(1, 1, 1)
mainActionBtn.Font = Enum.Font.GothamBlack
mainActionBtn.TextSize = 14
mainActionBtn.Text = "🔧 RAKIT PANCING DULU"
mainActionBtn.Parent = gui
addCorner(mainActionBtn, 12)
addStroke(mainActionBtn, Color3.fromRGB(145, 225, 255), 1.5, 0.35)

-- ===== MODAL CONTAINER BERSAMA =====
local modalFrame = Instance.new("Frame")
modalFrame.AnchorPoint = Vector2.new(0.5, 0.5)
modalFrame.Position = UDim2.new(0.5, 0, 0.5, -10)
modalFrame.Size = UDim2.new(0, 560, 0, 420)
modalFrame.BackgroundColor3 = Color3.fromRGB(15, 21, 30)
modalFrame.BackgroundTransparency = 0.04
modalFrame.Visible = false
modalFrame.ZIndex = 20
modalFrame.Parent = gui
addCorner(modalFrame, 14)
addStroke(modalFrame, Color3.fromRGB(76, 164, 215), 1.6, 0.2)

local modalTitle = Instance.new("TextLabel")
modalTitle.Position = UDim2.new(0, 16, 0, 10)
modalTitle.Size = UDim2.new(1, -140, 0, 28)
modalTitle.BackgroundTransparency = 1
modalTitle.TextColor3 = Color3.fromRGB(255, 224, 130)
modalTitle.Font = Enum.Font.GothamBlack
modalTitle.TextSize = 17
modalTitle.TextXAlignment = Enum.TextXAlignment.Left
modalTitle.ZIndex = 21
modalTitle.Parent = modalFrame

local modalCoins = Instance.new("TextLabel")
modalCoins.AnchorPoint = Vector2.new(1, 0)
modalCoins.Position = UDim2.new(1, -50, 0, 12)
modalCoins.Size = UDim2.new(0, 130, 0, 24)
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
catchModal.Position = UDim2.new(0.5, 0, 0.5, 0)
catchModal.Size = UDim2.new(0, 360, 0, 230)
catchModal.BackgroundColor3 = Color3.fromRGB(16, 24, 34)
catchModal.Visible = false
catchModal.ZIndex = 25
catchModal.Parent = gui
addCorner(catchModal, 14)
local catchStroke = addStroke(catchModal, Color3.fromRGB(255, 200, 75), 2, 0.1)

local catchTitle = Instance.new("TextLabel")
catchTitle.Position = UDim2.new(0, 16, 0, 12)
catchTitle.Size = UDim2.new(1, -32, 0, 26)
catchTitle.BackgroundTransparency = 1
catchTitle.TextColor3 = Color3.fromRGB(255, 224, 120)
catchTitle.Font = Enum.Font.GothamBlack
catchTitle.TextSize = 17
catchTitle.Text = "🎉 TANGKAPAN BERHASIL!"
catchTitle.ZIndex = 26
catchTitle.Parent = catchModal

local catchInfo = Instance.new("TextLabel")
catchInfo.Position = UDim2.new(0, 16, 0, 44)
catchInfo.Size = UDim2.new(1, -32, 0, 110)
catchInfo.BackgroundColor3 = Color3.fromRGB(22, 32, 46)
catchInfo.TextColor3 = Color3.fromRGB(240, 248, 255)
catchInfo.Font = Enum.Font.GothamBold
catchInfo.TextSize = 14
catchInfo.TextWrapped = true
catchInfo.ZIndex = 26
catchInfo.Parent = catchModal
addCorner(catchInfo, 10)

local btnCatchSell = Instance.new("TextButton")
btnCatchSell.Position = UDim2.new(0, 16, 1, -56)
btnCatchSell.Size = UDim2.new(0.46, 0, 0, 42)
btnCatchSell.BackgroundColor3 = Color3.fromRGB(40, 148, 92)
btnCatchSell.TextColor3 = Color3.new(1, 1, 1)
btnCatchSell.Font = Enum.Font.GothamBlack
btnCatchSell.TextSize = 13
btnCatchSell.Text = "💰 Jual Langsung"
btnCatchSell.ZIndex = 26
btnCatchSell.Parent = catchModal
addCorner(btnCatchSell, 9)

local btnCatchKeep = Instance.new("TextButton")
btnCatchKeep.AnchorPoint = Vector2.new(1, 0)
btnCatchKeep.Position = UDim2.new(1, -16, 1, -56)
btnCatchKeep.Size = UDim2.new(0.46, 0, 0, 42)
btnCatchKeep.BackgroundColor3 = Color3.fromRGB(48, 114, 168)
btnCatchKeep.TextColor3 = Color3.new(1, 1, 1)
btnCatchKeep.Font = Enum.Font.GothamBlack
btnCatchKeep.TextSize = 13
btnCatchKeep.Text = "🧺 Simpan Keramba"
btnCatchKeep.ZIndex = 26
btnCatchKeep.Parent = catchModal
addCorner(btnCatchKeep, 9)

-- ===== RENDER KONTEN MODAL =====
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
	if not list then
		return false
	end
	for _, v in ipairs(list) do
		if v == id then
			return true
		end
	end
	return false
end

local function renderModalContent()
	modalCoins.Text = "💰 " .. tostring(currentCoins) .. " Sen"
	clearChildren(subBar)
	clearChildren(modalScroll, { "UIListLayout", "UIPadding" })

	if not currentProfile then
		return
	end

	if activeModalKind == "mancing_toko" then
		modalTitle.Text = "🛒 Toko Peralatan Pancing"
		local lay = Instance.new("UIListLayout")
		lay.FillDirection = Enum.FillDirection.Horizontal
		lay.Padding = UDim.new(0, 6)
		lay.Parent = subBar

		local tabs = {
			{ id = "rod", label = "Tongkat" },
			{ id = "reel", label = "Reel" },
			{ id = "line", label = "Tali" },
			{ id = "hook", label = "Kail" },
			{ id = "bait", label = "Umpan" },
		}
		for _, t in ipairs(tabs) do
			local tb = Instance.new("TextButton")
			tb.Size = UDim2.new(0.188, 0, 1, 0)
			tb.BackgroundColor3 = (activeShopTab == t.id) and Color3.fromRGB(48, 148, 188) or Color3.fromRGB(30, 40, 54)
			tb.TextColor3 = Color3.new(1, 1, 1)
			tb.Font = Enum.Font.GothamBold
			tb.TextSize = 12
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
				statText = string.format("Target Ikan: %.1f–%.1fkg • Hook Bonus +%d%%", item.minFishWeight, item.maxFishWeight, math.round(item.hookSetBonus * 100))
			else
				local qty = tonumber(currentProfile.baitInventory[item.id]) or 0
				statText = string.format("Isi +%d/beli • Stok kamu: %d • Bonus Langka +%d%%", item.packQty, qty, math.round(item.rarityBonus * 100))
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

			local actBtn = Instance.new("TextButton")
			actBtn.AnchorPoint = Vector2.new(1, 0.5)
			actBtn.Position = UDim2.new(1, -10, 0.5, 0)
			actBtn.Size = UDim2.new(0, 124, 0, 40)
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
					actBtn.BackgroundColor3 = Color3.fromRGB(54, 72, 92)
					actBtn.Text = "✅ Terpasang"
				elseif owned then
					actBtn.BackgroundColor3 = Color3.fromRGB(52, 122, 178)
					actBtn.Text = "Pasang di Joran"
					actBtn.Activated:Connect(function()
						rigAction:FireServer("EquipPart", activeShopTab, item.id)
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
		modalTitle.Text = "🔧 Meja Rakit Pancing (5 Komponen Wajib)"

		local banner = Instance.new("TextLabel")
		banner.Size = UDim2.new(0.66, 0, 1, 0)
		banner.BackgroundColor3 = isRigReady and Color3.fromRGB(32, 96, 66) or Color3.fromRGB(118, 56, 42)
		banner.TextColor3 = Color3.new(1, 1, 1)
		banner.Font = Enum.Font.GothamBold
		banner.TextSize = 11
		banner.Text = isRigReady and "✅ Pancing lengkap! Siap melempar kail ke danau." or ("⚠️ Kurang: " .. table.concat(missingParts, ", "))
		banner.TextWrapped = true
		banner.ZIndex = 22
		banner.Parent = subBar
		addCorner(banner, 7)

		local autoBtn = Instance.new("TextButton")
		autoBtn.AnchorPoint = Vector2.new(1, 0)
		autoBtn.Position = UDim2.new(1, 0, 0, 0)
		autoBtn.Size = UDim2.new(0.32, 0, 1, 0)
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
			{ key = "rod", label = "1. Tongkat Pancing", catalog = FishingCatalog.RODS, map = FishingCatalog.RODS_BY_ID, owned = currentProfile.ownedRods, curId = currentProfile.rig.rodId },
			{ key = "reel", label = "2. Reel Pancing", catalog = FishingCatalog.REELS, map = FishingCatalog.REELS_BY_ID, owned = currentProfile.ownedReels, curId = currentProfile.rig.reelId },
			{ key = "line", label = "3. Tali Pancing", catalog = FishingCatalog.LINES, map = FishingCatalog.LINES_BY_ID, owned = currentProfile.ownedLines, curId = currentProfile.rig.lineId },
			{ key = "hook", label = "4. Kail Pancing", catalog = FishingCatalog.HOOKS, map = FishingCatalog.HOOKS_BY_ID, owned = currentProfile.ownedHooks, curId = currentProfile.rig.hookId },
			{ key = "bait", label = "5. Umpan", catalog = FishingCatalog.BAITS, map = FishingCatalog.BAITS_BY_ID, owned = nil, curId = currentProfile.rig.baitId },
		}

		for _, sl in ipairs(slots) do
			local card = Instance.new("Frame")
			card.Size = UDim2.new(1, 0, 0, 74)
			card.BackgroundColor3 = Color3.fromRGB(22, 30, 42)
			card.ZIndex = 22
			card.Parent = modalScroll
			addCorner(card, 9)

			local equippedSpec = sl.curId and sl.map[sl.curId] or nil
			local baitQty = (sl.key == "bait" and sl.curId) and (tonumber(currentProfile.baitInventory[sl.curId]) or 0) or 0
			local okSlot = (equippedSpec ~= nil) and (sl.key ~= "bait" or baitQty > 0)

			local lbl = Instance.new("TextLabel")
			lbl.Position = UDim2.new(0, 12, 0, 8)
			lbl.Size = UDim2.new(1, -152, 0, 20)
			lbl.BackgroundTransparency = 1
			lbl.TextColor3 = okSlot and Color3.fromRGB(130, 240, 175) or Color3.fromRGB(255, 170, 140)
			lbl.Font = Enum.Font.GothamBlack
			lbl.TextSize = 13
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.Text = sl.label .. (okSlot and " — TERPASANG" or " — KOSONG")
			lbl.ZIndex = 23
			lbl.Parent = card

			local curTxt = Instance.new("TextLabel")
			curTxt.Position = UDim2.new(0, 12, 0, 32)
			curTxt.Size = UDim2.new(1, -152, 0, 32)
			curTxt.BackgroundTransparency = 1
			curTxt.TextColor3 = Color3.fromRGB(206, 222, 238)
			curTxt.Font = Enum.Font.Gotham
			curTxt.TextSize = 12
			curTxt.TextXAlignment = Enum.TextXAlignment.Left
			if equippedSpec then
				if sl.key == "bait" then
					curTxt.Text = equippedSpec.name .. " (Sisa: " .. baitQty .. ")"
				else
					curTxt.Text = equippedSpec.name
				end
			else
				curTxt.Text = "Belum ada komponen terpasang. Beli di Toko atau pilih milikmu."
			end
			curTxt.ZIndex = 23
			curTxt.Parent = card

			-- Cari kandidat yang tersedia untuk tombol Ganti / Beli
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
			swapBtn.Size = UDim2.new(0, 130, 0, 38)
			swapBtn.TextColor3 = Color3.new(1, 1, 1)
			swapBtn.Font = Enum.Font.GothamBold
			swapBtn.TextSize = 11
			swapBtn.ZIndex = 23
			swapBtn.Parent = card
			addCorner(swapBtn, 8)

			if #choices == 0 then
				swapBtn.BackgroundColor3 = Color3.fromRGB(42, 128, 158)
				swapBtn.Text = "🛒 Beli di Toko"
				swapBtn.Activated:Connect(function()
					activeModalKind = "mancing_toko"
					activeShopTab = sl.key
					renderModalContent()
				end)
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

	elseif activeModalKind == "mancing_keramba" then
		modalTitle.Text = "🧺 Keramba Hasil Tangkapan (" .. #currentProfile.keepnet .. "/25)"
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
		summary.Text = string.format("Total Ikan: %d • Nilai Total: %d Sen", #currentProfile.keepnet, totalVal)
		summary.ZIndex = 22
		summary.Parent = subBar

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

		if #currentProfile.keepnet == 0 then
			local empty = Instance.new("TextLabel")
			empty.Size = UDim2.new(1, 0, 0, 80)
			empty.BackgroundTransparency = 1
			empty.TextColor3 = Color3.fromRGB(165, 185, 205)
			empty.Font = Enum.Font.Gotham
			empty.TextSize = 13
			empty.Text = "Keramba masih kosong. Rakit pancingmu dan lempar umpan ke danau!"
			empty.ZIndex = 22
			empty.Parent = modalScroll
		else
			for idx, item in ipairs(currentProfile.keepnet) do
				local row = Instance.new("Frame")
				row.Size = UDim2.new(1, 0, 0, 54)
				row.BackgroundColor3 = Color3.fromRGB(22, 30, 42)
				row.ZIndex = 22
				row.Parent = modalScroll
				addCorner(row, 9)

				local rColor = FishingCatalog.RARITY_COLORS[item.rarity] or Color3.fromRGB(220, 230, 240)
				local lbl = Instance.new("TextLabel")
				lbl.Position = UDim2.new(0, 12, 0, 6)
				lbl.Size = UDim2.new(1, -130, 0, 42)
				lbl.BackgroundTransparency = 1
				lbl.TextColor3 = rColor
				lbl.Font = Enum.Font.GothamBold
				lbl.TextSize = 13
				lbl.TextXAlignment = Enum.TextXAlignment.Left
				lbl.Text = string.format("%s [%s] — %.2f kg", item.name, item.rarity, tonumber(item.weightKg) or 0)
				lbl.ZIndex = 23
				lbl.Parent = row

				local sellBtn = Instance.new("TextButton")
				sellBtn.AnchorPoint = Vector2.new(1, 0.5)
				sellBtn.Position = UDim2.new(1, -10, 0.5, 0)
				sellBtn.Size = UDim2.new(0, 110, 0, 34)
				sellBtn.BackgroundColor3 = Color3.fromRGB(40, 138, 86)
				sellBtn.TextColor3 = Color3.new(1, 1, 1)
				sellBtn.Font = Enum.Font.GothamBold
				sellBtn.TextSize = 11
				sellBtn.Text = "Jual +" .. tostring(item.value)
				sellBtn.ZIndex = 23
				sellBtn.Parent = row
				addCorner(sellBtn, 7)
				sellBtn.Activated:Connect(function()
					shopAction:FireServer("SellKeepnetOne", idx)
				end)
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
				if bs then
					table.insert(baitNames, bs.name)
				end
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
btnToko.Activated:Connect(function()
	if modalFrame.Visible and activeModalKind == "mancing_toko" then
		closeModal()
	else
		openModal("mancing_toko")
	end
end)
btnRakit.Activated:Connect(function()
	if modalFrame.Visible and activeModalKind == "mancing_rakit" then
		closeModal()
	else
		openModal("mancing_rakit")
	end
end)
btnKeramba.Activated:Connect(function()
	if modalFrame.Visible and activeModalKind == "mancing_keramba" then
		closeModal()
	else
		openModal("mancing_keramba")
	end
end)
btnIkan.Activated:Connect(function()
	if modalFrame.Visible and activeModalKind == "mancing_ikan" then
		closeModal()
	else
		openModal("mancing_ikan")
	end
end)

muteBtn.Activated:Connect(function()
	isMuted = not isMuted
	muteBtn.Text = isMuted and "🔇" or "🔊"
	if isMuted then
		if sounds.WaterAmbience then sounds.WaterAmbience.Volume = 0 end
		if sounds.RainLoop then sounds.RainLoop.Volume = 0 end
	end
end)

weatherBtn.Activated:Connect(function()
	local cur = cuacaValue.Value
	local nextW = FishingCatalog.WEATHER_ORDER[1]
	for i, wid in ipairs(FishingCatalog.WEATHER_ORDER) do
		if wid == cur then
			nextW = FishingCatalog.WEATHER_ORDER[(i % #FishingCatalog.WEATHER_ORDER) + 1]
			break
		end
	end
	setWeatherEvent:FireServer(nextW)
	local cfg = FishingCatalog.WEATHERS[nextW]
	showToast("Cuaca diubah ke: " .. (cfg and cfg.label or nextW), "info")
end)

ProximityPromptService.PromptTriggered:Connect(function(prompt, plr)
	if plr ~= player then
		return
	end
	if prompt.Name == "MancingTokoPrompt" then
		openModal("mancing_toko")
	elseif prompt.Name == "MancingRakitPrompt" then
		openModal("mancing_rakit")
	elseif prompt.Name == "MancingKerambaPrompt" then
		openModal("mancing_keramba")
	end
end)

-- ===== VISUAL 3D JORAN, REEL, PELAMPUNG, TALI BEAM & IKAN =====
local rodModel: Model? = nil
local rodBaseWeld: Weld? = nil
local rodTipAtt: Attachment? = nil
local reelCrank: BasePart? = nil
local reelCrankWeld: Weld? = nil
local bobberPart: Part? = nil
local bobberAtt: Attachment? = nil
local lineBeam: Beam? = nil
local fish3DModel: Model? = nil
local fishTailWeld: Weld? = nil
local splashEmitter: ParticleEmitter? = nil

local function destroyCastVisuals()
	if lineBeam then lineBeam:Destroy() lineBeam = nil end
	if bobberPart then bobberPart:Destroy() bobberPart = nil end
	bobberAtt = nil
	splashEmitter = nil
	if fish3DModel then fish3DModel:Destroy() fish3DModel = nil end
	fishTailWeld = nil
end

local function rebuildRodVisual()
	if rodModel then
		rodModel:Destroy()
		rodModel = nil
		rodBaseWeld = nil
		rodTipAtt = nil
		reelCrank = nil
		reelCrankWeld = nil
	end

	if not currentProfile or not currentProfile.rig then
		return
	end
	local rodSpec = currentProfile.rig.rodId and FishingCatalog.RODS_BY_ID[currentProfile.rig.rodId]
	local reelSpec = currentProfile.rig.reelId and FishingCatalog.REELS_BY_ID[currentProfile.rig.reelId]
	local lineSpec = currentProfile.rig.lineId and FishingCatalog.LINES_BY_ID[currentProfile.rig.lineId]
	if not rodSpec then
		return
	end

	local char = player.Character
	if not char then
		return
	end
	local hand = (char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")) :: BasePart?
	if not hand then
		return
	end

	local model = Instance.new("Model")
	model.Name = "JoranPancing3D"
	model.Parent = char

	local handle = Instance.new("Part")
	handle.Name = "GagangJoran"
	handle.Size = Vector3.new(0.18, 0.18, 1.4)
	handle.Color = Color3.fromRGB(142, 98, 60)
	handle.Material = Enum.Material.Wood
	handle.CanCollide = false
	handle.Massless = true
	handle.Parent = model

	local weld = Instance.new("Weld")
	weld.Part0 = hand
	weld.Part1 = handle
	weld.C0 = CFrame.new(0, -0.15, -0.45) * CFrame.Angles(math.rad(-25), 0, 0)
	weld.Parent = handle

	local shaftLen = 4.6 + (rodSpec.tier - 1) * 0.65
	local shaft = Instance.new("Part")
	shaft.Name = "BatangJoran"
	shaft.Size = Vector3.new(0.08, 0.08, shaftLen)
	shaft.Color = rodSpec.color
	shaft.Material = Enum.Material.SmoothPlastic
	shaft.CanCollide = false
	shaft.Massless = true
	shaft.Parent = model

	local sw = Instance.new("Weld")
	sw.Part0 = handle
	sw.Part1 = shaft
	sw.C0 = CFrame.new(0, 0.04, -(0.7 + shaftLen / 2))
	sw.Parent = shaft

	local tipPart = Instance.new("Part")
	tipPart.Name = "UjungJoran"
	tipPart.Size = Vector3.new(0.05, 0.05, 0.12)
	tipPart.Color = Color3.fromRGB(255, 110, 75)
	tipPart.Material = Enum.Material.Neon
	tipPart.CanCollide = false
	tipPart.Massless = true
	tipPart.Parent = model

	local tw = Instance.new("Weld")
	tw.Part0 = shaft
	tw.Part1 = tipPart
	tw.C0 = CFrame.new(0, 0, -shaftLen / 2 - 0.05)
	tw.Parent = tipPart

	local att = Instance.new("Attachment")
	att.Name = "TipAttachment"
	att.Parent = tipPart

	if reelSpec then
		local reelBody = Instance.new("Part")
		reelBody.Name = "ReelBody"
		reelBody.Shape = Enum.PartType.Cylinder
		reelBody.Size = Vector3.new(0.28, 0.34, 0.34)
		reelBody.Color = reelSpec.color
		reelBody.Material = Enum.Material.Metal
		reelBody.CanCollide = false
		reelBody.Massless = true
		reelBody.Parent = model

		local rw = Instance.new("Weld")
		rw.Part0 = handle
		rw.Part1 = reelBody
		rw.C0 = CFrame.new(0, -0.22, -0.45)
		rw.Parent = reelBody

		local crank = Instance.new("Part")
		crank.Name = "ReelCrank"
		crank.Size = Vector3.new(0.24, 0.06, 0.06)
		crank.Color = Color3.fromRGB(230, 234, 240)
		crank.Material = Enum.Material.Metal
		crank.CanCollide = false
		crank.Massless = true
		crank.Parent = model

		local cw = Instance.new("Weld")
		cw.Part0 = reelBody
		cw.Part1 = crank
		cw.C0 = CFrame.new(0.18, 0, 0)
		cw.Parent = crank

		reelCrank = crank
		reelCrankWeld = cw
	end

	-- Simpan warna tali ke atribut model
	model:SetAttribute("LineColor", lineSpec and lineSpec.color or Color3.fromRGB(210, 234, 245))

	rodModel = model
	rodBaseWeld = weld
	rodTipAtt = att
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

	if rodTipAtt then
		local beam = Instance.new("Beam")
		beam.Attachment0 = rodTipAtt
		beam.Attachment1 = bAtt
		beam.Width0 = 0.035
		beam.Width1 = 0.035
		beam.Segments = 14
		beam.CurveSize0 = -1.2
		beam.CurveSize1 = -0.6
		local col = rodModel and rodModel:GetAttribute("LineColor")
		beam.Color = ColorSequence.new(typeof(col) == "Color3" and col or Color3.fromRGB(215, 238, 250))
		beam.FaceCamera = true
		beam.Parent = bob
		lineBeam = beam
	end

	bobberPart = bob
	bobberAtt = bAtt
	splashEmitter = splash
	splash:Emit(16)
end

local function spawnFightingFish3D(fishInfo: any)
	if fish3DModel then
		fish3DModel:Destroy()
	end
	local sc = tonumber(fishInfo.sizeScale) or 1.0
	local c = fishInfo.color or { 220, 120, 80 }
	local col = Color3.fromRGB(c[1] or 220, c[2] or 120, c[3] or 80)

	local fm = Instance.new("Model")
	fm.Name = "IkanTerpancing3D"
	fm.Parent = workspace

	local body = Instance.new("Part")
	body.Name = "Body"
	body.Size = Vector3.new(0.65 * sc, 0.85 * sc, 1.8 * sc)
	body.Color = col
	body.Material = Enum.Material.SmoothPlastic
	body.Anchored = true
	body.CanCollide = false
	body.Position = bobberPos - Vector3.new(0, 0.9, 0)
	body.Parent = fm

	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = body

	local tail = Instance.new("Part")
	tail.Name = "Tail"
	tail.Size = Vector3.new(0.18 * sc, 0.7 * sc, 0.75 * sc)
	tail.Color = col:Lerp(Color3.new(1, 1, 1), 0.25)
	tail.Material = Enum.Material.SmoothPlastic
	tail.CanCollide = false
	tail.Massless = true
	tail.Parent = fm

	local tw = Instance.new("Weld")
	tw.Part0 = body
	tw.Part1 = tail
	tw.C0 = CFrame.new(0, 0, 0.95 * sc)
	tw.Parent = tail

	fm.PrimaryPart = body
	fish3DModel = fm
	fishTailWeld = tw
end

-- ===== DETEKSI AIR DANAU / LAUT =====
local function findWaterLandingPoint(distStuds: number): (boolean, Vector3)
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then
		return false, Vector3.zero
	end

	local forward = Vector3.new(hrp.CFrame.LookVector.X, 0, hrp.CFrame.LookVector.Z)
	if forward.Magnitude < 0.01 then
		forward = Vector3.new(0, 0, -1)
	end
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

	-- Fallback: cek apakah dekat permukaan air danau/laut Peta (Y = -1.5)
	if (hit == nil or hit.Position.Y < -1.2) then
		return true, Vector3.new(targetXZ.X, -1.45, targetXZ.Z)
	end

	return false, hit.Position
end

-- ===== LOGIKA MEMANCING CLIENT =====
local function updateMainButtonUI()
	if not isRigReady then
		mainActionBtn.BackgroundColor3 = Color3.fromRGB(168, 96, 36)
		mainActionBtn.Text = "🔧 RAKIT PANCING (" .. tostring(5 - #missingParts) .. "/5)"
		rigStatusLbl.BackgroundColor3 = Color3.fromRGB(108, 48, 38)
		rigStatusLbl.TextColor3 = Color3.fromRGB(255, 200, 175)
		rigStatusLbl.Text = "⚠️ Belum Rakit (" .. tostring(5 - #missingParts) .. "/5)"
	else
		local baitId = currentProfile and currentProfile.rig and currentProfile.rig.baitId
		local qty = (baitId and currentProfile.baitInventory and tonumber(currentProfile.baitInventory[baitId])) or 0
		rigStatusLbl.BackgroundColor3 = Color3.fromRGB(28, 88, 60)
		rigStatusLbl.TextColor3 = Color3.fromRGB(170, 255, 205)
		rigStatusLbl.Text = "✅ Siap • Umpan x" .. tostring(qty)

		if fishState == "idle" then
			mainActionBtn.BackgroundColor3 = Color3.fromRGB(26, 132, 162)
			mainActionBtn.Text = "🎣 TAHAN [F] / KLIK LEMPAR"
		elseif fishState == "charging" then
			mainActionBtn.BackgroundColor3 = Color3.fromRGB(214, 146, 42)
			mainActionBtn.Text = "⚡ LEPASKAN UNTUK LEMPAR!"
		elseif fishState == "waiting" then
			mainActionBtn.BackgroundColor3 = Color3.fromRGB(54, 72, 96)
			mainActionBtn.Text = "⏳ MENUNGGU GIGITAN... (Klik Batal)"
		elseif fishState == "bite" then
			mainActionBtn.BackgroundColor3 = Color3.fromRGB(224, 68, 52)
			mainActionBtn.Text = "⚡ IKAN MENYAMBAR! TARIK (F)"
		elseif fishState == "fighting" then
			mainActionBtn.BackgroundColor3 = Color3.fromRGB(40, 148, 92)
			mainActionBtn.Text = "🔄 TAHAN [F] / KLIK GULUNG"
		end
	end
end

local function adjustDrag(delta: number)
	fightData.dragPct = math.clamp(fightData.dragPct + delta, 10, 100)
	dragLbl.Text = string.format("Rem Reel (Drag): %d%%", fightData.dragPct)
end

btnDragDown.Activated:Connect(function() adjustDrag(-10) end)
btnDragUp.Activated:Connect(function() adjustDrag(10) end)

local function resetToIdle()
	fishState = "idle"
	isHoldingAction = false
	powerBarBg.Visible = false
	fightPanel.Visible = false
	destroyCastVisuals()
	updateMainButtonUI()
end

local function startCastWithPower(pct: number)
	if not isRigReady or not currentProfile or not currentProfile.rig then
		openModal("mancing_rakit")
		showToast("Rakit semua 5 komponen di Meja Rakit sebelum memancing!", "error")
		return
	end

	local rodSpec = FishingCatalog.RODS_BY_ID[currentProfile.rig.rodId]
	local maxDist = rodSpec and rodSpec.maxCastDistance or 28
	local castDistM = math.max(5, math.round(maxDist * math.clamp(pct / 100, 0.2, 1.0)))
	local castStuds = castDistM * 2.2 -- skala nyaman ke danau Roblox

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

	playOneShot("CastWhoosh", 1.05, 0.4)
	task.delay(0.32, function()
		if fishState == "waiting" or fishState == "bite" then
			playOneShot("Splash", 1.0, 0.45)
			spawnBobberAndLine(bobberPos)
		end
	end)

	fishState = "waiting"
	updateMainButtonUI()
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
	fightData.surgePhase = 0

	spawnFightingFish3D(pendingFish)
	if splashEmitter then
		splashEmitter:Emit(24)
	end
	playOneShot("Splash", 0.85, 0.55)

	fightPanel.Visible = true
	fightHeader.Text = string.format("🐟 %s — %.1f m", pendingFish.name, fightData.distanceM)
	updateMainButtonUI()
end

local function pressActionStart()
	if modalFrame.Visible or catchModal.Visible then
		return
	end
	if not isRigReady then
		openModal("mancing_rakit")
		showToast("Lengkapi 5 komponen (Tongkat, Reel, Tali, Kail, Umpan) dulu!", "error")
		return
	end

	if fishState == "idle" then
		fishState = "charging"
		chargePower = 15
		chargeDir = 1
		isHoldingAction = true
		powerBarBg.Visible = true
		updateMainButtonUI()
	elseif fishState == "waiting" then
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
		local finalPct = chargePower
		startCastWithPower(finalPct)
	end
end

mainActionBtn.MouseButton1Down:Connect(pressActionStart)
mainActionBtn.MouseButton1Up:Connect(pressActionEnd)

UserInputService.InputBegan:Connect(function(input, gp)
	if gp then
		return
	end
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

-- Tombol hasil tangkapan
btnCatchSell.Activated:Connect(function()
	catchModal.Visible = false
	fishingAction:FireServer("ResolveCatch", { outcome = "caught", mode = "sell" })
	pendingFish = nil
	resetToIdle()
end)

btnCatchKeep.Activated:Connect(function()
	catchModal.Visible = false
	fishingAction:FireServer("ResolveCatch", { outcome = "caught", mode = "keep" })
	pendingFish = nil
	resetToIdle()
end)

-- ===== SYNC SERVER =====
stateSync.OnClientEvent:Connect(function(data)
	if type(data) ~= "table" then
		return
	end
	if data.coins ~= nil then
		currentCoins = tonumber(data.coins) or currentCoins
	end
	if data.profile then
		currentProfile = data.profile
	end
	isRigReady = data.rigReady == true
	missingParts = data.missingParts or {}

	if currentProfile then
		btnKeramba.Text = "🧺 Keramba (" .. #currentProfile.keepnet .. ")"
	end
	rebuildRodVisual()
	updateMainButtonUI()
	if modalFrame.Visible then
		renderModalContent()
	end
	if data.notice and data.notice ~= "" then
		showToast(data.notice, data.noticeType)
	end
end)

fishingAction.OnClientEvent:Connect(function(kind: string, payload: any)
	if kind == "CastRejected" then
		showToast(tostring(payload and payload.message or "Rakit pancing belum lengkap!"), "error")
		resetToIdle()
		openModal("mancing_rakit")
	elseif kind == "CastAccepted" then
		pendingFish = payload.fish
		local delaySec = tonumber(payload.biteDelay) or 4.0
		task.delay(delaySec, function()
			if fishState == "waiting" and pendingFish then
				fishState = "bite"
				fightData.biteDeadline = os.clock() + 4.5
				playOneShot("BiteChime", 1.15, 0.55)
				playOneShot("Splash", 1.1, 0.4)
				if splashEmitter then splashEmitter:Emit(18) end
				showToast("⚡ GIGITAN! Segera tekan [F] / TARIK!", "info")
				updateMainButtonUI()
			end
		end)
	end
end)

-- Sync koin global jika AFK coin atau Donasi berubah
player:GetAttributeChangedSignal("Coins"):Connect(function()
	currentCoins = tonumber(player:GetAttribute("Coins")) or currentCoins
	if modalFrame.Visible then
		modalCoins.Text = "💰 " .. tostring(currentCoins) .. " Sen"
	end
end)

player.CharacterAdded:Connect(function()
	task.wait(0.8)
	rebuildRodVisual()
	resetToIdle()
end)

-- ===== EFEK HUJAN LOKAL & PETIR CUACA DINAMIS =====
local function updateWeatherBadge()
	local w = FishingCatalog.WEATHERS[cuacaValue.Value] or FishingCatalog.WEATHERS.Cerah
	weatherBtn.Text = w.icon .. " " .. w.id
end
updateWeatherBadge()
cuacaValue.Changed:Connect(updateWeatherBadge)

local thunderTimer = 0
local reelSfxTimer = 0
local splashFightTimer = 0

local rainPart: Part? = nil
local rainEmitter: ParticleEmitter? = nil

local function ensureRainAttachment()
	if rainPart and rainPart.Parent then
		return
	end
	local p = Instance.new("Part")
	p.Name = "CuacaMancingRainBox"
	p.Size = Vector3.new(45, 1, 45)
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.Transparency = 1
	p.Parent = workspace

	local em = Instance.new("ParticleEmitter")
	em.Rate = 0
	em.Lifetime = NumberRange.new(0.7, 1.0)
	em.Speed = NumberRange.new(48, 60)
	em.EmissionDirection = Enum.NormalId.Bottom
	em.Size = NumberSequence.new(0.14)
	em.Squash = NumberSequence.new(3.2)
	em.Color = ColorSequence.new(Color3.fromRGB(200, 224, 245))
	em.Transparency = NumberSequence.new(0.35)
	em.Parent = p

	rainPart = p
	rainEmitter = em
end

-- ===== LOOP REAL-TIME (CHARGE, FIGHT PHYSICS, ROD FLEX, 3D FISH, SUARA AIR & CUACA) =====
RunService.RenderStepped:Connect(function(dt)
	dt = math.min(dt, 0.05)
	local cam = workspace.CurrentCamera
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local wCfg = FishingCatalog.WEATHERS[cuacaValue.Value] or FishingCatalog.WEATHERS.Cerah

	-- 1) Suara air & hujan dinamis berbasis jarak ke danau + cuaca
	if not isMuted then
		local pos = hrp and hrp.Position or (cam and cam.CFrame.Position or Vector3.zero)
		local distToLake = (Vector2.new(pos.X, pos.Z) - Vector2.new(0, -166)).Magnitude
		local waterVol = math.clamp(1 - (distToLake / 260), 0.08, 0.48) * (0.85 + wCfg.waveSize * 0.8)
		if sounds.WaterAmbience then
			sounds.WaterAmbience.Volume = waterVol
		end
		if sounds.RainLoop then
			local targetRainVol = (wCfg.rainRate == 2) and 0.36 or ((wCfg.rainRate == 1) and 0.18 or 0)
			sounds.RainLoop.Volume += (targetRainVol - sounds.RainLoop.Volume) * math.min(1, dt * 3)
		end
	end

	-- 2) Partikel hujan di sekitar kamera (menghormati tag "Atap")
	ensureRainAttachment()
	if rainPart and rainEmitter and cam then
		local camPos = cam.CFrame.Position
		rainPart.Position = camPos + Vector3.new(0, 22, 0)
		local underRoof = false
		if wCfg.rainRate > 0 and hrp then
			local rp = RaycastParams.new()
			rp.FilterType = Enum.RaycastFilterType.Exclude
			rp.FilterDescendantsInstances = { char }
			local roofHit = workspace:Raycast(hrp.Position, Vector3.new(0, 25, 0), rp)
			if roofHit and roofHit.Instance and CollectionService:HasTag(roofHit.Instance, "Atap") then
				underRoof = true
			end
		end
		rainEmitter.Rate = underRoof and 0 or (wCfg.rainRate == 2 and 340 or (wCfg.rainRate == 1 and 140 or 0))
	end

	-- 3) Kilat petir saat cuaca Badai
	if wCfg.lightning then
		thunderTimer += dt
		if thunderTimer > 11 then
			thunderTimer = math.random(-4, 2)
			playOneShot("Thunder", math.random(92, 108) / 100, 0.5)
			local orig = Lighting.Brightness
			Lighting.Brightness = orig + 2.4
			task.delay(0.12, function()
				Lighting.Brightness = orig
			end)
		end
	end

	-- 4) Charge meter saat tahan lempar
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

	-- 5) Animasi Pelampung menunggu atau bite
	if bobberPart and (fishState == "waiting" or fishState == "bite") then
		local t = os.clock()
		local bobY = math.sin(t * 3.2) * (0.06 + wCfg.waveSize * 0.25)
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

	-- 6) Simulasi Pertarungan Ikan gaya Fishing Planet
	if fishState == "fighting" and pendingFish and currentProfile and currentProfile.rig then
		local rodSpec = FishingCatalog.RODS_BY_ID[currentProfile.rig.rodId]
		local reelSpec = FishingCatalog.REELS_BY_ID[currentProfile.rig.reelId]
		local lineSpec = FishingCatalog.LINES_BY_ID[currentProfile.rig.lineId]

		local lineBreakKg = (lineSpec and lineSpec.breakStrengthKg) or 4.0
		local reelMaxDragKg = (reelSpec and reelSpec.maxDragKg) or 4.5
		local reelSpeed = (reelSpec and reelSpec.retrieveSpeed) or 1.0
		local fishForceKg = tonumber(pendingFish.fightStrength) or 3.0

		-- Pergantian fase tarik ikan (Menarik / Berontak / Lelah)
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
		fightData.rodLoad = math.clamp(fightData.tension * 0.92, 0, 100)

		-- Jarak & Stamina
		if isHoldingAction then
			local pullGain = math.max(-1.2, (effectiveDragKg * 1.35 * reelSpeed - fishForceKg * moodMult * 0.55) * 0.95)
			fightData.distanceM -= pullGain * dt
			fightData.stamina = math.max(0, fightData.stamina - (3.5 + fightData.dragPct * 0.06) * dt)

			reelSfxTimer += dt
			if reelSfxTimer >= 0.22 then
				reelSfxTimer = 0
				playOneShot("ReelClick", 0.95 + (fightData.tension / 200), 0.28)
			end
			if reelCrankWeld then
				reelCrankWeld.C0 = reelCrankWeld.C0 * CFrame.Angles(dt * 14, 0, 0)
			end
		else
			if fightData.mood == "Berontak" and effectiveDragKg < fishForceKg * moodMult then
				fightData.distanceM += 1.6 * dt
			end
		end

		-- Cek senar putus (>= 100%)
		if fightData.tension >= 100 then
			playOneShot("LineSnap", 1.0, 0.55)
			fishingAction:FireServer("ResolveCatch", { outcome = "snapped", reason = "💥 TALI PUTUS! Kurangi Rem Reel (Q) saat ikan berontak!" })
			pendingFish = nil
			resetToIdle()
			return
		end

		-- Cek ikan berhasil mendarat!
		if fightData.distanceM <= 1.2 then
			playOneShot("CatchFanfare", 1.0, 0.55)
			fightPanel.Visible = false
			destroyCastVisuals()
			fishState = "result"
			updateMainButtonUI()

			local rCol = FishingCatalog.RARITY_COLORS[pendingFish.rarity] or Color3.fromRGB(255, 210, 90)
			catchStroke.Color = rCol
			catchInfo.Text = string.format(
				"%s\nKelangkaan: %s\nBerat: %.2f kg\nPerkiraan Harga: %d Sen",
				pendingFish.name,
				pendingFish.rarity,
				tonumber(pendingFish.weightKg) or 0,
				tonumber(pendingFish.value) or 0
			)
			catchModal.Visible = true
			return
		end

		-- Update 3D posisi pelampung & ikan mengikuti jarak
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
			local lookAt = CFrame.lookAt(fishPos, fishPos + rightVec * math.cos(os.clock() * 2) - normDir * 0.5)
			fish3DModel:PivotTo(lookAt)
			if fishTailWeld then
				local wag = math.sin(os.clock() * (fightData.mood == "Berontak" and 24 or 12)) * 0.45
				fishTailWeld.C0 = CFrame.new(0, 0, 0.95 * (tonumber(pendingFish.sizeScale) or 1)) * CFrame.Angles(0, wag, 0)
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

		-- Update UI Bars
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

	-- 7) Lenturan & Getaran 3D Joran di Tangan
	if rodBaseWeld then
		local bendRad = 0
		local shakeRad = 0
		if fishState == "charging" then
			bendRad = math.rad(18 * (chargePower / 100))
		elseif fishState == "fighting" then
			bendRad = -math.rad(28 * (fightData.rodLoad / 100))
			if fightData.mood == "Berontak" then
				shakeRad = math.sin(os.clock() * 38) * math.rad(4)
			end
		end
		rodBaseWeld.C0 = CFrame.new(0, -0.15, -0.45) * CFrame.Angles(math.rad(-25) + bendRad, shakeRad, 0)
	end
end)

-- Minta sync awal dari server
shopAction:FireServer("RequestSync")
