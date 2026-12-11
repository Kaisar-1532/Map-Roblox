-- Memperkecil tombol CAST (dibuat oleh modul LX_Fishing/Input) tanpa mengubah file .rbxm.
-- Tombol AUTO ada di LocalScript_tokoIkan dan ditumpuk tepat di atas CAST (rata kanan).
local Players = game:GetService("Players")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local UKURAN = 72 -- sebelumnya 112
local KANAN, BAWAH = 170, 115 -- posisi sama seperti aslinya, hanya ukurannya yang mengecil

local function atur(gui)
	local tombol = gui:WaitForChild("Cast", 10)
	if not tombol or not tombol:IsA("TextButton") then return end
	tombol.Size = UDim2.fromOffset(UKURAN, UKURAN)
	tombol.Position = UDim2.new(1, -KANAN, 1, -BAWAH)
	tombol.TextSize = 16
	local garis = tombol:FindFirstChildOfClass("UIStroke")
	if garis then garis.Thickness = 1.5 end
end

local function cek(anak)
	if anak.Name == "LX_CastControl" and anak:IsA("ScreenGui") then
		task.spawn(atur, anak)
	end
end

playerGui.ChildAdded:Connect(cek)
for _, anak in playerGui:GetChildren() do cek(anak) end
