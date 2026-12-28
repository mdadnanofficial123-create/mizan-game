"""Stains on the ground for systems/stains.gd: oil, soot, scuffed asphalt. python tools/textures/stains.py -> assets/textures/fx/stain_*.png"""
import numpy as np
from PIL import Image
from pathlib import Path
N = 512
OUT = Path(__file__).parents[2] / "godot_project/assets/textures/fx"

def noise(seed, first, octaves, keep=0.5):
    rng = np.random.default_rng(seed)
    out, amp, total = np.zeros((N, N)), 1.0, 0.0
    for o in range(octaves):
        k = first * 2 ** o
        g = rng.random((k + 1, k + 1))
        x = np.linspace(0, k, N, endpoint=False)
        i, f = x.astype(int), x % 1
        f = f * f * (3 - 2 * f)
        a = g[i][:, i] * (1 - f)[None, :] + g[i][:, i + 1] * f[None, :]
        b = g[i + 1][:, i] * (1 - f)[None, :] + g[i + 1][:, i + 1] * f[None, :]
        out += amp * (a * (1 - f)[:, None] + b * f[:, None])
        total += amp
        amp *= keep
    return out / total

def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)

y, x = np.mgrid[0:N, 0:N] / N * 2 - 1
r, ang = np.hypot(x, y), np.arctan2(y, x)

def save(name, rgb, alpha):
    im = np.dstack([np.broadcast_to(np.asarray(c, float), (N, N)) for c in rgb] + [alpha])
    Image.fromarray((np.clip(im, 0, 1) * 255).astype(np.uint8), "RGBA").save(OUT / f"stain_{name}.png")

# Oil: one run-out pool with fingers and drops beside it, thinner at the rim.
edge = 0.52 + 0.34 * (noise(3, 3, 4) - 0.5) + 0.05 * np.sin(ang * 3 + 1.0)
pool = step(edge, edge - 0.10, r)
rng = np.random.default_rng(8)
for _ in range(26):
    a, d, s = rng.random() * 6.28, rng.uniform(0.55, 0.9), rng.uniform(0.010, 0.035)
    pool = np.maximum(pool, step(s, s * 0.6, np.hypot(x - d * np.cos(a), y - d * np.sin(a))))
rim = 0.72 + 0.28 * step(0.0, 0.22, edge - r)
save("oil", (0.030, 0.026, 0.024), pool * rim * 0.90)
# Soot: thrown outwards, in rays, burnt through in the middle.
rays = noise(5, 6, 5, 0.6)
ring = np.interp(ang, np.linspace(-np.pi, np.pi, 97), np.append(v := np.random.default_rng(4).random(96), v[0]))
far = 0.55 + 0.38 * ring
soot = step(far, far * 0.25, r) * (0.55 + 0.75 * rays)
grey = 0.035 + 0.05 * rays
save("soot", (grey, grey * 0.95, grey * 0.9), np.clip(soot, 0, 0.92) * step(1.0, 0.85, r))
# Scuffed: long pale scratches of metal over asphalt, along y.
lines = np.random.default_rng(6).random(N) ** 5
lines = np.convolve(lines, [0.25, 0.5, 0.25], "same")[None, :]
broken = step(0.35, 0.62, noise(9, 5, 5))
scuff = np.clip(lines * 1.8, 0, 1) * (0.25 + 0.75 * broken) * step(1.0, 0.55, np.abs(y)) * step(0.55, 0.25, np.abs(x + 0.08 * np.sin(y * 3)))
save("scuff", (0.62, 0.61, 0.58), scuff * 0.7)
