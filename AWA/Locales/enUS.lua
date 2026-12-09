-- AWA: Azeroth Weighing & Assay - English (base language)
--
-- English is the base language: every text in AWA is looked up as L["English text"], and the
-- English text itself is the fallback. A missing translation therefore always shows English,
-- never an error. Other languages (see deDE.lua) only fill in AWA.L entries.
local _, AWA = ...

local L = setmetatable({}, {
  __index = function(_, key)
    return key
  end,
})

AWA.L = L
AWA.LOCALE = "enUS"
