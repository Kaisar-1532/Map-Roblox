--!strict
-- Script: taruh di ServerScriptService > Script_cuacaMancing
-- Mengelola cuaca dinamis pemancingan (ombak air terrain, awan, angin, siklus cuaca)
-- serta membangun Pondok Toko Peralatan Pancing & Meja Rakit di tepi dermaga (sebelah kiri jalan masuk dermaga).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local CollectionService = game:GetService("CollectionService")

local FishingCatalog = require(ReplicatedStorage:WaitForChild("FishingCatalog"))

-- Folder state cuaca di ReplicatedStorage
local cuacaFolder = ReplicatedStorage:FindFirstChild("CuacaMancing")
if not cuacaFolder then
	cuacaFolder = Instance.new("Folder")
	cuacaFolder.Name = "CuacaMancing"
	cuacaFolder.Parent = ReplicatedStorage
end

local cuacaValue = Instance.new("StringValue")
cuacaValue.Name = "Cuaca"
cuacaValue.Value = "Cerah"
cuacaValue.Parent = cuacaFolder

local autoCycleValue = Instance.new("BoolValue")
autoCycleValue.Name = "AutoCycle"
autoCycleValue.Value = true
autoCycleValue.Parent = cuacaFolder

local setWeatherEvent = Instance.new("RemoteEvent")
setWeatherEvent.Name = "SetWeather"
setWeatherEvent.Parent = cuacaFolder

local function applyWeatherEnvironment(weatherId: string)
	local cfg = FishingCatalog.WEATHERS[weatherId] or FishingCatalog.WEATHERS.Cerah
	cuacaValue.Value = cfg.id

	local terrain = workspace.Terrain
	if terrain then
		TweenService:Create(terrain, TweenInfo.new(3, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), {
			WaterWaveSize = cfg.waveSize,
			WaterWaveSpeed = cfg.waveSpeed,
		}):Play()

		local clouds = terrain:FindFirstChildOfClass("Clouds")
		if clouds then
			TweenService:Create(clouds, TweenInfo.new(3, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), {
				Cover = cfg.cloudCover,
				Density = cfg.cloudDensity,
			}):Play()
		end
	end
end

local lastManualTime = 0
local cooldown = {} :: { [Player]: number }

setWeatherEvent.OnServerEvent:Connect(function(player, requestedWeather)
	local now = os.clock()
	if cooldown[player] and now - cooldown[player] < 1 then
		return
	end
	cooldown[player] = now

	if requestedWeather == "AUTO" then
		autoCycleValue.Value = not autoCycleValue.Value
		return
	end

	if type(requestedWeather) == "string" and FishingCatalog.WEATHERS[requestedWeather] then
		autoCycleValue.Value = false
		lastManualTime = os.clock()
		applyWeatherEnvironment(requestedWeather)
	end
end)

Players.PlayerRemoving:Connect(function(p)
	cooldown[p] = nil
end)

applyWeatherEnvironment("Cerah")

-- Siklus cuaca dinamis otomatis setiap 120 detik
task.spawn(function()
	local idx = 1
	while true do
		task.wait(120)
		if autoCycleValue.Value and os.clock() - lastManualTime > 20 then
			idx = (idx % #FishingCatalog.WEATHER_ORDER) + 1
			applyWeatherEnvironment(FishingCatalog.WEATHER_ORDER[idx])
		end
	end
end)

-- ===== Bangun Pondok Toko Pancing & Meja Rakit di tepi dermaga (X=-22, Z=-4) =====
task.spawn(function()
	task.wait(1.5) -- beri waktu Script_peta_1 membuat Terrain & ZONA_RATA
	local existing = workspace:FindFirstChild("PondokMancing")
	if existing then
		existing:Destroy()
	end

	local pondok = Instance.new("Model")
	pondok.Name = "PondokMancing"
	pondok.Parent = workspace

	local basePos = Vector3.new(-22, 0.4, -4)
	local rot = CFrame.Angles(0, math.rad(28), 0) -- menghadap ke arah spawn & pangkal dermaga
	local origin = CFrame.new(basePos) * rot

	local function part(name: string, size: Vector3, localCf: CFrame, color: Color3, mat: Enum.Material, anchored: boolean?)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = origin * localCf
		p.Color = color
		p.Material = mat
		p.Anchored = if anchored == nil then true else anchored
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = pondok
		return p
	end

	-- Lantai kayu panggung kecil
	part("LantaiPondok", Vector3.new(12, 0.7, 9), CFrame.new(0, 0.35, 0), Color3.fromRGB(132, 92, 58), Enum.Material.WoodPlanks)
	part("TanggaDepan", Vector3.new(5.5, 0.35, 1.8), CFrame.new(0, 0.18, 5.2), Color3.fromRGB(118, 82, 52), Enum.Material.WoodPlanks)

	-- 4 Tiang kayu
	for _, sx in ipairs({ -5.2, 5.2 }) do
		for _, sz in ipairs({ -3.8, 3.8 }) do
			part("Tiang", Vector3.new(0.7, 7.2, 0.7), CFrame.new(sx, 4.0, sz), Color3.fromRGB(86, 56, 36), Enum.Material.Wood)
		end
	end

	-- Atap miring + tag "Atap" agar hujan tidak menembus pondok
	local atap = part("AtapPondok", Vector3.new(13.8, 0.5, 10.6), CFrame.new(0, 7.9, 0.3) * CFrame.Angles(math.rad(10), 0, 0), Color3.fromRGB(48, 88, 112), Enum.Material.WoodPlanks)
	CollectionService:AddTag(atap, "Atap")

	-- Papan nama Toko
	local papan = part("PapanToko", Vector3.new(8.5, 1.5, 0.35), CFrame.new(0, 6.7, 4.4), Color3.fromRGB(54, 38, 26), Enum.Material.Wood)
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.Parent = papan
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Text = "🎣 TOKO & MEJA RAKIT PANCING"
	lbl.TextColor3 = Color3.fromRGB(255, 224, 130)
	lbl.Font = Enum.Font.GothamBlack
	lbl.TextScaled = true
	lbl.Parent = sg

	-- Konter Toko Peralatan (kiri)
	local mejaToko = part("KonterToko", Vector3.new(4.4, 2.4, 2.2), CFrame.new(-2.8, 1.9, 0.5), Color3.fromRGB(112, 74, 46), Enum.Material.Wood)
	local promptToko = Instance.new("ProximityPrompt")
	promptToko.Name = "MancingTokoPrompt"
	promptToko.ActionText = "Buka Toko Peralatan"
	promptToko.ObjectText = "Toko Pancing & Umpan"
	promptToko.HoldDuration = 0
	promptToko.MaxActivationDistance = 11
	promptToko.Parent = mejaToko

	-- Kotak display umpan di atas konter
	part("KotakUmpan", Vector3.new(1.2, 0.5, 0.9), CFrame.new(-3.4, 3.35, 0.5), Color3.fromRGB(186, 86, 68), Enum.Material.Plastic)
	part("KotakReel", Vector3.new(0.9, 0.6, 0.9), CFrame.new(-2.0, 3.4, 0.5), Color3.fromRGB(70, 130, 185), Enum.Material.Metal)

	-- Meja Rakit Pancing (kanan)
	local mejaRakit = part("MejaRakit", Vector3.new(4.2, 2.3, 2.2), CFrame.new(2.8, 1.85, 0.5), Color3.fromRGB(96, 78, 56), Enum.Material.WoodPlanks)
	local promptRakit = Instance.new("ProximityPrompt")
	promptRakit.Name = "MancingRakitPrompt"
	promptRakit.ActionText = "Rakit Pancing (5 Komponen)"
	promptRakit.ObjectText = "Meja Rakit Joran"
	promptRakit.HoldDuration = 0
	promptRakit.MaxActivationDistance = 11
	promptRakit.Parent = mejaRakit

	-- Joran pajangan di dinding belakang
	for i = -2, 2 do
		part("PajanganJoran", Vector3.new(0.14, 5.2, 0.14), CFrame.new(i * 1.4, 3.8, -3.5) * CFrame.Angles(math.rad(8), 0, 0), Color3.fromRGB(196, 154, 92), Enum.Material.Wood)
	end

	-- Lentera hangat gantung
	local lentera = part("LenteraPondok", Vector3.new(0.8, 1.0, 0.8), CFrame.new(0, 6.2, 2.8), Color3.fromRGB(255, 206, 118), Enum.Material.Neon)
	lentera.CanCollide = false
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 198, 110)
	light.Range = 22
	light.Brightness = 1.6
	light.Parent = lentera

	-- Keramba Jual Ikan di sebelah tangga dermaga (X=-9, Z=-12)
	local kerambaPart = Instance.new("Part")
	kerambaPart.Name = "KerambaDermaga"
	kerambaPart.Shape = Enum.PartType.Cylinder
	kerambaPart.Size = Vector3.new(2.2, 2.4, 2.4)
	kerambaPart.CFrame = CFrame.new(-9.5, 1.5, -12) * CFrame.Angles(0, 0, math.pi / 2)
	kerambaPart.Color = Color3.fromRGB(168, 128, 72)
	kerambaPart.Material = Enum.Material.Wood
	kerambaPart.Anchored = true
	kerambaPart.Parent = pondok

	local promptKeramba = Instance.new("ProximityPrompt")
	promptKeramba.Name = "MancingKerambaPrompt"
	promptKeramba.ActionText = "Lihat & Jual Ikan (Keramba)"
	promptKeramba.ObjectText = "Keramba Hasil Tangkapan"
	promptKeramba.HoldDuration = 0
	promptKeramba.MaxActivationDistance = 10
	promptKeramba.Parent = kerambaPart
end)
