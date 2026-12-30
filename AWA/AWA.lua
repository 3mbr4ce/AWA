-- AWA: Azeroth Weighing & Assay
-- Compatible with WoW: Forever (Interface: 16001 / Modern Retail-derived Lua API)
-- Styled after the Forever Smelt Calculator (dark slate, emerald, and amber UI)
-- Slash command: /awa (also /awa start | stop | pause | reset | mini | swap | note | settings | lscheck | demo | about)
-- v1.2.0: Herbalism, pause, session notes, layer swap counter, start reminder, settings window.
-- v1.3.0: Locales (enUS base, deDE), logo/icon, swap detection wired to LayerSwap's real data.

local ADDON_NAME, AWA = ...

-- Localization: Locales\enUS.lua defines AWA.L (a key -> text table that falls back to the key),
-- Locales\deDE.lua fills in German on German clients. The key IS the English text.
local L = AWA.L or setmetatable({}, { __index = function(_, k) return k end })

local getItemCountFn = (C_Item and C_Item.GetItemCount) or GetItemCount
local AWA_VERSION = "4.0.0-beta1"
AWA.VERSION = AWA_VERSION
local MAIN_W, MAIN_H = 780, 640 -- v2.0.0: wide main window (v2.1.0: the minimum size, the window can grow)
local MAX_W, MAX_H = 1400, 1100  -- v2.1.0: largest size of the resizable window
local CONTENT_W = 740            -- width of list rows / cards inside the wide window (window width - 40)
-- v2.1.0: regions whose width follows CONTENT_W when the window is resized: { region, delta }
local widthFollowers = {}
local function followWidth(region, delta)
  widthFollowers[#widthFollowers + 1] = { region, delta or 0 }
  region:SetWidth(CONTENT_W + (delta or 0))
end
local MINI_W = 372               -- the mini window stays small
local NOTE_MAX_LETTERS = 150
local DEMO_TAG = "  |cfff59e0b(" .. L["Demo"] .. ")|r" -- v2.1.0: shown in the title while demo mode is on
local MEDIA_PATH = "Interface\\AddOns\\AWA\\Media\\"
local LOGO_TEXTURE = MEDIA_PATH .. "Logo"
local ICON_TEXTURE = MEDIA_PATH .. "Icon"

-- Palette matching Forever Smelt web calculator
local PALETTE = {
  bgApp      = { 0.043, 0.059, 0.090, 0.98 }, -- #0B0F17
  bgHeader   = { 0.055, 0.078, 0.125, 1.00 }, -- #0E1420
  bgCard     = { 0.067, 0.094, 0.153, 0.98 }, -- #111827
  bgWell     = { 0.051, 0.075, 0.122, 1.00 }, -- #0D131F
  bgRowEven  = { 0.067, 0.094, 0.153, 0.65 }, -- #111827
  bgRowOdd   = { 0.051, 0.075, 0.122, 0.65 }, -- #0D131F
  bgRowHit   = { 0.063, 0.240, 0.170, 0.42 }, -- emerald tint for collected
  bgSaveBar  = { 0.145, 0.110, 0.045, 0.95 }, -- amber-tinted save prompt
  borderSub  = { 0.118, 0.161, 0.231, 1.00 }, -- #1E293B
  borderMid  = { 0.200, 0.255, 0.333, 1.00 }, -- #334155
  borderAmb  = { 0.961, 0.620, 0.043, 0.55 }, -- #F59E0B/55
  borderEm   = { 0.063, 0.725, 0.506, 0.90 }, -- #10B981, v3.0.0: best Gold/hour session
  textPri    = { 0.945, 0.961, 0.976, 1.00 }, -- #F1F5F9
  textSec    = { 0.580, 0.639, 0.722, 1.00 }, -- #94A3B8
  textMuted  = { 0.392, 0.455, 0.545, 1.00 }, -- #64748B
  amberText  = { 0.988, 0.827, 0.302, 1.00 }, -- #FCD34D
  emeraldTxt = { 0.204, 0.827, 0.600, 1.00 }, -- #34D399
}

local BUTTON_THEMES = {
  emerald = {
    bg = { 0.063, 0.725, 0.506, 1 },
    hoverBg = { 0.204, 0.827, 0.600, 1 },
    border = { 0.063, 0.725, 0.506, 1 },
    hoverBorder = { 0.204, 0.827, 0.600, 1 },
    text = { 0.012, 0.024, 0.090, 1 },
    disabledBg = { 0.043, 0.153, 0.125, 0.85 },
    disabledBorder = { 0.067, 0.369, 0.349, 0.45 },
    disabledText = { 0.431, 0.906, 0.718, 0.50 },
    noShadow = true,
  },
  amber = {
    bg = { 0.961, 0.620, 0.043, 1 },
    hoverBg = { 0.984, 0.749, 0.141, 1 },
    border = { 0.961, 0.620, 0.043, 1 },
    hoverBorder = { 0.984, 0.749, 0.141, 1 },
    text = { 0.012, 0.024, 0.090, 1 },
    disabledBg = { 0.059, 0.090, 0.165, 0.90 },
    disabledBorder = { 0.118, 0.161, 0.231, 1 },
    disabledText = { 0.392, 0.455, 0.545, 1 },
    noShadow = true,
  },
  slate = {
    bg = { 0.086, 0.122, 0.188, 1 },
    hoverBg = { 0.118, 0.161, 0.231, 1 },
    border = { 0.200, 0.255, 0.333, 0.9 },
    hoverBorder = { 0.278, 0.333, 0.412, 1 },
    text = { 0.886, 0.910, 0.941, 1 },
    disabledBg = { 0.059, 0.090, 0.165, 0.75 },
    disabledBorder = { 0.118, 0.161, 0.231, 0.8 },
    disabledText = { 0.392, 0.455, 0.545, 0.8 },
  },
  tabInactive = {
    bg = { 0.055, 0.078, 0.125, 1 },
    hoverBg = { 0.118, 0.161, 0.231, 1 },
    border = { 0.118, 0.161, 0.231, 1 },
    hoverBorder = { 0.200, 0.255, 0.333, 1 },
    text = { 0.796, 0.835, 0.882, 1 },
    disabledBg = { 0.055, 0.078, 0.125, 1 },
    disabledBorder = { 0.118, 0.161, 0.231, 1 },
    disabledText = { 0.392, 0.455, 0.545, 1 },
  },
  filterActive = {
    bg = { 0.118, 0.161, 0.231, 1 },
    hoverBg = { 0.145, 0.200, 0.285, 1 },
    border = { 0.278, 0.333, 0.412, 1 },
    hoverBorder = { 0.961, 0.620, 0.043, 0.6 },
    text = { 0.988, 0.827, 0.302, 1 },
    disabledBg = { 0.118, 0.161, 0.231, 1 },
    disabledBorder = { 0.278, 0.333, 0.412, 1 },
    disabledText = { 0.988, 0.827, 0.302, 1 },
  },
  yellow = {
    bg = { 1.000, 0.820, 0.000, 1 },
    hoverBg = { 1.000, 0.890, 0.300, 1 },
    border = { 1.000, 0.820, 0.000, 1 },
    hoverBorder = { 1.000, 0.890, 0.300, 1 },
    text = { 0.012, 0.024, 0.090, 1 },
    disabledBg = { 0.059, 0.090, 0.165, 0.90 },
    disabledBorder = { 0.118, 0.161, 0.231, 1 },
    disabledText = { 0.392, 0.455, 0.545, 1 },
    noShadow = true,
  },
  danger = {
    bg = { 0.800, 0.157, 0.200, 1 },
    hoverBg = { 0.882, 0.231, 0.275, 1 },
    border = { 0.957, 0.247, 0.369, 1 },
    hoverBorder = { 0.988, 0.408, 0.494, 1 },
    text = { 1, 0.95, 0.95, 1 },
    disabledBg = { 0.420, 0.086, 0.118, 0.95 },
    disabledBorder = { 0.620, 0.157, 0.220, 1 },
    disabledText = { 1, 0.80, 0.82, 0.85 },
  },
  dangerHover = {
    bg = { 0.067, 0.094, 0.153, 1 },
    hoverBg = { 0.180, 0.067, 0.110, 1 },
    border = { 0.118, 0.161, 0.231, 1 },
    hoverBorder = { 0.957, 0.247, 0.369, 0.65 },
    text = { 0.580, 0.639, 0.722, 1 },
    disabledBg = { 0.067, 0.094, 0.153, 1 },
    disabledBorder = { 0.118, 0.161, 0.231, 1 },
    disabledText = { 0.392, 0.455, 0.545, 1 },
  },
}

-- v2.1.0: looks. "modern" is the palette above. "blizzard" changes the same tables in place
-- (dark dialog background, gold text, red buttons, gold borders) before any frame is built,
-- so a look change needs a /reload.
local BLIZZARD_LOOK = {
  palette = {
    bgApp      = { 0.035, 0.027, 0.020, 0.96 },
    bgHeader   = { 0.150, 0.030, 0.020, 1.00 },
    bgCard     = { 0.080, 0.060, 0.045, 0.96 },
    bgWell     = { 0.055, 0.042, 0.032, 1.00 },
    bgRowEven  = { 0.090, 0.068, 0.050, 0.70 },
    bgRowOdd   = { 0.060, 0.046, 0.035, 0.70 },
    borderSub  = { 0.330, 0.250, 0.110, 1.00 },
    borderMid  = { 0.560, 0.430, 0.180, 1.00 },
    textPri    = { 1.000, 0.960, 0.860, 1.00 },
    textSec    = { 0.820, 0.760, 0.600, 1.00 },
    textMuted  = { 0.600, 0.550, 0.450, 1.00 },
    amberText  = { 1.000, 0.820, 0.000, 1.00 },
  },
  buttons = {
    slate = {
      bg = { 0.450, 0.060, 0.040, 1 }, hoverBg = { 0.600, 0.100, 0.060, 1 },
      border = { 0.700, 0.550, 0.200, 1 }, hoverBorder = { 1.000, 0.820, 0.000, 1 },
      text = { 1.000, 0.820, 0.000, 1 },
      disabledBg = { 0.180, 0.060, 0.040, 0.85 }, disabledBorder = { 0.400, 0.320, 0.150, 0.8 },
      disabledText = { 0.600, 0.520, 0.350, 0.8 },
    },
    tabInactive = {
      bg = { 0.100, 0.070, 0.050, 1 }, hoverBg = { 0.300, 0.060, 0.040, 1 },
      border = { 0.400, 0.310, 0.130, 1 }, hoverBorder = { 0.700, 0.550, 0.200, 1 },
      text = { 0.900, 0.800, 0.550, 1 },
      disabledBg = { 0.100, 0.070, 0.050, 1 }, disabledBorder = { 0.400, 0.310, 0.130, 1 },
      disabledText = { 0.600, 0.520, 0.350, 1 },
    },
    filterActive = {
      bg = { 0.300, 0.060, 0.040, 1 }, hoverBg = { 0.450, 0.080, 0.050, 1 },
      border = { 1.000, 0.820, 0.000, 0.8 }, hoverBorder = { 1.000, 0.820, 0.000, 1 },
      text = { 1.000, 0.820, 0.000, 1 },
      disabledBg = { 0.300, 0.060, 0.040, 1 }, disabledBorder = { 1.000, 0.820, 0.000, 0.8 },
      disabledText = { 1.000, 0.820, 0.000, 1 },
    },
    dangerHover = {
      bg = { 0.080, 0.060, 0.045, 1 }, hoverBg = { 0.350, 0.050, 0.040, 1 },
      border = { 0.400, 0.310, 0.130, 1 }, hoverBorder = { 0.957, 0.247, 0.369, 0.8 },
      text = { 0.900, 0.800, 0.550, 1 },
      disabledBg = { 0.080, 0.060, 0.045, 1 }, disabledBorder = { 0.400, 0.310, 0.130, 1 },
      disabledText = { 0.600, 0.520, 0.350, 1 },
    },
  },
}
local LOOKS = { "modern", "blizzard" }
local activeLook = "modern"

local function copyInto(dst, src)
  for k, v in pairs(src) do
    if type(v) == "table" and type(dst[k]) == "table" then copyInto(dst[k], v) else dst[k] = v end
  end
end

-- called once at ADDON_LOADED, before the first frame is built
local function applyLook(look)
  if look ~= "blizzard" or activeLook == "blizzard" then return end
  copyInto(PALETTE, BLIZZARD_LOOK.palette)
  copyInto(BUTTON_THEMES, BLIZZARD_LOOK.buttons)
  activeLook = "blizzard"
end

-- Blizzard look: the game's dialog border around a window
local function addLookBorder(frame)
  if activeLook ~= "blizzard" or frame.awaLookBorder then return end
  local ok, border = pcall(CreateFrame, "Frame", nil, frame, "BackdropTemplate")
  if not ok or not border or not border.SetBackdrop then return end
  border:SetPoint("TOPLEFT", frame, "TOPLEFT", -6, 6)
  border:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 6, -6)
  border:SetFrameLevel(frame:GetFrameLevel() + 20)
  border:EnableMouse(false)
  border:SetBackdrop({
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
    edgeSize = 24,
  })
  frame.awaLookBorder = border
end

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
  settingsTab = "general",
  elapsedSeconds = 0,
  runStartedAt = nil,
  sessionCounts = {},
  activeTab = "live", -- "live", "sessions", "history", or "layerswap"
  liveFilter = "all", -- "all", "collected", "ore", "stone", "gem", "elemental", "herb"
  pendingSave = false,
  selectedSessionId = nil,
  editingSessionId = nil,
  activeHistoryId = nil,
  isCollapsed = false,
  lsResetArmedAt = nil,
  mergeMode = false,
  mergeSelected = {},
  expandedPlans = {},   -- v2.0.0: "session:<id>" / "history:<id>" -> smelting plan unfolded
}

local ui = {
  frame = nil,
  titleText = nil,
  slashTag = nil,
  collapseBtn = nil,
  miniBar = nil,
  miniTimerText = nil,
  miniCountText = nil,
  miniStatusText = nil,
  miniLsSep = nil,
  miniLsText = nil,
  miniSwapBtn = nil,
  miniItemsText = nil,
  miniStartBtn = nil,
  miniStopBtn = nil,
  timerBox = nil,
  timerText = nil,
  collectedText = nil,
  statusText = nil,
  startBtn = nil,
  stopBtn = nil,
  resetBtn = nil,
  lsStrip = nil,
  lsLayerText = nil,
  lsSwapsText = nil,
  lsTimerText = nil,
  lsSwapBtn = nil,
  liveTabBtn = nil,
  sessionsTabBtn = nil,
  historyTabBtn = nil,
  layerSwapTabBtn = nil,
  livePanel = nil,
  sessionsPanel = nil,
  historyPanel = nil,
  layerSwapPanel = nil,
  lsTabSwapsText = nil,
  lsTabTimerText = nil,
  lsTabStateText = nil,
  lsTabSwapBtn = nil,
  lsTabHostBtn = nil,
  lsTabGuildBtn = nil,
  lsTabOpenBtn = nil,
  lsTabResetBtn = nil,
  lsOptionRows = {},
  saveBar = nil,
  saveEditBox = nil,
  liveScroll = nil,
  liveScrollChild = nil,
  liveRows = {},
  sessionsScroll = nil,
  sessionsScrollChild = nil,
  sessionRows = {},
  sessionsTopBar = nil,
  sessionsTopLabel = nil,
  mergeToggleBtn = nil,
  mergeNameWrap = nil,
  mergeEditBox = nil,
  mergeConfirmBtn = nil,
  mergeCancelBtn = nil,
  historyScroll = nil,
  historyScrollChild = nil,
  historyRows = {},
  layerSwapScroll = nil,
  layerSwapScrollChild = nil,
  filterButtons = {},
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

-- Background opacity (Settings > Appearance). Applies to panel backgrounds only;
-- buttons, the note editor, the settings window and the reminder popup stay opaque.
local bgAlphaMul = 1
local styledFrames = setmetatable({}, { __mode = "k" })

local function setFrameBgColor(frame)
  local c = frame.awaBgColor
  if not c or not frame.bgTex then return end
  local a = c[4] or 1
  if not frame.isAwaButton and not frame.noOpacity then
    a = a * bgAlphaMul
  end
  frame.bgTex:SetColorTexture(c[1], c[2], c[3], a)
end

local function styleFlatFrame(frame, bgColor, borderColor, skipBorders)
  if not frame.bgTex then
    frame.bgTex = frame:CreateTexture(nil, "BACKGROUND")
    frame.bgTex:SetAllPoints()
  end
  frame.awaBgColor = bgColor
  if not frame.isAwaButton then
    styledFrames[frame] = true
  end
  setFrameBgColor(frame)

  if not skipBorders then
    if not frame.borderEdges then
      local top = frame:CreateTexture(nil, "BORDER")
      top:SetHeight(1)
      top:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
      top:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)

      local bottom = frame:CreateTexture(nil, "BORDER")
      bottom:SetHeight(1)
      bottom:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 0)
      bottom:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)

      local left = frame:CreateTexture(nil, "BORDER")
      left:SetWidth(1)
      left:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
      left:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 0)

      local right = frame:CreateTexture(nil, "BORDER")
      right:SetWidth(1)
      right:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
      right:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)

      frame.borderEdges = { top, bottom, left, right }
    end
    local br = borderColor or PALETTE.borderSub
    for _, edge in ipairs(frame.borderEdges) do
      edge:SetColorTexture(br[1], br[2], br[3], br[4] or 1)
    end
  end
end

local function createFlatFrame(frameType, name, parent, bgColor, borderColor, noOpacity)
  local f = CreateFrame(frameType, name, parent)
  f.noOpacity = noOpacity and true or nil
  styleFlatFrame(f, bgColor or PALETTE.bgCard, borderColor or PALETTE.borderSub, false)
  return f
end

local function applyBackgroundOpacity(percent)
  local p = tonumber(percent) or 100
  if p < 0 then p = 0 elseif p > 100 then p = 100 end
  bgAlphaMul = p / 100
  for frame in pairs(styledFrames) do
    setFrameBgColor(frame)
  end
end

local function shadeColor(c, factor)
  return { c[1] * factor, c[2] * factor, c[3] * factor, c[4] or 1 }
end

local function isButtonFeedbackOn()
  local db = AWASavedSessionsDB
  return not (type(db) == "table" and type(db.settings) == "table" and db.settings.buttonFeedback == false)
end

-- Shared visual state for every AWA button: normal / hover / pressed / disabled.
-- Pressed = slightly darker fill, brighter border, a thin inner shadow and a 1px content offset.
local function applyButtonVisuals(btn)
  local theme = BUTTON_THEMES[btn.variant or "slate"] or BUTTON_THEMES.slate
  local pressed = btn.isPressed and btn.isEnabledState and isButtonFeedbackOn()
  local dx, dy = 0, 0
  if pressed then dx, dy = 1, -1 end
  btn.label:ClearAllPoints()
  btn.label:SetPoint("CENTER", btn, "CENTER", dx, dy)
  if btn.icon then
    btn.icon:ClearAllPoints()
    btn.icon:SetPoint("CENTER", btn, "CENTER", dx, dy)
  end
  if btn.insetTop then
    if pressed then
      btn.insetTop:Show()
      btn.insetLeft:Show()
    else
      btn.insetTop:Hide()
      btn.insetLeft:Hide()
    end
  end
  if pressed then
    styleFlatFrame(btn, shadeColor(theme.hoverBg or theme.bg, 0.82), theme.hoverBorder or theme.border, false)
    btn.label:SetTextColor(theme.text[1], theme.text[2], theme.text[3], theme.text[4] or 1)
    btn.label:SetShadowOffset(0, 0)
    if btn.icon then btn.icon:SetVertexColor(0.85, 0.85, 0.85) end
    return
  end
  if btn.icon then
    if btn.isEnabledState then btn.icon:SetVertexColor(1, 1, 1) else btn.icon:SetVertexColor(0.5, 0.5, 0.5) end
  end
  if not btn.isEnabledState then
    styleFlatFrame(btn, theme.disabledBg, theme.disabledBorder, false)
    btn.label:SetTextColor(theme.disabledText[1], theme.disabledText[2], theme.disabledText[3], theme.disabledText[4] or 1)
    btn.label:SetShadowOffset(0, 0)
  elseif btn.isHovered then
    styleFlatFrame(btn, theme.hoverBg, theme.hoverBorder, false)
    btn.label:SetTextColor(theme.text[1], theme.text[2], theme.text[3], theme.text[4] or 1)
    if theme.noShadow then
      btn.label:SetShadowOffset(0, 0)
    else
      btn.label:SetShadowOffset(1, -1)
      btn.label:SetShadowColor(0, 0, 0, 0.65)
    end
  else
    styleFlatFrame(btn, theme.bg, theme.border, false)
    btn.label:SetTextColor(theme.text[1], theme.text[2], theme.text[3], theme.text[4] or 1)
    if theme.noShadow then
      btn.label:SetShadowOffset(0, 0)
    else
      btn.label:SetShadowOffset(1, -1)
      btn.label:SetShadowColor(0, 0, 0, 0.65)
    end
  end
end

local function createStyledButton(parent, width, height, text, variant)
  local btn = CreateFrame("Button", nil, parent)
  btn:SetSize(width, height)
  btn.isAwaButton = true
  btn.variant = variant or "slate"
  btn.isEnabledState = true
  btn.isHovered = false
  btn.isPressed = false

  -- thin inner shadow shown only while pressed (inset look)
  btn.insetTop = btn:CreateTexture(nil, "ARTWORK")
  btn.insetTop:SetColorTexture(0, 0, 0, 0.35)
  btn.insetTop:SetPoint("TOPLEFT", btn, "TOPLEFT", 1, -1)
  btn.insetTop:SetPoint("TOPRIGHT", btn, "TOPRIGHT", -1, -1)
  btn.insetTop:SetHeight(2)
  btn.insetTop:Hide()
  btn.insetLeft = btn:CreateTexture(nil, "ARTWORK")
  btn.insetLeft:SetColorTexture(0, 0, 0, 0.25)
  btn.insetLeft:SetPoint("TOPLEFT", btn, "TOPLEFT", 1, -1)
  btn.insetLeft:SetPoint("BOTTOMLEFT", btn, "BOTTOMLEFT", 1, 1)
  btn.insetLeft:SetWidth(1)
  btn.insetLeft:Hide()

  btn.label = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  if STANDARD_TEXT_FONT then
    btn.label:SetFont(STANDARD_TEXT_FONT, 11.5, "")
  end
  btn.label:SetPoint("CENTER", 0, 0)
  btn.label:SetText(text or "")

  function btn:SetLabel(newText)
    self.label:SetText(newText or "")
  end

  function btn:SetVariant(newVariant)
    self.variant = newVariant
    applyButtonVisuals(self)
  end

  function btn:SetActiveEnabled(enabled)
    self.isEnabledState = not not enabled
    if not self.isEnabledState then
      self.isHovered = false
      self.isPressed = false
    end
    self:SetEnabled(self.isEnabledState)
    applyButtonVisuals(self)
  end

  function btn:SetTooltip(textOrFn)
    self.tooltipText = textOrFn
  end

  btn:SetScript("OnEnter", function(self)
    if self.tooltipText and GameTooltip then
      local tip = type(self.tooltipText) == "function" and self.tooltipText() or self.tooltipText
      if tip and tip ~= "" then
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(tip, 1, 1, 1, 1, true)
        GameTooltip:Show()
      end
    end
    if not self.isEnabledState then return end
    self.isHovered = true
    applyButtonVisuals(self)
  end)

  btn:SetScript("OnLeave", function(self)
    if self.tooltipText and GameTooltip and GameTooltip:IsOwned(self) then
      GameTooltip:Hide()
    end
    self.isHovered = false
    self.isPressed = false
    applyButtonVisuals(self)
  end)

  btn:SetScript("OnMouseDown", function(self, mouseButton)
    if not self.isEnabledState or (mouseButton and mouseButton ~= "LeftButton") then return end
    self.isPressed = true
    applyButtonVisuals(self)
  end)

  btn:SetScript("OnMouseUp", function(self)
    if not self.isPressed then return end
    self.isPressed = false
    applyButtonVisuals(self)
  end)

  btn:SetScript("OnHide", function(self)
    self.isPressed = false
    self.isHovered = false
  end)

  applyButtonVisuals(btn)
  return btn
end

local function createDarkScrollFrame(parent, scrollName)
  local container = CreateFrame("Frame", nil, parent)

  local scroll = CreateFrame("ScrollFrame", scrollName, container)
  scroll:SetPoint("TOPLEFT", container, "TOPLEFT", 0, 0)
  scroll:SetPoint("BOTTOMRIGHT", container, "BOTTOMRIGHT", -12, 0)
  scroll:EnableMouseWheel(true)

  local child = CreateFrame("Frame", nil, scroll)
  child:SetSize(CONTENT_W, 1)
  followWidth(child)
  scroll:SetScrollChild(child)

  local track = createFlatFrame("Frame", nil, container, PALETTE.bgWell, PALETTE.borderSub)
  track:SetWidth(8)
  track:SetPoint("TOPRIGHT", container, "TOPRIGHT", 0, 0)
  track:SetPoint("BOTTOMRIGHT", container, "BOTTOMRIGHT", 0, 0)

  local slider = CreateFrame("Slider", nil, track)
  slider:SetAllPoints()
  slider:SetOrientation("VERTICAL")
  slider:SetMinMaxValues(0, 0)
  slider:SetValue(0)
  slider:SetValueStep(22)

  local thumb = slider:CreateTexture(nil, "OVERLAY")
  thumb:SetWidth(6)
  thumb:SetHeight(36)
  thumb:SetColorTexture(0.28, 0.34, 0.45, 0.9)
  slider:SetThumbTexture(thumb)

  local function updateScrollRange()
    local viewH = scroll:GetHeight() or 0
    local childH = child:GetHeight() or 0
    local maxScroll = math.max(0, childH - viewH)
    slider:SetMinMaxValues(0, maxScroll)
    if slider:GetValue() > maxScroll then
      slider:SetValue(maxScroll)
      scroll:SetVerticalScroll(maxScroll)
    end
    scroll:ClearAllPoints()
    scroll:SetPoint("TOPLEFT", container, "TOPLEFT", 0, 0)
    if maxScroll <= 0 then
      track:Hide()
      scroll:SetPoint("BOTTOMRIGHT", container, "BOTTOMRIGHT", 0, 0)
    else
      track:Show()
      scroll:SetPoint("BOTTOMRIGHT", container, "BOTTOMRIGHT", -12, 0)
    end
  end

  slider:SetScript("OnValueChanged", function(_, value)
    scroll:SetVerticalScroll(value)
  end)

  scroll:SetScript("OnMouseWheel", function(_, delta)
    local _, maxVal = slider:GetMinMaxValues()
    local nextVal = slider:GetValue() - (delta * 36)
    if nextVal < 0 then nextVal = 0 end
    if nextVal > maxVal then nextVal = maxVal end
    slider:SetValue(nextVal)
  end)

  scroll:SetScript("OnScrollRangeChanged", updateScrollRange)
  container.scroll = scroll
  container.child = child
  container.updateRange = updateScrollRange
  container.scrollToTop = function() slider:SetValue(0) end
  return container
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
  look = "modern",            -- v2.1.0: "modern" or "blizzard" (applied after /reload)
  sessionSort = "date",       -- v3.0.0: Saved Sessions order: "date" or "gph" (Gold/hour)
  windowW = MAIN_W,           -- v2.1.0: size of the resizable main window
  windowH = MAIN_H,
}
-- v2.0.0: AH & Smelting settings (defaults live in AWA_Pricing.lua)
if AWA.Pricing and AWA.Pricing.SETTINGS_DEFAULTS then
  for k, v in pairs(AWA.Pricing.SETTINGS_DEFAULTS) do SETTINGS_DEFAULTS[k] = v end
end
local DB_VERSION = 4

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
  db.dbVersion = DB_VERSION
end

local function ensureSavedDB()
  if type(AWASavedSessionsDB) ~= "table" then
    AWASavedSessionsDB = {}
  end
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

-- v2.1.0: size of the full window (the LayerSwap strip adds 52 px on top of the stored height)
local function getMainSize()
  local st = getSettings()
  local w = math.max(MAIN_W, math.min(MAX_W, tonumber(st.windowW) or MAIN_W))
  local h = math.max(MAIN_H, math.min(MAX_H, tonumber(st.windowH) or MAIN_H))
  return math.floor(w), math.floor(h)
end

-- v2.1.0: list rows and cards are as wide as the window allows
local function setContentWidth(w)
  local cw = math.floor(w) - 40
  if cw == CONTENT_W then return false end
  CONTENT_W = cw
  if AWA.UI then AWA.UI.CONTENT_W = cw end
  for _, f in ipairs(widthFollowers) do f[1]:SetWidth(cw + f[2]) end
  return true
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

local refreshUI

local refreshLayerSwapWidgets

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
    DEFAULT_CHAT_FRAME:AddMessage("|cff7fd4ffAWA|r: " .. tostring(msg))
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
    or (loaded and L["Layer unknown"] or L["LayerSwap not loaded"])
  if not loaded then
    ls.statusLine = L["Install/enable LayerSwap"]
  elseif ls.noSwaps then
    ls.statusLine = string.format(L["No swaps left in this zone - wait %s"], lsClock(ls.waitSeconds))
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
    ls.tooltip = L["SWAP from AWA is switched off because it tainted LayerSwap. Use LayerSwap's own button or key binding."]
  elseif ls.noSwaps then
    ls.tooltip = string.format(L["No swaps left in this zone - LayerSwap waits %s (the game allows %d an hour per zone)."],
      lsClock(ls.waitSeconds), LAYERSWAP_CAP)
  elseif ls.known and ls.used > 0 then
    ls.tooltip = string.format(L["%d of %d swaps used in this zone. Refresh in %s."],
      ls.used, LAYERSWAP_CAP, lsClock(ls.timerSeconds))
  else
    ls.tooltip = L["Swap layer through LayerSwap.\nRed = no swaps left right now."]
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
  if ui.frame and ui.frame:IsShown() then
    if changed and refreshUI then refreshUI() else refreshLayerSwapWidgets() end
  end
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
        say(L["AWA taints LayerSwap data, so LayerSwap may refuse to swap. AWA will not forward SWAP any more this session; use LayerSwap's own button / key binding."])
      end
      if refreshUI then refreshUI() end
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
    say(L["LayerSwap integration is turned off (AWA Settings > LayerSwap)."])
    return
  end
  if not isLayerSwapLoaded() then
    say(L["LayerSwap addon is not loaded. Enable LayerSwap to use SWAP."])
    if refreshUI then refreshUI() end
    return
  end
  if state.lsTaintBlocked then
    say(L["SWAP from AWA is switched off because it tainted LayerSwap. Use LayerSwap's own button or key binding."])
    return
  end
  local ls = getLayerSwapStatus()
  if ls.noSwaps then
    say(string.format(L["No swaps left in this zone - LayerSwap waits %s."], lsClock(ls.waitSeconds)))
    if refreshUI then refreshUI() end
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
  if refreshUI then refreshUI() end
end

-- Writes to LayerSwap's settings are opt-in: they run LayerSwap code from AWA's (insecure)
-- context, which can make LayerSwap's tamper check refuse swaps.
local function layerSwapWritesAllowed(silent)
  if getSettings().layerSwapWrites == true then return true end
  if not silent then
    say(L["Changing LayerSwap settings from AWA is off. Turn it on in AWA Settings > LayerSwap, or use /ls."])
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
  if refreshUI then refreshUI() end
end

local function askLayerSwapGuild()
  if not isLayerSwapLoaded() or state.lsTaintBlocked then return end
  if SlashCmdList and SlashCmdList["LAYERSWAP"] then
    SlashCmdList["LAYERSWAP"]("guild")
  end
  checkLayerSwapTaintLater()
  if refreshUI then refreshUI() end
end

local function openLayerSwapPanel()
  if not isLayerSwapLoaded() then return end
  if type(_G.LayerSwap_PanelKey) == "function" then
    _G.LayerSwap_PanelKey()
  elseif SlashCmdList and SlashCmdList["LAYERSWAP"] then
    SlashCmdList["LAYERSWAP"]("")
  end
  checkLayerSwapTaintLater()
  if refreshUI then refreshUI() end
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
  if refreshUI then refreshUI() end
end

local function stepLayerSwapOptionSlider(optionKey, delta, minV, maxV)
  if not layerSwapWritesAllowed() then return end
  local s = _G["LayerSwapOption" .. optionKey]
  if not s or not s.GetValue or not s.SetValue then return end
  local cur = tonumber(s.get and s.get() or s:GetValue()) or minV
  local nextV = math.max(minV, math.min(maxV, cur + delta))
  s:SetValue(nextV)
  checkLayerSwapTaintLater()
  if refreshUI then refreshUI() end
end

local function resetLayerSwapDefaults()
  if not layerSwapWritesAllowed() then return end
  local btn = _G.LayerSwapOptionsReset
  if not btn or not btn.Click then return end
  local now = GetTime()
  if not (state.lsResetArmedAt and (now - state.lsResetArmedAt) <= 5) then
    state.lsResetArmedAt = now
    if refreshUI then refreshUI() end
    return
  end
  state.lsResetArmedAt = nil
  btn:Click()
  if type(btn.armed) == "number" then
    btn:Click()
  end
  checkLayerSwapTaintLater()
  if refreshUI then refreshUI() end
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
  say(string.format(L["Swaps counted in this session: %d"], state.sessionSwaps or 0))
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
  if ui.reminderFrame then ui.reminderFrame:Hide() end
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
  if refreshUI then refreshUI() end
end

local function pauseSession()
  if state.isRunning and not state.isPaused then
    pollLayerSwapMoves()
    state.elapsedSeconds = getElapsedSeconds()
    state.isPaused = true
    state.runStartedAt = nil
    persistActiveRunState()
  end
  if refreshUI then refreshUI() end
end

local function resumeSession()
  if state.isRunning and state.isPaused then
    startSession()
    return
  end
  if refreshUI then refreshUI() end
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
  if refreshUI then refreshUI() end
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
  if refreshUI then refreshUI() end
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
  state.activeTab = "sessions"
  AWASavedSessionsDB.activeRun = nil
  if ui.saveEditBox then
    ui.saveEditBox:SetText("")
    ui.saveEditBox:ClearFocus()
  end
  if refreshUI then refreshUI() end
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
  if refreshUI then refreshUI() end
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
  if refreshUI then refreshUI() end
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
  if refreshUI then refreshUI() end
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
  if refreshUI then refreshUI() end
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
  if refreshUI then refreshUI() end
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
    trimmed = string.format(L["Merged Session (%d runs)"], mergedCount)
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
  if ui.mergeEditBox then
    ui.mergeEditBox:SetText("")
    ui.mergeEditBox:ClearFocus()
  end
  if refreshUI then refreshUI() end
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
  if refreshUI then refreshUI() end
end

local openNoteEditor -- defined with the note editor frame further below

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
  state.activeTab = "sessions"
  if ui.sessionsScroll and ui.sessionsScroll.scrollToTop then ui.sessionsScroll.scrollToTop() end
  say(string.format(L["Bags scanned: %d raw materials saved in Saved Sessions."], total))
  if refreshUI then refreshUI() end
  return nextId
end

local function formatRecordMeta(rec)
  if rec.kind == "bagscan" then
    return string.format(L["%d items"], rec.totalCollected or 0) .. "  |  " .. (rec.createdAt or "")
  end
  local parts = {
    string.format(L["Timer: %s"], formatDuration(rec.durationSeconds)),
    string.format(L["%d items"], rec.totalCollected or 0),
  }
  if isLayerSwapIntegrationOn() then
    local n = tonumber(rec.layerSwaps) or 0
    table.insert(parts, string.format(n == 1 and L["%d swap"] or L["%d swaps"], n))
  end
  table.insert(parts, rec.createdAt or "")
  local where = AWA.Location.summary(rec.places)
  if where then table.insert(parts, where) end
  return table.concat(parts, "  |  ")
end

local function applyNoteText(card, note)
  if type(note) == "string" and note ~= "" then
    card.noteText:SetText(string.format(L["Note: %s"], note))
    card.noteText:Show()
  else
    card.noteText:SetText("")
    card.noteText:Hide()
  end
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
  if copper == nil then return L["Need AH Scan"] end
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
    return L["No Mining skill found - all ores are valued raw. Set your skill under Settings > AH & Smelting."]
  elseif st == "unknown" then
    return L["Mining skill could not be read - all recipes are shown. Set it under Settings > AH & Smelting."]
  end
  return nil
end

local function valuationSummary(res)
  if not res or #res.rows == 0 then return nil end
  if res.noScan and not res.vendorUsed then
    return "|cfffbbf24" .. L["Need AH Scan"] .. "|r  " .. L["(open the Auction House and click Scan for AH Prices)"]
  end
  local allVendor = res.noScan
  local txt = string.format(L["Best value: %s  ·  raw: %s  ·  smelting: %s"],
    formatValue(res.totalBest, allVendor), formatValue(res.totalRaw, allVendor), formatSignedValue(res.uplift))
  if res.coal > 0 then
    txt = txt .. "  ·  " .. string.format(L["%d Coal"], res.coal)
  end
  if res.noScan then
    txt = txt .. "  " .. VENDOR_HEX .. L["(vendor prices only - scan the AH for real values)"] .. "|r"
  elseif res.vendorUsed and getSettings().vendorHighlight ~= false then
    txt = txt .. "  " .. VENDOR_HEX .. L["* = vendor price"] .. "|r"
  end
  if res.missing > 0 then
    txt = txt .. "  |cfffbbf24" .. string.format(L["%d without price"], res.missing) .. "|r"
  end
  return txt
end

local function planLines(res)
  local lines = {}
  if not res then return lines end
  for _, row in ipairs(res.rows) do
    local who
    if row.combo then
      who = string.format("%s + %s", displayNameForSaved("Copper Ore"), displayNameForSaved("Tin Ore"))
    else
      who = string.format("%dx %s", row.qty, displayNameForSaved(row.name))
    end
    local color = (row.action == "smelt") and "|cff34d399" or ((row.action == "need") and "|cfffbbf24" or "|cffe2e8f0")
    lines[#lines + 1] = string.format("%s%s|r: %s  =  %s", color, who, row.text, formatValue(row.best, row.vendor))
  end
  local note = skillNote(res)
  if note then lines[#lines + 1] = "|cff94a3b8" .. note .. "|r" end
  return lines
end

local function decorateCardValue(card, rec, kind, hideButtons)
  if not card.valueText then
    card.valueText = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    card.valueText:SetWidth(CONTENT_W - 24)
    card.valueText:SetJustifyH("LEFT")
    card.planText = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    card.planText:SetWidth(CONTENT_W - 24)
    card.planText:SetJustifyH("LEFT")
    card.planText:SetPoint("TOPLEFT", card.valueText, "BOTTOMLEFT", 0, -6)
    card.planBtn = createStyledButton(card, 64, 22, L["Plan"], "slate")
    card.planBtn:SetPoint("RIGHT", card.noteBtn, "LEFT", -4, 0)
    card.planBtn:SetTooltip(L["Show what to smelt and what to sell raw"])
    card.calcBtn = createStyledButton(card, 80, 22, L["Calculator"], "slate")
    card.calcBtn:SetPoint("RIGHT", card.planBtn, "LEFT", -4, 0)
    card.calcBtn:SetTooltip(L["Open this session in the Smelting Calculator"])
  end
  card.valueText:ClearAllPoints()
  local anchor = (card.noteText and card.noteText:IsShown()) and card.noteText or card.itemsText
  card.valueText:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -6)
  local res = getRecordValuation(rec)
  local summary = valuationSummary(res)
  if not summary then
    card.valueText:SetText("")
    card.valueText:Hide()
    card.planText:SetText("")
    card.planText:Hide()
    card.planBtn:Hide()
    card.calcBtn:Hide()
    return
  end
  local gph, gphVendor = getRecordGoldPerHour(rec)
  if gph then
    local gphText = string.format(L["Gold/hour: %s"], formatValue(gph, gphVendor))
    if card.isBestGph then
      gphText = gphText .. "  |cff34d399" .. L["(best Gold/hour)"] .. "|r"
    end
    summary = gphText .. "\n" .. summary
  elseif rec.kind ~= "bagscan" and (tonumber(rec.durationSeconds) or 0) < GPH_MIN_SECONDS and res and #res.rows > 0 then
    summary = L["Gold/hour: - (session shorter than 1 min)"] .. "\n" .. summary
  end
  card.valueText:SetText(summary)
  card.valueText:Show()
  local key = kind .. ":" .. tostring(rec.id)
  local expanded = state.expandedPlans[key] and true or false
  if expanded then
    card.planText:SetText(table.concat(planLines(res), "\n"))
    card.planText:Show()
  else
    card.planText:SetText("")
    card.planText:Hide()
  end
  card.planBtn:SetLabel(expanded and L["Hide plan"] or L["Plan"])
  card.planBtn:SetVariant(expanded and "amber" or "slate")
  card.planBtn:SetScript("OnClick", function()
    state.expandedPlans[key] = not expanded
    refreshUI()
  end)
  local rid = rec.id
  card.calcBtn:SetScript("OnClick", function()
    if AWA.Market and AWA.Market.selectSource then AWA.Market.selectSource(kind, rid) end
    state.activeTab = "calc"
    refreshUI()
  end)
  if hideButtons then
    card.planBtn:Hide()
    card.calcBtn:Hide()
  else
    card.planBtn:Show()
    card.calcBtn:Show()
  end
end

-- v2.1.0: card texts follow the window width
local function fitCardWidths(card)
  if card.header then card.header:SetWidth(CONTENT_W - 360) end
  if card.meta then
    card.meta:SetWidth(CONTENT_W - 24)
    card.meta:SetWordWrap(false)
  end
  if card.itemsText then card.itemsText:SetWidth(CONTENT_W - 24) end
  if card.noteText then card.noteText:SetWidth(CONTENT_W - 24) end
  if card.valueText then card.valueText:SetWidth(CONTENT_W - 24) end
  if card.planText then card.planText:SetWidth(CONTENT_W - 24) end
end

local function computeCardHeight(card)
  fitCardWidths(card)
  local textHeight = card.itemsText:GetStringHeight() or 14
  local h = 56 + textHeight + 12
  if card.noteText and card.noteText:IsShown() then
    h = h + 6 + (card.noteText:GetStringHeight() or 12)
  end
  if card.valueText and card.valueText:IsShown() then
    h = h + 6 + (card.valueText:GetStringHeight() or 12)
  end
  if card.planText and card.planText:IsShown() then
    h = h + 6 + (card.planText:GetStringHeight() or 12)
  end
  return math.max(68, h)
end

local function setShown(region, shown)
  if not region then return end
  if shown then region:Show() else region:Hide() end
end

local function renderLiveList()
  if not ui.liveScrollChild then return end

  for _, row in ipairs(ui.liveRows) do
    row:Hide()
  end

  -- Reflow filter buttons: categories of untracked professions are hidden
  if ui.filterOrder then
    local prevBtn = nil
    for _, entry in ipairs(ui.filterOrder) do
      local visible = (entry.skill == nil) or isSkillTracked(entry.skill)
      if visible then
        entry.btn:ClearAllPoints()
        if prevBtn then
          entry.btn:SetPoint("LEFT", prevBtn, "RIGHT", 4, 0)
        else
          entry.btn:SetPoint("TOPLEFT", ui.livePanel, "TOPLEFT", 0, 0)
        end
        entry.btn:Show()
        prevBtn = entry.btn
      else
        entry.btn:Hide()
        if state.liveFilter == entry.id then
          state.liveFilter = "all"
        end
      end
    end
  end

  for fid, btn in pairs(ui.filterButtons) do
    btn:SetVariant(state.liveFilter == fid and "filterActive" or "tabInactive")
  end

  local bagCountsByName = scanBagCountsByName()
  local visibleItems = {}
  for _, item in ipairs(AWA.ITEMS) do
    local collected = state.sessionCounts[item.name] or 0
    local matches
    if not isItemTracked(item) then
      matches = false
    else
    if state.liveFilter == "all" then
      matches = true
    elseif state.liveFilter == "collected" then
      matches = collected > 0
    else
      matches = (item.category == state.liveFilter)
    end
    end
    if matches then
      table.insert(visibleItems, item)
    end
  end

  table.sort(visibleItems, function(a, b)
    local ca = state.sessionCounts[a.name] or 0
    local cb = state.sessionCounts[b.name] or 0
    if (ca > 0) ~= (cb > 0) then
      return ca > 0
    end
    return a.order < b.order
  end)

  local rowHeight = 24
  local priceOpts = { ahCut = getSettings().ahCut ~= false }
  for i, item in ipairs(visibleItems) do
    local row = ui.liveRows[i]
    if not row then
      row = CreateFrame("Frame", nil, ui.liveScrollChild)
      row:SetSize(CONTENT_W, rowHeight)

      row.bg = row:CreateTexture(nil, "BACKGROUND")
      row.bg:SetAllPoints()

      row.sep = row:CreateTexture(nil, "BORDER")
      row.sep:SetHeight(1)
      row.sep:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 0)
      row.sep:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 0, 0)
      row.sep:SetColorTexture(0.118, 0.161, 0.231, 0.65)

      row.catText = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
      row.catText:SetPoint("LEFT", row, "LEFT", 8, 0)
      row.catText:SetWidth(68)
      row.catText:SetJustifyH("LEFT")

      row.nameText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
      row.nameText:SetPoint("LEFT", row.catText, "RIGHT", 6, 0)
      row.nameText:SetWidth(195)
      row.nameText:SetJustifyH("LEFT")

      row.sessionText = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
      row.sessionText:SetPoint("RIGHT", row, "RIGHT", -76, 0)
      row.sessionText:SetWidth(60)
      row.sessionText:SetJustifyH("RIGHT")

      row.bagText = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
      row.bagText:SetPoint("RIGHT", row, "RIGHT", -8, 0)
      row.bagText:SetWidth(60)
      row.bagText:SetJustifyH("RIGHT")

      -- v2.0.0: unit price (last AH scan, else vendor price marked with *)
      row.priceText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
      row.priceText:SetPoint("RIGHT", row, "RIGHT", -150, 0)
      row.priceText:SetWidth(120)
      row.priceText:SetJustifyH("RIGHT")

      ui.liveRows[i] = row
    end

    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", ui.liveScrollChild, "TOPLEFT", 0, -((i - 1) * rowHeight))
    row:Show()

    local collected = state.sessionCounts[item.name] or 0
    local inBags = getBagCount(item, bagCountsByName)
    local catMeta = AWA.CATEGORY_META[item.category]

    if collected > 0 then
      row.bg:SetColorTexture(PALETTE.bgRowHit[1], PALETTE.bgRowHit[2], PALETTE.bgRowHit[3], PALETTE.bgRowHit[4])
      row.nameText:SetTextColor(0.97, 0.98, 0.99)
      row.sessionText:SetTextColor(PALETTE.emeraldTxt[1], PALETTE.emeraldTxt[2], PALETTE.emeraldTxt[3])
    else
      if i % 2 == 0 then
        row.bg:SetColorTexture(PALETTE.bgRowEven[1], PALETTE.bgRowEven[2], PALETTE.bgRowEven[3], PALETTE.bgRowEven[4])
      else
        row.bg:SetColorTexture(PALETTE.bgRowOdd[1], PALETTE.bgRowOdd[2], PALETTE.bgRowOdd[3], PALETTE.bgRowOdd[4])
      end
      row.nameText:SetTextColor(0.80, 0.84, 0.90)
      row.sessionText:SetTextColor(PALETTE.textMuted[1], PALETTE.textMuted[2], PALETTE.textMuted[3])
    end

    if catMeta then
      row.catText:SetText(string.upper(catMeta.label))
      row.catText:SetTextColor(catMeta.r, catMeta.g, catMeta.b)
    end
    row.nameText:SetText(getItemDisplayName(item))
    row.sessionText:SetText(collected > 0 and ("+" .. tostring(collected)) or "0")
    row.bagText:SetText(string.format(L["%d bag"], inBags))
    if row.priceText and AWA.Pricing then
      local unit, src = AWA.Pricing.unitSell(item.name, priceOpts)
      row.priceText:SetText(unit and formatValue(unit, src == "vendor") or "")
    end
    row.bagText:SetTextColor(PALETTE.textMuted[1], PALETTE.textMuted[2], PALETTE.textMuted[3])
  end

  local totalHeight = math.max(1, #visibleItems * rowHeight)
  ui.liveScrollChild:SetHeight(totalHeight)
  if ui.liveScroll and ui.liveScroll.updateRange then
    ui.liveScroll.updateRange()
  end
end

local function renderSavedSessions()
  if not ui.sessionsScrollChild then return end
  ensureSavedDB()

  for _, row in ipairs(ui.sessionRows) do
    row:Hide()
  end

  local sessions = AWASavedSessionsDB.sessions
  local yOffset = 0

  if AWA.countMergeable() < 2 and state.mergeMode then
    state.mergeMode = false
    state.mergeSelected = {}
  end

  if ui.sessionsTopBar and ui.sessionsScroll then
    local pickedCount = countMergeSelected()
    if state.mergeMode then
      ui.sessionsTopBar:SetHeight(64)
      styleFlatFrame(ui.sessionsTopBar, PALETTE.bgSaveBar, PALETTE.borderAmb, false)
      ui.sessionsTopLabel:SetText(string.format(L["Pick 2+ sessions to merge (%d selected)"], pickedCount))
      ui.sessionsTopLabel:SetTextColor(PALETTE.amberText[1], PALETTE.amberText[2], PALETTE.amberText[3])
      ui.mergeToggleBtn:Hide()
      ui.mergeNameWrap:Show()
      ui.mergeConfirmBtn:Show()
      ui.mergeConfirmBtn:SetLabel(string.format(L["Merge (%d)"], pickedCount))
      ui.mergeConfirmBtn:SetActiveEnabled(pickedCount >= 2)
      ui.mergeCancelBtn:Show()
      ui.sessionsScroll:ClearAllPoints()
      ui.sessionsScroll:SetPoint("TOPLEFT", ui.sessionsTopBar, "BOTTOMLEFT", 0, -6)
      ui.sessionsScroll:SetPoint("BOTTOMRIGHT", ui.sessionsPanel, "BOTTOMRIGHT", 0, 0)
    else
      ui.sessionsTopBar:SetHeight(32)
      styleFlatFrame(ui.sessionsTopBar, PALETTE.bgWell, PALETTE.borderSub, false)
      ui.sessionsTopLabel:SetText(string.format(#sessions == 1 and L["%d saved session"] or L["%d saved sessions"], #sessions))
      ui.sessionsTopLabel:SetTextColor(PALETTE.textSec[1], PALETTE.textSec[2], PALETTE.textSec[3])
      ui.mergeToggleBtn:Show()
      ui.mergeToggleBtn:SetActiveEnabled(AWA.countMergeable() >= 2)
      ui.mergeNameWrap:Hide()
      ui.mergeConfirmBtn:Hide()
      ui.mergeCancelBtn:Hide()
      ui.sessionsScroll:ClearAllPoints()
      ui.sessionsScroll:SetPoint("TOPLEFT", ui.sessionsTopBar, "BOTTOMLEFT", 0, -6)
      ui.sessionsScroll:SetPoint("BOTTOMRIGHT", ui.sessionsPanel, "BOTTOMRIGHT", 0, 0)
    end
  end

  if #sessions == 0 then
    local emptyRow = ui.sessionRows[1]
    if not emptyRow or not emptyRow.title then
      emptyRow = createFlatFrame("Frame", nil, ui.sessionsScrollChild, PALETTE.bgWell, PALETTE.borderSub)
      emptyRow:SetSize(CONTENT_W, 68)
      emptyRow.title = emptyRow:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
      emptyRow.title:SetPoint("CENTER")
      emptyRow.title:SetTextColor(PALETTE.textSec[1], PALETTE.textSec[2], PALETTE.textSec[3])
      ui.sessionRows[1] = emptyRow
    end
    emptyRow:ClearAllPoints()
    emptyRow:SetPoint("TOPLEFT", ui.sessionsScrollChild, "TOPLEFT", 0, -4)
    emptyRow.title:SetText(L["No saved sessions yet. Click Start, gather, then Stop & Save."])
    emptyRow:Show()
    ui.sessionsScrollChild:SetHeight(80)
    if ui.sessionsScroll and ui.sessionsScroll.updateRange then
      ui.sessionsScroll.updateRange()
    end
    return
  end

  -- v3.0.0: find the session with the best Gold/hour and optionally sort by it
  local bestSid, bestGph = nil, nil
  local gphOf = {}
  for _, sess in ipairs(sessions) do
    local g = getRecordGoldPerHour(sess)
    gphOf[sess] = g
    if g and g > 0 and (bestGph == nil or g > bestGph) then bestSid, bestGph = sess.id, g end
  end
  if #sessions < 2 then bestSid = nil end
  local ordered = {}
  for i, sess in ipairs(sessions) do ordered[i] = sess end
  if getSettings().sessionSort == "gph" then
    local pos = {}
    for i, sess in ipairs(sessions) do pos[sess] = i end
    table.sort(ordered, function(a, b)
      local ga, gb = gphOf[a] or -1, gphOf[b] or -1
      if ga ~= gb then return ga > gb end
      return pos[a] < pos[b]
    end)
  end
  if ui.sessionSortBtn then
    local byGph = getSettings().sessionSort == "gph"
    ui.sessionSortBtn:SetLabel(byGph and L["Sort: Gold/hour"] or L["Sort: Newest"])
    ui.sessionSortBtn:SetVariant(byGph and "emerald" or "slate")
    ui.sessionSortBtn:SetActiveEnabled(#sessions >= 2)
    if state.mergeMode then ui.sessionSortBtn:Hide() else ui.sessionSortBtn:Show() end
  end

  for idx, sess in ipairs(ordered) do
    local card = ui.sessionRows[idx]
    if not card or not card.header then
      card = createFlatFrame("Frame", nil, ui.sessionsScrollChild, PALETTE.bgWell, PALETTE.borderSub)
      card.header = card:CreateFontString(nil, "OVERLAY", "GameFontNormal")
      card.header:SetPoint("TOPLEFT", card, "TOPLEFT", 12, -10)
      card.header:SetWidth(CONTENT_W - 360)
      card.header:SetWordWrap(false)
      card.header:SetJustifyH("LEFT")

      card.editWrap = createFlatFrame("Frame", nil, card, PALETTE.bgApp, PALETTE.borderAmb)
      card.editWrap:SetSize(270, 22)
      card.editWrap:SetPoint("TOPLEFT", card, "TOPLEFT", 10, -8)
      card.editWrap:Hide()

      card.editBox = CreateFrame("EditBox", nil, card.editWrap)
      card.editBox:SetAllPoints()
      card.editBox:SetFontObject("ChatFontNormal")
      card.editBox:SetTextColor(PALETTE.textPri[1], PALETTE.textPri[2], PALETTE.textPri[3])
      card.editBox:SetTextInsets(6, 6, 0, 0)
      card.editBox:SetAutoFocus(false)

      card.saveEditBtn = createStyledButton(card, 48, 22, L["Save"], "emerald")
      card.saveEditBtn:SetPoint("LEFT", card.editWrap, "RIGHT", 6, 0)
      card.saveEditBtn:Hide()

      card.cancelEditBtn = createStyledButton(card, 56, 22, L["Cancel"], "slate")
      card.cancelEditBtn:SetPoint("LEFT", card.saveEditBtn, "RIGHT", 4, 0)
      card.cancelEditBtn:Hide()

      card.meta = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
      card.meta:SetPoint("TOPLEFT", card, "TOPLEFT", 12, -32)
      card.meta:SetJustifyH("LEFT")

      card.itemsText = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
      card.itemsText:SetPoint("TOPLEFT", card.meta, "BOTTOMLEFT", 0, -8)
      card.itemsText:SetWidth(CONTENT_W - 24)
      card.itemsText:SetJustifyH("LEFT")

      card.delBtn = createStyledButton(card, 54, 22, L["Delete"], "dangerHover")
      card.delBtn:SetPoint("TOPRIGHT", card, "TOPRIGHT", -10, -8)

      card.editBtn = createStyledButton(card, 48, 22, L["Edit"], "slate")
      card.editBtn:SetPoint("RIGHT", card.delBtn, "LEFT", -4, 0)

      card.noteBtn = createStyledButton(card, 48, 22, L["Note"], "slate")
      card.noteBtn:SetPoint("RIGHT", card.editBtn, "LEFT", -4, 0)

      card.noteText = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
      card.noteText:SetPoint("TOPLEFT", card.itemsText, "BOTTOMLEFT", 0, -6)
      card.noteText:SetWidth(CONTENT_W - 24)
      card.noteText:SetJustifyH("LEFT")
      card.noteText:SetTextColor(PALETTE.amberText[1], PALETTE.amberText[2], PALETTE.amberText[3])

      card.pickBtn = createStyledButton(card, 74, 22, L["Select"], "slate")
      card.pickBtn:SetPoint("TOPRIGHT", card, "TOPRIGHT", -10, -8)
      card.pickBtn:Hide()

      ui.sessionRows[idx] = card
    end

    local lines = {}
    if sess.items and #sess.items > 0 then
      for _, entry in ipairs(sess.items) do
        table.insert(lines, string.format("|cff34d399%dx|r %s", entry.count, displayNameForSaved(entry.name)))
      end
    else
      table.insert(lines, L["No items collected"])
    end
    local itemsSummary = table.concat(lines, "   ")

    local displayName = sess.name or string.format(L["Session #%d"], sess.id)
    local sid = sess.id
    local isEditing = (not state.mergeMode) and (state.editingSessionId == sid)
    local isPicked = state.mergeMode and (state.mergeSelected[sid] == true)

    card.header:SetText(displayName)
    card.header:SetTextColor(PALETTE.amberText[1], PALETTE.amberText[2], PALETTE.amberText[3])
    card.meta:SetText(formatRecordMeta(sess))
    card.meta:SetTextColor(PALETTE.textSec[1], PALETTE.textSec[2], PALETTE.textSec[3])
    card.itemsText:SetText(itemsSummary)
    card.itemsText:SetTextColor(PALETTE.textPri[1], PALETTE.textPri[2], PALETTE.textPri[3])

    card.isBestGph = (bestSid ~= nil and sid == bestSid)
    if isPicked then
      styleFlatFrame(card, PALETTE.bgRowHit, PALETTE.borderAmb, false)
    elseif card.isBestGph then
      styleFlatFrame(card, PALETTE.bgWell, PALETTE.borderEm, false)
    else
      styleFlatFrame(card, PALETTE.bgWell, PALETTE.borderSub, false)
    end

    applyNoteText(card, sess.note)
    decorateCardValue(card, sess, "session", state.mergeMode or isEditing)
    card.isBestGph = nil
    card.noteBtn:SetLabel((sess.note and sess.note ~= "") and L["Note*"] or L["Note"])
    card.noteBtn:SetScript("OnClick", function()
      openNoteEditor("session", sid, displayName)
    end)

    if state.mergeMode then
      card.editWrap:Hide()
      card.saveEditBtn:Hide()
      card.cancelEditBtn:Hide()
      card.editBtn:Hide()
      card.noteBtn:Hide()
      card.delBtn:Hide()
      card.header:Show()
      setShown(card.pickBtn, sess.kind ~= "bagscan")
      card.pickBtn:SetLabel(isPicked and L["Picked"] or L["Select"])
      card.pickBtn:SetVariant(isPicked and "emerald" or "slate")
      card.pickBtn:SetScript("OnClick", function()
        toggleMergeSelection(sid)
      end)
    elseif isEditing then
      card.pickBtn:Hide()
      card.header:Hide()
      card.editBtn:Hide()
      card.noteBtn:Hide()
      card.delBtn:Hide()
      card.editWrap:Show()
      card.saveEditBtn:Show()
      card.cancelEditBtn:Show()
      card.editBox:SetText(displayName)
      card.editBox:SetScript("OnEnterPressed", function(self)
        renameSavedSession(sid, self:GetText())
      end)
      card.editBox:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
        state.editingSessionId = nil
        refreshUI()
      end)
      card.saveEditBtn:SetScript("OnClick", function()
        renameSavedSession(sid, card.editBox:GetText())
      end)
      card.cancelEditBtn:SetScript("OnClick", function()
        card.editBox:ClearFocus()
        state.editingSessionId = nil
        refreshUI()
      end)
      card.editBox:SetFocus()
      card.editBox:HighlightText()
    else
      card.pickBtn:Hide()
      card.editWrap:Hide()
      card.saveEditBtn:Hide()
      card.cancelEditBtn:Hide()
      card.header:Show()
      card.editBtn:Show()
      card.noteBtn:Show()
      card.delBtn:Show()
      card.editBtn:SetScript("OnClick", function()
        state.editingSessionId = sid
        refreshUI()
      end)
    end

    local cardHeight = computeCardHeight(card)
    card:SetSize(CONTENT_W, cardHeight)
    card:ClearAllPoints()
    card:SetPoint("TOPLEFT", ui.sessionsScrollChild, "TOPLEFT", 0, -yOffset)

    card.delBtn:SetScript("OnClick", function()
      deleteSavedSession(sid)
    end)

    card:Show()
    yOffset = yOffset + cardHeight + 8
  end

  ui.sessionsScrollChild:SetHeight(math.max(1, yOffset))
  if ui.sessionsScroll and ui.sessionsScroll.updateRange then
    ui.sessionsScroll.updateRange()
  end
end

local function renderHistorySessions()
  if not ui.historyScrollChild then return end
  ensureSavedDB()

  for _, row in ipairs(ui.historyRows) do
    row:Hide()
  end

  local history = AWASavedSessionsDB.history
  local yOffset = 0

  if #history == 0 then
    local emptyRow = ui.historyRows[1]
    if not emptyRow or not emptyRow.title then
      emptyRow = createFlatFrame("Frame", nil, ui.historyScrollChild, PALETTE.bgWell, PALETTE.borderSub)
      emptyRow:SetSize(CONTENT_W, 72)
      emptyRow.title = emptyRow:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
      emptyRow.title:SetPoint("CENTER")
      emptyRow.title:SetWidth(CONTENT_W - 28)
      emptyRow.title:SetJustifyH("CENTER")
      emptyRow.title:SetTextColor(PALETTE.textSec[1], PALETTE.textSec[2], PALETTE.textSec[3])
      ui.historyRows[1] = emptyRow
    end
    emptyRow:ClearAllPoints()
    emptyRow:SetPoint("TOPLEFT", ui.historyScrollChild, "TOPLEFT", 0, -4)
    emptyRow.title:SetText(L["No session history yet (max 50). Runs auto-save here on Stop or Reset."])
    emptyRow:Show()
    ui.historyScrollChild:SetHeight(84)
    if ui.historyScroll and ui.historyScroll.updateRange then
      ui.historyScroll.updateRange()
    end
    return
  end

  for idx, hist in ipairs(history) do
    local card = ui.historyRows[idx]
    if not card or not card.header then
      card = createFlatFrame("Frame", nil, ui.historyScrollChild, PALETTE.bgWell, PALETTE.borderSub)
      card.header = card:CreateFontString(nil, "OVERLAY", "GameFontNormal")
      card.header:SetPoint("TOPLEFT", card, "TOPLEFT", 12, -10)
      card.header:SetWidth(CONTENT_W - 360)
      card.header:SetWordWrap(false)
      card.header:SetJustifyH("LEFT")

      card.meta = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
      card.meta:SetPoint("TOPLEFT", card, "TOPLEFT", 12, -32)
      card.meta:SetJustifyH("LEFT")

      card.itemsText = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
      card.itemsText:SetPoint("TOPLEFT", card.meta, "BOTTOMLEFT", 0, -8)
      card.itemsText:SetWidth(CONTENT_W - 24)
      card.itemsText:SetJustifyH("LEFT")

      card.delBtn = createStyledButton(card, 54, 22, L["Delete"], "dangerHover")
      card.delBtn:SetPoint("TOPRIGHT", card, "TOPRIGHT", -10, -8)

      card.archiveBtn = createStyledButton(card, 64, 22, L["Save"], "emerald")
      card.archiveBtn:SetPoint("RIGHT", card.delBtn, "LEFT", -4, 0)

      card.noteBtn = createStyledButton(card, 48, 22, L["Note"], "slate")
      card.noteBtn:SetPoint("RIGHT", card.archiveBtn, "LEFT", -4, 0)

      card.noteText = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
      card.noteText:SetPoint("TOPLEFT", card.itemsText, "BOTTOMLEFT", 0, -6)
      card.noteText:SetWidth(CONTENT_W - 24)
      card.noteText:SetJustifyH("LEFT")
      card.noteText:SetTextColor(PALETTE.amberText[1], PALETTE.amberText[2], PALETTE.amberText[3])

      ui.historyRows[idx] = card
    end

    local lines = {}
    if hist.items and #hist.items > 0 then
      for _, entry in ipairs(hist.items) do
        table.insert(lines, string.format("|cff34d399%dx|r %s", entry.count, displayNameForSaved(entry.name)))
      end
    else
      table.insert(lines, L["No items collected"])
    end
    local itemsSummary = table.concat(lines, "   ")

    local displayName = hist.name or string.format(L["Gathering Run #%d"], hist.id)
    local hid = hist.id
    local archived = isHistoryArchived(hid)

    card.header:SetText(displayName)
    card.header:SetTextColor(PALETTE.textPri[1], PALETTE.textPri[2], PALETTE.textPri[3])
    card.meta:SetText(formatRecordMeta(hist))
    card.meta:SetTextColor(PALETTE.textSec[1], PALETTE.textSec[2], PALETTE.textSec[3])
    card.itemsText:SetText(itemsSummary)
    card.itemsText:SetTextColor(PALETTE.textPri[1], PALETTE.textPri[2], PALETTE.textPri[3])

    if archived then
      card.archiveBtn:SetLabel(L["Saved"])
      card.archiveBtn:SetVariant("slate")
      card.archiveBtn:SetActiveEnabled(false)
    else
      card.archiveBtn:SetLabel(L["Save"])
      card.archiveBtn:SetVariant("emerald")
      card.archiveBtn:SetActiveEnabled(true)
      card.archiveBtn:SetScript("OnClick", function()
        archiveHistorySession(hid)
      end)
    end

    card.delBtn:SetScript("OnClick", function()
      deleteHistorySession(hid)
    end)

    applyNoteText(card, hist.note)
    decorateCardValue(card, hist, "history", false)
    card.noteBtn:SetLabel((hist.note and hist.note ~= "") and L["Note*"] or L["Note"])
    card.noteBtn:SetScript("OnClick", function()
      openNoteEditor("history", hid, displayName)
    end)

    local cardHeight = computeCardHeight(card)
    card:SetSize(CONTENT_W, cardHeight)
    card:ClearAllPoints()
    card:SetPoint("TOPLEFT", ui.historyScrollChild, "TOPLEFT", 0, -yOffset)

    card:Show()
    yOffset = yOffset + cardHeight + 8
  end

  ui.historyScrollChild:SetHeight(math.max(1, yOffset))
  if ui.historyScroll and ui.historyScroll.updateRange then
    ui.historyScroll.updateRange()
  end
end

-- Swap button look. The state (text, colour, enabled) is computed in getLayerSwapStatus():
-- red ("danger") + disabled "Wait m:ss" when LayerSwap has no swap left right now.
local function applySwapButtonState(btn, ls)
  if not btn then return end
  btn:SetLabel(ls.swapBtnText)
  btn:SetVariant(ls.swapVariant)
  btn:SetActiveEnabled(ls.swapEnabled)
end

local function lsCountColor(ls)
  if not ls.loaded or not ls.capApplies then return PALETTE.textMuted end
  if ls.swapsLeft <= 0 then return { 0.957, 0.247, 0.369 } end
  if ls.swapsLeft <= LAYERSWAP_WARN_LEFT then return PALETTE.amberText end
  return PALETTE.emeraldTxt
end

refreshLayerSwapWidgets = function()
  if not ui.frame then return end
  if not isLayerSwapIntegrationOn() then return end
  local ls = getLayerSwapStatus()
  local sessionSwaps = state.sessionSwaps or 0

  if ui.miniLsText then
    local sessionPart = string.format(L["Session: %d"], sessionSwaps)
    if not ls.loaded then
      ui.miniLsText:SetText(string.format(L["LayerSwap: Not Installed  ·  %s"], sessionPart))
      ui.miniLsText:SetTextColor(PALETTE.textMuted[1], PALETTE.textMuted[2], PALETTE.textMuted[3])
    elseif not ls.capApplies then
      ui.miniLsText:SetText(string.format(L["Swaps: no hourly limit  ·  %s"], sessionPart))
      ui.miniLsText:SetTextColor(PALETTE.textSec[1], PALETTE.textSec[2], PALETTE.textSec[3])
    else
      local timerPart = ls.timerSeconds > 0 and ls.timerText or L["Ready"]
      ui.miniLsText:SetText(string.format(L["Swaps: %d/%d left  ·  %s  ·  %s"], ls.swapsLeft, ls.cap, timerPart, sessionPart))
      local c = lsCountColor(ls)
      if c == PALETTE.emeraldTxt then c = PALETTE.textSec end
      ui.miniLsText:SetTextColor(c[1], c[2], c[3])
    end
  end

  applySwapButtonState(ui.miniSwapBtn, ls)
  applySwapButtonState(ui.barSwapBtn, ls)

  if ui.lsSessionSwapsText then
    ui.lsSessionSwapsText:SetText(tostring(sessionSwaps))
    if sessionSwaps > 0 then
      ui.lsSessionSwapsText:SetTextColor(PALETTE.emeraldTxt[1], PALETTE.emeraldTxt[2], PALETTE.emeraldTxt[3])
    else
      ui.lsSessionSwapsText:SetTextColor(PALETTE.textSec[1], PALETTE.textSec[2], PALETTE.textSec[3])
    end
  end

  if ui.lsLayerText then
    ui.lsLayerText:SetText(ls.layerText)
    ui.lsLayerText:SetTextColor(ls.loaded and PALETTE.textPri[1] or PALETTE.textMuted[1], ls.loaded and PALETTE.textPri[2] or PALETTE.textMuted[2], ls.loaded and PALETTE.textPri[3] or PALETTE.textMuted[3])
  end
  if ui.lsSwapsText then
    if not ls.loaded then
      ui.lsSwapsText:SetText("--/--")
    elseif not ls.capApplies then
      ui.lsSwapsText:SetText(L["no limit"])
    else
      ui.lsSwapsText:SetText(string.format(L["%d/%d left"], ls.swapsLeft, ls.cap))
    end
    local c = lsCountColor(ls)
    ui.lsSwapsText:SetTextColor(c[1], c[2], c[3])
  end
  if ui.lsTimerText then
    ui.lsTimerText:SetText(ls.loaded and ls.timerText or "--:--")
    if ls.timerSeconds > 0 then
      ui.lsTimerText:SetTextColor(PALETTE.amberText[1], PALETTE.amberText[2], PALETTE.amberText[3])
    elseif ls.loaded then
      ui.lsTimerText:SetTextColor(PALETTE.emeraldTxt[1], PALETTE.emeraldTxt[2], PALETTE.emeraldTxt[3])
    else
      ui.lsTimerText:SetTextColor(PALETTE.textMuted[1], PALETTE.textMuted[2], PALETTE.textMuted[3])
    end
  end
  applySwapButtonState(ui.lsSwapBtn, ls)

  if ui.layerSwapPanel and ui.layerSwapPanel:IsShown() then
    if ui.lsTabSwapsText then
      if not ls.loaded then
        ui.lsTabSwapsText:SetText(L["Not Loaded"])
      elseif not ls.capApplies then
        ui.lsTabSwapsText:SetText(L["no limit"])
      else
        ui.lsTabSwapsText:SetText(string.format(L["%d / %d left"], ls.swapsLeft, ls.cap))
      end
    end
    if ui.lsTabTimerText then
      local timerLine = "--:--"
      if ls.loaded and ls.noSwaps then
        timerLine = string.format(L["Wait %s"], ls.timerText)
      elseif ls.loaded and ls.timerSeconds > 0 then
        timerLine = string.format(L["%s until refresh"], ls.timerText)
      elseif ls.loaded then
        timerLine = L["Ready (60m window clear)"]
      end
      ui.lsTabTimerText:SetText(timerLine)
    end
    if ui.lsTabStateText then
      ui.lsTabStateText:SetText(string.format("%s  ·  %s", ls.layerText, ls.statusLine))
    end
    applySwapButtonState(ui.lsTabSwapBtn, ls)
    local writesOn = ls.loaded and layerSwapWritesAllowed(true) and not state.lsTaintBlocked
    if ui.lsTabHostBtn then
      ui.lsTabHostBtn:SetLabel(ls.hosting and L["Host: ON"] or L["Host: OFF"])
      ui.lsTabHostBtn:SetVariant(ls.hosting and "emerald" or "slate")
      ui.lsTabHostBtn:SetActiveEnabled(writesOn)
    end
    if ui.lsTabGuildBtn then
      ui.lsTabGuildBtn:SetActiveEnabled(ls.loaded and not state.lsTaintBlocked)
    end
    if ui.lsTabOpenBtn then
      ui.lsTabOpenBtn:SetActiveEnabled(ls.loaded)
    end
    if ui.lsTabResetBtn then
      local armed = state.lsResetArmedAt and (GetTime() - state.lsResetArmedAt) <= 5
      ui.lsTabResetBtn:SetLabel(armed and L["Click Again to Reset"] or L["Reset LayerSwap Defaults"])
      ui.lsTabResetBtn:SetVariant(armed and "amber" or "slate")
      ui.lsTabResetBtn:SetActiveEnabled(writesOn and _G.LayerSwapOptionsReset ~= nil)
    end

    for _, row in ipairs(ui.lsOptionRows) do
      if row.kind == "check" then
        local cb = _G["LayerSwapOption" .. row.key]
        local checked = readLayerSwapOptionCheck(row.key)
        row.btn:SetLabel(checked and L["ON"] or L["OFF"])
        row.btn:SetVariant(checked and "emerald" or "slate")
        row.btn:SetActiveEnabled(writesOn and cb ~= nil)
      elseif row.kind == "slider" then
        local s = _G["LayerSwapOption" .. row.key]
        local val = row.defaultVal
        if s and s.get then
          local ok, v = pcall(s.get)
          if ok and type(v) == "number" then val = v end
        end
        row.valText:SetText(tostring(val) .. (row.unit and L[row.unit] or ""))
        row.minusBtn:SetActiveEnabled(writesOn and s ~= nil)
        row.plusBtn:SetActiveEnabled(writesOn and s ~= nil)
      end
    end
  end
end

function AWA.refreshLocation()
  if not ui.locZoneText then return end
  local place
  if AWA.isDemoMode and AWA.isDemoMode() then
    place = AWA.Location.main(state.sessionPlaces)
  else
    place = AWA.Location.current()
  end
  ui.locZoneText:SetText(place and place.zone or "-")
  local sub = {}
  if place and place.sub then sub[#sub + 1] = place.sub end
  if place and place.x then sub[#sub + 1] = AWA.Location.coords(place) end
  ui.locSubText:SetText(table.concat(sub, "  ·  "))
end

refreshUI = function()
  if not ui.frame then return end
  ensureSavedDB()
  local lsOn = isLayerSwapIntegrationOn()
  if not lsOn and state.activeTab == "layerswap" then
    state.activeTab = "live"
  end

  local currentElapsed = getElapsedSeconds()
  local totalCount, uniqueTypes = getTotalCollected()
  local formattedTime = formatDuration(currentElapsed)
  local paused = state.isRunning and state.isPaused
  local ticking = state.isRunning and not state.isPaused
  local hasData = currentElapsed > 0 or totalCount > 0
  local hasNote = (state.sessionNote or "") ~= ""

  ui.timerText:SetText(formattedTime)
  if paused then
    ui.timerText:SetTextColor(PALETTE.amberText[1], PALETTE.amberText[2], PALETTE.amberText[3])
  else
    ui.timerText:SetTextColor(PALETTE.textPri[1], PALETTE.textPri[2], PALETTE.textPri[3])
  end
  if ui.timerCaption then
    if paused then
      ui.timerCaption:SetText(L["SESSION TIMER  ·  PAUSED"])
      ui.timerCaption:SetTextColor(PALETTE.amberText[1], PALETTE.amberText[2], PALETTE.amberText[3])
    else
      ui.timerCaption:SetText(L["SESSION TIMER"])
      ui.timerCaption:SetTextColor(PALETTE.textMuted[1], PALETTE.textMuted[2], PALETTE.textMuted[3])
    end
  end
  if ui.collectedText then
    ui.collectedText:SetText(string.format(L["%d |cff94a3b8(%d types)|r"], totalCount, uniqueTypes))
  end

  -- Mini window
  if ui.miniTimerText then
    ui.miniTimerText:SetText(formattedTime)
    if ticking then
      ui.miniTimerText:SetTextColor(PALETTE.emeraldTxt[1], PALETTE.emeraldTxt[2], PALETTE.emeraldTxt[3])
    elseif paused or hasData then
      ui.miniTimerText:SetTextColor(PALETTE.amberText[1], PALETTE.amberText[2], PALETTE.amberText[3])
    else
      ui.miniTimerText:SetTextColor(PALETTE.textPri[1], PALETTE.textPri[2], PALETTE.textPri[3])
    end
  end
  if ui.miniCountText then
    ui.miniCountText:SetText(string.format(L["%d |cff94a3b8(%d types)|r"], totalCount, uniqueTypes))
    if totalCount > 0 then
      ui.miniCountText:SetTextColor(PALETTE.emeraldTxt[1], PALETTE.emeraldTxt[2], PALETTE.emeraldTxt[3])
    else
      ui.miniCountText:SetTextColor(PALETTE.textSec[1], PALETTE.textSec[2], PALETTE.textSec[3])
    end
  end
  -- v2.0.0: session value (timer box + compact mini line)
  do
    local res = (totalCount > 0) and getLiveValuation() or nil
    local hasPrices = AWA.Pricing and AWA.Pricing.hasAnyScan()
    if ui.valueText then
      if res and #res.rows > 0 and (hasPrices or res.vendorUsed) then
        ui.valueText:SetText(formatValue(res.totalBest, res.noScan))
        if res.uplift and res.uplift > 0 then
          ui.valueSubText:SetText(string.format(L["raw %s  ·  smelting %s"], formatValue(res.totalRaw, res.noScan),
            formatSignedValue(res.uplift)))
        else
          ui.valueSubText:SetText(string.format(L["raw %s"], formatValue(res.totalRaw, res.noScan)))
        end
      elseif totalCount > 0 then
        ui.valueText:SetText("|cfffbbf24" .. L["Need AH Scan"] .. "|r")
        ui.valueSubText:SetText("")
      else
        ui.valueText:SetText("|cff94a3b8-|r")
        ui.valueSubText:SetText(hasPrices and "" or L["Scan the AH to see values"])
      end
    end
    if ui.miniValueText then
      if res and hasPrices and res.totalBest > 0 then
        ui.miniValueText:SetText("|cff94a3b8~|r " .. AWA.Pricing.formatMoney(res.totalBest))
        ui.miniValueText:Show()
      else
        ui.miniValueText:SetText("")
        ui.miniValueText:Hide()
      end
    end
  end

  if ui.miniStatusText then
    if paused then
      ui.miniStatusText:SetText(L["PAUSED"])
      ui.miniStatusText:SetTextColor(PALETTE.amberText[1], PALETTE.amberText[2], PALETTE.amberText[3])
    elseif ticking then
      ui.miniStatusText:SetText(L["RUNNING"])
      ui.miniStatusText:SetTextColor(PALETTE.emeraldTxt[1], PALETTE.emeraldTxt[2], PALETTE.emeraldTxt[3])
    elseif hasData then
      ui.miniStatusText:SetText(L["STOPPED"])
      ui.miniStatusText:SetTextColor(PALETTE.amberText[1], PALETTE.amberText[2], PALETTE.amberText[3])
    else
      ui.miniStatusText:SetText(L["READY"])
      ui.miniStatusText:SetTextColor(PALETTE.textSec[1], PALETTE.textSec[2], PALETTE.textSec[3])
    end
  end
  if ui.miniStartBtn then
    ui.miniStartBtn:SetLabel((hasData and not state.isRunning) and L["Resume"] or L["Start"])
    ui.miniStartBtn:SetActiveEnabled(not state.isRunning)
  end
  if ui.miniPauseBtn then
    ui.miniPauseBtn:SetLabel(paused and L["Resume"] or L["Pause"])
    ui.miniPauseBtn:SetVariant(paused and "emerald" or "slate")
    ui.miniPauseBtn:SetActiveEnabled(state.isRunning)
  end
  if ui.miniStopBtn then
    ui.miniStopBtn:SetActiveEnabled(state.isRunning)
  end
  setShown(ui.miniSwapBtn, lsOn)
  setShown(ui.miniLsSep, lsOn)
  setShown(ui.miniLsText, lsOn)

  -- Main control bar
  if ui.pauseBtn then
    ui.pauseBtn:SetLabel(paused and L["Resume"] or L["Pause"])
    ui.pauseBtn:SetVariant(paused and "emerald" or "slate")
    ui.pauseBtn:SetActiveEnabled(state.isRunning)
  end
  if ui.noteBtn then
    ui.noteBtn:SetLabel(hasNote and L["Note*"] or L["Note"])
  end
  setShown(ui.barSwapBtn, lsOn)
  if ui.bagScanBtn then
    ui.bagScanBtn:ClearAllPoints()
    if lsOn then
      ui.bagScanBtn:SetPoint("RIGHT", ui.barSwapBtn, "LEFT", -6, 0)
    else
      ui.bagScanBtn:SetPoint("BOTTOMRIGHT", ui.timerBox, "BOTTOMRIGHT", -10, 8)
    end
  end
  AWA.refreshLocation()

  if state.isCollapsed then
    local miniHeight = lsOn and 144 or 116
    if ui.miniItemsText then
      ui.miniItemsText:ClearAllPoints()
      if lsOn then
        ui.miniItemsText:SetPoint("TOPLEFT", ui.miniLsText, "BOTTOMLEFT", 0, -8)
      else
        ui.miniItemsText:SetPoint("TOPLEFT", ui.miniStartBtn, "BOTTOMLEFT", 2, -10)
      end
      local parts = {}
      for _, item in ipairs(AWA.ITEMS) do
        local qty = state.sessionCounts[item.name] or 0
        if qty > 0 and isItemTracked(item) then
          table.insert(parts, string.format("|cff34d399%dx|r %s", qty, getItemDisplayName(item)))
        end
      end
      if #parts > 0 then
        ui.miniItemsText:SetText(table.concat(parts, "  ·  "))
        ui.miniItemsText:Show()
        local itemsH = ui.miniItemsText:GetStringHeight() or 12
        miniHeight = miniHeight + itemsH + 8
      else
        ui.miniItemsText:SetText("")
        ui.miniItemsText:Hide()
      end
    end
    ui.frame:SetSize(MINI_W, miniHeight)
    setShown(ui.sizeGrip, false)
    if ui.titleText then ui.titleText:SetText(L["AWA — Mini"] .. (AWA.isDemoMode and AWA.isDemoMode() and DEMO_TAG or "")) end
    if ui.slashTag then ui.slashTag:Hide() end
    if ui.collapseBtn then ui.collapseBtn:SetLabel("+") end
    if ui.miniBar then ui.miniBar:Show() end
    if ui.timerBox then ui.timerBox:Hide() end
    if ui.lsStrip then ui.lsStrip:Hide() end
    if ui.saveBar then ui.saveBar:Hide() end
    if ui.tabBar then ui.tabBar:Hide() end
    if ui.scanBtn then ui.scanBtn:Hide() end
    if ui.livePanel then ui.livePanel:Hide() end
    if ui.sessionsPanel then ui.sessionsPanel:Hide() end
    if ui.historyPanel then ui.historyPanel:Hide() end
    if ui.layerSwapPanel then ui.layerSwapPanel:Hide() end
    if ui.calcPanel then ui.calcPanel:Hide() end
    if ui.trendsPanel then ui.trendsPanel:Hide() end
    refreshLayerSwapWidgets()
    return
  end

  local mainW, mainH = getMainSize()
  if not ui.isSizing then
    ui.frame:SetSize(mainW, lsOn and mainH or (mainH - 52))
    setContentWidth(mainW)
  end
  if ui.frame.SetResizeBounds then
    ui.frame:SetResizeBounds(MAIN_W, lsOn and MAIN_H or (MAIN_H - 52), MAX_W, lsOn and MAX_H or (MAX_H - 52))
  elseif ui.frame.SetMinResize then
    ui.frame:SetMinResize(MAIN_W, lsOn and MAIN_H or (MAIN_H - 52))
    ui.frame:SetMaxResize(MAX_W, lsOn and MAX_H or (MAX_H - 52))
  end
  setShown(ui.sizeGrip, true)
  if ui.titleText then ui.titleText:SetText(L["AWA — Azeroth Weighing & Assay"] .. (AWA.isDemoMode and AWA.isDemoMode() and DEMO_TAG or "")) end
  if ui.slashTag then ui.slashTag:Show() end
  if ui.collapseBtn then ui.collapseBtn:SetLabel("-") end
  if ui.miniBar then ui.miniBar:Hide() end
  if ui.timerBox then ui.timerBox:Show() end
  setShown(ui.lsStrip, lsOn)
  if ui.tabBar then ui.tabBar:Show() end
  setShown(ui.layerSwapTabBtn, lsOn)
  if ui.scanBtn and AWA.Pricing then
    local P = AWA.Pricing
    if P.isAhOpen() then
      ui.scanBtn:Show()
      if P.isScanning() then
        local done, total = P.getScanProgress()
        ui.scanBtn:SetLabel(string.format(L["Scanning %d/%d ..."], done, total))
        ui.scanBtn:SetActiveEnabled(false)
      else
        ui.scanBtn:SetLabel(L["Scan for AH Prices"])
        ui.scanBtn:SetActiveEnabled(true)
      end
    else
      ui.scanBtn:Hide()
    end
  end

  if paused then
    ui.statusText:SetText(L["PAUSED - timer frozen, loot is not counted"])
    ui.statusText:SetTextColor(PALETTE.amberText[1], PALETTE.amberText[2], PALETTE.amberText[3])
    ui.startBtn:SetLabel(L["Start"])
    ui.startBtn:SetActiveEnabled(false)
    ui.stopBtn:SetActiveEnabled(true)
  elseif ticking then
    ui.statusText:SetText(L["RUNNING - counting ores, herbs & raw drops live"])
    ui.statusText:SetTextColor(PALETTE.emeraldTxt[1], PALETTE.emeraldTxt[2], PALETTE.emeraldTxt[3])
    ui.startBtn:SetLabel(L["Start"])
    ui.startBtn:SetActiveEnabled(false)
    ui.stopBtn:SetActiveEnabled(true)
  elseif hasData then
    ui.statusText:SetText(L["STOPPED - saved to History; resume or archive below"])
    ui.statusText:SetTextColor(PALETTE.amberText[1], PALETTE.amberText[2], PALETTE.amberText[3])
    ui.startBtn:SetLabel(L["Resume"])
    ui.startBtn:SetActiveEnabled(true)
    ui.stopBtn:SetActiveEnabled(false)
  else
    ui.statusText:SetText(L["READY - click Start to begin tracking"])
    ui.statusText:SetTextColor(PALETTE.textSec[1], PALETTE.textSec[2], PALETTE.textSec[3])
    ui.startBtn:SetLabel(L["Start"])
    ui.startBtn:SetActiveEnabled(true)
    ui.stopBtn:SetActiveEnabled(false)
  end

  local aboveTabs = lsOn and ui.lsStrip or ui.timerBox
  ui.saveBar:ClearAllPoints()
  ui.saveBar:SetPoint("TOPLEFT", aboveTabs, "BOTTOMLEFT", 0, -8)
  ui.saveBar:SetPoint("TOPRIGHT", aboveTabs, "BOTTOMRIGHT", 0, -8)
  if state.pendingSave then
    ui.saveBar:Show()
    if trimString(ui.saveEditBox:GetText()) == "" then
      ui.saveEditBox:SetText(string.format(L["Gathering Session #%d"], AWASavedSessionsDB.lastSessionId + 1))
    end
    ui.contentAnchor:ClearAllPoints()
    ui.contentAnchor:SetPoint("TOPLEFT", ui.saveBar, "BOTTOMLEFT", 0, -8)
  else
    ui.saveBar:Hide()
    ui.contentAnchor:ClearAllPoints()
    ui.contentAnchor:SetPoint("TOPLEFT", aboveTabs, "BOTTOMLEFT", 0, -8)
  end

  local trackedCount = 0
  for _, item in ipairs(AWA.ITEMS) do
    if isItemTracked(item) then trackedCount = trackedCount + 1 end
  end
  local sessionCount = #AWASavedSessionsDB.sessions
  local historyCount = #AWASavedSessionsDB.history
  ui.liveTabBtn:SetLabel(string.format(L["Live Counter (%d)"], trackedCount))
  ui.sessionsTabBtn:SetLabel(string.format(L["Saved Sessions (%d)"], sessionCount))
  ui.historyTabBtn:SetLabel(string.format(L["History (%d/%d)"], historyCount, MAX_HISTORY_SESSIONS))
  ui.layerSwapTabBtn:SetLabel(L["LayerSwap"])

  local tabs = {
    { id = "live", btn = ui.liveTabBtn, panel = ui.livePanel },
    { id = "sessions", btn = ui.sessionsTabBtn, panel = ui.sessionsPanel },
    { id = "history", btn = ui.historyTabBtn, panel = ui.historyPanel },
    { id = "calc", btn = ui.calcTabBtn, panel = ui.calcPanel },
    { id = "trends", btn = ui.trendsTabBtn, panel = ui.trendsPanel },
    { id = "layerswap", btn = ui.layerSwapTabBtn, panel = ui.layerSwapPanel },
  }
  if (state.activeTab == "calc" or state.activeTab == "trends") and not ui.calcPanel then
    state.activeTab = "live"
  end
  local knownTab = false
  for _, t in ipairs(tabs) do
    if t.id == state.activeTab then knownTab = true end
  end
  if not knownTab then state.activeTab = "live" end
  AWASavedSessionsDB.activeTab = state.activeTab
  for _, t in ipairs(tabs) do
    local active = (state.activeTab == t.id)
    if t.btn then t.btn:SetVariant(active and "amber" or "tabInactive") end
    setShown(t.panel, active)
  end
  if state.activeTab == "live" then
    renderLiveList()
  elseif state.activeTab == "sessions" then
    renderSavedSessions()
  elseif state.activeTab == "history" then
    renderHistorySessions()
  elseif state.activeTab == "calc" then
    if AWA.Market and AWA.Market.renderCalc then AWA.Market.renderCalc() end
  elseif state.activeTab == "trends" then
    if AWA.Market and AWA.Market.renderTrends then AWA.Market.renderTrends() end
  elseif ui.layerSwapScroll and ui.layerSwapScroll.updateRange then
    ui.layerSwapScroll.updateRange()
  end

  refreshLayerSwapWidgets()
  if ui.refreshSettingsPanel then ui.refreshSettingsPanel() end
end

local function createMainFrame()
  if ui.frame then return ui.frame end

  local f = createFlatFrame("Frame", "AWAMainFrame", UIParent, PALETTE.bgApp, PALETTE.borderMid)
  f:SetSize(MAIN_W, MAIN_H)
  f:SetPoint("CENTER")
  f:SetFrameStrata("DIALOG")
  f:SetMovable(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", function(self)
    if getSettings().lockWindow then return end
    self:StartMoving()
  end)
  f:SetScript("OnDragStop", f.StopMovingOrSizing)
  f:SetClampedToScreen(true)
  f:Hide()

  -- v2.1.0: ESC closes AWA (Settings > General > "ESC closes the window", on by default).
  -- Before v2.1.0 AWA was never closed by ESC; players who liked that can turn it off.
  if getSettings().escCloses ~= false and UISpecialFrames then
    table.insert(UISpecialFrames, "AWAMainFrame")
  end
  f:HookScript("OnHide", function()
    -- ESC (or anything else) closed the window: remember it, except while leaving the world
    if ui.leavingWorld or (UIParent and UIParent.IsShown and not UIParent:IsShown()) then return end
    if type(AWASavedSessionsDB) == "table" then AWASavedSessionsDB.isOpen = false end
  end)
  addLookBorder(f)

  -- v2.1.0: size grip in the bottom-right corner (the size is saved)
  f:SetResizable(true)
  local grip = CreateFrame("Button", nil, f)
  grip:SetSize(16, 16)
  grip:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -2, 2)
  grip:SetFrameLevel(f:GetFrameLevel() + 30)
  grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
  grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
  grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
  grip:SetScript("OnMouseDown", function(_, button)
    if button ~= "LeftButton" or state.isCollapsed then return end
    ui.isSizing = true
    f:StartSizing("BOTTOMRIGHT")
  end)
  grip:SetScript("OnMouseUp", function()
    if not ui.isSizing then return end
    f:StopMovingOrSizing()
    ui.isSizing = false
    local st = getSettings()
    local w, h = f:GetWidth() or MAIN_W, f:GetHeight() or MAIN_H
    if not isLayerSwapIntegrationOn() then h = h + 52 end
    st.windowW = math.floor(math.max(MAIN_W, math.min(MAX_W, w)) + 0.5)
    st.windowH = math.floor(math.max(MAIN_H, math.min(MAX_H, h)) + 0.5)
    refreshUI()
  end)
  grip:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(L["Drag to resize the window"], 1, 1, 1)
    GameTooltip:Show()
  end)
  grip:SetScript("OnLeave", function() GameTooltip:Hide() end)
  ui.sizeGrip = grip

  -- Header Bar (#0E1420)
  local header = createFlatFrame("Frame", nil, f, PALETTE.bgHeader, PALETTE.borderSub)
  header:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -1)
  header:SetPoint("TOPRIGHT", f, "TOPRIGHT", -1, -1)
  header:SetHeight(38)

  local headerIcon = header:CreateTexture(nil, "ARTWORK")
  headerIcon:SetSize(28, 28)
  headerIcon:SetPoint("LEFT", header, "LEFT", 8, 0)
  headerIcon:SetTexture(ICON_TEXTURE)
  ui.headerIcon = headerIcon

  local title = header:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("LEFT", headerIcon, "RIGHT", 8, 0)
  title:SetText(L["AWA — Azeroth Weighing & Assay"])
  title:SetTextColor(PALETTE.amberText[1], PALETTE.amberText[2], PALETTE.amberText[3])
  ui.titleText = title

  local closeBtn = createStyledButton(header, 24, 24, "X", "dangerHover")
  closeBtn:SetPoint("RIGHT", header, "RIGHT", -8, 0)
  closeBtn:SetScript("OnClick", function()
    ensureSavedDB()
    AWASavedSessionsDB.isOpen = false
    f:Hide()
  end)

  local collapseBtn = createStyledButton(header, 24, 24, "-", "slate")
  collapseBtn:SetPoint("RIGHT", closeBtn, "LEFT", -4, 0)
  collapseBtn:SetScript("OnClick", function()
    ensureSavedDB()
    state.isCollapsed = not state.isCollapsed
    AWASavedSessionsDB.isCollapsed = state.isCollapsed
    refreshUI()
  end)
  ui.collapseBtn = collapseBtn

  -- Settings cog (opens the AWA Settings window)
  local cogBtn = createStyledButton(header, 24, 24, "", "slate")
  cogBtn:SetPoint("RIGHT", collapseBtn, "LEFT", -4, 0)
  cogBtn.icon = cogBtn:CreateTexture(nil, "OVERLAY")
  cogBtn.icon:SetSize(16, 16)
  cogBtn.icon:SetTexture("Interface\\Icons\\INV_Misc_Gear_01")
  cogBtn.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  cogBtn.icon:SetPoint("CENTER")
  cogBtn:SetTooltip(L["AWA Settings"])
  cogBtn:SetScript("OnClick", function()
    if ui.toggleSettings then ui.toggleSettings() end
  end)
  ui.cogBtn = cogBtn

  local slashTag = header:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  slashTag:SetPoint("RIGHT", cogBtn, "LEFT", -8, 0)
  slashTag:SetText("/awa")
  slashTag:SetTextColor(PALETTE.textMuted[1], PALETTE.textMuted[2], PALETTE.textMuted[3])
  ui.slashTag = slashTag

  -- v2.0.0: "Scan for AH Prices" (only visible while the Auction House is open)
  ui.scanBtn = createStyledButton(header, 150, 24, L["Scan for AH Prices"], "emerald")
  ui.scanBtn:SetPoint("RIGHT", slashTag, "LEFT", -10, 0)
  ui.scanBtn:SetScript("OnClick", function()
    if AWA.Pricing then AWA.Pricing.startScan() end
    refreshUI()
  end)
  ui.scanBtn:SetTooltip(function()
    local last = AWA.Pricing and AWA.Pricing.getLastScanAt()
    local txt = L["Scans the lowest unit price of every ore, bar, stone, gem, elemental and herb.\nAt most one scan per minute."]
    if last then txt = txt .. "\n" .. string.format(L["Last scan: %s"], date("%Y-%m-%d %H:%M", last)) end
    return txt
  end)
  ui.scanBtn:Hide()

  -- v2.0.0: tab bar directly under the title bar
  ui.tabBar = CreateFrame("Frame", nil, f)
  ui.tabBar:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 11, -8)
  ui.tabBar:SetPoint("TOPRIGHT", header, "BOTTOMRIGHT", -11, -8)
  ui.tabBar:SetHeight(26)

  -- Minimal Mini Window Strip (shown when collapsed)
  local miniBar = createFlatFrame("Frame", nil, f, PALETTE.bgWell, PALETTE.borderSub)
  miniBar:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 6, -4)
  miniBar:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -6, 6)
  miniBar:Hide()
  ui.miniBar = miniBar

  ui.miniTimerText = miniBar:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  ui.miniTimerText:SetPoint("TOPLEFT", miniBar, "TOPLEFT", 10, -8)
  ui.miniTimerText:SetText("00:00")
  ui.miniTimerText:SetTextColor(PALETTE.textPri[1], PALETTE.textPri[2], PALETTE.textPri[3])

  ui.miniCountText = miniBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  ui.miniCountText:SetPoint("LEFT", ui.miniTimerText, "RIGHT", 12, 0)
  ui.miniCountText:SetText(string.format(L["%d |cff94a3b8(%d types)|r"], 0, 0))
  ui.miniCountText:SetTextColor(PALETTE.textSec[1], PALETTE.textSec[2], PALETTE.textSec[3])

  -- v2.0.0: compact session value (only shown once AH prices exist)
  ui.miniValueText = miniBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  ui.miniValueText:SetPoint("LEFT", ui.miniCountText, "RIGHT", 10, 0)
  ui.miniValueText:SetText("")
  ui.miniValueText:Hide()

  ui.miniStatusText = miniBar:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  ui.miniStatusText:SetPoint("TOPRIGHT", miniBar, "TOPRIGHT", -10, -12)
  ui.miniStatusText:SetJustifyH("RIGHT")
  ui.miniStatusText:SetText(L["READY"])
  ui.miniStatusText:SetTextColor(PALETTE.textSec[1], PALETTE.textSec[2], PALETTE.textSec[3])

  -- Mini control bar: Start | Pause | Stop ............ SWAP
  ui.miniStartBtn = createStyledButton(miniBar, 60, 22, L["Start"], "emerald")
  ui.miniStartBtn:SetPoint("TOPLEFT", miniBar, "TOPLEFT", 8, -34)
  ui.miniStartBtn:SetScript("OnClick", startSession)

  ui.miniPauseBtn = createStyledButton(miniBar, 64, 22, L["Pause"], "slate")
  ui.miniPauseBtn:SetPoint("LEFT", ui.miniStartBtn, "RIGHT", 4, 0)
  ui.miniPauseBtn:SetScript("OnClick", togglePauseSession)

  ui.miniStopBtn = createStyledButton(miniBar, 52, 22, L["Stop"], "amber")
  ui.miniStopBtn:SetPoint("LEFT", ui.miniPauseBtn, "RIGHT", 4, 0)
  ui.miniStopBtn:SetScript("OnClick", stopSession)

  ui.miniSwapBtn = createStyledButton(miniBar, 100, 22, L["SWAP"], "emerald")
  ui.miniSwapBtn:SetPoint("TOPRIGHT", miniBar, "TOPRIGHT", -8, -34)
  ui.miniSwapBtn:SetScript("OnClick", executeLayerSwap)

  local miniLsSep = miniBar:CreateTexture(nil, "BORDER")
  miniLsSep:SetHeight(1)
  miniLsSep:SetPoint("TOPLEFT", miniBar, "TOPLEFT", 8, -64)
  miniLsSep:SetPoint("TOPRIGHT", miniBar, "TOPRIGHT", -8, -64)
  miniLsSep:SetColorTexture(PALETTE.borderSub[1], PALETTE.borderSub[2], PALETTE.borderSub[3], 0.85)
  ui.miniLsSep = miniLsSep

  ui.miniLsText = miniBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  ui.miniLsText:SetPoint("TOPLEFT", miniLsSep, "BOTTOMLEFT", 2, -8)
  ui.miniLsText:SetPoint("RIGHT", miniBar, "RIGHT", -8, 0)
  ui.miniLsText:SetJustifyH("LEFT")
  ui.miniLsText:SetText("")
  ui.miniLsText:SetTextColor(PALETTE.textSec[1], PALETTE.textSec[2], PALETTE.textSec[3])

  ui.miniItemsText = miniBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  ui.miniItemsText:SetPoint("TOPLEFT", ui.miniLsText, "BOTTOMLEFT", 0, -8)
  ui.miniItemsText:SetWidth(340)
  ui.miniItemsText:SetJustifyH("LEFT")
  ui.miniItemsText:SetTextColor(PALETTE.textPri[1], PALETTE.textPri[2], PALETTE.textPri[3])
  ui.miniItemsText:Hide()

  -- Timer & Controls Card (#0D131F)
  local timerBox = createFlatFrame("Frame", nil, f, PALETTE.bgWell, PALETTE.borderSub)
  timerBox:SetPoint("TOPLEFT", ui.tabBar, "BOTTOMLEFT", 0, -8)
  timerBox:SetPoint("TOPRIGHT", ui.tabBar, "BOTTOMRIGHT", 0, -8)
  timerBox:SetHeight(108)
  ui.timerBox = timerBox

  local timerCaption = timerBox:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  timerCaption:SetPoint("TOPLEFT", timerBox, "TOPLEFT", 12, -10)
  timerCaption:SetText(L["SESSION TIMER"])
  timerCaption:SetTextColor(PALETTE.textMuted[1], PALETTE.textMuted[2], PALETTE.textMuted[3])
  ui.timerCaption = timerCaption

  ui.timerText = timerBox:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
  ui.timerText:SetPoint("TOPLEFT", timerCaption, "BOTTOMLEFT", 0, -2)
  ui.timerText:SetText("00:00")
  ui.timerText:SetTextColor(PALETTE.textPri[1], PALETTE.textPri[2], PALETTE.textPri[3])

  local collectedCaption = timerBox:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  collectedCaption:SetPoint("TOPLEFT", timerBox, "TOPLEFT", 190, -10)
  collectedCaption:SetText(L["COLLECTED"])
  collectedCaption:SetTextColor(PALETTE.textMuted[1], PALETTE.textMuted[2], PALETTE.textMuted[3])

  ui.collectedText = timerBox:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  ui.collectedText:SetPoint("TOPLEFT", collectedCaption, "BOTTOMLEFT", 0, -4)
  ui.collectedText:SetText(string.format(L["%d |cff94a3b8(%d types)|r"], 0, 0))
  ui.collectedText:SetTextColor(PALETTE.emeraldTxt[1], PALETTE.emeraldTxt[2], PALETTE.emeraldTxt[3])

  -- v2.0.0: session value (best of raw / smelted, from the last AH scan)
  local valueCaption = timerBox:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  valueCaption:SetPoint("TOPLEFT", timerBox, "TOPLEFT", 360, -10)
  valueCaption:SetText(L["SESSION VALUE"])
  valueCaption:SetTextColor(PALETTE.textMuted[1], PALETTE.textMuted[2], PALETTE.textMuted[3])
  ui.valueCaption = valueCaption
  ui.valueText = timerBox:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  ui.valueText:SetPoint("TOPLEFT", valueCaption, "BOTTOMLEFT", 0, -4)
  ui.valueText:SetText(L["Need AH Scan"])
  ui.valueSubText = timerBox:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  ui.valueSubText:SetPoint("TOPLEFT", ui.valueText, "BOTTOMLEFT", 0, -2)
  ui.valueSubText:SetText("")

  ui.statusText = timerBox:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  ui.statusText:SetPoint("TOPLEFT", timerBox, "TOPLEFT", 12, -54)
  ui.statusText:SetText(L["READY - click Start to begin tracking"])
  ui.statusText:SetTextColor(PALETTE.textSec[1], PALETTE.textSec[2], PALETTE.textSec[3])

  -- Control bar: Start | Pause | Stop | Reset | Note ............ SWAP
  ui.startBtn = createStyledButton(timerBox, 64, 26, L["Start"], "emerald")
  ui.startBtn:SetPoint("BOTTOMLEFT", timerBox, "BOTTOMLEFT", 10, 8)
  ui.startBtn:SetScript("OnClick", startSession)

  ui.pauseBtn = createStyledButton(timerBox, 70, 26, L["Pause"], "slate")
  ui.pauseBtn:SetPoint("LEFT", ui.startBtn, "RIGHT", 6, 0)
  ui.pauseBtn:SetScript("OnClick", togglePauseSession)
  ui.pauseBtn:SetTooltip(L["Pause / resume the session timer.\nPaused time and loot are not counted."])

  ui.stopBtn = createStyledButton(timerBox, 58, 26, L["Stop"], "amber")
  ui.stopBtn:SetPoint("LEFT", ui.pauseBtn, "RIGHT", 6, 0)
  ui.stopBtn:SetScript("OnClick", stopSession)

  ui.resetBtn = createStyledButton(timerBox, 60, 26, L["Reset"], "slate")
  ui.resetBtn:SetPoint("LEFT", ui.stopBtn, "RIGHT", 6, 0)
  ui.resetBtn:SetScript("OnClick", resetSession)

  ui.noteBtn = createStyledButton(timerBox, 58, 26, L["Note"], "slate")
  ui.noteBtn:SetPoint("LEFT", ui.resetBtn, "RIGHT", 6, 0)
  ui.noteBtn:SetScript("OnClick", function()
    if openNoteEditor then openNoteEditor("live", nil, L["Current session"]) end
  end)
  ui.noteBtn:SetTooltip(function()
    local n = state.sessionNote or ""
    if n == "" then return string.format(L["Add a short note (max %d characters) to this session."], NOTE_MAX_LETTERS) end
    return string.format(L["Note: %s"], n)
  end)

  ui.barSwapBtn = createStyledButton(timerBox, 108, 26, L["SWAP"], "emerald")
  ui.barSwapBtn:SetPoint("BOTTOMRIGHT", timerBox, "BOTTOMRIGHT", -10, 8)
  ui.barSwapBtn:SetScript("OnClick", executeLayerSwap)
  ui.barSwapBtn:SetTooltip(function() return getLayerSwapStatus().tooltip end)
  ui.miniSwapBtn:SetTooltip(function() return getLayerSwapStatus().tooltip end)

  -- snapshot of the raw materials in the bags, for when no timer was running
  ui.bagScanBtn = createStyledButton(timerBox, 108, 26, L["SCAN BAGS"], "yellow")
  ui.bagScanBtn:SetWidth(math.max(108, math.ceil(tonumber(ui.bagScanBtn.label:GetStringWidth()) or 0) + 26))
  ui.bagScanBtn:SetScript("OnClick", AWA.saveBagScan)
  ui.bagScanBtn:SetTooltip(L["Works out what the raw materials in your bags are worth right now\nand saves them in Saved Sessions. No timer needed."])

  -- where the character is (and the session is gathering)
  local locCaption = timerBox:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  locCaption:SetPoint("TOPLEFT", timerBox, "TOPLEFT", 566, -10)
  locCaption:SetText(L["LOCATION"])
  locCaption:SetTextColor(PALETTE.textMuted[1], PALETTE.textMuted[2], PALETTE.textMuted[3])
  ui.locZoneText = timerBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  ui.locZoneText:SetPoint("TOPLEFT", locCaption, "BOTTOMLEFT", 0, -5)
  ui.locZoneText:SetPoint("RIGHT", timerBox, "RIGHT", -8, 0)
  ui.locZoneText:SetJustifyH("LEFT")
  ui.locZoneText:SetWordWrap(false)
  ui.locSubText = timerBox:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  ui.locSubText:SetPoint("TOPLEFT", ui.locZoneText, "BOTTOMLEFT", 0, -3)
  ui.locSubText:SetPoint("RIGHT", timerBox, "RIGHT", -8, 0)
  ui.locSubText:SetJustifyH("LEFT")
  ui.locSubText:SetWordWrap(false)

  -- LayerSwap Console Strip (strict proxy UI for LayerSwap addon)
  local lsStrip = createFlatFrame("Frame", nil, f, PALETTE.bgWell, PALETTE.borderSub)
  lsStrip:SetPoint("TOPLEFT", timerBox, "BOTTOMLEFT", 0, -8)
  lsStrip:SetPoint("TOPRIGHT", timerBox, "BOTTOMRIGHT", 0, -8)
  lsStrip:SetHeight(44)
  ui.lsStrip = lsStrip

  local lsCap = lsStrip:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  lsCap:SetPoint("TOPLEFT", lsStrip, "TOPLEFT", 12, -7)
  lsCap:SetText(L["LAYERSWAP"])
  lsCap:SetTextColor(PALETTE.textMuted[1], PALETTE.textMuted[2], PALETTE.textMuted[3])

  ui.lsLayerText = lsStrip:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  ui.lsLayerText:SetPoint("BOTTOMLEFT", lsStrip, "BOTTOMLEFT", 12, 7)
  ui.lsLayerText:SetWidth(148)
  ui.lsLayerText:SetWordWrap(false)
  ui.lsLayerText:SetJustifyH("LEFT")
  ui.lsLayerText:SetText("")

  local lsSwapsCap = lsStrip:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  lsSwapsCap:SetPoint("TOPLEFT", lsStrip, "TOPLEFT", 174, -7)
  lsSwapsCap:SetText(L["SWAPS LEFT"])
  lsSwapsCap:SetTextColor(PALETTE.textMuted[1], PALETTE.textMuted[2], PALETTE.textMuted[3])

  ui.lsSwapsText = lsStrip:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  ui.lsSwapsText:SetPoint("BOTTOMLEFT", lsStrip, "BOTTOMLEFT", 174, 6)
  ui.lsSwapsText:SetText(string.format(L["%d/%d left"], LAYERSWAP_CAP, LAYERSWAP_CAP))

  local lsTimerCap = lsStrip:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  lsTimerCap:SetPoint("TOPLEFT", lsStrip, "TOPLEFT", 282, -7)
  lsTimerCap:SetText(L["TIMER"])
  lsTimerCap:SetTextColor(PALETTE.textMuted[1], PALETTE.textMuted[2], PALETTE.textMuted[3])

  ui.lsTimerText = lsStrip:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  ui.lsTimerText:SetPoint("BOTTOMLEFT", lsStrip, "BOTTOMLEFT", 282, 6)
  ui.lsTimerText:SetText(L["Ready"])

  local lsSessCap = lsStrip:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  lsSessCap:SetPoint("TOPLEFT", lsStrip, "TOPLEFT", 382, -7)
  lsSessCap:SetText(L["THIS SESSION"])
  lsSessCap:SetTextColor(PALETTE.textMuted[1], PALETTE.textMuted[2], PALETTE.textMuted[3])

  ui.lsSessionSwapsText = lsStrip:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  ui.lsSessionSwapsText:SetPoint("BOTTOMLEFT", lsStrip, "BOTTOMLEFT", 382, 6)
  ui.lsSessionSwapsText:SetText("0")

  -- Save Session Prompt Bar (visible after Stop)
  ui.saveBar = createFlatFrame("Frame", nil, f, PALETTE.bgSaveBar, PALETTE.borderAmb)
  ui.saveBar:SetPoint("TOPLEFT", lsStrip, "BOTTOMLEFT", 0, -8)
  ui.saveBar:SetPoint("TOPRIGHT", lsStrip, "BOTTOMRIGHT", 0, -8)
  ui.saveBar:SetHeight(42)
  ui.saveBar:Hide()

  local inputWrap = createFlatFrame("Frame", nil, ui.saveBar, PALETTE.bgWell, PALETTE.borderAmb)
  inputWrap:SetSize(312, 26)
  inputWrap:SetPoint("LEFT", ui.saveBar, "LEFT", 10, 0)

  ui.saveEditBox = CreateFrame("EditBox", "AWASaveNameEditBox", inputWrap)
  ui.saveEditBox:SetAllPoints()
  ui.saveEditBox:SetFontObject("ChatFontNormal")
  ui.saveEditBox:SetTextColor(PALETTE.textPri[1], PALETTE.textPri[2], PALETTE.textPri[3])
  ui.saveEditBox:SetTextInsets(8, 8, 0, 0)
  ui.saveEditBox:SetAutoFocus(false)
  ui.saveEditBox:SetScript("OnEnterPressed", function(self)
    saveCurrentSession(self:GetText())
  end)
  ui.saveEditBox:SetScript("OnEscapePressed", function(self)
    self:ClearFocus()
  end)

  local saveConfirmBtn = createStyledButton(ui.saveBar, 90, 26, L["Save Session"], "emerald")
  saveConfirmBtn:SetPoint("LEFT", inputWrap, "RIGHT", 6, 0)
  saveConfirmBtn:SetScript("OnClick", function()
    saveCurrentSession(ui.saveEditBox:GetText())
  end)

  local discardBtn = createStyledButton(ui.saveBar, 56, 26, L["Cancel"], "slate")
  discardBtn:SetPoint("LEFT", saveConfirmBtn, "RIGHT", 6, 0)
  discardBtn:SetScript("OnClick", function()
    state.pendingSave = false
    persistActiveRunState()
    refreshUI()
  end)

  -- Content anchor: panels start below the LayerSwap strip / save bar (moved in refreshUI)
  ui.contentAnchor = CreateFrame("Frame", nil, f)
  ui.contentAnchor:SetSize(1, 1)
  ui.contentAnchor:SetPoint("TOPLEFT", lsStrip, "BOTTOMLEFT", 0, -8)

  -- Main tabs (v2.0.0: in the tab bar at the very top)
  ui.liveTabBtn = createStyledButton(ui.tabBar, 124, 26, string.format(L["Live Counter (%d)"], 0), "amber")
  ui.liveTabBtn:SetPoint("TOPLEFT", ui.tabBar, "TOPLEFT", 0, 0)
  ui.liveTabBtn:SetScript("OnClick", function()
    state.activeTab = "live"
    refreshUI()
  end)

  ui.sessionsTabBtn = createStyledButton(ui.tabBar, 142, 26, string.format(L["Saved Sessions (%d)"], 0), "tabInactive")
  ui.sessionsTabBtn:SetPoint("LEFT", ui.liveTabBtn, "RIGHT", 6, 0)
  ui.sessionsTabBtn:SetScript("OnClick", function()
    state.activeTab = "sessions"
    refreshUI()
  end)

  ui.historyTabBtn = createStyledButton(ui.tabBar, 112, 26, string.format(L["History (%d/%d)"], 0, MAX_HISTORY_SESSIONS), "tabInactive")
  ui.historyTabBtn:SetPoint("LEFT", ui.sessionsTabBtn, "RIGHT", 6, 0)
  ui.historyTabBtn:SetScript("OnClick", function()
    state.activeTab = "history"
    refreshUI()
  end)

  ui.calcTabBtn = createStyledButton(ui.tabBar, 146, 26, L["Smelting Calculator"], "tabInactive")
  ui.calcTabBtn:SetPoint("LEFT", ui.historyTabBtn, "RIGHT", 6, 0)
  ui.calcTabBtn:SetScript("OnClick", function()
    state.activeTab = "calc"
    refreshUI()
  end)

  ui.trendsTabBtn = createStyledButton(ui.tabBar, 80, 26, L["Trends"], "tabInactive")
  ui.trendsTabBtn:SetPoint("LEFT", ui.calcTabBtn, "RIGHT", 6, 0)
  ui.trendsTabBtn:SetScript("OnClick", function()
    state.activeTab = "trends"
    refreshUI()
  end)

  ui.layerSwapTabBtn = createStyledButton(ui.tabBar, 96, 26, L["LayerSwap"], "tabInactive")
  ui.layerSwapTabBtn:SetPoint("LEFT", ui.trendsTabBtn, "RIGHT", 6, 0)
  ui.layerSwapTabBtn:SetScript("OnClick", function()
    state.activeTab = "layerswap"
    refreshUI()
  end)

  -- Live Counter Panel
  ui.livePanel = CreateFrame("Frame", nil, f)
  ui.livePanel:SetPoint("TOPLEFT", ui.contentAnchor, "TOPLEFT", 0, 0)
  ui.livePanel:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -12, 12)

  local filters = {
    { id = "all", label = L["All"], width = 44 },
    { id = "collected", label = L["Collected"], width = 72 },
    { id = "herb", label = L["Herbs"], width = 58, skill = "herbalism" },
    { id = "ore", label = L["Ores"], width = 52, skill = "mining" },
    { id = "stone", label = L["Stones"], width = 60, skill = "mining" },
    { id = "gem", label = L["Gems"], width = 54, skill = "mining" },
    { id = "elemental", label = L["Elem"], width = 50, skill = "mining" },
  }
  ui.filterOrder = {}
  local prevBtn = nil
  for _, flt in ipairs(filters) do
    local btn = createStyledButton(ui.livePanel, flt.width, 22, flt.label, "tabInactive")
    if prevBtn then
      btn:SetPoint("LEFT", prevBtn, "RIGHT", 4, 0)
    else
      btn:SetPoint("TOPLEFT", ui.livePanel, "TOPLEFT", 0, 0)
    end
    local fid = flt.id
    btn:SetScript("OnClick", function()
      state.liveFilter = fid
      renderLiveList()
    end)
    ui.filterButtons[fid] = btn
    table.insert(ui.filterOrder, { id = fid, btn = btn, skill = flt.skill })
    prevBtn = btn
  end

  local liveListWrap = createFlatFrame("Frame", nil, ui.livePanel, PALETTE.bgCard, PALETTE.borderSub)
  liveListWrap:SetPoint("TOPLEFT", ui.livePanel, "TOPLEFT", 0, -28)
  liveListWrap:SetPoint("BOTTOMRIGHT", ui.livePanel, "BOTTOMRIGHT", 0, 0)

  local liveScroll = createDarkScrollFrame(liveListWrap, "AWALiveScrollFrame")
  liveScroll:SetPoint("TOPLEFT", liveListWrap, "TOPLEFT", 2, -2)
  liveScroll:SetPoint("BOTTOMRIGHT", liveListWrap, "BOTTOMRIGHT", -2, 2)
  ui.liveScroll = liveScroll
  ui.liveScrollChild = liveScroll.child

  -- Saved Sessions Panel
  ui.sessionsPanel = CreateFrame("Frame", nil, f)
  ui.sessionsPanel:SetPoint("TOPLEFT", ui.contentAnchor, "TOPLEFT", 0, 0)
  ui.sessionsPanel:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -12, 12)
  ui.sessionsPanel:Hide()

  ui.sessionsTopBar = createFlatFrame("Frame", nil, ui.sessionsPanel, PALETTE.bgWell, PALETTE.borderSub)
  ui.sessionsTopBar:SetPoint("TOPLEFT", ui.sessionsPanel, "TOPLEFT", 0, 0)
  ui.sessionsTopBar:SetPoint("TOPRIGHT", ui.sessionsPanel, "TOPRIGHT", 0, 0)
  ui.sessionsTopBar:SetHeight(32)

  ui.sessionsTopLabel = ui.sessionsTopBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  ui.sessionsTopLabel:SetPoint("TOPLEFT", ui.sessionsTopBar, "TOPLEFT", 10, -9)
  ui.sessionsTopLabel:SetText(string.format(L["%d saved sessions"], 0))
  ui.sessionsTopLabel:SetTextColor(PALETTE.textSec[1], PALETTE.textSec[2], PALETTE.textSec[3])

  ui.mergeToggleBtn = createStyledButton(ui.sessionsTopBar, 74, 22, L["Merge"], "slate")
  ui.mergeToggleBtn:SetPoint("TOPRIGHT", ui.sessionsTopBar, "TOPRIGHT", -8, -5)
  ui.mergeToggleBtn:SetScript("OnClick", function()
    ensureSavedDB()
    if AWA.countMergeable() < 2 then return end
    state.editingSessionId = nil
    state.mergeMode = true
    state.mergeSelected = {}
    if ui.mergeEditBox then
      ui.mergeEditBox:SetText(string.format(L["Combined Session #%d"], AWASavedSessionsDB.lastSessionId + 1))
    end
    refreshUI()
  end)

  -- v3.0.0: sort saved sessions by date (newest first) or by Gold/hour
  ui.sessionSortBtn = createStyledButton(ui.sessionsTopBar, 130, 22, L["Sort: Newest"], "slate")
  ui.sessionSortBtn:SetPoint("RIGHT", ui.mergeToggleBtn, "LEFT", -6, 0)
  ui.sessionSortBtn:SetTooltip(L["Switch between newest first and best Gold/hour first"])
  ui.sessionSortBtn:SetScript("OnClick", function()
    local st = getSettings()
    st.sessionSort = (st.sessionSort == "gph") and "date" or "gph"
    refreshUI()
  end)

  ui.mergeCancelBtn = createStyledButton(ui.sessionsTopBar, 58, 22, L["Cancel"], "slate")
  ui.mergeCancelBtn:SetPoint("TOPRIGHT", ui.sessionsTopBar, "TOPRIGHT", -8, -5)
  ui.mergeCancelBtn:SetScript("OnClick", function()
    state.mergeMode = false
    state.mergeSelected = {}
    if ui.mergeEditBox then
      ui.mergeEditBox:ClearFocus()
    end
    refreshUI()
  end)
  ui.mergeCancelBtn:Hide()

  ui.mergeConfirmBtn = createStyledButton(ui.sessionsTopBar, 84, 22, string.format(L["Merge (%d)"], 0), "emerald")
  ui.mergeConfirmBtn:SetPoint("RIGHT", ui.mergeCancelBtn, "LEFT", -4, 0)
  ui.mergeConfirmBtn:SetScript("OnClick", function()
    mergeSelectedSessions(ui.mergeEditBox and ui.mergeEditBox:GetText() or "")
  end)
  ui.mergeConfirmBtn:Hide()

  ui.mergeNameWrap = createFlatFrame("Frame", nil, ui.sessionsTopBar, PALETTE.bgApp, PALETTE.borderAmb)
  ui.mergeNameWrap:SetPoint("TOPLEFT", ui.sessionsTopBar, "TOPLEFT", 10, -32)
  ui.mergeNameWrap:SetPoint("TOPRIGHT", ui.sessionsTopBar, "TOPRIGHT", -10, -32)
  ui.mergeNameWrap:SetHeight(24)
  ui.mergeNameWrap:Hide()

  ui.mergeEditBox = CreateFrame("EditBox", "AWAMergeNameEditBox", ui.mergeNameWrap)
  ui.mergeEditBox:SetAllPoints()
  ui.mergeEditBox:SetFontObject("ChatFontNormal")
  ui.mergeEditBox:SetTextColor(PALETTE.textPri[1], PALETTE.textPri[2], PALETTE.textPri[3])
  ui.mergeEditBox:SetTextInsets(8, 8, 0, 0)
  ui.mergeEditBox:SetAutoFocus(false)
  ui.mergeEditBox:SetScript("OnEnterPressed", function(self)
    mergeSelectedSessions(self:GetText())
  end)
  ui.mergeEditBox:SetScript("OnEscapePressed", function(self)
    self:ClearFocus()
  end)

  local sessionsScroll = createDarkScrollFrame(ui.sessionsPanel, "AWASessionsScrollFrame")
  sessionsScroll:SetPoint("TOPLEFT", ui.sessionsTopBar, "BOTTOMLEFT", 0, -6)
  sessionsScroll:SetPoint("BOTTOMRIGHT", ui.sessionsPanel, "BOTTOMRIGHT", 0, 0)
  ui.sessionsScroll = sessionsScroll
  ui.sessionsScrollChild = sessionsScroll.child

  -- History Panel (Auto-saved up to 50)
  ui.historyPanel = CreateFrame("Frame", nil, f)
  ui.historyPanel:SetPoint("TOPLEFT", ui.contentAnchor, "TOPLEFT", 0, 0)
  ui.historyPanel:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -12, 12)
  ui.historyPanel:Hide()

  local historyScroll = createDarkScrollFrame(ui.historyPanel, "AWAHistoryScrollFrame")
  historyScroll:SetAllPoints()
  ui.historyScroll = historyScroll
  ui.historyScrollChild = historyScroll.child

  -- LayerSwap Settings & Console Panel (4th Tab)
  ui.layerSwapPanel = CreateFrame("Frame", nil, f)
  ui.layerSwapPanel:SetPoint("TOPLEFT", ui.contentAnchor, "TOPLEFT", 0, 0)
  ui.layerSwapPanel:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -12, 12)
  ui.layerSwapPanel:Hide()

  local lsScroll = createDarkScrollFrame(ui.layerSwapPanel, "AWALayerSwapScrollFrame")
  lsScroll:SetAllPoints()
  ui.layerSwapScroll = lsScroll
  ui.layerSwapScrollChild = lsScroll.child

  local lsParent = lsScroll.child
  local statusCard = createFlatFrame("Frame", nil, lsParent, PALETTE.bgWell, PALETTE.borderSub)
  statusCard:SetSize(CONTENT_W, 114)
  followWidth(statusCard)
  statusCard:SetPoint("TOPLEFT", lsParent, "TOPLEFT", 0, 0)

  local lsCardTitle = statusCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  lsCardTitle:SetPoint("TOPLEFT", statusCard, "TOPLEFT", 12, -10)
  lsCardTitle:SetText(L["LayerSwap Hub Console (Addon Proxy)"])
  lsCardTitle:SetTextColor(PALETTE.amberText[1], PALETTE.amberText[2], PALETTE.amberText[3])

  ui.lsTabStateText = statusCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  ui.lsTabStateText:SetPoint("TOPLEFT", lsCardTitle, "BOTTOMLEFT", 0, -4)
  followWidth(ui.lsTabStateText, -24)
  ui.lsTabStateText:SetJustifyH("LEFT")
  ui.lsTabStateText:SetTextColor(PALETTE.textSec[1], PALETTE.textSec[2], PALETTE.textSec[3])

  ui.lsTabSwapsText = statusCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  ui.lsTabSwapsText:SetPoint("TOPLEFT", ui.lsTabStateText, "BOTTOMLEFT", 0, -8)
  ui.lsTabSwapsText:SetTextColor(PALETTE.emeraldTxt[1], PALETTE.emeraldTxt[2], PALETTE.emeraldTxt[3])

  ui.lsTabTimerText = statusCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  ui.lsTabTimerText:SetPoint("LEFT", ui.lsTabSwapsText, "RIGHT", 16, 0)
  ui.lsTabTimerText:SetTextColor(PALETTE.amberText[1], PALETTE.amberText[2], PALETTE.amberText[3])

  ui.lsTabSwapBtn = createStyledButton(statusCard, 96, 26, L["SWAP"], "emerald")
  ui.lsTabSwapBtn:SetPoint("BOTTOMLEFT", statusCard, "BOTTOMLEFT", 12, 10)
  ui.lsTabSwapBtn:SetScript("OnClick", executeLayerSwap)
  ui.lsTabSwapBtn:SetTooltip(function() return getLayerSwapStatus().tooltip end)

  -- buttons that would CHANGE LayerSwap settings are opt-in (Settings > LayerSwap)
  local function writeTip()
    if layerSwapWritesAllowed(true) then return nil end
    return L["Off: turn on 'Allow changing LayerSwap settings' in AWA Settings > LayerSwap, or use /ls."]
  end

  ui.lsTabHostBtn = createStyledButton(statusCard, 96, 26, L["Host: ON"], "emerald")
  ui.lsTabHostBtn:SetTooltip(writeTip)
  ui.lsTabHostBtn:SetPoint("LEFT", ui.lsTabSwapBtn, "RIGHT", 6, 0)
  ui.lsTabHostBtn:SetScript("OnClick", toggleLayerSwapHost)

  ui.lsTabGuildBtn = createStyledButton(statusCard, 92, 26, L["Ask Guild"], "slate")
  ui.lsTabGuildBtn:SetPoint("LEFT", ui.lsTabHostBtn, "RIGHT", 6, 0)
  ui.lsTabGuildBtn:SetScript("OnClick", askLayerSwapGuild)

  ui.lsTabOpenBtn = createStyledButton(statusCard, 96, 26, L["Open /ls"], "slate")
  ui.lsTabOpenBtn:SetPoint("LEFT", ui.lsTabGuildBtn, "RIGHT", 6, 0)
  ui.lsTabOpenBtn:SetScript("OnClick", openLayerSwapPanel)

  local settingsCard = createFlatFrame("Frame", nil, lsParent, PALETTE.bgWell, PALETTE.borderSub)
  settingsCard:SetPoint("TOPLEFT", statusCard, "BOTTOMLEFT", 0, -8)

  local settingsHeader = settingsCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  settingsHeader:SetPoint("TOPLEFT", settingsCard, "TOPLEFT", 12, -10)
  settingsHeader:SetText(L["LayerSwap Settings (Synced with LayerSwapDB)"])
  settingsHeader:SetTextColor(PALETTE.amberText[1], PALETTE.amberText[2], PALETTE.amberText[3])

  local lsOptionDefs = {
    { kind = "check", key = "Host", label = L["Host swaps for others"], desc = L["Invites askers while solo (/ls host)"] },
    { kind = "check", key = "CombatPause", label = L["Pause hosting in combat"], desc = L["No invites during combat and rest cooldown"] },
    { kind = "check", key = "SkipNear", label = L["Skip askers near you"], desc = L["Avoid inviting players onto your farming spot"] },
    { kind = "slider", key = "SkipNearDistance", label = L["Nearby skip distance"], desc = L["Minimum distance before inviting askers"], minV = 50, maxV = 200, step = 10, defaultVal = 150, unit = " yd" },
    { kind = "check", key = "AutoLeave", label = L["Auto leave swap group"], desc = L["Leaves the host's group 6s after swapping"] },
    { kind = "check", key = "GuildLast", label = L["Ask your guild last"], desc = L["Only asks guild chat if zone search has no host"] },
    { kind = "check", key = "SelfRead", label = L["Read layer automatically"], desc = L["Briefly flashes nameplates to read layer ID"] },
    { kind = "check", key = "SwapLines", label = L["Swap lines in chat"], desc = L["Show system invite/group lines during swaps"] },
    { kind = "check", key = "MiniBar", label = L["LayerSwap mini bar"], desc = L["Show LayerSwap's floating status line"] },
    { kind = "check", key = "MiniSwap", label = L["Mini bar swap button"], desc = L["Click LayerSwap's mini bar logo to swap"] },
    { kind = "check", key = "Minimap", label = L["Minimap button"], desc = L["Show LayerSwap minimap icon"] },
    { kind = "slider", key = "PanelBackground", label = L["LayerSwap panel opacity"], desc = L["Opacity of LayerSwap's native window"], minV = 0, maxV = 100, step = 10, defaultVal = 80, unit = "%" },
  }

  local rowY = -36
  for _, def in ipairs(lsOptionDefs) do
    local row = CreateFrame("Frame", nil, settingsCard)
    row:SetSize(CONTENT_W - 24, 36)
    followWidth(row, -24)
    row:SetPoint("TOPLEFT", settingsCard, "TOPLEFT", 12, rowY)

    local sep = row:CreateTexture(nil, "BORDER")
    sep:SetHeight(1)
    sep:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 0)
    sep:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 0, 0)
    sep:SetColorTexture(PALETTE.borderSub[1], PALETTE.borderSub[2], PALETTE.borderSub[3], 0.6)

    local lbl = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    lbl:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -4)
    lbl:SetText(def.label)
    lbl:SetTextColor(PALETTE.textPri[1], PALETTE.textPri[2], PALETTE.textPri[3])

    local desc = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    desc:SetPoint("TOPLEFT", lbl, "BOTTOMLEFT", 0, -2)
    desc:SetText(def.desc)
    desc:SetTextColor(PALETTE.textMuted[1], PALETTE.textMuted[2], PALETTE.textMuted[3])

    if def.kind == "check" then
      local key = def.key
      local btn = createStyledButton(row, 54, 22, L["OFF"], "slate")
      btn:SetPoint("RIGHT", row, "RIGHT", 0, 0)
      btn:SetTooltip(writeTip)
      btn:SetScript("OnClick", function()
        clickLayerSwapOptionCheck(key)
      end)
      table.insert(ui.lsOptionRows, { kind = "check", key = key, btn = btn })
    else
      local key, minV, maxV, step = def.key, def.minV, def.maxV, def.step
      local plusBtn = createStyledButton(row, 24, 22, "+", "slate")
      plusBtn:SetPoint("RIGHT", row, "RIGHT", 0, 0)
      plusBtn:SetTooltip(writeTip)
      plusBtn:SetScript("OnClick", function()
        stepLayerSwapOptionSlider(key, step, minV, maxV)
      end)

      local valText = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
      valText:SetPoint("RIGHT", plusBtn, "LEFT", -6, 0)
      valText:SetWidth(46)
      valText:SetJustifyH("CENTER")
      valText:SetTextColor(PALETTE.amberText[1], PALETTE.amberText[2], PALETTE.amberText[3])

      local minusBtn = createStyledButton(row, 24, 22, "-", "slate")
      minusBtn:SetPoint("RIGHT", valText, "LEFT", -6, 0)
      minusBtn:SetTooltip(writeTip)
      minusBtn:SetScript("OnClick", function()
        stepLayerSwapOptionSlider(key, -step, minV, maxV)
      end)

      table.insert(ui.lsOptionRows, {
        kind = "slider",
        key = key,
        defaultVal = def.defaultVal,
        unit = def.unit,
        valText = valText,
        minusBtn = minusBtn,
        plusBtn = plusBtn,
      })
    end

    rowY = rowY - 38
  end

  ui.lsTabResetBtn = createStyledButton(settingsCard, 200, 24, L["Reset LayerSwap Defaults"], "slate")
  ui.lsTabResetBtn:SetPoint("TOPLEFT", settingsCard, "TOPLEFT", 12, rowY - 8)
  ui.lsTabResetBtn:SetTooltip(writeTip)
  ui.lsTabResetBtn:SetScript("OnClick", resetLayerSwapDefaults)

  local settingsCardHeight = math.abs(rowY) + 46
  settingsCard:SetSize(CONTENT_W, settingsCardHeight)
  followWidth(settingsCard)
  lsParent:SetHeight(114 + 8 + settingsCardHeight + 12)

  -- v2.0.0: Smelting Calculator + Trends panels (AWA_Market.lua)
  if AWA.Market and AWA.Market.build then AWA.Market.build(f) end

  f:SetScript("OnShow", function()
    if refreshUI then refreshUI() end
  end)

  ui.frame = f
  local st = getSettings()
  applyBackgroundOpacity(st.bgOpacity)
  f:SetScale(math.max(0.5, math.min(2, (tonumber(st.windowScale) or 100) / 100)))
  return f
end

-- =====================================================================
-- Note editor (shared by the live session, History and Saved Sessions)
-- =====================================================================
local function createNoteEditor()
  if ui.noteFrame then return ui.noteFrame end
  local nf = createFlatFrame("Frame", "AWANoteFrame", UIParent, PALETTE.bgApp, PALETTE.borderAmb, true)
  nf:SetSize(380, 134)
  nf:SetPoint("CENTER", UIParent, "CENTER", 0, 140)
  nf:SetFrameStrata("FULLSCREEN_DIALOG")
  nf:SetMovable(true)
  nf:EnableMouse(true)
  nf:RegisterForDrag("LeftButton")
  nf:SetScript("OnDragStart", nf.StartMoving)
  nf:SetScript("OnDragStop", nf.StopMovingOrSizing)
  nf:SetClampedToScreen(true)
  nf:Hide()
  if UISpecialFrames then table.insert(UISpecialFrames, "AWANoteFrame") end

  nf.title = nf:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  nf.title:SetPoint("TOPLEFT", nf, "TOPLEFT", 12, -10)
  nf.title:SetText(L["Session Note"])
  nf.title:SetTextColor(PALETTE.amberText[1], PALETTE.amberText[2], PALETTE.amberText[3])

  nf.subtitle = nf:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  nf.subtitle:SetPoint("TOPLEFT", nf.title, "BOTTOMLEFT", 0, -3)
  nf.subtitle:SetWidth(356)
  nf.subtitle:SetWordWrap(false)
  nf.subtitle:SetJustifyH("LEFT")
  nf.subtitle:SetTextColor(PALETTE.textSec[1], PALETTE.textSec[2], PALETTE.textSec[3])

  local wrap = createFlatFrame("Frame", nil, nf, PALETTE.bgWell, PALETTE.borderAmb, true)
  wrap:SetSize(356, 28)
  wrap:SetPoint("TOPLEFT", nf, "TOPLEFT", 12, -46)

  local eb = CreateFrame("EditBox", "AWANoteEditBox", wrap)
  eb:SetAllPoints()
  eb:SetFontObject("ChatFontNormal")
  eb:SetTextColor(PALETTE.textPri[1], PALETTE.textPri[2], PALETTE.textPri[3])
  eb:SetTextInsets(8, 8, 0, 0)
  eb:SetAutoFocus(false)
  eb:SetMaxLetters(NOTE_MAX_LETTERS)
  nf.editBox = eb

  nf.counter = nf:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  nf.counter:SetPoint("TOPRIGHT", wrap, "BOTTOMRIGHT", 0, -5)
  nf.counter:SetText(string.format("0/%d", NOTE_MAX_LETTERS))

  local hint = nf:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  hint:SetPoint("TOPLEFT", wrap, "BOTTOMLEFT", 0, -5)
  hint:SetText(L["Enter = save, Esc = cancel"])
  hint:SetTextColor(PALETTE.textMuted[1], PALETTE.textMuted[2], PALETTE.textMuted[3])

  local function saveAndClose()
    setNoteFor(nf.kind, nf.id, eb:GetText())
    eb:ClearFocus()
    nf:Hide()
  end

  eb:SetScript("OnTextChanged", function(self)
    local n = (self.GetNumLetters and self:GetNumLetters()) or string.len(self:GetText() or "")
    nf.counter:SetText(string.format("%d/%d", n, NOTE_MAX_LETTERS))
    if n >= NOTE_MAX_LETTERS - 10 then
      nf.counter:SetTextColor(PALETTE.amberText[1], PALETTE.amberText[2], PALETTE.amberText[3])
    else
      nf.counter:SetTextColor(PALETTE.textMuted[1], PALETTE.textMuted[2], PALETTE.textMuted[3])
    end
  end)
  eb:SetScript("OnEnterPressed", saveAndClose)
  eb:SetScript("OnEscapePressed", function(self)
    self:ClearFocus()
    nf:Hide()
  end)

  local cancelBtn = createStyledButton(nf, 64, 24, L["Cancel"], "slate")
  cancelBtn:SetPoint("BOTTOMRIGHT", nf, "BOTTOMRIGHT", -12, 10)
  cancelBtn:SetScript("OnClick", function()
    eb:ClearFocus()
    nf:Hide()
  end)

  local clearBtn = createStyledButton(nf, 60, 24, L["Clear"], "dangerHover")
  clearBtn:SetPoint("RIGHT", cancelBtn, "LEFT", -6, 0)
  clearBtn:SetScript("OnClick", function()
    eb:SetText("")
    eb:SetFocus()
  end)

  local saveBtn = createStyledButton(nf, 70, 24, L["Save"], "emerald")
  saveBtn:SetPoint("RIGHT", clearBtn, "LEFT", -6, 0)
  saveBtn:SetScript("OnClick", saveAndClose)

  ui.noteFrame = nf
  return nf
end

openNoteEditor = function(kind, id, title)
  local nf = createNoteEditor()
  nf.kind, nf.id = kind, id
  nf.subtitle:SetText(title or "")
  nf.editBox:SetText(getNoteFor(kind, id))
  nf:Show()
  nf:Raise()
  nf.editBox:SetFocus()
  nf.editBox:HighlightText()
end

-- =====================================================================
-- Start-session reminder popup
-- =====================================================================
local REMINDER_VISIBLE_SECONDS = 30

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

local function createReminderFrame()
  if ui.reminderFrame then return ui.reminderFrame end
  local rf = createFlatFrame("Frame", "AWAReminderFrame", UIParent, PALETTE.bgApp, PALETTE.borderAmb, true)
  rf:SetSize(330, 84)
  rf:SetPoint("TOP", UIParent, "TOP", 0, -140)
  rf:SetFrameStrata("DIALOG")
  rf:SetMovable(true)
  rf:EnableMouse(true)
  rf:RegisterForDrag("LeftButton")
  rf:SetScript("OnDragStart", rf.StartMoving)
  rf:SetScript("OnDragStop", rf.StopMovingOrSizing)
  rf:SetClampedToScreen(true)
  rf:Hide()

  rf.icon = rf:CreateTexture(nil, "ARTWORK")
  rf.icon:SetSize(34, 34)
  rf.icon:SetPoint("TOPLEFT", rf, "TOPLEFT", 10, -10)
  rf.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

  rf.title = rf:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  rf.title:SetPoint("TOPLEFT", rf.icon, "TOPRIGHT", 10, 0)
  rf.title:SetText("AWA")
  rf.title:SetTextColor(PALETTE.amberText[1], PALETTE.amberText[2], PALETTE.amberText[3])

  rf.text = rf:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  rf.text:SetPoint("TOPLEFT", rf.title, "BOTTOMLEFT", 0, -4)
  rf.text:SetWidth(266)
  rf.text:SetJustifyH("LEFT")

  rf.dismissBtn = createStyledButton(rf, 74, 22, L["Dismiss"], "slate")
  rf.dismissBtn:SetPoint("BOTTOMRIGHT", rf, "BOTTOMRIGHT", -10, 10)
  rf.dismissBtn:SetScript("OnClick", function() rf:Hide() end)

  rf.startBtn = createStyledButton(rf, 74, 22, L["Start"], "emerald")
  rf.startBtn:SetPoint("RIGHT", rf.dismissBtn, "LEFT", -6, 0)
  rf.startBtn:SetScript("OnClick", reminderStartAction)

  rf:SetScript("OnUpdate", function(self)
    if self.expireAt and GetTime() > self.expireAt then
      self:Hide()
    end
  end)

  ui.reminderFrame = rf
  return rf
end

local function showReminderPopup(skill)
  local rf = createReminderFrame()
  if skill == "herbalism" then
    rf.icon:SetTexture("Interface\\Icons\\INV_Misc_Flower_02")
  else
    rf.icon:SetTexture("Interface\\Icons\\Trade_Mining")
  end
  if state.isRunning and state.isPaused then
    rf.title:SetText(L["AWA session paused"])
    rf.text:SetText(L["You are gathering while the timer is paused – resume it?"])
    rf.startBtn:SetLabel(L["Resume"])
  else
    rf.title:SetText(L["No AWA session running"])
    rf.text:SetText(L["No AWA session running – start one?"])
    rf.startBtn:SetLabel(L["Start"])
  end
  rf.expireAt = GetTime() + REMINDER_VISIBLE_SECONDS
  rf:Show()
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
  if ui.reminderFrame and ui.reminderFrame:IsShown() then return end
  local now = time()
  local cooldown = math.max(1, tonumber(st.reminderCooldownMin) or 5) * 60
  local last = tonumber(AWASavedSessionsDB.reminderLastAt) or 0
  if now - last < cooldown then return end
  AWASavedSessionsDB.reminderLastAt = now
  showReminderPopup(skill)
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

-- =====================================================================
-- Settings window (cog button): parent window with sub-tabs
-- =====================================================================
local SETTINGS_TABS = {
  { id = "general", label = L["General"] },
  { id = "tracking", label = L["Tracking"] },
  { id = "reminder", label = L["Reminder"] },
  { id = "layerswap", label = L["LayerSwap"] },
  { id = "appearance", label = L["Appearance"] },
  { id = "market", label = L["AH & Smelting"] },
  { id = "about", label = L["About"] },
}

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
  "editingSessionId", "activeHistoryId", "mergeMode", "mergeSelected", "expandedPlans",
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
      return false, L["Pause or stop your session first, then turn on demo mode."]
    end
    if AWA.Pricing and AWA.Pricing.isScanning() then
      return false, L["Wait until the AH scan is done, then turn on demo mode."]
    end
    persistActiveRunState()
    demo.realDB = AWASavedSessionsDB
    demo.saved = {}
    for _, k in ipairs(DEMO_STATE_KEYS) do demo.saved[k] = state[k] end
    AWASavedSessionsDB = buildDemoDB(demo.realDB)
    demo.on = true
    state.sessionCounts, state.mergeSelected, state.expandedPlans = {}, {}, {}
    state.sessionPlaces = {}
    state.mergeMode, state.selectedSessionId, state.editingSessionId = false, nil, nil
    restoreActiveRunState()
    state.lsLastMoveEpoch, state.lsLastMoveCount = nil, nil
    say(L["Demo mode is on. AWA shows made-up data, and nothing you do now is saved."])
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
    say(L["Demo mode is off. Your own data is back."])
  end
  bumpPricing()
  if ui.frame and refreshUI then refreshUI() end
  if ui.refreshSettingsPanel then ui.refreshSettingsPanel() end
  return true
end

-------------------------------------------------------------------------------
-- v2.1.0: Minimap button (left-click: open or close, right-click: settings, drag: move)
-------------------------------------------------------------------------------
local function placeMinimap()
  local b = ui.minimap
  if not b or not Minimap then return end
  local a = math.rad(tonumber(getSettings().minimapAngle) or 200)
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
  icon:SetTexture(ICON_TEXTURE)
  icon:SetSize(18, 18)
  icon:SetPoint("TOPLEFT", 7, -6)
  local border = b:CreateTexture(nil, "OVERLAY")
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  border:SetSize(53, 53)
  border:SetPoint("TOPLEFT")
  b:SetScript("OnClick", function(_, button)
    if button == "RightButton" then
      if ui.toggleSettings then ui.toggleSettings(true) end
    elseif AWA.toggleMain then
      AWA.toggleMain()
    end
  end)
  b:SetScript("OnDragStart", function(self)
    self:SetScript("OnUpdate", function()
      local mx, my = Minimap:GetCenter()
      local px, py = GetCursorPosition()
      local scale = Minimap:GetEffectiveScale()
      getSettings().minimapAngle = math.deg(math.atan2(py / scale - my, px / scale - mx)) % 360
      placeMinimap()
    end)
  end)
  b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("AWA — Azeroth Weighing & Assay", 1, 0.82, 0)
    local line
    if state.isRunning then
      local total = getTotalCollected()
      line = string.format(L["Session %s  ·  %d gathered"], formatDuration(getElapsedSeconds()), total)
      if state.isPaused then line = line .. "  ·  " .. L["paused"] end
    else
      line = L["No session running"]
    end
    if demo.on then line = line .. "  ·  " .. L["demo mode"] end
    GameTooltip:AddLine(line, 1, 1, 1)
    GameTooltip:AddLine(L["Left-click: open"], 0.8, 0.8, 0.8)
    GameTooltip:AddLine(L["Right-click: settings"], 0.8, 0.8, 0.8)
    GameTooltip:AddLine(L["Drag: move the button"], 0.6, 0.6, 0.6)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  ui.minimap = b
  placeMinimap()
end

local function applyMinimap()
  buildMinimap()
  if not ui.minimap then return end
  if getSettings().minimap ~= false then
    ui.minimap:Show()
    placeMinimap()
  else
    ui.minimap:Hide()
  end
end

local function applyAllSettings()
  local st = getSettings()
  bumpPricing()
  if AWA.Pricing then AWA.Pricing.prune() end
  applyBackgroundOpacity(st.bgOpacity)
  applyMinimap()
  if UISpecialFrames and ui.frame then
    local idx
    for i, name in ipairs(UISpecialFrames) do if name == "AWAMainFrame" then idx = i end end
    if st.escCloses ~= false and not idx then
      table.insert(UISpecialFrames, "AWAMainFrame")
    elseif st.escCloses == false and idx then
      table.remove(UISpecialFrames, idx)
    end
  end
  if ui.frame then
    ui.frame:SetScale(math.max(0.5, math.min(2, (tonumber(st.windowScale) or 100) / 100)))
  end
  if not isLayerSwapIntegrationOn() and state.activeTab == "layerswap" then
    state.activeTab = "live"
  end
  if ui.frame and refreshUI then
    refreshUI()
  elseif ui.refreshSettingsPanel then
    ui.refreshSettingsPanel()
  end
end

local function createSettingsFrame()
  if ui.settingsFrame then return ui.settingsFrame end
  local sf = createFlatFrame("Frame", "AWASettingsFrame", UIParent, PALETTE.bgApp, PALETTE.borderMid, true)
  sf:SetSize(640, 640) -- v2.1.0: wider, room for the About tab; v3.0.0: taller for the auto-scan row
  if ui.frame then
    sf:SetPoint("TOPLEFT", ui.frame, "TOPRIGHT", 6, 0)
  else
    sf:SetPoint("CENTER")
  end
  sf:SetFrameStrata("DIALOG")
  sf:SetToplevel(true)
  sf:SetMovable(true)
  sf:EnableMouse(true)
  sf:RegisterForDrag("LeftButton")
  sf:SetScript("OnDragStart", sf.StartMoving)
  sf:SetScript("OnDragStop", sf.StopMovingOrSizing)
  sf:SetClampedToScreen(true)
  sf:Hide()
  if UISpecialFrames then table.insert(UISpecialFrames, "AWASettingsFrame") end
  addLookBorder(sf)

  local header = createFlatFrame("Frame", nil, sf, PALETTE.bgHeader, PALETTE.borderSub, true)
  header:SetPoint("TOPLEFT", sf, "TOPLEFT", 1, -1)
  header:SetPoint("TOPRIGHT", sf, "TOPRIGHT", -1, -1)
  header:SetHeight(34)

  local title = header:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("LEFT", header, "LEFT", 12, 0)
  title:SetText(L["AWA Settings"])
  title:SetTextColor(PALETTE.amberText[1], PALETTE.amberText[2], PALETTE.amberText[3])

  local closeBtn = createStyledButton(header, 24, 24, "X", "dangerHover")
  closeBtn:SetPoint("RIGHT", header, "RIGHT", -6, 0)
  closeBtn:SetScript("OnClick", function() sf:Hide() end)

  local ver = header:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  ver:SetPoint("RIGHT", closeBtn, "LEFT", -8, 0)
  ver:SetText("v" .. AWA_VERSION)
  ver:SetTextColor(PALETTE.textMuted[1], PALETTE.textMuted[2], PALETTE.textMuted[3])

  -- Logo row (60px) between the header and the tabs
  local logoRow = CreateFrame("Frame", nil, sf)
  logoRow:SetPoint("TOPLEFT", sf, "TOPLEFT", 1, -35)
  logoRow:SetPoint("TOPRIGHT", sf, "TOPRIGHT", -1, -35)
  logoRow:SetHeight(60)
  local logo = logoRow:CreateTexture(nil, "ARTWORK")
  logo:SetSize(56, 56)
  logo:SetPoint("LEFT", logoRow, "LEFT", 12, 0)
  logo:SetTexture(LOGO_TEXTURE)
  ui.settingsLogo = logo
  local logoTitle = logoRow:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  logoTitle:SetPoint("LEFT", logo, "RIGHT", 12, 8)
  logoTitle:SetText("AWA")
  logoTitle:SetTextColor(PALETTE.amberText[1], PALETTE.amberText[2], PALETTE.amberText[3])
  local logoSub = logoRow:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  logoSub:SetPoint("TOPLEFT", logoTitle, "BOTTOMLEFT", 0, -3)
  logoSub:SetText(L["Azeroth Weighing & Assay"])
  logoSub:SetTextColor(PALETTE.textSec[1], PALETTE.textSec[2], PALETTE.textSec[3])

  local content = createFlatFrame("Frame", nil, sf, PALETTE.bgWell, PALETTE.borderSub, true)
  content:SetPoint("TOPLEFT", sf, "TOPLEFT", 12, -134)
  content:SetPoint("BOTTOMRIGHT", sf, "BOTTOMRIGHT", -12, 12)

  local tabButtons, panels, rows = {}, {}, {}
  local prev = nil
  for _, tab in ipairs(SETTINGS_TABS) do
    local b = createStyledButton(sf, 78, 24, tab.label, "tabInactive")
    -- v2.2.0: each tab is as wide as its label, so long names (and German ones) fit
    local textW = tonumber(b.label:GetStringWidth()) or 0
    b:SetWidth(math.max(64, math.ceil(textW) + 18))
    if prev then
      b:SetPoint("LEFT", prev, "RIGHT", 4, 0)
    else
      b:SetPoint("TOPLEFT", sf, "TOPLEFT", 12, -102)
    end
    local tid = tab.id
    b:SetScript("OnClick", function()
      state.settingsTab = tid
      if ui.refreshSettingsPanel then ui.refreshSettingsPanel() end
    end)
    tabButtons[tid] = b
    prev = b
    local p = CreateFrame("Frame", nil, content)
    p:SetAllPoints()
    p:Hide()
    panels[tid] = p
  end

  local ROW_W = 592
  local function newRow(panel, y, label, desc, height)
    local row = CreateFrame("Frame", nil, panel)
    row:SetSize(ROW_W, height or 40)
    row:SetPoint("TOPLEFT", panel, "TOPLEFT", 12, y)
    local sep = row:CreateTexture(nil, "BORDER")
    sep:SetHeight(1)
    sep:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 0)
    sep:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 0, 0)
    sep:SetColorTexture(PALETTE.borderSub[1], PALETTE.borderSub[2], PALETTE.borderSub[3], 0.6)
    local lbl = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    lbl:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -5)
    lbl:SetText(label)
    lbl:SetTextColor(PALETTE.textPri[1], PALETTE.textPri[2], PALETTE.textPri[3])
    if desc then
      local d = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
      d:SetPoint("TOPLEFT", lbl, "BOTTOMLEFT", 0, -3)
      d:SetWidth(ROW_W - 140)
      d:SetJustifyH("LEFT")
      d:SetText(desc)
      d:SetTextColor(PALETTE.textMuted[1], PALETTE.textMuted[2], PALETTE.textMuted[3])
    end
    return row
  end

  local function addToggle(panel, y, label, desc, key)
    local row = newRow(panel, y, label, desc)
    local btn = createStyledButton(row, 54, 22, L["OFF"], "slate")
    btn:SetPoint("RIGHT", row, "RIGHT", 0, 0)
    btn:SetScript("OnClick", function()
      local st = getSettings()
      st[key] = (st[key] == false)
      applyAllSettings()
    end)
    table.insert(rows, function()
      local on = getSettings()[key] ~= false
      btn:SetLabel(on and L["ON"] or L["OFF"])
      btn:SetVariant(on and "emerald" or "slate")
    end)
  end

  -- v2.1.0: toggle that is not a saved setting (demo mode)
  local function addCustomToggle(panel, y, label, desc, getFn, setFn)
    local row = newRow(panel, y, label, desc)
    local btn = createStyledButton(row, 54, 22, L["OFF"], "slate")
    btn:SetPoint("RIGHT", row, "RIGHT", 0, 0)
    btn:SetScript("OnClick", function() setFn(not getFn()) end)
    table.insert(rows, function()
      local on = getFn()
      btn:SetLabel(on and L["ON"] or L["OFF"])
      btn:SetVariant(on and "emerald" or "slate")
    end)
  end

  local function addStepper(panel, y, label, desc, key, minV, maxV, step, unit, fmt)
    local row = newRow(panel, y, label, desc)
    local plus = createStyledButton(row, 24, 22, "+", "slate")
    plus:SetPoint("RIGHT", row, "RIGHT", 0, 0)
    local val = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    val:SetPoint("RIGHT", plus, "LEFT", -6, 0)
    val:SetWidth(54)
    val:SetJustifyH("CENTER")
    val:SetTextColor(PALETTE.amberText[1], PALETTE.amberText[2], PALETTE.amberText[3])
    local minus = createStyledButton(row, 24, 22, "-", "slate")
    minus:SetPoint("RIGHT", val, "LEFT", -6, 0)
    local function stepBy(d)
      local st = getSettings()
      local v = (tonumber(st[key]) or minV) + d
      st[key] = math.max(minV, math.min(maxV, v))
      applyAllSettings()
    end
    plus:SetScript("OnClick", function() stepBy(step) end)
    minus:SetScript("OnClick", function() stepBy(-step) end)
    table.insert(rows, function()
      local v = tonumber(getSettings()[key]) or minV
      val:SetText(fmt and fmt(v) or (tostring(v) .. (unit and L[unit] or "")))
      minus:SetActiveEnabled(v > minV)
      plus:SetActiveEnabled(v < maxV)
    end)
  end

  local function addSlider(panel, y, label, desc, key, minV, maxV, step, unit)
    local row = newRow(panel, y, label, desc, 62)
    local val = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    val:SetPoint("TOPRIGHT", row, "TOPRIGHT", 0, -5)
    val:SetTextColor(PALETTE.amberText[1], PALETTE.amberText[2], PALETTE.amberText[3])

    local minus = createStyledButton(row, 22, 18, "-", "slate")
    minus:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 8)
    local plus = createStyledButton(row, 22, 18, "+", "slate")
    plus:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 0, 8)

    local track = createFlatFrame("Frame", nil, row, PALETTE.bgApp, PALETTE.borderMid, true)
    track:SetHeight(8)
    track:SetPoint("LEFT", minus, "RIGHT", 10, 0)
    track:SetPoint("RIGHT", plus, "LEFT", -10, 0)

    local slider = CreateFrame("Slider", nil, row)
    slider:SetOrientation("HORIZONTAL")
    slider:SetPoint("LEFT", track, "LEFT", 0, 0)
    slider:SetPoint("RIGHT", track, "RIGHT", 0, 0)
    slider:SetHeight(18)
    slider:SetMinMaxValues(minV, maxV)
    slider:SetValueStep(step)
    if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(true) end
    slider:EnableMouse(true)
    local thumb = slider:CreateTexture(nil, "OVERLAY")
    thumb:SetSize(10, 16)
    thumb:SetColorTexture(PALETTE.amberText[1], PALETTE.amberText[2], PALETTE.amberText[3], 0.95)
    slider:SetThumbTexture(thumb)

    local updating = false
    slider:SetScript("OnValueChanged", function(_, value)
      if updating then return end
      local v = math.floor((value / step) + 0.5) * step
      v = math.max(minV, math.min(maxV, v))
      local st = getSettings()
      if st[key] ~= v then
        st[key] = v
        applyAllSettings()
      end
    end)
    local function stepBy(d)
      local st = getSettings()
      st[key] = math.max(minV, math.min(maxV, (tonumber(st[key]) or maxV) + d))
      applyAllSettings()
    end
    plus:SetScript("OnClick", function() stepBy(step) end)
    minus:SetScript("OnClick", function() stepBy(-step) end)
    table.insert(rows, function()
      local v = tonumber(getSettings()[key]) or maxV
      val:SetText(tostring(v) .. (unit and L[unit] or ""))
      updating = true
      slider:SetValue(v)
      updating = false
    end)
  end

  local function addButton(panel, y, label, desc, btnText, onClick)
    local row = newRow(panel, y, label, desc)
    local btn = createStyledButton(row, 74, 22, btnText, "slate")
    btn:SetPoint("RIGHT", row, "RIGHT", 0, 0)
    btn:SetScript("OnClick", onClick)
    return btn
  end

  local function addInfo(panel, y, textFn)
    local fs = panel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    fs:SetPoint("TOPLEFT", panel, "TOPLEFT", 12, y)
    fs:SetWidth(ROW_W)
    fs:SetJustifyH("LEFT")
    fs:SetTextColor(PALETTE.textSec[1], PALETTE.textSec[2], PALETTE.textSec[3])
    if type(textFn) == "function" then
      table.insert(rows, function() fs:SetText(textFn()) end)
    else
      fs:SetText(textFn)
    end
  end

  -- General
  local p = panels.general
  addToggle(p, -10, L["Button click feedback"], L["Slight pressed look on every AWA button"], "buttonFeedback")
  addToggle(p, -56, L["Lock window position"], L["Stops the AWA window from being dragged"], "lockWindow")
  addToggle(p, -102, L["ESC closes the window"], L["Off = AWA stays open when you press ESC"], "escCloses")
  addToggle(p, -148, L["Minimap button"], L["Left-click opens AWA, right-click opens the settings, drag to move it"], "minimap")
  addCustomToggle(p, -194, L["Demo mode"], L["Shows made-up data for screenshots. Nothing is saved while it is on."],
    isDemoMode, function(on)
      local ok, reason = setDemoMode(on)
      if not ok and reason then say(reason) end
    end)
  -- dangerous: needs two clicks (the first click asks "Sure?" for 4 seconds)
  local resetRow = newRow(p, -240, L["Reset settings"], L["Restore default settings (sessions are kept)"])
  local resetBtn = createStyledButton(resetRow, 140, 22, L["Reset"], "slate")
  resetBtn:SetPoint("RIGHT", resetRow, "RIGHT", 0, 0)
  local resetArmedAt
  resetBtn:SetScript("OnClick", function()
    if resetArmedAt and GetTime() - resetArmedAt <= 4 then
      resetArmedAt = nil
      resetBtn:SetLabel(L["Reset"])
      resetBtn:SetVariant("slate")
      local st = getSettings()
      for k, v in pairs(SETTINGS_DEFAULTS) do st[k] = v end
      applyAllSettings()
      return
    end
    resetArmedAt = GetTime()
    resetBtn:SetLabel(L["Sure? Click again"])
    resetBtn:SetVariant("danger")
    local armed = resetArmedAt
    afterDelay(4, function()
      if resetArmedAt == armed then
        resetArmedAt = nil
        resetBtn:SetLabel(L["Reset"])
        resetBtn:SetVariant("slate")
      end
    end)
  end)
  addInfo(p, -296, string.format(L["AWA v%s  ·  /awa settings opens this window  ·  /awa help lists all commands"], AWA_VERSION))

  -- Tracking
  p = panels.tracking
  addToggle(p, -10, L["Track Mining"], L["Ores, stones, gems, elementals, Forever scarce ores"], "trackMining")
  addToggle(p, -56, L["Track Herbalism"], L["All herbs + Swiftthistle, Wildvine, Forever herbs & seeds"], "trackHerbalism")
  addInfo(p, -112, L["Turned-off professions are not counted, are hidden from the Live list and are ignored by the start reminder. Already saved sessions are not changed."])

  -- Reminder
  p = panels.reminder
  addToggle(p, -10, L["Start-session reminder"], L["Popup when you mine or herb with no session running"], "reminderEnabled")
  addStepper(p, -56, L["Reminder cooldown"], L["Minimum time between two reminders"], "reminderCooldownMin", 1, 60, 1, " min")
  addToggle(p, -102, L["Remind on loot"], L["Also remind when a tracked item is looted"], "reminderOnLoot")
  addButton(p, -148, L["Test the popup"], L["Shows the reminder once (ignores cooldown)"], L["Show"], function()
    showReminderPopup("mining")
  end)
  addInfo(p, -204, L["The reminder never appears in combat and hides itself after 30 seconds."])

  -- LayerSwap
  p = panels.layerswap
  addToggle(p, -10, L["LayerSwap integration"], L["Off = hide ALL LayerSwap UI in AWA (tab, Swap button, swap counter)"], "layerSwapEnabled")
  addToggle(p, -56, L["Allow changing LayerSwap settings"], L["Lets AWA buttons change LayerSwap options. Can make LayerSwap refuse swaps - off is safest."], "layerSwapWrites")
  addInfo(p, -112, function()
    local loaded = isLayerSwapLoaded()
    local lines = {
      string.format(L["LayerSwap addon: %s"], loaded and L["|cff34d399detected|r"] or L["|cfff43f5enot detected|r"]),
    }
    if readLayerSwapMoves() then
      table.insert(lines, L["Swap counter: counts swaps that LayerSwap recorded as really done."])
    else
      table.insert(lines, L["Swap counter: LayerSwap has no move history yet. Swaps are counted as soon as LayerSwap records them."])
    end
    table.insert(lines, L["The SWAP button turns red when LayerSwap has no swap left (10 per hour per zone, WoW Forever only)."])
    table.insert(lines, L["Check the connection with /awa lscheck."])
    return table.concat(lines, "\n")
  end)

  -- Appearance
  p = panels.appearance
  addSlider(p, -10, L["Background opacity"], L["0% = fully transparent panel backgrounds"], "bgOpacity", 0, 100, 5, "%")
  addStepper(p, -80, L["Window scale"], L["Size of the main AWA window"], "windowScale", 70, 150, 5, "%")
  -- v2.1.0: look (Modern / Blizzard), applied after a reload
  local LOOK_NAMES = { modern = L["Modern"], blizzard = L["Blizzard"] }
  local lookRow = newRow(p, -126, L["Look"], L["Modern = flat dark slate. Blizzard = dialog border, red buttons, gold text."])
  local lookBtn = createStyledButton(lookRow, 90, 22, "", "slate")
  lookBtn:SetPoint("RIGHT", lookRow, "RIGHT", 0, 0)
  lookBtn:SetScript("OnClick", function()
    local st = getSettings()
    local cur = st.look == "blizzard" and 2 or 1
    st.look = LOOKS[cur % #LOOKS + 1]
    applyAllSettings()
  end)
  table.insert(rows, function()
    lookBtn:SetLabel(LOOK_NAMES[getSettings().look] or LOOK_NAMES.modern)
  end)
  addButton(p, -172, L["Reload to apply the look"], L["The new look shows after a reload of the interface"], L["Reload"], function()
    if ReloadUI then ReloadUI() end
  end)
  addInfo(p, -228, function()
    local want = getSettings().look == "blizzard" and "blizzard" or "modern"
    if want ~= activeLook then return L["|cfffbbf24Reload needed:|r the look changes after you click Reload or type /reload."] end
    return L["Drag the grip in the bottom-right corner of the AWA window to resize it."]
  end)

  -- AH & Smelting (v2.0.0)
  p = panels.market
  addToggle(p, -8, L["Subtract 5% AH cut"], L["Sell values from the AH are shown after the 5% auction house cut"], "ahCut")
  addToggle(p, -50, L["Copper 2x boost"], L["Forever boost: Smelt Copper gives 2 bars"], "copper2x")
  addToggle(p, -92, L["Bronze 3x boost"], L["Forever boost: Smelt Bronze gives 3 bars"], "bronze3x")
  addToggle(p, -134, L["Black Forge (Dark Iron)"], L["Off = never suggest Dark Iron Bars (needs the Black Forge in Blackrock Depths)"], "blackForge")
  addToggle(p, -176, L["Molten Foundry (Heavy Thorium)"], L["Off = never suggest Heavy Thorium Bars (needs a Molten Foundry)"], "moltenFoundry")
  addToggle(p, -218, L["Highlight vendor prices"], L["Values that only come from the vendor price get a blue colour and *"], "vendorHighlight")
  addToggle(p, -260, L["Auto-scan when the AH opens"], L["Scans AH prices by itself when you open the Auction House (at most once a minute, never in demo mode)"], "autoScanAH")
  addStepper(p, -302, L["Mining skill"], L["Auto = read from your character. Set it by hand if it cannot be read."],
    "miningSkillOverride", 0, 315, 5, nil, function(v) return v <= 0 and L["Auto"] or tostring(v) end)
  addStepper(p, -344, L["Keep price history"], L["How many days of AH scans the Trends tab keeps"], "historyDays", 7, 365, 7, " d")
  addStepper(p, -386, L["Max scans per item"], L["Older scans are removed first"], "historyMaxPoints", 50, 500, 50)
  addInfo(p, -434, function()
    if not AWA.Pricing then return "" end
    local skill, st = AWA.Pricing.getMiningSkill()
    local line
    if st == "override" then
      line = string.format(L["Mining skill used: %d (set by hand)"], skill)
    elseif st == "ok" then
      line = string.format(L["Mining skill used: %d (read from your character)"], skill)
    elseif st == "none" then
      line = L["This character has no Mining - all ores are valued raw."]
    else
      line = L["Mining skill could not be read - all recipes are allowed."]
    end
    local last = AWA.Pricing.getLastScanAt()
    local scanLine = last and string.format(L["Last AH scan: %s"], date("%Y-%m-%d %H:%M", last))
      or L["No AH scan yet - open the Auction House and click Scan for AH Prices."]
    return line .. "\n" .. scanLine
  end)

  -- About (v2.1.0): the same About text and links as AWA's page in Options > AddOns
  p = panels.about
  local aboutText = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  aboutText:SetPoint("TOPLEFT", p, "TOPLEFT", 12, -12)
  aboutText:SetWidth(ROW_W)
  aboutText:SetJustifyH("LEFT")
  aboutText:SetSpacing(2)
  aboutText:SetText(AWA.ABOUT_TEXT or "")
  aboutText:SetTextColor(PALETTE.textSec[1], PALETTE.textSec[2], PALETTE.textSec[3])
  local prevLink = aboutText
  for i, link in ipairs(AWA.LINKS or {}) do
    local lab = p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    lab:SetPoint("TOPLEFT", prevLink, "BOTTOMLEFT", 0, i == 1 and -14 or -8)
    lab:SetWidth(140)
    lab:SetJustifyH("LEFT")
    lab:SetText(link[1])
    lab:SetTextColor(PALETTE.amberText[1], PALETTE.amberText[2], PALETTE.amberText[3])
    local wrap = createFlatFrame("Frame", nil, p, PALETTE.bgApp, PALETTE.borderMid, true)
    wrap:SetSize(ROW_W - 150, 20)
    wrap:SetPoint("LEFT", lab, "RIGHT", 10, 0)
    -- read-only text field: the link can be selected and copied with Ctrl+C
    local url = link[2]
    local eb = CreateFrame("EditBox", nil, wrap)
    eb:SetAllPoints()
    eb:SetFontObject("ChatFontSmall")
    eb:SetTextColor(PALETTE.textPri[1], PALETTE.textPri[2], PALETTE.textPri[3])
    eb:SetTextInsets(6, 6, 0, 0)
    eb:SetAutoFocus(false)
    eb:SetText(url)
    eb:SetCursorPosition(0)
    eb:SetScript("OnTextChanged", function(self, user) if user then self:SetText(url) self:HighlightText() end end)
    eb:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
    eb:SetScript("OnEditFocusLost", function(self) self:HighlightText(0, 0) end)
    eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    eb:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    prevLink = lab
  end
  local linkHint = p:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  linkHint:SetPoint("TOPLEFT", prevLink, "BOTTOMLEFT", 0, -10)
  linkHint:SetText(AWA.LINK_HINT or "")
  linkHint:SetTextColor(PALETTE.textMuted[1], PALETTE.textMuted[2], PALETTE.textMuted[3])
  local credit = p:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  credit:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", 12, 10)
  credit:SetWidth(ROW_W)
  credit:SetJustifyH("LEFT")
  credit:SetText(AWA.CREDIT_TEXT or "")
  credit:SetTextColor(PALETTE.textMuted[1], PALETTE.textMuted[2], PALETTE.textMuted[3])

  ui.refreshSettingsPanel = function()
    if not sf:IsShown() then return end
    local active = state.settingsTab or "general"
    if not panels[active] then active = "general" end
    for tid, panel in pairs(panels) do
      setShown(panel, tid == active)
      tabButtons[tid]:SetVariant(tid == active and "amber" or "tabInactive")
    end
    for _, fn in ipairs(rows) do fn() end
  end
  sf:SetScript("OnShow", function() ui.refreshSettingsPanel() end)

  ui.settingsFrame = sf
  return sf
end

ui.toggleSettings = function(forceOpen)
  local sf = createSettingsFrame()
  if sf:IsShown() and not forceOpen then
    sf:Hide()
  else
    sf:Show()
    sf:Raise()
    ui.refreshSettingsPanel()
  end
end

local function toggleMainFrame(forceOpen)
  ensureSavedDB()
  local f = createMainFrame()
  if forceOpen then
    AWASavedSessionsDB.isOpen = true
    f:Show()
    refreshUI()
    return
  end
  if f:IsShown() then
    AWASavedSessionsDB.isOpen = false
    f:Hide()
  else
    AWASavedSessionsDB.isOpen = true
    f:Show()
    refreshUI()
  end
end

-- v2.1.0: used by the Options > AddOns page, the minimap button and the addon compartment
AWA.toggleMain = function() toggleMainFrame(false) end
AWA.openSettings = function()
  toggleMainFrame(true)
  if ui.toggleSettings then ui.toggleSettings(true) end
end
AWA.openMain = function()
  ensureSavedDB()
  state.activeTab = "live"
  state.isCollapsed = false
  AWASavedSessionsDB.isCollapsed = false
  toggleMainFrame(true)
end

-- the game's addon compartment (the TOC names this function)
function AWA_OnAddonCompartmentClick() toggleMainFrame(false) end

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
    if ui.frame and ui.frame:IsShown() and not state.isCollapsed then AWA.refreshLocation() end
  end

  -- safety read of confirmed layer swaps (LayerSwapDB move history) every 10 seconds, in case
  -- an event was missed; the normal reads are triggered by the events registered above
  if pollAcc >= 10 then
    pollAcc = 0
    tryHookLayerSwap()
    if pollLayerSwapMoves() and ui.frame and ui.frame:IsShown() then
      refreshUI()
    end
  end

  if tickAcc >= 0.25 then
    tickAcc = 0
    if ui.frame and ui.frame:IsShown() then
      if namesDirty then
        namesDirty = false
        refreshUI()
      end
      if isSessionTicking() then
        local formatted = formatDuration(getElapsedSeconds())
        if ui.timerText then
          ui.timerText:SetText(formatted)
        end
        if ui.miniTimerText then
          ui.miniTimerText:SetText(formatted)
        end
      end
      refreshLayerSwapWidgets()
    end
  end
end)

eventFrame:SetScript("OnEvent", function(_, event, arg1, arg2, arg3)
  if event == "ADDON_LOADED" and arg1 == ADDON_NAME then
    ensureSavedDB()
    applyLook(getSettings().look) -- before any frame is built
    if AWA.Pricing then
      AWA.Pricing.getSettings = getSettings
      AWA.Pricing.displayName = displayNameForSaved
      AWA.Pricing.say = say
      AWA.Pricing.onChange = function()
        bumpPricing()
        if ui.frame and ui.frame:IsShown() and refreshUI then refreshUI() end
      end
      AWA.Pricing.prune()
    end
    restoreActiveRunState()
    if state.isRunning and state.lsLastMoveEpoch == nil then
      syncLayerSwapBaseline() -- running session from an older save: only count swaps from now on
    end
    tryHookLayerSwap()
    requestItemNames()
    local f = createMainFrame()
    if AWASavedSessionsDB.isOpen then
      f:Show()
    end
    refreshUI()
    return
  end

  if event == "PLAYER_LEAVING_WORLD" then
    ui.leavingWorld = true -- the window is hidden by the game, not closed by the player
    return
  end

  if event == "PLAYER_LOGIN" then
    if AWA.Options then AWA.Options.register() end
    applyMinimap()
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
      ui.leavingWorld = false
      tryHookLayerSwap()
      checkLayerSwapTaintLater()
    end
    scheduleLayerSwapReads()
    return
  end

  if AH_EVENT_SET[event] then
    if AWA.Pricing then AWA.Pricing.onEvent(event, arg1) end
    if event == "AUCTION_HOUSE_SHOW" or event == "AUCTION_HOUSE_CLOSED" then
      if ui.frame and ui.frame:IsShown() and refreshUI then refreshUI() end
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
      if ui.frame and ui.frame:IsShown() then
        refreshUI()
      end
    elseif getSettings().reminderOnLoot then
      maybeRemindToStart(item.skill)
    end
    return
  end

  if event == "BAG_UPDATE_DELAYED" and ui.frame and ui.frame:IsShown() and state.activeTab == "live" and not state.isCollapsed then
    renderLiveList()
  end
end)

local function printHelp()
  local lines = {
    string.format(L["|cff7fd4ffAWA|r v%s commands:"], AWA_VERSION),
    L["  /awa  - open / close the window"],
    L["  /awa start | pause | resume | stop | reset"],
    L["  /awa mini  - toggle the mini window"],
    L["  /awa swap  - layer swap through LayerSwap"],
    L["  /awa note <text>  - set the live session note (no text = open editor)"],
    L["  /awa settings  - open the settings window"],
    L["  /awa lscheck  - check the LayerSwap connection (read-only)"],
    L["  /awa scan  - scan AH prices (Auction House must be open)"],
    L["  /awa bags  - save what the raw materials in your bags are worth"],
    L["  /awa calc | trends  - open the Smelting Calculator / Trends tab"],
    L["  /awa demo  - turn demo mode on or off (made-up data for screenshots)"],
    L["  /awa about  - AWA's page in the game's Options > AddOns"],
    L["  /awa help  - list all commands"],
  }
  for _, l in ipairs(lines) do
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage(l) end
  end
end

-- Slash Command Registration (/awa)
SLASH_AWA1 = "/awa"
SlashCmdList["AWA"] = function(msg)
  local raw = trimString(msg)
  local cmd, rest = string.match(raw, "^(%S+)%s*(.-)$")
  cmd = string.lower(cmd or "")
  if cmd == "start" then
    toggleMainFrame(true)
    startSession()
  elseif cmd == "pause" then
    toggleMainFrame(true)
    togglePauseSession()
  elseif cmd == "resume" then
    toggleMainFrame(true)
    resumeSession()
  elseif cmd == "stop" then
    toggleMainFrame(true)
    stopSession()
  elseif cmd == "reset" then
    toggleMainFrame(true)
    resetSession()
  elseif cmd == "swap" then
    executeLayerSwap()
  elseif cmd == "mini" then
    ensureSavedDB()
    state.isCollapsed = not state.isCollapsed
    AWASavedSessionsDB.isCollapsed = state.isCollapsed
    toggleMainFrame(true)
  elseif cmd == "note" then
    if rest and rest ~= "" then
      setNoteFor("live", nil, rest)
    else
      openNoteEditor("live", nil, L["Current session"])
    end
  elseif cmd == "bags" then
    toggleMainFrame(true)
    AWA.saveBagScan()
  elseif cmd == "scan" then
    if AWA.Pricing then AWA.Pricing.startScan() end
    if refreshUI and ui.frame then refreshUI() end
  elseif cmd == "calc" or cmd == "trends" then
    state.activeTab = cmd
    state.isCollapsed = false
    AWASavedSessionsDB.isCollapsed = false
    toggleMainFrame(true)
  elseif cmd == "lscheck" then
    printLayerSwapDiagnostics()
  elseif cmd == "settings" or cmd == "config" or cmd == "options" then
    ui.toggleSettings(true)
  elseif cmd == "about" then
    if not (AWA.Options and AWA.Options.open()) then
      ui.toggleSettings(true)
      state.settingsTab = "about"
      if ui.refreshSettingsPanel then ui.refreshSettingsPanel() end
    end
  elseif cmd == "demo" then
    local ok, reason = setDemoMode(not isDemoMode())
    if not ok and reason then say(reason) end
  elseif cmd == "help" or cmd == "?" then
    printHelp()
  else
    toggleMainFrame(false)
  end
end

-------------------------------------------------------------------------------
-- v2.0.0: internals shared with AWA_Market.lua (Smelting Calculator + Trends UI)
-------------------------------------------------------------------------------
AWA.UI = {
  state = state,
  ui = ui,
  PALETTE = PALETTE,
  CONTENT_W = CONTENT_W,
  createStyledButton = createStyledButton,
  createFlatFrame = createFlatFrame,
  styleFlatFrame = styleFlatFrame,
  createDarkScrollFrame = createDarkScrollFrame,
  setShown = setShown,
  getSettings = getSettings,
  ensureSavedDB = ensureSavedDB,
  formatDuration = formatDuration,
  displayNameForSaved = displayNameForSaved,
  getItemDisplayName = getItemDisplayName,
  formatValue = formatValue,
  formatSignedValue = formatSignedValue,
  valuationSummary = valuationSummary,
  planLines = planLines,
  skillNote = skillNote,
  getLiveValuation = getLiveValuation,
  getRecordValuation = getRecordValuation,
  bumpPricing = bumpPricing,
  applyAllSettings = applyAllSettings,
  refreshUI = function() if refreshUI then refreshUI() end end,
}
