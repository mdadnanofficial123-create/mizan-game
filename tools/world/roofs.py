"""Detail for the maps: what a town looks like from above. Roofs of many kinds with light from the upper left, soft shadows as long as a house is high,
trees, cars, crossings. Shared by noor_new.py and noor_on_map.py. Everything takes the four corners in pixels and m, the pixels of one metre."""
import math
from PIL import Image, ImageDraw, ImageFilter

rgb = lambda h: tuple(int(h[i:i + 2], 16) for i in (1, 3, 5)) if isinstance(h, str) else h
def tone(c, k): return tuple(max(0, min(255, int(v * k))) for v in rgb(c))
FLAT = ("#d8c3a2", "#cdb595", "#dccbb0", "#c8b29a", "#d3bba6", "#c4a98a")
TILE = ("#b8694a", "#a85a40", "#c07a55", "#9c6248")
OLD = ("#d2a874", "#c99d6b", "#dbb686", "#c08f5f")
GREY = ("#b9bfc8", "#a9b1bd", "#c6c8cb", "#b3b0ab")
GLASS = ("#8fa6bd", "#7f98b3", "#9db3c6", "#8798ab")


def at(q, u, v):
    """A place on a roof, both from -1 to 1."""
    a, b, c, d = [(1 - u) * (1 - v) / 4, (1 + u) * (1 - v) / 4, (1 + u) * (1 + v) / 4, (1 - u) * (1 + v) / 4]
    return tuple(a * q[0][i] + b * q[1][i] + c * q[2][i] + d * q[3][i] for i in (0, 1))


def part(q, u0, v0, u1, v1): return [at(q, u0, v0), at(q, u1, v0), at(q, u1, v1), at(q, u0, v1)]


def shades(size, items):
    """All shadows on one sheet, so that they never lie twice on each other. items: (corners, length in pixels)."""
    s = Image.new("L", size, 0); d = ImageDraw.Draw(s)
    for q, far in items:
        n = max(2, int(far / 3))
        for i in range(n + 1): d.polygon([(x + far * i / n, y + far * .8 * i / n) for x, y in q], fill=255)
    return s.filter(ImageFilter.GaussianBlur(1.5))


def cast(im, sheet, dark=.30):
    im.paste(Image.new("RGB", im.size, (52, 44, 62)), (0, 0), sheet.point(lambda v: int(v * dark)))


def ball(d, c, r, col):
    for k, f, o in ((1, .72, 0), (.82, .92, .10), (.55, 1.12, .22), (.25, 1.3, .32)):
        x, y = c[0] - r * o, c[1] - r * o; d.ellipse([x - r * k, y - r * k, x + r * k, y + r * k], fill=tone(col, f))


def tree(d, c, r, rnd):
    col = rnd.choice(("#6fa35a", "#7fb068", "#5f9450", "#8aba70")); d.ellipse([c[0] - r * .7, c[1] - r * .6, c[0] + r * 1.4, c[1] + r * 1.3], fill=(120, 134, 96))
    for i in range(7): a = i * .9 + rnd.random(); x, y = c[0] + math.cos(a) * r * .5, c[1] + math.sin(a) * r * .5; k = r * .58; d.ellipse([x - k, y - k, x + k, y + k], fill=tone(col, .86))
    for i in range(4): a = 3.4 + i * .7; x, y = c[0] + math.cos(a) * r * .32, c[1] + math.sin(a) * r * .32; k = r * .4; d.ellipse([x - k, y - k, x + k, y + k], fill=tone(col, 1.13))


def car(d, c, a, m, col, long=4.3):
    p = lambda u, v: (c[0] + (u * math.cos(a) - v * math.sin(a)) * m, c[1] + (u * math.sin(a) + v * math.cos(a)) * m)
    b = lambda u0, u1, v: [p(u0, -v), p(u1, -v), p(u1, v), p(u0, v)]; h = long / 2
    d.polygon([(x + m * .35, y + m * .35) for x, y in b(-h, h, .95)], fill=(128, 122, 116)); d.polygon(b(-h, h, .92), fill=tone(col, 1)); d.polygon(b(h * .18, h * .5, .75), fill=(52, 62, 74)); d.polygon(b(-h * .72, -h * .5, .72), fill=(62, 72, 84)); d.polygon(b(-h * .46, h * .14, .74), fill=tone(col, 1.18))


def zebra(d, c, a, half, m):
    for i in range(int(half * 2 / 1.1)):
        v = -half + .6 + i * 1.1; p = lambda u, w: (c[0] + (u * math.cos(a) - w * math.sin(a)) * m, c[1] + (u * math.sin(a) + w * math.cos(a)) * m)
        d.polygon([p(-1.3, v - .27), p(1.3, v - .27), p(1.3, v + .27), p(-1.3, v + .27)], fill=(250, 250, 246))


def dashes(d, line, m, col, on=3, off=4, wide=.22):
    s, seg = 0.0, on + off
    for a, b in zip(line, line[1:]):
        far = math.dist(a, b) / m; t = 0.0
        while t < far:
            k = s % seg; go = min(far - t, (on if k < on else seg) - k + 1e-3)
            if k < on: d.line([tuple(a[i] + (b[i] - a[i]) * t / far for i in (0, 1)), tuple(a[i] + (b[i] - a[i]) * (t + go) / far for i in (0, 1))], fill=col, width=max(1, round(wide * m)))
            t += go; s += go


def flat(d, q, m, col, rnd, w, h):
    """A flat roof: a parapet, a stair house, tanks, dishes, washing."""
    e = min(.45 / w * 2, .3), min(.45 / h * 2, .3); d.polygon(q, fill=tone(col, 1.14), outline=tone(col, .55)); i = part(q, -1 + e[0], -1 + e[1], 1 - e[0], 1 - e[1]); d.polygon(i, fill=tone(col, .93))
    d.line([i[3], i[0], i[1]], fill=tone(col, .68), width=max(1, round(.3 * m)))  # The parapet's own shadow.
    if w > 11 and rnd.random() < .5: u = rnd.uniform(-.2, .3); d.line([at(q, u, -1 + e[1]), at(q, u, 1 - e[1])], fill=tone(col, .76), width=max(1, round(.2 * m)))
    su, sv = rnd.choice((-1, 1)) * (.9 - 2.6 / w), rnd.choice((-1, 1)) * (.9 - 2.4 / h); a, b = 2.6 / w, 2.2 / h
    if w > 6 and h > 6:
        d.polygon([(x + m * .8, y + m * .7) for x, y in part(q, su - a, sv - b, su + a, sv + b)], fill=tone(col, .66)); d.polygon(part(q, su - a, sv - b, su + a, sv + b), fill=tone(col, 1.2), outline=tone(col, .6))
    for _ in range(rnd.randint(1, 3)):
        c = at(q, rnd.uniform(-.6, .6), rnd.uniform(-.6, .6)); k = rnd.random(); r = rnd.uniform(.5, .75) * m
        if k < .45: d.ellipse([c[0] - r + m * .4, c[1] - r + m * .4, c[0] + r + m * .4, c[1] + r + m * .4], fill=tone(col, .66)); ball(d, c, r, rnd.choice(("#4f7fae", "#3d3f45", "#d9dcdd")))
        elif k < .75: d.rectangle([c[0] - r, c[1] - r * .7, c[0] + r, c[1] + r * .7], fill=(228, 230, 230), outline=(120, 120, 122)); d.ellipse([c[0] - r * .5, c[1] - r * .5, c[0] + r * .5, c[1] + r * .5], fill=(150, 154, 158))
        else: d.pieslice([c[0] - r, c[1] - r, c[0] + r, c[1] + r], 120, 330, fill=(240, 240, 238), outline=(130, 130, 130))
    if rnd.random() < .3:
        v = rnd.uniform(-.5, .5)
        for t in range(5): x, y = at(q, -.5 + t * .2, v); d.rectangle([x, y, x + .7 * m, y + .5 * m], fill=rnd.choice(((250, 250, 250), (200, 90, 80), (80, 130, 170), (230, 190, 90))))


def gable(d, q, m, col, w, h):
    """Tiles on both sides of a ridge along the longer side; the side towards the light is brighter."""
    if h > w: q = q[1:] + q[:1]; w, h = h, w
    lit = (q[0][1] + q[1][1]) + (q[0][0] + q[1][0]) * .5 < (q[2][1] + q[3][1]) + (q[2][0] + q[3][0]) * .5
    d.polygon(part(q, -1, -1, 1, 0), fill=tone(col, 1.16 if lit else .8)); d.polygon(part(q, -1, 0, 1, 1), fill=tone(col, .8 if lit else 1.16))
    for k in range(1, int(h / 1.1)):
        v = -1 + k * 2.2 / h; d.line([at(q, -1, v), at(q, 1, v)], fill=tone(col, (1.02 if (v < 0) == lit else .7)), width=max(1, round(.13 * m)))
    d.line([at(q, -1, 0), at(q, 1, 0)], fill=tone(col, 1.35), width=max(1, round(.4 * m))); d.line(q + q[:1], fill=tone(col, .5), width=max(1, round(.18 * m)))
    c = part(q, .45, -.55, .45 + 1.6 / w, -.55 + 1.6 / h); d.polygon(c, fill=(150, 120, 104), outline=(80, 60, 54))


def court(d, q, m, col, rnd, w, h):
    flat(d, q, m, col, rnd, w, h); a, b = .42, .42; d.polygon(part(q, -a, -b, a, b), fill=tone(col, .5)); d.polygon(part(q, -a + .12, -b + .14, a, b), fill=(222, 208, 178)); c = at(q, .06, .06)
    if rnd.random() < .6: tree(d, c, min(w, h) * .13 * m, rnd)
    else: r = .8 * m; d.ellipse([c[0] - r, c[1] - r, c[0] + r, c[1] + r], fill=(112, 178, 196), outline=(240, 236, 224))


def tower(d, q, m, col, rnd):
    d.polygon(q, fill=tone(col, 1.18), outline=tone(col, .5)); d.polygon(part(q, -.86, -.86, .86, .86), fill=tone(col, .86)); d.polygon(part(q, -.55, -.5, .2, .35), fill=tone(col, 1.08), outline=tone(col, .55))
    for u in (-.4, -.15): c = at(q, u, -.1); r = 1.1 * m; d.ellipse([c[0] - r, c[1] - r, c[0] + r, c[1] + r], fill=(222, 226, 230), outline=(110, 116, 124))
    for k in range(6): d.line([at(q, .4, -.7 + k * .25), at(q, .75, -.7 + k * .25)], fill=(58, 86, 122), width=max(1, round(.9 * m)))


def shed(d, q, m, col, w, h):
    if h > w: q = q[1:] + q[:1]; w, h = h, w
    d.polygon(q, fill=tone(col, 1), outline=tone(col, .5)); n = max(4, int(w / 1.2))
    for k in range(n): u = -1 + (k + .5) * 2 / n; d.line([at(q, u, -1), at(q, u, 1)], fill=tone(col, .88 if k % 2 else 1.12), width=max(1, round(.3 * m)))
    for u in (-.6, 0, .6): d.polygon(part(q, u - .1, -.6, u + .1, -.2), fill=(206, 226, 232)); d.polygon(part(q, u - .1, .2, u + .1, .6), fill=(206, 226, 232))
    d.line([at(q, -1, 0), at(q, 1, 0)], fill=tone(col, 1.3), width=max(1, round(.3 * m)))


def raw(d, q, m, rnd):
    """Half built: a slab with columns, a piece of wall, sand and bricks."""
    d.polygon(q, fill=(196, 192, 184), outline=(128, 122, 114)); d.polygon(part(q, -.3, -.8, .75, .1), fill=(176, 172, 164))
    for u in (-.85, 0, .85):
        for v in (-.85, 0, .85): x, y = at(q, u, v); r = .32 * m; d.rectangle([x - r, y - r, x + r, y + r], fill=(112, 108, 104))
    d.line([at(q, -.85, -.85), at(q, -.85, .85), at(q, .1, .85)], fill=(168, 104, 78), width=max(1, round(.5 * m))); ball(d, at(q, .45, .5), 1.0 * m, "#d8bb80")


def lot(d, q, m, rnd):
    d.polygon(q, fill=(214, 200, 168)); d.line(q + q[:1], fill=(158, 140, 108), width=max(1, round(.22 * m)))
    for _ in range(9): x, y = at(q, rnd.uniform(-.8, .8), rnd.uniform(-.8, .8)); r = rnd.uniform(.2, .55) * m; d.ellipse([x - r, y - r, x + r, y + r], fill=rnd.choice(((172, 158, 128), (150, 168, 112), (188, 176, 150), (164, 110, 84))))


def masjid(d, q, m, w, h, col="#efe6d2"):
    """Prayer hall under a dome, a court with arcades, a minaret."""
    d.polygon(q, fill=tone(col, 1.03), outline=tone(col, .5)); d.polygon(part(q, -.86, .08, .86, .88), fill=tone(col, .74)); d.polygon(part(q, -.7, .2, .7, .76), fill=(232, 222, 198)); c = at(q, 0, .48); r = min(w, h) * .07 * m; d.ellipse([c[0] - r, c[1] - r, c[0] + r, c[1] + r], fill=(112, 178, 196), outline=(250, 246, 236))
    k = min(w, h) * .24 * m; c = at(q, 0, -.45); d.ellipse([c[0] - k * .8, c[1] - k * .8, c[0] + k * 1.35, c[1] + k * 1.25], fill=tone(col, .7)); ball(d, c, k, "#2f9a8c")
    for u in (-.72, .72): ball(d, at(q, u, -.45), k * .42, "#2f9a8c")
    c = at(q, .88, .9); d.ellipse([c[0] - m * .6, c[1] - m * .6, c[0] + m * 2.6, c[1] + m * 2.4], fill=tone(col, .62)); ball(d, c, 1.5 * m, "#f3ead6")


def pick(kind, use, w, h, rnd):
    if use == "masjid": return "masjid"
    if use in ("works", "farm", "garage", "market", "fuel"): return "shed"
    if kind in ("downtown",): return "tower"
    if kind in ("old", "town", "village", "medina"): return "court" if min(w, h) > 8.5 and rnd.random() < .5 else "old"
    if kind == "suburb": return "gable"
    if kind in ("industry", "port"): return "shed"
    return "gable" if rnd.random() < .18 else "flat"


def roof(d, q, m, what, rnd, grey=False):
    w, h = math.dist(q[0], q[1]) / m, math.dist(q[1], q[2]) / m
    if what == "masjid": masjid(d, q, m, w, h)
    elif what == "shed": shed(d, q, m, rnd.choice(("#a9adb0", "#b59a80", "#8fa3a0", "#b8b2a4")), w, h)
    elif what == "tower": tower(d, q, m, rnd.choice(GLASS), rnd)
    elif what == "court": court(d, q, m, rnd.choice(OLD), rnd, w, h)
    elif what == "old": flat(d, q, m, rnd.choice(OLD), rnd, w, h)
    elif what == "gable": gable(d, q, m, rnd.choice(TILE), w, h)
    elif what == "raw": raw(d, q, m, rnd)
    elif what == "empty": lot(d, q, m, rnd)
    else: flat(d, q, m, rnd.choice(GREY if grey else FLAT), rnd, w, h)
