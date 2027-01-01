-- A stand-in for the WoW window system: frames, textures and texts with real anchors, sizes, scales and layers.
-- It extends the test mock (tests/wow_mock.lua) so the addon's own code builds its windows, and hands every visible
-- piece to awa_render.py as a list. Nothing in here knows about AWA.
local M, measure = ...          -- measure(text, font, size, wrapWidth or 0) -> w, h  (from Python)
local Obj = M.Obj
local ver, order = 0, 0
local function touch() ver = ver + 1 end

local AX = { LEFT = { 0, .5 }, RIGHT = { 1, .5 }, TOP = { .5, 1 }, BOTTOM = { .5, 0 }, CENTER = { .5, .5 },
  TOPLEFT = { 0, 1 }, TOPRIGHT = { 1, 1 }, BOTTOMLEFT = { 0, 0 }, BOTTOMRIGHT = { 1, 0 } }
local isRegion = { Texture = true, FontString = true, MaskTexture = true }

local function init(o)
  order = order + 1
  rawset(o, "_ord", order) rawset(o, "_pts", {}) rawset(o, "shown", true)
  return o
end
local function parentOf(o) return rawget(o, "parent") end
local function escale(o)
  local s = 1
  while o do s = s * (rawget(o, "_scale") or 1) o = parentOf(o) end
  return s
end

local rect
-- the natural size of a text, in its own units
local function textSize(o, w)
  local t = tostring(rawget(o, "_text") or "")
  if t == "" then return 0, rawget(o, "_fsize") or 12 end
  return measure(t, rawget(o, "_font") or "", rawget(o, "_fsize") or 12, (w and rawget(o, "_wrap") ~= false) and w or 0)
end

function rect(o)                 -- left, bottom, width, height in screen units
  local c = rawget(o, "_rc")
  if c and c.v == ver then return c[1], c[2], c[3], c[4] end
  if rawget(o, "_busy") then return 0, 0, 0, 0 end
  rawset(o, "_busy", true)
  local es = escale(o)
  local l, b, w, h
  if rawget(o, "_root") then l, b, w, h = 0, 0, rawget(o, "_w"), rawget(o, "_h")
  else
    local xs, ys, n = {}, {}, 0
    for p, a in pairs(rawget(o, "_pts")) do
      n = n + 1
      local rl, rb, rw, rh = rect(a.rel)
      local f, r = AX[p], AX[a.rp]
      local x, y = rl + rw * r[1] + a.x * es, rb + rh * r[2] + a.y * es
      -- side anchors only pin their own side when a corner also fixes the other axis
      if xs[f[1]] == nil or f[2] ~= .5 then xs[f[1]] = x end
      if p == "TOP" or p == "BOTTOM" then if a.soft == nil then a.soft = true end end
      if ys[f[2]] == nil or f[1] ~= .5 then ys[f[2]] = y end
    end
    if xs[0] and xs[1] then w = xs[1] - xs[0] end
    if ys[0] and ys[1] then h = ys[1] - ys[0] end
    local own = rawget(o, "_w")
    if own and own > 0 and not w then w = own * es end
    if o.kind == "FontString" then
      local nw, nh = textSize(o, w and w / es)
      w = w or nw * es
      rawset(o, "_nh", nh * es)
      if not h then h = (rawget(o, "_h") and rawget(o, "_h") > 0) and rawget(o, "_h") * es or nh * es end
    end
    w = w or 0
    h = h or (rawget(o, "_h") or 0) * es
    if xs[0] then l = xs[0] elseif xs[1] then l = xs[1] - w elseif xs[.5] then l = xs[.5] - w / 2 end
    if ys[0] then b = ys[0] elseif ys[1] then b = ys[1] - h elseif ys[.5] then b = ys[.5] - h / 2 end
    rawset(o, "_placed", n > 0)
  end
  rawset(o, "_busy", nil)
  l, b = l or 0, b or 0
  rawset(o, "_rc", { l, b, w, h, v = ver })
  return l, b, w, h
end

local function kids(o, k) local t = rawget(o, k) if not t then t = {} rawset(o, k, t) end return t end
local function region(kind)
  return function(self, _, layer, _, sub)
    local t = init(setmetatable({ kind = kind, parent = self }, Obj))
    rawset(t, "_layer", layer or "ARTWORK") rawset(t, "_sub", sub or 0)
    if kind ~= "MaskTexture" then local r = kids(self, "_regions") r[#r + 1] = t end
    touch()
    return t
  end
end
Obj.CreateTexture = region("Texture")
Obj.CreateMaskTexture = region("MaskTexture")
Obj.CreateLine = region("Line")
function Obj:SetThickness(t) rawset(self, "_thick", t) end
function Obj:SetStartPoint(p, rel, x, y) rawset(self, "_from", { p, rel, x or 0, y or 0 }) end
function Obj:SetEndPoint(p, rel, x, y) rawset(self, "_to", { p, rel, x or 0, y or 0 }) end
Obj.CreateFontString = function(self, n, layer, tpl) local f = region("FontString")(self, n, layer or "ARTWORK") rawset(f, "_text", "") return f end

function Obj:SetPoint(p, a, b, c, d)
  local rel, rp, x, y
  if type(a) == "table" then
    rel = a
    if type(b) == "string" then rp, x, y = b, c, d else rp, x, y = p, b, c end
  elseif type(a) == "number" then rel, rp, x, y = parentOf(self), p, a, b
  elseif a == nil and type(b) == "string" then rel, rp, x, y = parentOf(self), b, c, d
  else rel, rp, x, y = parentOf(self), p, 0, 0 end
  rawget(self, "_pts")[p] = { rel = rel, rp = rp, x = x or 0, y = y or 0 }
  touch()
end
function Obj:SetAllPoints(r)
  r = type(r) == "table" and r or parentOf(self)
  rawset(self, "_pts", { TOPLEFT = { rel = r, rp = "TOPLEFT", x = 0, y = 0 }, BOTTOMRIGHT = { rel = r, rp = "BOTTOMRIGHT", x = 0, y = 0 } })
  touch()
end
function Obj:ClearAllPoints() rawset(self, "_pts", {}) touch() end
function Obj:SetWidth(w) rawset(self, "_w", w) touch() end
function Obj:SetHeight(h) rawset(self, "_h", h) touch() end
function Obj:SetSize(w, h) rawset(self, "_w", w) rawset(self, "_h", h or w) touch() end
function Obj:GetWidth() local _, _, w = rect(self) return w / escale(self) end
function Obj:GetHeight() local _, _, _, h = rect(self) return h / escale(self) end
function Obj:GetSize() return self:GetWidth(), self:GetHeight() end
function Obj:GetLeft() return (rect(self)) / escale(self) end
function Obj:GetTop() local _, b, _, h = rect(self) return (b + h) / escale(self) end
function Obj:GetCenter() local l, b, w, h = rect(self) local s = escale(self) return (l + w / 2) / s, (b + h / 2) / s end
function Obj:GetStringWidth() return (textSize(self)) end
function Obj:GetStringHeight() return self:GetHeight() end
function Obj:SetScale(s) rawset(self, "_scale", s) touch() end
function Obj:GetScale() return rawget(self, "_scale") or 1 end
function Obj:GetEffectiveScale() return escale(self) end
function Obj:SetFont(f, s, fl) rawset(self, "_font", f) rawset(self, "_fsize", s) rawset(self, "_fflags", fl or "") touch() return true end
function Obj:SetWordWrap(v) rawset(self, "_wrap", v) touch() end
function Obj:SetJustifyH(j) rawset(self, "_jh", j) end
function Obj:SetJustifyV(j) rawset(self, "_jv", j) end
function Obj:SetTextColor(r, g, b, a) rawset(self, "_tc", { r, g, b, a or 1 }) end
function Obj:SetTextInsets(l, r) rawset(self, "_insets", { l, r }) end
function Obj:SetDrawLayer(l, s) rawset(self, "_layer", l) rawset(self, "_sub", s or 0) end
function Obj:SetColorTexture(r, g, b, a) rawset(self, "_tex", nil) rawset(self, "_col", { r, g, b, a or 1 }) end
function Obj:SetTexture(t) rawset(self, "_tex", t) rawset(self, "_col", nil) end
function Obj:SetVertexColor(r, g, b, a) rawset(self, "_vc", { r, g, b, a or 1 }) end
function Obj:SetTexCoord(a, b, c, d) rawset(self, "_uv", { a, b, c, d }) end
function Obj:SetBlendMode(m) rawset(self, "_blend", m) end
function Obj:SetRotation(r) rawset(self, "_rot", r) end
function Obj:SetDesaturated(v) rawset(self, "_desat", v and true or false) end
function Obj:SetAlpha(a) rawset(self, "_alpha", a) end
function Obj:GetAlpha() return rawget(self, "_alpha") or 1 end
function Obj:SetFrameLevel(n) rawset(self, "_lvl", n) end
function Obj:GetFrameLevel()
  local n = rawget(self, "_lvl") if n then return n end
  local p = parentOf(self) return p and p:GetFrameLevel() + 1 or 0
end
function Obj:SetFrameStrata(s) rawset(self, "_strata", s) end
function Obj:SetClipsChildren(v) rawset(self, "_clips", v) end
function Obj:SetBackdrop(b) rawset(self, "_backdrop", b) end
function Obj:SetScrollChild(c)
  rawset(self, "_clips", true) rawset(self, "_schild", c)
  rawset(c, "parent", self)
  c:SetVerticalPlace(self)
end
function Obj:SetVerticalPlace(sf)
  rawset(self, "_pts", { TOPLEFT = { rel = sf, rp = "TOPLEFT", x = 0, y = rawget(sf, "_vscroll") or 0 } }) touch()
end
function Obj:SetVerticalScroll(v)
  rawset(self, "_vscroll", v)
  if rawget(self, "_schild") then self._schild:SetVerticalPlace(self) end
end
function Obj:GetVerticalScroll() return rawget(self, "_vscroll") or 0 end
function Obj:SetText(t)
  local was = rawget(self, "_text")
  rawset(self, "_text", t)
  touch()
  local s = rawget(self, "scripts")
  if self.kind == "EditBox" and was ~= t and s and s.OnTextChanged then s.OnTextChanged(self, false) end
end
function Obj:GetText() return rawget(self, "_text") end
function Obj:HookScript(n, f)
  local old = self:GetScript(n)
  self:SetScript(n, old and function(...) old(...) f(...) end or f)
end
function Obj:IsMouseEnabled() return true end
function Obj:Enable() end
function Obj:Disable() end
function Obj:SetParent(p)
  local old = parentOf(self)
  local k = old and rawget(old, "_children")
  if k then for i, c in ipairs(k) do if c == self then table.remove(k, i) break end end end
  rawset(self, "parent", p)
  if p then local n = kids(p, "_children") n[#n + 1] = self end
  touch()
end
function Obj:Show()
  local was = rawget(self, "shown") rawset(self, "shown", true)
  local s = rawget(self, "scripts") if not was and s and s.OnShow then s.OnShow(self) end
end
function Obj:Hide()
  local was = rawget(self, "shown") rawset(self, "shown", false)
  local s = rawget(self, "scripts") if was and s and s.OnHide then s.OnHide(self) end
end
function Obj:AddMaskTexture() rawset(self, "_masked", true) end

local L = {}
function L.setup(env, w, h)
  local create = env.CreateFrame
  env.CreateFrame = function(kind, name, parent, tpl)
    local f = init(create(kind, name, parent, tpl))
    if kind == "EditBox" then rawset(f, "_text", "") end
    if parent then local k = kids(parent, "_children") k[#k + 1] = f end
    touch()
    return f
  end
  for _, k in ipairs({ "UIParent", "Minimap", "GameTooltip" }) do init(env[k]) end
  rawset(env.UIParent, "_root", true) rawset(env.UIParent, "_w", w) rawset(env.UIParent, "_h", h)
  rawset(env.Minimap, "parent", env.UIParent) rawset(env.Minimap, "_w", 140) rawset(env.Minimap, "_h", 140)
  rawset(env.Minimap, "_pts", { TOPRIGHT = { rel = env.UIParent, rp = "TOPRIGHT", x = -20, y = -20 } })
  rawset(env.GameTooltip, "shown", false)
  -- the class sheet: a 3 x 3 sheet drawn for this tool (not the game's icons)
  env.CLASS_ICON_TCOORDS = {}
  for i, c in ipairs({ "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }) do
    local x, y = (i - 1) % 3, math.floor((i - 1) / 3)
    env.CLASS_ICON_TCOORDS[c] = { x / 3, (x + 1) / 3, y / 3, (y + 1) / 3 }
  end
  env.RAID_CLASS_COLORS = nil
end

-- tell frames that their size changed, until nothing moves any more
function L.settle(env)
  for _ = 1, 8 do
    local again = false
    for _, f in ipairs(env.frames()) do
      local s = rawget(f, "scripts")
      if s and s.OnSizeChanged and rawget(f, "_pts") then
        local w, h = f:GetWidth(), f:GetHeight()
        if w ~= rawget(f, "_sw") or h ~= rawget(f, "_sh") then
          rawset(f, "_sw", w) rawset(f, "_sh", h)
          s.OnSizeChanged(f, w, h)
          again = true
        end
      end
    end
    if not again then return end
  end
end

local STRATA = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8 }
local LAYER = { BACKGROUND = 1, BORDER = 2, ARTWORK = 3, OVERLAY = 4 }

function L.rect(o) return rect(o) end

-- every visible piece under frame top, back to front
function L.collect(top)
  local out = {}
  local function inter(c, l, b, w, h)
    if not c then return { l, b, l + w, b + h } end
    return { math.max(c[1], l), math.max(c[2], b), math.min(c[3], l + w), math.min(c[4], b + h) }
  end
  local function walk(f, alpha, strata, clip)
    if not rawget(f, "shown") then return end
    alpha = alpha * (rawget(f, "_alpha") or 1)
    strata = rawget(f, "_strata") or strata
    local lvl, es = f:GetFrameLevel(), escale(f)
    if rawget(f, "_clips") then clip = inter(clip, rect(f)) end
    local function add(o, kind, layer, sub)
      local l, b, w, h = rect(o)
      out[#out + 1] = { o = o, kind = kind, l = l, b = b, w = w, h = h, clip = clip, es = es, nh = rawget(o, "_nh"),
        alpha = alpha * (o ~= f and rawget(o, "_alpha") or 1),
        key = { STRATA[strata] or 3, lvl, rawget(f, "_ord"), layer, kind == "text" and 1 or 0, sub, rawget(o, "_ord") } }
    end
    if rawget(f, "_backdrop") then add(f, "backdrop", 0, 0) end
    for _, r in ipairs(rawget(f, "_regions") or {}) do
      if r.kind == "Line" and rawget(r, "shown") and rawget(r, "_from") and rawget(r, "_to") then
        local function at(q) local l, b, w, h = rect(q[2]) local c = AX[q[1]] return l + w * c[1] + q[3] * es, b + h * c[2] + q[4] * es end
        local x1, y1 = at(rawget(r, "_from")) local x2, y2 = at(rawget(r, "_to"))
        add(r, "line", LAYER[rawget(r, "_layer")] or 3, rawget(r, "_sub") or 0)
        local q = out[#out] q.x1, q.y1, q.x2, q.y2 = x1, y1, x2, y2
      elseif rawget(r, "shown") and rawget(r, "_layer") ~= "HIGHLIGHT" and next(rawget(r, "_pts")) then
        if r.kind == "FontString" then
          if tostring(rawget(r, "_text") or "") ~= "" then add(r, "text", LAYER[rawget(r, "_layer")] or 3, 0) end
        elseif rawget(r, "_col") or rawget(r, "_tex") then add(r, "tex", LAYER[rawget(r, "_layer")] or 3, rawget(r, "_sub") or 0) end
      end
    end
    if f.kind == "EditBox" and tostring(rawget(f, "_text") or "") ~= "" then add(f, "edit", 4, 0) end
    for _, c in ipairs(rawget(f, "_children") or {}) do
      if parentOf(c) == f and (next(rawget(c, "_pts")) or rawget(c, "_root")) then walk(c, alpha, strata, clip) end
    end
  end
  walk(top, 1, rawget(top, "_strata") or "MEDIUM", nil)
  table.sort(out, function(a, b)
    for i = 1, 7 do if a.key[i] ~= b.key[i] then return a.key[i] < b.key[i] end end
    return false
  end)
  return out
end
return L
