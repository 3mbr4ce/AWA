-- AWA: Azeroth Weighing & Assay
-- Catalog of WoW: Forever gathering materials (Mining + Herbalism).
-- Item IDs verified against Wowhead's Forever database (Dec 2026).
-- skill = "mining" or "herbalism" (used by the Tracking settings and the start-session reminder).

local _, AWA = ...
local L = AWA.L or setmetatable({}, { __index = function(_, k) return k end })

AWA.CATEGORIES = {
  { id = "ore", label = L["Ore"], skill = "mining", r = 0.96, g = 0.72, b = 0.24 },
  { id = "stone", label = L["Stone"], skill = "mining", r = 0.65, g = 0.72, b = 0.80 },
  { id = "gem", label = L["Gem"], skill = "mining", r = 0.38, g = 0.82, b = 0.96 },
  { id = "elemental", label = L["Elemental"], skill = "mining", r = 0.96, g = 0.48, b = 0.28 },
  { id = "herb", label = L["Herb"], skill = "herbalism", r = 0.45, g = 0.86, b = 0.42 },
}

AWA.ITEMS = {
  -- Ores (Classic + WoW: Forever)
  { name = "Copper Ore", itemId = 2770, category = "ore" },
  { name = "Tin Ore", itemId = 2771, category = "ore" },
  { name = "Silver Ore", itemId = 2775, category = "ore" },
  { name = "Iron Ore", itemId = 2772, category = "ore" },
  { name = "Gold Ore", itemId = 2776, category = "ore" },
  { name = "Mithril Ore", itemId = 3858, category = "ore" },
  { name = "Truesilver Ore", itemId = 7911, category = "ore" },
  { name = "Dark Iron Ore", itemId = 11370, category = "ore" },
  { name = "Thorium Ore", itemId = 10620, category = "ore" },
  { name = "Heavy Thorium Ore", itemId = 248815, category = "ore" }, -- Forever (Mount Hyjal)
  -- Forever "Scarce" mining materials (extra drop from veins)
  { name = "Pyrite", itemId = 249391, category = "ore" },       -- Copper/Tin/Silver(/Iron) veins
  { name = "Bauxite", itemId = 249425, category = "ore" },      -- Iron/Gold/Mithril veins
  { name = "Pitchblende", itemId = 249426, category = "ore" },  -- Truesilver/Dark Iron/Thorium veins
  -- NOTE: v1.1.0 listed "Legionite Ore". It does not exist in Forever (Legionite Bar is an
  -- Alchemy transmute), so it was removed. Old saved sessions keep their counts.

  -- Stones
  { name = "Rough Stone", itemId = 2835, category = "stone" },
  { name = "Coarse Stone", itemId = 2836, category = "stone" },
  { name = "Heavy Stone", itemId = 2838, category = "stone" },
  { name = "Solid Stone", itemId = 7912, category = "stone" },
  { name = "Dense Stone", itemId = 12365, category = "stone" },

  -- Raw Mining Gems & Shards
  { name = "Malachite", itemId = 774, category = "gem" },
  { name = "Tigerseye", itemId = 818, category = "gem" },
  { name = "Shadowgem", itemId = 1210, category = "gem" },
  { name = "Lesser Moonstone", itemId = 1705, category = "gem" },
  { name = "Moss Agate", itemId = 1206, category = "gem" },
  { name = "Jade", itemId = 1529, category = "gem" },
  { name = "Citrine", itemId = 3864, category = "gem" },
  { name = "Aquamarine", itemId = 7909, category = "gem" },
  { name = "Star Ruby", itemId = 7910, category = "gem" },
  { name = "Black Vitriol", itemId = 9262, category = "gem" },
  { name = "Black Diamond", itemId = 11754, category = "gem" },
  { name = "Large Opal", itemId = 12799, category = "gem" },
  { name = "Blue Sapphire", itemId = 12361, category = "gem" },
  { name = "Huge Emerald", itemId = 12364, category = "gem" },
  { name = "Azerothian Diamond", itemId = 12800, category = "gem" },
  { name = "Arcane Crystal", itemId = 12363, category = "gem" },
  { name = "Torbernite", itemId = 248820, category = "gem" },   -- Forever (Heavy Thorium Vein)
  { name = "Fel Crystal", itemId = 248819, category = "gem" },  -- Forever (Heavy Thorium Vein)
  { name = "Small Obsidian Shard", itemId = 22202, category = "gem" },
  { name = "Large Obsidian Shard", itemId = 22203, category = "gem" },

  -- Elementals & Raw Vein Drops
  { name = "Elemental Earth", itemId = 7067, category = "elemental" },
  { name = "Elemental Fire", itemId = 7068, category = "elemental" },
  { name = "Core of Earth", itemId = 7075, category = "elemental" },
  { name = "Heart of Fire", itemId = 7077, category = "elemental" },
  { name = "Blood of the Mountain", itemId = 11382, category = "elemental" },

  -- Herbs (all raw Classic-era herbalism herbs, in skill order)
  { name = "Peacebloom", itemId = 2447, category = "herb" },
  { name = "Silverleaf", itemId = 765, category = "herb" },
  { name = "Earthroot", itemId = 2449, category = "herb" },
  { name = "Mageroyal", itemId = 785, category = "herb" },
  { name = "Briarthorn", itemId = 2450, category = "herb" },
  { name = "Swiftthistle", itemId = 2452, category = "herb" },  -- proc from Mageroyal / Briarthorn
  { name = "Stranglekelp", itemId = 3820, category = "herb" },
  { name = "Bruiseweed", itemId = 2453, category = "herb" },
  { name = "Wild Steelbloom", itemId = 3355, category = "herb" },
  { name = "Grave Moss", itemId = 3369, category = "herb" },
  { name = "Kingsblood", itemId = 3356, category = "herb" },
  { name = "Liferoot", itemId = 3357, category = "herb" },
  { name = "Fadeleaf", itemId = 3818, category = "herb" },
  { name = "Goldthorn", itemId = 3821, category = "herb" },
  { name = "Khadgar's Whisker", itemId = 3358, category = "herb" },
  { name = "Wintersbite", itemId = 3819, category = "herb" },
  { name = "Firebloom", itemId = 4625, category = "herb" },
  { name = "Purple Lotus", itemId = 8831, category = "herb" },
  { name = "Wildvine", itemId = 8153, category = "herb" },      -- proc from Purple Lotus
  { name = "Arthas' Tears", itemId = 8836, category = "herb" },
  { name = "Sungrass", itemId = 8838, category = "herb" },
  { name = "Blindweed", itemId = 8839, category = "herb" },
  { name = "Ghost Mushroom", itemId = 8845, category = "herb" },
  { name = "Gromsblood", itemId = 8846, category = "herb" },
  { name = "Golden Sansam", itemId = 13464, category = "herb" },
  { name = "Dreamfoil", itemId = 13463, category = "herb" },
  { name = "Mountain Silversage", itemId = 13465, category = "herb" },
  { name = "Plaguebloom", itemId = 13466, category = "herb" },
  { name = "Icecap", itemId = 13467, category = "herb" },
  { name = "Black Lotus", itemId = 13468, category = "herb" },
  -- WoW: Forever herbs (Mount Hyjal) and Forever herbalism extras
  { name = "Marefoil", itemId = 248823, category = "herb" },
  { name = "Demonsage", itemId = 248821, category = "herb" },
  { name = "Death Lotus", itemId = 248822, category = "herb" },        -- Hyjal herbs with Lotus Claw glove enchant
  { name = "Frilled Lichen", itemId = 249399, category = "herb" },     -- Scarce, low-level herbs
  { name = "Rosecap", itemId = 249424, category = "herb" },            -- Scarce, mid-level herbs
  { name = "Stranglevine", itemId = 249274, category = "herb" },       -- Scarce, high-level herbs
  { name = "Commonplace Herb Seeds", itemId = 268415, category = "herb" },
  { name = "Uncommon Herb Seeds", itemId = 268416, category = "herb" },
  { name = "Unusual Herb Seeds", itemId = 268417, category = "herb" },
  { name = "Scarce Herb Seeds", itemId = 268418, category = "herb" },
}

AWA.CATALOG_BY_NAME = {}
AWA.CATALOG_BY_ID = {}
AWA.CATEGORY_META = {}

for _, cat in ipairs(AWA.CATEGORIES) do
  AWA.CATEGORY_META[cat.id] = cat
end

for idx, item in ipairs(AWA.ITEMS) do
  item.order = idx
  local meta = AWA.CATEGORY_META[item.category]
  item.skill = (meta and meta.skill) or "mining"
  AWA.CATALOG_BY_NAME[item.name] = item
  if item.itemId then
    AWA.CATALOG_BY_ID[item.itemId] = item
  end
end

-- ---------------------------------------------------------------------------
-- v2.0.0: market catalog (bars + Coal) and smelting recipes.
-- These are NOT loot-tracked (the Live Counter only shows AWA.ITEMS); they are
-- only scanned on the Auction House and used by the Smelting Calculator.
-- IDs verified against Wowhead Forever / Zephras (Dec 2026). Forever-only:
--   Azerothium Bar 249726 (Smelt Azerothium, Mining 275: 2 Pitchblende + 1 Coal)
--   Heavy Thorium Bar 251291 (Smelt Heavy Thorium, Mining 300, Molten Foundry)
-- Coal 3857: vendor buy price 5s (used as cost fallback).
-- ---------------------------------------------------------------------------
AWA.BARS = {
  { name = "Copper Bar", itemId = 2840, category = "bar" },
  { name = "Tin Bar", itemId = 3576, category = "bar" },
  { name = "Bronze Bar", itemId = 2841, category = "bar" },
  { name = "Silver Bar", itemId = 2842, category = "bar" },
  { name = "Iron Bar", itemId = 3575, category = "bar" },
  { name = "Gold Bar", itemId = 3577, category = "bar" },
  { name = "Steel Bar", itemId = 3859, category = "bar" },
  { name = "Mithril Bar", itemId = 3860, category = "bar" },
  { name = "Truesilver Bar", itemId = 6037, category = "bar" },
  { name = "Dark Iron Bar", itemId = 11371, category = "bar" },
  { name = "Thorium Bar", itemId = 12359, category = "bar" },
  { name = "Azerothium Bar", itemId = 249726, category = "bar" },
  { name = "Heavy Thorium Bar", itemId = 251291, category = "bar" },
  { name = "Coal", itemId = 3857, category = "reagent" },
}
AWA.COAL_ID = 3857
AWA.COAL_VENDOR_BUY = 500 -- 5 silver at trade goods / mining vendors

AWA.MARKET_CATEGORIES = {
  { id = "bar", label = L["Bar"], r = 0.86, g = 0.80, b = 0.62 },
  { id = "reagent", label = L["Reagent"], r = 0.70, g = 0.70, b = 0.70 },
}
for _, cat in ipairs(AWA.MARKET_CATEGORIES) do
  AWA.CATEGORY_META[cat.id] = cat
end

-- Every item the AH scan prices (gathering materials + bars + Coal), id-unique.
AWA.MARKET_ITEMS = {}
AWA.MARKET_BY_ID = {}
AWA.MARKET_BY_NAME = {}
do
  local function add(item)
    if item.itemId and not AWA.MARKET_BY_ID[item.itemId] then
      AWA.MARKET_ITEMS[#AWA.MARKET_ITEMS + 1] = item
      AWA.MARKET_BY_ID[item.itemId] = item
      AWA.MARKET_BY_NAME[item.name] = item
    end
  end
  for _, item in ipairs(AWA.ITEMS) do add(item) end
  for idx, item in ipairs(AWA.BARS) do
    item.order = 1000 + idx
    item.skill = "mining"
    add(item)
  end
end

-- Smelting recipes (Mining). skill = trainer skill needed. forge = toggle id
-- ("blackForge" / "moltenFoundry"). boost = settings key that raises the yield.
-- Legionite (Alchemy transmute) is intentionally NOT included.
AWA.RECIPES = {
  { id = "copper", output = "Copper Bar", inputs = { { "Copper Ore", 1 } }, yield = 1, skill = 1,
    boost = "copper2x", boostYield = 2 },
  { id = "tin", output = "Tin Bar", inputs = { { "Tin Ore", 1 } }, yield = 1, skill = 65 },
  { id = "bronze", output = "Bronze Bar", inputs = { { "Copper Bar", 1 }, { "Tin Bar", 1 } }, yield = 2, skill = 65,
    boost = "bronze3x", boostYield = 3 },
  { id = "silver", output = "Silver Bar", inputs = { { "Silver Ore", 1 } }, yield = 1, skill = 75 },
  { id = "iron", output = "Iron Bar", inputs = { { "Iron Ore", 1 } }, yield = 1, skill = 125 },
  { id = "gold", output = "Gold Bar", inputs = { { "Gold Ore", 1 } }, yield = 1, skill = 155 },
  { id = "steel", output = "Steel Bar", inputs = { { "Iron Bar", 1 }, { "Coal", 1 } }, yield = 1, skill = 165 },
  { id = "mithril", output = "Mithril Bar", inputs = { { "Mithril Ore", 1 } }, yield = 1, skill = 175 },
  { id = "truesilver", output = "Truesilver Bar", inputs = { { "Truesilver Ore", 1 } }, yield = 1, skill = 230 },
  { id = "darkiron", output = "Dark Iron Bar", inputs = { { "Dark Iron Ore", 8 } }, yield = 1, skill = 230,
    forge = "blackForge" },
  { id = "thorium", output = "Thorium Bar", inputs = { { "Thorium Ore", 1 } }, yield = 1, skill = 250 },
  { id = "azerothium", output = "Azerothium Bar", inputs = { { "Pitchblende", 2 }, { "Coal", 1 } }, yield = 1,
    skill = 275 },
  { id = "heavythorium", output = "Heavy Thorium Bar", inputs = { { "Heavy Thorium Ore", 1 } }, yield = 1,
    skill = 300, forge = "moltenFoundry" },
}
AWA.RECIPE_BY_ID = {}
for _, r in ipairs(AWA.RECIPES) do AWA.RECIPE_BY_ID[r.id] = r end
