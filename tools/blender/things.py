"""Things one holds, carries or kicks: every thing is made of parts, and every part of one real material. Own work.

blender -b --factory-startup -P tools/blender/things.py -- <things.glb> <things.json> <file.blend>

Written in the axes of the game: +Y up, metres. What is held has the middle of the hand in the origin and points up; loose things
have their middle there. The object of a part is called <thing>-<part>-<material>. The weight is not guessed: it is the volume of the
part (or its surface times the thickness of the sheet) times the density in data/materials.json. scripts/world/things.gd reads both files.
A corner colour is stored as in pieces.py; slot 1 takes the colour that the game gives, slot 2 is wood with the grain lying across."""
import bpy, bmesh, json, math, os, random, sys
from mathutils import Vector, Matrix
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import pieces
from pieces import Piece, hexa

BARE, WOOD, ACROSS, CLOTH, OWN = 7, 4, 204, 8, 100
OAK, PINE, ASH, DARK, STEEL, BRASS, BLACK, CORK = map(hexa, ("8a5f38", "c79b66", "d3a874", "2a2c30", "b4b9bd", "b08a42", "1d1e20", "b98a58"))
RUBBER, ORANGE, WHITE, PAPER, LEATHER = map(hexa, ("26272a", "ea6a1f", "f4f2ec", "ece4d0", "5e3a26"))
DENSITY = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../godot_project/data/materials.json")))["materials"]
tau = math.tau
X90 = Matrix.Rotation(math.pi / 2, 4, "X"); Z90 = Matrix.Rotation(math.pi / 2, 4, "Z")
made, weights, kinds, more = [], {}, {}, {}
rnd = random.Random(11)

class Part(Piece):
    """`wall` is the thickness of the sheet when the thing is hollow, None when it is solid."""
    def __init__(self, thing, name, of, wall=None):
        super().__init__("%s-%s-%s" % (thing, name, of)); self.thing, self.part, self.of, self.wall = thing, name, of, wall
    def ring(self, at, r, thick, c, skin=0, turn=None, sides=20, around=8):
        old = set(self.bm.faces); m = Matrix.Translation(at) @ (turn or Matrix())
        v = [[self.bm.verts.new(m @ Vector((math.cos(tau * i / sides) * (r + math.cos(tau * j / around) * thick), math.sin(tau * j / around) * thick, math.sin(tau * i / sides) * (r + math.cos(tau * j / around) * thick)))) for j in range(around)] for i in range(sides)]
        for i in range(sides):
            for j in range(around): self.bm.faces.new((v[i][j], v[i][(j + 1) % around], v[(i + 1) % sides][(j + 1) % around], v[(i + 1) % sides][j]))
        self._own(set(self.bm.faces) - old, c, skin)
    def lathe(self, prof, c, skin=0, sides=24, at=(0, 0, 0), turn=None, shape=None, closed=False, bare=False):
        """Like turned(), but the outline may come back on the inside (`closed`), and `shape(angle, y)` stretches the radius."""
        old = set(self.bm.faces); m = Matrix.Translation(at) @ (turn or Matrix()); rings = []
        for r, y in prof:
            rings.append([self.bm.verts.new(m @ Vector((math.cos(t) * r * (shape(t, y) if shape else 1), y, math.sin(t) * r * (shape(t, y) if shape else 1)))) for t in [tau * k / sides for k in range(sides)]])
        pairs = list(zip(rings, rings[1:])) + ([(rings[-1], rings[0])] if closed else [])
        for a, b in pairs:
            for j in range(sides): self.bm.faces.new((a[j], b[j], b[(j + 1) % sides], a[(j + 1) % sides]))
        if not closed and not bare: self.bm.faces.new(rings[0]); self.bm.faces.new(rings[-1][::-1])
        self._own(set(self.bm.faces) - old, c, skin)
    def bar(self, path, radii, c, skin=0, sides=12):
        """A round bar whose thickness changes along the path."""
        old, rings, path, side = set(self.bm.faces), [], [Vector(p) for p in path], None
        for i, p in enumerate(path):
            d = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
            if side is None: side = d.orthogonal().normalized()
            side = (side - d * side.dot(d)).normalized(); o = d.cross(side); r = radii[i] if isinstance(radii, (list, tuple)) else radii
            rings.append([self.bm.verts.new(p + (side * math.cos(t) + o * math.sin(t)) * r) for t in [tau * k / sides for k in range(sides)]])
        for a, b in zip(rings, rings[1:]):
            for j in range(sides): self.bm.faces.new((a[j], a[(j + 1) % sides], b[(j + 1) % sides], b[j]))
        self.bm.faces.new(rings[0][::-1]); self.bm.faces.new(rings[-1]); self._own(set(self.bm.faces) - old, c, skin)
    def done(self):
        b = self.bm.copy(); bmesh.ops.recalc_face_normals(b, faces=b.faces); bmesh.ops.triangulate(b, faces=b.faces)
        area = sum(f.calc_area() for f in b.faces); room = abs(b.calc_volume()); b.free()
        size = area * self.wall if self.wall else room
        kilos = size * DENSITY[self.of]["density"] + getattr(self, "extra", 0)  # And what is inside, where it is not modelled.
        lo = Vector([min(v.co[k] for v in self.bm.verts) for k in range(3)]); hi = Vector([max(v.co[k] for v in self.bm.verts) for k in range(3)])
        ob, faces = self.finish(blocker=False); ob["thing"] = self.thing
        weights.setdefault(self.thing, {})[self.part] = {"of": self.of, "kilos": round(kilos, 4), "at": [round(x, 4) for x in lo], "to": [round(x, 4) for x in hi], "faces": faces}
        made.append(ob)

def line(a, b, n): return [Vector(a).lerp(Vector(b), i / (n - 1)) for i in range(n)]
def bend(at, r, a, b, n, plane="zy"):
    """Points on a bow from angle a to b."""
    out = []
    for i in range(n):
        t = a + (b - a) * i / (n - 1); p = Vector(at); p[{"x": 0, "z": 2}[plane[0]]] += math.cos(t) * r; p[1] += math.sin(t) * r; out.append(p)
    return out

def stick():
    s = Part("stick", "shaft", "wood"); path = line((0, -.085, 0), (0, .765, 0), 26)
    knot = lambda i: .0014 * (i % 6 == 3) + rnd.uniform(-.0003, .0003)
    s.bar([p + Vector((.0022 * math.sin(i * .8), 0, .0018 * math.cos(i * .6))) for i, p in enumerate(path)], [.0128 - .0030 * i / 25 + knot(i) for i in range(26)], hexa("6e4727"), WOOD, 14); s.done()
    h = Part("stick", "handle", "wood")  # The crook that hangs over an arm. The hand holds it from above.
    h.bar([Vector((0, -.080, 0)), Vector((0, -.098, .000))] + bend((0, -.098, -.045), .045, 0, -math.pi * .98, 18) + [Vector((0, -.080, -.090)), Vector((0, -.066, -.089))], [.0128, .0135] + [.0142] * 18 + [.0138, .0105], hexa("7d5230"), WOOD, 14); h.done()
    c = Part("stick", "collar", "steel", .0008); c.lathe([(.0134, -.078), (.0148, -.075), (.0148, -.060), (.0134, -.057)], BRASS, BARE, 18); c.done()
    f = Part("stick", "foot", "rubber"); f.lathe([(.0106, .735), (.0125, .738), (.0130, .764), (.0165, .768), (.0170, .785), (.0150, .790), (.0135, .787)], RUBBER, 0, 18); f.done()

def bat():
    b = Part("bat", "body", "wood")
    b.lathe([(.006, -.098), (.020, -.096), (.0245, -.088), (.0235, -.080), (.0150, -.070), (.0125, -.050), (.0122, .02), (.0128, .12), (.0145, .20), (.0185, .28), (.0245, .36), (.0300, .44), (.0326, .52), (.0332, .60), (.0326, .67), (.0290, .705), (.020, .720), (.008, .726)], ASH, WOOD, 28); b.done()
    g = Part("bat", "grip", "cloth", .0016)
    old = []; n = 78  # Tape wound round the handle: each turn lies a little over the one before.
    g.bar([Vector((math.cos(t) * .0128, -.062 + .205 * i / n, math.sin(t) * .0128)) for i in range(n + 1) for t in [tau * i / 6]], .0021, hexa("22262c"), CLOTH, 6)
    g.lathe([(.0126, -.066), (.0141, -.063), (.0141, .143), (.0126, .148)], hexa("22262c"), CLOTH, 20); g.done()

def umbrella():
    s = Part("umbrella", "shaft", "steel", .0008); s.bar([(0, -.06, 0), (0, .74, 0)], .0050, STEEL, BARE, 12); s.lathe([(.004, .735), (.0065, .74), (.0055, .775), (.0025, .79)], DARK, 0, 12); s.done()
    h = Part("umbrella", "handle", "wood"); h.bar([(0, .03, 0), (0, -.09, 0)] + bend((0, -.09, -.032), .032, 0, -math.pi, 14) + [Vector((0, -.075, -.064))], [.0095, .0115] + [.0120] * 14 + [.0105], hexa("6a4126"), WOOD, 14)
    h.done()
    c = Part("umbrella", "cover", "cloth", .0011)  # Eight folds wound round the shaft.
    prof = [(.0075, .115), (.020, .130), (.0285, .165), (.0300, .23), (.0275, .33), (.0230, .45), (.0175, .56), (.0120, .66), (.0070, .735)]
    fine = []
    for (a, ya), (b, yb) in zip(prof, prof[1:]):
        for i in range(4): fine.append((a + (b - a) * i / 4, ya + (yb - ya) * i / 4))
    c.lathe(fine + [prof[-1]], WHITE, CLOTH + OWN, 64, shape=lambda t, y: 1 + .20 * (abs(math.sin(t * 4 + y * 9)) ** .6 - .55)); c.done()
    b = Part("umbrella", "strap", "cloth"); b.ring((0, .27, 0), .0315, .0035, WHITE, CLOTH + OWN, None, 24, 6); b.box((.012, .014, .006), (.0, .27, .036), BRASS, 0, .002); b.done()
    r = Part("umbrella", "ribs", "steel")
    for i in range(8):
        t = tau * (i + .5) / 8; r.bar([(math.cos(t) * .017, .108, math.sin(t) * .017), (math.cos(t) * .019, .132, math.sin(t) * .019)], [.0022, .0014], STEEL, BARE, 6)
    r.done()

def umbrella_open():
    """The same umbrella, open: eight ribs with a stretcher each, and cloth that is drawn in between them. The rim is .57 from the shaft."""
    s = Part("umbrella_open", "shaft", "steel", .0008); s.bar([(0, -.06, 0), (0, .96, 0)], .0050, STEEL, BARE, 12); s.lathe([(.004, .955), (.0075, .96), (.0060, .995), (.0025, 1.02)], DARK, 0, 12)
    s.lathe([(.0052, .640), (.0105, .642), (.0105, .672), (.0052, .674)], DARK, 0, 14); s.done()
    h = Part("umbrella_open", "handle", "wood"); h.bar([(0, .03, 0), (0, -.09, 0)] + bend((0, -.09, -.032), .032, 0, -math.pi, 14) + [Vector((0, -.075, -.064))], [.0095, .0115] + [.0120] * 14 + [.0105], hexa("6a4126"), WOOD, 14); h.done()
    out = lambda u: (u * .57, .955 - .205 * u ** 2.1)  # A rib from the crown (0) to the tip (1).
    c = Part("umbrella_open", "cover", "cloth", .0002); old = set(c.bm.faces); sides, rows = 64, 9; skins = []
    for low in (0, .0018):
        rings = []
        for j in range(rows):
            u = .012 + .988 * j / (rows - 1); r, y = out(u); ring = []
            for i in range(sides):
                t = tau * i / sides; k = abs(math.sin(t * 4))  # 0 at a rib, 1 in the middle of a field.
                far = r * (1 - .085 * k * u - .02 * k); ring.append(c.bm.verts.new((math.cos(t) * far, y + .004 - low - .012 * k * u, math.sin(t) * far)))
            rings.append(ring)
        skins.append(rings)
    for n, rings in enumerate(skins):
        for x, y in zip(rings, rings[1:]):
            for i in range(sides):
                q = (x[i], x[(i + 1) % sides], y[(i + 1) % sides], y[i]); c.bm.faces.new(q if n else q[::-1])
    for i in range(sides): c.bm.faces.new((skins[0][-1][i], skins[0][-1][(i + 1) % sides], skins[1][-1][(i + 1) % sides], skins[1][-1][i]))
    c.bm.faces.new(skins[0][0]); c.bm.faces.new(skins[1][0][::-1]); c._own(set(c.bm.faces) - old, WHITE, CLOTH + OWN); c.done()
    b = Part("umbrella_open", "ribs", "steel", .0004)
    for i in range(8):
        t = tau * i / 8; at = lambda r, y: (math.cos(t) * r, y, math.sin(t) * r)
        b.bar([at(*out(u)) for u in [.02 + .98 * k / 10 for k in range(11)]], [.0017] * 10 + [.0012], STEEL, BARE, 6); r, y = out(.52); b.bar([at(.009, .657), at(r, y - .002)], .0015, STEEL, BARE, 6); r, y = out(1); b.box((.007, .007, .007), at(r, y), DARK, 0, .002)
    b.done()

def pan():
    turn = X90  # The open side looks along +Z.
    b = Part("pan", "bowl", "steel"); prof = [(.0, .0), (.098, .0), (.108, .004), (.118, .016), (.129, .043), (.1335, .046), (.1335, .049), (.1275, .0485), (.1155, .019), (.1055, .0075), (.096, .0042), (.0, .0042)]
    prof = [(max(r, .0008), y) for r, y in prof]
    b.lathe(prof, hexa("34363a"), 0, 48, (0, .305, -.02), turn); b.done()
    h = Part("pan", "handle", "plastic"); h.bar([(0, -.075, .018), (0, -.062, .019), (0, -.02, .020), (0, .04, .019), (0, .10, .017), (0, .135, .014)], [.006, .0115, .0128, .0118, .0125, .0100], BLACK, 0, 16)
    h.ring((0, -.076, .018), .0085, .0028, BLACK, 0, Z90 @ X90, 16, 6); h.done()
    a = Part("pan", "arm", "steel"); a.box((.024, .06, .0035), (0, .158, .013), STEEL, BARE, .001, Matrix.Rotation(-.12, 4, "X"))
    for x, y in ((-.010, .170), (.010, .170), (0, .184)): a.lathe([(.0045, 0), (.0045, .003), (.0025, .0045)], STEEL, BARE, 10, (x, y, .013), turn)
    a.done()

def pipe():
    b = Part("pipe", "tube", "steel"); b.lathe([(.0168, -.115), (.0168, .60), (.0140, .60), (.0140, -.115)], hexa("8b9196"), BARE, 24, closed=True)
    for i in range(7): b.ring((0, -.112 + i * .0036, 0), .0166, .0010, hexa("a4a9ad"), BARE, None, 24, 5)
    b.done()
    c = Part("pipe", "coupling", "steel"); c.lathe([(.0170, .578), (.0225, .580), (.0238, .586), (.0238, .628), (.0225, .634), (.0170, .636)], hexa("7a5f4b"), BARE, 24, closed=True)
    for i in range(6):
        t = tau * i / 6; c.box((.004, .036, .010), (math.cos(t) * .0242, .607, math.sin(t) * .0242), hexa("7a5f4b"), BARE, .001, Matrix.Rotation(-t, 4, "Y"))
    c.done()

def bottle():
    g = Part("bottle", "glass", "glass"); out = [(.0010, -.0935), (.0125, -.0935), (.0140, -.092), (.0140, -.086), (.0125, -.084), (.0118, -.060), (.0135, -.020), (.0220, .022), (.0315, .050), (.0345, .072), (.0350, .100), (.0350, .195), (.0335, .203), (.0290, .206), (.012, .200), (.001, .196)]
    g.lathe(out[1:-1] + [(.012, .197), (.0270, .200), (.0315, .196), (.0322, .100), (.0318, .074), (.0288, .052), (.0195, .024), (.0110, -.018), (.0095, -.060), (.0095, -.0935)], hexa("3c7a49"), 0, 32); g.done()
    l = Part("bottle", "label", "card", .0004); l.lathe([(.0350, .092), (.0354, .092), (.0354, .172), (.0350, .172)], PAPER, 0, 40); l.lathe([(.0354, .108), (.0357, .108), (.0357, .128), (.0354, .128)], hexa("3f6b46"), 0, 40)
    l.lathe([(.0354, .140), (.0356, .140), (.0356, .145), (.0354, .145)], BRASS, 0, 40); l.done()

def spade():
    s = Part("spade", "shaft", "wood"); s.bar(line((0, -.255, 0), (0, .60, 0), 12), [.0145, .0155, .0158, .0160, .0162, .0162, .0162, .0162, .0162, .0160, .0158, .0150], hexa("a87a48"), WOOD, 16); s.done()
    h = Part("spade", "handle", "wood"); h.bar([(-.052, -.345, 0), (.052, -.345, 0)], .0135, hexa("a87a48"), WOOD, 14)
    for x in (-1, 1): h.bar([(x * .052, -.350, 0), (x * .050, -.318, 0), (x * .030, -.285, 0), (x * .008, -.262, 0), (0, -.235, 0)], [.0105, .0105, .0110, .0120, .0100], hexa("a87a48"), WOOD, 12)
    h.done()
    b = Part("spade", "blade", "steel"); rows = []; old = set(b.bm.faces)  # Bowed across, bent at the shoulders, a sharp lower edge.
    for k in range(15):
        v = k / 14; row = []
        for side in (1, -1):
            for i in (range(13) if side > 0 else range(12, -1, -1)):
                u = i / 6 - 1; half = .094 - .012 * v; y = .600 + .275 * v - .030 * v ** 6 * u * u * 2
                z = -.030 * (1 - u * u) * (1 - .55 * v) - .010 * v + .012; thick = .0011 * (1 - .75 * max(0, v - .8) / .2)
                row.append(b.bm.verts.new((u * half, y, z + side * thick)))
        rows.append(row)
    n = len(rows[0])
    for a, c in zip(rows, rows[1:]):
        for j in range(n): b.bm.faces.new((a[j], a[(j + 1) % n], c[(j + 1) % n], c[j]))
    b.bm.faces.new(rows[0][::-1]); b.bm.faces.new(rows[-1]); b._own(set(b.bm.faces) - old, hexa("8f959a"), BARE)
    for x in (-1, 1): b.box((.066, .006, .018), (x * .060, .600, .008), hexa("8f959a"), BARE, .0015)
    b.done()
    c = Part("spade", "socket", "steel", .0018); c.lathe([(.0168, .42), (.0182, .423), (.0190, .56), (.0205, .64), (.0150, .70), (.004, .735)], hexa("7f868b"), BARE, 20, shape=lambda t, y: 1 if y < .58 else 1 - .55 * abs(math.sin(t)) * (y - .58) / .15); 
    for y in (.45, .52): c.lathe([(.005, 0), (.005, .003), (.0028, .005)], STEEL, BARE, 10, (0, y, .0182), X90)
    c.done()

def plank():
    b = Part("plank", "board", "wood"); old = set(b.bm.faces); rows = []  # Sawn wood: not quite straight, one end broken off.
    for i in range(16):
        v = i / 15; y = -.10 + .86 * v; w = .0445 + rnd.uniform(-.0008, .0008); d = .0108; warp = .006 * math.sin(v * 2.6)
        jag = [0, 0, 0, 0] if i < 15 else [.030, -.012, .006, .022]
        rows.append([b.bm.verts.new(p) for p in ((-w, y + jag[0], -d + warp), (w * .2, y + jag[1] * .8, -d + warp), (w, y + jag[2], -d + warp), (w, y + jag[2] * .6, d + warp), (-w * .1, y + jag[1], d + warp), (-w, y + jag[3], d + warp))])
    for a, c in zip(rows, rows[1:]):
        for j in range(6): b.bm.faces.new((a[j], a[(j + 1) % 6], c[(j + 1) % 6], c[j]))
    b.bm.faces.new(rows[0][::-1]); b.bm.faces.new(rows[-1]); b._own(set(b.bm.faces) - old, PINE, WOOD); b.done()
    n = Part("plank", "nails", "steel")
    for x, y, lean in ((-.022, .60, .2), (.018, .66, -.5), (.004, .71, .9)):
        z = .006 * math.sin((y + .1) / .86 * 2.6); n.bar([(x, y, z - .012), (x, y, z + .024), (x + .010 * lean, y + .006 * lean, z + .042)], [.0016, .0016, .0004], hexa("7a6a5e"), BARE, 7); n.lathe([(.0042, 0), (.0042, .0016), (.003, .0022)], hexa("7a6a5e"), BARE, 10, (x, y, z - .011), Matrix.Rotation(-math.pi / 2, 4, "X"))
    n.done()

def torch():
    b = Part("torch", "body", "steel", .0022); prof = [(.004, -.0820), (.0150, -.0815), (.0168, -.079), (.0168, -.066)]
    for i in range(16): prof += [(.0166, -.0600 + i * .0085), (.0174, -.0585 + i * .0085), (.0174, -.0545 + i * .0085), (.0166, -.0530 + i * .0085)]
    b.lathe(prof + [(.0168, .085), (.0185, .092), (.0270, .118), (.0285, .126), (.0285, .160), (.0270, .163), (.0245, .163), (.0245, .152), (.004, .125)], hexa("2f3338"), BARE, 32)
    for i in range(12):
        t = tau * i / 12; b.box((.003, .026, .005), (math.cos(t) * .0283, .143, math.sin(t) * .0283), hexa("2f3338"), BARE, .0008, Matrix.Rotation(-t, 4, "Y"))
    b.done()
    l = Part("torch", "lens", "glass"); l.lathe([(.0244, .1575), (.0244, .1600), (.015, .1615), (.002, .1620), (.002, .1575)], hexa("dfeaf0"), 0, 24); l.done()
    c = Part("torch", "cone", "steel", .0004); c.lathe([(.0238, .1560), (.018, .144), (.010, .134), (.0040, .130), (.0040, .138), (.0008, .139)], hexa("e8eaec"), BARE, 24); c.done()
    k = Part("torch", "switch", "rubber"); k.box((.009, .018, .005), (0, .072, .0172), RUBBER, 0, .002); k.done()

def rod():
    g = Part("rod", "grip", "wood"); g.lathe([(.007, -.225), (.0135, -.222), (.0150, -.21), (.0140, -.17), (.0118, -.13), (.0125, -.07), (.0118, .00), (.0125, .06), (.0140, .10), (.0110, .125), (.007, .130)], CORK, 0, 22); g.done()
    b = Part("rod", "blank", "plastic"); b.bar([Vector((0, .10 + 1.42 * i / 14, .012 * (i / 14) ** 2)) for i in range(15)], [.0066 - .0052 * i / 14 for i in range(15)], hexa("23303a"), 0, 12)
    for y in (.14, .45, .78, 1.08): b.lathe([(.0072 - y * .0032, 0), (.0078 - y * .0032, .002), (.0078 - y * .0032, .018), (.0072 - y * .0032, .02)], hexa("8d2f2f"), 0, 14, (0, y, 0))
    b.done()
    e = Part("rod", "eyes", "steel")
    for i, y in enumerate((.40, .70, .97, 1.20, 1.38, 1.518)):
        r = .012 - .0018 * i; z = .012 * ((y - .1) / 1.42) ** 2 - r - .0045; e.ring((0, y, z), r, .0009, STEEL, BARE, None, 16, 5)
        e.bar([(0, y - .018, z + r + .002), (0, y, z + r)], .0009, STEEL, BARE, 5)
    e.done()
    r = Part("rod", "reel", "steel", .0012); r.box((.010, .055, .007), (0, .035, -.0165), DARK, 0, .002); r.bar([(0, .035, -.018), (0, .033, -.055)], [.005, .0065], DARK, 0, 10)
    r.lathe([(.004, -.030), (.0200, -.028), (.0225, -.022), (.0150, -.016), (.0140, .010), (.0215, .014), (.0215, .018), (.004, .020)], STEEL, BARE, 28, (0, .055, -.072)); r.lathe([(.012, -.05), (.0165, -.045), (.0175, -.030), (.010, -.026)], DARK, 0, 20, (0, .055, -.072))
    r.bar([(.0165, .020, -.072), (.040, .020, -.072), (.044, .000, -.078), (.052, -.010, -.080)], .0028, STEEL, BARE, 8); r.bar([(.050, -.012, -.080), (.072, -.012, -.080)], [.0055, .0070], DARK, 0, 12)
    r.ring((0, .070, -.072), .0250, .0011, STEEL, BARE, X90, 22, 5); r.done()
    l = Part("rod", "line", "plastic", .0002); l.bar([(0, .068, -.055), (0, .40, -.0135), (0, .70, -.010), (0, .97, -.005), (0, 1.20, .001), (0, 1.38, .007), (0, 1.518, .010)], .0005, hexa("cfe0e6"), 0, 4); l.done()

def cone():
    b = Part("cone", "foot", "rubber"); b.box((.40, .020, .40), (0, -.283, 0), hexa("2c2d2f"), 0, .008)
    for x in (-1, 1):
        for z in (-1, 1): b.box((.06, .010, .06), (x * .155, -.2985, z * .155), hexa("2c2d2f"), 0, .003)
    b.done()
    c = Part("cone", "body", "plastic", .0028); c.lathe([(.158, -.267), (.150, -.262), (.142, -.245), (.040, .275), (.036, .290), (.031, .291), (.028, .280), (.028, .24)], ORANGE, 0, 32, bare=True); c.done()
    s = Part("cone", "bands", "plastic", .0004)
    r = lambda y: .142 + (.040 - .142) * (y + .245) / .52
    for a, d in ((-.11, .02), (.09, .18)): s.lathe([(r(a) + .0002, a), (r(a) + .0016, a + .002), (r(d) + .0016, d - .002), (r(d) + .0002, d)], hexa("eef0ee"), 0, 32)
    s.done()

def crate():
    """One metre wide here, the game makes it as big as it needs. Every board is a piece of its own for the breaking."""
    b = .5; t = .012
    for k, (ax, name) in enumerate((("z", "front"), ("z", "back"), ("x", "left"), ("x", "right"), ("y", "floor"), ("y", "lid"))):
        s = 1 if k % 2 == 0 else -1; p = Part("crate", name, "wood")
        for i in range(5):
            m = -.4 + i * .2; w = .186 + rnd.uniform(-.004, .004); k_ = rnd.uniform(.84, 1.06); tone = tuple(c * k_ for c in PINE); lean = rnd.uniform(-.004, .004)
            if ax == "z": p.box((.93 + rnd.uniform(0, .012), w, t), (lean, m, s * (b - t * 1.5)), tone, 204, .004, None, 1)
            elif ax == "x": p.box((t, w, .93 + rnd.uniform(0, .012)), (s * (b - t * 1.5), m, lean), tone, 204, .004, None, 1)
            else: p.box((w, t, .93 + rnd.uniform(0, .012)), (m, -s * (b - t * 1.5), lean), tone, 4, .004, None, 1)
        p.done()
    f = Part("crate", "frame", "wood"); q = b - t * .5; w = .085
    for x in (-1, 1):
        for z in (-1, 1):
            f.box((w, 1.0, t), (x * (b - w / 2), 0, z * q), OAK, 4, .004, None, 1); f.box((t, 1.0, w - t), (x * q, 0, z * (b - t - (w - t) / 2)), OAK, 4, .004, None, 1)
    for y in (-1, 1):
        for s in (-1, 1): f.box((1 - 2 * w, w, t), (0, y * (b - w / 2), s * q), OAK, 204, .004, None, 1); f.box((t, w, 1 - 2 * w), (s * q, y * (b - w / 2), 0), OAK, 204, .004, None, 1)
    long = math.hypot(1 - 2 * w, 1 - 2 * w)
    for s in (-1, 1): f.box((w * .9, long - .03, t * .9), (0, 0, s * q), OAK, 4, .004, Matrix.Rotation(s * math.pi / 4, 4, "Z"), 1); f.box((t * .9, long - .03, w * .9), (s * q, 0, 0), OAK, 4, .004, Matrix.Rotation(s * math.pi / 4, 4, "X"), 1)
    f.done()
    n = Part("crate", "nails", "steel")
    for s in (-1, 1):
        for x in (-1, 1):
            for y in (-.4, -.2, 0, .2, .4): n.lathe([(.0065, 0), (.0065, .0015), (.004, .003)], hexa("6d6f72"), BARE, 7, (x * (b - w / 2), y, s * b - (.0 if s > 0 else 0)), Matrix.Rotation(s * math.pi / 2, 4, "X"))
    n.done()

def ball():
    """32 panels: 12 with five corners, 20 with six. The seams lie deeper. A radius of one, the game makes it as big as it needs."""
    g = (1 + 5 ** .5) / 2; ico = [Vector(p) for s in (-1, 1) for t in (-1, 1) for p in ((0, s, t * g), (s, t * g, 0), (t * g, 0, s))]
    skin = Part("ball", "skin", "rubber", .0012); close = lambda a, c: a is not c and (a - c).length < 2.01
    def panel(corners, slot):
        mid = sum(corners, Vector()) / len(corners); x = (corners[0] - mid).normalized(); y = mid.normalized().cross(x)
        corners = sorted(corners, key=lambda p: math.atan2((p - mid).dot(y), (p - mid).dot(x))); n = len(corners); old = set(skin.bm.faces); rings = []
        for k, high in ((1, .974), (.965, .990), (.90, 1.0), (.60, 1.004), (.30, 1.004)):
            rings.append([skin.bm.verts.new((mid + (corners[i].lerp(corners[(i + 1) % n], j / 3) - mid) * k).normalized() * high) for i in range(n) for j in range(3)])
        for a, c in zip(rings, rings[1:]):
            for j in range(len(a)): skin.bm.faces.new((a[j], a[(j + 1) % len(a)], c[(j + 1) % len(a)], c[j]))
        top = skin.bm.verts.new(mid.normalized() * 1.004)
        for j in range(len(rings[-1])): skin.bm.faces.new((rings[-1][j], rings[-1][(j + 1) % len(rings[-1])], top))
        skin._own(set(skin.bm.faces) - old, WHITE, slot)
    for a in ico: panel([a.lerp(c, 1 / 3) for c in ico if close(a, c)], OWN)
    for i, a in enumerate(ico):
        for j, c in enumerate(ico[:i]):
            for d in ico[:j]:
                if close(a, c) and close(a, d) and close(c, d): panel([p.lerp(q, 1 / 3) for p in (a, c, d) for q in (a, c, d) if p is not q], 0)
    skin.done()

def tyre():
    b = Part("tyre", "rubber", "rubber"); out = [(.190, -.078), (.200, -.088), (.225, -.100), (.255, -.106), (.280, -.103), (.297, -.094), (.306, -.080), (.311, -.040), (.3125, 0)]
    prof = out + [(r, -y) for r, y in out[-2::-1]]; inner = [(.194, .070), (.225, .0935), (.262, .0985), (.290, .088), (.3025, .04), (.3025, -.04), (.290, -.088), (.262, -.0985), (.225, -.0935), (.194, -.070)]
    b.lathe(prof + inner, RUBBER, 0, 72, closed=True)
    for i in range(36):  # Blocks of the tread, three across and shifted.
        for k, y in enumerate((-.062, 0, .062)):
            t = tau * (i + (.5 if k == 1 else 0)) / 36; r = .3135 if k == 1 else .3095
            b.box((.012, .048, .040), (math.cos(t) * r, y, math.sin(t) * r), RUBBER, 0, 0, Matrix.Rotation(-t, 4, "Y") @ Matrix.Rotation((k - 1) * .10, 4, "Z") @ Matrix.Rotation(.22 * (1 if k != 1 else -1), 4, "X"), 1)
    for y in (-1, 1):
        for r in (.215, .243, .272): b.ring((0, y * (.0955 if r < .22 else .1045 if r < .25 else .1045), 0), r, .0024, RUBBER, 0, None, 48, 5)
    b.done()

def barrel():
    b = Part("barrel", "shell", "steel", .0011); prof = [(.2830, -.436)]
    for y in (-.30, -.145, .145, .30):
        big = .009 if abs(y) < .2 else .004; prof += [(.2830, y - .022), (.2830 + big * .7, y - .010), (.2830 + big, y), (.2830 + big * .7, y + .010), (.2830, y + .022)]
    b.lathe(prof + [(.2830, .436)], WHITE, OWN, 48, bare=True); b.done()
    for s, name in ((-1, "bottom"), (1, "lid")):
        l = Part("barrel", name, "steel", .0012); l.lathe([(.002, s * .424), (.262, s * .424), (.274, s * .428), (.278, s * .438), (.2885, s * .440), (.2905, s * .434), (.2885, s * .424), (.2835, s * .422)], WHITE, OWN, 48)
        if s > 0:
            for x, r in ((.18, .034), (-.19, .022)): l.lathe([(r * 1.25, 0), (r * 1.2, .004), (r, .005), (r * .95, .013), (r * .5, .013), (r * .45, .008), (.001, .008)], STEEL, BARE, 20, (x, .424, .03))
        l.done()

def wallet():
    a = Part("wallet", "leather", "cloth")
    for s, y, tilt in ((-1, -.006, 0), (1, .006, .05)): a.box((.112, .0032, .090), (.0, y, 0), LEATHER, 0, .0014, Matrix.Rotation(tilt, 4, "Z"), 2)
    a.bar([(-.056, -.006, -.045), (-.056, -.006, .045)], .0018, LEATHER, 0, 6); a.box((.004, .014, .090), (-.0565, 0, 0), LEATHER, 0, .0015)
    for i in range(24): a.box((.0026, .0006, .0008), (-.05 + i * .0044, .0079 + (-.05 + i * .0044) * .05, .0415), hexa("c9a071"), 0, 0)
    a.done()
    c = Part("wallet", "cards", "plastic")
    for i, tone in enumerate(("33506e", "c2453c", "d9cfbd")): c.box((.086, .0009, .054), (.004 + i * .003, -.0025 + i * .0016, .004 - i * .006), hexa(tone), 0, .0003, None, 1)
    c.done()
    n = Part("wallet", "notes", "card")
    for i in range(3): n.box((.106, .0004, .066), (.006 + i * .002, .0024 + i * .0007, -.006), hexa("7f9a72"), 0, 0)
    n.done()

ALL = [stick, bat, umbrella, umbrella_open, pan, pipe, bottle, spade, plank, torch, rod, cone, crate, ball, tyre, barrel, wallet]
def main(ALL, glb, table, blend):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    m = pieces.MAT = bpy.data.materials.new("thing"); m.use_nodes = True; nt = m.node_tree
    vc = nt.nodes.new("ShaderNodeVertexColor"); vc.layer_name = "Color"; gamma = nt.nodes.new("ShaderNodeGamma"); gamma.inputs[1].default_value = 2.2
    pr = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"); pr.inputs["Roughness"].default_value = .5; nt.links.new(vc.outputs[0], gamma.inputs[0]); nt.links.new(gamma.outputs[0], pr.inputs["Base Color"])
    for f in ALL: f()
    bpy.ops.export_scene.gltf(filepath=glb, export_format="GLB", export_yup=True, export_apply=True, export_vertex_color="ACTIVE", export_materials="EXPORT", export_texcoords=True, export_extras=False)
    out = {k: {"kilos": round(sum(p["kilos"] for p in v.values()), 3), "parts": v, **({"kinds": kinds[k]} if k in kinds else {}), **more.get(k, {})} for k, v in weights.items()}
    json.dump(out, open(table, "w"), indent=1, sort_keys=True)
    for i, f in enumerate(ALL):
        for ob in made:
            if ob["thing"] == f.__name__: ob.location = (i * 1.2, 0, 0)
    bpy.ops.wm.save_as_mainfile(filepath=blend, compress=True)
    return {k: (v["kilos"], sum(p["faces"] for p in v["parts"].values())) for k, v in out.items()}
def run(ALL):
    """Called with the arguments behind --. Blender for the Store comes back at once, so the end of the work is written to %TEMP%/things.log."""
    a = sys.argv[sys.argv.index("--") + 1:]; log = open(os.path.join(os.environ.get("TEMP", "."), "things.log"), "w")
    try: log.write(json.dumps(main(ALL, *a)) + "\nDONE\n")
    except Exception:
        import traceback; log.write(traceback.format_exc() + "\nDONE\n")
    log.close()
if __name__ == "__main__" and "--" in sys.argv: run(ALL)
