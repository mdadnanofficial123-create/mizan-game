"""Models the pieces that all buildings of Mizan share. The sizes come from scripts/world/facade.gd.
Run in Blender:  blender -b --factory-startup -P pieces.py -- OUT.glb OUT.blend
Written in the axes of the game: x right, y up, z out of the wall. The wall is at z = 0, the opening is 1.4 x 1.5 m.
The colour of a corner is stored as the game reads it: rgb with the soft shade of corners in it, alpha = texture * 12 / 255.
White takes the colour of the house."""
import bpy, bmesh, math, random, sys
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree

W, H = 1.4, 1.5
WHITE = (1, 1, 1)
def hexa(s): return tuple(int(s[i:i + 2], 16) / 255 for i in (0, 2, 4))
IRON, ALU, CREAM, WOOD, GREEN = map(hexa, ("2b2f33", "4a5056", "e4e0d6", "7d5a3c", "4f7568"))

class Piece:
    def __init__(self, name, plain=False):
        self.name, self.plain, self.bm = name, plain, bmesh.new()
        self.col = self.bm.faces.layers.float_vector.new("tint"); self.skin = self.bm.faces.layers.int.new("skin")
    def _own(self, faces, c, skin):
        for f in faces: f[self.col] = c[:3]; f[self.skin] = skin; f.smooth = True
    def box(self, size, at, c=WHITE, skin=1, bevel=0.008, turn=None, cuts=2):
        old = set(self.bm.faces)
        m = Matrix.Translation(at) @ (turn or Matrix()) @ Matrix.Diagonal((*size, 1))
        v = bmesh.ops.create_cube(self.bm, size=1, matrix=m)["verts"]
        if bevel and not self.plain:
            e = {e for x in v for e in x.link_edges}
            bmesh.ops.bevel(self.bm, geom=list(e), offset=min(bevel, min(size) * .3), segments=cuts, profile=.5, affect="EDGES")
        self._own(set(self.bm.faces) - old, c, skin)
    def sweep(self, shape, path, c=WHITE, skin=1, closed=False, up=Vector((0, 0, 1)), caps=True):
        """`shape` is a list of (away, out): how far to the side of the path and how far along `up`."""
        old, rings, n = set(self.bm.faces), [], len(path)
        path = [Vector(p) for p in path]
        for i, p in enumerate(path):
            a = (p - path[i - 1]).normalized() if i or closed else None
            b = (path[(i + 1) % n] - p).normalized() if i < n - 1 or closed else None
            a, b = a or b, b or a
            sa, sb = a.cross(up).normalized(), b.cross(up).normalized()
            s = (sa + sb).normalized(); s /= max(.35, s.dot(sa))
            rings.append([self.bm.verts.new(p + s * x + up * y) for x, y in shape])
        k = len(shape)
        for i in range(n if closed else n - 1):
            r, q = rings[i], rings[(i + 1) % n]
            for j in range(k): self.bm.faces.new((r[j], r[(j + 1) % k], q[(j + 1) % k], q[j]))
        if caps and not closed:
            self.bm.faces.new(rings[0]); self.bm.faces.new(rings[-1][::-1])
        self._own(set(self.bm.faces) - old, c, skin)
    def tube(self, path, r, c=IRON, skin=0, sides=6):
        """A round bar along any path."""
        old, rings, path = set(self.bm.faces), [], [Vector(p) for p in path]
        side = None
        for i, p in enumerate(path):
            d = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
            if side is None: side = d.orthogonal().normalized()
            side = (side - d * side.dot(d)).normalized(); o = d.cross(side)
            rings.append([self.bm.verts.new(p + (side * math.cos(t) + o * math.sin(t)) * r) for t in [math.tau * k / sides for k in range(sides)]])
        for a, b in zip(rings, rings[1:]):
            for j in range(sides): self.bm.faces.new((a[j], a[(j + 1) % sides], b[(j + 1) % sides], b[j]))
        self.bm.faces.new(rings[0][::-1]); self.bm.faces.new(rings[-1])
        self._own(set(self.bm.faces) - old, c, skin)
    def turned(self, prof, at, c, skin=0, sides=14, turn=None):
        """A turned shape. `prof` is a list of (radius, height)."""
        old, m = set(self.bm.faces), Matrix.Translation(at) @ (turn or Matrix())
        rings = [[self.bm.verts.new(m @ Vector((math.cos(t) * r, y, math.sin(t) * r))) for t in [math.tau * k / sides for k in range(sides)]] for r, y in prof]
        for a, b in zip(rings, rings[1:]):
            for j in range(sides): self.bm.faces.new((a[j], b[j], b[(j + 1) % sides], a[(j + 1) % sides]))
        self.bm.faces.new(rings[0]); self.bm.faces.new(rings[-1][::-1])
        self._own(set(self.bm.faces) - old, c, skin)
    def leaf(self, at, size, d, c):
        old, d = set(self.bm.faces), Vector(d).normalized()
        s = d.orthogonal().normalized() * size * .42
        n = d.cross(s).normalized() * size * .15
        p = [Vector(at), Vector(at) + d * size * .5 + s + n, Vector(at) + d * size, Vector(at) + d * size * .5 - s + n]
        self.bm.faces.new([self.bm.verts.new(q) for q in p]); self._own(set(self.bm.faces) - old, tuple(x * 1.0 for x in c), 9)  # 9: a leaf, taken out again in finish()
    low = .42  # How dark the deepest corner gets.
    def finish(self, blocker=True):
        bm = self.bm
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
        closed = [f for f in bm.faces if all(len(e.link_faces) == 2 for e in f.edges)]
        bmesh.ops.recalc_face_normals(bm, faces=closed)
        bmesh.ops.triangulate(bm, faces=bm.faces); bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.calc_area() < 1e-9], context='FACES_ONLY')
        for e in bm.edges: e.smooth = len(e.link_faces) == 2 and e.calc_face_angle(9) < math.radians(42)
        bm.normal_update(); bm.faces.ensure_lookup_table()
        # The soft shade where pieces meet: how much of the sky each corner sees, with the wall behind it.
        shade = bm.copy()
        if blocker: shade.faces.new([shade.verts.new(p) for p in ((-3, -3, 0), (3, -3, 0), (3, 3, 0), (-3, 3, 0))])
        tree, rnd = BVHTree.FromBMesh(shade), random.Random(5)
        rays = []
        while len(rays) < 40:
            v = Vector([rnd.uniform(-1, 1) for _ in range(3)])
            if .1 < v.length < 1: rays.append(v.normalized())
        seen = {}
        def ao(p, n):
            key = (p.to_tuple(3), n.to_tuple(1))
            if key not in seen:
                got = tot = 0
                for r in rays:
                    r = r if r.dot(n) > 0 else -r
                    w = r.dot(n); tot += w
                    hit = tree.ray_cast(p + n * .004 + r * .002, r, .45)[3]
                    got += w * (1 if hit is None else min(1, hit / .45) * .8)
                seen[key] = got / tot if tot else 1
            return seen[key]
        me = bpy.data.meshes.new(self.name)
        rows = []; free = bm.verts.layers.int.get("free")
        for f in bm.faces:
            c, sk = f[self.col], f[self.skin]; slot, sk = sk // 100, sk % 100  # A slot takes a colour that the game gives, see indoor.py.
            for l in f.loops:
                n = Vector()
                for g in l.vert.link_faces:
                    if g is f or g.normal.dot(f.normal) > .75: n += g.normal * g.calc_area()
                n = n.normalized() if n.length > 1e-9 else f.normal.copy()
                k = self.low + (1 - self.low) * ao(l.vert.co, n)
                if sk == 15 and f.normal.z > .9: k = 1  # The open face of a wall section: the next one must fit to it without a seam.
                elif sk != 9 and max(e.calc_length() for e in f.edges) > .6: k = max(k, .86)
                if sk == 9: sk, k = 0, .80 + .4 * (l.vert.index * 7 % 10) / 10  # Leaves let light through.
                rows.append((*[x * k for x in c], (sk * 12 + (5 if free and sk == 8 and l.vert[free] else slot)) / 255))
        for v in bm.verts: v.co = (v.co.x, -v.co.z, v.co.y)
        bm.to_mesh(me); shade.free()
        att = me.color_attributes.new("Color", "FLOAT_COLOR", "CORNER")
        att.data.foreach_set("color", [x for r in rows for x in r]); me.color_attributes.active_color = att
        ob = bpy.data.objects.new(self.name, me); bpy.context.collection.objects.link(ob)
        m = ob.modifiers.new("Weighted", "WEIGHTED_NORMAL"); m.keep_sharp = True
        me.materials.append(MAT); bm.free()
        return ob, len(me.polygons)

# Shapes that are drawn along an edge: (away from the opening, out of the wall)
STONE = [(0, 0), (0, .10), (.012, .118), (.03, .118), (.036, .106), (.075, .106), (.083, .125), (.10, .14), (.125, .14), (.135, .128), (.135, 0)]
FLAT = [(0, 0), (0, .115), (.008, .125), (.055, .125), (.062, .117), (.062, 0)]
def simple(shape): return [shape[0], (0, max(y for _, y in shape)), (shape[-1][0], max(y for _, y in shape)), shape[-1]]
def cornice(p, wide, y, out, high):
    """A moulded hood or sill: straight above, curved below."""
    prof = [(0, 0), (out, 0), (out, -high * .32), (out * .9, -high * .4), (out * .72, -high * .5), (out * .56, -high * .72), (out * .5, -high), (0, -high)]
    if p.plain: prof = [(0, 0), (out, 0), (out * .5, -high), (0, -high)]
    old = set(p.bm.faces)
    ends = [[p.bm.verts.new((s * (wide / 2 + z * .55), y + dy, z)) for z, dy in prof] for s in (-1, 1)]
    for j in range(len(prof)): p.bm.faces.new((ends[0][j], ends[0][(j + 1) % len(prof)], ends[1][(j + 1) % len(prof)], ends[1][j]))
    p.bm.faces.new(ends[0]); p.bm.faces.new(ends[1]); p._own(set(p.bm.faces) - old, WHITE, 1)
def around(top=H / 2): return [(-W / 2, -H / 2, 0), (-W / 2, top, 0), (W / 2, top, 0), (W / 2, -H / 2, 0)]
def surround(p, shape, closed=True):
    q = [(x, y) for x, y in (simple(shape) if p.plain else shape)]
    p.sweep([(-x, y) for x, y in q], around(), closed=closed)
def sash(p, x0, x1, y0, y1, z, c, wide=.05, deep=.045, skin=0):
    """One leaf of a window: four rails with a slanted inner edge and a dark seal against the glass."""
    prof = [(0, -deep / 2), (0, deep / 2 - .006), (.006, deep / 2), (wide * .62, deep / 2), (wide, deep / 2 - .02), (wide, -deep / 2)]
    if p.plain: prof = [(0, 0), (0, deep / 2), (wide, deep / 2), (wide, 0)]
    path = [(x0, y0, z), (x0, y1, z), (x1, y1, z), (x1, y0, z)]
    p.sweep(prof, path, c, skin, closed=True)
    if not p.plain:
        p.sweep([(wide, -.01), (wide, deep / 2 - .024), (wide + .008, deep / 2 - .03), (wide + .008, -.01)], path, hexa("1d2022"), 0, closed=True)
def handle(p, x, y, z, c=hexa("b9bcbd")):
    p.box((.026, .10, .012), (x, y, z), c, 0, .004); p.box((.018, .018, .035), (x, y + .02, z + .02), c, 0, .004); p.box((.02, .11, .014), (x, y - .025, z + .04), c, 0, .005)
def scroll(p, at, r, flip=1, turns=1.35, thick=.006, z=0, up=1):
    n = 22; pts = []
    for i in range(n + 1):
        t = i / n; a = t * turns * math.tau; q = r * (1 - .82 * t)
        pts.append((at[0] + flip * (r - math.cos(a) * q) - flip * r, at[1] + up * math.sin(a) * q, at[2] + z))
    p.tube(pts, thick, IRON, 0, 4)

def modern(p):
    surround(p, FLAT)
    p.box((W + .26, .035, .21), (0, -H / 2 - .045, .105), WHITE, 1, .008, Matrix.Rotation(.06, 4, "X"))
    if not p.plain: p.box((W + .26, .03, .012), (0, -H / 2 - .072, .208), WHITE, 1, .004)
    p.sweep([(0, 0), (0, .05), (.028, .05), (.028, 0)], around(), ALU, 0, closed=True)
    sash(p, -W / 2 + .025, .235, -H / 2 + .025, H / 2 - .025, .05, ALU)
    sash(p, .18, W / 2 - .025, -H / 2 + .025, H / 2 - .025, .034, ALU)
    if not p.plain:
        handle(p, .208, -.05, .078)
        for x in (-.45, .45): p.box((.05, .006, .012), (x, -H / 2 + .008, .055), hexa("15181a"), 0, 0)
def classic(p):
    surround(p, STONE)
    cornice(p, W + .34, H / 2 + .29, .24, .15); cornice(p, W + .34, -H / 2 - .06, .22, .10)
    # Key stone, wider above, with a raised face
    old = set(p.bm.faces)
    pts = [(-.075, H / 2 - .02), (.075, H / 2 - .02), (.115, H / 2 + .19), (-.115, H / 2 + .19)]
    a, b = [p.bm.verts.new((x, y, 0)) for x, y in pts], [p.bm.verts.new((x * .88, y, .175)) for x, y in pts]
    p.bm.faces.new(a); p.bm.faces.new(b)
    for i in range(4): p.bm.faces.new((a[i], a[(i + 1) % 4], b[(i + 1) % 4], b[i]))
    p._own(set(p.bm.faces) - old, WHITE, 1)
    for x in (-.66, .66):  # Brackets below the sill, curled
        if p.plain: p.box((.12, .2, .14), (x, -H / 2 - .26, .07)); continue
        prof = [(0, 0), (.16, 0), (.165, -.03), (.15, -.075), (.115, -.10), (.09, -.12), (.082, -.16), (.06, -.20), (.03, -.215), (0, -.22)]
        old = set(p.bm.faces)
        e = [[p.bm.verts.new((x + s * .055, -H / 2 - .155 + y, z)) for z, y in prof] for s in (-1, 1)]
        for j in range(len(prof)): p.bm.faces.new((e[0][j], e[0][(j + 1) % len(prof)], e[1][(j + 1) % len(prof)], e[1][j]))
        p.bm.faces.new(e[0]); p.bm.faces.new(e[1]); p._own(set(p.bm.faces) - old, WHITE, 1)
    for s in (-1, 1): sash(p, min(0, s * (W / 2 - .01)), max(0, s * (W / 2 - .01)), -H / 2 + .01, H / 2 - .01, .04, CREAM)
    for s in (-1, 1): p.box((W / 2 - .11, .026, .03), (s * W / 4, .30, .042), CREAM, 0, .006)
    if not p.plain: p.box((.035, H - .04, .02), (0, 0, .072), CREAM, 0, .008); handle(p, 0, -.12, .088, hexa("a88a4a"))
def shutters(p):
    surround(p, [(x * .62, y * .8) for x, y in STONE]); cornice(p, W + .24, -H / 2 - .045, .22, .09)
    for s in (-1, 1):
        sash(p, min(0, s * (W / 2 - .01)), max(0, s * (W / 2 - .01)), -H / 2 + .01, H / 2 - .01, .04, CREAM)
        for y in (-.25, .25): p.box((W / 2 - .11, .024, .03), (s * W / 4, y, .042), CREAM, 0, .006)
        x = s * (W / 2 + .345); w = .48
        for e in (-1, 1): p.box((.062, H + .02, .042), (x + e * (w / 2 - .031), 0, .072), GREEN, 4, .006)
        for y, h in ((-H / 2 + .05, .11), (0, .08), (H / 2 - .04, .08)): p.box((w - .124, h, .038), (x, y, .072), GREEN, 4, .006)
        if p.plain: p.box((w - .1, H, .02), (x, 0, .06), GREEN, 4); continue
        for i in range(24):
            y = -H / 2 + .125 + i * .0565
            if abs(y) > .055 and y < H / 2 - .09: p.box((w - .12, .045, .008), (x, y, .072), GREEN, 4, 0, Matrix.Rotation(.75, 4, "X"))
        for y in (-.5, .5):
            p.box((.13, .026, .008), (s * (W / 2 + .15), y, .098), IRON, 0, 0); p.tube([(s * (W / 2 + .095), y - .035, .095), (s * (W / 2 + .095), y + .035, .095)], .011, sides=6)
        p.tube([(x, -H / 2 - .06, .03), (x, -H / 2 - .05, .12), (x, -H / 2 + .04, .125)], .007, sides=5)
def bow(k, wide, high): return (k * wide, H / 2 + high * (1 - abs(k) ** 1.9) ** .75)
def arched(p):
    n = 9 if p.plain else 23; q = STONE if not p.plain else simple(STONE)
    path = [(-W / 2, -H / 2, 0)] + [(*bow(-1 + 2 * i / (n - 1), W / 2, .46), 0) for i in range(n)] + [(W / 2, -H / 2, 0)]
    p.sweep([(-x, y) for x, y in q], path); cornice(p, W + .30, -H / 2, .24, .13)
    if not p.plain:  # A second, thin arch over the first, on two small heads
        path = [(-W / 2 - .19, H / 2 - .06, 0)] + [(*bow(-1 + 2 * i / (n - 1), W / 2 + .19, .62), 0) for i in range(n)] + [(W / 2 + .19, H / 2 - .06, 0)]
        p.sweep([(0, 0), (0, .06), (-.02, .085), (-.045, .09), (-.05, .06), (-.05, 0)], path)
        for s in (-1, 1): p.box((.11, .07, .11), (s * (W / 2 + .205), H / 2 - .08, .05), bevel=.015)
    old = set(p.bm.faces); f = [bow(-1 + 2 * i / (n - 1), W / 2, .46) for i in range(n)]
    p.bm.faces.new([p.bm.verts.new((x, y, .012)) for x, y in f][::-1]); p._own(set(p.bm.faces) - old, hexa("3a4c56"), 0)
    p.box((W, .07, .06), (0, H / 2, .045), WOOD, 4, .008)
    for s in (-1, 1):
        sash(p, min(0, s * (W / 2 - .01)), max(0, s * (W / 2 - .01)), -H / 2 + .01, H / 2 - .035, .04, WOOD, skin=4)
        p.box((W / 2 - .11, .026, .03), (s * W / 4, -.02, .042), WOOD, 4, .006)
    if p.plain: return
    top = lambda x: bow(max(-1, min(1, x / (W / 2))), W / 2, .46)[1]
    for i in range(-9, 10):  # Lattice in the arch
        for d in (-1, 1):
            pts = [(i * .13 + d * t * .05, H / 2 + .03 + t * .05) for t in range(10)]
            pts = [q for q in pts if abs(q[0]) < W / 2 - .01 and q[1] < top(q[0]) - .005]
            if len(pts) > 1: p.tube([(pts[0][0], pts[0][1], .035), (pts[-1][0], pts[-1][1], .035)], .010, WOOD, 0, 4)
    handle(p, 0, -.12, .078, hexa("a88a4a"))
def grille(p):
    surround(p, [(x * .8, y * .9) for x, y in STONE]); cornice(p, W + .28, -H / 2 - .06, .27, .11)
    for s in (-1, 1): sash(p, min(0, s * (W / 2 - .01)), max(0, s * (W / 2 - .01)), -H / 2 + .01, H / 2 - .01, .04, CREAM)
    y0, y1 = -H / 2 + .02, -H / 2 + .74
    for y in (y0 + .02, y1 - .14, y1): p.box((W + .10, .022, .016), (0, y, .24), IRON, 0, .003)
    for x in (-W / 2 - .04, W / 2 + .04):
        for y in (y0 + .02, y1): p.box((.018, .018, .24), (x, y, .125), IRON, 0, 0)
    if p.plain: return
    for i in range(11):  # Bars with a belly
        x = -W / 2 + .02 + i * .136
        p.tube([(x, y0, .24), (x, y0 + .12, .27), (x, y0 + .26, .305), (x, y0 + .40, .28), (x, y1 - .14, .24)], .0075, sides=5)
    for i in range(5):
        x = -W / 2 + .156 + i * .272
        for f in (-1, 1): scroll(p, (x + f * .062, y1 - .07, .24), .056, f, z=0)
        p.turned([(.0, -.012), (.014, 0), (.0, .014)], (x, y1 - .07, .24), IRON, sides=6)
def cooler(p):
    grey, dark = hexa("d4d6d4"), hexa("2c3033")
    p.box((.9, .62, .34), (0, 0, 0), grey, 0, .03, cuts=3)
    p.box((.012, .52, .003), (.165, 0, .171), hexa("9a9d9b"), 0, 0)
    for x in (-.32, .32): p.box((.05, .035, .46), (x, -.335, -.02), dark, 0, .006); p.box((.05, .26, .02), (x, -.22, -.25), dark, 0, 0)
    c = Vector((-.13, 0, .172))
    p.turned([(.262, 0), (.262, .006), (.245, .006), (.24, -.0), (.0, .0)], c, dark, sides=12 if p.plain else 28, turn=Matrix.Rotation(math.pi / 2, 4, "X"))
    if p.plain: return
    for i in range(5):  # The blades of the fan
        a = math.tau * i / 5; m = Matrix.Translation(c + Vector((0, 0, .006))) @ Matrix.Rotation(a, 4, "Z") @ Matrix.Translation((.12, 0, 0)) @ Matrix.Rotation(.35, 4, "X")
        p.box((.2, .11, .004), m.to_translation(), hexa("5a6064"), 0, 0, m.to_3x3().to_4x4())
    for i in range(7):
        r = .035 + i * .035; p.tube([c + Vector((math.cos(t) * r, math.sin(t) * r, .024)) for t in [math.tau * k / 20 for k in range(21)]], .0028, grey, 0, 3)
    for i in range(6):
        d = Vector((math.cos(math.pi * i / 6), math.sin(math.pi * i / 6), 0)) * .25; p.tube([c - d + Vector((0, 0, .026)), c + d + Vector((0, 0, .026))], .0035, grey, 0, 4)
    p.turned([(.045, 0), (.045, .012), (.03, .02)], c + Vector((0, 0, .022)), grey, sides=12, turn=Matrix.Rotation(math.pi / 2, 4, "X"))
    for i in range(9): p.box((.2, .012, .012), (.30, -.2 + i * .045, .172), dark, 0, 0)
    p.box((.09, .03, .004), (.31, .24, .171), hexa("3c6e9a"), 0, 0)
    p.tube([(.45, -.18, -.05), (.52, -.19, -.05), (.54, -.24, -.08), (.54, -.62, -.2), (.54, -.95, -.215)], .016, hexa("c9c6bd"), 0, 6)
def flowers(p):
    r, clay = random.Random(4), hexa("9c5a3c")
    if p.plain: p.box((1.1, .18, .2), (0, 0, 0), clay, 0)
    else:
        old = set(p.bm.faces); prof = [(0, -.09, .82), (0, .07, 1), (0, .07, 1.06), (0, .10, 1.06), (0, .10, .94), (0, .05, .92)]
        rings = [[p.bm.verts.new((sx * .55 * k, y, sz * .10 * k)) for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for _, y, k in prof]
        for a, b in zip(rings, rings[1:]):
            for j in range(4): p.bm.faces.new((a[j], b[j], b[(j + 1) % 4], a[(j + 1) % 4]))
        p.bm.faces.new(rings[0]); p._own(set(p.bm.faces) - old, clay, 0)
        old = set(p.bm.faces); p.bm.faces.new([p.bm.verts.new(v.co) for v in rings[-1]][::-1]); p._own(set(p.bm.faces) - old, hexa("3a2a1e"), 0)
    greens, blooms = [hexa(x) for x in ("4f7a3a", "5d8b45", "3f662f")], [hexa(x) for x in ("c2446a", "d8577c", "e8c84a", "f0ece2")]
    for i in range(24 if p.plain else 150):
        at = (r.uniform(-.5, .5), .08 + r.random() * .06, r.uniform(-.07, .1)); d = (r.uniform(-.7, .7), r.uniform(.2, 1), r.uniform(-.3, 1))
        p.leaf(at, r.uniform(.12, .2) if p.plain else r.uniform(.07, .13), d, r.choice(greens))
    for i in range(10 if p.plain else 26):
        at = Vector((r.uniform(-.52, .52), r.uniform(.16, .28), r.uniform(-.04, .18)))
        c = r.choice(blooms)
        for k in range(2 if p.plain else 5):
            a = math.tau * k / 5; p.leaf(at, .085 if p.plain else .052, (math.cos(a), .5, math.sin(a) + .4), c)
def slab(p, wide, deep):
    prof = [(0, 0), (deep, 0), (deep, -.05), (deep - .02, -.065), (deep - .05, -.09), (deep - .07, -.14), (deep - .10, -.16), (0, -.16)]
    if p.plain: prof = [(0, 0), (deep, 0), (deep - .06, -.16), (0, -.16)]
    old = set(p.bm.faces)
    e = [[p.bm.verts.new((s * (wide / 2 + (z - deep if z else -.1)), y, z)) for z, y in prof] for s in (-1, 1)]
    for j in range(len(prof)): p.bm.faces.new((e[0][j], e[0][(j + 1) % len(prof)], e[1][(j + 1) % len(prof)], e[1][j]))
    p.bm.faces.new(e[0]); p.bm.faces.new(e[1]); p._own(set(p.bm.faces) - old, WHITE, 1)
FLOOR = -H / 2 - .22
def rail_path(w, d): return [(-w / 2, 0, .02), (-w / 2, 0, d), (w / 2, 0, d), (w / 2, 0, .02)]
def balcony(p):
    w, d = 2.3, .92; slab(p, w, d); y = 0
    for x in (-.8, .8):  # Curled brackets
        prof = [(0, -.16), (.62, -.16), (.63, -.22), (.56, -.27), (.44, -.29), (.33, -.33), (.25, -.42), (.17, -.52), (.08, -.56), (0, -.57)]
        if p.plain: prof = [(0, -.16), (.62, -.16), (0, -.57)]
        old = set(p.bm.faces)
        e = [[p.bm.verts.new((x + s * .065, b, a)) for a, b in prof] for s in (-1, 1)]
        for j in range(len(prof)): p.bm.faces.new((e[0][j], e[0][(j + 1) % len(prof)], e[1][(j + 1) % len(prof)], e[1][j]))
        p.bm.faces.new(e[0]); p.bm.faces.new(e[1]); p._own(set(p.bm.faces) - old, WHITE, 1)
    path = rail_path(w - .14, d - .07)
    for h, t in ((.08, .02), (.86, .016), (1.0, .03)):
        p.sweep([(-t / 1.4, -t / 2), (-t / 1.4, t / 2), (t / 1.4, t / 2), (t / 1.4, -t / 2)], [(a, h, c) for a, _, c in path], IRON, 0, up=Vector((0, 1, 0)))
    for a, _, c in path[1:3]: p.box((.032, 1.02, .032), (a, .51, c), IRON, 0, .004); p.turned([(.012, 0), (.03, .025), (.03, .04), (.0, .07)], (a, 1.02, c), IRON, sides=8)
    spots = [(-1.08 + i * .108, d - .07) for i in range(21)] + [(s * (w / 2 - .07), .12 + i * .108) for s in (-1, 1) for i in range(7)]
    for i, (x, z) in enumerate(spots[::3] if p.plain else spots):
        if p.plain: p.box((.03, .78, .012), (x, .47, z), IRON, 0); continue
        p.tube([(x, .08, z), (x, .86, z)], .0075, sides=4)
        if i % 2: p.turned([(.008, -.05), (.018, -.02), (.018, .02), (.008, .05)], (x, .47, z), IRON, sides=6)
    if p.plain: return
    for i in range(10):
        x = -.972 + i * .216
        for f in (-1, 1): scroll(p, (x + f * .05, .932, d - .07), .045, f, thick=.005)
def balcony_lived(p):
    """A closed parapet with a rail, plants, washing and a chair."""
    w, d = 2.3, 1.0; slab(p, w, d); r = random.Random(9)
    path = rail_path(w - .10, d - .07)
    p.sweep([(-.05, 0), (-.05, .62), (.05, .62), (.05, 0)], path, WHITE, 1, up=Vector((0, 1, 0)))
    p.sweep([(-.075, .62), (-.075, .68), (.075, .68), (.075, .62)], path, WHITE, 1, up=Vector((0, 1, 0)))
    pipe = rail_path(w - .10, d - .07)
    p.tube([(a, .95, c) for a, _, c in pipe], .022, sides=4 if p.plain else 8)
    for a, c in ((-1.1, d - .07), (-.37, d - .07), (.37, d - .07), (1.1, d - .07)): p.tube([(a, .68, c), (a, .95, c)], .014, sides=4 if p.plain else 6)
    cloth = [hexa(x) for x in ("d8d2c4", "7f9fb0", "b5574a", "e6dfcf", "5f7d6c")]
    x = -.95
    for i in range(4):  # Washing over the rail
        wide = r.uniform(.26, .42); c = cloth[i]; n = 3 if p.plain else 9; old = set(p.bm.faces); rows = []
        for k in range(n + 1):
            u = k / n; fold = 0 if p.plain else .012 * math.sin(u * 14 + i)
            low = .95 - r.uniform(.42, .46) - .1 * (i % 2)
            rows.append([p.bm.verts.new((x + u * wide, yy, d - .07 + zz + fold)) for yy, zz in ((.62 + .05, -.04), (.95, -.028), (.978, 0), (.95, .03), ((.95 + low) / 2, .085), (low, .09))])
        for a, b in zip(rows, rows[1:]):
            for j in range(5): p.bm.faces.new((a[j], b[j], b[j + 1], a[j + 1]))
        p._own(set(p.bm.faces) - old, c, 0); x += wide + .04
    for px, pz, s in ((.8, .72, 1.0), (.98, .42, .8)):  # Pots with plants
        p.turned([(.085 * s, 0), (.12 * s, .2 * s), (.135 * s, .2 * s), (.135 * s, .24 * s), (.10 * s, .23 * s)], (px, 0, pz), hexa("a5613f"), sides=8 if p.plain else 16)
        for i in range(18 if p.plain else 90):
            a = r.uniform(0, math.tau); q = Vector((math.cos(a) * r.uniform(.0, .16), r.uniform(.25, .95) * s, math.sin(a) * r.uniform(.0, .16)))
            p.leaf(Vector((px, 0, pz)) + q, r.uniform(.09, .17) * (1.7 if p.plain else 1), (math.cos(a), r.uniform(.1, .9), math.sin(a)), hexa(r.choice(("4f7a3a", "5d8b45", "3f662f"))))

MAT = None
def main(out, blend):
    global MAT
    bpy.ops.wm.read_factory_settings(use_empty=True)
    MAT = bpy.data.materials.new("piece"); MAT.use_nodes = True
    nt = MAT.node_tree; vc = nt.nodes.new("ShaderNodeVertexColor"); vc.layer_name = "Color"
    gamma = nt.nodes.new("ShaderNodeGamma"); gamma.inputs[1].default_value = 2.2
    pr = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"); pr.inputs["Roughness"].default_value = .7
    nt.links.new(vc.outputs[0], gamma.inputs[0]); nt.links.new(gamma.outputs[0], pr.inputs["Base Color"])
    info = {}
    for i, (name, f) in enumerate((("0", modern), ("1", classic), ("2", shutters), ("3", arched), ("4", grille), ("cooler", cooler), ("flowers", flowers), ("balcony", balcony), ("lived", balcony_lived))):
        for plain in (False, True):
            p = Piece(name + ("_far" if plain else "_near"), plain); f(p); ob, info[p.name] = p.finish()
            ob["row"] = i
    # Stand in the origin for the game, side by side in the file for people.
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_yup=True, export_apply=True, export_vertex_color="ACTIVE", export_materials="EXPORT", export_texcoords=False, export_extras=False)
    for ob in bpy.data.objects: ob.location = (ob["row"] * 3, 0 if ob.name.endswith("near") else 4, 1.6)
    bpy.ops.wm.save_as_mainfile(filepath=blend, compress=True)
    return info
if __name__ == "__main__" and "--" in sys.argv:
    a = sys.argv[sys.argv.index("--") + 1:]; print(main(a[0], a[1]))
