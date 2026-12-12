-- Otomatis menghubungkan area air map ke dua kolam LX Fishing.
-- Part dapat diberi Attribute FishingPool="Laut" atau "Danau" secara manual
-- bila nama part tidak mengandung kata laut/sea atau danau/lake/pond.
local CollectionService = game:GetService("CollectionService")
local TAG = "LX_FishingZone"
local function configure(part)
    if not part:IsA("BasePart") then return end
    local pool = part:GetAttribute("FishingPool") or part:GetAttribute("Pool")
    local name = string.lower(part.Name)
    if pool ~= "Laut" and pool ~= "Danau" then
        if string.find(name, "danau", 1, true) or string.find(name, "lake", 1, true) or string.find(name, "pond", 1, true) then
            pool = "Danau"
        elseif string.find(name, "laut", 1, true) or string.find(name, "sea", 1, true) or string.find(name, "ocean", 1, true) then
            pool = "Laut"
        end
    end
    if pool == "Laut" or pool == "Danau" then
        part:SetAttribute("Pool", pool)
        if not CollectionService:HasTag(part, TAG) then CollectionService:AddTag(part, TAG) end
    end
end
for _, item in ipairs(workspace:GetDescendants()) do configure(item) end
workspace.DescendantAdded:Connect(function(item) task.defer(configure, item) end)
