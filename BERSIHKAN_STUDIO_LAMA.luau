-- Jalankan SEKALI di Command Bar Studio saat STOP (Edit), sebelum memasang/sync v26.
-- Jangan dijalankan saat Play karena perubahan tidak akan tersimpan ke tempat asli.
assert(not game:GetService("RunService"):IsRunning(), "STOP Play terlebih dahulu")
local scriptNames = { Script_mancing = true, LocalScript_mancing = true, LocalScript_animasiMancing = true }
local assets = { Katalog = true, FishModelBuilder = true, Mancing = true }
local ui = { MancingGui = true, MancingPanel = true }
local prompts = { MancingTokoPrompt = true, MancingRakitPrompt = true, MancingJualPrompt = true }
local removed = 0
for _, d in game:GetDescendants() do
	local remove = (d:IsA("LuaSourceContainer") and scriptNames[d.Name])
		or (d.Parent == game:GetService("ReplicatedStorage") and assets[d.Name])
		or (d:IsA("ScreenGui") and ui[d.Name])
		or (d:IsA("Tool") and d.Name == "Joran" and not d:GetAttribute("LX_FishRod"))
		or (d:IsA("ProximityPrompt") and prompts[d.Name])
		or (d:IsA("Model") and (d.Name == "IkanPegang" or d.Name == "IkanLoncat"))
	if remove then d:Destroy(); removed += 1 end
end
print("Sisa pancing lama dihapus:", removed, "Pasang v26, simpan tempat, lalu Play kembali.")
