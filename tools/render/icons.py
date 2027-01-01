"""Small drawn item icons (ore, stone, gem, elemental, herb, bar). They stand in for the game's own icons on the slides."""
import functools, math, random
from PIL import Image, ImageDraw
COL = {'Copper': (200, 112, 58), 'Tin': (170, 176, 184), 'Silver': (214, 222, 232), 'Iron': (150, 120, 104), 'Gold': (255, 204, 60), 'Mithril': (112, 190, 214),
       'Truesilver': (160, 214, 255), 'Dark Iron': (226, 84, 40), 'Heavy Thorium': (60, 214, 170), 'Thorium': (110, 190, 130), 'Pyrite': (240, 196, 70), 'Bauxite': (206, 120, 90),
       'Pitchblende': (186, 206, 62), 'Star Ruby': (226, 44, 62), 'Large Opal': (236, 214, 232), 'Blue Sapphire': (52, 104, 236), 'Huge Emerald': (38, 196, 92),
       'Arcane Crystal': (120, 226, 255), 'Black Diamond': (92, 92, 116), 'Torbernite': (92, 226, 120), 'Aquamarine': (86, 214, 214), 'Citrine': (252, 176, 46),
       'Elemental Earth': (176, 120, 62), 'Dreamfoil': (160, 110, 240), 'Golden Sansam': (255, 206, 62), 'Mountain Silversage': (226, 232, 240), 'Gromsblood': (206, 46, 60),
       'Plaguebloom': (150, 190, 70), 'Demonsage': (196, 70, 200), 'Icecap': (150, 214, 255), 'Black Lotus': (96, 70, 130), 'Azerothium': (70, 150, 230), 'Bronze': (196, 140, 70), 'Steel': (190, 198, 210)}


@functools.lru_cache(None)
def item(key):
    kind, name = key.split(':', 1)
    col = next((c for k, c in sorted(COL.items(), key=lambda x: -len(x[0])) if name.startswith(k)), None)
    rnd = random.Random(name)
    if not col: col = tuple(rnd.randrange(90, 240) for _ in range(3))
    n = 256; im = Image.new('RGBA', (n, n), (22, 21, 20, 255)); d = ImageDraw.Draw(im)
    sh = lambda c, f: tuple(min(255, int(v * f)) for v in c)
    if kind in ('ore', 'stone'):
        base = (104, 100, 96) if kind == 'ore' else {'Rough': (140, 120, 96), 'Coarse': (150, 134, 106), 'Heavy': (132, 130, 128), 'Solid': (116, 124, 138)}.get(name.split()[0], (150, 158, 172))
        p = [(46, 150), (72, 78), (134, 48), (196, 84), (216, 156), (170, 210), (86, 212)]
        d.polygon(p, fill=base); d.polygon([p[1], p[2], p[3], (136, 118)], fill=sh(base, 1.35)); d.polygon([(136, 118), p[3], p[4], p[5]], fill=sh(base, .7))
        if kind == 'ore':
            for x, y in ((92, 116), (146, 92), (176, 140), (116, 168), (152, 180), (74, 158)):
                r = rnd.randrange(11, 20); d.polygon([(x, y - r), (x + r, y), (x, y + r), (x - r, y)], fill=col); d.polygon([(x, y - r), (x + r, y), (x, y)], fill=sh(col, 1.3))
    elif kind == 'gem':
        d.polygon([(40, 104), (84, 54), (172, 54), (216, 104), (128, 214)], fill=col); d.polygon([(84, 54), (172, 54), (160, 104), (96, 104)], fill=sh(col, 1.45))
        d.polygon([(40, 104), (96, 104), (128, 214)], fill=sh(col, .78)); d.polygon([(216, 104), (160, 104), (128, 214)], fill=sh(col, .6))
    elif kind == 'elemental':
        for f, c in ((1, sh(col, .75)), (.62, col), (.3, sh(col, 1.5))):
            d.polygon([(128, 214 - 176 * f), (128 + 62 * f, 150), (128, 214), (128 - 62 * f, 150)], fill=c); d.ellipse([128 - 62 * f, 214 - 124 * f, 128 + 62 * f, 214], fill=c)
    elif kind == 'herb':
        d.line([(128, 226), (128, 104)], fill=(66, 140, 58), width=14)
        d.polygon([(128, 190), (64, 150), (78, 196)], fill=(84, 172, 72)); d.polygon([(128, 174), (194, 134), (182, 184)], fill=(70, 152, 62))
        for i in range(6):
            a = i * math.pi / 3; x, y = 128 + 36 * math.cos(a), 88 + 36 * math.sin(a); d.ellipse([x - 25, y - 25, x + 25, y + 25], fill=sh(col, 1 if i % 2 else .82))
        d.ellipse([108, 68, 148, 108], fill=(255, 226, 120))
    else:
        d.polygon([(34, 168), (76, 92), (222, 92), (192, 168)], fill=sh(col, 1.2)); d.polygon([(34, 168), (192, 168), (192, 200), (34, 200)], fill=col); d.polygon([(192, 168), (222, 92), (222, 126), (192, 200)], fill=sh(col, .65))
    return im
