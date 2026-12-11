-- Run: lune run tests/v26.luau (from this folder's parent).
local fs = require('@lune/fs')
local rb = require('@lune/roblox')
local luau = require('@lune/luau')
local root = '.'
assert(fs.isFile('src/ReplicatedStorage/LXFishSize.luau'), 'Run from the Map-Roblox-main folder')
local function run(source, env)
 return luau.load(source, {environment=env or {}, injectGlobals=true})()
end
local compiled = 0
local function scan(dir)
 for _, name in fs.readDir(dir) do
  local path = dir .. '/' .. name
  if fs.isDir(path) then scan(path)
  elseif string.sub(name,-5)=='.luau' then luau.load(fs.readFile(path)); compiled += 1 end
 end
end
scan(root .. '/src')
local lx = rb.deserializeModel(fs.readFile(root .. '/src/ReplicatedStorage/LX_Fishing.rbxm'))[1]
assert(lx, 'LX model missing')
for _,d in lx:GetDescendants() do
 if d:IsA('LuaSourceContainer') then luau.load(d.Source); compiled += 1 end
end
assert(lx.Internal.UI:FindFirstChild('CatchLog') == nil, 'Catch book must be removed')
local settings = run(lx.Settings.Source)
assert(settings.showMenu == false)
assert(settings.lure.enabled == false, 'Tap-to-attract must remain disabled')
local size = run(fs.readFile(root .. '/src/ReplicatedStorage/LXFishSize.luau'))
local expected = { Sardine={15,30}, Perch={18,45}, Clownfish={8,15}, Lionfish={20,38}, Swordfish={150,300}, GoldenArowana={45,90} }
for _,fish in settings.fish do
 local e = expected[fish.name]
 assert(e)
 assert(math.abs(size.centimeters(fish.name,fish.min,fish.min,fish.max)-e[1]) < 0.0001, fish.name .. ' minimum')
 assert(math.abs(size.centimeters(fish.name,fish.max,fish.min,fish.max)-e[2]) < 0.0001, fish.name .. ' maximum')
 local mid = size.studs(fish.name,(fish.min+fish.max)/2,fish.min,fish.max)
 assert(mid > e[1]/28 and mid < e[2]/28, fish.name .. ' weighted size')
end
assert(size.studs('ExternalSpecies',1,1,2) == nil, 'Unknown species retain authored model size')
-- Exercise the actual Studio migration and confirm unrelated tools survive.
local place = rb.Instance.new('DataModel')
local rs = rb.Instance.new('ReplicatedStorage'); rs.Parent = place
local starter = rb.Instance.new('StarterPack'); starter.Parent = place
local scripts = rb.Instance.new('ServerScriptService'); scripts.Parent = place
local legacy = rb.Instance.new('Script'); legacy.Name='Script_mancing'; legacy.Parent=scripts
local oldrod = rb.Instance.new('Tool'); oldrod.Name='Joran'; oldrod.Parent=starter
local wing = rb.Instance.new('Tool'); wing.Name='Sayap'; wing.Parent=starter
local lxrod = rb.Instance.new('Tool'); lxrod.Name='Joran'; lxrod:SetAttribute('LX_FishRod','Driftwood'); lxrod.Parent=starter
local oldremote = rb.Instance.new('RemoteEvent'); oldremote.Name='Mancing'; oldremote.Parent=rs
local wrapper = {
 GetService=function(_,name) if name=='RunService' then return {IsRunning=function() return false end} end return rs end,
 GetDescendants=function() return place:GetDescendants() end,
}
run(fs.readFile(root .. '/BERSIHKAN_STUDIO_LAMA.luau'), {game=wrapper})
assert(scripts:FindFirstChild('Script_mancing') == nil)
assert(rs:FindFirstChild('Mancing') == nil)
assert(oldrod.Parent == nil)
assert(wing.Parent == starter and lxrod.Parent == starter, 'Only legacy fishing assets may be removed')
-- Execute real LX input with mocks: touch press/release, equip/unequip, gamepad binding.
local function event()
 local handlers={}
 return {Connect=function(_,fn) table.insert(handlers,fn); return {} end,
 Fire=function(_,...) for _,fn in handlers do fn(...) end end}
end
local created={}
local inputService={TouchEnabled=true, InputEnded=event(), WindowFocusReleased=event()}
local binding=nil
local cas={BindAction=function(_,name,fn,touch) assert(touch == false); binding=fn end,
 SetTitle=function() end,UnbindAction=function() binding=nil end}
local env={
 game={GetService=function(_,name)
  if name=='ContextActionService' then return cas end
  if name=='UserInputService' then return inputService end
  return {LocalPlayer={WaitForChild=function() return {} end}}
 end},
 require=function() return {new=event} end,
 script={Parent={Signal={}}},
 Instance={new=function(class) local o={ClassName=class,InputBegan=event()}; table.insert(created,o); return o end},
 UDim2=rb.UDim2,UDim=rb.UDim,Vector2=rb.Vector2,Color3=rb.Color3,Enum=rb.Enum,
}
local input = run(lx.Internal.Input.Source,env)
local presses,releases=0,0
input.pressed:Connect(function() presses += 1 end)
input.released:Connect(function() releases += 1 end)
input.bind(true)
local button
for _,obj in created do if obj.ClassName=='TextButton' then button=obj end end
assert(button and button.Visible and binding)
local touch={UserInputType=rb.Enum.UserInputType.Touch}
button.InputBegan:Fire(touch); assert(input.holding and presses==1)
inputService.InputEnded:Fire(touch); assert(not input.holding and releases==1)
button.InputBegan:Fire(touch); input.bind(false)
assert(not input.holding and releases==2 and button.Visible==false and binding==nil)
input.bind(true); button.InputBegan:Fire(touch); inputService.WindowFocusReleased:Fire()
assert(not input.holding and releases==3)
print('PASS: compiled',compiled,'scripts; species sizing, legacy migration, LX-only input, no tap-to-attract and no book')
