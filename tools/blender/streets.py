"""Models the streets of Mizan: lamps, traffic lights, signs, poles, kerbs, covers, marks. One .glb for each piece.
Run in Blender:  blender -b --factory-startup -P streets.py -- OUT_DIR [names]
Axes of the game: x across, y up, z forward, the ground at 0. Every file holds parts, each as "<part>_near" and "<part>_far".
The colour of a corner is its paint, its alpha says what it is made of (MADE_OF). The shader is street.gdshader, and
scripts/world/street_kit.gd puts the pieces into the world. Shapes come from vehicles.py."""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, bmesh
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
import vehicles
from vehicles import Shape, hexa, smooth, words

MADE_OF = ["paint", "zinc", "iron", "stone", "concrete", "wood", "sheet", "lens", "plastic", "cable", "tar", "mark", "earth", "brass"]
vehicles.KINDS[:] = MADE_OF
vehicles.TINT.clear()
vehicles.TINT.update(dict(zip(MADE_OF, map(hexa, ("33393d", "9da3a6", "46484a", "a9a59b", "a39f96", "6b5138", "e6e4dc", "15181a", "24272a", "1b1c1d", "35373a", "dcd9cf", "4d3f30", "9c7b3e")))))
COAT, OLD, WHITE = hexa("363d41"), hexa("1f2a28"), hexa("e4e3dc")
RED, BLUE, YELLOW, GREEN, BLACK = hexa("b3231f"), hexa("1d4f91"), hexa("e3a91f"), hexa("17634b"), hexa("17181a")
TAU = math.tau

def turn(axis, a): return Matrix.Rotation(a, 4, axis)

class Piece(Shape):
    """A shape with fewer corners when `far` is set."""
    def __init__(self, far=False, flat=False):
        super().__init__(); self.far = far; self.flat = flat
    def n(self, near, far): return far if self.far else near
    def bolt(self, at, axis="y", r=.013, kind="zinc"):
        if self.far: return
        self.turned([(r * 1.7, 0), (r * 1.7, r * .25)], at, axis, kind, 14)
        self.turned([(r, r * .25), (r, r * 1.05), (r * .8, r * 1.25)], at, axis, kind, 6)
        self.turned([(r * .55, r * 1.2), (r * .55, r * 1.9)], at, axis, kind, 8)
    def sheet(self, pts, z, thick, kind="sheet", tint=None, r=0):
        """A flat plate in the x-y plane with this outline."""
        old = self.now(); a, b = ([self.bm.verts.new((x, y, q)) for x, y in pts] for q in (z - thick, z))
        self.strip(a, b, True); f = [self.face(a), self.face(b)]
        if r and not self.far: bmesh.ops.bevel(self.bm, geom=list({e for q in f for e in q.edges}), offset=r, segments=1, affect="EDGES")
        self.own(old, kind, tint)
    def decal(self, polys, z, tint, kind="sheet"):
        """Flat colour just in front of a plate. All of it looks towards +z."""
        old = self.now()
        for pts in polys:
            area = sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(pts, pts[1:] + pts[:1]))
            self.face([self.bm.verts.new((x, y, z)) for x, y in (pts if area > 0 else pts[::-1])])
        self.own(old, kind, tint)
    def text(self, t, x, y, z, size, tint, kind="sheet"):
        old = self.now(); words(self, t, x, y, z, size, True, tint); self.own(old, kind, tint)
    def ground(self, polys, y, kind, tint=None):
        """Flat things on the ground: outlines in (x, z)."""
        old = self.now()
        for pts in polys: self.face([self.bm.verts.new((x, y, z)) for x, z in pts])
        self.own(old, kind, tint)

def ring(r, n, a0=0.0, at=(0, 0)): return [(at[0] + math.cos(a0 + TAU * i / n) * r, at[1] + math.sin(a0 + TAU * i / n) * r) for i in range(n)]
def rounded(w, h, r, n=5):
    out = []
    for cx, cy, a in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)):
        for i in range(n + 1):
            t = math.radians(a + 90 * i / n); out.append((cx * (w / 2 - r) + math.cos(t) * r, cy * (h / 2 - r) + math.sin(t) * r))
    return out
def band(outer, inner): return [[outer[i], outer[(i + 1) % len(outer)], inner[(i + 1) % len(inner)], inner[i]] for i in range(len(outer))]
def soft_ngon(n, r, a0, cut, k=4):
    """A regular outline with rounded corners."""
    c = ring(r, n, a0); out = []
    for i, p in enumerate(c):
        a, b, p = Vector(c[i - 1]), Vector(c[(i + 1) % n]), Vector(p); u, v = p + (a - p).normalized() * cut, p + (b - p).normalized() * cut
        out += [tuple(u.lerp(p, t).lerp(p.lerp(v, t), t)) for t in [j / k for j in range(k + 1)]]
    return out

def soft(pts, n=5):
    """A soft curve through these points."""
    p = [Vector(q) for q in pts]; p = [p[0] * 2 - p[1]] + p + [p[-1] * 2 - p[-2]]; out = []
    for a, b, c, d in zip(p, p[1:], p[2:], p[3:]):
        for i in range(n): t = i / n; out.append((b * 2 + (c - a) * t + (a * 2 - b * 5 + c * 4 - d) * t * t + (b * 3 - a - c * 3 + d) * t ** 3) / 2)
    return out + [p[-2]]

def bake(s, name):
    """Writes a shape as one object, with the shade of its corners and hollows in the colour."""
    bm = s.bm; bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=2e-5); bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=1e-5)
    bmesh.ops.triangulate(bm, faces=bm.faces); bm.normal_update(); closed = [f for f in bm.faces if all(len(e.link_faces) == 2 for e in f.edges)]
    bmesh.ops.recalc_face_normals(bm, faces=closed)
    side = {}  # The faces along an open rim go with most of their piece, or one would see through them.
    for start in bm.faces:
        if start in side: continue
        side[start] = 0; todo = [start]; both = ([start], [])
        while todo:
            f = todo.pop()
            for g, same in [(m.face, m.vert == l.vert) for l in f.loops if len(l.edge.link_faces) == 2 for m in l.edge.link_loops if m.face not in side]:
                if g not in side: side[g] = side[f] ^ int(same); both[side[g]].append(g); todo.append(g)
        for f in min(both, key=lambda x: sum(q.calc_area() for q in x)): f.normal_flip()
    if s.flat:
        for f in bm.faces:
            if f.normal.y < 0: f.normal_flip()
    bm.normal_update()
    for e in bm.edges: e.smooth = len(e.link_faces) == 2 and e.calc_face_angle(9) < math.radians(38)
    tree, rnd, rays, seen = BVHTree.FromBMesh(bm), random.Random(3), [], {}
    while len(rays) < 20:
        v = Vector([rnd.uniform(-1, 1) for _ in range(3)])
        if .1 < v.length < 1: rays.append(v.normalized())
    def shade(p, n):
        key = (p.to_tuple(3), n.to_tuple(1))
        if key not in seen:
            got = tot = 0
            for r in rays:
                r = r if r.dot(n) > 0 else -r; w = r.dot(n); tot += w; h = tree.ray_cast(p + n * .004 + r * .002, r, .3)[3]
                got += w * (1 if h is None else min(1, h / .3) * .8)
            seen[key] = .42 + .58 * got / tot
        return seen[key]
    ids, verts, tris, cols = {}, [], [], []
    for f in bm.faces:
        t = []; big = min(.9, .4 + f.calc_area() * 4)
        for l in f.loops:
            v = l.vert
            if v not in ids: ids[v] = len(verts); verts.append((v.co.x, -v.co.z, v.co.y))
            t.append(ids[v]); k = 1 if s.flat else max(shade(v.co, f.normal), big)
            cols += [*[x * k for x in f[s.c]], (f[s.k] * 16 + 8) / 255]
        tris.append(t)
    me = bpy.data.meshes.new(name); me.from_pydata(verts, [], tris)
    att = me.color_attributes.new("Color", "FLOAT_COLOR", "CORNER"); att.data.foreach_set("color", cols); me.color_attributes.active_color = att
    for p in me.polygons: p.use_smooth = True
    sharp = {frozenset((ids[e.verts[0]], ids[e.verts[1]])) for e in bm.edges if not e.smooth}
    at = me.attributes.new("sharp_edge", "BOOLEAN", "EDGE"); at.data.foreach_set("value", [frozenset(e.vertices) in sharp for e in me.edges])
    ob = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(ob)
    if not s.flat: m = ob.modifiers.new("Weighted", "WEIGHTED_NORMAL"); m.keep_sharp = True
    return ob

# --- Lamps -------------------------------------------------------------------
# The head hangs 1.2 m in front of the pole (+z) and 5.1 m high, where the game has its light.
def foot(s, r, kind="paint", tint=None, plate=.17):
    """A base plate with bolts, ribs and a sleeve."""
    if s.far: s.turned([(r * 1.35, 0), (r * 1.35, .10), (r, .16)], (0, 0, 0), "y", kind, 8, tint); return
    s.box((plate * 2, .018, plate * 2), (0, .009, 0), kind, .004, tint=tint)
    s.turned([(r * 1.28, .016), (r * 1.28, .10), (r * 1.2, .112), (r, .118)], (0, 0, 0), "y", kind, 24, tint)
    for k in range(4):
        a = math.pi / 4 + k * TAU / 4; d = plate * 1.08; s.bolt((math.cos(a) * d, .018, math.sin(a) * d))
        s.box((.008, .09, plate * .62), (math.cos(a) * r * 1.7, .06, math.sin(a) * r * 1.7), kind, .002, turn("Y", -a + math.pi / 2), tint)

def lamp(far):
    """A street lamp of today: a tapered mast with a door for the cables, a swept arm and a flat LED head."""
    p, h, g = Piece(far), Piece(far), Piece(far); n = p.n(24, 8)
    foot(p, .085, tint=COAT)
    keys = [(.10, .085), (1.05, .083), (1.08, .083), (1.13, .066), (1.18, .063), (4.75, .042)]
    p.turned([(r, y) for y, r in keys] + ([(.05, 4.76), (.05, 4.86), (.038, 4.875)] if not far else [(.0, 4.8)]), (0, 0, 0), "y", "paint", n, COAT)
    if not far:
        p.box((.085, .30, .012), (0, .68, -.082), "paint", .005, tint=hexa("2e3438")); p.bolt((0, .79, -.088), (0, 0, -1), .007); p.bolt((0, .57, -.088), (0, 0, -1), .007)
        for y in (.505, .855): p.turned([(.0862, y - .003), (.0862, y + .003)], (0, 0, 0), "y", "paint", 24, hexa("24292c"))
        p.box((.052, .085, .003), (0, .98, .083), "sheet", 0, tint=YELLOW); p.box((.044, .012, .004), (0, .985, .0835), "sheet", 0, tint=BLACK)
        p.turned([(.088, 2.28), (.088, 2.31)], (0, 0, 0), "y", "zinc", 20)
    # The arm grows out of the mast in one bend.
    pts = [(0, 4.78, 0), (0, 4.95, .02), (0, 5.06, .10), (0, 5.12, .24), (0, 5.155, .48), (0, 5.17, .74)]
    m = 14 if not far else 4; path = [(0, smooth([(k[2], k[1]) for k in pts], .74 * (i / m) ** 1.6), .74 * (i / m) ** 1.6) for i in range(m + 1)]
    p.tube(path, [.041 - .011 * i / m for i in range(m + 1)], "paint", p.n(16, 6), tint=COAT)
    # Head: thin at the edges, cooling ribs on top, and a glass plate below.
    rows = [(.62, .030, .024), (.70, .042, .030), (.80, .085, .034), (.92, .125, .035), (1.15, .135, .034), (1.38, .128, .030), (1.50, .10, .022), (1.545, .055, .010)]
    if far: rows = [rows[0], rows[2], rows[4], rows[7]]
    old, rings = h.now(), []
    for z, w, t in rows:
        q = 5.165 + .012 * (z - .7); o = [(-1, -.35), (-.96, -.75), (-.8, -1), (0, -1), (.8, -1), (.96, -.75), (1, -.35), (.9, .35), (.5, .82), (0, 1), (-.5, .82), (-.9, .35)]
        if far: o = [(-1, -.9), (1, -.9), (.8, .7), (-.8, .7)]
        rings.append([h.bm.verts.new((x * w, q + y * t, z)) for x, y in o])
    for a, b in zip(rings, rings[1:]): h.strip(a, b, True)
    h.face(rings[0]); h.face(rings[-1]); h.own(old, "paint", COAT)
    if not far:
        for i in range(-4, 5): h.box((.006, .030, .34), (i * .021, 5.198 - abs(i) * .0022, 1.15), "paint", .002, tint=COAT)
        h.turned([(.030, 5.19), (.030, 5.23), (.024, 5.245), (.0, 5.248)], (0, 0, .87), "y", "plastic", 16)
        h.box((.236, .012, .56), (0, 5.137, 1.16), "plastic", .004)
        h.turned([(.036, 0), (.036, .05)], (0, 5.166, .60), "z", "zinc", 18); h.bolt((0, 5.203, .63), "y", .007)
    g.box((.21, .008, .53), (0, 5.130, 1.16), "sheet", 0 if far else .003, tint=WHITE)
    return {"pole": p, "head": h, "glow": g}

def lamp_old(far):
    """For the old quarter and the bazaar: a fluted cast iron post, a scrolled bracket and a hanging lantern."""
    p, h, g = Piece(far), Piece(far), Piece(far); n = 16
    base = [(.17, 0), (.17, .05), (.155, .07), (.145, .20), (.155, .22), (.155, .25), (.12, .30), (.098, .42), (.094, .62), (.112, .66), (.112, .69), (.085, .73)]
    if far: base = [(.165, 0), (.15, .25), (.09, .55), (.085, .73)]
    p.turned(base, (0, 0, 0), "y", "paint", p.n(24, 8), OLD)
    if far: p.turned([(.075, .73), (.045, 4.9)], (0, 0, 0), "y", "paint", 8, OLD)
    else:
        old, rings = p.now(), []
        for y in (.72, .9, 2.2, 3.4, 4.3):  # Flutes.
            q = smooth([(.72, .078), (2.2, .066), (4.3, .048)], y); rings.append([p.bm.verts.new((math.cos(a) * q * f, y, math.sin(a) * q * f)) for a, f in [(TAU * i / 48, (1, .97, .88, .97)[i % 4]) for i in range(48)]])
        for a, b in zip(rings, rings[1:]): p.strip(a, b, True)
        p.own(old, "paint", OLD)
        p.turned([(.05, 4.28), (.085, 4.31), (.085, 4.34), (.055, 4.40), (.045, 4.55), (.075, 4.58), (.075, 4.61), (.04, 4.66), (.036, 5.0), (.06, 5.03), (.06, 5.05), (.03, 5.09), (.045, 5.15), (.03, 5.21), (.008, 5.28), (0, 5.36)], (0, 0, 0), "y", "paint", 20, OLD)
        p.turned([(.098, .40), (.105, .42), (.098, .44)], (0, 0, 0), "y", "brass", 24)
    q = soft([(0, 5.02, 0), (0, 5.10, .2), (0, 5.14, .5), (0, 5.15, .85), (0, 5.14, 1.2)], 4); p.tube(q if not far else [(0, 5.04, 0), (0, 5.14, .5), (0, 5.14, 1.2)], [.024 - .008 * i / 16 for i in range(17)] if not far else .022, "paint", p.n(12, 5), tint=OLD)
    if not far:
        sp = lambda cy, cz, r0, t0, turns, e, m=26: [(0, cy + math.sin(t0 + e * TAU * turns * i / m) * r0 * (1 - .82 * i / m), cz + math.cos(t0 + e * TAU * turns * i / m) * r0 * (1 - .82 * i / m)) for i in range(m + 1)]
        p.tube(soft([(0, 4.60, .04), (0, 4.70, .17), (0, 4.88, .27), (0, 5.05, .40), (0, 5.13, .62)], 6), .012, "paint", 8, tint=OLD)
        p.tube(sp(4.955, .135, .115, -1.0, 1.45, 1, 30), .009, "paint", 7, tint=OLD); p.tube(sp(5.055, .72, .085, 1.7, 1.4, -1, 30), .008, "paint", 7, tint=OLD); p.tube(sp(5.095, .98, .050, 1.7, 1.3, -1, 22), .007, "paint", 7, tint=OLD)
        for z in (.0, 1.2): p.blob((0, 5.14, z + .02), (.026, .026, .026), "brass", seg=12)
    # The lantern: six sides, a tiered roof, thin bars.
    c = Vector((0, 0, 1.2)); six = lambda r, y: [(math.cos(TAU * i / 6) * r, y, 1.2 + math.sin(TAU * i / 6) * r) for i in range(6)]
    h.turned([(.012, 5.13), (.012, 5.06)], c, "y", "paint", 8, OLD)
    h.turned([(.0, 5.075), (.03, 5.07), (.035, 5.045), (.07, 5.03), (.075, 5.00), (.10, 4.985), (.17, 4.925), (.18, 4.905), (.165, 4.90)], c, "y", "paint", 6 if far else 18, OLD)
    h.turned([(.105, 4.565), (.115, 4.55), (.105, 4.53), (.05, 4.50), (.022, 4.47), (.026, 4.45), (0, 4.42)], c, "y", "paint", 6 if far else 18, OLD)
    top, low = six(.158, 4.905), six(.104, 4.555)
    for a, b in zip(top, low): h.tube([a, b], .008, "paint", h.n(6, 4), tint=OLD)
    if not far:
        for r, y in ((.148, 4.84), (.113, 4.615)):
            q = six(r, y)
            for i in range(6): h.tube([q[i], q[(i + 1) % 6]], .005, "paint", 5, tint=OLD)
    g.turned([(.098, 4.565), (.150, 4.90)], c, "y", "sheet", 6, WHITE)
    return {"pole": p, "head": h, "glow": g}

# --- Traffic lights ----------------------------------------------------------
# +z looks at the drivers. The arm reaches over their lane, towards -x.
LENS = .102
def light_box(s, at, rows, lens=LENS, step=.29, face=0.0, back=True):
    """The dark box of a light with its hoods. Lenses are parts of their own."""
    m = Matrix.Translation(at) @ turn("Y", face); hi = rows * step
    old = set(s.bm.verts)
    s.box((lens * 2 + .085, hi + .02, .17), (0, 0, -.075), "plastic", .022, tint=hexa("1d2023"))
    if back and rows == 3:
        w, t = .56, hi + .26; o, i = rounded(w, t, .06), rounded(w - .055, t - .055, .045)
        s.sheet(o, -.02, .012, "sheet", hexa("141618")); s.decal(band(o, i), -.0185, WHITE)
    for r in range(rows):
        y = (rows - 1) / 2 * step - r * step
        if not s.far:
            s.turned([(lens * 1.17, -.005), (lens * 1.17, .018), (lens * 1.04, .018), (lens * 1.04, .004)], (0, y, .010), "z", "plastic", 26, BLACK)
            for x in (-1, 1): s.box((.014, .05, .03), (x * (lens + .045), y + .05, -.02), "plastic", .004, tint=BLACK)
        # A hood that is open below.
        k, q = s.n(16, 7), lens * 1.13; old2, rs = s.now(), []
        for i in range(k + 1):
            a = math.radians(-28 + 236 * i / k); d = .17 * (.55 + .45 * max(0, math.sin(a)) ** .8) * (lens / LENS); x, yy = math.cos(a), math.sin(a)
            rs.append([s.bm.verts.new((x * v, y + yy * v, z)) for v, z in ((q, .012), (q, d), (q - .006, d), (q - .006, .012))])
        for a, b in zip(rs, rs[1:]): s.strip(a, b, True)
        s.face(rs[0]); s.face(rs[-1]); s.own(old2, "plastic", hexa("1a1c1f"))
    for v in set(s.bm.verts) - old: v.co = m @ v.co
    return m, step

def lens(s, m, y, r=LENS):
    old = set(s.bm.verts); s.turned([(r, .004), (r, .010), (r * .8, .018), (r * .45, .026), (0, .029)], (0, y, 0), "z", "lens", s.n(26, 10), hexa("ffffff"))
    for v in set(s.bm.verts) - old: v.co = m @ v.co

def man(s, m, y, walking):
    """The standing or walking figure of a crossing light."""
    old = set(s.bm.verts); k = lambda *p: [(x, y + q) for x, q in p]
    body = [ring(.014, 10, 0, (0, y + .052)), k((-.020, .034), (.020, .034), (.017, -.012), (-.017, -.012))]
    if walking: body += [k((-.016, -.012), (.004, -.012), (-.024, -.066), (-.038, -.060)), k((-.002, -.012), (.016, -.012), (.040, -.058), (.028, -.066)), k((-.020, .034), (-.013, .026), (-.036, -.008), (-.044, -.002)), k((.013, .026), (.020, .034), (.044, .004), (.037, -.003))]
    else: body += [k((-.016, -.012), (-.002, -.012), (-.003, -.066), (-.015, -.066)), k((.002, -.012), (.016, -.012), (.015, -.066), (.003, -.066)), k((-.031, .034), (-.021, .034), (-.022, -.012), (-.031, -.012)), k((.021, .034), (.031, .034), (.031, -.012), (.022, -.012))]
    s.decal([[(x * 1.25, (q - y) * 1.25 + y) for x, q in p] for p in body], .016, hexa("ffffff"), "lens")
    for v in set(s.bm.verts) - old: v.co = m @ v.co

def signal(far):
    p, a, h = Piece(far), Piece(far), Piece(far); L = {k: Piece(far) for k in ("red", "amber", "green", "dont", "walk")}
    foot(p, .075, tint=COAT, plate=.16)
    top = 5.35; p.turned([(.075, .10), (.073, 1.4), (.058, top), (.062, top + .005), (.055, top + .05), (0, top + .07)] if not far else [(.075, .1), (.056, top)], (0, 0, 0), "y", "paint", p.n(22, 8), COAT)
    if not far:
        p.box((.075, .26, .012), (0, .62, -.071), "paint", .005, tint=hexa("2e3438")); p.bolt((0, .71, -.077), (0, 0, -1), .006)
        for y in (2.62, 3.28): p.turned([(.074, y - .018), (.074, y + .018)], (0, 0, 0), "y", "zinc", 20)
    # Arm over the lane, with a stay.
    m = 12 if not far else 3; reach = 2.55; path = [(-reach * i / m, 4.86 + .22 * math.sin(math.pi / 2 * i / m), 0) for i in range(m + 1)]
    a.tube(path, [.048 - .016 * i / m for i in range(m + 1)], "paint", a.n(14, 6), tint=COAT); a.turned([(.085, 4.78), (.085, 4.94)], (0, 0, 0), "y", "paint", a.n(18, 8), COAT)
    if not far:
        for q in (-1, 1): a.bolt((.0, 4.86 + q * .05, .083), "z", .009)
        a.tube([(-.05, 5.33, 0), (-1.45, 5.045, 0)], .009, "zinc", 6); a.turned([(.016, -.02), (.016, .02)], (-1.45, 5.045, 0), "z", "zinc", 10)
        a.tube([(-reach + .02, 5.06, -.03), (-reach + .02, 4.98, -.08), (-reach + .02, 4.88, -.10)], .008, "cable", 6)
        a.box((.05, .16, .03), (-reach + .02, 5.02, -.055), "zinc", .006)
    over, side = Vector((-reach + .02, 4.80, .035)), Vector((0, 2.95, .165))
    for at, big in ((over, True), (side, False)):
        mt, st = light_box(a if big else h, at, 3)
        for i, k in enumerate(("red", "amber", "green")): lens(L[k], mt, st * (1 - i), LENS)
    if not far:
        for y in (2.62, 3.28): h.box((.05, .03, .14), (0, y, .08), "zinc", .004)
    # For people on foot: one towards the crossing in front, one along the street.
    for at, f in ((Vector((-.17, 2.42, 0)), -math.pi / 2), (Vector((0, 2.42, -.17)), math.pi)):
        mt, st = light_box(h, at, 2, .085, .235, f, False); man(L["dont"], mt, st / 2, False); man(L["walk"], mt, -st / 2, True)
        for q in (1, -1):
            old = set(h.bm.verts); h.turned([(.086, .003), (.086, .010), (0, .013)], (0, q * st / 2, 0), "z", "lens", h.n(24, 8))
            for v in set(h.bm.verts) - old: v.co = mt @ v.co
        if not far: h.box((.03, .03, .10) if f == math.pi else (.10, .03, .03), (at.x * .45, 2.42, at.z * .45), "zinc", .004)
    if not far:  # Push button.
        h.box((.115, .21, .06), (-.10, 1.08, 0), "paint", .014, turn("Y", math.pi / 2), YELLOW); h.box((.10, .10, .004), (-.131, 1.13, 0), "sheet", 0, turn("Y", math.pi / 2), hexa("20262b"))
        h.turned([(.030, 0), (.030, .008), (.022, .010), (.022, .018), (.018, .022), (0, .023)], (-.130, 1.025, 0), (-1, 0, 0), "zinc", 20)
        for y in (1.0, 1.16): h.turned([(.079, y - .008), (.079, y + .008)], (0, 0, 0), "y", "zinc", 18)
    return {"pole": p, "arm": a, "head": h, **L}

# --- Signs -------------------------------------------------------------------
def post(s, top, r=.030):
    s.turned([(r, 0), (r, top)] if s.far else [(r * 2.6, 0), (r * 2.5, .018), (r * 1.25, .034), (r, .06), (r, top), (r * 1.18, top), (r * 1.18, top + .022), (r * .7, top + .036), (0, top + .038)], (0, 0, 0), "y", "zinc", s.n(18, 6))
def back_of(s, y, h, r=.030):
    """Rails and clamps behind a plate that stands at z = r + 0.02."""
    if s.far: return
    for q in (-1, 1):
        s.box((min(.42, h * .8), .035, .012), (0, y + q * h * .26, r + .007), "zinc", .002)
        s.turned([(r * 1.25, -.016), (r * 1.25, .016)], (0, y + q * h * .26, 0), "y", "zinc", 18)
        for x in (-1, 1): s.bolt((x * r * 1.7, y + q * h * .26, r * .25), "z", .006)

def face(kind, far, y=0.0, z=.052):
    """The plates. `y` is the middle."""
    s = Piece(far); n = s.n(40, 16); f = z + .0012; grey = hexa("8d9294")
    up = lambda pts: [(a, b + y) for a, b in pts]
    if kind in ("limit", "noentry", "nopark", "stopno"):
        R = .30; s.sheet(up(ring(R, n)), z, .010, "zinc", None, .003); s.decal([up(ring(R * .985, n))], f, {"limit": WHITE, "noentry": RED}.get(kind, BLUE))
        if kind == "noentry": s.decal([up([(-.215, -.045), (.215, -.045), (.215, .045), (-.215, .045)])], f + .001, WHITE); s.decal([up(q) for q in band(ring(R * .985, n), ring(R * .955, n))], f + .001, WHITE)
        else: s.decal([up(q) for q in band(ring(R * .985, n), ring(R * .80, n))], f + .001, RED)
        if kind == "limit": s.text("40", 0, y - .006, f + .001, .30, BLACK)
        for e in ((1,) if kind == "nopark" else (1, -1) if kind == "stopno" else ()):
            c, q = math.cos(e * math.pi / 4), math.sin(e * math.pi / 4); L, w = R * .82, .028
            s.decal([up([(c * -L - q * -w, q * -L + c * -w), (c * L - q * -w, q * L + c * -w), (c * L - q * w, q * L + c * w), (c * -L - q * w, q * -L + c * w)])], f + .0016 + .0004 * e, RED)
        back_of(s, y, .56)
    elif kind == "stop":
        a = math.pi / 8; s.sheet(up(ring(.33, 8, a)), z, .010, "zinc", None, .003); s.decal([up(ring(.322, 8, a))], f, WHITE); s.decal([up(ring(.300, 8, a))], f + .0008, RED); s.text("STOP", 0, y - .004, f + .0016, .205, WHITE); back_of(s, y, .60)
    elif kind in ("warn", "school", "bump"):
        a = math.pi / 2; r = .40; q = .055; s.sheet(up(soft_ngon(3, r, a, q)), z, .010, "zinc", None, .003); s.decal([up(soft_ngon(3, r * .985, a, q))], f, RED); s.decal([up(soft_ngon(3, r * .74, a, q * .5))], f + .0008, WHITE)
        g = f + .0016
        if kind == "bump": s.decal([up([(-.17, -.115)] + [(-.17 + .34 * i / 12, -.095 + .075 * math.sin(math.pi * i / 12) ** 2) for i in range(13)] + [(.17, -.115)])], g, BLACK)
        else:
            for x, k in ((-.055, 1.0), (.065, .78)) if kind == "school" else ((0, 1.15),):
                fig = [ring(.024, 10, 0, (0, .085)), [(-.030, .055), (.030, .055), (.022, -.030), (-.024, -.030)], [(-.024, -.030), (.004, -.030), (-.034, -.112), (-.056, -.102)], [(-.004, -.030), (.022, -.030), (.058, -.096), (.040, -.112)], [(-.030, .055), (-.018, .042), (-.054, -.010), (-.066, .000)], [(.018, .042), (.030, .055), (.066, .010), (.055, .000)]]
                s.decal([up([(x + a * k, b * k - .03 - (1 - k) * .10) for a, b in p]) for p in fig], g, BLACK)
        back_of(s, y - .04, .50)
    elif kind in ("cross", "park", "hospital"):
        o = rounded(.56, .56, .05, s.n(5, 2)); s.sheet(up(o), z, .010, "zinc", None, .003); s.decal([up(rounded(.55, .55, .046, s.n(5, 2)))], f, WHITE); s.decal([up(rounded(.525, .525, .036, s.n(5, 2)))], f + .0008, BLUE); g = f + .0016
        if kind == "park": s.text("P", 0, y - .01, g, .50, WHITE)
        elif kind == "hospital": s.text("H", 0, y - .01, g, .46, WHITE)
        else:
            s.decal([up([(0, .235), (-.235, -.185), (.235, -.185)])], g, WHITE); k = .92; g += .0008
            s.decal([up([(a * k, b * k - .075) for a, b in p]) for p in ([*[ring(.026, 10, 0, (.004, .125))], [(-.026, .092), (.030, .092), (.020, .008), (-.024, .008)], [(-.024, .008), (.002, .008), (-.040, -.082), (-.060, -.070)], [(-.004, .008), (.020, .008), (.062, -.070), (.044, -.084)], [(-.026, .092), (-.014, .078), (-.052, .020), (-.066, .030)], [(.018, .078), (.030, .092), (.070, .044), (.058, .032)]])], g, BLACK)
            s.decal([up([(x - .016, -.182), (x + .022, -.182), (x + .018, -.155), (x - .010, -.155)]) for x in (-.15, -.08, .01, .08, .14)], g, BLACK)
        back_of(s, y, .52)
    return s
def sign(kind, middle, top):
    def make(far):
        p = Piece(far); post(p, top); return {"post": p, "plate": face(kind, far, middle)}
    return make
def plate(kind):
    """Only the plate with its clamps, to hang on a lamp: the origin is the middle of the mast behind it."""
    def make(far):
        s = face(kind, far, 0, .125)
        if not far:
            for q in (-.15, .15): s.box((.05, .035, .075), (0, q, .078), "zinc", .004); s.turned([(.072, q - .015), (.072, q + .015)], (0, 0, 0), "y", "zinc", 20)
        return {"plate": s}
    return make

def names(far):
    """A post for two street names. The blades are parts of their own; the game writes on them. 1.4 x 0.26 m, middle at (0.6, 0)."""
    p, b = Piece(far), Piece(far)
    p.turned([(.05, 0), (.042, 3.02)] if far else [(.105, 0), (.105, .03), (.075, .055), (.066, .30), (.075, .32), (.066, .345), (.046, .40), (.042, 2.38), (.052, 2.40), (.052, 2.42), (.040, 2.44), (.038, 2.98), (.055, 3.0), (.055, 3.02), (.030, 3.05), (.045, 3.10), (.030, 3.15), (0, 3.18)], (0, 0, 0), "y", "paint", p.n(20, 6), OLD)
    o = [(x + .60, y) for x, y in rounded(1.40, .26, .045, b.n(5, 1))]; i = [(x + .60, y) for x, y in rounded(1.36, .22, .030, b.n(5, 1))]
    b.sheet(o, .014, .028, "sheet", GREEN, .003)
    for e in (1, -1):
        old = b.now(); q = band(o, i)
        for f in q: b.face([b.bm.verts.new((x, y, e * .0152)) for x, y in (f if e > 0 else f[::-1])])
        b.own(old, "sheet", WHITE)
    if not far:
        b.turned([(.052, -.115), (.052, .115)], (0, 0, 0), "y", "paint", 20, OLD)
        for y in (-.08, .08):
            for z in (-1, 1): b.box((.13, .022, .006), (.055, y, z * .020), "zinc", .001); b.bolt((.09, y, z * .022), (0, 0, z), .006)
    return {"post": p, "blade": b}

def bus_flag(far):
    """The flag of a bus stop: a post with a timetable case and a frame for the name (1.1 x 0.42 m, middle at 2.6 m)."""
    p, b = Piece(far), Piece(far); post(p, 2.86, .034); y = 2.6
    o, i = rounded(1.12, .44, .06, b.n(6, 1)), rounded(1.06, .38, .040, b.n(6, 1)); lift = lambda pts: [(a, c + y) for a, c in pts]
    b.sheet(lift(o), .052, .030, "zinc", None, .005); b.decal([lift(i)], .0530, hexa("2f7d6b")); b.decal([lift(q) for q in band(o, i)], .0530, WHITE)
    if not far:
        for q in (-.13, .13): b.turned([(.043, y + q - .018), (.043, y + q + .018)], (0, 0, 0), "y", "zinc", 18)
        b.box((.30, .44, .030), (0, 1.45, .050), "paint", .008, tint=COAT); b.box((.265, .40, .004), (0, 1.45, .066), "sheet", 0, tint=hexa("d9d6ca"))
        for k in range(9): b.box((.22 if k else .15, .007 if k else .022, .003), (0 if k else -.03, 1.62 - k * .040, .0675), "sheet", 0, tint=hexa("3b4650") if k else hexa("2f7d6b"))
        for q in (1.30, 1.60): b.turned([(.042, q - .014), (.042, q + .014)], (0, 0, 0), "y", "zinc", 18)
    return {"post": p, "flag": b}

# --- Overhead lines ----------------------------------------------------------
WIRES = [(-.78, 6.62), (-.28, 6.62), (.28, 6.62), (.78, 6.62), (0, 5.75)]  # Where the game hangs its cables: x, y.
def pole(far, box=False):
    p, t = Piece(far), Piece(far); n = p.n(18, 7); rnd = random.Random(5)
    ys = [0, .3, 1.2, 2.6, 4.0, 5.4, 6.7, 7.0] if not far else [0, 7.0]; old, rings = p.now(), []
    for y in ys: q = .135 - .055 * y / 7; w = .010 * math.sin(y * .9) if not far else 0; rings.append([p.bm.verts.new((w + math.cos(TAU * i / n) * q * (1 + (.02 * math.sin(i * 2.3 + 1) if not far else 0)), y, math.sin(TAU * i / n) * q)) for i in range(n)])
    for a, b in zip(rings, rings[1:]): p.strip(a, b, True)
    p.face(rings[0]); p.face(rings[-1]); p.own(old, "wood", hexa("5f4a36"))
    t.box((1.86, .11, .085), (0, 6.42, .115), "wood", 0 if far else .010, tint=hexa("6a543d"))
    if not far:
        for y in (.02, .05, .08): p.turned([(.137, y), (.137, y + .02)], (0, 0, 0), "y", "zinc", 18)
        p.box((.11, .15, .004), (0, 1.75, .126), "sheet", .001, tint=YELLOW); p.decal([[(-.012, 1.80), (.018, 1.80), (.002, 1.76), (.022, 1.76), (-.016, 1.69), (-.002, 1.74), (-.022, 1.74)]], .1290, BLACK)
        for y in (2.9, 3.4, 3.9, 4.4, 4.9): x = .13 if int(y * 2) % 2 else -.13; p.tube([(x * .7, y, 0), (x * 1.9, y, 0), (x * 1.9, y + .04, 0)], .010, "zinc", 7)
        p.tube([(.05, 6.3, -.09), (.05, 4.0, -.108), (.05, 1.6, -.122), (.05, .05, -.136)], .011, "cable", 6)
        for y in (1.2, 2.6, 4.2, 5.6): p.turned([(.139 - .055 * y / 7, y), (.139 - .055 * y / 7, y + .018)], (0, 0, 0), "y", "zinc", 18)
        for x in (-1, 1): t.box((.72, .030, .008), (x * .30, 6.20, .165), "zinc", .001, turn("Z", x * .62))
        t.bolt((0, 6.42, .158), "z", .014)
    for x, y in WIRES[:4]:
        t.turned([(.012, 6.46), (.012, 6.52)], (x, 0, .115), "y", "zinc", 7) if not far else None
        t.turned([(.018, 6.50), (.045, 6.515), (.046, 6.53), (.026, 6.545), (.040, 6.56), (.040, 6.575), (.022, 6.59), (.030, 6.61), (.026, 6.63), (0, 6.64)] if not far else [(.04, 6.47), (.03, 6.64)], (x, 0, .115), "y", "sheet", t.n(16, 5), hexa("6b3a24"))
    if not far: t.tube([(0, 5.75, .10), (0, 5.75, .16)], .016, "zinc", 8); t.turned([(.03, -.03), (.022, 0), (.03, .03)], (0, 5.75, .17), "x", "sheet", 12, hexa("6b3a24"))
    if box:  # A transformer in its tank, with ribs, bushings and a hanger.
        g = hexa("7d8784"); c = (0, 0, -.40); t.turned([(.20, 4.75), (.225, 4.77), (.225, 5.50), (.235, 5.51), (.235, 5.54), (.19, 5.60), (0, 5.62)], c, "y", "paint", t.n(28, 9), g)
        if not far:
            for i in range(10): a = math.pi + math.pi * (i - 4.5) / 11; t.box((.010, .56, .09), (math.sin(a) * .265, 5.12, -.40 + math.cos(a) * .265), "paint", .003, turn("Y", a), g)
            for x in (-.09, .09): t.turned([(.035, 5.58), (.02, 5.62), (.036, 5.64), (.02, 5.67), (.034, 5.69), (.018, 5.72), (.008, 5.78)], (x, 0, -.40), "y", "sheet", 14, hexa("6b3a24")); t.tube([(x, 5.78, -.40), (x * 1.5, 6.1, -.28), (x * 3.1, 6.52, .115)], .007, "cable", 6)
            for y in (4.95, 5.35): t.box((.16, .05, .10), (0, y, -.14), "zinc", .004)
            t.box((.09, .06, .003), (.155, 5.0, -.558), "sheet", 0, turn("Y", math.pi - .775), YELLOW)
    return {"pole": p, "top": t}

# --- Kerbs -------------------------------------------------------------------
# Along x, 0 is the middle line of the kerb, the road lies towards +z and the pavement towards -z.
KERB, EDGE, GUTTER, BUFF = hexa("b7b3a8"), hexa("a49f94"), hexa("8f8d87"), hexa("b3a07c")
def course(s, path, prof, gap=.004, kind="stone", tint=None, vary=.0, seed=1):
    """Stones along a path of [(x, z, height)]. Every stretch of the path is a stone. `prof(height)` gives its outline as
    [(towards the road, up)]."""
    rnd = random.Random(seed); pts = [Vector((x, 0, z)) for x, z, h in path]; side = []
    for i in range(len(pts)):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized(); side.append(Vector((-d.z, 0, d.x)))
    for i in range(len(pts) - 1):
        d = (pts[i + 1] - pts[i]).normalized() * gap / 2; old = s.now(); up = rnd.uniform(-vary, vary); t = tint; f = rnd.uniform(.90, 1.06)
        t = tuple(min(1, c * f) for c in (tint or vehicles.TINT[kind])); ends = []
        for p, q, h in ((pts[i] + d, side[i], path[i][2]), (pts[i + 1] - d, side[i + 1], path[i + 1][2])): ends.append([s.bm.verts.new(p + q * a + Vector((0, b + (up if b > .01 else 0), 0))) for a, b in prof(h)])
        s.strip(ends[0], ends[1], True); e = [s.face(ends[0]), s.face(ends[1])]
        if not s.far and gap: bmesh.ops.bevel(s.bm, geom=[k for q in e for k in q.edges if max(v.co.y for v in k.verts) > .01], offset=.006, segments=1, affect="EDGES")
        s.own(old, kind, t)
def stone_prof(far): return (lambda h: [(-.09, -.02), (-.09, h), (.075, h), (.092, h - .02), (.095, -.02)]) if far else (lambda h: [(-.09, -.02), (-.09, h - .010), (-.080, h - .002), (.040, h), (.062, h - .005), (.078, h - .017), (.086, h - .034), (.095, -.02)])
def flush(a, b, y): return lambda h: [(a, -.02), (a, y), (b, y), (b, -.02)]
HIGH, LOW = .080, .026
def kerb(far, L=4.0):
    """Four metres: four kerb stones, the gutter in front of them and a course of small stones behind. Shorter ones go round bends."""
    s = Piece(far); m = int(L); xs = [L * i / m - L / 2 for i in range(m + 1)] if not far else [-L / 2, L / 2]
    course(s, [(x, 0, HIGH) for x in xs], stone_prof(far), 0 if far else .006, "stone", KERB, .0025)
    course(s, [(i / 2 - L / 2, 0, 0) for i in range(2 * m + 1)] if not far else [(x, 0, 0) for x in xs], flush(.096, .36, .021), 0 if far else .005, "concrete", GUTTER, .001, 4)
    course(s, [(i / 5 - L / 2, 0, 0) for i in range(5 * m + 1)] if not far else [(x, 0, 0) for x in xs], flush(-.205, -.094, .012), 0 if far else .008, "stone", EDGE, .002, 9)
    return {"kerb": s}
def guard(far):
    """Four metres of crash barrier for the middle of a motorway: a folded steel rail on both sides of its posts. Along x."""
    s = Piece(far); L = 4.0
    for x in (-1, 1):
        s.box((.10, .74, .06), (x, .37, 0), "zinc", 0 if far else .006)
        if far: continue
        for e in (1, -1): s.box((.16, .20, .07), (x, .60, e * .065), "zinc", .008); s.turned([(0, .012), (.014, .010), (.016, 0)], (x, .60, e * .178), "z", "zinc", 6)
        s.turned([(.11, 0), (.10, .025), (0, .03)], (x, 0, 0), "y", "concrete", 10)
    wave = [(.100, .76), (.118, .752), (.165, .715), (.172, .690), (.165, .665), (.115, .625), (.110, .600), (.115, .575), (.165, .535), (.172, .510), (.165, .485), (.118, .448), (.100, .44)] if not far else [(.10, .76), (.17, .70), (.115, .60), (.17, .50), (.10, .44)]
    for e in (1, -1):
        old = s.now(); rows = [[s.bm.verts.new((x, y, e * z)) for z, y in wave + [(z - .006, y) for z, y in wave[::-1]]] for x in (-L / 2, L / 2)]
        s.strip(rows[0], rows[1], True); s.face(rows[0]); s.face(rows[1]); s.own(old, "zinc")
        if not far: s.box((.10, .035, .012), (0, .60, e * .118), "plastic", .003, tint=hexa("c98a1c"))
    return {"guard": s}
def blisters(s, x0, z0, nx, nz):
    """Slabs of 0.4 m with rows of low domes, which the feet and the stick of a blind person find."""
    for i in range(nx):
        for k in range(nz):
            cx, cz = x0 + .4 * i + .2, z0 + .4 * k + .2; f = 1 + .05 * math.sin(i * 7 + k * 3); t = tuple(c * f for c in BUFF)
            s.box((.394, .024, .394), (cx, .002, cz), "concrete", 0 if s.far else .004, tint=t, cuts=1)
            if s.far: continue
            old = s.now()
            for a in range(5):
                for b in range(5):
                    c = (cx - .16 + a * .08, cz - .16 + b * .08); lo, hi = ([s.bm.verts.new((x, y, z)) for x, z in ring(r, 6, 0, c)] for r, y in ((.0165, .0138), (.0105, .0195)))
                    s.strip(lo, hi, True); s.face(hi)
            s.own(old, "concrete", tuple(c * 1.06 for c in t))
def kerb_drop(far):
    """Two metres where a crossing begins: the kerb goes down to the road, and the paving can be felt."""
    s = Piece(far); xs = [(-1.0, HIGH), (-.82, .055), (-.70, LOW), (-.23, LOW), (.23, LOW), (.70, LOW), (.82, .055), (1.0, HIGH)]
    course(s, [(x, 0, h) for x, h in xs], stone_prof(far), 0 if far else .006, "stone", KERB, .001)
    course(s, [(i * .5 - 1, 0, 0) for i in range(5)] if not far else [(-1, 0, 0), (1, 0, 0)], flush(.096, .36, .021), 0 if far else .005, "concrete", GUTTER)
    course(s, [(-1, 0, 0), (-.82, 0, 0)], flush(-.205, -.094, .012), 0, "stone", EDGE); course(s, [(.82, 0, 0), (1, 0, 0)], flush(-.205, -.094, .012), 0, "stone", EDGE)
    blisters(s, -.8, -.90, 4, 2)
    return {"kerb": s}
def kerb_corner(far, low=True):
    """The corner of a junction, 2.25 m along +x and along +z. The roads lie towards -z and -x."""
    s = Piece(far); R = .62; h = LOW if low else HIGH; m = 4 if not far else 2
    arc = [(R - math.sin(math.pi / 2 * i / m) * R, R - math.cos(math.pi / 2 * i / m) * R, h) for i in range(m + 1)]
    leg = [(2.25, HIGH), (2.10, .055 if low else HIGH), (1.95, h), (1.30, h)]
    path = [(x, 0, y) for x, y in leg] + arc + [(0, x, y) for x, y in leg[::-1]]
    course(s, path, stone_prof(far), 0 if far else .006, "stone", KERB, .001); q = [(x, z, 0) for x, z, y in path]
    course(s, q, flush(.096, .36, .0215), 0 if far else .005, "concrete", GUTTER)
    if low: blisters(s, .62, .12, 4, 2); blisters(s, .12, .94, 2, 3)
    if not low or not far: course(s, q, flush(-.205, -.094, .0115), 0 if far else .006, "stone", EDGE)
    return {"kerb": s}

def grate(s, w, d, y, bars, along=True, at=(0, 0), thick=.020):
    """An iron grate with a frame over a dark hole."""
    s.box((w, .004, d), (at[0], y - .0065 if not s.far else y - .013, at[1]), "plastic", 0, tint=hexa("0c0d0e"))
    for e in (1, -1):
        s.box((w + .05, .024, .026), (at[0], y - .010, at[1] + e * d / 2), "iron", 0 if s.far else .003); s.box((.026, .024, d), (at[0] + e * w / 2, y - .010, at[1]), "iron", 0 if s.far else .003)
    if s.far: s.box((w * .9, .003, d * .85), (at[0], y - .010, at[1]), "iron", 0, tint=hexa("1e2021")); return
    for i in range(bars):
        t = (i + .5) / bars - .5
        if along: s.box((w / bars * .52, thick, d - .02), (at[0] + t * w, y - .012, at[1]), "iron", .003, cuts=1)
        else: s.box((w - .02, thick, d / bars * .52), (at[0], y - .012, at[1] + t * d), "iron", .003, cuts=1)
    if along: s.box((w - .02, thick, .016), (at[0], y - .013, at[1]), "iron", .002)
def gully(far):
    """Where the rain leaves the gutter: a grate, and a mouth in the kerb behind it."""
    s = Piece(far); grate(s, .46, .30, .030, 11, True, (0, .245))
    if not far:
        for e in (1, -1): s.box((.045, .014, .40), (e * .275, .018, .245), "concrete", .003, tint=GUTTER)
        s.box((.595, .014, .04), (0, .018, .43), "concrete", .003, tint=GUTTER)
        s.box((.50, .096, .20), (0, .036, 0), "iron", .012); s.box((.40, .034, .02), (0, .045, .096), "plastic", .004, tint=hexa("08090a"))
    else: s.box((.50, .096, .20), (0, .036, 0), "iron", 0)
    return {"gully": s}
def pit(far):
    """The bed of a street tree: a stone frame and an iron grate with rays, open round the trunk."""
    s = Piece(far); H = .70
    for a in range(4):
        m = turn("Y", a * math.pi / 2); old = set(s.bm.verts); s.box((H * 2 - .004, .05, .11), (.055, .001, H), "stone", 0 if far else .006, tint=KERB)
        for v in set(s.bm.verts) - old: v.co = m @ v.co
    s.box((H * 2 - .1, .004, H * 2 - .1), (0, -.0005 + .003, 0), "earth", 0)
    if far: s.turned([(.30, .010), (.30, .016), (.62, .016), (.62, .010)], (0, 0, 0), "y", "iron", 10, closed=True, tint=hexa("2b2d2e")); return {"pit": s}
    s.turned([(.27, .006), (.27, .022), (.31, .024), (.31, .006)], (0, 0, 0), "y", "iron", 40, closed=True)
    for r in (.44, .56): s.turned([(r, .006), (r, .020), (r + .018, .020), (r + .018, .006)], (0, 0, 0), "y", "iron", 40, closed=True)
    for i in range(48):
        a = TAU * i / 48; c, q = math.cos(a), math.sin(a); r1 = .632 / max(abs(c), abs(q)); s.box((r1 - .30, .014, .015), (c * (r1 + .30) / 2, .013, q * (r1 + .30) / 2), "iron", .002, turn("Y", -a), cuts=1)
    for e in (1, -1): s.box((1.28, .022, .024), (0, .012, e * .632), "iron", .003); s.box((.024, .022, 1.28), (e * .632, .012, 0), "iron", .003)
    return {"pit": s}

# --- On the road -------------------------------------------------------------
def manhole(far):
    s = Piece(far); s.turned([(.50, .008), (.49, .019), (.405, .021), (.40, .010)], (0, 0, 0), "y", "concrete", s.n(32, 12), GUTTER)
    s.turned([(.405, .010), (.405, .024), (.36, .026), (.355, .016), (.348, .016), (.345, .023), (.0, .024)], (0, 0, 0), "y", "iron", s.n(40, 14))
    if far: return {"manhole": s}
    for r, n in ((.30, 24), (.235, 18), (.17, 12)):  # Rings of raised studs, and a mark in the middle.
        for i in range(n):
            a = TAU * (i + .5 * (n % 4 == 0)) / n; s.box((.040, .008, .028), (math.cos(a) * r, .026, math.sin(a) * r), "iron", .003, turn("Y", -a), cuts=1)
    s.turned([(.115, .022), (.115, .029), (.095, .029), (.095, .022)], (0, 0, 0), "y", "iron", 28, closed=True)
    for i in range(8): a = TAU * i / 8; s.box((.060, .008, .012), (math.cos(a) * .045, .026, math.sin(a) * .045), "iron", .002, turn("Y", -a), cuts=1)
    for e in (1, -1): s.box((.05, .003, .022), (e * .325, .0245, 0), "plastic", .001, tint=hexa("0b0c0d"))
    return {"manhole": s}
def cover(far):
    """Two plates over the cables, in the pavement."""
    s = Piece(far); s.box((.98, .020, .68), (0, .001, 0), "concrete", 0 if far else .004, tint=EDGE)
    for x in (-.225, .225):
        s.box((.445, .020, .58), (x, .005, 0), "iron", 0 if far else .003)
        if far: continue
        for i in range(9):
            for k in range(12): s.box((.034, .006, .008), (x - .18 + i * .045, .0165, -.25 + k * .0455), "iron", 0, turn("Y", math.pi / 4 * (1 if (i + k) % 2 else -1)), cuts=1)
        for e in (1, -1): s.box((.045, .003, .02), (x, .0155, e * .272), "plastic", 0, tint=hexa("0b0c0d"))
    return {"cover": s}
def flatmark(draw):
    def make(far): s = Piece(far, True); draw(s); return {"mark": s}
    return make
def quad(w, d, x=0, z=0): return [(x - w / 2, z - d / 2), (x + w / 2, z - d / 2), (x + w / 2, z + d / 2), (x - w / 2, z + d / 2)]
def arrow(s, ways):
    """Points along +z, four metres long. l is the left of the driver, which is +x."""
    y = .030; p = [quad(.15, 2.3, 0, -.85)]
    if "s" in ways: p += [quad(.15, .9, 0, .75), [(-.32, 1.1), (.32, 1.1), (0, 2.1)]]
    for w, e in (("l", 1), ("r", -1)):
        if w in ways:
            q = [(0, -.2), (e * .10, .22), (e * .34, .50), (e * .60, .60)]; wide = .085
            for a, b in zip(q, q[1:]):
                d = Vector((b[0] - a[0], b[1] - a[1])).normalized() * wide; p.append([(a[0] - d.y, a[1] + d.x), (b[0] - d.y, b[1] + d.x), (b[0] + d.y, b[1] - d.x), (a[0] + d.y, a[1] - d.x)])
            p.append([(e * .58, .30), (e * .58, .90), (e * 1.05, .62)])
    for i, q in enumerate(p): s.ground([q], y + i * .0004, "mark")
def bus_box(s):
    """The bay of a bus stop: a yellow frame with the word in it, 2.6 x 11 m. +z is the way the bus drives."""
    c = hexa("d6a52a")
    for q in (quad(.12, 11, 1.24), quad(.12, 11, -1.24), quad(2.6, .12, 0, 5.44), quad(2.6, .12, 0, -5.44)): s.ground([q], .029, "mark", c)
    old = set(s.bm.verts); f = s.now(); words(s, "BUS", 0, 0, 0, 1.15, True, c); s.own(f, "mark", c)
    for v in set(s.bm.verts) - old: v.co = Vector((-v.co.x, .0295, v.co.y * 2.6))
def number(s):
    old = set(s.bm.verts); f = s.now(); words(s, "40", 0, 0, 0, 1.15, True, hexa("dcd9cf")); s.own(f, "mark")
    for v in set(s.bm.verts) - old: v.co = Vector((-v.co.x, .0295, v.co.y * 2.6))
def patch(seed, w, d):
    def draw(s):
        rnd = random.Random(seed); o = [(x + rnd.uniform(-.05, .05), z + rnd.uniform(-.05, .05)) for x, z in [(-w / 2 + w * i / 5, -d / 2) for i in range(5)] + [(w / 2, -d / 2 + d * i / 4) for i in range(4)] + [(w / 2 - w * i / 5, d / 2) for i in range(5)] + [(-w / 2, d / 2 - d * i / 4) for i in range(4)]]
        i = [(x * (1 - .055 / (w / 2)), z * (1 - .055 / (d / 2))) for x, z in o]; s.ground([i], .0205, "tar", hexa("3f4245")); s.ground(band(o, i), .0215, "tar", hexa("1c1d1f"))
    return flatmark(draw)
def crack(seed, long, arms):
    def draw(s):
        """Cracks that were sealed with tar: thin winding ribbons."""
        rnd = random.Random(seed)
        def run(x, z, a, l, w):
            pts = [(x, z)]; bend = 0
            for i in range(int(l / .16)): bend = bend * .6 + rnd.uniform(-.35, .35); a2 = a + bend; x += math.cos(a2) * .16; z += math.sin(a2) * .16; pts.append((x, z))
            for i, (p, q) in enumerate(zip(pts, pts[1:])):
                t = lambda j: w * (.7 + .5 * abs(math.sin(j * 1.7 + seed))) * min(1, (len(pts) - 1 - j) / 3 + .2, j / 2 + .3); d = Vector((q[0] - p[0], q[1] - p[1])).normalized(); n = Vector((-d.y, d.x))
                s.ground([[(p[0] + n.x * t(i), p[1] + n.y * t(i)), (q[0] + n.x * t(i + 1), q[1] + n.y * t(i + 1)), (q[0] - n.x * t(i + 1), q[1] - n.y * t(i + 1)), (p[0] - n.x * t(i), p[1] - n.y * t(i))]], .0210 + rnd.uniform(0, .0006), "tar", hexa("202224"))
            return pts
        p = run(-long / 2, 0, 0, long, .024)
        for k in range(arms): j = p[int(len(p) * (k + 1) / (arms + 1))]; run(j[0], j[1], rnd.choice((-1, 1)) * rnd.uniform(.7, 1.4), rnd.uniform(.6, 1.6), .017)
    return flatmark(draw)

# --- Bollards and alleys -----------------------------------------------------
def bollard(far):
    s = Piece(far); s.turned([(.105, 0), (.105, .012), (.082, .020), (.080, .04), (.057, .046), (.057, .88), (.050, .905), (.030, .92), (0, .925)] if not far else [(.06, 0), (.057, .9), (0, .925)], (0, 0, 0), "y", "zinc", s.n(24, 8))
    for y in (.70, .79) if not far else (): s.turned([(.0585, y - .025), (.0585, y + .025)], (0, 0, 0), "y", "sheet", 24, hexa("d8d6cc") if y < .75 else RED); s.turned([(.0585, y + .025), (.054, y + .027)], (0, 0, 0), "y", "zinc", 24)
    for i in range(4) if not far else (): s.bolt((math.cos(i * TAU / 4 + .78) * .093, .012, math.sin(i * TAU / 4 + .78) * .093), "y", .007)
    return {"bollard": s}
def bollard_old(far):
    s = Piece(far); s.turned([(.115, 0), (.115, .05), (.095, .075), (.088, .16), (.098, .18), (.098, .20), (.070, .225), (.052, .66), (.066, .68), (.066, .70), (.050, .715), (.046, .76), (.074, .80), (.080, .845), (.066, .895), (.030, .93), (0, .94)] if not far else [(.11, 0), (.09, .18), (.055, .68), (.075, .84), (0, .94)], (0, 0, 0), "y", "paint", s.n(24, 8), OLD)
    if not far: s.turned([(.0665, .672), (.0695, .69), (.0665, .708)], (0, 0, 0), "y", "brass", 24)
    return {"bollard": s}
def channel(far, drain=False):
    """Three metres of a shallow stone gutter down the middle of an alley, 0.62 m wide, along z."""
    s = Piece(far); rnd = random.Random(7); L = 3.0; ys = [(-.31, .016), (-.16, .013), (-.10, .004), (.10, .004), (.16, .013), (.31, .016)]
    if far:
        old = s.now(); a, b = ([s.bm.verts.new((x, y, z)) for x, y in ys] for z in (-L / 2, L / 2)); s.strip(a, b); s.own(old, "stone", tuple(c * .9 for c in EDGE))
        for f in s.now(): f.normal_update(); f.normal.y < 0 and f.normal_flip()
    else:
        for col, (x, w) in enumerate(((-.235, .145), (0, .19), (.235, .145), (-.128, .055), (.128, .055))):
            n = (9, 8, 9, 16, 16)[col]
            for i in range(n):
                z = -L / 2 + L * (i + .5) / n; y = .004 if col == 1 else .015 if col in (0, 2) else .010; f = rnd.uniform(.82, 1.05)
                s.box((w, .04, L / n - .010), (x, y - .020 + rnd.uniform(-.0015, .0015), z), "stone", .005, turn("Z", 0 if col < 3 else (.09 if col == 3 else -.09) * -1), tuple(c * f for c in EDGE), 1)
    if drain: grate(s, .34, .34, .024, 8, True)
    return {"channel": s}
def lantern(far):
    """On the wall of an old house: the wall is z = 0, the light hangs 0.42 m in front of it. The origin is the bracket."""
    s, g = Piece(far), Piece(far); c = (0, 0, .42)
    if not far:
        s.box((.07, .34, .014), (0, 0, .007), "paint", .005, tint=OLD); s.tube([(0, .11, .01), (0, .135, .15), (0, .13, .32), (0, .115, .42)], .010, "paint", 8, tint=OLD)
        s.tube([(0, -.13, .01), (0, -.05, .06), (0, .03, .15), (0, .115, .26)], .008, "paint", 7, tint=OLD); s.tube([(0, .055 + math.sin(-1.4 + i * .33) * .042 * (1 - i / 26), .085 + math.cos(-1.4 + i * .33) * .042 * (1 - i / 26)) for i in range(22)], .006, "paint", 6, tint=OLD)
        for y in (-.14, .14): s.bolt((0, y, .014), "z", .006)
        s.tube([(0, .115, .42), (0, .06, .42)], .006, "paint", 6, tint=OLD)
    else: s.tube([(0, .11, 0), (0, .115, .42)], .012, "paint", 4, tint=OLD)
    r = lambda q, y: [(math.cos(TAU * i / 6) * q, y, .42 + math.sin(TAU * i / 6) * q) for i in range(6)]
    s.turned([(0, .075), (.022, .068), (.028, .045), (.052, .035), (.118, -.020), (.122, -.032), (.108, -.036)], c, "y", "paint", 6, OLD); s.turned([(.068, -.262), (.074, -.272), (.062, -.290), (.018, -.308), (0, -.330)], c, "y", "paint", 6, OLD)
    for a, b in zip(r(.106, -.036), r(.068, -.262)): s.tube([a, b], .006, "paint", s.n(5, 3), tint=OLD)
    g.turned([(.063, -.262), (.100, -.036)], c, "y", "sheet", 6, WHITE)
    return {"lantern": s, "glow": g}

ALL = {"lamp": lamp, "lamp_old": lamp_old, "signal": signal, "names": names, "bus_flag": bus_flag, "pole": pole, "pole_box": lambda far: pole(far, True)}
ALL.update({"sign_" + k: sign(k, 2.35, 2.72 if k in ("warn", "school", "bump", "stop") else 2.62) for k in ("stop", "school", "noentry", "park", "hospital")})
ALL.update({"plate_" + k: plate(k) for k in ("limit", "nopark", "stopno", "cross", "warn", "bump")})

ALL.update({"kerb": kerb, "kerb_drop": kerb_drop, "kerb_corner": kerb_corner, "kerb_corner_high": lambda far: kerb_corner(far, False), "gully": gully, "pit": pit, "manhole": manhole, "cover": cover})
ALL.update({"kerb_2": lambda far: kerb(far, 2.0), "kerb_1": lambda far: kerb(far, 1.0), "guard": guard, "mark_line": flatmark(lambda s: s.ground([quad(.12, 1.0, 0, i - 1.5) for i in range(4)], .030, "mark"))})
ALL.update({"mark_dash": flatmark(lambda s: s.ground([quad(.14, 1.5)], .030, "mark")), "mark_zebra": flatmark(lambda s: s.ground([quad(.55, 1.6)], .032, "mark")), "mark_stop": flatmark(lambda s: s.ground([quad(3.2, .3)], .032, "mark")), "mark_bus": flatmark(bus_box), "mark_40": flatmark(number)})
ALL.update({"mark_arrow_" + w: flatmark(lambda s, w=w: arrow(s, w)) for w in ("slr", "sl", "sr", "lr")})
ALL.update({"patch_a": patch(1, 2.4, 1.3), "patch_b": patch(2, 1.1, .9), "patch_c": patch(3, 4.2, .75), "crack_a": crack(1, 4.5, 3), "crack_b": crack(5, 2.6, 2), "crack_c": crack(9, 5.8, 5)})
ALL.update({"bollard": bollard, "bollard_old": bollard_old, "channel": channel, "channel_drain": lambda far: channel(far, True), "lantern": lantern})

def make(name, folder):
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)
    n = {}
    for far in (False, True):
        for part, s in ALL[name](far).items():
            if len(s.bm.faces): o = bake(s, part + ("_far" if far else "_near")); n[o.name] = len(o.data.polygons)
    bpy.ops.export_scene.gltf(filepath=folder + "/" + name + ".glb", export_format="GLB", export_yup=True, export_apply=True, export_vertex_color="ACTIVE", export_texcoords=False, export_materials="NONE")
    return n
if __name__ == "__main__" and "--" in sys.argv:
    a = sys.argv[sys.argv.index("--") + 1:]; bpy.ops.wm.read_factory_settings(use_empty=True); os.makedirs(a[0], exist_ok=True)
    log = open(os.path.join(os.environ.get("TEMP", "."), "streets_made.txt"), "w")  # Blender starts through a launcher that shows nothing.
    for n in (a[1:] or ALL):
        try: print("MADE", n, make(n, a[0]), file=log, flush=True)
        except Exception: import traceback; print("FAILED", n, traceback.format_exc(), file=log, flush=True)
    print("DONE", file=log, flush=True)
