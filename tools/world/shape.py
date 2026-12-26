"""Curves, outlines and noise shared by make_world.py and draw_map.py."""
import json, math, os
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
DATA = os.path.normpath(os.path.join(HERE, "..", "..", "godot_project", "data", "world"))

def load(name):
    with open(os.path.join(DATA, name), encoding="utf-8") as f:
        return json.load(f)

def smooth(points, closed=False, step=8.0):
    """A centripetal Catmull-Rom curve through the points, about one point for each `step` metres. Extra columns, such as widths, follow."""
    p = np.array(points, float)
    if len(p) < 3 and not closed:
        n = max(1, int(np.linalg.norm(p[1][:2] - p[0][:2]) / step))
        return np.array([p[0] + (p[1] - p[0]) * i / n for i in range(n + 1)])
    p = np.vstack([p[-1], p, p[0], p[1]]) if closed else np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    out = []
    for i in range(1, len(p) - 2):
        a, b, c, d = p[i - 1:i + 3]
        t = [0.0]
        for u, v in ((a, b), (b, c), (c, d)):
            t.append(t[-1] + max(np.linalg.norm(v[:2] - u[:2]) ** 0.5, 1e-3))
        n = max(1, int(round(np.linalg.norm(c[:2] - b[:2]) / step)))
        for k in range(n):
            s = t[1] + (t[2] - t[1]) * k / n
            q1 = a * (t[1] - s) / (t[1] - t[0]) + b * (s - t[0]) / (t[1] - t[0])
            q2 = b * (t[2] - s) / (t[2] - t[1]) + c * (s - t[1]) / (t[2] - t[1])
            q3 = c * (t[3] - s) / (t[3] - t[2]) + d * (s - t[2]) / (t[3] - t[2])
            r1 = q1 * (t[2] - s) / (t[2] - t[0]) + q2 * (s - t[0]) / (t[2] - t[0])
            r2 = q2 * (t[3] - s) / (t[3] - t[1]) + q3 * (s - t[1]) / (t[3] - t[1])
            out.append(r1 * (t[2] - s) / (t[2] - t[1]) + r2 * (s - t[1]) / (t[2] - t[1]))
    if not closed:
        out.append(p[-2])
    return np.array(out)

def _hash(ix, iz, seed):
    h = (ix * 374761393 + iz * 668265263 + seed * 1274126177) & 0xFFFFFFFF
    h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((h ^ (h >> 16)) & 0xFFFF) / 65535.0

def noise(x, z, size, seed=0):
    """Soft noise from -1 to 1 with hills about `size` metres apart. Works on numbers and arrays."""
    x = np.asarray(x, float) / size
    z = np.asarray(z, float) / size
    ix, iz = np.floor(x).astype(np.int64), np.floor(z).astype(np.int64)
    fx, fz = x - ix, z - iz
    fx, fz = fx * fx * (3 - 2 * fx), fz * fz * (3 - 2 * fz)
    a, b = _hash(ix, iz, seed), _hash(ix + 1, iz, seed)
    c, d = _hash(ix, iz + 1, seed), _hash(ix + 1, iz + 1, seed)
    return ((a * (1 - fx) + b * fx) * (1 - fz) + (c * (1 - fx) + d * fx) * fz) * 2 - 1

def coast(layout):
    """The coast with small bays and points added to the drawn line."""
    if layout.get("inland"):  # A map without a sea: its frame.
        return np.array(layout["coast"], float)
    line = smooth(layout["coast"], True, 10.0)
    away = np.roll(line, -1, 0) - np.roll(line, 1, 0)
    away = np.stack([away[:, 1], -away[:, 0]], 1) / np.linalg.norm(away, axis=1)[:, None]
    x, z = line[:, 0], line[:, 1]
    # Quays and beaches of the city are smooth, the wild shore is rough.
    wild = np.clip((np.hypot(x - 1150, z + 250) - 1150) / 600, 0.0, 1.0)
    return line + away * ((noise(x, z, 170, 3) * 26 + noise(x, z, 60, 4) * 9) * wild)[:, None]

def height(layout, x, z):
    """The ground above the sea plain. The game must use the same sum, see BIGGER_WORLD_PLAN.md."""
    x, z = np.asarray(x, float), np.asarray(z, float)
    h = np.zeros(np.broadcast(x, z).shape)
    for px, pz, high, wide in layout["peaks"]:
        d = np.hypot(x - px, z - pz) / wide
        rough = 1.0 + 0.30 * noise(x, z, 210, 7) * np.clip(high / 100.0, 0, 1) + 0.12 * noise(x, z, 70, 8) * np.clip(high / 100.0, 0, 1)
        h = np.maximum(h, 0) + high * np.exp(-(d * 1.55) ** 2) * rough * (d < 2.2) * 0.9
    return h

def length(line):
    return float(np.linalg.norm(np.diff(line[:, :2], axis=0), axis=1).sum())
