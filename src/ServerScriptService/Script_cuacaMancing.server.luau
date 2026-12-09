--!strict
-- Script: ServerScriptService > Script_cuacaMancing
-- 1) Menyinkronkan pilihan cuaca dari LocalScript_suasana per pemain untuk perhitungan peluang ikan
-- 2) Membangun bangunan besar & tinggi "Toko Pancing, Rakit & Timbangan Ikan" di tepi dermaga (X=-24, Z=2)
--    lengkap dengan dek tinggi anti-rumput, tangga depan, papan nama tinggi, lentera, serta 3 stasiun interaksi.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local FishingCatalog = require(ReplicatedStorage:WaitForChild("FishingCatalog"))

local cuacaFolder = ReplicatedStorage:FindFirstChild("CuacaMancing")
if not cuacaFolder then
	cuacaFolder = Instance.new("Folder")
	cuacaFolder.Name = "CuacaMancing"
	cuacaFolder.Parent = ReplicatedStorage
end

local cuacaValue = Instance.new("StringValue")
cuacaValue.Name = "Cuaca"
cuacaValue.Value = "Senja"
cuacaValue.Parent = cuacaFolder

local setWeatherEvent = Instance.new("RemoteEvent")
setWeatherEvent.Name = "SetWeather"
setWeatherEvent.Parent = cuacaFolder

local cooldown = {} :: { [Player]: number }
setWeatherEvent.OnServerEvent:Connect(function(player, requestedWeather)
	local now = os.clock()
	if cooldown[player] and now - cooldown[player] < 0.25 then
		return
	end
	cooldown[player] = now
	if type(requestedWeather) == "string" and FishingCatalog.WEATHERS[requestedWeather] then
		player:SetAttribute("CuacaSuasana", requestedWeather)
		cuacaValue.Value = requestedWeather
	end
end)

Players.PlayerRemoving:Connect(function(p)
	cooldown[p] = nil
end)

-- ===== Bangun Toko Pancing Besar & Tinggi di sebelah kiri dermaga =====
task.spawn(function()
	task.wait(3.2) -- tunggu Script_peta_1 & Script_alam selesai menanam rumput/terrain

	local existing = workspace:FindFirstChild("PondokMancing")
	if existing then
		existing:Destroy()
	end

	local basePos = Vector3.new(-25, 0.4, 2)
	local rot = CFrame.Angles(0, math.rad(38), 0) -- menghadap ke halaman spawn & pangkal dermaga
	local origin = CFrame.new(basePos) * rot

	-- Bersihkan rumpun rumput liar di area bangunan + tangga depan agar lantai bersih
	local pemandangan = workspace:FindFirstChild("Pemandangan")
	if pemandangan then
		for _, desc in ipairs(pemandangan:GetDescendants()) do
			if desc:IsA("BasePart") and not desc.CanCollide and desc.Size.Y <= 4.5 and desc.Size.X <= 1.2 then
				local flatDist = (Vector2.new(desc.Position.X, desc.Position.Z) - Vector2.new(basePos.X, basePos.Z)).Magnitude
				if flatDist < 18 then
					desc:Destroy()
				end
			end
		end
	end

	local pondok = Instance.new("Model")
	pondok.Name = "PondokMancing"
	pondok.Parent = workspace

	local function part(name: string, size: Vector3, localCf: CFrame, color: Color3, mat: Enum.Material, anchored: boolean?, shape: Enum.PartType?)
		local p = Instance.new("Part")
		p.Name = name
		p.Shape = shape or Enum.PartType.Block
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

	local kayuUtama = Color3.fromRGB(116, 76, 46)
	local kayuGelap = Color3.fromRGB(68, 44, 28)
	local lantaiKayu = Color3.fromRGB(142, 98, 60)
	local batuAlas = Color3.fromRGB(98, 94, 90)
	local atapBiru = Color3.fromRGB(46, 86, 108)

	-- 1) Pondasi batu & lantai dek panggung tinggi (atas lantai di local Y = 2.2 => world Y = 2.6, bebas dari rumput!)
	part("PondasiBatu", Vector3.new(25.2, 1.4, 17.6), CFrame.new(0, 0.7, 0), batuAlas, Enum.Material.Slate)
	part("LantaiUtama", Vector3.new(23.6, 0.8, 16.0), CFrame.new(0, 1.8, 0), lantaiKayu, Enum.Material.WoodPlanks)

	-- Tangga lebar di depan (3 anak tangga dari tanah ke lantai utama)
	part("Tangga1", Vector3.new(10.0, 0.55, 2.8), CFrame.new(0, 0.28, 10.6), batuAlas, Enum.Material.Slate)
	part("Tangga2", Vector3.new(9.6, 0.55, 2.4), CFrame.new(0, 0.85, 9.6), lantaiKayu, Enum.Material.WoodPlanks)
	part("Tangga3", Vector3.new(9.2, 0.55, 2.0), CFrame.new(0, 1.42, 8.7), lantaiKayu, Enum.Material.WoodPlanks)

	-- Pagar samping & depan kiri-kanan (tengah terbuka lebar 9.4 stud untuk jalan masuk!)
	local function railing(x1: number, z1: number, x2: number, z2: number)
		local p1 = Vector3.new(x1, 3.5, z1)
		local p2 = Vector3.new(x2, 3.5, z2)
		local len = (p2 - p1).Magnitude
		local mid = (p1 + p2) / 2
		part("PagarAtas", Vector3.new(0.28, 0.28, len), CFrame.lookAt(mid, p2), kayuGelap, Enum.Material.Wood)
		part("PagarBawah", Vector3.new(0.22, 0.22, len), CFrame.lookAt(mid - Vector3.new(0, 0.65, 0), p2 - Vector3.new(0, 0.65, 0)), kayuUtama, Enum.Material.Wood)
	end
	railing(-11.3, 7.6, -5.0, 7.6)
	railing(5.0, 7.6, 11.3, 7.6)
	railing(-11.3, -7.6, -11.3, 7.6)
	railing(11.3, -7.6, 11.3, 7.6)

	-- 2) 6 Tiang utama tinggi (tinggi 11.2 stud di atas lantai -> eave Y = 13.4)
	local Y_DECK = 2.2
	local TIANG_H = 11.2
	for _, sx in ipairs({ -11.0, 0, 11.0 }) do
		for _, sz in ipairs({ -7.3, 7.3 }) do
			if not (sx == 0 and sz > 0) then -- jangan taruh tiang di tengah pintu masuk depan!
				part("AlasTiang", Vector3.new(1.5, 0.5, 1.5), CFrame.new(sx, Y_DECK + 0.25, sz), batuAlas, Enum.Material.Slate)
				part("TiangUtama", Vector3.new(1.05, TIANG_H, 1.05), CFrame.new(sx, Y_DECK + TIANG_H / 2, sz), kayuGelap, Enum.Material.Wood)
				part("KepalaTiang", Vector3.new(1.45, 0.45, 1.45), CFrame.new(sx, Y_DECK + TIANG_H - 0.22, sz), Color3.fromRGB(36, 26, 20), Enum.Material.Wood)
			end
		end
	end
	-- Dua tiang gerbang pintu depan kiri-kanan
	for _, sx in ipairs({ -5.2, 5.2 }) do
		part("AlasTiangPintu", Vector3.new(1.4, 0.5, 1.4), CFrame.new(sx, Y_DECK + 0.25, 7.3), batuAlas, Enum.Material.Slate)
		part("TiangPintu", Vector3.new(0.95, TIANG_H, 0.95), CFrame.new(sx, Y_DECK + TIANG_H / 2, 7.3), kayuGelap, Enum.Material.Wood)
	end

	-- Balok keliling atas
	local yBeam = Y_DECK + TIANG_H - 0.5
	part("BalokDepan", Vector3.new(23.2, 0.75, 0.75), CFrame.new(0, yBeam, 7.3), kayuUtama, Enum.Material.Wood)
	part("BalokBelakang", Vector3.new(23.2, 0.75, 0.75), CFrame.new(0, yBeam, -7.3), kayuUtama, Enum.Material.Wood)
	part("BalokKiri", Vector3.new(0.75, 0.75, 15.6), CFrame.new(-11.0, yBeam, 0), kayuUtama, Enum.Material.Wood)
	part("BalokKanan", Vector3.new(0.75, 0.75, 15.6), CFrame.new(11.0, yBeam, 0), kayuUtama, Enum.Material.Wood)

	-- Dinding kayu separuh di belakang agar joran pajangan tertata rapi
	part("DindingBelakang", Vector3.new(22.2, 6.4, 0.45), CFrame.new(0, Y_DECK + 3.2, -7.3), Color3.fromRGB(98, 66, 44), Enum.Material.WoodPlanks)

	-- 3) Atap Pelana Tinggi + tag "Atap" agar hujan berhenti di atas pondok
	local yEave = Y_DECK + TIANG_H + 0.1
	local halfDepth = 10.6
	local peakRise = 5.4
	local slopeLen = math.sqrt(halfDepth * halfDepth + peakRise * peakRise) + 1.2
	local slopeAng = math.atan2(peakRise, halfDepth)
	for _, s in ipairs({ -1, 1 }) do
		local atap = part(
			"AtapPondok",
			Vector3.new(27.2, 0.65, slopeLen),
			CFrame.new(0, yEave + peakRise / 2, s * halfDepth / 2) * CFrame.Angles(s * slopeAng, 0, 0),
			atapBiru,
			Enum.Material.WoodPlanks
		)
		CollectionService:AddTag(atap, "Atap")
		part("LisAtap", Vector3.new(27.6, 0.65, 0.45), CFrame.new(0, yEave - 0.15, s * (halfDepth + 0.35)), Color3.fromRGB(36, 26, 20), Enum.Material.Wood)
	end
	part("BubunganAtap", Vector3.new(28.0, 1.15, 1.15), CFrame.new(0, yEave + peakRise + 0.15, 0), Color3.fromRGB(36, 26, 20), Enum.Material.Wood, true, Enum.PartType.Cylinder)

	-- Dinding segitiga di atap kiri & kanan
	for _, sx in ipairs({ -11.4, 11.4 }) do
		for k = 0, 5 do
			local f = (k + 0.5) / 6
			part("SegitigaAtap", Vector3.new(0.45, peakRise / 6 + 0.04, math.max(halfDepth * 2 * (1 - f) - 1.4, 0.8)), CFrame.new(sx, yEave + f * peakRise - 0.1, 0), kayuUtama, Enum.Material.Wood)
		end
	end

	-- 4) Papan Nama Besar & Tinggi di Atas Pintu Masuk (Y = 11.4, tinggi jelas terlihat dari jauh & tidak menghalangi)
	local papan = part("PapanToko", Vector3.new(13.6, 2.3, 0.45), CFrame.new(0, Y_DECK + 9.4, 7.9), Color3.fromRGB(44, 30, 20), Enum.Material.Wood)
	papan.CanCollide = false
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.Parent = papan
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Text = "🎣 TOKO PANCING • RAKIT • JUAL IKAN"
	lbl.TextColor3 = Color3.fromRGB(255, 224, 128)
	lbl.Font = Enum.Font.GothamBlack
	lbl.TextScaled = true
	lbl.Parent = sg

	-- 5) Lentera Hangat (kiri, kanan depan, & tengah langit-langit) dengan tag "LampuKedip"
	local function buatLentera(lx: number, ly: number, lz: number, skala: number)
		local l = part("LenteraPondok", Vector3.new(0.95 * skala, 1.3 * skala, 0.95 * skala), CFrame.new(lx, ly, lz), Color3.fromRGB(255, 208, 122), Enum.Material.Neon)
		l.CanCollide = false
		local pl = Instance.new("PointLight")
		pl.Color = Color3.fromRGB(255, 198, 112)
		pl.Range = 28
		pl.Brightness = 1.65
		pl:SetAttribute("Dasar", 1.65)
		pl.Parent = l
		CollectionService:AddTag(pl, "LampuKedip")
	end
	buatLentera(-6.8, Y_DECK + 7.2, 8.2, 0.9)
	buatLentera(6.8, Y_DECK + 7.2, 8.2, 0.9)
	buatLentera(0, Y_DECK + 9.8, 0, 1.2)

	-- 6) STASIUN 1 (Kiri): Konter Toko Peralatan, Umpan & Upgrade Ember
	local mejaToko = part("KonterToko", Vector3.new(5.8, 2.7, 2.4), CFrame.new(-7.0, Y_DECK + 1.35, -1.6), Color3.fromRGB(108, 70, 44), Enum.Material.WoodPlanks)
	local pToko = Instance.new("ProximityPrompt")
	pToko.Name = "MancingTokoPrompt"
	pToko.ActionText = "Buka Toko Peralatan"
	pToko.ObjectText = "Toko Pancing, Umpan & Ember"
	pToko.HoldDuration = 0
	pToko.MaxActivationDistance = 12
	pToko.Parent = mejaToko

	part("KotakUmpanMerah", Vector3.new(1.3, 0.55, 1.0), CFrame.new(-8.3, Y_DECK + 2.98, -1.6), Color3.fromRGB(192, 84, 66), Enum.Material.Plastic)
	part("KotakReelBiru", Vector3.new(1.1, 0.65, 1.0), CFrame.new(-6.2, Y_DECK + 3.02, -1.6), Color3.fromRGB(68, 134, 186), Enum.Material.Metal)
	part("LabelToko", Vector3.new(4.2, 0.9, 0.12), CFrame.new(-7.0, Y_DECK + 5.2, -2.5), Color3.fromRGB(32, 72, 96), Enum.Material.Wood)

	-- 7) STASIUN 2 (Tengah-Belakang): Meja Rakit Joran (5 Komponen)
	local mejaRakit = part("MejaRakit", Vector3.new(6.0, 2.6, 2.4), CFrame.new(0, Y_DECK + 1.3, -3.4), Color3.fromRGB(88, 72, 52), Enum.Material.WoodPlanks)
	local pRakit = Instance.new("ProximityPrompt")
	pRakit.Name = "MancingRakitPrompt"
	pRakit.ActionText = "Rakit Pancing (5 Komponen)"
	pRakit.ObjectText = "Meja Rakit Joran"
	pRakit.HoldDuration = 0
	pRakit.MaxActivationDistance = 12
	pRakit.Parent = mejaRakit

	part("RagumRakit", Vector3.new(0.65, 0.55, 0.65), CFrame.new(-1.8, Y_DECK + 2.88, -3.4), Color3.fromRGB(122, 132, 144), Enum.Material.Metal)
	part("ContohJoran", Vector3.new(0.12, 0.12, 4.4), CFrame.new(0.4, Y_DECK + 2.72, -3.4) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(205, 158, 88), Enum.Material.Wood)

	-- 8) STASIUN 3 (Kanan): Meja Timbang & Jual Ikan dari Ember
	local mejaJual = part("MejaJualIkan", Vector3.new(5.8, 2.7, 2.4), CFrame.new(7.0, Y_DECK + 1.35, -1.6), Color3.fromRGB(118, 86, 52), Enum.Material.WoodPlanks)
	local pJual = Instance.new("ProximityPrompt")
	pJual.Name = "MancingJualPrompt"
	pJual.ActionText = "Timbang & Jual Ikan"
	pJual.ObjectText = "Pasar Ikan Dermaga"
	pJual.HoldDuration = 0
	pJual.MaxActivationDistance = 12
	pJual.Parent = mejaJual

	part("TimbanganDasar", Vector3.new(1.5, 0.3, 1.3), CFrame.new(6.8, Y_DECK + 2.85, -1.6), Color3.fromRGB(168, 174, 182), Enum.Material.Metal)
	part("BakIkanKayu", Vector3.new(1.4, 1.5, 1.4), CFrame.new(8.6, Y_DECK + 3.4, -1.6) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(168, 124, 72), Enum.Material.Wood, true, Enum.PartType.Cylinder)

	-- Rak Joran Pajangan menempel rapi di dinding belakang (tidak menghalangi jalan!)
	for i = -4, 4 do
		if math.abs(i) >= 1 then
			part("PajanganJoran", Vector3.new(0.12, 6.0, 0.12), CFrame.new(i * 1.9, Y_DECK + 3.2, -6.9) * CFrame.Angles(math.rad(-6), 0, 0), Color3.fromRGB(206, 158, 92), Enum.Material.Wood)
		end
	end

	-- Penanda arah tujuan agar mudah ditemukan pemain
	pondok:SetAttribute("TokoPos", origin.Position)
end)
