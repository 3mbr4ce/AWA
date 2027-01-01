"""Draws AWA's own windows with made-up runs, in both languages.   python3 shots.py <output folder> [scale]"""
import sys, os
from awa_render import *
OUT = sys.argv[1] if len(sys.argv) > 1 else 'out'; S = float(sys.argv[2]) if len(sys.argv) > 2 else 1.5
SETUP = '''
M.jump(1798800000 - 1765590000)              -- 1 January 2027
E = M.newClient({ first = "Aric", surname = "Vale" }) M.gather(E) L.setup(E, 1366, 768)
E.locale = LANG == "de" and "deDE" or "enUS"
E.geterrorhandler = function() return error end
local function boot(db)
  E.AWASavedSessionsDB = db
  A = M.load(E, DIR) C, UI = A.Core, A.UI
  E.fire("ADDON_LOADED", "AWA")
end
E.icon = function(id)
  local it = A.CATALOG_BY_ID[id] or A.MARKET_BY_ID[id]
  return it and "item:" .. (it.category or "bar") .. ":" .. it.name
end
if FRESH then boot(nil) E.fire("PLAYER_LOGIN") return end
boot(nil) E.AWASavedSessionsDB.setupDone = true
C.setDemoMode(true)                                 -- the addon's own sample data, used as if it was a real player's
local db = E.AWASavedSessionsDB
db.setupDone, db.settings = true, { lang = LANG, look = LOOK, miningSkillOverride = 300 }
db.activeRun = { isRunning = true, isPaused = false, sessionSwaps = 2, note = "Quiet layer, lots of Rich Thorium.", elapsedSeconds = 27 * 60 + 6,
  savedEpoch = E.time(), pendingSave = false, places = A.demoPlace(1, 81, E.time()),
  sessionCounts = { ["Thorium Ore"] = 38, ["Pitchblende"] = 4, ["Dense Stone"] = 20, ["Star Ruby"] = 2, ["Large Opal"] = 1, ["Elemental Earth"] = 2,
    ["Golden Sansam"] = 5, ["Dreamfoil"] = 6, ["Mountain Silversage"] = 3 } }
if LAYER then
  E.LayerSwapMini = { text = { GetText = function() return "Layer 4" end } }
  E.LayerSwapDB = { limit = { who = "Aric Vale", zones = { ["1449"] = { start = E.time() - 1500, moves = { E.time() - 1400, E.time() - 900, E.time() - 300 } } } } }
  E.SlashCmdList.LAYERSWAP = function() end E.LayerSwap = {}
end
E.bags = { { 10620, 67 }, { 249426, 4 }, { 12365, 36 }, { 7910, 4 }, { 12799, 1 }, { 7067, 2 }, { 13464, 5 }, { 13463, 20 }, { 13465, 3 } }
boot(db) E.fire("PLAYER_LOGIN") E.fire("PLAYER_ENTERING_WORLD", true, false) UI.show(true) M.advance(1)
'''
BIG, MINI = 'E.AWAMainFrame', 'E.AWAMiniFrame'


def boot(lang='en', look='modern', fresh=False, layer=True):
    g = Game.__new__(Game)
    g.lua = lua51.LuaRuntime(unpack_returned_tuples=True, encoding='utf8'); g.W, g.H = 1366, 768
    G = g.lua.globals()
    g.M = G.M = g.lua.eval('function(p) return assert(loadfile(p))() end')(REPO + '/tests/wow_mock.lua')
    g.L = G.L = g.lua.eval('function(p, m, f) return assert(loadfile(p))(m, f) end')(HERE + '/wow_layout.lua', G.M, measure)
    G.DIR, G.LANG, G.LOOK, G.FRESH, G.LAYER = REPO + '/AWA', lang, look, fresh, layer
    g.run(SETUP); g.env = G.E
    return g


def shot(g, name, frame, pad=24):
    g.run('M.advance(.3)')
    ops = g.ops(g.lua.eval(frame)); l, b, w, h = g.L.rect(g.lua.eval(frame))
    img = np.empty((round((h + 2 * pad) * S), round((w + 2 * pad) * S), 3), np.float32); img[:] = np.array((22, 26, 32), np.float32) / 255
    draw(img, ops, (pad - l) * S, (pad - (g.H - b - h)) * S, S, g.H)
    Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8)).save(f'{OUT}/{name}.png')
    for q in ops:
        if q.o.cut: print('CUT', name, q.o._text); q.o.cut = None


def main():
    os.makedirs(OUT, exist_ok=True)
    for lang in ('en', 'de'):
        g = boot(lang, fresh=True); shot(g, f'welcome-{lang}', BIG)
        for look in ('modern', 'blizzard'):
            g = boot(lang, look); k = f'{lang}-{look}'
            for t in ('home', 'sessions', 'smelting', 'prices'): g.run(f'UI.selectTab("{t}")'); shot(g, f'{t}-{k}', BIG)
            g.run('A.About.open()'); shot(g, f'about1-{k}', BIG)
            g.run('local s = A.Settings.scroll s:GetScript("OnMouseWheel")(s, -99)'); shot(g, f'about2-{k}', BIG)
            g.run('UI.setMini(true)'); shot(g, f'mini-{k}', MINI)
        g = boot(lang)
        g.run('C.getSettings().showAll = true UI.selectTab("settings")')
        for t in ('general', 'windows', 'gather', 'market', 'smelt', 'layer', 'lsall', 'data'): g.run(f'A.Settings.go("{t}")'); shot(g, f'set-{t}-{lang}', BIG)


if __name__ == '__main__': main()
