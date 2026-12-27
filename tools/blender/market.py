"""A market stall and what stands on it: a frame and boards of wood, a roof and a front of thick cloth, slatted trays, fruit. Own work.

blender -b --factory-startup -P tools/blender/market.py -- <market.glb> <market.json> <file.blend>

As things.py, whose Part it uses: every part is one material and one object, so that boards split and cloth falls when a car comes.
The origin is on the ground under the middle, the customers stand at +Z."""
import math, os, random, sys
from mathutils import Vector, Matrix
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import things
from things import Part, BARE, WOOD, ACROSS, CLOTH, OWN, PINE, OAK, STEEL, WHITE, hexa, tau
rnd = random.Random(5)
OLD, CREAM = hexa("8a6748"), hexa("f1eee6")
def shade(c, a=.86, b=1.08): k = rnd.uniform(a, b); return tuple(x * k for x in c)

roof_y = lambda z: 2.47 - .235 * z  # The cloth and its rafters lie on one slope.
def stall():
    for n, x, z in (("post1", -1.53, -.57), ("post2", 1.53, -.57), ("post3", -1.53, .57), ("post4", 1.53, .57)):
        p = Part("stall", n, "wood"); top = roof_y(z) - .055; p.box((.065, top, .065), (x, top / 2, z), shade(OLD), WOOD, .006); p.done()
    for n, z in (("back", -.57), ("front", .57)):
        p = Part("stall", "rail" + n, "wood"); p.box((3.34, .075, .045), (0, roof_y(z) - .10, z + (.055 if z > 0 else -.055)), shade(OLD), ACROSS, .005); p.done()
    turn = Matrix.Rotation(math.atan(.235), 4, "X")
    for i, x in enumerate((-1.53, -.51, .51, 1.53)):
        p = Part("stall", "rafter%d" % (i + 1), "wood"); p.box((.045, .055, 1.80), (x + (.055 if x < 0 else -.055) * (abs(x) > 1), roof_y(.10) - .035, .10), shade(OLD), WOOD, .005, turn); p.done()
    for i in range(5):  # The counter: five boards, not quite alike.
        z = -.485 + i * .2425; p = Part("stall", "board%d" % (i + 1), "wood"); p.box((3.20 + rnd.uniform(-.02, .02), .028, .236 + rnd.uniform(-.004, .002)), (rnd.uniform(-.008, .008), .930, z), shade(OLD, .9, 1.15), ACROSS, .004); p.done()
    for n, z in (("back", -.50), ("front", .50)):
        p = Part("stall", "beam" + n, "wood"); p.box((3.00, .085, .04), (0, .872, z), shade(OLD), ACROSS, .005); p.done()
        p = Part("stall", "foot" + n, "wood"); p.box((3.00, .07, .035), (0, .20, z), shade(OLD), ACROSS, .005); p.done()
    for i, x in enumerate((-1.53, 1.53)):
        p = Part("stall", "side%d" % (i + 1), "wood"); p.box((.04, .085, 1.07), (x, .872, 0), shade(OLD), WOOD, .005); p.box((.035, .07, 1.07), (x, .20, 0), shade(OLD), WOOD, .005); p.done()
        s = -1 if x < 0 else 1; long = math.hypot(.60, 1.02); p = Part("stall", "brace%d" % (i + 1), "wood")
        p.box((.028, long, .06), (x + s * -.034, .535, 0), shade(OLD), WOOD, .004, Matrix.Rotation(math.atan2(1.02, .60), 4, "X")); p.done()
    p = Part("stall", "shelf", "wood")  # Below, for the spare boxes.
    for i in range(4): p.box((3.02, .018, .19), (0, .245, -.36 + i * .24), shade(OLD), ACROSS, .003, None, 1)
    p.done()
    p = Part("stall", "bolts", "steel")
    for x in (-1.53, 1.53):
        for z in (-.57, .57):
            for y in (.872, .20, roof_y(z) - .10): p.lathe([(.011, 0), (.011, .004), (.008, .007), (.004, .008)], STEEL, BARE, 8, (x, y, z + math.copysign(.0325, z)), Matrix.Rotation(math.copysign(math.pi / 2, z), 4, "X"))
    p.done()
    cloth()

def sheet(p, at, wide, deep, tone, free=lambda u, v: (0, 0)):
    """A piece of cloth as one net: at(u, v) gives the place, tone(i, j) the colour and texture of a field, free(u, v) how many metres
    the wind can swing it to the side and lift it (kept as UV, see thing.gdshader)."""
    uv = p.bm.loops.layers.uv.new("UVMap")
    v = [[p.bm.verts.new(at(i / wide, j / deep)) for i in range(wide + 1)] for j in range(deep + 1)]
    for j in range(deep):
        for i in range(wide):
            f = p.bm.faces.new((v[j][i], v[j + 1][i], v[j + 1][i + 1], v[j][i + 1]))
            p._own({f}, *tone(i, j))
            for l, (a, b) in zip(f.loops, ((i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j))): q = free(a / wide, b / deep); l[uv].uv = (q[0], 1 - q[1])

def cloth():
    r = Part("stall", "roof", "cloth", .0011); rows = 14; hang = 4; n = 48  # Twelve stripes of four fields.
    def at(u, v):
        x = -1.68 + 3.36 * u; j = v * (rows + hang); k = min(j, rows) / rows; z = -.80 + 1.80 * k
        between = abs(math.sin((x + .51) / 1.02 * math.pi)); sag = .050 * between * math.sin(math.pi * min(1, k * 1.0)) + .008 * between * math.sin(k * 21)
        y = roof_y(z) + .004 - sag
        if j > rows:  # The edge hangs down in front, in bows.
            d = (j - rows) / hang; bow = abs(math.sin(u * 12 * math.pi)) ** .5; y -= d * (.10 + .085 * bow); z += .012 * math.sin(d * 3) + .014 * d * math.sin(u * 37) 
        return Vector((x, y, z))
    sheet(r, at, n, rows + hang, lambda i, j: (WHITE if (i // 4) % 2 == 0 else CREAM, CLOTH + (OWN if (i // 4) % 2 == 0 else 0)),
        lambda u, v: (.13 * max(0, v * (rows + hang) - rows) / hang, .055 * abs(math.sin((u * 3.36 - 1.17) / 1.02 * math.pi)) * math.sin(math.pi * min(1, v * (rows + hang) / rows))))
    r.done()
    f = Part("stall", "skirt", "cloth", .0013)
    def front(u, v):
        x = -1.50 + 3.0 * u; loose = .15 + .85 * v; fold = .022 * math.sin(u * 62 + 1.4 * math.sin(u * 9)) + .010 * math.sin(u * 131)
        return Vector((x + .006 * math.sin(v * 5 + u * 40), .905 - .82 * v - .012 * abs(math.sin(u * 10 * math.pi)) * (1 - v), .632 + fold * loose))
    sheet(f, front, 96, 9, lambda i, j: (WHITE, CLOTH + OWN), lambda u, v: (.12 * v ** 1.4, 0))
    f.done()

def tray(n):
    """A slatted box as wide as `n` of them on one counter allow, with a heap of round goods."""
    def make():
        w, d, h, name = 3.0 / n - .08, .95, .15, "tray%d" % n
        p = Part(name, "floor", "wood"); m = 6
        for i in range(m): p.box((w - .02, .009, d / m - .012), (0, .012, -d / 2 + d * (i + .5) / m), shade(PINE), ACROSS, .002, None, 1)
        p.done()
        for s, side in ((-1, "back"), (1, "front")):
            p = Part(name, side, "wood")
            for y in (.045, .118): p.box((w, .060, .010), (0, y, s * (d / 2 - .005)), shade(PINE), ACROSS, .002, None, 1)
            p.done()
        for s, side in ((-1, "left"), (1, "right")):
            p = Part(name, side, "wood")
            for y in (.045, .118): p.box((.010, .060, d - .022), (s * (w / 2 - .005), y, 0), shade(PINE), ACROSS, .002, None, 1)
            for z in (-1, 1): p.box((.024, h, .024), (s * (w / 2 - .022), h / 2 + .002, z * (d / 2 - .022)), shade(OAK), WOOD, .002, None, 1)
            p.done()
        p = Part(name, "heap", "fruit"); p.low = .72; r = .047; nx = int((w - .04) / (r * 2)); nz = int((d - .04) / (r * 2))
        for k in range(2):
            for i in range(nx - k * 2):
                for j in range(nz - k * 2):
                    x = (i - (nx - k * 2 - 1) / 2) * (w - .04) / nx; z = (j - (nz - k * 2 - 1) / 2) * (d - .04) / nz
                    if k == 1 and rnd.random() < .22: continue
                    one(p, (x + rnd.uniform(-.004, .004), .112 + k * .062 + rnd.uniform(-.006, .006), z + rnd.uniform(-.004, .004)), r * rnd.uniform(.94, 1.04), 6 if k else 5, 9 if k else 7)
        p.done()
    make.__name__ = "tray%d" % n
    return make

def one(p, at, r, rings, sides):
    """An apple, a tomato or an orange, by its colour: a dent where the stalk was."""
    t = rnd.uniform(0, tau); turn = Matrix.Rotation(rnd.uniform(-.5, .5), 4, "X") @ Matrix.Rotation(t, 4, "Y")
    prof = [(max(.0006, math.sin(math.pi * i / rings) * r), (-math.cos(math.pi * i / rings) * .93) * r) for i in range(rings)] + [(.0006, r * .78)]
    p.turned(prof, at, shade((1.0, 1.0, 1.0), .88, 1.12), OWN, sides, turn)

def fruit():
    p = Part("fruit", "body", "fruit"); one(p, (0, 0, 0), .047, 10, 16); p.done()
    p = Part("fruit", "stalk", "wood"); p.bar([(0, .034, 0), (.002, .046, .002), (.005, .054, .003)], [.0016, .0013, .0018], hexa("5b4326"), 0, 6); p.done()

if __name__ == "__main__" and "--" in sys.argv: things.run([stall, tray(2), tray(3), tray(4), fruit])
