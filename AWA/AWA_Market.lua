-- AWA: Azeroth Weighing & Assay - v2.0.0 Smelting Calculator + Trends tabs.
-- Built on top of AWA.lua internals (AWA.UI) and the pricing engine (AWA.Pricing).
local _, AWA = ...
local L = AWA.L or setmetatable({}, { __index = function(_, k) return k end })

local M = {}
AWA.Market = M

local U, P, PALETTE, ui, state
local ROW_H = 20

local ARROW_UP = "|TInterface\\Buttons\\Arrow-Up-Up:12:12|t"
local ARROW_DOWN = "|TInterface\\Buttons\\Arrow-Down-Up:12:12|t"

local function rgb(c) return c[1], c[2], c[3] end

local function ago(epoch)
  if not epoch then return "" end
  local d = math.max(0, time() - epoch)
  if d < 3600 then return string.format(L["%d min ago"], math.floor(d / 60)) end
  if d < 86400 then return string.format(L["%d h ago"], math.floor(d / 3600)) end
  return string.format(L["%d days ago"], math.floor(d / 86400))
end

-- A pooled one-line text row with up to 5 columns.
local function getRow(pool, parent, idx, cols)
  local row = pool[idx]
  if not row then
    row = CreateFrame("Frame", nil, parent)
    row:SetSize(U.CONTENT_W, ROW_H)
    row.bg = row:CreateTexture(nil, "BACKGROUND")
    row.bg:SetAllPoints()
    row.cols = {}
    local x = 8
    for i, w in ipairs(cols) do
      local fs = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
      fs:SetPoint("LEFT", row, "LEFT", x, 0)
      fs:SetWidth(w)
      fs:SetJustifyH(i == 1 and "LEFT" or ((i == #cols and cols.lastLeft) and "LEFT" or "RIGHT"))
      fs:SetWordWrap(false)
      row.cols[i] = fs
      x = x + w + 8
    end
    pool[idx] = row
  end
  row:ClearAllPoints()
  return row
end

local function hideFrom(pool, n)
  for i = n, #pool do pool[i]:Hide() end
end

-------------------------------------------------------------------------------
-- Smelting Calculator
-------------------------------------------------------------------------------
local calc = { planRows = {}, recipeRows = {}, headers = {} }

local function liveRecord()
  local items, total = {}, 0
  for name, qty in pairs(state.sessionCounts or {}) do
    if qty and qty > 0 then
      items[#items + 1] = { name = name, count = qty }
      total = total + qty
    end
  end
  return { id = 0, name = L["Current session (live)"], items = items, totalCollected = total }
end

-- All selectable sources: live run, saved sessions, history.
function M.getSources()
  U.ensureSavedDB()
  local list = { { kind = "live", id = 0, rec = liveRecord() } }
  for _, s in ipairs(AWASavedSessionsDB.sessions) do list[#list + 1] = { kind = "session", id = s.id, rec = s } end
  for _, h in ipairs(AWASavedSessionsDB.history) do list[#list + 1] = { kind = "history", id = h.id, rec = h } end
  return list
end

function M.selectSource(kind, id)
  state.calcSource = { kind = kind, id = id }
end

local function currentSourceIndex(list)
  local cur = state.calcSource
  if cur then
    for i, src in ipairs(list) do
      if src.kind == cur.kind and src.id == cur.id then return i end
    end
  end
  -- default: newest saved session, else live
  for i, src in ipairs(list) do
    if src.kind == "session" then return i end
  end
  return 1
end

local function stepSource(d)
  local list = M.getSources()
  local i = currentSourceIndex(list) + d
  if i < 1 then i = #list end
  if i > #list then i = 1 end
  M.selectSource(list[i].kind, list[i].id)
  U.refreshUI()
end

local function kindLabel(kind)
  if kind == "live" then return L["Live"] end
  if kind == "session" then return L["Saved"] end
  return L["History"]
end

local function makeKpi(parent, x, w, caption)
  local box = U.createFlatFrame("Frame", nil, parent, PALETTE.bgWell, PALETTE.borderSub)
  box:SetSize(w, 46)
  box:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -40)
  local cap = box:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  cap:SetPoint("TOPLEFT", box, "TOPLEFT", 10, -7)
  cap:SetText(caption)
  cap:SetTextColor(rgb(PALETTE.textMuted))
  box.value = box:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  box.value:SetPoint("BOTTOMLEFT", box, "BOTTOMLEFT", 10, 7)
  box.value:SetText("-")
  return box
end

local function buildCalc(f)
  local panel = CreateFrame("Frame", nil, f)
  panel:SetPoint("TOPLEFT", ui.contentAnchor, "TOPLEFT", 0, 0)
  panel:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -12, 12)
  panel:Hide()
  ui.calcPanel = panel

  local top = U.createFlatFrame("Frame", nil, panel, PALETTE.bgWell, PALETTE.borderSub)
  top:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, 0)
  top:SetPoint("TOPRIGHT", panel, "TOPRIGHT", 0, 0)
  top:SetHeight(32)

  calc.prevBtn = U.createStyledButton(top, 24, 22, "<", "slate")
  calc.prevBtn:SetPoint("LEFT", top, "LEFT", 6, 0)
  calc.prevBtn:SetScript("OnClick", function() stepSource(-1) end)
  calc.prevBtn:SetTooltip(L["Previous session"])

  calc.nextBtn = U.createStyledButton(top, 24, 22, ">", "slate")
  calc.nextBtn:SetPoint("LEFT", calc.prevBtn, "RIGHT", 4, 0)
  calc.nextBtn:SetScript("OnClick", function() stepSource(1) end)
  calc.nextBtn:SetTooltip(L["Next session"])

  calc.sourceText = top:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  calc.sourceText:SetPoint("LEFT", calc.nextBtn, "RIGHT", 10, 0)
  calc.sourceText:SetWidth(420)
  calc.sourceText:SetJustifyH("LEFT")
  calc.sourceText:SetWordWrap(false)

  calc.cutBtn = U.createStyledButton(top, 112, 22, L["AH cut 5%: ON"], "emerald")
  calc.cutBtn:SetPoint("RIGHT", top, "RIGHT", -6, 0)
  calc.cutBtn:SetScript("OnClick", function()
    local st = U.getSettings()
    st.ahCut = (st.ahCut == false)
    U.applyAllSettings()
  end)
  calc.cutBtn:SetTooltip(L["Subtract the 5% auction house cut from AH sell prices"])

  calc.optsBtn = U.createStyledButton(top, 78, 22, L["Options"], "slate")
  calc.optsBtn:SetPoint("RIGHT", calc.cutBtn, "LEFT", -4, 0)
  calc.optsBtn:SetScript("OnClick", function()
    state.settingsTab = "market"
    if ui.toggleSettings then ui.toggleSettings(true) end
  end)
  calc.optsBtn:SetTooltip(L["Boosts, forges, Mining skill, price history"])

  local w = math.floor((U.CONTENT_W + 4 - 3 * 8) / 4)
  calc.kBest = makeKpi(panel, 0, w, L["BEST VALUE"])
  calc.kRaw = makeKpi(panel, (w + 8), w, L["ALL RAW"])
  calc.kGain = makeKpi(panel, (w + 8) * 2, w, L["SMELTING GAIN"])
  calc.kCoal = makeKpi(panel, (w + 8) * 3, w, L["COAL NEEDED"])

  calc.statusText = panel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  calc.statusText:SetPoint("TOPLEFT", panel, "TOPLEFT", 2, -94)
  calc.statusText:SetWidth(U.CONTENT_W)
  calc.statusText:SetJustifyH("LEFT")

  local wrap = U.createFlatFrame("Frame", nil, panel, PALETTE.bgCard, PALETTE.borderSub)
  wrap:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -112)
  wrap:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", 0, 0)
  local scroll = U.createDarkScrollFrame(wrap, "AWACalcScrollFrame")
  scroll:SetPoint("TOPLEFT", wrap, "TOPLEFT", 2, -2)
  scroll:SetPoint("BOTTOMRIGHT", wrap, "BOTTOMRIGHT", -2, 2)
  calc.scroll = scroll
  calc.child = scroll.child
end

local function sectionHeader(key, parent, y, text)
  local fs = calc.headers[key]
  if not fs then
    fs = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    fs:SetJustifyH("LEFT")
    calc.headers[key] = fs
  end
  fs:ClearAllPoints()
  fs:SetPoint("TOPLEFT", parent, "TOPLEFT", 8, y)
  fs:SetText(text)
  fs:SetTextColor(rgb(PALETTE.amberText))
  fs:Show()
  return fs
end

local PLAN_COLS = { 200, 340, 80, 80 }
local RECIPE_COLS = { 150, 230, 80, 80, 80, 60, lastLeft = true }

function M.renderCalc()
  if not calc.child then return end
  local list = M.getSources()
  local idx = currentSourceIndex(list)
  local src = list[idx]
  M.selectSource(src.kind, src.id)
  local rec = src.rec
  local res
  if src.kind == "live" then
    res = U.getLiveValuation()
  else
    res = U.getRecordValuation(rec)
  end

  local name = rec.name or "?"
  calc.sourceText:SetText(string.format("|cff94a3b8%s %d/%d|r  %s  |cff94a3b8(%s)|r", kindLabel(src.kind), idx, #list,
    name, string.format(L["%d items"], rec.totalCollected or 0)))
  calc.sourceText:SetTextColor(rgb(PALETTE.textPri))

  local cutOn = U.getSettings().ahCut ~= false
  calc.cutBtn:SetLabel(cutOn and L["AH cut 5%: ON"] or L["AH cut 5%: OFF"])
  calc.cutBtn:SetVariant(cutOn and "emerald" or "slate")

  local hasRows = res and #res.rows > 0
  local vendorAll = res and res.noScan
  calc.kBest.value:SetText(hasRows and U.formatValue(res.totalBest, vendorAll) or "-")
  calc.kRaw.value:SetText(hasRows and U.formatValue(res.totalRaw, vendorAll) or "-")
  calc.kGain.value:SetText(hasRows and U.formatSignedValue(res.uplift) or "-")
  if hasRows and res.coal > 0 then
    calc.kCoal.value:SetText(string.format("%d  |cff94a3b8(%s)|r", res.coal, P.formatMoney(res.coalCost, true)))
  else
    calc.kCoal.value:SetText(hasRows and "0" or "-")
  end

  -- status line: prices + skill
  local parts = {}
  local last = P.getLastScanAt()
  if last then
    local priced, total = 0, #AWA.MARKET_ITEMS
    for _, it in ipairs(AWA.MARKET_ITEMS) do
      if P.getAhPrice(it.itemId) then priced = priced + 1 end
    end
    parts[#parts + 1] = string.format(L["Prices from the AH scan of %s (%s), %d/%d items listed"],
      date("%Y-%m-%d %H:%M", last), ago(last), priced, total)
  else
    parts[#parts + 1] = "|cfffbbf24" .. L["Need AH Scan"] .. "|r - " ..
      L["open the Auction House and click Scan for AH Prices. Until then vendor prices are used."]
  end
  local opts = res and res.opts or P.getOptions()
  if opts.skillState == "ok" or opts.skillState == "override" then
    parts[#parts + 1] = string.format(L["Mining %d"], opts.skill)
  end
  local boosts = {}
  if opts.copper2x then boosts[#boosts + 1] = L["Copper 2x"] end
  if opts.bronze3x then boosts[#boosts + 1] = L["Bronze 3x"] end
  if #boosts > 0 then parts[#parts + 1] = table.concat(boosts, ", ") end
  calc.statusText:SetText(table.concat(parts, "  ·  "))

  -- scroll content
  local child = calc.child
  local y = -6
  sectionHeader("plan", child, y, L["What to do with this session"])
  y = y - 20
  local n
  local head = getRow(calc.planRows, child, 1, PLAN_COLS)
  head:SetPoint("TOPLEFT", child, "TOPLEFT", 0, y)
  head.bg:SetColorTexture(0, 0, 0, 0)
  head.cols[1]:SetText(L["Material"])
  head.cols[2]:SetText(L["Best way"])
  head.cols[3]:SetText(L["Raw value"])
  head.cols[4]:SetText(L["Best value"])
  for _, c in ipairs(head.cols) do c:SetTextColor(rgb(PALETTE.textMuted)) end
  head.cols[2]:SetJustifyH("LEFT")
  head:Show()
  n = 1
  y = y - ROW_H
  if not hasRows then
    n = n + 1
    local row = getRow(calc.planRows, child, n, PLAN_COLS)
    row:SetPoint("TOPLEFT", child, "TOPLEFT", 0, y)
    row.bg:SetColorTexture(0, 0, 0, 0)
    row.cols[1]:SetText(L["No items in this session."])
    row.cols[1]:SetTextColor(rgb(PALETTE.textSec))
    for i = 2, #row.cols do row.cols[i]:SetText("") end
    row:Show()
    y = y - ROW_H
  else
    for i, r in ipairs(res.rows) do
      n = n + 1
      local row = getRow(calc.planRows, child, n, PLAN_COLS)
      row:SetPoint("TOPLEFT", child, "TOPLEFT", 0, y)
      row.bg:SetColorTexture(1, 1, 1, (i % 2 == 0) and 0.03 or 0)
      local who
      if r.combo then
        who = string.format("%dx %s + %dx %s", r.copperUsed, U.displayNameForSaved("Copper Ore"), r.tinUsed,
          U.displayNameForSaved("Tin Ore"))
      else
        who = string.format("%dx %s", r.qty, U.displayNameForSaved(r.name))
      end
      row.cols[1]:SetText(who)
      row.cols[1]:SetTextColor(rgb(PALETTE.textPri))
      row.cols[2]:SetText(r.text or "")
      row.cols[2]:SetJustifyH("LEFT")
      if r.action == "smelt" then
        row.cols[2]:SetTextColor(rgb(PALETTE.emeraldTxt))
      elseif r.action == "need" then
        row.cols[2]:SetTextColor(rgb(PALETTE.amberText))
      else
        row.cols[2]:SetTextColor(rgb(PALETTE.textSec))
      end
      row.cols[3]:SetText(U.formatValue(r.raw, r.rawSource == "vendor"))
      row.cols[4]:SetText(U.formatValue(r.best, r.vendor))
      row:Show()
      y = y - ROW_H
    end
    local note = U.skillNote(res)
    if note then
      n = n + 1
      local row = getRow(calc.planRows, child, n, PLAN_COLS)
      row:SetPoint("TOPLEFT", child, "TOPLEFT", 0, y)
      row.bg:SetColorTexture(0, 0, 0, 0)
      row.cols[1]:SetText("")
      row.cols[2]:SetText(note)
      row.cols[2]:SetTextColor(rgb(PALETTE.textMuted))
      row.cols[3]:SetText("")
      row.cols[4]:SetText("")
      row:Show()
      y = y - ROW_H
    end
  end
  hideFrom(calc.planRows, n + 1)

  y = y - 12
  sectionHeader("recipes", child, y, L["Smelting table (per smelt, current prices)"])
  y = y - 20
  local rows = P.recipeTable(opts)
  local m = 1
  local rh = getRow(calc.recipeRows, child, 1, RECIPE_COLS)
  rh:SetPoint("TOPLEFT", child, "TOPLEFT", 0, y)
  rh.bg:SetColorTexture(0, 0, 0, 0)
  local heads = { L["Bar"], L["Needs"], L["Cost"], L["Bars worth"], L["Profit"], L["Verdict"] }
  for i, t in ipairs(heads) do
    rh.cols[i]:SetText(t)
    rh.cols[i]:SetTextColor(rgb(PALETTE.textMuted))
  end
  rh.cols[2]:SetJustifyH("LEFT")
  rh:Show()
  y = y - ROW_H
  for i, r in ipairs(rows) do
    m = m + 1
    local row = getRow(calc.recipeRows, child, m, RECIPE_COLS)
    row:SetPoint("TOPLEFT", child, "TOPLEFT", 0, y)
    row.bg:SetColorTexture(1, 1, 1, (i % 2 == 0) and 0.03 or 0)
    local rec2 = r.recipe
    local outName = U.displayNameForSaved(rec2.output)
    if r.yield > 1 then outName = string.format("%dx %s", r.yield, outName) end
    if r.boosted then outName = outName .. " |cff34d399(" .. L["boost"] .. ")|r" end
    row.cols[1]:SetText(outName)
    row.cols[1]:SetTextColor(rgb(r.allowed and PALETTE.textPri or PALETTE.textMuted))
    local inputs = {}
    for _, inp in ipairs(rec2.inputs) do
      inputs[#inputs + 1] = string.format("%dx %s", inp[2], U.displayNameForSaved(inp[1]))
    end
    local needs = table.concat(inputs, " + ") .. "  |cff94a3b8" .. string.format(L["Mining %d"], rec2.skill) .. "|r"
    row.cols[2]:SetText(needs)
    row.cols[2]:SetJustifyH("LEFT")
    row.cols[2]:SetTextColor(rgb(PALETTE.textSec))
    row.cols[3]:SetText(U.formatValue(r.cost, r.vendor))
    row.cols[4]:SetText(U.formatValue(r.value, r.vendor))
    row.cols[5]:SetText(r.profit and U.formatSignedValue(r.profit) or "-")
    local verdict
    if r.verdict == "locked" then
      verdict = "|cff94a3b8" .. (r.reason or L["Locked"]) .. "|r"
    elseif r.verdict == "need" then
      verdict = "|cfffbbf24" .. L["Need AH Scan"] .. "|r"
    elseif r.verdict == "smelt" then
      verdict = "|cff34d399" .. L["Smelt"] .. "|r"
    else
      verdict = "|cffe2e8f0" .. L["Sell raw"] .. "|r"
    end
    row.cols[6]:SetText(verdict)
    row:Show()
    y = y - ROW_H
  end
  hideFrom(calc.recipeRows, m + 1)

  y = y - 8
  local foot = calc.headers.foot
  if not foot then
    foot = child:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    foot:SetWidth(U.CONTENT_W - 16)
    foot:SetJustifyH("LEFT")
    calc.headers.foot = foot
  end
  foot:ClearAllPoints()
  foot:SetPoint("TOPLEFT", child, "TOPLEFT", 8, y)
  local footText = L["Values use the lowest AH unit price of the last scan. Coal is bought (AH price, else 5s from a vendor). Legionite (Alchemy) is not included."]
  if U.getSettings().vendorHighlight ~= false then
    footText = footText .. "\n|cff9fb4ff" .. L["* = vendor sell price (item not on the AH or not scanned yet)"] .. "|r"
  end
  foot:SetText(footText)
  foot:Show()
  y = y - 34

  child:SetHeight(math.abs(y) + 8)
  if calc.scroll.updateRange then calc.scroll.updateRange() end
end

-------------------------------------------------------------------------------
-- Trends
-------------------------------------------------------------------------------
local trends = { rows = {}, scanRows = {}, dots = {}, lines = {}, filter = "all", search = "", range = 0, detailId = nil }

local TREND_FILTERS = {
  { id = "all", label = L["All"], width = 44 },
  { id = "ore", label = L["Ores"], width = 52 },
  { id = "bar", label = L["Bars"], width = 52 },
  { id = "stone", label = L["Stones"], width = 60 },
  { id = "gem", label = L["Gems"], width = 54 },
  { id = "elemental", label = L["Elem"], width = 50 },
  { id = "herb", label = L["Herbs"], width = 58 },
}
local RANGES = { { days = 7, label = L["7 days"] }, { days = 30, label = L["30 days"] }, { days = 0, label = L["All"] } }

local function buildTrends(f)
  local panel = CreateFrame("Frame", nil, f)
  panel:SetPoint("TOPLEFT", ui.contentAnchor, "TOPLEFT", 0, 0)
  panel:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -12, 12)
  panel:Hide()
  ui.trendsPanel = panel

  -- list view
  local listView = CreateFrame("Frame", nil, panel)
  listView:SetAllPoints()
  trends.listView = listView

  local searchWrap = U.createFlatFrame("Frame", nil, listView, PALETTE.bgWell, PALETTE.borderSub)
  searchWrap:SetSize(200, 22)
  searchWrap:SetPoint("TOPLEFT", listView, "TOPLEFT", 0, 0)
  local eb = CreateFrame("EditBox", "AWATrendsSearchBox", searchWrap)
  eb:SetAllPoints()
  eb:SetFontObject("ChatFontNormal")
  eb:SetTextInsets(8, 8, 0, 0)
  eb:SetAutoFocus(false)
  eb:SetScript("OnTextChanged", function(self)
    trends.search = string.lower(self:GetText() or "")
    if M.renderTrends then M.renderTrends() end
  end)
  eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  eb:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  trends.searchBox = eb
  local hint = searchWrap:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  hint:SetPoint("LEFT", searchWrap, "LEFT", 8, 0)
  hint:SetText(L["Search ..."])
  trends.searchHint = hint

  trends.filterBtns = {}
  local prev = searchWrap
  for _, flt in ipairs(TREND_FILTERS) do
    local b = U.createStyledButton(listView, flt.width, 22, flt.label, "tabInactive")
    b:SetPoint("LEFT", prev, "RIGHT", prev == searchWrap and 8 or 4, 0)
    local fid = flt.id
    b:SetScript("OnClick", function()
      trends.filter = fid
      M.renderTrends()
    end)
    trends.filterBtns[fid] = b
    prev = b
  end

  local wrap = U.createFlatFrame("Frame", nil, listView, PALETTE.bgCard, PALETTE.borderSub)
  wrap:SetPoint("TOPLEFT", listView, "TOPLEFT", 0, -28)
  wrap:SetPoint("BOTTOMRIGHT", listView, "BOTTOMRIGHT", 0, 0)
  local scroll = U.createDarkScrollFrame(wrap, "AWATrendsScrollFrame")
  scroll:SetPoint("TOPLEFT", wrap, "TOPLEFT", 2, -2)
  scroll:SetPoint("BOTTOMRIGHT", wrap, "BOTTOMRIGHT", -2, 2)
  trends.scroll = scroll
  trends.child = scroll.child

  -- detail view
  local detail = CreateFrame("Frame", nil, panel)
  detail:SetAllPoints()
  detail:Hide()
  trends.detailView = detail

  local back = U.createStyledButton(detail, 64, 22, L["< Back"], "slate")
  back:SetPoint("TOPLEFT", detail, "TOPLEFT", 0, 0)
  back:SetScript("OnClick", function()
    trends.detailId = nil
    M.renderTrends()
  end)
  trends.title = detail:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  trends.title:SetPoint("LEFT", back, "RIGHT", 10, 0)
  trends.title:SetTextColor(rgb(PALETTE.amberText))

  trends.rangeBtns = {}
  local rprev = nil
  for i = #RANGES, 1, -1 do
    local r = RANGES[i]
    local b = U.createStyledButton(detail, 62, 22, r.label, "tabInactive")
    if rprev then b:SetPoint("RIGHT", rprev, "LEFT", -4, 0) else b:SetPoint("TOPRIGHT", detail, "TOPRIGHT", 0, 0) end
    local days = r.days
    b:SetScript("OnClick", function()
      trends.range = days
      M.renderTrends()
    end)
    trends.rangeBtns[days] = b
    rprev = b
  end

  local graph = U.createFlatFrame("Frame", nil, detail, PALETTE.bgWell, PALETTE.borderSub)
  graph:SetPoint("TOPLEFT", detail, "TOPLEFT", 0, -30)
  graph:SetPoint("TOPRIGHT", detail, "TOPRIGHT", 0, -30)
  graph:SetHeight(140)
  trends.graph = graph
  trends.maxLabel = graph:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  trends.maxLabel:SetPoint("TOPLEFT", graph, "TOPLEFT", 6, -4)
  trends.minLabel = graph:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  trends.minLabel:SetPoint("BOTTOMLEFT", graph, "BOTTOMLEFT", 6, 4)
  trends.emptyGraph = graph:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  trends.emptyGraph:SetPoint("CENTER")

  trends.statsText = detail:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  trends.statsText:SetPoint("TOPLEFT", graph, "BOTTOMLEFT", 2, -8)
  trends.statsText:SetWidth(U.CONTENT_W)
  trends.statsText:SetJustifyH("LEFT")
  trends.hintText = detail:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  trends.hintText:SetPoint("TOPLEFT", trends.statsText, "BOTTOMLEFT", 0, -6)
  trends.hintText:SetWidth(U.CONTENT_W)
  trends.hintText:SetJustifyH("LEFT")
  trends.hintText:SetTextColor(rgb(PALETTE.emeraldTxt))

  local swrap = U.createFlatFrame("Frame", nil, detail, PALETTE.bgCard, PALETTE.borderSub)
  swrap:SetPoint("TOPLEFT", graph, "BOTTOMLEFT", 0, -50)
  swrap:SetPoint("BOTTOMRIGHT", detail, "BOTTOMRIGHT", 0, 0)
  local sscroll = U.createDarkScrollFrame(swrap, "AWATrendsScanScroll")
  sscroll:SetPoint("TOPLEFT", swrap, "TOPLEFT", 2, -2)
  sscroll:SetPoint("BOTTOMRIGHT", swrap, "BOTTOMRIGHT", -2, 2)
  trends.scanScroll = sscroll
  trends.scanChild = sscroll.child
end

function M.openTrend(itemId)
  trends.detailId = itemId
  state.activeTab = "trends"
  U.refreshUI()
end

local LIST_COLS = { 220, 70, 110, 40, 60, 170, lastLeft = true }

local function renderTrendList()
  local child = trends.child
  local store = P.getStore()
  local items = {}
  for _, it in ipairs(AWA.MARKET_ITEMS) do
    local hist = store.history[it.itemId]
    if type(hist) == "table" and #hist > 0 then
      local okCat = trends.filter == "all" or it.category == trends.filter
      local nm = U.displayNameForSaved(it.name)
      local okSearch = trends.search == "" or string.find(string.lower(nm), trends.search, 1, true)
        or string.find(string.lower(it.name), trends.search, 1, true)
      if okCat and okSearch then items[#items + 1] = { item = it, name = nm, hist = hist } end
    end
  end
  table.sort(items, function(a, b) return (a.item.order or 0) < (b.item.order or 0) end)

  local y
  local head = getRow(trends.rows, child, 1, LIST_COLS)
  head:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -4)
  head.bg:SetColorTexture(0, 0, 0, 0)
  local heads = { L["Material"], L["Type"], L["Price now"], "", L["Scans"], L["Last scan"] }
  for i, t in ipairs(heads) do
    head.cols[i]:SetText(t)
    head.cols[i]:SetTextColor(rgb(PALETTE.textMuted))
  end
  head:Show()
  y = -4 - ROW_H
  local n = 1
  if #items == 0 then
    n = 2
    local row = getRow(trends.rows, child, 2, LIST_COLS)
    row:SetPoint("TOPLEFT", child, "TOPLEFT", 0, y)
    row.bg:SetColorTexture(0, 0, 0, 0)
    row.cols[1]:SetText(P.hasAnyScan() and L["Nothing matches this filter."]
      or L["No price history yet. Open the Auction House and click Scan for AH Prices."])
    row.cols[1]:SetWidth(U.CONTENT_W - 20)
    row.cols[1]:SetTextColor(rgb(PALETTE.textSec))
    for i = 2, #row.cols do row.cols[i]:SetText("") end
    row:SetScript("OnMouseUp", nil)
    row:Show()
    y = y - ROW_H
  else
    for i, e in ipairs(items) do
      n = n + 1
      local row = getRow(trends.rows, child, n, LIST_COLS)
      row.cols[1]:SetWidth(LIST_COLS[1])
      row:SetPoint("TOPLEFT", child, "TOPLEFT", 0, y)
      row.bg:SetColorTexture(1, 1, 1, (i % 2 == 0) and 0.04 or 0.01)
      local last = e.hist[#e.hist]
      local prev = e.hist[#e.hist - 1]
      local arrow = "|cff94a3b8=|r"
      if prev and last.p > prev.p then arrow = ARROW_UP elseif prev and last.p < prev.p then arrow = ARROW_DOWN end
      if not prev then arrow = "" end
      local meta = AWA.CATEGORY_META[e.item.category]
      row.cols[1]:SetText(e.name)
      row.cols[1]:SetTextColor(rgb(PALETTE.textPri))
      row.cols[2]:SetText(meta and meta.label or "")
      row.cols[2]:SetTextColor(meta and meta.r or 1, meta and meta.g or 1, meta and meta.b or 1)
      row.cols[3]:SetText(P.formatMoney(last.p))
      row.cols[4]:SetText(arrow)
      row.cols[5]:SetText(tostring(#e.hist))
      row.cols[6]:SetText(date("%Y-%m-%d %H:%M", last.t) .. "  |cff94a3b8" .. ago(last.t) .. "|r")
      row.cols[6]:SetJustifyH("LEFT")
      local id = e.item.itemId
      row:EnableMouse(true)
      row:SetScript("OnMouseUp", function() M.openTrend(id) end)
      row:SetScript("OnEnter", function(self) self.bg:SetColorTexture(0.98, 0.75, 0.14, 0.10) end)
      local alpha = (i % 2 == 0) and 0.04 or 0.01
      row:SetScript("OnLeave", function(self) self.bg:SetColorTexture(1, 1, 1, alpha) end)
      row:Show()
      y = y - ROW_H
    end
  end
  hideFrom(trends.rows, n + 1)
  child:SetHeight(math.abs(y) + 8)
  if trends.scroll.updateRange then trends.scroll.updateRange() end
  for fid, b in pairs(trends.filterBtns) do
    b:SetVariant(fid == trends.filter and "amber" or "tabInactive")
  end
  U.setShown(trends.searchHint, (trends.searchBox:GetText() or "") == "")
end

local function drawGraph(points)
  local g = trends.graph
  for _, d in ipairs(trends.dots) do d:Hide() end
  for _, l in ipairs(trends.lines) do l:Hide() end
  if #points == 0 then
    trends.emptyGraph:SetText(L["No scans in this time range."])
    trends.emptyGraph:Show()
    trends.maxLabel:SetText("")
    trends.minLabel:SetText("")
    return
  end
  trends.emptyGraph:Hide()
  local gw = (g:GetWidth() or U.CONTENT_W)
  if gw < 100 then gw = U.CONTENT_W end
  local gh = 140
  local padL, padR, padT, padB = 70, 12, 14, 14
  local mn, mx = points[1].p, points[1].p
  local t0, t1 = points[1].t, points[#points].t
  for _, pt in ipairs(points) do
    if pt.p < mn then mn = pt.p end
    if pt.p > mx then mx = pt.p end
  end
  trends.maxLabel:SetText(P.formatMoney(mx))
  trends.minLabel:SetText(P.formatMoney(mn))
  local span = math.max(1, mx - mn)
  local tspan = math.max(1, t1 - t0)
  local prevX, prevY
  for i, pt in ipairs(points) do
    local x
    if #points == 1 then x = padL + (gw - padL - padR) / 2
    else x = padL + (gw - padL - padR) * ((pt.t - t0) / tspan) end
    local yv = padB + (gh - padT - padB) * ((pt.p - mn) / span)
    if mx == mn then yv = gh / 2 end
    local dot = trends.dots[i]
    if not dot then
      dot = g:CreateTexture(nil, "OVERLAY")
      dot:SetSize(5, 5)
      trends.dots[i] = dot
    end
    dot:SetColorTexture(0.98, 0.75, 0.14, 1)
    dot:ClearAllPoints()
    dot:SetPoint("CENTER", g, "BOTTOMLEFT", x, yv)
    dot:Show()
    if prevX and g.CreateLine then
      local line = trends.lines[i]
      if not line then
        line = g:CreateLine(nil, "ARTWORK")
        trends.lines[i] = line
      end
      if line then
        line:SetThickness(2)
        line:SetColorTexture(0.98, 0.75, 0.14, 0.7)
        line:SetStartPoint("BOTTOMLEFT", g, prevX, prevY)
        line:SetEndPoint("BOTTOMLEFT", g, x, yv)
        line:Show()
      end
    end
    prevX, prevY = x, yv
  end
end

local SCAN_COLS = { 170, 110, 90, lastLeft = true }

local function renderTrendDetail()
  local id = trends.detailId
  local item = AWA.MARKET_BY_ID[id]
  trends.title:SetText(item and U.displayNameForSaved(item.name) or tostring(id))
  for days, b in pairs(trends.rangeBtns) do
    b:SetVariant(days == trends.range and "amber" or "tabInactive")
  end
  local st = P.getTrendStats(id, trends.range > 0 and trends.range or nil)
  drawGraph(st.points)
  if st.count > 0 then
    local arrow = st.dir > 0 and ARROW_UP or (st.dir < 0 and ARROW_DOWN or "")
    trends.statsText:SetText(string.format(L["Now: %s %s   Lowest: %s   Highest: %s   Average: %s   Last scan: %s (%s)"],
      P.formatMoney(st.last), arrow, P.formatMoney(st.min), P.formatMoney(st.max), P.formatMoney(st.avg),
      date("%Y-%m-%d %H:%M", st.lastAt), ago(st.lastAt)))
  else
    trends.statsText:SetText("")
  end
  trends.hintText:SetText(st.hint or "")

  local child = trends.scanChild
  local y = -4
  local head = getRow(trends.scanRows, child, 1, SCAN_COLS)
  head:SetPoint("TOPLEFT", child, "TOPLEFT", 0, y)
  head.bg:SetColorTexture(0, 0, 0, 0)
  local heads = { L["Scan"], L["Lowest price"], L["Listed"] }
  for i, t in ipairs(heads) do
    head.cols[i]:SetText(t)
    head.cols[i]:SetTextColor(rgb(PALETTE.textMuted))
  end
  head:Show()
  y = y - ROW_H
  local n = 1
  for i = #st.points, math.max(1, #st.points - 49), -1 do
    local pt = st.points[i]
    n = n + 1
    local row = getRow(trends.scanRows, child, n, SCAN_COLS)
    row:SetPoint("TOPLEFT", child, "TOPLEFT", 0, y)
    row.bg:SetColorTexture(1, 1, 1, (n % 2 == 0) and 0.03 or 0)
    row.cols[1]:SetText(date("%Y-%m-%d %H:%M", pt.t))
    row.cols[2]:SetText(P.formatMoney(pt.p))
    row.cols[3]:SetText(tostring(pt.q or 0))
    row.cols[3]:SetJustifyH("RIGHT")
    row:Show()
    y = y - ROW_H
  end
  hideFrom(trends.scanRows, n + 1)
  child:SetHeight(math.abs(y) + 8)
  if trends.scanScroll.updateRange then trends.scanScroll.updateRange() end
end

function M.renderTrends()
  if not trends.child then return end
  if trends.detailId then
    trends.listView:Hide()
    trends.detailView:Show()
    renderTrendDetail()
  else
    trends.detailView:Hide()
    trends.listView:Show()
    renderTrendList()
  end
end

M._calc, M._trends = calc, trends

function M.build(f)
  U, P = AWA.UI, AWA.Pricing
  if not (U and P) then return end
  PALETTE, ui, state = U.PALETTE, U.ui, U.state
  buildCalc(f)
  buildTrends(f)
end
