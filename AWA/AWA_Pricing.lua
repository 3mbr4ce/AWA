-- AWA: Azeroth Weighing & Assay - v2.0.0 pricing engine, AH scanner and price history.
--
-- Pure logic (no frames). AWA.lua and AWA_Market.lua build the UI on top of this.
--
-- AH scan (only on button click, AH window open):
--   C_AuctionHouse.SearchForItemKeys(itemKeys, sorts) in batches of up to 100 item keys,
--   results from AUCTION_HOUSE_BROWSE_RESULTS_UPDATED / _ADDED via GetBrowseResults()
--   (BrowseResultInfo.minPrice = lowest unit buyout). Respects IsThrottledMessageSystemReady()
--   and keeps at least 60 s between scans.
-- Prices: last scanned AH price -> fallback vendor sell price (marked) -> "Need AH Scan".
-- Coal (cost): last scanned AH price -> fallback vendor buy price (5s).
local _, AWA = ...
local L = AWA.L or setmetatable({}, { __index = function(_, k) return k end })

local P = {}
AWA.Pricing = P

P.AH_CUT = 0.05
P.BATCH_SIZE = 100
P.MIN_SCAN_GAP = 60      -- seconds between two scans
P.BATCH_TIMEOUT = 12     -- seconds to wait for a batch answer
P.AUTO_SCAN_DELAY = 2    -- v3.0.0: seconds after AUCTION_HOUSE_SHOW before the auto-scan
P.MINING_SKILL_LINE = 186

P.SETTINGS_DEFAULTS = {
  ahCut = true,              -- subtract the 5% AH cut from AH sell prices
  copper2x = false,          -- Forever boost: Smelt Copper gives 2 bars
  bronze3x = false,          -- Forever boost: Smelt Bronze gives 3 bars
  blackForge = true,         -- Dark Iron needs the Black Forge (BRD)
  moltenFoundry = true,      -- Heavy Thorium needs a Molten Foundry
  vendorHighlight = true,    -- mark values that only come from the vendor price
  miningSkillOverride = 0,   -- 0 = read from the character
  historyDays = 60,          -- price history retention
  historyMaxPoints = 200,    -- max stored scans per item
  autoScanAH = true,         -- v3.0.0: scan AH prices by itself when the Auction House opens
}

-- Hooks set by AWA.lua (defaults keep this file testable on its own).
P.getSettings = function()
  local db = _G.AWASavedSessionsDB
  return (type(db) == "table" and type(db.settings) == "table") and db.settings or P.SETTINGS_DEFAULTS
end
P.displayName = function(name) return name end
P.say = function(msg)
  if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
    DEFAULT_CHAT_FRAME:AddMessage("|cffffd100AWA:|r " .. tostring(msg))
  end
end
P.onChange = function() end   -- called after scan progress / finish

local function now() return (time and time()) or os.time() end

local function setting(key)
  local st = P.getSettings() or {}
  local v = st[key]
  if v == nil then v = P.SETTINGS_DEFAULTS[key] end
  return v
end

-------------------------------------------------------------------------------
-- Money
-------------------------------------------------------------------------------
-- every coin has its own colour, number and letter: gold, silver, copper (bronze). The colour codes never
-- nest, so do not wrap the result in another colour; a sign or star beside it can have one.
local COIN = { g = "|cffffd700", s = "|cffc7c7cf", c = "|cffe08a4f" }
local function coin(n, unit) return COIN[unit] .. n .. unit .. "|r" end

function P.formatMoney(copper)
  if copper == nil then return "-" end
  local neg = copper < 0
  local c = math.floor(math.abs(copper) + 0.5)
  local g = math.floor(c / 10000)
  local s = math.floor((c % 10000) / 100)
  c = c % 100
  local parts = {}
  if g > 0 then parts[#parts + 1] = coin(g, "g") end
  if s > 0 or (g > 0 and c > 0) then parts[#parts + 1] = coin(s, "s") end
  if c > 0 or #parts == 0 then parts[#parts + 1] = coin(c, "c") end
  return (neg and "-" or "") .. table.concat(parts, " ")
end

-------------------------------------------------------------------------------
-- Market storage (per realm + faction)
-------------------------------------------------------------------------------
function P.getRealmKey()
  local realm = (GetRealmName and GetRealmName()) or "?"
  local faction = (UnitFactionGroup and UnitFactionGroup("player")) or "?"
  return tostring(realm) .. "-" .. tostring(faction)
end

function P.getStore()
  if type(_G.AWASavedSessionsDB) ~= "table" then _G.AWASavedSessionsDB = {} end
  local db = _G.AWASavedSessionsDB
  if type(db.market) ~= "table" then db.market = {} end
  local key = P.getRealmKey()
  local store = db.market[key]
  if type(store) ~= "table" then
    store = {}
    db.market[key] = store
  end
  if type(store.prices) ~= "table" then store.prices = {} end
  if type(store.history) ~= "table" then store.history = {} end
  return store
end

function P.hasAnyScan()
  local store = P.getStore()
  return next(store.prices) ~= nil
end

function P.getLastScanAt()
  return P.getStore().lastScanAt
end

function P.prune(store)
  store = store or P.getStore()
  local days = tonumber(setting("historyDays")) or 60
  local maxPts = tonumber(setting("historyMaxPoints")) or 200
  local cutoff = now() - days * 86400
  for id, list in pairs(store.history) do
    if type(list) ~= "table" then
      store.history[id] = nil
    else
      local kept = {}
      for _, pt in ipairs(list) do
        if type(pt) == "table" and (pt.t or 0) >= cutoff then kept[#kept + 1] = pt end
      end
      while #kept > maxPts do table.remove(kept, 1) end
      if #kept == 0 then store.history[id] = nil else store.history[id] = kept end
    end
  end
end

-- Records one scanned price (called by the scanner; also used by tests).
function P.recordPrice(itemId, minPrice, quantity, at, skipPrune)
  if not itemId or not minPrice or minPrice <= 0 then return end
  local store = P.getStore()
  at = at or now()
  store.prices[itemId] = { p = math.floor(minPrice), q = quantity or 0, t = at }
  local list = store.history[itemId]
  if type(list) ~= "table" then
    list = {}
    store.history[itemId] = list
  end
  list[#list + 1] = { t = at, p = math.floor(minPrice), q = quantity or 0 }
  if not skipPrune then P.prune(store) end
end

-------------------------------------------------------------------------------
-- Prices
-------------------------------------------------------------------------------
function P.vendorSellPrice(itemId)
  if not itemId then return nil end
  local sell
  if C_Item and C_Item.GetItemInfo then
    local ok, r = pcall(function() return select(11, C_Item.GetItemInfo(itemId)) end)
    if ok then sell = r end
  end
  if sell == nil and GetItemInfo then
    local ok, r = pcall(function() return select(11, GetItemInfo(itemId)) end)
    if ok then sell = r end
  end
  sell = tonumber(sell)
  if sell and sell > 0 then return sell end
  return nil
end

-- Gross AH price (lowest unit buyout of the last scan) and its scan time.
function P.getAhPrice(itemId)
  local e = itemId and P.getStore().prices[itemId]
  if type(e) == "table" and (e.p or 0) > 0 then return e.p, e.t, e.q end
  return nil
end

-- What you get for ONE unit when selling: net (after AH cut), source ("ah"|"vendor"|nil), gross.
function P.unitSell(name, opts)
  local item = AWA.MARKET_BY_NAME[name]
  if not item then return nil, nil end
  opts = opts or P.getOptions()
  local ah = P.getAhPrice(item.itemId)
  if ah then
    local net = opts.ahCut and math.floor(ah * (1 - P.AH_CUT)) or ah
    return net, "ah", ah
  end
  local vendor = P.vendorSellPrice(item.itemId)
  if vendor then return vendor, "vendor", vendor end
  return nil, nil
end

-- What ONE unit costs when you need it as a reagent (Coal): AH price, else vendor buy price.
function P.unitCost(name)
  local item = AWA.MARKET_BY_NAME[name]
  if not item then return nil, nil end
  local ah = P.getAhPrice(item.itemId)
  if ah then return ah, "ah" end
  if item.itemId == AWA.COAL_ID then return AWA.COAL_VENDOR_BUY, "vendor" end
  return nil, nil
end

-------------------------------------------------------------------------------
-- Mining skill
-------------------------------------------------------------------------------
local MINING_NAMES = { ["Mining"] = true, ["Bergbau"] = true }

function P.detectMiningSkill()
  if GetProfessions and GetProfessionInfo then
    local ok, p1, p2 = pcall(GetProfessions)
    if ok then
      local found = false
      for _, idx in ipairs({ p1, p2 }) do
        if idx then
          local ok2, _, _, rank, _, _, _, skillLine = pcall(GetProfessionInfo, idx)
          if ok2 and skillLine == P.MINING_SKILL_LINE then return tonumber(rank) or 0, "ok" end
          found = true
        end
      end
      if found or (p1 == nil and p2 == nil and not GetNumSkillLines) then return 0, "none" end
    end
  end
  if GetNumSkillLines and GetSkillLineInfo then
    local localized
    if C_Spell and C_Spell.GetSpellName then
      local ok, n = pcall(C_Spell.GetSpellName, 2575)
      if ok then localized = n end
    elseif GetSpellInfo then
      local ok, n = pcall(GetSpellInfo, 2575)
      if ok then localized = n end
    end
    local okN, n = pcall(GetNumSkillLines)
    if okN and type(n) == "number" and n > 0 then
      for i = 1, n do
        local ok, name, isHeader, _, rank = pcall(GetSkillLineInfo, i)
        if ok and not isHeader and name and (MINING_NAMES[name] or name == localized) then
          return tonumber(rank) or 0, "ok"
        end
      end
      return 0, "none"
    end
  end
  return nil, "unknown"
end

-- skill (number or nil = unknown -> all recipes), state ("override"|"ok"|"none"|"unknown")
function P.getMiningSkill()
  local override = tonumber(setting("miningSkillOverride")) or 0
  if override > 0 then return override, "override" end
  return P.detectMiningSkill()
end

function P.getOptions()
  local skill, skillState = P.getMiningSkill()
  return {
    ahCut = setting("ahCut") ~= false,
    copper2x = setting("copper2x") == true,
    bronze3x = setting("bronze3x") == true,
    blackForge = setting("blackForge") ~= false,
    moltenFoundry = setting("moltenFoundry") ~= false,
    skill = skill,
    skillState = skillState,
  }
end

-------------------------------------------------------------------------------
-- Recipes
-------------------------------------------------------------------------------
-- allowed, reasonText
function P.recipeAllowed(r, opts)
  if r.forge and opts[r.forge] == false then
    if r.forge == "blackForge" then return false, L["Black Forge is off"] end
    return false, L["Molten Foundry is off"]
  end
  if opts.skill ~= nil and opts.skill < r.skill then
    return false, string.format(L["Needs Mining %d"], r.skill)
  end
  return true
end

function P.recipeYield(r, opts)
  if r.boost and opts[r.boost] then return r.boostYield, true end
  return r.yield, false
end

-- Recipes whose FIRST input is `name` and whose other inputs are only Coal.
local function simpleRecipesFor(name)
  local out = {}
  for _, r in ipairs(AWA.RECIPES) do
    if r.inputs[1][1] == name then
      local ok = true
      for i = 2, #r.inputs do
        if r.inputs[i][1] ~= "Coal" then ok = false end
      end
      if ok then out[#out + 1] = r end
    end
  end
  return out
end

local function coalPer(r)
  local n = 0
  for i = 2, #r.inputs do
    if r.inputs[i][1] == "Coal" then n = n + r.inputs[i][2] end
  end
  return n
end

-- Best way to turn `count` units of `name` into money: sell, or smelt further (chains like
-- Iron Bar -> Steel Bar). Returns { total, chain = {names}, coal, coalCost, vendor, missing }.
local function bestValue(name, count, opts, depth)
  depth = depth or 0
  local unit, src = P.unitSell(name, opts)
  local best = nil
  if unit then
    best = { total = unit * count, chain = {}, coal = 0, coalCost = 0, vendor = (src == "vendor"),
      sellName = name }
  end
  if depth < 3 and count > 0 then
    for _, r in ipairs(simpleRecipesFor(name)) do
      if P.recipeAllowed(r, opts) then
        local n = r.inputs[1][2]
        local crafts = math.floor(count / n)
        if crafts > 0 then
          local y = P.recipeYield(r, opts)
          local sub = bestValue(r.output, crafts * y, opts, depth + 1)
          if sub then
            local coal = crafts * coalPer(r)
            local coalUnit = coal > 0 and (P.unitCost("Coal") or 0) or 0
            local leftover = count - crafts * n
            local leftoverValue = (leftover > 0 and unit) and unit * leftover or 0
            local total = sub.total - coal * coalUnit + leftoverValue
            if (not best) or total > best.total then
              local chain = { r.output }
              for _, c in ipairs(sub.chain) do chain[#chain + 1] = c end
              best = {
                total = total, chain = chain, coal = coal + sub.coal,
                coalCost = coal * coalUnit + sub.coalCost,
                vendor = sub.vendor or (leftover > 0 and src == "vendor"),
                sellName = sub.sellName, crafts = crafts, leftover = leftover,
              }
            end
          end
        end
      end
    end
  end
  return best
end
P._bestValue = bestValue

local function chainText(chain)
  local parts = {}
  for _, n in ipairs(chain) do parts[#parts + 1] = P.displayName(n) end
  return table.concat(parts, " > ")
end

local function evalItem(name, qty, opts, category)
  local unit, src = P.unitSell(name, opts)
  local row = {
    name = name, qty = qty, category = category,
    rawUnit = unit, rawSource = src,
    raw = unit and unit * qty or nil,
    coal = 0, coalCost = 0,
  }
  local best = bestValue(name, qty, opts)
  if not best then
    row.action = "need"
    row.best = nil
    row.text = L["No price yet"]
    row.vendor = false
    return row
  end
  row.best = best.total
  row.coal = best.coal
  row.coalCost = best.coalCost
  if #best.chain > 0 then
    row.action = "smelt"
    row.chain = best.chain
    row.text = string.format(L["Smelt into %s"], chainText(best.chain))
    if best.coal > 0 then
      row.text = row.text .. " " .. string.format(L["(%d Coal)"], best.coal)
    end
    if (best.leftover or 0) > 0 then
      row.text = row.text .. ", " .. string.format(L["sell %d left over raw"], best.leftover)
    end
  else
    row.action = "raw"
    row.text = L["Sell raw"]
  end
  row.vendor = best.vendor or (src == "vendor" and row.action == "raw")
  row.uplift = (row.raw and row.best) and (row.best - row.raw) or nil
  return row
end

-- counts: { [catalogName] = qty }. Returns { rows, totalRaw, totalBest, uplift, coal, coalCost,
-- vendorUsed, missing, noScan, opts }.
function P.evaluateCounts(counts, opts)
  opts = opts or P.getOptions()
  local rows = {}
  local remaining = {}
  for name, qty in pairs(counts or {}) do
    if type(qty) == "number" and qty > 0 then remaining[name] = qty end
  end

  -- Bronze: Copper Bar + Tin Bar -> 2 (3 with boost) Bronze Bar, joint use of both ores.
  local bronze = AWA.RECIPE_BY_ID.bronze
  local rc, rt = AWA.RECIPE_BY_ID.copper, AWA.RECIPE_BY_ID.tin
  local qc, qt = remaining["Copper Ore"] or 0, remaining["Tin Ore"] or 0
  if qc > 0 and qt > 0 and P.recipeAllowed(bronze, opts) and P.recipeAllowed(rc, opts)
    and P.recipeAllowed(rt, opts) then
    local bronzeUnit, bronzeSrc = P.unitSell("Bronze Bar", opts)
    if bronzeUnit then
      local yc = P.recipeYield(rc, opts)
      local yb = P.recipeYield(bronze, opts)
      local rowC = evalItem("Copper Ore", qc, opts)
      local rowT = evalItem("Tin Ore", qt, opts)
      local perCopperBar = (rowC.best or 0) / qc / yc
      local perTinOre = (rowT.best or 0) / qt
      local perCraft = yb * bronzeUnit
      if perCraft > perCopperBar + perTinOre then
        local crafts = math.min(qc * yc, qt)
        local copperUsed = math.ceil(crafts / yc)
        local extraCopperBars = copperUsed * yc - crafts
        local copperBarUnit, copperBarSrc = P.unitSell("Copper Bar", opts)
        local value = crafts * perCraft + extraCopperBars * (copperBarUnit or 0)
        local rawC = P.unitSell("Copper Ore", opts)
        local rawT = P.unitSell("Tin Ore", opts)
        local raw = nil
        if rawC or rawT then raw = (rawC or 0) * copperUsed + (rawT or 0) * crafts end
        local text = string.format(L["Smelt %d Copper Ore + %d Tin Ore into %d %s"], copperUsed, crafts,
          crafts * yb, P.displayName("Bronze Bar"))
        if extraCopperBars > 0 then
          text = text .. ", " .. string.format(L["sell %d %s"], extraCopperBars, P.displayName("Copper Bar"))
        end
        rows[#rows + 1] = {
          name = "Bronze Bar", combo = true, qty = copperUsed + crafts, category = "bar",
          raw = raw, best = value, action = "smelt", text = text, coal = 0, coalCost = 0,
          chain = { "Copper Bar", "Bronze Bar" },
          vendor = (bronzeSrc == "vendor") or (extraCopperBars > 0 and copperBarSrc == "vendor"),
          uplift = raw and (value - raw) or nil,
          copperUsed = copperUsed, tinUsed = crafts, bronzeBars = crafts * yb,
        }
        remaining["Copper Ore"] = qc - copperUsed
        remaining["Tin Ore"] = qt - crafts
      end
    end
  end

  for name, qty in pairs(remaining) do
    if qty > 0 then
      local item = AWA.MARKET_BY_NAME[name] or AWA.CATALOG_BY_NAME[name]
      rows[#rows + 1] = evalItem(name, qty, opts, item and item.category)
    end
  end

  local res = { rows = rows, totalRaw = 0, totalBest = 0, coal = 0, coalCost = 0, vendorUsed = false,
    missing = 0, opts = opts, noScan = not P.hasAnyScan() }
  for _, row in ipairs(rows) do
    res.totalRaw = res.totalRaw + (row.raw or 0)
    res.totalBest = res.totalBest + (row.best or 0)
    res.coal = res.coal + (row.coal or 0)
    res.coalCost = res.coalCost + (row.coalCost or 0)
    if row.vendor then res.vendorUsed = true end
    if row.action == "need" then res.missing = res.missing + 1 end
  end
  res.uplift = res.totalBest - res.totalRaw
  table.sort(rows, function(a, b)
    local va, vb = a.best or -1, b.best or -1
    if va ~= vb then return va > vb end
    return a.name < b.name
  end)
  return res
end

-- Saved/History record ({ items = { {name, count}, ... } }) -> counts table.
function P.countsFromRecord(rec)
  local counts = {}
  if type(rec) == "table" and type(rec.items) == "table" then
    for _, it in ipairs(rec.items) do
      if it.name and (it.count or 0) > 0 then
        counts[it.name] = (counts[it.name] or 0) + it.count
      end
    end
  end
  return counts
end

-- Per-recipe overview (like the dashboard matrix): one row per recipe.
function P.recipeTable(opts)
  opts = opts or P.getOptions()
  local out = {}
  for _, r in ipairs(AWA.RECIPES) do
    local allowed, reason = P.recipeAllowed(r, opts)
    local y, boosted = P.recipeYield(r, opts)
    local cost, missing, vendor = 0, false, false
    for _, inp in ipairs(r.inputs) do
      local unit, src
      if inp[1] == "Coal" then
        unit, src = P.unitCost("Coal")
      else
        unit, src = P.unitSell(inp[1], opts)
      end
      if not unit then missing = true else cost = cost + unit * inp[2] end
      if src == "vendor" then vendor = true end
    end
    local outUnit, outSrc = P.unitSell(r.output, opts)
    if outSrc == "vendor" then vendor = true end
    local value = outUnit and outUnit * y or nil
    local profit = (value and not missing) and (value - cost) or nil
    local verdict
    if not allowed then verdict = "locked"
    elseif profit == nil then verdict = "need"
    elseif profit > 0 then verdict = "smelt"
    else verdict = "raw" end
    out[#out + 1] = { recipe = r, allowed = allowed, reason = reason, yield = y, boosted = boosted,
      cost = (not missing) and cost or nil, value = value, profit = profit, verdict = verdict, vendor = vendor }
  end
  return out
end

-------------------------------------------------------------------------------
-- Trends
-------------------------------------------------------------------------------
function P.getHistory(itemId, rangeDays)
  local list = P.getStore().history[itemId]
  local out = {}
  if type(list) ~= "table" then return out end
  local cutoff = rangeDays and (now() - rangeDays * 86400) or nil
  for _, pt in ipairs(list) do
    if type(pt) == "table" and pt.t and pt.p and (not cutoff or pt.t >= cutoff) then
      out[#out + 1] = pt
    end
  end
  -- always oldest first, so a chart can only run from left to right
  local pos = {}
  for i, pt in ipairs(out) do pos[pt] = i end
  table.sort(out, function(a, b)
    if a.t ~= b.t then return a.t < b.t end
    return pos[a] < pos[b]
  end)
  return out
end

-- Where a price stands between the lowest (0), the average (0.5) and the highest (1) scan.
function P.priceLevel(p, mn, avg, mx)
  if not (p and mn and avg and mx) or mx <= mn then return 0.5 end
  local v
  if p <= avg then
    v = avg > mn and 0.5 * (p - mn) / (avg - mn) or 0.5
  else
    v = mx > avg and 0.5 + 0.5 * (p - avg) / (mx - avg) or 0.5
  end
  return math.max(0, math.min(1, v))
end

-- Traffic light with every hue in between: 0 = red, 0.5 = orange-yellow, 1 = green.
-- Slightly muted (saturation 0.62, value 0.88) so a full column of them stays calm.
function P.levelColor(level)
  local h = 118 * math.max(0, math.min(1, level or 0.5)) / 60
  local v, sat = 0.88, 0.62
  local c = v * sat
  local x = c * (1 - math.abs(h % 2 - 1))
  local m = v - c
  if h < 1 then return c + m, x + m, m end
  return x + m, c + m, m
end

-- Average curve for the Trends chart. `xy` = { { x, y }, ... } in pixels, oldest first.
-- 1. scans closer than `minGap` pixels become one knot (their average)
-- 2. every knot is averaged with its neighbours (1-2-1)
-- 3. a monotone cubic runs through the knots, sampled every `step` pixels
-- x only ever grows and the curve never overshoots its knots, so it cannot run back or loop.
function P.averageCurve(xy, step, minGap)
  step, minGap = step or 6, minGap or 10
  local kx, ky, kn = {}, {}, {}
  for _, q in ipairs(xy) do
    local n = #kx
    if n > 0 and q[1] - kx[n] < minGap then
      kn[n] = kn[n] + 1
      ky[n] = ky[n] + (q[2] - ky[n]) / kn[n]
    else
      kx[n + 1], ky[n + 1], kn[n + 1] = q[1], q[2], 1
    end
  end
  local n = #kx
  if n < 2 then return {} end
  -- the curve reaches the newest scan even when that one was merged into the last knot
  kx[n] = math.max(kx[n], xy[#xy][1])
  local y = {}
  for i = 1, n do
    local a, b = ky[i - 1], ky[i + 1]
    if a and b then y[i] = (a + 2 * ky[i] + b) / 4
    else y[i] = (3 * ky[i] + (a or b)) / 4 end
  end
  local d, m = {}, {}
  for i = 1, n - 1 do d[i] = (y[i + 1] - y[i]) / (kx[i + 1] - kx[i]) end
  m[1], m[n] = d[1], d[n - 1]
  for i = 2, n - 1 do
    if d[i - 1] * d[i] <= 0 then m[i] = 0
    else m[i] = 2 * d[i - 1] * d[i] / (d[i - 1] + d[i]) end
  end
  local out = {}
  for i = 1, n - 1 do
    local w = kx[i + 1] - kx[i]
    local parts = math.max(1, math.ceil(w / step))
    for k = 0, parts - 1 do
      local t = k / parts
      local t2, t3 = t * t, t * t * t
      out[#out + 1] = { kx[i] + w * t, (2 * t3 - 3 * t2 + 1) * y[i] + (t3 - 2 * t2 + t) * w * m[i]
        + (-2 * t3 + 3 * t2) * y[i + 1] + (t3 - t2) * w * m[i + 1] }
    end
  end
  out[#out + 1] = { kx[n], y[n] }
  return out
end

-- stats { count, min, max, avg, last, prev, lastAt, hint (locale key), dir (-1/0/1) }
function P.getTrendStats(itemId, rangeDays)
  local pts = P.getHistory(itemId, rangeDays)
  local st = { count = #pts, points = pts, dir = 0 }
  if #pts == 0 then
    st.hint = L["No scans yet. Open the auction house and click Scan auction house."]
    return st
  end
  local sum, mn, mx = 0, nil, nil
  for _, pt in ipairs(pts) do
    sum = sum + pt.p
    mn = (mn == nil or pt.p < mn) and pt.p or mn
    mx = (mx == nil or pt.p > mx) and pt.p or mx
  end
  st.min, st.max, st.avg = mn, mx, math.floor(sum / #pts + 0.5)
  st.last, st.lastAt = pts[#pts].p, pts[#pts].t
  st.prev = pts[#pts - 1] and pts[#pts - 1].p or nil
  if st.prev then
    if st.last > st.prev then st.dir = 1 elseif st.last < st.prev then st.dir = -1 end
  end
  if #pts < 3 then
    st.hint = L["Scan again on your next visit to see a trend."]
  elseif st.last >= st.avg * 1.15 then
    st.hint = L["Higher than usual, a good time to sell."]
  elseif st.last <= st.avg * 0.85 then
    st.hint = L["Lower than usual, maybe keep it."]
  else
    st.hint = L["About normal."]
  end
  return st
end

-------------------------------------------------------------------------------
-- AH scanner
-------------------------------------------------------------------------------
local scan = { active = false }
P.scan = scan
P.ahOpen = false

function P.isAhOpen() return P.ahOpen end

function P.isScanning() return scan.active end

-- progress text, e.g. "Scanning 34/104 ..."
function P.getScanProgress()
  if not scan.active then return nil end
  return scan.priced or 0, scan.total or 0
end

local function buildScanIds()
  local ids = {}
  for _, item in ipairs(AWA.MARKET_ITEMS) do ids[#ids + 1] = item.itemId end
  return ids
end

local function throttleReady()
  if C_AuctionHouse and C_AuctionHouse.IsThrottledMessageSystemReady then
    local ok, ready = pcall(C_AuctionHouse.IsThrottledMessageSystemReady)
    if ok then return ready and true or false end
  end
  return true
end

local function makeKey(id)
  if C_AuctionHouse and C_AuctionHouse.MakeItemKey then
    local ok, key = pcall(C_AuctionHouse.MakeItemKey, id)
    if ok and key then return key end
  end
  return { itemID = id, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 }
end

local function priceSort()
  local order = (Enum and Enum.AuctionHouseSortOrder and Enum.AuctionHouseSortOrder.Price) or 0
  return { { sortOrder = order, reverseSort = false } }
end

-- can, reasonText
function P.canScan()
  if scan.active then return false, L["A scan is already running."] end
  if AWA.isDemoMode and AWA.isDemoMode() then return false, L["Sample data is on. Switch it off first."] end
  if not P.ahOpen then return false, L["Open the auction house first."] end
  if not (C_AuctionHouse and C_AuctionHouse.SearchForItemKeys) then
    return false, L["This version of the game does not let addons search the auction house."]
  end
  local last = scan.lastStartedAt
  if last and now() - last < P.MIN_SCAN_GAP then
    return false, string.format(L["Please wait %d s before the next scan."], P.MIN_SCAN_GAP - (now() - last))
  end
  if not throttleReady() then
    return false, L["The auction house is busy. Try again in a few seconds."]
  end
  return true
end

local sendBatch

local function finishScan(reason)
  if not scan.active then return end
  scan.active = false
  scan.waiting = false
  local store = P.getStore()
  if (scan.priced or 0) > 0 then store.lastScanAt = scan.startedAt end
  P.prune(store)
  if reason then
    P.say(reason)
  else
    P.say(string.format(L["Scan done. %d of %d materials are listed."], scan.priced or 0, scan.total or 0))
  end
  P.onChange()
end
P._finishScan = finishScan

local function armTimeout()
  scan.token = (scan.token or 0) + 1
  local token = scan.token
  if C_Timer and C_Timer.After then
    C_Timer.After(P.BATCH_TIMEOUT, function()
      if scan.active and scan.waiting and scan.token == token then
        P.nextBatch()
      end
    end)
  end
end

sendBatch = function()
  local batch = scan.batches[scan.batchIndex]
  if not batch then
    finishScan()
    return
  end
  if not throttleReady() then
    -- try again a bit later (AUCTION_HOUSE_THROTTLED_SYSTEM_READY also re-triggers this)
    scan.waiting = false
    scan.retryPending = true
    if C_Timer and C_Timer.After then
      C_Timer.After(1, function()
        if scan.active and scan.retryPending then
          scan.retryPending = false
          sendBatch()
        end
      end)
    end
    return
  end
  scan.retryPending = false
  local keys = {}
  for i, id in ipairs(batch) do keys[i] = makeKey(id) end
  scan.waiting = true
  local ok = pcall(C_AuctionHouse.SearchForItemKeys, keys, priceSort())
  if not ok then
    finishScan(L["The auction house did not answer. Try again in a minute."])
    return
  end
  armTimeout()
end

function P.nextBatch()
  if not scan.active then return end
  scan.waiting = false
  scan.batchIndex = scan.batchIndex + 1
  P.onChange()
  if scan.batches[scan.batchIndex] then
    sendBatch()
  else
    finishScan()
  end
end

-- Starts a scan (button, /awa scan or the auto-scan). Returns ok, message; quiet = the caller shows the message.
function P.startScan(quiet)
  local ok, reason = P.canScan()
  if not ok then
    if not quiet then P.say(reason) end
    return false, reason
  end
  local ids = buildScanIds()
  local batches = {}
  for i = 1, #ids, P.BATCH_SIZE do
    local b = {}
    for j = i, math.min(i + P.BATCH_SIZE - 1, #ids) do b[#b + 1] = ids[j] end
    batches[#batches + 1] = b
  end
  scan.active = true
  scan.ids = {}
  for _, id in ipairs(ids) do scan.ids[id] = true end
  scan.seen = {}
  scan.batches = batches
  scan.batchIndex = 1
  scan.total = #ids
  scan.priced = 0
  scan.startedAt = now()
  scan.lastStartedAt = scan.startedAt
  P.say(string.format(L["Scanning the auction house for %d materials."], #ids))
  sendBatch()
  P.onChange()
  return true
end

local function readBrowseResults(results)
  if type(results) ~= "table" then return end
  local store = P.getStore()
  for _, r in ipairs(results) do
    local key = r.itemKey
    local id = key and key.itemID
    if id and scan.ids[id] and not scan.seen[id] then
      local price = tonumber(r.minPrice)
      if price and price > 0 and (r.totalQuantity == nil or r.totalQuantity > 0) then
        scan.seen[id] = true
        scan.priced = scan.priced + 1
        P.recordPrice(id, price, r.totalQuantity, scan.startedAt, true)
      end
    end
  end
  P.prune(store)
end

-- v3.0.0: auto-scan when the Auction House opens (setting "autoScanAH").
-- Quietly skipped in demo mode, while a scan runs and within the 1-scan-per-minute limit.
function P.tryAutoScan()
  if not setting("autoScanAH") then return false end
  if not P.ahOpen or scan.active then return false end
  if AWA.isDemoMode and AWA.isDemoMode() then return false end
  local ok = P.canScan()
  if not ok then return false end
  return P.startScan()
end

-- Event entry point (AWA.lua forwards the AH events here).
function P.onEvent(event, arg1)
  if event == "AUCTION_HOUSE_SHOW" then
    P.ahOpen = true
    P.onChange()
    if setting("autoScanAH") then
      P.autoScanToken = (P.autoScanToken or 0) + 1
      local token = P.autoScanToken
      if C_Timer and C_Timer.After then
        -- give the AH a moment to get ready (and the throttle to clear)
        C_Timer.After(P.AUTO_SCAN_DELAY, function()
          if P.autoScanToken == token then P.tryAutoScan() end
        end)
      else
        P.tryAutoScan()
      end
    end
  elseif event == "AUCTION_HOUSE_CLOSED" then
    P.ahOpen = false
    P.autoScanToken = (P.autoScanToken or 0) + 1
    if scan.active then
      finishScan(string.format(L["The auction house closed, so the scan stopped. %d of %d materials have a price."], scan.priced or 0, scan.total or 0))
    end
    P.onChange()
  elseif event == "AUCTION_HOUSE_THROTTLED_SYSTEM_READY" then
    if scan.active and scan.retryPending then
      scan.retryPending = false
      sendBatch()
    end
  elseif event == "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED" or event == "AUCTION_HOUSE_BROWSE_RESULTS_ADDED" then
    if not (scan.active and scan.waiting) then return end
    local results = arg1
    if event == "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED" or type(results) ~= "table" then
      local ok, r = pcall(C_AuctionHouse.GetBrowseResults)
      results = ok and r or nil
    end
    readBrowseResults(results)
    local full = true
    if C_AuctionHouse.HasFullBrowseResults then
      local ok, f = pcall(C_AuctionHouse.HasFullBrowseResults)
      if ok then full = f and true or false end
    end
    if not full and C_AuctionHouse.RequestMoreBrowseResults then
      pcall(C_AuctionHouse.RequestMoreBrowseResults)
      armTimeout()
      P.onChange()
    else
      P.nextBatch()
    end
  end
end

P.EVENTS = {
  "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED", "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED",
  "AUCTION_HOUSE_BROWSE_RESULTS_ADDED", "AUCTION_HOUSE_THROTTLED_SYSTEM_READY",
}
