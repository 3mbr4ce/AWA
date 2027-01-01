-- Minimal WoW API mock for AWA headless tests (not loaded by the game). The same one as in WSW and DSD.
-- Two clients can run side by side: each gets its own global table (newClient), sharing time and timers.
local M = {}
local now, clock = 1000, 1765590000
local timers = {}
M.unknown = {}

M.clients = {}
function M.reset() timers = {} M.clients = {} M.combat = false end
-- the wall clock jumps (a new day) without running frames
function M.jump(s) clock = clock + s end
local function step(target)
  while true do
    table.sort(timers, function(a, b) return a.at < b.at end)
    local t = timers[1]
    if not t or t.at > target then break end
    table.remove(timers, 1)
    now = t.at
    if not t.cancelled then
      t.fn()
      if t.every then t.at = now + t.every timers[#timers + 1] = t end
    end
  end
  now = target
end

-- time passes in frames of 0.1 s: timers fire, shown frames get OnUpdate
function M.advance(s)
  local start, steps = now, math.max(1, math.floor(s / 0.1 + 0.5))
  for i = 1, steps do
    step(start + s * i / steps)
    for _, env in ipairs(M.clients) do
      for _, f in ipairs(env.frames()) do
        local sc = rawget(f, "scripts")
        if f.shown == true and sc and sc.OnUpdate then sc.OnUpdate(f, s / steps) end
      end
    end
  end
end

local Obj = {}
Obj.__index = function(t, k)
  local v = rawget(Obj, k)
  if v then return v end
  if type(k) ~= "string" or not k:match("^[A-Z]") then return nil end
  M.unknown[k] = true
  return function() end
end
function Obj:Show()
  if self.protected then assert(not M.combat, "protected window changed in combat") end
  local was = self.shown
  self.shown = true
  local s = rawget(self, "scripts")
  if was ~= true and s and s.OnShow and not self.name then s.OnShow(self) end
end
function Obj:Hide()
  if self.protected then assert(not M.combat, "protected window changed in combat") end
  if self.shown ~= false then self.shown = false local s = rawget(self, "scripts") if s and s.OnHide then s.OnHide(self) end end end
function Obj:IsShown() return self.shown == true end
function Obj:SetScript(n, f) rawset(self, "scripts", rawget(self, "scripts") or {}) rawget(self, "scripts")[n] = f end
function Obj:GetScript(n) return rawget(self, "scripts") and rawget(self, "scripts")[n] end
function Obj:CreateTexture() return setmetatable({ kind = "Texture", parent = self }, Obj) end
function Obj:CreateLine() return setmetatable({ kind = "Line", parent = self }, Obj) end
function Obj:CreateMaskTexture() return setmetatable({ kind = "MaskTexture", parent = self }, Obj) end
function Obj:SetWidth(w) rawset(self, "_w", w) end
function Obj:SetHeight(h) rawset(self, "_h", h) end
function Obj:GetHeight() return rawget(self, "_h") or 20 end
function Obj:GetStringWidth() return #(tostring(self.text or "")) * 6 end
function Obj:GetVerticalScroll() return self.vscroll or 0 end
function Obj:SetVerticalScroll(v) self.vscroll = v end
function Obj:SetShown(v) if v then self:Show() else self:Hide() end end
function Obj:GetParent() return self.parent end
function Obj:SetParent(p) self.parent = p end
function Obj:IsMouseOver() return self.over or false end
function Obj:EnableKeyboard(v) assert(not v, "a frame that listens to the keyboard can swallow the key bindings") end
function Obj:SetPropagateKeyboardInput() error("blocked by the game") end
function Obj:CreateFontString() return setmetatable({ kind = "FontString", text = "", parent = self }, Obj) end
function Obj:SetFont() return true end
function Obj:SetSize(w, h) rawset(self, "_w", w) rawset(self, "_h", h) end
function Obj:GetWidth() return rawget(self, "_w") or 100 end
function Obj:GetCenter() return 200, 600 end
function Obj:GetScale() return self.scale or 1 end
function Obj:SetScale(s) assert(type(s) == "number" and s > 0, "bad scale") self.scale = s end
function Obj:GetEffectiveScale() return 1 end
function Obj:SetText(t)
  assert(t == nil or type(t) == "string" or type(t) == "number", "SetText non-string: " .. type(t))
  local was = self.text
  self.text = t
  local s = rawget(self, "scripts")
  if self.kind == "EditBox" and was ~= t and s and s.OnTextChanged then s.OnTextChanged(self, false) end
end
function Obj:HasFocus() return false end
function Obj:GetText() return self.text end
function Obj:GetFrameLevel() return 1 end
function Obj:GetPoint() return "CENTER", nil, "CENTER", 0, 0 end
function Obj:SetValue(v) self.value = v local s = rawget(self, "scripts") if s and s.OnValueChanged then s.OnValueChanged(self, v) end end
function Obj:GetValue() return self.value or 0 end
function Obj:HookScript(n, f) local old = self:GetScript(n) self:SetScript(n, old and function(...) old(...) f(...) end or f) end
function Obj:Enable() self.disabled = nil end
function Obj:Disable() self.disabled = true end
function Obj:SetAttribute(k, v)
  assert(not M.combat, "attribute changed in combat")
  rawset(self, "attr", rawget(self, "attr") or {}) self.attr[k] = v
end
function Obj:GetAttribute(k) local a = rawget(self, "attr") return a and a[k] end
function Obj:GetLeft() return 100 end
function Obj:GetTop() return 500 end
-- a click: a secure button runs its macro first, then the scripts around it
function Obj:Click(b)
  if self.disabled then return false end
  b = b or "LeftButton"
  if self.secure and self:GetAttribute("type1") == "macro" and b == "LeftButton" and M.onMacro then M.onMacro(self:GetAttribute("macrotext1")) end
  local s = rawget(self, "scripts")
  if s and s.OnClick then s.OnClick(self, b) end
  if s and s.PostClick then s.PostClick(self, b) end
  return true
end
function Obj:IsOwned() return false end
function Obj:RegisterEvent(e) rawset(self, "events", rawget(self, "events") or {}) rawget(self, "events")[e] = true end
function Obj:UnregisterEvent(e) local v = rawget(self, "events") if v then v[e] = nil end end
function Obj:SetAlpha(a) assert(type(a) == "number", "alpha") self.alpha = a end
function Obj:SetRotation(r) assert(type(r) == "number", "rotation") end

M.Obj = Obj

-- a client: its own globals, its identity, its event frames
function M.newClient(identity)
  local env = setmetatable({}, { __index = _G })
  env._G = env
  local frames = {}
  env.chat = {}
  env.sent = {}
  env.played = {}
  function env.GetTime() return now end
  function env.time(t) if t then return os.time(t) end return clock + math.floor(now - 1000) end
  env.date = os.date
  function env.CreateFrame(kind, name, parent, template)
    local f = setmetatable({ kind = kind, parent = parent }, Obj)
    if name then env[name] = f end
    if template == "SecureActionButtonTemplate" then
      f.secure = true
      local p = f while p and p ~= env.UIParent do p.protected = true p = p.parent end
    end
    frames[#frames + 1] = f
    return f
  end
  env.UIParent = env.CreateFrame("Frame")
  env.Minimap = env.CreateFrame("Frame")
  env.GameTooltip = env.CreateFrame("Frame")
  env.UISpecialFrames = {}
  env.SlashCmdList = {}
  env.STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
  env.BackdropTemplateMixin = {}
  env.DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) env.chat[#env.chat + 1] = m end }
  env.RAID_CLASS_COLORS = { ROGUE = { colorStr = "fffff569" }, WARRIOR = { colorStr = "ffc79c6e" }, MAGE = { colorStr = "ff3fc7eb" } }
  env.LOCALIZED_CLASS_NAMES_MALE = { ROGUE = "Rogue", WARRIOR = "Warrior", MAGE = "Mage" }
  env.ERR_CHAT_PLAYER_NOT_FOUND_S = "No player named '%s' is currently playing."
  env.C_Timer = {
    After = function(d, fn) timers[#timers + 1] = { at = now + d, fn = fn } end,
    NewTicker = function(d, fn) local t = { at = now + d, fn = fn, every = d } timers[#timers + 1] = t
      return { Cancel = function() t.cancelled = true end } end,
  }
  function env.issecretvalue() return false end
  function env.tinsert(t, v) table.insert(t, v) end
  function env.wipe(t) for k in pairs(t) do t[k] = nil end return t end
  env.unpack = unpack
  -- the world, as tests set it
  env.units = { player = { name = identity.first, surname = identity.surname, level = 30, class = "ROGUE", race = "Human",
    guid = "Player-1-" .. identity.first } }
  env.xp, env.xpMax = 4000, 9000
  local function u(unit) return env.units[unit] end
  function env.UnitExists(unit) return u(unit) ~= nil end
  function env.UnitIsPlayer(unit) return u(unit) ~= nil and u(unit).npc ~= true end
  function env.UnitIsUnit(a, b) return u(a) ~= nil and u(a) == u(b) end
  function env.UnitName(unit) local x = u(unit) if x then return x.name, x.surname end end
  function env.UnitGUID(unit) local x = u(unit) return x and x.guid end
  function env.UnitLevel(unit) local x = u(unit) return x and x.level end
  function env.UnitClass(unit) local x = u(unit) if x then return x.class, x.class end end
  function env.UnitRace(unit) local x = u(unit) if x then return x.race, x.race end end
  function env.UnitIsEnemy(_, unit) local x = u(unit) return x and x.enemy or false end
  function env.UnitAffectingCombat(unit) local x = u(unit) return x and x.combat or false end
  function env.UnitFactionGroup() return "Alliance" end
  function env.UnitIsFeignDeath() return false end
  function env.UnitXP() return env.xp end
  function env.UnitXPMax() return env.xpMax end
  function env.GetGuildInfo() return nil end
  function env.GetAverageItemLevel() return 41.6 end
  function env.GetPVPLifetimeStats() return 12 end
  function env.IsInInstance() return false, "none" end
  function env.IsInRaid() return false end
  function env.GetNumSubgroupMembers() return env.groupN or 0 end
  function env.GetNumGroupMembers() return env.groupN or 0 end
  function env.GetRealZoneText() return "Hillsbrad Foothills" end
  function env.GetSubZoneText() return "Tarren Mill" end
  function env.GetPlayerInfoByGUID(guid)
    for _, x in pairs(env.units) do
      if x.guid == guid then return x.class, x.class, x.race, x.race, 2, x.name, "" end
    end
  end
  env.Settings = {
    RegisterCanvasLayoutCategory = function(panel, name) env.optionsPanel = panel
      return { GetID = function() return 42 end, name = name } end,
    RegisterAddOnCategory = function(cat) env.optionsCategory = cat end,
    OpenToCategory = function(id) env.openedCategory = id end,
  }
  function env.PlaySound(id, ch) env.played[#env.played + 1] = "soundkit:" .. tostring(id) return true end
  function env.PlaySoundFile(file, ch) env.played[#env.played + 1] = file return true, 1 end
  env.C_DeathRecap = { GetRecapEvents = function() return env.recap end }
  env.C_ChatInfo = {
    RegisterAddonMessagePrefix = function() return true end,
    SendAddonMessage = function(prefix, msg, ch, to)
      assert(#msg <= 255, "addon message too long: " .. #msg)
      env.sent[#env.sent + 1] = { prefix = prefix, msg = msg, to = to }
      if M.route then M.route(env, prefix, msg, ch, to) end
      return true
    end,
  }
  function env.GetCursorPosition() return 200, 600 end
  function env.fire(event, ...)
    for _, f in ipairs(frames) do
      local ev = rawget(f, "events")
      local s = rawget(f, "scripts")
      if ev and ev[event] and s and s.OnEvent then s.OnEvent(f, event, ...) end
    end
  end
  -- a key press: Escape hides all shown special frames, like the game's CloseSpecialWindows; other keys go to the bindings
  function env.debugstack() return M.stack or "" end
  function env.closeSpecial()
    local found
    for _, n in ipairs(env.UISpecialFrames) do if env[n]:IsShown() then env[n]:Hide() found = true end end
    M.advance(0.05)
    return found
  end
  function env.key(k)
    for _, f in ipairs(frames) do local s = rawget(f, "scripts") assert(not (s and (s.OnKeyDown or s.OnKeyUp)), "keyboard script") end
    return k == "ESCAPE" and env.closeSpecial() and "window" or "game"
  end
  function env.frames() return frames end
  env.filters = {}
  function env.ChatFrame_AddMessageEventFilter(event, fn) env.filters[#env.filters + 1] = { event = event, fn = fn } end
  -- a system line as the chat frame would show it: nil when a filter hid it
  function env.systemLine(text)
    for _, f in ipairs(env.filters) do
      if f.event == "CHAT_MSG_SYSTEM" and f.fn(nil, "CHAT_MSG_SYSTEM", text) then return nil end
    end
    env.chat[#env.chat + 1] = text
    return text
  end
  -- for WSW: whispers, auras, nameplates, /who, settings of the game
  env.whispers, env.auras, env.cvars, env.resting, env.targets = {}, {}, { nameplateShowFriendlyPlayers = "1", nameplateShowAll = "1" }, true, {}
  M.onMacro = function(text) if text ~= "" then env.targets[#env.targets + 1] = text end end
  env.C_ChatInfo.SendChatMessage = function(msg, kind, _, to)
    assert(kind == "WHISPER" and #msg <= 255 and not msg:find("[|%c]") and type(to) == "string")
    assert(not env.blocked, "whisper while blocked")
    env.whispers[#env.whispers + 1] = { to = to, text = msg }
  end
  env.C_ChatInfo.InChatMessagingLockdown = function() return env.blocked or false end
  env.InCombatLockdown = function() return M.combat or false end
  env.IsResting = function() return env.resting end
  env.UnitFactionGroup = function(unit) local x = u(unit) return x and (x.faction or env.faction or "Alliance") end
  env.UnitIsAFK = function(unit) local x = u(unit) return x and x.afk or false end
  env.UnitIsDND = function() return false end
  env.UnitIsDeadOrGhost = function(unit) local x = u(unit) return x and x.dead or false end
  env.UnitStat = function(_, i) return ({ 80, 60, 50, 40 })[i] end
  env.GetLocale = function() return identity.locale or "enUS" end
  env.C_CVar = { GetCVar = function(k) return env.cvars[k] end, SetCVar = function(k, v) env.cvars[k] = v end }
  env.C_NamePlate = { GetNamePlateForUnit = function(unit) return u(unit) and env.UIParent end }
  env.C_UnitAuras = { GetUnitAuras = function() return env.auras end,
    GetAuraCasterGUID = function(_, id) for _, a in ipairs(env.auras) do if a.auraInstanceID == id then return a.guid end end end }
  env.C_Map = { GetBestMapForUnit = function() return env.map end }
  env.LOCALIZED_CLASS_NAMES_MALE.MAGE = identity.locale == "deDE" and "Magier" or "Mage"
  env.GetFramesRegisteredForEvent = function(e)
    local out = {}
    for _, f in ipairs(frames) do local ev = rawget(f, "events") if ev and ev[e] then out[#out + 1] = f end end
    return unpack(out)
  end
  env.who = {}
  env.C_FriendList = { SetWhoToUi = function() end, SendWho = function(q) env.whoQuery = q end,
    GetNumWhoResults = function() return #env.who, #env.who end, GetWhoInfo = function(i) return env.who[i] end }
  M.clients[#M.clients + 1] = env
  return env
end

-- the parts of the game AWA reads: maps, bags, item names
function M.gather(env)
  local maps = { [1449] = { "Un'Goro Crater", 3, 1414 }, [1414] = { "Kalimdor", 2, 947 }, [1451] = { "Silithus", 3, 1414 } }
  env.map, env.pos, env.sub, env.bags = 1449, { 0.521, 0.483 }, "Fire Plume Ridge", {}
  env.Enum = { UIMapType = { Continent = 2, Zone = 3, Micro = 5, Orphan = 6 } }
  env.C_Map = { GetBestMapForUnit = function() return env.map end,
    GetMapInfo = function(id) local m = maps[id] return m and { mapID = id, name = m[1], mapType = m[2], parentMapID = m[3] } end,
    GetPlayerMapPosition = function() return { GetXY = function() return env.pos[1], env.pos[2] end } end }
  env.GetSubZoneText = function() return env.sub end
  env.GetRealZoneText = function() return "Un'Goro Crater" end
  env.GetRealmName = function() return "Testrealm" end
  env.GetLocale = function() return env.locale or "enUS" end
  env.InCombatLockdown = function() return M.combat end
  env.C_Container = { GetContainerNumSlots = function(b) return b == 0 and #env.bags or 0 end,
    GetContainerItemInfo = function(_, i) local x = env.bags[i] return x and { itemID = x[1], stackCount = x[2] } end }
  env.C_Item = { GetItemIconByID = function(id) return env.icon and env.icon(id) end,
    GetItemCount = function(id) local n = 0 for _, x in ipairs(env.bags) do if x[1] == id then n = n + x[2] end end return n end }
  env.LOOT_ITEM_SELF, env.LOOT_ITEM_SELF_MULTIPLE = "You receive loot: %s.", "You receive loot: %sx%d."
  env.C_Spell = { GetSpellName = function(id) return ({ [2575] = "Mining", [2366] = "Herb Gathering" })[id] end }
  function env.loot(id, name, n)
    local link = "|cffffffff|Hitem:" .. id .. "::::::::60:::::|h[" .. name .. "]|h|r"
    env.fire("CHAT_MSG_LOOT", n > 1 and ("You receive loot: " .. link .. "x" .. n .. ".") or ("You receive loot: " .. link .. "."))
  end
end

-- load the addon's .toc file list into a client
function M.load(env, dir)
  local ns = {}
  for line in io.lines(dir .. "/AWA.toc") do
    line = line:gsub("\r", "")
    if line:match("^[^#].*%.lua$") then
      local chunk = assert(loadfile(dir .. "/" .. line:gsub("\\", "/")))
      setfenv(chunk, env)
      chunk("AWA", ns)
    end
  end
  env.AWA = ns
  return ns
end

return M
