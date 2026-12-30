-- AWA: Azeroth Weighing & Assay - the run itself: timer, loot counter, saved runs and history, LayerSwap, sample
-- data, events and slash commands. The window is in AWA_UI.lua, AWA_Prices.lua and AWA_Settings.lua; they use the
-- functions in AWA.Core at the end of this file.
-- NOTE: Lua allows 200 locals per file. New functions belong into AWA.Core or into another file.

local ADDON_NAME, AWA = ...
local L = AWA.L

local getItemCountFn = (C_Item and C_Item.GetItemCount) or GetItemCount
local AWA_VERSION = "4.0.0"
AWA.VERSION = AWA_VERSION
local NOTE_MAX_LETTERS = 150
local MAX_HISTORY_SESSIONS = 50
local LAYERSWAP_CAP = 10
local LAYERSWAP_WINDOW = 3600
local LAYERSWAP_WARN_LEFT = 3 -- amber when this many swaps (or fewer) are left
local LAYERSWAP_ZONE_MAP = (Enum and Enum.UIMapType and Enum.UIMapType.Zone) or 3

local state = {
  isRunning = false,
  isPaused = false,     -- v1.2.0: session active but timer frozen
  sessionSwaps = 0,     -- v1.2.0: layer swaps during this session
  sessionNote = "",     -- v1.2.0: note for the live session (max 150 chars)
  sessionPlaces = {},   -- zones of the live session (AWA_Location.lua)
  lsLastMoveEpoch = nil, -- newest LayerSwapDB move timestamp already counted
  lsLastMoveCount = nil, -- v1.3.0: how many recorded moves share that newest timestamp
  lsRequestedAt = nil,   -- v1.3.0: GetTime() of the last swap REQUEST seen through the hook
  lsTaintBlocked = false, -- v1.3.0: AWA tainted LayerSwap data -> AWA SWAP is switched off
  reminderShownAt = nil,
  elapsedSeconds = 0,
  runStartedAt = nil,
  sessionCounts = {},
  activeTab = "home", -- "home", "sessions", "smelting", "prices" or "settings"
  liveFilter = "collected", -- "collected", "all" or a category id
  pendingSave = false,
  selectedSessionId = nil,
  editingSessionId = nil,
  activeHistoryId = nil,
  isCollapsed = false,
  lsResetArmedAt = nil,
  mergeMode = false,
  mergeSelected = {},
  sessionList = "saved", -- "saved" or "history" on the Sessions page
}

local function trimString(s)
  if s == nil then return "" end
  return (tostring(s):gsub("^%s*(.-)%s*$", "%1"))
end

local function isSecret(val)
  return issecretvalue and issecretvalue(val)
end

local function formatDuration(totalSeconds)
  local sec = math.floor(totalSeconds or 0)
  if sec < 0 then sec = 0 end
  local hours = math.floor(sec / 3600)
  local mins = math.floor((sec % 3600) / 60)
  local secs = sec % 60
  if hours > 0 then
    return string.format("%02d:%02d:%02d", hours, mins, secs)
  end
  return string.format("%02d:%02d", mins, secs)
end

local function scanBagCountsByName()
  local counts = {}
  local maxBag = NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4

  if C_Container and C_Container.GetContainerNumSlots and C_Container.GetContainerItemInfo then
    for bag = 0, maxBag do
      local numSlots = C_Container.GetContainerNumSlots(bag) or 0
      for slot = 1, numSlots do
        local info = C_Container.GetContainerItemInfo(bag, slot)
        if info then
          local item = nil
          if type(info.itemID) == "number" and not isSecret(info.itemID) then
            item = AWA.CATALOG_BY_ID[info.itemID]
          end
          if not item and info.hyperlink and not isSecret(info.hyperlink) then
            local itemName = string.match(info.hyperlink, "|h%[(.-)%]|h")
            item = itemName and AWA.CATALOG_BY_NAME[itemName]
          end
          if item then
            counts[item.name] = (counts[item.name] or 0) + (info.stackCount or 1)
          end
        end
      end
    end
    return counts
  end

  if GetContainerNumSlots and GetContainerItemInfo then
    for bag = 0, maxBag do
      local numSlots = GetContainerNumSlots(bag) or 0
      for slot = 1, numSlots do
        local _, itemCount, _, _, _, _, itemLink = GetContainerItemInfo(bag, slot)
        if itemLink and not isSecret(itemLink) then
          local id = tonumber(string.match(itemLink, "|Hitem:(%d+)"))
          local item = id and AWA.CATALOG_BY_ID[id]
          if not item then
            local itemName = string.match(itemLink, "|h%[(.-)%]|h")
            item = itemName and AWA.CATALOG_BY_NAME[itemName]
          end
          if item then
            counts[item.name] = (counts[item.name] or 0) + (itemCount or 1)
          end
        end
      end
    end
  end

  return counts
end

local function getBagCount(item, bagCountsByName)
  if bagCountsByName and bagCountsByName[item.name] then
    return bagCountsByName[item.name]
  end
  if not getItemCountFn then return 0 end
  if item.itemId then
    local ok, byId = pcall(getItemCountFn, item.itemId)
    if ok and byId and not isSecret(byId) and byId > 0 then
      return byId
    end
  end
  local okName, byName = pcall(getItemCountFn, item.name)
  if okName and byName and not isSecret(byName) then
    return byName or 0
  end
  return 0
end

local function getTotalCollected()
  local total = 0
  local types = 0
  for _, count in pairs(state.sessionCounts) do
    if count and count > 0 then
      total = total + count
      types = types + 1
    end
  end
  return total, types
end

local SETTINGS_DEFAULTS = {
  reminderEnabled = true,     -- start-session reminder
  reminderCooldownMin = 5,    -- minutes between reminders
  reminderOnLoot = true,      -- also remind when a tracked item is looted with no session
  layerSwapEnabled = true,    -- LayerSwap integration (false hides ALL LayerSwap UI)
  bgOpacity = 100,            -- background opacity in percent
  windowScale = 100,          -- window scale in percent
  lockWindow = false,
  trackMining = true,
  trackHerbalism = true,
  buttonFeedback = true,
  layerSwapWrites = false,    -- v1.3.0: allow AWA buttons that CHANGE LayerSwap settings (opt-in)
  minimap = true,             -- v2.1.0: AWA's own minimap button
  minimapAngle = 200,         -- v2.1.0: position of the minimap button around the minimap
  escCloses = true,           -- v2.1.0: ESC closes the main window
  look = "modern",            -- v2.1.0: "modern" or "blizzard" 
  sessionSort = "date",       -- v3.0.0: Saved Sessions order: "date" or "gph" (Gold/hour)
  windowW = 900,              -- size of the big window (its corner can be dragged)
  windowH = 560,
  showAll = false,            -- v4.0.0: "Show all settings"
}
-- v2.0.0: AH & Smelting settings (defaults live in AWA_Pricing.lua)
if AWA.Pricing and AWA.Pricing.SETTINGS_DEFAULTS then
  for k, v in pairs(AWA.Pricing.SETTINGS_DEFAULTS) do SETTINGS_DEFAULTS[k] = v end
end
local DB_VERSION = 5

-- v1.1.0 -> v1.3.0 migration: only ADDS fields, never removes data.
local function migrateSavedDB(db)
  local function fixEntry(entry)
    if type(entry) ~= "table" then return end
    if type(entry.layerSwaps) ~= "number" then entry.layerSwaps = 0 end
    if type(entry.note) ~= "string" then entry.note = "" end
  end
  for _, e in ipairs(db.sessions) do fixEntry(e) end
  for _, e in ipairs(db.history) do fixEntry(e) end
  if type(db.activeRun) == "table" then
    local a = db.activeRun
    if type(a.sessionSwaps) ~= "number" then a.sessionSwaps = 0 end
    if type(a.note) ~= "string" then a.note = "" end
    a.isPaused = a.isPaused and true or false
    -- lsLastMoveCount stays nil for saves from v1.2.x; the swap counter handles that case
  end
  if type(db.settings) == "table" and type(db.settings.layerSwapWrites) ~= "boolean" then
    db.settings.layerSwapWrites = false
  end
  -- v2.0.0: AH price store per realm+faction (empty until the first scan)
  if type(db.market) ~= "table" then db.market = {} end
  -- v4.0.0: new window. The old smallest size becomes the new standard size, bigger windows stay bigger
  local st = db.settings
  if type(st) == "table" then
    st.windowW = math.max(900, tonumber(st.windowW) or 900)
    if (tonumber(st.windowH) or 640) <= 640 then st.windowH = 560 end
    st.windowScale = math.max(60, math.min(150, tonumber(st.windowScale) or 100))
  end
  db.activeTab = AWA.Core.OLD_TABS[db.activeTab] or db.activeTab
  db.dbVersion = DB_VERSION
end

local function ensureSavedDB()
  if type(AWASavedSessionsDB) ~= "table" then
    AWASavedSessionsDB = { setupDone = false, dbVersion = DB_VERSION, market = {} }
  end
  -- only new players see the welcome screen
  if AWASavedSessionsDB.setupDone == nil then AWASavedSessionsDB.setupDone = true end
  if type(AWASavedSessionsDB.settings) ~= "table" then
    AWASavedSessionsDB.settings = {}
  end
  for k, v in pairs(SETTINGS_DEFAULTS) do
    if AWASavedSessionsDB.settings[k] == nil then
      AWASavedSessionsDB.settings[k] = v
    end
  end
  if type(AWASavedSessionsDB.sessions) ~= "table" then
    AWASavedSessionsDB.sessions = {}
  end
  if type(AWASavedSessionsDB.lastSessionId) ~= "number" then
    AWASavedSessionsDB.lastSessionId = #AWASavedSessionsDB.sessions
  end
  if type(AWASavedSessionsDB.history) ~= "table" then
    AWASavedSessionsDB.history = {}
  end
  if type(AWASavedSessionsDB.lastHistoryId) ~= "number" then
    AWASavedSessionsDB.lastHistoryId = #AWASavedSessionsDB.history
  end
  while #AWASavedSessionsDB.history > MAX_HISTORY_SESSIONS do
    table.remove(AWASavedSessionsDB.history)
  end
  if (tonumber(AWASavedSessionsDB.dbVersion) or 1) < DB_VERSION then
    migrateSavedDB(AWASavedSessionsDB)
  end
end

local function getSettings()
  ensureSavedDB()
  return AWASavedSessionsDB.settings
end

local function isLayerSwapIntegrationOn()
  return getSettings().layerSwapEnabled ~= false
end

local function isSkillTracked(skill)
  local st = getSettings()
  if skill == "herbalism" then
    return st.trackHerbalism ~= false
  end
  return st.trackMining ~= false
end

local function isItemTracked(item)
  return item and isSkillTracked(item.skill or "mining")
end

local function trimNote(text)
  local t = trimString(text)
  t = string.gsub(t, "[\r\n]+", " ")
  -- cut after NOTE_MAX_LETTERS characters (UTF-8 aware, so umlauts count as one letter)
  local letters, i, len = 0, 1, string.len(t)
  while i <= len do
    local b = string.byte(t, i)
    local size = 1
    if b >= 240 then size = 4 elseif b >= 224 then size = 3 elseif b >= 192 then size = 2 end
    letters = letters + 1
    if letters > NOTE_MAX_LETTERS then
      return string.sub(t, 1, i - 1)
    end
    i = i + size
  end
  return t
end

-- Localized item names (German client shows German names); falls back to the catalog name.
local localizedNameCache = {}
local function getItemDisplayName(item)
  if not item then return "?" end
  local cached = localizedNameCache[item.name]
  if cached then return cached end
  if item.itemId then
    local n = nil
    if C_Item and C_Item.GetItemNameByID then
      local ok, v = pcall(C_Item.GetItemNameByID, item.itemId)
      if ok and type(v) == "string" and not isSecret(v) and v ~= "" then n = v end
    end
    if not n and GetItemInfo then
      local ok, v = pcall(GetItemInfo, item.itemId)
      if ok and type(v) == "string" and not isSecret(v) and v ~= "" then n = v end
    end
    if n then
      localizedNameCache[item.name] = n
      return n
    end
  end
  return item.name
end

local function displayNameForSaved(name)
  local item = name and (AWA.CATALOG_BY_NAME[name] or (AWA.MARKET_BY_NAME and AWA.MARKET_BY_NAME[name]))
  if item then return getItemDisplayName(item) end
  return name or "?"
end

local function requestItemNames()
  if not (C_Item and C_Item.RequestLoadItemDataByID) then return end
  for _, item in ipairs(AWA.MARKET_ITEMS or AWA.ITEMS) do
    if item.itemId then
      pcall(C_Item.RequestLoadItemDataByID, item.itemId)
    end
  end
end

-- everything on screen is drawn by AWA_UI.lua, and only while a window is open
AWA.Core = { OLD_TABS = { live = "home", history = "sessions", calc = "smelting", trends = "prices", layerswap = "home" } }
local function refreshUI() if AWA.UI then AWA.UI.refresh() end end
local function refreshSoon() AWA.Core.dirty = true end -- for events that come in bursts
local function windowShown() return AWA.UI ~= nil and AWA.UI.shown() end

-------------------------------------------------------------------------------
-- LayerSwap integration (v1.3.0)
--
-- Built against the real LayerSwap 1.14.x data. AWA only READS LayerSwapDB:
--   LayerSwapDB.limit.who                  owner (full player name) of the record
--   LayerSwapDB.limit.zones["<mapID>"]     one record per zone; the key is a STRING
--     .moves  { epoch, ... }               appended by LayerSwap when the game REALLY moved
--                                          you to another layer after a swap (confirmed swap)
--     .start  epoch                        start of the current 60-minute window
--     .hold   epoch                        "the game refused us, nothing before this time"
--     .unsure/.maybe                       flags that make LayerSwap ignore .hold
-- The game allows 10 confirmed moves per hour per zone (LayerSwap: Who.CAP / Who.CAP_FOR).
-- LayerSwap has no callback API, so confirmed swaps are picked up from game events that
-- LayerSwap itself reacts to (SHARD_TRANSFER, GROUP_JOINED, ...) plus a slow safety read.
--
-- AWA never writes to LayerSwapDB or LayerSwap's frames (LayerSwap disables itself when
-- another addon taints its data). Buttons that would write are opt-in (see layerSwapWrites).
-------------------------------------------------------------------------------
local lsHooked = false
local lsTaintWarned = false

local function say(msg)
  if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
    DEFAULT_CHAT_FRAME:AddMessage("|cffffd100AWA:|r " .. tostring(msg))
  end
end

local function isLayerSwapLoaded()
  return type(_G.LayerSwap_SwapKey) == "function" or type(_G.LayerSwapDB) == "table"
end

local function getLayerSwapVersion()
  local fn = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
  if type(fn) ~= "function" then return nil end
  local ok, v = pcall(fn, "LayerSwap", "Version")
  if ok and type(v) == "string" and v ~= "" then return v end
  return nil
end

-- LayerSwap only enforces the hourly cap on WoW: Forever (TOC 16xxx); Classic Era / TBC
-- builds have no such limit there, so AWA never shows a limit on those clients either.
local function layerSwapCapApplies()
  if type(GetBuildInfo) ~= "function" then return true end
  local toc = select(4, GetBuildInfo())
  if type(toc) ~= "number" then return true end
  return toc >= 16000 and toc < 20000
end

-- Same zone key LayerSwap uses (Who.capZone): tostring(zoneOf("player") or "?")
local function getLayerSwapZoneKey()
  if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetMapInfo) then return "?" end
  local ok, id = pcall(C_Map.GetBestMapForUnit, "player")
  if not ok or isSecret(id) or type(id) ~= "number" or id <= 0 then return "?" end
  local zone = id
  for _ = 1, 6 do
    local found, info = pcall(C_Map.GetMapInfo, zone)
    if not found or type(info) ~= "table" or isSecret(info.mapType) or type(info.mapType) ~= "number" then break end
    if info.mapType == LAYERSWAP_ZONE_MAP then return tostring(zone) end
    local up = info.parentMapID
    if info.mapType < LAYERSWAP_ZONE_MAP or isSecret(up) or type(up) ~= "number" or up <= 0 then break end
    zone = up
  end
  return tostring(id)
end

local function safeRegionText(region)
  if not region or type(region.GetText) ~= "function" then return nil end
  local ok, txt = pcall(region.GetText, region)
  if ok and type(txt) == "string" and not isSecret(txt) and trimString(txt) ~= "" then
    return trimString(txt)
  end
  return nil
end

local function readLayerSwapOptionCheck(optionKey, fallbackFn)
  local cb = _G["LayerSwapOption" .. optionKey]
  if cb then
    if type(cb.get) == "function" then
      local ok, v = pcall(cb.get)
      if ok then return not not v end
    end
    if type(cb.GetChecked) == "function" then
      local ok, v = pcall(cb.GetChecked, cb)
      if ok then return not not v end
    end
  end
  if fallbackFn then return fallbackFn() end
  return false
end

-- "m:ss", the same format LayerSwap shows on its own button ("Wait 12:34")
local function lsClock(seconds)
  local s = math.ceil(tonumber(seconds) or 0)
  if s < 0 then s = 0 end
  return string.format("%d:%02d", math.floor(s / 60), s % 60)
end

-- LayerSwap keeps one record per character (limit.who); ignore a record of another character
-- The name LayerSwap stores in LayerSwapDB.limit.who (its fullName("player")):
--   WoW Forever: UnitName gives first name + SURNAME, stored as first .. separator .. surname
--                (separator = Constants.CharacterNameSeparatorConsts.CHARACTERNAME_SURNAME_SEPARATOR, else " ")
--   other clients: first-realm
-- v2.0.0 only accepted "first" or "first-realm", so every Forever character WITH a surname was
-- treated as "not your record" and swaps left stayed at 10/10 (fixed in v2.0.1).
local function layerSwapSurnameSeparator()
  local c = Constants and Constants.CharacterNameSeparatorConsts
  local sep = c and c.CHARACTERNAME_SURNAME_SEPARATOR
  if type(sep) == "string" and sep ~= "" then return sep end
  return " "
end

local function isOwnLayerSwapRecord(who)
  if type(who) ~= "string" or isSecret(who) then return false end
  local first, surname
  if type(UnitName) == "function" then first, surname = UnitName("player") end
  if type(first) ~= "string" or isSecret(first) or first == "" then return true end
  if who == first then return true end
  if type(surname) == "string" and not isSecret(surname) and surname ~= "" then
    if who == first .. layerSwapSurnameSeparator() .. surname then return true end
    if who == first .. " " .. surname or who == first .. "-" .. surname then return true end
  end
  if string.sub(who, 1, #first + 1) == first .. "-" then return true end -- first-realm (other clients)
  -- surname not readable right now: accept "first<separator>something" rather than hide the data
  if (type(surname) ~= "string" or surname == "") and string.sub(who, 1, #first) == first
    and string.find(string.sub(who, #first + 1, #first + 1), "^[%s%p]") then
    return true
  end
  return false
end

-- The record LayerSwap uses for the zone you are in right now (nil = nothing recorded yet)
local function getLayerSwapRecord()
  local db = _G.LayerSwapDB
  if type(db) ~= "table" then return nil end
  local top = db.limit
  if type(top) ~= "table" or type(top.zones) ~= "table" or not isOwnLayerSwapRecord(top.who) then return nil end
  local c = top.zones[getLayerSwapZoneKey()]
  if type(c) ~= "table" or type(c.start) ~= "number" or type(c.moves) ~= "table" then return nil end
  return c
end

-- Moves inside the current 60-minute window (mirrors LayerSwap's Who.capHour)
local function lsWindowMoves(c, now)
  if now - c.start >= LAYERSWAP_WINDOW then return now, 0 end
  local n = 0
  for _, at in ipairs(c.moves) do
    if type(at) == "number" and not isSecret(at) and at >= c.start then n = n + 1 end
  end
  return c.start, n
end

-- Seconds LayerSwap itself would make you wait in this zone (mirrors Who.capLeft):
--   * "hold": the game refused a swap and LayerSwap holds until c.hold
--   * "cap" : 10 confirmed moves in the window -> wait until start + 3600
local function lsWaitSeconds(c, now)
  if type(c.hold) == "number" and not isSecret(c.hold) and now < c.hold and not c.unsure and not c.maybe then
    return c.hold - now, "hold"
  end
  local from, n = lsWindowMoves(c, now)
  if n >= LAYERSWAP_CAP then return from + LAYERSWAP_WINDOW - now, "cap" end
  return 0, nil
end

local function getLayerSwapStatus()
  local loaded = isLayerSwapLoaded()
  local now = time()
  local ls = {
    loaded = loaded,
    cap = LAYERSWAP_CAP,
    capApplies = layerSwapCapApplies(),
    used = 0,
    swapsLeft = LAYERSWAP_CAP,
    known = false,        -- a LayerSwap record exists for this zone
    noSwaps = false,      -- LayerSwap's "wait" state: no swap possible right now
    waitSeconds = 0,
    waitReason = nil,     -- "cap" or "hold"
    timerSeconds = 0,     -- wait (when held) or time until the window refreshes (when moves used)
    timerText = L["Ready"],
  }

  if loaded and layerSwapCapApplies() then
    local c = getLayerSwapRecord()
    if c then
      ls.known = true
      local wait, why = lsWaitSeconds(c, now)
      local from, n = lsWindowMoves(c, now)
      ls.used = n
      if wait > 0 then
        ls.noSwaps, ls.waitSeconds, ls.waitReason = true, wait, why
        ls.swapsLeft = 0
        ls.timerSeconds = wait
      else
        ls.swapsLeft = math.max(0, LAYERSWAP_CAP - n)
        if n > 0 then ls.timerSeconds = math.max(0, from + LAYERSWAP_WINDOW - now) end
      end
    end
  end
  if ls.timerSeconds > 0 then ls.timerText = lsClock(ls.timerSeconds) end

  -- text LayerSwap shows itself (already localized by LayerSwap); only present after its
  -- window was built, so fall back to AWA's own wording
  ls.layerText = safeRegionText(_G.LayerSwapMini and _G.LayerSwapMini.text)
    or safeRegionText(_G.LayerSwapPanel and _G.LayerSwapPanel.layer)
    or (loaded and L["Not known yet"] or L["Not loaded"])
  if not loaded then
    ls.statusLine = L["Install LayerSwap to swap layers."]
  elseif ls.noSwaps then
    ls.statusLine = string.format(L["No swaps left in this zone. Wait %s."], lsClock(ls.waitSeconds))
  else
    ls.statusLine = safeRegionText(_G.LayerSwapPanel and _G.LayerSwapPanel.status)
      or safeRegionText(_G.LayerSwapMini and _G.LayerSwapMini.status)
      or L["Ready to swap"]
  end

  -- swap button state, computed from the same facts LayerSwap's own button uses
  local inCombat = type(InCombatLockdown) == "function" and InCombatLockdown()
  local dead = type(UnitIsDeadOrGhost) == "function" and UnitIsDeadOrGhost("player")
  ls.swapBtnText, ls.swapVariant, ls.swapEnabled = L["SWAP"], "emerald", true
  if not loaded then
    ls.swapBtnText, ls.swapVariant, ls.swapEnabled = L["No LS"], "slate", false
  elseif state.lsTaintBlocked then
    ls.swapBtnText, ls.swapVariant, ls.swapEnabled = L["Blocked"], "slate", false
  elseif ls.noSwaps then
    -- the red "no swaps available" state, same wording idea as LayerSwap's "Wait m:ss"
    ls.swapBtnText = string.format(L["Wait %s"], lsClock(ls.waitSeconds))
    ls.swapVariant, ls.swapEnabled = "danger", false
  elseif inCombat then
    ls.swapBtnText, ls.swapVariant, ls.swapEnabled = L["Combat"], "slate", false
  elseif dead then
    ls.swapBtnText, ls.swapVariant, ls.swapEnabled = L["Dead"], "slate", false
  elseif ls.known and ls.used > 0 and ls.swapsLeft <= LAYERSWAP_WARN_LEFT then
    ls.swapBtnText = string.format(L["SWAP (%d left)"], ls.swapsLeft)
  end

  local db = _G.LayerSwapDB
  ls.hosting = readLayerSwapOptionCheck("Host", function()
    return type(db) == "table" and db.hosting == true or false
  end)

  if not loaded then
    ls.tooltip = L["LayerSwap is not loaded."]
  elseif state.lsTaintBlocked then
    ls.tooltip = L["SWAP does not work from AWA right now. Use the button or key of LayerSwap."]
  elseif ls.noSwaps then
    ls.tooltip = string.format(L["No swaps left in this zone. Wait %s. The game allows %d an hour in each zone."],
      lsClock(ls.waitSeconds), LAYERSWAP_CAP)
  elseif ls.known and ls.used > 0 then
    ls.tooltip = string.format(L["%d of %d swaps used in this zone. They come back in %s."],
      ls.used, LAYERSWAP_CAP, lsClock(ls.timerSeconds))
  else
    ls.tooltip = L["Asks LayerSwap for another layer."]
  end
  return ls
end

-- Collect every confirmed-swap timestamp LayerSwap has recorded (LayerSwapDB.limit.zones[*].moves).
-- LayerSwap appends to "moves" only after the game really moved you, so these are CONFIRMED
-- swaps. Returns nil when LayerSwap (or that data) is not available.
local function readLayerSwapMoves()
  local db = type(_G.LayerSwapDB) == "table" and _G.LayerSwapDB or nil
  if not (db and type(db.limit) == "table" and type(db.limit.zones) == "table" and isOwnLayerSwapRecord(db.limit.who)) then
    return nil
  end
  local list = {}
  for _, z in pairs(db.limit.zones) do
    if type(z) == "table" and type(z.moves) == "table" then
      for _, at in ipairs(z.moves) do
        if type(at) == "number" and not isSecret(at) then
          list[#list + 1] = at
        end
      end
    end
  end
  return list
end

local persistActiveRunState

local function summarizeMoves(moves)
  local maxAt, cnt = 0, 0
  for _, at in ipairs(moves) do
    if at > maxAt then maxAt, cnt = at, 1 elseif at == maxAt then cnt = cnt + 1 end
  end
  return maxAt, cnt
end

-- Remember the newest recorded move (timestamp + how many share it) so only swaps AFTER
-- this point count for the session.
local function syncLayerSwapBaseline()
  local moves = readLayerSwapMoves()
  if not moves or #moves == 0 then
    state.lsLastMoveEpoch, state.lsLastMoveCount = time(), 0
    return
  end
  state.lsLastMoveEpoch, state.lsLastMoveCount = summarizeMoves(moves)
end

local function isSessionTicking()
  return state.isRunning and not state.isPaused
end

-- Count confirmed swaps that appeared since the baseline. Returns true when the count changed.
local function pollLayerSwapMoves()
  if not isSessionTicking() or not isLayerSwapIntegrationOn() then return false end
  local moves = readLayerSwapMoves()
  if not moves then return false end
  local base = state.lsLastMoveEpoch or time()
  local newer, atBase = 0, 0
  for _, at in ipairs(moves) do
    if at > base then newer = newer + 1 elseif at == base then atBase = atBase + 1 end
  end
  local baseCount = state.lsLastMoveCount
  if baseCount == nil then baseCount = atBase end -- old save without a count: do not double count
  local added = newer + math.max(0, atBase - baseCount)
  if added > 0 then
    state.sessionSwaps = (state.sessionSwaps or 0) + added
    state.lsLastMoveEpoch, state.lsLastMoveCount = summarizeMoves(moves)
    if persistActiveRunState then persistActiveRunState() end
    return true
  end
  if state.lsLastMoveCount == nil then
    state.lsLastMoveEpoch, state.lsLastMoveCount = base, atBase
  end
  return false
end

-- Event-driven refresh: LayerSwap handles the same game events in its own frame and the
-- order between addons is not defined, so read again shortly after and once more later.
local function afterDelay(seconds, fn)
  if C_Timer and C_Timer.After then
    C_Timer.After(seconds, fn)
  else
    fn()
  end
end

local function onLayerSwapMaybeChanged()
  if not isLayerSwapIntegrationOn() then return end
  local changed = pollLayerSwapMoves()
  if changed then refreshSoon() end
end

local function scheduleLayerSwapReads()
  if not isLayerSwapIntegrationOn() then return end
  for _, delay in ipairs({ 0.5, 2, 6 }) do
    afterDelay(delay, onLayerSwapMaybeChanged)
  end
end

-- Taint watchdog: LayerSwap refuses to ask for swaps when ANOTHER addon changed the data it
-- guards (its Who.source()). Returns the list of "path (addon)" entries tainted by AWA, and
-- a second list with entries tainted by some other addon (for /awa lscheck).
local LS_WATCHED_GLOBALS = { "LayerSwapDB", "UnitIsDeadOrGhost", "UnitIsDead", "UnitIsGhost", "InCombatLockdown",
  "UnitAffectingCombat", "UnitOnTaxi", "issecretvalue", "pcall", "type", "ipairs", "pairs", "DeclineGroup", "issecurevariable" }
local function scanLayerSwapTaint()
  local mine, others = {}, {}
  if type(issecurevariable) ~= "function" then return mine, others, false end
  local function by(path, t, k)
    local ok, plain, who
    if k == nil then ok, plain, who = pcall(issecurevariable, t) else ok, plain, who = pcall(issecurevariable, t, k) end
    if ok and plain == false and who ~= "LayerSwap" then
      local entry = path .. " (" .. tostring(who or "?") .. ")"
      if who == ADDON_NAME then mine[#mine + 1] = entry else others[#others + 1] = entry end
    end
  end
  for _, name in ipairs(LS_WATCHED_GLOBALS) do by(name, name) end
  local db = _G.LayerSwapDB
  if type(db) == "table" then
    for _, k in ipairs({ "limit", "hostOn", "hosting", "rest" }) do by("LayerSwapDB." .. k, db, k) end
    local top = db.limit
    if type(top) == "table" then
      by("LayerSwapDB.limit.zones", top, "zones")
      if type(top.zones) == "table" then
        for zone, c in pairs(top.zones) do
          if type(c) == "table" then
            for _, k in ipairs({ "moves", "hold", "start", "unsure", "maybe", "full" }) do
              by("LayerSwapDB.limit.zones[" .. tostring(zone) .. "]." .. k, c, k)
            end
          end
        end
      end
    end
  end
  return mine, others, true
end

-- After AWA forwarded an action into LayerSwap: make sure we did not taint its guarded data.
local function checkLayerSwapTaintLater()
  afterDelay(1, function()
    local mine = scanLayerSwapTaint()
    if #mine > 0 then
      state.lsTaintBlocked = true
      if not lsTaintWarned then
        lsTaintWarned = true
        say(L["The game blocks LayerSwap when AWA asks for a swap. Use the button or key of LayerSwap until your next login."])
      end
      refreshUI()
    end
  end)
end

-- Hook LayerSwap's swap request (hooksecurefunc never taints the original). It only tells AWA
-- that a swap was REQUESTED (by AWA's button, LayerSwap's button or its key binding), so
-- AWA re-reads soon; the swap itself is only counted once LayerSwap confirms the move.
local function tryHookLayerSwap()
  if lsHooked or type(_G.LayerSwap_SwapKey) ~= "function" or type(hooksecurefunc) ~= "function" then return end
  lsHooked = true
  hooksecurefunc("LayerSwap_SwapKey", function()
    state.lsRequestedAt = GetTime()
    scheduleLayerSwapReads()
  end)
end

local function executeLayerSwap()
  if not isLayerSwapIntegrationOn() then
    say(L["LayerSwap is hidden in AWA. You can show it in Settings, LayerSwap."])
    return
  end
  if not isLayerSwapLoaded() then
    say(L["The LayerSwap addon is not loaded. SWAP needs it."])
    refreshUI()
    return
  end
  if state.lsTaintBlocked then
    say(L["SWAP does not work from AWA right now. Use the button or key of LayerSwap."])
    return
  end
  local ls = getLayerSwapStatus()
  if ls.noSwaps then
    say(string.format(L["No swaps left in this zone. Wait %s."], lsClock(ls.waitSeconds)))
    refreshUI()
    return
  end

  -- The request goes straight to LayerSwap's public key function; no click simulation, no
  -- guessing. The swap is counted later, when LayerSwap records the confirmed move.
  if type(_G.LayerSwap_SwapKey) == "function" then
    pcall(_G.LayerSwap_SwapKey)
  elseif SlashCmdList and SlashCmdList["LAYERSWAP"] then
    pcall(SlashCmdList["LAYERSWAP"], "swap") -- older LayerSwap versions without LayerSwap_SwapKey
  end
  scheduleLayerSwapReads()
  checkLayerSwapTaintLater()
  refreshUI()
end

-- Writes to LayerSwap's settings are opt-in: they run LayerSwap code from AWA's (insecure)
-- context, which can make LayerSwap's tamper check refuse swaps.
local function layerSwapWritesAllowed(silent)
  if getSettings().layerSwapWrites == true then return true end
  if not silent then
    say(L["AWA may not change LayerSwap settings. You can allow it in Settings, LayerSwap, or use /ls."])
  end
  return false
end

local function toggleLayerSwapHost()
  if not isLayerSwapLoaded() or not layerSwapWritesAllowed() then return end
  if _G.LayerSwapPanelHostButton and _G.LayerSwapPanelHostButton.Click then
    _G.LayerSwapPanelHostButton:Click()
  elseif _G.LayerSwapOptionHost and _G.LayerSwapOptionHost.Click then
    _G.LayerSwapOptionHost:Click()
  elseif SlashCmdList and SlashCmdList["LAYERSWAP"] then
    SlashCmdList["LAYERSWAP"]("host")
  end
  checkLayerSwapTaintLater()
  refreshUI()
end

local function askLayerSwapGuild()
  if not isLayerSwapLoaded() or state.lsTaintBlocked then return end
  if SlashCmdList and SlashCmdList["LAYERSWAP"] then
    SlashCmdList["LAYERSWAP"]("guild")
  end
  checkLayerSwapTaintLater()
  refreshUI()
end

local function openLayerSwapPanel()
  if not isLayerSwapLoaded() then return end
  if type(_G.LayerSwap_PanelKey) == "function" then
    _G.LayerSwap_PanelKey()
  elseif SlashCmdList and SlashCmdList["LAYERSWAP"] then
    SlashCmdList["LAYERSWAP"]("")
  end
  checkLayerSwapTaintLater()
  refreshUI()
end

local function clickLayerSwapOptionCheck(optionKey)
  if not layerSwapWritesAllowed() then return end
  local cb = _G["LayerSwapOption" .. optionKey]
  if not cb then return end
  if cb.Click then
    cb:Click()
  else
    local onClick = cb.GetScript and cb:GetScript("OnClick")
    if onClick then
      cb:SetChecked(not cb:GetChecked())
      onClick(cb)
    end
  end
  checkLayerSwapTaintLater()
  refreshUI()
end

local function setLayerSwapOptionSlider(optionKey, value)
  if not layerSwapWritesAllowed() then return end
  local s = _G["LayerSwapOption" .. optionKey]
  if not s or not s.SetValue then return end
  s:SetValue(value)
  checkLayerSwapTaintLater()
  refreshUI()
end

local function resetLayerSwapDefaults()
  if not layerSwapWritesAllowed() then return end
  local btn = _G.LayerSwapOptionsReset
  if not btn or not btn.Click then return end
  local now = GetTime()
  if not (state.lsResetArmedAt and (now - state.lsResetArmedAt) <= 5) then
    state.lsResetArmedAt = now
    refreshUI()
    return
  end
  state.lsResetArmedAt = nil
  btn:Click()
  if type(btn.armed) == "number" then
    btn:Click()
  end
  checkLayerSwapTaintLater()
  refreshUI()
end

-- /awa lscheck: read-only report so problems can be seen in game
local function printLayerSwapDiagnostics()
  say(L["LayerSwap diagnostics"])
  if not isLayerSwapLoaded() then
    say(L["LayerSwap is not loaded."])
    return
  end
  local ver = getLayerSwapVersion()
  say(string.format(L["LayerSwap version: %s"], ver or "?"))
  say(string.format(L["Zone key: %s"], getLayerSwapZoneKey()))
  local ls = getLayerSwapStatus()
  say(string.format(L["Record for this zone: %s, used %d/%d, wait %s"],
    ls.known and L["yes"] or L["no"], ls.used, ls.cap, ls.noSwaps and lsClock(ls.waitSeconds) or "0:00"))
  local moves = readLayerSwapMoves()
  say(string.format(L["Confirmed moves known to LayerSwap (all zones): %d"], moves and #moves or 0))
  say(string.format(L["Swaps counted in this run: %d"], state.sessionSwaps or 0))
  local mine, others, canScan = scanLayerSwapTaint()
  if not canScan then
    say(L["issecurevariable is not available, taint check skipped."])
  elseif #mine == 0 and #others == 0 then
    say(L["Taint check: clean (LayerSwap data is untouched by other addons)."])
  else
    for _, e in ipairs(mine) do say(string.format(L["Taint check: tainted by AWA: %s"], e)) end
    for _, e in ipairs(others) do say(string.format(L["Taint check: tainted by another addon: %s"], e)) end
  end
end

local function getElapsedSeconds()
  if state.isRunning and not state.isPaused and state.runStartedAt then
    return state.elapsedSeconds + math.max(0, GetTime() - state.runStartedAt)
  end
  return state.elapsedSeconds
end

function persistActiveRunState()
  ensureSavedDB()
  local currentElapsed = getElapsedSeconds()
  if state.isRunning or currentElapsed > 0 or getTotalCollected() > 0
    or (state.sessionSwaps or 0) > 0 or (state.sessionNote or "") ~= "" then
    local savedCounts = {}
    for k, v in pairs(state.sessionCounts) do
      if v and v > 0 then
        savedCounts[k] = v
      end
    end
    AWASavedSessionsDB.activeRun = {
      isRunning = state.isRunning,
      isPaused = state.isPaused and true or false,
      sessionSwaps = state.sessionSwaps or 0,
      note = state.sessionNote or "",
      places = AWA.Location.copy(state.sessionPlaces),
      lsLastMoveEpoch = state.lsLastMoveEpoch,
      lsLastMoveCount = state.lsLastMoveCount,
      elapsedSeconds = currentElapsed,
      savedEpoch = time(),
      pendingSave = state.pendingSave,
      activeHistoryId = state.activeHistoryId,
      sessionCounts = savedCounts,
    }
  else
    AWASavedSessionsDB.activeRun = nil
  end
end

local function restoreActiveRunState()
  ensureSavedDB()
  -- v2.0.0: full/mini and the last tab are remembered even when no run is active
  if AWASavedSessionsDB.isCollapsed ~= nil then
    state.isCollapsed = not not AWASavedSessionsDB.isCollapsed
  end
  if type(AWASavedSessionsDB.activeTab) == "string" then
    state.activeTab = AWASavedSessionsDB.activeTab
  end
  local active = AWASavedSessionsDB.activeRun
  if type(active) ~= "table" then return end

  if type(active.sessionCounts) == "table" then
    state.sessionCounts = {}
    for k, v in pairs(active.sessionCounts) do
      if type(v) == "number" and v > 0 then
        state.sessionCounts[k] = v
      end
    end
  end

  local baseElapsed = tonumber(active.elapsedSeconds) or 0
  local deltaSinceSave = 0
  if active.savedEpoch and type(active.savedEpoch) == "number" then
    deltaSinceSave = math.max(0, time() - active.savedEpoch)
  end

  state.activeHistoryId = active.activeHistoryId
  state.sessionSwaps = tonumber(active.sessionSwaps) or 0
  state.sessionNote = type(active.note) == "string" and active.note or ""
  state.sessionPlaces = AWA.Location.copy(active.places) or {}
  state.lsLastMoveEpoch = tonumber(active.lsLastMoveEpoch)
  state.lsLastMoveCount = tonumber(active.lsLastMoveCount)

  if active.isRunning and active.isPaused then
    -- Paused sessions stay paused across /reload and relog (paused time is never counted)
    state.elapsedSeconds = baseElapsed
    state.isRunning = true
    state.isPaused = true
    state.runStartedAt = nil
    state.pendingSave = false
  elseif active.isRunning and deltaSinceSave <= 120 then
    -- Seamless /reload recovery without losing elapsed seconds
    state.elapsedSeconds = baseElapsed + deltaSinceSave
    state.isRunning = true
    state.isPaused = false
    state.runStartedAt = GetTime()
    state.pendingSave = false
  else
    state.elapsedSeconds = baseElapsed
    state.isRunning = false
    state.isPaused = false
    state.runStartedAt = nil
    state.pendingSave = not not active.pendingSave
  end
end

local function buildSessionSnapshot(elapsedSeconds, countsTable, categoryByName)
  local items = {}
  local totalCount = 0
  local seen = {}
  for _, item in ipairs(AWA.ITEMS) do
    local qty = (countsTable and countsTable[item.name]) or 0
    seen[item.name] = true
    if qty > 0 then
      table.insert(items, {
        name = item.name,
        category = item.category,
        count = qty,
      })
      totalCount = totalCount + qty
    end
  end
  if countsTable then
    local extras = {}
    for name, qty in pairs(countsTable) do
      if not seen[name] and type(qty) == "number" and qty > 0 then
        table.insert(extras, name)
      end
    end
    table.sort(extras)
    for _, name in ipairs(extras) do
      table.insert(items, {
        name = name,
        category = (categoryByName and categoryByName[name]) or "ore",
        count = countsTable[name],
      })
      totalCount = totalCount + countsTable[name]
    end
  end
  return items, totalCount, math.max(0, math.floor(elapsedSeconds or 0))
end

local function recordHistorySession(elapsedSeconds, countsTable)
  ensureSavedDB()
  local items, totalCount, totalElapsed = buildSessionSnapshot(elapsedSeconds, countsTable)
  if totalElapsed <= 0 and totalCount <= 0 and (state.sessionSwaps or 0) <= 0 then
    return nil
  end

  local historyId = state.activeHistoryId
  local existingIndex = nil
  local existingRecord = nil
  if historyId ~= nil then
    for idx, entry in ipairs(AWASavedSessionsDB.history) do
      if entry.id == historyId then
        existingIndex = idx
        existingRecord = entry
        break
      end
    end
  end

  if existingRecord then
    existingRecord.durationSeconds = totalElapsed
    existingRecord.totalCollected = totalCount
    existingRecord.items = items
    existingRecord.layerSwaps = state.sessionSwaps or 0
    existingRecord.note = state.sessionNote or ""
    existingRecord.places = AWA.Location.copy(state.sessionPlaces)
    existingRecord.createdAt = date("%Y-%m-%d %H:%M")
    if existingIndex and existingIndex > 1 then
      table.remove(AWASavedSessionsDB.history, existingIndex)
      table.insert(AWASavedSessionsDB.history, 1, existingRecord)
    end
  else
    local nextId = AWASavedSessionsDB.lastHistoryId + 1
    AWASavedSessionsDB.lastHistoryId = nextId
    historyId = nextId
    state.activeHistoryId = historyId

    local historyRecord = {
      id = historyId,
      name = string.format(L["Gathering Run #%d"], nextId),
      durationSeconds = totalElapsed,
      totalCollected = totalCount,
      createdAt = date("%Y-%m-%d %H:%M"),
      items = items,
      layerSwaps = state.sessionSwaps or 0,
      note = state.sessionNote or "",
      places = AWA.Location.copy(state.sessionPlaces),
    }
    table.insert(AWASavedSessionsDB.history, 1, historyRecord)
  end

  while #AWASavedSessionsDB.history > MAX_HISTORY_SESSIONS do
    table.remove(AWASavedSessionsDB.history)
  end

  return historyId
end

local function isHistoryArchived(historyId)
  if not historyId or not AWASavedSessionsDB or type(AWASavedSessionsDB.sessions) ~= "table" then
    return false
  end
  for _, sess in ipairs(AWASavedSessionsDB.sessions) do
    if sess.sourceHistoryId == historyId then
      return true
    end
  end
  return false
end

local function hideReminderPopup()
  if AWA.UI then AWA.UI.hideReminder() end
end

local function startSession()
  if state.isRunning and state.isPaused then
    state.isPaused = false
    state.runStartedAt = GetTime()
    syncLayerSwapBaseline()
    AWA.trackLocation(0)
    persistActiveRunState()
  elseif not state.isRunning then
    state.isRunning = true
    state.isPaused = false
    state.runStartedAt = GetTime()
    state.pendingSave = false
    syncLayerSwapBaseline()
    AWA.trackLocation(0)
    persistActiveRunState()
  end
  hideReminderPopup()
  refreshUI()
end

local function pauseSession()
  if state.isRunning and not state.isPaused then
    pollLayerSwapMoves()
    state.elapsedSeconds = getElapsedSeconds()
    state.isPaused = true
    state.runStartedAt = nil
    persistActiveRunState()
  end
  refreshUI()
end

local function resumeSession()
  if state.isRunning and state.isPaused then
    startSession()
    return
  end
  refreshUI()
end

local function togglePauseSession()
  if not state.isRunning then return end
  if state.isPaused then
    resumeSession()
  else
    pauseSession()
  end
end

local function stopSession()
  if state.isRunning then
    pollLayerSwapMoves()
    state.elapsedSeconds = getElapsedSeconds()
    state.isRunning = false
    state.isPaused = false
    state.runStartedAt = nil
  end
  if state.elapsedSeconds > 0 or getTotalCollected() > 0 then
    recordHistorySession(state.elapsedSeconds, state.sessionCounts)
    state.pendingSave = true
  end
  persistActiveRunState()
  refreshUI()
end

local function resetSession()
  pollLayerSwapMoves()
  local currentElapsed = getElapsedSeconds()
  if currentElapsed > 0 or getTotalCollected() > 0 then
    recordHistorySession(currentElapsed, state.sessionCounts)
  end
  state.isRunning = false
  state.isPaused = false
  state.elapsedSeconds = 0
  state.runStartedAt = nil
  state.sessionSwaps = 0
  state.sessionNote = ""
  state.sessionPlaces = {}
  state.lsLastMoveEpoch = nil
  state.lsLastMoveCount = nil
  state.sessionCounts = {}
  state.pendingSave = false
  state.activeHistoryId = nil
  persistActiveRunState()
  refreshUI()
end

local function saveCurrentSession(customName)
  ensureSavedDB()
  local currentElapsed = getElapsedSeconds()
  local historyId = recordHistorySession(currentElapsed, state.sessionCounts)
  local items, totalCount, totalElapsed = buildSessionSnapshot(currentElapsed, state.sessionCounts)
  local trimmed = trimString(customName)
  local nextId = AWASavedSessionsDB.lastSessionId + 1
  AWASavedSessionsDB.lastSessionId = nextId

  if trimmed == "" then
    trimmed = string.format(L["Gathering Session #%d"], nextId)
  end

  local sessionRecord = {
    id = nextId,
    name = trimmed,
    durationSeconds = totalElapsed,
    totalCollected = totalCount,
    createdAt = date("%Y-%m-%d %H:%M"),
    items = items,
    sourceHistoryId = historyId,
    layerSwaps = state.sessionSwaps or 0,
    note = state.sessionNote or "",
    places = AWA.Location.copy(state.sessionPlaces),
  }

  table.insert(AWASavedSessionsDB.sessions, 1, sessionRecord)
  state.selectedSessionId = nextId
  state.isPaused = false
  state.sessionSwaps = 0
  state.sessionNote = ""
  state.sessionPlaces = {}
  state.lsLastMoveEpoch = nil
  state.lsLastMoveCount = nil
  state.isRunning = false
  state.elapsedSeconds = 0
  state.runStartedAt = nil
  state.sessionCounts = {}
  state.pendingSave = false
  state.activeHistoryId = nil
  state.activeTab, state.sessionList = "sessions", "saved"
  AWASavedSessionsDB.activeRun = nil
  refreshUI()
end

local function archiveHistorySession(historyId)
  ensureSavedDB()
  if isHistoryArchived(historyId) then return end

  local found = nil
  for _, entry in ipairs(AWASavedSessionsDB.history) do
    if entry.id == historyId then
      found = entry
      break
    end
  end
  if not found then return end

  local nextId = AWASavedSessionsDB.lastSessionId + 1
  AWASavedSessionsDB.lastSessionId = nextId

  local copiedItems = {}
  if type(found.items) == "table" then
    for _, item in ipairs(found.items) do
      table.insert(copiedItems, {
        name = item.name,
        category = item.category,
        count = item.count,
      })
    end
  end

  local savedRecord = {
    id = nextId,
    name = found.name or string.format(L["Gathering Run #%d"], historyId),
    durationSeconds = found.durationSeconds or 0,
    totalCollected = found.totalCollected or 0,
    createdAt = found.createdAt or date("%Y-%m-%d %H:%M"),
    items = copiedItems,
    sourceHistoryId = historyId,
    layerSwaps = tonumber(found.layerSwaps) or 0,
    note = type(found.note) == "string" and found.note or "",
    places = AWA.Location.copy(found.places),
  }

  table.insert(AWASavedSessionsDB.sessions, 1, savedRecord)
  state.selectedSessionId = nextId
  refreshUI()
end

local function deleteHistorySession(historyId)
  ensureSavedDB()
  for idx, entry in ipairs(AWASavedSessionsDB.history) do
    if entry.id == historyId then
      table.remove(AWASavedSessionsDB.history, idx)
      if state.activeHistoryId == historyId then
        state.activeHistoryId = nil
      end
      break
    end
  end
  refreshUI()
end

local function renameSavedSession(sessionId, newName)
  ensureSavedDB()
  local trimmed = trimString(newName)
  for _, sess in ipairs(AWASavedSessionsDB.sessions) do
    if sess.id == sessionId then
      if trimmed ~= "" then
        sess.name = trimmed
      else
        sess.name = string.format(L["Gathering Session #%d"], sess.id)
      end
      break
    end
  end
  state.editingSessionId = nil
  refreshUI()
end

local function findRecord(kind, id)
  ensureSavedDB()
  local list = (kind == "history") and AWASavedSessionsDB.history or AWASavedSessionsDB.sessions
  for _, entry in ipairs(list) do
    if entry.id == id then return entry end
  end
  return nil
end

local function getNoteFor(kind, id)
  if kind == "live" then return state.sessionNote or "" end
  local rec = findRecord(kind, id)
  return rec and rec.note or ""
end

local function setNoteFor(kind, id, text)
  local note = trimNote(text)
  if kind == "live" then
    state.sessionNote = note
    persistActiveRunState()
    -- keep the matching auto-history entry in sync
    if state.activeHistoryId then
      local rec = findRecord("history", state.activeHistoryId)
      if rec then rec.note = note end
    end
  else
    local rec = findRecord(kind, id)
    if rec then rec.note = note end
    if kind == "history" and id == state.activeHistoryId then
      state.sessionNote = note
      persistActiveRunState()
    end
  end
  refreshUI()
end

local function countMergeSelected()
  local count = 0
  if type(AWASavedSessionsDB) ~= "table" or type(AWASavedSessionsDB.sessions) ~= "table" then
    return 0
  end
  for _, sess in ipairs(AWASavedSessionsDB.sessions) do
    if state.mergeSelected[sess.id] then
      count = count + 1
    end
  end
  return count
end

-- bag scans have no timer, so they can't be merged into a gathering session
function AWA.countMergeable()
  local n = 0
  for _, sess in ipairs(AWASavedSessionsDB.sessions) do
    if sess.kind ~= "bagscan" then n = n + 1 end
  end
  return n
end

local function toggleMergeSelection(sessionId)
  if state.mergeSelected[sessionId] then
    state.mergeSelected[sessionId] = nil
  else
    state.mergeSelected[sessionId] = true
  end
  refreshUI()
end

local function mergeSelectedSessions(customName)
  ensureSavedDB()
  local sessions = AWASavedSessionsDB.sessions
  local combinedCounts = {}
  local combinedCategories = {}
  local combinedDuration = 0
  local combinedSwaps = 0
  local combinedNotes = {}
  local combinedPlaces = {}
  local mergedCount = 0
  local remaining = {}

  for _, sess in ipairs(sessions) do
    if state.mergeSelected[sess.id] and sess.kind ~= "bagscan" then
      AWA.Location.merge(combinedPlaces, sess.places)
      mergedCount = mergedCount + 1
      combinedDuration = combinedDuration + math.max(0, math.floor(sess.durationSeconds or 0))
      combinedSwaps = combinedSwaps + (tonumber(sess.layerSwaps) or 0)
      if type(sess.note) == "string" and sess.note ~= "" then
        table.insert(combinedNotes, sess.note)
      end
      if type(sess.items) == "table" then
        for _, entry in ipairs(sess.items) do
          if entry and entry.name and (entry.count or 0) > 0 then
            combinedCounts[entry.name] = (combinedCounts[entry.name] or 0) + entry.count
            combinedCategories[entry.name] = entry.category
          end
        end
      end
    else
      table.insert(remaining, sess)
    end
  end

  if mergedCount < 2 then
    return
  end

  local items, totalCount, totalDuration = buildSessionSnapshot(combinedDuration, combinedCounts, combinedCategories)
  local nextId = AWASavedSessionsDB.lastSessionId + 1
  AWASavedSessionsDB.lastSessionId = nextId

  local trimmed = trimString(customName)
  if trimmed == "" then
    trimmed = string.format(L["Combined run (%d runs)"], mergedCount)
  end

  local mergedRecord = {
    id = nextId,
    name = trimmed,
    durationSeconds = totalDuration,
    totalCollected = totalCount,
    createdAt = date("%Y-%m-%d %H:%M"),
    items = items,
    layerSwaps = combinedSwaps,
    note = trimNote(table.concat(combinedNotes, " | ")),
    places = #combinedPlaces > 0 and combinedPlaces or nil,
  }

  table.insert(remaining, 1, mergedRecord)
  AWASavedSessionsDB.sessions = remaining
  state.selectedSessionId = nextId
  state.mergeMode = false
  state.mergeSelected = {}
  refreshUI()
end

local function deleteSavedSession(sessionId)
  ensureSavedDB()
  for idx, sess in ipairs(AWASavedSessionsDB.sessions) do
    if sess.id == sessionId then
      table.remove(AWASavedSessionsDB.sessions, idx)
      if state.selectedSessionId == sessionId then
        state.selectedSessionId = nil
      end
      if state.editingSessionId == sessionId then
        state.editingSessionId = nil
      end
      state.mergeSelected[sessionId] = nil
      break
    end
  end
  if AWA.countMergeable() < 2 then
    state.mergeMode = false
    state.mergeSelected = {}
  end
  refreshUI()
end

-- Notes where the player is while a session runs; n = items just gathered there.
function AWA.trackLocation(n)
  if AWA.isDemoMode and AWA.isDemoMode() then return end
  AWA.Location.track(state.sessionPlaces, AWA.Location.current(), n)
end

-- "SCAN BAGS": saves every raw material in the bags as an entry of its own in Saved Sessions.
-- It has no timer, no swaps and no location, because nothing was gathered in that moment.
function AWA.saveBagScan()
  ensureSavedDB()
  local counts = (AWA.isDemoMode and AWA.isDemoMode()) and AWA.demoBagCounts() or scanBagCountsByName()
  local items, total = buildSessionSnapshot(0, counts)
  if total == 0 then
    say(L["No raw materials in your bags."])
    return nil
  end
  local nextId = AWASavedSessionsDB.lastSessionId + 1
  AWASavedSessionsDB.lastSessionId = nextId
  table.insert(AWASavedSessionsDB.sessions, 1, {
    id = nextId,
    kind = "bagscan",
    name = L["Manual Scan of Bags"],
    durationSeconds = 0,
    totalCollected = total,
    createdAt = date("%Y-%m-%d %H:%M"),
    items = items,
    layerSwaps = 0,
    note = "",
  })
  state.selectedSessionId = nextId
  state.activeTab, state.sessionList = "sessions", "saved"
  say(string.format(L["Bags scanned. %d raw materials are saved under Sessions."], total))
  refreshUI()
  return nextId
end

-------------------------------------------------------------------------------
-- v2.0.0: session valuation helpers (AH prices -> best of raw / smelted)
-------------------------------------------------------------------------------
local VENDOR_HEX = "|cff9fb4ff"
local pricingVersion = 0
local function bumpPricing()
  pricingVersion = pricingVersion + 1
end

local function formatValue(copper, isVendor)
  if not AWA.Pricing then return "-" end
  if copper == nil then return L["No price yet"] end
  if isVendor and getSettings().vendorHighlight ~= false then
    return VENDOR_HEX .. AWA.Pricing.formatMoney(copper, true) .. "*|r"
  end
  return AWA.Pricing.formatMoney(copper)
end

local function formatSignedValue(copper)
  if not AWA.Pricing or copper == nil then return "-" end
  if copper > 0 then return "|cff34d399+" .. AWA.Pricing.formatMoney(copper, true) .. "|r" end
  if copper < 0 then return "|cfff87171" .. AWA.Pricing.formatMoney(copper, true) .. "|r" end
  return AWA.Pricing.formatMoney(0, true)
end

local liveValueCache = { key = nil, res = nil }
local function getLiveValuation()
  if not AWA.Pricing then return nil end
  local total, types = getTotalCollected()
  local key = total .. ":" .. types .. ":" .. pricingVersion
  if liveValueCache.key ~= key then
    local counts = {}
    for k, v in pairs(state.sessionCounts) do
      if v and v > 0 then counts[k] = v end
    end
    liveValueCache.key = key
    liveValueCache.res = AWA.Pricing.evaluateCounts(counts)
  end
  return liveValueCache.res
end

local recordValueCache = setmetatable({}, { __mode = "k" })
local function getRecordValuation(rec)
  if not AWA.Pricing or type(rec) ~= "table" then return nil end
  local c = recordValueCache[rec]
  local n = rec.totalCollected or 0
  if c and c.v == pricingVersion and c.n == n then return c.res end
  local res = AWA.Pricing.evaluateCounts(AWA.Pricing.countsFromRecord(rec))
  recordValueCache[rec] = { v = pricingVersion, n = n, res = res }
  return res
end

-- v3.0.0: Gold/hour of a saved/history record = best session value / active time.
-- durationSeconds is the session timer, so paused time is never counted.
-- Returns copper per hour (or nil) and whether the value rests on vendor prices only.
local GPH_MIN_SECONDS = 60
local function getRecordGoldPerHour(rec)
  if type(rec) ~= "table" then return nil end
  local secs = tonumber(rec.durationSeconds) or 0
  if secs < GPH_MIN_SECONDS then return nil end
  local res = getRecordValuation(rec)
  if not res or #res.rows == 0 or res.totalBest == nil then return nil end
  if res.noScan and not res.vendorUsed then return nil end
  return math.floor(res.totalBest * 3600 / secs + 0.5), res.noScan and true or false
end

local function skillNote(res)
  local st = res and res.opts and res.opts.skillState
  if st == "none" then
    return L["No Mining skill found, so all ore counts as raw. You can set your skill under Settings, Prices and smelting."]
  elseif st == "unknown" then
    return L["AWA could not read your Mining skill, so it uses all recipes. You can set it under Settings, Prices and smelting."]
  end
  return nil
end

local function reminderStartAction()
  if state.isRunning and state.isPaused then
    resumeSession()
  elseif not state.isRunning then
    -- a stopped session (already in History) is closed first, then a fresh one starts
    if getElapsedSeconds() > 0 or getTotalCollected() > 0 then
      resetSession()
    end
    startSession()
  end
  hideReminderPopup()
end

local function isInCombat()
  return (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
end

local function maybeRemindToStart(skill)
  local st = getSettings()
  if not st.reminderEnabled then return end
  if isSessionTicking() then return end
  if skill and not isSkillTracked(skill) then return end
  if isInCombat() then return end
  if AWA.UI.reminderShown() then return end
  local now = time()
  local cooldown = math.max(1, tonumber(st.reminderCooldownMin) or 5) * 60
  local last = tonumber(AWASavedSessionsDB.reminderLastAt) or 0
  if now - last < cooldown then return end
  AWASavedSessionsDB.reminderLastAt = now
  AWA.UI.showReminder(skill)
end

-- Gathering spell detection (spell IDs + localized names resolved at runtime)
local GATHER_SPELL_IDS = {
  mining = { 2575, 2576, 3564, 10248, 195122 },   -- Mining (Classic ranks + modern gather spell)
  herbalism = { 2366, 2368, 3570, 11993 },          -- Herb Gathering (Classic ranks)
}
local GATHER_FALLBACK_NAMES = {
  mining = { "Mining", "Bergbau" },
  herbalism = { "Herb Gathering", "Kräutersammeln", "Kräuterkunde" },
}
local gatherIdMap, gatherNameMap

local function getSpellNameSafe(spellID)
  if C_Spell and C_Spell.GetSpellName then
    local ok, n = pcall(C_Spell.GetSpellName, spellID)
    if ok and type(n) == "string" and not isSecret(n) then return n end
  end
  if C_Spell and C_Spell.GetSpellInfo then
    local ok, info = pcall(C_Spell.GetSpellInfo, spellID)
    if ok and type(info) == "table" and type(info.name) == "string" and not isSecret(info.name) then return info.name end
  end
  if GetSpellInfo then
    local ok, n = pcall(GetSpellInfo, spellID)
    if ok and type(n) == "string" and not isSecret(n) then return n end
  end
  return nil
end

local function buildGatherMaps()
  gatherIdMap, gatherNameMap = {}, {}
  for skill, ids in pairs(GATHER_SPELL_IDS) do
    for _, id in ipairs(ids) do
      gatherIdMap[id] = skill
      local n = getSpellNameSafe(id)
      if n then gatherNameMap[n] = skill end
    end
  end
  for skill, names in pairs(GATHER_FALLBACK_NAMES) do
    for _, n in ipairs(names) do
      if not gatherNameMap[n] then gatherNameMap[n] = skill end
    end
  end
end

local function classifyGatherSpell(spellID)
  if type(spellID) ~= "number" or isSecret(spellID) then return nil end
  if not gatherIdMap then buildGatherMaps() end
  if gatherIdMap[spellID] then return gatherIdMap[spellID] end
  local n = getSpellNameSafe(spellID)
  return n and gatherNameMap[n] or nil
end

-- =====================================================================
-- Locale-independent loot parsing (LOOT_ITEM_SELF* global strings -> Lua patterns)
-- =====================================================================
local lootPatterns

local function globalFormatToPattern(fmt)
  local p = string.gsub(fmt, "([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1")
  p = string.gsub(p, "%%%%%d%%%$s", "(.+)")
  p = string.gsub(p, "%%%%%d%%%$d", "(%%d+)")
  p = string.gsub(p, "%%%%s", "(.+)")
  p = string.gsub(p, "%%%%d", "(%%d+)")
  return "^" .. p .. "$"
end

local function buildLootPatterns()
  lootPatterns = {}
  local defs = {
    { _G.LOOT_ITEM_SELF_MULTIPLE or "You receive loot: %sx%d.", true },
    { _G.LOOT_ITEM_PUSHED_SELF_MULTIPLE or "You receive item: %sx%d.", true },
    { _G.LOOT_ITEM_SELF or "You receive loot: %s.", false },
    { _G.LOOT_ITEM_PUSHED_SELF or "You receive item: %s.", false },
  }
  for _, d in ipairs(defs) do
    if type(d[1]) == "string" and not isSecret(d[1]) then
      table.insert(lootPatterns, { pattern = globalFormatToPattern(d[1]), multi = d[2] })
    end
  end
end

-- Returns itemLink, quantity for the player's own loot messages, or nil.
local function parseSelfLoot(msg)
  if not lootPatterns then buildLootPatterns() end
  for _, lp in ipairs(lootPatterns) do
    local a, b = string.match(msg, lp.pattern)
    if a then
      if lp.multi then
        -- positional formats (e.g. "%2$d ... %1$s") can swap the capture order
        if not string.find(a, "|H", 1, true) and b and string.find(b, "|H", 1, true) then
          a, b = b, a
        end
        return a, tonumber(b) or 1
      end
      return a, 1
    end
  end
  return nil
end

local function catalogItemFromLink(link)
  local id = tonumber(string.match(link, "|Hitem:(%d+)"))
  local item = id and AWA.CATALOG_BY_ID[id]
  if not item then
    local name = string.match(link, "|h%[(.-)%]|h")
    item = name and AWA.CATALOG_BY_NAME[name]
  end
  return item
end

AWA._parseSelfLoot = parseSelfLoot           -- exposed for testing
AWA._catalogItemFromLink = catalogItemFromLink

-------------------------------------------------------------------------------
-- v2.1.0: Demo mode (for screenshots). Shows made-up sessions, history and AH prices.
-- The real saved data is put aside while demo mode is on and put back when it is switched
-- off, at logout and at /reload, so demo data is never saved. AWA sends nothing anywhere.
-------------------------------------------------------------------------------
local demo = { on = false }

-- session fields of `state` that are put aside while demo mode is on
local DEMO_STATE_KEYS = {
  "isRunning", "isPaused", "sessionSwaps", "sessionNote", "sessionPlaces", "lsLastMoveEpoch", "lsLastMoveCount",
  "elapsedSeconds", "runStartedAt", "sessionCounts", "pendingSave", "selectedSessionId",
  "editingSessionId", "activeHistoryId", "mergeMode", "mergeSelected",
}

local function isDemoMode() return demo.on end
AWA.isDemoMode = isDemoMode

-- made-up runs: name, minutes, layer swaps, note, items
local DEMO_RUNS = {
  { "Thorium loop, Un'Goro", 52, 4, "Quiet layer, lots of Rich Thorium.",
    { ["Thorium Ore"] = 46, ["Dense Stone"] = 31, ["Pitchblende"] = 7, ["Star Ruby"] = 3, ["Large Opal"] = 2,
      ["Blue Sapphire"] = 1, ["Huge Emerald"] = 1, ["Arcane Crystal"] = 1 } },
  { "Felwood herbs", 38, 2, "",
    { ["Gromsblood"] = 24, ["Dreamfoil"] = 18, ["Plaguebloom"] = 9, ["Mountain Silversage"] = 6, ["Demonsage"] = 3 } },
  { "Burning Steppes, mixed", 61, 5, "Dark Iron at the end, smelt in BRD.",
    { ["Thorium Ore"] = 22, ["Mithril Ore"] = 18, ["Dark Iron Ore"] = 16, ["Truesilver Ore"] = 5, ["Dense Stone"] = 12,
      ["Solid Stone"] = 9, ["Black Diamond"] = 2, ["Star Ruby"] = 1 } },
  { "Hyjal Heavy Thorium", 44, 6, "",
    { ["Heavy Thorium Ore"] = 28, ["Torbernite"] = 4, ["Pitchblende"] = 6, ["Dense Stone"] = 10 } },
  { "Winterspring, Icecap", 47, 3, "",
    { ["Icecap"] = 21, ["Mountain Silversage"] = 8, ["Golden Sansam"] = 4, ["Black Lotus"] = 1 } },
  { "Tanaris Mithril", 33, 1, "",
    { ["Mithril Ore"] = 31, ["Truesilver Ore"] = 4, ["Solid Stone"] = 22, ["Aquamarine"] = 2, ["Citrine"] = 3 } },
}

-- made-up AH prices in copper (anything not listed gets a price from its item id)
local DEMO_PRICES = {
  ["Thorium Ore"] = 1850, ["Heavy Thorium Ore"] = 4200, ["Mithril Ore"] = 1400, ["Truesilver Ore"] = 4500,
  ["Dark Iron Ore"] = 2600, ["Pitchblende"] = 6200, ["Dense Stone"] = 900, ["Solid Stone"] = 450,
  ["Star Ruby"] = 9500, ["Large Opal"] = 11000, ["Blue Sapphire"] = 14500, ["Huge Emerald"] = 26000,
  ["Arcane Crystal"] = 360000, ["Black Diamond"] = 2400, ["Torbernite"] = 18000, ["Aquamarine"] = 6800,
  ["Citrine"] = 5200, ["Gromsblood"] = 3100, ["Dreamfoil"] = 2900, ["Plaguebloom"] = 2300,
  ["Mountain Silversage"] = 5400, ["Demonsage"] = 7700, ["Icecap"] = 3600, ["Golden Sansam"] = 2700,
  ["Black Lotus"] = 420000, ["Thorium Bar"] = 2300, ["Heavy Thorium Bar"] = 6900, ["Mithril Bar"] = 1500,
  ["Truesilver Bar"] = 5300, ["Dark Iron Bar"] = 26000, ["Azerothium Bar"] = 16000, ["Coal"] = 650,
}

-- made-up places of the demo runs (same order): mapID, continent, zone, subzone, x, y
AWA.DEMO_PLACES = {
  { 1449, "Kalimdor", "Un'Goro Crater", "Fire Plume Ridge", 52.1, 48.3 },
  { 1448, "Kalimdor", "Felwood", "Irontree Woods", 48.6, 24.9 },
  { 1428, "Eastern Kingdoms", "Burning Steppes", "Dreadmaul Rock", 79.4, 45.2 },
  { nil, "Kalimdor", "Mount Hyjal", nil, 41.7, 62.0 },
  { 1452, "Kalimdor", "Winterspring", "Frostwhisper Gorge", 60.8, 76.5 },
  { 1446, "Kalimdor", "Tanaris", "Lost Rigger Cove", 72.3, 47.1 },
}
function AWA.demoPlace(i, n, at)
  local d = AWA.DEMO_PLACES[i]
  return { { mapID = d[1], continent = d[2], zone = d[3], sub = d[4], x = d[5], y = d[6], n = n, t = at } }
end

AWA.demoBagCounts = function()
  return { ["Thorium Ore"] = 60, ["Mithril Ore"] = 24, ["Dense Stone"] = 18, ["Dreamfoil"] = 14, ["Star Ruby"] = 2 }
end

local function demoCounts(list)
  local counts = {}
  for name, qty in pairs(list) do counts[name] = qty end
  return counts
end

local function buildDemoDB(real)
  local now = time()
  local db = {
    settings = real.settings,           -- the same table: settings changed in demo mode are kept
    isOpen = real.isOpen,
    isCollapsed = real.isCollapsed,
    activeTab = real.activeTab,
    sessions = {},
    history = {},
    market = {},
    dbVersion = DB_VERSION,
  }
  for i, run in ipairs(DEMO_RUNS) do
    local items, total = buildSessionSnapshot(run[2] * 60, demoCounts(run[5]))
    local at = date("%Y-%m-%d %H:%M", now - i * 86400 - (i * 3700) % 20000)
    table.insert(db.history, {
      id = #DEMO_RUNS - i + 1, name = run[1], durationSeconds = run[2] * 60, totalCollected = total,
      createdAt = at, items = items, layerSwaps = run[3], note = run[4], places = AWA.demoPlace(i, total, now),
    })
    if i <= 3 then
      table.insert(db.sessions, {
        id = 4 - i, name = run[1], durationSeconds = run[2] * 60, totalCollected = total, createdAt = at,
        items = items, sourceHistoryId = #DEMO_RUNS - i + 1, layerSwaps = run[3], note = run[4],
        places = AWA.demoPlace(i, total, now),
      })
    end
  end
  db.lastHistoryId = #DEMO_RUNS
  db.lastSessionId = 3

  -- prices and 20 days of scans with a gentle wave, so Trends has something to draw
  local store = { prices = {}, history = {}, lastScanAt = now - 1800 }
  for _, item in ipairs(AWA.MARKET_ITEMS or AWA.ITEMS) do
    if item.itemId then
      local base = DEMO_PRICES[item.name] or (300 + (item.itemId * 37) % 4700)
      local list = {}
      for d = 19, 0, -1 do
        local wave = 1 + 0.12 * math.sin((d + item.itemId % 7) * 0.7) + 0.04 * (((item.itemId + d) * 13) % 5 - 2)
        list[#list + 1] = { t = now - d * 86400 - 1800, p = math.max(1, math.floor(base * wave)), q = 5 + (item.itemId + d) % 40 }
      end
      store.history[item.itemId] = list
      store.prices[item.itemId] = { p = list[#list].p, q = list[#list].q, t = list[#list].t }
    end
  end
  db.market[AWA.Pricing and AWA.Pricing.getRealmKey() or "?"] = store

  -- a live session that is running: 27 minutes in, a few things looted
  db.activeRun = {
    isRunning = true, isPaused = false, sessionSwaps = 2, note = "Demo run, Silithus loop",
    places = { { mapID = 1451, continent = "Kalimdor", zone = "Silithus", sub = "The Crystal Vale", x = 26.4, y = 13.8,
      n = 37, t = now } },
    elapsedSeconds = 27 * 60 + 14, savedEpoch = now, pendingSave = false,
    sessionCounts = { ["Thorium Ore"] = 19, ["Dense Stone"] = 11, ["Pitchblende"] = 3, ["Star Ruby"] = 1,
      ["Large Opal"] = 1, ["Elemental Earth"] = 2 },
  }
  return db
end

-- Turns demo mode on or off. Returns false and a reason when it cannot be turned on now.
local function setDemoMode(on)
  on = on and true or false
  if on == demo.on then return true end
  ensureSavedDB()
  if on then
    if isSessionTicking() then
      return false, L["Pause or stop your run first, then switch on the sample data."]
    end
    if AWA.Pricing and AWA.Pricing.isScanning() then
      return false, L["Wait until the auction house scan is done, then switch on the sample data."]
    end
    persistActiveRunState()
    demo.realDB = AWASavedSessionsDB
    demo.saved = {}
    for _, k in ipairs(DEMO_STATE_KEYS) do demo.saved[k] = state[k] end
    AWASavedSessionsDB = buildDemoDB(demo.realDB)
    demo.on = true
    state.sessionCounts, state.mergeSelected = {}, {}
    state.sessionPlaces = {}
    state.mergeMode, state.selectedSessionId, state.editingSessionId = false, nil, nil
    restoreActiveRunState()
    state.lsLastMoveEpoch, state.lsLastMoveCount = nil, nil
    say(L["Sample data is on. Nothing you do now is saved."])
  else
    local fake = AWASavedSessionsDB
    AWASavedSessionsDB = demo.realDB
    if type(fake) == "table" then
      AWASavedSessionsDB.isOpen = fake.isOpen
      AWASavedSessionsDB.isCollapsed = fake.isCollapsed
      AWASavedSessionsDB.activeTab = fake.activeTab
    end
    for _, k in ipairs(DEMO_STATE_KEYS) do state[k] = demo.saved[k] end
    demo.realDB, demo.saved, demo.on = nil, nil, false
    say(L["Sample data is off. Your own data is back."])
  end
  bumpPricing()
  refreshUI()
  return true
end

local function applyAllSettings()
  bumpPricing()
  if AWA.Pricing then AWA.Pricing.prune() end
  AWA.UI.applySettings()
end

-- used by the Options > AddOns page, the minimap button and the addon compartment
AWA.toggleMain = function() AWA.UI.show() end
AWA.openSettings = function(page)
  ensureSavedDB()
  state.isCollapsed, AWASavedSessionsDB.isCollapsed = false, false
  state.activeTab = "settings"
  if page and AWA.Settings then AWA.Settings.page = page end
  AWA.UI.show(true)
end
AWA.openMain = function()
  ensureSavedDB()
  state.isCollapsed, AWASavedSessionsDB.isCollapsed = false, false
  state.activeTab = "home"
  AWA.UI.show(true)
end

-- the game's addon compartment (the TOC names this function)
function AWA_OnAddonCompartmentClick() AWA.UI.show() end

-- Settings > Delete everything: runs, history and prices. The settings stay.
function AWA.Core.deleteEverything()
  if isDemoMode() then return end
  local db = AWASavedSessionsDB
  db.sessions, db.history, db.market = {}, {}, {}
  db.lastSessionId, db.lastHistoryId, db.activeRun = 0, 0, nil
  state.isRunning, state.isPaused, state.pendingSave, state.runStartedAt = false, false, false, nil
  state.elapsedSeconds, state.sessionSwaps, state.sessionNote = 0, 0, ""
  state.sessionCounts, state.sessionPlaces, state.mergeSelected, state.mergeMode = {}, {}, {}, false
  state.activeHistoryId, state.selectedSessionId, state.selectedHistoryId, state.calcSource = nil, nil, nil, nil
  bumpPricing()
  refreshUI()
end

-- Event Listener & Always-Active Background Timer Frame
-- (Always shown so timing and loot counting never stop when AWAMainFrame is closed)
local eventFrame = CreateFrame("Frame")
eventFrame:Show()
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_LOGOUT")
eventFrame:RegisterEvent("PLAYER_LOGIN")
eventFrame:RegisterEvent("PLAYER_LEAVING_WORLD")
eventFrame:RegisterEvent("CHAT_MSG_LOOT")
eventFrame:RegisterEvent("BAG_UPDATE_DELAYED")
eventFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
eventFrame:RegisterEvent("GET_ITEM_INFO_RECEIVED")
-- v2.0.0: Auction House events (pcall: a client build may not know every name)
local AH_EVENT_SET = {}
if AWA.Pricing then
  for _, ev in ipairs(AWA.Pricing.EVENTS) do
    AH_EVENT_SET[ev] = true
    pcall(eventFrame.RegisterEvent, eventFrame, ev)
  end
end
-- Events LayerSwap itself reacts to. Registered one by one inside pcall because a client
-- build may not know every event name (an unknown name would raise an error).
local LAYERSWAP_EVENTS = { "SHARD_TRANSFER", "GROUP_JOINED", "GROUP_LEFT", "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA" }
local LAYERSWAP_EVENT_SET = {}
for _, ev in ipairs(LAYERSWAP_EVENTS) do
  LAYERSWAP_EVENT_SET[ev] = true
  pcall(eventFrame.RegisterEvent, eventFrame, ev)
end
if eventFrame.RegisterUnitEvent then
  eventFrame:RegisterUnitEvent("UNIT_SPELLCAST_START", "player")
  eventFrame:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
else
  eventFrame:RegisterEvent("UNIT_SPELLCAST_START")
  eventFrame:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
end

local tickAcc = 0
local pollAcc = 0
local locAcc = 0
local namesDirty = false
eventFrame:SetScript("OnUpdate", function(_, elapsed)
  tickAcc = tickAcc + elapsed
  pollAcc = pollAcc + elapsed
  locAcc = locAcc + elapsed

  -- every 2 seconds: remember the zone and spot of the running session, show where we are
  if locAcc >= 2 then
    locAcc = 0
    if isSessionTicking() then AWA.trackLocation(0) end
    if windowShown() then AWA.UI.refreshLocation() end
  end

  -- safety read of confirmed layer swaps (LayerSwapDB move history) every 10 seconds, in case
  -- an event was missed; the normal reads are triggered by the events registered above
  if pollAcc >= 10 then
    pollAcc = 0
    tryHookLayerSwap()
    if pollLayerSwapMoves() then refreshSoon() end
  end

  if tickAcc >= 0.25 then
    tickAcc = 0
    if not windowShown() then return end
    if namesDirty or AWA.Core.dirty then
      namesDirty, AWA.Core.dirty = false, false
      refreshUI()
    else
      AWA.UI.tick()
    end
  end
end)

eventFrame:SetScript("OnEvent", function(_, event, arg1, arg2, arg3)
  if event == "ADDON_LOADED" and arg1 == ADDON_NAME then
    ensureSavedDB()
    if AWA.Pricing then
      AWA.Pricing.getSettings = getSettings
      AWA.Pricing.displayName = displayNameForSaved
      AWA.Pricing.say = say
      AWA.Pricing.onChange = function()
        bumpPricing()
        refreshSoon()
      end
      AWA.Pricing.prune()
    end
    restoreActiveRunState()
    if state.isRunning and state.lsLastMoveEpoch == nil then
      syncLayerSwapBaseline() -- running session from an older save: only count swaps from now on
    end
    tryHookLayerSwap()
    requestItemNames()
    return
  end

  if event == "PLAYER_LEAVING_WORLD" then
    AWA.Core.leavingWorld = true -- the window is hidden by the game, not closed by the player
    return
  end

  if event == "PLAYER_LOGIN" then
    if AWA.Options then AWA.Options.register() end
    applyAllSettings()
    if not AWASavedSessionsDB.setupDone then
      if not isInCombat() then AWA.UI.show(true) end
    elseif AWASavedSessionsDB.isOpen then
      AWA.UI.show(true)
    end
    return
  end

  if event == "PLAYER_LOGOUT" then
    -- demo data is never saved: put the real data back before the game writes it
    if isDemoMode() then setDemoMode(false) end
    persistActiveRunState()
    return
  end

  if LAYERSWAP_EVENT_SET[event] then
    if event == "PLAYER_ENTERING_WORLD" then
      AWA.Core.leavingWorld = false
      tryHookLayerSwap()
      checkLayerSwapTaintLater()
    end
    scheduleLayerSwapReads()
    return
  end

  if AH_EVENT_SET[event] then
    if AWA.Pricing then AWA.Pricing.onEvent(event, arg1) end
    if event == "AUCTION_HOUSE_SHOW" or event == "AUCTION_HOUSE_CLOSED" then
      refreshSoon()
    end
    return
  end

  if event == "PLAYER_REGEN_DISABLED" then
    hideReminderPopup()
    return
  end

  if event == "GET_ITEM_INFO_RECEIVED" then
    -- only re-render when one of our catalog items finished loading (localized names)
    if type(arg1) == "number" and not isSecret(arg1) and (AWA.CATALOG_BY_ID[arg1] or (AWA.MARKET_BY_ID and AWA.MARKET_BY_ID[arg1])) then
      namesDirty = true
      bumpPricing() -- vendor prices may have arrived
    end
    return
  end

  if event == "UNIT_SPELLCAST_START" or event == "UNIT_SPELLCAST_SUCCEEDED" then
    if isSecret(arg1) or arg1 ~= "player" then return end
    if isSessionTicking() or isDemoMode() then return end
    local skill = classifyGatherSpell(arg3)
    if skill then
      maybeRemindToStart(skill)
    end
    return
  end

  if event == "CHAT_MSG_LOOT" then
    if isSecret(arg1) or type(arg1) ~= "string" then return end
    if isDemoMode() then return end -- demo mode never counts real loot into made-up data
    local link, qty = parseSelfLoot(arg1)
    if not link then return end
    local item = catalogItemFromLink(link)
    if not item or not isItemTracked(item) then return end
    if isSessionTicking() then
      state.sessionCounts[item.name] = (state.sessionCounts[item.name] or 0) + (qty or 1)
      AWA.trackLocation(qty or 1)
      persistActiveRunState()
      refreshSoon()
    elseif getSettings().reminderOnLoot then
      maybeRemindToStart(item.skill)
    end
    return
  end

  if event == "BAG_UPDATE_DELAYED" then refreshSoon() end
end)

local function printHelp()
  say(string.format(L["Version %s. Commands:"], AWA_VERSION))
  for _, l in ipairs({
    L["/awa: open or close the window"],
    L["/awa start, pause, resume, stop, reset"],
    L["/awa mini: switch between the big and the small window"],
    L["/awa bags: save what the raw materials in your bags are worth"],
    L["/awa scan: scan the auction house while it is open"],
    L["/awa swap: ask LayerSwap for another layer"],
    L["/awa note <text>: write a note for this run"],
    L["/awa calc, trends, settings: open that page"],
    L["/awa demo: try with sample data"],
    L["/awa lscheck: check the connection to LayerSwap"],
    L["/awa reset-window: put the window back in the middle"],
    L["/awa about: AWA in the game's AddOns options"],
  }) do
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("  " .. l) end
  end
end

-- Slash Command Registration (/awa)
SLASH_AWA1 = "/awa"
SlashCmdList["AWA"] = function(msg)
  local raw = trimString(msg)
  local cmd, rest = string.match(raw, "^(%S+)%s*(.-)$")
  cmd = string.lower(cmd or "")
  if cmd == "start" then
    AWA.UI.show(true)
    startSession()
  elseif cmd == "pause" then
    AWA.UI.show(true)
    togglePauseSession()
  elseif cmd == "resume" then
    AWA.UI.show(true)
    resumeSession()
  elseif cmd == "stop" then
    AWA.UI.show(true)
    stopSession()
  elseif cmd == "reset" then
    AWA.UI.show(true)
    resetSession()
  elseif cmd == "swap" then
    executeLayerSwap()
  elseif cmd == "mini" then
    ensureSavedDB()
    state.isCollapsed = not state.isCollapsed
    AWASavedSessionsDB.isCollapsed = state.isCollapsed
    AWA.UI.show(true)
  elseif cmd == "note" then
    if rest and rest ~= "" then
      setNoteFor("live", nil, rest)
    else
      AWA.UI.openNote("live")
    end
  elseif cmd == "bags" then
    AWA.UI.show(true)
    AWA.saveBagScan()
  elseif cmd == "scan" then
    if AWA.Pricing then AWA.Pricing.startScan() end
    refreshUI()
  elseif cmd == "calc" or cmd == "trends" then
    state.activeTab = AWA.Core.OLD_TABS[cmd]
    state.isCollapsed = false
    AWASavedSessionsDB.isCollapsed = false
    AWA.UI.show(true)
  elseif cmd == "lscheck" then
    printLayerSwapDiagnostics()
  elseif cmd == "settings" or cmd == "config" or cmd == "options" then
    AWA.openSettings()
  elseif cmd == "reset-window" then
    AWA.UI.resetWindow()
  elseif cmd == "about" then
    if not (AWA.Options and AWA.Options.open()) then AWA.openSettings("data") end
  elseif cmd == "demo" then
    local ok, reason = setDemoMode(not isDemoMode())
    if not ok and reason then say(reason) end
  elseif cmd == "help" or cmd == "?" then
    printHelp()
  else
    AWA.UI.show()
  end
end

-------------------------------------------------------------------------------
-- What the window uses (AWA_UI.lua, AWA_Prices.lua, AWA_Settings.lua)
-------------------------------------------------------------------------------
do
  local C = AWA.Core
  C.state = state
  C.say = say
  C.getSettings = getSettings
  C.ensureSavedDB = ensureSavedDB
  C.formatDuration = formatDuration
  C.trimString = trimString
  C.getElapsedSeconds = getElapsedSeconds
  C.getTotalCollected = getTotalCollected
  C.isSessionTicking = isSessionTicking
  C.isInCombat = isInCombat
  C.isItemTracked = isItemTracked
  C.getBagCount = getBagCount
  C.scanBagCountsByName = scanBagCountsByName
  C.getItemDisplayName = getItemDisplayName
  C.displayNameForSaved = displayNameForSaved
  C.startSession = startSession
  C.pauseSession = pauseSession
  C.resumeSession = resumeSession
  C.togglePauseSession = togglePauseSession
  C.stopSession = stopSession
  C.resetSession = resetSession
  C.saveCurrentSession = saveCurrentSession
  C.archiveHistorySession = archiveHistorySession
  C.deleteHistorySession = deleteHistorySession
  C.renameSavedSession = renameSavedSession
  C.isHistoryArchived = isHistoryArchived
  C.findRecord = findRecord
  C.getNoteFor = getNoteFor
  C.setNoteFor = setNoteFor
  C.countMergeSelected = countMergeSelected
  C.toggleMergeSelection = toggleMergeSelection
  C.mergeSelectedSessions = mergeSelectedSessions
  C.deleteSavedSession = deleteSavedSession
  C.formatValue = formatValue
  C.formatSignedValue = formatSignedValue
  C.getLiveValuation = getLiveValuation
  C.getRecordValuation = getRecordValuation
  C.getRecordGoldPerHour = getRecordGoldPerHour
  C.skillNote = skillNote
  C.reminderStartAction = reminderStartAction
  C.isLayerSwapIntegrationOn = isLayerSwapIntegrationOn
  C.isLayerSwapLoaded = isLayerSwapLoaded
  C.getLayerSwapStatus = getLayerSwapStatus
  C.executeLayerSwap = executeLayerSwap
  C.layerSwapWritesAllowed = layerSwapWritesAllowed
  C.toggleLayerSwapHost = toggleLayerSwapHost
  C.askLayerSwapGuild = askLayerSwapGuild
  C.openLayerSwapPanel = openLayerSwapPanel
  C.readLayerSwapOptionCheck = readLayerSwapOptionCheck
  C.clickLayerSwapOptionCheck = clickLayerSwapOptionCheck
  C.setLayerSwapOptionSlider = setLayerSwapOptionSlider
  C.resetLayerSwapDefaults = resetLayerSwapDefaults
  C.isDemoMode = isDemoMode
  C.setDemoMode = setDemoMode
  C.applyAllSettings = applyAllSettings
  C.bumpPricing = bumpPricing
  C.refreshSoon = refreshSoon
  C.SETTINGS_DEFAULTS = SETTINGS_DEFAULTS
  C.NOTE_MAX_LETTERS = NOTE_MAX_LETTERS
end
