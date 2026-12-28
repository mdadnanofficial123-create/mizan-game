"""Cuts the vehicles of vehicles.py into the parts that open and come off: doors, bonnet, boot, bumpers and mirrors.
blender -b --factory-startup -P vehicle_parts.py -- <folder> [names]
Writes <name>_parts.glb. A vehicle is drawn as one piece (<name>.glb) until something opens or breaks, so that the speed stays.
Each part turns about its own origin: doors at the front edge, the bonnet at the windscreen, the boot at the rear window."""
import bpy, bmesh, sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import vehicles as V
from mathutils import Matrix

# Boxes in metres of the game: x to the left side of the vehicle, y up, z to the front. (y0, y1, z0, z1)
CUTS = {
    "car": {"door_f": (.27, 1.42, -.17, .86), "door_r": (.27, 1.42, -1.00, -.17), "bonnet": (.70, 1.2, 1.20, 2.10, .74), "boot": (.80, 1.2, -2.34, -1.72, .70), "bumper_f": (.1, .60, 2.02, 3), "bumper_r": (.1, .60, -3, -2.02)},
    "sport": {"door_f": (.25, 1.25, -.52, .60), "bonnet": (.60, 1.1, 1.06, 2.02, .72), "boot": (.75, 1.2, -2.24, -1.55, .68), "bumper_f": (.08, .52, 1.95, 3), "bumper_r": (.08, .52, -3, -1.95)},
    "pickup": {"door_f": (.45, 1.78, .02, 1.17), "bonnet": (.95, 1.4, 1.42, 2.44, .76), "boot": (.62, 1.25, -2.8, -2.56, .74), "bumper_f": (.1, .72, 2.36, 3), "bumper_r": (.1, .62, -3, -2.42)},
    "van": {"door_f": (.32, 1.80, .30, 1.42), "door_s": (.32, 1.80, -.92, .24), "bonnet": (.92, 1.4, 1.80, 2.36, .74), "boot": (.42, 1.86, -2.6, -2.36, .82), "bumper_f": (.1, .62, 2.12, 3), "bumper_r": (.1, .56, -3, -2.12)},
    "truck": {"door_f": (.74, 2.32, 1.88, 2.74), "bumper_f": (.1, .74, 3.0, 4)},
    "bus": {"bumper_f": (.1, .62, 4.2, 6), "bumper_r": (.1, .62, -6, -4.2)},
}

def cut(ob, planes):
    """New edges along the planes, so that no part has a torn rim. Colours go on over the cut."""
    bm = bmesh.new(); bm.from_mesh(ob.data)
    for co, no, inside in planes:
        fs = [f for f in bm.faces if inside(f.calc_center_median())]
        geom = list({v for f in fs for v in f.verts}) + list({e for f in fs for e in f.edges}) + fs
        bmesh.ops.bisect_plane(bm, geom=geom, dist=1e-4, plane_co=co, plane_no=no)
    bm.to_mesh(ob.data); bm.free()

def game(v): return v.x, v.z, -v.y

def split(kind, obs):
    pts = [game(v.co) for o in obs for v in o.data.vertices]
    wide = {}  # How far out the skin reaches at each height, without the mirrors.
    for x, y, z in pts:
        k = int(y * 10); wide.setdefault(k, []).append(abs(x))
    skin = lambda y: sorted(wide.get(int(y * 10), [1]))[int(len(wide.get(int(y * 10), [1])) * .97)]
    boxes = []
    for name, b in CUTS[kind].items():
        if name.startswith("door"):
            sides = (1, -1) if name != "door_s" else (-1,)
            for s in sides: boxes.append((name + ("l" if s > 0 else "r"), s, b))
        else: boxes.append((name, 0, b))
    least = lambda y: min(skin(y - .1), skin(y), skin(y + .1))
    def inside(bm):
        """The faces of seats, dashboard and all else that lies within the skin: no part of a door, however near."""
        bm.verts.ensure_lookup_table(); seen, out = set(), set()
        for v in bm.verts:
            if v in seen: continue
            group, edge = [], [v]; seen.add(v)
            while edge:
                a = edge.pop(); group.append(a)
                for e in a.link_edges:
                    o = e.other_vert(a)
                    if o not in seen: seen.add(o); edge.append(o)
            if max(abs(a.co.x) / skin(a.co.z) for a in group) < .93: out |= {f for a in group for f in a.link_faces}
        return out
    def belongs(p, n, name, s, b):
        x, y, z = p
        if not (b[0] <= y <= b[1] and b[2] <= z <= b[3]): return False
        if s:  # With the shoulder under the window: it swings with the door. Roof and wheel arches stay where they are.
            up = y - (b[0] + (b[1] - b[0]) * .54)
            near = x * s > max(.45, least(y) * .74)
            if -.15 < up < .17: return near
            # Above that the sides lean in. What looks to the side is the door, what looks up or ahead is roof and windscreen.
            return x * s > max(.45, skin(y) * .90) and (up < 0 or abs(n[0]) > .3 or abs(n[1]) < .5) or (up > 0 and near and n[0] * s > .55)
        if name in ("bonnet", "boot"):
            if abs(x) > b[4]: return False
            return n[1] > .35 or (name == "boot" and n[2] < -.25) or (kind == "van" and name == "bonnet" and n[2] > .2)
        return True
    for ob in obs:
        planes = []
        for name, s, b in boxes:
            near = lambda c, s=s, b=b: (lambda x, y, z: (x * s > .45 if s else True) and b[0] - .7 < y < b[1] + .7 and b[2] - .7 < z < b[3] + .7)(*game(c))
            for y in b[:2]: planes.append(((0, 0, y), (0, 0, 1), near))
            for z in b[2:4]: planes.append(((0, -z, 0), (0, 1, 0), near))
            if len(b) > 4:
                for x in (b[4], -b[4]): planes.append(((x, 0, 0), (1, 0, 0), near))
        cut(ob, planes)
    out = []
    # The mirrors are whatever stands out beyond the skin near the windscreen.
    def part_of(c, n):
        for name, s, b in boxes:
            if belongs(c, n, name, s, b): return name
        return "body"
    for ob in obs:
        glass = ob.name.endswith("_glass"); bm = bmesh.new(); bm.from_mesh(ob.data); groups = {}
        hidden = set() if glass else inside(bm)
        for f in bm.faces:
            x, y, z = game(f.calc_center_median()); n = game(f.normal); part = part_of((x, y, z), n)
            groups.setdefault("body" if part.startswith("door") and f in hidden else part, []).append(f.index)
        bm.free()
        for name, faces in groups.items():
            q = ob.copy(); q.data = ob.data.copy(); q.name = name + ("_glass" if glass else ""); bpy.context.collection.objects.link(q)
            keep = set(faces); bm = bmesh.new(); bm.from_mesh(q.data); bm.faces.ensure_lookup_table()
            bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.index not in keep], context="FACES"); bm.to_mesh(q.data); bm.free()
            if not glass and name.startswith("door"): line_door(q, 1 if name.endswith("l") else -1, next(b for nm, s, b in boxes if nm == name))
            if not glass and name == "body": jambs(q, boxes)
            hinge = next(((s, b) for nm, s, b in boxes if nm == name), None)
            if hinge:
                s, b = hinge; me = q.data; xs = [abs(v.co.x) for v in me.vertices]
                if s: at = (s * skin(b[0] + .4) * .985, 0, b[3])
                elif name == "bonnet": at = (0, max(v.co.z for o in [q] for v in me.vertices), b[2])
                elif name == "boot" and kind == "pickup": at = (0, b[0], sum(v.co.y for v in me.vertices) / -len(me.vertices))
                elif name == "boot": at = (0, max(v.co.z for v in me.vertices), b[3])
                else: at = (0, .4, (b[2] if b[3] > 2.9 and b[2] > 0 else b[3]))
                if glass: at = PLACE.get(name, at)
                PLACE.setdefault(name, at)
                x, y, z = at
                for v in me.vertices: v.co.x -= x; v.co.y += z; v.co.z -= y
                q.location = (x, -z, y)
            out.append(q)
    if "bonnet" in CUTS[kind]:  # Something has to lie under it.
        b = CUTS[kind]["bonnet"]; s = V.Shape() if hasattr(V, "Shape") else None
        if s:
            s.box((b[4] * 1.7, .22, (b[3] - b[2]) * .8), (0, b[0] - .16, (b[2] + b[3]) / 2), "plastic", .02); s.box((.5, .16, .42), (.05, b[0] - .02, (b[2] + b[3]) / 2), "steel", .03, tint=V.hexa("6d7072"))
            s.box((.24, .17, .18), (-.45, b[0] - .03, b[2] + .22), "plastic", .01); s.tube([(.3, b[0] + .03, b[2] + .1), (.35, b[0] + .06, b[2] + .4), (.1, b[0] + .07, b[3] - .2)], .03, "plastic", 8)
            out += V.finish(s, "engine", split=False)
    return out

THICK = .075  # A door, below the window. The frame round the window is half of that.
TRIM, FRAME = "2b2d31", "3a3d42"

def paint(bm, faces, tint, kind="plastic"):
    lay = bm.loops.layers.float_color.get("Color")
    c = (*V.hexa(tint), (V.KINDS.index(kind) * 16 + 8) / 255)
    for f in faces:
        for l in f.loops: l[lay] = c

def rims(bm, wanted):
    """The open edges of a sheet that `wanted` picks, without those of small things that lie on it."""
    return [e for e in bm.edges if len(e.link_faces) == 1 and wanted(e)]

def line_door(q, side, b):
    """A cut-out sheet becomes a door: it gets a rim all round, an inner side with an armrest, a pull, a pocket and a loudspeaker."""
    bm = bmesh.new(); bm.from_mesh(q.data); 
    outer = list(bm.faces); belt = b[0] + (b[1] - b[0]) * .52
    deep = lambda v: THICK if v.co.z < belt else THICK * .5
    got = bmesh.ops.duplicate(bm, geom=outer + list({e for f in outer for e in f.edges}) + list({v for f in outer for v in f.verts}))
    twin = {}
    for k, v in got["vert_map"].items():
        if isinstance(k, bmesh.types.BMVert) and k.is_valid: twin[k] = v
    mine = {v for f in outer for v in f.verts}
    inner = [g for g in got["geom"] if isinstance(g, bmesh.types.BMFace)]
    paired = [(v, twin[v]) for v in mine if v in twin]
    # What stands out on the outside, the handle and the mirror, has no place on the inside: there the sheet is smoothed.
    wide = {}
    for v in mine: wide.setdefault(round(v.co.z, 1), []).append(abs(v.co.x))
    skin = {k: sorted(x)[len(x) // 2] for k, x in wide.items()}
    for v, w in paired: w.co.x = side * (min(abs(v.co.x), skin[round(v.co.z, 1)] + .02) - deep(v))
    back = dict(paired); new = []
    for e in rims(bm, lambda e: all(v in back for v in e.verts)):
        x, y = e.verts
        try: new.append(bm.faces.new((x, y, back[y], back[x])))
        except ValueError: pass
    bmesh.ops.reverse_faces(bm, faces=inner)
    paint(bm, inner, TRIM); paint(bm, new, FRAME)
    # The inside of a door, on boxes with soft edges.
    z0, z1 = b[2], b[3]; mid = (z0 + z1) / 2; at = lambda y, h: side * (min(x for k, x in skin.items() if abs(k - y) <= h / 2 + .1) - THICK)
    long = z1 - z0
    for y, z, size, tint, kind in ((belt - .20, mid - .05, (.075, .045, long * .56), "3f4248", "cloth"), (belt - .12, mid + long * .12, (.035, .03, .13), "c9ccce", "chrome"),
            (b[0] + .16, mid, (.05, .17, long * .66), "1f2124", "plastic"), (belt - .06, mid, (.02, .10, long * .78), "4a4d53", "cloth")):
        old = set(bm.faces); vs = bmesh.ops.create_cube(bm, size=1, matrix=Matrix.Translation((at(y, size[1]) - side * size[0] * .35, -z, y)) @ Matrix.Diagonal((size[0], size[2], size[1], 1)))["verts"]
        bmesh.ops.bevel(bm, geom=list({e for v in vs for e in v.link_edges}), offset=min(size) * .35, segments=2, profile=.5, affect="EDGES")
        paint(bm, set(bm.faces) - old, tint, kind)
    bmesh.ops.triangulate(bm, faces=bm.faces); bm.normal_update()
    for f in bm.faces: f.smooth = True
    for e in bm.edges: e.smooth = len(e.link_faces) == 2 and e.calc_face_angle(9) < .62
    bm.to_mesh(q.data); bm.free()

def jambs(q, boxes):
    """Round every door the body gets a frame as deep as the door, so that nobody sees the edge of a sheet."""
    bm = bmesh.new(); bm.from_mesh(q.data); new = []
    for name, s, b in boxes:
        if not s: continue
        def on(e):
            for v in e.verts:
                y, z = v.co.z, -v.co.y
                if v.co.x * s < .4 or not (b[0] - .004 <= y <= b[1] + .004 and b[2] - .004 <= z <= b[3] + .004): return False
            m = (e.verts[0].co + e.verts[1].co) / 2
            return min(abs(m.z - b[0]), abs(m.z - b[1]), abs(-m.y - b[2]), abs(-m.y - b[3])) < .003
        twin = {}
        for e in rims(bm, on):
            x, y = e.verts
            for v in (x, y):
                if v not in twin: twin[v] = bm.verts.new((v.co.x - s * THICK * 1.15, v.co.y, v.co.z))
            try: new.append(bm.faces.new((y, x, twin[x], twin[y])))
            except ValueError: pass
    paint(bm, new, FRAME)
    bmesh.ops.triangulate(bm, faces=new); bm.normal_update(); bm.to_mesh(q.data); bm.free()

PLACE = {}
def make(name, folder):
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)
    PLACE.clear()
    own = V.LEAVES.get(name, {})
    obs = V.finish(V.ALL[name](leaves=False)[0] if own else V.ALL[name]()[0], "body")
    parts = split(name, obs)
    for part, (shape, how, (x, y, z)) in own.items():
        for q in V.finish(shape(how), part):
            for v in q.data.vertices: v.co.x -= x; v.co.y += z; v.co.z -= y
            q.location = (x, -z, y); parts.append(q)
    for o in obs: bpy.data.objects.remove(o)
    for o in parts: o.name = o.name.split(".")[0]
    bpy.ops.export_scene.gltf(filepath=folder + "/" + name + "_parts.glb", export_format="GLB", export_yup=True, export_apply=True, export_vertex_color="ACTIVE", export_texcoords=False)
    return {o.name: (len(o.data.polygons), tuple(round(v, 2) for v in o.location)) for o in parts}

if __name__ == "__main__" and "--" in sys.argv:
    a = sys.argv[sys.argv.index("--") + 1:]; V.reset()
    log = open(os.path.join(os.environ.get("TEMP", "."), "parts_made.txt"), "w")
    for n in (a[1:] or CUTS):
        try: print("MADE", n, make(n, a[0]), file=log, flush=True)
        except Exception: import traceback; print("FAILED", n, traceback.format_exc(), file=log, flush=True)
    print("DONE", file=log, flush=True)
