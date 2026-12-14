-- Lemparan pancing (LX Fishing) mengikuti ke mana BADAN pemain menghadap, bukan ke mana kamera melihat.
--  * Input.aimOverride (titik bidik) dihitung tiap dibaca: depan badan, jauhnya mengikuti isi pengukur tenaga (Rod.charge)
--  * Body.lock (badan dikunci menghadap titik) tidak lagi memutar badan ke arah kamera saat mengisi tenaga
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")

local lx = RS:WaitForChild("LX_Fishing", 30)
local internal = lx and lx:WaitForChild("Internal", 30)
if not internal then return end

local function muat(induk, nama)
	local m = induk:WaitForChild(nama, 15)
	if not m then return nil end
	local ok, hasil = pcall(require, m)
	return ok and hasil or nil
end

local Input = muat(internal, "Input")
local Rod = muat(internal, "Rod")
local Body = muat(internal, "Body")
local Water = muat(internal, "Water")
local Settings = muat(lx, "Settings")
if not (Input and Rod and Body and Water and Settings) then
	warn("[arahLempar] modul LX tidak lengkap; arah lempar tetap mengikuti kamera")
	return
end

local player = Players.LocalPlayer

local function depanBadan(root: BasePart): Vector3?
	local d = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	if d.Magnitude < 0.01 then return nil end
	return d.Unit
end

-- Rod.aimSpot membaca Input.aimOverride; field itu kosong (nil), jadi __index dipanggil tiap dibaca
local mt = getmetatable(Input) or {}
local lama = mt.__index
mt.__index = function(t, k)
	if k == "aimOverride" then
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local d = root and depanBadan(root)
		if not d then return nil end
		local jauh = Settings.castMin + (Settings.castRange - Settings.castMin) * (Rod.charge or 0)
		local at = root.Position + d * jauh
		return Vector3.new(at.X, Water.surfaceAt(at) or root.Position.Y - 3, at.Z)
	end
	if type(lama) == "function" then return lama(t, k) end
	if type(lama) == "table" then return lama[k] end
	return nil
end
setmetatable(Input, mt)

-- saat mengisi tenaga, LX memutar badan ke titik 40 stud di arah kamera; ganti dengan arah badan sendiri
local asli = Body.lock
Body.lock = function(character, faceAt)
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and faceAt and Rod.spot == nil then
		local d = depanBadan(root)
		if d then faceAt = root.Position + d * 40 end
	end
	return asli(character, faceAt)
end
