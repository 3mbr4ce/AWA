-- AWA: Azeroth Weighing & Assay - texts
--
-- Every text is looked up as L["English text"]. The English text is the key, so a missing translation shows
-- English, never an error. German lives in AWA.DE (deDE.lua). The language can change at any time
-- (Settings > General), so look texts up when they are shown and never keep them in a local at load time.
local _, AWA = ...

AWA.DE = {}

-- "en" or "de": what the player chose, or else the language of the game
function AWA.lang()
  local db = AWASavedSessionsDB
  local chosen = type(db) == "table" and type(db.settings) == "table" and db.settings.lang
  if chosen == "en" or chosen == "de" then return chosen end
  return (GetLocale and GetLocale() == "deDE") and "de" or "en"
end

AWA.L = setmetatable({}, {
  __index = function(_, key)
    return AWA.lang() == "de" and AWA.DE[key] or key
  end,
})
