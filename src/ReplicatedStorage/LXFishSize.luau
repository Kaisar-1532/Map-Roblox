-- Panjang realistis perkiraan tiap spesies, cm; 1 stud = 28 cm.
local Size = {}
local lengths = {
 Sardine = {15, 30}, Perch = {18, 45}, Clownfish = {8, 15},
 Lionfish = {20, 38}, Swordfish = {150, 300}, GoldenArowana = {45, 90},
 DeepSeaAnglerfish = {240, 390}, ReefClownfin = {180, 300},
 EmeraldBass = {190, 320}, RoyalLanternKoi = {200, 340},
 ArmoredPuffer = {170, 280}, CrystalPrismTrout = {210, 350},
 MagmaSawshark = {300, 520}, VoidLeviathan = {450, 760},
}
function Size.centimeters(name, weight, minWeight, maxWeight)
 local range = lengths[name]
 if not range then return nil end
 local lo, hi = math.max(0.001, minWeight), math.max(0.001, maxWeight)
 local w = math.clamp(weight, lo, hi)
 local a, b = lo ^ (1 / 3), hi ^ (1 / 3)
 local fraction = if b > a then (w ^ (1 / 3) - a) / (b - a) else 0.5
 return range[1] + (range[2] - range[1]) * fraction
end
function Size.studs(name, weight, minWeight, maxWeight)
 local cm = Size.centimeters(name, weight, minWeight, maxWeight)
 return if cm then cm / 28 else nil
end
return Size
