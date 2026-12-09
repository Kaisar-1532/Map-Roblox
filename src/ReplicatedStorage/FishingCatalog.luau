--!strict
-- ModuleScript: taruh di ReplicatedStorage > FishingCatalog
-- Katalog lengkap peralatan pancing (5 komponen wajib rakit), 12 spesies ikan, cuaca dinamis,
-- konstanta audio, dan fungsi kalkulasi mekanik memancing ala Fishing Planet.

local FishingCatalog = {}

-- Catatan: Ganti ID di bawah bila ingin memakai audio khusus dari Creator Store Roblox.
FishingCatalog.SOUND_IDS = {
	WaterAmbience = "rbxassetid://9112854846", -- riak air / hujan lembut di permukaan air
	RainLoop = "rbxassetid://9112793875",      -- hujan deras
	Thunder = "rbxassetid://9120016022",       -- petir & guntur
	Splash = "rbxassetid://6569929594",        -- cipratan pelampung & ikan
	ReelClick = "rbxassetid://9114451234",     -- suara putaran reel
	CastWhoosh = "rbxassetid://9114222045",    -- ayunan lemparan joran
	LineSnap = "rbxassetid://9114224721",      -- senar putus
	BiteChime = "rbxassetid://9120386436",     -- tanda ikan menyambar
	CatchFanfare = "rbxassetid://9125402735",  -- berhasil menangkap ikan
}

-- Satuan harga memakai "Sen" dari DatabaseModule peta (100 Sen = 1 Yen).
-- Pemain baru memulai dengan 50 Sen, sehingga set pemula total 35 Sen bisa langsung dibeli & dirakit!
FishingCatalog.RODS = {
	{
		id = "rod_bambu",
		name = "Tongkat Bambu Klasik",
		tier = 1,
		maxDurability = 100,
		price = 10,
		maxCastDistance = 26,
		maxLineWeightKg = 5,
		flexPower = 0.65,
		color = Color3.fromRGB(196, 154, 92),
		desc = "Joran bambu ringan serbaguna untuk tepi danau dan dermaga.",
	},
	{
		id = "rod_karbon",
		name = "Joran Serat Karbon S20",
		tier = 2,
		maxDurability = 140,
		price = 65,
		maxCastDistance = 42,
		maxLineWeightKg = 12,
		flexPower = 0.85,
		color = Color3.fromRGB(56, 68, 84),
		desc = "Lentur dan responsif saat ikan menyambar umpan di perairan sedang.",
	},
	{
		id = "rod_sungai",
		name = "Joran Sungai Nusantara Pro",
		tier = 3,
		maxDurability = 185,
		price = 190,
		maxCastDistance = 62,
		maxLineWeightKg = 22,
		flexPower = 1.0,
		color = Color3.fromRGB(36, 118, 96),
		desc = "Jarak lempar jauh dengan tulang joran kuat menahan tarikan predator.",
	},
	{
		id = "rod_turnamen",
		name = "Joran Turnamen Emas V8",
		tier = 4,
		maxDurability = 240,
		price = 450,
		maxCastDistance = 85,
		maxLineWeightKg = 40,
		flexPower = 1.15,
		color = Color3.fromRGB(214, 166, 56),
		desc = "Joran kelas master untuk memburu ikan epik dan legendaris di tengah danau.",
	},
}

FishingCatalog.REELS = {
	{
		id = "reel_pemula",
		name = "Reel Putar Pemula 1000",
		tier = 1,
		maxDurability = 100,
		price = 10,
		maxDragKg = 4.5,
		retrieveSpeed = 1.0,
		color = Color3.fromRGB(130, 140, 152),
		desc = "Reel spinning ekonomis dengan rem drag standar.",
	},
	{
		id = "reel_bearing",
		name = "Reel Bearing Halus 3000",
		tier = 2,
		maxDurability = 140,
		price = 60,
		maxDragKg = 10.5,
		retrieveSpeed = 1.35,
		color = Color3.fromRGB(70, 128, 178),
		desc = "Putaran bantalan halus untuk mengimbangi perlawanan ikan agresif.",
	},
	{
		id = "reel_presisi",
		name = "Reel Drag Presisi 5000",
		tier = 3,
		maxDurability = 185,
		price = 180,
		maxDragKg = 19.5,
		retrieveSpeed = 1.75,
		color = Color3.fromRGB(48, 52, 64),
		desc = "Sistem rem multi-cakram presisi dengan kontrol tegangan lebih stabil.",
	},
	{
		id = "reel_titan",
		name = "Reel Titan Baitcaster 8000",
		tier = 4,
		maxDurability = 240,
		price = 420,
		maxDragKg = 34.0,
		retrieveSpeed = 2.2,
		color = Color3.fromRGB(198, 74, 52),
		desc = "Daya gulung super cepat untuk menarik monster air tawar.",
	},
}

FishingCatalog.LINES = {
	{
		id = "line_nilon4",
		name = "Senar Nilon 4lb (2.5 kg)",
		tier = 1,
		maxDurability = 65,
		price = 5,
		breakStrengthKg = 4.0,
		visibilityPenalty = 0.0,
		color = Color3.fromRGB(210, 234, 245),
		desc = "Senar bening ekonomis. Waspada rem terlalu keras agar tidak putus.",
	},
	{
		id = "line_fluoro10",
		name = "Senar Fluorocarbon 10lb",
		tier = 2,
		maxDurability = 95,
		price = 45,
		breakStrengthKg = 9.5,
		visibilityPenalty = -0.1, -- lebih tersamar di air jernih!
		color = Color3.fromRGB(178, 224, 232),
		desc = "Hampir tak terlihat di dalam air, menaikkan peluang gigitan ikan waspada.",
	},
	{
		id = "line_braid20",
		name = "Benang Braid PE 20lb",
		tier = 3,
		maxDurability = 135,
		price = 140,
		breakStrengthKg = 18.0,
		visibilityPenalty = 0.05,
		color = Color3.fromRGB(76, 184, 118),
		desc = "Serat kepang kuat tanpa mulur, cocok untuk lemparan jauh dan pertempuran lama.",
	},
	{
		id = "line_titanium35",
		name = "Benang Titanium Core 35lb",
		tier = 4,
		maxDurability = 190,
		price = 320,
		breakStrengthKg = 32.0,
		visibilityPenalty = 0.0,
		color = Color3.fromRGB(240, 200, 90),
		desc = "Kekuatan tarik ekstrem untuk menghadapi Arapaima dan Arwana raksasa.",
	},
}

FishingCatalog.HOOKS = {
	{
		id = "hook_8",
		name = "Kail Kecil #8",
		tier = 1,
		price = 5,
		hookSetBonus = 0.05,
		minFishWeight = 0.2,
		maxFishWeight = 4.0,
		desc = "Ideal untuk ikan kecil hingga sedang seperti Nila dan Mas Koki.",
	},
	{
		id = "hook_4",
		name = "Kail Sedang Baja #4",
		tier = 2,
		price = 35,
		hookSetBonus = 0.14,
		minFishWeight = 0.6,
		maxFishWeight = 12.0,
		desc = "Tajam dan seimbang untuk Gurame, Patin, Bawal, dan Kakap.",
	},
	{
		id = "hook_1",
		name = "Kail Barbless Pro #1",
		tier = 3,
		price = 110,
		hookSetBonus = 0.24,
		minFishWeight = 1.5,
		maxFishWeight = 24.0,
		desc = "Ujung mikro-tajam mengurangi risiko ikan terlepas saat berontak.",
	},
	{
		id = "hook_3_0",
		name = "Kail Raja Monster #3/0",
		tier = 4,
		price = 250,
		hookSetBonus = 0.34,
		minFishWeight = 3.5,
		maxFishWeight = 60.0,
		desc = "Kail tempa berat khusus predator besar dan ikan legendaris.",
	},
}

FishingCatalog.BAITS = {
	{
		id = "bait_cacing",
		name = "Umpan Cacing Tanah",
		tier = 1,
		price = 5,
		packQty = 10,
		biteSpeedMultiplier = 1.1,
		rarityBonus = 0.0,
		color = Color3.fromRGB(184, 96, 84),
		desc = "Umpan alami paling disukai ikan danau dangkal dan dasar air.",
	},
	{
		id = "bait_jagung",
		name = "Pelet Jagung Manis",
		tier = 1,
		price = 25,
		packQty = 10,
		biteSpeedMultiplier = 1.25,
		rarityBonus = 0.08,
		color = Color3.fromRGB(238, 198, 62),
		desc = "Aroma manis yang menarik Nila, Gurame, Bawal, dan Patin lebih cepat.",
	},
	{
		id = "bait_udang",
		name = "Umpan Udang Segar",
		tier = 2,
		price = 60,
		packQty = 8,
		biteSpeedMultiplier = 1.35,
		rarityBonus = 0.22,
		color = Color3.fromRGB(238, 132, 98),
		desc = "Umpan favorit Kakap Putih, Baung, dan Sidat saat hujan.",
	},
	{
		id = "bait_minnow",
		name = "Lure Minnow Mengkilap",
		tier = 3,
		price = 120,
		packQty = 8,
		biteSpeedMultiplier = 1.2,
		rarityBonus = 0.42,
		color = Color3.fromRGB(118, 204, 240),
		desc = "Lure ikan tiruan berkilau untuk memancing predator Toman & Arwana.",
	},
	{
		id = "bait_sakral",
		name = "Kumbang Emas Sakral",
		tier = 4,
		price = 220,
		packQty = 5,
		biteSpeedMultiplier = 1.4,
		rarityBonus = 0.72,
		color = Color3.fromRGB(255, 214, 70),
		desc = "Umpan langka bercahaya keemasan penarik Raja Arapaima & Arwana Emas.",
	},
}


FishingCatalog.BUCKETS = {
	{
		id = "bucket_pemula",
		name = "Ember Kayu Pemula (15 kg)",
		tier = 1,
		price = 0,
		maxWeightKg = 15.0,
		color = Color3.fromRGB(168, 114, 64),
		desc = "Ember standar bawaan pemancing. Kapasitas maksimal 15 kg ikan.",
	},
	{
		id = "bucket_baja",
		name = "Ember Baja Berinsulasi (35 kg)",
		tier = 2,
		price = 85,
		maxWeightKg = 35.0,
		color = Color3.fromRGB(92, 134, 174),
		desc = "Ember logam tahan karat dengan ruang air luas hingga 35 kg.",
	},
	{
		id = "bucket_turnamen",
		name = "Keramba Jumbo Turnamen (80 kg)",
		tier = 3,
		price = 260,
		maxWeightKg = 80.0,
		color = Color3.fromRGB(204, 152, 54),
		desc = "Wadah berkapasitas besar 80 kg untuk membawa banyak ikan monster sekaligus.",
	},
}

FishingCatalog.WEATHERS = {
	Senja = {
		id = "Senja",
		label = "Senja Keemasan",
		icon = "🌅",
		biteMultiplier = 1.18,
		rareMultiplier = 1.2,
		waveSize = 0.08,
		waveSpeed = 6,
		rainRate = 0,
		lightning = false,
		cloudCover = 0.5,
		cloudDensity = 0.5,
		fogDensity = 0.32,
	},
	Malam = {
		id = "Malam",
		label = "Malam Berbintang",
		icon = "🌙",
		biteMultiplier = 1.25,
		rareMultiplier = 1.4,
		waveSize = 0.1,
		waveSpeed = 7,
		rainRate = 0,
		lightning = false,
		cloudCover = 0.35,
		cloudDensity = 0.4,
		fogDensity = 0.35,
	},
	Cerah = {
		id = "Cerah",
		label = "Cerah Berangin",
		icon = "☀️",
		biteMultiplier = 1.0,
		rareMultiplier = 1.0,
		waveSize = 0.08,
		waveSpeed = 6,
		rainRate = 0,
		lightning = false,
		cloudCover = 0.35,
		cloudDensity = 0.4,
		fogDensity = 0.22,
	},
	Berawan = {
		id = "Berawan",
		label = "Mendung Teduh",
		icon = "⛅",
		biteMultiplier = 1.15,
		rareMultiplier = 1.15,
		waveSize = 0.16,
		waveSpeed = 8,
		rainRate = 0,
		lightning = false,
		cloudCover = 0.78,
		cloudDensity = 0.65,
		fogDensity = 0.32,
	},
	Hujan = {
		id = "Hujan",
		label = "Hujan Gerimis",
		icon = "🌧️",
		biteMultiplier = 1.35,
		rareMultiplier = 1.35,
		waveSize = 0.28,
		waveSpeed = 11,
		rainRate = 1,
		lightning = false,
		cloudCover = 0.92,
		cloudDensity = 0.82,
		fogDensity = 0.46,
	},
	Badai = {
		id = "Badai",
		label = "Badai Petir",
		icon = "⛈️",
		biteMultiplier = 1.45,
		rareMultiplier = 1.85,
		waveSize = 0.50,
		waveSpeed = 16,
		rainRate = 2,
		lightning = true,
		cloudCover = 1.0,
		cloudDensity = 0.95,
		fogDensity = 0.56,
	},
	Kabut = {
		id = "Kabut",
		label = "Kabut Danau",
		icon = "🌫️",
		biteMultiplier = 1.22,
		rareMultiplier = 1.45,
		waveSize = 0.06,
		waveSpeed = 5,
		rainRate = 0,
		lightning = false,
		cloudCover = 0.62,
		cloudDensity = 0.55,
		fogDensity = 0.62,
	},
}

FishingCatalog.WEATHER_ORDER = { "Cerah", "Senja", "Malam", "Hujan", "Kabut", "Badai" }

FishingCatalog.FISH = {
	{
		id = "nila_merah",
		name = "Ikan Nila Merah",
		rarity = "Biasa",
		minWeightKg = 0.4,
		maxWeightKg = 2.4,
		basePricePerKg = 14,
		fightStrength = 1.8,
		stamina = 32,
		preferredBaits = { "bait_cacing", "bait_jagung" },
		preferredWeathers = { "Cerah", "Berawan" },
		minDistanceM = 5,
		color = Color3.fromRGB(224, 96, 82),
		sizeScale = 0.9,
		desc = "Ikan air tawar lincah berwarna kemerahan di perairan dangkal dan tepi dermaga.",
	},
	{
		id = "lele_dumbo",
		name = "Lele Dumbo",
		rarity = "Biasa",
		minWeightKg = 0.8,
		maxWeightKg = 4.2,
		basePricePerKg = 12,
		fightStrength = 2.6,
		stamina = 42,
		preferredBaits = { "bait_cacing", "bait_udang" },
		preferredWeathers = { "Hujan", "Badai", "Berawan" },
		minDistanceM = 6,
		color = Color3.fromRGB(72, 78, 86),
		sizeScale = 1.15,
		desc = "Pemakan dasar berkumis panjang yang sangat aktif saat air keruh atau hujan.",
	},
	{
		id = "mas_koki",
		name = "Mas Koki Nusantara",
		rarity = "Biasa",
		minWeightKg = 0.3,
		maxWeightKg = 1.8,
		basePricePerKg = 18,
		fightStrength = 1.5,
		stamina = 28,
		preferredBaits = { "bait_jagung", "bait_cacing" },
		preferredWeathers = { "Cerah", "Kabut" },
		minDistanceM = 4,
		color = Color3.fromRGB(246, 152, 54),
		sizeScale = 0.8,
		desc = "Sisik jingga keemasan yang sering berenang dekat tiang pancang dermaga.",
	},
	{
		id = "gurame_raksasa",
		name = "Gurame Raksasa",
		rarity = "Tidak Umum",
		minWeightKg = 1.5,
		maxWeightKg = 6.5,
		basePricePerKg = 20,
		fightStrength = 3.8,
		stamina = 58,
		preferredBaits = { "bait_jagung", "bait_cacing" },
		preferredWeathers = { "Kabut", "Berawan", "Cerah" },
		minDistanceM = 12,
		color = Color3.fromRGB(118, 134, 98),
		sizeScale = 1.3,
		desc = "Ikan bertubuh lebar yang memberikan perlawanan mantap dengan hentakan samping.",
	},
	{
		id = "patin_sungai",
		name = "Patin Sungai",
		rarity = "Tidak Umum",
		minWeightKg = 1.8,
		maxWeightKg = 8.2,
		basePricePerKg = 22,
		fightStrength = 4.6,
		stamina = 66,
		preferredBaits = { "bait_jagung", "bait_udang" },
		preferredWeathers = { "Berawan", "Hujan" },
		minDistanceM = 14,
		color = Color3.fromRGB(168, 182, 198),
		sizeScale = 1.45,
		desc = "Perenang cepat bertubuh perak yang kerap lari jauh ke tengah danau.",
	},
	{
		id = "bawal_emas",
		name = "Bawal Emas",
		rarity = "Tidak Umum",
		minWeightKg = 1.2,
		maxWeightKg = 5.8,
		basePricePerKg = 24,
		fightStrength = 4.2,
		stamina = 56,
		preferredBaits = { "bait_jagung", "bait_udang" },
		preferredWeathers = { "Cerah", "Kabut" },
		minDistanceM = 10,
		color = Color3.fromRGB(224, 186, 86),
		sizeScale = 1.2,
		desc = "Ikan gesit dengan rahang kuat dan kilau perut keemasan.",
	},
	{
		id = "kakap_putih",
		name = "Kakap Putih Muara",
		rarity = "Langka",
		minWeightKg = 2.5,
		maxWeightKg = 12.0,
		basePricePerKg = 28,
		fightStrength = 6.8,
		stamina = 78,
		preferredBaits = { "bait_udang", "bait_minnow" },
		preferredWeathers = { "Hujan", "Berawan", "Badai" },
		minDistanceM = 18,
		color = Color3.fromRGB(198, 214, 224),
		sizeScale = 1.65,
		desc = "Predator penghuni aliran air terjun dan muara sungai yang suka melompat.",
	},
	{
		id = "baung_malam",
		name = "Baung Kabut",
		rarity = "Langka",
		minWeightKg = 2.0,
		maxWeightKg = 9.5,
		basePricePerKg = 30,
		fightStrength = 6.2,
		stamina = 74,
		preferredBaits = { "bait_udang", "bait_cacing" },
		preferredWeathers = { "Kabut", "Hujan", "Badai" },
		minDistanceM = 16,
		color = Color3.fromRGB(108, 128, 92),
		sizeScale = 1.5,
		desc = "Aktif di dasar danau berkabut dengan tarikan berat menukik ke bawah.",
	},
	{
		id = "toman_loreng",
		name = "Toman Loreng",
		rarity = "Langka",
		minWeightKg = 3.5,
		maxWeightKg = 16.5,
		basePricePerKg = 34,
		fightStrength = 9.2,
		stamina = 92,
		preferredBaits = { "bait_minnow", "bait_udang" },
		preferredWeathers = { "Berawan", "Cerah", "Hujan" },
		minDistanceM = 24,
		color = Color3.fromRGB(58, 96, 86),
		sizeScale = 1.9,
		desc = "Kepala ular ganas dengan serangan tiba-tiba yang menguji batas rem reel.",
	},
	{
		id = "sidat_kilat",
		name = "Ikan Sidat Kilat",
		rarity = "Epik",
		minWeightKg = 4.0,
		maxWeightKg = 18.0,
		basePricePerKg = 42,
		fightStrength = 11.4,
		stamina = 108,
		preferredBaits = { "bait_udang", "bait_sakral" },
		preferredWeathers = { "Hujan", "Badai" },
		minDistanceM = 28,
		color = Color3.fromRGB(68, 98, 148),
		sizeScale = 2.0,
		desc = "Belut air dalam misterius yang keluar saat hujan deras dan sambaran petir.",
	},
	{
		id = "arwana_emas",
		name = "Arwana Emas Kalimantan",
		rarity = "Epik",
		minWeightKg = 4.5,
		maxWeightKg = 20.0,
		basePricePerKg = 52,
		fightStrength = 13.0,
		stamina = 118,
		preferredBaits = { "bait_minnow", "bait_sakral" },
		preferredWeathers = { "Kabut", "Cerah", "Badai" },
		minDistanceM = 34,
		color = Color3.fromRGB(244, 194, 62),
		sizeScale = 2.1,
		desc = "Naga air bersisik emas berkilau yang sangat dihormati pemancing Nusantara.",
	},
	{
		id = "raja_arapaima",
		name = "Raja Arapaima Danau",
		rarity = "Legendaris",
		minWeightKg = 12.0,
		maxWeightKg = 34.0,
		basePricePerKg = 64,
		fightStrength = 19.5,
		stamina = 148,
		preferredBaits = { "bait_sakral", "bait_minnow" },
		preferredWeathers = { "Badai", "Kabut" },
		minDistanceM = 42,
		color = Color3.fromRGB(186, 56, 62),
		sizeScale = 2.8,
		desc = "Raksasa purba penghuni palung danau terdalam. Butuh rakitan kelas atas!",
	},
}

FishingCatalog.RARITY_COLORS = {
	Biasa = Color3.fromRGB(180, 194, 206),
	["Tidak Umum"] = Color3.fromRGB(88, 214, 141),
	Langka = Color3.fromRGB(78, 168, 245),
	Epik = Color3.fromRGB(186, 104, 240),
	Legendaris = Color3.fromRGB(255, 198, 64),
}

local function indexById(list: { any }): { [string]: any }
	local map = {}
	for _, item in ipairs(list) do
		map[item.id] = item
	end
	return map
end

FishingCatalog.RODS_BY_ID = indexById(FishingCatalog.RODS)
FishingCatalog.REELS_BY_ID = indexById(FishingCatalog.REELS)
FishingCatalog.LINES_BY_ID = indexById(FishingCatalog.LINES)
FishingCatalog.HOOKS_BY_ID = indexById(FishingCatalog.HOOKS)
FishingCatalog.BAITS_BY_ID = indexById(FishingCatalog.BAITS)
FishingCatalog.BUCKETS_BY_ID = indexById(FishingCatalog.BUCKETS)
FishingCatalog.FISH_BY_ID = indexById(FishingCatalog.FISH)

function FishingCatalog.GetItemSpec(category: string, itemId: string): any
	if category == "rod" then
		return FishingCatalog.RODS_BY_ID[itemId]
	elseif category == "reel" then
		return FishingCatalog.REELS_BY_ID[itemId]
	elseif category == "line" then
		return FishingCatalog.LINES_BY_ID[itemId]
	elseif category == "hook" then
		return FishingCatalog.HOOKS_BY_ID[itemId]
	elseif category == "bait" then
		return FishingCatalog.BAITS_BY_ID[itemId]
	elseif category == "bucket" then
		return FishingCatalog.BUCKETS_BY_ID[itemId]
	end
	return nil
end

function FishingCatalog.GetMaxDurability(category: string, itemId: string): number
	local spec = FishingCatalog.GetItemSpec(category, itemId)
	return (spec and tonumber(spec.maxDurability)) or 100
end

function FishingCatalog.GetDurabilityPct(category: string, itemId: string?, durabilityMap: { [string]: number }?): number
	if not itemId then
		return 0
	end
	local maxD = FishingCatalog.GetMaxDurability(category, itemId)
	local cur = (durabilityMap and durabilityMap[itemId] ~= nil) and tonumber(durabilityMap[itemId]) or maxD
	return math.clamp(math.round((cur / math.max(1, maxD)) * 100), 0, 100)
end

function FishingCatalog.GetRepairCost(category: string, itemId: string, currentDurability: number?): number
	local spec = FishingCatalog.GetItemSpec(category, itemId)
	if not spec then
		return 0
	end
	local maxD = tonumber(spec.maxDurability) or 100
	local cur = math.clamp(tonumber(currentDurability) or maxD, 0, maxD)
	if cur >= maxD then
		return 0
	end
	local missingFrac = (maxD - cur) / math.max(1, maxD)
	return math.max(1, math.ceil((tonumber(spec.price) or 10) * 0.45 * missingFrac))
end

function FishingCatalog.CheckRigStatus(rig: { [string]: any }?, baitInventory: { [string]: number }?, durabilityMap: { [string]: number }?): (boolean, { string }, { [string]: any })
	local missing = {}
	local r = rig or {}
	local inv = baitInventory or {}
	local dur = durabilityMap or {}

	local rod = r.rodId and FishingCatalog.RODS_BY_ID[r.rodId] or nil
	local reel = r.reelId and FishingCatalog.REELS_BY_ID[r.reelId] or nil
	local line = r.lineId and FishingCatalog.LINES_BY_ID[r.lineId] or nil
	local hook = r.hookId and FishingCatalog.HOOKS_BY_ID[r.hookId] or nil
	local bait = r.baitId and FishingCatalog.BAITS_BY_ID[r.baitId] or nil
	local baitQty = (bait and tonumber(inv[bait.id])) or 0

	local rodDur = rod and ((dur[rod.id] ~= nil) and tonumber(dur[rod.id]) or (rod.maxDurability or 100)) or 0
	local reelDur = reel and ((dur[reel.id] ~= nil) and tonumber(dur[reel.id]) or (reel.maxDurability or 100)) or 0
	local lineDur = line and ((dur[line.id] ~= nil) and tonumber(dur[line.id]) or (line.maxDurability or 65)) or 0

	if not rod then
		table.insert(missing, "Tongkat Pancing")
	elseif rodDur <= 0 then
		table.insert(missing, "Tongkat Pancing (Rusak)")
	end
	if not reel then
		table.insert(missing, "Reel")
	elseif reelDur <= 0 then
		table.insert(missing, "Reel (Rusak)")
	end
	if not line then
		table.insert(missing, "Tali Pancing")
	elseif lineDur <= 0 then
		table.insert(missing, "Tali Pancing (Rusak)")
	end
	if not hook then
		table.insert(missing, "Kail Pancing")
	end
	if not bait or baitQty <= 0 then
		table.insert(missing, "Umpan")
	end

	return #missing == 0, missing, {
		rod = rod,
		reel = reel,
		line = line,
		hook = hook,
		bait = bait,
		baitQty = baitQty,
		rodDur = rodDur,
		reelDur = reelDur,
		lineDur = lineDur,
	}
end

function FishingCatalog.ComputeFishValue(fishSpec: any, weightKg: number): number
	local mult = 1.0
	if fishSpec.rarity == "Tidak Umum" then
		mult = 1.15
	elseif fishSpec.rarity == "Langka" then
		mult = 1.35
	elseif fishSpec.rarity == "Epik" then
		mult = 1.65
	elseif fishSpec.rarity == "Legendaris" then
		mult = 2.1
	end
	return math.max(8, math.round(weightKg * fishSpec.basePricePerKg * mult))
end

function FishingCatalog.RollFishForConditions(castDistanceM: number, weatherId: string, parts: { [string]: any }, rng: Random?): (any, number, number)
	local r = rng or Random.new()
	local weather = FishingCatalog.WEATHERS[weatherId] or FishingCatalog.WEATHERS.Cerah
	local bait = parts.bait
	local hook = parts.hook
	local line = parts.line

	local weights = {}
	local totalWeight = 0

	for _, fish in ipairs(FishingCatalog.FISH) do
		local w = 10.0
		if fish.rarity == "Tidak Umum" then
			w = 6.5
		elseif fish.rarity == "Langka" then
			w = 3.2
		elseif fish.rarity == "Epik" then
			w = 1.4
		elseif fish.rarity == "Legendaris" then
			w = 0.55
		end

		if castDistanceM < (fish.minDistanceM or 0) then
			w = w * 0.12
		else
			w = w * 1.15
		end

		if bait then
			for _, pb in ipairs(fish.preferredBaits) do
				if pb == bait.id then
					w = w * 2.4
					break
				end
			end
			if fish.rarity ~= "Biasa" then
				w = w * (1 + (bait.rarityBonus or 0))
			end
		end

		for _, pw in ipairs(fish.preferredWeathers) do
			if pw == weatherId then
				w = w * 1.65
				break
			end
		end

		if fish.rarity ~= "Biasa" then
			w = w * (weather.rareMultiplier or 1)
		end

		if line and (line.visibilityPenalty or 0) < 0 then
			w = w * (1 - line.visibilityPenalty)
		end

		if hook then
			if fish.maxWeightKg < (hook.minFishWeight or 0) then
				w = w * 0.25
			elseif fish.minWeightKg > (hook.maxFishWeight or 999) then
				w = w * 0.4
			end
		end

		totalWeight += w
		table.insert(weights, { fish = fish, weight = w })
	end

	local pick = r:NextNumber(0, totalWeight)
	local acc = 0
	local chosen = FishingCatalog.FISH[1]
	for _, entry in ipairs(weights) do
		acc += entry.weight
		if pick <= acc then
			chosen = entry.fish
			break
		end
	end

	-- Roll weight within species range (hook & cast distance give slight trophy boost)
	local trophyBias = math.clamp((castDistanceM / 80) * 0.25 + ((hook and hook.tier or 1) - 1) * 0.08, 0, 0.5)
	local t = math.clamp(r:NextNumber(0, 1) * (1 - trophyBias * 0.35) + trophyBias * 0.35, 0, 1)
	local weightKg = math.round((chosen.minWeightKg + (chosen.maxWeightKg - chosen.minWeightKg) * t) * 100) / 100
	local value = FishingCatalog.ComputeFishValue(chosen, weightKg)

	return chosen, weightKg, value
end


function FishingCatalog.ComputeKeepnetWeight(keepnet: { any }?): number
	local total = 0
	if type(keepnet) == "table" then
		for _, item in ipairs(keepnet) do
			total += (tonumber(item.weightKg) or 0)
		end
	end
	return math.round(total * 100) / 100
end

return FishingCatalog
