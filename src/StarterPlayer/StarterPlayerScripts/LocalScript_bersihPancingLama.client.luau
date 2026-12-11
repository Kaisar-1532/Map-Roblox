-- Bersihkan UI lokal yang sudah dibuat oleh script lama sebelum migrasi server selesai.
local player = game:GetService("Players").LocalPlayer
local oldScripts = { LocalScript_mancing = true, LocalScript_animasiMancing = true }
local oldGui = { MancingGui = true, MancingPanel = true }
local function clean(d)
	if d:IsA("LocalScript") and oldScripts[d.Name] then
		d.Enabled = false
		d:Destroy()
	elseif d:IsA("ScreenGui") and oldGui[d.Name] then
		d:Destroy()
	end
end
for _, home in { player:WaitForChild("PlayerScripts"), player:WaitForChild("PlayerGui") } do
	home.DescendantAdded:Connect(clean)
	for _, d in home:GetDescendants() do clean(d) end
end
