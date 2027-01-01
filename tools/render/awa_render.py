"""Runs AWA's real code outside the game and draws the windows it builds.
Needs: pip install lupa pillow numpy."""
import math, os, re, functools
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
from lupa import lua51

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.environ.get('AWA_REPO') or os.path.join(HERE, '..', '..')
FONTS = os.path.join(HERE, 'fonts')
# free fonts in place of the game's own
FONT = {'FRIZQT': ('QuattrocentoSans-Bold.ttf', 1.0, True), 'SKURRI': ('Almendra-Bold.ttf', 1.0, True),
        'MORPHEUS': ('Metamorphous-Regular.ttf', .86, True)}


@functools.lru_cache(None)
def font(name, px):
    return ImageFont.truetype(os.path.join(FONTS, name), px)


def face(path, size):
    k = re.sub(r'\..*', '', (path or '').split('\\')[-1]).upper()
    f = FONT.get(k, FONT['FRIZQT'])
    return f[0], size * f[1]


TOK = re.compile(r'\|c([0-9a-fA-F]{8})|\|r|\|n|\n')


def runs(text, base):
    """[(word, colour)] lines of colour runs"""
    out, col, pos = [[]], base, 0
    for m in TOK.finditer(text):
        if m.start() > pos: out[-1].append((text[pos:m.start()], col))
        pos = m.end()
        t = m.group(0)
        if t.startswith('|c'):
            v = m.group(1); col = tuple(int(v[i:i + 2], 16) for i in (2, 4, 6)) + (base[3],)
        elif t == '|r': col = base
        else: out.append([])
    if pos < len(text): out[-1].append((text[pos:], col))
    return out


# the game's small price arrows sit inside the text: two private letters stand for them
ARROW = re.compile(r'\|T[^|]*Arrow-(Up|Down)-Up[^|]*\|t')
def arrows(t): return ARROW.sub(lambda m: '\ue000' if m.group(1) == 'Up' else '\ue001', t)


def tlen(f, s):
    n = s.count('\ue000') + s.count('\ue001')
    return f.getlength(s.replace('\ue000', '').replace('\ue001', '')) + n * f.size * .9


def tdraw(d, x, y, s, f, fill):
    for part in re.split('([\ue000\ue001])', s):
        if part in ('\ue000', '\ue001') and part:
            u = f.size; cy = y + sum(f.getmetrics()) / 2; k = -1 if part == '\ue000' else 1
            d.polygon([(x + u * .15, cy - k * u * .2), (x + u * .75, cy - k * u * .2), (x + u * .45, cy + k * u * .25)], fill=(111, 220, 106, 255) if k < 0 else (255, 125, 112, 255))
        else: d.text((x, y), part, font=f, fill=fill)
        x += tlen(f, part)


LINE = 1.16     # line distance in font sizes


def width(s, name, size): return tlen(font(name, 100), s) * size / 100


def layout(text, fpath, size, wrap, base=(1, 1, 1, 1)):
    name, size = face(fpath, size)
    lines = []
    for ln in runs(arrows(text), base):
        if not wrap: lines.append(ln); continue
        cur, w = [], 0
        for s, c in ln:
            for word in re.findall(r'\S+\s*|\s+', s):
                ww = width(word.rstrip(), name, size)
                if cur and w + ww > wrap + .5: lines.append(cur); cur, w = [], 0
                cur.append((word, c)); w += width(word, name, size)
        lines.append(cur)
    ws = [width(''.join(s for s, _ in l).rstrip(), name, size) for l in lines]
    return lines, ws, name, size


def measure(text, fpath, size, wrap):
    if isinstance(text, bytes): text = text.decode('utf8')
    lines, ws, _, s = layout(text, fpath, size, wrap)
    return max(ws or [0]) + .5, size * (1 + LINE * (len(lines) - 1))


class Game:
    """One pretend player with AWA installed."""
    def __init__(self, first='Aric', surname='Vale', w=1366, h=768, seed=7, clock=None):
        self.lua = lua = lua51.LuaRuntime(unpack_returned_tuples=True, encoding='utf8')
        self.W, self.H = w, h
        g = lua.globals()
        lua.execute('math.randomseed(%d)' % seed)
        self.M = M = lua.eval('function(p) return assert(loadfile(p))() end')(REPO + '/tests/wow_mock.lua')
        self.L = lua.eval('function(p, m, f) return assert(loadfile(p))(m, f) end')(HERE + '/wow_layout.lua', M, measure)
        if clock: M.jump(clock - 1765590000)
        g.M, g.L, g.first, g.surname = M, self.L, first, surname
        lua.execute('E = M.newClient({ first = first, surname = surname }) L.setup(E, %f, %f)' % (w, h))
        g.DIR = REPO + '/AWA'
        self.env = g.E

    def run(self, code): return self.lua.execute(code)

    def ops(self, frame):
        self.L.settle(self.env)
        return list(self.L.collect(frame).values())


# ---------------------------------------------------------------- drawing
@functools.lru_cache(None)
def texture(path):
    p = path.replace('\\', '/')
    if p.startswith('item:'): import icons; return icons.item(p[5:])
    if 'AddOns/AWA/' in p:
        f = REPO + '/AWA/' + p.split('AddOns/AWA/')[1]
        if not f.lower().endswith('.tga'): f += '.tga'
    else: print('no picture for', path); return None
    return Image.open(f).convert('RGBA')


def t4(v): return tuple(v[i] for i in (1, 2, 3, 4)) if v is not None else None


def blend(dst, src, x, y, clip, add=False):
    """src: float premultiplied-free RGBA array 0..1 onto the opaque float RGB dst"""
    h, w = src.shape[:2]
    x0, y0 = max(x, 0, clip[0]), max(y, 0, clip[1])
    x1, y1 = min(x + w, dst.shape[1], clip[2]), min(y + h, dst.shape[0], clip[3])
    if x1 <= x0 or y1 <= y0: return
    s = src[y0 - y:y1 - y, x0 - x:x1 - x]
    d = dst[y0:y1, x0:x1]
    a = s[..., 3:4]
    if add: d += s[..., :3] * a; np.clip(d, 0, 1, out=d)
    else: d *= 1 - a; d += s[..., :3] * a


def arr(im): return np.asarray(im, np.float32) / 255


def draw(dst, ops, ox, oy, S, H, skip=None):
    """ops onto dst; screen unit (0, H) lands on pixel (ox, oy), S pixels per unit"""
    big = (0, 0, dst.shape[1], dst.shape[0])
    for q in ops:
        o = q.o
        X, Y, W, Ht = ox + q.l * S, oy + (H - q.b - q.h) * S, q.w * S, q.h * S
        c = q.clip
        clip = big if c is None else (max(0, round(ox + c[1] * S)), max(0, round(oy + (H - c[4]) * S)),
                                      min(big[2], round(ox + c[3] * S)), min(big[3], round(oy + (H - c[2]) * S)))
        if q.kind == 'tex': draw_tex(dst, o, q, X, Y, W, Ht, clip, S)
        elif q.kind == 'line': draw_line(dst, o, q, ox, oy, S, H, clip)
        elif q.kind == 'backdrop': draw_backdrop(dst, X, Y, W, Ht, clip, S, q.alpha)
        else: draw_text(dst, o, q, X, Y, W, Ht, clip, S)


def draw_backdrop(dst, X, Y, W, H, clip, S, alpha):
    # a plain gold-edged dialog in place of the game's dialog art
    im = Image.new('RGBA', (round(W), round(H)))
    d = ImageDraw.Draw(im)
    e = max(1, S)
    d.rounded_rectangle([0, 0, W - 1, H - 1], 6 * S, fill=(12, 10, 9, 240), outline=(60, 48, 26, 255), width=round(5 * e))
    d.rounded_rectangle([1.5 * e, 1.5 * e, W - 1 - 1.5 * e, H - 1 - 1.5 * e], 5 * S, outline=(196, 160, 86, 255), width=round(1.6 * e))
    a = arr(im).copy(); a[..., 3] *= alpha
    blend(dst, a, round(X), round(Y), clip)


def draw_line(dst, o, q, ox, oy, S, H, clip):
    col, n = t4(o._col), 4                     # drawn four times as big, then made smaller, so it is smooth
    p = [ox + q.x1 * S, oy + (H - q.y1) * S, ox + q.x2 * S, oy + (H - q.y2) * S]
    t = (o._thick or 1) * q.es * S
    x0, y0 = math.floor(min(p[0], p[2]) - t), math.floor(min(p[1], p[3]) - t)
    w, h = math.ceil(max(p[0], p[2]) + t) - x0, math.ceil(max(p[1], p[3]) + t) - y0
    m = Image.new('L', (w * n, h * n)); d = ImageDraw.Draw(m)
    a, b = ((p[0] - x0) * n, (p[1] - y0) * n), ((p[2] - x0) * n, (p[3] - y0) * n)
    d.line([a, b], fill=255, width=max(1, round(t * n)))
    for c in (a, b): d.ellipse([c[0] - t * n / 2, c[1] - t * n / 2, c[0] + t * n / 2, c[1] + t * n / 2], fill=255)
    s = np.empty((h, w, 4), np.float32); s[:] = col
    s[..., 3] = arr(m.resize((w, h), Image.BOX)) * col[3] * q.alpha
    blend(dst, s, x0, y0, clip)


def draw_tex(dst, o, q, X, Y, W, H, clip, S):
    x0, y0, x1, y1 = round(X), round(Y), round(X + W), round(Y + H)
    if o._tex is None:                        # a plain colour; thin lines keep at least one pixel
        col = t4(o._col)
        if W <= 0.02 * S or H <= 0.02 * S: return
        x1, y1 = max(x1, x0 + 1), max(y1, y0 + 1)
        a0, b0, a1, b1 = max(x0, clip[0], 0), max(y0, clip[1], 0), min(x1, clip[2]), min(y1, clip[3])
        if a1 <= a0 or b1 <= b0: return
        s = np.empty((b1 - b0, a1 - a0, 4), np.float32); s[:] = (col[0], col[1], col[2], col[3] * q.alpha)
        blend(dst, s, a0, b0, clip); return
    im = texture(o._tex)
    if im is None or x1 <= x0 or y1 <= y0: return
    uv = t4(o._uv) or (0, 1, 0, 1)
    tw, th = im.size
    im = im.resize((x1 - x0, y1 - y0), Image.LANCZOS if (x1 - x0) > (uv[1] - uv[0]) * tw else Image.BOX,
                   box=(uv[0] * tw, uv[2] * th, uv[1] * tw, uv[3] * th))
    if o._rot:
        im = im.rotate(math.degrees(o._rot), Image.BICUBIC, expand=True)
        x0, y0 = round(X + W / 2 - im.width / 2), round(Y + H / 2 - im.height / 2)
    a = arr(im).copy()
    if o._desat: a[..., :3] = a[..., :3].mean(-1, keepdims=True)
    vc = t4(o._vc) or (1, 1, 1, 1)
    a[..., :3] *= vc[:3]
    a[..., 3] *= vc[3] * q.alpha
    blend(dst, a, x0, y0, clip, o._blend == 'ADD')


def draw_text(dst, o, q, X, Y, W, H, clip, S):
    tc = t4(o._tc) or (1, 1, 1, 1)
    base = tuple(round(v * 255) for v in tc[:3]) + (tc[3],)
    es, text = q.es, str(o._text)
    if q.kind == 'edit':
        ins = o._insets; X += ins[1] * es * S; W -= (ins[1] + ins[2]) * es * S
    wrap = W / S / es if (q.kind == 'text' and o._wrap is not False and o._w) else 0
    lines, ws, name, size = layout(text, o._font, o._fsize, wrap, base)
    px = size * es * S
    f = font(name, max(4, round(px, 2)))
    scale = es * S
    maxw = W + .8 * scale
    if not wrap and len(lines) == 1 and ws[0] * scale > maxw + 1:      # the game cuts with dots
        left, cut = maxw - tlen(f, '...'), []
        for s, c in lines[0]:
            while s and tlen(f, s) > left: s = s[:-1]
            cut.append((s, c)); left -= tlen(f, s)
            if left < 3: break
        cut.append(('...', cut[-1][1])); lines = [cut]; ws = [tlen(f, ''.join(s for s, _ in cut)) / scale]
        q.o.cut = True
    lh = o._fsize * LINE * scale
    tot = lh * (len(lines) - 1) + o._fsize * scale
    jv = o._jv or 'MIDDLE'
    y = Y if jv == 'TOP' else Y + H - tot if jv == 'BOTTOM' else Y + (H - tot) / 2
    flags = o._fflags or ''
    stroke = (2.0 if 'THICK' in flags else 1.0 if 'OUTLINE' in flags else 0) * scale
    pad = int(stroke + 8 * scale)
    asc, desc = f.getmetrics()
    j = o._jh or ('LEFT' if q.kind == 'edit' else 'CENTER')
    mw = max(ws) * scale
    im = Image.new('RGBA', (int(max(W, mw)) + 2 * pad + 2, int(tot) + 2 * pad + 2))
    sh = Image.new('RGBA', im.size)
    d, ds = ImageDraw.Draw(im), ImageDraw.Draw(sh)
    for i, (ln, w) in enumerate(zip(lines, ws)):
        w *= scale
        x = 0 if j == 'LEFT' else W - w if j == 'RIGHT' else (W - w) / 2
        x += max(0, (mw - W) / 2) if j == 'CENTER' else 0
        ty = i * lh + (o._fsize * scale - asc - desc) / 2
        for s, c in ln:
            if stroke: ds.text((pad + x, pad + ty), s, font=f, fill=(0, 0, 0, 255), stroke_width=round(stroke), stroke_fill=(0, 0, 0, 255))
            tdraw(d, pad + x, pad + ty, s, f, c[:3] + (255,))
            x += tlen(f, s)
    x0 = X - pad - (max(0, (mw - W) / 2) if j == 'CENTER' else 0)
    for layer in ([sh] if stroke else []) + [im]:
        a = arr(layer).copy(); a[..., 3] *= tc[3] * q.alpha
        blend(dst, a, round(x0), round(y - pad), clip)
