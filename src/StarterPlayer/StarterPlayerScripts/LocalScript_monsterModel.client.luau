-- Supaya ikan Monsters punya model saat ditarik/ditampilkan: LX Fishing hanya mencari model di LX_Fishing/Fish,
-- jadi di sini Catalog.spawn dilengkapi dengan model dari MonsterModels (FishAssets atau model sederhana).
local RS = game:GetService("ReplicatedStorage")

local modul = RS:WaitForChild("MonsterModels", 15)
if not modul then
	warn("[monsterModel] ReplicatedStorage/MonsterModels tidak ditemukan (apakah file-nya salah letak?).")
	return
end
local okMM, MonsterModels = pcall(require, modul)
if not okMM then
	warn("[monsterModel] MonsterModels gagal dimuat: " .. tostring(MonsterModels))
	return
end
local Catalog = require(RS:WaitForChild("LX_Fishing"):WaitForChild("Internal"):WaitForChild("Catalog"))

local asli = Catalog.spawn
Catalog.spawn = function(name, mutation)
	local model = asli(name, mutation)
	if model then return model end
	return MonsterModels.spawn(name)
end
