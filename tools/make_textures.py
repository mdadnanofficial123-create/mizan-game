"""Makes the seamless surface textures of the game. Everything is computed here, nothing is downloaded.
Run from the project folder:  python tools/make_textures.py [folder for a contact sheet]
Each file holds four things: R = brightness (0.5 is neutral), G and B = slope of the surface, A = roughness."""
import sys
import numpy as np
from PIL import Image

N = 1024
OUT = "godot_project/assets/textures/"
yy, xx = np.mgrid[0:N, 0:N] / N


def noise(seed, beta=2.0, low=1, high=N, stretch=(1, 1)):
    """Cloudy noise that repeats without a seam. Larger beta is softer. Mean 0, spread 1."""
    r = np.random.default_rng(seed)
    f = np.fft.fft2(r.standard_normal((N, N)))
    ky = np.fft.fftfreq(N, 1 / N)[:, None] * stretch[1]
    kx = np.fft.fftfreq(N, 1 / N)[None, :] * stretch[0]
    k = np.hypot(kx, ky)
    amp = np.where((k >= low) & (k <= high), 1 / np.maximum(k, 1) ** (beta / 2 + 0.5), 0)
    n = np.fft.ifft2(f * amp).real
    return (n - n.mean()) / (n.std() + 1e-9)


def cells(seed, count):
    """Distance to the nearest and second nearest of scattered points, wrapping round. Also which one."""
    r = np.random.default_rng(seed)
    g = int(np.sqrt(count))
    jit = r.random((g, g, 2)) * 0.9 + 0.05
    cx, cy = np.floor(xx * g).astype(int), np.floor(yy * g).astype(int)
    best, second = np.full((N, N), 9.0), np.full((N, N), 9.0)
    who = np.zeros((N, N), int)
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            ix, iy = cx + dx, cy + dy
            j = jit[iy % g, ix % g]
            d = np.hypot(ix + j[..., 0] - xx * g, iy + j[..., 1] - yy * g)
            nearer = d < best
            second = np.where(nearer, best, np.minimum(second, d))
            who = np.where(nearer, (iy % g) * g + ix % g, who)
            best = np.where(nearer, d, best)
    return best, second, who


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def warp(a, seed, amount, beta=2.5):
    """Bends straight lines a little, as hands and years do."""
    dx, dy = noise(seed, beta) * amount * N, noise(seed + 1, beta) * amount * N
    iy = (np.arange(N)[:, None] + dy).round().astype(int) % N
    ix = (np.arange(N)[None, :] + dx).round().astype(int) % N
    return a[iy, ix]


def per(who, seed, spread):
    r = np.random.default_rng(seed)
    return r.normal(0, spread, who.max() + 1)[who]


def save(name, bright, height, rough, size, relief):
    """`size` is how many metres the picture covers, `relief` the depth of `height` 0..1 in metres."""
    step = size / N
    gx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * relief / (2 * step)
    gy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * relief / (2 * step)
    ln = np.sqrt(gx ** 2 + gy ** 2 + 1)
    img = np.stack([bright, 0.5 - gx / ln / 2, 0.5 - gy / ln / 2, np.clip(rough, 0.06, 1)], -1)
    Image.fromarray((np.clip(img, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA").save(OUT + name + ".png", optimize=True)
    print(name, "mean", round(float(bright.mean()), 3), "spread", round(float(bright.std()), 3))


def centred(b):
    return b - b.mean() + 0.5


def grid(rows, cols, shift, gap):
    """Bricks: 1 inside a brick, 0 in the joint, and a number for each brick."""
    v = yy * rows
    row = np.floor(v).astype(int)
    u = xx * cols + (row % 2) * shift
    col = np.floor(u).astype(int) % cols
    fu, fv = u % 1, v % 1
    aspect = rows / cols
    edge = np.minimum(np.minimum(fu, 1 - fu) * aspect, np.minimum(fv, 1 - fv))
    return edge, smooth(gap * 0.5, gap, edge), row * cols + col, fu, fv


def plaster():
    h = 0.5 + 0.10 * noise(1, 1.2, 12) + 0.08 * noise(2, 2.2, 3, 60)
    sweep = noise(3, 2.0, 4, 200, (1, 3))
    b = 0.5 + 0.020 * noise(4, 3.0, 1, 12) + 0.012 * sweep + 0.010 * noise(5, 0.6, 40)
    crack = warp(np.abs(cells(6, 9)[1] - cells(6, 9)[0]), 60, 0.012, 1.8)
    line = (1 - smooth(0.0, 0.010, crack)) * smooth(0.3, 1.3, noise(7, 3.0, 1, 6))
    save("plaster", centred(b - 0.10 * line), h + 0.05 * sweep - 0.3 * line, 0.9 + 0.03 * noise(8, 2), 3.0, 0.006)


def concrete():
    stain = noise(11, 2.6, 1, 40)
    run = noise(12, 1.6, 2, 120, (1, 6))
    pore = cells(13, 5000)[0]
    hole = (1 - smooth(0.08, 0.17, pore)) * (np.random.default_rng(3).random(5041)[cells(13, 5000)[2] % 5041] > 0.86)
    board = np.minimum((yy * 4) % 1, 1 - (yy * 4) % 1)
    seam = 1 - smooth(0.0, 0.010, board)
    b = 0.5 + 0.030 * stain + 0.016 * run + 0.014 * noise(14, 0.5, 60) - 0.10 * hole - 0.09 * seam
    save("concrete", centred(b), 0.6 + 0.05 * noise(15, 1.2, 10) - 0.5 * hole - 0.4 * seam, 0.88 + 0.03 * stain, 4.0, 0.006)


def brick():
    e, solid, who, fu, fv = grid(26, 8, 0.5, 0.13)
    e, solid, who = warp(e, 20, 0.0012), warp(solid, 20, 0.0012), warp(who, 20, 0.0012)
    tone = per(who, 21, 0.055)
    dark = (np.random.default_rng(22).random(who.max() + 1) > 0.93)[who] * -0.11
    face = 0.46 + tone + dark + 0.03 * noise(23, 1.0, 20) + 0.02 * noise(24, 2.6, 2, 30)
    mortar = 0.66 + 0.03 * noise(25, 0.8, 30)
    b = face * solid + mortar * (1 - solid) - 0.10 * (1 - smooth(0.05, 0.2, e)) * solid
    h = solid * (0.75 + per(who, 26, 0.05) + 0.06 * noise(27, 1.0, 20)) + (1 - solid) * (0.25 + 0.05 * noise(28, 0.8, 30))
    save("brick", centred(b), h, 0.9 - 0.05 * solid, 2.0, 0.012)


def wood():
    boards = 8
    v = yy * boards
    row = np.floor(v).astype(int)
    f = v % 1
    seam = 1 - smooth(0.0, 0.022, np.minimum(f, 1 - f))
    r = np.random.default_rng(31)
    shift = r.integers(0, N, boards)
    base = noise(32, 1.8, 2, 400, (1.0, 0.07))
    fine = noise(33, 0.9, 20, 500, (1.0, 0.03))
    ringy = noise(34, 2.6, 1, 60, (1.0, 0.12))
    # Grain runs along the boards, each board from another tree.
    base, fine, ringy = [a[np.arange(N)[:, None], (np.arange(N)[None, :] + shift[row]) % N] for a in (base, fine, ringy)]
    rings = np.sin(ringy * 7.0 + base * 1.2)
    b = 0.5 + 0.035 * rings + 0.030 * base + 0.030 * fine + r.normal(0, 0.035, boards)[row] - 0.20 * seam
    save("wood", centred(b), 0.6 + 0.05 * fine + 0.04 * rings - 0.6 * seam, 0.62 + 0.05 * fine, 1.4, 0.005)


def stone():
    e, solid, who, fu, fv = grid(6, 4, 0.5, 0.045)
    e, solid, who = warp(e, 40, 0.003), warp(solid, 40, 0.003), warp(who, 40, 0.003)
    b = 0.5 + per(who, 41, 0.035) + 0.030 * noise(42, 1.6, 4) + 0.018 * noise(43, 0.5, 60)
    b = b * solid + 0.36 * (1 - solid)
    h = solid * (0.7 + 0.09 * noise(44, 1.3, 6) + 0.2 * smooth(0.04, 0.16, e) + per(who, 45, 0.04)) + 0.15 * (1 - solid)
    save("stone", centred(b), h, 0.88 + 0.03 * noise(46, 1), 2.4, 0.016)


def tiles():
    rows, cols = 8, 10
    row = np.floor(yy * rows).astype(int)
    fv = (yy * rows) % 1
    u = xx * cols + (row % 2) * 0.5
    col = np.floor(u).astype(int) % cols
    fu = u % 1
    who = row * cols + col
    arch = np.sqrt(np.clip(1 - ((fu - 0.5) * 2) ** 2, 0, 1))
    lip = smooth(0.0, 0.06, fv)
    h = 0.55 * arch + 0.40 * fv * lip
    b = 0.40 + per(who, 51, 0.05) + 0.17 * arch + 0.03 * noise(52, 1.4, 6) - 0.20 * (1 - smooth(0.0, 0.10, fv)) - 0.05 * smooth(0.4, 1.8, noise(53, 2.6, 1, 14))
    save("tiles", centred(b), h, 0.8 + 0.05 * noise(54, 1.5), 2.4, 0.055)


def metal():
    brushed = noise(61, 0.5, 30, 500, (0.03, 1.0))
    b = 0.5 + 0.012 * brushed + 0.022 * noise(62, 2.6, 1, 20)
    scratch = (noise(63, 0.4, 60, 500, (0.05, 1.0)) > 3.1) * 0.06
    save("metal", centred(b + scratch), 0.5 + 0.03 * brushed + 0.03 * noise(64, 2.6, 1, 8), 0.40 + 0.05 * brushed + 0.05 * noise(65, 2, 2, 30), 1.6, 0.003)


def fabric():
    k = 96
    warp_t, weft = np.sin(xx * 2 * np.pi * k), np.sin(yy * 2 * np.pi * k)
    over = ((np.floor(xx * k * 2) + np.floor(yy * k * 2)) % 2)
    h = np.where(over > 0, np.abs(warp_t), np.abs(weft))
    b = 0.5 + 0.09 * (h - h.mean()) + 0.03 * noise(71, 1.0, 20) + 0.015 * noise(72, 2.6, 1, 20)
    save("fabric", centred(b), h, np.full((N, N), 0.96), 0.7, 0.002)


def asphalt():
    d1, d2, who = cells(81, 26000)
    r = np.random.default_rng(82).random(who.max() + 1)
    pebble = 1 - smooth(0.25, 0.55, d1)
    b = 0.46 + 0.10 * pebble * (r[who] - 0.42) * 2 + 0.022 * noise(83, 2.6, 1, 14) + 0.025 * noise(84, 0.3, 120)
    c1, c2, _ = cells(85, 9)
    crack = warp(c2 - c1, 86, 0.02, 1.7)
    line = (1 - smooth(0.0, 0.012, crack)) * smooth(0.5, 1.2, noise(87, 3.0, 1, 5))
    b = b - 0.16 * line
    save("asphalt", centred(b), 0.5 + 0.35 * pebble * (0.6 + 0.4 * r[who]) - 0.6 * line, 0.93 - 0.08 * pebble, 3.0, 0.004)


def paving():
    speck = noise(91, 0.2, 100)
    pit = (1 - smooth(0.1, 0.3, cells(92, 9000)[0])) * (np.random.default_rng(93).random(9025)[cells(92, 9000)[2] % 9025] > 0.75)
    b = 0.5 + 0.030 * noise(94, 1.6, 3) + 0.022 * speck - 0.07 * pit
    save("paving", centred(b), 0.6 + 0.06 * noise(95, 1.2, 8) - 0.35 * pit, 0.86 + 0.03 * noise(96, 2), 2.0, 0.004)


def grass():
    a = np.zeros((N, N))
    r = np.random.default_rng(101)
    shade = np.zeros((N, N))
    for i in range(15000):  # Single blades, later ones on top.
        x, y, ang, ln = r.random() * N, r.random() * N, r.random() * 6.283, r.uniform(14, 34)
        t = np.linspace(0, 1, int(ln * 1.3))
        bend = r.uniform(-0.6, 0.6)
        px = (x + np.cos(ang + bend * t) * ln * t)
        py = (y + np.sin(ang + bend * t) * ln * t)
        tone = r.normal(0, 0.075)
        for o in (0, 1):
            iy, ix = np.floor(py + o).astype(int) % N, np.floor(px).astype(int) % N
            a[iy, ix] = 0.35 + 0.65 * t
            shade[iy, ix] = tone + 0.12 * t
    b = 0.42 + shade + 0.03 * noise(102, 2.6, 1, 10) - 0.08 * (a == 0)
    save("grass", centred(b), a, np.full((N, N), 0.95), 2.0, 0.012)


def earth():
    d1, d2, who = cells(111, 1600)
    r = np.random.default_rng(112).random(who.max() + 1)
    stone_ = (1 - smooth(0.12, 0.30, d1)) * (r[who] > 0.72)
    b = 0.5 + 0.045 * noise(113, 1.8, 2) + 0.03 * noise(114, 0.6, 50) + 0.10 * stone_ * (r[who] - 0.7) * 3
    save("earth", centred(b), 0.4 + 0.10 * noise(115, 1.6, 4) + 0.4 * stone_, 0.95 - 0.08 * stone_, 3.0, 0.02)


def ceramic():
    e, solid, who, fu, fv = grid(6, 6, 0.0, 0.035)
    b = 0.5 + per(who, 121, 0.012) + 0.008 * noise(122, 2.4, 2, 40)
    b = b * solid + 0.36 * (1 - solid)
    save("ceramic", centred(b), solid * (0.6 + 0.4 * smooth(0.03, 0.10, e)), 0.28 + 0.5 * (1 - solid) + 0.02 * noise(123, 2), 1.2, 0.004)


def bark():
    ridge = noise(131, 1.6, 3, 200, (1.0, 0.22))
    folds = 1 - np.abs(noise(132, 1.8, 5, 120, (1.0, 0.18)))
    b = 0.5 + 0.055 * ridge + 0.075 * folds + 0.02 * noise(133, 0.6, 50)
    save("bark", centred(b), 0.5 + 0.12 * ridge + 0.25 * folds, 0.94 + 0.02 * noise(134, 2), 1.2, 0.016)


ORDER = [plaster, concrete, brick, wood, stone, tiles, metal, fabric, asphalt, paving, grass, earth, ceramic, bark]
for f in ORDER:
    f()
if len(sys.argv) > 1:
    tints = dict(plaster=(222, 205, 178), concrete=(150, 150, 146), brick=(160, 92, 70), wood=(138, 103, 72), stone=(190, 180, 160), tiles=(181, 88, 60), metal=(154, 160, 165),
                 fabric=(124, 47, 61), asphalt=(74, 77, 82), paving=(196, 188, 174), grass=(92, 128, 70), earth=(160, 134, 100), ceramic=(214, 224, 222), bark=(118, 96, 74))
    sheet = Image.new("RGB", (5 * 400, 3 * 400))
    L = np.array([0.5, 0.5, 0.7])
    for i, f in enumerate(ORDER):
        a = np.asarray(Image.open(OUT + f.__name__ + ".png")).astype(float) / 255
        n = np.stack([(a[..., 1] - 0.5) * 2, (a[..., 2] - 0.5) * 2], -1)
        nz = np.sqrt(np.clip(1 - (n ** 2).sum(-1), 0, 1))
        light = np.clip((n[..., 0] * -L[0] + n[..., 1] * -L[1] + nz * L[2]) / 0.7, 0, 2)
        c = np.array(tints[f.__name__]) * (a[..., 0:1] * 2) * light[..., None]
        sheet.paste(Image.fromarray(np.clip(c, 0, 255).astype(np.uint8)).resize((396, 396), Image.LANCZOS), ((i % 5) * 400, (i // 5) * 400))
    sheet.save(sys.argv[1] + "/textures.png")
