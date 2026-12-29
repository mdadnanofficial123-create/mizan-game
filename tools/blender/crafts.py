"""Models what flies and what runs on rails: jet, small, heli, train_front, train_mid, train_back.
Run in Blender:  blender -b --factory-startup -P crafts.py -- OUT_DIR [names]
Axes of the game: x across, y up, z forward, the ground at 0. Uses the shapes and materials of vehicles.py. Parts that move are
objects of their own ("prop", "rotor", "tailrotor", "door") in the middle of their own axes; airport.gd and railway.gd place them."""
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, bmesh
from mathutils import Vector, Matrix
from vehicles import Shape, KINDS, TINT, hexa, smooth, finish, spread, seam, pod, words, moved

GLOSS = "amber"  # Shining lacquer in a colour of its own, not the paint of the craft.
WHITE, GREY, DARK, LINING = hexa("eceeec"), hexa("9aa0a4"), hexa("1c1f23"), hexa("d9d6cc")

def hull(s, zs, section, look, thick=.05, lining=LINING):
    """A hollow body from cross sections along z. `section(z)` is half an outline from below to above. `look(z, row, side)` says
    what a field is: (kind, tint), "glass", or None for an opening."""
    half = [section(z) for z in zs]; h = len(half[0]); n = 2 * h - 2; m = len(zs)
    P = [[Vector((x, y, z)) for x, y in hs] + [Vector((-x, y, z)) for x, y in hs[-2:0:-1]] for z, hs in zip(zs, half)]
    def out(i, j):
        a = P[i][(j + 1) % n] - P[i][j - 1]; b = P[min(i + 1, m - 1)][j] - P[max(i - 1, 0)][j]; v = a.cross(b)
        if v.length < 1e-9: return Vector((0, 0, 0))
        v.normalize(); c = Vector((0, (half[i][0][1] + half[i][-1][1]) / 2, P[i][j].z))
        return v if v.dot(P[i][j] - c) >= 0 else -v
    N = [[out(i, j) for j in range(n)] for i in range(m)]; made = {}
    def vert(i, j, layer):
        j %= n
        if (i, j, layer) not in made: made[i, j, layer] = s.bm.verts.new(P[i][j] - N[i][j] * {0: 0, 1: thick, 2: thick * .3}[layer])
        return made[i, j, layer]
    def field(i, j):
        if not 0 <= i < m - 1: return 0
        j %= n; row, side = (j, 1) if j < h - 1 else (n - 1 - j, -1)
        return look((zs[i] + zs[i + 1]) / 2, row, side)
    def put(kind, tint, *v):
        old = s.now(); s.face(v); s.own(old, kind, tint)
    for i in range(m - 1):
        for j in range(n):
            f = field(i, j); ring = [(i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j)]
            if f is None: continue
            if f == "glass": put("glass", None, *[vert(a, b, 2) for a, b in ring]); continue
            put(f[0], f[1], *[vert(a, b, 0) for a, b in ring]); put("cloth", lining, *[vert(a, b, 1) for a, b in ring[::-1]])
            for (a, b), (c, d), (e, g) in ((ring[0], ring[1], (i - 1, j)), (ring[1], ring[2], (i, j + 1)), (ring[2], ring[3], (i + 1, j)), (ring[3], ring[0], (i, j - 1))):
                if field(e, g) in (None, "glass", 0): put("plastic", None, vert(a, b, 0), vert(a, b, 1), vert(c, d, 1), vert(c, d, 0))
    bmesh.ops.triangulate(s.bm, faces=s.bm.faces)  # Now, so that what is laid on the skin later meets the same folds.
    return P

def egg(z, low, belt, top, wide, n=8, p=2.0, q=2.0):
    """Half an outline: a quarter below the belt, a quarter above."""
    lo, be, to, w = (smooth(k, z) if isinstance(k, list) else k for k in (low, belt, top, wide)); f = lambda v, e: abs(v) ** (2 / e)
    a = [(w * f(math.sin(t), p), be - (be - lo) * f(math.cos(t), p)) for t in spread(0, math.pi / 2, n)]
    b = [(w * f(math.cos(t), q), be + (to - be) * f(math.sin(t), q)) for t in spread(0, math.pi / 2, n)]
    a[0] = (0, a[0][1]); b[-1] = (0, b[-1][1]); return a + b[1:]

def foil(s, secs, kind, tint=None, n=14):
    """A wing through sections: (front edge, depth, thickness as a share, direction of its upper side)."""
    old, rings = s.now(), []
    xs = [(1 - math.cos(math.pi * i / n)) / 2 for i in range(n + 1)]
    th = lambda x: 5 * (.2969 * math.sqrt(x) - .126 * x - .3516 * x * x + .2843 * x ** 3 - .1036 * x ** 4)
    for at, c, t, up in secs:
        up = Vector(up).normalized(); at = Vector(at)
        prof = [(x, th(x) * t + .02 * t / .12 * math.sin(math.pi * x)) for x in xs] + [(x, -th(x) * t * .8) for x in xs[-2:0:-1]]
        rings.append([s.bm.verts.new(at + Vector((0, 0, -x * c)) + up * y * c) for x, y in prof])
    for a, b in zip(rings, rings[1:]): s.strip(a, b, True)
    s.face(rings[0]); s.face(rings[-1]); s.own(old, kind, tint)

def between(a, b, n):
    """Sections between two."""
    mix = lambda p, q, t: tuple(x + (y - x) * t for x, y in zip(p, q))
    return [(mix(a[0], b[0], t), a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, mix(a[3], b[3], t)) for t in spread(0, 1, n)]

def tyre(s, x, y, z, r, wide):
    w = wide / 2
    s.turned([(r * .55, -w * .7), (r * .62, -w * .95), (r * .85, -w), (r * .97, -w * .7), (r, -w * .3), (r, w * .3), (r * .97, w * .7), (r * .85, w), (r * .62, w * .95), (r * .55, w * .7)], (x, y, z), "x", "rubber", 28, closed=True)
    s.turned([(.02, -w * .5), (r * .3, -w * .55), (r * .56, -w * .8), (r * .56, w * .8), (r * .3, w * .55), (.02, w * .5)], (x, y, z), "x", "steel", 24)
    for i in range(6):
        a = math.tau * i / 6; s.turned([(r * .05, -w * .75), (r * .05, w * .75)], (x, y + math.cos(a) * r * .4, z + math.sin(a) * r * .4), "x", "plastic", 6)

def outline(s, z0, z1, y0, y1, both=True):
    r = min(.12, (z1 - z0) / 4)
    seam(s, [(z0 + r, y0), (z1 - r, y0), (z1, y0 + r), (z1, y1 - r), (z1 - r, y1), (z0 + r, y1), (z0, y1 - r), (z0, y0 + r), (z0 + r, y0)], r=.006, both=both)

def lay(s, at, d, size, kind, tint=None, both=True, rim=None, deep=.012):
    """A small rounded pane on the body, where a ray from `at` along `d` meets it."""
    for e in ((1, -1) if both else (1,)):
        p, n = s.ray((at[0] * e, at[1], at[2]), (d[0] * e, d[1], d[2]))
        if p is None: continue
        side = Vector((0, 1, 0)).cross(n).normalized(); turn = Matrix((n, side.cross(n) * -1, side)).transposed().to_4x4()
        s.blob(p, (deep, size[1], size[0]), kind, tint, 16, turn)
        if rim:
            m = Matrix.Translation(p) @ turn; s.tube([m @ Vector((.004, math.sin(a) * size[1] * 1.06, math.cos(a) * size[0] * 1.06)) for a in [math.tau * i / 20 for i in range(20)]], .012, "chrome", 5, True, rim)

# --- In the air ---------------------------------------------------------------
def jet():
    s = Shape(); nose = Shape(); legs = {1: Shape(), -1: Shape()}; flaps = {}; T = lambda k: [(z, v) for z, v in k]
    wide = T([(-11.5, .10), (-10.9, .24), (-9.5, .62), (-7.5, 1.12), (-5.4, 1.42), (-3.8, 1.5), (7.3, 1.5), (8.6, 1.42), (9.8, 1.20), (10.7, .86), (11.2, .54), (11.42, .10)])
    low = T([(-11.5, 3.05), (-10.9, 2.92), (-9.5, 2.42), (-7.5, 1.72), (-5.4, 1.24), (-3.8, 1.1), (7.3, 1.1), (8.6, 1.17), (9.8, 1.40), (10.7, 1.66), (11.2, 1.90), (11.42, 2.24)])
    top = T([(-11.5, 3.30), (-10.9, 3.52), (-9.5, 3.86), (-7.5, 4.06), (-5.4, 4.1), (7.3, 4.1), (8.4, 4.05), (9.2, 3.84), (9.9, 3.42), (10.7, 3.02), (11.2, 2.72), (11.42, 2.36)])
    belt = T([(-11.5, 3.18), (-9.5, 3.05), (-6, 2.62), (7.3, 2.6), (9.5, 2.52), (11.42, 2.30)])
    band = lambda z, row, side: ("paint", None) if row in (6, 7) or z < -7.6 else (GLOSS, WHITE if row > 5 else GREY)
    zs = sorted(set(spread(-11.5, -4, 24) + spread(-4, 7, 20) + spread(7, 10.4, 16) + spread(10.4, 11.42, 10)))
    hull(s, zs, lambda z: egg(z, low, belt, top, wide, 9), band); s.feel()
    for i in range(21): lay(s, (5, 2.98, -4.7 + i * .53), (-1, 0, 0), (.115, .165), "lens", rim=hexa("c9ccce"), deep=.030) if i not in (10,) else None
    # The windows of the pilots: panes that lie on the nose, with posts between them.
    for u0, u1, v0, v1 in ((.03, .47, .06, .92), (.53, .97, .02, .88)):
        s.patch(lambda u, v: ((math.sin((u0 + (u1 - u0) * u) * 1.35) * 4, 3.02 + .62 * (v0 + (v1 - v0) * v) - .10 * (u0 + (u1 - u0) * u), 9.0 + math.cos((u0 + (u1 - u0) * u) * 1.35) * 4), (-math.sin((u0 + (u1 - u0) * u) * 1.35), 0, -math.cos((u0 + (u1 - u0) * u) * 1.35))), 14, 12, "lens", .010)
    for z0, z1 in ((7.55, 8.30), (-6.35, -5.70)): outline(s, z0, z1, 2.05, 3.55); lay(s, (5, 3.05, (z0 + z1) / 2), (-1, 0, 0), (.07, .10), "lens")
    outline(s, .75, 1.15, 2.55, 3.35)
    outline(s, 4.0, 5.3, 1.25, 1.95); seam(s, [(10.35, 1.7), (10.35, 2.9)], r=.004)
    for e in (1, -1):
        side = (0, 1, 0)
        root, kink, tip = ((e * .9, 1.62, 4.0), 5.2, .13, side), ((e * 4.6, 1.92, 1.95), 3.1, .12, side), ((e * 11.6, 2.62, -2.05), 1.35, .10, side)
        foil(s, between(root, kink, 5)[:-1] + between(kink, tip, 9) + [((e * 11.95, 2.80, -2.35), 1.15, .09, (-e * .5, .85, 0)), ((e * 12.18, 3.25, -2.85), .85, .08, (-e, .25, 0)), ((e * 12.28, 4.0, -3.45), .45, .08, (-e, .08, 0))], GLOSS, WHITE)
        foil(s, [((e * 12.13, 3.12, -2.72), .97, .085, (-e, .3, 0)), ((e * 12.285, 4.03, -3.45), .48, .09, (-e, .08, 0))], "paint")
        foil(s, between(((e * .35, 3.25, -8.2), 2.25, .10, side), ((e * 4.4, 3.55, -10.15), 1.0, .09, side), 6), GLOSS, WHITE)
        # The engine: cowling, bright lip, fan, cone.
        c = (e * 4.4, 1.32, 0)
        s.turned([(.60, 3.05), (.68, 3.12), (.755, 3.05), (.80, 2.7), (.81, 2.1), (.77, 1.2), (.66, .35), (.62, .33), (.60, .5), (.60, 2.4)], c, "z", "paint", 40, closed=True)
        s.turned([(.595, 2.92), (.605, 3.08), (.68, 3.15), (.762, 3.06), (.79, 2.86), (.785, 2.84)], c, "z", "chrome", 40, closed=True)
        s.turned([(.60, 2.66), (.02, 2.66)], c, "z", "plastic", 30, DARK); s.turned([(.17, 2.70), (.15, 2.86), (.09, 2.98), (.01, 3.05)], c, "z", "plastic", 20, hexa("33373b"))
        for i in range(22):
            a = math.tau * i / 22; m = Matrix.Translation(Vector(c) + Vector((0, 0, 2.74))) @ Matrix.Rotation(a, 4, "Z"); s.box((.060, .44, .010), (0, 0, 0), "chrome", 0, m @ Matrix.Translation((0, .37, 0)) @ Matrix.Rotation(.75, 4, "Y"), hexa("b9bec2"))
        s.turned([(.44, .55), (.44, .1), (.36, -.12), (.34, -.10), (.40, .5)], c, "z", "steel", 30, hexa("6b6761"), True); s.turned([(.28, .4), (.24, -.1), (.02, -.62)], c, "z", "steel", 24, hexa("57534e"))
        foil(s, [((e * 4.4, 2.02, 2.75), 2.9, .06, (1, 0, 0)), ((e * 4.4, 2.2, 1.9), 2.6, .05, (1, 0, 0))], GLOSS, WHITE)
        # Legs and wheels
        g = legs[e]  # Each leg by itself: pilot.gd folds it into the belly.
        for z in (-.45, -1.15): tyre(g, e * 1.62, .42, z, .42, .26); tyre(g, e * 1.98, .42, z, .42, .26)
        g.tube([(e * 1.8, .42, -.8), (e * 1.72, 1.2, -.8), (e * 1.6, 1.75, -.75)], [.075, .085, .12], "chrome", 14); g.tube([(e * 1.8, .42, -.38), (e * 1.8, .42, -1.22)], .07, "steel", 10)
        g.tube([(e * 1.45, .42, -.45), (e * 2.15, .42, -.45)], .04, "steel", 8); g.tube([(e * 1.45, .42, -1.15), (e * 2.15, .42, -1.15)], .04, "steel", 8); g.tube([(e * 1.77, .75, -.8), (e * 1.2, 1.4, -.8)], .04, "steel", 8)
        g.box((.03, .75, 1.0), (e * 2.05, 1.30, -.8), GLOSS, .01, Matrix.Rotation(-e * .12, 4, "Z"), WHITE)
        s.blob((e * 11.98, 2.80, -2.38), (.05, .045, .10), "tail" if e > 0 else "lamp", hexa("d01c1c") if e > 0 else hexa("49d66a"), 10)
        s.box((.018, .20, .55), (e * .78, 1.45, 8.35), GLOSS, .006, Matrix.Rotation(e * .4, 4, "Z"), WHITE)
        tyre(nose, e * .17, .34, 8.4, .34, .20)
        # The flaps lie inside the back of the wing and slide out and down on their rails.
        for name, x0, x1 in (("in", 1.75, 4.55), ("out", 4.95, 8.0)):
            line = lambda x: (e * x, 1.62 + .30 * (x - .9) / 3.7 if x < 4.6 else 1.92 + .70 * (x - 4.6) / 7.0, (-1.2 + .05 * (x - .9) / 3.7 if x < 4.6 else -1.15 - 2.25 * (x - 4.6) / 7.0) + .60)
            f = flaps["flap_%s_%s" % (name, "l" if e > 0 else "r")] = Shape(); foil(f, between((line(x0), .57, .085, side), (line(x1), .57 if name == "in" else .50, .085, side), 4), GLOSS, WHITE)
    pod_fix(s); s.blob((0, 2.30, 11.38), (.11, .07, .09), GLOSS, WHITE)
    nose.tube([(0, .34, 8.4), (0, 1.0, 8.42), (0, 1.55, 8.5)], [.06, .07, .10], "chrome", 14); nose.tube([(-.26, .34, 8.4), (.26, .34, 8.4)], .04, "steel", 8); nose.tube([(0, .75, 8.42), (0, 1.4, 7.8)], .035, "steel", 8)
    for x in (-.13, .13): nose.turned([(.02, -.03), (.075, -.02), (.085, .02), (.07, .035), (.01, .045)], (x, 1.0, 8.52), "z", "lamp", 16)
    foil(s, between(((0, 3.7, -6.6), 4.0, .10, (1, 0, 0)), ((0, 7.55, -10.0), 1.75, .09, (1, 0, 0)), 9) + [((0, 7.68, -10.25), 1.4, .05, (1, 0, 0))], "paint")
    foil(s, [((0, 3.9, -4.4), 3.0, .02, (1, 0, 0)), ((0, 4.35, -6.9), 1.2, .05, (1, 0, 0))], "paint")
    pod(s, [(3.9, 1.35, .3, .1), (3.0, 1.22, 1.0, .22), (.6, 1.2, 1.42, .30), (-1.6, 1.22, 1.2, .26), (-3.2, 1.35, .3, .1)], GLOSS, GREY, 28, 2.6)
    s.feel()
    for e in (1, -1):
        for a, b in (((e * 1.7, -.72), (e * 4.6, -.50)), ((e * 4.9, -.55), (e * 8.0, -1.75)), ((e * 8.2, -1.82), (e * 11.2, -2.95))): seam(s, [a, b], r=.007, down=True, both=False)
        for x, z0, z1 in ((4.75, -.5, -1.1), (8.1, -1.75, -2.2), (11.25, -2.95, -3.2)): seam(s, [(e * x, z0), (e * x, z1)], r=.006, down=True, both=False)
    s.blob((0, 4.13, .5), (.07, .07, .09), "tail", seg=10); s.blob((0, .90, 1.0), (.07, .06, .09), "tail", seg=10); s.slab([(3.2, 4.08), (3.0, 4.38), (2.8, 4.38), (2.75, 4.08)], -.012, .012, "plastic", .003); s.turned([(.09, .0), (.07, -.25)], (0, 3.15, -11.42), "z", "steel", 16)
    return {"body": s, "gear_n": nose, "gear_l": legs[1], "gear_r": legs[-1], **flaps}

def pod_fix(s):
    """Hangs the covers of the flap rails under both wings."""
    for e in (1, -1):
        for x, y, z, l in ((2.7, 1.52, -.55, 1.3), (6.4, 1.98, -1.35, 1.1), (8.8, 2.24, -2.45, .9)):
            moved(s, e * x, lambda: pod(s, [(z + l * .6, y + .03, .02, .02), (z + l * .3, y, .07, .08), (z - l * .2, y - .03, .09, .10), (z - l * .8, y + .03, .02, .03)], GLOSS, WHITE, 12))

def small():
    s = Shape()
    wide = [(-3.75, .06), (-2.6, .20), (-1.3, .43), (-.6, .53), (.7, .55), (1.3, .52), (1.9, .46), (2.2, .38), (2.34, .24)]
    low = [(-3.75, 1.26), (-2.6, 1.06), (-1.3, .80), (-.4, .70), (.8, .68), (1.5, .74), (2.1, .88), (2.34, 1.02)]
    belt = [(-3.75, 1.40), (-2.0, 1.44), (-.9, 1.50), (.9, 1.50), (1.4, 1.42), (2.34, 1.26)]
    top = [(-3.75, 1.52), (-2.6, 1.68), (-1.75, 1.86), (-1.05, 2.14), (-.5, 2.20), (.42, 2.20), (.75, 2.02), (1.2, 1.67), (1.5, 1.60), (2.1, 1.52), (2.34, 1.44)]
    def look(z, row, side):
        if row in (8, 9, 10, 11) and (-.42 < z < .28 or -1.10 < z < -.50): return "glass"
        if row >= 8 and .42 < z < 1.12: return "glass"
        if row in (5, 6): return ("paint", None)
        return (GLOSS, WHITE) if row > 4 else ("paint", None)
    zs = sorted(set(spread(-3.75, -1.1, 12) + [-1.1, -.8, -.5, -.42, -.2, .05, .28, .42] + spread(.42, 1.12, 5) + spread(1.12, 2.34, 9)))
    hull(s, zs, lambda z: egg(z, low, belt, top, wide, 8, 2.9, 2.9), look, .025, hexa("b9b2a4")); s.feel()
    s.turned([(.02, .012), (.36, 0), (.36, -.05)], (0, 1.23, 2.34), "z", "paint", 30)
    for e in (1, -1):
        s.turned([(.10, .03), (.095, -.05), (.02, -.06)], (e * .22, 1.32, 2.36), "z", "plastic", 18, hexa("101214")); s.tube([(e * .22, .78, 1.62), (e * .26, .62, 1.50), (e * .27, .58, 1.36)], .035, "steel", 10)
        side = (0, 1, 0)
        root, mid, tip = ((e * .0, 2.24, .92), 1.62, .13, side), ((e * 2.7, 2.31, .92), 1.60, .13, side), ((e * 5.2, 2.38, .80), 1.14, .12, side)
        foil(s, between(root, mid, 4)[:-1] + between(mid, tip, 5) + [((e * 5.36, 2.41, .70), .8, .09, side), ((e * 5.42, 2.42, .52), .4, .06, side)], GLOSS, WHITE)
        foil(s, [((e * 4.9, 2.372, .825), 1.21, .128, side), ((e * 5.2, 2.381, .81), 1.15, .125, side), ((e * 5.37, 2.412, .71), .82, .10, side)], "paint")
        foil(s, between(((e * .08, 1.50, -2.85), .95, .09, side), ((e * 1.68, 1.52, -3.02), .66, .09, side), 4), GLOSS, WHITE)
        foil(s, [((e * .50, .98, .42), .16, .28, (0, .8, -e * 0)), ((e * 2.65, 2.24, .46), .13, .28, (0, .8, 0))], GLOSS, WHITE, 8)
        s.tube([(e * .40, .84, -.12), (e * .82, .56, -.16), (e * 1.14, .27, -.2)], [.055, .045, .035], GLOSS, 10, tint=WHITE); tyre(s, e * 1.14, .27, -.2, .27, .15)
        pod(s, [(moved_z - .2, .33, w, h) for moved_z, w, h in ((.46, .02, .02), (.30, .09, .10), (.05, .115, .15), (-.25, .09, .11), (-.55, .02, .02))], "paint", None, 14); shift_last(s, e * 1.14)
        s.blob((e * 5.43, 2.42, .45), (.04, .03, .08), "tail" if e > 0 else "lamp", hexa("d01c1c") if e > 0 else hexa("49d66a"), 10)
        s.box((.05, .02, .10), (e * .562, 1.42, -.30), "chrome", .006); outline(s, -.46, .34, .86, 1.46) if e > 0 else None
        s.box((.20, .02, .12), (e * .66, .52, .10), "plastic", .005)
    s.tube([(0, .24, 1.75), (0, .62, 1.72), (0, .95, 1.68)], [.03, .035, .045], "chrome", 10); tyre(s, 0, .23, 1.75, .23, .13); s.tube([(-.1, .23, 1.75), (-.1, .50, 1.74), (.1, .50, 1.74), (.1, .23, 1.75)], .018, "steel", 8)
    pod(s, [(2.10, .30, .02, .02), (1.98, .30, .08, .10), (1.74, .32, .10, .14), (1.45, .32, .08, .10), (1.22, .33, .02, .02)], "paint", None, 14)
    foil(s, [((0, 1.55, -1.95), 1.4, .03, (1, 0, 0)), ((0, 1.72, -2.65), 1.15, .08, (1, 0, 0)), ((0, 2.20, -2.98), .92, .08, (1, 0, 0)), ((0, 2.72, -3.32), .62, .08, (1, 0, 0)), ((0, 2.78, -3.45), .4, .05, (1, 0, 0))], "paint")
    s.feel()
    for e in (1, -1):
        seam(s, [(e * .65, -.42), (e * 2.7, -.40)], r=.005, down=True, both=False); seam(s, [(e * 2.75, -.40), (e * 4.75, -.22)], r=.005, down=True, both=False)
        s.turned([(.02, .01), (.05, 0), (.05, -.04)], (e * .26, 1.02, 2.27), "z", "lamp", 14) if e > 0 else None
    # Inside: floor, four seats, panel with dials, two yokes.
    s.box((.92, .03, 1.9), (0, .84, -.1), "cloth", 0, tint=hexa("3a3c3e"))
    for z in (.10, -.72):
        for x in (-.25, .25): s.seat(x, z, 1.02, .40, hexa("6b4a34"))
    s.box((.96, .34, .10), (0, 1.50, .84), "plastic", .03, tint=hexa("24272a"))
    for i in range(8): s.turned([(.045, 0), (.045, -.008), (.01, -.009)], (-.39 + (i % 4) * .125, 1.56 - (i // 4) * .125, .787), "z", "lens", 14)
    for x in (-.25, .25): s.tube([(x, 1.40, .80), (x, 1.38, .60)], .012, "steel", 6); s.tube([(x - .13, 1.48, .60), (x - .11, 1.38, .60), (x + .11, 1.38, .60), (x + .13, 1.48, .60)], .014, "plastic", 7)
    s.slab([(-.3, 2.26), (-.38, 2.50), (-.44, 2.50), (-.46, 2.26)], -.006, .006, "plastic", .002); s.blob((0, 2.80, -3.75), (.04, .05, .06), "tail", seg=10)
    p = Shape(); p.turned([(.01, .30), (.07, .22), (.12, .08), (.135, -.05), (.135, -.08)], (0, 0, 0), "z", "chrome", 24)
    for e in (1, -1):
        old, rows = p.now(), []
        for r in spread(.08, .96, 9):
            c = .075 * (1 - .55 * max(0, (r - .6) / .4) ** 2) * (.6 + .4 * min(1, r / .3)); a = .95 - .62 * r; u = Vector((math.cos(a), 0, math.sin(a))); w = Vector((-u.z, 0, u.x)); t = .016 * (1.1 - r)
            rows.append([p.bm.verts.new(Vector((0, e * r, 0)) + (u * x * e + w * y) * 1) for x, y in ((c, 0), (0, t), (-c, 0), (0, -t))])
        for a, b in zip(rows, rows[1:]): p.strip(a, b, True)
        p.face(rows[0]); p.face(rows[-1]); p.own(old, "plastic", DARK)
        p.box((.10, .10, .010), (0, e * .92, 0), GLOSS, 0, tint=hexa("e8b52e"))
    flaps = {}
    for e in (1, -1): f = flaps["flap_in_" + ("l" if e > 0 else "r")] = Shape(); foil(f, between(((e * .68, 2.255, -.38), .30, .10, (0, 1, 0)), ((e * 2.68, 2.31, -.38), .30, .10, (0, 1, 0)), 4), GLOSS, WHITE)
    return {"body": s, "prop": p, **flaps}

def shift_last(s, dx):
    """Moves the piece made last sideways. Its corners are the ones round x = 0 that nothing else shares."""
    s.bm.verts.ensure_lookup_table(); n = 14 * 5
    for v in list(s.bm.verts)[-n:]: v.co.x += dx

def heli():
    s = Shape()
    wide = [(-1.55, .30), (-1.2, .55), (-.6, .84), (.2, .90), (1.0, .82), (1.6, .60), (1.98, .32), (2.14, .06)]
    low = [(-1.55, 1.38), (-1.2, 1.02), (-.6, .72), (.3, .62), (1.1, .66), (1.7, .84), (2.0, 1.02), (2.14, 1.16)]
    belt = [(-1.55, 1.66), (-.8, 1.36), (.5, 1.28), (1.4, 1.24), (2.14, 1.20)]
    top = [(-1.55, 2.02), (-1.1, 2.16), (-.4, 2.24), (.35, 2.20), (.9, 1.98), (1.4, 1.66), (1.8, 1.42), (2.14, 1.24)]
    def look(z, row, side):
        if row >= 8 and (z > .62 or row < 12) and not (.52 < z < .62 or -.22 < z < -.12 or z < -.80): return "glass"
        if 5 <= row < 8 and 1.25 < z < 1.95: return "glass"
        return (GLOSS, WHITE) if row in (6, 7) else ("paint", None)
    zs = sorted(set(spread(-1.55, -.80, 7) + spread(-.80, -.22, 4) + [-.12] + spread(-.12, .52, 4) + [.62] + spread(.62, 1.25, 5) + spread(1.25, 1.95, 7) + [2.05, 2.11, 2.14]))
    hull(s, zs, lambda z: egg(z, low, belt, top, wide, 8, 2.3, 2.5), look, .025, hexa("8d8f90")); s.feel()
    pod(s, [(1.00, 2.20, .12, .06), (.75, 2.28, .34, .17), (.2, 2.36, .42, .26), (-.7, 2.34, .42, .27), (-1.35, 2.20, .32, .24), (-1.9, 2.02, .14, .12)], "paint", None, 22, 2.8)
    for e in (1, -1):
        for i in range(5): s.box((.02, .20, .035), (e * .425, 2.36, .22 - i * .085), "plastic", 0, tint=DARK)
        s.turned([(.10, .28), (.105, -.20), (.09, -.22), (.085, .1)], (e * .24, 2.42, -1.45), Vector((e * .35, .25, -1)), "steel", 20, hexa("6b6761"), True)
        s.tube([(e * .98, .14, 1.98), (e * .98, .07, 1.72), (e * .98, .05, 1.4), (e * .98, .05, -1.35), (e * .98, .09, -1.55)], [.03, .042, .045, .045, .035], "steel", 12, tint=hexa("4a4e52"))
        for z in (-.75, .95): s.tube([(e * .98, .07, z), (e * .90, .36, z), (e * .55, .66, z), (0, .72, z)], [.032, .035, .04, .04], "steel", 10, tint=hexa("4a4e52"))
        s.box((.16, .025, .5), (e * .92, .30, .45), "plastic", .006); s.box((.04, .025, .14), (e * .885, 1.22, -.02), "chrome", .006)
        for z in (.40, 0): s.tube([(e * .98, .07, z + .22), (e * .92, .30, z + .22)], .012, "steel", 6)
        foil(s, [((e * .10, 1.98, -3.75), .46, .10, (0, -1, 0)), ((e * 1.02, 1.98, -3.82), .38, .10, (0, -1, 0))], GLOSS, WHITE); foil(s, [((e * 1.03, 1.72, -3.80), .42, .09, (1, 0, 0)), ((e * 1.05, 2.26, -3.92), .34, .09, (1, 0, 0))], "paint")
        s.blob((e * 1.06, 1.98, -3.95), (.03, .03, .05), "tail" if e > 0 else "lamp", hexa("d01c1c") if e > 0 else hexa("49d66a"), 8)
    seam(s, [(.58, .84), (.58, 1.22)]); seam(s, [(-.17, .80), (-.17, 1.26)]); seam(s, [(-.78, .92), (-.78, 1.3)]); seam(s, [(-.78, .92), (-.17, .80), (.58, .84)])
    s.tube([(0, 1.84, -1.2), (0, 1.90, -2.2), (0, 1.99, -3.6), (0, 2.08, -4.9)], [.31, .235, .175, .13], "paint", 24)
    for z, r in ((-2.4, .232), (-3.4, .19)): s.turned([(r, .03), (r + .006, 0), (r, -.03)], (0, 1.905 + (-2.4 - z) * .08, z), "z", GLOSS, 24, WHITE)
    foil(s, [((0, 2.02, -4.45), 1.0, .10, (1, 0, 0)), ((0, 2.55, -4.85), .72, .10, (1, 0, 0)), ((0, 3.12, -5.18), .48, .09, (1, 0, 0))], "paint"); foil(s, [((0, 2.02, -4.62), .65, .10, (1, 0, 0)), ((0, 1.45, -4.92), .42, .09, (1, 0, 0))], "paint")
    s.tube([(0, 1.45, -5.1), (0, 1.28, -5.25)], .018, "steel", 6); s.tube([(0, 2.2, -4.98), (.16, 2.2, -5.0)], .04, "steel", 10)
    s.tube([(0, 2.55, 0), (0, 2.95, 0)], .05, "chrome", 14); s.turned([(.22, 2.60), (.18, 2.68), (.07, 2.72)], (0, 0, 0), "y", "plastic", 20)
    for a in range(4): q = math.tau * a / 4 + .4; s.tube([(math.cos(q) * .16, 2.62, math.sin(q) * .16), (math.cos(q) * .13, 2.88, math.sin(q) * .13)], .010, "steel", 5)
    s.blob((0, .60, .9), (.07, .06, .09), "tail", seg=10); s.turned([(.02, .02), (.09, 0), (.09, -.06)], (0, .70, 1.45), Vector((0, -.45, 1)), "lamp", 16)
    # Inside
    s.box((1.45, .04, 2.2), (0, .84, .15), "cloth", 0, tint=hexa("3a3c3e"))
    for z, xs in ((.42, (-.36, .36)), (-.50, (-.5, 0, .5))):
        for x in xs: s.seat(x, z, 1.03, .42, hexa("30363c"))
    s.slab([(1.42, .86), (1.55, 1.10), (1.42, 1.38), (1.22, 1.36), (1.28, .86)], -.30, .30, "plastic", .02, hexa("1e2124"))
    for i in range(6): s.turned([(.05, 0), (.05, -.008), (.01, -.009)], (-.18 + (i % 3) * .18, 1.27 - (i // 3) * .14, 1.235), "z", "lens", 14)
    for x in (-.36, .36): s.tube([(x, .86, .98), (x, 1.10, .92), (x, 1.24, .84)], .014, "plastic", 7); s.blob((x, 1.27, .83), (.022, .05, .022), "rubber", seg=8)
    r = Shape(); r.turned([(.16, -.06), (.20, -.02), (.18, .05), (.08, .09), (.01, .10)], (0, 0, 0), "y", "steel", 24)
    for i in range(4):
        q = i * math.pi / 2; u, w = Vector((math.sin(q), 0, math.cos(q))), Vector((math.cos(q), 0, -math.sin(q)))
        r.tube([u * .1, u * .55], [.055, .045], "steel", 10); r.tube([u * .30 + w * .12 + Vector((0, -.06, 0)), u * .46 + w * .05], .014, "chrome", 6)
        for a0, a1, k, t in ((.45, 3.7, "plastic", DARK), (3.7, 4.08, GLOSS, hexa("e8b52e"))):
            old, rows = r.now(), []
            for d in spread(a0, a1, 8 if k == "plastic" else 1):
                y = -.045 * (d / 4) ** 2; rows.append([r.bm.verts.new(u * d + w * x + Vector((0, y + h + x * .10 * (1 - d / 5), 0))) for x, h in ((.10, 0), (.06, .014), (-.02, .016), (-.14, 0), (-.02, -.008), (.06, -.010))])
            for a, b in zip(rows, rows[1:]): r.strip(a, b, True)
            r.face(rows[0]); r.face(rows[-1]); r.own(old, k, t)
    t = Shape(); t.turned([(.05, -.05), (.055, .03), (.03, .06)], (0, 0, 0), "x", "steel", 14)
    for i in range(2):
        for a0, a1, k, c in ((.05, .50, "plastic", DARK), (.50, .60, GLOSS, hexa("c22a22"))):
            m = Matrix.Rotation(i * math.pi, 4, "X") @ Matrix.Translation((0, (a0 + a1) / 2, 0)) @ Matrix.Rotation(.18, 4, "Y"); t.box((.016, a1 - a0, .11), (0, 0, 0), k, .005, m, c)
    return {"body": s, "rotor": r, "tailrotor": t}

# --- On rails ------------------------------------------------------------------
SIDE = [(0, .34), (.70, .34), (1.12, .35), (1.25, .40), (1.31, .52), (1.33, .82), (1.33, 1.08), (1.33, 1.36), (1.325, 1.66), (1.315, 1.98), (1.295, 2.30), (1.27, 2.50), (1.20, 2.72), (1.04, 2.90), (.78, 3.02), (.42, 3.09), (0, 3.12)]
def train(end):
    """One car. `end` is where the cab is: 1 ahead, -1 behind, 0 none. The doors are always on the side of +x."""
    s = Shape(); D = [(-3.4, -2.0), (2.0, 3.4)]
    panes = {1: [(-5.15, -3.62), (-1.78, -.06), (.06, 1.78), (3.62, 5.15)], -1: [(-5.15, -3.62), (-3.38, -1.78), (-1.66, -.06), (.06, 1.66), (1.78, 3.38), (3.62, 5.15)]}
    f = lambda z: max(0.0, (z * end - 5.35) / 1.42) if end else 0.0
    def section(z):
        q = min(f(z), 1); w = 1 - .30 * q ** 2.6; hi = 3.12 - 1.72 * q ** 1.55; lo = .34 + .05 * q
        return [(x * w, lo + (y - .34) / 2.78 * (hi - lo)) for x, y in SIDE]
    def look(z, row, side):
        if any(a < z < b for a, b in D) and side > 0 and 4 <= row <= 9: return None
        q = f(z)
        if q > 0:
            if row >= 12 and .16 < q < .80: return "glass"
            if 7 <= row <= 11 and .10 < q < .48: return "glass"
            return ("plastic", DARK) if row >= 6 else (("paint", None) if row >= 4 else ("plastic", hexa("3a3e42")))
        if 7 <= row <= 9 and any(a < z < b for a, b in panes[side]): return "glass"
        if row < 4: return ("plastic", hexa("3a3e42"))
        if row in (4, 5): return ("paint", None)
        if 7 <= row <= 9: return ("plastic", DARK)
        return ("paint", None) if row == 11 else (GLOSS, WHITE)
    cuts = {-5.45, 5.45, -5.35, 5.35, *[v for d in D for v in d], *[v for side in panes.values() for p in side for v in p]}
    zs = sorted(cuts); full = [zs[0]]
    for a, b in zip(zs, zs[1:]): full += spread(a, b, max(1, round((b - a) / .42)))[1:]
    if end: full = sorted(set(round(v, 4) for v in [z for z in full if z * end < 5.36] + [end * (5.35 + 1.42 * q) for q in (.05, .10, .16, .24, .32, .40, .48, .56, .64, .72, .80, .88, .94, 1.0)]))
    hull(s, full, section, look, .06)
    for e in (1, -1):  # What closes the ends.
        if e == end:
            pts = section(e * 6.77); old = s.now(); v = [s.bm.verts.new((x, y, e * 6.77)) for x, y in pts + [(-x, y) for x, y in pts[-2:0:-1]]]; s.face(v); s.own(old, "plastic", DARK); continue
        for x in (-1, 1): s.box((.50, 2.2, .06), (x * .98, 1.58, e * 5.43), GLOSS, .02, tint=WHITE)
        s.box((1.46, .26, .06), (0, 2.80, e * 5.43), GLOSS, .02, tint=WHITE)
        for i in range(5):  # Folds of the gangway
            z = e * (5.50 + i * .10); r = 0 if i % 2 else .035
            for x in (-1, 1): s.box((.09, 2.25 + r, .075), (x * (.74 + r / 2), 1.62, z), "rubber", .015, cuts=1)
            s.box((1.56 + r, .09, .075), (0, 2.76 + r / 2, z), "rubber", .015, cuts=1); s.box((1.56, .05, .10), (0, .47, z), "steel", 0)
    s.feel()
    if end:
        e = end; front = lambda x0, x1, y0, y1: (lambda u, v: ((x0 + (x1 - x0) * u, y0 + (y1 - y0) * v, e * 9), (0, 0, -e)))
        for x0, x1, y0, y1, k, t, l in ((.46, .88, 1.06, 1.17, "lens", None, .006), (.50, .66, 1.08, 1.15, "lamp" if e > 0 else "tail", None, .016), (.69, .85, 1.08, 1.15, "lamp" if e > 0 else "tail", None, .016), (.46, .88, .98, 1.005, "lamp" if e > 0 else "tail", None, .012)): s.patch(front(x0, x1, y0, y1), 6, 3, k, l, t)
        s.patch(front(-.92, .92, .62, .94), 16, 4, "paint", .010, both=False); s.patch(front(-.70, .70, .42, .54), 12, 2, "plastic", .02, hexa("23262a"), False)
        s.box((.30, .22, .30), (0, .50, e * 6.85), "steel", .03); s.turned([(.10, .30), (.12, .02), (.12, -.05)], (0, .50, e * 6.82), Vector((0, 0, e)), "steel", 18)
        s.patch(lambda u, v: ((-.55 + 1.1 * u, 5, e * (5.52 + .05 * v)), (0, -1, 0)), 12, 1, "lens", .012, both=False); words(s, "RING  07", 0, .77, e * 6.80, .17, e > 0, hexa("f2f0e6"))
        for x in (-.42, .42): s.tube([(x * .4, 2.05, e * 6.44), (x * 1.6, 2.35, e * 6.24)], .012, "plastic", 6)
        s.slab([(e * 5.95, .55), (e * 6.05, 1.30), (e * 5.75, 1.42), (e * 5.55, .55)], -.95, .95, "plastic", .03, hexa("2a2d31"))
        for i in range(5): s.box((.16, .10, .012), (-.6 + i * .3, 1.43, e * 5.82), "lens", .004)
        s.seat(0, e * 5.0, .95) if e > 0 else None
    # Under the floor: bogies, springs, boxes.
    for c in (-3.9, 3.9):
        for x in (-1, 1):
            s.slab([(c - 1.15, .30), (c - 1.0, .44), (c - .35, .44), (c - .2, .26), (c + .2, .26), (c + .35, .44), (c + 1.0, .44), (c + 1.15, .30), (c + 1.0, .24), (c - 1.0, .24)], x * .90 - .04, x * .90 + .04, "steel", .012, hexa("3b3f43"))
            for z in (-.75, .75): s.turned([(.02, -.05), (.14, -.05), (.27, -.03), (.27, .035), (.31, .04), (.31, .075), (.02, .075)], (x * .74, .31, c + z), Vector((-x, 0, 0)), "steel", 28, hexa("7a726a")); s.box((.10, .16, .20), (x * .92, .32, c + z), "steel", .02, tint=hexa("2c2f33")); s.turned([(.05, 0), (.05, .02)], (x * .97, .32, c + z), Vector((x, 0, 0)), "chrome", 14)
            for i in range(5): s.turned([(.075, -.012), (.085, 0), (.075, .012)], (x * .90, .30 + i * .03, c), "y", "plastic", 14)
        for z in (-.75, .75): s.tube([(-.7, .31, c + z), (.7, .31, c + z)], .06, "steel", 10)
    for x, z, l in ((.62, -1.0, 1.6), (.62, 1.1, 1.3), (-.62, -.6, 2.2), (-.62, 1.4, .9)):
        s.box((.72, .24, l), (x, .22, z), "plastic", .03, tint=hexa("34383c"))
        for i in range(int(l / .12) - 2): s.box((.012, .15, .05), (x + math.copysign(.362, x), .22, z - l / 2 + .2 + i * .12), "plastic", 0, tint=hexa("1a1c1f"))
    # On the roof
    for z, l in ((-2.6, 1.9), (2.2, 1.9)):
        s.box((1.5, .22, l), (0, 3.17, z), "plastic", .06, tint=hexa("c3c6c6"))
        for x in (-.36, .36): s.turned([(.27, .0), (.27, .02), (.23, .02), (.22, .0)], (x, 3.28, z), "y", "plastic", 26, DARK); [s.box((.44, .008, .014), (x, 3.29, z), "plastic", 0, Matrix.Rotation(math.pi * k / 4, 4, "Y"), DARK) for k in range(4)]
    for x in (-.62, .62): s.tube([(x, 3.08, -5.2), (x, 3.08, 5.1)], .02, "plastic", 6, tint=hexa("8a8e90"))
    # The frames of the doors, a rail for the leaves, a button, seams.
    for a, b in D:
        for z in (a, b): s.box((.09, 1.86, .035), (1.29, 1.42, z), "rubber", .01)
        s.box((.10, .05, b - a), (1.30, .50, (a + b) / 2), "chrome", .01); s.box((.05, .06, 2.9), (1.345, 2.38, (a + b) / 2 + .68), "steel", .01)
        s.turned([(.045, 0), (.045, .012), (.01, .016)], (1.33, 1.18, b + .11), "x", "tail", 16, hexa("3fbf62"))
    for z in (-5.3, -3.52, -1.88, 0, 1.88, 3.52, 5.3): seam(s, [(z, .54), (z, 1.32)], both=False, r=.004) if not any(a <= z <= b for a, b in D) else None
    # Inside: floor, benches as the rides know them, poles, lamps, shelves, a map of the line.
    s.box((2.46, .05, 10.7), (0, .465, 0), "cloth", 0, tint=hexa("6f7c7e"))
    for z in (-2.7, 2.7): s.box((1.0, .004, 1.3), (.70, .4925, z), "cloth", 0, tint=hexa("b99a3a"))
    red = hexa("7c2f3d")
    for z in [-4.6, -1.3, -.2, .9] + ([] if end > 0 else [4.2]):
        for x in (-1, 1):
            for k in (-.21, .21):
                q = x * .80 + k; s.box((.395, .10, .44), (q, .90, z), "cloth", .035, tint=red, cuts=3); s.box((.395, .62, .09), (q, 1.24, z - .25), "cloth", .035, Matrix.Rotation(-.10, 4, "X"), red, 3); s.box((.24, .13, .07), (q, 1.60, z - .30), "cloth", .03, tint=hexa("5c222d"), cuts=2)
            s.box((.78, .05, .40), (x * .80, .83, z), "plastic", .012, tint=GREY); s.box((.07, .34, .30), (x * .95, .66, z), "steel", .01); s.tube([(x * .36, .95, z - .27), (x * .36, 1.72, z - .33), (x * .60, 1.74, z - .33)], .013, "amber", 7)
    for z in (-2.7, 2.7): s.tube([(0, .49, z), (0, 2.98, z)], .018, "amber", 10)
    for x in (-.52, .52):
        s.tube([(x, 2.42, -5.1), (x, 2.42, 5.1)], .015, "amber", 8)
        for i in range(12): z = -4.7 + i * .85; s.tube([(x, 2.42, z), (x, 2.24, z)], .008, "rubber", 5); s.tube([(x + math.cos(a) * .045, 2.19 + math.sin(a) * .045, z) for a in [math.tau * k / 10 for k in range(10)]], .008, "plastic", 5, True)
        for i in range(8): s.tube([(x, 2.42, -4.9 + i * 1.4), (x, 2.98, -4.9 + i * 1.4)], .010, "amber", 6)
    s.box((.30, .03, 9.8), (0, 3.02, 0), "lamp", .008, tint=hexa("fff3da"))
    for x in (-1, 1): s.box((.26, .025, 3.3), (x * 1.10, 2.44, 0), "steel", .006); s.tube([(x * .98, 2.48, -1.65), (x * .98, 2.48, 1.65)], .010, "chrome", 6)
    d = Shape(); half = .72
    d.box((.045, .72, 2 * half), (0, .86, 0), "paint", .015); d.box((.045, .16, 2 * half), (0, 2.28, 0), "paint", .015)
    for z in (-half + .06, half - .06, 0): d.box((.045, 1.02, .12 if z else .05), (0, 1.71, z), "paint" if z else "rubber", .012)
    for z in (-.345, .345): d.box((.012, .99, .575), (0, 1.71, z), "glass", 0); d.tube([(.035, 1.05, z * .25), (.035, 1.55, z * .25)], .012, "amber", 6)
    d.box((.05, .06, 2 * half), (0, .53, 0), "rubber", .01)
    return {"body": s, "door": d}

ALL = {"jet": jet, "small": small, "heli": heli, "train_front": lambda: train(1), "train_mid": lambda: train(0), "train_back": lambda: train(-1)}
def make(name, folder):
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)
    n = {}
    for part, s in ALL[name]().items():
        for o in finish(s, part): n[o.name] = len(o.data.polygons)
    bpy.ops.export_scene.gltf(filepath=folder + "/" + name + ".glb", export_format="GLB", export_yup=True, export_apply=True, export_vertex_color="ACTIVE", export_texcoords=False)
    return n
if __name__ == "__main__" and "--" in sys.argv:
    a = sys.argv[sys.argv.index("--") + 1:]; bpy.ops.wm.read_factory_settings(use_empty=True)
    for n in (a[1:] or ALL): print("MADE", n, make(n, a[0]), flush=True)
