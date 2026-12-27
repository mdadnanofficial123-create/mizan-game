"""Draws the leaf pictures for the trees: twigs with single leaves, a palm frond, a fir twig and an olive twig.
Run from the project folder:  python tools/make_leaves.py"""
import numpy as np
from PIL import Image, ImageDraw

S = 4  # Drawn four times too large, then made smaller, so that edges are soft.
OUT = "godot_project/assets/textures/"


def leaf(d, x, y, ang, ln, wd, col, vein, fold=0.18):
    """One leaf from its stalk at x, y. The two halves catch the light differently."""
    t = np.linspace(0, 1, 15)
    w = wd * np.sin(np.pi * t ** 0.72) * (1 - 0.25 * t)
    c, s = np.cos(ang), np.sin(ang)
    mid = [(x + c * ln * k, y + s * ln * k) for k in t]
    up = [(m[0] - s * v, m[1] + c * v) for m, v in zip(mid, w)]
    dn = [(m[0] + s * v, m[1] - c * v) for m, v in zip(mid, w)]
    light = tuple(int(min(255, v * (1 + fold))) for v in col)
    dark = tuple(int(v * (1 - fold)) for v in col)
    d.polygon(mid + up[::-1], fill=light + (255,))
    d.polygon(mid + dn[::-1], fill=dark + (255,))
    d.line(mid, fill=vein + (255,), width=max(1, int(wd * 0.12)))
    for k in (4, 6, 8, 10):
        for side in (up, dn):
            q = side[min(k + 2, 14)]
            d.line([mid[k], (mid[k][0] * 0.25 + q[0] * 0.75, mid[k][1] * 0.25 + q[1] * 0.75)], fill=vein + (255,), width=max(1, int(wd * 0.05)))


def finish(im, name, size):
    im = im.resize((size, size), Image.LANCZOS)
    a = np.asarray(im).astype(float)
    # Clear parts get the average leaf colour, so that no dark rim shows at the edges.
    al = a[..., 3:4] / 255
    mean = (a[..., :3] * al).sum((0, 1)) / al.sum()
    rgb = np.where(al > 0.5, a[..., :3], mean)
    Image.fromarray(np.dstack([np.clip(rgb, 0, 255), a[..., 3]]).astype(np.uint8), "RGBA").save(OUT + name + ".png", optimize=True)
    print(name, "covered", round(float((al > 0.5).mean()), 2))


def twig(name, seed, base, ln, wd, count, spread, size=512):
    r = np.random.default_rng(seed)
    n = size * S
    im = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    stems = []
    for k in range(5):  # A main twig from the bottom, and side twigs.
        a = -np.pi / 2 + (0 if k == 0 else (k - 2.5) * 0.42 + r.normal(0, 0.08))
        o = 0.98 if k == 0 else 0.80 - 0.09 * k
        x, y = n * 0.5, n * o
        pts = [(x, y)]
        for i in range(12):
            a += r.normal(0, 0.05)
            x += np.cos(a) * n * (0.060 if k == 0 else 0.040)
            y += np.sin(a) * n * (0.060 if k == 0 else 0.040)
            pts.append((x, y))
        stems.append(pts)
    todo = []
    for pts in stems:
        d.line(pts, fill=(96, 78, 52, 255), width=int(n * 0.007))
        for i in range(1, 13):
            for side in (-1, 1):
                p, q = pts[i - 1], pts[i]
                along = np.arctan2(q[1] - p[1], q[0] - p[0])
                todo.append((q[0], q[1], along + side * r.uniform(0.35, spread)))
        todo.append((pts[-1][0], pts[-1][1], along))
    r.shuffle(todo)
    for i, (x, y, a) in enumerate(todo[:count]):
        k = r.normal(1, 0.13) * (0.78 + 0.30 * i / count)  # Those behind are darker.
        yellow = r.uniform(0, 0.22)
        col = tuple(int(np.clip(v * k, 0, 255)) for v in (base[0] * (1 + yellow), base[1] * (1 + yellow * 0.35), base[2]))
        leaf(d, x, y, a, n * ln * r.uniform(0.75, 1.15), n * wd * r.uniform(0.85, 1.1), col, tuple(int(min(255, v * 1.28)) for v in col))
    finish(im, name, size)


def palm(size=512):
    r = np.random.default_rng(5)
    n = size * S
    im = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    for i in range(92):
        t = i / 91
        y = n * (0.985 - 0.93 * t)
        ln = n * 0.46 * np.sin(np.pi * (0.10 + 0.86 * t)) ** 0.6
        for side in (-1, 1):
            a = -np.pi / 2 + side * (1.12 - 0.72 * t + r.normal(0, 0.05))
            k = r.normal(1, 0.12)
            c = tuple(int(np.clip(v * k, 0, 255)) for v in (108, 134, 74))
            leaf(d, n * 0.5, y, a, ln * r.uniform(0.86, 1.04), n * 0.0085, c, tuple(int(v * 1.2) for v in c), 0.14)
    d.line([(n * 0.5, n), (n * 0.5, n * 0.04)], fill=(150, 146, 92, 255), width=int(n * 0.012))
    finish(im, "leaf_palm", size)


def fir(size=512):
    r = np.random.default_rng(6)
    n = size * S
    im = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)

    def needles(x, y, a, length, step):
        for i in range(step):
            t = i / step
            px, py = x + np.cos(a) * length * t, y + np.sin(a) * length * t
            for side in (-1, 1):
                for q in range(2):
                    b = a + side * r.uniform(0.5, 1.0)
                    k = r.normal(1, 0.16)
                    c = tuple(int(np.clip(v * k, 0, 255)) for v in (58, 88, 52))
                    e = n * 0.052 * (1.1 - 0.5 * t)
                    d.line([(px, py), (px + np.cos(b) * e, py + np.sin(b) * e)], fill=c + (255,), width=int(n * 0.005))
        d.line([(x, y), (x + np.cos(a) * length, y + np.sin(a) * length)], fill=(92, 74, 52, 255), width=int(n * 0.007))

    for i in range(11):
        t = i / 11
        for side in (-1, 1):
            needles(n * 0.5, n * (0.95 - 0.80 * t), -np.pi / 2 + side * (1.02 - 0.25 * t), n * 0.46 * (1 - t * 0.82), 34)
    needles(n * 0.5, n * 0.99, -np.pi / 2, n * 0.94, 70)
    finish(im, "leaf_fir", size)


twig("leaf_broad", 1, (92, 124, 58), 0.150, 0.040, 110, 1.25)
twig("leaf_olive", 2, (122, 138, 98), 0.130, 0.016, 125, 0.95)
twig("leaf_bush", 3, (78, 112, 54), 0.095, 0.032, 125, 1.4)
palm()
fir()
