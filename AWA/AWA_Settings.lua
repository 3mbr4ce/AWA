-- AWA: Azeroth Weighing & Assay - the Settings page: a tree with search on the left, the rows of one page on the
-- right. Every row says in one line what it does, and every change works right away. The fine details are behind
-- "Show all settings". The rows are plain tables (PAGES), the frames are made once and filled on refresh.
local _, AWA = ...
local L, C, T, UI = AWA.L, AWA.Core, AWA.Theme, AWA.UI
local S = C.state

local Set = { page = "general", search = "" }
AWA.Settings = Set
local function F(key, ...) return string.format(L[key], ...) end

----------------------------------------------------------------------------------------------------
-- What there is to set. kind: "toggle", "slider", "seg", "button". key = the name in the saved settings.
----------------------------------------------------------------------------------------------------

local function toggle(key, name, desc, x) return { kind = "toggle", key = key, name = name, desc = desc, extra = x } end
local function slider(key, name, desc, a, b, step, unit) return { kind = "slider", key = key, name = name, desc = desc, min = a, max = b, step = step, unit = unit } end
local function button(name, desc, label, fn, look) return { kind = "button", name = name, desc = desc, label = label, fn = fn, look = look } end

-- the settings of the LayerSwap addon itself: read and changed through its own controls
local function lsReady() return C.isLayerSwapLoaded() and C.layerSwapWritesAllowed(true) and not S.lsTaintBlocked end
local function lsToggle(key, name, desc)
  return { kind = "toggle", name = name, desc = desc, ls = true,
    get = function() return C.readLayerSwapOptionCheck(key) end,
    set = function() if key == "Host" then C.toggleLayerSwapHost() else C.clickLayerSwapOptionCheck(key) end end,
    can = function() return lsReady() and (_G["LayerSwapOption" .. key] ~= nil or key == "Host") end }
end
local function lsSlider(key, name, desc, a, b, step, unit, default)
  return { kind = "slider", name = name, desc = desc, min = a, max = b, step = step, unit = unit, ls = true, late = true,
    get = function()
      local s = _G["LayerSwapOption" .. key]
      if s and type(s.get) == "function" then
        local ok, v = pcall(s.get)
        if ok and type(v) == "number" then return v end
      end
      return default
    end,
    set = function(v) C.setLayerSwapOptionSlider(key, v) end,
    can = function() return lsReady() and _G["LayerSwapOption" .. key] ~= nil end }
end

local PAGES = {
  { id = "general", name = "General", desc = "Language, look and how the window behaves.", rows = {
    { kind = "seg", key = "lang", name = "Language", desc = "All texts in AWA. It starts in the language of your game.",
      options = { { "en", "English" }, { "de", "Deutsch" } }, get = function() return AWA.lang() end },
    { kind = "seg", key = "look", name = "Look", desc = "Changes the colours at once. No reload needed.",
      options = { { "modern", "Modern" }, { "blizzard", "Blizzard" } } },
    { kind = "slider", key = "windowScale", name = "Window size", desc = "Makes text and buttons bigger or smaller.",
      min = 60, max = 150, step = 5, unit = "%d%%", late = true },
    toggle("minimap", "Minimap button", "Click it to open AWA. Drag it to move it."),
    toggle("escCloses", "Close with ESC", "Off: AWA stays open when you press ESC."),
    button("Position", "Puts the windows back in the middle, in their normal size.", "Reset position", function() UI.resetWindow() end),
  } },
  { id = "windows", parent = "general", name = "Windows", title = "General: Windows", desc = "Small details of the big and the small window.", rows = {
    toggle("lockWindow", "Lock the window", "Stops the window from being dragged."),
    slider("bgOpacity", "Background", "How solid the window is. 0% is see-through.", 0, 100, 5, "%d%%"),
    toggle("buttonFeedback", "Buttons move when pressed", "A slightly pressed look on every button."),
  } },
  { id = "gather", name = "Gathering", desc = "What AWA counts and when it shows up.", rows = {
    toggle("trackMining", "Count mining", "Ore, stones, gems and elementals."),
    toggle("trackHerbalism", "Count herbs", "All herbs and seeds."),
    toggle("miniOnGather", "Open the small window when I gather", "When a run is going and AWA is closed. Never in combat."),
    toggle("reminderEnabled", "Remind me to start", "A small popup when you gather and no run is going.",
      { label = "Test", fn = function() UI.showReminder("mining") end }),
    toggle("reminderOnLoot", "Remind me when I loot", "Also shows the popup when you loot a material."),
    slider("reminderCooldownMin", "Time between reminders", "The popup stays away for at least this long.", 1, 60, 1, "%d min"),
  } },
  { id = "market", name = "Prices and smelting", desc = "Where the values come from.", rows = {
    toggle("autoScanAH", "Scan when the auction house opens", "AWA reads the prices by itself, once a minute at most."),
    toggle("ahCut", "Take off the 5% auction cut", "Values show what really lands in your purse."),
    toggle("copper2x", "Copper gives 2 bars", "Turn it on while you have the copper boost."),
    toggle("bronze3x", "Bronze gives 3 bars", "Turn it on while you have the bronze boost."),
  } },
  { id = "smelt", parent = "market", name = "Details", title = "Prices and smelting: Details", desc = "Forges, Mining skill and how long prices are kept.", rows = {
    toggle("blackForge", "Black Forge", "Off: Dark Iron Bars are never suggested."),
    toggle("moltenFoundry", "Molten Foundry", "Off: Heavy Thorium Bars are never suggested."),
    toggle("vendorHighlight", "Mark vendor prices", "Prices that come from a vendor have a blue star."),
    slider("miningSkillOverride", "Mining skill", "0 reads it from your character.", 0, 315, 5, "%d"),
    slider("historyDays", "Keep prices for", "Older scans are removed.", 7, 365, 1, "%d days"),
    slider("historyMaxPoints", "Scans kept for each material", "The oldest ones go first.", 50, 500, 50, "%d"),
  } },
  { id = "layer", name = "LayerSwap", desc = "Swap layers from AWA. Needs the LayerSwap addon.", rows = {
    toggle("layerSwapEnabled", "Show LayerSwap in AWA", "Off: hides the SWAP button and all swap numbers."),
    toggle("layerSwapWrites", "AWA may change LayerSwap settings", "Off: AWA only reads them."),
    lsToggle("Host", "Host swaps for others", "Invites players who ask while you are alone."),
    { kind = "button", name = "Ask your guild", desc = "Asks in guild chat for a swap.", label = "Ask guild", fn = function() C.askLayerSwapGuild() end,
      can = function() return C.isLayerSwapLoaded() and not S.lsTaintBlocked end },
    { kind = "button", name = "LayerSwap window", desc = "Opens the window of the LayerSwap addon.", label = "Open", fn = function() C.openLayerSwapPanel() end,
      can = function() return C.isLayerSwapLoaded() end },
  } },
  { id = "lsall", parent = "layer", name = "All its settings", title = "LayerSwap: All its settings", desc = "The settings of the LayerSwap addon, changed from here.", rows = {
    lsToggle("CombatPause", "Pause hosting in combat", "No invites while you fight."),
    lsToggle("SkipNear", "Skip players near you", "Keeps others away from your farming spot."),
    lsSlider("SkipNearDistance", "How near is near", "Players closer than this are skipped.", 50, 200, 10, "%d yd", 150),
    lsToggle("AutoLeave", "Leave the group by itself", "Leaves 6 seconds after a swap."),
    lsToggle("GuildLast", "Ask your guild last", "Guild chat is only asked when nobody else hosts."),
    lsToggle("SelfRead", "Read the layer by itself", "Nameplates flash for a moment."),
    lsToggle("SwapLines", "Swap lines in chat", "Shows invite and group lines during a swap."),
    lsToggle("MiniBar", "LayerSwap mini bar", "Its small floating line."),
    lsToggle("MiniSwap", "Swap button on the mini bar", "Click its logo to swap."),
    lsToggle("Minimap", "LayerSwap minimap button", "Its own button at the minimap."),
    lsSlider("PanelBackground", "LayerSwap window background", "How solid its window is.", 0, 100, 10, "%d%%", 80),
    { kind = "button", name = "Reset LayerSwap", desc = "Puts all LayerSwap settings back.", look = "danger",
      label = function() return S.lsResetArmedAt and GetTime() - S.lsResetArmedAt <= 5 and "Sure? Click again" or "Reset LayerSwap" end,
      fn = function() C.resetLayerSwapDefaults() end, can = function() return lsReady() and _G.LayerSwapOptionsReset ~= nil end },
  } },
  { id = "data", name = "Data and help", desc = "Sample data and a fresh start.", rows = {
    { kind = "toggle", name = "Try with sample data", desc = "Shows made-up runs and prices. Nothing of it is saved.",
      get = function() return C.isDemoMode() end,
      set = function(on) local ok, why = C.setDemoMode(on) Set.why = not ok and why or nil end },
    { kind = "button", name = "Delete everything", desc = "Removes all runs, history and prices. AWA asks first.", label = "Delete everything", look = "danger",
      can = function() return not C.isDemoMode() end,
      fn = function()
        UI.confirm(L["Delete everything?"], L["All saved runs, your history and all prices are removed, and the current run too. This cannot be undone. Your settings stay."],
          L["Yes, delete all"], C.deleteEverything)
      end },
    { kind = "button", name = "About AWA", desc = "Version, the WASD AddOn Suite and links.", label = "Open", fn = function() Set.go("about") end },
  } },
  -- its own content instead of rows (AWA_About.lua)
  { id = "about", name = "About AWA", desc = "AWA, the other addons of the suite and links.", rows = {} },
}
Set.PAGES = PAGES
local BY_ID = {}
for _, p in ipairs(PAGES) do BY_ID[p.id] = p for _, r in ipairs(p.rows) do r.page = p end end

local function read(r)
  if r.get then return r.get() end
  local v = C.getSettings()[r.key]
  if v == nil then v = C.SETTINGS_DEFAULTS[r.key] end
  return v
end
local function write(r, v)
  Set.why = nil
  if r.set then r.set(v) else C.getSettings()[r.key] = v end
  C.applyAllSettings()
end

-- fine details are only in the tree while "Show all settings" is on
local function visible(p) return not p.parent or C.getSettings().showAll == true end

function Set.go(id)
  Set.page, Set.search, Set.why = id, "", nil
  if BY_ID[id].parent then C.getSettings().showAll = true end
  if Set.box then Set.box:SetText("") Set.scroll:SetVerticalScroll(0) end
  UI.refresh()
end

----------------------------------------------------------------------------------------------------
-- The frames
----------------------------------------------------------------------------------------------------

local ROW_H = 46

-- one row for every setting, made the first time it is shown
local function rowFrame(r)
  if r.frame then return r.frame end
  local f = CreateFrame("Frame", nil, Set.scroll.child)
  r.frame = f
  f:SetHeight(ROW_H)
  T.hover(f, 0.04)
  f:EnableMouse(true)
  f.line = f:CreateTexture(nil, "BORDER")
  f.line:SetHeight(1)
  f.line:SetPoint("BOTTOMLEFT") f.line:SetPoint("BOTTOMRIGHT")
  f.line:SetColorTexture(1, 1, 1, 0.07)
  f.name = T.text(f, 13, "ink")
  f.name:SetPoint("TOPLEFT", 6, -8)
  f.desc = T.text(f, 11.5, "dim")
  f.desc:SetPoint("TOPLEFT", f.name, "BOTTOMLEFT", 0, -3)
  local c
  if r.kind == "toggle" then
    c = T.toggle(f, function(on) write(r, on) end)
  elseif r.kind == "slider" then
    local function fmt(v) return F(r.unit, v) end
    if r.late then c = T.slider(f, 150, r.min, r.max, r.step, fmt, nil, function(v) write(r, v) end)
    else c = T.slider(f, 150, r.min, r.max, r.step, fmt, function(v) write(r, v) end) end
  elseif r.kind == "seg" then
    local names = {}
    for i, o in ipairs(r.options) do names[i] = o[2] end
    c = T.seg(f, names, function(i) write(r, r.options[i][1]) end)
  else
    c = T.button(f, "", nil, 24, r.look)
    c.onClick = function() Set.why = nil r.fn() UI.refresh() end
  end
  c:SetPoint("RIGHT", -6, 0)
  f.control = c
  if r.extra then
    f.extra = T.button(f, "", nil, 24)
    f.extra:SetPoint("RIGHT", c, "LEFT", -10, 0)
    f.extra.onClick = r.extra.fn
  end
  f.desc:SetPoint("RIGHT", f.extra or c, "LEFT", -12, 0)
  return f
end

local function fillRow(r, y, found)
  local f = rowFrame(r)
  f:ClearAllPoints()
  f:SetPoint("TOPLEFT", Set.scroll.child, "TOPLEFT", 0, -y)
  f:SetPoint("TOPRIGHT", Set.scroll.child, "TOPRIGHT", -8, -y)
  f.name:SetText(L[r.name])
  f.desc:SetText(L[r.desc] .. (found and "  " .. T.color(F("In %s", L[r.page.title or r.page.name]), "gold") or ""))
  local c = f.control
  if r.kind == "button" then
    c:SetLabel(L[type(r.label) == "function" and r.label() or r.label], true)
  elseif r.kind == "seg" then
    local v = read(r)
    for i, o in ipairs(r.options) do if o[1] == v then c:Set(i) end end
  elseif not c.drag then
    c:Set(r.kind == "slider" and (tonumber(read(r)) or r.min) or read(r))
  end
  if r.can and c.SetEnabledLook then c:SetEnabledLook(r.can() and true or false) end
  if f.extra then f.extra:SetLabel(L[r.extra.label], true) end
  f:Show()
end

local function treeButton(tree, p)
  local b = CreateFrame("Button", nil, tree)
  b:SetHeight(p.parent and 24 or 28)
  b.bg = b:CreateTexture(nil, "BACKGROUND")
  b.bg:SetAllPoints()
  b.bar = b:CreateTexture(nil, "ARTWORK")
  b.bar:SetWidth(3)
  b.bar:SetPoint("TOPLEFT") b.bar:SetPoint("BOTTOMLEFT")
  b.label = T.text(b, p.parent and 12 or 12.5, "dim")
  b.label:SetPoint("LEFT", p.parent and 30 or 16, 0)
  T.hover(b)
  function b:SetOn(on)
    self.on = on
    if on then T.solid(self.bg, "sel") else self.bg:SetColorTexture(0, 0, 0, 0) end
    T.solid(self.bar, "gold")
    self.bar:SetShown(on and true or false)
    T.setColor(self.label, on and "gold" or "dim")
  end
  T.paint(function() b:SetOn(b.on) end)
  b:SetScript("OnClick", function() Set.go(p.id) end)
  return b
end

function Set.build(page)
  local tree = T.box(page, "well")
  tree:SetPoint("TOPLEFT") tree:SetPoint("BOTTOMLEFT")
  tree:SetWidth(186)
  local edge = T.tex(tree, "line", "BORDER")
  edge:SetWidth(1) edge:SetPoint("TOPRIGHT") edge:SetPoint("BOTTOMRIGHT")
  Set.box = T.input(tree, 162, "")
  Set.box:SetPoint("TOPLEFT", 12, -12)
  Set.box.onChange = function(t)
    if t == Set.search then return end
    Set.search = t
    Set.scroll:SetVerticalScroll(0)
    UI.refresh()
  end
  Set.buttons = {}
  for _, p in ipairs(PAGES) do Set.buttons[p.id] = treeButton(tree, p) end
  local foot = CreateFrame("Frame", nil, tree)
  foot:SetPoint("BOTTOMLEFT") foot:SetPoint("BOTTOMRIGHT", -1, 0)
  foot:SetHeight(44)
  foot.line = T.tex(foot, "line", "BORDER")
  foot.line:SetHeight(1) foot.line:SetPoint("TOPLEFT") foot.line:SetPoint("TOPRIGHT")
  Set.all = T.toggle(foot, function(on)
    C.getSettings().showAll = on
    if not on and BY_ID[Set.page].parent then Set.page = BY_ID[Set.page].parent end
    UI.refresh()
  end)
  Set.all:SetPoint("LEFT", 12, 0)
  Set.allText = T.text(foot, 12, "ink")
  Set.allText:SetPoint("LEFT", Set.all, "RIGHT", 9, 0)
  Set.allText:SetPoint("RIGHT", -4, 0)

  -- the suite line at the bottom of the list: a click opens the About page
  Set.suite = CreateFrame("Button", nil, tree)
  Set.suite:SetPoint("BOTTOMLEFT", foot, "TOPLEFT", 0, 4) Set.suite:SetPoint("BOTTOMRIGHT", foot, "TOPRIGHT", 0, 4)
  Set.suite:SetHeight(38)
  Set.suite.text = T.wrap(T.text(Set.suite, 11.5, "dim"), 162)
  Set.suite.text:SetPoint("LEFT", 12, 0)
  T.hover(Set.suite)
  Set.suite:SetScript("OnClick", function() Set.go("about") end)

  page.title, page.desc = T.heading(page)
  page.title:SetPoint("TOPLEFT", 200, -12)
  Set.scroll = T.scroll(page)
  Set.scroll:SetPoint("TOPLEFT", 194, -54) Set.scroll:SetPoint("BOTTOMRIGHT", -14, 48)
  Set.about = AWA.About.build(Set.scroll.child)
  Set.none = T.text(Set.scroll.child, 12.5, "dim")
  Set.none:SetPoint("TOPLEFT", 6, -10)
  Set.more = T.text(Set.scroll.child, 12, "dim")
  Set.moreBtn = T.button(Set.scroll.child, "", nil, 24, "quiet")
  Set.moreBtn:SetPoint("LEFT", Set.more, "RIGHT", 8, 0)
  Set.moreBtn.onClick = function() C.getSettings().showAll = true UI.refresh() end
  page.foot = T.text(page, 12, "dim")
  page.foot:SetPoint("BOTTOMLEFT", 200, 18)
  page.reset = T.button(page, "", nil, 24)
  page.reset:SetPoint("BOTTOMRIGHT", -20, 12)
  page.reset.onClick = function() Set.reset(Set.page) end

  function page:Refresh()
    local find = Set.search:lower()
    local searching = find ~= ""
    Set.box:SetHint(L["Search settings"])
    Set.all:Set(C.getSettings().showAll == true)
    Set.allText:SetText(L["Show all settings"])
    Set.suite.text:SetText(AWA.About.partOf())
    local y = 48
    for _, p in ipairs(PAGES) do
      local b = Set.buttons[p.id]
      b:SetShown(visible(p))
      b.label:SetText(L[p.name])
      b:SetOn(not searching and Set.page == p.id)
      if visible(p) then
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", 0, -y) b:SetPoint("TOPRIGHT", -1, -y)
        y = y + b:GetHeight()
      end
    end

    for _, p in ipairs(PAGES) do for _, r in ipairs(p.rows) do if r.frame then r.frame:Hide() end end end
    local cur = BY_ID[Set.page] or PAGES[1]
    y = 0
    if searching then
      local n = 0
      for _, p in ipairs(PAGES) do
        for _, r in ipairs(p.rows) do
          if (L[r.name] .. " " .. L[r.desc]):lower():find(find, 1, true) then
            fillRow(r, y, true)
            y, n = y + ROW_H, n + 1
          end
        end
      end
      self.title:SetText(L["Search"])
      self.desc:SetText(F(n == 1 and "%d setting found" or "%d settings found", n))
      Set.none:SetText(n == 0 and L["Nothing found. Try another word."] or "")
    else
      self.title:SetText(L[cur.title or cur.name])
      self.desc:SetText(L[cur.desc])
      for _, r in ipairs(cur.rows) do fillRow(r, y) y = y + ROW_H end
      Set.none:SetText("")
    end
    local about = cur.id == "about" and not searching
    Set.about:SetShown(about)
    if about then y = Set.about:Refresh(UI.pageSize() - 208) end
    local child = false
    for _, p in ipairs(PAGES) do if p.parent == cur.id then child = true end end
    local more = child and not searching and C.getSettings().showAll ~= true
    Set.more:SetShown(more) Set.moreBtn:SetShown(more)
    if more then
      Set.more:SetText(L["Looking for more?"])
      Set.moreBtn:SetLabel(L["Show all settings"], true)
      Set.more:ClearAllPoints()
      Set.more:SetPoint("TOPLEFT", Set.scroll.child, "TOPLEFT", 6, -(y + 14))
      y = y + 40
    end
    Set.scroll.child:SetHeight(math.max(1, y))
    Set.scroll:Update()

    local word, key = L["Changes are saved right away."], "dim"
    if Set.why then word, key = Set.why, "dn"
    elseif cur.id == "layer" and not C.isLayerSwapLoaded() and not searching then word, key = L["LayerSwap is not loaded."], "mid"
    elseif cur.id == "lsall" and not lsReady() and not searching then word, key = L["To change these, load LayerSwap and allow AWA to change its settings."], "mid" end
    self.foot:SetText(about and "" or word)
    T.setColor(self.foot, key)
    local own = false
    for _, r in ipairs(cur.rows) do if r.key then own = true end end
    self.reset:SetShown(own and not searching)
    self.reset:SetLabel(L["Reset this page"], true)
  end
end

-- puts the settings of one page back to their defaults
function Set.reset(id)
  local st = C.getSettings()
  for _, r in ipairs(BY_ID[id].rows) do if r.key then st[r.key] = C.SETTINGS_DEFAULTS[r.key] end end
  C.applyAllSettings()
end
