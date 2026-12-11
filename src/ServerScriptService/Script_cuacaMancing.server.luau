--!strict
-- Script: ServerScriptService > Script_cuacaMancing
-- 1) Menyinkronkan pilihan cuaca dari LocalScript_suasana per pemain untuk perhitungan peluang ikan
-- 2) Membangun bangunan besar & tinggi "Toko Pancing, Rakit & Timbangan Ikan" di tepi dermaga (X=-24, Z=2)
--    lengkap dengan dek tinggi anti-rumput, tangga depan, papan nama tinggi, lentera, serta 3 stasiun interaksi.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local CUACA = { Senja = true, Cerah = true, Berawan = true, Hujan = true, Kabut = true, Badai = true, Malam = true }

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
	if type(requestedWeather) == "string" and CUACA[requestedWeather] then
		player:SetAttribute("CuacaSuasana", requestedWeather)
		cuacaValue.Value = requestedWeather
	end
end)

Players.PlayerRemoving:Connect(function(p)
	cooldown[p] = nil
end)

-- Toko Pancing sekarang dibangun oleh Script_lxFishing
