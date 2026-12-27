"""What shops and stalls sell: small things of the real world, each of parts, each part of one real material, most in several kinds. Own work.

blender -b --factory-startup -P tools/blender/goods.py -- <goods.glb> <goods.json> <file.blend>

As things.py, whose Part it uses. They stand on the ground at the origin, front to +Z. Slot 1 takes the colour of the kind; the kinds are
written into the .json, the first is what one gets without asking. Names that are also in data/items.json are what one buys and carries."""
import bmesh, math, os, random, sys
from mathutils import Vector, Matrix
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import things
from things import Part, BARE, WOOD, ACROSS, CLOTH, OWN, PINE, OAK, STEEL, BRASS, BLACK, DARK, WHITE, PAPER, RUBBER, LEATHER, X90, Z90, hexa, tau, bend, line
rnd = random.Random(23)
pi, sin, cos = math.pi, math.sin, math.cos
LEAFY, BROWN, CREAM, KRAFT, GLASS, TIN, RED = map(hexa, ("4f7f35", "6b4a2c", "efe4cc", "c49a66", "dfeaea", "c9ccce", "c23b2e"))
ALL = []
def rx(a): return Matrix.Rotation(a, 4, "X")
def ry(a): return Matrix.Rotation(a, 4, "Y")
def rz(a): return Matrix.Rotation(a, 4, "Z")
def tone(c, a=.88, b=1.1): k = rnd.uniform(a, b); return tuple(x * k for x in c)

def good(*kinds):
    """Marks a function as a thing for sale. `kinds` are the colours it comes in."""
    def take(f):
        name = f.__name__.rstrip("_")
        def make(): NOW[0] = name; f(); settle(name); things.kinds[name] = list(kinds)
        make.__name__ = name; ALL.append(make); return f
    return take
NOW = [""]
SPLIT = "apple orange lemon pear pomegranate mango tomato cucumber aubergine onion potato carrot pepper garlic corn figs bread baguette pastry sesame_rings cookies eggs plates glasses candles leather shoes trainers slippers sponge toothbrush screwdriver".split()
def outline(points, most=56):
    """The solid shape: corners of the hull, not more than are needed."""
    b = bmesh.new(); [b.verts.new(p) for p in points]; r = bmesh.ops.convex_hull(b, input=b.verts); on = [v.co.copy() for v in b.verts if v.link_faces]; b.free()
    if len(on) > most:
        pick = {}
        for i in range(most * 2): y = 1 - (2 * i + 1) / (most * 2); a = i * 2.39996; k = math.sqrt(1 - y * y); d = Vector((cos(a) * k, y, sin(a) * k)); v = max(on, key=lambda q: q.dot(d)); pick[v.to_tuple(5)] = v
        for d in (Vector(q) for q in ((1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1))): v = max(on, key=lambda q: q.dot(d)); pick[v.to_tuple(5)] = v
        on = list(pick.values())
    return [[round(x, 4) for x in v] for v in on]
FINE = {}  # Goods that one looks at closely where they stand: about how many triangles the copy on the shelf keeps.
def groups(name, parts):
    """Which parts belong to one apple, one egg, one shoe."""
    out = {}
    for p in parts:
        k = "left" if p.startswith("left") else "right" if p.startswith("right") else p[-1] if (len(p) == 1 or p[-1].isdigit()) else "rest"
        if name == "carrot" and p == "leaves": k = "a"
        out.setdefault(k, []).append(p)
    return list(out.values())
def settle(name):
    """Everything stands with its middle over the origin and its foot on the ground, wherever it was drawn."""
    rows = things.weights[name].values(); lo = [min(r["at"][k] for r in rows) for k in range(3)]; hi = [max(r["to"][k] for r in rows) for k in range(3)]
    d = (-(lo[0] + hi[0]) / 2, -lo[1], -(lo[2] + hi[2]) / 2)
    for r in rows:
        for e in ("at", "to"): r[e] = [round(r[e][k] + d[k], 4) for k in range(3)]
    for ob in things.made:
        if ob["thing"] == name: ob.data.transform(Matrix.Translation((d[0], -d[2], d[1])))
    seen = {ob.name.split("-")[1]: [Vector((v.co.x, v.co.z, -v.co.y)) for v in ob.data.vertices] for ob in things.made if ob["thing"] == name}
    things.more[name] = {"skin": outline([v for l in seen.values() for v in l])}
    if name in FINE: things.more[name]["fine"] = FINE[name]
    if name in SPLIT: things.more[name]["groups"] = [{"parts": g, "skin": outline([v for p in g for v in seen[p]])} for g in groups(name, list(seen))]
class P:
    """with P("lid", "steel") as p: ...  opens a part of the thing that is being made and closes it. `fill` is what is inside, in kilos."""
    def __init__(self, name, of, wall=None, fill=0, low=.5): self.p = Part(NOW[0], name, of, wall); self.p.extra = fill; self.p.low = low
    def __enter__(self): return self.p
    def __exit__(self, a, b, c):
        if a is None: self.p.done()

# --- Shapes that many have ---------------------------------------------------------------------------------------------------------
def egg(r, h, n=9, top=0., foot=0., fat=0.):
    """Outline of a round thing standing on y = 0: dents above and below, `fat` moves the belly down."""
    out = []
    for i in range(n + 1):
        t = pi * i / n; y = (1 - cos(t)) / 2; k = sin(t)
        out.append((max(.0004, r * k * (1 + fat * (.5 - y))), h * y))
    if top: out[-1] = (.0004, h * (1 - top)); out[-2] = (out[-2][0] * .8, h)
    if foot: out[0] = (.0004, h * foot); out[1] = (out[1][0], 0)
    return out
def uneven(k=.03, seed=0): return lambda t, y: 1 + k * sin(t * 2 + seed + y * 20) + k * .6 * sin(t * 3 + seed * 2)
def pebble(p, at, r, c, slot=0, squash=(1, 1, 1), n=5, sides=8, turn=None):
    p.lathe([(max(.0003, sin(pi * i / n) * r), -cos(pi * i / n) * r) for i in range(n + 1)], c, slot, sides, at, (turn or Matrix()) @ Matrix.Diagonal((*squash, 1)))
def tin(p, r, h, c=TIN, skin=BARE, sides=28, ribs=0):
    prof = [(.001, .002), (r * .90, .002), (r * .93, 0), (r, 0), (r, .003), (r * .985, .005)]
    for i in range(ribs): y = h * (.3 + .4 * (i + .5) / max(1, ribs)); prof += [(r * .985, y - h * .02), (r * .965, y), (r * .985, y + h * .02)]
    p.lathe(prof + [(r * .985, h - .005), (r, h - .003), (r, h), (r * .93, h), (r * .90, h - .003), (.001, h - .003)], c, skin, sides)
def sleeve(p, r, a, b, c, slot=0, sides=28, thick=.0004): p.lathe([(r, a), (r + thick, a), (r + thick, b), (r, b)], c, slot, sides, closed=True)
def pots(prof, wall):
    """Outside and inside of a vessel."""
    return prof + [(max(.0006, r - wall), max(y, prof[0][1] + wall)) for r, y in prof[::-1]]
def carton(w, h, d, c, slot=OWN, of="card", fill=0., face=None):
    with P("box", of, .0005, fill) as p:
        p.box((w, h, d), (0, h / 2, 0), c, slot, .0015, None, 1)
        p.box((w * .98, .0006, .012), (0, h + .0002, 0), tone(KRAFT), 0, 0)
    if face:
        with P("print", "card", .0002) as p: face(p, w, h, d / 2)
def sign(p, x, y, z, w, h, c, slot=0): p.box((w, h, .0008), (x, y, z), c, slot, 0)
def disc(p, x, y, z, r, c, slot=0, sides=18): p.lathe([(.0004, 0), (r, 0), (r, .0008), (.0004, .0008)], c, slot, sides, (x, y, z), X90)
def bag(w, h, d, fill, of="card", c=WHITE, slot=OWN, top="fold", face=None, skin=0):
    """A filled bag: soft below, pressed together above."""
    with P("bag", of, .0004, fill) as p:
        old = set(p.bm.faces); rows = []; n = 20
        for j in range(12):
            v = j / 11; y = h * v; fat = 1 if v < .72 else max(.10, 1 - (v - .72) / .28 * .92); belly = 1 + .05 * sin(v * pi) - .10 * (v < .05)
            row = []
            for i in range(n):
                t = tau * i / n; e = .42; x = math.copysign(abs(cos(t)) ** e, cos(t)); z = math.copysign(abs(sin(t)) ** e, sin(t)); k = 1 + .018 * sin(t * 5 + j * 1.7) + .012 * sin(t * 3 - j)
                row.append(p.bm.verts.new((x * w / 2 * belly * k * (1 if v < .9 else 1.02), y, z * d / 2 * fat * belly * k)))
            rows.append(row)
        for a, b in zip(rows, rows[1:]):
            for i in range(n): p.bm.faces.new((a[i], b[i], b[(i + 1) % n], a[(i + 1) % n]))
        p.bm.faces.new(rows[0]); p.bm.faces.new(rows[-1][::-1]); p._own(set(p.bm.faces) - old, c, skin + slot)
        if top == "fold": p.box((w * .99, h * .085, d * .13), (0, h * .97, 0), tone(c, .85, .92), skin + slot, .002, None, 1)
    if face:
        with P("print", "card", .0002) as p: face(p, w, h, d / 2 * 1.085)
def sack(w, h, fill, c=hexa("c9a873"), goods=None, tint=OWN):
    """An open sack with rolled rim, full to the top."""
    with P("sack", "cloth", .0012, 0, .45) as p:
        p.lathe([(w * .36, 0), (w * .47, h * .04), (w * .52, h * .22), (w * .50, h * .55), (w * .46, h * .82), (w * .50, h * .90), (w * .53, h * .95), (w * .50, h), (w * .45, h * .97), (w * .43, h * .86)], c, CLOTH, 28, shape=uneven(.03, 2), bare=True); p.lathe([(.001, .002), (w * .37, .002)], c, CLOTH, 28, bare=True)
    with P("goods", "grain", None, 0, .7) as p:
        p.extra = fill; p.wall = .0001
        p.lathe([(w * .455, h * .86), (w * .40, h * .92), (w * .26, h * .985), (w * .12, h * 1.02), (.001, h * 1.03)], WHITE, tint, 24, shape=uneven(.02, 5))
        for i in range(goods or 0):
            a, d = rnd.uniform(0, tau), w * .42 * math.sqrt(rnd.random()); pebble(p, (cos(a) * d, h * (1.03 - .17 * (d / w / .455) ** 2), sin(a) * d), .009, tone(WHITE), tint, (1, .6, 1.3), 4, 6, ry(rnd.uniform(0, 3)))
def flask(outline, wall, c, liquid=None, level=.85, of="glass", slot=0, sides=28, name="bottle"):
    with P(name, of) as p: p.lathe(pots(outline, wall), c, slot, sides)
    if liquid is not None:
        top = outline[0][1] + (outline[-1][1] - outline[0][1]) * level
        prof = [(max(.0006, r - wall * 1.3), max(y, wall * 1.5)) for r, y in outline if y < top]; last = prof[-1][0]
        with P("inside", "liquid", None, 0, .8) as p: p.lathe([(.0006, wall * 1.5)] + prof + [(last, top), (.0006, top)], liquid[0], liquid[1], sides)
def cap(r, y, h, c, slot=0, of="plastic", name="cap", sides=24):
    with P(name, of, .0016) as p:
        p.lathe([(r * .98, y), (r, y + .001), (r, y + h * .9), (r * .94, y + h), (.0006, y + h)], c, slot, sides, bare=True)
        for i in range(12): t = tau * i / 12; p.box((.0012, h * .7, .0012), (cos(t) * r, y + h * .45, sin(t) * r), c, slot, 0)
def jar(r, h, inside, slot, lid, fill="liquid", label=PAPER, lid_slot=0):
    out = [(.001, 0), (r * .92, 0), (r, .005), (r, h * .74), (r * .94, h * .82), (r * .80, h * .87), (r * .80, h * .93)]
    with P("jar", "glass") as p: p.lathe(pots(out, .0024), GLASS, 0, 28)
    with P("inside", fill, None, 0, .8) as p: p.lathe([(.0006, .004), (r * .86, .004), (r * .95, .009), (r * .95, h * .73), (r * .88, h * .79), (.0006, h * .80)], inside, slot, 26)
    cap(r * .86, h * .87, h * .13, lid, lid_slot, "steel", "lid")
    if label:
        with P("label", "card", .0002) as p: sleeve(p, r * 1.003, h * .20, h * .60, label); sleeve(p, r * 1.012, h * .30, h * .38, WHITE, OWN)
def three(name_of, f, at):
    for i, a in enumerate(at):
        with P("abcdef"[i], name_of, None, 0, .7) as p: f(p, Matrix.Translation(a[:3]) @ ry(rnd.uniform(0, 6)) @ rx(a[3] if len(a) > 3 else 0), i)
def on(p, m, f):
    """Draws with f as if standing at the origin, then moves it by m."""
    old = set(p.bm.verts); f(); [setattr(v, "co", m @ v.co) for v in set(p.bm.verts) - old]
NEST = lambda r: [(-r, 0, r * .55), (r, 0, r * .55), (0, 0, -r * 1.15)]

# --- Fruit and vegetables ----------------------------------------------------------------------------------------------------------
def fruit(r, h, slot=OWN, c=WHITE, stalk=BROWN, long=.012, sides=16, **k):
    def one(p, m, i):
        def draw():
            p.lathe(egg(r, h, 10, **k), tone(c), slot, sides, shape=uneven(.012, i * 2))
            if stalk: p.bar([(0, h * .90, 0), (.001, h + long * .5, .001), (.003, h + long, .002)], [.0014, .0012, .0016], stalk, 0, 6)
        on(p, m, draw)
    return one
@good("c8322b", "7fae3a", "e0b23c", "b5403f")
def apple(): three("fruit", fruit(.038, .068, top=.10, foot=.06, fat=-.18), [(*a, .15) for a in NEST(.0385)])
@good("e8862a", "d9602a", "eda640")
def orange(): three("fruit", fruit(.037, .070, stalk=LEAFY, long=.002, top=.03), NEST(.0375))
@good("f0cf3a", "9fc043")
def lemon():
    def one(p, m, i): on(p, m @ Matrix.Translation((0, .028, -.04)) @ rx(pi / 2), lambda: p.lathe([(.0005, 0), (.007, .003), (.011, .010), (.022, .022), (.028, .040), (.022, .058), (.011, .069), (.007, .075), (.0005, .079)], tone(WHITE), OWN, 16))
    three("fruit", one, [(-.045, 0, 0), (.045, 0, .01), (0, 0, .085)])
@good("e7c435", "a8b845")
def banana():
    for i in range(5):
        with P("abcde"[i], "fruit", None, 0, .7) as p:
            a = (i - 2) * .34; pts = [ry(a) @ Vector((0, .150 - .115 * sin(t) , .02 + .125 * (1 - cos(t)) )) for t in [pi * (.02 + .66 * j / 9) for j in range(10)]]
            p.bar(pts, [.006, .010, .0155, .0175, .018, .018, .0175, .015, .009, .0045], tone(WHITE), OWN, 6)
    with P("crown", "fruit") as p: p.bar([(0, .172, .012), (0, .150, .020), (0, .138, .024)], [.008, .013, .010], hexa("7a6a2e"), 0, 8)
@good("b9c24a", "c98f3a", "8f3f35")
def pear(): three("fruit", lambda p, m, i: on(p, m, lambda: (p.lathe([(.0005, .004), (.018, 0), (.032, .012), (.037, .030), (.033, .050), (.022, .068), (.015, .082), (.010, .090), (.0005, .090)], tone(WHITE), OWN, 16), p.bar([(0, .088, 0), (.003, .108, 0)], [.0014, .0018], BROWN, 0, 6))), NEST(.038))
@good("b52f3c", "d8694a")
def pomegranate():
    def one(p, m, i):
        def draw():
            p.lathe(egg(.043, .078, 10, fat=-.1), tone(WHITE), OWN, 16, shape=lambda t, y: 1 + .025 * cos(t * 6))
            for j in range(6): t = tau * j / 6; p.bar([(cos(t) * .007, .075, sin(t) * .007), (cos(t) * .009, .086, sin(t) * .009), (cos(t) * .015, .094, sin(t) * .015)], [.004, .0035, .0006], hexa("a8553a"), 0, 5)
        on(p, m, draw)
    three("fruit", one, NEST(.044))
@good("e0a03a", "8fae46", "c9553a")
def mango(): three("fruit", lambda p, m, i: on(p, m @ Matrix.Translation((0, .034, 0)) @ rx(pi / 2) @ Matrix.Translation((0, -.055, 0)), lambda: p.lathe(egg(.036, .11, 10, fat=.35), tone(WHITE), OWN, 16, shape=lambda t, y: 1 + .10 * cos(t * 2))), [(-.042, 0, 0), (.042, 0, 0)])
@good("5b2d52", "8fae4b", "9c3346")
def grapes():
    with P("berries", "fruit", None, 0, .6) as p:
        for j in range(8):
            k = [3, 7, 8, 7, 6, 4, 3, 1][j]; r = [.018, .040, .046, .041, .034, .024, .014, 0][j]
            for i in range(k): a = tau * i / k + j; pebble(p, (cos(a) * r, .030 + abs(sin(a)) * .5 * r * (sin(a) > 0) + rnd.uniform(-.004, .004) - .012, -.07 + j * .020 + rnd.uniform(-.003, .003)), .0115, tone(WHITE), OWN, (1, 1, 1.12), 5, 8)
    with P("stem", "wood") as p: p.bar([(0, .030, -.055), (.004, .040, -.085), (-.008, .044, -.105)], [.002, .0025, .003], BROWN, 0, 6)
@good("3f6b35", "6f9a4a", "2c4a2e")
def watermelon():
    with P("body", "fruit", None, 0, .7) as p:
        old = len(p.bm.faces); p.lathe(egg(.125, .235, 14), WHITE, OWN, 48)
        for f in p.bm.faces:
            q = f.calc_center_median(); a = math.atan2(q.z, q.x)
            if abs(sin(a * 6 + .5 * sin(q.y * 45))) < .42: f[p.col] = hexa("dfe7b0")[:3]
        p.bar([(0, .232, 0), (.004, .246, .003), (.016, .252, .008)], [.004, .003, .0035], BROWN, 0, 6)
@good("d9b45a", "c9c98a", "e6cf5a")
def melon():
    with P("body", "fruit", None, 0, .7) as p: p.lathe(egg(.078, .150, 14, top=.03), WHITE, OWN, 40, shape=lambda t, y: 1 - .035 * abs(cos(t * 5)) ** 6); p.bar([(0, .143, 0), (.002, .160, 0)], [.004, .005], BROWN, 0, 6)
def star(p, y, r, n=5, c=LEAFY):
    for j in range(n): t = tau * j / n; p.bar([(0, y, 0), (cos(t) * r * .5, y + .003, sin(t) * r * .5), (cos(t) * r, y - .003, sin(t) * r)], [.002, .003, .0005], c, 0, 4)
@good("d2382b", "e08a2e", "e3bd3a")
def tomato():
    def one(p, m, i): on(p, m, lambda: (p.lathe(egg(.036, .058, 9, top=.08), tone(WHITE), OWN, 18, shape=lambda t, y: 1 + .02 * cos(t * 5)), star(p, .055, .018)))
    three("fruit", one, NEST(.037))
def lying(prof, slot, c, r, xs, sides=14, extra=None, shape=None):
    def one(p, m, i): on(p, Matrix.Translation((xs[i][0], xs[i][1], xs[i][2])) @ ry(xs[i][3]) @ rx(pi / 2), lambda: (p.lathe(prof, tone(c), slot, sides, shape=shape), extra and extra(p)))
    for i in range(len(xs)):
        with P("abcdef"[i], "fruit", None, 0, .65) as p: one(p, None, i)
@good("3f6e35", "6f9a45")
def cucumber(): lying([(.0005, -.095), (.010, -.092), (.017, -.078), (.0195, -.03), (.0195, .03), (.017, .078), (.010, .092), (.0005, .095)], OWN, WHITE, .02, [(-.040, .0195, 0, .05), (0, .0195, 0, -.04), (.040, .0195, 0, .03)], shape=lambda t, y: 1 + .03 * cos(t * 8))
@good("3d2440", "6b3f6e", "e9e2dc")
def aubergine(): lying([(.0005, -.09), (.022, -.084), (.036, -.060), (.039, -.030), (.032, .010), (.024, .045), (.018, .064), (.0005, .068)], OWN, WHITE, .04, [(-.042, .039, 0, .1), (.042, .039, .01, -.12)], extra=lambda p: (p.lathe([(.020, .052), (.0195, .064), (.010, .072), (.005, .078), (.0045, .098), (.0005, .099)], LEAFY, 0, 10)))
@good("b8763a", "8a3350", "efe7d8")
def onion():
    def one(p, m, i): on(p, m, lambda: (p.lathe([(.0005, .002), (.012, 0), (.030, .012), (.037, .030), (.031, .048), (.014, .061), (.005, .074), (.003, .088), (.0005, .090)], tone(WHITE), OWN, 18), [p.bar([(0, .003, 0), (cos(a) * .006, -.0002, sin(a) * .006)], [.001, .0004], CREAM, 0, 4) for a in (0, 2, 4)]))
    three("fruit", one, NEST(.0375))
@good("c4a06a", "9b5a4a", "d9c18c")
def potato(): three("fruit", lambda p, m, i: on(p, m, lambda: p.lathe(egg(.034, .050, 9, fat=.1), tone(WHITE), OWN, 16, shape=lambda t, y: 1 + .22 * cos(t * 2) ** 2 + .05 * sin(t * 3 + i))), [(-.045, 0, .02), (.045, 0, .02), (0, 0, -.055)])
def leaves(p, at, n, long, c=LEAFY, spread=.5):
    for i in range(n):
        a = tau * i / n + rnd.uniform(-.3, .3); k = rnd.uniform(.7, 1); s = spread * rnd.uniform(.5, 1.2)
        p.bar([at, Vector(at) + Vector((cos(a) * s * long * .4, sin(a) * s * long * .3, long * .5 * k)), Vector(at) + Vector((cos(a) * s * long, sin(a) * s * long * .4 + .003, long * k))], [.0022, .004, .0006], tone(c), 0, 4)
@good("e0782a", "7a3a5c", "e6c04a")
def carrot(): lying([(.0005, -.085), (.004, -.075), (.010, -.03), (.0145, .03), (.0165, .060), (.012, .070), (.0005, .070)], OWN, WHITE, .016, [(-.036, .0165, 0, .06), (0, .0165, 0, -.02), (.036, .0165, 0, -.07)], 12, lambda p: leaves(p, (0, .066, 0), 0, .1)); greens(.066)
def greens(z):
    with P("leaves", "fruit", None, 0, .7) as p:
        for x in (-.036, 0, .036): leaves(p, (x, .018, z), 6, .09, LEAFY, .28)
@good("c8322b", "e3b52f", "4f8a35", "e07a2a")
def pepper():
    def one(p, m, i): on(p, m, lambda: (p.lathe(egg(.036, .080, 9, top=.10, fat=-.35), tone(WHITE), OWN, 20, shape=lambda t, y: 1 + .07 * cos(t * 4)), p.bar([(0, .070, 0), (0, .085, 0), (.006, .098, .003)], [.007, .004, .005], LEAFY, 0, 7)))
    three("fruit", one, NEST(.040))
@good("efe9dd", "d9bfd0")
def garlic():
    def one(p, m, i): on(p, m, lambda: p.lathe([(.0005, .001), (.012, 0), (.024, .010), (.027, .020), (.020, .034), (.007, .044), (.0035, .060), (.0005, .062)], tone(WHITE), OWN, 20, shape=lambda t, y: 1 + .06 * abs(cos(t * 4)) if y < .036 else 1))
    three("fruit", one, NEST(.028))
@good("8fb35a", "6f3f63", "c9d69a")
def cabbage():
    with P("head", "fruit", None, 0, .55) as p:
        p.lathe(egg(.070, .130, 11), WHITE, OWN, 22, shape=uneven(.03))
        for i in range(7):  # Outer leaves lying round it.
            a = tau * i / 7 + rnd.uniform(-.2, .2); old = set(p.bm.faces); g = []
            for j in range(6):
                v = j / 5; th = .15 + v * 1.75; row = []
                for q in range(6): u = (q / 5 - .5) * 1.25 * sin(pi * min(1, v * .75 + .2)); rr = .073 + .010 * v ** 3 + .003 * sin(q * 3 + j * 2) * v; row.append(p.bm.verts.new((cos(a + u) * sin(th) * rr, .065 - cos(th) * .066 + .002, sin(a + u) * sin(th) * rr)))
                g.append(row)
            for r0, r1 in zip(g, g[1:]):
                for q in range(5): p.bm.faces.new((r0[q], r1[q], r1[q + 1], r0[q + 1]))
            p._own(set(p.bm.faces) - old, tone(hexa("d6e6c0")), OWN)
@good("e8c84a", "efe6c4")
def corn():
    for i, x in enumerate((-.032, .032)):
        with P("cob%d" % (i + 1), "fruit", None, 0, .6) as p:
            for j in range(20):
                r = .0205 * min(1, (20 - j) / 6 + .25)
                for k in range(12): a = tau * (k + .5 * (j % 2)) / 12; p.box((.0088, .0075, .0088), (x + cos(a) * r, .026 + sin(a) * r, -.075 + j * .0082), tone(WHITE), OWN, 0, rz(a))
            p.bar([(x, .026, -.078), (x, .026, .088)], [.018, .008], CREAM, 0, 8)
        with P("husk%d" % (i + 1), "fruit", None, 0, .6) as p:
            for k in range(5): a = tau * k / 5; p.bar([(x, .026, -.105), (x + cos(a) * .018, max(.006, .026 + sin(a) * .018), -.080), (x + cos(a) * .029, max(.004, .026 + sin(a) * .024), -.02), (x + cos(a) * .034, max(.002, .026 + sin(a) * .026), .02)], [.005, .009, .008, .001], tone(LEAFY), 0, 5)
@good("c98f35", "8f9a3f")
def pineapple():
    with P("body", "fruit", None, 0, .6) as p:
        p.lathe(egg(.052, .150, 10), hexa("d8b070"), OWN, 20)
        for j in range(11):
            y = .012 + j * .0128; r = .052 * sin(pi * min(.97, max(.05, math.acos(1 - 2 * y / .15) / pi)))
            for k in range(12): a = tau * (k + .5 * (j % 2)) / 12; pebble(p, (cos(a) * r, y, sin(a) * r), .0092, tone(WHITE), OWN, (1, .85, 1), 3, 5)
    with P("crown", "fruit", None, 0, .6) as p:
        for j in range(26): a = j * 2.4; k = j / 26; s = .055 * (1 - k) + .012; h = .05 + .055 * k; p.bar([(cos(a) * .008, .140, sin(a) * .008), (cos(a) * s * .6, .145 + h * .6, sin(a) * s * .6), (cos(a) * s, .145 + h, sin(a) * s)], [.004, .0045, .0005], tone(hexa("5f7f45")), 0, 4)
@good("dc7a2a", "8a9a5a", "e6c79a")
def pumpkin():
    with P("body", "fruit", None, 0, .55) as p: p.lathe(egg(.115, .150, 12, top=.14, foot=.08), WHITE, OWN, 60, shape=lambda t, y: 1 - .10 * abs(cos(t * 5)) ** 8)
    with P("stalk", "wood") as p: p.bar([(0, .125, 0), (.002, .160, 0), (.016, .178, .006)], [.014, .009, .012], hexa("7a7a45"), 0, 7)
@good("6b3a20", "8f5a2c", "3a2218")
def dates():
    with P("tray", "card", .0012) as p: p.lathe([(.001, 0), (.062, 0), (.070, .022), (.066, .022), (.059, .003), (.001, .003)], tone(CREAM), 0, 24)
    with P("dates", "fruit", None, 0, .6) as p:
        for i in range(34): a = i * 2.4; d = .052 * math.sqrt(i / 34); pebble(p, (cos(a) * d, .012 + .026 * (1 - d / .056) + .004 * (i % 2), sin(a) * d), .0088, tone(WHITE), OWN, (1, .9, 1.9), 5, 8, ry(rnd.uniform(0, 3)))
@good("5a3548", "7f9a55")
def figs(): three("fruit", lambda p, m, i: on(p, m, lambda: p.lathe([(.0005, .003), (.014, 0), (.024, .012), (.023, .026), (.011, .042), (.004, .050), (.003, .056), (.0005, .056)], tone(WHITE), OWN, 18, shape=lambda t, y: 1 + .015 * cos(t * 9))), NEST(.026))
@good("b52f35", "e8c43a", "4f7f35")
def chillies():
    with P("pods", "fruit", None, 0, .7) as p:
        for i in range(12): x = rnd.uniform(-.045, .045); z = rnd.uniform(-.02, .02); y = .006 + .008 * (i % 3); a = rnd.uniform(-.5, .5); p.bar([ry(a) @ Vector((x, y, z - .035)), ry(a) @ Vector((x + .003, y + .002, z)), ry(a) @ Vector((x + .012, y, z + .035))], [.0055, .005, .0006], tone(WHITE), OWN, 7); p.bar([ry(a) @ Vector((x, y, z - .035)), ry(a) @ Vector((x - .003, y + .003, z - .052))], [.003, .0012], LEAFY, 0, 5)

# --- Bread, milk, meat -------------------------------------------------------------------------------------------------------------
@good("d9ab6a", "c08f55", "e6c993")
def bread():
    for i in range(4):
        with P("loaf%d" % (i + 1), "bread", None, 0, .7) as p:
            p.lathe([(.001, 0), (.080, .001), (.100 - i * .003, .007), (.098 - i * .003, .013), (.070, .017), (.001, .016 + .003 * (i % 2))], tone(WHITE), OWN, 26, (rnd.uniform(-.006, .006), i * .017, rnd.uniform(-.006, .006)), rx(rnd.uniform(-.01, .01)), uneven(.02, i))
            if i == 3:
                for k in range(16): a, d = rnd.uniform(0, tau), rnd.uniform(.01, .075); pebble(p, (cos(a) * d, .0695, sin(a) * d), .0042, hexa("9a6430"), 0, (1, .3, 1.3), 3, 6)
@good("b9763a", "8a5a34", "d9a45e")
def fresh_bread():
    with P("loaf", "bread", None, 0, .6) as p:
        p.lathe([(.0006, -.14), (.030, -.130), (.055, -.10), (.066, -.04), (.066, .04), (.055, .10), (.030, .130), (.0006, .14)], WHITE, OWN, 24, (0, .048, 0), rz(pi / 2) , lambda t, y: 1 if True else 1)
        for v in p.bm.verts: v.co.y = max(0, .048 + (v.co.y - .048) * .74)
        for i in range(4): p.bar([(-.075 + i * .045, .089, -.036), (-.060 + i * .045, .097, 0), (-.045 + i * .045, .089, .036)], [.002, .0065, .002], hexa("f0d09a"), 0, 7)
@good("c98a45", "a86a34")
def baguette():
    for i in range(2):
        with P("ab"[i], "bread", None, 0, .6) as p:
            z = -.036 + i * .072; p.lathe([(.0006, -.27), (.012, -.262), (.026, -.23), (.031, -.10), (.031, .10), (.026, .23), (.012, .262), (.0006, .27)], tone(WHITE), OWN, 16, (0, .030, z), rz(pi / 2))
            for k in range(6): p.bar([(-.20 + k * .075, .058, z - .014), (-.17 + k * .075, .0615, z), (-.14 + k * .075, .058, z + .014)], [.0015, .005, .0015], hexa("ecc78c"), 0, 6)
@good("d49a4c", "8a5230")
def pastry():
    for n, z in (("a", -.045), ("b", .045)):
        with P(n, "bread", None, 0, .55) as p:
            for i in range(9): t = (i - 4) / 4; r = .026 * (1 - .72 * abs(t) ** 1.4); p.lathe(egg(r, .020, 6), tone(WHITE, .85, 1.1), OWN, 12, (t * .058 - .010 * 1, r * .95 + .001, z + .030 * t * t - .01), rz(pi / 2 - .1) @ ry(t * .9))
@good("c8873f")
def sesame_rings():
    for i in range(3):
        with P("abc"[i], "bread", None, 0, .6) as p:
            p.ring((rnd.uniform(-.006, .006), .013 + i * .024, rnd.uniform(-.006, .006)), .060, .013, tone(WHITE), OWN, None, 28, 10)
            for k in range(50): a = rnd.uniform(0, tau); b = rnd.uniform(.4, 2.7); r = .060 + cos(b) * .0132; p.box((.0032, .0012, .0018), (cos(a) * r, .013 + i * .024 + sin(b) * .0132, sin(a) * r), hexa("f2e2b8"), 0, 0, ry(a))
@good("7a4a2c", "4a2a1e", "d9b48a")
def date_cake():
    with P("plate", "ceramic", .003) as p: p.lathe([(.001, 0), (.070, 0), (.105, .012), (.103, .016), (.068, .005), (.001, .005)], CREAM, 0, 32)
    with P("cake", "bread", None, 0, .6) as p:
        p.lathe([(.001, .006), (.074, .006), (.077, .012), (.077, .050), (.072, .056), (.001, .056)], WHITE, OWN, 36)
        for i in range(8): t = tau * i / 8; pebble(p, (cos(t) * .055, .060, sin(t) * .055), .009, hexa("5a2f1c"), 0, (1, .8, 1.7), 5, 8, ry(-t))
@good("c98f4e", "6b4028")
def cookies():
    for i in range(5):
        with P("abcde"[i], "bread", None, 0, .7) as p:
            x, z = ((-.035, 0), (.035, .012), (0, .055), (-.01, -.01), (.02, .03))[i]; y = 0 if i < 3 else .013
            p.lathe([(.001, y), (.028, y), (.034, y + .005), (.030, y + .011), (.001, y + .013)], tone(WHITE), OWN, 18, (x, 0, z), None, uneven(.03, i))
            for k in range(6): a, d = rnd.uniform(0, tau), rnd.uniform(.004, .024); pebble(p, (x + cos(a) * d, y + .0125, z + sin(a) * d), .0034, hexa("3a2018"), 0, (1, .8, 1), 3, 6)
@good("3f8fd6", "4f9a4f", "d8527a", "8a5a34")
def milk():
    with P("carton", "card", .0006, 1.0) as p:
        p.box((.072, .165, .072), (0, .0825, 0), WHITE, 0, .002, None, 1)
        old = set(p.bm.faces); v = [p.bm.verts.new(q) for q in ((-.035, .165, .035), (.035, .165, .035), (.035, .165, -.035), (-.035, .165, -.035), (-.035, .200, 0), (.035, .200, 0))]
        for f in ((0, 1, 5, 4), (2, 3, 4, 5), (1, 2, 5), (3, 0, 4)): p.bm.faces.new([v[i] for i in f])
        p._own(set(p.bm.faces) - old, WHITE, 0); p.box((.070, .020, .003), (0, .209, 0), WHITE, OWN, .0005, None, 1)
    with P("print", "card", .0002) as p:
        for a in range(4):
            m = ry(a * pi / 2); p.box((.0705, .060, .0006), m @ Vector((0, .040, .0362)), WHITE, OWN, 0, m); p.box((.0705, .006, .0006), m @ Vector((0, .080, .0362)), WHITE, OWN, 0, m)
        disc(p, 0, .118, .0362, .018, WHITE, OWN)
    with P("cap", "plastic", .0014) as p: p.lathe([(.012, 0), (.013, .001), (.013, .012), (.001, .013)], RED, 0, 18, (0, .180, .020), rx(.80), bare=True)
@good("e8c869", "efe2b8", "d98a3a")
def cheese():
    with P("wheel", "fruit", None, 0, .75) as p:
        old = set(p.bm.faces); n = 30; a0, a1 = .55, tau - .35; r, h = .080, .052; ring = [(cos(a0 + (a1 - a0) * i / n), sin(a0 + (a1 - a0) * i / n)) for i in range(n + 1)]
        lo = [p.bm.verts.new((x * r, 0, z * r)) for x, z in ring]; hi = [p.bm.verts.new((x * r, h, z * r)) for x, z in ring]; c0, c1 = p.bm.verts.new((0, 0, 0)), p.bm.verts.new((0, h, 0))
        for i in range(n): p.bm.faces.new((lo[i], hi[i], hi[i + 1], lo[i + 1])); p.bm.faces.new((c0, lo[i], lo[i + 1])); p.bm.faces.new((c1, hi[i + 1], hi[i]))
        p.bm.faces.new((c0, c1, hi[0], lo[0])); p.bm.faces.new((c0, lo[n], hi[n], c1)); p._own(set(p.bm.faces) - old, WHITE, OWN)
    with P("wedge", "fruit", None, 0, .75) as p:
        old = set(p.bm.faces); q = [p.bm.verts.new(v) for v in ((.035, 0, .012), (.112, 0, -.002), (.106, 0, .046), (.035, .052, .012), (.112, .052, -.002), (.106, .052, .046))]
        for f in ((0, 1, 2), (3, 5, 4), (0, 3, 4, 1), (1, 4, 5, 2), (2, 5, 3, 0)): p.bm.faces.new([q[i] for i in f])
        p._own(set(p.bm.faces) - old, WHITE, OWN)
@good("a9a497", "8fb0c4", "c9a28a")
def eggs():
    with P("tray", "card", .0016, 0, .5) as p:
        p.box((.200, .010, .136), (0, .016, 0), WHITE, OWN, .003, None, 1)
        for i in range(6): p.lathe([(.001, 0), (.018, 0), (.029, .016), (.029, .024), (.026, .024), (.001, .010)], WHITE, OWN, 14, (-.064 + (i % 3) * .064, 0, -.032 + (i // 3) * .064))
        for i in range(2): p.lathe([(.006, .014), (.003, .040), (.001, .041)], WHITE, OWN, 8, (-.032 + i * .064, 0, 0))
    for i in range(6):
        with P("egg%d" % (i + 1), "fruit", None, 0, .75) as p: p.lathe([(max(.0004, sin(pi * k / 9) * .0215 * (1 + .12 * cos(pi * k / 9))), .011 + (1 - cos(pi * k / 9)) * .028) for k in range(10)], hexa(("f3e3cd", "e2b98f", "f6ecdc")[i % 3]), 0, 16, (-.064 + (i % 3) * .064, 0, -.032 + (i // 3) * .064))
@good("e9eef2", "d9527f", "8f6fb0", "e0a03a")
def yogurt():
    with P("cup", "plastic", .0008, .15) as p: p.lathe([(.001, 0), (.026, 0), (.034, .070), (.037, .071), (.037, .073), (.001, .073)], WHITE, 0, 26)
    with P("print", "card", .0002) as p: p.lathe([(.0278, .014), (.0282, .014), (.0332, .058), (.0328, .058)], WHITE, OWN, 26, closed=True)
    with P("foil", "steel", .0001) as p: p.lathe([(.001, .0736), (.0375, .0736), (.0375, .0742), (.001, .0742)], TIN, BARE, 26); p.box((.014, .0006, .012), (0, .0739, .042), TIN, BARE, 0)
@good("d9b25a", "4f7fb0", "9cb96a")
def butter(): carton(.100, .040, .062, WHITE, 0, "card", .25, lambda p, w, h, z: (p.box((w * 1.004, h * .42, .0626 * 1.004), (0, h * .52, 0), WHITE, OWN, 0), disc(p, 0, h * .52, z + .0004, .011, CREAM)))
@good("e8bd97", "c9793a")
def chicken():
    with P("body", "meat", None, 0, .55) as p:
        p.lathe([(.0006, -.085), (.030, -.078), (.052, -.045), (.060, 0), (.054, .045), (.034, .078), (.0006, .09)], WHITE, OWN, 22, (0, .050, 0), rx(pi / 2), lambda t, y: 1 + .06 * cos(t * 2) - .10 * max(0, -sin(t)) ** 8)
    for i, s in enumerate((-1, 1)):
        with P("leg%d" % (i + 1), "meat", None, 0, .55) as p: p.bar([(s * .040, .045, .010), (s * .056, .046, .045), (s * .044, .054, .085), (s * .036, .058, .112)], [.020, .030, .016, .008], tone(WHITE), OWN, 12); pebble(p, (s * .034, .059, .120), .0095, CREAM, 0, (1, 1, 1.2))
        with P("wing%d" % (i + 1), "meat", None, 0, .55) as p: p.bar([(s * .046, .058, -.045), (s * .070, .050, -.020), (s * .064, .044, .012), (s * .054, .040, -.004)], [.013, .015, .012, .005], tone(WHITE), OWN, 10)
@good("a8443a", "8a3230")
def lamb():
    with P("meat", "meat", None, 0, .55) as p: p.bar([(-.09, .050, 0), (-.06, .052, 0), (-.01, .050, .004), (.05, .040, .006), (.10, .028, .004), (.13, .022, 0)], [.018, .048, .051, .040, .022, .012], WHITE, OWN, 20)
    with P("fat", "meat", None, 0, .6) as p: p.bar([(-.075, .094, 0), (-.03, .100, .004), (.03, .086, .006), (.08, .058, .004)], [.004, .009, .009, .003], hexa("f0dccb"), 0, 10)
    with P("bone", "ceramic", None) as p: p.bar([(.11, .024, .002), (.175, .024, 0), (.185, .024, 0)], [.009, .008, .012], hexa("f2ead8"), 0, 10); p.bar([(-.105, .050, 0), (-.085, .050, 0)], [.014, .012], hexa("f2ead8"), 0, 10)
@good("8fa3ad", "c9705a", "6f8f86", "b9b5a0")
def fish():
    with P("body", "meat", None, 0, .7) as p:
        prof = [(.0008, -.15), (.012, -.142), (.026, -.115), (.036, -.07), (.038, -.02), (.031, .04), (.018, .09), (.010, .115), (.0008, .118)]
        p.lathe(prof, WHITE, OWN, 22, (0, .021, 0), rz(-pi / 2), lambda t, y: 1)
        for v in p.bm.verts: v.co.y = .021 + (v.co.y - .021) * .54
        for f in p.bm.faces:
            q = f.calc_center_median()
            if q.z > .012: f[p.col] = (.96, .95, .92); f[p.skin] = 0
    with P("fins", "meat", None, 0, .8) as p:
        for pts in (((.115, .021, 0), (.160, .024, -.034), (.146, .021, 0), (.160, .024, .034)), ((-.04, .021, -.036), (-.02, .022, -.058), (.03, .022, -.048), (.045, .021, -.026)), ((.0, .021, .034), (.012, .022, .052), (.04, .022, .044), (.04, .021, .026))):
            old = set(p.bm.faces); a = [p.bm.verts.new((x, y + .0010, z)) for x, y, z in pts]; b = [p.bm.verts.new((x, y - .0010, z)) for x, y, z in pts]
            p.bm.faces.new(a); p.bm.faces.new(b[::-1])
            for i in range(4): p.bm.faces.new((a[i], b[i], b[(i + 1) % 4], a[(i + 1) % 4]))
            p._own(set(p.bm.faces) - old, tone(WHITE, .7, .8), OWN)
        for s in (-1, 1): pebble(p, (-.120, .021 + s * .0125, -.004), .0055, BLACK, 0, (1, .4, 1))

# --- Packed food -------------------------------------------------------------------------------------------------------------------
def band(c=None):
    return lambda p, w, h, z: (sign(p, 0, h * .42, z, w * .78, h * .30, WHITE), sign(p, 0, h * .50, z + .0006, w * .62, h * .06, c or DARK), sign(p, 0, h * .40, z + .0006, w * .46, h * .035, c or DARK), disc(p, 0, h * .68, z, w * .11, c or RED))
@good("2f7d6b", "b5403f", "3f6fa8", "d9a03a")
def rice(): bag(.20, .30, .10, 2.0, "plastic", face=band())
@good("e9dcc0", "d8c9a4", "c9d2c0")
def flour(): bag(.13, .21, .085, 1.0, "card", face=lambda p, w, h, z: (sign(p, 0, h * .45, z, w * .76, h * .34, hexa("b5552e")), disc(p, 0, h * .50, z + .0006, w * .20, CREAM), sign(p, 0, h * .33, z + .0006, w * .5, h * .03, CREAM)))
@good("f4f2ec", "a8743f")
def sugar(): bag(.10, .16, .065, .5, "card", face=lambda p, w, h, z: (sign(p, 0, h * .45, z, w * .8, h * .30, hexa("d8527a")), sign(p, 0, h * .47, z + .0006, w * .6, h * .06, WHITE)))
@good("c9602a", "6f7f3a", "3a2f2a", "e0c48a")
def lentils():
    bag(.12, .17, .06, 0, "plastic", hexa("f4ecd8"), 0, face=lambda p, w, h, z: sign(p, 0, h * .66, z * .96, w * .7, h * .14, hexa("2f7d4f")))
    with P("seen", "grain", None, .5, .8) as p:
        for i in range(110): x, y = rnd.uniform(-.040, .040), rnd.uniform(.022, .088); pebble(p, (x, y, .0315 + rnd.uniform(-.0006, .0006)), .0034, tone(WHITE), OWN, (1, 1, .5), 3, 6)
@good("3f6fa8", "c23b2e", "2f7d4f")
def pasta():
    bag(.11, .22, .05, .5, "plastic", face=lambda p, w, h, z: sign(p, 0, h * .66, z * .97, w * .72, h * .16, WHITE))
    with P("window", "bread", None, 0, .7) as p:
        for i in range(9): p.bar([(-.030 + (i % 3) * .030, .040 + (i // 3) * .028, .0262), (-.018 + (i % 3) * .030, .058 + (i // 3) * .028, .0270)], [.0048, .0048], tone(hexa("e8c56a")), 0, 8)
@good("e0a03a", "7a4a8c", "3f8f6b", "c23b2e")
def cereal(): carton(.19, .29, .06, WHITE, OWN, "card", .45, lambda p, w, h, z: (sign(p, 0, h * .78, z + .0004, w * .8, h * .16, WHITE), sign(p, 0, h * .78, z + .001, w * .62, h * .07, RED), p.lathe([(.001, 0), (.052, 0), (.052, .0012), (.001, .0012)], WHITE, 0, 28, (0, h * .36, z), X90), p.lathe([(.001, 0), (.044, 0), (.044, .0018), (.001, .0018)], hexa("d9a45e"), 0, 28, (0, h * .36, z), X90)))
@good("2f6b4a", "b5403f", "d9a03a", "33506e")
def tea(): carton(.075, .10, .055, WHITE, OWN, "card", .1, lambda p, w, h, z: (sign(p, 0, h * .5, z + .0003, w * .72, h * .5, CREAM), [p.bar([(x * .004, h * .42, z + .001), (x * .010, h * .52, z + .0015), (x * .004, h * .64, z + .001)], [.0006, .0032, .0004], LEAFY, 0, 5) for x in (-1, 1)], sign(p, 0, h * .33, z + .0009, w * .5, h * .04, BRASS)))
@good("4a2f22", "8a5a34", "2c2c30")
def coffee(): bag(.10, .20, .065, .5, "plastic", face=lambda p, w, h, z: (sign(p, 0, h * .44, z, w * .72, h * .30, KRAFT), [pebble(p, (x * w * .11, h * .46, z + .002), .0085, hexa("3a2018"), 0, (.75, 1.1, .5), 5, 8, rz(.6)) for x in (-1, 0, 1)]))
@good("d8901f", "b8661a", "ecc25a")
def honey(): jar(.036, .105, WHITE, OWN, BRASS)
@good("a3263b", "d9782a", "5a2f5c")
def jam(): jar(.034, .092, WHITE, OWN, WHITE, label=CREAM, lid_slot=OWN)
@good("7f8f3a", "3a3330", "c9682a")
def pickles():
    jar(.043, .140, hexa("dfe3b8"), 0, hexa("4f7f45"), label=None)
    with P("olives", "fruit", None, 0, .75) as p:
        for i in range(60): a = i * 2.4; pebble(p, (cos(a) * .0345, .016 + (i / 60) * .082, sin(a) * .0345), .0075, tone(WHITE), OWN, (.75, 1.1, .75), 4, 7)
@good("c9a72e", "8fa33a", "e6c65a")
def oil():
    flask([(.001, 0), (.030, 0), (.034, .004), (.034, .150), (.030, .175), (.016, .205), (.0125, .225), (.0125, .250)], .0020, hexa("dfe6c8"), (WHITE, OWN), .80); cap(.0140, .244, .020, hexa("2f5f3a"))
    with P("label", "card", .0002) as p: sleeve(p, .0342, .045, .120, CREAM); sleeve(p, .0347, .100, .106, hexa("2f5f3a")); [pebble(p, (cos(a) * .035, .078, sin(a) * .035), .008, hexa("5f7a35"), 0, (.5, 1.2, .5)) for a in (pi / 2 - .15, pi / 2 + .2)]
@good("7a2f2a", "d9c98a", "e9dfc0")
def vinegar():
    flask([(.001, 0), (.026, 0), (.029, .004), (.029, .125), (.021, .160), (.011, .190), (.011, .222)], .0020, GLASS, (WHITE, OWN), .74); cap(.0125, .216, .018, RED)
    with P("label", "card", .0002) as p: sleeve(p, .0292, .030, .095, PAPER); sleeve(p, .0297, .055, .068, RED)
def can(r, h, fill, stripe=None, ribs=0):
    with P("can", "steel", .0003, fill) as p: tin(p, r, h, ribs=ribs)
    with P("label", "card", .0002) as p:
        sleeve(p, r * .990, h * .08, h * .92, WHITE, OWN)
        if stripe: sleeve(p, r * 1.000, h * .34, h * .62, stripe)
    with P("ring", "steel", None) as p: p.ring((0, h + .0008, r * .35), .010, .0013, TIN, BARE, None, 16, 5); p.box((.006, .0012, .012), (0, h + .0002, r * .62), TIN, BARE, 0)
@good("2f6fa8", "c23b2e", "2f7d4f")
def tuna(): can(.042, .036, .16)
@good("c8322b", "d98a2a", "4f7f45", "8a5a80")
def tomato_tin(): can(.037, .108, .40, CREAM)
@good("6f9a45", "d9c04a", "a3563a")
def bean_tin(): can(.037, .108, .40, hexa("2c3a4a"))
@good("c9322b", "2f5f9a", "e0a03a", "3f8f5a", "2c2c30")
def soda():
    with P("can", "steel", .00012, .33) as p: p.lathe([(.001, .004), (.022, .003), (.025, 0), (.031, .010), (.033, .014), (.033, .100), (.028, .114), (.027, .117), (.025, .114), (.001, .114)], WHITE, OWN, 30)
    with P("print", "card", .0001) as p: sleeve(p, .0331, .045, .075, WHITE); sleeve(p, .0334, .056, .064, WHITE, OWN)
    with P("ring", "steel") as p: p.box((.012, .0010, .020), (0, .1152, .004), TIN, BARE, 0)
@good("b5552e", "d9a441", "8a3230", "6b7a3a", "e6dcc0")
def spices(): jar(.022, .075, WHITE, OWN, DARK, "grain", None)
@good("f4f2ec", "d9a6a0")
def salt():
    with P("tub", "card", .0008, .5) as p: p.lathe([(.001, 0), (.034, 0), (.035, .002), (.035, .118), (.001, .118)], hexa("2f5f9a"), 0, 28)
    with P("print", "card", .0002) as p: sleeve(p, .0352, .030, .085, WHITE, OWN)
    cap(.0358, .114, .012, WHITE)
@good("d8b22e", "c23b2e", "3f8f5a", "7a4a8c")
def crisps(): bag(.15, .22, .055, .15, "plastic", face=lambda p, w, h, z: (disc(p, 0, h * .50, z * .98, w * .30, WHITE), sign(p, 0, h * .50, z * .98 + .001, w * .5, h * .09, RED), [pebble(p, (x, h * .27, z * .98), .016, hexa("ecc25a"), 0, (1, .7, .18), 4, 9) for x in (-.03, 0, .03)]))
@good("5a2f1c", "8a3a4a", "2f4a6e", "d9b45a")
def chocolate(): carton(.075, .008, .155, WHITE, OWN, "card", .1); extra_foil()
def extra_foil():
    with P("foil", "steel", .00005) as p: p.box((.070, .0066, .012), (0, .0042, .083), TIN, BARE, .0008, None, 1)
@good("d8412f", "e0a03a", "7fae3a", "d8527a")
def sweets():
    with P("jar", "glass") as p: p.lathe(pots([(.001, 0), (.044, 0), (.050, .006), (.050, .085), (.040, .100), (.040, .108)], .0024), GLASS, 0, 28)
    cap(.043, .104, .018, WHITE, OWN)
    with P("sweets", "bread", None, 0, .8) as p:
        for i in range(70): a = i * 2.4; d = .040 * (1 if i % 3 else .4); pebble(p, (cos(a) * d, .012 + (i / 70) * .072, sin(a) * d), .0078, hexa(("d8412f", "e8c23a", "5fa84a", "e07ab0", "f2efe6")[i % 5]), 0, (1, .85, 1), 4, 7)

# --- Drinks and what is ready to eat -----------------------------------------------------------------------------------------------
@good("4f93c8", "5fae8a", "e07a5a")
def water_bottle():
    out = [(.001, .003), (.024, 0), (.030, .006)]
    for i in range(5): y = .022 + i * .014; out += [(.031, y), (.0292, y + .007)]
    flask(out + [(.031, .095), (.031, .140), (.024, .165), (.013, .182), (.0125, .196)], .0006, hexa("e4f0f5"), (hexa("cfe6f0"), 0), .86); cap(.0145, .190, .016, WHITE, OWN)
    with P("label", "plastic", .0001) as p: sleeve(p, .0312, .098, .135, WHITE, OWN); sleeve(p, .0317, .112, .121, WHITE)
@good("e8862a", "a3263b", "8fae3a", "e6c23a")
def juice():
    with P("carton", "card", .0006, .3) as p: p.box((.058, .125, .040), (0, .0625, 0), WHITE, OWN, .002, None, 1); p.box((.056, .006, .038), (0, .126, 0), WHITE, 0, .001, None, 1)
    with P("print", "card", .0002) as p: sign(p, 0, .080, .0203, .046, .030, WHITE); disc(p, 0, .038, .0203, .016, WHITE); disc(p, 0, .038, .0212, .013, WHITE, OWN)
    with P("straw", "plastic", .0004) as p: p.bar([(.018, .125, .008), (.018, .150, .008), (.010, .166, .008)], .0026, WHITE, 0, 8)
@good("4a2418", "c9702a", "d9d2a0", "7a2f4a")
def cola():
    flask([(.001, .002), (.022, 0), (.027, .005), (.0285, .030), (.0255, .070), (.0285, .105), (.0250, .140), (.0125, .185), (.0120, .215)], .0022, hexa("d8e6dc"), (WHITE, OWN), .82); cap(.0140, .209, .010, RED, 0, "steel")
    with P("label", "card", .0002) as p: sleeve(p, .0287, .095, .115, WHITE); sleeve(p, .0291, .101, .109, RED)
def drink(inside, froth=None):
    with P("cup", "card", .0006) as p: p.lathe(pots([(.001, .002), (.026, .002), (.027, 0), (.038, .098), (.0395, .100)], .0008), WHITE, 0, 28)
    with P("sleeve", "card", .0008) as p: p.lathe([(.0300, .030), (.0310, .030), (.0355, .074), (.0345, .074)], WHITE, OWN, 28, closed=True)
    with P("drink", "liquid", None, 0, .8) as p: p.lathe([(.001, .004), (.025, .004), (.0355, .088), (.001, .088)], inside, 0, 26)
    with P("lid", "plastic", .0008) as p: p.lathe([(.0400, .097), (.0410, .098), (.0405, .104), (.036, .108), (.034, .104), (.001, .104)], froth or DARK, 0, 28)
@good("9a6a42", "2f4a3f", "b5403f")
def coffee_cup(): drink(hexa("3a2014"))
@good("c9322b", "2f7d6b", "e6d9b8")
def mint_tea():
    with P("glass", "glass") as p: p.lathe(pots([(.001, 0), (.024, 0), (.027, .004), (.026, .040), (.032, .085)], .0020), GLASS, 0, 28)
    with P("tea", "liquid", None, 0, .8) as p: p.lathe([(.001, .006), (.0235, .006), (.0225, .040), (.0265, .068), (.001, .068)], hexa("b8752a"), 0, 26)
    with P("band", "ceramic", .0003) as p: sleeve(p, .0272, .052, .058, WHITE, OWN)
    with P("mint", "fruit", None, 0, .8) as p:
        for i in range(7): a = i * 2.4; p.bar([(cos(a) * .004, .066, sin(a) * .004), (cos(a) * .012, .084, sin(a) * .012), (cos(a) * .019, .092, sin(a) * .019)], [.0018, .0068, .0006], tone(LEAFY), 0, 5)
@good("f0dfc0", "8a4a3a", "e79ab0", "a9cf9a")
def ice_cream():
    with P("cone", "bread", None, 0, .6) as p:
        p.lathe([(.002, 0), (.026, .100), (.028, .104), (.024, .104), (.001, .098)], hexa("d9a45e"), 0, 20)
        for i in range(10):
            for s in (-1, 1): p.bar([(cos(tau * i / 10 + s * v * .9) * (.002 + .0245 * v), .100 * v, sin(tau * i / 10 + s * v * .9) * (.002 + .0245 * v)) for v in (.12, .4, .7, 1)], .0009, hexa("b87f3e"), 0, 4)
    for i, (y, r) in enumerate(((.116, .031), (.150, .026))):
        with P("scoop%d" % (i + 1), "fruit", None, 0, .7) as p: p.lathe([(max(.0005, sin(pi * k / 9) * r), y - cos(pi * k / 9) * r) for k in range(10)], tone(WHITE, .95, 1.02), OWN, 22, shape=lambda t, yy: 1 + .035 * sin(t * 7 + yy * 200))
@good("d9ae6a", "8f5f38")
def sandwich():
    for n, y, h in (("bread1", 0, .016), ("bread2", .040, .016)):
        with P(n, "bread", None, 0, .7) as p: slab(p, y, h, tone(WHITE), OWN, .062)
    for n, y, h, c, of, w in (("salad", .016, .006, LEAFY, "fruit", .067), ("cheese", .022, .004, hexa("e8bf4a"), "fruit", .064), ("tomato", .026, .006, RED, "fruit", .060), ("meat", .032, .008, hexa("a8604a"), "meat", .062)):
        with P(n, of, None, 0, .7) as p: slab(p, y, h, c, 0, w)
def slab(p, y, h, c, slot, w):
    """Half a sandwich: a triangle with round corners."""
    old = set(p.bm.faces); pts = [(-w, -w * .5), (w, -w * .5), (0, w * .62)]; ring = []
    for i, a in enumerate(pts):
        for k in range(4): t = (k / 3 - .5) * 2.0 + math.atan2(a[1], a[0]); ring.append((a[0] * .88 + cos(t) * w * .12, a[1] * .88 + sin(t) * w * .12 + rnd.uniform(-.0006, .0006)))
    ring.sort(key=lambda q: math.atan2(q[1], q[0])); lo = [p.bm.verts.new((x, y, z)) for x, z in ring]; hi = [p.bm.verts.new((x, y + h, z)) for x, z in ring]; n = len(ring)
    p.bm.faces.new(lo); p.bm.faces.new(hi[::-1])
    for i in range(n): p.bm.faces.new((lo[i], hi[i], hi[(i + 1) % n], lo[(i + 1) % n]))
    p._own(set(p.bm.faces) - old, c, slot)
@good("e0c08a", "c99a5a")
def kebab():
    with P("wrap", "bread", None, 0, .6) as p: p.lathe([(.001, .0), (.020, .004), (.027, .06), (.033, .13), (.034, .165), (.030, .166), (.001, .150)], WHITE, OWN, 22, (0, .033, -.085), rx(pi / 2), uneven(.05))
    with P("filling", "meat", None, 0, .7) as p:
        for i in range(22): a = i * 2.4; d = .025 * math.sqrt(i / 22); pebble(p, (cos(a) * d, .033 + sin(a) * d, .080 + rnd.uniform(-.004, .008)), .0085, hexa(("8a4a30", "6f9a45", "c8322b", "f0e8d8")[i % 4]), 0, (1, 1, .8), 4, 7)
    with P("paper", "card", .0002) as p: p.lathe([(.022, -.006), (.030, .06), (.0355, .100), (.0350, .100), (.0295, .06), (.0215, -.004)], PAPER, 0, 22, (0, .033, -.085), rx(pi / 2), uneven(.03, 3), closed=True)
def dish(food, of="fruit", wide=.105, deep=.035):
    with P("bowl", "ceramic", .0035) as p: p.lathe(pots([(.001, .004), (.040, .004), (.042, 0), (.046, .004), (wide * .85, deep * .6), (wide, deep), (wide * 1.01, deep * 1.05)], .0035), CREAM, 0, 36)
    with P("rim", "ceramic", .0004) as p: p.lathe([(wide * .93, deep * .82), (wide * .99, deep * 1.045), (wide * .985, deep * 1.06), (wide * .925, deep * .84)], WHITE, OWN, 36, closed=True)
    with P("food", of, None, 0, .7) as p: food(p, wide, deep)
def broth(c, bits, many=20):
    def f(p, w, h):
        p.lathe([(.001, .010), (w * .5, .010), (w * .86, h * .72), (.001, h * .74)], c, 0, 32)
        for i in range(many): a = i * 2.4; d = w * .74 * math.sqrt(i / many); pebble(p, (cos(a) * d, h * .74, sin(a) * d), rnd.uniform(.006, .011), tone(hexa(bits[i % len(bits)])), 0, (1, .5, 1.2), 4, 7, ry(a))
    return f
def on_rice(top):
    def f(p, w, h):
        p.lathe([(.001, .010), (w * .5, .010), (w * .88, h * .85), (w * .6, h * 1.15), (.001, h * 1.35)], hexa("f2ead2"), 0, 30, shape=uneven(.03))
        for i in range(120): a = i * 2.4; d = w * .84 * math.sqrt(i / 120); y = h * (1.35 - .50 * (d / w / .88) ** 1.6); pebble(p, (cos(a) * d, y, sin(a) * d), .0028, tone(hexa("f8f2e0" if i % 5 else "e0b040")), 0, (1, .8, 2.4), 3, 5, ry(i))
        top(p, h * 1.35)
    return f
@good("2f7d6b", "33608c", "b5552e")
def lentil_soup(): dish(broth(hexa("c98a35"), ("e0a84a", "4f7f35", "c9782a")), "liquid")
@good("b5552e", "2f7d6b", "33608c")
def lamb_stew(): dish(broth(hexa("7a3a20"), ("6b3a24", "d9862e", "8a4a2c", "4f7f35")), "meat")
@good("33608c", "b5552e")
def shakshuka(): dish(lambda p, w, h: (broth(hexa("b8361f"), ("c8402a", "4f7f35", "d9602e"))(p, w, h), [(p.lathe([(.001, h * .80), (.022, h * .78), (.018, h * .88), (.001, h * .92)], hexa("f6f1e4"), 0, 14, (x, 0, z), None, uneven(.08, x * 90)), pebble(p, (x, h * .92, z), .0095, hexa("eda62a"), 0, (1, .6, 1))) for x, z in ((-.035, .01), (.035, .02), (0, -.04))]))
@good("33608c", "2f7d6b")
def omelette(): dish(lambda p, w, h: (p.bar([(-.070, h * .62, 0), (-.045, h * .75, .006), (0, h * .80, .012), (.045, h * .75, .006), (.070, h * .62, 0)], [.006, .024, .028, .024, .006], hexa("e9bd4a"), 0, 14), [pebble(p, (rnd.uniform(-.05, .05), h * .80 + .026, rnd.uniform(-.002, .022)), .0035, LEAFY, 0, (1, .5, 1.4), 3, 6) for _ in range(12)]), "fruit", .115, .020)
@good("2f7d6b", "b5552e")
def chicken_rice(): dish(on_rice(lambda p, y: [(p.bar([(x, y + .006, z - .02), (x * 1.1, y + .010, z), (x * 1.1, y + .010, z + .035), (x, y + .008, z + .062)], [.010, .019, .010, .005], hexa("b8702e"), 0, 12), pebble(p, (x, y + .008, z + .068), .007, CREAM)) for x, z in ((-.024, -.01), (.024, .0))]), "meat", .115)
@good("33608c", "2f7d6b")
def fish_rice(): dish(on_rice(lambda p, y: (p.bar([(-.065, y + .004, 0), (-.035, y + .010, 0), (.01, y + .012, 0), (.045, y + .008, 0), (.060, y + .006, 0)], [.004, .017, .019, .009, .004], hexa("c98f52"), 0, 14), [p.lathe([(.001, 0), (.013, 0), (.013, .003), (.001, .003)], hexa("f0d24a"), 0, 14, (x, y + .010, .034), rx(.7)) for x in (-.02, .015)])), "meat", .115)
@good("2f7d6b", "c9a24a")
def salad(): dish(lambda p, w, h: [p.lathe(*(([(.001, 0), (.014, 0), (.014, .003), (.001, .003)], hexa(("d63a2b", "bcd48a", "e9e3f0")[i % 3]), 0, 14) if i % 4 == 0 else ([(.001, .004), (.020, .000), (.024, .007), (.021, .008), (.001, .007)], tone(LEAFY, .8, 1.4), 0, 9)), at=(cos(i * 2.4) * w * .72 * math.sqrt(i / 44), h * .55 + .020 * (1 - i / 44) + .003 * (i % 3), sin(i * 2.4) * w * .72 * math.sqrt(i / 44)), turn=rx(rnd.uniform(-.7, .7)) @ rz(rnd.uniform(-.6, .6))) for i in range(44)])

# --- For the house -----------------------------------------------------------------------------------------------------------------
@good("e9d9b0", "9fc7a8", "d9a3b0", "f2f0ea")
def soap():
    with P("bar", "plastic", None, 0, .8) as p: p.box((.080, .024, .052), (0, .012, 0), WHITE, OWN, .009, None, 3); p.box((.050, .0012, .026), (0, .0238, 0), WHITE, OWN, .0004, None, 1)
    with P("paper", "card", .0002) as p: p.box((.032, .0256, .0536), (.018, .0126, 0), WHITE, 0, .008, None, 2)
@good("3f8fd6", "5fae6a", "e07a9a", "e8b23a")
def detergent():
    with P("bottle", "plastic", .0016, 1.0) as p:
        p.lathe([(.001, 0), (.045, 0), (.052, .006), (.054, .080), (.048, .150), (.026, .200), (.018, .212), (.018, .226), (.001, .226)], WHITE, OWN, 28, shape=lambda t, y: 1 - .34 * sin(t) ** 2 if y < .19 else 1)
        p.tube([(.040, .185, 0), (.062, .175, 0), (.066, .140, 0), (.050, .105, 0)], .0085, WHITE, OWN, 10)
    cap(.0215, .222, .032, RED)
    with P("label", "card", .0002) as p: sign(p, 0, .080, .0362, .060, .075, WHITE); disc(p, 0, .092, .0372, .018, WHITE, OWN); sign(p, 0, .060, .0370, .044, .008, RED)
@good("e8c23a", "e07a9a", "7fb5d8")
def sponge():
    for i in range(2):
        with P("foam%d" % (i + 1), "card", None, 0, .7) as p: p.box((.095, .026, .062), ((-.004, .006)[i], .013 + i * .036, (.002, -.004)[i]), WHITE, OWN, .004, ry((.05, -.12)[i]), 2); [pebble(p, ry((.05, -.12)[i]) @ Vector((rnd.uniform(-.040, .040), .0262 + i * .036, rnd.uniform(-.026, .026))), .0025, tone(WHITE, .6, .7), OWN, (1, .25, 1), 3, 6) for _ in range(16)]
        with P("rough%d" % (i + 1), "cloth", None, 0, .7) as p: p.box((.095, .009, .062), ((-.004, .006)[i], .0305 + i * .036, (.002, -.004)[i]), hexa("2f7d4f"), CLOTH, .002, ry((.05, -.12)[i]), 1)
@good("3f6f8c", "c23b2e", "4f8a4f", "b8bcc0")
def bucket():
    with P("bucket", "plastic", .0022) as p: p.lathe([(.001, .004), (.095, .004), (.097, 0), (.102, .002), (.130, .225), (.137, .226), (.138, .236), (.134, .238), (.126, .236), (.098, .010), (.001, .010)], WHITE, OWN, 40)
    with P("bail", "steel") as p: p.bar([(-.139, .215, 0), (-.146, .225, .010)] + [(cos(pi - pi * i / 12) * .143, .225 + .02, .010 + sin(pi * i / 12) * .135) for i in range(1, 12)] + [(.146, .225, .010), (.139, .215, 0)], .0022, STEEL, BARE, 7)
    with P("grip", "plastic") as p: p.bar([(-.045, .2455, .138), (0, .2455, .146), (.045, .2455, .138)], [.007, .008, .007], WHITE, 0, 10)
@good("c23b2e", "2f7d6b", "33506e")
def broom():
    with P("stick", "wood") as p: p.bar(line((0, .14, 0), (0, 1.28, 0), 5), [.0115, .0118, .0118, .0115, .0100], PINE, WOOD, 14)
    with P("head", "wood") as p: p.box((.26, .035, .055), (0, .115, 0), WHITE, OWN, .008); p.lathe([(.017, .125), (.019, .130), (.015, .165), (.012, .170)], WHITE, OWN, 16)
    with P("hair", "plastic", None, 0, .5) as p:
        for i in range(26):
            for j in range(5): x, z = -.120 + i * .0096, -.020 + j * .010; p.bar([(x, .100, z), (x * 1.08 + rnd.uniform(-.003, .003), 0, z * 1.5 + rnd.uniform(-.003, .003))], [.0036, .0026], tone(hexa("c9a24a")), 0, 4)
@good("b98a58", "3f6f8c")
def brush():
    with P("back", "wood") as p: p.box((.165, .020, .055), (0, .040, 0), WHITE, OWN + WOOD * 0, .009, None, 3)
    with P("bristles", "plastic", None, 0, .5) as p:
        for i in range(15):
            for j in range(5): x, z = -.070 + i * .010, -.018 + j * .009; p.bar([(x, .031, z), (x * 1.06, 0, z * 1.2)], [.0038, .0030], tone(CREAM), 0, 5)
def pot(r, h, y=0., n="", slot=OWN):
    with P("pot" + n, "steel", None) as p: p.lathe([(.001, y), (r * .95, y), (r, y + .006), (r, y + h - .004), (r * 1.03, y + h), (r * .985, y + h), (r * .975, y + .008), (.001, y + .004)], WHITE, slot + 0, 36)
    with P("ears" + n, "steel") as p: [p.bar([(s * r * .99, y + h * .72, -.022), (s * (r + .024), y + h * .74, -.016), (s * (r + .024), y + h * .74, .016), (s * r * .99, y + h * .72, .022)], .0034, STEEL, BARE, 7) for s in (-1, 1)]
@good("b8bcc0", "8a3a2f", "33506e", "3a3f44")
def pots_():
    pot(.105, .095, 0, "1"); pot(.080, .070, .1015, "2")
    with P("lid", "steel", None) as p: p.lathe([(.083, .1712), (.085, .174), (.060, .186), (.012, .191), (.012, .195), (.001, .195)], WHITE, OWN, 32, bare=True); p.wall = .0012
    with P("knob", "plastic") as p: p.lathe([(.006, .190), (.006, .200), (.015, .206), (.015, .213), (.001, .217)], BLACK, 0, 16)
@good("1f7a78", "b5552e", "33608c", "d9a441")
def plates():
    for i in range(4):
        with P("plate%d" % (i + 1), "ceramic", None, 0, .7) as p: y = i * .0085; p.lathe([(.001, y + .002), (.060, y + .002), (.062, y), (.068, y + .002), (.118, y + .016), (.121, y + .019), (.117, y + .020), (.066, y + .007), (.001, y + .006)], CREAM, 0, 40); p.lathe([(.098, y + .0150), (.112, y + .0186), (.1118, y + .0194), (.0978, y + .0158)], WHITE, OWN, 40, closed=True)
@good("33608c", "1f7a78", "c9602a", "efe9dc")
def bowl():
    with P("bowl", "ceramic") as p: p.lathe(pots([(.001, .006), (.034, .006), (.036, 0), (.040, .005), (.068, .030), (.082, .068)], .0036), WHITE, OWN, 36)
    with P("bands", "ceramic", .0003) as p: p.lathe([(.0745, .046), (.0750, .046), (.0785, .056), (.0780, .056)], CREAM, 0, 36, closed=True)
@good("c23b2e", "33506e", "e6dcc0", "2f7d6b", "3a3f44")
def mug():
    with P("mug", "ceramic") as p: p.lathe(pots([(.001, .003), (.034, .003), (.036, 0), (.040, .004), (.041, .092)], .0036), WHITE, OWN, 32); p.bar([(.039, .076, 0), (.058, .078, 0), (.069, .062, 0), (.068, .040, 0), (.056, .024, 0), (.039, .022, 0)], [.0055, .0048, .0046, .0046, .0048, .0055], WHITE, OWN, 10)
@good("dfeaea", "9fc3cf", "cfa6b0")
def glasses():
    for i, (x, z) in enumerate(((-.040, .020), (.040, .020), (0, -.050))):
        with P("abc"[i], "glass") as p: p.lathe(pots([(.001, 0), (.028, 0), (.030, .003), (.034, .100)], .0020), WHITE, OWN, 26, (x, 0, z))
@good("b8bcc0", "b5752e", "33506e", "c23b2e")
def kettle():
    with P("body", "steel", .0010) as p: p.lathe([(.001, 0), (.082, 0), (.088, .008), (.086, .050), (.070, .095), (.046, .118), (.044, .122), (.001, .122)], WHITE, OWN, 36); p.bar([(.070, .040, 0), (.098, .062, 0), (.112, .092, 0), (.126, .108, 0)], [.018, .013, .0095, .0085], WHITE, OWN, 12)
    with P("lid", "steel", .0010) as p: p.lathe([(.0445, .122), (.040, .130), (.012, .138), (.001, .139)], WHITE, OWN, 28, bare=True)
    with P("handle", "plastic") as p: p.bar([(.052, .118, 0), (.056, .165, 0), (.030, .190, 0), (-.030, .190, 0), (-.056, .165, 0), (-.052, .118, 0)], [.006, .007, .010, .010, .007, .006], BLACK, 0, 12); p.lathe([(.005, .137), (.005, .145), (.011, .149), (.011, .155), (.001, .158)], BLACK, 0, 14)
@good("c9b06a", "c9ccce", "8a5a34")
def teapot():
    with P("body", "steel", .0010) as p: p.lathe([(.001, .004), (.032, 0), (.036, .006), (.058, .030), (.062, .055), (.050, .082), (.030, .098), (.030, .104), (.001, .104)], WHITE, OWN, 32); p.bar([(.052, .040, 0), (.078, .058, 0), (.086, .086, 0), (.100, .104, 0)], [.011, .008, .0055, .005], WHITE, OWN, 10); p.bar([(-.050, .078, 0), (-.082, .088, 0), (-.092, .062, 0), (-.078, .036, 0), (-.056, .034, 0)], .0042, WHITE, OWN, 8)
    with P("lid", "steel", .0010) as p: p.lathe([(.0315, .104), (.030, .110), (.014, .126), (.006, .134), (.007, .140), (.005, .148), (.001, .152)], WHITE, OWN, 24, bare=True)
@good("6b4a30", "2c2c30", "b5403f")
def knives():
    with P("block", "wood") as p: p.box((.095, .150, .080), (0, .090, -.01), OAK, WOOD, .006, rx(-.30)); p.box((.095, .018, .110), (0, .009, 0), OAK, WOOD, .004)
    for i in range(4):
        with P("knife%d" % (i + 1), "plastic") as p: x = -.033 + i * .022; m = Matrix.Translation((x, .090, -.01)) @ rx(-.30); p.box((.013, .075, .022), m @ Vector((0, .115, .012 * (i % 2) - .006)), WHITE, OWN, .004, rx(-.30))
        with P("blade%d" % (i + 1), "steel") as p: p.box((.0022, .010, .020), m @ Vector((0, .080, .012 * (i % 2) - .006)), STEEL, BARE, 0, rx(-.30))
@good("c79b66", "8a5f38", "a8743f")
def cutting_board():
    with P("board", "wood") as p: p.box((.22, .018, .32), (0, .009, 0), WHITE, OWN, .006); p.bar([(-.030, .009, .160), (-.022, .009, .200), (.022, .009, .200), (.030, .009, .160)], .009, WHITE, OWN, 10); [p.box((.0014, .0186, .318), (x, .0092, 0), tone(WHITE, .7, .8), OWN, 0) for x in (-.055, 0, .055)]
@good("f0e4c4", "b5403f", "5f7f9a", "8f9a5a")
def candles():
    for i, (x, z, h) in enumerate(((-.030, 0, .085), (.030, .010, .110), (.002, .048, .060))):
        with P("candle%d" % (i + 1), "plastic", None, 0, .8) as p: p.lathe([(.001, 0), (.021, 0), (.022, .002), (.022, h - .003), (.019, h), (.008, h - .004), (.001, h - .004)], tone(WHITE), OWN, 22, (x, 0, z)); p.bar([(x + .0205, h - .004, z + .008), (x + .0215, h - .020, z + .008), (x + .0215, h - .030, z + .008)], [.0025, .003, .0036], tone(WHITE), OWN, 7)
        with P("wick%d" % (i + 1), "cloth") as p: p.bar([(x, h - .005, z), (x + .001, h + .009, z)], .0010, BLACK, 0, 5)
@good("b08a42", "3a3f44", "8f9a9a")
def lantern():
    with P("frame", "steel", None) as p:
        for y, r in ((.0, .060), (.150, .052)): p.lathe([(.001, y), (r, y), (r + .004, y + .004), (r, y + .012), (.001, y + .012)], WHITE, OWN, 6)
        for i in range(6): t = tau * i / 6; p.bar([(cos(t) * .056, .008, sin(t) * .056), (cos(t) * .050, .155, sin(t) * .050)], .0032, WHITE, OWN, 6)
        p.lathe([(.050, .162), (.030, .185), (.012, .200), (.006, .212), (.001, .213)], WHITE, OWN, 6, bare=True); p.ring((0, .224, 0), .013, .0020, WHITE, OWN, X90, 18, 6)
        for i in range(6): t = tau * (i + .5) / 6; [p.ring((cos(t) * .0475, .055 + k * .05, sin(t) * .0475), .014, .0011, WHITE, OWN, ry(-t) @ Z90, 12, 4) for k in range(2)]
    with P("glass", "glass", .0012) as p: p.lathe([(.047, .012), (.0425, .150)], hexa("ecc27a"), 0, 6, bare=True)
    with P("candle", "plastic", None, 0, .9) as p: p.lathe([(.001, .012), (.017, .012), (.017, .070), (.001, .070)], CREAM, 0, 18)
def weave(r0, r1, h, hoops, c0=WHITE, slot=OWN):
    n = 22
    for j in range(hoops):
        v = j / (hoops - 1); r = r0 + (r1 - r0) * v; y = .010 + (h - .016) * v; t = .5 * h / hoops
        yield [(cos(tau * i / n) * (r + (.0035 if (i + j) % 2 else -.0035)), y, sin(tau * i / n) * (r + (.0035 if (i + j) % 2 else -.0035))) for i in range(n + 1)], t
@good("c49a5e", "8f6636", "d9c08a")
def basket():
    with P("weave", "card", None, 0, .5) as p:
        for i, (path, t) in enumerate(weave(.105, .140, .155, 11)): p.bar(path, t * .95, tone(WHITE, .85, 1.05), OWN, 6)
        p.lathe([(.001, 0), (.106, 0), (.106, .008), (.001, .008)], tone(WHITE), OWN, 26)
    with P("staves", "wood") as p: [p.bar([(cos(t) * .105, .004, sin(t) * .105), (cos(t) * .141, .158, sin(t) * .141)], .0036, tone(BROWN), 0, 6) for t in [tau * i / 11 for i in range(11)]]
    with P("handle", "wood") as p: p.bar([(cos(pi * i / 14) * .141, .150 + sin(pi * i / 14) * .135, 0) for i in range(15)], .0065, tone(WHITE), OWN, 8); p.ring((0, .158, 0), .141, .0065, WHITE, OWN, None, 28, 7)
@good("f4ecc8", "cfe3f2", "f2c98a")
def bulb():
    carton(.066, .105, .066, WHITE, 0, "card", 0, lambda p, w, h, z: (sign(p, 0, h * .5, z + .0004, w * .8, h * .75, hexa("2f5f9a")), disc(p, 0, h * .58, z + .001, .020, WHITE, OWN), sign(p, 0, h * .33, z + .001, .016, .014, TIN)))
    with P("glass", "glass", .0008) as p: p.lathe([(.013, .030), (.016, .042), (.029, .066), (.030, .080), (.022, .098), (.001, .105)], WHITE, OWN, 24, (.066, 0, .006), bare=True)
    with P("socket", "steel", .0010) as p: p.lathe([(.001, 0), (.006, .001), (.013, .006)] + [q for i in range(4) for q in ((.0135, .009 + i * .005), (.0120, .0115 + i * .005))] + [(.0135, .030)], TIN, BARE, 20, (.066, 0, .006))
@good("8a8f94", "2c2c30", "c9a24a", "e9e6dc")
def tape():
    with P("tape", "plastic") as p: p.lathe([(.040, 0), (.054, 0), (.055, .002), (.055, .046), (.054, .048), (.040, .048)], WHITE, OWN, 40, closed=True); p.box((.018, .046, .0006), (.012, .024, .0551), tone(WHITE, .8, .9), OWN, 0, ry(.2))
    with P("core", "card") as p: p.lathe([(.037, .001), (.040, .001), (.040, .047), (.037, .047)], KRAFT, 0, 40, closed=True)
@good("3f6f8c", "c23b2e", "2f7d4f")
def screws():
    with P("tub", "plastic", .0014) as p: p.lathe(pots([(.001, 0), (.036, 0), (.038, .003), (.040, .034)], .0014), WHITE, OWN, 28)
    with P("screws", "steel", None, .12, .7) as p:
        for i in range(46):
            a, d = i * 2.4, .031 * math.sqrt(i / 46); m = Matrix.Translation((cos(a) * d, .026 + .008 * (i % 3) * (1 - i / 60), sin(a) * d)) @ ry(rnd.uniform(0, 6)) @ rx(pi / 2 + rnd.uniform(-.35, .35))
            on(p, m, lambda: p.lathe([(.0004, -.010), (.0013, -.007), (.0015, .007), (.0032, .0095), (.0032, .0102), (.0004, .0102)], BRASS if i % 4 == 0 else STEEL, BARE, 6))
@good("c23b2e", "33506e", "e0a03a", "3a3f44")
def toolbox():
    with P("box", "steel", .0012) as p: p.box((.40, .150, .185), (0, .077, 0), WHITE, OWN, .006); [p.box((.40, .004, .187), (0, y, 0), tone(WHITE, .8, .85), OWN, .001, None, 1) for y in (.030, .120)]
    with P("lid", "steel", .0012) as p: p.box((.404, .040, .190), (0, .174, 0), WHITE, OWN, .010); p.box((.404, .003, .191), (0, .1535, 0), BLACK, 0, 0)
    with P("handle", "plastic") as p: p.bar([(-.075, .192, 0), (-.070, .222, 0), (.070, .222, 0), (.075, .192, 0)], [.007, .009, .009, .007], BLACK, 0, 10)
    with P("locks", "steel") as p: [(p.box((.032, .046, .006), (x, .150, .0955), STEEL, BARE, .0015), p.box((.022, .016, .010), (x, .140, .099), STEEL, BARE, .002)) for x in (-.115, .115)]
@good("c23b2e", "3f8fd6", "e8c23a", "f2f0ea", "4f8a4f")
def paint():
    with P("can", "steel", .0005, 2.0) as p: tin(p, .078, .170, TIN, BARE, 36)
    with P("label", "card", .0002) as p: sleeve(p, .0773, .025, .140, PAPER, 0, 36); sleeve(p, .0779, .050, .105, WHITE, OWN, 36)
    with P("lid", "steel", .0006) as p: p.lathe([(.001, .168), (.058, .168), (.061, .165), (.064, .168), (.064, .172), (.061, .170), (.058, .172), (.001, .172)], TIN, BARE, 36)
    with P("bail", "steel") as p: p.bar([(cos(pi * i / 14) * .081, .120 - sin(pi * i / 14) * .060, .004 + sin(pi * i / 14) * .078) for i in range(15)], .0017, STEEL, BARE, 6)
    with P("drip", "plastic", .0005) as p: p.bar([(.030, .1725, .062), (.034, .1660, .0772), (.034, .140, .0782), (.034, .120, .0784)], [.006, .006, .0045, .0055], WHITE, OWN, 8)
@good("c9a873", "3f6f8c", "c9602a")
def rope():
    with P("coil", "cloth", None, .8, .5) as p:
        for i in range(6):
            r = .112 + .010 * (i % 2); n = 40; y = .010 + i * .0165
            for s in range(3): p.bar([(cos(tau * k / n) * (r + cos(k * .9 + s * tau / 3) * .0045), y + sin(k * .9 + s * tau / 3) * .0045, sin(tau * k / n) * (r + cos(k * .9 + s * tau / 3) * .0045)) for k in range(n + 1)], .0050, tone(WHITE), OWN, 5)
    with P("tie", "cloth", None, 0, .5) as p: [p.ring((.117, y, 0), .012 + 0 * i, .0045, tone(WHITE), OWN, X90, 10, 5) for i, y in enumerate((.018, .034, .050, .066, .082))]
@good("a87a48", "2c2c30", "c9602a")
def hammer():
    with P("handle", "wood") as p: p.box((.030, .024, .29), (0, .014, .04), WHITE, OWN, .008)
    with P("head", "steel") as p:
        p.box((.040, .030, .032), (0, .016, -.115), hexa("7f868b"), BARE, .003); p.bar([(.018, .016, -.115), (.046, .016, -.115), (.050, .016, -.115), (.062, .016, -.115)], [.010, .010, .0145, .0140], hexa("9aa0a5"), BARE, 16)
        for z in (-.010, .010): p.bar([(-.018, .018, -.115 + z * .6), (-.045, .019, -.115 + z), (-.072, .010, -.115 + z * 1.2)], [.008, .0065, .0018], hexa("7f868b"), BARE, 8)
@good("c23b2e", "e0a03a", "33506e")
def screwdriver():
    for i in range(2):
        with P("grip%d" % (i + 1), "plastic") as p: z, x = .055, -.022 + i * .044; p.lathe([(.001, 0), (.010, .001), (.0140, .010), (.0140, .070), (.010, .085), (.0075, .092), (.001, .092)], WHITE, OWN, 24, (x, .014, z + .06), rx(-pi / 2), lambda t, y: 1 - .10 * abs(cos(t * 3)) ** 4)
        with P("rod%d" % (i + 1), "steel") as p: p.bar([(x, .014, .025), (x, .012, -.075), (x, .010, -.092)], [.0034, .0034, .0012 if i else .0024], STEEL, BARE, 10)
@good("9aa0a5", "6f767c")
def spanner():
    with P("tool", "steel") as p:
        p.box((.018, .008, .150), (0, .005, 0), WHITE, OWN + BARE * 0, .003)
        p.lathe([(.0085, -.005), (.0155, -.005), (.0165, 0), (.0155, .005), (.0085, .005)], WHITE, OWN, 24, (0, .006, .085), None, closed=True)
        for s in (-1, 1): p.bar([(s * .006, .006, -.072), (s * .017, .006, -.084), (s * .016, .006, -.104), (s * .009, .006, -.110)], [.007, .0065, .0055, .003], WHITE, OWN, 8)
@good("b08a42", "9aa0a5", "3f6f8c")
def padlock():
    with P("body", "steel") as p: p.box((.045, .038, .018), (0, .019, 0), WHITE, OWN, .004)
    with P("bow", "steel") as p: p.bar([(-.015, .034, 0), (-.015, .052, 0)] + [(cos(pi - pi * i / 10) * .015, .054 + sin(pi * i / 10) * .015, 0) for i in range(11)] + [(.015, .034, 0)], .0036, TIN, BARE, 10)
    with P("keys", "steel") as p: [(p.ring((x, .0022, .034), .0085, .0022, BRASS, BARE, None, 14, 6), p.box((.006, .0022, .026), (x, .0022, .054), BRASS, BARE, 0), p.box((.0035, .0022, .012), (x + .004, .0022, .058), BRASS, BARE, 0)) for x in (-.012, .012)]
@good("c23b2e", "2f7d4f", "3a3f44")
def jerrycan():
    with P("can", "plastic", .0030, 0, .5) as p:
        p.box((.235, .290, .125), (0, .147, 0), WHITE, OWN, .020, None, 3)
        for s in (-1, 1): p.bar([(-.085, .060, s * .061), (.085, .235, s * .061)], .005, WHITE, OWN, 8); p.bar([(.085, .060, s * .061), (-.085, .235, s * .061)], .005, WHITE, OWN, 8)
        for z in (-.034, 0, .034): p.bar([(-.060, .288, z), (-.052, .315, z), (.045, .315, z), (.055, .288, z)], .0085, WHITE, OWN, 8)
    with P("cap", "plastic", .0025) as p: p.lathe([(.021, 0), (.024, .002), (.024, .024), (.020, .028), (.001, .028)], BLACK, 0, 20, (.090, .285, 0), rz(-.5), bare=True)
@good("33506e", "c23b2e")
def tyre_kit():
    carton(.17, .055, .11, WHITE, OWN, "card", .5, None)
    with P("print", "card", .0002) as p: p.box((.12, .0008, .07), (0, .0556, 0), WHITE, 0, 0); p.lathe([(.016, .0560), (.027, .0560), (.027, .0572), (.016, .0572)], RUBBER, 0, 28, closed=True)
    with P("tube", "rubber", .0006) as p: p.bar([(.110, .010, -.05), (.110, .010, .04), (.106, .010, .052), (.104, .010, .050)], [.0095, .0095, .007, .002], RUBBER, 0, 12)
@good("c9322b", "2f7d4f")
def first_aid():
    with P("case", "plastic", .0025, .4) as p: p.box((.240, .085, .165), (0, .0435, 0), WHITE, 0, .010, None, 2); p.box((.242, .003, .167), (0, .046, 0), hexa("9aa0a5"), 0, 0)
    with P("cross", "plastic", .0006) as p: p.box((.070, .0014, .022), (0, .0866, 0), WHITE, OWN, 0); p.box((.022, .0015, .070), (0, .0866, 0), WHITE, OWN, 0); p.lathe([(.0008, 0), (.001, .001)], WHITE, OWN, 6)
    with P("handle", "plastic") as p: p.bar([(-.040, .046, .083), (-.036, .046, .108), (.036, .046, .108), (.040, .046, .083)], .006, hexa("9aa0a5"), 0, 9); [p.box((.022, .024, .005), (x, .046, .0835), hexa("9aa0a5"), 0, .001) for x in (-.080, .080)]

# --- Cloth, leather, what one wears -------------------------------------------------------------------------------------------------
@good("8a3a4a", "2f6b5c", "d9a441", "33506e", "e6dcc0")
def cloth():
    with P("core", "card", .002) as p: p.lathe([(.018, -.33), (.022, -.33), (.022, .33), (.018, .33)], KRAFT, 0, 18, (0, .070, 0), rz(pi / 2), closed=True)
    with P("roll", "cloth", None, 0, .6) as p:
        old = set(p.bm.faces); n = 90; rows = []
        for x in (-.30, .30): rows.append([p.bm.verts.new((x, .070 + sin(tau * i / 30) * (.024 + .045 * i / n), cos(tau * i / 30) * (.024 + .045 * i / n))) for i in range(n + 1)] + [p.bm.verts.new((x, y, z)) for y, z in ((.040, .073), (.010, .080), (.0015, .105), (.0015, .150))])
        for i in range(len(rows[0]) - 1): p.bm.faces.new((rows[0][i], rows[1][i], rows[1][i + 1], rows[0][i + 1]))
        p._own(set(p.bm.faces) - old, WHITE, CLOTH + OWN); p.wall = None; p.extra = 2.6
        p.lathe([(.0240, -.300), (.0685, -.300)], tone(WHITE, .8, .85), CLOTH + OWN, 30, (0, .070, 0), rz(pi / 2), bare=True); p.lathe([(.0240, .300), (.0685, .300)], tone(WHITE, .8, .85), CLOTH + OWN, 30, (0, .070, 0), rz(pi / 2), bare=True)
def folded(w, d, h, layers, c=WHITE, slot=CLOTH + OWN, y=0.):
    """Cloth laid together: round at the fold, the edges behind."""
    for i in range(layers):
        with P("fold%d" % (i + 1) if y == 0 else "fold%d_%d" % (i + 1, int(y * 1000)), "cloth", None, 0, .55) as p: t = h / layers; p.box((w + rnd.uniform(-.004, .004), t * 1.02, d + rnd.uniform(-.004, .004)), (0, y + t * (i + .5), rnd.uniform(-.002, .002)), tone(c, .92, 1.04), slot, t * .48, None, 3)
@good("f2f0ea", "7fa5c4", "33506e", "b5745a")
def shirt():
    folded(.23, .30, .040, 3)
    with P("collar", "cloth", None, 0, .6) as p: [p.box((.062, .012, .034), (s * .034, .046, .118), WHITE, CLOTH + OWN, .005, ry(s * -.45) @ rx(.12)) for s in (-1, 1)]; p.box((.020, .0016, .20), (0, .0408, .0), tone(WHITE, .94, .96), CLOTH + OWN, .0004, None, 1)
    with P("buttons", "plastic") as p: [p.lathe([(.001, 0), (.0052, 0), (.0052, .0016), (.001, .0016)], CREAM, 0, 12, (0, .0414, .085 - i * .050)) for i in range(4)]
@good("b5403f", "2f6b5c", "d9a441", "5a4a7a")
def scarf():
    folded(.18, .16, .036, 3)
    with P("fringe", "cloth", None, 0, .7) as p: [p.bar([(x, .032, .080), (x + .001, .018, .087), (x + rnd.uniform(-.003, .003), .002, .089)], [.0016, .0016, .0010], tone(CREAM), 0, 5) for x in [-.080 + i * .0076 for i in range(22)]]
@good("c9d2d6", "e0a88a", "8fb59a", "33506e")
def towels(): folded(.26, .17, .105, 3)
@good("8a2f35", "2f5f4a", "33506e")
def prayer_mat():
    with P("roll", "cloth", None, 0, .55) as p: p.lathe([(.001, -.33), (.045, -.33), (.052, -.325), (.052, .325), (.045, .33), (.001, .33)], WHITE, CLOTH + OWN, 30, (0, .052, 0), rz(pi / 2), lambda t, y: 1 + .02 * (t / tau))
    with P("border", "cloth", None, 0, .7) as p: [p.lathe([(.0522, a), (.0532, a), (.0532, b), (.0522, b)], hexa("d9a441"), CLOTH, 30, (0, .052, 0), rz(pi / 2), closed=True) for a, b in ((-.29, -.275), (-.26, -.254), (.254, .26), (.275, .29))]
    with P("fringe", "cloth", None, 0, .7) as p: [p.bar([(s * .330, .052 + sin(a) * r, cos(a) * r), (s * .352, .046 + sin(a) * r, cos(a) * r)], [.0016, .0008], CREAM, 0, 4) for s in (-1, 1) for r in (.022, .040) for a in [tau * i / 14 for i in range(14)]]
@good("8a2f35", "33506e", "7a5a34", "2f5f4a")
def carpet():
    with P("roll", "cloth", None, 0, .5) as p:
        p.lathe([(.001, -.45), (.070, -.45), (.078, -.445), (.078, .445), (.070, .45), (.001, .45)], WHITE, CLOTH + OWN, 32, (0, .078, 0), rz(pi / 2))
    with P("end", "cloth", None, 0, .55) as p:
        for s in (-1, 1): p.bar([(s * .4510, .078 + sin(t) * (.008 + .0085 * t / 1.05), cos(t) * (.008 + .0085 * t / 1.05)) for t in [i * .32 for i in range(25)]], .0022, CREAM, 0, 4)
    with P("pattern", "cloth", None, 0, .7) as p:
        for a, b in ((-.40, -.375), (-.355, -.345), (.345, .355), (.375, .40)): p.lathe([(.0782, a), (.0794, a), (.0794, b), (.0782, b)], hexa("e6cf9a"), CLOTH, 32, (0, .078, 0), rz(pi / 2), closed=True)
        for i in range(7):
            for k in range(8): t = tau * k / 8; p.box((.050, .050, .0016), (-.27 + i * .09, .078 + sin(t) * .0785, cos(t) * .0785), hexa("d9a441") if (i + k) % 2 else hexa("1f2f45"), CLOTH, 0, rx(-t) @ rz(pi / 4))
    with P("ties", "cloth", None) as p: [p.ring((x, .078, 0), .0800, .0028, CREAM, 0, Z90, 28, 5) for x in (-.31, .31)]
@good("8a5a34", "3a2a22", "b98a58", "6b3a2c")
def leather():
    for i in range(3):
        with P("hide%d" % (i + 1), "leather", None, 0, .6) as p: p.lathe([(.001, i * .012), (.150 - i * .008, i * .012), (.156 - i * .008, i * .012 + .005), (.150 - i * .008, i * .012 + .010), (.001, i * .012 + .011)], tone(WHITE, .85, 1.1), OWN, 36, (0, 0, 0), ry(i * .7), lambda t, y: 1 + .10 * cos(t * 4 + .4) + .04 * sin(t * 7))
def pair(f, x=.055):
    for n, s in (("left", -1), ("right", 1)): f(n, s, s * x)
def last(p, x, s, w, long, h, c, slot, skin=0):
    """The form of a foot: rows across from heel to toe."""
    old = set(p.bm.faces); rows = []; n = 14
    for j in range(13):
        v = j / 12; z = -long / 2 + long * v; k = (.62 + .20 * v + .22 * sin(pi * v) ** 1.0) * min(1, .55 + 3.5 * v, .45 + 4.2 * (1 - v)); hh = h(v); row = []
        for i in range(n): t = pi * i / (n - 1); row.append(p.bm.verts.new((x + s * -.006 * sin(pi * v) * 1 + cos(t) * w * k, .016 + max(0, sin(t)) ** .8 * hh, z)))
        rows.append(row)
    for a, b in zip(rows, rows[1:]):
        for i in range(n - 1): p.bm.faces.new((a[i], b[i], b[i + 1], a[i + 1]))
        p.bm.faces.new((a[0], a[-1], b[-1], b[0]))
    p.bm.faces.new(rows[0]); p.bm.faces.new(rows[-1][::-1]); p._own(set(p.bm.faces) - old, c, slot + skin)
def sole(p, x, w, long, c, slot=0, t=.018):
    old = set(p.bm.faces); ring = []
    for i in range(32): a = tau * i / 32; v = (sin(a) + 1) / 2; ring.append((x + cos(a) * w * (.80 + .26 * v), sin(a) * (long / 2 + .004)))
    lo = [p.bm.verts.new((q[0], 0, q[1])) for q in ring]; hi = [p.bm.verts.new((q[0], t, q[1])) for q in ring]; p.bm.faces.new(lo); p.bm.faces.new(hi[::-1])
    for i in range(32): p.bm.faces.new((lo[i], hi[i], hi[(i + 1) % 32], lo[(i + 1) % 32]))
    p._own(set(p.bm.faces) - old, c, slot)
@good("4a2f22", "2c2c30", "8a5a34")
def shoes():
    def one(n, s, x):
        with P(n, "leather", .0018, 0, .5) as p: last(p, x, s, .040, .270, lambda v: .062 if v < .42 else .062 - .030 * min(1, (v - .42) / .35) - .004 * max(0, v - .8), WHITE, OWN)
        with P(n + "sole", "rubber") as p: sole(p, x, .041, .270, BLACK); p.box((.060, .012, .060), (x, .006, -.100), BLACK, 0, .003)
        with P(n + "laces", "cloth") as p: [p.bar([(x - .015, .073 - k * .0088, .000 + k * .017), (x, .079 - k * .0088, .001 + k * .017), (x + .015, .073 - k * .0088, .006 + k * .017)], .0017, BLACK, 0, 5) for k in range(4)]
        with P(n + "lining", "leather", .001) as p: p.lathe([(.001, 0), (.026, 0), (.026, .0016), (.001, .0016)], BLACK, 0, 20, (x, .0772, -.075), None, lambda t, y: 1 + .55 * sin(t) ** 2)
    pair(one)
@good("3f8fd6", "c23b2e", "f2f0ea", "3a3f44")
def trainers():
    def one(n, s, x):
        with P(n, "cloth", .0025, 0, .55) as p: last(p, x, s, .041, .275, lambda v: .066 if v < .40 else .066 - .032 * min(1, (v - .40) / .38), WHITE, CLOTH + OWN)
        with P(n + "sole", "rubber") as p: sole(p, x, .045, .280, WHITE, 0, .026)
        with P(n + "trim", "leather", .001) as p: [p.bar([(x + q * .038, .030, .010 - k * .030), (x + q * .030, .055, .024 - k * .030)], [.004, .003], CREAM, 0, 6) for q in (-1, 1) for k in range(3)]; [p.bar([(x - .016, .078 - k * .009, .000 + k * .018), (x, .084 - k * .009, .002 + k * .018), (x + .016, .078 - k * .009, .006 + k * .018)], .0022, CREAM, 0, 5) for k in range(4)]
    pair(one, .058)
@good("7a4a2c", "b5403f", "d9b45a", "2f5f4a")
def slippers():
    def one(n, s, x):
        with P(n, "leather", .002, 0, .6) as p:
            old = set(p.bm.faces); rows = []
            for j in range(8): v = j / 7; z = .005 + .115 * v; w = .041 * min(1, .5 + 2.2 * (1 - v)); hh = .040 * (1 - v * .55); rows.append([p.bm.verts.new((x + cos(pi * i / 11) * w, .014 + sin(pi * i / 11) * hh, z)) for i in range(12)])
            for a, b in zip(rows, rows[1:]):
                for i in range(11): p.bm.faces.new((a[i], b[i], b[i + 1], a[i + 1]))
            p.bm.faces.new(rows[-1][::-1]); p._own(set(p.bm.faces) - old, WHITE, OWN)
        with P(n + "sole", "leather") as p: sole(p, x, .040, .255, hexa("b98a58"), 0, .014)
    pair(one)
@good("f2f0ea", "2c2c30", "8a3a4a", "2f5f4a")
def cap_():
    with P("cap", "cloth", .0015, 0, .7) as p: p.lathe([(.084, 0), (.086, .002), (.087, .060), (.080, .072), (.045, .080), (.001, .082)], WHITE, CLOTH + OWN, 40, bare=True)
    with P("stitch", "cloth", None) as p: [p.ring((0, y, 0), .0868, .0009, CREAM, 0, None, 40, 4) for y in (.014, .050)]; [p.bar([(cos(tau * i / 20) * .0868, .016, sin(tau * i / 20) * .0868), (cos(tau * (i + .5) / 20) * .0876, .032, sin(tau * (i + .5) / 20) * .0876), (cos(tau * (i + 1) / 20) * .0872, .048, sin(tau * (i + 1) / 20) * .0872)], .0008, CREAM, 0, 4) for i in range(20)]
@good("6b3a2c", "2c2c30", "b5752e", "33506e")
def handbag():
    with P("bag", "leather", .0022, .2, .55) as p: p.box((.300, .210, .110), (0, .107, 0), WHITE, OWN, .022, None, 3); p.box((.302, .110, .014), (0, .165, .056), WHITE, OWN, .006, None, 2)
    with P("straps", "leather", None, 0, .7) as p: [p.bar([(cos(pi * i / 14) * .075, .200 + sin(pi * i / 14) * .125, z) for i in range(15)], .0048, tone(WHITE, .8, .85), OWN, 8) for z in (-.030, .030)]
    with P("clasp", "steel") as p: p.box((.030, .020, .005), (0, .115, .064), BRASS, BARE, .002); [p.ring((x, .203, z), .009, .0018, BRASS, BARE, None, 12, 5) for x in (-.075, .075) for z in (-.030, .030)]
@good("33506e", "8a3a4a", "4f6f4a", "d9a441")
def cushion():
    with P("cushion", "cloth", None, 0, .6) as p:
        old = set(p.bm.faces); n = 12
        for s in (0, 1):
            v = []
            for j in range(n + 1): v.append([p.bm.verts.new((( i / n - .5) * .40 * (1 - .06 * (1 - abs(j / n - .5) * 2)), .062 + (1 if s else -1) * .062 * (max(0, sin(pi * i / n)) * max(0, sin(pi * j / n))) ** .45, (j / n - .5) * .40 * (1 - .06 * (1 - abs(i / n - .5) * 2)))) for i in range(n + 1)])
            for j in range(n):
                for i in range(n): q = (v[j][i], v[j + 1][i], v[j + 1][i + 1], v[j][i + 1]); p.bm.faces.new(q if s else q[::-1])
        p._own(set(p.bm.faces) - old, WHITE, CLOTH + OWN); p.extra = 0
    with P("tassels", "cloth", None) as p: [p.bar([(x * .198, .062, z * .198), (x * .215, .050, z * .215), (x * .222, .020, z * .222)], [.003, .007, .008], CREAM, 0, 7) for x in (-1, 1) for z in (-1, 1)]
@good("2c2c30", "7a4a2c", "c9a24a")
def sunglasses():
    with P("frame", "plastic") as p: [p.ring((x, .024, .0), .0215, .0021, WHITE, OWN, X90, 22, 6) for x in (-.033, .033)]; p.bar([(-.012, .030, 0), (0, .034, .002), (.012, .030, 0)], .0020, WHITE, OWN, 6); [p.bar([(s * .054, .030, 0), (s * .066, .032, -.006), (s * .069, .031, -.075), (s * .067, .014, -.115)], [.0022, .0024, .0020, .0024], WHITE, OWN, 7) for s in (-1, 1)]
    with P("lenses", "glass") as p: [p.lathe([(.001, 0), (.0205, 0), (.0205, .0014), (.001, .0022)], hexa("20262c"), 0, 22, (x, .024, 0), X90) for x in (-.033, .033)]
def watch(face, name="x"):
    with P("case", "steel") as p: p.lathe([(.001, -.0045), (.018, -.0045), (.0200, -.002), (.0200, .003), (.0175, .0050), (.0165, .0040), (.001, .0036)], WHITE, OWN, 30, (0, .031, .0290), X90); p.bar([(.019, .031, .029), (.0235, .031, .029)], [.0022, .0026], WHITE, OWN, 8)
    with P("dial", "card", None) as p: p.lathe([(.001, .0038), (.0163, .0038), (.0163, .0043), (.001, .0043)], face, 0, 28, (0, .031, .0290), X90); [p.box((.0008, .0028, .0006), (sin(t) * .0135, .031 + cos(t) * .0135, .0336), DARK, 0, 0, rz(-t)) for t in [tau * i / 12 for i in range(12)]]; p.box((.0011, .010, .0006), (-.002, .0345, .0338), DARK, 0, 0, rz(.5)); p.box((.0008, .013, .0006), (.004, .0355, .0340), RED, 0, 0, rz(-.7))
    with P("strap", "leather", None, 0, .7) as p:
        n = 22; pts = [(cos(t) * .031, .031 + sin(t) * .031) for t in [.62 + (tau - 1.24) * i / n for i in range(n + 1)]]; [p.box((.017, .0022, .0092), (0, y, z), hexa("4a2f22"), 0, .0006, rx(-math.atan2(y - .031, z)) @ rx(pi / 2), 1) for z, y in pts]
@good("c9ccce", "c9a24a", "3a3f44")
def watch_(): watch(CREAM)
@good("c9a24a", "e6e8ea")
def stolen_watch(): watch(hexa("1f2f4a"))
@good("cfe6f2", "c8322b", "2f8f5a", "3f5fae")
def ring():
    with P("case", "wood", .003) as p: p.box((.052, .022, .052), (0, .011, 0), hexa("5a1f2a"), 0, .004); p.box((.052, .012, .052), (0, .040, -.034), hexa("5a1f2a"), 0, .004, rx(-1.25)); p.box((.044, .003, .044), (0, .0225, 0), CREAM, 0, .001)
    with P("band", "steel") as p: p.ring((0, .0315, 0), .0095, .0012, BRASS, BARE, X90, 26, 7)
    with P("stone", "glass") as p: p.lathe([(.0006, .0400), (.0042, .0445), (.0030, .0465), (.0006, .0467)], WHITE, OWN, 8)
@good("d9a3b0", "9fb8d9", "e0c07a", "9a7fb0")
def perfume():
    flask([(.001, 0), (.024, 0), (.027, .003), (.027, .050), (.022, .056), (.008, .058), (.008, .066)], .0030, GLASS, (WHITE, OWN), .72, sides=8); cap(.011, .062, .024, BRASS, 0, "steel")

# --- Paper, play, machines ---------------------------------------------------------------------------------------------------------
@good("2f4a6e", "7a2f3a", "2f5f4a", "b5852e", "4a3a5a")
def book():
    with P("pages", "card", None, .35, .8) as p: p.box((.128, .026, .190), (.003, .0165, 0), CREAM, 0, .001, None, 1); [p.box((.1284, .0004, .1904), (.003, .008 + i * .0034, 0), tone(CREAM, .75, .82), 0, 0) for i in range(6)]
    with P("cover", "card", None) as p: p.box((.138, .003, .200), (0, .0018, 0), WHITE, OWN, .001, None, 1); p.box((.138, .003, .200), (0, .0312, 0), WHITE, OWN, .001, None, 1); p.bar([(-.069, .0165, -.100), (-.069, .0165, .100)], .0160, WHITE, OWN, 10)
    with P("gilding", "steel", .0001) as p: [p.box((w, .0004, d), (.004, .0329, z), BRASS, BARE, 0) for w, d, z in ((.085, .010, -.045), (.060, .006, -.028), (.105, .0014, .080), (.105, .0014, -.080))]
@good("c23b2e", "33608c", "2f7d6b", "e0a03a")
def notebook():
    with P("pages", "card", None, .15, .8) as p: p.box((.140, .010, .200), (.002, .0070, 0), WHITE, 0, .0006, None, 1)
    with P("cover", "card", None) as p: p.box((.146, .0014, .206), (0, .0009, 0), WHITE, OWN, 0); p.box((.146, .0014, .206), (0, .0129, 0), WHITE, OWN, 0); p.box((.080, .0006, .040), (.005, .0138, -.040), WHITE, 0, 0)
    with P("spiral", "steel") as p: [p.ring((-.070, .0072, -.092 + i * .0132), .0082, .0009, STEEL, BARE, X90, 12, 4) for i in range(15)]
@good("3f6f8c", "b5552e", "e6dcc0")
def pens():
    with P("cup", "ceramic") as p: p.lathe(pots([(.001, 0), (.034, 0), (.036, .003), (.036, .095)], .003), WHITE, OWN, 28)
    for i in range(7):
        a = i * 2.4; lean = .16; m = Matrix.Translation((cos(a) * .016, .006, sin(a) * .016)) @ rx(sin(a) * lean) @ rz(-cos(a) * lean); c = hexa(("c23b2e", "2f5f9a", "e0a03a", "2f7d4f", "2c2c30", "d8527a", "5fae8a")[i])
        with P("pen%d" % (i + 1), "wood" if i % 2 else "plastic") as p: on(p, m, lambda: (p.lathe([(.001, 0), (.0038, .001), (.0038, .145), (.0014, .160), (.0004, .165)], c, 0, 6 if i % 2 else 12)))
@good("3f7fae", "8fae6a", "b08a5a")
def globe():
    with P("ball", "plastic", .002, 0, .8) as p:
        p.lathe([(max(.0005, sin(pi * k / 22) * .090), .165 - cos(pi * k / 22) * .090) for k in range(23)], WHITE, OWN, 66)
        for f in p.bm.faces:
            q = (f.calc_center_median() - Vector((0, .165, 0))).normalized(); s = sin(q.x * 5 + 1.3 * sin(q.y * 4)) + sin(q.z * 4.3 + 2 * q.y) + .7 * sin(q.x * 9 - q.z * 7)
            if abs(q.y) > .93: f[p.col] = (.95, .96, .97); f[p.skin] = 0
            elif s > .72: f[p.col] = tone(hexa("8a9a55"))[:3]; f[p.skin] = 0
    with P("bow", "steel") as p: p.bar([rz(-.40) @ Vector((sin(t) * .100, cos(t) * .100, 0)) + Vector((0, .165, 0)) for t in [pi * i / 16 for i in range(17)]], .0034, BRASS, BARE, 8)
    with P("foot", "wood") as p: p.lathe([(.001, 0), (.070, 0), (.074, .006), (.060, .016), (.020, .024), (.010, .040), (.010, .066), (.001, .068)], hexa("5a3a26"), 0, 30)
@good("b5834f", "8a6a55", "e6d9c4", "4a3a34")
def teddy():
    with P("body", "cloth", None, 0, .6) as p: p.lathe(egg(.062, .130, 10, fat=.25), WHITE, CLOTH + OWN, 24); pebble(p, (0, .062, .048), .034, hexa("e6cfa8"), CLOTH, (1, 1.15, .45), 8, 14)
    with P("head", "cloth", None, 0, .6) as p:
        pebble(p, (0, .165, .004), .048, WHITE, CLOTH + OWN, (1, .95, .95), 10, 22); pebble(p, (0, .152, .044), .021, hexa("e6cfa8"), CLOTH, (1, .8, .85), 7, 12); [pebble(p, (s * .038, .205, 0), .019, WHITE, CLOTH + OWN, (1, 1, .5), 7, 12) for s in (-1, 1)]
    with P("face", "plastic") as p: [pebble(p, (s * .019, .174, .045), .0052, BLACK, 0) for s in (-1, 1)]; pebble(p, (0, .159, .062), .0065, BLACK, 0, (1.2, .8, .7))
    for i, s in enumerate((-1, 1)):
        with P("arm%d" % (i + 1), "cloth", None, 0, .6) as p: p.bar([(s * .044, .110, .004), (s * .074, .085, .020), (s * .084, .056, .036)], [.018, .022, .019], WHITE, CLOTH + OWN, 12)
        with P("leg%d" % (i + 1), "cloth", None, 0, .6) as p: p.bar([(s * .034, .030, .015), (s * .046, .027, .060), (s * .050, .029, .088)], [.026, .026, .024], WHITE, CLOTH + OWN, 12); pebble(p, (s * .050, .029, .110), .021, hexa("e6cfa8"), CLOTH, (1, 1, .3), 6, 12)
    with P("bow", "cloth", None) as p: [p.bar([(0, .124, .046), (s * .022, .132, .046), (s * .024, .116, .046), (0, .124, .046)], [.004, .008, .008, .004], RED, 0, 8) for s in (-1, 1)]
@good("c23b2e", "3f6fa8", "e0a03a", "4f8a4f")
def toy_car():
    with P("body", "steel", .0008) as p: p.box((.062, .022, .140), (0, .026, 0), WHITE, OWN, .007, None, 3); p.box((.050, .022, .068), (0, .046, -.008), WHITE, OWN, .009, None, 3)
    with P("windows", "plastic") as p: p.box((.0508, .012, .054), (0, .046, -.008), DARK, 0, .003, None, 1); p.box((.040, .012, .0688), (0, .046, -.008), DARK, 0, .003, None, 1)
    with P("wheels", "rubber") as p: [p.lathe([(.001, -.005), (.0135, -.005), (.0150, -.003), (.0150, .003), (.0135, .005), (.001, .005)], RUBBER, 0, 20, (x, .015, z), rz(pi / 2)) for x in (-.030, .030) for z in (-.044, .044)]
    with P("chrome", "steel") as p: [p.lathe([(.001, -.0058), (.008, -.0058), (.008, .0058), (.001, .0058)], TIN, BARE, 14, (x, .015, z), rz(pi / 2)) for x in (-.030, .030) for z in (-.044, .044)]; [p.box((.058, .005, .004), (0, .018, z), TIN, BARE, .001, None, 1) for z in (-.071, .071)]; [pebble(p, (x, .028, .069), .0048, hexa("f4f0d8"), 0, (1, 1, .5)) for x in (-.021, .021)]
@good("c23b2e", "3f8fd6", "8a5a9a", "4f9a5a")
def kite():
    with P("sail", "cloth", .0002) as p:
        q = [(0, .46), (.23, .26), (0, -.0), (-.23, .26)]; m = rx(-.18) @ Matrix.Translation((0, .004, 0)); old = set(p.bm.faces); c = p.bm.verts.new(m @ Vector((0, .26, .012))); v = [p.bm.verts.new(m @ Vector((x, y, 0))) for x, y in q]
        for i in range(4): f = p.bm.faces.new((c, v[i], v[(i + 1) % 4])); p._own({f}, WHITE if i % 2 else hexa("f0c84a"), CLOTH + (OWN if i % 2 else 0))
    with P("spars", "wood") as p: p.bar([m @ Vector((0, 0, -.003)), m @ Vector((0, .46, -.003))], .0030, PINE, WOOD, 7); p.bar([m @ Vector((-.23, .26, -.003)), m @ Vector((0, .26, .006)), m @ Vector((.23, .26, -.003))], .0026, PINE, ACROSS, 7)
    with P("tail", "cloth", None) as p: p.bar([(0, .004, .004), (.03, .003, .05), (-.02, .003, .10), (.03, .003, .15)], .0010, CREAM, 0, 4); [p.box((.034, .004, .012), at, hexa("f0c84a"), 0, .001, ry(.5 * i), 1) for i, at in enumerate(((.03, .003, .05), (-.02, .003, .10), (.03, .003, .15)))]
@good("7a4a2c", "3a3f44", "c9602a", "e6dcc0")
def radio():
    with P("case", "wood", .006) as p: p.box((.250, .150, .080), (0, .080, 0), WHITE, OWN, .012, None, 3); [p.lathe([(.001, 0), (.008, 0), (.007, .008), (.001, .008)], BLACK, 0, 10, (x, 0, z)) for x in (-.10, .10) for z in (-.025, .025)]
    with P("grille", "cloth", None) as p: p.box((.125, .115, .003), (-.048, .080, .0405), hexa("c9b58a"), CLOTH, .001, None, 1); [p.box((.125, .0022, .004), (-.048, .035 + i * .0113, .0420), hexa("a8905f"), 0, 0) for i in range(9)]
    with P("scale", "glass") as p: p.box((.078, .040, .003), (.068, .115, .0408), hexa("f0dca8"), 0, .001, None, 1)
    with P("knobs", "plastic") as p: [p.lathe([(.001, 0), (.0155, 0), (.0145, .014), (.001, .015)], CREAM, 0, 20, (x, .062, .040), X90) for x in (.046, .090)]; p.box((.0012, .034, .0016), (.074, .115, .0430), RED, 0, 0)
    with P("aerial", "steel") as p: p.bar([(.110, .150, -.030), (.135, .260, -.034), (.150, .330, -.036)], [.0026, .0018, .0012], STEEL, BARE, 7)
@good("2c2c30", "e9e6dc", "b5403f", "33506e")
def headphones():
    with P("bow", "plastic") as p: p.bar([(cos(t) * .078, .080 + sin(t) * .092, 0) for t in [pi * i / 16 for i in range(17)]], [.0055] * 17, WHITE, OWN, 9)
    for i, s in enumerate((-1, 1)):
        with P("cup%d" % (i + 1), "plastic") as p: p.lathe([(.001, 0), (.030, 0), (.034, .006), (.032, .018), (.001, .020)], WHITE, OWN, 26, (s * .066, .055, 0), rz(-s * pi / 2)); p.bar([(s * .078, .082, 0), (s * .082, .062, 0)], .0055, STEEL, BARE, 8)
        with P("pad%d" % (i + 1), "leather", None, 0, .7) as p: p.ring((s * .058, .055, 0), .025, .0095, BLACK, 0, Z90, 26, 9)
@good("2c2c30", "c9ccce", "3f6fa8", "b98aa0")
def phone():
    with P("case", "plastic", None) as p: p.box((.072, .0085, .150), (0, .0045, 0), WHITE, OWN, .0038, None, 3)
    with P("screen", "glass") as p: p.box((.066, .0010, .142), (0, .0090, 0), hexa("101418"), 0, .0003, None, 1)
    with P("picture", "plastic", None) as p: p.box((.063, .0004, .138), (0, .0088, 0), hexa("33608c"), 0, 0); [p.box((.0105, .0004, .0105), (-.022 + (i % 4) * .0147, .0091, -.045 + (i // 4) * .018), hexa(("e07a5a", "5fae8a", "e8c23a", "9a7fb0", "f2f0ea")[i % 5]), 0, 0) for i in range(16)]
@good("2c2c30", "b5752e")
def camera():
    with P("body", "plastic", .004, .25) as p: p.box((.130, .078, .050), (0, .040, 0), WHITE, OWN, .007, None, 2); p.box((.050, .020, .040), (0, .086, 0), BLACK, 0, .006, None, 2)
    with P("lens", "steel", .003) as p: p.lathe([(.034, 0), (.036, .004), (.035, .030), (.033, .045), (.029, .046), (.028, .036), (.001, .034)], BLACK, 0, 32, (.006, .038, .024), X90); p.ring((.006, .038, .050), .0352, .0014, STEEL, BARE, X90, 30, 5)
    with P("glass", "glass") as p: p.lathe([(.001, 0), (.027, 0), (.020, .004), (.001, .006)], hexa("3a4a6a"), 0, 26, (.006, .038, .060), X90)
    with P("knobs", "steel") as p: [p.lathe([(.001, 0), (r, 0), (r * .95, .009), (.001, .010)], STEEL, BARE, 18, (x, .078, 0)) for x, r in ((-.045, .011), (.045, .009), (.058, .005))]
@good("c23b2e", "e9e6dc", "2f7d6b", "33506e")
def alarm_clock():
    with P("case", "steel", .0012) as p: p.lathe([(.001, -.022), (.046, -.022), (.050, -.018), (.050, .018), (.046, .022), (.044, .016), (.001, .016)], WHITE, OWN, 36, (0, .062, 0), X90); [p.bar([(s * .028, .024, 0), (s * .038, 0, 0)], [.004, .0055], STEEL, BARE, 8) for s in (-1, 1)]
    with P("dial", "card", None) as p: p.lathe([(.001, .016), (.0435, .016), (.0435, .0168), (.001, .0168)], CREAM, 0, 32, (0, .062, 0), X90); [p.box((.0018, .006, .0008), (sin(t) * .036, .062 + cos(t) * .036, .0173), DARK, 0, 0, rz(-t)) for t in [tau * i / 12 for i in range(12)]]; p.box((.0032, .022, .0008), (-.006, .071, .0178), DARK, 0, 0, rz(.6)); p.box((.0022, .032, .0008), (.010, .073, .0182), DARK, 0, 0, rz(-.75))
    with P("bells", "steel", .001) as p: [p.lathe([(.019, 0), (.018, .008), (.010, .016), (.001, .018)], BRASS, BARE, 20, (s * .026, .104, 0), rz(-s * .5), bare=True) for s in (-1, 1)]; p.bar([(0, .110, 0), (0, .128, 0)], [.002, .004], STEEL, BARE, 7); p.bar([(-.030, .124, 0), (0, .143, 0), (.030, .124, 0)], .0022, STEEL, BARE, 7)
@good("e07a9a", "e8c23a", "f2f0ea", "c23b2e", "9a7fb0")
def flowers():
    heads = [(cos(i * 2.4) * .055 * math.sqrt(i / 11), .30 + .035 * (1 - i / 11) + .008 * (i % 2), sin(i * 2.4) * .055 * math.sqrt(i / 11)) for i in range(11)]
    with P("stems", "fruit", None, 0, .7) as p: [p.bar([(x * .25, .012, z * .25), (x * .35, .15, z * .35), (x, y, z)], .0022, tone(LEAFY), 0, 5) for x, y, z in heads]; [p.bar([(cos(a) * .03, .16, sin(a) * .03), (cos(a) * .065, .22, sin(a) * .065), (cos(a) * .085, .25, sin(a) * .085)], [.003, .009, .0008], tone(LEAFY), 0, 5) for a in [i * .9 for i in range(7)]]
    with P("heads", "fruit", None, 0, .8) as p:
        for x, y, z in heads:
            for k in range(8): a = tau * k / 8; p.bar([(x, y, z), (x + cos(a) * .012, y + .005, z + sin(a) * .012), (x + cos(a) * .021, y + .001, z + sin(a) * .021)], [.002, .0052, .0015], tone(WHITE, .9, 1.05), OWN, 5)
            pebble(p, (x, y + .005, z), .0062, hexa("d99a2a"), 0, (1, .6, 1), 4, 8)
    with P("paper", "card", .0002) as p: p.lathe([(.022, 0), (.030, .10), (.060, .20), (.078, .245), (.077, .245), (.059, .20), (.029, .10), (.021, .001)], PAPER, 0, 24, shape=lambda t, y: 1 + .05 * sin(t * 6) * min(1, y * 6), closed=True); p.ring((0, .10, 0), .031, .0028, RED, 0, None, 20, 5)
@good("33608c", "b5552e", "e6dcc0", "2f7d6b")
def vase():
    with P("vase", "ceramic") as p: p.lathe(pots([(.001, .003), (.036, .003), (.038, 0), (.044, .006), (.068, .070), (.070, .110), (.050, .165), (.026, .200), (.026, .220), (.036, .240)], .0045), WHITE, OWN, 36)
    with P("paint", "ceramic", .0003) as p: [p.lathe([(r0, y0), (r0 + .0006, y0), (r1 + .0006, y1), (r1, y1)], CREAM, 0, 36, closed=True) for r0, y0, r1, y1 in ((.0690, .082, .0700, .090), (.0665, .124, .0640, .130))]; [pebble(p, (cos(t) * .0700, .106, sin(t) * .0700), .009, CREAM, 0, (.35, 1.1, .6), 5, 8, ry(-t)) for t in [tau * i / 12 for i in range(12)]]
@good("5f8f45", "8fae5a")
def sapling():
    with P("pot", "ceramic") as p: p.lathe(pots([(.001, 0), (.048, 0), (.066, .100), (.072, .101), (.072, .120)], .005), hexa("a5613f"), 0, 28)
    with P("earth", "stone", .02) as p: p.lathe([(.001, .100), (.062, .100), (.001, .108)], hexa("4a3626"), 0, 20)
    with P("stem", "wood") as p: p.bar([(0, .10, 0), (.004, .22, .002), (-.003, .36, 0), (.002, .47, .002)], [.0060, .0050, .0035, .0018], BROWN, 0, 8); [p.bar([(0, y, 0), (cos(a) * .05, y + .05, sin(a) * .05), (cos(a) * .09, y + .08, sin(a) * .09)], [.003, .0022, .0010], BROWN, 0, 6) for y, a in ((.24, 0), (.29, 2.2), (.34, 4.3), (.38, 1.0))]
    with P("leaves", "fruit", None, 0, .8) as p:
        for i in range(46):
            j = i % 5; b = ((.09, .32, 0), (-.053, .37, .073), (-.036, .42, -.082), (.048, .46, .075), (0, .47, 0))[j]; a, d = rnd.uniform(0, tau), rnd.uniform(.0, .045); c = Vector(b) + Vector((cos(a) * d, rnd.uniform(-.03, .03), sin(a) * d)); e = Vector((cos(a), rnd.uniform(-.2, .5), sin(a))).normalized() * .040
            p.bar([c, c + e * .5, c + e], [.0012, .0085, .0005], tone(WHITE, .8, 1.15), OWN, 4)

# --- What is carried from door to door ----------------------------------------------------------------------------------------------
@good("c9602a", "d9a441", "8a3230", "5f7a3a")
def spice_sack(): sack(.30, .34, 4.0, goods=0)
@good("3a2218", "e0c89a", "c9602a", "6f7f3a")
def bean_sack(): sack(.34, .38, 6.0, hexa("d6c39c"), 150)
@good("2f5f4a", "8a3230", "b5852e")
def date_box():
    with P("box", "card", .004, 3.0) as p: p.box((.250, .130, .180), (0, .065, 0), KRAFT, 0, .003, None, 1); p.box((.254, .035, .184), (0, .1155, 0), WHITE, OWN, .003, None, 1)
    with P("print", "card", .0002) as p: sign(p, 0, .055, .0902, .13, .055, CREAM); [p.bar([(0, .035, .0912), (x * .5, .072, .0912), (x, .070, .0912)], [.0010, .0022, .0006], LEAFY, 0, 4) for x in (-.028, -.014, 0, .014, .028)]
    with P("tape", "plastic", .0002) as p: p.box((.030, .1335, .1845), (0, .0668, 0), hexa("d9c08a"), 0, 0)
@good("d8901f", "ecc25a", "a85a1a")
def honey_crate():
    with P("crate", "wood") as p: [p.box((.34, .045, .012), (0, y, s * .112), PINE, ACROSS, .003, None, 1) for y in (.032, .092) for s in (-1, 1)]; [p.box((.012, .045, .212), (s * .164, y, 0), PINE, ACROSS, .003, None, 1) for y in (.032, .092) for s in (-1, 1)]; [p.box((.34, .010, .068), (0, .005, -.076 + i * .076), PINE, ACROSS, .002, None, 1) for i in range(3)]; [p.box((.018, .112, .018), (x * .149, .062, z * .097), OAK, WOOD, .002, None, 1) for x in (-1, 1) for z in (-1, 1)]
    spots = [(-.100 + i * .100, -.048 + j * .096) for i in range(3) for j in range(2)]
    with P("jars", "glass") as p: [p.lathe(pots([(.001, .012), (.036, .012), (.040, .017), (.040, .100), (.033, .112)], .0024), GLASS, 0, 20, (x, 0, z)) for x, z in spots]
    with P("honey", "liquid", None, 0, .8) as p: [p.lathe([(.001, .016), (.0365, .016), (.0365, .097), (.001, .098)], WHITE, OWN, 18, (x, 0, z)) for x, z in spots]
    with P("lids", "steel", .0008) as p: [p.lathe([(.0350, .108), (.0360, .109), (.0360, .124), (.001, .126)], BRASS, BARE, 20, (x, 0, z), bare=True) for x, z in spots]
@good("5f7f4a", "c9602a", "3f6f8c")
def tent():
    with P("bag", "cloth", .0012, 3.4, .55) as p: p.lathe([(.001, -.24), (.070, -.24), (.084, -.225), (.086, .20), (.074, .235), (.030, .250), (.001, .250)], WHITE, CLOTH + OWN, 28, (0, .086, 0), rz(pi / 2), uneven(.02))
    with P("straps", "cloth", None) as p: [p.ring((x, .086, 0), .0885, .0040, BLACK, 0, Z90, 30, 6) for x in (-.13, .13)]; p.bar([(-.13, .172, 0), (-.06, .205, 0), (.06, .205, 0), (.13, .172, 0)], [.005, .007, .007, .005], BLACK, 0, 9)
    with P("poles", "steel", None) as p: [p.bar([(-.20, .030 + i * .016, .098 + .003 * i), (.20, .030 + i * .016, .098 + .003 * i)], .0060, STEEL, BARE, 9) for i in range(3)]
@good("5fae6a", "e0a03a", "c23b2e", "8a5a9a")
def seeds(): bag(.080, .115, .008, .02, "card", face=lambda p, w, h, z: (sign(p, 0, h * .84, z + .0002, w * .8, h * .12, WHITE), sign(p, 0, h * .42, z + .0002, w * .8, h * .58, CREAM), [p.bar([(0, h * .20, z + .001), (x, h * .42, z + .0014), (x * 1.5, h * .58, z + .001)], [.0008, .0036, .0005], LEAFY, 0, 5) for x in (-.012, 0, .012)]))
@good("6f8fa5", "b5752e", "4f7f45")
def bait():
    with P("tub", "plastic", .0012) as p: p.lathe(pots([(.001, 0), (.040, 0), (.046, .040), (.048, .041)], .0014), WHITE, OWN, 26)
    with P("earth", "stone", .010, 0, .7) as p: p.lathe([(.001, .020), (.040, .020), (.043, .030), (.001, .034)], hexa("4a3626"), 0, 22, shape=uneven(.03))
    with P("worms", "meat", None, 0, .8) as p: [p.bar([(cos(a + k * .7) * (.010 + .006 * k), .0335 + .0025 * sin(k * 2 + a), sin(a + k * .7) * (.010 + .006 * k)) for k in range(5)], [.0012, .0021, .0022, .0020, .0010], tone(hexa("c9806a")), 0, 6) for a in (0, 1.5, 3.1, 4.6)]
@good("d9782a", "3f6fa8", "8a5a9a")
def cat_food():
    can(.043, .058, .35, CREAM)
    with P("cat", "card", .0002) as p: pebble(p, (0, .028, .0435), .0095, DARK, 0, (1, .85, .12), 6, 12); [p.bar([(s * .006, .033, .0440), (s * .0085, .0405, .0440)], [.0032, .0004], DARK, 0, 4) for s in (-1, 1)]
@good("e9e6dc", "9fc7d8", "e0b0c0")
def tissues():
    carton(.22, .085, .115, WHITE, OWN, "card", .15)
    with P("tissue", "cloth", .0002, 0, .85) as p: p.lathe([(.052, .0862), (.030, .095), (.020, .115), (.034, .140), (.052, .152)], WHITE, 0, 24, shape=lambda t, y: (1 + .22 * sin(t * 3 + y * 40)) * (.55 if abs(sin(t)) > .75 and y < .1 else 1), bare=True)
@good("e8862a", "8fae3a", "5f7fae")
def toothpaste():
    carton(.170, .038, .044, WHITE, OWN, "card", .1)
    with P("print", "card", .0002) as p: p.box((.120, .018, .0448), (-.010, .019, 0), WHITE, 0, 0)
@good("3f8fd6", "d8527a", "4f9a5a", "e0a03a")
def toothbrush():
    for i in range(2):
        with P("brush%d" % (i + 1), "plastic") as p: x = -.014 + i * .028; p.bar([(x, .005, .095), (x, .006, .060), (x, .005, .0), (x, .0045, -.045), (x, .0050, -.080), (x, .0050, -.095)], [.0045, .0058, .0048, .0030, .0050, .0044], WHITE, OWN, 9)
        with P("bristles%d" % (i + 1), "plastic", None, 0, .7) as p: [p.bar([(x - .003 + a * .003, .008, -.074 - b * .0042), (x - .003 + a * .003, .020, -.074 - b * .0042)], .0014, WHITE if b % 2 else hexa("9fd0e6"), 0, 5) for a in range(3) for b in range(6)]
@good("d9d6cc", "b5a88a")
def mortar():
    with P("mortar", "stone", None, 0, .6) as p: p.lathe(pots([(.001, 0), (.042, 0), (.046, .006), (.044, .016), (.062, .050), (.066, .088)], .010), WHITE, OWN, 32)
    with P("pestle", "stone", None, 0, .7) as p: p.bar([(.012, .020, .004), (.030, .060, .010), (.055, .118, .018), (.062, .134, .020)], [.0150, .0100, .0090, .0130], tone(WHITE), OWN, 14)

# --- Homes and offices: what stands about there -------------------------------------------------------------------------------------
SPLIT += ["fruit_bowl", "broken_pot"]
FINE.update(painted_hills=1500, painted_sea=1500, painted_flowers=1800, painted_stars=1500, table_lamp=1500, desk_lamp=1300, monitor=1200, microwave=1300, toaster=1000, flower_vase=1100, fruit_bowl=1200, telephone=1100, keyboard=900)
def standing_book(w, h, d, bands):
    """Stands as on a shelf, the round back to +Z."""
    with P("pages", "card", None, w * h * d * 380, .8) as p: p.box((w - .006, h - .008, d - .008), (0, h / 2, -.002), CREAM, 0, 0)
    with P("cover", "card", None) as p:
        for s in (-1, 1): p.box((.0024, h, d), (s * (w / 2 - .0012), h / 2, 0), WHITE, OWN, 0)
        r = w / 2; arc = [(-r, d / 2), (-r * .62, d / 2 + .0045), (0, d / 2 + .0065), (r * .62, d / 2 + .0045), (r, d / 2)]; old = set(p.bm.faces)
        a, b = [[p.bm.verts.new((x, y, z)) for x, z in arc] for y in (0, h)]; m = [[p.bm.verts.new((x * .9, y, d / 2 - .003)) for x in (-r, r)] for y in (0, h)]
        for i in range(4): p.bm.faces.new((a[i], a[i + 1], b[i + 1], b[i]))
        p.bm.faces.new((m[0][0], a[0], b[0], m[1][0])); p.bm.faces.new((a[4], m[0][1], m[1][1], b[4])); p.bm.faces.new((m[0][1], m[0][0], m[1][0], m[1][1])); p.bm.faces.new([m[0][0], m[0][1]] + a[::-1]); p.bm.faces.new([m[1][1], m[1][0]] + b); p._own(set(p.bm.faces) - old, WHITE, OWN)
    with P("gilding", "steel", .0001) as p:
        for y, k in bands: p.sweep([(-k / 2, 0), (-k / 2, .0008), (k / 2, .0008), (k / 2, 0)], [(x * .96, h * y, z) for x, z in arc], BRASS, BARE, up=Vector((0, 0, 1)))
@good("7c2f3d", "33506e", "3f5d4c", "c9a86a", "5a3a28", "e6dcc0", "b5552e", "2c2c30")
def novel(): standing_book(.026, .195, .130, ((.80, .012),))
@good("5a3a28", "7c2f3d", "33506e", "3f5d4c", "2c2c30")
def thick_book(): standing_book(.046, .245, .165, ((.16, .006), (.72, .024), (.86, .006)))
@good("2f7d6b", "e6dcc0", "33608c", "b5653f")
def fruit_bowl():
    with P("bowl", "ceramic") as p: p.lathe(pots([(.001, .010), (.050, .010), (.054, 0), (.062, .003), (.060, .012), (.105, .034), (.138, .072)], .0050), WHITE, OWN, 40)
    with P("bands", "ceramic", .0003) as p: p.lathe([(.1225, .053), (.1231, .053), (.1300, .062), (.1294, .062)], CREAM, 0, 40, closed=True)
    apple_ = lambda c: fruit(.036, .066, 0, hexa(c), top=.10, foot=.06, fat=-.18); orange_ = lambda c: fruit(.036, .068, 0, hexa(c), LEAFY, .002, top=.03)
    for i, (f, x, y, z) in enumerate(((apple_("c8322b"), -.050, .021, .030), (orange_("e8862a"), .034, .021, .048), (apple_("7fae3a"), .054, .021, -.030), (orange_("eda640"), -.026, .021, -.052), (apple_("d2562f"), .004, .071, .002))):
        with P("f%d" % (i + 1), "fruit", None, 0, .6) as p: f(p, Matrix.Translation((x, y, z)) @ rx(.12), i)
@good("efe8da", "3f6f8c", "b5653f", "6f9a83")
def flower_vase():
    with P("vase", "ceramic") as p: p.lathe(pots([(.001, .002), (.022, .002), (.025, 0), (.038, .032), (.041, .058), (.032, .086), (.019, .106), (.025, .130)], .0032), WHITE, OWN, 32); p.ring((0, .106, 0), .0195, .0022, tone(WHITE, .7, .75), OWN, None, 28, 6)
    heads = [(cos(i * 2.4) * .062 * math.sqrt((i + .3) / 9), .215 + .040 * (1 - i / 9) + .010 * (i % 3), sin(i * 2.4) * .062 * math.sqrt((i + .3) / 9)) for i in range(9)]
    with P("stems", "fruit", None, 0, .7) as p:
        for x, y, z in heads: p.bar([(x * .12, .030, z * .12), (x * .24, .130, z * .24), (x, y, z)], .0014, tone(LEAFY), 0, 5)
        for i in range(6): a = i * 1.05 + .4; p.bar([(cos(a) * .016, .128, sin(a) * .016), (cos(a) * .044, .165, sin(a) * .044), (cos(a) * .066, .172, sin(a) * .066)], [.0015, .0065, .0005], tone(LEAFY), 0, 5)
    with P("heads", "fruit", None, 0, .8) as p:
        for i, (x, y, z) in enumerate(heads):
            c = (hexa("d9668a"), hexa("f2ead8"), hexa("e3b23c"))[i % 3]
            for ring, n, r, up in ((0, 7, .019, .001), (1, 5, .011, .006)):
                for k in range(n): a = tau * k / n + ring; p.bar([(x, y + up * .5, z), (x + cos(a) * r * .55, y + up + .004, z + sin(a) * r * .55), (x + cos(a) * r, y + up, z + sin(a) * r)], [.0015, .0050, .0012], tone(c), 0, 4)
            pebble(p, (x, y + .006, z), .0045, hexa("b5752e"), 0, (1, .7, 1), 3, 7)
@good("3f6f7a", "b5653f", "e6dcc0", "5a3a28")
def table_lamp():
    with P("foot", "ceramic") as p: p.lathe([(.001, 0), (.052, 0), (.055, .005), (.050, .012), (.026, .020), (.030, .034), (.056, .082), (.058, .112), (.036, .152), (.016, .170), (.014, .182), (.001, .182)], WHITE, OWN, 36)
    with P("rings", "steel", .001) as p: p.ring((0, .1755, 0), .0165, .0030, BRASS, BARE, None, 28, 7); p.ring((0, .0165, 0), .0310, .0024, BRASS, BARE, None, 28, 6); p.bar([(0, .180, 0), (0, .232, 0)], .0055, BRASS, BARE, 10); [p.bar([(0, .226, 0), (cos(a) * .068, .352, sin(a) * .068)], .0014, BRASS, BARE, 5) for a in (0, tau / 3, tau * 2 / 3)]
    with P("bulb", "glass", .001) as p: p.lathe([(.011, .232), (.013, .246), (.026, .270), (.029, .288), (.021, .306), (.001, .314)], hexa("fff3d0"), 0, 18)
    with P("shade", "cloth", .0008) as p: p.lathe([(.120, .200), (.0790, .372), (.0778, .372), (.1188, .200)], hexa("fff0cf"), CLOTH, 40, closed=True); [p.ring((0, y, 0), r, .0022, hexa("c9a05a"), 0, None, 40, 6) for y, r in ((.201, .1197), (.371, .0786))]
@good("2c2c30", "c23b2e", "e9e6dc", "2f5f4a")
def desk_lamp():
    with P("foot", "steel", .004) as p: p.lathe([(.001, 0), (.074, 0), (.078, .006), (.074, .014), (.020, .020), (.001, .020)], WHITE, OWN, 36)
    with P("arms", "steel", .0015) as p:
        for x in (-.007, .007): p.bar([(x, .018, 0), (x, .205, -.072)], .0040, STEEL, BARE, 8); p.bar([(x, .205, -.072), (x, .372, .038)], .0036, STEEL, BARE, 8)
        for q in ((0, .022, -.001), (0, .205, -.072), (0, .372, .038)): p.lathe([(.001, -.013), (.0105, -.013), (.0105, .013), (.001, .013)], BLACK, 0, 16, q, Z90)
    with P("head", "steel", .0010) as p: p.lathe([(.018, .052), (.020, .046), (.026, .020), (.062, -.040), (.0610, -.040), (.0250, .018), (.0170, .045)], WHITE, OWN, 32, (0, .372, .052), rx(-.55), closed=True); p.lathe([(.001, .050), (.0185, .050), (.0175, .060), (.001, .064)], WHITE, OWN, 24, (0, .372, .052), rx(-.55))
    with P("bulb", "glass", .001) as p: p.lathe([(.010, .030), (.012, .012), (.022, -.012), (.020, -.026), (.001, -.034)], hexa("fff3d0"), 0, 16, (0, .372, .052), rx(-.55))
def picture(draw):
    """0.95 x 0.65 m in a moulded frame, behind glass. It hangs with its back to -Z."""
    W, H = .95, .65
    with P("frame", "wood") as p:
        p.sweep([(.024, -.015), (.024, .004), (.017, .012), (.006, .015), (-.006, .009), (-.016, .010), (-.022, .003), (-.022, -.006), (-.010, -.006), (-.010, -.015)], [(-W / 2, 0, 0), (-W / 2, H, 0), (W / 2, H, 0), (W / 2, 0, 0)], WHITE, WOOD + OWN, closed=True)
    with P("back", "card", .003) as p: p.box((W - .005, H - .005, .003), (0, H / 2, -.0125), KRAFT, 0, 0)
    with P("sheet", "card", .0004) as p:
        z = [-.0100]; many = []; draw(lambda *a: many.append(1)); step = .0125 / len(many)  # However many layers of paint, all lie between back and glass.
        def sheet(poly, c):
            z[0] += step; old = set(p.bm.faces); area = sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(poly, poly[1:] + poly[:1]))
            p.bm.faces.new([p.bm.verts.new((x * (W - .04), (y + .5) * (H - .04) + .02, z[0])) for x, y in (poly if area > 0 else poly[::-1])]); p._own(set(p.bm.faces) - old, hexa(c), 0)
        draw(sheet)
    with P("glass", "glass", .0015) as p: p.box((W - .030, H - .030, .0015), (0, H / 2, .0045), GLASS, 0, 0)
WHOLE = [(-.5, -.5), (.5, -.5), (.5, .5), (-.5, .5)]
def ridge(base, tall, k, n=30): return [(.5, -.5), (-.5, -.5)] + [(i / n - .5, base + tall * (sin((i / n - .5) * 7 + k) * .5 + sin((i / n - .5) * 17 + k * 2) * .18 + .03 * sin((i / n - .5) * 41 + k))) for i in range(n + 1)]
def blot(x, y, rx_, ry_, n=16, wave=0, k=0): return [(x + cos(tau * i / n) * rx_ * (1 + wave * sin(tau * i / n * 4 + k)), y + sin(tau * i / n) * ry_ * (1 + wave * sin(tau * i / n * 4 + k))) for i in range(n)]
FRAMES = ("6f4d34", "a57a52", "2c2826", "8a3f2c")
@good(*FRAMES)
def painted_hills():
    def draw(s):
        s(WHOLE, "a9cfe0"); s([(-.5, -.1), (.5, -.1), (.5, .24), (-.5, .14)], "e6d3b0"); s(blot(.24, .27, .045, .062), "f6e7bf"); s(blot(-.22, .34, .13, .024), "e9f1f2"); s(blot(-.13, .31, .10, .018), "f3f6f4")
        for r, c in (((.10, .22, 1.0), "8fabbc"), ((.02, .20, 2.2), "7f9d9c"), ((-.08, .16, 3.2), "6f8f6a"), ((-.24, .12, 5.1), "4f7340"), ((-.38, .07, .4), "3f5f33")): s(ridge(*r), c)
        for i in range(6): x = -.40 + i * .155; y = -.30 + .03 * (i % 2); [s([(x - .030 + k * .006, y + k * .055), (x + .030 - k * .006, y + k * .055), (x, y + .10 + k * .060)], ("2c4a2a", "33522f", "3d6037")[k]) for k in range(3)]
        s([(.16, -.30), (.27, -.30), (.27, -.22), (.16, -.22)], "efe2c8"); s([(.145, -.22), (.285, -.22), (.215, -.155)], "a8553a"); s([(.20, -.30), (.225, -.30), (.225, -.25), (.20, -.25)], "5a3a28")
    picture(draw)
@good(*FRAMES)
def painted_sea():
    def draw(s):
        s(WHOLE, "f0c9a0"); s([(-.5, .10), (.5, .10), (.5, .26), (-.5, .22)], "f6dcb6"); s(blot(-.26, .10, .055, .080), "fbeecb"); s([(-.5, -.5), (.5, -.5), (.5, .06), (-.5, .06)], "5b97a8"); s([(-.5, -.5), (.5, -.5), (.5, -.10), (-.5, -.08)], "3f7f97"); s([(-.5, -.5), (.5, -.5), (.5, -.32), (-.5, -.26)], "2f6a84")
        for i in range(9): y = .03 - i * .057; x = -.44 + (i * 37 % 60) / 100; s([(x, y), (x + .13, y - .006), (x + .27, y + .002), (x + .13, y + .008)], "a9d3d9" if i % 2 else "d9ecec")
        for i in range(4): s([(-.30 + .02 * i, .035 - i * .026), (-.22 - .02 * i, .035 - i * .026), (-.23 - .02 * i, .025 - i * .026), (-.29 + .02 * i, .025 - i * .026)], "fbeecb")
        s([(.03, -.03), (.29, -.03), (.24, -.11), (.08, -.11)], "6f4d34"); s([(.03, -.03), (.29, -.03), (.283, -.045), (.04, -.045)], "c9a05a"); s([(.156, -.03), (.163, -.03), (.163, .34), (.156, .34)], "4a3526"); s([(.17, .0), (.29, .01), (.17, .32)], "f6f0e2"); s([(.15, .02), (.07, .02), (.15, .26)], "e6d8bd")
    picture(draw)
@good(*FRAMES)
def painted_flowers():
    def draw(s):
        s(WHOLE, "e6dcc6"); s([(-.5, -.5), (.5, -.5), (.5, -.33), (-.5, -.33)], "b98f62"); q = [(cos(i * 2.4) * .25 * math.sqrt((i + 1) / 12), .13 + sin(i * 2.4) * .29 * math.sqrt((i + 1) / 12)) for i in range(12)]
        for x, y in q: s([(-.006, -.2), (.006, -.2), (x + .005, y), (x - .005, y)], "5d8344")
        for i in range(9): a = i * .7 + .2; x, y = cos(a) * .17, .02 + sin(a) * .16; s([(x, y), (x + cos(a + .5) * .05, y + sin(a + .5) * .07), (x + cos(a) * .10, y + sin(a) * .13), (x + cos(a - .5) * .05, y + sin(a - .5) * .07)], ("4f7340", "6f9450")[i % 2])
        for i, (x, y) in enumerate(q): c = (("c2506a", "a83c56"), ("e0a23a", "c4842a"), ("f7f2e4", "e0d6bc"), ("7a6aa8", "5f5090"))[i % 4]; s(blot(x, y, .060, .088, 20, .16, i), c[0]); s(blot(x, y, .034, .050, 16, .16, i + 2), c[1]); s(blot(x, y, .013, .019, 8), "f0c84a")
        s([(-.10, -.12), (-.13, -.18), (-.155, -.30), (-.13, -.38), (-.08, -.42), (.08, -.42), (.13, -.38), (.155, -.30), (.13, -.18), (.10, -.12)], "3f6f8c"); s([(-.149, -.27), (.149, -.27), (.153, -.31), (-.153, -.31)], "e6dcc6")
    picture(draw)
@good(*FRAMES)
def painted_stars():
    def draw(s):
        s(WHOLE, "1f4a5a"); star8 = lambda x, y, r, k: [(x + cos(tau * e / 16) * r * (1 if e % 2 == 0 else k) * .68, y + sin(tau * e / 16) * r * (1 if e % 2 == 0 else k)) for e in range(16)]
        for i in range(3):
            for k in range(2):
                x, y = (i - 1) / 3, k / 2 - .25
                for r, q, c in ((.235, .765, "d9b65a"), (.215, .765, "173a48"), (.195, .765, "2f7d6b"), (.130, .72, "efe6cf"), (.085, .72, "b5552e"), (.035, .8, "efe6cf")): s(star8(x, y, r, q), c)
        for i in range(4):
            for k in range(3): x, y = (i - 1.5) / 3, (k - 1) / 2; r = .062; s([p for p in [(max(-.5, min(.5, x + a * r * .68)), max(-.5, min(.5, y + b * r))) for a, b in ((1, 0), (0, 1), (-1, 0), (0, -1))]], "d9b65a")
    picture(draw)
@good("b8423a", "e6dcc0", "3f6f7a", "c9ccce")
def toaster():
    with P("case", "steel", .0012, .35) as p: p.box((.290, .165, .160), (0, .098, 0), WHITE, OWN, .030, None, 4); p.box((.270, .010, .140), (0, .013, 0), BLACK, 0, .003, None, 1)
    with P("trim", "steel", .0008) as p: p.box((.220, .0040, .100), (0, .1810, 0), STEEL, BARE, .0015, None, 1); [p.box((.190, .0014, .026), (0, .1835, z), BLACK, 0, 0) for z in (-.026, .026)]; [p.bar([(-.090 + i * .030, .1845, z - .012), (-.090 + i * .030, .1845, z + .012)], .0010, STEEL, BARE, 5) for i in range(7) for z in (-.026, .026)]
    with P("knobs", "plastic") as p: p.box((.018, .014, .040), (.1530, .125, 0), BLACK, 0, .004, None, 2); p.box((.003, .085, .008), (.1455, .105, 0), BLACK, 0, 0); p.lathe([(.001, 0), (.015, 0), (.0135, .012), (.001, .013)], BLACK, 0, 20, (.090, .055, .0795), X90); [p.lathe([(.001, 0), (.011, 0), (.010, .009), (.001, .009)], BLACK, 0, 12, (x, 0, z)) for x in (-.11, .11) for z in (-.055, .055)]
@good("d9dcdc", "2c2c30", "b8423a")
def microwave():
    with P("case", "steel", .0009, 5.2) as p: p.box((.480, .270, .340), (0, .150, -.012), WHITE, OWN, .008, None, 2); [p.box((.0010, .004, .120), (.2405, .100 + i * .012, -.03), BLACK, 0, 0) for i in range(9)]; [p.lathe([(.001, 0), (.016, 0), (.014, .016), (.001, .016)], BLACK, 0, 12, (x, 0, z)) for x in (-.20, .20) for z in (-.14, .12)]
    with P("door", "plastic", .004) as p: p.box((.355, .258, .022), (-.058, .150, .169), BLACK, 0, .006, None, 2); p.box((.010, .180, .012), (.094, .150, .196), STEEL, BARE, .004, None, 2); [p.box((.008, .010, .016), (.094, y, .184), STEEL, BARE, 0) for y in (.075, .225)]
    with P("window", "glass", .003) as p: p.box((.260, .165, .0020), (-.078, .150, .1812), hexa("20282c"), 0, 0)
    with P("panel", "plastic", .003) as p: p.box((.110, .258, .014), (.180, .150, .165), WHITE, OWN, .003, None, 1); p.box((.084, .030, .0014), (.180, .245, .1726), hexa("16302a"), 0, 0); [p.box((.006, .016, .0006), (.160 + i * .013, .245, .1736), hexa("7fe0b0"), 0, 0) for i in range(4)]; [p.box((.021, .015, .0030), (.153 + (i % 3) * .027, .212 - (i // 3) * .021, .1730), hexa("8d9499"), 0, .001, None, 1) for i in range(12)]; p.lathe([(.001, 0), (.020, 0), (.018, .014), (.001, .015)], STEEL, BARE, 24, (.180, .068, .1720), X90)
@good("e6dcc0", "b5552e", "d0a24a", "6f8f4a", "3f6f8c")
def kitchen_jar():
    with P("jar", "ceramic") as p: p.lathe(pots([(.001, 0), (.044, 0), (.048, .005), (.048, .118), (.044, .126)], .0040), WHITE, OWN, 32); p.ring((0, .104, 0), .0482, .0014, tone(WHITE, .7, .75), OWN, None, 32, 5)
    with P("lid", "wood") as p: p.lathe([(.001, .118), (.0390, .118), (.0390, .127), (.050, .127), (.051, .132), (.050, .139), (.012, .141), (.008, .147), (.013, .154), (.010, .161), (.001, .163)], PINE, WOOD, 28)
    with P("label", "card", .0002) as p: q = [(sin(a) * .0485, cos(a) * .0485) for a in [(i / 8 - .5) * 1.1 for i in range(9)]]; old = set(p.bm.faces); v = [[p.bm.verts.new((x, y, z)) for x, z in q] for y in (.040, .078)]; [p.bm.faces.new((v[0][i], v[0][i + 1], v[1][i + 1], v[1][i])) for i in range(8)]; p._own(set(p.bm.faces) - old, PAPER, 0)
@good("2c2c30", "e9e6dc")
def monitor():
    with P("stand", "steel", .003) as p: p.box((.230, .012, .170), (0, .006, -.010), WHITE, OWN, .005, None, 2); p.bar([(0, .010, -.045), (0, .180, -.050), (0, .260, -.030)], [.022, .017, .016], WHITE, OWN, 14)
    with P("case", "plastic", .0035, 1.6) as p: p.box((.560, .335, .024), (0, .305, .008), WHITE, OWN, .007, None, 2); p.box((.300, .190, .030), (0, .290, -.016), WHITE, OWN, .012, None, 2); [p.box((.180, .0030, .001), (0, .330 + i * .010, -.0312), BLACK, 0, 0) for i in range(4)]
    with P("screen", "glass", .0020) as p: p.box((.532, .300, .0014), (0, .312, .0210), hexa("10161a"), 0, 0)
    with P("picture", "card", .0002) as p:
        p.box((.528, .296, .0004), (0, .312, .0222), hexa("6fa3bd"), 0, 0)
        for i, (x, y, w, h, c) in enumerate(((0, .449, .528, .022, "33506e"), (-.135, .365, .200, .120, "f1f4f2"), (.125, .405, .220, .040, "dfe8ea"), (.125, .350, .220, .040, "dfe8ea"), (.085, .300, .140, .030, "c8d8dc"), (-.135, .255, .200, .070, "f0c36a"), (.150, .235, .170, .055, "8fbf9a"))): p.box((w, h, .0004), (x, y, .0228), hexa(c), 0, 0)
        for i in range(6): p.box((.160 - (i % 3) * .030, .005, .0004), (-.140 - (i % 3) * .012, .405 - i * .015, .0234), hexa("5b6a72"), 0, 0)
@good("2c2c30", "e9e6dc")
def keyboard():
    with P("case", "plastic", .0030, .25) as p: p.box((.430, .014, .145), (0, .008, 0), WHITE, OWN, .004, rx(.045), 1)
    with P("keys", "plastic", .0014) as p:
        for j in range(5):
            for i in range(14): p.box((.0235, .008, .021), (-.189 + i * .0291, .0185 - (j - 2) * .0012, -.054 + j * .0268), tone(hexa("596068"), .95, 1.05), 0, 0, rx(.045)) if not (j == 4 and 3 < i < 9) else None
        p.box((.138, .008, .021), (-.189 + 6 * .0291, .0185 - .0024, .0532), hexa("596068"), 0, 0, rx(.045))
@good("2c2c30", "e9e6dc")
def computer_mouse():
    with P("case", "plastic", .0020, .06) as p:
        p.lathe([(.001, 0), (.030, 0), (.033, .008), (.029, .022), (.016, .032), (.001, .034)], WHITE, OWN, 28); [setattr(v.co, "z", v.co.z * 1.65) for v in p.bm.verts]
    with P("wheel", "rubber") as p: p.lathe([(.001, -.003), (.007, -.003), (.007, .003), (.001, .003)], BLACK, 0, 14, (0, .0275, -.022), Z90)
@good("fbfaf4", "f4ecc8")
def papers():
    with P("sheets", "card", None, 0, .8) as p: [p.box((.210, .0050, .297), (rnd.uniform(-.004, .004), .0025 + i * .0050, rnd.uniform(-.005, .005)), tone(WHITE, .93, 1), OWN, 0, ry(rnd.uniform(-.05, .05))) for i in range(5)]
    with P("print", "card", .0002) as p: [p.box((.150 - .035 * (i % 4 == 3), .0003, .0035), (-.012 * (i % 4 == 3), .0252, -.105 + i * .0115), hexa("5b6066"), 0, 0) for i in range(16)]
@good("c9a05a", "33608c", "8a3230", "2f7d6b")
def folder():
    with P("sheets", "card", None, 0, .8) as p: p.box((.212, .016, .295), (.002, .0105, 0), CREAM, 0, 0)
    with P("cover", "card", None) as p: [p.box((.235, .0022, .315), (0, y, 0), WHITE, OWN, 0) for y in (.0012, .0200)]; p.box((.0024, .0205, .315), (-.1172, .0105, 0), WHITE, OWN, 0); p.box((.090, .0004, .040), (0, .0214, -.090), PAPER, 0, 0)
    with P("clip", "steel") as p: p.box((.030, .0245, .012), (.0, .0110, .1545), STEEL, BARE, .002, None, 1)
@good("2c2c30", "c23b2e", "33608c")
def stapler():
    with P("base", "steel", .002) as p: p.box((.040, .007, .150), (0, .0035, 0), BLACK, 0, .002, None, 1); p.box((.022, .016, .040), (0, .015, -.050), BLACK, 0, .003, None, 1)
    with P("arm", "steel", .0018) as p: p.box((.032, .022, .148), (0, .036, .002), WHITE, OWN, .007, rx(.10), 3); p.box((.018, .010, .130), (0, .0225, .006), STEEL, BARE, .001, rx(.10), 1)
@good("2c2c30", "b5403f", "e6dcc0")
def telephone():
    with P("case", "plastic", .0030, .35) as p: p.box((.190, .036, .200), (0, .022, 0), WHITE, OWN, .010, None, 3); p.box((.182, .030, .080), (0, .046, -.050), WHITE, OWN, .010, rx(.12), 3)
    with P("keys", "plastic", .0015) as p: p.box((.070, .0020, .024), (0, .0410, .020), hexa("9fb8a8"), 0, 0); [p.box((.017, .005, .0115), (-.024 + (i % 3) * .024, .0425, .044 + (i // 3) * .0145), CREAM, 0, .0012, None, 1) for i in range(12)]
    with P("handset", "plastic", .0030, .05) as p: p.bar([(-.095, .078, -.050), (-.070, .092, -.050), (0, .097, -.050), (.070, .092, -.050), (.095, .078, -.050)], [.015, .0135, .0125, .0135, .015], WHITE, OWN, 14); [p.lathe([(.001, 0), (.026, 0), (.027, .010), (.022, .022), (.001, .024)], WHITE, OWN, 24, (x, .060, -.050)) for x in (-.088, .088)]
    with P("cord", "rubber", None) as p: p.bar([(-.095 - .008 * sin(i * .1) + cos(i * 1.6) * .0055, .014 + sin(i * 1.6) * .0055 + .030 * max(0, 1 - i / 14), -.045 + i * .0016) for i in range(64)], .0017, BLACK, 0, 5)
@good("c9a24a", "c9ccce")
def desk_bell():
    with P("foot", "wood") as p: p.lathe([(.001, 0), (.046, 0), (.046, .008), (.040, .012), (.001, .012)], hexa("4a3224"), WOOD, 30)
    with P("bell", "steel", .0016) as p: p.lathe([(.0400, .014), (.0385, .022), (.030, .038), (.012, .046), (.0110, .0445), (.0285, .0365), (.0370, .0215), (.0385, .014)], WHITE, BARE + OWN, 32, closed=True)
    with P("button", "steel", None) as p: p.bar([(0, .012, 0), (0, .054, 0)], .0030, STEEL, BARE, 9); p.lathe([(.001, .053), (.008, .053), (.0085, .057), (.005, .060), (.001, .061)], WHITE, BARE + OWN, 18)
@good("2f5f8c", "b5653f", "e6dcc0")
def broken_pot():
    """A clay pot after its fall: the foot and curved pieces of its side, painted outside, bare clay inside."""
    clay = hexa("b5764f")
    for i in range(9):
        with P("s%d" % (i + 1), "ceramic", .0060) as p:
            a0 = rnd.uniform(0, tau); wide = rnd.uniform(.5, .95); high = rnd.uniform(.055, .115); r = .125; n = 6; old = set(p.bm.faces); g = []
            for side in (0, 1):
                rows = []
                for j in range(3): rows.append([p.bm.verts.new((sin((q / n - .5) * wide * (1 - .25 * abs(j - 1))) * (r - side * .006), cos((q / n - .5) * wide) * (r - side * .006) - r * cos(wide / 2) + .006, (j / 2 - .5) * high * (1 + .22 * sin(q * 2.1 + i + j)))) for q in range(n + 1)])
                g.append(rows)
            for j in range(2):
                for q in range(n): p.bm.faces.new((g[0][j][q], g[0][j + 1][q], g[0][j + 1][q + 1], g[0][j][q + 1]))
            p._own(set(p.bm.faces) - old, WHITE, OWN); mid = set(p.bm.faces)
            for j in range(2):
                for q in range(n): p.bm.faces.new((g[1][j][q], g[1][j][q + 1], g[1][j + 1][q + 1], g[1][j + 1][q]))
            rim = [(0, q) for q in range(n + 1)] + [(j, n) for j in (1, 2)] + [(2, q) for q in range(n - 1, -1, -1)] + [(1, 0)]
            for (j, q), (k, t) in zip(rim, rim[1:] + rim[:1]): p.bm.faces.new((g[0][j][q], g[0][k][t], g[1][k][t], g[1][j][q]))
            p._own(set(p.bm.faces) - mid, clay, 0); d = .10 + .27 * (i / 9); m = Matrix.Translation((cos(i * 2.4) * d, 0, sin(i * 2.4) * d * .7)) @ ry(a0)
            low = min(v.co.y for v in p.bm.verts); [setattr(v, "co", m @ (v.co - Vector((0, low, 0)))) for v in p.bm.verts]
    with P("foot", "ceramic") as p: p.lathe([(.001, 0), (.075, 0), (.092, .024), (.086, .022), (.070, .008), (.001, .008)], WHITE, OWN, 26, shape=lambda t, y: 1 + (.10 * sin(t * 5 + 1) if y > .015 else 0))

if __name__ == "__main__" and "--" in sys.argv: things.run(ALL)
