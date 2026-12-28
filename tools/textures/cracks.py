"""Draws the road cracks: python tools/textures/cracks.py (a minute). One picture with four strips, each 6 m long and 1.5 m wide:
a long wandering crack with a few branches, crocodile skin where wheels run, a sealed crack, and an edge that crumbles.
Red: how deep. Green: tar that was poured on it. Blue: crumbled asphalt around it. 2048 x 2048, 3 mm to a point.
Asphalt is stones in tar. A crack goes the easiest way: through the tar, round the stones. So every crack here is the way of
least resistance through a field of stones, and a branch is the easiest way from somewhere to the cracks that are there already."""
import heapq, os, sys
import numpy as np
from PIL import Image, ImageFilter

W, H = 2048, 512
M = W / 6.0  # Points in a metre.


def noise(size, scale, seed, octaves=5, fall=.55):
    r = np.random.default_rng(seed); a = np.zeros(size); amp = 1; tot = 0
    for o in range(octaves):
        g = r.random((max(2, int(size[0] / scale * 2 ** o) + 2), max(2, int(size[1] / scale * 2 ** o) + 2)))
        a += amp * np.asarray(Image.fromarray((g * 255).astype("uint8")).resize((size[1], size[0]), Image.BICUBIC)) / 255; tot += amp; amp *= fall
    return a / tot


def nearest(size, step, seed, wx=0, wy=0, long=1.0, shake=.42):
    """Points on a shaken grid: for every place the distance to the nearest and to the second, and which two they are."""
    r = np.random.default_rng(seed); h, w = size; sx, sy = step * long, step
    nx, ny = int(w / sx) + 4, int(h / sy) + 4
    px = (np.arange(nx)[None, :] - 1.5 + (np.arange(ny)[:, None] % 2) * .5 + r.uniform(-shake, shake, (ny, nx))) * sx
    py = (np.arange(ny)[:, None] - 1.5 + r.uniform(-shake, shake, (ny, nx))) * sy
    yy, xx = np.mgrid[0:h, 0:w].astype(float); X, Y = xx + wx, yy + wy
    ci, ri = np.floor(X / sx + 1.5).astype(int), np.floor(Y / sy + 1.5).astype(int)
    a = np.full(size, 1e9); b = np.full(size, 1e9); ia = np.zeros(size, int); ib = np.zeros(size, int)
    for dy in range(-2, 3):
        for dx in range(-2, 3):
            c, q = np.clip(ci + dx, 0, nx - 1), np.clip(ri + dy, 0, ny - 1); k = q * nx + c
            d = np.hypot((X - px[q, c]) / long ** .5, Y - py[q, c]); first = d < a; second = ~first & (d < b) & (k != ia)
            b = np.where(first & (k != ia), a, np.where(second, d, b)); ib = np.where(first & (k != ia), ia, np.where(second, k, ib))
            a = np.where(first, d, a); ia = np.where(first, k, ia)
    return a, b, ia, ib


def stones(seed):
    """What it costs to break through: stones of about 12 and 22 mm, softer and harder places, and little in the tar between."""
    a, b, _, _ = nearest((H, W), 4.2, seed); c, d, _, _ = nearest((H, W), 8.0, seed + 1)
    fine, coarse = np.clip((b - a) / 2.4, 0, 1), np.clip((d - c) / 4.0, 0, 1)
    return .22 + 1.0 * fine + 1.5 * coarse * (noise((H, W), 60, seed + 2) > .45) + 5.0 * noise((H, W), 170, seed + 3, 3) ** 2


AROUND = [(-1, 0, 1.0), (1, 0, 1.0), (0, -1, 1.0), (0, 1, 1.0), (-1, -1, 1.414), (-1, 1, 1.414), (1, -1, 1.414), (1, 1, 1.414)]


def ways(cost, sources, enough):
    """The easiest way from every place to the nearest of the sources, until all places in `enough` are reached."""
    flat = cost.ravel().tolist(); far = [1e18] * (W * H); came = [-1] * (W * H); done = bytearray(W * H); heap = []; left = set(enough)
    for s in sources: far[s] = 0.0; heap.append((0.0, s))
    heapq.heapify(heap)
    while heap and left:
        d, i = heapq.heappop(heap)
        if done[i]: continue
        done[i] = 1; left.discard(i); y, x = divmod(i, W)
        for dy, dx, l in AROUND:
            v, u = y + dy, x + dx
            if 0 <= v < H and 0 <= u < W:
                j = v * W + u; e = d + l * flat[j]
                if e < far[j]: far[j] = e; came[j] = i; heapq.heappush(heap, (e, j))
    return came


def trace(came, i):
    out = [i]
    while came[out[-1]] >= 0: out.append(came[out[-1]])
    return out


class Field:
    def __init__(s, seed):
        s.deep = np.zeros((H, W)); s.crumb = np.zeros((H, W)); s.tar = np.zeros((H, W)); s.seed = seed
        s.cost = stones(seed); s.net = []; s.rng = np.random.default_rng(seed + 9); s.wide = noise((H, W), 260, seed + 4, 4)

    def dab(s, x, y, r, k=1.0, to="deep"):
        a = getattr(s, to); R = int(r + 3); x0, x1, y0, y1 = max(0, int(x) - R), min(W, int(x) + R + 1), max(0, int(y) - R), min(H, int(y) + R + 1)
        if x0 >= x1 or y0 >= y1: return
        yy, xx = np.mgrid[y0:y1, x0:x1]; d = np.hypot(xx + .5 - x, yy + .5 - y); a[y0:y1, x0:x1] = np.maximum(a[y0:y1, x0:x1], np.clip(r + .6 - d, 0, 1) * k)

    def draw(s, way, wide, first=0.0, last=0.0, tar=0.0):
        """`first`, `last`: how wide it still is at its ends, as a share. Wider and narrower on the way, and torn at its rims."""
        n = len(way); r = s.rng
        for k, i in enumerate(way):
            y, x = divmod(i, W); x += .5; y += .5
            end = min(first + k / (n * .30 + 1), last + (n - 1 - k) / (n * .30 + 1), 1.0)
            w = wide * end * (.25 + 1.5 * np.clip((s.wide[int(y), int(x)] - .32) * 2.6, 0, 1))
            s.dab(x, y, max(.30, w), min(1.0, .42 + .45 * w))
            if tar:
                if k % 3 == 0: s.dab(x, y, tar * (.75 + .5 * s.wide[int(y), int(x)]), 1, "tar")
                continue
            if w > 1.0 and r.random() < .16:  # A stone that broke out of the rim.
                side = r.choice((-1, 1)); s.dab(x + r.normal(0, 1.5), y + side * (w + r.uniform(0, 1.6)), r.uniform(.8, 1.2 + w * .8), r.uniform(.45, .8))
            if r.random() < .10 + .12 * w: s.dab(x + r.normal(0, 2 + w * 2), y + r.normal(0, 2 + w * 2), r.uniform(1.0, 2.4 + w), r.uniform(.35, .8), "crumb")

    def crack(s, a, b, wide, **k):
        a, b = int(a[1]) * W + int(a[0]), int(b[1]) * W + int(b[0]); way = trace(ways(s.cost, [a], [b]), b); s.draw(way, wide, **k); s.net += way; return way

    def join(s, places, wide, short=1.0, **k):
        """From each of these places the easiest way to what is cracked already. `short` leaves some of them unfinished: they stop on the way."""
        at = [int(np.clip(y, 2, H - 3)) * W + int(np.clip(x, 2, W - 3)) for x, y in places]; came = ways(s.cost, s.net, at)
        for i in at:
            way = trace(came, i); way = way[int(len(way) * (1 - s.rng.uniform(short, 1.0))):]
            s.draw(way, wide * s.rng.uniform(.6, 1.1), last=.8, **k); s.net += way

    def cells(s, cx, cy, rx, ry, size, seed):
        """Crocodile skin: angular pieces as large as a hand, longer the way the wheels go. Open in the middle, hair at the rim."""
        shake = lambda k: (noise((H, W), 60, seed + k, 3, .5) - .5) * size * 1.0 + (noise((H, W), 9, seed + k + 1, 2) - .5) * 3.4
        a, b, ia, ib = nearest((H, W), size, seed, shake(1), shake(3), 1.35)
        yy, xx = np.mgrid[0:H, 0:W]; rim = 1 - np.hypot((xx - cx) / rx, (yy - cy) / ry) + (noise((H, W), 150, seed + 5) - .5) * 1.2; g = np.clip(rim * 2.0, 0, 1)
        lot = np.random.default_rng(seed + 6).random(4096); each = lot[(np.minimum(ia, ib) * 131 + np.maximum(ia, ib) * 17) % 4096]  # Every seam has a width of its own, some are closed.
        w = (.75 + 2.0 * g * each ** 1.5) * (.6 + .8 * noise((H, W), 22, seed + 7)); there = np.clip((g - .30 * (1 - each)) * 4, 0, 1)
        s.deep = np.maximum(s.deep, np.clip(w + .6 - (b - a) * .75, 0, 1) * there * np.clip(.5 + .4 * w, 0, 1))
        gone = np.random.default_rng(seed + 8).random(4096)[ia % 4096] < .035 * (g > .8)  # Here and there a small piece is missing.
        s.deep = np.maximum(s.deep, np.clip((b - a) * .3, 0, 1) * gone * (.38 + .5 * noise((H, W), 7, seed + 9, 2)))
        s.crumb = np.maximum(s.crumb, there * np.clip(1.2 - (b - a) * .16, 0, 1) * .5 * (noise((H, W), 34, seed + 10) > .47))

    def out(s):
        soft = lambda a, r: np.asarray(Image.fromarray((np.clip(a, 0, 1) * 255).astype("uint8")).filter(ImageFilter.GaussianBlur(r)), float)
        n = noise((H, W), 6, s.seed + 5, 3); return np.stack([soft(s.deep, .45), np.clip(soft(s.tar, 1.1) * 1.05, 0, 255), soft(s.crumb * n * 1.7, 1.2)], 2)


a, b, c, d = Field(7), Field(40), Field(80), Field(120)
a.crack((30, 236), (2010, 300), 2.5)
a.join([(300, 420), (640, 90), (930, 455), (1290, 120), (1620, 430), (1800, 150)], 1.3, .35)
a.join([(760, 330), (1120, 250), (1450, 300), (480, 210)], .8, .3)
b.cells(1000, 262, 930, 190, 40, 21); b.net = [240 * W + x for x in range(300, 1700)]; b.join([(1990, 330)], 1.2, .8)
c.crack((40, 262), (2005, 250), 1.0, tar=9.5, first=.7, last=.7); c.join([(500, 90), (1150, 420), (1600, 110)], .8, .6, tar=7.5); c.join([(800, 80), (1350, 440)], .8, .5)
d.crack((40, 372), (2000, 398), 2.4); d.join([(260, 470), (560, 250), (900, 480), (1130, 262), (1480, 475), (1720, 300), (1850, 480)], 1.4, .6)
d.cells(640, 474, 560, 78, 34, 33); d.cells(1640, 480, 330, 66, 30, 35)
img = np.concatenate([f.out() for f in (a, b, c, d)]).clip(0, 255).astype("uint8")
# Nothing may touch the rim of a strip.
yy, xx = np.mgrid[0:H, 0:W]; rim = np.clip(np.minimum(np.minimum(yy, H - 1 - yy) / 26, np.minimum(xx, W - 1 - xx) / 60), 0, 1)
img = (img * np.concatenate([rim] * 4)[..., None]).astype("uint8")
to = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../godot_project/assets/textures/cracks.png"); Image.fromarray(img).save(to); print("DONE", to)
