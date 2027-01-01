-- AWA: Azeroth Weighing & Assay - AWA's short page in the game's Options > AddOns list.
-- Everything about AWA and the WASD AddOn Suite is on the About page in AWA's own window (AWA_About.lua).
local _, AWA = ...
local L = AWA.L

local Options = {}
AWA.Options = Options

local function closeGameOptions()
  if SettingsPanel and SettingsPanel.IsShown and SettingsPanel:IsShown() then
    if HideUIPanel then pcall(HideUIPanel, SettingsPanel) else SettingsPanel:Hide() end
  end
end

local texts = {} -- set again every time the page opens, so they follow the language
local function text(region, fn) texts[#texts + 1] = function() region:SetText(fn()) end end

local function build(panel)
  local icon = AWA.About.picture(panel, "Logo", 64)
  icon:SetPoint("TOPLEFT", panel, "TOPLEFT", 16, -16)
  local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalHuge")
  title:SetPoint("TOPLEFT", icon, "TOPRIGHT", 12, -2)
  title:SetText(AWA.About.TITLE)
  local version = panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
  version:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -5)
  text(version, function() return string.format(L["Version %s"], AWA.VERSION or "?") .. "  ·  /awa" end)
  local wasd = AWA.About.picture(panel, "Suite\\WASD", 18)
  wasd:SetPoint("TOPLEFT", version, "BOTTOMLEFT", 0, -5)
  local part = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
  part:SetPoint("LEFT", wasd, "RIGHT", 6, 0)
  text(part, AWA.About.partOf)

  local open = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
  open:SetSize(220, 26)
  open:SetPoint("TOPLEFT", icon, "BOTTOMLEFT", 0, -20)
  text(open, function() return L["Open the About page"] end)
  open:SetScript("OnClick", function()
    closeGameOptions()
    AWA.About.open()
  end)
  Options.button = open
end

function Options.register()          -- called once at PLAYER_LOGIN
  if Options.category or not (Settings and Settings.RegisterCanvasLayoutCategory) then return end
  local panel = CreateFrame("Frame")
  panel.name = "AWA"
  panel:Hide()
  panel:SetScript("OnShow", function(self)
    if not self.built then self.built = true build(self) end
    for _, set in ipairs(texts) do set() end
  end)
  local category = Settings.RegisterCanvasLayoutCategory(panel, AWA.About.TITLE)
  Settings.RegisterAddOnCategory(category)
  Options.category, Options.panel = category, panel
end
