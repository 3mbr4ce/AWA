-- AWA: Azeroth Weighing & Assay
-- v2.1.0: About text, author links and AWA's page in the game's Options > AddOns list.
-- The About text and links are shared by the Options > AddOns page and Settings > About.
-- /awa about opens the Options > AddOns page.

local _, AWA = ...
local L = AWA.L or setmetatable({}, { __index = function(_, k) return k end })

-- German clients get AWA.ABOUT_TEXT_LOCALIZED from Locales\deDE.lua
AWA.ABOUT_TEXT = AWA.ABOUT_TEXT_LOCALIZED or ("Hey, I'm 3mbr4ce. Right now I spend most of my time in WoW Forever. I'm a pretty casual player, "
  .. "but I know the game, my class and addons really well.\n\n"
  .. "AWA started with one question after a long mining run: was that worth my time, and should I sell the ore "
  .. "or smelt it first? It times your mining and herbalism sessions, counts everything you gather and tells you "
  .. "what your haul is worth.\n\n"
  .. "I build my addons for the way I play (DSD for world PvP, DWD for grinding, AWA for mining and herbalism) "
  .. "and figured some of you might enjoy them too. Everything is free to use. If AWA makes your farming a little "
  .. "more fun, feel free to buy me a coffee (link on my Linktree). No obligation at all, I'm glad you're here either way.")

AWA.LINKS = {
  { "Linktree", "https://linktr.ee/3mbr4ce" },
  { "YouTube", "https://www.youtube.com/@3mbr4ce" },
  { "AWA (GitHub)", "https://github.com/3mbr4ce/AWA" },
  { "AWA (CurseForge)", "https://www.curseforge.com/wow/addons/awa-azeroth-weighing-assay" },
  { "DSD (GitHub)", "https://github.com/3mbr4ce/dsd" },
  { "DWD (GitHub)", "https://github.com/3mbr4ce/dwd" },
}

AWA.LINK_HINT = L["Click a link and press Ctrl+C to copy it."]
AWA.CREDIT_TEXT = L["LayerSwap is made by adam5288 and is a separate addon. AWA only works with it and is not affiliated with it."]

local Options = {}
AWA.Options = Options

-- read-only text field: the link can be selected and copied with Ctrl+C (WoW can't open URLs)
function Options.linkBox(parent, url, width)
  local eb = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
  eb:SetSize(width or 360, 20)
  eb:SetAutoFocus(false)
  eb:SetText(url)
  eb:SetCursorPosition(0)
  eb:SetScript("OnTextChanged", function(self, user) if user then self:SetText(url) self:HighlightText() end end)
  eb:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
  eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  eb:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  return eb
end

local function closeGameOptions()
  if SettingsPanel and SettingsPanel.IsShown and SettingsPanel:IsShown() then
    if HideUIPanel then pcall(HideUIPanel, SettingsPanel) else SettingsPanel:Hide() end
  end
end

local function build(panel)
  local icon = panel:CreateTexture(nil, "ARTWORK")
  icon:SetSize(64, 64)
  icon:SetPoint("TOPLEFT", panel, "TOPLEFT", 16, -16)
  icon:SetTexture("Interface\\AddOns\\AWA\\Media\\Logo")
  local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalHuge")
  title:SetPoint("TOPLEFT", icon, "TOPRIGHT", 12, -6)
  title:SetText("AWA — Azeroth Weighing & Assay")
  local version = panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
  version:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
  version:SetText(string.format(L["Version %s  ·  by 3mbr4ce  ·  /awa"], AWA.VERSION or "?"))
  local note = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
  note:SetPoint("TOPLEFT", icon, "BOTTOMLEFT", 0, -14)
  note:SetWidth(560)
  note:SetJustifyH("LEFT")
  note:SetText(L["AWA times your mining and herbalism sessions, counts what you gather and tells you what your haul is worth. All settings are in AWA's own window."])

  local open = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
  open:SetSize(200, 26)
  open:SetPoint("TOPLEFT", note, "BOTTOMLEFT", 0, -14)
  open:SetText(L["Open AWA settings"])
  open:SetScript("OnClick", function()
    closeGameOptions()
    if AWA.openSettings then AWA.openSettings() end
  end)
  local main = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
  main:SetSize(200, 26)
  main:SetPoint("LEFT", open, "RIGHT", 8, 0)
  main:SetText(L["Open Live Counter"])
  main:SetScript("OnClick", function()
    closeGameOptions()
    if AWA.openMain then AWA.openMain() end
  end)

  local aboutHead = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
  aboutHead:SetPoint("TOPLEFT", open, "BOTTOMLEFT", 0, -24)
  aboutHead:SetText(L["About"])
  local about = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
  about:SetPoint("TOPLEFT", aboutHead, "BOTTOMLEFT", 0, -8)
  about:SetWidth(580)
  about:SetJustifyH("LEFT")
  about:SetText(AWA.ABOUT_TEXT)

  local prev = about
  for i, link in ipairs(AWA.LINKS) do
    local lab = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    lab:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, i == 1 and -16 or -8)
    lab:SetWidth(140)
    lab:SetJustifyH("LEFT")
    lab:SetText(link[1])
    Options.linkBox(panel, link[2]):SetPoint("LEFT", lab, "RIGHT", 10, 0)
    prev = lab
  end
  local hint = panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
  hint:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, -10)
  hint:SetText(AWA.LINK_HINT)

  local credit = panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
  credit:SetPoint("TOPLEFT", hint, "BOTTOMLEFT", 0, -18)
  credit:SetWidth(580)
  credit:SetJustifyH("LEFT")
  credit:SetText(AWA.CREDIT_TEXT)
end

function Options.register()          -- called once at PLAYER_LOGIN
  if Options.category or not (Settings and Settings.RegisterCanvasLayoutCategory) then return end
  local panel = CreateFrame("Frame")
  panel.name = "AWA"
  panel:Hide()
  panel:SetScript("OnShow", function(self) if not self.built then self.built = true build(self) end end)
  local category = Settings.RegisterCanvasLayoutCategory(panel, "AWA - Azeroth Weighing & Assay")
  Settings.RegisterAddOnCategory(category)
  Options.category = category
end

function Options.open()              -- /awa about
  if Options.category and Settings and Settings.OpenToCategory then
    pcall(Settings.OpenToCategory, Options.category:GetID())
    return true
  end
  return false
end
