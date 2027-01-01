-- AWA: Azeroth Weighing & Assay - the About page (Settings > About AWA, /awa about): the addon, the WASD AddOn
-- Suite it belongs to, links and the AI note. The shared texts and the addon list come from Suite.lua.
local _, AWA = ...
local L, T, UI, Suite = AWA.L, AWA.Theme, AWA.UI, AWA.Suite

local About = {}
AWA.About = About
About.TITLE = "AWA - Azeroth Weighing & Assay"

function About.partOf() return Suite.text("partOf", AWA.lang()) end

-- a small picture from the Media folder
function About.picture(parent, name, size)
  local t = parent:CreateTexture(nil, "ARTWORK")
  t:SetTexture(T.MEDIA .. name)
  t:SetSize(size, size)
  return t
end

-- read-only text field: the link can be selected and copied with Ctrl+C (WoW can't open URLs)
local function linkField(parent, url)
  local e = T.input(parent, 400, "", 22)
  e:SetMaxLetters(200)
  e.onChange = function(_, user) if user then e:SetText(url) e:HighlightText() end end
  e:HookScript("OnEditFocusGained", function(self) self:HighlightText() end)
  e:SetText(url)
  if e.SetCursorPosition then e:SetCursorPosition(0) end
  return e
end

local function addonRow(parent, a)
  local r = T.box(parent, "card", "line")
  r:SetHeight(46)
  r.logo = About.picture(r, "Suite\\" .. a.key, 34)
  r.logo:SetPoint("LEFT", 8, 0)
  r.name = T.text(r, 13, "ink")
  r.name:SetPoint("TOPLEFT", 52, -8)
  r.name:SetText(a.key .. " - " .. a.name)
  r.cmd = T.text(r, 12.5, "gold", "RIGHT")
  r.cmd:SetPoint("TOPRIGHT", -12, -8)
  r.cmd:SetText(a.cmd)
  r.desc = T.text(r, 11.5, "dim")
  r.desc:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -4)
  r.desc:SetPoint("RIGHT", -12, 0)
  return r
end

-- builds the page once into a scroll area; Refresh(width) fills in the texts and returns the height
function About.build(parent)
  local p = CreateFrame("Frame", nil, parent)
  p:SetPoint("TOPLEFT") p:SetPoint("TOPRIGHT")
  p.logo = About.picture(p, "Logo", 62)
  p.logo:SetPoint("TOPLEFT", 6, 0)
  p.title = T.text(p, 17, "gold")
  p.title:SetPoint("TOPLEFT", 82, -2)
  p.title:SetText(About.TITLE)
  p.version = T.text(p, 12, "dim")
  p.version:SetPoint("TOPLEFT", p.title, "BOTTOMLEFT", 0, -4)
  p.wasd = About.picture(p, "Suite\\WASD", 18)
  p.wasd:SetPoint("TOPLEFT", p.version, "BOTTOMLEFT", 0, -5)
  p.part = T.text(p, 12.5, "gold")
  p.part:SetPoint("LEFT", p.wasd, "RIGHT", 6, 0)

  local function para(size, key) return T.wrap(T.text(p, size, key)) end
  p.hello, p.story, p.why = para(12.5, "ink"), para(12.5, "ink"), para(12.5, "ink")
  p.listTitle = T.text(p, 13.5, "gold")
  p.rows = {}
  for i, a in ipairs(Suite.ADDONS) do p.rows[i] = addonRow(p, a) end
  p.linkTitle = T.text(p, 13.5, "gold")
  p.links = {}
  for i, l in ipairs(Suite.LINKS) do p.links[i] = { label = T.text(p, 12.5, "dim"), field = linkField(p, l.url) } end
  p.copy, p.layer = para(11.5, "dim"), para(11.5, "dim")
  p.ai = para(11.5, "dim")

  function p:Refresh(width)
    local lang, y, w = AWA.lang(), 78, math.max(200, width - 20)
    local function put(fs, text, gap)
      fs:ClearAllPoints()
      fs:SetPoint("TOPLEFT", 6, -y)
      fs:SetWidth(w)
      fs:SetText(text)
      y = y + math.max(12, fs:GetStringHeight() or 12) + gap
    end
    self.version:SetText(string.format(L["Version %s"], AWA.VERSION) .. "  ·  /awa")
    self.part:SetText(About.partOf())
    put(self.hello, Suite.text("hello", lang), 9)
    put(self.story, Suite.story("AWA", lang), 9)
    put(self.why, Suite.text("why", lang), 18)
    put(self.listTitle, Suite.text("listTitle", lang), 8)
    for i, a in ipairs(Suite.ADDONS) do
      local r = self.rows[i]
      r:ClearAllPoints()
      r:SetPoint("TOPLEFT", 6, -y)
      r:SetWidth(w)
      r.desc:SetText(Suite.label(a, lang))
      y = y + 50
    end
    y = y + 12
    put(self.linkTitle, L["Links"], 8)
    for i, l in ipairs(Suite.LINKS) do
      local k = self.links[i]
      k.label:ClearAllPoints()
      k.label:SetPoint("TOPLEFT", 6, -y - 5)
      k.label:SetText(Suite.label(l, lang))
      k.field:ClearAllPoints()
      k.field:SetPoint("TOPLEFT", 226, -y)
      k.field:SetWidth(w - 220)
      y = y + 27
    end
    y = y + 4
    put(self.copy, L["Click a link and press Ctrl+C to copy it."], 14)
    put(self.layer, L["LayerSwap is made by adam5288 and is a separate addon. AWA only works with it and is not affiliated with it."], 14)
    put(self.ai, Suite.text("ai", lang), 10)
    self:SetHeight(y)
    return y
  end
  return p
end

-- opens the page in AWA's own window
function About.open()
  AWA.openSettings()
  AWA.Settings.go("about")    -- also clears a search
end
