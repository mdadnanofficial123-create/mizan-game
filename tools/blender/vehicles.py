"""Models the vehicles of Mizan from scratch. Sizes come from data/vehicles.json and scripts/world/car.gd.
Run in Blender:  blender -b --factory-startup -P vehicles.py -- OUT_DIR OUT.blend [names]
Written in the axes of the game: x across, y up, z forward. One .glb for each vehicle with "body", "glass" and one wheel for each place.
The colour of a corner is the paint of that part, and its alpha says what it is made of (KINDS). The shader is vehicle.gdshader."""
import bpy, bmesh, math, sys, random
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree

def hexa(s): return tuple(int(s[i:i + 2], 16) / 255 for i in (0, 2, 4))
KINDS = ["paint", "plastic", "chrome", "glass", "lamp", "tail", "rubber", "cloth", "amber", "lens", "steel"]
TINT = dict(zip(KINDS, map(hexa, ("ffffff", "1b1d20", "c9ccce", "10161a", "fff6e0", "a01414", "17181a", "4a453f", "e08a1e", "2a2f33", "7c8084"))))
UP = Vector((0, 1, 0))

def smooth(keys, x):
    """A soft curve through [(x, y), ...] that never overshoots."""
    k = sorted(keys)
    if x <= k[0][0]: return k[0][1]
    if x >= k[-1][0]: return k[-1][1]
    d = [(b[1] - a[1]) / (b[0] - a[0]) for a, b in zip(k, k[1:])]
    m = [d[0]] + [0 if a * b <= 0 else 2 * a * b / (a + b) for a, b in zip(d, d[1:])] + [d[-1]]
    for i, (a, b) in enumerate(zip(k, k[1:])):
        if x <= b[0]:
            h = b[0] - a[0]; t = (x - a[0]) / h
            return a[1] * (1 + 2 * t) * (1 - t) ** 2 + b[1] * t * t * (3 - 2 * t) + h * m[i] * t * (1 - t) ** 2 + h * m[i + 1] * t * t * (t - 1)

class Shape:
    def __init__(self):
        self.bm = bmesh.new(); self.k = self.bm.faces.layers.int.new("kind"); self.c = self.bm.faces.layers.float_vector.new("tint"); self.tree = None
    def own(self, old, kind, tint=None):
        for f in set(self.bm.faces) - old: f[self.k] = KINDS.index(kind); f[self.c] = tint or TINT[kind]; f.smooth = True
    def now(self): return set(self.bm.faces)
    def face(self, v):
        v = [x for i, x in enumerate(v) if x not in v[:i]]
        return self.bm.faces.new(v) if len(v) > 2 else None
    def strip(self, a, b, loop=False):
        n = len(a)
        return [self.face((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i])) for i in range(n if loop else n - 1)]
    # --- Simple parts
    def box(self, size, at, kind="plastic", bevel=.01, turn=None, tint=None, cuts=2):
        old = self.now(); m = Matrix.Translation(at) @ (turn or Matrix()) @ Matrix.Diagonal((*size, 1))
        v = bmesh.ops.create_cube(self.bm, size=1, matrix=m)["verts"]
        if bevel: bmesh.ops.bevel(self.bm, geom=list({e for x in v for e in x.link_edges}), offset=min(bevel, min(size) * .45), segments=cuts, profile=.5, affect="EDGES")
        self.own(old, kind, tint)
    def tube(self, path, r, kind="plastic", sides=8, loop=False, tint=None):
        old, rings, path, side = self.now(), [], [Vector(p) for p in path], None; n = len(path)
        for i, p in enumerate(path):
            d = ((path[(i + 1) % n] - path[i - 1]) if loop else (path[min(i + 1, n - 1)] - path[max(i - 1, 0)])).normalized()
            side = side or d.orthogonal().normalized(); side = (side - d * side.dot(d)).normalized(); o = d.cross(side)
            q = r[i] if isinstance(r, (list, tuple)) else r
            rings.append([self.bm.verts.new(p + (side * math.cos(t) + o * math.sin(t)) * q) for t in [math.tau * k / sides for k in range(sides)]])
        for a, b in zip(rings, rings[1:] + ([rings[0]] if loop else [])): self.strip(a, b, True)
        if not loop: self.face(rings[0]); self.face(rings[-1])
        self.own(old, kind, tint)
    def turned(self, prof, at, axis="x", kind="plastic", sides=24, tint=None, closed=False):
        """A turned shape: `prof` is [(radius, along), ...] round an axis."""
        old, ax = self.now(), ({"x": (1, 0, 0), "y": (0, 1, 0), "z": (0, 0, 1)}[axis] if isinstance(axis, str) else axis)
        ax = Vector(ax).normalized(); s = ax.orthogonal().normalized(); o = ax.cross(s); at = Vector(at)
        rings = [[self.bm.verts.new(at + ax * h + (s * math.cos(t) + o * math.sin(t)) * max(r, 1e-4)) for t in [math.tau * k / sides for k in range(sides)]] for r, h in prof]
        for a, b in zip(rings, rings[1:] + ([rings[0]] if closed else [])): self.strip(a, b, True)
        if not closed: self.face(rings[0]); self.face(rings[-1])
        self.own(old, kind, tint)
    def blob(self, at, size, kind, tint=None, seg=16, turn=None):
        old = self.now(); bmesh.ops.create_uvsphere(self.bm, u_segments=seg, v_segments=seg // 2, radius=1, matrix=Matrix.Translation(at) @ (turn or Matrix()) @ Matrix.Diagonal((*size, 1))); self.own(old, kind, tint)
    def slab(self, prof, x0, x1, kind="plastic", bevel=.01, tint=None):
        """An outline in (z, y), drawn from x0 to x1."""
        old = self.now(); a, b = ([self.bm.verts.new((x, y, z)) for z, y in prof] for x in (x0, x1))
        self.strip(a, b, True); f = [self.face(a), self.face(b)]
        if bevel: bmesh.ops.bevel(self.bm, geom=list({e for q in f for e in q.edges}), offset=bevel, segments=2, profile=.5, affect="EDGES")
        self.own(old, kind, tint)
    # --- Bodies
    def loft(self, zs, section, kinds, grooves=()):
        """A body from cross sections along z. `section(z)` gives half an outline from the middle below to the middle above."""
        old = self.now(); rows = []
        for z in zs:
            half = section(z); g = next((g for g in grooves if abs(z - g[0]) < 1e-6), None)
            pts = []
            for i, (x, y) in enumerate(half):
                if g and g[1] <= i <= g[2]: x -= .010
                pts.append((x, y))
            ring = [(x, y) for x, y in pts] + [(-x, y) for x, y in pts[-2:0:-1]]
            rows.append([self.bm.verts.new((x, y, z)) for x, y in ring])
        for a, b in zip(rows, rows[1:]): self.strip(a, b, True)
        for r in (rows[0], rows[-1]):  # Close both ends across.
            n = len(r); h = n // 2
            for i in range(h): self.face((r[i], r[(i + 1)], r[(n - i - 1) % n], r[(n - i) % n]))
        self.own(old, "paint")
        if grooves:
            for f in self.now() - old:
                z = [v.co.z for v in f.verts]
                if max(z) - min(z) < .0036 and zs[0] + .001 < z[0] < zs[-1] - .001: f[self.k] = KINDS.index("plastic"); f[self.c] = TINT["plastic"]
    def tower(self, levels, side, kind, front=(.0, .5, 1.0), rear=(.0, 1.0), arc=5, floor=False, dome=.05, rows=(.86, .6, .3)):
        """A body from outlines seen from above. Each level: y, front z, back z, half width, corner radius, how far the front bows.
        `side` holds places along the side as (z below, z above, y below, y above). `kind(part, band)` names the material."""
        old, rings, tags = self.now(), [], None
        for y, F, R, W, r, bow in levels:
            pts, tag = [], []
            wr = W - r
            for i, u in enumerate(front): pts.append((wr * u, F + bow * (1 - u * u))); tag.append("f%d" % i)
            for i in range(1, arc):
                a = math.pi / 2 * i / arc; pts.append((wr + math.sin(a) * r, F - r + math.cos(a) * r)); tag.append("fc")
            tag[-arc] = "fc"
            zs = []
            for z0, z1, y0, y1 in side: zs.append(z0 + (z1 - z0) * max(0, min(1, (y - y0) / (y1 - y0))))
            zs = [min(z, F - r - .010 * (i + 1)) for i, z in enumerate(zs)]; zs = [max(z, R + r + .010 * (len(zs) - i)) for i, z in enumerate(zs)]
            zs = [F - r] + zs + [R + r]
            for i, z in enumerate(zs[:-1]):
                for m in range(2): pts.append((W, z + (zs[i + 1] - z) * m / 2)); tag.append("s%d" % i)
            for i in range(arc):
                a = math.pi / 2 * i / arc; pts.append((wr + math.cos(a) * r, R + r - math.sin(a) * r)); tag.append("rc")
            for i, u in enumerate(rear[::-1]): pts.append((wr * u, R)); tag.append("r%d" % i)
            rings.append([self.bm.verts.new((x, y, z)) for x, z in pts] + [self.bm.verts.new((-x, y, z)) for x, z in pts[-2:0:-1]]); tags = tag
        n = len(rings[0]); full = tags[:-1] + tags[:-1][::-1]
        made = []
        for b, (lo, hi) in enumerate(zip(rings, rings[1:])):
            for i in range(n):
                f = self.face((lo[i], lo[(i + 1) % n], hi[(i + 1) % n], hi[i]))
                if f: made.append((f, kind(full[i], b)))
        self.own(old, "paint")
        for f, k in made: f[self.k] = KINDS.index(k); f[self.c] = TINT[k]
        old = self.now(); top = rings[-1]; mid = sum((v.co for v in top), Vector()) / n; last = top
        for q in rows:
            ring = [self.bm.verts.new((v.co.x * q, v.co.y + dome * (1 - q * q), mid.z + (v.co.z - mid.z) * q)) for v in top]
            self.strip(last, ring, True); last = ring
        c = self.bm.verts.new((0, mid.y + dome, mid.z)); [self.face((last[i], last[(i + 1) % n], c)) for i in range(n)]
        if floor: c = self.bm.verts.new((0, levels[0][0], mid.z)); [self.face((rings[0][i], rings[0][(i + 1) % n], c)) for i in range(n)]
        self.own(old, kind("roof", 99))
        return rings
    def carve(self, wheels, extra=()):
        """Cuts the wheel arches: (z, y, radius, x of the middle, depth). Then boxes, one after the other."""
        for one in [None] + list(extra): self.cut(wheels if one is None else (), () if one is None else (one,))
        self.feel()
    def cut(self, wheels, extra):
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        me = bpy.data.meshes.new("a"); 
        for n in KINDS: me.materials.append(bpy.data.materials.get(n) or bpy.data.materials.new(n))
        for f in self.bm.faces: f.material_index = f[self.k]
        self.bm.to_mesh(me); ob = bpy.data.objects.new("a", me); bpy.context.collection.objects.link(ob)
        cut = Shape()
        for z, y, r, x, d in wheels:
            for s in (-1, 1): cut.turned([(r, -d / 2), (r, d / 2)], (s * x, y, z), "x", "plastic", 36)
        for size, at in extra: cut.box(size, at, "plastic", 0)
        bmesh.ops.recalc_face_normals(cut.bm, faces=cut.bm.faces)
        m2 = bpy.data.meshes.new("b"); [m2.materials.append(bpy.data.materials[n]) for n in KINDS]
        for f in cut.bm.faces: f.material_index = 1
        cut.bm.to_mesh(m2); o2 = bpy.data.objects.new("b", m2); bpy.context.collection.objects.link(o2)
        mod = ob.modifiers.new("c", "BOOLEAN"); mod.operation = "DIFFERENCE"; mod.solver = "EXACT"; mod.object = o2
        got = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
        self.bm.clear(); self.bm.from_mesh(got); self.k = self.bm.faces.layers.int.get("kind") or self.bm.faces.layers.int.new("kind"); self.c = self.bm.faces.layers.float_vector.get("tint") or self.bm.faces.layers.float_vector.new("tint")
        for f in self.bm.faces:
            i = f.material_index if f.material_index < len(KINDS) else 1
            f[self.k] = i; f[self.c] = TINT[KINDS[i]]; f.smooth = True
        for o in (ob, o2): bpy.data.objects.remove(o)
    def feel(self): self.tree = BVHTree.FromBMesh(self.bm)
    def panes(self, thick=.020, deep=.007):
        """Sets the glass back into its frame, with a dark seal round it."""
        g = [f for f in self.bm.faces if f[self.k] == 3]; todo = set(g)
        while todo:
            part, edge = [], [todo.pop()]
            while edge:
                f = edge.pop(); part.append(f)
                for e in f.edges:
                    for h in e.link_faces:
                        if h in todo and h.normal.dot(f.normal) > .55: todo.discard(h); edge.append(h)
            old = self.now(); bmesh.ops.inset_region(self.bm, faces=part, thickness=thick, depth=-deep, use_even_offset=True); self.own(old, "plastic")
    # --- Things that lie on the body
    def ray(self, a, d):
        d = Vector(d).normalized(); hit = self.tree.ray_cast(Vector(a), d)
        return (hit[0], hit[1] if hit[1].dot(d) < 0 else -hit[1]) if hit[0] else (None, None)
    def patch(self, cast, nu, nv, kind, lift=.006, tint=None, both=True):
        """A thin plate that follows the body. `cast(u, v)` gives where a ray starts and where it goes."""
        for s in ((1, -1) if both else (1,)):
            old = self.now(); hits = [[self.ray(*cast(i / nu, j / nv)) for i in range(nu + 1)] for j in range(nv + 1)]
            if any(h[0] is None for r in hits for h in r): continue
            m = Vector((s, 1, 1)); put = lambda p: self.bm.verts.new(Vector((p.x * m.x, p.y, p.z)))
            top = [[put(p + n * lift) for p, n in r] for r in hits]; low = [[put(p - n * .01) for p, n in r] for r in hits]
            for a, b in zip(top, top[1:]): self.strip(a, b)
            ring = lambda g: g[0] + [r[-1] for r in g[1:]] + g[-1][-2::-1] + [r[0] for r in g[-2:0:-1]]
            self.strip(ring(top), ring(low), True); self.own(old, kind, tint)
    def lip(self, z, y, r, a0, a1, x, kind="plastic", thick=.016, n=26):
        """The edge round a wheel arch, on the body."""
        path = []
        for i in range(n + 1):
            a = a0 + (a1 - a0) * i / n; p, _ = self.ray((2.5, y + math.sin(a) * (r + .012), z + math.cos(a) * (r + .012)), (-1, 0, 0))
            if p and p.x > x * .6: path.append(p)
        for s in (-1, 1) if len(path) > 2 else (): self.tube([(p.x * s, p.y, p.z) for p in path], thick, kind, 6)
    # --- Inside
    def seat(self, x, z, y, wide=.48, tint=None, head=True):
        t = tint or TINT["cloth"]
        self.box((wide, .15, .48), (x, y, z), "cloth", .055, tint=t, cuts=3)
        self.box((wide, .56, .13), (x, y + .30, z - .27), "cloth", .055, Matrix.Rotation(-.22, 4, "X"), t, 3)
        for s in (-1, 1): self.box((.07, .42, .15), (x + s * (wide / 2 - .035), y + .27, z - .24), "cloth", .03, Matrix.Rotation(-.22, 4, "X"), t)
        if head: self.box((.25, .16, .09), (x, y + .66, z - .36), "cloth", .04, Matrix.Rotation(-.15, 4, "X"), t, 3)
    def helm(self, x, y, z, r=.185, lean=.45):
        m = Matrix.Translation((x, y, z)) @ Matrix.Rotation(lean, 4, "X")
        self.tube([m @ Vector((math.cos(a) * r, math.sin(a) * r, 0)) for a in [math.tau * i / 28 for i in range(28)]], .015, "rubber", 8, True)
        for a in (0, math.pi, -math.pi / 2): self.tube([m @ Vector((0, 0, .02)), m @ Vector((math.cos(a) * r, math.sin(a) * r, 0))], .014, "plastic", 6)
        self.turned([(.01, -.02), (.055, -.015), (.06, .01), (.05, .03)], m.to_translation(), m.to_3x3() @ Vector((0, 0, 1)), "plastic", 14)
        self.tube([m.to_translation(), m @ Vector((0, 0, .35))], .025, "plastic", 8)

def wheel(r, wide, style="alloy", tint=None):
    """A wheel in the middle of its own axes. Its outer side looks to +x."""
    s = Shape(); w = wide / 2; road = style in ("alloy", "sport")
    q = r * {"alloy": .67, "sport": .745, "steel": .64}[style]
    side = [(q - .002, .80), (q + .010, .95), (q + .016, .93), (q + (r - q) * .45, 1.035), (q + (r - q) * .72, 1.02), (r - .016, .93), (r - .005, .84), (r, .72)]
    prof = [(a, w * b) for a, b in side]
    for g in (.42, .14, -.14, -.42): prof += [(r, w * (g + .055)), (r - .007, w * (g + .045)), (r - .007, w * (g - .045)), (r, w * (g - .055))]
    prof += [(a, -w * b) for a, b in side[::-1]]
    s.turned(prof, (0, 0, 0), "x", "rubber", 48, closed=True)
    n = 40 if road else 34
    for i in range(n):  # Shoulder blocks
        for e in (-1, 1):
            a = math.tau * (i + (.5 if e > 0 else 0)) / n; s.box((w * .26, .005 if road else .013, r * math.tau / n * (.80 if road else .58)), (e * w * .80, math.cos(a) * (r - (.004 if road else .002)), math.sin(a) * (r - (.004 if road else .002))), "rubber", 0, Matrix.Rotation(a, 4, "X") @ Matrix.Rotation(-.22 * e, 4, "Z"))
    metal = tint or hexa("b4b8bb"); dark = tuple(c * .45 for c in metal)
    s.turned([(q + .004, w * .84), (q + .002, w * .90), (q - .010, w * .88), (q - .016, w * .78), (q - .022, w * .3), (q - .03, -w * .7), (q + .004, -w * .82)], (0, 0, 0), "x", "chrome", 48, metal, True)
    s.turned([(.03, -w * .14), (q * .74, -w * .14), (q * .74, -w * .02), (.03, -w * .02)], (0, 0, 0), "x", "steel", 36); s.box((w * .5, .075, q * .55), (0, q * .55, q * .20), "steel", .012, Matrix.Rotation(.35, 4, "X"), hexa("5b1c1a") if style == "sport" else hexa("55595c"))
    if road:
        k = 5
        for i in range(k):
            a = math.tau * i / k
            for d in (-.155, .155):  # Pairs of flat, tapering spokes with a machined face
                u, v = Vector((0, math.cos(a), math.sin(a))), Vector((0, math.cos(a + d), math.sin(a + d))); t = Vector((0, -v.z, v.y)); old = s.now(); rows = []
                for h, c, wd, x in ((.035, u, .015, .60), (q * .45, (u + v * 2).normalized(), .0125, .74), (q * .80, v, .0115, .80), (q - .010, v, .015, .82)):
                    p = c * h; rows.append([s.bm.verts.new(p + t * a1 * wd + Vector((w * x + b1, 0, 0))) for a1, b1 in ((-1, -.022), (-1, -.004), (-.72, 0), (.72, 0), (1, -.004), (1, -.022))])
                for p0, p1 in zip(rows, rows[1:]): s.strip(p0, p1, True)
                s.face(rows[0]); s.face(rows[-1]); s.own(old, "chrome", metal)
                for x in s.now() - old:
                    if abs(x.normal.x) < .5 and x.calc_center_median().x < w * .8 - .006: x[s.c] = dark
        s.turned([(.055, w * .30), (.060, w * .52), (.052, w * .62), (.034, w * .635)], (0, 0, 0), "x", "chrome", 24, metal); s.turned([(.031, w * .62), (.031, w * .69), (.026, w * .71)], (0, 0, 0), "x", "plastic", 24)
    else:
        s.turned([(.05, w * .70), (.085, w * .69), (.105, w * .42), (q * .62, w * .36), (q * .80, w * .56), (q - .02, w * .62), (q - .02, w * .45), (.05, w * .2)], (0, 0, 0), "x", "chrome", 40, metal)
        for i in range(10):
            a = math.tau * i / 10; s.blob((w * .485, math.cos(a) * q * .73, math.sin(a) * q * .73), (.012, .021, .021), "plastic", seg=10)
        s.turned([(.044, w * .4), (.046, w * .78), (.034, w * .86)], (0, 0, 0), "x", "steel", 20)
    for i in range(5):
        a = math.tau * (i + .5) / 5; s.turned([(.0085, w * .5), (.0085, w * (.66 if road else .78))], (0, math.cos(a) * .044, math.sin(a) * .044), "x", "steel", 6)
    return s
def finish(shape, name, ao=True, split=True):
    """Writes the shape as objects: `name` for all that is solid and `name`_glass for what is seen through."""
    bm = shape.bm; bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=2e-5)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=1e-5)
    for _ in range(3):  # Large sheets get corners in between, so that a crash can bend them.
        long = [e for e in bm.edges if e.calc_length() > .5]
        if long: bmesh.ops.subdivide_edges(bm, edges=long, cuts=1, use_grid_fill=True)
    bmesh.ops.triangulate(bm, faces=bm.faces); bm.normal_update()
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for e in bm.edges: e.smooth = len(e.link_faces) == 2 and e.calc_face_angle(9) < math.radians(36)
    tree, rnd, rays = BVHTree.FromBMesh(bm), random.Random(3), []
    while len(rays) < 24:
        v = Vector([rnd.uniform(-1, 1) for _ in range(3)])
        if .1 < v.length < 1: rays.append(v.normalized())
    seen = {}
    def shade(p, n):
        key = (p.to_tuple(3), n.to_tuple(1))
        if key not in seen:
            got = tot = 0
            for r in rays:
                r = r if r.dot(n) > 0 else -r; w = r.dot(n); tot += w
                h = tree.ray_cast(p + n * .006 + r * .003, r, .5)[3]; got += w * (1 if h is None else min(1, h / .5) * .8)
            seen[key] = .38 + .62 * got / tot
        return seen[key]
    big = {f: f.calc_area() for f in bm.faces}  # Corners say little about the middle of a large sheet.
    out = []
    for part in ((False, True) if split else (False,)):
        faces = [f for f in bm.faces if (f[shape.k] == 3) == part] if split else list(bm.faces)
        if not faces: continue
        ids, verts, tris, cols = {}, [], [], []
        for f in faces:
            t = []
            for l in f.loops:
                v = l.vert
                if v.index not in ids or True:
                    ids.setdefault(v, len(verts)) == len(verts) and verts.append((v.co.x, -v.co.z, v.co.y))
                t.append(ids[v]); k = shade(v.co, f.normal) if ao and not part else 1; k = max(k, min(.9, .4 + big[f] * 4))
                cols += [*[x * k for x in f[shape.c]], (f[shape.k] * 16 + 8) / 255]
            tris.append(t)
        me = bpy.data.meshes.new(name); me.from_pydata(verts, [], tris); 
        att = me.color_attributes.new("Color", "FLOAT_COLOR", "CORNER"); att.data.foreach_set("color", cols); me.color_attributes.active_color = att
        for p in me.polygons: p.use_smooth = True
        sharp = {frozenset((ids[e.verts[0]], ids[e.verts[1]])) for e in bm.edges if not e.smooth and e.verts[0] in ids and e.verts[1] in ids}
        at = me.attributes.new("sharp_edge", "BOOLEAN", "EDGE"); at.data.foreach_set("value", [frozenset(e.vertices) in sharp for e in me.edges])
        ob = bpy.data.objects.new(name + ("_glass" if part else ""), me); bpy.context.collection.objects.link(ob)
        m = ob.modifiers.new("Weighted", "WEIGHTED_NORMAL"); m.keep_sharp = True
        me.materials.append(show("glass" if part else "solid")); out.append(ob)
    return out

def show(name):
    """A plain material, only to look at the models in Blender."""
    m = bpy.data.materials.get("show_" + name)
    if m: return m
    m = bpy.data.materials.new("show_" + name); m.use_nodes = True; nt = m.node_tree
    pr = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    if name == "glass": pr.inputs["Base Color"].default_value = (.01, .015, .02, 1); pr.inputs["Roughness"].default_value = .03; pr.inputs["Alpha"].default_value = .55; return m
    vc = nt.nodes.new("ShaderNodeVertexColor"); vc.layer_name = "Color"; g = nt.nodes.new("ShaderNodeGamma"); g.inputs[1].default_value = 2.2
    kind = nt.nodes.new("ShaderNodeMath"); kind.operation = "MULTIPLY"; kind.inputs[1].default_value = 255 / 16
    fl = nt.nodes.new("ShaderNodeMath"); fl.operation = "FLOOR"; nt.links.new(vc.outputs[1], kind.inputs[0]); nt.links.new(kind.outputs[0], fl.inputs[0])
    def pick(v):
        r = nt.nodes.new("ShaderNodeValToRGB"); r.color_ramp.interpolation = "CONSTANT"; e = r.color_ramp.elements
        while len(e) < len(KINDS): e.new(.5)
        for i in range(len(KINDS)): e[i].position = i / 16 ; e[i].color = v[i]
        d = nt.nodes.new("ShaderNodeMath"); d.operation = "MULTIPLY_ADD"; d.inputs[1].default_value = 1 / 16; d.inputs[2].default_value = .01; nt.links.new(fl.outputs[0], d.inputs[0]); nt.links.new(d.outputs[0], r.inputs[0]); return r
    one = lambda x: (x, x, x, 1)
    nt.links.new(pick([one(x) for x in (.22, .55, .12, .03, .05, .08, .85, .9, .1, .06, .35)]).outputs[0], pr.inputs["Roughness"])
    nt.links.new(pick([one(x) for x in (.25, 0, 1, 0, 0, 0, 0, 0, 0, 0, .9)]).outputs[0], pr.inputs["Metallic"])
    mul = nt.nodes.new("ShaderNodeMix"); mul.data_type = "RGBA"; mul.blend_type = "MULTIPLY"; mul.inputs[0].default_value = 1
    nt.links.new(vc.outputs[0], g.inputs[0]); nt.links.new(g.outputs[0], mul.inputs[6]); nt.links.new(pick([(.02, .13, .22, 1)] + [one(1)] * 10).outputs[0], mul.inputs[7]); nt.links.new(mul.outputs[2], pr.inputs["Base Color"])
    return m

# --- The vehicles ------------------------------------------------------------
def spread(a, b, n): return [a + (b - a) * i / n for i in range(n + 1)]
def stations(a, b, n, near_ends, cuts):
    zs = set(round(z, 4) for z in spread(a, b, n) + near_ends)
    zs = {z for z in zs if all(abs(z - c) > .02 for c in cuts)}
    for c in cuts: zs |= {c - .0032, c, c + .0032}
    return sorted(zs)

def lights(s, y, high, x_in, front, back, tall=.11, rake=.06):
    """Lamps that go round the corners: a dark housing with two lenses, a line of daylight lamps and an indicator. Behind, red bars."""
    def around(z0, sign, a0, a1, y0, y1):
        def cast(u, v):
            a = a0 + (a1 - a0) * u; return (.25 + 4 * math.sin(a), y0(u) + (y1(u) - y0(u)) * v, z0 + sign * 4 * math.cos(a)), (-math.sin(a), 0, -sign * math.cos(a))
        return cast
    f, b = front - .75, back + .75; a0, a1 = .20, 1.12
    low = lambda u: y - tall * .42 + rake * u + tall * .30 * max(0, u - .8) * 5 * .5; top = lambda u: y + tall * (.18 + .34 * min(1, u * 2.2)) + rake * u * .75
    s.patch(around(f, 1, a0, a1, low, top), 18, 6, "lens", .003)
    s.patch(around(f, 1, a0 + .015, a1 - .05, lambda u: low(u) + .008, lambda u: low(u) + .021), 18, 1, "lamp", .006)
    s.patch(around(f, 1, a0 + .50, a1 - .04, lambda u: top(.6 + .4 * u) - .026, lambda u: top(.6 + .4 * u) - .010), 8, 1, "amber", .006)
    for u, r in ((.27, .036), (.52, .036)):
        o, d = around(f, 1, a0, a1, lambda q: (low(q) + top(q)) / 2 + .006, lambda q: (low(q) + top(q)) / 2 + .006)(u, 0); p, n = s.ray(o, d)
        if p is None: continue
        n = (n + Vector((0, 0, 1.2))).normalized()
        for e in (1, -1):
            c, m = Vector((p.x * e, p.y, p.z)), Vector((n.x * e, n.y, n.z)); s.turned([(r * 1.12, -.02), (r * 1.12, .006), (r * .98, .009), (r * .92, .002)], c, m, "chrome", 22); s.turned([(r * .90, .001), (r * .75, .012), (r * .45, .018), (.002, .020)], c, m, "lamp", 20, hexa("e9eef2"))
    lo, hi = (lambda u: high - .055 + .012 * u), (lambda u: high + .050 + .012 * u)
    s.patch(around(b, -1, .18, 1.12, lo, hi), 18, 6, "tail", .004, hexa("5a0c0e"))
    s.patch(around(b, -1, .20, 1.10, lambda u: hi(u) - .030, lambda u: hi(u) - .012), 16, 1, "tail", .008, hexa("d01c1c")); s.patch(around(b, -1, .52, 1.10, lambda u: lo(u) + .012, lambda u: lo(u) + .032), 10, 1, "tail", .008, hexa("c01818"))
    s.patch(around(b, -1, .21, .33, lambda u: lo(u) + .012, lambda u: lo(u) + .044), 4, 2, "lamp", .008, hexa("d8d8d4")); s.patch(around(b, -1, .35, .50, lambda u: lo(u) + .012, lambda u: lo(u) + .044), 4, 2, "amber", .008, hexa("b5661c"))
def flat(front, x0, x1, y0, y1): return lambda u, v: ((x0 + (x1 - x0) * u, y0 + (y1 - y0) * v, 6 if front else -6), (0, 0, -1 if front else 1))
def flank(z0, z1, y0, y1): return lambda u, v: ((4, y0 + (y1 - y0) * v, z0 + (z1 - z0) * u), (-1, 0, 0))
def words(s, text, x, y, z, size, front, tint=(.05, .05, .06)):
    """Flat letters, for number plates."""
    c = bpy.data.curves.new("t", "FONT"); c.body = text; c.size = size; c.align_x = "CENTER"; c.align_y = "CENTER"; c.resolution_u = 2; o = bpy.data.objects.new("t", c); bpy.context.collection.objects.link(o)
    me = o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh(); old = s.now(); e = 1 if front else -1
    v = [s.bm.verts.new((x + p.co.x * e, y + p.co.y, z)) for p in me.vertices]
    for p in me.polygons: s.face([v[i] for i in p.vertices])
    s.own(old, "plastic", tint); bpy.data.objects.remove(o)
def plate(s, y, front, text, out=.006):
    p, _ = s.ray((0, y, 8 if front else -8), (0, 0, -1 if front else 1)); e = 1 if front else -1; z = p.z + e * out
    s.box((.52, .115, .012), (0, y, z), "plastic", .004, tint=hexa("dedcd2")); s.box((.505, .10, .0135), (0, y, z), "plastic", 0, tint=hexa("ece9de")); s.box((.036, .10, .0145), (-.234 * e, y, z), "plastic", 0, tint=hexa("1f6b4a"))
    words(s, text, .018 * e, y - .002, z + e * .0085, .092, front)
def face_of(s, y0, y1, half, bars=5, low=None, plate_back=.62, plate_front=.42, text="MZ 48 21", slim=True):
    """The grille between the lamps, the wide opening below it, and the number plates."""
    s.patch(flat(True, -half, half, y0, y1), 14, 3, "lens", .002, both=False)
    for i in range(bars): y = y0 + (y1 - y0) * (i + .5) / bars; s.patch(flat(True, -half + .015, half - .015, y - .0035, y + .0035), 14, 1, "plastic", .008, both=False)
    s.patch(flat(True, -half - .004, half + .004, y1 - .003, y1 + .007), 14, 1, "chrome", .008, both=False)
    p, n = s.ray((0, (y0 + y1) / 2, 8), (0, 0, -1)); s.turned([(.040, 0), (.040, .010), (.034, .012), (.034, .006), (.002, .006)], p, (0, 0, 1), "chrome", 28); s.box((.05, .008, .012), p + Vector((0, 0, .006)), "chrome", .002)
    if low:
        l0, l1, lh = low; s.patch(lambda u, v: ((-lh + 2 * lh * u, l0 + (l1 - l0) * v - .02 * abs(2 * u - 1) ** 3, 6), (0, 0, -1)), 18, 4, "plastic", .007, hexa("0e0f10"), both=False)
        for i in range(5): y = l0 + (l1 - l0) * (i + .5) / 5; s.patch(flat(True, -lh + .03, lh - .03, y - .004, y + .004), 14, 1, "plastic", .012, hexa("26282b"), both=False)
    plate(s, plate_front, True, text); plate(s, plate_back, False, text)
def mirrors(s, x, y, z, kind="paint"):
    """A shell that narrows to the front, on a flat foot, with the glass set in behind."""
    for e in (-1, 1):
        s.slab([(z + .045, y - .085), (z + .01, y - .02), (z - .035, y - .02), (z - .03, y - .085)], min(e * (x - .07), e * (x + .07)), max(e * (x - .07), e * (x + .07)), "plastic", .006)
        old = set(s.bm.verts); s.box((.205, .125, .105), (e * (x + .135), y + .035, z - .005), kind, .034, cuts=4)
        for v in set(s.bm.verts) - old:
            t = (v.co.z - (z - .058)) / .105; out = (v.co.x * e - x - .03) / .205
            v.co.y = y + .035 + (v.co.y - y - .035) * (1 - .42 * t * t) * (1 - .16 * out) ; v.co.x -= e * .03 * t * out; v.co.z -= .03 * max(0, out) ** 2
        s.box((.168, .092, .006), (e * (x + .130), y + .033, z - .066), "plastic", .002); s.box((.155, .080, .006), (e * (x + .130), y + .033, z - .069), "chrome", .002, tint=hexa("dfe6ea"))
def handles(s, spots):
    for z, y in spots:
        p, _ = s.ray((4, y, z), (-1, 0, 0))
        for e in (-1, 1):
            s.box((.022, .028, .19), (e * (p.x + .018), y, z), "chrome", .009); s.box((.012, .06, .15), (e * (p.x - .001), y, z), "plastic", .005)
def cabin(s, rows, floor, wide, dash_z, dash_y, wheel_x=.36, tint=None):
    s.box((wide, .05, rows[0][0] - rows[-1][0] + 1.9), (0, floor, (rows[0][0] + rows[-1][0]) / 2 + .1), "cloth", 0, tint=hexa("24221f"))
    for z, y, bench in rows:
        if bench: s.box((wide - .12, .16, .5), (0, y, z), "cloth", .05, tint=tint); s.box((wide - .12, .56, .13), (0, y + .3, z - .28), "cloth", .05, Matrix.Rotation(-.22, 4, "X"), tint)
        else: [s.seat(e * wide_seat, z, y, tint=tint) for e, wide_seat in ((-1, wide * .245), (1, wide * .245))]
    s.slab([(dash_z + .32, dash_y - .36), (dash_z - .04, dash_y - .36), (dash_z - .10, dash_y - .10), (dash_z - .06, dash_y), (dash_z + .02, dash_y + .015), (dash_z + .42, dash_y - .02)], -wide / 2 + .02, wide / 2 - .02, "plastic", .02, hexa("2a2b2d"))
    s.box((.30, .14, .02), (0, dash_y - .10, dash_z - .09), "lens", .01)
    s.box((.32, .10, .10), (wheel_x, dash_y + .02, dash_z - .04), "plastic", .03, tint=hexa("222325"))
    s.helm(wheel_x, dash_y - .02, dash_z - .25)
    s.box((.20, .24, .8), (0, floor + .18, dash_z - .45), "plastic", .04, tint=hexa("2a2b2d")); s.tube([(0, floor + .28, dash_z - .4), (0, floor + .44, dash_z - .43)], [.012, .02], "rubber", 8)

def saloon(p):
    """Cars with a bonnet, a cabin and a boot. `p` holds their lines."""
    s = Shape(); f, b = p["front"], p["back"]; ax = p["axles"]; r = p["r"]
    def section(z):
        w, y0, yb, yd, yc = (smooth(p[k], z) for k in ("w", "low", "belt", "deck", "line")); rib = p.get("rib", .010) * smooth([(-9, 0), (.8, 0), (1.1, 1), (f - .35, 1), (f - .08, 0)], z); up = yd - yb
        return [(0, y0), (w * .80, y0), (w * .915, y0 + .012), (w * .950, y0 + .035), (w * .955, y0 + .085), (w * .948, y0 + .100), (w * .952, y0 + .16), (w * .968, y0 + (yc - y0) * .55), (w * .986, yc - .06), (w * .998, yc - .010), (w, yc), (w * .994, yc + .010), (w * .978, yc + (yb - yc) * .45), (w * .958, yb - .022), (w * .945, yb - .006), (w * .915, yb),
            (w * .84, yb + up * .42), (w * .70, yb + up * .74 - rib * .3), (w * .665, yb + up * .80 - rib * .2), (w * .645, yb + up * .83 + rib * .8), (w * .60, yb + up * .87 + rib), (w * .35, yb + up * .97), (0, yd)]
    cuts = p["doors"]
    zs = stations(b, f, 64, [b + .008, b + .02, b + .04, b + .07, b + .11, b + .16, f - .008, f - .02, f - .04, f - .07, f - .11, f - .16], cuts)
    s.loft(zs, section, None, [(c, 4, 15) for c in cuts])
    gap = p.get("gap", .042)
    s.carve([(z, r, r + gap, smooth(p["w"], z) - .02, .56) for z in ax])
    c0, c1 = p["cabin"]
    for g in [g for g in s.bm.faces if g.normal.y > .7 and c0 < g.calc_center_median().z < c1 and g.calc_center_median().y > smooth(p["belt"], g.calc_center_median().z) - .03 and abs(g.calc_center_median().x) < smooth(p["w"], g.calc_center_median().z) * .90]: s.bm.faces.remove(g)
    s.feel()
    for z in ax: s.lip(z, r, r + gap, -.15, math.pi + .15, .8, p.get("lip", "paint"), p.get("lip_thick", .007), 36)
    top = Shape(); top.bm.free(); top.bm, top.k, top.c = s.bm, s.k, s.c
    g = p["roof"]; yb = g["y0"]; yt = g["y1"]; lv = []  # The first ring goes under the shoulders, so that no gap is left.
    lv.append((yb - .075, g["f0"] + .05, g["b0"] - .05, g["w0"] + .07, g.get("r", .055), g.get("bow", .09)))
    for t in (0, .025, .05, .25, .5, .75, .90, .945, .975, 1.0):
        u = max(t, 0); bend = math.sin(u * math.pi) * g.get("bend", .02); e = max(0, (u - .90) / .10)
        lv.append((yb + (yt - yb) * t, g["f0"] + (g["f1"] - g["f0"]) * u + bend - e * e * .05, g["b0"] + (g["b1"] - g["b0"]) * u - bend * .8 + e * e * .05, g["w0"] + (g["w1"] - g["w0"]) * u + bend * .5 - e * e * .035, g.get("r", .055), g.get("bow", .09)))
    glass = p["glass"]
    def kind(part, band):
        if band in (3, 4, 5, 6) and (part in ("f0", "f1", "f2", "r0", "r1", "r2") or part in glass): return "glass"
        if part in p.get("dark", ()) and 2 <= band <= 6: return "plastic"
        return p.get("roof_kind", "paint")
    top.tower(lv, [(z0, z1, yb, yt) for z0, z1 in p["posts"]], kind, front=(0, .35, .7, .985), rear=(0, .35, .7, .975), dome=g.get("dome", .035))
    s.panes(); s.feel()
    for e in (-1, 1):  # The bright strip along the foot of the side windows
        z0, z1 = p["posts"][0][0], p["posts"][-1][0]; s.tube([(e * (g["w0"] + .004), yb + (yt - yb) * .028, z0 + (z1 - z0) * i / 10) for i in range(11)], .0055, p.get("trim", "chrome"), 5)
    return s
# Saloon: 4.63 x 1.78 x 1.435 m, wheels 2.70 m apart. Van 4.90 x 1.90 x 1.99, pickup 5.32 x 1.80 x 1.80, sports car 4.52 x 1.85 x 1.27.
CAR = {"front": 2.315, "back": -2.315, "axles": (1.385, -1.315), "r": .322, "doors": (.86, -.17, -1.00), "cabin": (-1.70, 1.16),
    "w": [(-2.315, .58), (-2.29, .68), (-2.22, .765), (-2.05, .835), (-1.75, .872), (-1.3, .890), (0, .884), (1.3, .890), (1.75, .866), (2.0, .815), (2.17, .73), (2.27, .61), (2.315, .46)],
    "low": [(-2.315, .33), (-2.25, .27), (-2.0, .22), (-1.7, .175), (1.8, .165), (2.1, .175), (2.27, .195), (2.315, .23)],
    "line": [(-2.315, .74), (-2.1, .775), (-1.3, .775), (0, .745), (1.0, .715), (1.7, .675), (2.1, .64), (2.315, .56)],
    "belt": [(-2.315, .90), (-2.27, .945), (-2.0, .965), (-1.3, .950), (0, .915), (.95, .890), (1.6, .835), (2.0, .765), (2.22, .69), (2.315, .61)],
    "deck": [(-2.315, .925), (-2.28, 1.015), (-2.2, 1.035), (-1.8, 1.045), (0, .98), (1.0, .985), (1.5, .945), (1.95, .865), (2.18, .785), (2.28, .705), (2.315, .635)],
    "roof": {"y0": .925, "y1": 1.405, "f0": 1.27, "f1": .30, "b0": -1.86, "b1": -.98, "w0": .812, "w1": .60, "bow": .12, "bend": .03},
    "posts": [(.99, .20), (-.13, -.10), (-.20, -.17), (-1.22, -.86)], "glass": ("s1", "s3"), "dark": ("s2",)}

def car():
    s = saloon(CAR)
    lights(s, .665, .885, .3, 2.315, -2.315)
    face_of(s, .575, .635, .40, 3, (.245, .375, .56), plate_front=.445, plate_back=.70)
    s.patch(flat(True, .60, .70, .30, .40), 4, 4, "plastic", .003)
    s.patch(flat(False, -.62, .62, .28, .40), 14, 3, "plastic", .003, both=False); s.patch(flat(False, -.30, .30, .775, .787), 8, 1, "chrome", .006, both=False)
    s.patch(flat(False, .40, .56, .44, .46), 4, 1, "tail", .004)
    for e in (-1, 1): s.turned([(.036, 0), (.038, -.09), (.031, -.09), (.028, -.02)], (e * .52, .315, -2.23), "z", "chrome", 18); s.box((.02, .035, 1.75), (e * .848, .185, .03), "plastic", .008)
    handles(s, [(-.05, .825), (-.88, .84)]); mirrors(s, .86, .985, .87)
    cabin(s, [(.08, .43, False), (-.86, .43, True)], .25, 1.44, .78, .92, .37)
    for x in (.34, -.24): s.tube([(x, .985, 1.30), (x - .22, 1.02, 1.25), (x - .56, 1.055, 1.19)], .007, "plastic", 5)
    s.slab([(-1.02, 1.43), (-1.06, 1.475), (-1.12, 1.478), (-1.17, 1.41)], -.018, .018, "paint", .005)
    seam(s, [(-1.60, .70), (-1.60, .83), (-1.74, .83), (-1.74, .70), (-1.60, .70)], both=False)
    seam(s, [(.68, 1.22), (.69, 1.75), (.60, 2.05), (.40, 2.20), (0, 2.245)], down=True); seam(s, [(.64, -1.93), (.66, -2.20)], down=True); seam(s, [(1.72, .22), (1.78, .60)])
    s.patch(lambda u, v: ((-.62 + 1.24 * u, 4, 1.245 + .05 * v - .05 * (2 * u - 1) ** 2 * 1.4), (0, -1, 0)), 14, 2, "plastic", .002, both=False)
    return s, [(e * .775, .322, z) for z in (1.385, -1.315) for e in (1, -1)], wheel(.322, .205, "alloy")
def seam(s, pts, kind="plastic", r=.0026, down=False, both=True):
    """A joint between two sheets: a dark line on the body through these places. (z, y) from the side, or (x, z) from above."""
    path = []
    for (a, b), (c, d) in zip(pts, pts[1:]):
        for i in range(9): path.append((a + (c - a) * i / 8, b + (d - b) * i / 8))
    hit = [s.ray((x, 4, z), (0, -1, 0)) for x, z in path] if down else [s.ray((4, y, z), (-1, 0, 0)) for z, y in path]
    got = [p - n * .0006 for p, n in hit if p]
    for e in ((1, -1) if both else (1,)):
        clean = [Vector((p.x * e, p.y, p.z)) for i, p in enumerate(got) if i == 0 or (p - got[i - 1]).length > .004]
        if len(clean) > 1: s.tube(clean, r, kind, 4)
def pod(s, rows, kind, tint=None, n=16, power=2.4):
    """A soft body along z: rows of (z, y, half width, half height)."""
    old, rings = s.now(), []
    q = lambda v: math.copysign(abs(v) ** (2 / power), v)
    for z, y, w, h in rows: rings.append([s.bm.verts.new((q(math.cos(t)) * w, y + q(math.sin(t)) * h, z)) for t in [math.tau * k / n for k in range(n)]])
    for a, b in zip(rings, rings[1:]): s.strip(a, b, True)
    s.face(rings[0]); s.face(rings[-1]); s.own(old, kind, tint)
def curve(keys, n=12):
    """More rows between a few, on a soft curve."""
    a, b = keys[0][0], keys[-1][0]
    return [(z, *[smooth([(k[0], k[i]) for k in keys], z) for i in range(1, len(keys[0]))]) for z in spread(a, b, n)]
def round_lamp(s, at, axis, r, bowl=True):
    """A lamp with a bright ring, a reflector and a bulb behind ribbed glass."""
    a = Vector(axis).normalized()
    if bowl: s.turned([(.004, -r * 1.05), (r * .45, -r * .95), (r * .82, -r * .62), (r * 1.02, -r * .15), (r * 1.06, 0)], at, a, "plastic", 26)
    s.turned([(r * 1.06, -.004), (r * 1.09, .006), (r * 1.03, .014), (r * .95, .010), (r * .93, .001)], at, a, "chrome", 28)
    s.turned([(r * .94, .003), (r * .72, .014), (r * .42, .021), (.002, .024)], at, a, "lamp", 26, hexa("e6ebee"))
    side = a.cross(Vector((0, 1, 0))).normalized(); up = side.cross(a)
    for i in range(-3, 4):
        x = i * r * .25; h = math.sqrt(max(0, (r * .88) ** 2 - x * x)); pts = [Vector(at) + side * x + up * h * t + a * (.0035 + .021 * (1 - min(1, (x * x + (h * t) ** 2) / (r * r)))) for t in (-1, -.5, 0, .5, 1)]; s.tube(pts, .0022, "lamp", 4, tint=hexa("b9c2c8"))
def shell(s, zs, width, middle, wing, kind="paint", thick=.014, nu=26, start=.26, end=.62):
    """The one-piece plastic body of a quad: a ridge in the middle and wings over the wheels."""
    old, rows = s.now(), []
    for z in zs:
        w, c, f = smooth(width, z), smooth(middle, z), smooth(wing, z); top = []
        for i in range(nu + 1):
            u = -1 + 2 * i / nu; q = max(0, min(1, (abs(u) - start) / (end - start))); q = q * q * (3 - 2 * q); e = max(0, (abs(u) - .86) / .14)
            top.append(Vector((u * w, c + (f - c) * q - .045 * e * e - .012 * math.exp(-((abs(u) - end) / .05) ** 2), z)))
        rows.append([s.bm.verts.new(p) for p in top] + [s.bm.verts.new(p - Vector((0, thick, 0))) for p in top[::-1]])
    for a, b in zip(rows, rows[1:]): s.strip(a, b, True)
    s.face(rows[0]); s.face(rows[-1]); s.own(old, kind)
def moved(s, dx, make):
    """Runs `make` and shifts what it added sideways."""
    old = set(s.bm.verts); make()
    for v in set(s.bm.verts) - old: v.co.x += dx
def guard(s, x, y, z, r, a0, a1, wide, kind="paint", drop=.03, n=16, tint=None):
    """A mudguard over a wheel. Angles go from the front over the top to the back."""
    old, rows = s.now(), []
    for i in range(n + 1):
        a = a0 + (a1 - a0) * i / n; row = []
        for u, d in ((-1, drop), (-.92, .006), (-.5, 0), (0, -.004), (.5, 0), (.92, .006), (1, drop), (.9, .016), (0, .012), (-.9, .016)):
            q = r - d; row.append(s.bm.verts.new((x + u * wide / 2, y + math.sin(a) * q, z + math.cos(a) * q)))
        rows.append(row)
    for a, b in zip(rows, rows[1:]): s.strip(a, b, True)
    s.face(rows[0]); s.face(rows[-1]); s.own(old, kind, tint)

SPORT = {"front": 2.26, "back": -2.26, "axles": (1.27, -1.19), "r": .342, "gap": .028, "doors": (.60, -.52), "cabin": (-1.30, 1.02), "rib": .016, "trim": "plastic",
    "w": [(-2.26, .62), (-2.23, .74), (-2.12, .84), (-1.8, .905), (-1.25, .926), (-.6, .885), (.2, .868), (1.2, .912), (1.65, .895), (1.95, .82), (2.14, .69), (2.23, .54), (2.26, .38)],
    "low": [(-2.26, .36), (-2.2, .24), (-1.9, .165), (-1.3, .125), (1.5, .115), (2.0, .125), (2.2, .14), (2.26, .18)],
    "line": [(-2.26, .70), (-1.9, .72), (-1.2, .70), (-.3, .60), (.8, .575), (1.3, .59), (1.8, .53), (2.26, .42)],
    "belt": [(-2.26, .80), (-2.15, .855), (-1.7, .875), (-1.2, .87), (-.4, .80), (.6, .755), (1.2, .765), (1.6, .72), (1.95, .60), (2.17, .49), (2.26, .43)],
    "deck": [(-2.26, .83), (-2.2, .925), (-2.05, .915), (-1.5, .925), (0, .85), (1.0, .83), (1.4, .765), (1.8, .65), (2.1, .535), (2.23, .475), (2.26, .445)],
    "roof": {"y0": .795, "y1": 1.225, "f0": 1.20, "f1": .16, "b0": -1.85, "b1": -.50, "w0": .772, "w1": .53, "bow": .13, "dome": .03, "bend": .035},
    "posts": [(.86, .06), (-.62, -.46), (-.70, -.50)], "glass": ("s1",), "dark": ("s2",)}

def sport():
    s = saloon(SPORT)
    lights(s, .555, .80, .3, 2.26, -2.26, .080, .10)
    s.patch(lambda u, v: ((-.46 + .92 * u, .185 + .125 * v, 6), (0, 0, -1)), 16, 4, "plastic", .007, hexa("0e0f10"), both=False)
    for y in (.215, .25, .285): s.patch(flat(True, -.44, .44, y - .003, y + .003), 14, 1, "plastic", .012, hexa("303336"), both=False)
    s.patch(lambda u, v: ((.52 + .17 * u, .19 + (.10 + .05 * u) * v, 6), (0, 0, -1)), 6, 4, "plastic", .007, hexa("0e0f10")); s.slab([(2.20, .115), (2.27, .118), (2.27, .128), (1.95, .128), (1.95, .115)], -.50, .50, "plastic", .003)
    p, n = s.ray((0, .415, 8), (0, 0, -1)); s.turned([(.032, 0), (.032, .006), (.003, .009)], p, n, "chrome", 24)
    s.patch(flat(False, -.60, .60, .26, .44), 16, 4, "plastic", .003, hexa("141517"), both=False); plate(s, .60, False, "MZ 911 7"); plate(s, .345, True, "MZ 911 7")
    s.patch(flat(False, -.42, .42, .795, .806), 12, 1, "tail", .007, hexa("d01c1c"), both=False)
    for x in (-.40, -.20, 0, .20, .40): s.slab([(-2.24, .18), (-2.22, .30), (-2.02, .28), (-1.95, .17)], x - .005, x + .005, "plastic", 0)
    for x in (.30, -.30): s.turned([(.052, .05), (.054, -.05), (.046, -.05), (.042, .02)], (x, .355, -2.24), "z", "chrome", 24)
    s.slab([(-2.27, .955), (-2.245, .965), (-2.08, .925), (-2.05, .905), (-2.14, .91), (-2.24, .925)], -.70, .70, "paint", .006)
    s.patch(lambda u, v: ((4, .44 + .20 * v, -.98 + (.22 + .10 * v) * u), (-1, 0, 0)), 6, 5, "plastic", .007, hexa("0e0f10")); [s.patch(lambda u, v, y=y: ((4, y + .006 * v, -.96 + .26 * u), (-1, 0, 0)), 6, 1, "plastic", .006, hexa("303336")) for y in (.50, .56)]
    for i in range(6): s.patch(lambda u, v, i=i: ((-.40 + .80 * u, 5, -1.36 - i * .075 + .038 * v), (0, -1, 0)), 10, 1, "plastic", .003, hexa("141517"), both=False)
    s.patch(flank(-.42, -.24, .665, .680), 4, 1, "plastic", .004); mirrors(s, .82, .90, .74)
    for e in (-1, 1): s.box((.03, .035, 1.55), (e * .855, .135, .02), "plastic", .010)
    seam(s, [(.60, 1.20), (.62, 1.60), (.48, 1.95), (0, 2.06)], down=True); seam(s, [(1.62, .16), (1.66, .50)])
    s.patch(lambda u, v: ((-.58 + 1.16 * u, 4, 1.185 + .05 * v - .10 * (2 * u - 1) ** 2), (0, -1, 0)), 14, 2, "plastic", .002, both=False)
    cabin(s, [(-.12, .28, False)], .15, 1.40, .62, .79, .35, hexa("5e1d1a"))
    return s, [(e * .800, .342, z) for z in (1.27, -1.19) for e in (1, -1)], wheel(.342, .245, "sport", hexa("4a4e52"))
PICKUP = {"front": 2.66, "back": -2.66, "axles": (1.70, -1.385), "r": .365, "gap": .075, "lip": "plastic", "lip_thick": .024, "doors": (1.17, .02, -.38), "cabin": (-.32, 1.32), "trim": "plastic", "rib": .018,
    "w": [(-2.66, .85), (-2.63, .885), (-2.3, .895), (0, .895), (1.7, .900), (2.2, .875), (2.48, .80), (2.61, .70), (2.66, .56)],
    "low": [(-2.66, .58), (-2.5, .48), (-2.0, .42), (1.9, .40), (2.4, .42), (2.6, .46), (2.66, .52)],
    "line": [(-2.66, .93), (0, .93), (1.6, .93), (2.3, .91), (2.66, .86)],
    "belt": [(-2.66, 1.09), (-2.5, 1.115), (0, 1.115), (1.3, 1.110), (2.0, 1.085), (2.4, 1.045), (2.6, .985), (2.66, .90)],
    "deck": [(-2.66, 1.10), (-2.5, 1.13), (0, 1.13), (1.3, 1.20), (1.9, 1.185), (2.35, 1.135), (2.58, 1.04), (2.66, .93)],
    "roof": {"y0": 1.12, "y1": 1.755, "f0": 1.40, "f1": .66, "b0": -.36, "b1": -.26, "w0": .825, "w1": .665, "bow": .09},
    "posts": [(1.15, .56), (.03, .04), (-.04, -.03)], "glass": ("s1", "s3") , "dark": ("s2",)}

def pickup():
    s = saloon(PICKUP)
    # The bed, cut out of the back
    s.k and None
    tub = Shape(); tub.bm.free(); tub.bm, tub.k, tub.c = s.bm, s.k, s.c
    for f in [f for f in s.bm.faces if f.normal.y > .8 and f.calc_center_median().z < -.42 and f.calc_center_median().y > .98 and abs(f.calc_center_median().x) < .80]: s.bm.faces.remove(f)
    grey = hexa("3d4043"); zb, lb = -1.53, 2.22
    s.box((1.60, .03, lb), (0, .68, zb), "steel", 0, tint=grey)
    for i in range(15): s.box((.045, .014, lb - .02), (-.735 + i * .105, .70, zb), "steel", .004, tint=hexa("4a4e52"))
    for e in (-1, 1): s.box((.04, .44, lb), (e * .80, .895, zb), "steel", .01, tint=grey); s.box((.11, .025, lb + .06), (e * .840, 1.125, zb), "plastic", .010); s.box((.22, .24, .74), (e * .69, .81, -1.385), "steel", .05, tint=grey)
    s.box((1.62, .44, .04), (0, .895, -.42), "steel", .01, tint=grey); s.box((1.62, .43, .05), (0, .895, -2.62), "steel", .012, tint=grey); s.box((1.70, .025, .09), (0, 1.125, -2.615), "plastic", .010)
    s.tube([(-.76, 1.12, -.48), (-.70, 1.70, -.43), (-.60, 1.80, -.42), (.60, 1.80, -.42), (.70, 1.70, -.43), (.76, 1.12, -.48)], .024, "plastic", 12)
    for x in (-.42, 0, .42): s.tube([(x, 1.13, -.47), (x, 1.80, -.42)], .009, "plastic", 6)
    face_of(s, .80, 1.01, .50, 5, (.56, .67, .52), plate_back=.80, plate_front=.60, text="MZ 30 77")
    s.patch(lambda u, v: ((.54 + .27 * u, .84 + .02 * u + (.145 - .01 * u) * v, 6), (0, 0, -1)), 9, 6, "lens", .003)
    for x in (.605, .715):
        p, n = s.ray((x, .92, 8), (0, 0, -1)); n = (n + Vector((0, 0, 1.5))).normalized()
        for e in (-1, 1): c, m = Vector((p.x * e, p.y, p.z)), Vector((n.x * e, n.y, n.z)); s.turned([(.050, -.02), (.050, .006), (.044, .009), (.041, .001)], c, m, "chrome", 24); s.turned([(.040, .001), (.032, .013), (.018, .019), (.002, .021)], c, m, "lamp", 20, hexa("e9eef2"))
    s.patch(lambda u, v: ((.55 + .25 * u, .848 + .02 * u + .012 * v, 6), (0, 0, -1)), 9, 1, "lamp", .006); s.patch(flank(2.36, 2.50, .88, .97), 5, 3, "amber", .004, hexa("b5661c"))
    s.patch(flat(False, .745, .845, .72, 1.05), 4, 7, "tail", .006, hexa("5a0c0e")); s.patch(flat(False, .76, .83, .93, 1.03), 3, 3, "tail", .011, hexa("d01c1c")); s.patch(flat(False, .76, .83, .85, .91), 3, 2, "amber", .011, hexa("b5661c")); s.patch(flat(False, .76, .83, .76, .83), 3, 2, "lamp", .011, hexa("d8d8d4"))
    s.box((1.60, .13, .10), (0, .50, 2.62), "plastic", .035); s.box((1.70, .13, .11), (0, .51, -2.67), "chrome", .025); s.box((.5, .02, .09), (0, .58, -2.67), "plastic", .004); s.box((.22, .05, .03), (0, .985, -2.665), "plastic", .012)
    for e in (-1, 1): s.turned([(.040, -.03), (.044, .012), (.03, .018)], (e * .60, .50, 2.665), "z", "lamp", 20); s.tube([(e * .92, .38, 1.02), (e * .95, .375, .9), (e * .95, .375, -.75), (e * .92, .38, -.86)], .028, "plastic", 10)
    handles(s, [(.13, 1.00)]); mirrors(s, .88, 1.21, 1.12, "plastic")
    seam(s, [(.72, 1.38), (.73, 2.10), (.62, 2.42), (0, 2.52)], down=True); seam(s, [(-.41, .45), (-.41, 1.10)])
    cabin(s, [(.22, .66, False)], .50, 1.46, .90, 1.12, .38)
    s.tube([(.70, 1.16, 1.40), (.74, 1.78, 1.28)], [.006, .002], "plastic", 5); s.patch(lambda u, v: ((-.62 + 1.24 * u, 4, 1.375 + .05 * v - .07 * (2 * u - 1) ** 2), (0, -1, 0)), 14, 2, "plastic", .002, both=False)
    for x in (.34, -.24): s.tube([(x, 1.20, 1.43), (x - .22, 1.25, 1.38), (x - .56, 1.30, 1.32)], .007, "plastic", 5)
    return s, [(e * .775, .365, z) for z in (1.70, -1.385) for e in (1, -1)], wheel(.365, .235, "steel", hexa("8a8e92"))

def van():
    s = Shape()
    lv = [(.24, 2.28, -2.36, .86, .08, .05), (.29, 2.38, -2.43, .915, .10, .08), (.42, 2.42, -2.45, .940, .12, .11), (.62, 2.42, -2.45, .945, .13, .12), (.655, 2.405, -2.45, .952, .13, .12), (.86, 2.36, -2.45, .952, .14, .12), (.96, 2.30, -2.45, .950, .15, .12), (1.02, 2.20, -2.45, .948, .15, .12), (1.07, 2.00, -2.45, .945, .14, .12), (1.115, 1.78, -2.45, .942, .12, .12),
          (1.135, 1.74, -2.45, .940, .09, .12), (1.16, 1.72, -2.45, .938, .07, .12), (1.40, 1.46, -2.445, .918, .06, .12), (1.64, 1.20, -2.435, .885, .06, .12), (1.74, 1.09, -2.43, .868, .06, .11), (1.84, .96, -2.41, .840, .08, .10), (1.91, .84, -2.37, .80, .09, .09), (1.945, .74, -2.32, .755, .09, .08)]
    def kind(part, b):
        if b in (11, 12, 13) and part in ("f0", "f1", "f2", "f3", "s1", "r1"): return "glass"
        return "plastic" if b in (0,) else "paint"
    s.tower(lv, [(1.52, 1.02, 1.16, 1.74), (.36, .36, 1.16, 1.74), (-.8, -.8, 1.16, 1.74)], kind, front=(0, .35, .7, .985), rear=(0, .06, .84), floor=True, dome=.045)
    axl = (1.54, -1.46); s.carve([(z, .335, .39, .82, .5) for z in axl]); s.panes(); s.feel()
    for z in axl: s.lip(z, .335, .39, -.12, math.pi + .12, .8, "plastic", .012, 36)
    lights(s, .80, 9.0, .3, 2.42, -9.0, .135, .05)
    s.patch(flat(False, .845, .925, .74, 1.30), 3, 10, "tail", .005, hexa("5a0c0e")); s.patch(flat(False, .855, .915, 1.12, 1.28), 3, 4, "tail", .010, hexa("d01c1c")); s.patch(flat(False, .855, .915, 1.00, 1.09), 3, 3, "amber", .010, hexa("b5661c")); s.patch(flat(False, .855, .915, .90, .97), 3, 2, "lamp", .010, hexa("d8d8d4"))
    face_of(s, .72, .80, .42, 3, (.33, .50, .66), plate_front=.57, plate_back=.70, text="MZ 65 02")
    s.box((1.74, .13, .08), (0, .37, -2.455), "plastic", .03)
    for z in (1.42, .30): seam(s, [(z, .30), (z, 1.13)])
    seam(s, [(.24, .30), (.24, 1.80), (-.92, 1.80), (-.92, .30)]); s.patch(flank(-2.30, .22, 1.20, 1.212), 18, 1, "plastic", .004); seam(s, [(-2.40, .34), (-2.40, 1.80)])
    s.patch(lambda u, v: ((-.0025 + .005 * u, .42 + 1.45 * v, -6), (0, 0, 1)), 1, 10, "plastic", .002, both=False); s.patch(flank(-2.2, 1.1, .50, .56), 24, 2, "plastic", .010)
    for z0, z1 in ((.05, -.78), (-1.05, -2.25)): seam(s, [(z0, 1.27), (z0, 1.70), (z1, 1.70), (z1, 1.27), (z0, 1.27)], r=.004, kind="paint")
    handles(s, [(.46, 1.02), (.10, 1.02)]); s.box((.16, .03, .03), (.12, 1.05, -2.465), "plastic", .01); mirrors(s, .94, 1.27, 1.38, "plastic")
    seam(s, [(.74, 1.80), (.74, 2.10), (.62, 2.28), (0, 2.38)], down=True)
    s.patch(lambda u, v: ((-.70 + 1.40 * u, 4, 1.76 + .06 * v - .10 * (2 * u - 1) ** 2), (0, -1, 0)), 14, 2, "plastic", .002, both=False)
    cabin(s, [(.72, .62, False)], .40, 1.66, 1.36, 1.14, .42); s.box((1.74, 1.4, .03), (0, 1.12, .26), "steel", 0, tint=hexa("8a8d8f"))
    for x in (.38, -.26): s.tube([(x, 1.15, 1.84), (x - .22, 1.20, 1.78), (x - .56, 1.25, 1.71)], .008, "plastic", 5)
    return s, [(e * .83, .335, z) for z in axl for e in (1, -1)], wheel(.335, .215, "steel", hexa("a7abae"))

# The front door of the bus, on the side of the kerb: (y0, y1, z0, z1, the plane it lies in, where the step ends, the step, the floor).
# scripts/world/aisle.gd has the same places for the feet.
GATE = (.37, 2.37, 3.50, 4.28, -1.135, -.80, .37, .645)
def leaf(front):
    """One of its two leaves: a frame with two panes and a rail inside to hold on to. Turns inwards about its outer edge."""
    s = Shape(); y0, y1, z0, z1, x = GATE[:5]; mid = (z0 + z1) / 2; a, b = (mid + .003, z1 - .006) if front else (z0 + .006, mid - .003)
    c, w = (a + b) / 2, b - a
    for z in (a + .024, b - .024): s.box((.036, y1 - y0 - .012, .048), (x, (y0 + y1) / 2, z), "plastic", .006)
    for y, h in ((y0 + .056, .10), (1.06, .07), (y1 - .046, .08)): s.box((.034, h, w - .06), (x, y, c), "plastic", .005)
    for lo, hi in ((y0 + .10, 1.03), (1.09, y1 - .08)): s.box((.008, hi - lo + .01, w - .08), (x, (lo + hi) / 2, c), "glass", 0)
    s.box((.006, .10, w - .10), (x - .008, .75, c), "plastic", 0, tint=hexa("e9e2cf"))  # The stripe of the body goes on.
    e = -1 if front else 1; q = c - e * .03  # The rubber along the edge where the leaves meet, and the rail on the inside.
    s.box((.030, y1 - y0 - .02, .010), (x, (y0 + y1) / 2, a - .001 if front else b + .001), "rubber", .003)
    s.tube([(x + .02, .92, q), (x + .060, .95, q), (x + .066, 1.02, q), (x + .066, 1.62, q), (x + .060, 1.69, q), (x + .02, 1.72, q)], .013, "amber", 8)
    return s
def gate(s):
    """The step behind it, its riser and its sides, up to the floor."""
    y0, y1, z0, z1, x, end, step, floor = GATE; grey = hexa("3c3e40")
    s.box((end + 1.10, .05, z1 - z0 + .02), ((end - 1.10) / 2, step - .025, (z0 + z1) / 2), "cloth", 0, tint=grey)
    s.box((.03, floor - step + .04, z1 - z0 + .04), (end + .015, (step + floor) / 2 - .02, (z0 + z1) / 2), "steel", 0, tint=grey)
    for z in (z0 - .015, z1 + .015): s.box((end + 1.10, floor - step + .05, .03), ((end - 1.10) / 2, (step + floor) / 2, z), "plastic", 0)
    for a, y in ((end + .02, floor), (-1.085, step)): s.box((.035, .008, z1 - z0 - .02), (a, y + .001, (z0 + z1) / 2), "amber", 0)

def bus(leaves=True):
    s = Shape(); W = 1.15
    lv = [(.32, 4.40, -4.48, 1.08, .14, .06), (.38, 4.50, -4.56, 1.14, .16, .08), (.95, 4.54, -4.60, W, .18, .09), (1.20, 4.54, -4.60, W, .18, .09), (1.28, 4.53, -4.60, W, .18, .09), (1.85, 4.48, -4.58, 1.145, .18, .09),
          (2.38, 4.42, -4.55, 1.135, .18, .09), (2.46, 4.40, -4.54, 1.13, .18, .09), (2.72, 4.34, -4.50, 1.11, .20, .09), (2.84, 4.24, -4.42, 1.05, .20, .08), (2.90, 4.10, -4.32, .94, .20, .07)]
    n = 6; gap = 8.3 / n; side = []
    for i in range(n + 1):
        z = 4.02 - i * gap; side += [(z + .035, z + .035, 1, 2), (z - .035, z - .035, 1, 2)]
    side = side[1:-1]
    def kind(part, b):
        if b in (4, 5) and (part[0] == "f" or part == "fc"): return "glass"
        if b in (4, 5) and part[0] == "s": return "glass" if int(part[1:]) % 2 == 1 else "plastic"
        if b in (5,) and part in ("r0", "r1"): return "glass"
        if b == 3 or (b == 6 and part[0] in "fs"): return "plastic"
        return "plastic" if b == 0 else "paint"
    s.tower(lv, side, kind, front=(0, .5, 1), rear=(0, .8), floor=True, dome=.03)
    g = GATE; s.carve([(z, .46, .56, 1.0, .5) for z in (2.9, -2.9)], [((.30, g[1] - g[0], g[3] - g[2]), (-1.20, (g[0] + g[1]) / 2, (g[2] + g[3]) / 2))])
    bmesh.ops.delete(s.bm, geom=[f for f in s.bm.faces if all(abs(v.co.x + 1.05) < 1e-3 for v in f.verts)], context="FACES")
    s.panes(.014, .008); s.feel()
    for z in (2.9, -2.9): s.lip(z, .46, .56, -.1, math.pi + .1, 1.0, "plastic", .02)
    # Lamps, bumpers and the sign above the windscreen
    for x0, x1, k, l in ((.70, 1.0, "lens", .006), (.73, .84, "lamp", .014), (.86, .97, "lamp", .014)): s.patch(flat(True, x0, x1, .72 if k == "lens" else .75, .90 if k == "lens" else .87), 5, 4, k, l)
    s.patch(flank(4.31, 4.42, .74, .88), 3, 3, "amber", .008)
    s.patch(flat(True, -.80, .80, 2.50, 2.68), 12, 2, "lens", .008, both=False)
    for i in range(9): x = -.52 + i * .13; s.patch(flat(True, x - .045, x + .045, 2.555, 2.63), 1, 1, "amber", .013, both=False)
    s.patch(flat(True, -.98, .98, .42, .60), 14, 2, "plastic", .014, both=False); s.patch(flat(False, -1.0, 1.0, .42, .62), 14, 2, "plastic", .014, both=False)
    for y, k in ((1.02, "tail"), (.86, "tail"), (.70, "amber")): s.patch(flat(False, .86, 1.0, y - .065, y + .065), 4, 4, k, .012)
    for y in [.70 + i * .06 for i in range(7)]: s.patch(flat(False, -.66, .66, y - .012, y + .012), 10, 1, "plastic", .006, both=False)
    plate(s, .68, True, "MZ 12 90", .02); plate(s, .54, False, "MZ 12 90", .02)
    # Doors on the side of the kerb: the front one opens, the one in the middle is drawn on
    for z in (-.35,):
        for half in (-1, 1):
            q = lambda u, v, z=z, h=half: ((-4, .42 + 1.98 * v, z + h * (.015 + .50 * u)), (1, 0, 0)); s.patch(q, 5, 8, "plastic", .010, both=False)
            q = lambda u, v, z=z, h=half: ((-4, .56 + 1.74 * v, z + h * (.065 + .40 * u)), (1, 0, 0)); s.patch(q, 5, 8, "lens", .016, both=False)
            s.tube([(-1.185, 1.0, z + half * .09), (-1.185, 1.5, z + half * .09)], .012, "amber", 6)
    s.patch(lambda u, v: ((4, .70 + .10 * v, -4.3 + (g[2] + 4.28) * u), (-1, 0, 0)), 40, 1, "plastic", .006, hexa("e9e2cf"))
    for z in (1.6, .2, -1.2, -4.0): seam(s, [(z, .42), (z, .94)])
    s.box((1.5, .20, 2.2), (0, 2.98, -1.8), "plastic", .06, tint=hexa("d6d6d0")); s.box((1.3, .12, 1.2), (0, 2.96, 1.6), "plastic", .05, tint=hexa("d6d6d0"))
    for i in range(6): s.box((1.2, .012, .05), (0, 3.085, -2.5 + i * .28), "plastic", 0)
    # Inside: floor, seats, poles, wheel
    for size, at in (((2.18, .05, g[2] + 4.4), (0, .62, (g[2] - 4.4) / 2)), ((1.09 - g[5], .05, g[3] - g[2]), ((1.09 + g[5]) / 2, .62, (g[2] + g[3]) / 2)), ((2.0, .05, .10), (0, .62, g[3] + .05))): s.box(size, at, "cloth", 0, tint=hexa("4a4c4e"))
    gate(s)
    blue = hexa("2f5f8c")
    for i in range(9):
        z = 2.5 - i * .78
        for x in (.89, .50, -.89, -.50):  # An aisle of 62 cm between them; the free seat of world/passenger.gd is the one at the front by the door.
            if x < 0 and (abs(z + .35) < .75): continue
            s.box((.375, .07, .40), (x, 1.04, z), "cloth", .02, tint=blue, cuts=1); s.box((.375, .56, .06), (x, 1.34, z - .22), "cloth", .02, Matrix.Rotation(-.12, 4, "X"), blue, 1); s.box((.05, .40, .05), (x, .82, z), "steel", 0)
    for z in (2.26, .70, -.86, -2.42): [s.tube([(x, .64, z), (x, 2.6, z)], .017, "amber", 6) for x in (.29, -.29)]  # At the backs of the seats.
    for x in (.42, -.42): s.tube([(x, 2.35, 3.2), (x, 2.35, -4.0)], .016, "amber", 6)
    s.seat(.62, 3.65, 1.05); s.box((.34, .36, .34), (.62, .81, 3.63), "steel", .02, tint=hexa("2a2b2d")); s.box((.62, .45, .42), (.71, 1.02, 4.18), "plastic", .08, tint=hexa("2a2b2d")); s.helm(.62, 1.34, 3.98, .24, .9)
    for e in (-1, 1):
        s.tube([(e * .98, 2.60, 4.34), (e * 1.18, 2.55, 4.62), (e * 1.22, 2.36, 4.68)], .02, "plastic", 8); s.box((.20, .36, .07), (e * 1.22, 2.14, 4.68), "plastic", .03); s.box((.16, .30, .008), (e * 1.22, 2.14, 4.643), "chrome", .002, tint=hexa("dfe6ea"))
    for x in (.45, -.35): s.tube([(x, 1.24, 4.66), (x - .10, 1.40, 4.65), (x - .35, 1.85, 4.60)], .011, "plastic", 5)
    if leaves: bmesh_join(s, leaf(True)); bmesh_join(s, leaf(False))
    return s, [(e * 1.00, .46, z) for z in (2.9, -2.9) for e in (1, -1)], wheel(.46, .28, "steel", hexa("b9bcbe"))

def bmesh_join(s, other):
    """Puts the faces of another shape into this one."""
    to = {v: s.bm.verts.new(v.co) for v in other.bm.verts}
    for f in other.bm.faces: n = s.bm.faces.new([to[v] for v in f.verts]); n[s.k] = f[other.k]; n[s.c] = f[other.c]; n.smooth = f.smooth
LEAVES = {"bus": {"door_kf": (leaf, True, (GATE[4], 0, GATE[3])), "door_kr": (leaf, False, (GATE[4], 0, GATE[2]))}}  # Parts that are made by themselves, and where their hinge is.

def truck():
    s = Shape()
    lv = [(.52, 3.14, 1.62, .96, .08, .04), (.58, 3.20, 1.56, 1.02, .10, .07), (.90, 3.22, 1.55, 1.04, .12, .08), (1.32, 3.17, 1.55, 1.04, .12, .08), (1.42, 3.14, 1.55, 1.035, .12, .08), (1.48, 3.12, 1.55, 1.03, .11, .08), (1.85, 2.98, 1.55, 1.00, .11, .08),
          (2.24, 2.83, 1.56, .965, .11, .08), (2.30, 2.80, 1.56, .955, .12, .08), (2.44, 2.70, 1.60, .90, .12, .07), (2.50, 2.60, 1.64, .83, .12, .06)]
    def kind(part, b):
        if b in (5, 6) and part in ("f0", "f1", "f2", "s1"): return "glass"
        if b == 0 or (b in (2,) and False): return "plastic"
        return "paint"
    s.tower(lv, [(2.86, 2.66, 1.4, 2.3), (1.92, 1.92, 1.4, 2.3)], kind, front=(0, .5, .97), rear=(0, 1), floor=True, dome=.04)
    s.carve([(2.1, .46, .56, .92, .5)]); s.panes(); s.feel(); s.lip(2.1, .46, .56, 0, math.pi, .9, "plastic", .03)
    s.patch(flat(True, -.70, .70, .86, 1.20), 12, 4, "plastic", .006, both=False)
    for i in range(5): y = .91 + i * .06; s.patch(flat(True, -.66, .66, y - .010, y + .010), 12, 1, "chrome", .016, both=False)
    s.patch(flat(True, .735, 1.0, .83, 1.07), 7, 5, "lens", .008); s.patch(flat(True, .955, .995, .86, 1.04), 2, 4, "amber", .016)
    for e in (-1, 1):
        for x in (.795, .895): p, n = s.ray((x * e, .95, 8), (0, 0, -1)); round_lamp(s, p + Vector((0, 0, .008)), (n.x * .4, 0, 1), .043, False)
    s.box((2.06, .26, .14), (0, .60, 3.24), "plastic", .04); s.feel(); plate(s, .60, True, "MZ 77 05"); [round_lamp(s, Vector((e * .74, .60, 3.31)), (0, 0, 1), .05, False) for e in (-1, 1)]
    seam(s, [(2.74, .74), (2.74, 1.40), (2.62, 2.32), (1.88, 2.32), (1.88, .74)]); handles(s, [(2.02, 1.28)])
    for e in (-1, 1):
        s.tube([(e * .98, 2.20, 2.88), (e * 1.18, 2.18, 2.92), (e * 1.20, 1.62, 2.94), (e * 1.0, 1.60, 2.95)], .014, "plastic", 6); s.box((.17, .36, .06), (e * 1.20, 1.90, 2.93), "plastic", .02); s.box((.14, .31, .008), (e * 1.20, 1.90, 2.897), "chrome", .002, tint=hexa("dfe6ea"))
        s.box((.26, .05, .42), (e * .94, .44, 2.72), "steel", .01)
    cabin(s, [(2.02, .98, False)], .74, 1.86, 2.62, 1.40, .42)
    for x in (.40, -.30): s.tube([(x, 1.44, 3.21), (x - .20, 1.52, 3.18), (x - .50, 1.60, 3.14)], .010, "plastic", 5)
    # Frame, box, tank and lamps behind
    for e in (-1, 1): s.box((.09, .20, 6.0), (e * .40, .66, -.15), "steel", .01, tint=hexa("2b2d30"))
    white = hexa("dfddd4"); s.box((2.16, 2.12, 4.56), (0, 1.88, -.95), "plastic", .03, tint=white)
    for e in (-1, 1):
        for i in range(8): s.box((.014, 1.92, .035), (e * 1.084, 1.88, 1.05 - i * .57), "plastic", .004, tint=hexa("cfccc2"))
        for y in (.86, 2.90): s.box((.035, .07, 4.58), (e * 1.075, y, -.95), "steel", .01, tint=hexa("a9adb0"))
        for z in (1.32, -3.22): s.box((.06, 2.12, .06), (e * 1.06, 1.88, z), "steel", .012, tint=hexa("a9adb0"))
        s.box((.03, .30, 2.2), (e * 1.02, .56, -.15), "steel", .01); guard(s, e * .90, .46, -2.1, .58, .25, math.pi - .25, .40, "plastic")
        s.box((.18, .10, .05), (e * .82, .70, -3.26), "tail", .012); s.box((.08, .10, .052), (e * .66, .70, -3.26), "amber", .012); s.tube([(e * .30, .95, -3.26), (e * .30, 2.80, -3.26)], .018, "steel", 8); s.box((.03, .05, .16), (e * .30, 1.55, -3.30), "steel", .008)
    s.box((.012, 2.0, .012), (0, 1.88, -3.235), "plastic", 0); s.box((2.10, .12, .10), (0, .54, -3.24), "steel", .02); s.feel(); plate(s, .54, False, "MZ 77 05")
    s.turned([(.02, -.42), (.24, -.42), (.27, -.38), (.27, .38), (.24, .42), (.02, .42)], (.74, .62, .85), "z", "chrome", 24); s.tube([(-.72, .55, 1.4), (-.72, .55, .2), (-.90, .50, .1)], .05, "steel", 10)
    s.slab([(2.42, 2.50), (2.36, 2.56), (1.72, 2.95), (1.60, 2.95), (1.60, 2.50)], -.80, .80, "paint", .03)
    for x in (-.62, -.31, 0, .31, .62): s.blob((x, 2.545, 2.52), (.05, .022, .04), "amber", seg=10)
    more = [(e * .92, .46, z) for z in (2.1, -2.1) for e in (1, -1)]
    return s, more, wheel(.46, .27, "steel", hexa("c4c6c7"))

def tuktuk():
    s = Shape()
    wide = [(-1.36, .50), (-1.33, .565), (-1.25, .605), (-1.0, .635), (.0, .640), (.42, .625), (.72, .560), (.98, .455), (1.14, .375), (1.23, .300), (1.265, .215)]
    low = [(-1.36, .40), (-1.25, .32), (-1.0, .29), (.7, .29), (1.0, .34), (1.2, .43), (1.265, .50)]; top = [(-1.36, .90), (-1.28, .945), (.6, .945), (.95, .965), (1.08, .945), (1.19, .885), (1.24, .815), (1.265, .76)]
    def section(z):
        w, a, b = smooth(wide, z), smooth(low, z), smooth(top, z); h = b - a; return [(0, a), (w * .82, a), (w * .95, a + .02), (w * .985, a + .06), (w * .985, a + h * .20), (w * 1.0, a + h * .24), (w, a + h * .52), (w * .985, a + h * .56), (w * .97, b - .09), (w * .945, b - .035), (w * .89, b - .008), (w * .80, b), (w * .10, b + .004), (0, b + .012)]
    s.loft(stations(-1.36, 1.265, 40, [-1.352, -1.33, -1.30, 1.255, 1.24, 1.22, 1.19], ()), section, None)
    s.carve([(-.80, .25, .29, .60, .34)], [((1.5, .60, .92), (0, .72, .12)), ((1.10, .50, .62), (0, .92, -.60)), ((.24, .56, .56), (0, .16, 1.02))]); s.feel()
    s.lip(-.80, .25, .29, 0, math.pi, .5, "plastic", .012); s.patch(flank(-1.25, -.40, .60, .622), 12, 1, "plastic", .006); s.patch(lambda u, v: ((-.0125 + .025 * u, .56 + .34 * v, 5), (0, 0, -1)), 1, 8, "chrome", .006, both=False)
    red = hexa("7c2f3d"); black = hexa("26282b")
    s.box((1.10, .13, .46), (0, .74, -.62), "cloth", .05, tint=red, cuts=3); s.box((1.10, .52, .11), (0, 1.05, -.93), "cloth", .05, Matrix.Rotation(-.16, 4, "X"), red, 3); s.seat(0, .20, .60, .52, red, False)
    s.box((1.14, .03, 1.0), (0, .435, .14), "rubber", .005)
    # The canopy with its bows, and the windscreen
    s.tower([(1.70, .84, -1.36, .655, .12, .03), (1.73, .85, -1.37, .665, .12, .03), (1.80, .78, -1.33, .64, .14, .03), (1.86, .66, -1.24, .56, .16, .02)], [(0, 0, 0, 1)], lambda p, b: "cloth", dome=.05)
    for f in s.bm.faces:
        if f[s.k] == KINDS.index("cloth") and f.calc_center_median().y > 1.69: f[s.c] = black
    for e in (-1, 1):
        s.tube([(e * .47, .93, .92), (e * .53, 1.35, .80), (e * .585, 1.74, .70)], .020, "plastic", 10); s.tube([(e * .60, .94, -1.27), (e * .61, 1.74, -1.25)], .020, "plastic", 8); s.tube([(e * .62, .93, -.38), (e * .62, 1.74, -.34)], .016, "plastic", 8)
        s.tube([(e * .625, 1.15, -.38), (e * .625, 1.12, -1.25)], .013, "chrome", 6)
        s.tube([(e * .515, 1.25, .83), (e * .60, 1.27, .84), (e * .76, 1.30, .84)], .010, "plastic", 6); s.blob((e * .80, 1.32, .83), (.065, .055, .025), "plastic", seg=12); s.blob((e * .80, 1.32, .812), (.052, .043, .012), "chrome", hexa("dfe6ea"), 12)
        p, n = s.ray((e * .235, .76, 5), (0, 0, -1)); round_lamp(s, p + Vector((0, 0, .02)), (n.x * .5, 0, 1), .068); p, n = s.ray((e * 3, .62, 1.13), (-e, 0, 0)); s.blob(p, (.018, .026, .036), "amber", seg=12)
        s.box((.09, .13, .03), (e * .50, .72, -1.355), "tail", .012); s.box((.09, .05, .032), (e * .50, .61, -1.355), "amber", .010)
    old = s.now(); q = [s.bm.verts.new(p) for p in ((-.46, .96, .905), (.46, .96, .905), (.57, 1.70, .715), (-.57, 1.70, .715))]; s.face(q); s.own(old, "glass")
    s.tube([(-.48, .95, .91), (.48, .95, .91)], .016, "plastic", 8); s.tube([(-.59, 1.71, .712), (.59, 1.71, .712)], .016, "plastic", 8); s.tube([(.10, 1.0, .915), (-.25, 1.35, .825)], .007, "plastic", 5)
    old = s.now(); q = [s.bm.verts.new(p) for p in ((-.605, 1.27, -1.262), (.605, 1.27, -1.262), (.612, 1.735, -1.250), (-.612, 1.735, -1.250))]; s.face(q); s.own(old, "glass"); s.box((1.2, .36, .02), (0, 1.10, -1.27), "cloth", 0, tint=black)
    s.tube([(-.60, 1.275, -1.264), (.60, 1.275, -1.264)], .014, "plastic", 8); s.tube([(-.605, 1.73, -1.250), (.605, 1.73, -1.250)], .014, "plastic", 8)  # The rear window sits in a frame between the posts.
    guard(s, 0, .25, 1.02, .285, .15, math.pi - .75, .15, "plastic", .02); s.tube([(0, .30, 1.02), (0, .70, .86), (0, 1.02, .62)], .024, "plastic", 8)
    s.tube([(-.32, 1.03, .50), (-.12, 1.05, .62), (.12, 1.05, .62), (.32, 1.03, .50)], .014, "plastic", 8); [s.tube([(e * .20, 1.045, .575), (e * .33, 1.03, .495)], .021, "rubber", 10) for e in (-1, 1)]
    s.turned([(.02, -.02), (.055, -.015), (.055, .015), (.02, .02)], (0, 1.09, .60), (0, .8, -.6), "lens", 18)
    for i in range(6): s.box((.62, .018, .02), (0, .42 + i * .05, -1.352), "plastic", .005)
    s.feel(); plate(s, .82, False, "MZ 3 44"); s.box((1.16, .07, .06), (0, .34, 1.20), "plastic", .02) if False else None
    return s, [(0, .25, 1.02), (.56, .25, -.80), (-.56, .25, -.80)], wheel(.25, .12, "steel", hexa("b9bcbe"))

def bike_wheel(r, thick, spokes=0, metal="b9bdc0", disc=True):
    s = Shape(); q = r - thick * 1.25
    s.turned([(q + (r - q) * (.5 - .5 * math.cos(a)), math.sin(a) * thick) for a in [math.tau * i / 14 for i in range(14)]], (0, 0, 0), "x", "rubber", 44, closed=True)
    s.turned([(q + .008, thick * .72), (q - .014, thick * .60), (q - .020, 0), (q - .014, -thick * .60), (q + .008, -thick * .72)], (0, 0, 0), "x", "chrome", 44, hexa(metal), True)
    if thick > .03:
        for i in range(48): a = math.tau * i / 48; s.box((thick * 1.1, .006, .014), (0, math.cos(a) * (r + .001), math.sin(a) * (r + .001)), "rubber", 0, Matrix.Rotation(a, 4, "X") @ Matrix.Rotation(.4 if i % 2 else -.4, 4, "Y"))
    hub = min(.045, r * .13); s.turned([(hub * .5, -thick * 1.2), (hub, -thick), (hub * .7, -thick * .6), (hub * .7, thick * .6), (hub, thick), (hub * .5, thick * 1.2)], (0, 0, 0), "x", "chrome", 16, hexa(metal))
    if spokes:
        for i in range(spokes):
            a = math.tau * i / spokes; e = 1 if i % 2 else -1; b = a + .35 * (1 if i % 4 < 2 else -1)
            s.tube([(e * thick * .9, math.cos(b) * hub * .9, math.sin(b) * hub * .9), (0, math.cos(a) * (q - .012), math.sin(a) * (q - .012))], .0022 if thick < .03 else .0035, "chrome", 4, tint=hexa(metal))
    else:
        for i in range(5): a = math.tau * i / 5; s.tube([(0, math.cos(a) * hub * .8, math.sin(a) * hub * .8), (0, math.cos(a + .12) * (q - .015), math.sin(a + .12) * (q - .015))], [.026, .016], "chrome", 8, tint=hexa(metal))
    if disc: s.turned([(r * .28, thick * 1.35), (r * .52, thick * 1.35), (r * .52, thick * 1.35 + .004), (r * .28, thick * 1.35 + .004)], (0, 0, 0), "x", "steel", 32, closed=True)
    return s
def bars(s, z, y, half, rise=.03, back=.06, lever=True):
    s.tube([(-half, y, z), (-half * .55, y + rise * .4, z + back * .5), (-.05, y - rise, z + back), (.05, y - rise, z + back), (half * .55, y + rise * .4, z + back * .5), (half, y, z)], .012, "chrome", 8)
    for e in (-1, 1):
        s.tube([(e * (half - .12), y + .003, z + .008), (e * (half + .01), y, z)], .018, "rubber", 10)
        if lever: s.tube([(e * (half - .14), y + .004, z + .03), (e * (half - .08), y - .004, z + .055), (e * half, y - .012, z + .05)], .005, "chrome", 5)
def looking(s, x, y, z):
    for e in (-1, 1): s.tube([(e * x, y, z), (e * (x + .05), y + .12, z + .02), (e * (x + .09), y + .15, z)], .006, "plastic", 6); s.blob((e * (x + .13), y + .17, z), (.062, .042, .022), "plastic", seg=14); s.blob((e * (x + .13), y + .17, z - .014), (.052, .034, .012), "chrome", hexa("dfe6ea"), 12)

def motorbike():
    s = Shape(); s.steer = q = Shape(); steel = hexa("8d9296"); dark = hexa("232528")
    pod(s, curve([(-.14, .72, .07, .05), (-.06, .755, .115, .085), (.12, .80, .155, .115), (.30, .80, .15, .12), (.42, .77, .09, .085), (.46, .75, .04, .04)], 14), "paint", n=20)
    s.turned([(.035, 0), (.035, .012), (.02, .02)], (0, .905, .20), "y", "chrome", 16); s.patch if False else None
    pod(s, curve([(-.92, .80, .06, .025), (-.80, .80, .11, .045), (-.45, .765, .13, .05), (-.16, .74, .10, .045), (-.08, .73, .07, .03)], 14), "cloth", dark, 16, 3)
    pod(s, curve([(-1.0, .80, .03, .02), (-.92, .76, .085, .045), (-.6, .70, .125, .07), (-.25, .65, .12, .08), (-.12, .62, .08, .05)], 12), "paint", n=16)
    for e in (-1, 1):
        s.tube([(e * .05, .70, .42), (e * .13, .58, .20), (e * .15, .36, .10), (e * .13, .26, -.10), (e * .12, .34, -.28)], .020, "plastic", 8); s.tube([(e * .10, .66, .0), (e * .12, .52, -.22), (e * .12, .34, -.28)], .018, "plastic", 8); s.tube([(e * .10, .68, -.15), (e * .10, .73, -.60)], .014, "plastic", 8)
        s.tube([(e * .115, .34, -.28), (e * .115, .31, -.68)], [.028, .020], "plastic", 8, tint=steel)
        s.tube([(e * .13, .42, -.52), (e * .115, .70, -.42)], .016, "chrome", 8); s.tube([(e * (.13 - .015 * i / 9) + math.cos(i * 2.1) * .026, .45 + i * .022, -.51 + i * .008 + math.sin(i * 2.1) * .026) for i in range(12)], .006, "paint", 5)
        q.tube([(e * .085, .31, .70), (e * .085, .62, .56)], .024, "chrome", 10, tint=steel); q.tube([(e * .085, .60, .57), (e * .085, .97, .405)], .018, "chrome", 10)
        s.tube([(e * .12, .30, -.10), (e * .24, .30, -.10)], .013, "rubber", 8); s.tube([(e * .12, .40, -.40), (e * .22, .42, -.42)], .011, "rubber", 8)
        q.tube([(e * .085, .80, .50), (e * .17, .80, .50)], .006, "plastic", 5); q.blob((e * .19, .80, .50), (.03, .022, .026), "amber", seg=10); s.tube([(e * .06, .74, -.92), (e * .14, .74, -.94)], .006, "plastic", 5); s.blob((e * .155, .74, -.94), (.026, .02, .024), "amber", seg=10)
        q.box((.03, .06, .05), (e * .085, .40, .63), "steel", .01)
    # Engine with cooling fins, exhaust and chain
    s.box((.24, .20, .30), (0, .34, -.02), "steel", .04, tint=steel); s.turned([(.02, -.15), (.085, -.145), (.095, -.12), (.095, .12), (.085, .145), (.02, .15)], (0, .34, -.06), "x", "steel", 22, steel)
    for i in range(8): s.box((.20 - .006 * abs(i - 3), .012, .19), (0, .455 + i * .024, .07 + i * .008), "steel", .003, Matrix.Rotation(-.25, 4, "X"), steel, 1)
    s.tube([(.06, .56, .20), (.09, .46, .30), (.10, .28, .27), (.13, .22, .05), (.15, .24, -.30)], .020, "chrome", 10); s.tube([(.155, .24, -.28), (.165, .30, -.55), (.175, .35, -.88)], [.030, .045, .040], "chrome", 14); s.tube([(.175, .35, -.87), (.176, .352, -.90)], .022, "plastic", 10)
    for y0, y1 in ((.385, .335), (.255, .285)): s.tube([(-.075, y0 - .02, -.14), (-.075, y1, -.68)], .008, "steel", 5)
    s.box((.05, .10, .18), (-.12, .55, -.12), "plastic", .02); s.stand = Shape(); s.stand.tube([(.02, .30, -.12), (.075, .13, -.10), (.15, .015, -.07)], .010, "steel", 8); s.stand.box((.05, .012, .035), (.155, .010, -.068), "steel", .004)
    s.tube([(0, .60, .535), (0, .92, .415)], .030, "plastic", 12)  # The head of the frame, in which the fork turns.
    guard(q, 0, .31, .70, .338, .62, math.pi - .35, .115, "paint", .022); guard(s, 0, .31, -.68, .365, .7, math.pi - .15, .17, "plastic")
    round_lamp(q, Vector((0, .86, .60)), (0, -.04, 1), .088)
    for e in (-1, 1): s.slab([(-.36, .50), (-.33, .655), (-.10, .64), (-.06, .56), (-.16, .46)], min(e * .105, e * .125), max(e * .105, e * .125), "paint", .008); s.tube([(e * .122, .845, -.05), (e * .163, .83, .12), (e * .155, .825, .30), (e * .085, .80, .43)], .0045, "chrome", 5)
    for x in (-.05, .05): q.turned([(.02, -.03), (.042, -.02), (.042, .012)], (x, .97, .47), (0, .8, -.6), "chrome", 16); q.turned([(.036, .012), (.036, .016)], (x, .97, .47), (0, .8, -.6), "lens", 16)
    s.box((.12, .05, .04), (0, .745, -.99), "tail", .015); s.box((.20, .13, .008), (0, .56, -1.02), "plastic", .003, tint=hexa("e9e7dd")); words(s, "MZ 21", 0, .56, -1.026, .062, False); s.tube([(0, .70, -.97), (0, .54, -1.0)], .012, "plastic", 6)
    bars(q, .36, 1.02, .34); q.box((.20, .03, .05), (0, .965, .41), "steel", .01, tint=steel); q.box((.20, .03, .06), (0, .66, .54), "steel", .01, tint=steel); looking(q, .20, 1.03, .40)
    return s, [(0, .31, .70), (0, .31, -.68)], bike_wheel(.31, .052, 0, "3c4044")

def scooter():
    s = Shape(); s.steer = q = Shape(); dark = hexa("232528"); seat = hexa("5a3a28")
    pod(s, curve([(-.96, .665, .05, .035), (-.90, .65, .10, .075), (-.76, .615, .135, .125), (-.55, .57, .150, .165), (-.36, .53, .150, .19), (-.24, .49, .140, .185), (-.19, .47, .130, .165)], 18), "paint", n=24, power=3)
    for e in (-1, 1):
        moved(s, e * .125, lambda: pod(s, curve([(-.90, .52, .015, .02), (-.82, .515, .055, .075), (-.64, .50, .082, .125), (-.44, .485, .078, .125), (-.30, .47, .050, .085), (-.24, .465, .015, .03)], 16), "paint", n=18, power=2.6))
        s.tube([(e * .197, .535, -.76), (e * .213, .525, -.60), (e * .211, .515, -.42), (e * .187, .505, -.32)], .0045, "chrome", 5)
        for i in range(5): s.box((.012, .008, .10), (e * .207, .44 + i * .016, -.52), "plastic", 0)
    pod(s, curve([(-.80, .735, .09, .035), (-.70, .745, .135, .05), (-.40, .745, .14, .05), (-.15, .73, .11, .045), (-.08, .72, .06, .03)], 14), "cloth", seat, 16, 3)
    s.box((.34, .05, .56), (0, .285, .08), "paint", .02); s.box((.30, .012, .50), (0, .316, .08), "rubber", .004)
    for i in range(6): s.box((.28, .008, .02), (0, .325, -.12 + i * .08), "rubber", .003)
    # The shield in front of the legs, bent round
    old, rows = s.now(), []
    for k in range(13):
        t = k / 12; y = .27 + .66 * t; z = .36 + .16 * smooth([(0, 0), (.25, .75), (.6, 1), (1, .55)], t); w = smooth([(0, .16), (.2, .225), (.62, .235), (.85, .185), (.95, .125), (1, .06)], t)
        rows.append([s.bm.verts.new((u * w, y, z - .075 * u * u)) for u in [-1 + i / 5 for i in range(11)]] + [s.bm.verts.new((u * w * .96, y, z - .075 * u * u - .02)) for u in [1 - i / 5 for i in range(11)]])
    for a, b in zip(rows, rows[1:]): s.strip(a, b, True)
    s.face(rows[0]); s.face(rows[-1]); s.own(old, "paint"); [s.tube([row[k].co.copy() for row in rows], .006, "chrome", 6) for k in (0, 10)]
    pod(q, curve([(.30, 1.0, .05, .03), (.36, 1.0, .10, .055), (.44, .98, .095, .065), (.50, .96, .05, .04)], 10), "paint", n=16)
    round_lamp(q, Vector((0, .985, .512)), (0, -.05, 1), .058)
    q.turned([(.02, 0), (.045, .004), (.045, .012)], (0, 1.055, .37), (0, .9, -.4), "lens", 16)
    q.tube([(0, .24, .62), (.055, .28, .62), (.055, .46, .56), (0, .52, .52), (0, .95, .41)], .020, "chrome", 8); pod(q, curve([(.33, .36, .03, .03), (.40, .405, .070, .070), (.52, .445, .086, .095), (.66, .44, .086, .095), (.80, .385, .074, .080), (.89, .32, .030, .035)], 14), "paint", n=18)
    bars(q, .36, 1.02, .32, .01, .03); looking(q, .18, 1.04, .38)
    s.tube([(0, .24, -.62), (.10, .26, -.50), (.10, .32, -.20)], .03, "steel", 8); s.turned([(.02, 0), (.09, .01), (.10, .05), (.08, .10), (.02, .11)], (.06, .26, -.52), "x", "steel", 20); s.tube([(-.10, .24, -.35), (-.13, .22, -.55), (-.14, .27, -.86)], [.02, .045, .04], "chrome", 12)
    s.tube([(-.09, .24, -.62), (-.10, .50, -.66)], .016, "chrome", 8); s.box((.14, .06, .04), (0, .62, -.915), "tail", .018); s.box((.20, .13, .008), (0, .475, -.90), "plastic", .003, tint=hexa("e9e7dd")); words(s, "MZ 88", 0, .475, -.906, .062, False)
    for e in (-1, 1): s.blob((e * .15, .62, -.87), (.03, .025, .03), "amber", seg=10); s.blob((e * .13, .74, .50), (.028, .022, .022), "amber", seg=10); s.tube([(e * .12, .72, -.80), (e * .13, .80, -.92), (0, .81, -1.0)], .010, "chrome", 6)
    s.box((.34, .28, .30), (0, .95, -.98), "paint", .05, cuts=3); s.box((.35, .012, .31), (0, 1.0, -.98), "plastic", .004); s.box((.05, .04, .012), (0, .97, -1.135), "tail", .006)
    return s, [(0, .24, .62), (0, .24, -.62)], bike_wheel(.24, .048, 0, "c2c6c9", False)

def quad():
    s = Shape(); s.steer = q = Shape(); dark = hexa("232528")
    zs = lambda a, b: [a + (b - a) * i / 20 for i in range(21)]
    shell(s, zs(.20, 1.06), [(.20, .42), (.32, .55), (.5, .60), (.85, .60), (1.0, .54), (1.06, .47)], [(.20, .73), (.45, .80), (.75, .765), (.95, .69), (1.06, .61)], [(.20, .44), (.28, .54), (.42, .655), (.62, .695), (.82, .675), (.96, .60), (1.06, .52)])
    shell(s, zs(-1.04, -.18), [(-1.04, .50), (-.95, .57), (-.6, .60), (-.32, .56), (-.18, .42)], [(-1.04, .69), (-.7, .715), (-.18, .70)], [(-1.04, .56), (-.94, .635), (-.78, .69), (-.58, .70), (-.40, .65), (-.26, .52), (-.18, .42)])
    pod(s, curve([(-.10, .70, .10, .06), (.05, .765, .135, .085), (.25, .80, .135, .075), (.42, .79, .11, .05), (.52, .775, .06, .02)], 14), "paint", n=20); s.turned([(.032, 0), (.032, .014), (.02, .02)], (0, .872, .16), "y", "plastic", 16)
    s.slab([(1.02, .42), (1.09, .47), (1.085, .59), (1.03, .635), (.90, .60), (.90, .42)], -.23, .23, "plastic", .02); [s.box((.26, .012, .01), (0, .475 + i * .026, 1.088), "steel", .003) for i in range(4)]
    for e in (-1, 1): s.slab([(.86, .60), (1.075, .535), (1.082, .600), (.90, .685)], min(e * .24, e * .43), max(e * .24, e * .43), "lens", .012); round_lamp(s, Vector((e * .30, .568, 1.080)), (e * .1, .1, 1), .030, False); round_lamp(s, Vector((e * .375, .568, 1.080)), (e * .1, .1, 1), .030, False)
    pod(s, curve([(-.86, .74, .10, .035), (-.74, .755, .16, .055), (-.35, .745, .155, .06), (-.02, .74, .11, .05), (.04, .74, .07, .03)], 14), "cloth", dark, 16, 3)
    s.box((.32, .24, 1.0), (0, .46, 0), "steel", .05, tint=hexa("33363a")); s.box((.30, .22, .32), (0, .48, .02), "steel", .03, tint=hexa("84898d"))
    for i in range(6): s.box((.33, .010, .26), (0, .42 + i * .028, .02), "steel", .002, tint=hexa("9a9fa3"))
    for z in (-.62, .66):
        s.tube([(-.42, .31, z), (.42, .31, z)], .022, "steel", 8)
        for e in (-1, 1):
            s.tube([(e * .14, .34, z - .10), (e * .40, .29, z), (e * .14, .34, z + .10)], .014, "plastic", 6); s.tube([(e * .32, .31, z), (e * .17, .60, z)], .016, "chrome", 8)
            s.tube([(e * (.32 - .15 * i / 11) + math.cos(i * 2.1) * .030, .33 + i * .022, z + math.sin(i * 2.1) * .030) for i in range(12)], .006, "amber", 5, tint=hexa("b5552e"))
    for z0, z1, y in ((.60, 1.00, .835), (-1.06, -.72, .80)):
        for e in (-1, 1): s.tube([(e * .26, y - .11, (z0 + z1) / 2 - .10), (e * .28, y, (z0 + z1) / 2 - .10)], .009, "plastic", 6); s.tube([(e * .26, y - .13, (z0 + z1) / 2 + .10), (e * .28, y, (z0 + z1) / 2 + .10)], .009, "plastic", 6)
        s.tube([(-.32, y, z0), (.32, y, z0), (.32, y, z1), (-.32, y, z1)], .013, "plastic", 8, True)
        for i in range(5): s.tube([(-.24 + i * .12, y, z0), (-.24 + i * .12, y, z1)], .009, "plastic", 6)
    for e in (-1, 1):
        s.box((.20, .025, .46), (e * .29, .33, .04), "plastic", .008); [s.box((.18, .012, .02), (e * .29, .35, -.12 + i * .08), "rubber", .002) for i in range(5)]
        s.box((.13, .04, .03), (e * .32, .600, -1.045), "tail", .012)
    s.tube([(-.24, .38, .98), (-.20, .42, 1.13), (-.17, .60, 1.13), (.17, .60, 1.13), (.20, .42, 1.13), (.24, .38, .98)], .014, "plastic", 10); s.tube([(-.19, .47, 1.13), (.19, .47, 1.13)], .012, "plastic", 8)
    s.tube([(.15, .44, -.10), (.20, .46, -.40), (.20, .50, -.92)], [.022, .045, .042], "chrome", 12)
    s.tube([(0, .60, .52), (0, 1.0, .40)], .020, "plastic", 8); bars(q, .36, 1.02, .36, .02, .05); q.box((.16, .06, .06), (0, 1.03, .42), "plastic", .02); q.box((.10, .005, .04), (0, 1.062, .405), "lens", 0)
    return s, [(e * .46, .29, z) for z in (.66, -.62) for e in (1, -1)], wheel(.29, .24, "steel", hexa("3a3d41"))

def bicycle():
    """The frame, with the wheels beside it. The pedals turn by themselves in the game."""
    s = Shape(); s.steer = q = Shape(); crank, sad, head = Vector((0, .26, -.06)), Vector((0, .56, -.16)), Vector((0, .60, .28)); back = Vector((0, .24, -.42)); fr = Vector((0, .24, .42)); brown = hexa("6a4228")
    low = head - Vector((0, .075, -.018)); st = sad - Vector((0, .07, -.02))
    for a, b, r in ((crank, st, .0155), (crank, low, .0175), (st, head - Vector((0, .02, 0)), .015), (low - Vector((0, .02, -.005)), head + Vector((0, .02, -.004)), .019)): s.tube([a, b], r, "paint", 12)
    for e in (-1, 1):
        for a in (crank, st): s.tube([a + Vector((e * .012, 0, 0)), (a + back) / 2 + Vector((e * .036, 0, 0)), back + Vector((e * .040, 0, 0))], [.009, .009, .007], "paint", 8)
        q.tube([low + Vector((e * .026, -.012, .006)), fr + Vector((e * .036, .16, -.055)), fr + Vector((e * .038, .03, -.008)), fr + Vector((e * .038, 0, 0))], [.011, .011, .008, .007], "paint", 8)
        s.box((.012, .03, .03), back + Vector((e * .042, 0, 0)), "steel", .004); s.turned([(.008, 0), (.012, .003), (.006, .010)], back + Vector((e * .046, 0, 0)), (e, 0, 0), "chrome", 10); q.turned([(.008, 0), (.012, .003), (.006, .010)], fr + Vector((e * .042, 0, 0)), (e, 0, 0), "chrome", 10)
        s.tube([(e * .05, .50, -.60), (e * .045, .24, -.42)], .005, "steel", 6)
    q.box((.075, .02, .03), low + Vector((0, -.014, .006)), "paint", .008); s.tube([sad - Vector((0, .09, -.027)), sad + Vector((0, .005, 0))], .0125, "chrome", 10)
    pod(s, curve([(-.285, .588, .035, .012), (-.26, .592, .072, .022), (-.20, .592, .076, .024), (-.12, .590, .040, .022), (-.05, .588, .022, .018), (-.025, .584, .012, .010)], 14), "cloth", brown, 16)
    for e in (-1, 1): s.tube([(e * .05 + math.cos(i * 1.7) * .012, .545 + i * .003, -.245 + math.sin(i * 1.7) * .012) for i in range(12)], .003, "chrome", 4)
    q.tube([head, head + Vector((0, .10, -.02))], .011, "chrome", 8); q.tube([(0, .70, .262), (0, .715, .30)], .012, "chrome", 8)
    q.tube([(-.22, .72, .23), (-.17, .725, .245), (-.08, .72, .295), (0, .715, .30), (.08, .72, .295), (.17, .725, .245), (.22, .72, .23)], .0095, "chrome", 8)
    for e in (-1, 1): q.tube([(e * .15, .725, .25), (e * .23, .72, .227)], .014, "cloth", 10, tint=brown); q.tube([(e * .12, .715, .29), (e * .16, .705, .275), (e * .21, .70, .262)], .004, "chrome", 5); q.tube([(e * .11, .715, .29), (e * .05, .70, .36), (0, .56, .34)], .003, "plastic", 4)
    q.turned([(.004, 0), (.018, .003), (.016, .012), (.004, .018)], (.10, .735, .285), "y", "chrome", 14)
    guard(q, 0, .24, .42, .262, .25, math.pi - .1, .046, "chrome", .012); guard(s, 0, .24, -.42, .262, .75, math.pi + .35, .046, "chrome", .012)
    # Chain with its cover, rack, lamp and basket
    s.turned([(.012, .030), (.052, .030), (.052, .034), (.012, .034)], crank, "x", "steel", 24)
    s.turned([(.006, .030), (.022, .030), (.022, .036), (.006, .036)], back, "x", "steel", 16)
    for y in (1, -1): s.tube([crank + Vector((.032, y * .052, 0)), back + Vector((.032, y * .022, 0))], .0035, "steel", 5)
    s.slab([(.0, .325), (-.40, .275), (-.40, .262), (.0, .305)], .036, .042, "paint", .002)
    s.tube([(-.05, .50, -.60), (-.05, .50, -.26), (.05, .50, -.26), (.05, .50, -.60)], .006, "steel", 6, True); [s.tube([(-.05, .50, -.32 - i * .07), (.05, .50, -.32 - i * .07)], .004, "steel", 5) for i in range(4)]
    q.blob((0, .50, .455), (.030, .030, .030), "chrome", seg=14); q.blob((0, .50, .468), (.025, .025, .024), "lamp", seg=12); s.box((.045, .035, .015), (0, .485, -.610), "tail", .006)
    wick = hexa("a98a5c"); y0, y1 = .56, .70
    for k in range(7):
        t = k / 6; y = y0 + (y1 - y0) * t; w, d = .095 + .025 * t, .065 + .02 * t
        q.tube([(math.copysign(abs(math.cos(a)) ** .5, math.cos(a)) * w, y, .425 + math.copysign(abs(math.sin(a)) ** .5, math.sin(a)) * d) for a in [math.tau * i / 28 for i in range(28)]], .0045 if k < 6 else .008, "cloth", 5, True, wick)
    for i in range(22):
        a = math.tau * i / 22; c, u = math.copysign(abs(math.cos(a)) ** .5, math.cos(a)), math.copysign(abs(math.sin(a)) ** .5, math.sin(a)); q.tube([(c * .095, y0, .425 + u * .065), (c * .12, y1, .425 + u * .085)], .0035, "cloth", 4, tint=wick)
    q.box((.17, .006, .115), (0, y0, .425), "cloth", 0, tint=wick)
    return s, [(0, .24, .42), (0, .24, -.42)], bike_wheel(.24, .017, 28, "c6cacc", False)

ALL = {"car": car, "sport": sport, "pickup": pickup, "van": van, "bus": bus, "truck": truck, "tuktuk": tuktuk, "motorbike": motorbike, "scooter": scooter, "quad": quad, "bicycle": bicycle}
def driver(x, y, z, hx, hy, hz, k=1.0, lean=-.16):
    """Somebody at the wheel. `y` is the seat, and (hx, hy, hz) the middle of the wheel."""
    s = Shape(); skin, shirt, cloth, hair = hexa("b98a68"), hexa("d9d4c6"), hexa("33383f"), hexa("231c18")
    up = lambda a, b: Vector((x, y + .10 + a * k * math.cos(lean), z - .10 + b * k + a * k * math.sin(lean)))
    old, rings = s.now(), []
    for h, w, d, f in ((-.06, .15, .11, .02), (.04, .172, .125, .01), (.18, .160, .115, .01), (.34, .185, .120, .0), (.46, .195, .105, -.01), (.525, .150, .080, -.01), (.555, .070, .062, .0)):
        c = up(h, f); rings.append([s.bm.verts.new(c + Vector((math.copysign(abs(math.cos(t)) ** .85, math.cos(t)) * w * k, 0, math.sin(t) * d * k))) for t in [math.tau * i / 20 for i in range(20)]])
    for a, b in zip(rings, rings[1:]): s.strip(a, b, True)
    s.face(rings[0]); s.face(rings[-1]); s.own(old, "cloth", shirt)
    s.tube([up(.53, .0), up(.64, .025)], .052 * k, "cloth", 12, tint=skin)
    s.blob(up(.735, .045), (.076 * k, .108 * k, .092 * k), "cloth", skin, 20); s.blob(up(.775, .022), (.082 * k, .088 * k, .096 * k), "cloth", hair, 18); s.blob(up(.722, .138), (.014 * k, .026 * k, .018 * k), "cloth", skin, 10)
    for e in (-1, 1):
        s.blob(up(.735, .035) + Vector((e * .076 * k, 0, 0)), (.012, .028, .018), "cloth", skin, 8)
        a, h = up(.475, -.01) + Vector((e * .185 * k, 0, 0)), Vector((hx + e * .165, hy + .06, hz - .03)); m = (a + h) / 2 + Vector((e * .07, -.10, -.02))
        s.tube([a, (a * 2 + m) / 3, m, (m + h * 2) / 3], [.056 * k, .050 * k, .043 * k, .036 * k], "cloth", 12, tint=shirt); s.tube([(m + h * 2) / 3, h], [.030 * k, .026 * k], "cloth", 10, tint=skin); s.blob(h, (.034, .042, .034), "cloth", skin, 12)
        hip = up(-.02, .02) + Vector((e * .09, 0, 0)); knee = Vector((x + e * .13, y + .20 * k, z + .36 * k)); s.tube([hip, (hip + knee) / 2 + Vector((0, .02, 0)), knee, knee + Vector((0, -.20, .10)), knee + Vector((0, -.38 * k, .20))], [.082 * k, .076 * k, .062 * k, .054 * k, .042 * k], "cloth", 12, tint=cloth)
    return s
PEOPLE = {"car": (.353, .43, .08, .37, .90, .53, .93), "sport": (.343, .28, -.12, .35, .77, .37, .84, -.34), "pickup": (.358, .66, .22, .38, 1.10, .65, .92), "van": (.407, .62, .72, .42, 1.12, 1.11), "truck": (.456, .98, 2.02, .42, 1.38, 2.37), "bus": (.62, 1.05, 3.65, .62, 1.34, 3.98), "tuktuk": (0, .60, .20, 0, 1.0, .53)}
# Where the exhaust comes out. Some have it in their shape; the others get a pipe here: (across, thickness).
ENDS = {"car": [(-.52, .315, -2.33), (.52, .315, -2.33)], "sport": [(-.30, .355, -2.30), (.30, .355, -2.30)], "truck": [(-.93, .49, .06)], "motorbike": [(.176, .352, -.93)], "scooter": [(-.14, .27, -.90)], "quad": [(.20, .50, -.96)]}
PIPES = {"pickup": [(.56, .034)], "van": [(-.62, .032)], "bus": [(-.80, .050)], "tuktuk": [(.30, .022)]}
def exhaust(s, name):
    """Hangs the end of a pipe just under the back of what has none, and returns where the smoke comes out."""
    if name in ENDS: return ENDS[name]
    s.bm.verts.ensure_lookup_table(); tree, back, out = BVHTree.FromBMesh(s.bm), min(v.co.z for v in s.bm.verts), []
    for x, r in PIPES.get(name, []):
        y, z = .30, back + .1
        for i in range(60):  # The lowest place at the back that belongs to the body.
            h = tree.ray_cast(Vector((x, .14 + i * .01, back - 2)), Vector((0, 0, 1)))[0]
            if h and h.z < back + .30: y, z = .14 + i * .01, h.z; break
        y = max(y - r * .75, r + .10)
        s.tube([(x, y + .03, z + .62), (x, y + .01, z + .34), (x, y, z + .12), (x, y, z - .015)], [r * .72, r * .8, r, r], "chrome", 16, tint=hexa("9a9da0")); s.tube([(x, y, z - .012), (x, y, z - .020)], r * .78, "plastic", 14)
        out.append((x, y, z - .03))
    return out
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
def make(name, folder):
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)
    s, places, w = ALL[name]()[:3]
    ends = exhaust(s, name)
    n = len(s.bm.faces); obs = finish(s, "body"); ws = finish(w, "wheel", split=False)
    if hasattr(s, "stand"): obs += finish(s.stand, "stand", split=False)
    if hasattr(s, "steer"): obs += finish(s.steer, "steer", split=False)  # Fork, bar and what hangs on them: wheels.gd turns it with the front wheel.
    more = finish(driver(*PEOPLE[name]), "driver", split=False) if name in PEOPLE else []
    for i, (x, y, z) in enumerate(places):
        q = ws[0].copy(); q.name = "wheel%d" % i; bpy.context.collection.objects.link(q); q.location = (x, -z, y)
        if x < 0: q.rotation_euler = (0, 0, math.pi)
        more.append(q)
    bpy.data.objects.remove(ws[0])
    for i, (x, y, z) in enumerate(ends):
        q = bpy.data.objects.new("exhaust%d" % i, None); bpy.context.collection.objects.link(q); q.location = (x, -z, y)
    bpy.ops.export_scene.gltf(filepath=folder + "/" + name + ".glb", export_format="GLB", export_yup=True, export_apply=True, export_vertex_color="ACTIVE", export_texcoords=False)
    return {o.name: len(o.data.polygons) for o in obs + more[:2]}
if __name__ == "__main__" and "--" in sys.argv:
    a = sys.argv[sys.argv.index("--") + 1:]; reset()
    for n in (a[2:] or ALL): print(n, make(n, a[0]), [tuple(round(v, 2) for v in o.location) for o in bpy.data.objects if o.name.startswith("exhaust")], flush=True)
