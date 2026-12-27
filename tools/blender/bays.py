"""Models whole sections of wall, one window wide (2.6 m) and one floor high (3.1 m). The buildings of Mizan are put together from them.
Run in Blender:  blender -b --factory-startup -P bays.py -- OUT.glb OUT.blend
Axes of the game: x right, y up, z out of the wall. The glass is at z = 0, the face of the wall at z = T. The floor is at y = -1.7.
Skin 15 is the wall itself: it takes the colour and the texture of the house. White takes the colour of its trimmings."""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, bmesh
from mathutils import Vector, Matrix
import pieces as P
from pieces import Piece, WHITE, IRON, ALU, CREAM, WOOD, GREEN, STONE, FLAT, hexa, sash, handle, cornice, simple, bow

T, X, LOW, TOP, WALL = .20, 1.3, -1.7, 1.4, 15
W = P.W
BRASS, DARK, STEEL = hexa("b08f4c"), hexa("1b2126"), hexa("9da3a6")

def shifted(p, dy, dz, make):
    """Runs `make` and moves what it adds."""
    old = set(p.bm.verts); make()
    for v in set(p.bm.verts) - old: v.co.y += dy; v.co.z += dz
def wall(p, hole, reveal=(WHITE, WALL), low=LOW, top=TOP, deep=-.02):
    """The face of the wall with an opening of any outline, and the sides of the opening."""
    old = set(p.bm.faces); rim = [(-X, low), (X, low), (X, top), (-X, top)]
    if hole:
        rows = [[p.bm.verts.new((x, y, T)) for x, y in ring] for ring in (rim, hole)]
        edges = [p.bm.edges.new((r[i], r[(i + 1) % len(r)])) for r in rows for i in range(len(r))]
        bmesh.ops.triangle_fill(p.bm, edges=edges, use_beauty=True, use_dissolve=False, normal=(0, 0, 1))
        for f in list(set(p.bm.faces) - old):  # Nothing may close the opening.
            c = f.calc_center_median(); n = len(hole); inside = False
            for i in range(n):
                (x0, y0), (x1, y1) = hole[i], hole[(i + 1) % n]
                if (y0 > c.y) != (y1 > c.y) and c.x < (x1 - x0) * (c.y - y0) / (y1 - y0) + x0: inside = not inside
            if inside: p.bm.faces.remove(f)
    else: p.bm.faces.new([p.bm.verts.new((x, y, T)) for x, y in rim])
    new = set(p.bm.faces) - old
    for f in new:
        if f.normal.z < 0 or (f.normal_update() or f.normal.z < 0): f.normal_flip()
    p._own(new, WHITE, WALL)
    for f in new: f.smooth = False
    if hole:
        old = set(p.bm.faces); a, b = [[p.bm.verts.new((x, y, z)) for x, y in hole] for z in (T, deep)]
        n = len(hole); mid = Vector((sum(x for x, _ in hole) / n, sum(y for _, y in hole) / n, 0))
        for i in range(n):
            f = p.bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i])); f.normal_update()
            if f.normal.dot(mid - f.calc_center_median()) < 0: f.normal_flip()
        p._own(set(p.bm.faces) - old, *reveal)
def rect(x0, y0, x1, y1): return [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]
def groove(p, y, x0=-X, x1=X, c=hexa("8d8a84")):
    if not p.plain: p.box((x1 - x0, .014, .004), ((x0 + x1) / 2, y, T + .001), c, 0, 0)
def panel(p, x, y, w, h, c=WHITE, skin=1, z=T, out=.025):
    """A raised field with a moulded edge."""
    if p.plain: p.box((w, h, out), (x, y, z + out / 2), c, skin); return
    p.sweep([(0, 0), (0, out), (-.012, out + .008), (-.03, out + .008), (-.045, out * .35), (-.045, 0)], [(x - w / 2, y - h / 2, z), (x - w / 2, y + h / 2, z), (x + w / 2, y + h / 2, z), (x + w / 2, y - h / 2, z)], c, skin, closed=True)
def frame(p, shape, hx, y0, y1, closed=False):
    path = [(-hx, y0, T), (-hx, y1, T), (hx, y1, T), (hx, y0, T)]
    p.sweep([(-x, y) for x, y in (simple(shape) if p.plain else shape)], path, closed=closed)
def two_leaves(p, y0, y1, c, skin=0, split=()):
    for s in (-1, 1):
        sash(p, min(0, s * (W / 2 - .01)), max(0, s * (W / 2 - .01)), y0 + .01, y1 - .01, .045, c, skin=skin)
        for y in split: p.box((W / 2 - .11, .026, .03), (s * W / 4, y, .046), c, skin, .006)
        if y0 < -1:  # A door to the balcony: the lower part is closed.
            p.box((W / 2 - .10, .40, .03), (s * W / 4, y0 + .26, .045), c, skin, .006)
            if not p.plain: panel(p, s * W / 4, y0 + .26, W / 2 - .20, .28, c, skin, .06, .008)
    if not p.plain: p.box((.035, y1 - y0 - .04, .02), (0, (y0 + y1) / 2, .077), c, skin, .008); handle(p, 0, -.12, .093, BRASS)

# --- Floors with windows. `b` is where the opening begins: a window, or a door to a balcony.
def modern(p, b):
    wall(p, rect(-W / 2, b, W / 2, .75)); y = b
    p.box((W + .10, .035, T + .06), (0, y - .012, (T + .06) / 2 + .02), WHITE, 1, .008)
    p.sweep([(0, 0), (0, .05), (.028, .05), (.028, 0)], [(-W / 2, y, 0), (-W / 2, .75, 0), (W / 2, .75, 0), (W / 2, y, 0)], ALU, 0, closed=True)
    sash(p, -W / 2 + .025, .235, y + .025, .725, .05, ALU); sash(p, .18, W / 2 - .025, y + .025, .725, .034, ALU)
    # A field in another colour beside the window, with a ventilation grille, and joints in the render
    p.box((.38, .75 - y, .012), (W / 2 + .24, (.75 + y) / 2, T + .004), hexa("77756f"), 1, .002)
    if p.plain: return
    handle(p, .208, -.05, .078)
    for i in range(7): p.box((.24, .012, .012), (W / 2 + .24, y + .12 + i * .028, T + .014), ALU, 0, 0, Matrix.Rotation(.6, 4, "X"))
    groove(p, 1.06); groove(p, -1.05, -X, X)
    p.box((.012, 3.1, .004), (-1.294, -.15, T + .001), hexa("8d8a84"), 0, 0)
def classic(p, b):
    wall(p, rect(-W / 2, b, W / 2, .75)); frame(p, STONE, W / 2, b, .75, closed=b > -1)
    shifted(p, 0, T, lambda: cornice(p, W + .40, 1.12, .27, .16)); p.box((W + .20, .11, .06), (0, .925, T + .03), WHITE, 1, .01)
    if b > -1:
        shifted(p, 0, T, lambda: cornice(p, W + .34, b - .06, .22, .10)); panel(p, 0, b - .44, W - .10, .38)
    for s in (-1, 1):  # Curled brackets under the hood, beside the frame
        x = s * (W / 2 + .19)
        if p.plain: p.box((.09, .26, .12), (x, .84, T + .06)); continue
        prof = [(0, 0), (.20, 0), (.205, -.035), (.18, -.08), (.12, -.11), (.10, -.16), (.105, -.22), (.075, -.27), (.03, -.285), (0, -.29)]
        old = set(p.bm.faces); e = [[p.bm.verts.new((x + q * .045, .965 + y, T + z)) for z, y in prof] for q in (-1, 1)]
        for j in range(len(prof)): p.bm.faces.new((e[0][j], e[0][(j + 1) % len(prof)], e[1][(j + 1) % len(prof)], e[1][j]))
        p.bm.faces.new(e[0]); p.bm.faces.new(e[1]); p._own(set(p.bm.faces) - old, WHITE, 1)
    two_leaves(p, b, .75, CREAM, split=(.30,))
    for s in (-1, 1): p.box((.09, 3.1, .035), (s * (X - .045), -.15, T + .016), WHITE, 1, .006)  # Half a pilaster at each side
    p.box((2 * X, .05, .05), (0, 1.33, T + .025), WHITE, 1, .012)
def shutters(p, b):
    wall(p, rect(-W / 2, b, W / 2, .75)); frame(p, [(x * .62, y * .55) for x, y in STONE], W / 2, b, .75, closed=b > -1); h = .75 - b; m = (.75 + b) / 2
    if b > -1: shifted(p, 0, T, lambda: cornice(p, W + .24, b - .045, .20, .09))
    two_leaves(p, b, .75, CREAM, split=(-.25, .25))
    for s in (-1, 1):
        x = s * (W / 2 + .325); w = .44; z = T + .072
        for e in (-1, 1): p.box((.058, h + .02, .042), (x + e * (w / 2 - .029), m, z), GREEN, 4, .006)
        for y, q in ((b + .05, .11), (m, .08), (.71, .08)): p.box((w - .116, q, .038), (x, y, z), GREEN, 4, .006)
        if p.plain: p.box((w - .1, h, .02), (x, m, z - .012), GREEN, 4); continue
        for i in range(int((h - .2) / .0565)):
            y = b + .125 + i * .0565
            if abs(y - m) > .055 and y < .66: p.box((w - .11, .045, .008), (x, y, z), GREEN, 4, 0, Matrix.Rotation(.75, 4, "X"))
        for y in (b + .25, .5): p.box((.11, .026, .008), (s * (W / 2 + .13), y, T + .098), IRON, 0, 0); p.tube([(s * (W / 2 + .085), y - .035, T + .095), (s * (W / 2 + .085), y + .035, T + .095)], .011)
        p.tube([(x, b - .05, T + .02), (x, b - .04, T + .12), (x, b + .05, T + .125)], .007, sides=5)
def arched(p, b):
    n = 9 if p.plain else 23; arc = [bow(-1 + 2 * i / (n - 1), W / 2, .46) for i in range(n)]
    wall(p, [(-W / 2, b), (W / 2, b)] + arc[::-1])
    path = [(-W / 2, b, T)] + [(x, y, T) for x, y in arc] + [(W / 2, b, T)]
    p.sweep([(-x, y) for x, y in (simple(STONE) if p.plain else STONE)], path)
    if b > -1: shifted(p, 0, T, lambda: cornice(p, W + .30, b, .22, .13))
    old = set(p.bm.faces); p.bm.faces.new([p.bm.verts.new((x, y, .012)) for x, y in arc][::-1]); p._own(set(p.bm.faces) - old, hexa("3a4c56"), 0)
    p.box((W, .07, .06), (0, .75, .045), WOOD, 4, .008); two_leaves(p, b, .725, WOOD, 4, (-.02,))
    for s in (-1, 1):  # The arches of a row stand on one line, with a slim column between them
        p.box((X - W / 2 - .13, .075, .07), (s * (X + W / 2 + .13) / 2, .72, T + .03), WHITE, 1, .014)
        p.box((.10, 2.42, .05), (s * (X - .05), -.49, T + .02), WHITE, 1, .012); p.box((.13, .16, .075), (s * (X - .065), -1.62, T + .03), WHITE, 1, .012)
    if p.plain: return
    for i in range(-9, 10):  # Lattice in the arch
        for d in (-1, 1):
            pts = [(i * .13 + d * t * .05, .78 + t * .05) for t in range(10)]
            pts = [q for q in pts if abs(q[0]) < W / 2 - .01 and q[1] < bow(max(-1, min(1, q[0] / (W / 2))), W / 2, .46)[1] - .005]
            if len(pts) > 1: p.tube([(pts[0][0], pts[0][1], .035), (pts[-1][0], pts[-1][1], .035)], .010, WOOD, 0, 4)
def bars(p, y0, y1, hx):
    """An iron basket before a window."""
    z = T + .11
    for y in (y0 + .02, y1 - .14, y1): p.box((2 * hx + .06, .022, .016), (0, y, z), IRON, 0, .003)
    for x in (-hx - .02, hx + .02):
        for y in (y0 + .02, y1): p.box((.018, .018, .12), (x, y, T + .055), IRON, 0, 0)
    for i in range(11 if not p.plain else 5):
        x = -hx + .05 + i * (2 * hx - .10) / (10 if not p.plain else 4)
        if p.plain: p.box((.02, y1 - y0, .012), (x, (y0 + y1) / 2, z), IRON, 0); continue
        p.tube([(x, y0, z), (x, y0 + .12, z + .03), (x, y0 + .26, z + .065), (x, y0 + .40, z + .04), (x, y1 - .14, z), (x, y1, z)], .0075, sides=5)
        if i % 2: p.turned([(.0, -.012), (.014, 0), (.0, .014)], (x, y1 - .07, z), IRON, sides=6)
def grille(p, b):
    wall(p, rect(-W / 2, b, W / 2, .75)); red = hexa("9a6a54")
    if b > -1: shifted(p, 0, T, lambda: cornice(p, W + .28, b - .02, .24, .11))
    if p.plain: p.box((W + .36, .24, .03), (0, .88, T + .012), red, 1)
    else:  # Bricks on end over the opening, fanned out from the middle
        for i in range(21):
            u = (i - 10) / 10; p.box((.066, .24, .05), (u * (W / 2 + .13), .885, T + .012), tuple(c * (1 + .10 * math.sin(i * 2.7)) for c in red), 1, .006, Matrix.Rotation(-u * .22, 4, "Z"))
    two_leaves(p, b, .75, CREAM)
    if b > -1: bars(p, b + .02, b + .74, W / 2 + .02)
    p.box((2 * X, .09, .045), (0, 1.32, T + .02), WHITE, 1, .014)

# --- At the street
def plinth(p, x0, x1, high=.62):
    for a, b in ((-X, x0), (x1, X)) if x0 is not None else ((-X, X),):
        if b - a < .02: continue
        p.box((b - a, high, .06), ((a + b) / 2, LOW + high / 2, T + .03), hexa("a5a199"), 5, 0); p.box((b - a, .05, .085), ((a + b) / 2, LOW + high + .02, T + .04), hexa("b8b4ab"), 5, .012)
def lamp(p, x, y):
    p.box((.07, .12, .02), (x, y, T + .01), IRON, 0, .005); p.tube([(x, y, T), (x, y + .05, T + .10), (x, y + .02, T + .16)], .008); p.turned([(.0, -.16), (.045, -.15), (.055, -.02), (.02, .03), (.0, .04)], (x, y - .02, T + .16), hexa("e9e2cb"), sides=6 if p.plain else 10); p.turned([(.07, -.015), (.02, .045), (.0, .05)], (x, y - .02, T + .16), IRON, sides=6 if p.plain else 10)
def door(p, c, skin=4):
    """The entrance of a house, with its frame of stone, two leaves, a window above and a step."""
    hx, y0, y1 = .72, LOW + .10, .86; wall(p, rect(-hx, LOW, hx, y1)); plinth(p, -hx - .16, hx + .16)
    for s in (-1, 1):  # Flat columns
        x = s * (hx + .09); p.box((.18, y1 - LOW, .09), (x, (y1 + LOW) / 2, T + .045), WHITE, 1, .01); p.box((.24, .24, .13), (x, LOW + .12, T + .06), WHITE, 1, .014); p.box((.23, .07, .13), (x, y1 - .035, T + .06), WHITE, 1, .014)
        if not p.plain: [p.box((.012, 1.9, .012), (x + k * .035, -.42, T + .09), hexa("a8a49a"), 1, 0) for k in (-1, 0, 1)]
    p.box((2 * hx + .36, .20, .10), (0, y1 + .10, T + .05), WHITE, 1, .01); shifted(p, 0, T, lambda: cornice(p, 2 * hx + .44, y1 + .30, .30, .13))
    p.box((2 * hx + .30, .10, .50), (0, LOW + .05, T + .16), hexa("b8b4ab"), 5, .012)
    p.box((2 * hx, .06, .10), (0, .40, .06), c, skin, .008)
    old = set(p.bm.faces); p.bm.faces.new([p.bm.verts.new((x, y, .03)) for x, y in rect(-hx, .4, hx, y1)]); p._own(set(p.bm.faces) - old, hexa("33444e"), 0)
    sash(p, -hx, hx, .42, y1, .05, c, skin=skin); [p.box((.022, .4, .03), (x, .64, .05), c, skin, 0) for x in (-.36, 0, .36)]
    for s in (-1, 1):
        p.box((hx - .012, .38 - y0, .05), (s * hx / 2, (.38 + y0) / 2, .045), c, skin, .006)
        if p.plain: continue
        for y, h in ((y0 + .36, .52), (y0 + .84, .28), (y0 + 1.42, .72)): panel(p, s * hx / 2, y, hx - .20, h, c, skin, .07, .010); p.box((hx - .34, h - .14, .012), (s * hx / 2, y, .075), c, skin, .005)
        p.tube([(s * .07, y0 + .92, .07), (s * .07, y0 + .92, .12), (s * .07, y0 + 1.16, .12), (s * .07, y0 + 1.16, .07)], .010, BRASS); p.turned([(.0, 0), (.022, 0), (.02, .008), (.0, .01)], (s * .07, y0 + .84, .07), BRASS, sides=10, turn=Matrix.Rotation(math.pi / 2, 4, "X"))
    if not p.plain:
        p.box((.03, .38 - y0, .02), (0, (.38 + y0) / 2, .076), c, skin, .006); p.box((.44, .035, .012), (0, y0 + .66, .085), BRASS, 0, .004)
        p.box((.13, .24, .03), (hx + .33, -.45, T + .015), STEEL, 0, .006); [p.box((.03, .014, .008), (hx + .33 + k, -.50 + i * .035, T + .032), hexa("e8e6dc"), 0, 0) for i in range(5) for k in (-.028, .028)]; p.box((.09, .05, .004), (hx + .33, -.375, T + .031), DARK, 0, 0)
        p.box((.20, .14, .012), (hx + .33, .02, T + .008), hexa("27508c"), 0, .004); p.box((.17, .11, .014), (hx + .33, .02, T + .009), hexa("eeeae0"), 0, .003)
        for x, w in ((-.03, .02), (.02, .05)): p.box((w, .07, .016), (hx + .33 + x, .02, T + .009), hexa("27508c"), 0, 0)
    for s in (-1, 1): lamp(p, s * (hx + .33), .52)
def shutter(p):
    hx, y1 = 1.08, .72; wall(p, rect(-hx, LOW, hx, y1)); plinth(p, -hx - .05, hx + .05); grey = hexa("aeb1b0")
    n = 7 if p.plain else 27; old = set(p.bm.faces); rows = []
    for i in range(n + 1):
        y = LOW + .10 + (y1 - .24 - LOW - .10) * i / n
        rows.append([p.bm.verts.new((s * (hx - .03), y, .05)) for s in (-1, 1)])
        if i < n and not p.plain:
            for f, z in ((.18, .064), (.5, .072), (.82, .064)): rows.append([p.bm.verts.new((s * (hx - .03), y + (y1 - .24 - LOW - .10) / n * f, z)) for s in (-1, 1)])
    for a, b in zip(rows, rows[1:]): p.bm.faces.new((a[0], a[1], b[1], b[0]))
    p._own(set(p.bm.faces) - old, grey, 7)
    p.box((2 * hx - .04, .09, .045), (0, LOW + .055, .065), hexa("6d7273"), 0, .008); p.box((2 * hx, .25, .20), (0, y1 - .125, .11), hexa("8c908f"), 7, .02)
    for s in (-1, 1): p.box((.055, y1 - LOW, .10), (s * (hx - .027), (y1 + LOW) / 2, .06), hexa("7d8283"), 0, .008)
    p.box((.12, .05, .05), (0, LOW + .055, .10), hexa("3a3f42"), 0, .008); p.box((2 * hx + .20, .12, .05), (0, y1 + .06, T + .025), WHITE, 1, .012)
    p.box((2 * X, .50, .05), (0, 1.07, T + .025), hexa("d8d4c8"), 1, .008)
    if not p.plain: panel(p, 0, 1.07, 2 * X - .12, .40, hexa("d8d4c8"), 1, T + .05, .012); [p.box((.02, .02, .03), (x, y, T + .06), STEEL, 0, 0) for x in (-1.1, 1.1) for y in (.93, 1.21)]
def shop(p, cloth):
    """A shop window with a sign board, and a blind over it."""
    hx, y0, y1 = 1.14, -1.12, .74; wall(p, rect(-hx, y0, hx, y1)); col = hexa(cloth)
    p.box((2 * X, .52, .05), (0, LOW + .29, T + .02), tuple(c * .8 for c in col), 4, .008); p.box((2 * X, .06, .11), (0, y0 - .02, T + .03), tuple(c * .9 for c in col), 4, .012)
    if not p.plain: [panel(p, x, LOW + .30, .74, .34, tuple(c * .85 for c in col), 4, T + .045, .008) for x in (-.86, 0, .86)]
    for x0, x1 in ((-hx, 0), (0, hx)): sash(p, x0, x1, y0, y1, .05, ALU, .045)
    p.box((2 * hx, .035, .05), (0, .36, .05), ALU, 0, .005)
    # The board for the name, with lamps over it
    p.box((2 * X, .46, .07), (0, 1.07, T + .035), col, 0, .01); p.box((2 * X, .05, .13), (0, 1.325, T + .05), tuple(c * .8 for c in col), 0, .012); p.box((2 * X, .035, .10), (0, .835, T + .05), tuple(c * .8 for c in col), 0, .01)
    for x in (-.65, .65):
        if p.plain: break
        p.tube([(x, 1.33, T + .10), (x, 1.40, T + .22), (x, 1.35, T + .32)], .009); p.turned([(.0, .05), (.03, .045), (.065, -.02), (.055, -.02), (.0, .02)], (x, 1.31, T + .33), IRON, sides=12)
    # The blind: stripes, a slope, and an edge that hangs in waves
    free = p.bm.verts.layers.int.new("free")  # The hanging edge swings in the wind, see surface.gdshader.
    n = 8; c1 = col; c2 = hexa("e9e4d6")
    for i in range(n):
        xa, xb = -hx - .04 + (2 * hx + .08) * i / n, -hx - .04 + (2 * hx + .08) * (i + 1) / n; f0 = set(p.bm.faces); k = 1 if p.plain else 4
        for a, b in (((.80, T + .06), (.42, T + .88)),): p.bm.faces.new([p.bm.verts.new(q) for q in ((xa, a[0], a[1]), (xb, a[0], a[1]), (xb, b[0], b[1]), (xa, b[0], b[1]))])
        for j in range(k):
            u, v = j / k, (j + 1) / k; low = lambda t: .42 - .13 - (.045 * math.sin(math.pi * t) if not p.plain else .03)
            p.bm.faces.new([p.bm.verts.new(q) for q in ((xa + (xb - xa) * u, .42, T + .88), (xa + (xb - xa) * v, .42, T + .88), (xa + (xb - xa) * v, low(v), T + .885), (xa + (xb - xa) * u, low(u), T + .885))])
        p._own(set(p.bm.faces) - f0, c1 if i % 2 else c2, 8)
        for q in p.bm.verts:
            if q.co.z > T + .8825 and not q.link_faces[0][p.skin] != 8: q[free] = 1
    for s in (-1, 1): p.tube([(s * (hx + .03), .30, T), (s * (hx + .03), .43, T + .86)], .010, STEEL)
    p.tube([(-hx - .04, .415, T + .875), (hx + .04, .415, T + .875)], .013, STEEL)
def low_window(p):
    b = -.62; wall(p, rect(-.55, b, .55, .62)); plinth(p, None, None, .72); frame(p, [(x * .8, y * .7) for x, y in STONE], .55, b, .62); shifted(p, 0, T, lambda: cornice(p, 1.38, b - .01, .20, .10))
    for s in (-1, 1): sash(p, min(0, s * .54), max(0, s * .54), b + .01, .61, .045, CREAM)
    bars(p, b + .03, .58, .52)
def blank(p):
    wall(p, None); plinth(p, None, None)

# --- Towers of glass and of panels
def glass(p):
    """One field of a curtain wall: a tall pane, a dark panel before the floor, and posts of metal."""
    y0, y1 = -1.08, 1.24; met = hexa("8a9196")
    p.box((2 * X, y0 - LOW, .05), (0, (y0 + LOW) / 2, .07), hexa("34434d"), 7, .004); p.box((2 * X, TOP - y1, .05), (0, (TOP + y1) / 2, .07), hexa("34434d"), 7, .004)
    for y in (y0, y1): p.box((2 * X, .06, .15), (0, y, .10), met, 7, .008)
    p.box((2 * X, .035, .09), (0, .62, .07), met, 7, .006); p.box((.05, y1 - y0, .11), (0, (y0 + y1) / 2, .08), met, 7, .006)
    for s in (-1, 1): p.box((.035, TOP - LOW, .24), (s * (X - .018), (TOP + LOW) / 2, .14), met, 7, .006)
    if not p.plain:
        for s in (-1, 1): p.box((.012, TOP - LOW, .03), (s * (X - .018), (TOP + LOW) / 2, .27), hexa("c3c8ca"), 7, .003)
        p.box((2 * X, .016, .02), (0, (y0 + LOW) / 2, .10), met, 7, 0)
def office(p):
    """A band of windows between bands of concrete, with a sun shade."""
    y0, y1 = -.86, .92; wall(p, rect(-X + .10, y0, X - .10, y1)); grey = hexa("5b6368")
    for x0, x1 in ((-X + .10, -.40), (-.40, .40), (.40, X - .10)): sash(p, x0, x1, y0, y1, .05, grey, .05)
    p.box((2 * X, .05, .16), (0, y0 - .03, T + .02), WHITE, 1, .012); p.box((2 * X, .05, .55), (0, y1 + .14, T + .24), WHITE, 1, .012)
    if not p.plain:
        for i in range(5): p.box((2 * X - .04, .012, .06), (0, y1 + .10, T + .08 + i * .095), hexa("b9bdbe"), 7, 0, Matrix.Rotation(.7, 4, "X"))
        groove(p, y0 - .42); groove(p, y1 + .30)
        for s in (-1, 1): p.box((.012, 3.1, .004), (s * (X - .006), -.15, T + .001), hexa("8d8a84"), 0, 0)

# --- The front of a shop you can walk into. These lie on the wall: z = 0 is its face, y = 0 the ground.
def pilaster(p, x, w, top):
    p.box((w, top - .30, .06), (x, .15 + top / 2 - .15, .03), WHITE, 4, .006); p.box((w + .04, .30, .09), (x, .15, .045), WHITE, 4, .01)
    p.box((w + .05, .05, .10), (x, top - .10, .05), WHITE, 4, .01); p.box((w + .02, .06, .08), (x, top - .03, .04), WHITE, 4, .008)
    if not p.plain:
        for k in (-1, 0, 1): p.box((w * .13, top - .80, .012), (x + k * w * .27, .10 + top / 2, .064), WHITE, 4, .005)
def front_window(p):
    """Round a shop window of 2.2 m, from .8 to 2.4 m high."""
    y0, y1, hx = .80, 2.40, 1.10
    p.box((2 * hx, y0, .035), (0, y0 / 2, .018), WHITE, 4, .004)
    if not p.plain:
        for x in (-.72, 0, .72): panel(p, x, .45, .64, .50, WHITE, 4, .035, .012)
        p.box((2 * hx, .12, .06), (0, .06, .03), WHITE, 4, .008)
    p.box((2 * hx + .10, .055, .17), (0, y0 + .01, .055), WHITE, 4, .012)
    p.box((2 * hx, .07, .07), (0, y1 - .02, .02), WHITE, 4, .01)
    for x in (-hx + .03, hx - .03): p.box((.06, y1 - y0, .20), (x, (y0 + y1) / 2, -.04), WHITE, 4, .008)
    for x in (-hx / 3, hx / 3): p.box((.035, y1 - y0, .06), (x, (y0 + y1) / 2, -.11), WHITE, 4, .006)
    p.box((2 * hx, .035, .055), (0, 2.02, -.11), WHITE, 4, .006)
    for s in (-1, 1): pilaster(p, s * (hx + .075), .15, 2.62)
def front_door(p):
    """Round an open doorway of 2.2 x 2.4 m."""
    for s in (-1, 1):
        pilaster(p, s * 1.20, .20, 2.62); p.box((.05, 2.4, .25), (s * 1.085, 1.2, -.08), WHITE, 4, .006)
        if p.plain: continue
        p.box((.05, .13, .06), (s * 1.20, 1.98, .09), IRON, 0, .01); p.turned([(0, -.09), (.05, -.08), (.055, .07), (.03, .10), (0, .10)], (s * 1.20, 2.02, .16), hexa("f6e6c0"), sides=12)
    p.box((2.2, .06, .25), (0, 2.38, -.08), WHITE, 4, .008); p.box((2.24, .03, .34), (0, .045, -.03), hexa("8b8d8c"), 2, .006)
def fascia(p):
    """The long board above a shop front, 1 m wide here and stretched to fit."""
    prof = [(0, 0), (0, .075), (.03, .085), (.055, .05), (.09, .05), (.60, .05), (.64, .075), (.68, .13), (.72, .15), (.75, .15), (.75, 0)]
    p.sweep(simple(prof) if p.plain else [(-x, y) for x, y in prof], [(-.5, 2.62, 0), (.5, 2.62, 0)], WHITE, 4)

# --- On the roofs. The middle stands on the roof at y = 0.
def roof_hut(p):
    """The hut over the stairs, with a steel door and a lamp."""
    p.box((2.1, 2.3, 2.1), (0, 1.15, 0), WHITE, 15, .01); p.box((2.5, .14, 2.5), (0, 2.36, 0), WHITE, 1, .02); p.box((2.3, .05, 2.3), (0, 2.45, 0), hexa("77736b"), 2, .01)
    p.box((1.06, 1.98, .06), (0, 1.03, 1.05), hexa("4a5359"), 7, .008); p.box((.90, 1.86, .05), (0, 1.0, 1.075), hexa("6d7f88"), 7, .008); p.box((1.2, .12, .4), (0, .06, 1.25), hexa("a5a198"), 1, .015)
    if p.plain: return
    for y in (.52, 1.42): panel(p, 0, y, .66, .70, hexa("6d7f88"), 7, 1.10, .008)
    p.tube([(.34, 1.0, 1.10), (.34, 1.0, 1.15), (.22, 1.0, 1.15)], .012, STEEL, 7); p.box((.16, .11, .09), (0, 2.16, 1.10), IRON, 0, .02); p.box((.13, .07, .06), (0, 2.13, 1.14), hexa("f6e6c0"), 0, .02)
    for s in (-1, 1):
        for y in (.95, 1.10, 1.25, 1.40): p.box((.03, .02, .62), (s * 1.06, y, 0), hexa("5a6166"), 7, .004, Matrix.Rotation(-s * .5, 4, "Z"))
        p.box((.03, .60, .70), (s * 1.045, 1.18, 0), hexa("2c3134"), 0, .004)
    p.tube([(1.0, 2.4, -.9), (1.12, 2.3, -.9), (1.12, .1, -.9)], .035, hexa("8d8f8d"), 7, 8)
def roof_tank(p):
    """A water tank of plastic on a steel stand."""
    c = hexa("2f3437"); ring = [(.70, .55), (.755, .60)]
    for k in range(5): ring += [(.755, .66 + k * .20), (.725, .69 + k * .20), (.725, .74 + k * .20), (.755, .77 + k * .20)]
    ring += [(.755, 1.66), (.70, 1.78), (.45, 1.92), (.30, 1.96), (.30, 2.03), (.27, 2.06)]
    p.turned([(.755, .55), (.755, 1.66), (.30, 2.0)] if p.plain else ring, (0, 0, 0), c, 0, 12 if p.plain else 28)
    st = hexa("6b7175")
    for x in (-.52, .52):
        p.box((.07, .07, 1.5), (x, .50, 0), st, 7, .006)
        for z in (-.52, .52):
            p.box((.06, .50, .06), (x, .25, z), st, 7, .006); p.box((.16, .02, .16), (x, .01, z), st, 7, .004)
    if p.plain: return
    for z in (-.52, 0, .52): p.box((1.4, .05, .07), (0, .525, z), st, 7, .006)
    for s in (-1, 1): p.tube([(s * .52, .05, .52), (-s * .52, .46, .52)], .012, st, 7)
    p.tube([(.70, .66, 0), (.92, .66, 0), (.92, .04, 0), (1.5, .04, 0)], .025, hexa("b9bcbd"), 7, 8); p.turned([(0, 0), (.045, 0), (.045, .05), (0, .05)], (.86, .66, 0), hexa("a83a30"), 0, 10)
    p.tube([(-.72, 1.6, .1), (-.84, 1.62, .1), (-.84, .04, .1)], .018, hexa("b9bcbd"), 7, 8)
def roof_solar(p):
    """Two panels on a frame that lean to the sun, with a small tank for hot water."""
    fr, tilt = hexa("aeb4b7"), Matrix.Rotation(.55, 4, "X")
    for s in (-1, 1):
        at = Vector((s * .54, .62, .1)); p.box((1.02, .05, 1.72), at, fr, 7, .006, tilt); up = tilt @ Vector((0, 1, 0))
        p.box((.95, .012, 1.64), at + up * .024, hexa("16253f"), 0, .003, tilt)
        if not p.plain:
            for i in range(1, 6): p.box((.006, .004, 1.64), at + up * .031 + Vector((-.475 + i * .158, 0, 0)), hexa("7c8da3"), 7, 0, tilt)
            for i in range(1, 10): p.box((.95, .004, .005), at + up * .031 + tilt @ Vector((0, 0, -.82 + i * .164)), hexa("7c8da3"), 7, 0, tilt)
    for x in (-1.0, 0, 1.0):
        p.box((.04, 1.02, .04), (x, .51, -.62), fr, 7, .004); p.box((.04, .20, .04), (x, .10, .80), fr, 7, .004); p.box((.04, .04, 1.5), (x, .03, .08), fr, 7, .004)
    flat = Matrix.Rotation(math.pi / 2, 4, "Z"); p.turned([(.0, -.85), (.17, -.84), (.21, -.80), (.21, .80), (.17, .84), (0, .85)], (0, 1.24, -.62), hexa("d9dcdc"), 7, 10 if p.plain else 20, flat)
    if not p.plain: p.tube([(.7, 1.05, -.62), (.7, .9, -.45), (.7, .82, -.36)], .016, hexa("b87b4a"), 7)
def roof_dish(p):
    turn = Matrix.Rotation(1.0, 4, "X") @ Matrix.Rotation(.3, 4, "Z"); at = Vector((0, .95, 0)); n = 10 if p.plain else 26
    p.turned([(.06, -.03), (.25, .015), (.40, .09), (.50, .17), (.51, .18), (.49, .185), (.38, .115), (.24, .04), (.05, 0)], at, hexa("d6d8d6"), 7, n, turn)
    p.tube([(0, 0, 0), (0, .80, -.02), at], .03, hexa("8d9396"), 7, 8)
    if p.plain: return
    p.box((.34, .03, .34), (0, .015, 0), hexa("8d9396"), 7, .006); tip = at + turn @ Vector((0, .52, 0))
    for k in range(3): a = math.tau * k / 3; p.tube([at + turn @ Vector((math.cos(a) * .46, .15, math.sin(a) * .46)), tip], .008, hexa("8d9396"), 7)
    p.turned([(0, -.06), (.03, -.06), (.045, .04), (.03, .08), (0, .08)], tip, hexa("3a3f42"), 0, 10, turn)
def roof_vents(p):
    """Two pipes with caps, and a wind-driven fan."""
    m = hexa("9aa0a2")
    for x, h in ((-.45, .75), (-.05, 1.0)):
        p.turned([(.0, 0), (.15, 0), (.15, .04), (.09, .07), (.09, h), (0, h)], (x, 0, 0), m, 7, 8 if p.plain else 16); p.turned([(0, h + .06), (.19, h + .04), (.18, h + .07), (.05, h + .16), (0, h + .17)], (x, 0, 0), m, 7, 8 if p.plain else 16)
        if not p.plain: [p.tube([(x + math.cos(a) * .10, h - .06, math.sin(a) * .10), (x + math.cos(a) * .13, h + .07, math.sin(a) * .13)], .008, m, 7) for a in (0, 2.1, 4.2)]
    p.turned([(0, 0), (.26, 0), (.26, .05), (.17, .12), (.17, .42), (0, .42)], (.6, 0, 0), m, 7, 8 if p.plain else 18)
    if p.plain: p.turned([(0, .42), (.2, .46), (.27, .60), (.2, .74), (0, .78)], (.6, 0, 0), m, 7, 8); return
    for k in range(18):
        a = math.tau * k / 18; q = [(math.cos(a + t * .5) * r + .6, .43 + .33 * t, math.sin(a + t * .5) * r) for t, r in ((0, .19), (.25, .255), (.5, .275), (.75, .255), (1, .16))]; p.tube(q, .018, m, 7, 4)
    p.turned([(0, .75), (.17, .75), (.12, .80), (0, .82)], (.6, 0, 0), m, 7, 16)
def roof_aerial(p):
    m = hexa("9aa0a2"); p.tube([(0, 0, 0), (0, 3.1, 0)], .025, m, 7, 6); p.tube([(0, 2.85, -.40), (0, 2.85, .75)], .013, m, 7, 4)
    for i in range(7 if not p.plain else 4): z = -.32 + i * (.16 if not p.plain else .32); l = .42 - i * .03; p.tube([(-l, 2.86, z), (l, 2.86, z)], .008, m, 7, 4)
    if p.plain: return
    p.box((.24, .02, .24), (0, .01, 0), m, 7, .004)
    for k in range(3): a = math.tau * k / 3; p.tube([(0, 2.2, 0), (math.cos(a) * 1.0, .02, math.sin(a) * 1.0)], .004, hexa("5a6063"), 0, 3)
def roof_cooler(p):
    """A cooling machine for a whole house: two fans in a case."""
    c, d = hexa("d4d6d2"), hexa("2c3134"); p.box((1.7, .95, .8), (0, .62, 0), c, 7, .02)
    for x in (-.7, .7): p.box((.10, .14, .7), (x, .07, 0), hexa("6b7175"), 7, .006)
    for x in (-.42, .42):
        p.turned([(0, 1.09), (.36, 1.09), (.37, 1.13), (.33, 1.135), (.32, 1.10), (0, 1.10)], (x, 0, 0), d, 0, 10 if p.plain else 24)
        if p.plain: continue
        for r in (.10, .18, .26, .33): p.tube([(x + math.cos(math.tau * k / 20) * r, 1.14, math.sin(math.tau * k / 20) * r) for k in range(21)], .006, hexa("8d9396"), 7, 4)
        for k in range(4): a = math.pi * k / 4; p.tube([(x - math.cos(a) * .35, 1.145, -math.sin(a) * .35), (x + math.cos(a) * .35, 1.145, math.sin(a) * .35)], .007, hexa("8d9396"), 7, 4)
    if p.plain: return
    for i in range(14): p.box((1.5, .018, .03), (0, .26 + i * .055, .41), hexa("9fa5a5"), 7, 0, Matrix.Rotation(.6, 4, "X"))
    p.box((1.54, .80, .01), (0, .62, .402), d, 0, 0); p.tube([(.86, .4, -.2), (1.05, .4, -.2), (1.05, .05, -.2), (1.6, .05, -.2)], .035, hexa("3a3f42"), 0, 8)

LOW_WINDOW, DOOR = -.75, -1.46
BAYS = {}
for name, f in (("modern", modern), ("classic", classic), ("shutters", shutters), ("arched", arched), ("grille", grille)):
    BAYS[name] = lambda p, f=f: f(p, LOW_WINDOW); BAYS[name + "_door"] = lambda p, f=f: f(p, DOOR)
BAYS.update({"entry_wood": lambda p: door(p, hexa("7a4f33")), "entry_green": lambda p: door(p, hexa("3d6355")), "shutter": shutter, "shop_green": lambda p: shop(p, "2f6b52"), "shop_red": lambda p: shop(p, "9c3b32"), "shop_blue": lambda p: shop(p, "2f587f"),
    "low_window": low_window, "blank": blank, "glass": glass, "office": office,
    "front_window": front_window, "front_door": front_door, "fascia": fascia})
ROOF = {"roof_hut": roof_hut, "roof_tank": roof_tank, "roof_solar": roof_solar, "roof_dish": roof_dish, "roof_vents": roof_vents, "roof_aerial": roof_aerial, "roof_cooler": roof_cooler}
BAYS.update(ROOF)

def main(out, blend):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    P.MAT = bpy.data.materials.new("piece"); P.MAT.use_nodes = True
    nt = P.MAT.node_tree; vc = nt.nodes.new("ShaderNodeVertexColor"); vc.layer_name = "Color"; gamma = nt.nodes.new("ShaderNodeGamma"); gamma.inputs[1].default_value = 2.2
    pr = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"); pr.inputs["Roughness"].default_value = .7
    nt.links.new(vc.outputs[0], gamma.inputs[0]); nt.links.new(gamma.outputs[0], pr.inputs["Base Color"]); info = {}
    for i, (name, f) in enumerate(BAYS.items()):
        for plain in (False, True):
            p = Piece(name + ("_far" if plain else "_near"), plain); f(p); ob, info[p.name] = p.finish(name not in ROOF); ob["row"] = i
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_yup=True, export_apply=True, export_vertex_color="ACTIVE", export_materials="EXPORT", export_texcoords=False, export_extras=False)
    for ob in bpy.data.objects: ob.location = (ob["row"] * 3.2, 0 if ob.name.endswith("near") else 5, 1.7)
    bpy.ops.wm.save_as_mainfile(filepath=blend, compress=True)
    return info
if __name__ == "__main__" and "--" in sys.argv:
    a = sys.argv[sys.argv.index("--") + 1:]; print(main(a[0], a[1]))
