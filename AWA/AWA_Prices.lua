-- AWA: Azeroth Weighing & Assay - the Prices page: what every material sold for in your auction house scans.
-- On the left a list with search, on the right the chart (average curve, one dot for each scan), the lowest,
-- average and highest price, and the scans with a bar that shows how good each price was.
local _, AWA = ...
local L, C, T, P, UI = AWA.L, AWA.Core, AWA.Theme, AWA.Pricing, AWA.UI
local S = C.state

local Prices = { filter = "all", search = "", range = 3 }
AWA.Prices = Prices
local function F(key, ...) return string.format(L[key], ...) end

local RANGES = { 7, 30, false }
local LIST_W, RIGHT_X = 230, 262
local GRAPH_H = 168
local PAD = { l = 74, r = 16, t = 16, b = 24 }
local UP, DOWN = " |TInterface\\Buttons\\Arrow-Up-Up:12:12|t", " |TInterface\\Buttons\\Arrow-Down-Up:12:12|t"

local g = { dots = {}, lines = {}, fills = {}, grid = {}, dates = {}, spots = {} }
Prices._graph = g -- for tests

----------------------------------------------------------------------------------------------------
-- The chart
----------------------------------------------------------------------------------------------------

-- pairs, not ipairs: a pool may have gaps, and a forgotten line of the last material would stay on the chart
local function hideAll(pool) for _, r in pairs(pool) do r:Hide() end end
local function pooled(pool, i, layer, sub)
  local tex = pool[i]
  if not tex then
    tex = g.frame:CreateTexture(nil, layer, nil, sub or 0)
    pool[i] = tex
  end
  tex:ClearAllPoints()
  tex:Show()
  return tex
end

-- one scan in words
local function showTip(spot)
  local st, pt = g.stats, spot.pt
  GameTooltip:SetOwner(g.frame, "ANCHOR_NONE")
  GameTooltip:ClearAllPoints()
  if spot.x > g.w / 2 then GameTooltip:SetPoint("TOPRIGHT", g.frame, "TOPLEFT", spot.x - 12, -8)
  else GameTooltip:SetPoint("TOPLEFT", g.frame, "TOPLEFT", spot.x + 12, -8) end
  GameTooltip:SetText(P.formatMoney(pt.p, true), 1, 0.82, 0)
  GameTooltip:AddLine(date("%Y-%m-%d %H:%M", pt.t) .. ", " .. UI.ago(pt.t), 1, 1, 1)
  local diff = st.avg > 0 and math.floor((pt.p - st.avg) / st.avg * 100 + 0.5) or 0
  local r, gr, b = P.levelColor(P.priceLevel(pt.p, st.min, st.avg, st.max))
  GameTooltip:AddLine(diff > 0 and F("%d%% above the average", diff) or diff < 0 and F("%d%% below the average", -diff)
    or L["Right at the average"], r, gr, b)
  if st.max > st.min and pt.p == st.max then GameTooltip:AddLine(L["Highest price"], 0.44, 0.86, 0.42) end
  if st.max > st.min and pt.p == st.min then GameTooltip:AddLine(L["Lowest price"], 1, 0.49, 0.44) end
  local before = st.points[spot.i - 1]
  if before and before.p ~= pt.p then
    local d = pt.p - before.p
    GameTooltip:AddLine(F("Since the scan before: %s", (d > 0 and "+" or "") .. P.formatMoney(d, true)), 1, 1, 1)
  end
  GameTooltip:AddLine(F("Listed: %d", pt.q or 0), 0.75, 0.75, 0.75)
  GameTooltip:Show()
end

-- marks scan i on the chart (nil = none)
local function mark(i, withTip)
  local spot = i and g.spots[i]
  if g.hot == spot then return end
  g.hot = spot
  if not spot then
    g.hair:Hide()
    g.hotDot:Hide()
    if GameTooltip:IsOwned(g.frame) then GameTooltip:Hide() end
    return
  end
  g.hair:ClearAllPoints()
  g.hair:SetPoint("BOTTOM", g.frame, "BOTTOMLEFT", spot.x, PAD.b)
  g.hair:Show()
  g.hotDot:ClearAllPoints()
  g.hotDot:SetPoint("CENTER", g.frame, "BOTTOMLEFT", spot.x, spot.y)
  g.hotDot:Show()
  if withTip then showTip(spot) end
end

local function nearest(x)
  local best, bestD
  for i, spot in ipairs(g.spots) do
    local d = math.abs(spot.x - x)
    if not bestD or d <= bestD then best, bestD = i, d end
  end
  return best
end

local function buildChart(page)
  local f = T.box(page, "well", "line")
  g.frame = f
  f:SetPoint("TOPLEFT", RIGHT_X, -86) f:SetPoint("TOPRIGHT", -14, -86)
  f:SetHeight(GRAPH_H)
  g.maxLabel = T.text(f, 11.5, "dim", "RIGHT")
  g.avgLabel = T.text(f, 11.5, "dim", "RIGHT")
  g.minLabel = T.text(f, 11.5, "dim", "RIGHT")
  g.none = T.text(f, 12.5, "dim", "CENTER")
  g.none:SetPoint("CENTER")
  g.hair = f:CreateTexture(nil, "ARTWORK", nil, 1)
  g.hair:SetColorTexture(1, 1, 1, 0.35)
  g.hair:SetSize(1, GRAPH_H - PAD.t - PAD.b)
  g.hair:Hide()
  g.hotDot = f:CreateTexture(nil, "OVERLAY", nil, 2)
  g.hotDot:SetColorTexture(1, 1, 1, 1)
  g.hotDot:SetSize(9, 9)
  g.hotDot:Hide()
  f:EnableMouse(true)
  f:SetScript("OnEnter", function(self)
    self:SetScript("OnUpdate", function()
      if #g.spots == 0 then return end
      mark(nearest(GetCursorPosition() / self:GetEffectiveScale() - (self:GetLeft() or 0)), true)
    end)
  end)
  local function off(self) self:SetScript("OnUpdate", nil) mark(nil) end
  f:SetScript("OnLeave", off)
  f:SetScript("OnHide", off)
end

local function drawChart(st)
  local f, points = g.frame, st.points
  for _, key in ipairs({ "dots", "lines", "fills", "grid", "dates" }) do hideAll(g[key]) end
  g.stats, g.spots = st, {}
  g.hot = false
  mark(nil)
  g.none:SetText(#points == 0 and L["No scans in this time."] or "")
  if #points == 0 then
    g.maxLabel:SetText("") g.minLabel:SetText("") g.avgLabel:SetText("")
    return
  end
  local gw = g.w
  local plotW, plotH = gw - PAD.l - PAD.r, GRAPH_H - PAD.t - PAD.b
  local mn, mx = st.min, st.max
  local t0, t1 = points[1].t, points[#points].t
  local span = t1 - t0
  local function yOf(p) if mx <= mn then return PAD.b + plotH / 2 end return PAD.b + plotH * (p - mn) / (mx - mn) end
  local function xOf(t) if span <= 0 then return PAD.l + plotW / 2 end return PAD.l + plotW * (t - t0) / span end

  -- highest, average and lowest as faint lines with their price
  local avgY = yOf(st.avg)
  for i, y in ipairs(mx > mn and { yOf(mx), avgY, yOf(mn) } or { avgY }) do
    local tex = pooled(g.grid, i, "BORDER")
    tex:SetColorTexture(1, 1, 1, y == avgY and 0.22 or 0.07)
    tex:SetHeight(1)
    tex:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", PAD.l, y)
    tex:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -PAD.r, y)
  end
  local function label(fs, text, y)
    fs:SetText(text)
    fs:ClearAllPoints()
    fs:SetPoint("RIGHT", f, "BOTTOMLEFT", PAD.l - 8, y)
  end
  label(g.maxLabel, mx > mn and P.formatMoney(mx, true) or "", yOf(mx))
  label(g.minLabel, mx > mn and P.formatMoney(mn, true) or "", yOf(mn))
  -- the average label steps aside when it would touch one of the others
  local room = mx <= mn or (yOf(mx) - avgY >= 13 and avgY - yOf(mn) >= 13)
  label(g.avgLabel, room and P.formatMoney(st.avg, true) or "", avgY)

  local ticks = span <= 0 and { t0 } or { t0, t0 + span / 3, t0 + span * 2 / 3, t1 }
  local form = span < 2 * 86400 and "%m-%d %H:%M" or "%Y-%m-%d"
  for i, t in ipairs(ticks) do
    local fs = g.dates[i]
    if not fs then
      fs = T.text(f, 11.5, "dim")
      g.dates[i] = fs
    end
    fs:SetText(date(form, t))
    fs:ClearAllPoints()
    local at = "BOTTOM"
    if #ticks > 1 and i == 1 then at = "BOTTOMLEFT" elseif #ticks > 1 and i == #ticks then at = "BOTTOMRIGHT" end
    fs:SetPoint(at, f, "BOTTOMLEFT", xOf(t), 6)
    fs:Show()
  end

  -- every scan is a small dot in the colour of its price
  local xy = {}
  for i, pt in ipairs(points) do
    local x, y = xOf(pt.t), yOf(pt.p)
    xy[i] = { x, y }
    g.spots[i] = { x = x, y = y, pt = pt, i = i }
    local dot = pooled(g.dots, i, "OVERLAY")
    dot:SetSize(5, 5)
    local r, gr, b = P.levelColor(P.priceLevel(pt.p, mn, st.avg, mx))
    dot:SetColorTexture(r, gr, b, 0.95)
    dot:SetPoint("CENTER", f, "BOTTOMLEFT", x, y)
  end

  -- the average curve, with a soft fill below it
  local r, gr, b = T.rgb("gold")
  local curve = P.averageCurve(xy, 6, 10)
  for i = 2, #curve do
    local a, z = curve[i - 1], curve[i]
    if f.CreateLine then
      local line = g.lines[i - 1]
      if not line then
        line = f:CreateLine(nil, "ARTWORK", nil, 2)
        g.lines[i - 1] = line
      end
      line:SetThickness(2)
      line:SetColorTexture(r, gr, b, 0.95)
      line:SetStartPoint("BOTTOMLEFT", f, a[1], a[2])
      line:SetEndPoint("BOTTOMLEFT", f, z[1], z[2])
      line:Show()
    end
    -- two columns for each piece, so the upper edge of the fill hides under the line
    for half = 0, 1 do
      local w = (z[1] - a[1]) / 2
      local top = a[2] + (z[2] - a[2]) * (half == 0 and 0.25 or 0.75)
      if top > PAD.b then
        local fill = pooled(g.fills, (i - 2) * 2 + half + 1, "ARTWORK", 0)
        fill:SetColorTexture(r, gr, b, 0.09)
        fill:SetSize(math.max(0.5, w), top - PAD.b)
        fill:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", a[1] + half * w, PAD.b)
      end
    end
  end
end

----------------------------------------------------------------------------------------------------
-- The page
----------------------------------------------------------------------------------------------------

function Prices.open(itemId)
  S.priceItem = itemId
  UI.selectTab("prices")
end

function Prices.build(page)
  UI.head(page)
  page.scan = T.button(page, "", nil, 24, "go")
  page.scan:SetPoint("TOPRIGHT", -14, -14)
  page.say = T.text(page, 12, "dn", "RIGHT")
  page.say:SetPoint("RIGHT", page.scan, "LEFT", -10, 0)
  page.scan.onClick = function()
    local ok, why = P.startScan(true)
    page.why = not ok and why or nil
    UI.refresh()
    if page.why and C_Timer and C_Timer.After then
      C_Timer.After(6, function() page.why = nil UI.refresh() end)
    end
  end
  T.tip(page.scan, function() return L["Scan auction house"], L["Works while the auction house is open, once a minute."] end)

  -- the list on the left
  page.search = T.input(page, LIST_W - 106, "")
  page.search:SetPoint("TOPLEFT", 14, -54)
  page.search.onChange = function(t)
    if t == Prices.search then return end
    Prices.search = t
    page.list.scroll:SetVerticalScroll(0)
    UI.refresh()
  end
  page.type = T.dropdown(page, 100, {}, function(_, key) Prices.filter = key page.list.scroll:SetVerticalScroll(0) UI.refresh() end)
  page.type:SetPoint("TOPLEFT", 14 + LIST_W - 100, -54)
  page.list = T.table(page, {
    { key = "item", title = function() return L["Material"] end, width = 130, kind = "item", justify = "LEFT", flex = true, sort = true, desc = false },
    { key = "price", title = function() return L["Price now"] end, width = 96, justify = "RIGHT", sort = true },
  }, 25, { scroll = true, empty = function() return L["Nothing found. Try another name or type."] end })
  page.list:SetPoint("TOPLEFT", 14, -84)
  page.list:SetPoint("BOTTOMLEFT", 14, 12)
  page.list:SetWidth(LIST_W)

  -- the material on the right
  page.name = T.text(page, 16, "gold")
  page.name:SetPoint("TOPLEFT", RIGHT_X, -57)
  page.seg = T.seg(page, { "7", "30", "all" }, function(i) Prices.range = i UI.refresh() end)
  page.seg:SetPoint("TOPRIGHT", -14, -54)
  page.hint = T.text(page, 12, "dim")
  page.hint:SetPoint("LEFT", page.name, "RIGHT", 10, -1)
  page.hint:SetPoint("RIGHT", page.seg, "LEFT", -10, 0)
  buildChart(page)
  page.marks = {}
  for i, level in ipairs({ 0, 0.5, 1 }) do
    local m = T.card(page)
    m:SetHeight(30)
    local col = { P.levelColor(level) }
    m.cap = T.text(m, 12.5, col)
    m.cap:SetPoint("LEFT", 10, 0)
    m.val = T.text(m, 13.5, col, "RIGHT")
    m.val:SetPoint("RIGHT", -10, 0)
    page.marks[i] = m
  end
  page.scans = T.table(page, {
    { key = "at", title = function() return L["Scan"] end, width = 170, justify = "LEFT", sort = true },
    { key = "price", title = function() return L["Lowest offer"] end, width = 170, flex = true, sort = true },
    { key = "q", title = function() return L["Listed"] end, width = 90, sort = true,
      tip = { function() return L["Listed"], L["How many were for sale."] end } },
    { key = "level", title = function() return L["Price level"] end, width = 130, kind = "level",
      tip = { function() return L["Price level"], L["Red is the lowest price of this list, green the highest. In the middle is the average."] end } },
  }, 25, { scroll = true, empty = function() return P.hasAnyScan() and L["No scans in this time."] or L["No prices yet. Open the auction house once and AWA reads them."] end })
  page.scans:SetPoint("TOPLEFT", RIGHT_X, -300)
  page.scans:SetPoint("BOTTOMRIGHT", -14, 12)

  function page:Layout(w)
    g.w = w - RIGHT_X - 14
    local mw = (g.w - 16) / 3
    for i, m in ipairs(self.marks) do
      m:SetWidth(mw)
      m:ClearAllPoints()
      m:SetPoint("TOPLEFT", self, "TOPLEFT", RIGHT_X + (i - 1) * (mw + 8), -262)
    end
    if self:IsShown() and g.stats then drawChart(g.stats) end
  end

  function page:Refresh()
    self.title:SetText(L["Prices"])
    self.desc:SetText(L["What your materials sold for in your auction house scans. Click one to see more."])
    local done, total = P.getScanProgress()
    self.scan:SetLabel(done and F("Scanning %d of %d", done, total) or L["Scan auction house"], true)
    self.scan:SetEnabledLook(not done)
    self.say:SetText(self.why or "")

    self.search:SetHint(L["Search"])
    self.type:SetOptions(UI.typeOptions({ { "all", L["All types"] } }, true))
    self.type:SetKey(Prices.filter)
    local store, find = P.getStore(), Prices.search:lower()
    local rows, first, found = {}, nil, false
    for _, item in ipairs(AWA.MARKET_ITEMS) do
      local name = C.getItemDisplayName(item)
      if (Prices.filter == "all" or Prices.filter == item.category)
        and (find == "" or name:lower():find(find, 1, true) or item.name:lower():find(find, 1, true)) then
        local h = P.getHistory(item.itemId)
        local last, prev = h[#h], h[#h - 1]
        if last and not first then first = item.itemId end
        if item.itemId == S.priceItem then found = true end
        local id = item.itemId
        rows[#rows + 1] = {
          cells = { item = { item, name }, price = last and (UI.short(last.p)
            .. (prev and (last.p > prev.p and UP or last.p < prev.p and DOWN) or "")) or "-" },
          sort = { item = name, price = last and last.p or -1 }, id = id,
          onClick = function() S.priceItem = id UI.refresh() end,
        }
      end
    end
    -- there is always one material to look at
    if not S.priceItem or (not found and #rows > 0 and Prices.search == "" and Prices.filter == "all") then
      S.priceItem = first or AWA.MARKET_ITEMS[1].itemId
    end
    for _, r in ipairs(rows) do r.selected = r.id == S.priceItem end
    self.list:SetData(rows)

    local item = AWA.MARKET_BY_ID[S.priceItem]
    self.name:SetText(item and C.getItemDisplayName(item) or "")
    self.seg:SetLabels({ L["7 days"], L["30 days"], L["All"] })
    self.seg:Set(Prices.range)
    local st = P.getTrendStats(S.priceItem, RANGES[Prices.range] or nil)
    self.hint:SetText(st.count > 0 and F("Now %s. %s", P.formatMoney(st.last, true), st.hint) or "")
    if self:IsShown() then drawChart(st) end
    for i, key in ipairs({ "min", "avg", "max" }) do
      self.marks[i].cap:SetText(({ L["Lowest price"], L["Average price"], L["Highest price"] })[i])
      self.marks[i].val:SetText(st.count > 0 and P.formatMoney(st[key], true) or "-")
    end
    rows = {}
    for i = #st.points, 1, -1 do
      local pt = st.points[i]
      local level = P.priceLevel(pt.p, st.min, st.avg, st.max)
      local col = { P.levelColor(level) }
      local price = P.formatMoney(pt.p, true)
      local best, worst = st.max > st.min and pt.p == st.max, st.max > st.min and pt.p == st.min
      rows[#rows + 1] = {
        cells = { at = date("%Y-%m-%d %H:%M", pt.t),
          price = best and { F("%s, highest", price), col } or worst and { F("%s, lowest", price), col } or price,
          q = tostring(pt.q or 0), level = { level, col[1], col[2], col[3] } },
        sort = { at = pt.t, price = pt.p, q = pt.q or 0 },
        onHover = function(on) mark(on and i or nil) end,
      }
    end
    self.scans:SetData(rows)
    g.stats = st
  end
end
