-- Penghemat performa otomatis untuk HP kentang / server penuh. Hanya mengubah tampilan LOKAL di perangkat itu.
--   Level 0 = normal. Level 1 (FPS < 45 atau HP/tablet sentuh) = bayangan mati, efek layar berat mati,
--   partikel/lampu/beam yang jauh dimatikan. Level 2 (FPS < 30) = rumput terrain mati, jarak efek diperpendek lagi.
-- Level hanya naik (tidak bolak-balik) supaya tidak berkedip; main ulang untuk kembali ke kualitas penuh.
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local CollectionService = game:GetService("CollectionService")

local level = 0
local mobile = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

-- ===== daftar efek yang bisa dimatikan menurut jarak =====
local EFEK = { ParticleEmitter = true, Fire = true, Smoke = true, Sparkles = true, Trail = true, Beam = true,
	PointLight = true, SpotLight = true, SurfaceLight = true }
local daftar: { Instance } = {}
local terdaftar = setmetatable({}, { __mode = "k" })

local function daftarkan(o: Instance)
	if EFEK[o.ClassName] and not terdaftar[o] then
		terdaftar[o] = true
		table.insert(daftar, o)
	end
end

task.spawn(function()
	-- pindai awal bertahap supaya tidak membuat hitch saat masuk
	local n = 0
	for _, o in ipairs(workspace:GetDescendants()) do
		daftarkan(o)
		n += 1
		if n % 800 == 0 then task.wait() end
	end
	workspace.DescendantAdded:Connect(daftarkan)
end)

local function posisiEfek(o: Instance): Vector3?
	local p = o.Parent
	while p do
		if p:IsA("BasePart") then return p.Position end
		if p:IsA("Attachment") then return p.WorldPosition end
		p = p.Parent
	end
	return nil
end

-- jarak (stud) di luar itu efek dimatikan, per level
local JARAK = { [0] = math.huge, [1] = 140, [2] = 70 }
local idx = 1
local function putaranEfek()
	local kam = workspace.CurrentCamera
	if not kam then return end
	local pusat = kam.CFrame.Position
	local batas = JARAK[level]
	local selesai = 0
	local n = #daftar
	if n == 0 then return end
	-- 300 efek per putaran
	for _ = 1, math.min(300, n) do
		if idx > n then idx = 1 end
		local o = daftar[idx]
		if not o.Parent then
			table.remove(daftar, idx)
			n -= 1
		else
			local pos = posisiEfek(o)
			if pos then
				local jauh = (pos - pusat).Magnitude > batas
				local mati = o:GetAttribute("_HematMati") == true
				if jauh and not mati and (o :: any).Enabled == true then
					o:SetAttribute("_HematMati", true)
					;(o :: any).Enabled = false
				elseif not jauh and mati then
					o:SetAttribute("_HematMati", nil)
					;(o :: any).Enabled = true
				end
			end
			idx += 1
		end
	end
end

task.spawn(function()
	while true do
		task.wait(0.5)
		if level > 0 then pcall(putaranEfek) end
	end
end)

-- ===== penerapan level =====
local efekLayar = { "BloomEffect", "SunRaysEffect", "DepthOfFieldEffect", "BlurEffect" }
local sudahEfek = false
local function terapkan(baru: number)
	if baru <= level then return end
	level = baru
	pcall(function() Lighting.GlobalShadows = false end)
	if not sudahEfek then
		sudahEfek = true
		for _, c in ipairs(Lighting:GetChildren()) do
			for _, kelas in ipairs(efekLayar) do
				-- Blur dipakai skrip lain untuk menu; hanya yang statis (Bloom/SunRays/DoF) yang dimatikan
				if c:IsA(kelas) and kelas ~= "BlurEffect" then
					pcall(function() c.Enabled = false end)
				end
			end
		end
	end
	if level >= 2 then
		pcall(function() workspace.Terrain.Decoration = false end)
		pcall(function() workspace.Terrain.WaterReflectance = 0 end)
		pcall(function() workspace.Terrain.WaterWaveSize = 0.05 end)
	end
	print(string.format("[hematPerforma] level %d aktif (efek jauh > %s stud dimatikan)", level, tostring(JARAK[level])))
end

if mobile then terapkan(1) end

-- ===== pantau FPS =====
local jendela, waktu, bingkai = 4, 0, 0
local mulaiAman = os.clock() + 8   -- abaikan 8 detik pertama (loading)
RunService.RenderStepped:Connect(function(dt)
	if os.clock() < mulaiAman then return end
	waktu += dt
	bingkai += 1
	if waktu >= jendela then
		local fps = bingkai / waktu
		waktu, bingkai = 0, 0
		if fps < 30 then
			terapkan(2)
		elseif fps < 45 then
			terapkan(1)
		end
	end
end)
