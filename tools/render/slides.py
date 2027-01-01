"""Makes the ten showcase slides (4K and 1080p) and the single window pictures.   python3 slides.py <output folder>
The addon's real code runs with its own sample data and made-up runs; this script only draws what it builds."""
import sys, os, re
from concurrent.futures import ThreadPoolExecutor
OUT = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else 'out'); sys.argv = [sys.argv[0], OUT]
import shots
from awa_render import *

VER = re.search(r'## Version: (\S+)', open(REPO + '/AWA/AWA.toc', encoding='utf8').read()).group(1)
for d in ('slides', 'slides-4k', 'windows'): os.makedirs(f'{OUT}/{d}', exist_ok=True)
K = 2                                        # 4K pixels per slide unit (1920 x 1080 units)
GOLD, INK, DIM = (255, 209, 0), (243, 239, 230), (190, 184, 171)
WINBG = (23, 24, 27)
MINI, BIG = shots.MINI, shots.BIG
KEYS = ('tex', 'col', 'uv', 'rot', 'desat', 'vc', 'blend', 'tc', 'text', 'insets', 'wrap', 'font', 'fsize', 'jv', 'jh', 'fflags', 'w', 'thick')


class Snap(list): pass
class O: pass


def snap(g, frame):
    """a copy of the picture list, so the game can go on"""
    out, fr = Snap(), g.lua.eval(frame)
    for q in g.ops(fr):
        o, s = O(), O()
        for k in KEYS:
            v = getattr(q.o, '_' + k)
            if k in ('col', 'uv', 'vc', 'tc') and v is not None: v = {i: v[i] for i in (1, 2, 3, 4)}
            if k == 'insets' and v is not None: v = {1: v[1], 2: v[2]}
            setattr(o, '_' + k, v)
        s.o = o; s.kind = q.kind; s.l, s.b, s.w, s.h = q.l, q.b, q.w, q.h
        s.clip = None if q.clip is None else {i: q.clip[i] for i in (1, 2, 3, 4)}
        s.es, s.alpha = q.es, q.alpha
        if q.kind == 'line': s.x1, s.y1, s.x2, s.y2 = q.x1, q.y1, q.x2, q.y2
        out.append(s)
    out.rect = tuple(g.L.rect(fr))
    return out


# ------------------------------------------------------------------ the pictures
P = {}
def page(g, name, tab): g.run(f'UI.selectTab("{tab}") M.advance(.3)'); P[name] = snap(g, BIG)


g = shots.boot(fresh=True); P['welcome'] = snap(g, BIG)
g = shots.boot(); run = g.run
page(g, 'home', 'home'); page(g, 'sessions', 'sessions'); page(g, 'smelting', 'smelting')
run('A.Prices.open(10620) M.advance(.3)'); P['prices'] = snap(g, BIG)
for k in ('general', 'gather', 'market', 'layer', 'data'): run(f'UI.selectTab("settings") A.Settings.go("{k}") M.advance(.3)'); P['set-' + k] = snap(g, BIG)
run('A.About.open() M.advance(.3)'); P['about'] = snap(g, BIG)
run('local s = A.Settings.scroll s:GetScript("OnMouseWheel")(s, -99)'); P['about-links'] = snap(g, BIG)
run('UI.setMini(true) M.advance(.3)'); P['mini'] = snap(g, MINI)
run('UI.refreshMini() C.stopSession() M.advance(.3)'); P['mini-stop'] = snap(g, MINI)
run('UI.showReminder("mining") UI.ui.reminder.icon:SetTexture("item:ore:Copper Ore")'); P['reminder'] = snap(g, 'E.AWAReminderFrame')
run('UI.hideReminder() UI.setMini(false) A.saveBagScan() UI.selectTab("sessions") M.advance(.3)'); P['bags'] = snap(g, BIG)
g = shots.boot('de'); page(g, 'home-de', 'home'); g.run('UI.setMini(true) M.advance(.3)'); P['mini-de'] = snap(g, MINI)
g = shots.boot(look='blizzard'); page(g, 'home-blizzard', 'home'); g.run('UI.setMini(true) M.advance(.3)'); P['mini-blizzard'] = snap(g, MINI)
g = shots.boot()
for k in P: print(k, [round(v) for v in P[k].rect[2:]], end='  ')
print()

# ------------------------------------------------------------------ slide parts
full = (0, 0, 1920 * K, 1080 * K)


def scene(n):
    """a dark night sky with the addon's green and gold, a little different on every slide"""
    y, x = np.mgrid[0:270, 0:480].astype(np.float32); x /= 480; y /= 270
    c = np.empty((270, 480, 3), np.float32); c[:] = np.array((11, 15, 14), np.float32) / 255
    for cx, cy, r, col, a in ((.12 + n * .08, .05, .55, (46, 130, 84), .34), (.95 - n * .07, 1.0, .5, (150, 100, 30), .22)):
        d = np.exp(-(((x - cx) * 1.6) ** 2 + (y - cy) ** 2) / r ** 2 * 2.2)[..., None]
        c += d * a * np.array(col, np.float32) / 255
    big_ = [np.asarray(Image.fromarray(c[..., i]).resize((1920 * K, 1080 * K), Image.BICUBIC)) for i in range(3)]
    c = np.stack(big_, -1); rng = np.random.default_rng(n)
    c += rng.random(c.shape[:2])[..., None].astype(np.float32) * .006       # against colour steps
    return np.ascontiguousarray(np.clip(c, 0, 1))


HEAD, BODY = 'Quattrocento-Bold.ttf', 'QuattrocentoSans-Bold.ttf'


def write(c, x, y, s, size, col=INK, name=BODY, align='l', wrap=None, lead=1.3):
    f = font(name, round(size * K))
    lines = []
    for para in s.split('\n'):
        cur = ''
        for w in para.split(' '):
            t = cur + ' ' + w if cur else w
            if wrap and cur and f.getlength(t) > wrap * K: lines.append(cur); cur = w
            else: cur = t
        lines.append(cur)
    im = Image.new('RGBA', (int(max(f.getlength(l) for l in lines)) + 24 * K, int(len(lines) * size * lead * K + size * K)))
    d = ImageDraw.Draw(im)
    for i, l in enumerate(lines):
        lx = 8 * K + (0 if align == 'l' else (im.width - 16 * K - f.getlength(l)) * (.5 if align == 'c' else 1))
        d.text((lx, i * size * lead * K), l, font=f, fill=col + (255,))
    X = x * K - 8 * K - (0 if align == 'l' else (im.width - 16 * K) * (.5 if align == 'c' else 1))
    if X < 0 or X + im.width - 16 * K > c.shape[1]: print('TEXT OUTSIDE', s)
    blend(c, arr(im), round(X), round(y * K), full)
    return y + len(lines) * size * lead


def shadow(c, x, y, w, h, r=22, a=.6):
    im = Image.new('L', (round((w + 4 * r) * K), round((h + 4 * r) * K)))
    ImageDraw.Draw(im).rectangle([2 * r * K, 2 * r * K, (2 * r + w) * K, (2 * r + h) * K], fill=round(255 * a))
    s = np.zeros((im.height, im.width, 4), np.float32); s[..., 3] = arr(im.filter(ImageFilter.GaussianBlur(r * K * .8)))
    blend(c, s, round((x - 2 * r) * K), round((y - 2 * r + 8) * K), full)


def put(c, pic, x, y, scale=1.0, crop=None):
    """a AWA window (or a part of one) with its top left corner at x, y. crop: (left, top, width, height) in its own units"""
    l, b, w, h = pic.rect
    top = g.H - b - h
    cl, ct, cw, ch = crop or (0, 0, w, h)
    if x < 0 or y < 0 or x + cw * scale > 1921 or y + ch * scale > 1081: print('OUTSIDE', x, y, cw * scale, ch * scale)
    shadow(c, x, y, cw * scale, ch * scale)
    S = scale * K
    x0, y0, x1, y1 = round(x * K), round(y * K), round((x + cw * scale) * K), round((y + ch * scale) * K)
    sub = c[y0:y1, x0:x1]; sub[:] = np.array(WINBG, np.float32) / 255
    draw(sub, pic, -(l + cl) * S, -(top + ct) * S, S, g.H)
    if crop:
        for a in (sub[:K], sub[-K:], sub[:, :K], sub[:, -K:]): a[:] = np.array((76, 74, 66), np.float32) / 255
    return x + cw * scale, y + ch * scale


def title(c, head, sub): write(c, 60, 38, head, 54, GOLD, HEAD); write(c, 62, 112, sub, 25, INK)
def mark(c, n): write(c, 1860, 1040, 'AWA %s  ·  %d / 10' % (VER, n), 15, DIM, align='r')


def notes(c, x, y, wrap, items, gap=34):
    for h, t in items: y = write(c, x, y, h, 30, GOLD, HEAD); y = write(c, x, y + 4, t, 23, INK, wrap=wrap) + gap
    return y


pool = ThreadPoolExecutor(4)
def save(c, n, name):
    mark(c, n); im = Image.fromarray((np.clip(c, 0, 1) * 255 + .5).astype('uint8')); f = 'awa-%s-%02d-%s.png' % (VER, n, name)
    pool.submit(im.save, f'{OUT}/slides-4k/{f}'); pool.submit(im.resize((1920, 1080), Image.LANCZOS).save, f'{OUT}/slides/{f}', optimize=True)


# ------------------------------------------------------------------ the slides
def picture(c, path, x, y, size): blend(c, arr(Image.open(path).convert('RGBA').resize((round(size * K),) * 2, Image.LANCZOS)), round(x * K), round(y * K), full)
LOGO, WASD = REPO + '/docs/logo.png', REPO + '/docs/wasd-logo.png'
def window(n, head, sub, pic, items):
    c = scene(n); title(c, head, sub); put(c, P[pic], 60, 196, 1.42); notes(c, 1385, 210, 470, items); return c


# 1 cover
c = scene(0)
picture(c, LOGO, 72, 130, 180)
y = write(c, 72, 336, 'Azeroth\nWeighing\n& Assay', 96, GOLD, HEAD, lead=1.1)
y = write(c, 74, y + 24, 'Was that farm worth your time?', 29, INK, wrap=520)
y = write(c, 74, y + 14, 'For World of Warcraft: Forever\nVersion %s  ·  Type /awa' % VER, 21, DIM)
picture(c, WASD, 74, y + 32, 54); write(c, 142, y + 44, 'Part of WASD AddOn Suite by 3mbr4ce', 21, INK)
put(c, P['home'], 660, 150, 1.33); put(c, P['mini'], 590, 690, 1.45)
save(c, 1, 'cover')

# 2 start
c = scene(1)
title(c, 'Ready in a few seconds', 'Three quick choices, and AWA starts counting.')
put(c, P['welcome'], 60, 196, 1.3); put(c, P['reminder'], 1265, 196, 1.75)
notes(c, 1265, 396, 590, (('Forgot to start?', 'AWA reminds you when you gather and no run is going. Never in combat.'),
    ('Just gather', 'Press Start once. Every ore, stone, gem and herb you loot is counted.'),
    ('Nothing gets lost', 'A run goes on after a reload or a relog. Paused time is not counted.')))
save(c, 2, 'quick-start')

# 3 small window
c = scene(2)
title(c, 'Small while you farm', 'The small window shows the time, the value and what you picked up.')
put(c, P['mini'], 60, 196, 2.2); put(c, P['mini-stop'], 60, 660, 1.7)
notes(c, 960, 214, 860, (('Only what you need', 'Time, value so far and your loot. "+" opens the big window, "-" makes it small again.'),
    ('Opens by itself', 'If AWA is closed during a run, the small window comes back when you gather. Never in combat.'),
    ('Stop, then choose', 'Press Resume to go on or Save to keep the run, right in the small window.'),
    ('Named for you', 'A saved run is named after the place where you gathered.')))
save(c, 3, 'small-window')

save(window(3, 'Your run at a glance', 'Home answers the one question that matters: is this spot worth it?', 'home',
    (('Gold per hour', 'From your last auction house prices.'), ('Everything counts', 'What this run brought, what is in your bags and what each piece is worth.'),
     ('Where you are', 'Zone, area and coordinates are saved with the run.'), ('Layer and swaps', 'Only if you also use the LayerSwap addon.'))), 4, 'home')
save(window(4, 'Compare your runs', 'AWA keeps your last 50 runs, and you save the ones you like.', 'sessions',
    (('Best gold per hour', 'The best run is marked. Sort by date or by gold per hour.'), ('All the details', 'Time, items, place, value and your own note.'),
     ('Merge runs', 'Put several runs into one.'))), 5, 'sessions')
save(window(5, 'What is in your bags?', 'SCAN BAGS values the raw materials you carry. No timer needed.', 'bags',
    (('One click', 'The yellow button on Home, or type /awa bags.'), ('Saved for you', 'You find every scan under Sessions.'),
     ('Sell or smelt', 'Open it in Smelting and see what to do with it.'))), 6, 'bags')
save(window(6, 'Know the price', 'Open the auction house, and AWA reads the prices by itself.', 'prices',
    (('A clear curve', 'See if a price is low, normal or high right now.'), ('Every scan', 'Lowest, average and highest price, and a bar from red to green.'),
     ('Your own data', 'Prices come from your scans. Without one, AWA uses the vendor price.'))), 7, 'prices')
save(window(7, 'Sell it raw or smelt it?', 'AWA tells you what brings more.', 'smelting',
    (('What to do', 'A simple list for this run or a saved one.'), ('Coal included', 'How much you need and what it costs.'),
     ('Your skill counts', 'Only recipes your Mining skill allows.'), ('All recipes', 'With cost, worth and profit.'))), 8, 'smelting')

# 9 suite and settings
c = scene(8)
title(c, 'Part of the WASD AddOn Suite', 'Four small addons by 3mbr4ce. Same look, same version, one job each.')
put(c, P['about'], 60, 196, 1.42)
picture(c, WASD, 1385, 196, 130)
notes(c, 1385, 352, 470, (('The other three', 'DSD tracks world PvP, DWD your way to the next level, and WSW asks for buffs.'),
    ('Every second Saturday', 'All four get their update together.'), ('English and German', 'Switch in Settings, without a reload.'),
    ('Settings with a search', 'Every setting says in one line what it does.')))
save(c, 9, 'wasd-addon-suite')

# 10 everything
c = scene(9)
title(c, 'Everything in AWA', 'Two looks, English and German, no other addon needed.')
for x, k, t in ((60, 'mini-blizzard', 'Blizzard look'), (500, 'mini-de', 'German')):
    put(c, P[k], x, 196, 1.12); write(c, x + 208, 430, t, 20, DIM, align='c')
ALL = ['Counts ore, stones, gems', 'Counts herbs and elementals', 'Timer with pause', 'Value and gold per hour', 'Zone and coordinates', 'Notes for every run', 'SCAN BAGS',
       'Last 50 runs kept', 'Save, rename and merge', 'Auction house scan', 'Price chart', 'What to smelt', 'Coal and profit', 'Forge and boost options',
       'Small window', 'Start reminder', 'Modern and Blizzard look', 'English and German', 'Settings with a search', 'Sample data to try', 'LayerSwap (optional)']
write(c, 60, 500, 'All features', 30, GOLD, HEAD)
for i, t in enumerate(ALL): write(c, 60 + i // 7 * 300, 554 + i % 7 * 42, t, 21, INK)
write(c, 1010, 190, 'Commands', 30, GOLD, HEAD)
CMD = [('/awa', 'open or close AWA'), ('/awa start', 'also pause, resume, stop, reset'), ('/awa mini', 'small or big window'), ('/awa bags', 'value what is in your bags'),
       ('/awa scan', 'read the auction house prices'), ('/awa settings', 'open the settings'), ('/awa about', 'AWA and the WASD AddOn Suite'), ('/awa help', 'list all commands')]
for i, (a, b) in enumerate(CMD): write(c, 1010, 246 + i * 46, a, 24, GOLD); write(c, 1260, 246 + i * 46, b, 24, INK)
write(c, 1010, 660, 'Links', 30, GOLD, HEAD)
for i, (a, b) in enumerate((('CurseForge', 'curseforge.com/members/3mbr4ce'), ('GitHub', 'github.com/3mbr4ce/awa'), ('YouTube', 'youtube.com/@3mbr4ce'), ('All links', 'linktr.ee/3mbr4ce'))):
    write(c, 1010, 714 + i * 42, a, 22, DIM); write(c, 1260, 714 + i * 42, b, 22, INK)
picture(c, WASD, 60, 920, 74); write(c, 152, 940, 'Part of WASD AddOn Suite by 3mbr4ce', 26, GOLD)
save(c, 10, 'everything')

# ------------------------------------------------------------------ single windows, 2x
for i, k in enumerate(P, 1):
    l, b, w, h = P[k].rect
    im = np.zeros((round(h * 2), round(w * 2), 3), np.float32); im[:] = np.array(WINBG, np.float32) / 255
    draw(im, P[k], -l * 2, -(g.H - b - h) * 2, 2, g.H)
    Image.fromarray((np.clip(im, 0, 1) * 255 + .5).astype('uint8')).save(f'{OUT}/windows/awa-{VER}-window-{i:02d}-{k}.png', optimize=True)
pool.shutdown()
