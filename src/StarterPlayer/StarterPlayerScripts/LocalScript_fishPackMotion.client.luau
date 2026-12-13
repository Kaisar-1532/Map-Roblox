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

local lx = RS:WaitForChild("LX_Fishing", 30)
local internal = lx and lx:WaitForChild("Internal", 30)
local fvModule = internal and internal:WaitForChild("FishView", 30)
if not fvModule then return end
local okFV, FishView = pcall(require, fvModule)
if not okFV or type(FishView) ~= "table" or FishView.__packPatched then return end
FishView.__packPatched = true

local HEAD_TO_NEG_Z = CFrame.Angles(0, math.pi / 2, 0) -- kepala +X -> -Z (ke arah pemain)

local Motion = {}
Motion.__index = Motion

function Motion:play(state, opts)
	self.state, self.opts = state, opts or {}
	self.t0 = os.clock()
end

function Motion:destroy() end

function Motion:step(model)
	local anchor = self.opts.anchor
	if not anchor then return end
	local t = os.clock() + self.phase
	local L = self.length
	-- ikan besar meronta lebih lambat dan lebih pelan
	local calm = math.clamp(1 / math.sqrt(math.max(L, 1) / 3), 0.35, 1)
	if self.state == "Flop" then
		local flip = math.sin(t * 13 * (0.6 + 0.4 * calm))
		local cf = CFrame.new(anchor.Position)
			* CFrame.Angles(0, math.sin(t * 5) * 0.5, math.sin(t * 9) * 0.35 * calm + 0.2)
			* CFrame.Angles(flip * 0.5, 0, 0)
		model:PivotTo(cf * CFrame.new(-self.center))
	elseif self.state == "Swim" then
		model:PivotTo(anchor * CFrame.new(0, 0, L / 2) * HEAD_TO_NEG_Z * CFrame.new(-self.center))
	else
		-- Struggle: mulut di kail; badan mengibas ke kiri-kanan, berguling, sesekali menyentak
		local jerk = math.max(0, math.sin(t * 0.9)) ^ 3
		local yaw = math.sin(t * 7 * calm + 1) * (0.25 + 0.35 * jerk)
		local roll = math.sin(t * 5.3 * calm) * (0.25 + 0.3 * jerk)
		local pitch = math.sin(t * 3.1 * calm) * 0.12
		local dip = -math.max(0, math.sin(t * 2.3)) * 0.15 * math.min(L, 6)
		model:PivotTo(
			anchor * CFrame.new(0, dip, 0) * CFrame.Angles(pitch, yaw, 0)
			* CFrame.new(0, 0, L / 2) * HEAD_TO_NEG_Z * CFrame.Angles(roll, 0, 0)
			* CFrame.new(-self.center)
		)
	end
end

local originalHook = FishView.hook
FishView.hook = function(name, at, surfaceY, mutation)
	local view = originalHook(name, at, surfaceY, mutation)
	if not view or not view.plain or not isPack[name] then return view end
	local model = view.model
	-- ukur ikan pada orientasi bawaan (kepala +X) di tempat netral
	local pivot = model:GetPivot()
	model:PivotTo(CFrame.new(0, 5000, 0))
	local cf, size = model:GetBoundingBox()
	local center = model:GetPivot():PointToObjectSpace(cf.Position)
	model:PivotTo(pivot)
	local self = setmetatable({
		opts = view.motion.opts, state = "Struggle", speed = 0,
		length = math.max(size.X, 0.5), center = center,
		phase = math.random() * 10, t0 = os.clock(),
	}, Motion)
	view.motion = self
	return view
end
