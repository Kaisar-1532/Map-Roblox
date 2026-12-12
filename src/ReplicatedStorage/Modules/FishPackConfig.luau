-- Place in ReplicatedStorage/Modules/FishPackConfig.luau
-- Import the .glb or .obj files from your exported Fish Pack into Workspace/Assets/Fish

export type FishDefinition = {
  DisplayName: string,
  AssetName: string,
  MeshFile: string,
  Rarity: "Common" | "Uncommon" | "Rare" | "Epic" | "Legendary" | "Mythic" | "Secret" | "Monsters",
  Biome: string,
  WeightRangeKg: NumberRange,
  BaseValue: number,
  CatchDifficulty: number,
  HookWindowSec: number,
  HasBioluminescentLure: boolean,
  PrimaryColor: Color3,
  GlowColor: Color3,
}

local FishPackConfig: { [string]: FishDefinition } = {
  ["deep-sea-angler"] = {
    DisplayName = "Deep Sea Anglerfish",
    AssetName = "Fish_DeepSeaAnglerfish",
    MeshFile = "Fish_DeepSeaAnglerfish.glb",
    Rarity = "Monsters",
    Biome = "Abyssal Trench",
    WeightRangeKg = NumberRange.new(45, 140),
    BaseValue = 2400,
    CatchDifficulty = 9,
    HookWindowSec = 1.4,
    HasBioluminescentLure = true,
    PrimaryColor = Color3.fromRGB(48, 0, 18),
    GlowColor = Color3.fromRGB(125, 0, 90),
  },
  ["reef-clownfin"] = {
    DisplayName = "Reef Clownfin",
    AssetName = "Fish_ReefClownfin",
    MeshFile = "Fish_ReefClownfin.glb",
    Rarity = "Monsters",
    Biome = "Shallow Reef",
    WeightRangeKg = NumberRange.new(0.4, 2.2),
    BaseValue = 25,
    CatchDifficulty = 1,
    HookWindowSec = 3.4,
    HasBioluminescentLure = false,
    PrimaryColor = Color3.fromRGB(48, 0, 18),
    GlowColor = Color3.fromRGB(125, 0, 90),
  },
  ["emerald-bass"] = {
    DisplayName = "Emerald River Bass",
    AssetName = "Fish_EmeraldBass",
    MeshFile = "Fish_EmeraldBass.glb",
    Rarity = "Monsters",
    Biome = "Freshwater Lake",
    WeightRangeKg = NumberRange.new(1.2, 6.5),
    BaseValue = 55,
    CatchDifficulty = 2,
    HookWindowSec = 3,
    HasBioluminescentLure = false,
    PrimaryColor = Color3.fromRGB(48, 0, 18),
    GlowColor = Color3.fromRGB(125, 0, 90),
  },
  ["neon-koi"] = {
    DisplayName = "Royal Lantern Koi",
    AssetName = "Fish_RoyalLanternKoi",
    MeshFile = "Fish_RoyalLanternKoi.glb",
    Rarity = "Monsters",
    Biome = "Bamboo Pond",
    WeightRangeKg = NumberRange.new(2, 9.8),
    BaseValue = 140,
    CatchDifficulty = 3,
    HookWindowSec = 2.6,
    HasBioluminescentLure = false,
    PrimaryColor = Color3.fromRGB(48, 0, 18),
    GlowColor = Color3.fromRGB(125, 0, 90),
  },
  ["spiked-puffer"] = {
    DisplayName = "Armored Puffer",
    AssetName = "Fish_ArmoredPuffer",
    MeshFile = "Fish_ArmoredPuffer.glb",
    Rarity = "Monsters",
    Biome = "Coral Lagoon",
    WeightRangeKg = NumberRange.new(3.1, 11.4),
    BaseValue = 340,
    CatchDifficulty = 5,
    HookWindowSec = 2.2,
    HasBioluminescentLure = false,
    PrimaryColor = Color3.fromRGB(48, 0, 18),
    GlowColor = Color3.fromRGB(125, 0, 90),
  },
  ["crystal-trout"] = {
    DisplayName = "Crystal Prism Trout",
    AssetName = "Fish_CrystalPrismTrout",
    MeshFile = "Fish_CrystalPrismTrout.glb",
    Rarity = "Monsters",
    Biome = "Moonlight Cove",
    WeightRangeKg = NumberRange.new(5.5, 19),
    BaseValue = 720,
    CatchDifficulty = 7,
    HookWindowSec = 1.8,
    HasBioluminescentLure = true,
    PrimaryColor = Color3.fromRGB(48, 0, 18),
    GlowColor = Color3.fromRGB(125, 0, 90),
  },
  ["magma-sawshark"] = {
    DisplayName = "Magma Sawshark",
    AssetName = "Fish_MagmaSawshark",
    MeshFile = "Fish_MagmaSawshark.glb",
    Rarity = "Monsters",
    Biome = "Volcanic Vent",
    WeightRangeKg = NumberRange.new(28, 95),
    BaseValue = 1450,
    CatchDifficulty = 8,
    HookWindowSec = 1.5,
    HasBioluminescentLure = false,
    PrimaryColor = Color3.fromRGB(48, 0, 18),
    GlowColor = Color3.fromRGB(125, 0, 90),
  },
  ["void-leviathan-eel"] = {
    DisplayName = "Void Leviathan",
    AssetName = "Fish_VoidLeviathan",
    MeshFile = "Fish_VoidLeviathan.glb",
    Rarity = "Monsters",
    Biome = "Abyssal Trench",
    WeightRangeKg = NumberRange.new(60, 210),
    BaseValue = 3200,
    CatchDifficulty = 10,
    HookWindowSec = 1.2,
    HasBioluminescentLure = true,
    PrimaryColor = Color3.fromRGB(48, 0, 18),
    GlowColor = Color3.fromRGB(125, 0, 90),
  },
}

function FishPackConfig.GetByBiome(biomeName: string): { FishDefinition }
  local results = {}
  for _, def in pairs(FishPackConfig) do
    if type(def) == "table" and def.Biome == biomeName then
      table.insert(results, def)
    end
  end
  return results
end

return FishPackConfig
