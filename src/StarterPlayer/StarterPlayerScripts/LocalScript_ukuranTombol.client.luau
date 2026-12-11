-- Menyesuaikan tombol CAST (dibuat modul LX_Fishing/Input) ke pojok kanan bawah.
-- AUTO ada di LocalScript_tokoIkan (kanan-atas); CAST di kiri-bawah AUTO.
local Players = game:GetService("Players")
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local UKURAN = 96
local KANAN, BAWAH = 120, 64

local function atur(gui)
	local tombol = gui:WaitForChild("Cast", 10)
	if not tombol or not tombol:IsA("TextButton") then return end
	tombol.AnchorPoint = Vector2.new(1, 1)
	tombol.Size = UDim2.fromOffset(UKURAN, UKURAN)
	tombol.Position = UDim2.new(1, -KANAN, 1, -BAWAH)
	tombol.TextSize = 20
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
