-- AWA tests outside the game: lua5.1 tests/run_tests.lua (from the repository folder)
local M = dofile("tests/wow_mock.lua")
local pass, fail = 0, 0
local function ok(v, name) if v then pass = pass + 1 else fail = fail + 1 print("FAIL  " .. name) end end
local function eq(a, b, name) ok(a == b, name .. "  (got " .. tostring(a) .. ", want " .. tostring(b) .. ")") end

local E, A, C, UI
local function start(opt)
  opt = opt or {}
  M.reset()
  E = M.newClient({ first = "Aric", surname = "Vale", locale = opt.locale })
  M.gather(E)
  E.locale, E.AWASavedSessionsDB = opt.locale, opt.db
  E.geterrorhandler = function() return function(e) fail = fail + 1 print("ERROR " .. tostring(e)) end end
  A = M.load(E, "AWA")
  C, UI = A.Core, A.UI
  E.fire("ADDON_LOADED", "AWA") E.fire("PLAYER_LOGIN") E.fire("PLAYER_ENTERING_WORLD", true, false)
  if not opt.first and not opt.db then E.AWASavedSessionsDB.setupDone = true end
  M.advance(0.5)
end
local function slash(t) E.SlashCmdList.AWA(t) end
local function read(path) local f = assert(io.open(path)) local s = f:read("*a") f:close() return s end
local function chat() local t = table.concat(E.chat, "\n") E.chat = {} return t end

-- version, files
start()
local toc = read("AWA/AWA.toc")
eq(A.VERSION, toc:match("## Version: (%S+)"), "the same version in the TOC and in Lua")
ok(toc:find("Part of WASD AddOn Suite by 3mbr4ce.", 1, true), "suite line in the notes")
ok(toc:find("Teil der WASD AddOn Suite von 3mbr4ce.", 1, true), "suite line in the German notes")
for _, n in ipairs({ "WASD", "AWA", "DSD", "DWD", "WSW" }) do ok(#read("AWA/Media/Suite/" .. n .. ".tga") > 1000, "picture " .. n) end

-- first start
start({ first = true })
ok(UI.ui.frame:IsShown() and UI.pages.first:IsShown(), "first start opens the welcome page")
eq(UI.pages.first.part:GetText(), "Part of WASD AddOn Suite by 3mbr4ce", "welcome page: suite line")
C.getSettings().lang = "de" UI.refresh()
eq(UI.pages.first.part:GetText(), "Teil der WASD AddOn Suite von 3mbr4ce", "welcome page: German suite line")
start({ first = true, locale = "deDE" })
eq(A.lang(), "de", "German client: German window")

-- the About page
local function about(lang)
  local p, S = A.Settings.about, A.Suite
  eq(S and p.part:GetText(), S.text("partOf", lang), lang .. ": suite line")
  eq(#p.rows, 4, lang .. ": four addons")
  for i, k in ipairs({ "AWA", "DSD", "DWD", "WSW" }) do
    ok(p.rows[i].name:GetText():find(k, 1, true) == 1, lang .. ": row " .. k)
    eq(p.rows[i].desc:GetText(), S.label(S.ADDONS[i], lang), lang .. ": what " .. k .. " does")
  end
  eq(p.story:GetText(), S.story("AWA", lang), lang .. ": story") eq(p.hello:GetText(), S.text("hello", lang), lang .. ": hello")
  eq(p.why:GetText(), S.text("why", lang), lang .. ": why") eq(p.ai:GetText(), S.text("ai", lang), lang .. ": AI note")
  for i, l in ipairs(S.LINKS) do eq(p.links[i].field:GetText(), l.url, lang .. ": link " .. i) end
end
start()
slash("about")
ok(UI.ui.frame:IsShown() and A.Settings.about:IsShown() and A.Settings.page == "about", "/awa about opens the About page")
about("en")
C.getSettings().lang = "de" C.applyAllSettings() about("de")
eq(A.Settings.suite.text:GetText(), "Teil der WASD AddOn Suite von 3mbr4ce", "settings list: suite line")
A.Settings.go("general") ok(not A.Settings.about:IsShown(), "other pages hide the About content")
A.Settings.suite:GetScript("OnClick")(A.Settings.suite) ok(A.Settings.about:IsShown(), "the suite line opens the About page")
A.Settings.search = "minimap" UI.refresh() ok(not A.Settings.about:IsShown(), "a search hides the About content")
slash("mini") ok(UI.ui.mini:IsShown(), "small window")
E.optionsPanel:GetScript("OnShow")(E.optionsPanel)
A.Options.button:GetScript("OnClick")(A.Options.button)
ok(UI.ui.frame:IsShown() and A.Settings.about:IsShown(), "Options > AddOns opens the About page")
chat() slash("help") ok(chat():find("/awa about: AWA und die WASD AddOn Suite", 1, true), "help lists the About page")

-- every page in both languages and looks, no error
for _, lang in ipairs({ "en", "de" }) do for _, look in ipairs({ "modern", "blizzard" }) do
  start() C.getSettings().lang, C.getSettings().look = lang, look C.setDemoMode(true) UI.show(true) C.applyAllSettings()
  for _, t in ipairs({ "home", "sessions", "smelting", "prices", "settings" }) do UI.selectTab(t) ok(UI.pages[t]:IsShown(), lang .. " " .. look .. " " .. t) end
  for _, p in ipairs(A.Settings.PAGES) do A.Settings.go(p.id) ok(UI.pages.settings.title:GetText() ~= "", p.id) end
  C.setDemoMode(false)
end end

-- a run: count, pause, stop, save
start() slash("start") M.advance(10)
E.loot(10620, "Thorium Ore", 3) E.loot(13463, "Dreamfoil", 1) M.advance(1)
eq(C.state.sessionCounts["Thorium Ore"], 3, "counts ore") eq(C.state.sessionCounts["Dreamfoil"], 1, "counts herbs")
slash("pause") local t = C.getElapsedSeconds() E.loot(10620, "Thorium Ore", 5) M.advance(20)
eq(C.getElapsedSeconds(), t, "paused time is not counted") eq(C.state.sessionCounts["Thorium Ore"], 3, "paused loot is not counted")
slash("resume") M.advance(5) slash("stop") C.saveCurrentSession("Test run")
eq(#E.AWASavedSessionsDB.sessions, 1, "run saved") eq(E.AWASavedSessionsDB.sessions[1].totalCollected, 4, "run total")
E.bags = { { 10620, 20 } } slash("bags") ok(#E.AWASavedSessionsDB.sessions + #E.AWASavedSessionsDB.history >= 2, "SCAN BAGS saves")

-- saved data of 4.0.0 stays as it was
local db = { dbVersion = 5, setupDone = true, isOpen = false, lastSessionId = 1, lastHistoryId = 1, market = {},
  settings = { lang = "de", look = "blizzard", windowScale = 90, trackHerbalism = false },
  sessions = { { id = 1, name = "Alt", durationSeconds = 600, totalCollected = 7, createdAt = "2026-12-30 18:00", layerSwaps = 1, note = "ok",
    items = { { name = "Thorium Ore", quantity = 7 } } } }, history = {} }
start({ db = db })
eq(E.AWASavedSessionsDB, db, "same saved table") eq(#db.sessions, 1, "old run is there") eq(db.sessions[1].name, "Alt", "old run name")
eq(A.lang(), "de", "language stays") eq(db.settings.look, "blizzard", "look stays") eq(db.settings.trackHerbalism, false, "choices stay")
slash("") UI.selectTab("sessions") ok(UI.ui.frame:IsShown() and not UI.pages.first:IsShown(), "no welcome page after an update")

-- no donations in the addon, and every text has a German one
for line in toc:gmatch("[^\r\n]+") do if line:match("^[^#].*%.lua$") and line ~= "Suite.lua" then
  local s = read("AWA/" .. line:gsub("\\", "/")):lower()
  for _, w in ipairs({ "ko%-?fi", "coffee", "kaffee", "donat", "spende" }) do ok(not s:find(w), line .. " has no " .. w) end
  for key in read("AWA/" .. line:gsub("\\", "/")):gmatch('L%["([^"]+)"%]') do ok(A.DE[key] or key:find("\\") or key == "English text", "German for " .. key) end
end end
for _, p in ipairs(A.Settings.PAGES) do
  for _, v in ipairs({ p.name, p.title or p.name, p.desc }) do ok(A.DE[v], "German for " .. v) end
  for _, r in ipairs(p.rows) do ok(A.DE[r.name], "German for " .. r.name) ok(A.DE[r.desc], "German for " .. r.desc) end
end
print(pass .. " passed, " .. fail .. " failed")
os.exit(fail == 0 and 0 or 1)
