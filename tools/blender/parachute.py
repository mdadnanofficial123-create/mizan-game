"""The parachute: canopy of nine cells, lines, slider and the pack on the back. Own work.

blender -b --python tools/blender/parachute.py -- <folder for parachute.glb> [file.blend]

The open canopy is the basis. The other shapes are shape keys that the game blends one into the next:
packed -> streamed (lines tight, cloth still a sausage) -> half (middle cells full, slider half way) -> basis.
flutter_a and flutter_b shake the cloth, brake_l and brake_r pull the back edge down, flat is the cloth lying on the ground.
The origin is the middle between the straps on the shoulders. Game axes: +Y up, +Z ahead, +X the left of who hangs in it.
"""
import math, sys, random
import bpy
from mathutils import Vector

CELLS, SUB, SPAN, CHORD, LONG, RISER = 9, 6, 7.4, 2.75, 5.5, .20
TOP = [(0, .10), (.015, .19), (.05, .28), (.11, .355), (.19, .395), (.30, .40), (.42, .37), (.55, .31), (.68, .235), (.80, .155), (.91, .075), (1, .012)]
LOW = [(1, 0), (.86, .004), (.70, .008), (.52, .008), (.36, .004), (.20, 0), (.09, -.006), (.02, .012)]
RED, CREAM, SEAM, DARK = (.66, .055, .035, 1), (.88, .84, .74, 1), (.42, .035, .025, 1), (.035, .04, .05, 1)
STEEL, WEB, LINE = (.55, .56, .58, 1), (.10, .11, .12, 1), (.72, .70, .62, 1)
rng = random.Random(7)
smooth = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(max(0, min(1, (x - a) / (b - a))))
B = lambda p: Vector((p[0], -p[2], p[1]))  # Game axes to Blender's.
SHAPES = ["open", "packed", "streamed", "half", "flutter_a", "flutter_b", "brake_l", "brake_r", "flat"]
# How it is at each moment: (half the bow, part of the width, part of the depth, length of the lines, how full, how high the slider is from 0 to 1)
STATE = {"open": (.60, 1, 1, LONG, 1, .0), "packed": (.05, .045, .10, .12, 0, 1), "streamed": (.05, .075, .20, LONG, 0, 1), "half": (.40, .50, .80, LONG, .62, .55)}
WAVES = [(rng.uniform(4, 9), rng.uniform(2, 6), rng.uniform(0, 6)) for _ in range(12)]

def crumple(u, t, seed):
    """Folds in cloth that nothing holds open."""
    return sum(math.sin(u * a * 3 + t * b * 2 + c + seed) for a, b, c in WAVES[:6]) / 6

def cloth(state, u, inner, t, high, top):
    """A point of the canopy. u from -1 to 1 across, t from 0 (front) to 1 (back) along."""
    kind = state if state in STATE else ("flat" if state == "flat" else "open")
    if kind == "flat":
        x = u * SPAN * .47; fold = crumple(u, t, 0)
        return Vector((x + .10 * crumple(t, u, 3), -1.35 + .05 + .10 * abs(fold) + (.05 if top else 0), 2.6 + (.4 - t) * CHORD * .9 + .16 * crumple(u, t, 5)))
    half, wide, deep, long, full, _ = STATE[kind]
    a = u * half; r = SPAN * wide * .5 / half
    swell = max(0., min(1., full * 1.9 - abs(u) * .9)) if kind != "open" else 1
    at = Vector((math.sin(a) * r, long + (math.cos(a) - 1) * r * .92, 0)); up = Vector((math.sin(a), math.cos(a), 0))
    belly = 1 + (.24 if top else -.10) * (1 - inner)  # Between the ribs the air pushes the cloth out.
    h = high * (.30 + .70 * swell) * (belly if high > .02 else 1) - (.035 * (1 - inner) * swell if not top else 0)
    p = at + up * h + Vector((0, 0, (.36 - t) * CHORD * deep * (1 - .10 * u * u)))
    loose = 1 - swell
    if loose > 0:
        p += Vector((.10 * crumple(u, t, 1), .22 * crumple(t, u, 2), .12 * crumple(u, t, 4))) * loose * (.35 if kind == "packed" else 1) * (.5 + wide)
    k = .055 + .06 * t
    if state == "flutter_a": p += up * k * math.sin(t * 7 + u * 9) + Vector((.02 * math.sin(u * 14), 0, 0))
    if state == "flutter_b": p += up * k * math.cos(t * 8 - u * 11) + Vector((0, 0, .03 * math.cos(u * 12)))
    for key, side in (("brake_l", 1), ("brake_r", -1)):
        if state == key: p -= up * .62 * smooth(.55, 1, t) * smooth(-.15, .9, u * side); p += Vector((0, 0, .18 * smooth(.6, 1, t) * smooth(-.15, .9, u * side)))
    return p

def slider(state, side, front):
    kind = state if state in STATE else "open"; s = STATE[kind]; low, high = .62, s[3] - .16
    y = low + (high - low) * s[5]; w = .19 + .17 * math.sin(math.pi * min(1, s[5] + .12)) if kind != "packed" else .10
    if state == "flat": return Vector((side * .3 + .2, -1.30, .9 + front * .2))
    return Vector((side * w, y, front * w * .8))

class Mesh:
    def __init__(s): s.p = {k: [] for k in SHAPES}; s.f = []; s.c = []; s.m = []; s.smooth = []
    def vert(s, how):
        for k in SHAPES: s.p[k].append(B(how(k)))
        return len(s.p["open"]) - 1
    def face(s, v, colour, mat=0, soft=True): s.f.append(v); s.c.append(colour); s.m.append(mat); s.smooth.append(soft)
    def tube(s, ends, r, colour, mat=1, sides=4, soft=True):
        """ends: functions of the shape, one for each point of the line. Every shape keeps its own cross-section."""
        rings = []
        for i, e in enumerate(ends):
            ring = []
            for j in range(sides):
                def how(k, i=i, j=j):
                    a, b = ends[max(0, i - 1)](k), ends[min(len(ends) - 1, i + 1)](k); d = (b - a); d = d.normalized() if d.length > 1e-6 else Vector((0, 1, 0))
                    x = d.cross(Vector((.13, .1, 1))).normalized(); y = d.cross(x)
                    return ends[i](k) + (x * math.cos(math.tau * j / sides) + y * math.sin(math.tau * j / sides)) * r
                ring.append(s.vert(how))
            rings.append(ring)
        for a, b in zip(rings, rings[1:]):
            for j in range(sides): s.face([a[j], a[(j + 1) % sides], b[(j + 1) % sides], b[j]], colour, mat, soft)
    def build(s, name, mats, keys=True):
        me = bpy.data.meshes.new(name); me.from_pydata(s.p["open"], [], s.f); ob = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(ob)
        for m in mats: me.materials.append(m)
        col = me.color_attributes.new("Color", "FLOAT_COLOR", "CORNER"); i = 0
        for f, c, m, q in zip(me.polygons, s.c, s.m, s.smooth):
            f.material_index = m; f.use_smooth = q
            for l in f.loop_indices: col.data[l].color = c
        if keys:
            ob.shape_key_add(name="Basis")
            for k in SHAPES[1:]:
                sk = ob.shape_key_add(name=k, from_mix=False)
                for v, p in zip(sk.data, s.p[k]): v.co = p
        return ob

def material(name, rough, metal=0., two=False):
    m = bpy.data.materials.new(name); m.use_nodes = True; m.use_backface_culling = not two
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED"); b.inputs["Roughness"].default_value = rough; b.inputs["Metallic"].default_value = metal
    a = m.node_tree.nodes.new("ShaderNodeVertexColor"); a.layer_name = "Color"; m.node_tree.links.new(a.outputs["Color"], b.inputs["Base Color"])
    return m

def canopy(mats):
    """Three parts that move with the same shape keys: the cloth, the lines with the brakes, and the slider."""
    m = Mesh(); cords = Mesh(); steps = CELLS * SUB; ring = [(t, h, True) for t, h in TOP] + [(t, h, False) for t, h in LOW]; rows = []
    for i in range(steps + 1):
        u = i / steps * 2 - 1; x = (i % SUB) / SUB; inner = abs(2 * x - 1) ** 1.6 if i % SUB else 1.
        rows.append([m.vert(lambda k, t=t, h=h, top=top: cloth(k, u, inner, t, h, top)) for t, h, top in ring])
    n = len(ring)
    for i in range(steps):
        cell = i // SUB; colour = RED if cell % 2 == 0 else CREAM
        for j in range(n - 1):  # Not from the last to the first: there the cells are open and take the air in.
            edge = j in (0, 10, 11, n - 2)
            m.face([rows[i][j], rows[i + 1][j], rows[i + 1][j + 1], rows[i][j + 1]], SEAM if edge and colour == RED else ((.66, .62, .53, 1) if edge else colour))
    for i in range(0, steps + 1, SUB):  # The ribs between the cells, seen from the front through the openings.
        for j in range(8): m.face([rows[i][j], rows[i][j + 1], rows[i][n - 2 - j], rows[i][n - 1 - j]] if j + 1 < n - 2 - j else [rows[i][j], rows[i][j + 1], rows[i][n - 1 - j]], (.74, .70, .62, 1), 0, False)
    for side, i in ((-1, 0), (1, steps)):  # Small walls of cloth at both ends keep the air under it.
        u = side
        def flap(k, t):
            p = cloth(k, u, 1, t, 0, False); a = STATE[k][0] if k in STATE else (.6 if k != "flat" else 0)
            return p + (Vector((side * math.sin(a) * -.25, -.42 * (1 if k not in ("packed", "streamed") else .3), 0)) if k != "flat" else Vector((side * .25, 0, 0)))
        low = [m.vert(lambda k, t=t: flap(k, t)) for t, _ in LOW[1:7]]
        for j in range(5): m.face([rows[i][len(TOP) + 1 + j], rows[i][len(TOP) + 2 + j], low[j + 1], low[j]], RED)
    # Lines: four rows from front to back at every rib, two by two into one, through the corners of the slider to the straps.
    for side in (-1, 1):
        ribs = [i for i in range(0, steps + 1, SUB) if (i / steps * 2 - 1) * side > 0]
        for q, row in enumerate((.04, .30, .58, .84)):
            front = 1 if q < 2 else -1
            strap = lambda k, side=side, front=front, q=q: Vector((side * (RISER + .006 * (q % 2)), 0, .05 * front))
            ring_ = lambda k, side=side, front=front: slider(k, side, front)
            cords.tube([lambda k, f=strap: f(k).lerp(Vector((side * RISER * .9, .36, .045 * front)), 0) , lambda k: Vector((side * RISER * .97, .22, .045 * front)) if k != "flat" else Vector((side * .24, -.55, .3)), ring_], .0045, LINE, 1, 4)
            for i in ribs:
                u = i / steps * 2 - 1
                end = lambda k, u=u, row=row: cloth(k, u, 1, row, 0, False)
                mid = lambda k, e=end, r=ring_: r(k).lerp(e(k), .5) - Vector((0, .0 if k != "half" else .03, 0))
                cords.tube([ring_, mid, end], .0028, LINE, 1, 3)
        # The brake: from the hand to a fan along the back edge.
        hand = lambda k, side=side: Vector((side * (RISER + .06), .47 if k != ("brake_l" if side > 0 else "brake_r") else .02, .07)) if k != "flat" else Vector((side * .3, -1.0, .4))
        fork = lambda k, side=side: slider(k, side, -1).lerp(cloth(k, side * .55, 1, 1, 0, False), .62)
        cords.tube([hand, lambda k, side=side: slider(k, side, -1), fork], .0032, (.62, .55, .20, 1), 1, 3)
        for u in (.25, .5, .78, .97): cords.tube([fork, lambda k, u=u, side=side: cloth(k, side * u, 1, 1, .012, False)], .0025, (.62, .55, .20, 1), 1, 3)
        cords.tube([lambda k, h=hand: h(k) + Vector((-.045, 0, 0)), lambda k, h=hand: h(k) + Vector((0, -.05, 0)), lambda k, h=hand: h(k) + Vector((.045, 0, 0)), lambda k, h=hand: h(k) + Vector((0, .03, 0)), lambda k, h=hand: h(k) + Vector((-.045, 0, 0))], .008, (.75, .55, .08, 1), 1, 5)
    # The slider: a square of cloth with a hem and four steel rings.
    square = Mesh(); grid = []
    for a in range(7):
        grid.append([square.vert(lambda k, a=a, b=b: slider(k, -1, -1).lerp(slider(k, 1, -1), a / 6).lerp(slider(k, -1, 1).lerp(slider(k, 1, 1), a / 6), b / 4) + Vector((0, .07 * math.sin(math.pi * a / 6) * math.sin(math.pi * b / 4), 0))) for b in range(5)])
    for a in range(6):
        for b in range(4): square.face([grid[a][b], grid[a + 1][b], grid[a + 1][b + 1], grid[a][b + 1]], (.60, .05, .035, 1) if a in (0, 5) or b in (0, 3) else (.80, .76, .66, 1))
    for x in (-1, 1):
        for z in (-1, 1): square.tube([lambda k, i=i, x=x, z=z: slider(k, x, z) + Vector((.022 * math.cos(math.tau * i / 8), 0, .022 * math.sin(math.tau * i / 8))) for i in range(9)], .005, STEEL, 2, 5)
    return [m.build("canopy", mats), cords.build("lines", mats), square.build("slider", mats)]

def pack(mats):
    """On the back and over the shoulders. The origin is the same, so it hangs on the chest of whoever jumps."""
    m = Mesh()
    def rounded(cx, cy, cz, w, h, d, colour, mat, seg=22, n=9):
        rows = []
        for i in range(n):
            a = math.pi * i / (n - 1) - math.pi / 2; row = []
            for j in range(seg):
                b = math.tau * j / seg; p = lambda v, e: math.copysign(abs(v) ** e, v)
                x, z = p(math.cos(b), .45) * p(math.cos(a), .35), p(math.sin(b), .55) * p(math.cos(a), .35)
                q = Vector((cx + x * w / 2, cy + p(math.sin(a), .55) * h / 2, cz + z * d / 2)); row.append(m.vert(lambda k, q=q: q))
            rows.append(row)
        for a, b in zip(rows, rows[1:]):
            for j in range(seg): m.face([a[j], a[(j + 1) % seg], b[(j + 1) % seg], b[j]], colour, mat)
    still = lambda *p: (lambda k: Vector(p))
    rounded(0, -.24, -.235, .33, .47, .15, DARK, 0); rounded(0, -.10, -.305, .25, .17, .06, (.45, .04, .03, 1), 0); rounded(0, -.33, -.305, .25, .22, .06, (.06, .07, .085, 1), 0)
    for y in (-.02, -.20, -.44): m.tube([still(-.13, y, -.30), still(0, y, -.342), still(.13, y, -.30)], .007, (.75, .70, .60, 1), 0, 5)
    m.tube([still(.165, -.42, -.25), still(.19, -.45, -.24), still(.17, -.47, -.25)], .012, (.75, .10, .05, 1), 0, 6)
    for s in (-1, 1):
        def web(points, w=.021, colour=WEB):
            pts = [Vector(p) for p in points]; rows = []
            for i, q in enumerate(pts):
                d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized(); x = Vector((1, 0, 0)); x = (x - d * x.dot(d)).normalized(); y = d.cross(x)
                rows.append([m.vert(lambda k, v=q + x * a * w + y * b * .003: v) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
            for a, b in zip(rows, rows[1:]):
                for j in range(4): m.face([a[j], a[(j + 1) % 4], b[(j + 1) % 4], b[j]], colour, 0, False)
        x = s * .125
        web([(x, -.06, -.19), (x, .025, -.13), (x, .055, -.06), (x, .055, .03), (x, .02, .10), (x, -.05, .150), (x, -.13, .176), (x * 1.03, -.21, .182), (x * 1.12, -.32, .165), (x * 1.38, -.42, .08), (x * 1.42, -.44, -.08), (x * 1.1, -.42, -.18)])
        web([(x, .045, -.05), (s * .16, .04, 0), (s * RISER, 0, 0)], .018)
        m.tube([still(x + .026 * math.cos(math.tau * i / 10), -.03 + .026 * math.sin(math.tau * i / 10), .158) for i in range(11)], .004, STEEL, 2, 5)
    m.tube([still(-.125, -.13, .180), still(0, -.135, .186), still(.125, -.13, .180)], .011, WEB, 0, 6)
    m.tube([still(-.03, -.135, .190), still(.03, -.135, .190)], .016, STEEL, 2, 6)
    return m.build("pack", mats, False)

if __name__ == "__main__" and "--" in sys.argv:
    a = sys.argv[sys.argv.index("--") + 1:]; bpy.ops.wm.read_factory_settings(use_empty=True)
    mats = [material("cloth", .72, 0, True), material("line", .6), material("steel", .3, 1.)]
    made = canopy(mats) + [pack(mats)]
    bpy.ops.export_scene.gltf(filepath=a[0] + "/parachute.glb", export_format="GLB", export_yup=True, export_apply=False, export_vertex_color="ACTIVE", export_texcoords=False, export_morph=True, export_morph_normal=True, export_animations=False)
    if len(a) > 1: bpy.ops.wm.save_as_mainfile(filepath=a[1], compress=True)
    print("MADE", [(o.name, len(o.data.vertices), len(o.data.polygons)) for o in made])
