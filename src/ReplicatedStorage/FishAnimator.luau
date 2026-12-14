-- Menggerakkan rig ikan paket LihFolk (Motor6D hasil impor GLB) dengan klip bawaan paket (FishKit/<Ikan>Anim + FishPlayer).
-- Dipakai klien: ikan yang dipegang (LocalScript_animasiIkan) dan ikan di kail (LocalScript_fishPackMotion).
-- Kalau model tidak punya Motor6D (impor tanpa rig), create() mengembalikan nil dan pemanggil memakai gerak cadangan.
local RS = game:GetService("ReplicatedStorage")

local FA = {}
FA.__index = FA

local kit = RS:FindFirstChild("FishKit")
local Player = kit and kit:FindFirstChild("FishPlayer") and require(kit.FishPlayer)
local sudahLapor = {}
local function lapor(id, msg)
	if sudahLapor[id] then return end
	sudahLapor[id] = true
	warn("[FishAnimator] " .. id .. ": " .. msg)
end

-- bagian akar rig = bagian yang tidak pernah menjadi Part1 sebuah Motor6D
function FA.akar(model: Model): BasePart?
	local anak = {}
	local punya = false
	for _, m in model:GetDescendants() do
		if m:IsA("Motor6D") and m.Part0 and m.Part1 then
			anak[m.Part1] = true
			punya = true
		end
	end
	if not punya then return nil end
	for _, m in model:GetDescendants() do
		if m:IsA("Motor6D") and m.Part0 and not anak[m.Part0] then
			return m.Part0
		end
	end
	return nil
end

function FA.create(model: Model, id: string)
	if not Player or not kit then return nil end
	local nama = string.gsub(id, "Pack$", "") .. "Anim"
	local modul = kit:FindFirstChild(nama)
	if not modul then return nil end
	if not FA.akar(model) then
		lapor(id, "model tidak punya Motor6D (impor tanpa rig); animasi bawaan paket tidak bisa dipakai")
		return nil
	end
	local ok, pl = pcall(Player.new, model, modul)
	if not ok or not pl or next(pl.Joints) == nil then
		lapor(id, "rig tidak cocok dengan klip animasi: " .. tostring(pl))
		return nil
	end
	local self = setmetatable({ player = pl, model = model, klip = nil, sisa = 0 }, FA)
	-- klip "tanda tangan" = klip selain Idle/Swim
	-- klip "tanda tangan" hanya yang aman: tanpa translasi tulang (selain Root). Klip yang menggeser tulang
	-- (mis. JawSnap hiu goblin melontarkan rahang) membuat bagian tubuh tampak keluar dari badan.
	self.sign = {}
	for nm, c in pl.Data.Clips do
		if nm ~= "Idle" and nm ~= "Swim" then
			local aman = true
			for bone in c.P do
				if bone ~= "Root" then aman = false break end
			end
			if next(c.S) then aman = false end
			if aman then table.insert(self.sign, nm) end
		end
	end
	table.sort(self.sign)
	self:main("Swim", 1)
	return self
end

-- putar klip (nama) dengan kecepatan; kalau sudah main klip itu, hanya mengubah kecepatan
function FA:main(nama: string, kecepatan: number?, fade: number?)
	local pl = self.player
	if not pl.Data.Clips[nama] then return end
	if self.klip ~= nama then
		pl:Play(nama, fade or 0.2, kecepatan or 1)
		self.klip = nama
	end
	local l = pl.Layers[#pl.Layers]
	if l then l.speed = kecepatan or 1 end
end

function FA:selesai(): boolean
	local l = self.player.Layers[#self.player.Layers]
	return l == nil or l.done == true
end

-- klip bukan-loop yang sudah selesai kembali ke Swim
function FA:step(dt: number)
	local pl = self.player
	-- batasi ~30 kali/detik (hemat CPU; ikan dipegang tidak butuh lebih)
	self.sisa += dt
	if self.sisa < (self.interval or 1 / 30) then return end
	dt, self.sisa = self.sisa, 0
	pl:Step(dt)
	-- FishPlayer menulis translasi klip dalam stud model ASLI (skala 1). Model kita sudah diskalakan (ScaleTo),
	-- jadi translasi harus ikut diskalakan; tanpa ini bagian seperti rahang hiu goblin terlepas dari badan.
	local k = self.model:GetScale()
	if math.abs(k - 1) > 1e-3 then
		for _, j in pl.Joints do
			local tf = j.motor.Transform
			j.motor.Transform = CFrame.new(tf.Position * k) * tf.Rotation
		end
	end
	if self.klip and self.klip ~= "Swim" and self.klip ~= "Idle" and self:selesai() then
		self.klip = nil
		self:main("Swim", 1)
	end
end

-- gerak akar klip (dalam stud model asli), diskalakan sesuai ukuran sekarang
function FA:geserAkar(): CFrame
	-- hanya putaran akar; geseran posisi akar diabaikan supaya ikan tidak melayang menjauh dari tangan/kail
	local r = self.player.RootCF or CFrame.identity
	return r.Rotation
end

return FA
