"""Models whole houses, for Noor Quarter first. The fronts are the wall sections of bays.py (2.6 m wide, 3.1 m high), what stands on the roofs comes from there too,
balconies and coolers from pieces.py; new here are the bodies, floors, roofs, parapets, courts, stairs, tin and unfinished concrete.
Run in Blender:  blender -b --factory-startup -P houses.py -- OUT_FOLDER OUT.blend [PICTURE.png]
Axes of the game: x right, y up, z towards the street; the middle of the plot is the origin. For each house: <name>.glb with the objects `walls`, `body`
and `cloth`, and a light <name>_far.glb. houses.json: solid boxes [middle, size, turn] from the same walls, and panes [x, y, z, turn, width, height]."""
import bpy, json, math, os, random, sys
from mathutils import Vector, Matrix
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import pieces as P
import bays as Y
from pieces import Piece, IRON, ALU, CREAM, WOOD, hexa
PLASTER, CONCRETE, BRICK, PLANK, STONE, TILE, METAL, FABRIC, EARTH = 1, 2, 3, 4, 5, 6, 7, 8, 12
CEM, SAND, BLUE, RUST, DARK, TEAL = hexa("a7a39b"), hexa("d6b98a"), hexa("3f6f8c"), hexa("94583a"), hexa("1d2226"), hexa("2f7d6b")


DROP = -.92  # A balcony hangs from the foot of its door.
FAR = False  # The light version of a house, for far away.


def upper(make):
    """The same section higher up: without the base of stone that belongs on the street."""
    def run(p):
        keep, Y.plinth = Y.plinth, lambda *a: None
        try: make(p)
        finally: Y.plinth = keep
    return run


GLASS = {"door": (0, -.355, 1.4, 2.21), "low_window": (0, 0, 1.1, 1.24), "shop": (0, -.19, 2.28, 1.86)}  # As GLASS in facade.gd: middle and size of the glass in a section.


class House:
    def __init__(self, name, wide, deep, tone):
        self.name, self.w, self.d, self.tone, self.solid = name, wide, deep, hexa(tone), []; self.panes = []
        self.body, self.glass, self.cloth, self.rnd = Piece("body", FAR), Piece("glass", True), Piece("cloth", True), random.Random(name)
        self.walls = Piece("walls", True); self.walls.low = 1.0; self.free = self.cloth.bm.verts.layers.int.new("free")  # Walls take no baked shade: their pieces must fit to each other without stripes.
    def box(self, size, at, c=None, skin=PLASTER, bevel=.015, turn=0.0, solid=True):
        """A block; it is solid too when it is large enough to run into."""
        self.body.box(size, at, c or self.tone, skin, bevel, Matrix.Rotation(turn, 4, "Y") if turn else None, 1)
        if solid and min(size) > .07 and max(size) > .5: self.solid.append([[round(x, 3) for x in at], [round(x, 3) for x in size], round(turn, 4)])
    def add(self, make, at, turn=0.0, skin=PLASTER, solid=None, plain=False):
        """One of the shared parts in its place. White takes the colour of this house; faces of the wall go to the walls, cloth that swings to the cloth."""
        q = Piece("part", FAR or plain); make(q); m = Matrix.Translation(at) @ Matrix.Rotation(turn, 4, "Y"); loose = q.bm.verts.layers.int.get("free"); seen = {}
        for f in q.bm.faces:
            to = self.walls if f[q.skin] == Y.WALL else self.cloth if f[q.skin] == FABRIC else self.body; vs = []
            for v in f.verts:
                if (to, v) not in seen:
                    n = seen[to, v] = to.bm.verts.new(m @ v.co)
                    if to is self.cloth and loose and v[loose]: n[self.free] = 1
                vs.append(seen[to, v])
            g = to.bm.faces.new(vs); c = tuple(f[q.col]); wall = f[q.skin] == Y.WALL; g[to.col] = self.tone if wall else (tuple(.35 + .65 * k for k in self.tone) if min(c) > .99 else c); g[to.skin] = skin if wall else f[q.skin]; g.smooth = f.smooth
        q.bm.free()
        if solid: self.solid.append([[round(at[0], 3), round(at[1] + solid[1] / 2, 3), round(at[2], 3)], list(solid), round(turn, 4)])
    def roof(self, what, x, y, z, turn=0.0): self.add(Y.ROOF["roof_" + what], Vector((x, y, z)), turn, solid={"hut": (2.1, 2.4, 2.1), "tank": (1.5, 2.0, 1.5), "cooler": (1.7, 1.1, .8), "solar": (2.1, 1.2, 1.9)}.get(what))
    def bays(self, x0, z0, x1, z1, sides, y0=0.0, skin=PLASTER, step=3.1):
        """A body whose walls are sections: sides = {"south": [floor from below up: names from left to right], ...}. A side that is not named stays plain.
        The face of the wall stands on the line of the box. Balconies and coolers: "modern_door+balcony"."""
        h = step * max(len(f) for f in sides.values()); ends = {"south": ((x0, z1), (x1, z1), 0), "east": ((x1, z1), (x1, z0), math.pi / 2), "north": ((x1, z0), (x0, z0), math.pi), "west": ((x0, z0), (x0, z1), -math.pi / 2)}
        for side, (a, b, turn) in ends.items():
            floors = sides.get(side)
            if not floors: self.wall(a, b, y0, y0 + h, (), .3, None, skin); continue
            a3, b3 = Vector((a[0], 0, a[1])), Vector((b[0], 0, b[1])); way = (b3 - a3).normalized(); out = Vector((-way.z, 0, way.x)); far = (b3 - a3).length
            for f, row in enumerate(floors):
                n = len(row); edge = (far - 2.6 * n) / 2; low = y0 + f * step
                for k in (0, 1):  # What is left at the corners is plain wall.
                    if edge > .02: p, q = (a, a3 + way * edge) if k == 0 else (b3 - way * edge, b); g = lambda v: v if isinstance(v, tuple) else (v.x, v.z); self.wall(g(p), g(q), low, low + step, (), .3, None, skin)
                for i, name in enumerate(row):
                    m = a3 + way * (edge + 2.6 * (i + .5)); at = m - out * Y.T + Vector((0, low - Y.LOW, 0)); base, *more = name.split("+"); self.add(upper(Y.BAYS[base]) if f else Y.BAYS[base], at, turn, skin, None, side != "south")
                    x, y, wide, high = GLASS["door"] if base.endswith("_door") else GLASS["shop"] if base.startswith("shop") else GLASS.get(base, (0, 0, 1.4, 1.5))
                    if base != "blank" and base != "shutter" and not base.startswith("entry"): self.pane(at + way * x + Vector((0, y, 0)), turn, wide, high)
                    for extra in more:
                        if extra == "balcony" or extra == "lived": self.add(P.balcony if extra == "balcony" else P.balcony_lived, at + out * Y.T + Vector((0, DROP, 0)), turn)
                        elif extra == "cooler": self.add(P.cooler, at + out * Y.T + Vector((0, -.75, 0)) , turn)
                        else: self.add(P.flowers, at + out * Y.T, turn)
            m = (a3 + b3) / 2 - out * .15; self.solid.append([[round(m.x, 3), round(y0 + h / 2, 3), round(m.z, 3)], [round(far, 3), round(h, 3), .3], round(turn, 4)])
        self.box((x1 - x0 - .7, h - .02, z1 - z0 - .7), ((x0 + x1) / 2, y0 + h / 2, (z0 + z1) / 2), DARK, 0, 0, 0, False); return y0 + h  # The dark inside behind the panes.
    def wall(self, a, b, y0, y1, holes=(), thick=.25, c=None, skin=PLASTER):
        """From a to b (x, z), the outside on the left hand of the way. holes: [metres along, middle height, wide, high, what]."""
        a, b = Vector((a[0], 0, a[1])), Vector((b[0], 0, b[1])); far = (b - a).length; way = (b - a) / far; turn = math.atan2(-way.z, way.x); out = Vector((-way.z, 0, way.x)); 
        def part(s0, s1, h0, h1):
            if s1 - s0 > .01 and h1 - h0 > .01:
                m = a + way * (s0 + s1) / 2 - out * thick / 2; at = (m.x, (h0 + h1) / 2, m.z); size = (s1 - s0, h1 - h0, thick); self.walls.box(size, at, c or self.tone, skin, 0, Matrix.Rotation(turn, 4, "Y"), 1)
                if max(size) > .5: self.solid.append([[round(x, 3) for x in at], [round(x, 3) for x in size], round(turn, 4)])
        # Openings may stand above each other: strips between all their edges, and in each strip the wall between them.
        cuts = sorted({0.0, far} | {min(max(x + k * w / 2, 0), far) for x, y, w, h, _ in holes for k in (-1, 1)}); runs = []
        for s0, s1 in zip(cuts, cuts[1:]):
            mid, y, free = (s0 + s1) / 2, y0, []
            for x, my, w, h, _ in sorted(holes, key=lambda o: o[1]):
                if abs(x - mid) < w / 2: free.append((y, my - h / 2)); y = my + h / 2
            free.append((y, y1))
            if runs and runs[-1][2] == free: runs[-1][1] = s1
            else: runs.append([s0, s1, free])
        for s0, s1, free in runs:
            for h0, h1 in free: part(s0, s1, h0, h1)
        for at, mid, wide, high, what in holes: m = a + way * at; self.fill(what, Vector((m.x, mid, m.z)), turn, wide, high, thick)
    def pane(self, at, turn, wide, high):
        """A pane: the game puts its own there, with a room behind it and light at night. The picture for people gets a plain one."""
        self.panes.append([round(at.x, 3), round(at.y, 3), round(at.z, 3), round(turn, 4), round(wide, 3), round(high, 3)]); self.glass.box((wide, high, .02), at - Matrix.Rotation(turn, 4, "Y") @ Vector((0, 0, .03)), hexa("5d7480"), 0, 0, Matrix.Rotation(turn, 4, "Y"))
    def on(self, at, turn, x, y, z): v = Matrix.Rotation(turn, 4, "Y") @ Vector((x, y, z)); return at + v
    def fill(self, what, at, turn, wide, high, thick):
        """What stands in an opening."""
        r = Matrix.Rotation(turn, 4, "Y"); b = lambda size, x, y, z, c, skin=0, bev=.008: self.body.box(size, self.on(at, turn, x, y, z), c, skin, bev, r, 1)
        pane = lambda z=-.13: self.pane(self.on(at, turn, 0, 0, z), turn, wide, high)
        if what in ("modern", "classic", "shutters", "arched", "grille"): self.add(getattr(P, what), at, turn); pane(-.16)
        elif what == "door":
            b((wide, high, .06), 0, 0, -.12, self.wood, PLANK)
            for y in (-.28, .28): b((wide * .72, high * .36, .035), 0, y * high * .9, -.085, tuple(k * .8 for k in self.wood), PLANK, .012)
            b((wide + .24, .16, .1), 0, high / 2 + .08, .04, CREAM, STONE); b((wide + .3, .14, .5), 0, -high / 2 - .05, .2, CEM, CONCRETE)
            self.body.tube([self.on(at, turn, wide * .36, -.06 + y, -.05) for y in (-.12, .12)], .016, hexa("b08a3a")); self.block(at, turn, wide, high)
        elif what == "gate":  # A shop at night: roller shutter in its rails; the shop itself comes from the game.
            n = int(high / .11)
            if FAR: b((wide - .1, high, .03), 0, 0, -.15, self.gate, METAL); n = 0
            for i in range(n): b((wide - .1, .1, .03), 0, -high / 2 + .055 + i * .11, -.15 + .012 * (i % 2), self.gate, METAL, .012)
            for x in (-1, 1): b((.07, high, .1), x * (wide / 2 - .035), 0, -.13, IRON, METAL)
            b((wide + .1, .34, .3), 0, high / 2 + .12, .1, ALU, METAL); self.block(at, turn, wide, high)
        elif what == "arch":  # An open arch of the arcade: the filling above it.
            for i in range(10):
                x = -wide / 2 + wide * (i + .5) / 10; k = wide / 2 * (1 - math.sqrt(max(0, 1 - (2 * x / wide) ** 2))); b((wide / 10 + .004, k + .02, thick), x, high / 2 - k / 2, -thick / 2, self.tone, PLASTER, 0)
        elif what == "vent": 
            for i in range(5): b((wide, .05, .05), 0, -high / 2 + high * (i + .5) / 5, -.1, CEM, CONCRETE)
    def block(self, at, turn, wide, high): m = self.on(at, turn, 0, 0, -.12); self.solid.append([[round(x, 3) for x in m], [round(wide, 3), round(high, 3), .12], round(turn, 4)])
    wood, gate = hexa("6d4a2f"), hexa("7d8a8c")
    def ring(self, x0, z0, x1, z1, y0, y1, thick=.2, c=None, skin=PLASTER, cope=True):
        """A parapet with its coping, drained by spouts."""
        for a, b in (((x0, z1), (x1, z1)), ((x1, z1), (x1, z0)), ((x1, z0), (x0, z0)), ((x0, z0), (x0, z1))):
            self.wall(a, b, y0, y1, (), thick, c, skin)
            if cope: m = ((a[0] + b[0]) / 2, y1 + .03, (a[1] + b[1]) / 2); long = abs(a[0] - b[0]) or .3, .07, abs(a[1] - b[1]) or .3; n = (.1 if m[2] == 0 else 0); self.box((long[0] + (.06 if a[1] == b[1] else 0), .07, long[2] + (.06 if a[0] == b[0] else 0)), (m[0] - math.copysign(.09, m[0]) * (a[0] == b[0]), m[1], m[2] - math.copysign(.09, m[2]) * (a[1] == b[1])), CREAM if c is None else CEM, CONCRETE, .015, 0, False)
    def slab(self, x0, z0, x1, z1, y, c=CEM, skin=CONCRETE, thick=.22): self.box((x1 - x0, thick, z1 - z0), ((x0 + x1) / 2, y - thick / 2, (z0 + z1) / 2), c, skin, .02)
    def washing(self, a, b, y):
        if FAR: return
        a, b = Vector((a[0], y, a[1])), Vector((b[0], y, b[1])); way = b - a
        for q in (a, b): self.body.tube([(q.x, y - 1.75, q.z), (q.x, y + .08, q.z)], .03, ALU)
        self.body.tube([a + way * k / 8 - Vector((0, .1 * (1 - (k / 4 - 1) ** 2), 0)) for k in range(9)], .008, hexa("d8d4c8")); s = .25
        while s < way.length - .7:
            w = self.rnd.uniform(.4, .9); k = (s + w / 2) / way.length; h = self.rnd.uniform(.5, 1.05); m = a + way * k; self.cloth.box((w, h, .02), (m.x, y - .1 * (1 - (2 * k - 1) ** 2) - h / 2, m.z), self.rnd.choice([hexa(c) for c in ("e9e4d8", "b5493c", "3f6f8c", "d9a441", "dfe3e6", "6b8f71", "8a5a78")]), FABRIC, 0, Matrix.Rotation(math.atan2(-way.z, way.x), 4, "Y")); s += w + .12
    def pipe(self, x, z, y0, y1, c=ALU): self.body.tube([(x, y0, z), (x, y1, z)], .05, c); [self.body.box((.16, .04, .08), (x, y, z), IRON, 0, .005, None, 1) for y in [y0 + .8 + i * 2 for i in range(int((y1 - y0) / 2))]]
    def save(self, folder):
        for o in list(bpy.data.objects): bpy.data.objects.remove(o)
        obs = [p.finish(False)[0] for p in (self.walls, self.body, self.cloth, self.glass) if len(p.bm.faces)]
        for o in obs: o.select_set(o.name.split(".")[0] != "glass")
        f = os.path.join(folder, self.name + ("_far" if FAR else "") + ".glb"); bpy.ops.export_scene.gltf(filepath=f, export_format="GLB", use_selection=True, export_yup=True, export_apply=True, export_vertex_color="ACTIVE", export_materials="EXPORT", export_texcoords=False, export_extras=False)
        return obs, sum(len(o.data.polygons) for o in obs)


def medina():
    """Two floors round a court: closed to the street, open to the inside."""
    h = House("medina_court", 10.4, 10.4, "d2ad7c"); W, H, c = 5.2, 6.6, 2.0; h.wood = hexa("2f6d74")
    h.wall((-W, W), (W, W), 0, H, [(3.0, 1.15, 1.3, 2.3, "door"), (7.4, 2.2, .7, .5, "vent"), (3.0, 4.9, 1.4, 1.5, "arched"), (7.4, 4.9, 1.4, 1.5, "arched")], .35)
    h.wall((W, W), (W, -W), 0, H, [(7.5, 4.9, 1.4, 1.5, "arched")], .35); h.wall((W, -W), (-W, -W), 0, H, [(5, 5.0, .7, .5, "vent")], .35); h.wall((-W, -W), (-W, W), 0, H, [(3, 5.0, .7, .5, "vent")], .35)
    for a, b in (((c, c), (-c, c)), ((c, -c), (c, c)), ((-c, -c), (c, -c)), ((-c, c), (-c, -c))): h.wall(a, b, 0, H, [(x, 1.35, 1.35, 2.7, "arch") for x in (1.05, 2.95)] + [(2, 4.7, 1.4, 1.5, "arched")], .25)
    for y in (3.35, H):  # Floors as a frame round the court.
        h.slab(-W + .3, c, W - .3, W - .3, y); h.slab(-W + .3, -W + .3, W - .3, -c, y); h.slab(-W + .3, -c, -c, c, y); h.slab(c, -c, W - .3, c, y)
    h.slab(-c, -c, c, c, .06, hexa("c9b48f"), TILE, .1); h.body.turned([(.75, 0), (.8, .1), (.78, .42), (.66, .42), (.62, .3), (.1, .3), (.09, .62), (.3, .72), (.28, .76), (.03, .74)], (0, .06, 0), CREAM, STONE, 16); h.solid.append([[0, .3, 0], [1.4, .5, 1.4], 0])
    h.ring(-W, -W, W, W, H, H + .95, .3); h.ring(-c, -c, c, c, H, H + .8, .2); h.roof("hut", -3.4, H, -3.4); h.roof("dish", 3.6, H, -3.4, .5); h.washing((2.8, -1.8), (2.8, 2.2), H + 1.75); h.roof("tank", 3.6, H, 3.6)
    for x in range(-4, 5, 2): h.body.tube([(x * 1.0, 3.42, W - .1), (x * 1.0, 3.42, W + .38)], .065, WOOD, PLANK)  # Ends of the beams.
    h.box((3.0, .16, .2), (-2.2, 2.62, W + .02), CREAM, STONE, .02, 0, False); h.box((2 * W + .06, .5, .06), (0, .25, W + .02), hexa("a98757"), STONE, .015, 0, False); return h


def top(h, x0, z0, x1, z1, H, tone=None):
    """Roof with parapet and a moulding below it."""
    h.slab(x0 + .1, z0 + .1, x1 - .1, z1 - .1, H + .06, CEM, CONCRETE, .3); h.ring(x0, z0, x1, z1, H, H + .95); h.box((x1 - x0 + .3, .24, .3), ((x0 + x1) / 2, H + .02, z1 + .06), CREAM, CONCRETE, .05, 0, False)


def terrace():
    """A house on the avenue: shop below, two floors above, roof used as a yard."""
    h = House("terrace_shop", 7.8, 10.4, "cfa98e"); X, Z = 3.9, 5.2
    H = h.bays(-X, -Z, X, Z, {"south": [["shop_green", "shutter", "entry_wood"], ["classic_door+balcony", "classic", "classic+flowers"], ["classic_door+lived", "shutters", "classic+cooler"]], "north": [["low_window", "entry_green", "low_window"], ["grille", "modern", "grille"], ["modern", "low_window", "modern"]], "east": [["blank"] * 4, ["blank", "modern", "blank", "blank"], ["blank", "modern", "blank", "blank"]]})
    top(h, -X, -Z, X, Z, H); h.roof("hut", 2.4, H, -3.6); h.roof("tank", -2.5, H, -3.8); h.roof("dish", -3.0, H, 3.9, -.4); h.washing((-3.0, -1.0), (1.4, -1.0), H + 1.75); h.pipe(X - .1, Z + .07, .1, H); return h


def small():
    """One floor with a stair to the roof outside, where the next floor will come one day: its iron stands out already."""
    h = House("small_house", 8, 7, "c9b48c"); X, Z, H = 4, 3.5, 3.2; h.wood = TEAL
    h.wall((-X + 1.1, Z), (X, Z), 0, H, [(1.7, 1.12, 1.0, 2.24, "door"), (4.6, 1.75, 1.4, 1.5, "grille")]); h.wall((X, Z), (X, -Z), 0, H, [(2.2, 1.75, 1.4, 1.5, "shutters")]); h.wall((X, -Z), (-X + 1.1, -Z), 0, H, [(3.4, 2.1, .7, .5, "vent")]); h.wall((-X + 1.1, -Z), (-X + 1.1, Z), 0, H)
    h.slab(-X + 1.1 - .12, -Z - .12, X + .12, Z + .12, H + .2, CEM, CONCRETE, .24)
    for i in range(18): y = (i + 1) * (H + .2) / 18; h.box((1.0, y, .32), (-X + .55, y / 2, Z - .5 - i * .31), CEM, CONCRETE, .012)
    for x in (-X + 1.35, 0.6, X - .2):
        for z in (-Z + .2, Z - .2):
            h.box((.28, .7, .28), (x, H + .55, z), CEM, CONCRETE, .015)
            for dx in (-.08, .08):
                for dz in (-.08, .08): h.body.tube([(x + dx, H + .8, z + dz), (x + dx + h.rnd.uniform(-.03, .03), H + 1.6 + h.rnd.uniform(-.2, .2), z + dz + h.rnd.uniform(-.05, .05))], .011, RUST, METAL, 5)
    r = Matrix.Rotation(.12, 4, "X"); n = 26
    for i in range(n): h.body.box((3.6 / n + .02, .015 + .02 * (i % 2), 1.7), (-1.9 + 3.6 * (i + .5) / n, 2.62, Z + .8), hexa("8c9698"), METAL, 0, r)
    for x in (-1.75, 1.55): h.body.tube([(x, 0, Z + 1.5), (x, 2.52, Z + 1.5)], .045, WOOD, PLANK)
    h.roof("tank", 2.6, H + .2, -2.2); h.washing((-1.6, 1.6), (2.8, 1.6), H + 1.95); h.add(P.cooler, Vector((X, 2.4, -1.6)), math.pi / 2); return h


def halfbuilt():
    """Frame of concrete, ground floor walled, the rest waits for money."""
    h = House("half_built", 8, 9, "a9a59d"); X, Z, s = 4, 4.5, 3.1; xs, zs = (-3.8, 0, 3.8), (-4.3, 0, 4.3); red = hexa("a8674a")
    for f in range(2):
        for x in xs:
            for z in zs: h.box((.34, s - .22, .34), (x, f * s + (s - .22) / 2, z), None, CONCRETE, .015)
        h.slab(-X - .15, -Z - .15, X + .15, Z + .15, (f + 1) * s, None, CONCRETE, .22)
    for x in xs:
        for z in zs:
            for dx in (-.11, .11):
                for dz in (-.11, .11): h.body.tube([(x + dx, 2 * s - .05, z + dz), (x + dx, 2 * s + .8, z + dz), (x + dx + h.rnd.uniform(-.08, .08), 2 * s + 1.25, z + dz + h.rnd.uniform(-.08, .08))], .012, RUST, METAL, 5)
    k = dict(c=red, skin=BRICK, thick=.2); h.wall((-X + .1, Z - .1), (X - .1, Z - .1), 0, s - .22, [(2.0, 1.15, 1.2, 2.3, ""), (5.7, 1.65, 1.4, 1.5, "")], **k); h.wall((X - .1, Z - .1), (X - .1, -Z + .1), 0, s - .22, [(2.2, 1.65, 1.4, 1.5, "")], **k); h.wall((X - .1, -Z + .1), (-X + .1, -Z + .1), 0, s - .22, (), **k); h.wall((-X + .1, -Z + .1), (-X + .1, Z - .1), 0, s - .22, [(6.4, 1.65, 1.4, 1.5, "")], **k)
    for i in range(9): h.wall((X - .1, -.2 - i * .44), (X - .1, -.64 - i * .44), s, s + .5 + .2 * (i // 2 + (i % 3 == 0)), (), **k)  # A wall that grows in steps.
    for x, z in ((-2.2, 2.2), (1.9, 2.2), (-2.2, -2.2)): h.body.tube([(x, s, z), (x, 2 * s - .3, z)], .045, hexa("c4633a"), METAL, 8); h.body.box((.2, .03, .2), (x, 2 * s - .26, z), hexa("c4633a"), METAL, .005, None, 1)
    for i in range(12): y = (i + 1) * s / 12; h.box((1.1, .2, .32), (-1.2, y - .1, -3.9 + i * .3), None, CONCRETE, .01)
    h.body.turned([(1.25, 0), (1.05, .22), (.7, .55), (.3, .85), (.03, .95)], (2.3, 0, 5.9), SAND, EARTH, 18); h.solid.append([[2.3, .3, 5.9], [1.7, .6, 1.7], 0])
    for y in range(5):
        for i in range(6):
            for j in range(3): h.body.box((.23, .1, .115), (-3.2 + i * .245, .06 + y * .11, 5.5 + j * .13), red, BRICK, .006, Matrix.Rotation(h.rnd.uniform(-.04, .04), 4, "Y"), 1)
    h.solid.append([[-2.6, .3, 5.63], [1.5, .6, .45], 0]); return h


def flats():
    """Five floors of small flats, each balcony lived in differently."""
    h = House("flats", 15.6, 10.4, "bfc0ba"); X, Z = 7.8, 5.2; lucky = lambda *a: h.rnd.choice(a); up = lambda: ["modern_door+" + lucky("lived", "balcony"), "modern" + lucky("", "+cooler"), "low_window", "low_window", "modern" + lucky("", "+cooler", "+flowers"), "modern_door+" + lucky("lived", "balcony")]
    H = h.bays(-X, -Z, X, Z, {"south": [["grille", "grille", "entry_green", "low_window", "grille", "grille"]] + [up() for _ in range(4)], "north": [["grille", "low_window", "entry_wood", "low_window", "low_window", "grille"]] + [["modern", "low_window", "modern", "modern", "low_window", "modern"]] * 4, "east": [["blank"] * 4] + [["blank", "modern", "modern", "blank"]] * 4, "west": [["blank"] * 4] + [["blank", "modern", "modern", "blank"]] * 4})
    top(h, -X, -Z, X, Z, H); h.roof("hut", 0, H, -3.4); h.roof("dish", -5, H, 4.0, .2); h.roof("dish", 5.6, H, 3.9, .1); h.roof("aerial", 2.4, H, -4); h.roof("solar", 4.6, H, -3.4); h.roof("vents", -2.4, H, -4.2)
    for x in (-6.4, -4.6): h.roof("tank", x, H, -4.0)
    for f in range(1, 5): h.box((2 * X + .1, .16, .1), (0, 3.1 * f, Z + .03), CREAM, CONCRETE, .02, 0, False)
    h.washing((-5.6, .4), (-1.8, .4), H + 1.75); h.washing((2.2, .9), (5.8, .9), H + 1.75); h.pipe(-X + .1, Z + .07, .1, H); h.pipe(X - .1, Z + .07, .1, H); return h


def workshop():
    """Brick, a sheet of tin over it, a gate wide enough for a cart."""
    h = House("workshop", 9, 7, "a8674a"); X, Z, H = 4.5, 3.5, 3.4; k = dict(skin=BRICK); h.gate = hexa("3f6f8c")
    h.wall((-X, Z), (X, Z), 0, H, [(3.0, 1.35, 3.2, 2.7, "gate"), (7.0, 1.12, 1.0, 2.24, "door")], **k); h.wall((X, Z), (X, -Z), 0, H, [(3.5, 2.5, 1.6, .7, "vent")], **k); h.wall((X, -Z), (-X, -Z), 0, H, (), **k); h.wall((-X, -Z), (-X, Z), 0, H, [(3.5, 2.5, 1.6, .7, "vent")], **k)
    for x in (-X, X):  # Gable ends in steps under the tin.
        for i in range(7): w = 7 * (1 - (i + .5) / 7); h.box((.25, .16, w), (x - math.copysign(.125, x), H + .08 + i * .16, 0), None, BRICK, 0)
    rise = math.atan2(1.12, 3.5); n = 60; tones = [hexa("8c9698"), hexa("9aa3a3"), hexa("7f8788"), hexa("a07a5c")]
    for side in (-1, 1):
        r = Matrix.Rotation(rise * side, 4, "X")
        for i in range(n): h.body.box((9.6 / n + .02, .02 + .025 * (i % 2), 4.05), (-4.8 + 9.6 * (i + .5) / n, H + .55, side * 1.93), tones[(i // 10 * 7 + (side > 0)) % 4], METAL, 0, r)
    h.solid.append([[0, H + .5, 0], [9.4, .9, 5.0], 0]); h.body.box((9.7, .05, .5), (0, H + 1.2, 0), tones[0], METAL, .02, None, 1)
    for x, z, t in ((-3.4, -1.2, .2), (2.7, 1.9, -.3), (.4, 2.4, .1)): h.body.turned([(.2, 0), (.31, .03), (.33, .1), (.31, .17), (.2, .2)], (x, H + 1.25 - abs(z) * .32, z), DARK, 0, 14, Matrix.Rotation(t, 4, "Z"))  # Old tyres hold the tin down.
    h.body.tube([(3.9, H + .3, -2), (3.9, H + 1.9, -2)], .1, RUST, METAL, 10); h.box((9.04, .4, .06), (0, .2, Z + .01), CEM, CONCRETE, .01, 0, False)
    h.box((1.8, .09, .6), (3.0, .82, Z + .55), WOOD, PLANK, .01)
    for x in (2.2, 3.8): h.body.box((.08, .78, .5), (x, .39, Z + .55), WOOD, PLANK, .01, None, 1)
    return h


ALL = (medina, terrace, small, halfbuilt, flats, workshop)


def main(folder, blend, picture=""):
    os.makedirs(folder, exist_ok=True); bpy.ops.wm.read_factory_settings(use_empty=True)
    m = P.MAT = bpy.data.materials.new("piece"); m.use_nodes = True; nt = m.node_tree; vc = nt.nodes.new("ShaderNodeVertexColor"); vc.layer_name = "Color"; g = nt.nodes.new("ShaderNodeGamma"); g.inputs[1].default_value = 2.2
    pr = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"); pr.inputs["Roughness"].default_value = .8; nt.links.new(vc.outputs[0], g.inputs[0]); nt.links.new(g.outputs[0], pr.inputs["Base Color"])
    solids, kept, x = {}, [], 0.0
    global FAR
    for make in ALL:
        FAR = True; far = make().save(folder)[1]; FAR = False
        h = make(); obs, n = h.save(folder); solids[h.name] = {"size": [h.w, h.d], "boxes": h.solid, "panes": h.panes}; say("SAY", h.name, n, "triangles, far", far, len(h.solid), "solid boxes"); x += h.w / 2 + 2
        for o in obs: o.name = h.name + "_" + o.name; kept.append((o.data.copy(), o.name, x))
        x += h.w / 2 + 2
    json.dump(solids, open(os.path.join(folder, "houses.json"), "w"), separators=(",", ":"))
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)
    for me, name, at in kept: o = bpy.data.objects.new(name, me); o.location = (at, 0, 0); bpy.context.collection.objects.link(o)
    bpy.ops.mesh.primitive_plane_add(size=400, location=(0, 0, 0)); gm = bpy.data.materials.new("ground"); gm.use_nodes = True; next(n for n in gm.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (.32, .27, .2, 1); bpy.context.object.data.materials.append(gm)
    bpy.ops.wm.save_as_mainfile(filepath=blend, compress=True)
    if picture:
        s = bpy.context.scene; sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN")); sun.data.energy = 4; sun.rotation_euler = (.8, .25, .5); s.collection.objects.link(sun); w = s.world or bpy.data.worlds.new("w"); s.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.55, .7, .9, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .7
        cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); s.collection.objects.link(cam); s.camera = cam; cam.data.lens = 32
        for e in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE"):
            try: s.render.engine = e; break
            except TypeError: pass
        s.view_settings.view_transform = "Standard"; s.render.resolution_x, s.render.resolution_y = 1500, 640
        for i, (a, t) in enumerate((((x * .24, -31, 14), (x * .24, 0, 3.5)), ((x * .74, -36, 17), (x * .74, 0, 5.5)))): cam.location = a; cam.rotation_euler = (Vector(t) - Vector(a)).to_track_quat("-Z", "Y").to_euler(); s.render.filepath = picture.replace(".png", "_%d.png" % i); bpy.ops.render.render(write_still=True)


if __name__ == "__main__" and "--" in sys.argv:
    import traceback  # The launcher of Blender shows nothing: what happened stands in houses.log beside the .blend.
    args = sys.argv[sys.argv.index("--") + 1:]; log = open(args[1].replace(".blend", ".log"), "w"); say = lambda *a: print(*a, file=log, flush=True)
    try: main(*args); say("DONE")
    except Exception: say(traceback.format_exc(), "FAILED")
    log.close()
