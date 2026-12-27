"""Draws the road cracks: python tools/textures/cracks.py. One picture with four strips, each 6 m long and 1.5 m wide:
a long wandering crack with branches, crocodile skin where wheels run, a sealed crack, and an edge that crumbles.
Red: how deep. Green: tar that was poured on it. Blue: crumbled asphalt around it. 2048 x 2048."""
import numpy as np, sys, os
from PIL import Image, ImageFilter
rng = np.random.default_rng(7); W, H = 2048, 512; M = W / 6.0  # pixels in a metre

def noise(size, scale, seed):
    r = np.random.default_rng(seed); a = np.zeros(size); amp = 1; tot = 0
    for o in range(5):
        g = r.random((max(2, int(size[0] / scale * 2 ** o) + 2), max(2, int(size[1] / scale * 2 ** o) + 2)))
        a += amp * np.asarray(Image.fromarray((g * 255).astype("uint8")).resize((size[1], size[0]), Image.BICUBIC)) / 255; tot += amp; amp *= .55
    return a / tot
class Field:
    def __init__(s): s.deep = np.zeros((H, W)); s.crumb = np.zeros((H, W)); s.tar = np.zeros((H, W))
    def dab(s, x, y, r, k=1.0, to="deep"):
        a = getattr(s, to); R = int(r + 3); x0, x1, y0, y1 = max(0, int(x) - R), min(W, int(x) + R + 1), max(0, int(y) - R), min(H, int(y) + R + 1)
        if x0 >= x1 or y0 >= y1: return
        yy, xx = np.mgrid[y0:y1, x0:x1]; d = np.hypot(xx + .5 - x, yy + .5 - y); a[y0:y1, x0:x1] = np.maximum(a[y0:y1, x0:x1], np.clip(r + .7 - d, 0, 1) * k)
    def run(s, x, y, a, long, wide, branch=0, wild=.5, keep=None, tar=0):
        """One crack: it goes in short straight pieces with sudden small turns, wider and narrower, and ends in a hair."""
        done = 0; a0 = a
        while done < long:
            piece = rng.uniform(5, 26); a = a0 + rng.normal(0, wild); a0 += rng.normal(0, .06)
            for i in range(int(piece)):
                x += np.cos(a); y += np.sin(a); done += 1
                if not (0 <= x < W and 0 <= y < H): return
                t = min(1, done / 60, (long - done) / (long * .35) if long > done else 0); w = max(.35, wide * t * (.75 + .5 * np.sin(done * .05 + x * .02) * np.sin(done * .013)))
                s.dab(x, y, w, min(1, .55 + w * .25))
                if wide > 1.6 and rng.random() < .10: s.dab(x + rng.normal(0, w * 2.2), y + rng.normal(0, w * 2.2), rng.uniform(.8, 2.4), rng.uniform(.4, .9))
                if rng.random() < .30: s.dab(x + rng.normal(0, w * 2), y + rng.normal(0, w * 2), rng.uniform(1.5, 3 + w * 2.5), .6, "crumb")
                if tar and rng.random() < .8: s.dab(x + rng.normal(0, 1.4), y + rng.normal(0, 1.4), tar * (.8 + .35 * np.sin(done * .031)), 1, "tar")
            if branch and rng.random() < .16: s.run(x, y, a + rng.choice((-1, 1)) * rng.uniform(.5, 1.3), rng.uniform(40, 260), wide * .55, branch - 1, wild * 1.1)
    def cells(s, cx, cy, rx, ry, size, seed):
        """Crocodile skin: pieces as large as a hand, torn loose at the middle and closed at the rim."""
        r = np.random.default_rng(seed); n = int(3.2 * rx * ry * 4 / size ** 2)
        p = np.stack([r.uniform(-rx * 1.2, rx * 1.2, n), r.uniform(-ry * 1.2, ry * 1.2, n)], 1); yy, xx = np.mgrid[0:H, 0:W]
        wx, wy = (noise((H, W), 40, seed + 1) - .5) * size * .9, (noise((H, W), 40, seed + 2) - .5) * size * .9; X, Y = xx - cx + wx, yy - cy + wy
        a = np.full((H, W), 1e9); b = np.full((H, W), 1e9)
        for q in p: d = np.hypot(X - q[0], Y - q[1]); b = np.where(d < a, a, np.minimum(b, d)); a = np.minimum(a, d)
        rim = 1 - np.hypot((xx - cx) / rx, (yy - cy) / ry) + (noise((H, W), 130, seed + 3) - .5) * 1.1; g = np.clip(rim * 2.2, 0, 1)
        line = np.clip((.7 + 1.5 * g) * (.5 + 1.0 * noise((H, W), 30, seed + 4)) - (b - a) * .62, 0, 1) * (g > .02) * np.clip(g * 3, 0, 1); s.deep = np.maximum(s.deep, line)
        s.crumb = np.maximum(s.crumb, g * .55 * (noise((H, W), 60, seed + 5) > .5))
    def out(s):
        soft = lambda a, r: np.asarray(Image.fromarray((np.clip(a, 0, 1) * 255).astype("uint8")).filter(ImageFilter.GaussianBlur(r)), float)
        n = noise((H, W), 9, 5); return np.stack([soft(s.deep, .55), np.clip(soft(s.tar, 1.1) * 1.05, 0, 255), soft(s.crumb * n * 1.6, 1.6)], 2)
a, b, c, d = Field(), Field(), Field(), Field()
a.run(8, 250, 0, 2050, 2.7, 3, .5); a.run(500, 300, .3, 700, 1.4, 1)
b.cells(1000, 256, 900, 170, 46, 21); b.run(60, 230, 0, 1900, 2.2, 1, .45)
c.run(20, 270, 0, 1980, 1.2, 0, .32, tar=11); [c.run(x, 262, s * .9, 210, .9, 0, .4, tar=8) for x, s in ((520, 1), (1130, -1), (1560, 1))]; c.run(700, 150, .2, 500, 1.1, 1)
for k in range(5): d.run(rng.uniform(0, 300) + k * 350, 420 + rng.uniform(-40, 30), rng.normal(0, .2), 420, 2.4, 2, .6)
d.cells(700, 470, 620, 90, 38, 33); d.cells(1650, 480, 330, 70, 34, 35)
img = np.concatenate([f.out() for f in (a, b, c, d)]).clip(0, 255).astype("uint8")
# Nothing may touch the rim of a strip.
yy, xx = np.mgrid[0:H, 0:W]; rim = np.clip(np.minimum(np.minimum(yy, H - 1 - yy) / 26, np.minimum(xx, W - 1 - xx) / 60), 0, 1)
img = (img * np.concatenate([rim] * 4)[..., None]).astype("uint8")
to = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../godot_project/assets/textures/cracks.png"); Image.fromarray(img).save(to); print("DONE", to)
