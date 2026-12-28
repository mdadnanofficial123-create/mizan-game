"""What lives and hangs outside: the ducks of the pond, crumbs of bread, and washing on a line. Own work.

blender -b --factory-startup -P tools/blender/outdoors.py -- <outdoors.glb> <outdoors.json> <file.blend>

As things.py, whose Part it uses. A duck looks to +Z and has the surface of the water at y = 0; its head is a part of its own that turns
about NECK (scripts/world/duck.gd). Washing hangs from y = 0 downwards, one line for all of it; the pegs are a part of their own."""
import math, os, random, sys
from mathutils import Vector
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import things
from things import Part, OWN, WHITE, PINE, tau, hexa
rnd = random.Random(31)
pi, sin, cos = math.pi, math.sin, math.cos
ALL = []

def item(*kinds):
    def take(f):
        name = f.__name__
        def make(): things.kinds[name] = list(kinds); f(name)
        make.__name__ = name; ALL.append(make); return f
    return take

def loft(p, rows, c, skin=0, sides=20, along="z", ripple=None):
    """A skin over ovals that stand one behind the other: rows of (place on the axis, middle, half width, half height). `middle` is (x, the other)."""
    old = set(p.bm.faces); rings = []
    for w, (mx, my), a, b in rows:
        ring = []
        for k in range(sides):
            t = tau * k / sides; x, o = mx + cos(t) * a, my + sin(t) * b
            q = Vector((x, o, w)) if along == "z" else Vector((x, w, o))
            if ripple: q += Vector(ripple(q))
            ring.append(p.bm.verts.new(q))
        rings.append(ring)
    for r, s in zip(rings, rings[1:]):
        for j in range(sides): p.bm.faces.new((r[j], r[(j + 1) % sides], s[(j + 1) % sides], s[j]))
    p.bm.faces.new(rings[0][::-1]); p.bm.faces.new(rings[-1]); p._own(set(p.bm.faces) - old, c, skin)

def fine(rows):
    """A soft curve through rows of numbers: one more row between each two."""
    out = []
    for i in range(len(rows) - 1):
        a, b, c, d = rows[max(i - 1, 0)], rows[i], rows[i + 1], rows[min(i + 2, len(rows) - 1)]
        out += [b, tuple(max(min(q, r), min(max(q, r) * 1.05 + .002, (9 * (q + r) - p - s) / 16)) for p, q, r, s in zip(a, b, c, d))]
    return out + [rows[-1]]
BODY = [(-.262, .100, .003, .002), (-.245, .095, .020, .005), (-.215, .083, .036, .012), (-.17, .062, .058, .028), (-.11, .038, .080, .052), (-.04, .022, .093, .068), (.03, .018, .095, .073),
    (.09, .024, .084, .072), (.135, .036, .064, .060), (.165, .046, .042, .043), (.185, .051, .020, .022), (.192, .052, .003, .003)]
def bird(name, body, wing, head, ring, bill, mirror):
    p = Part(name, "body", "cloth"); loft(p, [(z, (0, y), a, b) for z, y, a, b in fine(BODY)], *body, 24)
    for s in (-1, 1):  # Wings that lie folded: a shield, and long feathers over the tail.
        loft(p, [(z, (s * x, y), a, b) for z, x, y, a, b in ((.105, .070, .040, .002, .003), (.085, .076, .044, .012, .020), (.03, .083, .048, .016, .034), (-.04, .080, .055, .017, .036), (-.10, .066, .066, .015, .028), (-.15, .048, .078, .011, .017), (-.19, .034, .087, .006, .008), (-.205, .030, .090, .001, .002))], *wing, 14)
        for k in range(4):  # Rows of small feathers on the shield, each a little over the next.
            for i in range(5):
                z = .058 - k * .040 - (i % 2) * .012; y = .070 - i * .0105 + k * .004; out = .0165 * math.sqrt(max(.05, 1 - ((y - .050 - k * .004) / .036) ** 2))
                loft(p, [(z + .020, (s * (.082 - k * .003 + out - .004), y), .002, .004), (z, (s * (.0825 - k * .003 + out - .0015), y), .0032, .0085), (z - .018, (s * (.082 - k * .003 + out + .0002), y), .0030, .0075), (z - .027, (s * (.081 - k * .003 + out), y), .0006, .0010)], tuple(x * (1.16 if (i + k) % 2 else .92) for x in wing[0]), wing[1], 8)
        loft(p, [(z, (s * x, y), a, b) for z, x, y, a, b in ((-.088, .0830, .046, .001, .002), (-.095, .0825, .046, .003, .011), (-.118, .0755, .050, .003, .010), (-.126, .0715, .052, .001, .002))], *mirror, 8)  # The blue mirror of the wing.
        for i in range(5):
            y = .092 - i * .0105; z = -.118 + i * .012
            loft(p, [(z + .055, (s * (.050 + i * .0065), y - .012), .003, .003), (z, (s * (.052 + i * .0065), y - .004), .0065, .0045), (z - .055, (s * (.037 + i * .0065), y + .006), .0060, .0035), (z - .085, (s * (.028 + i * .0065), y + .011), .0008, .0008)], tuple(x * (.80 + .05 * i) for x in wing[0]), wing[1], 8)
    p.done()
    h = Part(name, "head", "cloth")
    path = [(0, .035, .118), (0, .075, .143), (0, .112, .154), (0, .148, .157), (0, .178, .160), (0, .200, .170), (0, .209, .188), (0, .204, .207), (0, .196, .220), (0, .191, .227)]
    full = fine([(*q, r) for q, r in zip(path, [.046, .038, .031, .0275, .0305, .0350, .0355, .0290, .0180, .0080])])
    h.bar([q[:3] for q in full], [q[3] for q in full], *head, 18)
    if ring: h.lathe([(.026, -.005), (.0325, -.004), (.0335, 0), (.0325, .004), (.026, .005)], WHITE, 0, 18, (0, .120, .155))
    h.done()
    b = Part(name, "bill", "plastic")
    loft(b, [(.205, (0, .194), .014, .015), (.224, (0, .191), .0145, .0125), (.242, (0, .187), .0135, .0078), (.262, (0, .184), .0160, .0050), (.276, (0, .184), .0140, .0036), (.283, (0, .184), .0040, .0014)], bill, 0, 12)
    for s in (-1, 1): b.lathe([(.0004, -.005), (.0036, -.0035), (.005, 0), (.0036, .0035), (.0004, .005)], hexa("15120f"), 0, 10, (s * .0305, .209, .197))
    b.done()

@item("f1eee6", "8a6f52")
def duck(n): bird(n, (WHITE, OWN), ((.80, .78, .76), OWN), ((.93, .92, .90), OWN), False, hexa("e08a2e"), ((.86, .85, .84), OWN))
@item("b7b0a4")
def drake(n): bird(n, (WHITE, OWN), (hexa("6f665b"), 0), (hexa("1f5a3c"), 0), True, hexa("c9a93a"), (hexa("2f5fa0"), 0))

@item("e6c993", "d9ab6a")
def crumb(n):
    p = Part(n, "crumb", "bread"); k = [rnd.uniform(.72, 1.2) for _ in range(9)]
    p.lathe([(.0004, -.009), (.009, -.007), (.0135, -.001), (.011, .006), (.0004, .009)], WHITE, OWN, 9, shape=lambda t, y: k[int(round(t / tau * 9)) % 9] * (1 + .18 * sin(3 * t + y * 300))); p.done()

# --- Washing ---------------------------------------------------------------------------------------------------------------------------
def folds(deep, a, b): return lambda q: (0, -.018 * (1 - min(1, abs(q.x) / .22) ** 2) * max(0, 1 + q.y / .3), deep * min(1, -q.y / .25 + .15) * (sin(q.x * a + b) + .5 * sin(q.x * a * 2.3 + q.y * 5 + b)))
def pegs(name, at):
    p = Part(name, "pegs", "wood")
    for x in at:
        for z in (-.0045, .0045): p.box((.009, .062, .005), (x, .006, z + math.copysign(.0035, z)), PINE, 0, .0012, None, 1)
    p.done()
def down(a, b, n): return [a + (b - a) * i / (n - 1) for i in range(n)]

@item("f1eee6", "5b8fb0", "c2706a", "7f9a72")
def wash_shirt(n):
    """Hangs by its hem, as one hangs shirts: shoulders and sleeves below."""
    p = Part(n, "cloth", "cloth", .0006); f = folds(.014, 17, .4)
    loft(p, [(y, (0, 0), .255 - .02 * sin(pi * min(1, -y / .55)), .007 + .010 * min(1, -y / .2)) for y in down(0, -.52, 12)] + [(-.57, (0, 0), .235, .016), (-.61, (0, 0), .165, .014), (-.63, (0, 0), .085, .010)], WHITE, OWN, 36, "y", f)
    for s in (-1, 1): loft(p, [(y, (s * (.205 + .030 * sin(pi * k / 9)), .004 * s), .052 + .012 * (k < 3), .012 + .004 * sin(k)) for k, y in enumerate(down(-.46, -.90 if s > 0 else -.87, 10))], WHITE, OWN, 14, "y", f)
    p.done(); pegs(n, (-.215, .215))

@item("5b8fb0", "e9dcc6", "c2706a")
def wash_towel(n):
    """Folded over the line, the back half shorter."""
    p = Part(n, "cloth", "cloth", .0015)
    for z, long, b in ((.010, .72, .2), (-.010, .60, 1.3)): loft(p, [(y, (0, z * min(1, .2 - y / .06)), .275, .0035) for y in down(.004, -long, 16)], WHITE, OWN, 40, "y", folds(.013, 15, b))
    p.done(); pegs(n, (-.23, .23))

@item("3d4f66", "6b5a45", "4b5157")
def wash_trousers(n):
    p = Part(n, "cloth", "cloth", .0008); f = folds(.010, 21, 2.0)
    loft(p, [(y, (0, 0), .205 + .025 * min(1, -y / .2), .010 + .012 * min(1, -y / .15)) for y in down(0, -.25, 7)], WHITE, OWN, 32, "y", f)
    for s in (-1, 1): loft(p, [(y, (s * (.112 + .012 * k / 11), .006 * s), .112 - .030 * k / 11, .021 - .005 * k / 11) for k, y in enumerate(down(-.20, -.86, 12))], WHITE, OWN, 22, "y", f)
    p.done(); pegs(n, (-.17, .17))

if __name__ == "__main__" and "--" in sys.argv: things.run(ALL)
