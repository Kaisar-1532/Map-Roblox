-- Migrasi terarah untuk tempat Studio lama. Tidak menyentuh sayap, piano, cuaca atau data uang.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local oldScripts = { Script_mancing = true, LocalScript_mancing = true, LocalScript_animasiMancing = true }
local oldAssets = { Katalog = true, FishModelBuilder = true, Mancing = true }
local oldPrompts = { MancingTokoPrompt = true, MancingRakitPrompt = true, MancingJualPrompt = true }
local function clean(d)
	if d:IsA("LuaSourceContainer") and oldScripts[d.Name] then
		if d:IsA("BaseScript") then d.Enabled = false end
		d:Destroy()
	elseif d.Parent == RS and oldAssets[d.Name] then
		d:Destroy()
	elseif d:IsA("Tool") and d.Name == "Joran" and not d:GetAttribute("LX_FishRod") then
		d:Destroy()
	elseif d:IsA("ProximityPrompt") and oldPrompts[d.Name] then
		d:Destroy()
	elseif d:IsA("Model") and (d.Name == "IkanPegang" or d.Name == "IkanLoncat") then
		d:Destroy()
	end
end
for _, service in { game:GetService("ServerScriptService"), game:GetService("StarterPlayer"), game:GetService("StarterPack"), game:GetService("StarterGui"), game:GetService("ServerStorage"), RS, workspace } do
	service.DescendantAdded:Connect(clean)
	for _, d in service:GetDescendants() do clean(d) end
end
local function watch(p)
	p.DescendantAdded:Connect(clean)
	for _, d in p:GetDescendants() do clean(d) end
end
Players.PlayerAdded:Connect(watch)
for _, p in Players:GetPlayers() do watch(p) end
