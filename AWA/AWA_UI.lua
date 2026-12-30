-- AWA: Azeroth Weighing & Assay - the windows (4.0.0), as agreed in the prototype: a top bar with Home, Sessions,
-- Smelting, Prices ... Settings, and one page at a time. Every page starts with a gold title and one line that says
-- what it is for. Also here: the small window, the welcome screen, the note editor, the reminder, dialogs and the
-- minimap button. The parts live in AWA_Theme.lua, Prices in AWA_Prices.lua, Settings in AWA_Settings.lua.
local _, AWA = ...
local L, C, T, P, Loc = AWA.L, AWA.Core, AWA.Theme, AWA.Pricing, AWA.Location
local S = C.state

local UI = { W = 900, H = 560, MAX_W = 1400, MAX_H = 1100, TOP_H = 46, SIDE_W = 294, pages = {} }
AWA.UI = UI
local ui = {}
UI.ui = ui
local TITLE = "AWA - Azeroth Weighing & Assay"

----------------------------------------------------------------------------------------------------
-- Words and numbers
----------------------------------------------------------------------------------------------------

local function F(key, ...) return string.format(L[key], ...) end

-- money without copper from 1 gold on: "12g 34s"
function UI.short(c)
  if c == nil then return "-" end
  if math.abs(c) >= 10000 then
    local whole = math.floor(math.abs(c) / 100) * 100
    c = c < 0 and -whole or whole
  end
  return P.formatMoney(c)
end
function UI.signed(c)
  if c == nil then return "-" end
  return (c > 0 and "+" or "") .. UI.short(c)
end
-- a value that rests on a vendor price has a blue star
function UI.value(c, vendor)
  if c ~= nil and vendor and C.getSettings().vendorHighlight ~= false then
    return UI.short(c) .. "|cff9fb4ff*|r"
  end
  return UI.short(c)
end
function UI.upKey(c) if not c or c == 0 then return "dim" end return c > 0 and "up" or "dn" end

function UI.ago(t)
  if not t then return "-" end
  local d = math.max(0, time() - t)
  if d < 60 then return L["just now"] end
  if d < 3600 then return F("%d min ago", math.floor(d / 60)) end
  if d < 86400 then return F("%d h ago", math.floor(d / 3600)) end
  if d < 172800 then return L["yesterday"] end
  if d < 7 * 86400 then return F("%d days ago", math.floor(d / 86400)) end
  return date("%Y-%m-%d", t)
end

function UI.recName(rec)
  if rec.kind == "bagscan" and (rec.name == "Manual Scan of Bags" or rec.name == AWA.DE["Manual Scan of Bags"]) then
    return L["Manual Scan of Bags"]
  end
  return rec.name or "?"
end
function UI.catalog(name) return AWA.CATALOG_BY_NAME[name] or AWA.MARKET_BY_NAME[name] end
function UI.typeName(item)
  local m = item and AWA.CATEGORY_META[item.category]
  return m and L[m.label] or "-"
end

-- drop-down entries for the item types: head = { { key, text }, ... } comes first
function UI.typeOptions(head, withBars)
  local list = {}
  for _, h in ipairs(head) do list[#list + 1] = h end
  for _, c in ipairs(AWA.CATEGORIES) do list[#list + 1] = { c.id, L[c.label] } end
  if withBars then list[#list + 1] = { "bar", L["Bar"] } end
  return list
end

----------------------------------------------------------------------------------------------------
-- Small building blocks
----------------------------------------------------------------------------------------------------

function UI.head(page)
  page.title, page.desc = T.heading(page)
  page.title:SetPoint("TOPLEFT", 14, -12)
end

-- a row of tiles across the page; Set(i, label, value, colour, small text)
function UI.tiles(page, n, y)
  local row = {}
  for i = 1, n do
    local c = T.card(page)
    c:SetHeight(58)
    c.label = T.text(c, 12, "dim")
    c.label:SetPoint("TOPLEFT", 10, -7)
    c.small = T.text(c, 11.5, "dim", "RIGHT")
    c.small:SetPoint("TOPRIGHT", -10, -8)
    c.value = T.text(c, 26, "ink")
    c.value:SetPoint("BOTTOMLEFT", 10, 4)
    row[i] = c
  end
  function row:Layout(w)
    local tw = (w - 28 - (n - 1) * 8) / n
    for i = 1, n do
      self[i]:SetWidth(tw)
      self[i]:ClearAllPoints()
      self[i]:SetPoint("TOPLEFT", page, "TOPLEFT", 14 + (i - 1) * (tw + 8), y)
    end
  end
  function row:Set(i, label, value, key, small)
    local c = self[i]
    c.label:SetText(label)
    c.value:SetText(value)
    T.setColor(c.value, key or "ink")
    c.small:SetText(small or "")
  end
  return row
end

-- lines under each other, made once and reused: headings, label and value pairs, items, longer texts
function UI.stack(parent, x)
  local st = { rows = {}, n = 0, y = 0, w = 274, x = x or 10 }
  local function row(h)
    st.n = st.n + 1
    local r = st.rows[st.n]
    if not r then
      r = CreateFrame("Frame", nil, parent)
      r.left = T.text(r, 12.5, "dim")
      r.right = T.text(r, 12.5, "ink", "RIGHT")
      r.icon = T.itemIcon(r, 14)
      r.icon:SetPoint("LEFT", 0, 0)
      r.line = T.tex(r, "line", "BORDER")
      r.line:SetHeight(1)
      r.line:SetPoint("LEFT") r.line:SetPoint("RIGHT")
      st.rows[st.n] = r
    end
    r.icon:Hide()
    r.line:Hide()
    r.left:SetText("") r.right:SetText("")
    r.left:ClearAllPoints() r.right:ClearAllPoints()
    if r.left.SetWordWrap then r.left:SetWordWrap(false) r.right:SetWordWrap(false) end
    r.right:SetWidth(0) r.left:SetWidth(0)
    r:ClearAllPoints()
    r:SetPoint("TOPLEFT", parent, "TOPLEFT", st.x, -st.y)
    r:SetSize(st.w, h)
    r:Show()
    st.y = st.y + h
    return r
  end
  local function font(fs, size) if fs.awaSize ~= size then fs.awaSize = size fs:SetFont(T.FONT, size, "") end end
  function st:Start(y, w) self.n, self.y, self.w = 0, y or 0, w or self.w end
  function st:Gap(h) self.y = self.y + h end
  function st:Head(text, size)
    local r = row((size or 13.5) + 6)
    font(r.left, size or 13.5)
    T.setColor(r.left, "gold")
    r.left:SetPoint("LEFT", 0, 0)
    r.left:SetWidth(self.w)
    r.left:SetText(text)
    return r
  end
  function st:Pair(label, value, key, item)
    local r = row(19)
    font(r.left, 12.5)
    T.setColor(r.left, item and "ink" or "dim")
    T.setColor(r.right, key or "ink")
    r.right:SetPoint("RIGHT", 0, 0)
    r.right:SetText(value)
    r.left:SetPoint("LEFT", item and 21 or 0, 0)
    r.left:SetPoint("RIGHT", r.right, "LEFT", -8, 0)
    r.left:SetText(label)
    if item then r.icon:Set(item) r.icon:Show() end
    return r
  end
  -- a label with a value that may need more than one line
  function st:Long(label, value)
    local r = row(19)
    font(r.left, 12.5)
    T.setColor(r.left, "dim")
    T.setColor(r.right, "ink")
    r.left:SetPoint("TOPLEFT", 0, -3)
    r.left:SetText(label)
    local w = self.w - (r.left:GetStringWidth() or 60) - 14
    T.wrap(r.right, w)
    r.right:SetPoint("TOPRIGHT", 0, -3)
    r.right:SetText(value)
    local h = math.max(19, (r.right:GetStringHeight() or 13) + 7)
    r:SetHeight(h)
    self.y = self.y - 19 + h
    return r
  end
  function st:Text(text, key, size)
    local r = row(18)
    font(r.left, size or 12.5)
    T.setColor(r.left, key or "ink")
    r.left:SetPoint("TOPLEFT", 0, -2)
    T.wrap(r.left, self.w)
    r.left:SetText(text)
    local h = math.max(16, (r.left:GetStringHeight() or 13) + 4)
    r:SetHeight(h)
    self.y = self.y - 18 + h
    return r
  end
  function st:Line()
    self.y = self.y + 5
    row(1).line:Show()
    self.y = self.y + 5
  end
  function st:Finish()
    for i = self.n + 1, #self.rows do self.rows[i]:Hide() end
    return self.y
  end
  return st
end

-- buttons next to each other, on a new line when there is no room; returns the height
function UI.flow(parent, list, x0, y0, w)
  local x, y = 0, 0
  for _, b in ipairs(list) do
    if b:IsShown() then
      local bw = b:GetWidth() or 60
      if x > 0 and x + bw > w then x, y = 0, y + 30 end
      b:ClearAllPoints()
      b:SetPoint("TOPLEFT", parent, "TOPLEFT", x0 + x, y0 - y)
      x = x + bw + 6
    end
  end
  return y + 24
end

-- the SWAP button of a window, from the state LayerSwap is in
function UI.paintSwap(btn, ls)
  btn:SetShown(C.isLayerSwapIntegrationOn())
  btn:SetKind(ls.swapVariant == "danger" and "danger" or "btn")
  btn:SetLabel(ls.swapBtnText, true)
  btn:SetEnabledLook(ls.swapEnabled)
  btn.tipTitle, btn.tipText = L["SWAP"], ls.tooltip
end
function UI.swapsLeft(ls)
  if not ls.loaded then return "-" end
  if not ls.capApplies then return L["no limit"] end
  return F("%d of %d", ls.swapsLeft, ls.cap), ls.swapsLeft <= 0 and "dn" or ls.swapsLeft <= 3 and "mid" or "ink"
end
function UI.layerName(ls)
  local t = tostring(ls.layerText or "-")
  local rest = t:match("^[Ll]ayer%s*:?%s*(%S.*)$")
  return rest and ls.loaded and rest or t
end

function UI.herePlace()
  if C.isDemoMode() then return Loc.main(S.sessionPlaces) end
  return Loc.current()
end
function UI.placeText(p) return p and (p.sub and (p.zone .. ", " .. p.sub) or p.zone) or "-" end

local function warn(err)
  if type(geterrorhandler) == "function" then geterrorhandler()(err) else error(err, 0) end
end

----------------------------------------------------------------------------------------------------
-- Places of the windows: always kept by their top left corner, so they never jump when they grow
----------------------------------------------------------------------------------------------------

local function placeFrame(f, key, dx, dy)
  local pos = C.getSettings()[key]
  f:ClearAllPoints()
  if type(pos) == "table" and pos.x and pos.y then f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", pos.x, pos.y)
  else f:SetPoint("CENTER", UIParent, "CENTER", dx, dy) end
end
local function savePlace(f, key)
  local x, y = f:GetLeft(), f:GetTop()
  if not (x and y) then return end
  C.getSettings()[key] = { x = x, y = y }
  if f.SetUserPlaced then pcall(f.SetUserPlaced, f, false) end
  f:ClearAllPoints()
  f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
end
local function scaleFrame(f, key, scale)
  local old = f:GetScale() or 1
  if math.abs(old - scale) < 0.001 then return end
  f:SetScale(scale)
  local pos = C.getSettings()[key]
  if type(pos) == "table" and pos.x then
    pos.x, pos.y = pos.x * old / scale, pos.y * old / scale
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", pos.x, pos.y)
  end
end
local function wantedScale() return math.max(0.6, math.min(1.5, (tonumber(C.getSettings().windowScale) or 100) / 100)) end

local function makeWindow(name, strata)
  local f = CreateFrame("Frame", name, UIParent)
  if f.SetDontSavePosition then pcall(f.SetDontSavePosition, f, true) end
  if f.SetUserPlaced then pcall(f.SetUserPlaced, f, false) end
  f:SetFrameStrata(strata or "HIGH")
  f:SetToplevel(true)
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f:EnableMouse(true)
  f:Hide()
  f.shadow = f:CreateTexture(nil, "BACKGROUND", nil, -8)
  f.shadow:SetPoint("TOPLEFT", -6, 6) f.shadow:SetPoint("BOTTOMRIGHT", 6, -10)
  f.bg = f:CreateTexture(nil, "BACKGROUND")
  f.bg:SetAllPoints()
  T.border(f, "edge")
  return f
end
local function dragBy(handle, f, key)
  handle:EnableMouse(true)
  handle:RegisterForDrag("LeftButton")
  handle:SetScript("OnDragStart", function()
    if C.getSettings().lockWindow and key ~= "posReminder" then return end
    f:StartMoving()
  end)
  handle:SetScript("OnDragStop", function() f:StopMovingOrSizing() savePlace(f, key) end)
end

----------------------------------------------------------------------------------------------------
-- The big window
----------------------------------------------------------------------------------------------------

UI.TABS = { { "home", "Home" }, { "sessions", "Sessions" }, { "smelting", "Smelting" }, { "prices", "Prices" } }

local function tabButton(parent, onClick)
  local b = CreateFrame("Button", nil, parent)
  b:SetHeight(UI.TOP_H - 1)
  b.bg = b:CreateTexture(nil, "BACKGROUND")
  b.bg:SetAllPoints()
  b.line = b:CreateTexture(nil, "ARTWORK")
  b.line:SetHeight(2)
  b.line:SetPoint("BOTTOMLEFT") b.line:SetPoint("BOTTOMRIGHT")
  b.label = T.text(b, 13.5, "dim", "CENTER")
  b.label:SetPoint("CENTER", 0, 0)
  b.hl = T.hover(b)
  function b:SetOn(on)
    self.on = on
    if on then T.solid(self.bg, "hov") T.solid(self.line, "gold") self.line:Show() T.setColor(self.label, "gold")
    else self.bg:SetColorTexture(0, 0, 0, 0) self.line:Hide() T.setColor(self.label, "dim") end
  end
  function b:SetLabel(t)
    self.label:SetText(t)
    self:SetWidth(math.floor((self.label:GetStringWidth() or 40) + 26))
  end
  b:SetScript("OnClick", onClick)
  T.paint(function() b:SetOn(b.on) end)
  return b
end

-- a small square button with one sign, for the title bars
local function signButton(parent, sign, onClick)
  local b = T.button(parent, sign, 22, 22, "btn")
  b.label:SetFont(T.FONT, 16, "")
  b.onClick = onClick
  return b
end

local function sizeFrame()
  local st = C.getSettings()
  UI.w = math.floor(math.max(UI.W, math.min(UI.MAX_W, tonumber(st.windowW) or UI.W)))
  UI.h = math.floor(math.max(UI.H, math.min(UI.MAX_H, tonumber(st.windowH) or UI.H)))
end

function UI.create()
  if ui.frame then return end
  sizeFrame()
  local f = makeWindow("AWAMainFrame")
  ui.frame = f
  f:SetScale(wantedScale())
  f:SetSize(UI.w, UI.h)
  placeFrame(f, "pos", 0, 40)
  T.paint(function() T.solid(f.bg, "win") T.solid(f.shadow, "shadow") end)
  f:SetScript("OnHide", function()
    T.closeMenu()
    if ui.dialog then ui.dialog:Hide() end
    -- the game hides the window while leaving the world: that does not count as closing it
    if UI.switching or C.leavingWorld or (UIParent.IsShown and not UIParent:IsShown()) then return end
    if type(AWASavedSessionsDB) == "table" then AWASavedSessionsDB.isOpen = false end
  end)

  local top = CreateFrame("Frame", nil, f)
  ui.top = top
  top:SetPoint("TOPLEFT", 1, -1) top:SetPoint("TOPRIGHT", -1, -1)
  top:SetHeight(UI.TOP_H)
  top.bg = T.tex(top, "bar")
  top.bg:SetAllPoints()
  top.line = T.tex(top, "line", "BORDER")
  top.line:SetHeight(1) top.line:SetPoint("BOTTOMLEFT") top.line:SetPoint("BOTTOMRIGHT")
  dragBy(top, f, "pos")
  local logo = top:CreateTexture(nil, "ARTWORK")
  logo:SetTexture(T.MEDIA .. "Logo")
  logo:SetSize(32, 32)
  logo:SetPoint("LEFT", 8, 0)

  ui.tabs = {}
  local prev = logo
  for i, t in ipairs(UI.TABS) do
    local b = tabButton(top, function() UI.selectTab(t[1]) end)
    b:SetPoint("LEFT", prev, "RIGHT", i == 1 and 10 or 0, 0)
    ui.tabs[t[1]] = b
    prev = b
  end
  ui.close = T.closeButton(top, 22)
  ui.close:SetPoint("RIGHT", -10, 0)
  ui.close.onClick = function() f:Hide() end
  T.tip(ui.close, function() return L["Close"], L["Open again with the minimap button or /awa. The current run goes on."] end)
  ui.toMini = signButton(top, "-", function() UI.setMini(true) end)
  ui.toMini:SetPoint("RIGHT", ui.close, "LEFT", -6, 0)
  T.tip(ui.toMini, function() return L["Small window"], L["Shows only the current run."] end)
  ui.tabs.settings = tabButton(top, function() UI.selectTab("settings") end)
  ui.tabs.settings:SetPoint("RIGHT", ui.toMini, "LEFT", -8, 0)
  ui.demo = T.button(top, "", nil, 24, "quiet")
  ui.demo:SetPoint("RIGHT", ui.tabs.settings, "LEFT", -10, 0)
  ui.demo.onClick = function() C.setDemoMode(false) end

  local body = CreateFrame("Frame", nil, f)
  ui.body = body
  body:SetPoint("TOPLEFT", top, "BOTTOMLEFT", 0, 0)
  body:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -1, 1)
  for _, key in ipairs({ "home", "sessions", "smelting", "prices", "settings", "first" }) do
    local p = CreateFrame("Frame", nil, body)
    p:SetAllPoints()
    p:Hide()
    UI.pages[key] = p
  end
  UI.buildHome(UI.pages.home)
  UI.buildSessions(UI.pages.sessions)
  UI.buildSmelting(UI.pages.smelting)
  AWA.Prices.build(UI.pages.prices)
  AWA.Settings.build(UI.pages.settings)
  UI.buildFirst(UI.pages.first)

  -- the corner that makes the window bigger
  f:SetResizable(true)
  if f.SetResizeBounds then f:SetResizeBounds(UI.W, UI.H, UI.MAX_W, UI.MAX_H)
  elseif f.SetMinResize then f:SetMinResize(UI.W, UI.H) f:SetMaxResize(UI.MAX_W, UI.MAX_H) end
  local grip = CreateFrame("Button", nil, f)
  grip:SetSize(14, 14)
  grip:SetPoint("BOTTOMRIGHT", -1, 1)
  grip:SetFrameLevel((f:GetFrameLevel() or 1) + 40)
  grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
  grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
  grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
  grip:SetScript("OnMouseDown", function(_, button)
    if button ~= "LeftButton" then return end
    savePlace(f, "pos")
    ui.sizing = true
    f:StartSizing("BOTTOMRIGHT")
  end)
  local function sized()
    local st = C.getSettings()
    st.windowW, st.windowH = math.floor((f:GetWidth() or UI.W) + 0.5), math.floor((f:GetHeight() or UI.H) + 0.5)
    sizeFrame()
    UI.layout()
  end
  f:SetScript("OnSizeChanged", function() if ui.sizing then sized() end end)
  grip:SetScript("OnMouseUp", function()
    if not ui.sizing then return end
    f:StopMovingOrSizing()
    ui.sizing = false
    sized()
    f:SetSize(UI.w, UI.h)
    savePlace(f, "pos")
    UI.refresh()
  end)
  T.tip(grip, function() return L["Make the window bigger"], L["Drag this corner. Settings, General, Window size changes the text too."] end)

  UI.createMini()
  UI.layout()
end

-- widths and heights inside a page (a page is as wide as the window without its border)
function UI.pageSize() return UI.w - 2, UI.h - UI.TOP_H - 2 end
function UI.layout()
  if not ui.frame then return end
  local w, h = UI.pageSize()
  for _, p in pairs(UI.pages) do if p.Layout then p:Layout(w, h) end end
end

function UI.shown()
  return ui.frame ~= nil and (ui.frame:IsShown() or ui.mini:IsShown())
end

function UI.selectTab(name)
  name = C.OLD_TABS[name] or name
  if not UI.pages[name] or name == "first" then name = "home" end
  T.closeMenu()
  if ui.dialog then ui.dialog:Hide() end
  S.activeTab = name
  AWASavedSessionsDB.activeTab = name ~= "settings" and name or AWASavedSessionsDB.activeTab
  UI.refresh()
end

function UI.setMini(on)
  S.isCollapsed = on and true or false
  AWASavedSessionsDB.isCollapsed = S.isCollapsed
  UI.show(true)
end

-- opens (true), closes (false) or toggles (nil) the window the player used last
function UI.show(v)
  C.ensureSavedDB()
  UI.create()
  if v == nil then v = not UI.shown() end
  local first = not AWASavedSessionsDB.setupDone
  local mini = S.isCollapsed and not first
  UI.switching = true
  ui.frame:SetShown(v and not mini)
  ui.mini:SetShown(v and mini)
  UI.switching = false
  AWASavedSessionsDB.isOpen = v and true or false
  if v then UI.refresh() end
end

local refreshing = false
function UI.refresh()
  if refreshing or not UI.shown() then return end
  refreshing = true
  local ok, err = pcall(function()
    C.ensureSavedDB()
    if ui.mini:IsShown() then UI.refreshMini() end
    if not ui.frame:IsShown() then return end
    local first = not AWASavedSessionsDB.setupDone
    if not UI.pages[S.activeTab] or S.activeTab == "first" then S.activeTab = C.OLD_TABS[S.activeTab] or "home" end
    local cur = first and "first" or S.activeTab
    for _, t in ipairs(UI.TABS) do ui.tabs[t[1]]:SetLabel(L[t[2]]) end
    ui.tabs.settings:SetLabel(L["Settings"])
    for key, b in pairs(ui.tabs) do b:SetOn(key == cur) b:SetShown(not first) end
    ui.toMini:SetShown(not first)
    ui.demo:SetShown(C.isDemoMode())
    ui.demo:SetLabel(L["Sample data is on. Switch it off"])
    for key, p in pairs(UI.pages) do p:SetShown(key == cur) end
    UI.pages[cur]:Refresh()
  end)
  refreshing = false
  if not ok then warn(err) end
end

-- four times a second while a window is open: only what runs by itself
function UI.tick()
  if refreshing or not AWASavedSessionsDB.setupDone then return end
  if ui.mini:IsShown() then UI.tickMini()
  elseif ui.frame:IsShown() and S.activeTab == "home" then UI.pages.home:Tick() end
end
function UI.refreshLocation() UI.tick() end

function UI.resetWindow()
  local st = C.getSettings()
  st.pos, st.posMini, st.posReminder = nil, nil, nil
  st.windowW, st.windowH, st.windowScale = UI.W, UI.H, 100
  if ui.frame then
    sizeFrame()
    ui.frame:SetScale(1) ui.mini:SetScale(1)
    ui.frame:SetSize(UI.w, UI.h)
    placeFrame(ui.frame, "pos", 0, 40)
    placeFrame(ui.mini, "posMini", 0, 220)
    UI.layout()
  end
  if ui.reminder then placeFrame(ui.reminder, "posReminder", 0, 230) end
  UI.show(true)
end

-- called at login and after every change in Settings
function UI.applySettings()
  local st = C.getSettings()
  T.opacity = math.max(0, math.min(1, (tonumber(st.bgOpacity) or 100) / 100))
  T.pressMoves = st.buttonFeedback ~= false
  T.setLook(st.look or "modern")
  if ui.frame then
    scaleFrame(ui.frame, "pos", wantedScale())
    scaleFrame(ui.mini, "posMini", wantedScale())
  end
  if UISpecialFrames then
    local at
    for i, name in ipairs(UISpecialFrames) do if name == "AWAMainFrame" then at = i end end
    if st.escCloses ~= false and not at then table.insert(UISpecialFrames, "AWAMainFrame")
    elseif st.escCloses == false and at then table.remove(UISpecialFrames, at) end
  end
  UI.applyMinimap()
  UI.refresh()
end

----------------------------------------------------------------------------------------------------
-- Home: the run that is going on
----------------------------------------------------------------------------------------------------

local function runWords()
  if C.isSessionTicking() then return "run" end
  if S.isRunning then return "pause" end
  if C.getElapsedSeconds() > 0 or C.getTotalCollected() > 0 then return "stop" end
  return "idle"
end

-- nothing gathered and nothing saved yet: Home shows the first steps instead of zeros
local function isFirstDay()
  local db = AWASavedSessionsDB
  return #db.sessions == 0 and #db.history == 0 and runWords() == "idle"
end

function UI.openRecord(kind, id)
  S.sessionList = kind
  if kind == "history" then S.selectedHistoryId = id else S.selectedSessionId = id end
  S.mergeMode = false
  UI.selectTab("sessions")
end

function UI.buildHome(page)
  UI.head(page)
  page.filter = T.dropdown(page, 140, {}, function(_, key) S.liveFilter = key UI.refresh() end)
  page.filter:SetPoint("TOPRIGHT", -14, -14)
  local live = CreateFrame("Frame", nil, page)
  live:SetAllPoints()
  page.live = live
  page.tiles = UI.tiles(live, 4, -54)
  T.tip(page.tiles[1], function() return L["Time"], L["Paused time is not counted."] end)
  T.tip(page.tiles[2], function() return L["Collected"], L["All items this run counted."] end)
  T.tip(page.tiles[3], function() return L["Value so far"], L["The best way to sell, raw or smelted, with the last auction house prices."] end)
  T.tip(page.tiles[4], function() return L["Gold per hour"], L["Value so far divided by the time."] end)

  page.start = T.button(live, "", nil, 24, "go")
  page.start.onClick = C.startSession
  page.pause = T.button(live, "", nil, 24)
  page.pause.onClick = C.pauseSession
  page.stop = T.button(live, "", nil, 24)
  page.stop.onClick = C.stopSession
  page.note = T.button(live, "", nil, 24)
  page.note.onClick = function() UI.openNote("live") end
  T.tip(page.note, function()
    local n = C.getNoteFor("live")
    return L["Note"], n ~= "" and n or L["Write down what was special about this run."]
  end)
  page.reset = T.button(live, "", nil, 24, "quiet")
  page.reset.onClick = C.resetSession
  T.tip(page.reset, function() return L["Reset"], L["Starts again at zero. What you gathered stays in your history."] end)
  page.swap = T.button(live, "", nil, 24)
  page.swap.onClick = C.executeLayerSwap
  T.tip(page.swap, L["SWAP"], "")
  page.bags = T.button(live, "", nil, 24, "gold")
  page.bags.onClick = AWA.saveBagScan
  T.tip(page.bags, function() return L["SCAN BAGS"], L["Saves what the raw materials in your bags are worth right now. You find it under Sessions."] end)

  -- after Stop: keep this run?
  local bar = T.box(live, "sel", "gold")
  bar:SetPoint("TOPLEFT", 14, -154) bar:SetPoint("TOPRIGHT", -14, -154)
  bar:SetHeight(38)
  page.bar = bar
  bar.q = T.text(bar, 12.5, "ink")
  bar.q:SetPoint("LEFT", 10, 0)
  bar.no = T.button(bar, "", nil, 24, "quiet")
  bar.no:SetPoint("RIGHT", -10, 0)
  bar.no.onClick = C.resetSession
  bar.yes = T.button(bar, "", nil, 24)
  bar.yes:SetPoint("RIGHT", bar.no, "LEFT", -12, 0)
  bar.name = T.input(bar, 200, "")
  bar.name:SetPoint("LEFT", bar.q, "RIGHT", 10, 0)
  bar.name:SetPoint("RIGHT", bar.yes, "LEFT", -8, 0)
  local function save() C.saveCurrentSession(bar.name:GetText()) end
  bar.yes.onClick = save
  bar.name.onEnter = save

  page.table = T.table(live, {
    { key = "item", title = function() return L["Material"] end, width = 164, kind = "item", justify = "LEFT", flex = true, sort = true, desc = false },
    { key = "type", title = function() return L["Type"] end, width = 78, color = "dim", sort = true, desc = false },
    { key = "run", title = function() return L["This run"] end, width = 72, sort = true },
    { key = "bags", title = function() return L["In bags"] end, width = 66, sort = true },
    { key = "price", title = function() return L["Price each"] end, width = 86, sort = true,
      tip = { function() return L["Price each"], L["The lowest offer of your last scan, without the auction cut."] end } },
    { key = "value", title = function() return L["Value"] end, width = 90, sort = true,
      tip = { function() return L["Value"], L["What you gathered in this run, sold raw."] end } },
  }, 25, { scroll = true, empty = function()
    if S.liveFilter ~= "collected" then return L["Nothing found. Try another type."] end
    return S.isRunning and L["Nothing collected yet. Loot shows up here."] or L["Nothing collected yet. Press Start and gather something."]
  end })

  local card = T.card(live)
  page.card = card
  card:SetWidth(UI.SIDE_W)
  card.stack = UI.stack(card)
  page.latest = T.text(live, 13.5, "gold")
  page.latest:SetPoint("TOPLEFT", card, "BOTTOMLEFT", 0, -12)
  page.runs = {}

  -- the first day
  local day = T.card(page)
  page.day = day
  day:SetPoint("TOPLEFT", 14, -54) day:SetPoint("TOPRIGHT", -14, -54)
  day:SetHeight(216)
  day.title = T.text(day, 13.5, "gold")
  day.title:SetPoint("TOPLEFT", 14, -12)
  day.steps = {}
  for i = 1, 3 do
    local r = CreateFrame("Frame", nil, day)
    r:SetPoint("TOPLEFT", 14, -34 - (i - 1) * 58) r:SetPoint("TOPRIGHT", -14, -34 - (i - 1) * 58)
    r:SetHeight(58)
    r.name = T.text(r, 13, "ink")
    r.name:SetPoint("TOPLEFT", 0, -13)
    r.text = T.text(r, 11.5, "dim")
    r.text:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -3)
    if i < 3 then
      r.line = T.tex(r, "line", "BORDER")
      r.line:SetHeight(1) r.line:SetPoint("BOTTOMLEFT") r.line:SetPoint("BOTTOMRIGHT")
    end
    day.steps[i] = r
  end
  day.start = T.button(day.steps[1], "", nil, 24, "go")
  day.start:SetPoint("RIGHT", 0, 0)
  day.start.onClick = C.startSession
  day.wait = T.text(day.steps[2], 12.5, "dim", "RIGHT")
  day.wait:SetPoint("RIGHT", 0, 0)
  day.bags = T.button(day.steps[3], "", nil, 24, "gold")
  day.bags:SetPoint("RIGHT", 0, 0)
  day.bags.onClick = AWA.saveBagScan

  function page:Layout(w, h)
    self.w, self.h = w, h
    self.tiles:Layout(w)
  end

  function page:FillCard(ls)
    local st = self.card.stack
    st:Start(9, UI.SIDE_W - 20)
    st:Head(L["Where you are"])
    local p = UI.herePlace()
    st:Text(UI.placeText(p))
    local where = {}
    if p and p.continent then where[#where + 1] = p.continent end
    if p and p.x then where[#where + 1] = Loc.coords(p) end
    st:Text(#where > 0 and table.concat(where, ", ") or "-", "dim", 12)
    if C.isLayerSwapIntegrationOn() then
      st:Line()
      if ls.loaded then
        st:Pair(L["Layer"], UI.layerName(ls))
        st:Pair(L["Swaps left this hour"], UI.swapsLeft(ls))
        st:Pair(L["Swaps in this run"], tostring(S.sessionSwaps or 0))
      else
        st:Text(L["Install LayerSwap to swap layers."], "dim", 12)
      end
    end
    local note = C.getNoteFor("live")
    if note ~= "" then
      st:Line()
      st:Text(note)
    end
    self.card:SetHeight(st:Finish() + 9)
  end

  function page:FillTiles()
    local state = runWords()
    local secs = C.getElapsedSeconds()
    local n, types = C.getTotalCollected()
    local res = C.getLiveValuation()
    local known = n > 0 and res and not (res.noScan and not res.vendorUsed)
    self.tiles:Set(1, L["Time"], C.formatDuration(secs), state == "pause" and "mid" or "ink")
    self.tiles:Set(2, L["Collected"], tostring(n), "ink", F(types == 1 and "%d type" or "%d types", types))
    self.tiles:Set(3, L["Value so far"], known and UI.short(res.totalBest) or "-", "gold", known and F("raw %s", UI.short(res.totalRaw)) or "")
    self.tiles:Set(4, L["Gold per hour"], known and secs >= 60 and UI.short(math.floor(res.totalBest * 3600 / secs)) or "-", "ink")
  end

  function page:Tick()
    if not self.live:IsShown() then return end
    self:FillTiles()
    local ls = C.getLayerSwapStatus()
    UI.paintSwap(self.swap, ls)
    self:FillCard(ls)
  end

  function page:Refresh()
    local day1 = isFirstDay()
    self.live:SetShown(not day1)
    self.day:SetShown(day1)
    self.filter:SetShown(not day1)
    self.title:SetText(L["This run"])
    if day1 then
      self.desc:SetText(L["AWA is ready. Your first run shows up here."])
      local d = self.day
      d.title:SetText(L["Your first steps"])
      local words = { { "Start a run", "Press Start, then gather as usual. AWA counts by itself." },
        { "Visit the auction house", "AWA reads the prices there, so it can tell you what things are worth." },
        { "Already have materials?", "See what the raw materials in your bags are worth right now." } }
      for i, r in ipairs(d.steps) do r.name:SetText(L[words[i][1]]) r.text:SetText(L[words[i][2]]) end
      d.start:SetLabel(L["Start"], true)
      d.bags:SetLabel(L["SCAN BAGS"], true)
      local done = P.hasAnyScan()
      d.wait:SetText(done and L["Done"] or L["Waiting"])
      T.setColor(d.wait, done and "up" or "dim")
      return
    end

    local state = runWords()
    self.desc:SetText(({
      run = L["What you gathered and what it is worth. |cff6fdc6aRunning.|r Ore, herbs and raw drops are counted."],
      pause = L["What you gathered and what it is worth. |cffffd54aPaused.|r Time and loot are not counted."],
      stop = L["What you gathered and what it is worth. |cffffd54aStopped.|r The run is in your history."],
      idle = L["What you gather and what it is worth. Press Start before you go."],
    })[state])
    self.filter:SetOptions(UI.typeOptions({ { "collected", L["Collected"] }, { "all", L["Everything"] } }))
    self.filter:SetKey(S.liveFilter)

    -- the buttons
    local ls = C.getLayerSwapStatus()
    self.start:SetShown(state ~= "run")
    self.start:SetLabel(state == "idle" and L["Start"] or L["Resume"], true)
    self.pause:SetShown(state == "run")
    self.pause:SetLabel(L["Pause"], true)
    self.stop:SetShown(state == "run" or state == "pause")
    self.stop:SetLabel(L["Stop"], true)
    self.note:SetLabel(L["Note"], true)
    self.reset:SetShown(state ~= "idle")
    self.reset:SetLabel(L["Reset"], true)
    UI.flow(self.live, { self.start, self.pause, self.stop, self.note, self.reset }, 14, -122, 500)
    UI.paintSwap(self.swap, ls)
    self.swap:ClearAllPoints()
    self.swap:SetPoint("TOPRIGHT", self.live, "TOPRIGHT", -14, -122)
    self.bags:SetLabel(L["SCAN BAGS"], true)
    self.bags:ClearAllPoints()
    if self.swap:IsShown() then self.bags:SetPoint("RIGHT", self.swap, "LEFT", -6, 0)
    else self.bags:SetPoint("TOPRIGHT", self.live, "TOPRIGHT", -14, -122) end

    -- keep this run?
    local ask = state == "stop" and S.pendingSave
    if ask and not self.bar:IsShown() then self.bar.name:SetText(Loc.short(S.sessionPlaces) or "") end
    self.bar:SetShown(ask and true or false)
    self.bar.q:SetText(L["Keep this run?"])
    self.bar.name:SetHint(L["Name, for example Silithus loop"])
    self.bar.yes:SetLabel(L["Save run"], true)
    self.bar.no:SetLabel(L["Only keep it in history"], true)
    local y = ask and 200 or 156

    self:FillTiles()

    -- the materials
    self.table:ClearAllPoints()
    self.table:SetPoint("TOPLEFT", self.live, "TOPLEFT", 14, -y)
    self.table:SetPoint("BOTTOMRIGHT", self.live, "BOTTOMRIGHT", -(14 + UI.SIDE_W + 18), 12)
    local opts, bags, rows = P.getOptions(), C.scanBagCountsByName(), {}
    if C.isDemoMode() then bags = AWA.demoBagCounts() end
    for _, item in ipairs(AWA.ITEMS) do
      local n = S.sessionCounts[item.name] or 0
      local want = S.liveFilter == "collected" and n > 0 or S.liveFilter == item.category
        or (S.liveFilter == "all" and (n > 0 or C.isItemTracked(item)))
      if want then
        local unit, src = P.unitSell(item.name, opts)
        local inBags = bags[item.name] or 0
        local name = C.getItemDisplayName(item)
        rows[#rows + 1] = {
          cells = { item = { item, name }, type = UI.typeName(item), run = { n > 0 and "+" .. n or "-", n > 0 and "up" or "dim" },
            bags = inBags > 0 and tostring(inBags) or "-", price = UI.value(unit, src == "vendor"),
            value = n > 0 and unit and UI.value(unit * n, src == "vendor") or "-" },
          sort = { item = name, run = n, bags = inBags, price = unit or -1, value = (unit or 0) * n },
        }
      end
    end
    self.table:SetData(rows)

    -- the right side
    self.card:ClearAllPoints()
    self.card:SetPoint("TOPRIGHT", self.live, "TOPRIGHT", -14, -y)
    self:FillCard(ls)
    self.latest:SetText(L["Latest runs"])
    local room = (self.h or 500) - y - (self.card:GetHeight() or 150) - 32 - 12
    local shown = 0
    for i, rec in ipairs(AWASavedSessionsDB.history) do
      if i * 25 > room or i > 20 then break end
      shown = i
      local r = self.runs[i]
      if not r then
        r = CreateFrame("Button", nil, self.live)
        r:SetSize(UI.SIDE_W, 25)
        r:SetPoint("TOPLEFT", self.latest, "BOTTOMLEFT", 0, -4 - (i - 1) * 25)
        r.value = T.text(r, 12.5, "dim", "RIGHT")
        r.value:SetPoint("RIGHT", -8, 0)
        r.name = T.text(r, 12.5, "ink")
        r.name:SetPoint("LEFT", 8, 0)
        r.name:SetPoint("RIGHT", r.value, "LEFT", -8, 0)
        T.hover(r)
        r:SetScript("OnClick", function(b) UI.openRecord("history", b.id) end)
        self.runs[i] = r
      end
      r.id = rec.id
      local res = C.getRecordValuation(rec)
      r.name:SetText(UI.recName(rec))
      r.value:SetText(res and #res.rows > 0 and not (res.noScan and not res.vendorUsed) and UI.short(res.totalBest) or "-")
      r:Show()
    end
    for i = shown + 1, #self.runs do self.runs[i]:Hide() end
    self.latest:SetShown(shown > 0)
  end
end

----------------------------------------------------------------------------------------------------
-- Sessions: saved runs and history, a list and the details
----------------------------------------------------------------------------------------------------

local function worth(rec)
  local res = C.getRecordValuation(rec)
  if not res or #res.rows == 0 or (res.noScan and not res.vendorUsed) then return nil, res end
  return res.totalBest, res
end

function UI.buildSessions(page)
  UI.head(page)
  page.seg = T.seg(page, { "a", "b" }, function(i)
    S.sessionList = i == 2 and "history" or "saved"
    S.mergeMode, page.armed, page.editing = false, nil, nil
    page.scroll:SetVerticalScroll(0)
    UI.refresh()
  end)
  page.seg:SetPoint("TOPRIGHT", -14, -14)
  page.sort = T.dropdown(page, 170, {}, function(_, key) C.getSettings().sessionSort = key UI.refresh() end)
  page.sort:SetPoint("RIGHT", page.seg, "LEFT", -8, 0)

  local list = T.card(page)
  list:SetPoint("TOPLEFT", 14, -54)
  list:SetPoint("BOTTOMRIGHT", -(14 + UI.SIDE_W + 18), 46)
  page.scroll = T.scroll(list)
  page.scroll:SetPoint("TOPLEFT", 1, -1) page.scroll:SetPoint("BOTTOMRIGHT", -1, 1)
  page.empty = T.text(list, 12.5, "dim", "CENTER")
  page.empty:SetPoint("CENTER")
  page.rows = {}

  -- under the list: put runs together
  page.merge = T.button(page, "", nil, 24)
  page.merge:SetPoint("BOTTOMLEFT", 14, 12)
  page.merge.onClick = function() S.mergeMode, S.mergeSelected = true, {} UI.refresh() end
  page.foot = T.text(page, 12, "dim")
  page.mergeName = T.input(page, 240, "")
  page.mergeName:SetPoint("BOTTOMLEFT", 14, 12)
  page.mergeGo = T.button(page, "", nil, 24, "go")
  page.mergeGo:SetPoint("LEFT", page.mergeName, "RIGHT", 8, 0)
  local function merge()
    if C.countMergeSelected() < 2 then return end
    C.mergeSelectedSessions(page.mergeName:GetText())
    page.mergeName:SetText("")
    UI.refresh()
  end
  page.mergeGo.onClick = merge
  page.mergeName.onEnter = merge
  page.mergeNo = T.button(page, "", nil, 24)
  page.mergeNo:SetPoint("LEFT", page.mergeGo, "RIGHT", 6, 0)
  page.mergeNo.onClick = function() S.mergeMode, S.mergeSelected = false, {} UI.refresh() end

  -- the details
  local d = T.card(page)
  page.detail = d
  d:SetPoint("TOPRIGHT", -14, -54) d:SetPoint("BOTTOMRIGHT", -14, 12)
  d:SetWidth(UI.SIDE_W)
  d.scroll = T.scroll(d)
  d.stack = UI.stack(d.scroll.child)
  d.none = T.text(d, 12.5, "dim", "CENTER")
  d.none:SetPoint("CENTER")
  d.name = T.input(d, UI.SIDE_W - 20, "")
  d.name:SetPoint("TOPLEFT", 10, -10)
  d.foot = CreateFrame("Frame", nil, d)
  d.foot:SetPoint("BOTTOMLEFT", 0, 0) d.foot:SetPoint("BOTTOMRIGHT", 0, 0)
  d.foot.line = T.tex(d.foot, "line", "BORDER")
  d.foot.line:SetHeight(1) d.foot.line:SetPoint("TOPLEFT", 1, 0) d.foot.line:SetPoint("TOPRIGHT", -1, 0)
  local function button(kind, fn)
    local b = T.button(d.foot, "", nil, 24, kind)
    b.onClick = function() if page.rec then fn(page.rec) end end
    return b
  end
  d.save = button("btn", function(r) C.archiveHistorySession(r.id) UI.refresh() end)
  d.smelt = button("btn", function(r)
    S.calcSource = { kind = S.sessionList == "history" and "history" or "session", id = r.id }
    UI.selectTab("smelting")
  end)
  d.note = button("btn", function(r) UI.openNote(S.sessionList == "history" and "history" or "session", r.id, UI.recName(r)) end)
  local function rename()
    if page.editing then
      local id = page.editing
      page.editing = nil
      C.renameSavedSession(id, d.name:GetText())
    end
  end
  d.edit = button("btn", function(r)
    if page.editing then rename() return end
    page.editing = r.id
    d.name:SetText(UI.recName(r))
    d.name:SetFocus()
    UI.refresh()
  end)
  d.name.onEnter = rename
  d.name:HookScript("OnEscapePressed", function() page.editing = nil UI.refresh() end)
  d.del = button("danger", function(r)
    local key = S.sessionList .. r.id
    if page.armed ~= key then
      page.armed = key
      UI.refresh()
      if C_Timer and C_Timer.After then
        C_Timer.After(4, function() if page.armed == key then page.armed = nil UI.refresh() end end)
      end
      return
    end
    page.armed = nil
    if S.sessionList == "history" then C.deleteHistorySession(r.id) else C.deleteSavedSession(r.id) end
  end)

  local function newRow(i)
    local r = CreateFrame("Button", nil, page.scroll.child)
    r:SetHeight(44)
    r:SetPoint("TOPLEFT", 0, -(i - 1) * 44) r:SetPoint("TOPRIGHT", 0, -(i - 1) * 44)
    r.bg = r:CreateTexture(nil, "BACKGROUND")
    r.bg:SetAllPoints()
    r.line = r:CreateTexture(nil, "BORDER")
    r.line:SetHeight(1) r.line:SetPoint("BOTTOMLEFT") r.line:SetPoint("BOTTOMRIGHT")
    r.line:SetColorTexture(1, 1, 1, 0.05)
    T.hover(r, 0.06)
    r.value = T.text(r, 12.5, "ink", "RIGHT")
    r.value:SetPoint("TOPRIGHT", -12, -7)
    r.per = T.text(r, 11.5, "dim", "RIGHT")
    r.per:SetPoint("BOTTOMRIGHT", -12, 7)
    r.name = T.text(r, 12.5, "ink")
    r.name:SetPoint("TOPLEFT", 10, -7)
    r.name:SetPoint("RIGHT", r.value, "LEFT", -10, 0)
    r.info = T.text(r, 11.5, "dim")
    r.info:SetPoint("BOTTOMLEFT", 10, 7)
    r.info:SetPoint("RIGHT", r.per, "LEFT", -10, 0)
    r:SetScript("OnClick", function(self)
      if S.mergeMode then
        if self.rec.kind ~= "bagscan" then C.toggleMergeSelection(self.rec.id) end
        return
      end
      page.armed, page.editing = nil, nil
      if S.sessionList == "history" then S.selectedHistoryId = self.rec.id else S.selectedSessionId = self.rec.id end
      d.scroll:SetVerticalScroll(0)
      UI.refresh()
    end)
    return r
  end

  function page:Refresh()
    local hist = S.sessionList == "history"
    if hist then S.mergeMode = false end
    local pick = S.mergeMode
    self.title:SetText(L["Sessions"])
    self.desc:SetText(pick and L["Pick two or more runs to put together."] or hist
      and L["Your last 50 runs, kept by themselves. Save the ones you like."] or L["The runs you kept. Click one to see more."])
    self.seg:SetLabels({ L["Saved"], L["History"] })
    self.seg:Set(hist and 2 or 1)
    self.sort:SetOptions({ { "date", L["Newest first"] }, { "gph", L["Best gold per hour"] } })
    self.sort:SetKey(C.getSettings().sessionSort)

    -- the list
    local src = hist and AWASavedSessionsDB.history or AWASavedSessionsDB.sessions
    local recs, gph, place, top = {}, {}, {}, nil
    for i, rec in ipairs(src) do
      recs[i], place[rec] = rec, i
      gph[rec] = C.getRecordGoldPerHour(rec)
      if gph[rec] and (not top or gph[rec] > top) then top = gph[rec] end
    end
    if C.getSettings().sessionSort == "gph" then
      table.sort(recs, function(a, b)
        local x, y = gph[a] or -1, gph[b] or -1
        if x ~= y then return x > y end
        return place[a] < place[b]
      end)
    end
    local want = hist and S.selectedHistoryId or not hist and S.selectedSessionId or nil
    local cur
    for _, rec in ipairs(recs) do if rec.id == want then cur = rec end end
    cur = cur or recs[1]
    self.rec = cur
    for i, rec in ipairs(recs) do
      local r = self.rows[i] or newRow(i)
      self.rows[i] = r
      r.rec = rec
      local bag = rec.kind == "bagscan"
      local name = UI.recName(rec)
      if top and #recs > 1 and gph[rec] == top then name = name .. "  " .. T.color(L["best gold per hour"], "up") end
      r.name:SetText(name)
      r.value:SetText(UI.short((worth(rec))))
      if bag then
        r.info:SetText(L["Bags"])
        r.per:SetText(rec.createdAt or "")
      else
        local where = Loc.short(rec.places)
        r.info:SetText(C.formatDuration(rec.durationSeconds) .. ", " .. (where or rec.createdAt or ""))
        r.per:SetText(gph[rec] and F("%s per hour", UI.short(gph[rec])) or "-")
      end
      local on
      if pick then on = S.mergeSelected[rec.id] else on = rec == cur end
      if on then T.solid(r.bg, "sel") else r.bg:SetColorTexture(0, 0, 0, 0) end
      r:SetAlpha(pick and bag and 0.4 or 1)
      r:Show()
    end
    for i = #recs + 1, #self.rows do self.rows[i]:Hide() end
    self.scroll.child:SetHeight(math.max(1, #recs * 44))
    self.scroll:Update()
    self.empty:SetText(#recs == 0 and (hist and L["No runs yet. Every run you stop shows up here."] or L["No saved runs yet. Stop a run and press Save run."]) or "")

    -- under the list
    local canMerge = not hist and AWA.countMergeable() >= 2
    local n = C.countMergeSelected()
    self.merge:SetShown(canMerge and not pick)
    self.merge:SetLabel(L["Merge runs"], true)
    self.foot:SetShown(not pick)
    self.foot:ClearAllPoints()
    if canMerge then self.foot:SetPoint("LEFT", self.merge, "RIGHT", 10, 0) else self.foot:SetPoint("BOTTOMLEFT", 14, 18) end
    self.foot:SetText(hist and F("%d of 50 runs", #recs) or canMerge and L["Puts several runs into one."] or "")
    self.mergeName:SetShown(pick) self.mergeGo:SetShown(pick) self.mergeNo:SetShown(pick)
    self.mergeName:SetHint(L["Name of the combined run"])
    self.mergeGo:SetLabel(n < 2 and L["Merge runs"] or F("Merge %d runs", n), true)
    self.mergeGo:SetEnabledLook(n >= 2)
    self.mergeNo:SetLabel(L["Cancel"], true)
    self:FillDetail(cur, hist)
  end

  function page:FillDetail(rec, hist)
    local st = d.stack
    if self.editing and (hist or not rec or self.editing ~= rec.id) then self.editing = nil end
    d.none:SetText(rec and "" or L["Click a run to see more."])
    d.foot:SetShown(rec ~= nil)
    d.scroll:SetShown(rec ~= nil)
    d.name:SetShown(self.editing ~= nil)
    d.name:SetHint(L["Name of this run"])
    if not rec then return end
    local bag = rec.kind == "bagscan"

    d.save:SetShown(hist)
    if hist then
      local saved = C.isHistoryArchived(rec.id)
      d.save:SetLabel(saved and L["Saved"] or L["Save run"], true)
      d.save:SetEnabledLook(not saved)
    end
    d.smelt:SetLabel(L["Open in Smelting"], true)
    d.note:SetLabel(L["Note"], true)
    d.edit:SetShown(not hist)
    d.edit:SetLabel(self.editing and L["Save name"] or L["Edit"], true)
    d.del:SetLabel(self.armed == (S.sessionList .. rec.id) and L["Sure? Click again"] or L["Delete"], true)
    d.foot:SetHeight(UI.flow(d.foot, { d.save, d.smelt, d.note, d.edit, d.del }, 10, -10, UI.SIDE_W - 20) + 20)
    d.scroll:ClearAllPoints()
    d.scroll:SetPoint("TOPLEFT", 1, self.editing and -40 or -1)
    d.scroll:SetPoint("BOTTOMRIGHT", d.foot, "TOPRIGHT", -1, 0)

    st:Start(9, UI.SIDE_W - 24)
    if not self.editing then st:Head(UI.recName(rec), 16) st:Gap(2) end
    if not bag then st:Pair(L["Timer"], C.formatDuration(rec.durationSeconds)) end
    st:Pair(L["Items"], tostring(rec.totalCollected or 0))
    if not bag and C.isLayerSwapIntegrationOn() then st:Pair(L["Swaps"], tostring(tonumber(rec.layerSwaps) or 0)) end
    st:Pair(L["Date"], rec.createdAt or "-")
    if not bag then st:Long(L["Location"], Loc.summary(rec.places) or "-") end
    st:Gap(6)
    st:Head(L["Value"])
    local best, res = worth(rec)
    st:Pair(bag and L["Probable profit"] or L["Best value"], UI.value(best, res and res.noScan), "gold")
    st:Pair(L["All raw"], best and UI.value(res.totalRaw, res.noScan) or "-")
    st:Pair(L["Smelting adds"], best and UI.signed(res.uplift) or "-", best and UI.upKey(res.uplift) or "ink")
    if not bag then
      local g = C.getRecordGoldPerHour(rec)
      st:Pair(L["Gold per hour"], UI.short(g))
    end
    if not best and (rec.totalCollected or 0) > 0 then st:Text(L["Scan the auction house once to see values."], "dim", 12) end
    st:Gap(6)
    st:Head(L["Items"])
    local act = {}
    for _, row in ipairs(res and res.rows or {}) do
      if row.combo then act["Copper Ore"], act["Tin Ore"] = "smelt", "smelt" elseif not act[row.name] then act[row.name] = row.action end
    end
    local words = { smelt = { L["smelt"], "up" }, raw = { L["sell raw"], "dim" }, need = { L["no price yet"], "mid" } }
    for _, it in ipairs(rec.items or {}) do
      local w = words[act[it.name] or "need"]
      st:Pair((it.count or 0) .. " " .. C.displayNameForSaved(it.name), w[1], w[2], UI.catalog(it.name) or { category = it.category })
    end
    if type(rec.note) == "string" and rec.note ~= "" then
      st:Gap(6)
      st:Head(L["Note"])
      st:Text(rec.note)
    end
    d.scroll.child:SetHeight(st:Finish() + 10)
    d.scroll:Update()
  end
end

----------------------------------------------------------------------------------------------------
-- Smelting: what to smelt and what to sell raw
----------------------------------------------------------------------------------------------------

local function smeltSources()
  local list, saved = { { "live:0", L["This run"], S.sessionCounts } }, {}
  for _, r in ipairs(AWASavedSessionsDB.sessions) do
    if r.sourceHistoryId then saved[r.sourceHistoryId] = true end
    list[#list + 1] = { "session:" .. r.id, UI.recName(r), r }
  end
  for _, r in ipairs(AWASavedSessionsDB.history) do
    local open = S.calcSource and S.calcSource.kind == "history" and S.calcSource.id == r.id
    if open or not saved[r.id] then list[#list + 1] = { "history:" .. r.id, UI.recName(r), r } end
  end
  return list
end

function UI.buildSmelting(page)
  UI.head(page)
  page.src = T.dropdown(page, 250, {}, function(_, key)
    local kind, id = key:match("^(%a+):(%d+)$")
    S.calcSource = { kind = kind, id = tonumber(id) }
    UI.refresh()
  end)
  page.src:SetPoint("TOPRIGHT", -14, -14)
  T.tip(page.src, function() return L["What to smelt"], L["Pick this run, a saved run or one from your history."] end)
  page.tiles = UI.tiles(page, 4, -54)
  page.scroll = T.scroll(page)
  page.scroll:SetPoint("TOPLEFT", 14, -122) page.scroll:SetPoint("BOTTOMRIGHT", -14, 36)
  local ch = page.scroll.child
  page.h1 = T.text(ch, 13.5, "gold")
  page.h1:SetPoint("TOPLEFT", 0, 0)
  page.todo = T.table(ch, {
    { key = "item", title = function() return L["Material"] end, width = 230, kind = "item", justify = "LEFT", sort = true, desc = false },
    { key = "way", title = function() return L["Best way"] end, width = 200, justify = "LEFT", flex = true },
    { key = "raw", title = function() return L["Raw value"] end, width = 110, sort = true },
    { key = "best", title = function() return L["Best value"] end, width = 110, sort = true },
  }, 25, { empty = function() return L["Nothing collected in this run yet."] end })
  page.todo:SetPoint("TOPLEFT", 0, -22) page.todo:SetPoint("TOPRIGHT", -8, -22)
  page.h2 = T.text(ch, 13.5, "gold")
  page.h2:SetPoint("TOPLEFT", page.todo, "BOTTOMLEFT", 0, -14)
  page.all = T.table(ch, {
    { key = "item", title = function() return L["Bar"] end, width = 176, kind = "item", justify = "LEFT", sort = true, desc = false },
    { key = "needs", title = function() return L["Needs"] end, width = 180, justify = "LEFT", color = "dim", flex = true },
    { key = "skill", title = function() return L["Mining"] end, width = 66, sort = true, desc = false,
      tip = { function() return L["Mining"], L["The Mining skill you need for this recipe."] end } },
    { key = "cost", title = function() return L["Cost"] end, width = 86, sort = true,
      tip = { function() return L["Cost"], L["What you would get for the ingredients if you sold them."] end } },
    { key = "worth", title = function() return L["Worth"] end, width = 86, sort = true },
    { key = "profit", title = function() return L["Profit"] end, width = 86, sort = true },
    { key = "better", title = function() return L["Better"] end, width = 130 },
  }, 25)
  page.all:SetPoint("TOPLEFT", page.h2, "BOTTOMLEFT", 0, -6) page.all:SetPoint("RIGHT", page.todo, "RIGHT", 0, 0)
  page.foot = T.text(page, 12, "dim")
  page.foot:SetPoint("BOTTOMLEFT", 14, 13) page.foot:SetPoint("BOTTOMRIGHT", -14, 13)

  function page:Layout(w) self.tiles:Layout(w) end
  function page:Refresh()
    self.title:SetText(L["Smelting"])
    self.desc:SetText(L["What to smelt and what to sell raw, with the last auction house prices."])
    local list = smeltSources()
    self.src:SetOptions(list)
    local cur = S.calcSource and (S.calcSource.kind .. ":" .. S.calcSource.id)
    local known = false
    for _, s in ipairs(list) do if s[1] == cur then known = true end end
    if not known then -- this run, or the newest one if nothing is collected yet
      cur = (C.getTotalCollected() > 0 or #list == 1) and "live:0" or list[2][1]
    end
    self.src:SetKey(cur)
    local pick = list[self.src.value]
    local res = pick[1] == "live:0" and C.getLiveValuation() or P.evaluateCounts(P.countsFromRecord(pick[3]))
    local has = #res.rows > 0 and not (res.noScan and not res.vendorUsed)
    self.tiles:Set(1, L["Best value"], has and UI.short(res.totalBest) or "-", "gold")
    self.tiles:Set(2, L["All raw"], has and UI.short(res.totalRaw) or "-")
    self.tiles:Set(3, L["Smelting adds"], has and UI.signed(res.uplift) or "-", has and UI.upKey(res.uplift) or "ink")
    self.tiles:Set(4, L["Coal needed"], tostring(res.coal or 0), "ink", (res.coalCost or 0) > 0 and F("costs %s", UI.short(res.coalCost)) or "")

    self.h1:SetText(L["What to do"])
    local rows = {}
    for i, r in ipairs(res.rows) do
      local item = UI.catalog(r.name)
      local name = r.combo and F("%d %s, %d %s", r.copperUsed, C.displayNameForSaved("Copper Ore"), r.tinUsed, C.displayNameForSaved("Tin Ore"))
        or (r.qty .. " " .. C.displayNameForSaved(r.name))
      rows[i] = { cells = { item = { item or { category = r.category }, name },
          way = { r.text, r.action == "smelt" and "up" or r.action == "need" and "mid" or "dim" },
          raw = UI.value(r.raw, r.rawSource == "vendor"), best = UI.value(r.best, r.vendor) },
        sort = { item = C.displayNameForSaved(r.name), raw = r.raw or -1, best = r.best or -1 } }
    end
    self.todo:SetData(rows)

    self.h2:SetText(L["All recipes"] .. "  " .. T.color(L["for one smelt"], "dim"))
    rows = {}
    local words = { smelt = { L["Smelt"], "up" }, raw = { L["Sell raw"], "dim" }, need = { L["No price yet"], "mid" } }
    for i, r in ipairs(P.recipeTable()) do
      local needs = {}
      for k, inp in ipairs(r.recipe.inputs) do needs[k] = inp[2] .. " " .. C.displayNameForSaved(inp[1]) end
      local name = C.displayNameForSaved(r.recipe.output)
      rows[i] = { cells = { item = { UI.catalog(r.recipe.output), r.yield > 1 and (r.yield .. " " .. name) or name },
          needs = table.concat(needs, ", "), skill = tostring(r.recipe.skill), cost = UI.value(r.cost), worth = UI.value(r.value, r.vendor),
          profit = { UI.signed(r.profit), UI.upKey(r.profit) }, better = r.verdict == "locked" and { r.reason, "dim" } or words[r.verdict] },
        sort = { item = name, skill = r.recipe.skill, cost = r.cost or -1, worth = r.value or -1, profit = r.profit or -1e9 } }
    end
    self.all:SetData(rows)
    self.scroll.child:SetHeight(22 + (self.todo:GetHeight() or 50) + 36 + (self.all:GetHeight() or 50) + 6)
    self.scroll:Update()

    local foot = { UI.priceAge() }
    if P.getOptions().ahCut and P.hasAnyScan() then foot[#foot + 1] = L["The 5% auction cut is already taken off."] end
    if res.vendorUsed and C.getSettings().vendorHighlight ~= false then foot[#foot + 1] = L["A star marks vendor prices."] end
    local skill = C.skillNote(res)
    if skill then foot = { UI.priceAge(), skill } end
    self.foot:SetText(table.concat(foot, " "))
  end
end

-- "Prices read 30 min ago, 98 of 108 materials listed."
function UI.priceAge()
  local at = P.getLastScanAt()
  if not at then return L["No prices yet. Open the auction house once and AWA reads them."] end
  local n = 0
  for _ in pairs(P.getStore().prices) do n = n + 1 end
  return F("Prices read %s, %d of %d materials listed.", UI.ago(at), n, #AWA.MARKET_ITEMS)
end

----------------------------------------------------------------------------------------------------
-- The welcome screen, only for new players
----------------------------------------------------------------------------------------------------

function UI.buildFirst(page)
  local box = CreateFrame("Frame", nil, page)
  box:SetSize(640, 470)
  box:SetPoint("CENTER", 0, 0)
  local logo = box:CreateTexture(nil, "ARTWORK")
  logo:SetTexture(T.MEDIA .. "Logo")
  logo:SetSize(62, 62)
  logo:SetPoint("TOPLEFT", 0, -4)
  page.title = T.text(box, 24, "gold")
  page.title:SetPoint("TOPLEFT", logo, "TOPRIGHT", 16, -4)
  page.sub = T.wrap(T.text(box, 12, "dim"), 556)
  page.sub:SetPoint("TOPLEFT", page.title, "BOTTOMLEFT", 0, -5)
  page.hLang = T.text(box, 13.5, "gold")
  page.hLang:SetPoint("TOPLEFT", 0, -92)
  page.lang = T.seg(box, { "English", "Deutsch" }, function(i)
    C.getSettings().lang = i == 2 and "de" or "en"
    UI.refresh()
  end)
  page.lang:SetPoint("TOPLEFT", 0, -114)
  page.hWhat = T.text(box, 13.5, "gold")
  page.hWhat:SetPoint("TOPLEFT", 0, -158)
  page.cards = {}
  for i, def in ipairs({ { true, false, "Mining", "Ore, stones and gems" }, { false, true, "Herbs", "All herbs and seeds" },
    { true, true, "Both", "Count everything" } }) do
    local b = T.box(box, "card", "line", "Button")
    b:SetSize(208, 54)
    b:SetPoint("TOPLEFT", (i - 1) * 216, -180)
    b.name = T.text(b, 13, "ink")
    b.name:SetPoint("TOPLEFT", 11, -10)
    b.text = T.text(b, 11.5, "dim")
    b.text:SetPoint("TOPLEFT", b.name, "BOTTOMLEFT", 0, -4)
    b.def = def
    T.hover(b)
    b:SetScript("OnClick", function()
      local st = C.getSettings()
      st.trackMining, st.trackHerbalism = def[1], def[2]
      UI.refresh()
    end)
    page.cards[i] = b
  end
  page.hAuction = T.text(box, 13.5, "gold")
  page.hAuction:SetPoint("TOPLEFT", 0, -258)
  page.scan = T.text(box, 13, "ink")
  page.scan:SetPoint("TOPLEFT", 0, -284)
  page.scanText = T.text(box, 11.5, "dim")
  page.scanText:SetPoint("TOPLEFT", page.scan, "BOTTOMLEFT", 0, -3)
  page.toggle = T.toggle(box, function(on) C.getSettings().autoScanAH = on end)
  page.toggle:SetPoint("TOPRIGHT", 0, -288)
  page.hint = T.text(box, 12, "dim")
  page.hint:SetPoint("BOTTOMLEFT", 0, 12)
  page.start = T.button(box, "", 120, 30, "go")
  page.start:SetPoint("BOTTOMRIGHT", 0, 4)
  page.start.label:SetFont(T.FONT, 13.5, "")
  page.start.onClick = function()
    AWASavedSessionsDB.setupDone = true
    S.activeTab, S.isCollapsed = "home", false
    C.say(L["AWA is ready. Type /awa to open it."])
    C.applyAllSettings()
  end
  function page:Refresh()
    local st = C.getSettings()
    self.title:SetText(L["Welcome to AWA"])
    self.sub:SetText(L["It counts the ore and herbs you gather and tells you what they are worth. Three quick choices, done."])
    self.hLang:SetText(L["Language"])
    self.lang:Set(AWA.lang() == "de" and 2 or 1)
    self.hWhat:SetText(L["What do you gather?"])
    for _, b in ipairs(self.cards) do
      local on = (st.trackMining ~= false) == b.def[1] and (st.trackHerbalism ~= false) == b.def[2]
      b.name:SetText(L[b.def[3]])
      b.text:SetText(L[b.def[4]])
      T.setBg(b, on and "sel" or "card")
      T.setBorder(b, on and "gold" or "line")
    end
    self.hAuction:SetText(L["Auction house"] .. " " .. T.color(L["(optional)"], "dim"))
    self.scan:SetText(L["Scan when the auction house opens"])
    self.scanText:SetText(L["This is how AWA learns what your materials are worth."])
    self.toggle:Set(st.autoScanAH ~= false)
    self.hint:SetText(L["You can change all of this later in Settings."])
    self.start:SetLabel(L["Start"])
  end
end

----------------------------------------------------------------------------------------------------
-- The small window
----------------------------------------------------------------------------------------------------

function UI.createMini()
  local f = makeWindow("AWAMiniFrame")
  ui.mini = f
  f:SetScale(wantedScale())
  f:SetSize(372, 150)
  placeFrame(f, "posMini", 0, 220)
  T.paint(function() T.solid(f.bg, "win") T.solid(f.shadow, "shadow") end)
  f:SetScript("OnHide", function()
    if UI.switching or C.leavingWorld or (UIParent.IsShown and not UIParent:IsShown()) then return end
    if type(AWASavedSessionsDB) == "table" then AWASavedSessionsDB.isOpen = false end
  end)
  local top = CreateFrame("Frame", nil, f)
  top:SetPoint("TOPLEFT", 1, -1) top:SetPoint("TOPRIGHT", -1, -1)
  top:SetHeight(34)
  top.bg = T.tex(top, "bar")
  top.bg:SetAllPoints()
  top.line = T.tex(top, "line", "BORDER")
  top.line:SetHeight(1) top.line:SetPoint("BOTTOMLEFT") top.line:SetPoint("BOTTOMRIGHT")
  dragBy(top, f, "posMini")
  local logo = top:CreateTexture(nil, "ARTWORK")
  logo:SetTexture(T.MEDIA .. "Logo")
  logo:SetSize(24, 24)
  logo:SetPoint("LEFT", 8, 0)
  f.x = T.closeButton(top, 22)
  f.x:SetPoint("RIGHT", -6, 0)
  f.x.onClick = function() f:Hide() end
  T.tip(f.x, function() return L["Close"], L["Open again with the minimap button or /awa. The current run goes on."] end)
  f.big = signButton(top, "+", function() UI.setMini(false) end)
  f.big:SetPoint("RIGHT", f.x, "LEFT", -6, 0)
  T.tip(f.big, function() return L["Big window"], L["Shows all pages."] end)
  f.where = T.text(top, 12, "dim")
  f.where:SetPoint("LEFT", logo, "RIGHT", 8, 0)
  f.where:SetPoint("RIGHT", f.big, "LEFT", -8, 0)
  f.time = T.text(f, 26, "ink")
  f.time:SetPoint("TOPLEFT", 11, -42)
  f.value = T.text(f, 17, "gold")
  f.value:SetPoint("BOTTOMLEFT", f.time, "BOTTOMRIGHT", 14, 2)
  f.count = T.text(f, 12.5, "dim", "RIGHT")
  f.count:SetPoint("TOPRIGHT", -11, -54)
  f.start = T.button(f, "", nil, 24, "go")
  f.start.onClick = C.startSession
  f.pause = T.button(f, "", nil, 24)
  f.pause.onClick = C.pauseSession
  f.stop = T.button(f, "", nil, 24)
  f.stop.onClick = C.stopSession
  -- after Stop: Resume or Save, without opening the big window
  f.save = T.button(f, "", nil, 24)
  f.save.onClick = function()
    local name = C.saveCurrentSession(Loc.short(S.sessionPlaces))
    C.say(F("Run saved: %s. You find it under Sessions.", name))
  end
  T.tip(f.save, function() return L["Save run"], L["Keeps this run under Sessions. You can rename it there."] end)
  f.swap = T.button(f, "", nil, 24)
  f.swap:SetPoint("TOPRIGHT", -11, -78)
  f.swap.onClick = C.executeLayerSwap
  T.tip(f.swap, L["SWAP"], "")
  f.line = T.tex(f, "line", "BORDER")
  f.line:SetHeight(1)
  f.line:SetPoint("TOPLEFT", 11, -111) f.line:SetPoint("TOPRIGHT", -11, -111)
  f.layer = T.text(f, 12, "dim")
  f.layer:SetPoint("TOPLEFT", 11, -118)
  f.items = T.wrap(T.text(f, 12.5, "ink"), 350)
  if f.items.SetSpacing then f.items:SetSpacing(3) end
end

function UI.tickMini()
  local f = ui.mini
  local p = UI.herePlace()
  f.where:SetText(p and (p.x and (p.zone .. ", " .. Loc.coords(p)) or p.zone) or "")
  f.time:SetText(C.formatDuration(C.getElapsedSeconds()))
  T.setColor(f.time, runWords() == "pause" and "mid" or "ink")
  local ls = C.getLayerSwapStatus()
  UI.paintSwap(f.swap, ls)
  if C.isLayerSwapIntegrationOn() and ls.loaded then
    f.layer:SetText(F("Layer %s, %s swaps left, %d in this run", UI.layerName(ls), (UI.swapsLeft(ls)), S.sessionSwaps or 0))
  else f.layer:SetText("") end
end

function UI.refreshMini()
  local f = ui.mini
  UI.tickMini()
  local n = C.getTotalCollected()
  local res = C.getLiveValuation()
  f.value:SetText(n > 0 and res and not (res.noScan and not res.vendorUsed) and UI.short(res.totalBest) or "")
  f.count:SetText(F(n == 1 and "%d item" or "%d items", n))
  local state = runWords()
  f.start:SetShown(state ~= "run")
  f.start:SetLabel(state == "idle" and L["Start"] or L["Resume"], true)
  f.pause:SetShown(state == "run")
  f.pause:SetLabel(L["Pause"], true)
  f.stop:SetShown(state == "run" or state == "pause")
  f.stop:SetLabel(L["Stop"], true)
  f.save:SetShown(state == "stop")
  f.save:SetLabel(L["Save"], true)
  UI.flow(f, { f.start, f.pause, f.stop, f.save }, 11, -78, 260)
  if C.isInCombat() then return end -- the window never grows during combat
  local names = {}
  for _, item in ipairs(AWA.ITEMS) do
    local c = S.sessionCounts[item.name] or 0
    if c > 0 then names[#names + 1] = T.color(c, "up") .. " " .. C.getItemDisplayName(item) end
  end
  local hasLayer = (f.layer:GetText() or "") ~= ""
  f.line:SetShown(hasLayer or #names > 0)
  f.items:SetText(table.concat(names, ", "))
  f.items:ClearAllPoints()
  f.items:SetPoint("TOPLEFT", 11, hasLayer and -138 or -119)
  local h = 111
  if hasLayer then h = h + 26 end
  if #names > 0 then h = h + (f.items:GetStringHeight() or 13) + 14 end
  f:SetHeight(h)
end

----------------------------------------------------------------------------------------------------
-- The note editor (its own small window: /awa note works with everything closed)
----------------------------------------------------------------------------------------------------

function UI.openNote(kind, id, title)
  local f = ui.note
  if not f then
    f = makeWindow("AWANoteFrame", "FULLSCREEN_DIALOG")
    ui.note = f
    T.paint(function() T.solid(f.bg, "head") T.solid(f.shadow, { 0, 0, 0, 0.45 }) end)
    f:SetSize(400, 134)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 140)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    if UISpecialFrames then table.insert(UISpecialFrames, "AWANoteFrame") end
    f.title = T.text(f, 16, "gold")
    f.title:SetPoint("TOPLEFT", 14, -12)
    f.sub = T.text(f, 12, "dim")
    f.sub:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -3)
    f.sub:SetPoint("RIGHT", f, "RIGHT", -14, 0)
    f.input = T.input(f, 372, "")
    f.input:SetMaxLetters(C.NOTE_MAX_LETTERS)
    f.input:SetPoint("TOPLEFT", 14, -56)
    f.left = T.text(f, 12, "dim")
    f.left:SetPoint("BOTTOMLEFT", 14, 18)
    local function save() C.setNoteFor(f.kind, f.id, f.input:GetText()) f:Hide() end
    f.input.onEnter = save
    f.input.onChange = function(t)
      local n = f.input.GetNumLetters and tonumber(f.input:GetNumLetters()) or #t
      f.left:SetText(F("%d of %d letters", n, C.NOTE_MAX_LETTERS))
    end
    f.input:HookScript("OnEscapePressed", function() f:Hide() end)
    f.no = T.button(f, "", nil, 24)
    f.no:SetPoint("BOTTOMRIGHT", -14, 12)
    f.no.onClick = function() f:Hide() end
    f.yes = T.button(f, "", nil, 24, "go")
    f.yes:SetPoint("RIGHT", f.no, "LEFT", -6, 0)
    f.yes.onClick = save
  end
  f:SetScale(wantedScale())
  f.kind, f.id = kind, id
  f.title:SetText(L["Note"])
  f.sub:SetText(title or L["This run"])
  f.input:SetHint(L["For example: quiet layer, lots of ore"])
  f.no:SetLabel(L["Cancel"], true)
  f.yes:SetLabel(L["Save note"], true)
  f:Show()
  f.input:SetText(C.getNoteFor(kind, id))
  f.input:SetFocus()
end

----------------------------------------------------------------------------------------------------
-- The reminder: you gather and no run is going
----------------------------------------------------------------------------------------------------

UI.REMINDER_SECONDS = 30
function UI.reminderShown() return ui.reminder ~= nil and ui.reminder:IsShown() end
function UI.hideReminder() if ui.reminder then ui.reminder:Hide() end end
function UI.showReminder(skill)
  local f = ui.reminder
  if not f then
    f = makeWindow("AWAReminderFrame", "DIALOG")
    ui.reminder = f
    T.paint(function() T.solid(f.bg, "head") T.solid(f.shadow, { 0, 0, 0, 0.45 }) end)
    f:SetSize(340, 90)
    placeFrame(f, "posReminder", 0, 230)
    dragBy(f, f, "posReminder")
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetSize(34, 34)
    f.icon:SetPoint("TOPLEFT", 12, -12)
    f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    f.title = T.text(f, 13.5, "gold")
    f.title:SetPoint("TOPLEFT", f.icon, "TOPRIGHT", 10, -2)
    f.text = T.text(f, 12.5, "ink")
    f.text:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -4)
    f.no = T.button(f, "", nil, 24)
    f.no:SetPoint("BOTTOMRIGHT", -12, 10)
    f.no.onClick = function() f:Hide() end
    f.yes = T.button(f, "", nil, 24, "go")
    f.yes:SetPoint("RIGHT", f.no, "LEFT", -6, 0)
    f.yes.onClick = function() C.reminderStartAction() end
    f:SetScript("OnUpdate", function(self) if self.till and GetTime() > self.till then self:Hide() end end)
  end
  f.icon:SetTexture(skill == "herbalism" and "Interface\\Icons\\INV_Misc_Flower_02" or "Interface\\Icons\\Trade_Mining")
  local paused = S.isRunning and S.isPaused
  f.title:SetText(paused and L["Your run is paused"] or L["No run is going"])
  f.text:SetText(paused and L["Go on counting?"] or L["Start one, so AWA counts this?"])
  f.yes:SetLabel(paused and L["Resume"] or L["Start"], true)
  f.no:SetLabel(L["Not now"], true)
  f.till = GetTime() + UI.REMINDER_SECONDS
  f:Show()
end

----------------------------------------------------------------------------------------------------
-- Dialogs inside the big window
----------------------------------------------------------------------------------------------------

local function dialog()
  local d = ui.dialog
  if not d then
    d = CreateFrame("Frame", nil, ui.frame)
    ui.dialog = d
    d:SetPoint("TOPLEFT", 1, -1 - UI.TOP_H) d:SetPoint("BOTTOMRIGHT", -1, 1)
    d:SetFrameLevel((ui.frame:GetFrameLevel() or 1) + 60)
    d:EnableMouse(true)
    d:EnableMouseWheel(true)
    d:SetScript("OnMouseWheel", function() end)
    d.bg = T.tex(d, "shade")
    d.bg:SetAllPoints()
    d.box = T.box(d, "head", "edge")
    d.box:SetPoint("CENTER", 0, 20)
    d.stack = UI.stack(d.box, 18)
    d.no = T.button(d.box, "", nil, 24)
    d.no:SetPoint("BOTTOMRIGHT", -18, 14)
    d.no.onClick = function() d:Hide() end
    d.yes = T.button(d.box, "", nil, 24, "danger")
    d.yes:SetPoint("RIGHT", d.no, "LEFT", -6, 0)
    d.links = {}
  end
  for _, b in ipairs(d.links) do b:Hide() end
  return d
end

function UI.confirm(title, text, yes, fn)
  local d = dialog()
  d.box:SetWidth(440)
  d.stack:Start(14, 404)
  d.stack:Head(title, 16)
  d.stack:Gap(4)
  d.stack:Text(text)
  d.box:SetHeight(d.stack:Finish() + 60)
  d.yes:Show()
  d.yes:SetLabel(yes, true)
  d.yes.onClick = function() d:Hide() fn() end
  d.no:SetLabel(L["Cancel"], true)
  d:Show()
end

function UI.about()
  local d = dialog()
  local st = d.stack
  d.box:SetWidth(560)
  st:Start(14, 524)
  st:Head(TITLE, 16)
  st:Text(F("Version %s by 3mbr4ce", AWA.VERSION), "dim", 12)
  st:Gap(6)
  st:Text(AWA.aboutText())
  st:Gap(8)
  for i, link in ipairs(AWA.LINKS) do
    local e = d.links[i]
    if not e then
      e = T.input(d.box, 360, "", 22)
      e:SetMaxLetters(200)
      e.onChange = function(_, user) if user then e:SetText(e.url) e:HighlightText() end end
      e:HookScript("OnEditFocusGained", function(self) self:HighlightText() end)
      d.links[i] = e
    end
    e.url = link[2]
    e:ClearAllPoints()
    e:SetPoint("TOPLEFT", d.box, "TOPLEFT", 182, -st.y)
    e:SetText(link[2])
    if e.SetCursorPosition then e:SetCursorPosition(0) end
    e:Show()
    st:Pair(L[link[1]], "")
    st:Gap(7)
  end
  st:Text(L["Click a link and press Ctrl+C to copy it."], "dim", 12)
  st:Gap(4)
  st:Text(L["LayerSwap is made by adam5288 and is a separate addon. AWA only works with it and is not affiliated with it."], "dim", 11.5)
  d.box:SetHeight(st:Finish() + 50)
  d.yes:Hide()
  d.no:SetLabel(L["Close"], true)
  d:Show()
end

----------------------------------------------------------------------------------------------------
-- The minimap button (left-click: open or close, right-click: settings, drag: move)
----------------------------------------------------------------------------------------------------

local function placeMinimap()
  local b = ui.minimap
  if not b or not Minimap then return end
  local a = math.rad(tonumber(C.getSettings().minimapAngle) or 200)
  local r = ((Minimap:GetWidth() or 140) / 2) + 10
  b:ClearAllPoints()
  b:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
end

local function buildMinimap()
  if ui.minimap or not Minimap then return end
  local b = CreateFrame("Button", "AWAMinimapButton", Minimap)
  b:SetSize(31, 31)
  b:SetFrameStrata("MEDIUM")
  b:SetFrameLevel(8)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:RegisterForDrag("LeftButton")
  b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
  local bg = b:CreateTexture(nil, "BACKGROUND")
  bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
  bg:SetSize(20, 20)
  bg:SetPoint("TOPLEFT", 7, -5)
  local icon = b:CreateTexture(nil, "ARTWORK")
  icon:SetTexture(T.MEDIA .. "Icon")
  icon:SetSize(18, 18)
  icon:SetPoint("TOPLEFT", 7, -6)
  local border = b:CreateTexture(nil, "OVERLAY")
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  border:SetSize(53, 53)
  border:SetPoint("TOPLEFT")
  b:SetScript("OnClick", function(_, button)
    if button == "RightButton" then AWA.openSettings() else UI.show() end
  end)
  b:SetScript("OnDragStart", function(self)
    self:SetScript("OnUpdate", function()
      local mx, my = Minimap:GetCenter()
      local px, py = GetCursorPosition()
      local scale = Minimap:GetEffectiveScale()
      C.getSettings().minimapAngle = math.deg(math.atan2(py / scale - my, px / scale - mx)) % 360
      placeMinimap()
    end)
  end)
  b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText(TITLE, 1, 0.82, 0)
    local line = L["No run is going."]
    if S.isRunning then
      line = F(S.isPaused and "Paused at %s, %d collected." or "Running for %s, %d collected.",
        C.formatDuration(C.getElapsedSeconds()), (C.getTotalCollected()))
    end
    GameTooltip:AddLine(line, 1, 1, 1)
    GameTooltip:AddLine(L["Click to open. Right-click for the settings. Drag to move this button."], 0.8, 0.8, 0.8, true)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  ui.minimap = b
end

function UI.applyMinimap()
  buildMinimap()
  if not ui.minimap then return end
  ui.minimap:SetShown(C.getSettings().minimap ~= false)
  placeMinimap()
end
