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
                if g and g[1] <= i <= g[2]: x -= .012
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
                if max(z) - min(z) < .0065: f[self.k] = KINDS.index("plastic"); f[self.c] = TINT["plastic"]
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
    def panes(self, thick=.012, deep=.010):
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
    s = Shape(); w = wide / 2; q = r * (.64 if style in ("alloy", "sport", "steel") else .60)
    if style == "sport": q = r * .72
    s.turned([(q, w * .82), (q + .012, w * .98), (q + (r - q) * .55, w * 1.06), (r - .022, w * .96), (r - .006, w * .78), (r, w * .5), (r, -w * .5), (r - .006, -w * .78), (r - .022, -w * .96), (q + (r - q) * .55, -w * 1.06), (q + .012, -w * .98), (q, -w * .82)], (0, 0, 0), "x", "rubber", 40, closed=True)
    n = 44  # Tread
    for i in range(n):
        for e in (-1, 1):
            a = math.tau * (i + (.5 if e > 0 else 0)) / n; s.box((w * .62, .012, r * math.tau / n * .62), (e * w * .52, math.cos(a) * (r - .001), math.sin(a) * (r - .001)), "rubber", 0, Matrix.Rotation(a, 4, "X") @ Matrix.Rotation(.25 * e, 4, "Y"))
    metal = tint or hexa("aeb3b7")
    s.turned([(q + .004, w * .84), (q - .006, w * .9), (q - .022, w * .84), (q - .03, w * .5), (q - .035, -w * .7), (q + .004, -w * .82)], (0, 0, 0), "x", "chrome", 40, metal, True)
    s.turned([(.02, -w * .1), (q * .62, -w * .1), (q * .62, w * .02), (.02, w * .02)], (0, 0, 0), "x", "steel", 28)  # Brake disc
    if style in ("alloy", "sport"):
        k = 5 if style == "alloy" else 10
        for i in range(k):
            a = math.tau * i / k
            for d in ((-.13, .13) if style == "alloy" else (0,)):
                p0 = Vector((w * .62, math.cos(a) * .045, math.sin(a) * .045)); p1 = Vector((w * .80, math.cos(a + d) * (q - .014), math.sin(a + d) * (q - .014))); mid = (p0 + p1) / 2 + Vector((w * .10, 0, 0))
                s.tube([p0, mid, p1], [.024, .017, .019], "chrome", 6, tint=metal)
        s.turned([(.03, w * .3), (.062, w * .55), (.055, w * .78), (.03, w * .84)], (0, 0, 0), "x", "chrome", 20, metal)
        s.turned([(.028, w * .84), (.024, w * .88)], (0, 0, 0), "x", "plastic", 16)
    else:
        s.turned([(.05, w * .72), (.075, w * .70), (.10, w * .38), (q * .62, w * .34), (q * .80, w * .55), (q - .02, w * .60), (q - .02, w * .45), (.05, w * .2)], (0, 0, 0), "x", "chrome", 32, metal)
        for i in range(8):
            a = math.tau * i / 8; s.blob((w * .47, math.cos(a) * q * .72, math.sin(a) * q * .72), (.02, .028, .028), "plastic", seg=8)
        s.turned([(.05, w * .4), (.052, w * .86), (.03, w * .98)], (0, 0, 0), "x", "steel", 16)
    for i in range(5):
        a = math.tau * (i + .5) / 5; s.turned([(.009, w * .5), (.009, w * .84)], (0, math.cos(a) * .042, math.sin(a) * .042), "x", "steel", 6)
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
    for c in cuts: zs |= {c - .006, c, c + .006}
    return sorted(zs)

def lights(s, y, high, x_in, front, back, tall=.13):
    """Lamps that go round the corners, a grille and number plates. `front` and `back` are the ends of the body."""
    around = lambda z0, sign, a0, a1, y0, y1: (lambda u, v: (lambda a: ((.25 + 4 * math.sin(a), y0(u) + (y1(u) - y0(u)) * v, z0 + sign * 4 * math.cos(a)), (-math.sin(a), 0, -sign * math.cos(a))))(a0 + (a1 - a0) * u))
    f, b = front - .75, back + .75
    s.patch(around(f, 1, .13, 1.02, lambda u: y - tall * .5 + .035 * u, lambda u: y + tall * .32 + .05 * u), 14, 5, "lens", .006)
    for a in (.24, .47): s.patch(around(f, 1, a, a + .17, lambda u: y - tall * .28 + .02, lambda u: y + tall * .28 + .015), 5, 4, "lamp", .012)
    s.patch(around(f, 1, .68, .98, lambda u: y - tall * .1 + .03, lambda u: y + tall * .1 + .04), 5, 2, "amber", .011)
    s.patch(around(b, -1, .10, 1.0, lambda u: high - .075, lambda u: high + .06 + .02 * u), 14, 4, "tail", .008)
    s.patch(around(b, -1, .30, .50, lambda u: high - .05, lambda u: high - .005), 4, 2, "lamp", .013, hexa("d8d8d4"))
    s.patch(around(b, -1, .55, .80, lambda u: high - .05, lambda u: high - .005), 4, 2, "amber", .013)
def flat(front, x0, x1, y0, y1): return lambda u, v: ((x0 + (x1 - x0) * u, y0 + (y1 - y0) * v, 6 if front else -6), (0, 0, -1 if front else 1))
def flank(z0, z1, y0, y1): return lambda u, v: ((4, y0 + (y1 - y0) * v, z0 + (z1 - z0) * u), (-1, 0, 0))
def face_of(s, y0, y1, half, bars=5, low=.0, plate_back=.62, plate_front=.42):
    s.patch(flat(True, -half, half, y0, y1), 12, 3, "plastic", .004, both=False)
    for i in range(bars): y = y0 + (y1 - y0) * (i + .5) / bars; s.patch(flat(True, -half + .02, half - .02, y - .007, y + .007), 12, 1, "chrome", .014, both=False)
    s.patch(flat(True, -.045, .045, (y0 + y1) / 2 - .035, (y0 + y1) / 2 + .035), 4, 4, "chrome", .022, both=False)
    s.patch(flat(True, -.26, .26, plate_front - .055, plate_front + .055), 4, 1, "plastic", .016, hexa("e9e7dd"), both=False)
    s.patch(flat(False, -.26, .26, plate_back - .055, plate_back + .055), 4, 1, "plastic", .016, hexa("e9e7dd"), both=False)
    for f, y in ((True, plate_front), (False, plate_back)):
        for i in range(6): x = -.19 + i * .076; s.patch(flat(f, x - .022, x + .022, y - .03, y + .03), 1, 1, "plastic", .019, both=False)
def mirrors(s, x, y, z, kind="paint"):
    for e in (-1, 1):
        s.tube([(e * (x - .06), y - .05, z), (e * (x + .05), y - .02, z - .01)], .018, "plastic", 8)
        s.blob((e * (x + .12), y + .02, z - .02), (.095, .068, .055), kind, seg=16)
        s.box((.15, .098, .006), (e * (x + .12), y + .02, z - .068), "chrome", .002, tint=hexa("dfe6ea"))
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
        w, y0, yb, yd = (smooth(p[k], z) for k in ("w", "low", "belt", "deck")); m = y0 + (yb - y0) * .55
        return [(0, y0), (w * .80, y0), (w * .93, y0 + .025), (w * .972, y0 + .085), (w * .982, y0 + .16), (w * .992, m - .05), (w, m + .03), (w * .992, yb - .085), (w * .972, yb - .035), (w * .93, yb), (w * .80, yb + (yd - yb) * .62), (w * .5, yb + (yd - yb) * .93), (0, yd)]
    cuts = p["doors"]
    zs = stations(b, f, 44, [b + .015, b + .04, b + .08, b + .14, f - .015, f - .04, f - .08, f - .14], cuts)
    s.loft(zs, section, None, [(c, 4, 9) for c in cuts])
    s.carve([(z, r, r + p.get("gap", .055), smooth(p["w"], z) - .02, .56) for z in ax])
    c0, c1 = p["cabin"]
    for g in [g for g in s.bm.faces if g.normal.y > .7 and c0 < g.calc_center_median().z < c1 and g.calc_center_median().y > smooth(p["belt"], g.calc_center_median().z) - .03 and abs(g.calc_center_median().x) < smooth(p["w"], g.calc_center_median().z) * .92]: s.bm.faces.remove(g)
    s.feel()
    for z in ax: s.lip(z, r, r + p.get("gap", .055), -.15, math.pi + .15, .8, p.get("lip", "paint"), p.get("lip_thick", .013))
    top = Shape(); top.bm.free(); top.bm, top.k, top.c = s.bm, s.k, s.c
    old = s.now(); g = p["roof"]; yb = g["y0"]; yt = g["y1"]
    lv = []
    for t in (-.07, 0, .035, .07, .30, .60, .86, .92, .97, 1.0):
        u = max(t, 0); bend = math.sin(u * math.pi) * g.get("bend", .03); e = max(0, (u - .86) / .14)
        lv.append((yb + (yt - yb) * t, g["f0"] + (g["f1"] - g["f0"]) * u + bend - e * e * .05, g["b0"] + (g["b1"] - g["b0"]) * u - bend * .8 + e * e * .05, g["w0"] + (g["w1"] - g["w0"]) * u + bend * .35 - e * e * .045, .10, g.get("bow", .07)))
    glass = p["glass"]
    def kind(part, band):
        if band in (3, 4, 5) and (part in ("f0", "f1", "r0", "r1") or part in glass): return "glass"
        if part in p.get("dark", ()) and 2 <= band <= 5: return "plastic"
        return p.get("roof_kind", "paint")
    top.tower(lv, [(z0, z1, yb, yt) for z0, z1 in p["posts"]], kind, front=(0, .5, .97), rear=(0, .5, .97), dome=g.get("dome", .045))
    s.panes(); s.feel()
    return s

CAR = {"front": 2.1, "back": -2.1, "axles": (1.30, -1.30), "r": .33, "doors": (.80, -.26, -1.02), "cabin": (-1.42, .98),
    "w": [(-2.1, .60), (-2.06, .72), (-1.97, .80), (-1.7, .85), (-1.2, .868), (0, .862), (1.2, .866), (1.65, .84), (1.93, .775), (2.05, .68), (2.1, .55)],
    "low": [(-2.1, .44), (-2.05, .34), (-1.9, .27), (-1.5, .20), (1.5, .19), (1.9, .21), (2.05, .27), (2.1, .37)],
    "belt": [(-2.1, .76), (-2.04, .85), (-1.9, .905), (-1.2, .935), (0, .91), (.9, .885), (1.5, .83), (1.9, .745), (2.04, .67), (2.1, .57)],
    "deck": [(-2.1, .80), (-2.05, .93), (-1.95, .985), (-1.5, 1.0), (0, .95), (.9, .955), (1.4, .915), (1.85, .815), (2.03, .71), (2.1, .60)],
    "roof": {"y0": .91, "y1": 1.44, "f0": 1.08, "f1": .22, "b0": -1.52, "b1": -.92, "w0": .800, "w1": .60, "bow": .09},
    "posts": [(.78, .13), (-.22, -.20), (-.30, -.28), (-1.12, -.80)], "glass": ("s1", "s3"), "dark": ("s2",)}

def car():
    s = saloon(CAR)
    lights(s, .665, .80, .3, 2.1, -2.1)
    face_of(s, .47, .60, .34, 4, plate_front=.375, plate_back=.63)
    s.patch(flat(True, -.52, .52, .25, .33), 12, 2, "plastic", .006, both=False); s.patch(flat(False, -.60, .60, .30, .42), 12, 2, "plastic", .006, both=False)
    for e in (-1, 1): s.box((.05, .07, 1.72), (e * .83, .235, 0), "plastic", .02); s.turned([(.028, 0), (.034, -.10), (.028, -.10), (.024, -.02)], (e * .48, .30, -1.96), "z", "chrome", 14)
    handles(s, [(-.12, .80), (-.90, .815)]); mirrors(s, .82, .97, .74)
    cabin(s, [(-.02, .44, False), (-.92, .44, True)], .27, 1.40, .62, .90)
    for x in (.30, -.22): s.tube([(x, .965, 1.04), (x - .22, 1.01, .98), (x - .50, 1.05, .955)], .008, "plastic", 5)
    s.tube([(0, 1.475, -.72), (0, 1.62, -.90)], [.008, .003], "plastic", 5)
    s.patch(flank(-1.62, -1.48, .72, .84), 3, 3, "paint", .003)
    seam(s, [(.66, .98), (.66, 1.60), (.52, 1.88), (0, 1.96)], down=True); seam(s, [(.60, -1.62), (.62, -1.98)], down=True)
    return s, [(e * .77, .33, z) for z in (1.30, -1.30) for e in (1, -1)], wheel(.33, .20, "alloy")

def seam(s, pts, kind="plastic", r=.0045, down=False, both=True):
    """A joint between two sheets: a dark line on the body through these places. (z, y) from the side, or (x, z) from above."""
    path = []
    for (a, b), (c, d) in zip(pts, pts[1:]):
        for i in range(9): path.append((a + (c - a) * i / 8, b + (d - b) * i / 8))
    hit = [s.ray((x, 4, z), (0, -1, 0)) for x, z in path] if down else [s.ray((4, y, z), (-1, 0, 0)) for z, y in path]
    got = [p + n * .0005 for p, n in hit if p]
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

SPORT = {"front": 2.15, "back": -2.15, "axles": (1.34, -1.34), "r": .33, "gap": .035, "doors": (.62, -.62), "cabin": (-1.30, .92),
    "w": [(-2.15, .66), (-2.1, .78), (-1.95, .86), (-1.35, .905), (-.6, .855), (.4, .85), (1.3, .90), (1.75, .86), (2.0, .76), (2.1, .66), (2.15, .50)],
    "low": [(-2.15, .42), (-2.05, .28), (-1.8, .20), (-1.2, .14), (1.4, .13), (1.95, .15), (2.1, .20), (2.15, .28)],
    "belt": [(-2.15, .72), (-2.05, .80), (-1.8, .845), (-1.3, .85), (-.4, .78), (.6, .74), (1.3, .735), (1.7, .66), (2.0, .53), (2.15, .42)],
    "deck": [(-2.15, .76), (-2.08, .88), (-1.9, .90), (-1.4, .90), (0, .82), (.9, .80), (1.3, .745), (1.8, .625), (2.05, .515), (2.15, .44)],
    "roof": {"y0": .775, "y1": 1.175, "f0": 1.16, "f1": .12, "b0": -1.62, "b1": -.62, "w0": .765, "w1": .53, "bow": .12, "dome": .035},
    "posts": [(.70, -.02), (-.50, -.42), (-.58, -.46)], "glass": ("s1",), "dark": ("s2",)}
def sport():
    s = saloon(SPORT)
    lights(s, .575, .755, .3, 2.15, -2.15, .085)
    s.patch(flat(True, -.50, .50, .22, .36), 14, 3, "plastic", .004, both=False)
    for y in (.25, .29, .33): s.patch(flat(True, -.47, .47, y - .005, y + .005), 12, 1, "steel", .012, both=False)
    for e in (1,): s.patch(flat(True, .56, .70, .24, .36), 4, 3, "plastic", .004)
    s.patch(flat(False, -.62, .62, .32, .46), 14, 3, "plastic", .006, both=False); s.patch(flat(False, -.24, .24, .53, .63), 4, 1, "plastic", .012, hexa("e9e7dd"), both=False)
    for x in (-.42, -.25, -.08, .08, .25, .42): s.box((.012, .13, .22), (x, .27, -2.03), "plastic", .003)
    for x in (.33, .45, -.33, -.45): s.turned([(.042, .05), (.045, -.09), (.037, -.09), (.034, 0)], (x, .36, -2.09), "z", "chrome", 18)
    pod(s, [(-.12, 0, .001, .001)], "paint") if False else None
    for e in (-1, 1): s.box((.03, .17, .10), (e * .56, .97, -1.92), "plastic", .012, Matrix.Rotation(-.3, 4, "X")); s.box((.05, .06, 1.7), (e * .84, .17, 0), "plastic", .02)
    s.slab([(-2.10, 1.075), (-2.08, 1.10), (-1.95, 1.085), (-1.82, 1.05), (-1.83, 1.04), (-1.98, 1.06)], -.80, .80, "paint", .006)
    for e in (-1, 1): s.box((.014, .13, .30), (e * .80, 1.06, -1.95), "paint", .006)
    s.patch(flank(-1.02, -.78, .42, .62), 5, 4, "plastic", .003); [s.patch(flank(-1.0, -.8, y, y + .012), 5, 1, "steel", .008) for y in (.46, .51, .56)]
    handles(s, [(-.42, .66)]); mirrors(s, .78, .86, .58)
    seam(s, [(.62, .98), (.60, 1.55), (.42, 1.92), (0, 1.98)], down=True)
    for x in (.18, .30): s.patch(lambda u, v, x=x: ((x + .07 * u, 4, 1.22 + .26 * v), (0, -1, 0)), 2, 4, "plastic", .004)
    cabin(s, [(-.20, .30, False)], .17, 1.36, .50, .76, .34, hexa("6b1f1c"))
    return s, [(e * .79, .33, z) for z in (1.34, -1.34) for e in (1, -1)], wheel(.33, .235, "sport", hexa("3a3d41"))

PICKUP = {"front": 2.3, "back": -2.3, "axles": (1.45, -1.45), "r": .38, "gap": .075, "lip": "plastic", "lip_thick": .034, "doors": (1.00, .02, -.40), "cabin": (-.32, 1.10),
    "w": [(-2.3, .84), (-2.27, .885), (-1.9, .895), (0, .895), (1.4, .90), (1.9, .87), (2.18, .80), (2.27, .72), (2.3, .62)],
    "low": [(-2.3, .56), (-2.2, .46), (-1.8, .40), (1.7, .38), (2.1, .40), (2.27, .46), (2.3, .54)],
    "belt": [(-2.3, 1.05), (-2.2, 1.085), (0, 1.085), (1.1, 1.08), (1.8, 1.045), (2.15, .99), (2.27, .92), (2.3, .82)],
    "deck": [(-2.3, 1.06), (-2.2, 1.10), (0, 1.10), (1.1, 1.17), (1.7, 1.15), (2.1, 1.08), (2.26, .97), (2.3, .86)],
    "roof": {"y0": 1.10, "y1": 1.73, "f0": 1.22, "f1": .58, "b0": -.38, "b1": -.26, "w0": .825, "w1": .68, "bow": .08},
    "posts": [(.98, .50), (-.02, .0), (-.08, -.06)], "glass": ("s1", "s3") , "dark": ("s2",)}
def pickup():
    s = saloon(PICKUP)
    # The bed, cut out of the back
    s.k and None
    tub = Shape(); tub.bm.free(); tub.bm, tub.k, tub.c = s.bm, s.k, s.c
    for f in [f for f in s.bm.faces if f.normal.y > .8 and f.calc_center_median().z < -.44 and f.calc_center_median().y > .98 and abs(f.calc_center_median().x) < .83]: s.bm.faces.remove(f)
    s.box((1.62, .03, 1.86), (0, .70, -1.36), "steel", 0, tint=hexa("3d4043"))
    for i in range(13): s.box((.05, .018, 1.84), (-.72 + i * .12, .722, -1.36), "steel", .005, tint=hexa("4a4e52"))
    for e in (-1, 1): s.box((.05, .40, 1.86), (e * .80, .90, -1.36), "steel", .01, tint=hexa("3d4043")); s.box((.13, .04, 1.92), (e * .845, 1.105, -1.34), "plastic", .012); s.box((.24, .26, .62), (e * .68, .84, -1.45), "steel", .05, tint=hexa("3d4043"))
    s.box((1.62, .40, .05), (0, .90, -.44), "steel", .01, tint=hexa("3d4043")); s.box((1.6, .40, .07), (0, .90, -2.22), "paint", .012); s.box((1.66, .035, .10), (0, 1.105, -2.24), "plastic", .01)
    s.tube([(-.80, 1.10, -.50), (-.76, 1.68, -.44), (-.66, 1.78, -.42), (.66, 1.78, -.42), (.76, 1.68, -.44), (.80, 1.10, -.50)], .028, "plastic", 10)
    for x in (-.42, 0, .42): s.tube([(x, 1.12, -.49), (x, 1.78, -.42)], .012, "plastic", 6)
    face_of(s, .74, .94, .44, 4, plate_back=.80, plate_front=.56)
    lamp = lambda x0, x1, y0, y1: flat(True, x0, x1, y0, y1)
    s.patch(lamp(.47, .74, .76, .95), 6, 5, "lens", .008); s.patch(lamp(.50, .62, .80, .92), 4, 4, "lamp", .016); s.patch(flank(2.02, 2.16, .82, .93), 4, 2, "amber", .008)
    s.patch(flat(False, .70, .83, .66, .98), 3, 5, "tail", .010); s.patch(flat(False, .72, .81, .78, .85), 2, 2, "lamp", .016, hexa("d8d8d4"))
    s.box((1.74, .16, .13), (0, .50, 2.27), "plastic", .04); s.box((1.70, .13, .12), (0, .50, -2.30), "chrome", .03)
    for e in (-1, 1): s.turned([(.05, -.03), (.055, .02), (.02, .03)], (e * .62, .50, 2.33), "z", "lamp", 14); s.box((.13, .04, 1.55), (e * .93, .37, .10), "plastic", .015)
    handles(s, [(.12, .96)]); mirrors(s, .85, 1.18, .92, "plastic")
    seam(s, [(.66, 1.15), (.66, 1.95), (.52, 2.12), (0, 2.17)], down=True)
    cabin(s, [(.12, .62, False)], .46, 1.44, .74, 1.08, .37)
    s.tube([(.62, 1.14, 1.2), (.66, 1.75, 1.10)], [.007, .003], "plastic", 5)
    return s, [(e * .79, .38, z) for z in (1.45, -1.45) for e in (1, -1)], wheel(.38, .25, "steel", hexa("6d7175"))

def van():
    s = Shape()
    lv = [(.28, 2.12, -2.20, .84, .10, .04), (.34, 2.22, -2.27, .895, .12, .08), (.60, 2.24, -2.30, .925, .13, .10), (.80, 2.21, -2.30, .925, .14, .10), (.92, 2.10, -2.30, .925, .16, .11), (1.00, 1.92, -2.30, .925, .16, .12), (1.09, 1.66, -2.30, .922, .16, .12),
          (1.15, 1.54, -2.30, .920, .14, .11), (1.20, 1.50, -2.30, .918, .12, .10), (1.45, 1.29, -2.295, .90, .12, .10), (1.70, 1.08, -2.285, .875, .12, .10), (1.78, 1.00, -2.28, .865, .12, .10), (1.88, .86, -2.25, .84, .12, .09), (1.95, .72, -2.20, .79, .12, .08)]
    def kind(part, b):
        if b in (8, 9, 10) and part in ("f0", "f1", "f2", "s1", "r1"): return "glass"
        return "plastic" if b in (0,) else "paint"
    s.tower(lv, [(1.16, .82, 1.2, 1.8), (.20, .20, 1.2, 1.8), (-.9, -.9, 1.2, 1.8)], kind, front=(0, .5, .97), rear=(0, .06, .84), floor=True, dome=.05)
    s.carve([(z, .34, .41, .80, .5) for z in (1.45, -1.45)]); s.panes(); s.feel()
    for z in (1.45, -1.45): s.lip(z, .34, .41, -.12, math.pi + .12, .8, "plastic", .02)
    lights(s, .80, 1.05, .3, 2.24, -9.0, .15)
    for y0, y1, k, l in ((.78, 1.32, "tail", .010), (.98, 1.06, "amber", .018), (1.10, 1.17, "lamp", .018)): s.patch(flat(False, .84, .905, y0, y1), 2, 5, k, l, hexa("d8d8d4") if k == "lamp" else None)
    face_of(s, .56, .74, .40, 4, plate_front=.42, plate_back=.66)
    s.box((1.80, .15, .10), (0, .43, -2.31), "plastic", .03); s.patch(flat(True, -.75, .75, .33, .50), 12, 2, "plastic", .012, both=False)
    for z in (1.10, .20): seam(s, [(z, .42), (z, 1.18)])
    seam(s, [(.14, .42), (.14, 1.84), (-1.0, 1.84), (-1.0, .42)]); s.patch(flank(-2.1, .12, 1.255, 1.275), 14, 1, "plastic", .006)
    seam(s, [(-2.18, .5), (-2.18, 1.8)])
    s.patch(lambda u, v: ((-.004 + .008 * u, .5 + 1.35 * v, -6), (0, 0, 1)), 1, 8, "plastic", .003, both=False)
    s.patch(flank(-2.1, 1.0, .60, .68), 20, 2, "plastic", .012)
    handles(s, [(.34, 1.06), (.02, 1.06)]); s.box((.16, .03, .03), (.10, 1.10, -2.32), "chrome", .01); mirrors(s, .90, 1.32, 1.12, "plastic")
    seam(s, [(.70, 1.60), (.70, 1.95), (.55, 2.15), (0, 2.22)], down=True)
    cabin(s, [(.50, .66, False)], .42, 1.62, 1.12, 1.18, .42); s.box((1.72, 1.4, .03), (0, 1.12, .10), "steel", 0, tint=hexa("8a8d8f"))
    for x in (.35, -.25): s.tube([(x, 1.19, 1.62), (x - .22, 1.24, 1.57), (x - .52, 1.29, 1.51)], .009, "plastic", 5)
    for e in (-1, 1): s.tube([(e * .70, 2.05, .50), (e * .70, 2.05, -2.0)], .018, "plastic", 8)
    for z in (.3, -.5, -1.3, -1.9): s.tube([(-.70, 2.05, z), (.70, 2.05, z)], .014, "plastic", 6)
    return s, [(e * .81, .34, z) for z in (1.45, -1.45) for e in (1, -1)], wheel(.34, .21, "steel", hexa("a7abae"))

def bus():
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
    s.carve([(z, .46, .56, 1.0, .5) for z in (2.9, -2.9)]); s.panes(.014, .008); s.feel()
    for z in (2.9, -2.9): s.lip(z, .46, .56, -.1, math.pi + .1, 1.0, "plastic", .02)
    # Lamps, bumpers and the sign above the windscreen
    for x0, x1, k, l in ((.70, 1.0, "lens", .006), (.73, .84, "lamp", .014), (.86, .97, "lamp", .014)): s.patch(flat(True, x0, x1, .72 if k == "lens" else .75, .90 if k == "lens" else .87), 5, 4, k, l)
    s.patch(flank(4.18, 4.30, .74, .88), 3, 3, "amber", .008)
    s.patch(flat(True, -.80, .80, 2.50, 2.68), 12, 2, "lens", .008, both=False)
    for i in range(9): x = -.52 + i * .13; s.patch(flat(True, x - .045, x + .045, 2.555, 2.63), 1, 1, "amber", .013, both=False)
    s.patch(flat(True, -.98, .98, .42, .60), 14, 2, "plastic", .014, both=False); s.patch(flat(False, -1.0, 1.0, .42, .62), 14, 2, "plastic", .014, both=False)
    for y, k in ((1.02, "tail"), (.86, "tail"), (.70, "amber")): s.patch(flat(False, .86, 1.0, y - .065, y + .065), 4, 4, k, .012)
    for y in [.70 + i * .06 for i in range(7)]: s.patch(flat(False, -.66, .66, y - .012, y + .012), 10, 1, "plastic", .006, both=False)
    for f, y in ((True, .68), (False, .54)): s.patch(flat(f, -.26, .26, y - .055, y + .055), 4, 1, "plastic", .018, hexa("e9e7dd"), both=False)
    # Doors on the side of the kerb
    for z in (3.62, -.35):
        for half in (-1, 1):
            q = lambda u, v, z=z, h=half: ((-4, .42 + 1.98 * v, z + h * (.015 + .50 * u)), (1, 0, 0)); s.patch(q, 5, 8, "plastic", .010, both=False)
            q = lambda u, v, z=z, h=half: ((-4, .56 + 1.74 * v, z + h * (.065 + .40 * u)), (1, 0, 0)); s.patch(q, 5, 8, "lens", .016, both=False)
            s.tube([(-1.185, 1.0, z + half * .09), (-1.185, 1.5, z + half * .09)], .012, "amber", 6)
    s.patch(flank(-4.3, 2.2, .66, .80), 30, 2, "paint", .004, hexa("e8d9a8")) if False else s.patch(lambda u, v: ((4, .70 + .10 * v, -4.3 + 8.4 * u), (-1, 0, 0)), 40, 1, "plastic", .006, hexa("e9e2cf"))
    for z in (1.6, .2, -1.2, -4.0): seam(s, [(z, .42), (z, .94)])
    s.box((1.5, .20, 2.2), (0, 2.98, -1.8), "plastic", .06, tint=hexa("d6d6d0")); s.box((1.3, .12, 1.2), (0, 2.96, 1.6), "plastic", .05, tint=hexa("d6d6d0"))
    for i in range(6): s.box((1.2, .012, .05), (0, 3.085, -2.5 + i * .28), "plastic", 0)
    # Inside: floor, seats, poles, wheel
    s.box((2.18, .05, 8.8), (0, .62, 0), "cloth", 0, tint=hexa("4a4c4e"))
    blue = hexa("2f5f8c")
    for i in range(9):
        z = 2.5 - i * .78
        for x in (.82, .40, -.82, -.40):
            if x < 0 and (abs(z + .35) < .75): continue
            s.box((.40, .07, .40), (x, 1.04, z), "cloth", .02, tint=blue, cuts=1); s.box((.40, .56, .06), (x, 1.34, z - .22), "cloth", .02, Matrix.Rotation(-.12, 4, "X"), blue, 1); s.box((.05, .40, .05), (x, .82, z), "steel", 0)
    for z in (2.9, 1.3, -.35, -1.9): [s.tube([(x, .64, z), (x, 2.6, z)], .017, "amber", 6) for x in (.16, -.16)]
    for x in (.42, -.42): s.tube([(x, 2.35, 3.2), (x, 2.35, -4.0)], .016, "amber", 6)
    s.seat(.62, 3.65, 1.05); s.box((2.05, .45, .42), (0, 1.02, 4.18), "plastic", .08, tint=hexa("2a2b2d")); s.helm(.62, 1.34, 3.98, .24, .9)
    for e in (-1, 1):
        s.tube([(e * .98, 2.60, 4.34), (e * 1.18, 2.55, 4.62), (e * 1.22, 2.36, 4.68)], .02, "plastic", 8); s.box((.20, .36, .07), (e * 1.22, 2.14, 4.68), "plastic", .03); s.box((.16, .30, .008), (e * 1.22, 2.14, 4.643), "chrome", .002, tint=hexa("dfe6ea"))
    for x in (.45, -.35): s.tube([(x, 1.24, 4.66), (x - .10, 1.40, 4.65), (x - .35, 1.85, 4.60)], .011, "plastic", 5)
    return s, [(e * 1.00, .46, z) for z in (2.9, -2.9) for e in (1, -1)], wheel(.46, .28, "steel", hexa("b9bcbe"))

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
    s.patch(flat(True, .74, .98, .84, 1.06), 6, 4, "lens", .008); s.patch(flat(True, .77, .88, .87, 1.03), 4, 4, "lamp", .016); s.patch(flat(True, .90, .97, .87, 1.03), 2, 3, "amber", .016)
    s.box((2.06, .26, .14), (0, .60, 3.24), "plastic", .04); s.patch(flat(True, -.26, .26, .62, .72), 1, 1, "plastic", .10, hexa("e9e7dd"), both=False)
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
    s.box((.012, 2.0, .012), (0, 1.88, -3.235), "plastic", 0); s.box((2.10, .12, .10), (0, .54, -3.24), "steel", .02); s.patch(flat(False, -.26, .26, .49, .59), 1, 1, "plastic", .10, hexa("e9e7dd"), both=False)
    s.turned([(.02, -.42), (.24, -.42), (.27, -.38), (.27, .38), (.24, .42), (.02, .42)], (.74, .62, .85), "z", "chrome", 24); s.tube([(-.72, .55, 1.4), (-.72, .55, .2), (-.90, .50, .1)], .05, "steel", 10)
    s.box((1.7, .30, .50), (0, 2.72, 2.05), "paint", .10)
    more = [(e * .92, .46, z) for z in (2.1, -2.1) for e in (1, -1)]
    return s, more, wheel(.46, .27, "steel", hexa("c4c6c7"))

def tuktuk():
    s = Shape()
    lv = [(.28, 1.10, -1.26, .52, .10, .02), (.33, 1.20, -1.33, .60, .14, .03), (.55, 1.26, -1.35, .63, .20, .04), (.72, 1.20, -1.35, .63, .22, .04), (.86, 1.06, -1.35, .625, .20, .04), (.93, .94, -1.33, .61, .16, .03), (.95, .90, -1.31, .59, .14, .03)]
    s.tower(lv, [(.2, .2, 0, 1)], lambda p, b: "plastic" if b == 0 else "paint", floor=True, dome=.0, rows=(.8, .4))
    s.carve([(-.80, .25, .31, .58, .34)], [((1.5, .60, .98), (0, .72, .14)), ((1.06, .50, .62), (0, .92, -.60)), ((.26, .5, .5), (0, .20, 1.02))]); s.feel()
    s.lip(-.80, .25, .31, 0, math.pi, .5, "plastic", .012)
    red = hexa("7c2f3d"); black = hexa("26282b")
    s.box((1.10, .13, .46), (0, .74, -.62), "cloth", .05, tint=red, cuts=3); s.box((1.10, .52, .11), (0, 1.05, -.93), "cloth", .05, Matrix.Rotation(-.16, 4, "X"), red, 3); s.seat(0, .20, .60, .52, red, False)
    s.box((1.14, .03, 1.0), (0, .435, .14), "rubber", .005)
    # The canopy with its bows, and the windscreen
    s.tower([(1.70, .84, -1.36, .655, .12, .03), (1.73, .85, -1.37, .665, .12, .03), (1.80, .78, -1.33, .64, .14, .03), (1.86, .66, -1.24, .56, .16, .02)], [(0, 0, 0, 1)], lambda p, b: "cloth", dome=.05)
    for f in s.bm.faces:
        if f[s.k] == KINDS.index("cloth") and f.calc_center_median().y > 1.69: f[s.c] = black
    for e in (-1, 1):
        s.tube([(e * .60, .92, .92), (e * .59, 1.35, .80), (e * .60, 1.74, .70)], .022, "plastic", 8); s.tube([(e * .60, .94, -1.27), (e * .61, 1.74, -1.25)], .020, "plastic", 8); s.tube([(e * .62, .93, -.38), (e * .62, 1.74, -.34)], .016, "plastic", 8)
        s.tube([(e * .625, 1.15, -.38), (e * .625, 1.12, -1.25)], .013, "chrome", 6)
        s.tube([(e * .60, 1.26, .84), (e * .76, 1.30, .84)], .010, "plastic", 6); s.blob((e * .80, 1.32, .83), (.065, .055, .025), "plastic", seg=12); s.blob((e * .80, 1.32, .812), (.052, .043, .012), "chrome", hexa("dfe6ea"), 12)
        s.blob((e * .42, .70, 1.235), (.075, .075, .04), "chrome", seg=18); s.blob((e * .42, .70, 1.252), (.058, .058, .035), "lamp", seg=16); s.box((.07, .045, .03), (e * .52, .56, 1.21), "amber", .012)
        s.box((.09, .13, .03), (e * .50, .72, -1.355), "tail", .012); s.box((.09, .05, .032), (e * .50, .61, -1.355), "amber", .010)
    old = s.now(); q = [s.bm.verts.new(p) for p in ((-.57, .96, .905), (.57, .96, .905), (.57, 1.70, .715), (-.57, 1.70, .715))]; s.face(q); s.own(old, "glass")
    s.tube([(-.59, .95, .91), (.59, .95, .91)], .016, "plastic", 8); s.tube([(-.59, 1.71, .712), (.59, 1.71, .712)], .016, "plastic", 8); s.tube([(.10, 1.0, .915), (-.25, 1.35, .825)], .007, "plastic", 5)
    old = s.now(); q = [s.bm.verts.new(p) for p in ((-.40, 1.30, -1.28), (.40, 1.30, -1.28), (.40, 1.62, -1.275), (-.40, 1.62, -1.275))]; s.face(q); s.own(old, "glass"); s.box((1.2, .36, .02), (0, 1.10, -1.29), "cloth", 0, tint=black)
    guard(s, 0, .25, 1.02, .32, -.1, math.pi - .5, .17, "paint"); s.tube([(0, .30, 1.02), (0, .70, .86), (0, 1.02, .62)], .024, "plastic", 8)
    s.tube([(-.32, 1.03, .50), (-.12, 1.05, .62), (.12, 1.05, .62), (.32, 1.03, .50)], .014, "plastic", 8); [s.tube([(e * .20, 1.045, .575), (e * .33, 1.03, .495)], .021, "rubber", 10) for e in (-1, 1)]
    s.turned([(.02, -.02), (.055, -.015), (.055, .015), (.02, .02)], (0, 1.09, .60), (0, .8, -.6), "lens", 18)
    for i in range(6): s.box((.62, .018, .02), (0, .42 + i * .05, -1.352), "plastic", .005)
    s.box((.40, .10, .012), (0, .82, -1.36), "plastic", .003, tint=hexa("e9e7dd")); s.box((1.16, .07, .06), (0, .34, 1.20), "plastic", .02) if False else None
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
    s = Shape(); steel = hexa("8d9296"); dark = hexa("232528")
    pod(s, curve([(-.14, .72, .07, .05), (-.06, .755, .115, .085), (.12, .80, .155, .115), (.30, .80, .15, .12), (.42, .77, .09, .085), (.46, .75, .04, .04)], 14), "paint", n=20)
    s.turned([(.035, 0), (.035, .012), (.02, .02)], (0, .905, .20), "y", "chrome", 16); s.patch if False else None
    pod(s, curve([(-.92, .80, .06, .025), (-.80, .80, .11, .045), (-.45, .765, .13, .05), (-.16, .74, .10, .045), (-.08, .73, .07, .03)], 14), "cloth", dark, 16, 3)
    pod(s, curve([(-1.0, .80, .03, .02), (-.92, .76, .085, .045), (-.6, .70, .125, .07), (-.25, .65, .12, .08), (-.12, .62, .08, .05)], 12), "paint", n=16)
    for e in (-1, 1):
        s.tube([(e * .05, .70, .42), (e * .13, .58, .20), (e * .15, .36, .10), (e * .13, .26, -.10), (e * .12, .34, -.28)], .020, "plastic", 8); s.tube([(e * .10, .66, .0), (e * .12, .52, -.22), (e * .12, .34, -.28)], .018, "plastic", 8); s.tube([(e * .10, .68, -.15), (e * .10, .73, -.60)], .014, "plastic", 8)
        s.tube([(e * .115, .34, -.28), (e * .115, .31, -.68)], [.028, .020], "plastic", 8, tint=steel)
        s.tube([(e * .13, .42, -.52), (e * .115, .70, -.42)], .016, "chrome", 8); s.tube([(e * (.13 - .015 * i / 9) + math.cos(i * 2.1) * .026, .45 + i * .022, -.51 + i * .008 + math.sin(i * 2.1) * .026) for i in range(12)], .006, "paint", 5)
        s.tube([(e * .085, .31, .70), (e * .085, .62, .56)], .024, "chrome", 10, tint=steel); s.tube([(e * .085, .60, .57), (e * .085, .97, .405)], .018, "chrome", 10)
        s.tube([(e * .12, .30, -.10), (e * .24, .30, -.10)], .013, "rubber", 8); s.tube([(e * .12, .40, -.40), (e * .22, .42, -.42)], .011, "rubber", 8)
        s.tube([(e * .085, .80, .50), (e * .17, .80, .50)], .006, "plastic", 5); s.blob((e * .19, .80, .50), (.03, .022, .026), "amber", seg=10); s.tube([(e * .06, .74, -.92), (e * .14, .74, -.94)], .006, "plastic", 5); s.blob((e * .155, .74, -.94), (.026, .02, .024), "amber", seg=10)
        s.box((.03, .06, .05), (e * .085, .40, .63), "steel", .01)
    # Engine with cooling fins, exhaust and chain
    s.box((.24, .20, .30), (0, .34, -.02), "steel", .04, tint=steel); s.turned([(.02, -.15), (.085, -.145), (.095, -.12), (.095, .12), (.085, .145), (.02, .15)], (0, .34, -.06), "x", "steel", 22, steel)
    for i in range(8): s.box((.20 - .006 * abs(i - 3), .012, .19), (0, .455 + i * .024, .07 + i * .008), "steel", .003, Matrix.Rotation(-.25, 4, "X"), steel, 1)
    s.tube([(.06, .56, .20), (.09, .46, .30), (.10, .28, .27), (.13, .22, .05), (.15, .24, -.30)], .020, "chrome", 10); s.tube([(.155, .24, -.28), (.165, .30, -.55), (.175, .35, -.88)], [.030, .045, .040], "chrome", 14); s.tube([(.175, .35, -.87), (.176, .352, -.90)], .022, "plastic", 10)
    for y0, y1 in ((.385, .335), (.255, .285)): s.tube([(-.075, y0 - .02, -.14), (-.075, y1, -.68)], .008, "steel", 5)
    s.box((.05, .10, .18), (-.12, .55, -.12), "plastic", .02); s.tube([(0, .30, -.12), (.06, .12, -.10), (.13, .02, -.06)], .010, "steel", 6)
    guard(s, 0, .31, .70, .355, .35, math.pi - .35, .13, "paint"); guard(s, 0, .31, -.68, .365, .7, math.pi - .15, .17, "plastic")
    s.blob((0, .86, .55), (.095, .095, .085), "chrome", seg=20); s.blob((0, .86, .575), (.080, .080, .075), "lamp", seg=18)
    for x in (-.05, .05): s.turned([(.02, -.03), (.042, -.02), (.042, .012)], (x, .97, .47), (0, .8, -.6), "chrome", 16); s.turned([(.036, .012), (.036, .016)], (x, .97, .47), (0, .8, -.6), "lens", 16)
    s.box((.12, .05, .04), (0, .745, -.99), "tail", .015); s.box((.18, .11, .01), (0, .56, -1.0), "plastic", .003, Matrix.Rotation(-.3, 4, "X"), hexa("e9e7dd")); s.tube([(0, .70, -.97), (0, .54, -1.0)], .012, "plastic", 6)
    bars(s, .36, 1.02, .34); s.box((.20, .03, .05), (0, .965, .41), "steel", .01, tint=steel); looking(s, .20, 1.03, .40)
    return s, [(0, .31, .70), (0, .31, -.68)], bike_wheel(.31, .052, 0, "3c4044")

def scooter():
    s = Shape(); dark = hexa("232528"); seat = hexa("5a3a28")
    pod(s, curve([(-.92, .60, .05, .04), (-.84, .60, .13, .11), (-.6, .56, .175, .16), (-.35, .52, .17, .17), (-.18, .46, .13, .14), (-.12, .42, .08, .08)], 16), "paint", n=20)
    pod(s, curve([(-.80, .735, .09, .035), (-.70, .745, .135, .05), (-.40, .745, .14, .05), (-.15, .73, .11, .045), (-.08, .72, .06, .03)], 14), "cloth", seat, 16, 3)
    s.box((.34, .05, .56), (0, .285, .08), "paint", .02); s.box((.30, .012, .50), (0, .316, .08), "rubber", .004)
    for i in range(6): s.box((.28, .008, .02), (0, .325, -.12 + i * .08), "rubber", .003)
    # The shield in front of the legs, bent round
    old, rows = s.now(), []
    for k in range(13):
        t = k / 12; y = .27 + .66 * t; z = .36 + .16 * smooth([(0, 0), (.25, .75), (.6, 1), (1, .55)], t); w = smooth([(0, .14), (.2, .19), (.7, .205), (.93, .13), (1, .05)], t)
        rows.append([s.bm.verts.new((u * w, y, z - .075 * u * u)) for u in [-1 + i / 5 for i in range(11)]] + [s.bm.verts.new((u * w * .96, y, z - .075 * u * u - .02)) for u in [1 - i / 5 for i in range(11)]])
    for a, b in zip(rows, rows[1:]): s.strip(a, b, True)
    s.face(rows[0]); s.face(rows[-1]); s.own(old, "paint")
    pod(s, curve([(.30, 1.0, .05, .03), (.36, 1.0, .10, .055), (.44, .98, .095, .065), (.50, .96, .05, .04)], 10), "paint", n=16)
    s.blob((0, .965, .485), (.062, .056, .035), "chrome", seg=18); s.blob((0, .965, .495), (.052, .046, .032), "lamp", seg=16)
    s.turned([(.02, 0), (.045, .004), (.045, .012)], (0, 1.055, .37), (0, .9, -.4), "lens", 16)
    s.tube([(0, .24, .62), (.055, .28, .62), (.055, .46, .56), (0, .52, .52), (0, .95, .41)], .020, "chrome", 8); guard(s, 0, .24, .62, .29, .15, math.pi - .4, .15, "paint", .06)
    bars(s, .36, 1.02, .32, .01, .03); looking(s, .18, 1.04, .38)
    s.tube([(0, .24, -.62), (.10, .26, -.50), (.10, .32, -.20)], .03, "steel", 8); s.turned([(.02, 0), (.09, .01), (.10, .05), (.08, .10), (.02, .11)], (.06, .26, -.52), "x", "steel", 20); s.tube([(-.10, .24, -.35), (-.13, .22, -.55), (-.14, .27, -.86)], [.02, .045, .04], "chrome", 12)
    s.tube([(-.09, .24, -.62), (-.10, .50, -.66)], .016, "chrome", 8); s.box((.14, .06, .04), (0, .62, -.915), "tail", .018); s.box((.18, .11, .01), (0, .46, -.92), "plastic", .003, Matrix.Rotation(-.3, 4, "X"), hexa("e9e7dd"))
    for e in (-1, 1): s.blob((e * .15, .62, -.87), (.03, .025, .03), "amber", seg=10); s.blob((e * .13, .74, .50), (.028, .022, .022), "amber", seg=10); s.tube([(e * .12, .72, -.80), (e * .13, .80, -.92), (0, .81, -1.0)], .010, "chrome", 6)
    s.box((.34, .28, .30), (0, .95, -.98), "paint", .05, cuts=3); s.box((.35, .012, .31), (0, 1.0, -.98), "plastic", .004); s.box((.05, .04, .012), (0, .97, -1.135), "tail", .006)
    return s, [(0, .24, .62), (0, .24, -.62)], bike_wheel(.24, .048, 0, "c2c6c9", False)

def quad():
    s = Shape(); dark = hexa("232528")
    pod(s, curve([(-.12, .68, .10, .06), (.05, .74, .15, .09), (.35, .78, .17, .10), (.62, .74, .20, .08), (.86, .66, .20, .07), (.96, .60, .14, .05)], 16), "paint", n=20)
    pod(s, curve([(-.86, .74, .10, .035), (-.74, .755, .16, .055), (-.35, .745, .155, .06), (-.02, .74, .11, .05), (.04, .74, .07, .03)], 14), "cloth", dark, 16, 3)
    s.box((.32, .24, 1.0), (0, .46, 0), "steel", .05, tint=hexa("33363a")); s.box((.30, .22, .32), (0, .48, .02), "steel", .03, tint=hexa("84898d"))
    for i in range(6): s.box((.33, .010, .26), (0, .42 + i * .028, .02), "steel", .002, tint=hexa("9a9fa3"))
    for z in (-.62, .66):
        s.tube([(-.42, .31, z), (.42, .31, z)], .022, "steel", 8)
        for e in (-1, 1):
            guard(s, e * .46, .29, z, .39, .10, math.pi - .10, .34, "paint", .05); s.tube([(e * .14, .34, z - .10), (e * .40, .29, z), (e * .14, .34, z + .10)], .014, "plastic", 6); s.tube([(e * .32, .31, z), (e * .17, .60, z)], .016, "chrome", 8)
            s.tube([(e * (.32 - .15 * i / 11) + math.cos(i * 2.1) * .030, .33 + i * .022, z + math.sin(i * 2.1) * .030) for i in range(12)], .006, "amber", 5, tint=hexa("b5552e"))
    for z0, z1, y in ((.70, 1.02, .77), (-1.02, -.66, .80)):
        s.tube([(-.32, y, z0), (.32, y, z0), (.32, y, z1), (-.32, y, z1)], .013, "plastic", 8, True)
        for i in range(5): s.tube([(-.24 + i * .12, y, z0), (-.24 + i * .12, y, z1)], .009, "plastic", 6)
    for e in (-1, 1):
        s.box((.20, .025, .46), (e * .29, .33, .04), "plastic", .008); [s.box((.18, .012, .02), (e * .29, .35, -.12 + i * .08), "rubber", .002) for i in range(5)]
        s.blob((e * .24, .64, .93), (.075, .055, .05), "lens", seg=16); s.blob((e * .24, .64, .955), (.055, .040, .04), "lamp", seg=14); s.box((.10, .05, .03), (e * .24, .765, -1.03), "tail", .012)
    s.tube([(-.26, .46, 1.02), (-.20, .60, 1.06), (.20, .60, 1.06), (.26, .46, 1.02)], .016, "chrome", 8); s.tube([(-.26, .46, 1.02), (.26, .46, 1.02)], .018, "chrome", 8)
    s.tube([(.15, .44, -.10), (.20, .46, -.40), (.20, .50, -.92)], [.022, .045, .042], "chrome", 12)
    s.tube([(0, .60, .52), (0, 1.0, .40)], .020, "plastic", 8); bars(s, .36, 1.02, .36, .02, .05); s.box((.16, .06, .06), (0, 1.03, .42), "plastic", .02); s.box((.10, .005, .04), (0, 1.062, .405), "lens", 0)
    return s, [(e * .46, .29, z) for z in (.66, -.62) for e in (1, -1)], wheel(.29, .24, "steel", hexa("3a3d41"))

def bicycle():
    """The frame, with the wheels beside it. The pedals turn by themselves in the game."""
    s = Shape(); crank, sad, head = Vector((0, .26, -.06)), Vector((0, .56, -.16)), Vector((0, .60, .28)); back = Vector((0, .24, -.42)); fr = Vector((0, .24, .42)); brown = hexa("6a4228")
    low = head - Vector((0, .075, -.018)); st = sad - Vector((0, .07, -.02))
    for a, b, r in ((crank, st, .0155), (crank, low, .0175), (st, head - Vector((0, .02, 0)), .015), (low - Vector((0, .02, -.005)), head + Vector((0, .02, -.004)), .019)): s.tube([a, b], r, "paint", 12)
    for e in (-1, 1):
        for a in (crank, st): s.tube([a + Vector((e * .012, 0, 0)), (a + back) / 2 + Vector((e * .036, 0, 0)), back + Vector((e * .040, 0, 0))], [.009, .009, .007], "paint", 8)
        s.tube([low + Vector((e * .026, -.012, .006)), fr + Vector((e * .036, .16, -.055)), fr + Vector((e * .038, .03, -.008)), fr + Vector((e * .038, 0, 0))], [.011, .011, .008, .007], "paint", 8)
        s.box((.012, .03, .03), back + Vector((e * .042, 0, 0)), "steel", .004); s.turned([(.008, 0), (.012, .003), (.006, .010)], back + Vector((e * .046, 0, 0)), (e, 0, 0), "chrome", 10); s.turned([(.008, 0), (.012, .003), (.006, .010)], fr + Vector((e * .042, 0, 0)), (e, 0, 0), "chrome", 10)
        s.tube([(e * .05, .50, -.60), (e * .045, .24, -.42)], .005, "steel", 6)
    s.box((.075, .02, .03), low + Vector((0, -.014, .006)), "paint", .008); s.tube([sad - Vector((0, .09, -.027)), sad + Vector((0, .005, 0))], .0125, "chrome", 10)
    pod(s, curve([(-.285, .588, .035, .012), (-.26, .592, .072, .022), (-.20, .592, .076, .024), (-.12, .590, .040, .022), (-.05, .588, .022, .018), (-.025, .584, .012, .010)], 14), "cloth", brown, 16)
    for e in (-1, 1): s.tube([(e * .05 + math.cos(i * 1.7) * .012, .545 + i * .003, -.245 + math.sin(i * 1.7) * .012) for i in range(12)], .003, "chrome", 4)
    s.tube([head, head + Vector((0, .10, -.02))], .011, "chrome", 8); s.tube([(0, .70, .262), (0, .715, .30)], .012, "chrome", 8)
    s.tube([(-.22, .72, .23), (-.17, .725, .245), (-.08, .72, .295), (0, .715, .30), (.08, .72, .295), (.17, .725, .245), (.22, .72, .23)], .0095, "chrome", 8)
    for e in (-1, 1): s.tube([(e * .15, .725, .25), (e * .23, .72, .227)], .014, "cloth", 10, tint=brown); s.tube([(e * .12, .715, .29), (e * .16, .705, .275), (e * .21, .70, .262)], .004, "chrome", 5); s.tube([(e * .11, .715, .29), (e * .05, .70, .36), (0, .56, .34)], .003, "plastic", 4)
    s.turned([(.004, 0), (.018, .003), (.016, .012), (.004, .018)], (.10, .735, .285), "y", "chrome", 14)
    guard(s, 0, .24, .42, .262, .25, math.pi - .1, .046, "chrome", .012); guard(s, 0, .24, -.42, .262, .75, math.pi + .35, .046, "chrome", .012)
    # Chain with its cover, rack, lamp and basket
    s.turned([(.012, .030), (.052, .030), (.052, .034), (.012, .034)], crank, "x", "steel", 24)
    s.turned([(.006, .030), (.022, .030), (.022, .036), (.006, .036)], back, "x", "steel", 16)
    for y in (1, -1): s.tube([crank + Vector((.032, y * .052, 0)), back + Vector((.032, y * .022, 0))], .0035, "steel", 5)
    s.slab([(.0, .325), (-.40, .275), (-.40, .262), (.0, .305)], .036, .042, "paint", .002)
    s.tube([(-.05, .50, -.60), (-.05, .50, -.26), (.05, .50, -.26), (.05, .50, -.60)], .006, "steel", 6, True); [s.tube([(-.05, .50, -.32 - i * .07), (.05, .50, -.32 - i * .07)], .004, "steel", 5) for i in range(4)]
    s.blob((0, .50, .455), (.030, .030, .030), "chrome", seg=14); s.blob((0, .50, .468), (.025, .025, .024), "lamp", seg=12); s.box((.045, .035, .015), (0, .485, -.610), "tail", .006)
    wick = hexa("a98a5c"); y0, y1 = .56, .70
    for k in range(7):
        t = k / 6; y = y0 + (y1 - y0) * t; w, d = .095 + .025 * t, .065 + .02 * t
        s.tube([(math.copysign(abs(math.cos(a)) ** .5, math.cos(a)) * w, y, .425 + math.copysign(abs(math.sin(a)) ** .5, math.sin(a)) * d) for a in [math.tau * i / 28 for i in range(28)]], .0045 if k < 6 else .008, "cloth", 5, True, wick)
    for i in range(22):
        a = math.tau * i / 22; c, q = math.copysign(abs(math.cos(a)) ** .5, math.cos(a)), math.copysign(abs(math.sin(a)) ** .5, math.sin(a)); s.tube([(c * .095, y0, .425 + q * .065), (c * .12, y1, .425 + q * .085)], .0035, "cloth", 4, tint=wick)
    s.box((.17, .006, .115), (0, y0, .425), "cloth", 0, tint=wick)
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
PEOPLE = {"car": (.343, .44, -.02, .36, .88, .37, .95), "sport": (.333, .30, -.20, .34, .74, .25, .82, -.34), "pickup": (.353, .62, .12, .37, 1.06, .49, .95), "van": (.397, .66, .50, .42, 1.16, .87), "truck": (.456, .98, 2.02, .42, 1.38, 2.37), "bus": (.62, 1.05, 3.65, .62, 1.34, 3.98), "tuktuk": (0, .60, .20, 0, 1.0, .53)}
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
def make(name, folder):
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)
    s, places, w = ALL[name]()[:3]
    n = len(s.bm.faces); obs = finish(s, "body"); ws = finish(w, "wheel", split=False)
    more = finish(driver(*PEOPLE[name]), "driver", split=False) if name in PEOPLE else []
    for i, (x, y, z) in enumerate(places):
        q = ws[0].copy(); q.name = "wheel%d" % i; bpy.context.collection.objects.link(q); q.location = (x, -z, y)
        if x < 0: q.rotation_euler = (0, 0, math.pi)
        more.append(q)
    bpy.data.objects.remove(ws[0])
    bpy.ops.export_scene.gltf(filepath=folder + "/" + name + ".glb", export_format="GLB", export_yup=True, export_apply=True, export_vertex_color="ACTIVE", export_texcoords=False)
    return {o.name: len(o.data.polygons) for o in obs + more[:2]}
if __name__ == "__main__" and "--" in sys.argv:
    a = sys.argv[sys.argv.index("--") + 1:]; reset()
    for n in (a[2:] or ALL): print(n, make(n, a[0]))
