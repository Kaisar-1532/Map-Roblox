-- Animasi ikan paket LihFolk saat di pancing (LX Fishing).
-- Model paket tidak punya rig Body/Tail, jadi LX memakai gerak "Plain" yang salah arah:
-- kepala ikan paket ada di +X, sedangkan LX mengira hidung ada di -Z, dan titik tengah ikan menempel di kail.
-- Di sini gerak Plain diganti: mulut ikan tepat di kail, badan memanjang ke belakang menjauhi pemain,
-- meronta (yaw + roll + naik-turun) mengikuti ukuran ikan, dan menggelepar di udara saat ditarik.
local RS = game:GetService("ReplicatedStorage")

local okPack, FishPack = pcall(function() return require(RS:WaitForChild("FishPack", 10)) end)
if not okPack or type(FishPack) ~= "table" then return end
local isPack = {}
for _, f in ipairs(FishPack) do isPack[f.id] = true end

local okFA, FishAnimator = pcall(function() return require(RS:WaitForChild("FishAnimator", 15)) end)
if not okFA then FishAnimator = nil end

local lx = RS:WaitForChild("LX_Fishing", 30)
local internal = lx and lx:WaitForChild("Internal", 30)
local fvModule = internal and internal:WaitForChild("FishView", 30)
if not fvModule then return end
local okFV, FishView = pcall(require, fvModule)
if not okFV or type(FishView) ~= "table" or FishView.__packPatched then return end
FishView.__packPatched = true

-- Arah kepala (+X) dan atas (+Y) dunia dalam ruang pivot model ditulis MonsterModels.spawn sebagai atribut
-- HeadLocal/UpLocal. Dari situ dibuat bingkai "kanonik" B (X = kepala, Y = atas) supaya gerak tidak bergantung
-- pada putaran pivot model.
local function bingkai(model)
	local h, u = model:GetAttribute("HeadLocal"), model:GetAttribute("UpLocal")
	if typeof(h) ~= "Vector3" or typeof(u) ~= "Vector3" then h, u = Vector3.xAxis, Vector3.yAxis end
	h, u = h.Unit, u.Unit
	return CFrame.fromMatrix(Vector3.zero, h, u, h:Cross(u))
end

local HEAD_TO_NEG_Z = CFrame.Angles(0, math.pi / 2, 0) -- kepala +X -> -Z (ke arah pemain)

local function hash(n)
	local x = math.sin(n * 12.9898 + 78.233) * 43758.5453
	return x - math.floor(x)
end

local Motion = {}
Motion.__index = Motion

function Motion:play(state, opts)
	self.state, self.opts = state, opts or {}
	self.t0 = os.clock()
end

function Motion:destroy() end

-- target gerak ikan yang MELAWAN tarikan: bergantian lari menyamping (menarik), menyentak-nyentakkan kepala,
-- lalu istirahat sebentar. Peralihan dihaluskan supaya tidak patah.
function Motion:lawan(t, calm, L)
	local siklus = math.floor(t / 2.2)
	local r = hash(siklus + self.seed)
	local arah = (hash(siklus * 3.7 + self.seed) < 0.5) and -1 or 1
	local yaw, roll, pitch, dip = 0, 0, 0, 0
	local fase = "tire"
	if r < 0.4 then
		fase = "run"
		-- lari: badan menyapu ke satu sisi dengan kibasan ekor cepat
		local k = math.sin((t / 2.2 - siklus) * math.pi)
		yaw = arah * (0.55 * k + 0.08) + math.sin(t * 9 * calm) * 0.12
		roll = math.sin(t * 8 * calm) * 0.15 * k + arah * 0.2 * k
		pitch = -0.12 * k
		dip = -0.25 * k
	elseif r < 0.78 then
		fase = "shake"
		-- menyentak: kepala digoyang keras, kepala naik ke permukaan
		yaw = math.sin(t * 13 * calm) * 0.42
		roll = math.sin(t * 10.5 * calm + 1) * 0.55
		pitch = 0.28 + math.sin(t * 7 * calm) * 0.1
		dip = 0.05
	else
		-- lelah sebentar
		yaw = math.sin(t * 3) * 0.16
		roll = math.sin(t * 2.4) * 0.1
		pitch = -0.04
	end
	return yaw, roll, pitch, dip * math.min(L, 8), fase, siklus
end

function Motion:step(model)
	local anchor = self.opts.anchor
	if not anchor then return end
	local now = os.clock()
	local dt = math.clamp(now - (self.last or now), 0, 0.1)
	self.last = now
	local t = now + self.phase
	local L = self.length
	-- ikan besar bergerak lebih lambat tapi lebih berat
	local calm = math.clamp(1 / math.sqrt(math.max(L, 1) / 3), 0.4, 1)
	local cf
	local anim = self.anim
	if anim then
		if self.state == "Flop" then
			anim:main("Swim", 4)
		elseif self.state ~= "Struggle" then
			anim:main("Swim", 1.5)
		end
	end
	if self.state == "Flop" then
		-- diangkat dari air: badan menggelepar
		local flip = math.sin(t * 13 * (0.6 + 0.4 * calm))
		cf = CFrame.new(anchor.Position)
			* CFrame.Angles(0, math.sin(t * 5) * 0.5, math.sin(t * 9) * 0.35 * calm + 0.2)
			* CFrame.Angles(flip * 0.5, 0, 0)
			* CFrame.new(-self.center)
	elseif self.state == "Swim" then
		cf = anchor * CFrame.new(0, 0, L / 2) * HEAD_TO_NEG_Z * CFrame.new(-self.center)
	else
		local ty, tr, tp, td, fase, siklus = self:lawan(t, calm, L)
		if anim then
			-- gerak asli paket: lari = kibas ekor cepat, menyentak = gerak khas ikan (gigit dsb.), lelah = pelan
			if fase == "run" then
				anim:main("Swim", 3)
			elseif fase == "shake" then
				if #anim.sign > 0 and self.sigSiklus ~= siklus and (anim.klip == "Swim" or anim.klip == nil) then
					self.sigSiklus = siklus
					anim:main(anim.sign[(siklus % #anim.sign) + 1], 1.2, 0.1)
				elseif anim.klip == "Swim" then
					anim:main("Swim", 3.8)
				end
			else
				anim:main("Swim", 1)
			end
			ty, tr = ty * 0.7, tr * 0.7
		end
		local a = 1 - math.exp(-dt * 9)
		self.yaw += (ty - self.yaw) * a
		self.roll += (tr - self.roll) * a
		self.pitch += (tp - self.pitch) * a
		self.dip += (td - self.dip) * a
		-- mulut tetap di kail; badan memanjang ke belakang menjauhi pemain, berayun di sekitar kail
		cf = anchor * CFrame.new(0, self.dip, 0) * CFrame.Angles(self.pitch, self.yaw, 0)
			* CFrame.new(0, 0, L / 2) * HEAD_TO_NEG_Z * CFrame.Angles(self.roll, 0, 0)
			* CFrame.new(-self.center)
	end
	if anim then
		anim:step(dt)
		cf = cf * anim:geserAkar()
	end
	model:PivotTo(cf * self.B:Inverse())
end

local originalHook = FishView.hook
FishView.hook = function(name, at, surfaceY, mutation)
	local view = originalHook(name, at, surfaceY, mutation)
	if not view or not view.plain or not isPack[name] then return view end
	local model = view.model
	local B = bingkai(model)
	-- ukur di tempat netral dengan bingkai kanonik sejajar sumbu dunia (kepala +X, atas +Y)
	local pivot = model:GetPivot()
	local T0 = CFrame.new(0, 5000, 0)
	model:PivotTo(T0 * B:Inverse())
	local lo, hi = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			local h = d.Size / 2
			for _, sx in { -1, 1 } do
				for _, sy in { -1, 1 } do
					for _, sz in { -1, 1 } do
						local p = (d.CFrame * CFrame.new(h.X * sx, h.Y * sy, h.Z * sz)).Position
						lo = Vector3.new(math.min(lo.X, p.X), math.min(lo.Y, p.Y), math.min(lo.Z, p.Z))
						hi = Vector3.new(math.max(hi.X, p.X), math.max(hi.Y, p.Y), math.max(hi.Z, p.Z))
					end
				end
			end
		end
	end
	model:PivotTo(pivot)
	if lo.X == math.huge then return view end
	local size = hi - lo
	local center = (lo + hi) / 2 - T0.Position
	view.motion = setmetatable({
		opts = view.motion.opts, state = "Struggle", speed = 0,
		length = math.max(size.X, 0.5), center = center, B = B,
		phase = math.random() * 10, seed = math.random() * 100,
		yaw = 0, roll = 0, pitch = 0, dip = 0, t0 = os.clock(),
	}, Motion)
	-- ikan ber-rig: akar tetap terpaku, bagian lain bebas supaya Motor6D.Transform menggerakkannya
	local anim = FishAnimator and FishAnimator.create(model, name)
	if anim then
		local akar = FishAnimator.akar(model)
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = (d == akar)
				d.Massless = true
				d.CanCollide = false
			end
		end
		view.motion.anim = anim
	end
	return view
end
