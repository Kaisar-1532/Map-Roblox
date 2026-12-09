local TOOL = script.Parent

local CURRENT_ROCKET = nil
local GUIDING = false

function getPC()
	local char = TOOL.Parent
	local player = game.Players:GetPlayerFromCharacter(char)

	return player, char
end

function getCamera()
	return game.Workspace.CurrentCamera
end

function createRocket()
	local part = Instance.new("Part")
	part.TopSurface = "Smooth"
	part.BottomSurface = "Smooth"
	part.Size = Vector3.new(1, 1, 4)
	part.BrickColor = BrickColor.new("Really red")
	mes = script.Parent.Rocket:clone()
	mes.Parent = part
	fir = Instance.new("Fire")
	fir.Heat = 10
	fir.Size = 3
	fir.Parent = part
	
	

	return part
end

function detonateRocket(rocket)
	local e = Instance.new("Explosion")
	e.BlastRadius = 50
	e.Position = rocket.Position

	rocket:remove()

	e.Parent = game.Workspace

	local player, char = getPC()
	local humanoid = char.Humanoid

	setCam(humanoid, "Custom")

	GUIDING = false
	CURRENT_ROCKET = nil
end

function fireRocket(mouse)
	local player, char = getPC()
	local head = char.Head

	local start = head.Position
	local target = mouse.hit.p
	local vector = (target - start).unit
	local spawn = start + (vector * 8)

	local rocket = createRocket()
	rocket.Position = spawn

	local bv = Instance.new("BodyVelocity")
	bv.velocity = vector * 250
	bv.Parent = rocket

	local bg = Instance.new("BodyGyro")
	bg.maxTorque = Vector3.new(5e3, 5e3, 5e3)
	bg.cframe = CFrame.new(start, target)
	bg.Parent = rocket

	rocket.Parent = game.Workspace

	setCam(rocket, "Track")

	GUIDING = true
	CURRENT_ROCKET = rocket
end

function guideRocket(rocket, mouse)
	local rocketPos = rocket.Position
	local target = mouse.hit.p

	local bodyGyro = rocket.BodyGyro
	bodyGyro.cframe = CFrame.new(rocketPos, target)

	local bodyVelo = rocket.BodyVelocity
	bodyVelo.velocity = bodyGyro.cframe.lookVector * 175
end

function setCam(object, type)
	local cam = getCamera()
	cam.CameraSubject = object
	cam.CameraType = type
end

function onButton1Down(mouse)
	if GUIDING then
		detonateRocket(CURRENT_ROCKET)
	else
		fireRocket(mouse)
	end
end

function onMouseMove(mouse)
	if GUIDING then
		guideRocket(CURRENT_ROCKET, mouse)
	end
end

function onEquipped(mouse)
	mouse.Button1Down:connect(function() onButton1Down(mouse) end)
	mouse.Move:connect(function() onMouseMove(mouse) end)
end

TOOL.Equipped:connect(onEquipped)

