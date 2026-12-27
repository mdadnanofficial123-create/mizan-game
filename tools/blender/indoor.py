"""Models furniture and things for the rooms of Mizan.
Run in Blender:  blender -b --factory-startup -P indoor.py -- OUT.bin OUT.blend
OUT.bin: one line of JSON {name: [first corner, corners]}, then all places, all directions (3 floats each) and all colours (4 bytes each), three corners to a triangle
Axes of the game: x right, y up, z to the front. Every piece stands on the floor round the middle of its footprint.
A colour made with slot() is mixed in by the game: slot 1, 2 or 3 is the first, second or third colour that it gives (see joinery.gd, model())."""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from mathutils import Vector, Matrix, noise
import pieces as P
from pieces import Piece, hexa

BRASS, DARK, STEEL, CREAM = hexa("b8924a"), hexa("24272b"), hexa("a9b0b4"), hexa("ece6d8")
WOOD, CLOTH, METAL, MARBLE, PLAIN = 4, 8, 7, 5, 0
R = lambda a, x: Matrix.Rotation(a, 4, x)

class Slot(tuple): pass
def slot(n, k=1.0):
    s = Slot((k, k, k)); s.n = n; return s
A, B, C = slot(1), slot(2), slot(3)
def dark(c, k):
    s = Slot(x * k for x in c)
    if isinstance(c, Slot): s.n = c.n; return s
    return tuple(s)

class Item(Piece):
    def _own(self, faces, c, skin): super()._own(faces, c, skin + 100 * getattr(c, "n", 0))
    def pillow(self, size, at, c, turn=None, round_=.34, flat=.62, crease=.006, piping=None, seed=0, u=30, v=14, skin=CLOTH):
        """Something stuffed: round edges, a full middle and small creases near the seams."""
        old, m = set(self.bm.faces), Matrix.Translation(at) @ (turn or Matrix()); rows = []
        pw = lambda x, e: math.copysign(abs(x) ** e, x)
        def spot(a, b):
            p = Vector((pw(math.cos(b), flat) * pw(math.cos(a), round_) * size[0] / 2, pw(math.sin(b), flat) * size[1] / 2, pw(math.cos(b), flat) * pw(math.sin(a), round_) * size[2] / 2))
            k = noise.noise(Vector((p.x * 9 + seed, p.y * 5, p.z * 9))) + .6 * noise.noise(Vector((p.x * 24, p.y * 14 + seed, p.z * 24)))
            return m @ (p * (1 + k * crease / max(.05, min(size))))
        for j in range(1, v): rows.append([self.bm.verts.new(spot(math.tau * i / u, -math.pi / 2 + math.pi * j / v)) for i in range(u)])
        for a, b in zip(rows, rows[1:]):
            for i in range(u): self.bm.faces.new((a[i], b[i], b[(i + 1) % u], a[(i + 1) % u]))
        self.bm.faces.new(rows[0]); self.bm.faces.new(rows[-1][::-1]); self._own(set(self.bm.faces) - old, c, skin)
        if piping:
            ring = [m @ Vector((pw(math.cos(t), round_) * size[0] / 2 * 1.004, 0, pw(math.sin(t), round_) * size[2] / 2 * 1.004)) for t in [math.tau * i / 40 for i in range(41)]]
            self.tube(ring, .0055, piping, CLOTH, 5)
    def leg(self, a, b, r0, r1, c, skin=WOOD, sides=10):
        """A tapered round leg from a (floor) to b."""
        a, b = Vector(a), Vector(b); d = b - a; q = Vector((0, 1, 0)).rotation_difference(d.normalized()).to_matrix().to_4x4()
        self.turned([(0, 0), (r0 * .9, 0), (r0, .006), (r1, d.length)], a, c, skin, sides, q)
    def wheel(self, at, r=.03, w=.022):
        for s in (-1, 1): self.turned([(0, -w / 4), (r * .8, -w / 4), (r, 0), (r * .8, w / 4), (0, w / 4)], Vector(at) + Vector((s * w * .4, 0, 0)), DARK, PLAIN, 14, R(math.pi / 2, "Z"))
    def field(self, x, y, z, w, h, c, skin=WOOD, out=.012):
        """A framed panel on a front."""
        self.sweep([(0, 0), (0, out), (-.008, out + .005), (-.02, out + .005), (-.032, out * .3), (-.032, 0)], [(x - w / 2, y - h / 2, z), (x - w / 2, y + h / 2, z), (x + w / 2, y + h / 2, z), (x + w / 2, y - h / 2, z)], c, skin, closed=True)
        self.box((w - .06, h - .06, .006), (x, y, z + .002), dark(c, .93), skin, 0)

# --- Seats
def sofa(p, seats):
    w = {1: .92, 2: 1.55, 3: 2.15}[seats]; d, arm = .92, .17; inner = w - 2 * arm; one = inner / seats
    p.box((w - .06, .13, d - .10), (0, .20, 0), dark(A, .8), CLOTH, .02)
    for x in (-1, 1):
        for z in (-1, 1): p.leg((x * (w / 2 - .09), 0, z * (d / 2 - .10)), (x * (w / 2 - .12), .145, z * (d / 2 - .13)), .014, .025, B, WOOD)
        p.pillow((arm, .44, d - .02), (x * (w - arm) / 2, .365, .0), dark(A, .95), None, .26, .42, .004, dark(A, .75), 3 + x, 34, 16)
    p.pillow((w - .10, .62, .21), (0, .50, -d / 2 + .12), dark(A, .92), R(-.07, "X"), .16, .36, .004, None, 1, 40, 16)
    for i in range(seats):
        x = (i - (seats - 1) / 2) * one
        p.pillow((one - .008, .19, d - .27), (x, .365, .085), A, None, .22, .50, .010, dark(A, .75), i * 7)
        p.pillow((one - .02, .42, .21), (x, .645, -d / 2 + .27), dark(A, 1.04), R(-.20, "X"), .30, .55, .014, dark(A, .75), i * 5 + 2)
def chair(p):
    """A wooden chair with a curved back and a seat with a cushion."""
    for x in (-1, 1):
        p.leg((x * .200, 0, .195), (x * .185, .43, .175), .013, .020, A)
        q = [Vector((x * .195, 0, -.235)), Vector((x * .187, .24, -.195)), Vector((x * .182, .45, -.185)), Vector((x * .180, .68, -.215)), Vector((x * .174, .90, -.265))]
        p.tube(q, .0165, A, WOOD, 10); p.tube([(x * .190, .17, .185), (x * .188, .19, -.205)], .009, A, WOOD, 8)
        p.box((.02, .05, .34), (x * .183, .405, -.005), A, WOOD, .004)
    for z in (-.18, .17): p.box((.35, .05, .02), (0, .405, z), A, WOOD, .004)
    p.tube([(-.189, .18, .0), (.189, .18, .0)], .009, A, WOOD, 8)
    p.pillow((.44, .03, .42), (0, .435, -.003), A, None, .22, .30, 0, None, 0, 28, 8, WOOD); p.pillow((.405, .055, .385), (0, .468, .003), B, None, .24, .45, .006, dark(B, .7), 4, 30, 10)
    arc = lambda t, y, z, b: (t * .178, y, z - b * (1 - t * t)); T = [i / 6 - 1 for i in range(13)]
    for y, h, z, b in ((.86, .085, -.252, .035), (.655, .045, -.207, .030)):
        p.sweep([(-h / 2, -.008), (-h / 2 + .006, .009), (h / 2 - .006, .009), (h / 2, -.008)], [arc(t, y, z, b) for t in T], A, WOOD)
    for t in (-.62, -.31, 0, .31, .62): p.tube([arc(t, .66, -.205, .030), arc(t, .83, -.243, .034)], .008, A, WOOD, 7)
def cafe_chair(p):
    """Bent wood, as in old coffee houses: hoop, ring below the seat, woven seat."""
    n = 26; hoop = []
    for i in range(n + 1):
        t = i / n * 2 - 1; h = 1 - abs(t) ** 3.2; hoop.append((math.copysign(abs(t) ** .62, t) * .195, .44 + .46 * h, -.165 - .11 * h))
    for x in (-1, 1): p.tube([(x * .215, 0, -.24), (x * .205, .22, -.195), (x * .195, .44, -.165)], .014, A, WOOD, 10); p.leg((x * .185, 0, .205), (x * .150, .43, .150), .011, .016, A)
    p.tube(hoop, .0135, A, WOOD, 10)
    n = 22; p.tube([(math.copysign(abs((i / n) * 2 - 1) ** .6, (i / n) * 2 - 1) * .115, .45 + .33 * (1 - abs(i / n * 2 - 1) ** 3), -.170 - .085 * (1 - abs(i / n * 2 - 1) ** 3)) for i in range(n + 1)], .010, A, WOOD, 8)
    ring = [(math.cos(math.tau * i / 30) * .165, .24, math.sin(math.tau * i / 30) * .165) for i in range(31)]; p.tube(ring, .009, A, WOOD, 8)
    p.turned([(0, .425), (.195, .425), (.212, .435), (.212, .452), (.195, .462), (.17, .456), (0, .454)], (0, 0, 0), A, WOOD, 30); p.turned([(0, .455), (.168, .457), (.10, .452), (0, .450)], (0, .003, 0), B, CLOTH, 28)
def bar_stool(p):
    for k in range(4):
        a = math.tau * (k + .5) / 4; x, z = math.cos(a), math.sin(a); p.leg((x * .215, 0, z * .215), (x * .13, .70, z * .13), .011, .017, A)
    p.tube([(math.cos(math.tau * i / 28) * .186, .25, math.sin(math.tau * i / 28) * .186) for i in range(29)], .008, BRASS, METAL, 8)
    p.turned([(0, .69), (.165, .69), (.178, .70), (.178, .715), (0, .715)], (0, 0, 0), A, WOOD, 28); p.pillow((.36, .075, .36), (0, .745, 0), B, None, 1, .5, .006, dark(B, .7), 2, 30, 10)
def office_chair(p):
    for k in range(5):
        a = math.tau * k / 5; q = Vector((math.cos(a), 0, math.sin(a))); p.tube([Vector((0, .115, 0)) + q * .03, Vector((0, .10, 0)) + q * .16, Vector((0, .075, 0)) + q * .29], .017, STEEL, METAL, 8); p.wheel(q * .29 + Vector((0, .032, 0)))
    p.turned([(0, .07), (.042, .07), (.042, .14), (.030, .15), (.030, .28), (.018, .285), (.018, .40), (0, .40)], (0, 0, 0), DARK, PLAIN, 18); p.box((.26, .035, .30), (0, .405, 0), DARK, PLAIN, .01)
    p.pillow((.50, .10, .49), (0, .462, .01), A, None, .42, .50, .006, dark(A, .7), 3); p.pillow((.46, .56, .09), (0, .86, -.245), A, R(-.12, "X"), .42, .30, .006, dark(A, .7), 5, 30, 16)
    p.tube([(0, .41, -.10), (0, .42, -.27), (0, .58, -.31), (0, .80, -.295)], .019, DARK, PLAIN, 8)
    for x in (-1, 1): p.tube([(x * .20, .42, 0), (x * .285, .45, 0), (x * .295, .655, -.02)], .012, DARK, PLAIN, 8); p.pillow((.06, .032, .26), (x * .295, .67, .01), DARK, None, .5, .5, 0, None, 0, 20, 8, PLAIN)
def bench(p):
    """A long bench with a buttoned back for cafes and halls, 1.8 m."""
    w = 1.8; p.box((w, .30, .50), (0, .17, 0), B, WOOD, .01); p.box((w + .01, .035, .46), (0, .02, -.01), dark(B, .6), WOOD, .004); p.box((w, .86, .08), (0, .55, -.25), B, WOOD, .01)
    for x in (-.6, 0, .6): p.field(x, .17, .251, .56, .24, B); p.pillow((.595, .13, .47), (x, .375, .015), A, None, .20, .45, .008, dark(A, .7), x * 9)
    for i in range(6): p.pillow((.302, .46, .11), ((i - 2.5) * .30, .69, -.185), A, None, .40, .42, .006, None, i, 22, 14)
    p.box((w + .04, .045, .13), (0, .985, -.245), B, WOOD, .012)

# --- Tables and desks
def cafe_table(p):
    p.turned([(0, .725), (.355, .725), (.372, .735), (.376, .748), (.368, .757), (0, .757)], (0, 0, 0), A, MARBLE, 40); p.turned([(0, .706), (.33, .706), (.352, .716), (.352, .726), (0, .726)], (0, 0, 0), BRASS, METAL, 36)
    p.turned([(0, .02), (.045, .02), (.055, .09), (.035, .12), (.024, .16), (.021, .30), (.034, .34), (.036, .37), (.022, .41), (.021, .60), (.032, .65), (.10, .695), (.12, .71), (0, .71)], (0, 0, 0), DARK, PLAIN, 18)
    for k in range(4):
        a = math.tau * (k + .5) / 4; q = Vector((math.cos(a), 0, math.sin(a))); up = Vector((0, 1, 0)); p.tube([up * .10 + q * .03, up * .105 + q * .09, up * .07 + q * .17, up * .03 + q * .235, up * .022 + q * .28], .016, DARK, PLAIN, 8); p.turned([(0, 0), (.022, 0), (.024, .018), (.012, .028), (0, .028)], q * .28, DARK, PLAIN, 12)
def table(p):
    """A dining table for four or six, 1.6 x 0.9 m."""
    p.box((1.6, .034, .9), (0, .743, 0), A, WOOD, .010, None, 3); p.box((1.44, .075, .74), (0, .69, 0), dark(A, .9), WOOD, .004)
    for x in (-1, 1):
        for z in (-1, 1):
            p.turned([(0, 0), (.020, 0), (.026, .012), (.020, .05), (.027, .20), (.036, .40), (.026, .47), (.041, .50), (.041, .53), (.028, .55), (.042, .575), (0, .575)], (x * .70, 0, z * .35), A, WOOD, 16); p.box((.085, .16, .085), (x * .70, .645, z * .35), A, WOOD, .006)
def desk(p):
    """An office desk with drawers. The user sits at -z."""
    p.box((1.5, .036, .75), (0, .737, 0), A, WOOD, .008, None, 3); p.box((1.46, .42, .02), (0, .50, .33), dark(A, .95), WOOD, .003); p.field(0, .50, .34, 1.0, .34, A)
    for x in (-1, 1): p.box((.41, .66, .66), (x * .52, .385, -.01), dark(A, .95), WOOD, .006); p.box((.39, .06, .60), (x * .52, .03, -.01), dark(A, .5), WOOD, .004)
    for x in (-1, 1):
        for y, h in ((.625, .15), (.46, .15), (.235, .27)):
            p.box((.385, h, .018), (x * .52, y, -.348), A, WOOD, .005); p.tube([(x * .52 - .05, y, -.356), (x * .52 - .045, y, -.380), (x * .52 + .045, y, -.380), (x * .52 + .05, y, -.356)], .005, STEEL, METAL, 6)
def computer(p):
    """Stands on a table top at the origin. The user sits at -z."""
    p.box((.25, .012, .18), (0, .006, .14), DARK, PLAIN, .005); p.sweep([(-.03, 0), (-.03, .012), (.03, .012), (.03, 0)], [(0, .01, .17), (0, .20, .17), (0, .30, .155)], DARK, PLAIN)
    p.box((.56, .335, .026), (0, .335, .13), DARK, PLAIN, .008); p.box((.532, .300, .003), (0, .342, .1162), hexa("6fa3bd"), PLAIN, 0)
    for i, (x, y, w, h) in enumerate(((-.14, .40, .20, .13), (.13, .42, .22, .03), (.13, .36, .22, .03), (.10, .30, .16, .03), (-.14, .27, .20, .03))): p.box((w, h, .002), (x, y, .1145), hexa(("f1f4f2", "dfe8ea", "dfe8ea", "c8d8dc", "f0c36a")[i]), PLAIN, 0)
    p.box((.43, .016, .145), (0, .010, -.12), DARK, PLAIN, .005)
    for j in range(5):
        for i in range(14): p.box((.0235, .008, .021), (-.189 + i * .0291, .021, -.175 + j * .0268), hexa("3f454b"), PLAIN, .002)
    p.pillow((.062, .034, .105), (-.29, .016, -.12), DARK, None, .8, .7, 0, None, 0, 16, 8, PLAIN)
    p.turned([(0, 0), (.036, 0), (.040, .09), (.036, .09), (.033, .012), (0, .012)], (.36, 0, -.05), B, 13, 20); p.tube([(.398, .075, -.05), (.425, .068, -.05), (.425, .03, -.05), (.396, .022, -.05)], .005, B, 13, 6)
def files(p):
    p.box((.48, 1.32, .60), (0, .69, -.01), A, METAL, .008); p.box((.46, .04, .56), (0, .02, -.01), DARK, PLAIN, 0)
    for i in range(4): y = .20 + i * .32; p.box((.45, .30, .02), (0, y, .296), A, METAL, .006); p.box((.13, .035, .012), (0, y + .06, .31), STEEL, METAL, .004); p.box((.09, .035, .004), (0, y + .105, .308), CREAM, PLAIN, 0)

# --- Shops
def counter(p):
    """One metre of a shop counter. The keeper stands at -z. The game puts several side by side."""
    p.box((1.0, .90, .56), (0, .51, -.01), dark(A, .9), WOOD, 0); p.box((1.0, .09, .50), (0, .045, -.03), dark(A, .45), WOOD, 0)
    p.field(0, .53, .27, .90, .64, A, WOOD, .016); p.box((1.0, .05, .018), (0, .905, .278), A, WOOD, .003); p.box((1.0, .07, .022), (0, .13, .278), A, WOOD, .003)
    for x in (-.482, .482): p.box((.036, .74, .024), (x, .52, .28), A, WOOD, .004)
    p.box((1.0, .045, .74), (0, .985, .01), B, MARBLE, 0); p.box((1.0, .018, .70), (0, .955, .01), dark(A, .8), WOOD, 0)
def counter_end(p):
    p.box((.05, .96, .62), (0, .48, 0), A, WOOD, .008); p.box((.075, .049, .78), (.02, .985, .01), B, MARBLE, .012, None, 3); p.box((.062, .10, .64), (.004, .05, 0), dark(A, .5), WOOD, .006)
    p.sweep([(0, 0), (0, .010), (-.02, .014), (-.03, .002), (-.03, 0)], [(.025, .16, -.24), (.025, .87, -.24), (.025, .87, .24), (.025, .16, .24)], A, WOOD, closed=True, up=Vector((1, 0, 0)))
def till(p):
    p.box((.36, .10, .38), (0, .05, 0), DARK, PLAIN, .010); p.box((.32, .065, .008), (0, .045, -.192), hexa("3c4248"), PLAIN, .003); p.turned([(0, 0), (.007, 0), (.007, .006), (0, .006)], (0, .05, -.196), STEEL, METAL, 10, R(-math.pi / 2, "X"))
    p.box((.10, .16, .05), (0, .17, .05), DARK, PLAIN, .01); p.box((.33, .235, .022), (0, .30, .03), DARK, PLAIN, .008, R(.35, "X")); p.box((.305, .205, .003), (0, .305, .0165), hexa("7fb0bd"), PLAIN, 0, R(.35, "X"))
    for i in range(3):
        for j in range(4): p.box((.044, .04, .002), (.02 + i * .05, .245 + j * .043, .0365 - (j * .043 - .06) * .36 - .022), hexa(("f0b95a", "f4f3ec", "9fd0b4")[(i + j) % 3]), PLAIN, 0, R(.35, "X"))
    p.box((.15, .075, .014), (0, .33, .075), DARK, PLAIN, .004); p.box((.13, .05, .002), (0, .33, .083), hexa("7fe0b0"), PLAIN, 0)
    p.box((.13, .11, .16), (.27, .055, -.03), hexa("33383d"), PLAIN, .012); p.box((.085, .10, .002), (.27, .14, -.02), hexa("fbfaf4"), PLAIN, 0, R(-.3, "X")); p.box((.08, .03, .15), (-.27, .035, .10), hexa("33383d"), PLAIN, .008, R(-.35, "X"))
def show_case(p):
    """A glass case for cakes and bread, 1.4 m wide. The game adds the panes."""
    w = 1.4; p.box((w, .42, .66), (0, .28, 0), A, WOOD, .012); p.box((w - .06, .07, .60), (0, .035, 0), dark(A, .45), WOOD, 0)
    for x in (-.45, 0, .45): p.field(x, .28, .33, .42, .32, A)
    p.box((w + .02, .035, .70), (0, .505, 0), B, MARBLE, .008)
    for x in (-1, 1): p.tube([(x * (w / 2 - .015), .52, .325), (x * (w / 2 - .015), .98, .325), (x * (w / 2 - .015), 1.13, .27), (x * (w / 2 - .015), 1.22, .13), (x * (w / 2 - .015), 1.235, -.33), (x * (w / 2 - .015), .52, -.33)], .011, BRASS, METAL, 8)
    for y, z in ((.985, .325), (1.235, -.33), (1.225, .12)): p.tube([(-w / 2 + .01, y, z), (w / 2 - .01, y, z)], .010, BRASS, METAL, 8)
    for y, d, z in ((.76, .54, -.03), (.99, .40, -.09)):
        p.box((w - .06, .010, d), (0, y, z), hexa("cfdcdc"), PLAIN, .002); p.box((w - .06, .022, .006), (0, y, z + d / 2), BRASS, METAL, 0)
        for x in (-1, 1): p.tube([(x * (w / 2 - .04), y - .01, z - d / 2), (x * (w / 2 - .04), y - .01, z + d / 2)], .006, STEEL, METAL, 6)
    p.box((w - .08, .02, .03), (0, 1.21, .05), hexa("fff2d0"), PLAIN, .006)
    for i in range(6): p.box((.09, .055, .003), ((i - 2.5) * .22, .775 if i % 2 else 1.005, .245 if i % 2 else .113), hexa("2b2f2c"), PLAIN, 0, R(-.25, "X"))
def gondola(p):
    """Shelves with two sides for the middle of a shop: 1.5 m long, 1.5 m high. Boards at .16, .56 and .96, the top at 1.36."""
    w = 1.5; p.box((w - .04, 1.30, .025), (0, .75, 0), dark(A, .92), WOOD, .002); p.box((w - .06, .10, .78), (0, .055, 0), dark(A, .5), WOOD, .004)
    for x in (-1, 1):
        prof = [(-.43, 0), (-.43, .20), (-.25, 1.36), (-.20, 1.46), (.20, 1.46), (.25, 1.36), (.43, .20), (.43, 0)]; old = set(p.bm.faces)
        e = [[p.bm.verts.new((x * (w / 2 - .02) + q * .018, y, z)) for z, y in prof] for q in (-1, 1)]
        for j in range(8): p.bm.faces.new((e[0][j], e[0][(j + 1) % 8], e[1][(j + 1) % 8], e[1][j]))
        p.bm.faces.new(e[0]); p.bm.faces.new(e[1]); p._own(set(p.bm.faces) - old, A, WOOD)
    for s in (-1, 1):
        for y, d in ((.145, .40), (.545, .34), (.945, .28)):
            p.box((w - .075, .026, d), (0, y, s * (d / 2 + .005)), A, WOOD, .003); p.box((w - .08, .038, .008), (0, y + .002, s * (d + .008)), hexa("e8dfc6"), PLAIN, .002)
            for i in range(4): p.box((.085, .030, .003), ((i - 1.5) * .34, y + .002, s * (d + .0135)), hexa("c8473a") if (i + int(y * 9)) % 4 == 0 else hexa("fbfaf4"), PLAIN, 0)
    p.box((w - .03, .03, .46), (0, 1.345, 0), A, WOOD, .006); p.box((w * .62, .19, .022), (0, 1.555, 0), B, WOOD, .008)
def fridge_case(p):
    """A tall fridge with a glass door for drinks. The game fills the boards at .30 + .33 k and adds the pane."""
    c = dark(A, 1); w, d = .72, .66
    for x in (-1, 1): p.box((.035, 1.92, d), (x * (w / 2 - .018), 1.0, 0), c, PLAIN, .008)
    p.box((w, .24, d), (0, .14, 0), c, PLAIN, .010); p.box((w, .30, d), (0, 1.86, 0), c, PLAIN, .010); p.box((w - .04, 1.90, .03), (0, 1.0, -d / 2 + .02), hexa("eef2f2"), PLAIN, 0)
    for k in range(5): y = .285 + k * .285; p.box((w - .08, .008, d - .12), (0, y, .0), hexa("d6dddd"), PLAIN, 0); [p.tube([(x, y + .006, .24), (x, y + .045, .245)], .003, STEEL, METAL, 5) for x in (-.24, -.08, .08, .24)]; p.tube([(-w / 2 + .05, y + .045, .245), (w / 2 - .05, y + .045, .245)], .003, STEEL, METAL, 5)
    for x in (-1, 1): p.box((.05, 1.44, .03), (x * (w / 2 - .035), .985, d / 2 + .012), DARK, PLAIN, .006); p.box((.012, 1.36, .012), (x * (w / 2 - .066), .985, d / 2 - .02), hexa("f4fbff"), PLAIN, 0)
    for y in (.285, 1.69): p.box((w - .02, .05, .03), (0, y, d / 2 + .012), DARK, PLAIN, .006)
    p.tube([(w / 2 - .045, .80, d / 2 + .028), (w / 2 - .045, .82, d / 2 + .065), (w / 2 - .045, 1.18, d / 2 + .065), (w / 2 - .045, 1.20, d / 2 + .028)], .009, STEEL, METAL, 8)
    for i in range(9): p.box((w - .16, .008, .006), (0, .075 + i * .016, d / 2 + .003), DARK, PLAIN, 0)
    p.box((w - .10, .17, .006), (0, 1.87, d / 2 + .003), B, PLAIN, .002)
def coffee_machine(p):
    p.box((.72, .06, .52), (0, .07, 0), STEEL, METAL, .012); p.box((.70, .20, .30), (0, .34, -.09), A, PLAIN, .03, None, 4); p.box((.74, .055, .50), (0, .465, -.01), STEEL, METAL, .015); p.box((.68, .16, .08), (0, .17, -.18), STEEL, METAL, .008)
    for x in (-1, 1):
        p.box((.03, .42, .42), (x * .355, .27, -.03), DARK, PLAIN, .012)
        for z in (-.18, .18): p.turned([(0, 0), (.022, 0), (.018, .045), (0, .045)], (x * .30, 0, z), DARK, PLAIN, 10)
    p.box((.62, .012, .26), (0, .106, .11), DARK, PLAIN, 0); [p.box((.60, .006, .008), (0, .115, .0 + i * .024), STEEL, METAL, 0) for i in range(10)]
    for x in (-.17, .17):
        p.turned([(0, 0), (.042, 0), (.046, .02), (.046, .07), (0, .07)], (x, .235, .10), STEEL, METAL, 20); p.tube([(x, .245, .13), (x, .235, .22), (x, .225, .29)], .013, DARK, PLAIN, 10); p.tube([(x - .012, .235, .10), (x - .014, .205, .105)], .005, STEEL, METAL, 6)
        p.turned([(0, 0), (.022, 0), (.034, .05), (.030, .05), (.018, .006), (0, .006)], (x, .118, .10), CREAM, 13, 18)
        p.turned([(0, 0), (.030, 0), (.030, .010), (0, .010)], (x, .36, .062), CREAM, PLAIN, 20, R(math.pi / 2, "X"))
    for x in (-.31, .31): p.tube([(x, .40, .12), (x, .36, .20), (x, .22, .215), (x * .97, .16, .20)], .006, STEEL, METAL, 7); p.turned([(0, 0), (.020, 0), (.020, .02), (0, .02)], (x, .40, .115), DARK, PLAIN, 10, R(math.pi / 2, "X"))
    p.tube([(-.34, .53, .22), (-.34, .54, .22), (.34, .54, .22), (.34, .53, .22)], .006, STEEL, METAL, 6)
    for i in range(12): p.turned([(0, 0), (.020, 0), (.036, .052), (.032, .052), (.017, .006), (0, .006)], (-.29 + (i % 6) * .115, .493, -.12 + (i // 6) * .115), CREAM, 13, 14)
def cake_stand(p):
    p.turned([(0, 0), (.075, 0), (.078, .008), (.022, .022), (.016, .05), (.016, .09), (.05, .105), (.15, .112), (.158, .122), (.150, .124), (0, .118)], (0, 0, 0), A, 13, 32)
    for r, y in ((.118, .12), (.112, .152)): p.turned([(0, y), (r, y), (r + .004, y + .006), (r + .002, y + .028), (0, y + .032)], (0, 0, 0), B, PLAIN, 32)
    p.turned([(0, .182), (.119, .180), (.123, .184), (.121, .196), (.10, .202), (0, .203)], (0, 0, 0), C, PLAIN, 32)
    for i in range(10): a = math.tau * i / 10; p.turned([(0, 0), (.014, 0), (.011, .010), (.004, .020), (0, .021)], (math.cos(a) * .098, .200, math.sin(a) * .098), C, PLAIN, 10); p.turned([(0, 0), (.007, .003), (.009, .010), (.005, .016), (0, .017)], (math.cos(a) * .098, .216, math.sin(a) * .098), hexa("b3202c"), PLAIN, 10)
def mannequin(p):
    """A figure without a face in a long robe with a belt."""
    p.turned([(0, 0), (.20, 0), (.20, .014), (.05, .026), (.014, .04), (.014, .35), (0, .35)], (0, 0, 0), STEEL, METAL, 28); n, rows = 44, []
    prof = [(.235, .145, .17), (.225, .14, .30), (.205, .125, .55), (.180, .112, .80), (.158, .102, .98), (.150, .098, 1.04), (.172, .108, 1.15), (.192, .115, 1.27), (.196, .105, 1.36), (.170, .088, 1.42), (.110, .068, 1.465), (.062, .055, 1.49)]; old = set(p.bm.faces)
    for a, b, y in prof:
        fold = max(0, 1.0 - y) * .055; rows.append([p.bm.verts.new((math.cos(t) * a * (1 + fold * math.sin(t * 11 + y)), y, math.sin(t) * b * (1 + fold * math.sin(t * 11 + y)))) for t in [math.tau * i / n for i in range(n)]])
    for a, b in zip(rows, rows[1:]):
        for i in range(n): p.bm.faces.new((a[i], b[i], b[(i + 1) % n], a[(i + 1) % n]))
    p.bm.faces.new(rows[0]); p.bm.faces.new(rows[-1][::-1]); p._own(set(p.bm.faces) - old, A, CLOTH)
    p.turned([(0, 0), (.056, 0), (.052, .05), (.056, .07), (.035, .085), (.018, .09), (.022, .115), (0, .13)], (0, 1.475, 0), hexa("d8c4a4"), WOOD, 20)
    for y0, y1 in ((.985, 1.045),): p.tube([(math.cos(math.tau * i / 36) * .158, (y0 + y1) / 2, math.sin(math.tau * i / 36) * .105) for i in range(37)], .018, B, CLOTH, 8)
    for x in (-1, 1): p.tube([(x * .175, 1.37, 0), (x * .235, 1.25, .005), (x * .262, 1.05, .02), (x * .272, .84, .045)], .044, A, CLOTH, 14); p.tube([(x * .272, .85, .044), (x * .273, .83, .046)], .050, B, CLOTH, 14); p.tube([(x * .022, 1.46, .066), (x * .02, 1.25, .118), (x * .018, 1.06, .106)], .006, B, CLOTH, 6)
def clothes_rail(p):
    """A rail with robes and shirts on hangers, 1.5 m. Their colours come from the three slots."""
    for x in (-.75, .75): p.tube([(x, .05, 0), (x, 1.62, 0)], .015, STEEL, METAL, 10); p.tube([(x, .05, -.24), (x, .05, .24)], .013, STEEL, METAL, 8); [p.wheel((x, .03, z), .028) for z in (-.23, .23)]
    p.tube([(-.78, 1.60, 0), (.78, 1.60, 0)], .015, STEEL, METAL, 10); hung(p, 15, -.66, .094)
def hung(p, n, x0, step, up=0, z=0, seed=4, deep=1):
    """Robes and shirts on hangers, on a rail at 1.60 + up."""
    rnd = random.Random(seed)
    for i in range(n):
        x = x0 + i * step; c = (A, B, C, dark(A, .7), dark(B, 1.1), dark(C, .8), CREAM)[i * 5 % 7]; long = (1.02, .74, 1.10)[i % 3]; y = 1.48; t = R(rnd.uniform(-.14, .14), "Y"); m = Matrix.Translation((x, up, z)) @ t
        p.tube([m @ Vector(q) for q in ((0, 1.615, -.012), (0, 1.625, .012), (0, 1.60, .022), (0, 1.565, .004), (0, 1.545, 0))], .0025, STEEL, METAL, 5); old = set(p.bm.faces); rows = []
        for k in range(7):
            f = k / 6; h = y + .04 - f * long; half = (.055, .185, .215, .205, .205, .215, .235)[k] * deep; th = (.012, .022, .028, .026, .026, .028, .032)[k]
            rows.append([p.bm.verts.new(m @ Vector((math.sin(a) * th * (1 + .5 * f * math.sin(a * 0 + 7 * math.cos(a) + i)), h - (abs(math.cos(a)) * .05 if k == 1 else 0), math.cos(a) * half))) for a in [math.tau * q / 20 for q in range(20)]])
        for a, b in zip(rows, rows[1:]):
            for q in range(20): p.bm.faces.new((a[q], a[(q + 1) % 20], b[(q + 1) % 20], b[q]))
        p.bm.faces.new(rows[0]); p.bm.faces.new(rows[-1][::-1]); p._own(set(p.bm.faces) - old, c, CLOTH)
def crate(p):
    """A slatted box for fruit and bread."""
    w, d, h = .60, .42, .30
    for s in (-1, 1):
        for y in (.05, .15, .25): p.box((w, .078, .014), (0, y, s * (d / 2 - .007)), dark(A, .92 + .06 * math.sin(y * 50 + s)), WOOD, .003); p.box((.014, .078, d - .03), (s * (w / 2 - .007), y, 0), dark(A, .96), WOOD, .003)
        for z in (-1, 1): p.box((.030, h, .030), (s * (w / 2 - .03), h / 2, z * (d / 2 - .028)), dark(A, .85), WOOD, .003)
    for i in range(5): p.box((w - .03, .012, .074), (0, .016, (i - 2) * .080), dark(A, .9), WOOD, .002)
def basket(p):
    n = 28
    for k in range(12): y = .012 + k * .021; r = .17 + .055 * math.sin(k / 11 * 1.5); p.tube([(math.cos(math.tau * i / n) * (r + .005 * (-1) ** (i + k)), y, math.sin(math.tau * i / n) * (r + .005 * (-1) ** (i + k))) for i in range(n + 1)], .012, dark(A, .86 + .14 * (k % 2)), PLAIN, 5)
    p.turned([(0, .006), (.16, .006), (.16, .014), (0, .014)], (0, 0, 0), dark(A, .8), PLAIN, 24); p.tube([(math.cos(math.tau * i / n) * .228, .262, math.sin(math.tau * i / n) * .228) for i in range(n + 1)], .015, A, PLAIN, 7)
def sack(p):
    p.pillow((.44, .56, .40), (0, .27, 0), A, None, .72, .62, .022, None, 3, 30, 18); p.turned([(.17, .47), (.20, .53), (.205, .58), (.185, .60), (.170, .575), (.15, .55), (0, .54)], (0, 0, 0), dark(A, 1.05), CLOTH, 26); p.turned([(0, .55), (.16, .555), (.10, .60), (0, .615)], (0, 0, 0), B, PLAIN, 22)

# --- Homes. A is wood or paint, B is cloth or a second tone.
WHITE_, CER = hexa("f1f2ef"), 13
def bed(p, w):
    """2.05 m long, the head at -z. The cover is a sheet of cloth that hangs over the sides."""
    l = 2.05; y0 = .30
    for x in (-1, 1): p.box((.035, .20, l - .12), (x * (w / 2 - .02), .26, 0), A, WOOD, .006); p.leg((x * (w / 2 - .06), 0, l / 2 - .08), (x * (w / 2 - .06), .20, l / 2 - .08), .020, .030, A); p.box((.07, 1.06, .07), (x * (w / 2 - .03), .53, -l / 2 + .04), A, WOOD, .010); p.turned([(0, 0), (.026, 0), (.038, .02), (.030, .05), (0, .062)], (x * (w / 2 - .03), 1.06, -l / 2 + .04), A, WOOD, 16)
    p.box((w - .08, .62, .03), (0, .66, -l / 2 + .04), A, WOOD, .004); p.box((w + .02, .05, .07), (0, .99, -l / 2 + .04), A, WOOD, .012); n = 3 if w > 1.2 else 2
    for i in range(n): p.field((i - (n - 1) / 2) * (w - .12) / n, .70, -l / 2 + .056, (w - .12) / n - .03, .44, A)
    p.box((w + .02, .32, .04), (0, .30, l / 2 - .02), A, WOOD, .010); p.pillow((w - .05, .20, l - .12), (0, y0 + .10, .01), WHITE_, None, .10, .32, .002, dark(WHITE_, .85), 0, 44, 12)
    old = set(p.bm.faces); nx, nz = 34, 40; rows = []; hx = w / 2 + .012; z0 = -l / 2 + .62; z1 = l / 2 + .005
    for j in range(nz + 1):
        row = []
        for i in range(nx + 1):
            u, t = i / nx * 2 - 1, j / nz; a = abs(u); top = min(1, a / .80); down = max(0, (a - .80) / .20); z = z0 + (z1 - z0) * min(1, t / .88); fall = max(0, (t - .88) / .12)
            wr = noise.noise(Vector((u * 3.2, z * 4, 1))) * .010 + noise.noise(Vector((u * 8, z * 9, 7))) * .005
            x = math.copysign(top * hx, u); y = y0 + .222 + wr * (1 - down) - .03 * max(0, top - .85) / .15 - down * (.235 + .015 * math.sin(z * 9)); side = down * .014 * math.sin(z * 26 + u)
            y = min(y, y0 + .225 + wr - fall * .20); row.append(p.bm.verts.new((x + math.copysign(side, u), max(.13, y), z + fall * .02 + .006 * math.sin(x * 24) * fall)))
        rows.append(row)
    for a, b in zip(rows, rows[1:]):
        for i in range(nx): p.bm.faces.new((a[i], b[i], b[i + 1], a[i + 1]))
    p._own(set(p.bm.faces) - old, B, CLOTH); p.pillow((w - .01, .035, .26), (0, y0 + .232, z0 + .10), dark(B, 1.18), None, .10, .5, .006, None, 3, 44, 8)
    many = 2 if w > 1.2 else 1
    for i in range(many): x = (i - (many - 1) / 2) * w * .47; p.pillow((min(.66, w * .8 / many + .06), .17, .42), (x, y0 + .29, -l / 2 + .33), WHITE_, R(.28, "X"), .42, .62, .016, dark(WHITE_, .8), i * 6 + 2); 
    p.pillow((.44, .30, .12), (0, y0 + .36, -l / 2 + .56), B, R(-.42, "X"), .42, .5, .010, dark(B, .7), 9, 26, 12)
def coffee_table(p):
    """1.2 x .40 x .65 with a board below."""
    p.box((1.2, .030, .65), (0, .385, 0), A, WOOD, .012, None, 3); p.box((1.04, .055, .50), (0, .345, 0), dark(A, .88), WOOD, .004); p.box((1.0, .018, .46), (0, .13, 0), A, WOOD, .004)
    for x in (-1, 1):
        for z in (-1, 1): p.leg((x * .54, 0, z * .27), (x * .50, .37, z * .235), .013, .025, A)
def side_table(p):
    """.55 x .55 x .42 with a drawer."""
    p.box((.55, .026, .42), (0, .537, 0), A, WOOD, .008, None, 3); p.box((.49, .15, .36), (0, .45, 0), dark(A, .94), WOOD, .004); p.box((.43, .115, .016), (0, .45, .184), A, WOOD, .005); p.turned([(0, 0), (.007, 0), (.007, .012), (.015, .018), (.012, .028), (0, .030)], (0, .45, .190), BRASS, METAL, 14, R(math.pi / 2, "X")); p.box((.46, .014, .33), (0, .15, 0), A, WOOD, .003)
    for x in (-1, 1):
        for z in (-1, 1): p.leg((x * .235, 0, z * .17), (x * .225, .40, z * .16), .012, .021, A)
def drawers(p):
    """A chest of six drawers, 1.0 x .85 x .50."""
    p.box((1.0, .03, .50), (0, .835, 0), A, WOOD, .010, None, 3); p.box((.96, .70, .46), (0, .47, -.005), dark(A, .92), WOOD, .004); p.box((.98, .05, .48), (0, .105, 0), A, WOOD, .012)
    for x in (-1, 1):
        for z in (-1, 1): p.leg((x * .43, 0, z * .19), (x * .43, .09, z * .19), .017, .030, A)
        for i in range(3): y = .235 + i * .225; p.box((.462, .205, .018), (x * .238, y, .230), A, WOOD, .005); p.field(x * .238, y, .238, .43, .175, A, WOOD, .006); [p.turned([(0, 0), (.007, 0), (.007, .012), (.015, .018), (.012, .028), (0, .030)], (x * .238 + q * .11, y, .243), BRASS, METAL, 14, R(math.pi / 2, "X")) for q in (-1, 1)]
def wardrobe(p):
    """Three doors and two drawers, 1.5 x 2.1 x .60."""
    p.box((1.46, 1.92, .56), (0, 1.04, -.01), dark(A, .92), WOOD, .004); p.box((1.44, .09, .52), (0, .045, -.01), dark(A, .55), WOOD, .004)
    p.sweep([(0, 0), (.02, .0), (.035, .02), (.045, .05), (.06, .06), (.06, .085), (0, .085)], [(.73, 2.0, -.29), (.73, 2.0, .27), (-.73, 2.0, .27), (-.73, 2.0, -.29)], A, WOOD, up=Vector((0, 1, 0))); p.box((1.50, .02, .58), (0, 2.085, -.005), A, WOOD, .004)
    for i in range(3):
        x = (i - 1) * .485; p.box((.475, 1.48, .022), (x, 1.24, .278), A, WOOD, .005); p.field(x, 1.60, .289, .40, .62, A); p.field(x, .87, .289, .40, .60, A); hx = x + (.19 if i < 2 else -.19)
        p.tube([(hx, 1.16, .292), (hx, 1.165, .322), (hx, 1.285, .322), (hx, 1.29, .292)], .006, BRASS, METAL, 8)
    for x in (-.364, .364): p.box((.715, .34, .022), (x, .305, .278), A, WOOD, .005); p.field(x, .305, .289, .64, .27, A); [p.turned([(0, 0), (.007, 0), (.007, .012), (.015, .018), (.012, .028), (0, .030)], (x + q * .16, .305, .295), BRASS, METAL, 14, R(math.pi / 2, "X")) for q in (-1, 1)]
def wardrobe_case(p):
    """The hollow wardrobe at home, 1.40 x 2.15 x .65, without its doors. The doors hang at x = +-.68, z = .285."""
    for x in (-1, 1): p.box((.035, 1.96, .58), (x * .6825, 1.09, -.02), A, WOOD, .003); p.box((.006, 1.90, .55), (x * .662, 1.09, -.02), B, WOOD, 0)
    p.box((1.40, .035, .60), (0, .115, -.01), A, WOOD, .004); p.box((1.33, .006, .56), (0, .1355, -.02), B, WOOD, 0); p.box((1.33, .09, .54), (0, .053, -.03), dark(A, .55), WOOD, .004)
    p.box((1.33, 1.92, .014), (0, 1.09, -.303), B, WOOD, 0); p.box((1.40, .035, .60), (0, 2.053, -.01), A, WOOD, .004); p.box((1.33, .020, .50), (0, 1.87, -.04), B, WOOD, .003)
    p.sweep([(0, 0), (.012, .0), (.022, .02), (.030, .045), (.040, .050), (.040, .070), (0, .070)], [(.70, 2.068, -.31), (.70, 2.068, .29), (-.70, 2.068, .29), (-.70, 2.068, -.31)], A, WOOD, up=Vector((0, 1, 0))); p.box((1.46, .016, .62), (0, 2.142, -.005), A, WOOD, .004)
    p.tube([(-.66, 1.76, -.02), (.66, 1.76, -.02)], .0125, STEEL, METAL, 14)
    for x in (-1, 1): p.turned([(0, 0), (.026, 0), (.026, .006), (.017, .010), (.017, .018), (0, .018)], (x * .660, 1.76, -.02), BRASS, METAL, 18, R(x * math.pi / 2, "Z"))
def wardrobe_clothes(p): hung(p, 11, -.56, .112, .1475, -.02, 9)
def wardrobe_door(p, s):
    """One door, .675 x 1.90 x .022 and its frame. The hinge is in the origin, the door reaches to the other side; its foot is at y = .14."""
    w, h, y0 = .675, 1.90, .14; x = s * (w / 2 + .003); p.box((w, h, .022), (x, y0 + h / 2, .012), A, WOOD, .004); p.box((w - .05, h - .06, .004), (x, y0 + h / 2, -.001), B, WOOD, 0)
    p.field(x, y0 + 1.30, .023, w - .12, 1.00, A); p.field(x, y0 + .42, .023, w - .12, .62, A); hx = s * (w - .035)
    p.tube([(hx, 1.02, .023), (hx, 1.025, .056), (hx, 1.165, .056), (hx, 1.17, .023)], .0065, BRASS, METAL, 10)
    for y in (.32, 1.09, 1.86): p.tube([(0, y - .035, .010), (0, y + .035, .010)], .0065, BRASS, METAL, 10); p.box((.030, .055, .003), (s * .018, y, -.001), BRASS, METAL, 0)
def wardrobe_left(p): wardrobe_door(p, 1)
def wardrobe_right(p): wardrobe_door(p, -1)
def fridge_case(p):
    """A hollow fridge, .95 x 1.95 x .78: cold room above .62, freezer below. The doors hang at x = -.465, z = .315."""
    white = hexa("eef4f6"); hull = dark(A, .94)
    for x in (-1, 1): p.box((.045, 1.88, .66), (x * .4525, 1.01, -.055), hull, METAL, .010); p.box((.006, 1.80, .62), (x * .427, 1.01, -.04), white, PLAIN, 0)
    p.box((.95, .045, .66), (0, 1.9275, -.055), hull, METAL, .010); p.box((.86, .006, .62), (0, 1.902, -.04), white, PLAIN, 0); p.box((.95, .050, .66), (0, .095, -.055), hull, METAL, .006); p.box((.86, .006, .62), (0, .123, -.04), white, PLAIN, 0)
    p.box((.95, 1.86, .040), (0, 1.01, -.365), hull, METAL, .006); p.box((.86, 1.78, .006), (0, 1.01, -.342), white, PLAIN, 0); p.box((.86, .055, .62), (0, .62, -.04), white, PLAIN, .006)
    p.box((.86, .055, .52), (0, .045, -.09), DARK, PLAIN, 0); [p.box((.80, .006, .004), (0, .026 + i * .012, .172), hexa("4a5055"), PLAIN, 0) for i in range(4)]
    glass = hexa("cfe2e8")
    for y in (.90, 1.24, 1.58): p.box((.846, .008, .50), (0, y, -.07), glass, PLAIN, 0); p.box((.846, .018, .014), (0, y, .184), white, PLAIN, .004); [p.box((.012, .012, .50), (x * .418, y - .010, -.07), white, PLAIN, 0) for x in (-1, 1)]
    for x in (-1, 1): p.box((.410, .012, .50), (x * .212, .662, -.07), glass, PLAIN, .002); p.box((.410, .165, .012), (x * .212, .745, .180), glass, PLAIN, .005); p.box((.410, .165, .008), (x * .212, .745, -.318), glass, PLAIN, 0); [p.box((.008, .165, .50), (x * .212 + k * .201, .745, -.07), glass, PLAIN, 0) for k in (-1, 1)]; p.box((.12, .016, .014), (x * .212, .805, .190), white, PLAIN, .005)
    p.box((.17, .035, .10), (0, 1.878, -.06), hexa("fbfdf5"), PLAIN, .008)
def fridge_door(p, y0, h, bar, racks):
    """The hinge is in the origin (left side), the door reaches to +x, .93 wide and .065 thick."""
    w = .93; x = w / 2; y = y0 + h / 2; p.box((w, h, .060), (x, y, .040), A, METAL, .014, None, 4); p.box((w - .06, h - .06, .010), (x, y, .006), hexa("eef4f6"), PLAIN, .003)
    p.sweep([(0, 0), (0, .010), (-.014, .010), (-.014, 0)], [(.016, y0 + .016, .003), (.016, y0 + h - .016, .003), (w - .016, y0 + h - .016, .003), (w - .016, y0 + .016, .003)], hexa("8f979b"), PLAIN, closed=True)
    p.tube([(w - .07, bar[0], .068), (w - .07, bar[0] + .012, .112), (w - .07, bar[1] - .012, .112), (w - .07, bar[1], .068)], .0115, STEEL, METAL, 12)
    for k in racks: p.box((.76, .010, .095), (x, k, -.045), hexa("cfe2e8"), PLAIN, .002); p.box((.76, .070, .008), (x, k + .035, -.092), hexa("cfe2e8"), PLAIN, .003); [p.box((.008, .070, .095), (x + q * .38, k + .035, -.045), hexa("cfe2e8"), PLAIN, 0) for q in (-1, 1)]
def fridge_top(p):
    fridge_door(p, .645, 1.29, (.86, 1.34), (.74, 1.12, 1.50)); p.box((.16, .06, .003), (.24, 1.70, .0705), hexa("1a2024"), PLAIN, .006); p.box((.06, .025, .002), (.24, 1.702, .0725), hexa("7fd6e6"), PLAIN, 0)
    for k in range(5): p.box((.085, .085 + .035 * (k % 2), .002), (.20 + k * .118, 1.38 + .10 * (k % 2), .0708), [hexa(c) for c in ("f4e08a", "f6f2e6", "bcd7e0", "e3a9a0", "cfe0b8")][k], PLAIN, 0, R((k - 2) * .06, "Z"))
def fridge_low(p): fridge_door(p, .135, .495, (.30, .56), ())
def tv_unit(p):
    """1.9 x .55 x .45: a slatted door on each side, two open boards in the middle."""
    p.box((1.9, .03, .45), (0, .535, 0), A, WOOD, .008, None, 3); p.box((1.86, .025, .43), (0, .135, 0), A, WOOD, .004); p.box((1.86, .39, .012), (0, .33, -.21), dark(A, .75), WOOD, 0); p.box((.66, .018, .38), (0, .34, -.01), A, WOOD, .003)
    for x in (-.93, -.34, .34, .93): p.box((.024, .385, .42), (x, .33, 0), A, WOOD, .003)
    for s in (-1, 1):
        for i in range(17): p.box((.021, .355, .016), (s * .635 + (i - 8) * .0335, .333, .205), A, WOOD, .004)
        p.box((.57, .36, .008), (s * .635, .333, .194), dark(A, .5), WOOD, 0)
        for z in (-1, 1): p.leg((s * .84, 0, z * .165), (s * .80, .125, z * .14), .013, .022, dark(A, .8))
    p.box((.38, .055, .24), (0, .175, .02), DARK, PLAIN, .006); p.box((.30, .040, .20), (-.05, .37, .02), DARK, PLAIN, .006)
def kitchen_body(p, h=.86):
    p.box((.90, h - .10, .56), (0, .10 + (h - .10) / 2, -.02), dark(A, .9), WOOD, .002); p.box((.90, .10, .50), (0, .05, -.04), DARK, PLAIN, 0)
def kitchen_top(p): p.box((.90, .04, .62), (0, .88, 0), B, MARBLE, .005); p.box((.90, .09, .016), (0, .945, -.302), B, MARBLE, .003)
def pull(p, x0, x1, y, z): p.tube([(x0, y, z), (x0, y, z + .028), (x1, y, z + .028), (x1, y, z)], .0055, STEEL, METAL, 8)
def kitchen_door(p):
    kitchen_body(p); kitchen_top(p)
    for x in (-.2255, .2255): p.box((.443, .735, .02), (x, .482, .270), A, WOOD, .004); p.field(x, .482, .280, .39, .68, A)
    for s in (-1, 1): p.tube([(s * .045, .66, .285), (s * .045, .66, .313), (s * .045, .78, .313), (s * .045, .78, .285)], .0055, STEEL, METAL, 8)
def kitchen_drawer(p):
    kitchen_body(p); kitchen_top(p)
    for y, h in ((.775, .15), (.555, .27), (.265, .30)): p.box((.894, h - .006, .02), (0, y, .270), A, WOOD, .004); p.field(0, y, .280, .84, h - .06, A, WOOD, .008); pull(p, -.09, .09, y + h * .18, .290)
def kitchen_sink(p):
    kitchen_body(p, .66)
    for x in (-1, 1): p.box((.018, .76, .56), (x * .441, .48, -.02), dark(A, .9), WOOD, 0)
    for x in (-.2255, .2255): p.box((.443, .735, .02), (x, .482, .270), A, WOOD, .004); p.field(x, .482, .280, .39, .68, A)
    for s in (-1, 1): p.tube([(s * .045, .66, .285), (s * .045, .66, .313), (s * .045, .78, .313), (s * .045, .78, .285)], .0055, STEEL, METAL, 8)
    for x in (-.39, .39): p.box((.12, .04, .62), (x, .88, 0), B, MARBLE, 0)
    p.box((.66, .04, .11), (0, .88, .255), B, MARBLE, 0); p.box((.66, .04, .14), (0, .88, -.24), B, MARBLE, 0); p.box((.90, .09, .016), (0, .945, -.302), B, MARBLE, .003)
    p.sweep([(.0, .012), (-.018, .016), (-.026, .010), (-.030, -.02), (-.045, -.155), (-.075, -.175)], [(-.335, .892, -.175), (.335, .892, -.175), (.335, .892, .205), (-.335, .892, .205)], STEEL, METAL, closed=True, up=Vector((0, 1, 0))); p.box((.60, .006, .32), (0, .717, .015), STEEL, METAL, 0); p.turned([(0, 0), (.036, 0), (.036, .005), (.026, .003), (0, .002)], (0, .720, .015), hexa("6d7478"), METAL, 20)
    p.turned([(0, 0), (.026, 0), (.024, .02), (.014, .03), (.013, .10), (0, .10)], (0, .90, -.225), STEEL, METAL, 16); p.tube([(0, .98, -.225), (0, 1.16, -.225), (0, 1.205, -.205), (0, 1.22, -.165), (0, 1.205, -.115), (0, 1.17, -.095), (0, 1.14, -.093)], .011, STEEL, METAL, 10); p.tube([(.012, .955, -.225), (.055, .985, -.222), (.075, 1.03, -.220)], .006, STEEL, METAL, 8)
def stove(p):
    c = hexa("d3d7d8"); p.box((.88, .80, .57), (0, .48, -.02), c, METAL, .004); p.box((.86, .08, .50), (0, .04, -.04), DARK, PLAIN, 0); p.box((.90, .035, .62), (0, .885, 0), c, METAL, .006); p.box((.80, .008, .50), (0, .905, .0), hexa("1b1d20"), PLAIN, .003)
    for x, z, r in ((-.21, -.12, .062), (.21, -.12, .048), (-.21, .13, .048), (.21, .13, .075)):
        p.turned([(0, 0), (r, 0), (r, .008), (r * .7, .012), (r * .7, .020), (0, .022)], (x, .908, z), DARK, PLAIN, 22)
        for k in range(4): a = math.pi * k / 2 + .785; q = Vector((math.cos(a), 0, math.sin(a))); p.tube([Vector((x, .912, z)) + q * .118, Vector((x, .940, z)) + q * .112, Vector((x, .940, z)) + q * .028], .0055, DARK, PLAIN, 6)
        p.tube([(x + math.cos(math.tau * i / 24) * .118, .914, z + math.sin(math.tau * i / 24) * .118) for i in range(25)], .005, DARK, PLAIN, 6)
    p.box((.89, .11, .02), (0, .80, .275), c, METAL, .004)
    for i in range(6): p.turned([(0, 0), (.024, 0), (.022, .018), (.017, .024), (0, .025)], (-.33 + i * .132, .80, .285), DARK, PLAIN, 18, R(math.pi / 2, "X")); p.box((.004, .018, .003), (-.33 + i * .132, .81, .311), WHITE_, PLAIN, 0)
    p.box((.88, .50, .025), (0, .485, .275), c, METAL, .006); p.box((.64, .28, .006), (0, .455, .289), hexa("131517"), PLAIN, .010); p.tube([(-.36, .685, .286), (-.36, .685, .325), (.36, .685, .325), (.36, .685, .286)], .010, STEEL, METAL, 10); p.box((.88, .12, .022), (0, .155, .275), c, METAL, .005)
def kitchen_upper(p):
    """Hangs with its foot at y = 0: .90 x .70 x .34."""
    p.box((.90, .70, .32), (0, .35, -.01), dark(A, .9), WOOD, .002); p.box((.90, .025, .36), (0, .712, .005), A, WOOD, .006)
    for x in (-.2255, .2255): p.box((.443, .69, .02), (x, .35, .160), A, WOOD, .004); p.field(x, .35, .170, .39, .63, A)
    for s in (-1, 1): p.tube([(s * .045, .06, .175), (s * .045, .06, .203), (s * .045, .18, .203), (s * .045, .18, .175)], .0055, STEEL, METAL, 8)
def fridge(p):
    """.65 x 1.85 x .66, two doors."""
    p.box((.64, 1.78, .58), (0, .94, -.03), dark(A, .88), METAL, .008); p.box((.60, .06, .52), (0, .03, -.02), DARK, PLAIN, 0); [p.box((.56, .006, .004), (0, .018 + i * .011, .243), hexa("4a5055"), PLAIN, 0) for i in range(4)]
    for y, h in ((1.285, 1.08), (.395, .66)): p.box((.645, h, .065), (0, y, .295), A, METAL, .016, None, 4); p.box((.62, h - .03, .012), (0, y, .258), DARK, PLAIN, 0)
    for y0, y1 in ((.84, 1.30), (.42, .66)): p.tube([(-.27, y0, .326), (-.27, y0 + .012, .372), (-.27, y1 - .012, .372), (-.27, y1, .326)], .011, STEEL, METAL, 10)
    p.box((.13, .055, .003), (.12, 1.63, .3285), hexa("1a2024"), PLAIN, .006); p.box((.05, .025, .002), (.12, 1.632, .3305), hexa("7fd6e6"), PLAIN, 0); [p.box((.07 + .02 * i, .09, .002), (.06 + .14 * i, 1.20 + .13 * i, .3285), (hexa("f4e9c0"), hexa("d98a6a"))[i], PLAIN, 0) for i in range(2)]
def washer(p):
    p.box((.60, .84, .56), (0, .435, -.01), WHITE_, PLAIN, .012); p.box((.60, .10, .02), (0, .785, .272), WHITE_, PLAIN, .004); p.box((.16, .07, .006), (-.20, .785, .283), dark(WHITE_, .9), PLAIN, .003); p.turned([(0, 0), (.032, 0), (.030, .022), (0, .024)], (.02, .785, .282), STEEL, METAL, 24, R(math.pi / 2, "X")); p.box((.15, .045, .003), (.18, .785, .284), DARK, PLAIN, 0); p.box((.06, .022, .002), (.17, .786, .286), hexa("ff9d50"), PLAIN, 0)
    m = R(math.pi / 2, "X"); p.turned([(.150, 0), (.205, 0), (.212, .012), (.200, .032), (.165, .040), (.150, .024), (.135, .0)], (0, .42, .270), STEEL, METAL, 40, m); p.turned([(0, .030), (.08, .026), (.150, .004), (.150, 0), (0, 0)][::-1], (0, .42, .270), hexa("1c2328"), PLAIN, 36, m); p.box((.022, .075, .022), (-.185, .42, .305), STEEL, METAL, .006); p.box((.12, .06, .004), (.21, .07, .272), dark(WHITE_, .93), PLAIN, .003)
def toilet(p):
    """The wall is at -z, .37 x .80 x .68."""
    c = WHITE_; old = set(p.bm.faces); n = 32; rows = []
    for y, a, b, z in ((0, .115, .20, -.02), (.05, .108, .19, -.02), (.16, .105, .18, .0), (.26, .145, .215, .03), (.34, .176, .250, .05), (.385, .184, .260, .055), (.395, .180, .256, .055)): rows.append([p.bm.verts.new((math.cos(t) * a, y, z + math.sin(t) * b * (1 if math.sin(t) > 0 else .85))) for t in [math.tau * i / n for i in range(n)]])
    for y, a, b in ((.392, .135, .200), (.33, .115, .175), (.24, .06, .09)): rows.append([p.bm.verts.new((math.cos(t) * a, y, .055 + math.sin(t) * b)) for t in [math.tau * i / n for i in range(n)]])
    for a, b in zip(rows, rows[1:]):
        for i in range(n): p.bm.faces.new((a[i], b[i], b[(i + 1) % n], a[(i + 1) % n]))
    p.bm.faces.new(rows[-1]); p._own(set(p.bm.faces) - old, c, CER)
    ring = [(math.cos(math.tau * i / 40) * .160, .405, .055 + math.sin(math.tau * i / 40) * .230) for i in range(41)]; p.tube(ring, .022, c, PLAIN, 8); p.pillow((.37, .035, .50), (0, .60, -.205), c, R(math.pi / 2 - .12, "X"), .75, .5, 0, None, 0, 32, 8, PLAIN)
    p.box((.38, .36, .17), (0, .60, -.255), c, CER, .025, None, 4); p.box((.40, .035, .19), (0, .795, -.253), c, CER, .012, None, 3); p.turned([(0, 0), (.024, 0), (.022, .008), (0, .009)], (0, .812, -.25), STEEL, METAL, 20); p.box((.20, .30, .14), (0, .27, -.245), c, CER, .02)
def basin(p):
    """A washbasin on a foot, .60 wide, the rim at .85."""
    c = WHITE_; p.turned([(0, 0), (.115, 0), (.110, .03), (.075, .12), (.065, .45), (.085, .66), (0, .66)], (0, 0, -.06), c, CER, 28); old = set(p.bm.faces); n = 36; rows = []
    for y, a, b in ((.64, .09, .08), (.70, .20, .16), (.80, .285, .215), (.845, .300, .230), (.853, .294, .225), (.850, .255, .185), (.82, .235, .165), (.755, .17, .115), (.735, .05, .04)): rows.append([p.bm.verts.new((math.copysign(abs(math.cos(t)) ** .8, math.cos(t)) * a, y, math.copysign(abs(math.sin(t)) ** .8, math.sin(t)) * b)) for t in [math.tau * i / n for i in range(n)]])
    for a, b in zip(rows, rows[1:]):
        for i in range(n): p.bm.faces.new((a[i], b[i], b[(i + 1) % n], a[(i + 1) % n]))
    p.bm.faces.new(rows[-1]); p._own(set(p.bm.faces) - old, c, CER); p.box((.56, .10, .09), (0, .835, -.215), c, CER, .02, None, 3); p.turned([(0, 0), (.022, 0), (.022, .004), (0, .003)], (0, .737, 0), STEEL, METAL, 18)
    p.turned([(0, 0), (.024, 0), (.018, .02), (.015, .09), (0, .09)], (0, .885, -.205), STEEL, METAL, 16); p.tube([(0, .955, -.205), (0, .985, -.19), (0, .985, -.12), (0, .960, -.085)], .011, STEEL, METAL, 10); p.tube([(0, .972, -.205), (0, 1.005, -.215), (0, 1.03, -.16)], .007, STEEL, METAL, 8); p.pillow((.09, .030, .06), (.20, .895, -.21), hexa("cfe3c4"), None, .6, .6, 0, None, 0, 18, 8, PLAIN)
def sick_bed(p):
    """A bed on wheels, 2.1 m along x, the head at +x. A is the blanket."""
    c = hexa("dbe3e2")
    for z in (-.42, .42): p.box((1.94, .055, .035), (0, .42, z), c, PLAIN, .010)
    for x in (-.72, .72):
        p.box((.05, .05, .80), (x, .16, 0), c, PLAIN, .010); p.tube([(x - .20, .19, -.25), (x + .20, .41, -.25)], .014, STEEL, METAL, 8); p.tube([(x - .20, .19, .25), (x + .20, .41, .25)], .014, STEEL, METAL, 8)
        for z in (-.38, .38): p.turned([(0, -.016), (.055, -.016), (.062, 0), (.055, .016), (0, .016)], (x, .062, z), DARK, PLAIN, 20, R(math.pi / 2, "X")); p.box((.03, .09, .06), (x, .115, z), STEEL, METAL, .006)
    p.box((1.92, .03, .84), (0, .455, 0), STEEL, METAL, .004); p.pillow((1.40, .13, .86), (-.27, .535, 0), WHITE_, None, .10, .35, .002, dark(WHITE_, .85), 0, 40, 10); p.pillow((.66, .13, .86), (.70, .60, 0), WHITE_, R(.22, "Z"), .16, .35, .002, dark(WHITE_, .85), 0, 34, 10)
    p.pillow((1.12, .10, .92), (-.38, .570, 0), A, None, .12, .30, .012, None, 4, 46, 12); p.pillow((.20, .105, .93), (.17, .575, 0), WHITE_, None, .22, .35, .008, None, 6, 34, 10); p.pillow((.36, .15, .58), (.74, .725, 0), WHITE_, R(.22, "Z"), .42, .6, .012, dark(WHITE_, .85), 2)
    for x, h in ((1.02, .56), (-1.02, .40)):
        p.box((.035, h, .86), (x, .42 + h / 2, 0), c, PLAIN, .016, None, 3); p.box((.045, .10, .30), (x, .42 + h - .10, 0), dark(c, .55), PLAIN, .02)
    for z in (-.455, .455):
        p.tube([(-.10, .47, z), (-.08, .80, z), (-.02, .83, z), (.58, .83, z), (.64, .80, z), (.66, .47, z)], .013, STEEL, METAL, 8)
        for i in range(4): p.tube([(.05 + i * .155, .47, z), (.05 + i * .155, .83, z)], .007, STEEL, METAL, 6)
    p.box((.010, .23, .17), (-1.045, .66, .10), hexa("8a6748"), PLAIN, 0); p.box((.004, .19, .145), (-1.052, .65, .10), hexa("fbfaf4"), PLAIN, 0)

# --- Parts of the room
def pillar(p):
    """A round column with a base and a capital, 3.0 m."""
    p.box((.56, .12, .56), (0, .06, 0), A, 1, .008); p.turned([(0, .12), (.27, .12), (.285, .15), (.27, .19), (.225, .21), (.215, .24), (.235, .27), (.205, .30), (.195, .33), (.19, 1.2), (.172, 2.58), (.195, 2.60), (.195, 2.64), (.176, 2.66), (.18, 2.72), (.23, 2.80), (.27, 2.84), (0, 2.84)], (0, 0, 0), A, 1, 36); p.box((.58, .16, .58), (0, 2.92, 0), A, 1, .012)
def screen(p):
    """Upright slats on a planter: parts a big room without closing it. 1.6 m long, 2 m high."""
    w = 1.6; p.box((w, .46, .36), (0, .25, 0), A, WOOD, .008); p.box((w - .05, .05, .30), (0, .025, 0), dark(A, .4), WOOD, 0)
    for s in (-1, 1): [p.field(x, .26, s * .18, .46, .34, A) if s > 0 else p.box((.46, .34, .010), (x, .26, -.184), dark(A, .92), WOOD, .004) for x in (-.5, 0, .5)]
    p.box((w + .02, .03, .40), (0, .485, 0), A, WOOD, .006); p.box((w - .08, .012, .28), (0, .50, 0), hexa("33271e"), PLAIN, 0)
    for i in range(12): p.box((.030, 1.46, .055), ((i - 5.5) * .135, 1.23, -.10), A, WOOD, .005)
    p.box((w, .055, .08), (0, 1.985, -.10), A, WOOD, .006); rnd = random.Random(8)
    for i in range(26):
        x, z = rnd.uniform(-.70, .70), rnd.uniform(-.02, .10); h = rnd.uniform(.16, .46); lean = Vector((rnd.uniform(-.14, .14), h, rnd.uniform(-.02, .16)))
        root = Vector((x, .50, z)); tip = root + lean; p.tube([root, root + lean * .5 + Vector((0, .02, 0)), tip], .004, hexa("4d6b38"), PLAIN, 4)
        for k in range(7): t = .3 + .1 * k; a = k * 2.4 + i; g = rnd.uniform(.75, 1.15); p.leaf(root + lean * t, .13, (math.cos(a), .35, math.sin(a)), tuple(q * g for q in hexa("5d8246")))
def dome_lamp(p):
    """A hanging lamp: the ceiling is at y = 0, the light at about -.75. The game adds the bulb."""
    p.turned([(0, 0), (.055, 0), (.055, -.018), (.02, -.03), (0, -.03)][::-1], (0, 0, 0), B, METAL, 20); p.tube([(0, -.02, 0), (0, -.60, 0)], .0045, DARK, PLAIN, 6)
    p.turned([(.215, -.82), (.222, -.815), (.216, -.77), (.185, -.70), (.12, -.645), (.05, -.62), (.034, -.60), (.034, -.565), (0, -.56)], (0, 0, 0), A, PLAIN, 36); p.turned([(0, -.628), (.048, -.628), (.117, -.652), (.180, -.706), (.210, -.772), (.215, -.82)], (0, 0, 0), hexa("f4e6c4"), PLAIN, 36)
def wall_lamp(p):
    """On a wall at z = 0, the middle at y = 0."""
    p.turned([(0, 0), (.05, 0), (.05, .014), (.03, .022), (0, .022)], (0, 0, 0), BRASS, METAL, 20, R(math.pi / 2, "X")); p.tube([(0, 0, .015), (0, -.02, .09), (0, .01, .14), (0, .05, .145)], .007, BRASS, METAL, 8)
    p.turned([(0, .045), (.035, .045), (.045, .06), (.075, .19), (.07, .19), (.04, .062), (0, .055)], (0, 0, .145), A, PLAIN, 26)
def wall_shelf(p):
    """A board on two iron brackets with a few things on it, 1.0 m. The wall is at z = 0."""
    p.box((1.0, .030, .22), (0, 0, .11), A, WOOD, .005); rnd = random.Random(2)
    for x in (-.36, .36): p.tube([(x, -.20, .008), (x, -.018, .008), (x, -.018, .19)], .008, DARK, PLAIN, 6); p.tube([(x, -.19, .01), (x, -.10, .06), (x, -.03, .17)], .006, DARK, PLAIN, 6)
    x = -.45
    for i in range(7): t, h = rnd.uniform(.022, .042), rnd.uniform(.17, .23); p.box((t, h, .15), (x + t / 2, .015 + h / 2, .10), (A, B, C, hexa("7c2f3d"), hexa("33506e"), hexa("c9a86a"), hexa("3f5d4c"))[i], PLAIN, .004); x += t + .002
    p.turned([(0, 0), (.045, 0), (.065, .05), (.060, .11), (.030, .15), (.036, .18), (.028, .18), (.022, .15), (0, .15)], (.02, .015, .11), B, 13, 24); p.turned([(0, 0), (.05, 0), (.062, .085), (.055, .085), (.05, .07), (0, .07)], (.30, .015, .11), CREAM, 13, 22)
    for i in range(16): a = i * 2.4; p.leaf((.30, .085, .11), rnd.uniform(.10, .17), (math.cos(a), rnd.uniform(.5, 1.6), math.sin(a) * .7), tuple(q * rnd.uniform(.8, 1.2) for q in hexa("5d8246")))
def extinguisher(p):
    """On a wall at z = 0, its foot at y = 0."""
    c = hexa("c2281f"); p.turned([(0, 0), (.068, 0), (.072, .015), (.072, .36), (.058, .41), (.026, .435), (.022, .47), (0, .47)], (0, 0, .095), c, PLAIN, 26); p.box((.05, .10, .02), (0, .30, .012), STEEL, METAL, .003); p.box((.022, .02, .12), (0, .49, .115), DARK, PLAIN, .004); p.box((.022, .014, .13), (0, .525, .12), DARK, PLAIN, .004, R(-.2, "X"))
    p.tube([(.02, .47, .10), (.085, .46, .11), (.095, .36, .11), (.085, .16, .115)], .010, DARK, PLAIN, 8); p.turned([(0, 0), (.009, 0), (.020, -.08), (0, -.08)][::-1], (.085, .16, .115), DARK, PLAIN, 12); p.box((.10, .13, .004), (0, .21, .166), CREAM, PLAIN, 0)

ITEMS = {"sofa1": lambda p: sofa(p, 1), "sofa2": lambda p: sofa(p, 2), "sofa3": lambda p: sofa(p, 3)}
ITEMS.update({"bed1": lambda p: bed(p, 1.0), "bed2": lambda p: bed(p, 1.5)})
ITEMS.update({f.__name__: f for f in (coffee_table, side_table, drawers, wardrobe, wardrobe_case, wardrobe_clothes, wardrobe_left, wardrobe_right, fridge_case, fridge_top, fridge_low, tv_unit, kitchen_door, kitchen_drawer, kitchen_sink, stove, kitchen_upper, fridge, washer, toilet, basin, sick_bed)})
ITEMS.update({f.__name__: f for f in (chair, cafe_chair, bar_stool, office_chair, bench, cafe_table, table, desk, computer, files, counter, counter_end, till, show_case, gondola, fridge_case, coffee_machine, cake_stand, mannequin, clothes_rail, crate, basket, sack, pillar, screen, dome_lamp, wall_lamp, wall_shelf, extinguisher)})

def store(out):
    """The game builds its city beside the picture, where asking the graphics card for a mesh is slow. So it gets plain numbers."""
    import json
    from array import array
    at, way, tint, where, dg = array("f"), array("f"), bytearray(), {}, bpy.context.evaluated_depsgraph_get()
    for name in ITEMS:
        ob = bpy.data.objects[name].evaluated_get(dg); me = ob.to_mesh(); me.calc_loop_triangles(); cols = me.color_attributes["Color"].data; first = len(tint) // 4
        normals = [Vector(c.vector) for c in me.corner_normals]
        for t in me.loop_triangles:
            for l in (t.loops[0], t.loops[2], t.loops[1]):  # Godot turns the other way round.
                v, n, c = me.vertices[me.loops[l].vertex_index].co, normals[l], cols[l].color
                at.extend((v.x, v.z, -v.y)); way.extend((n.x, n.z, -n.y)); tint.extend(max(0, min(255, round(x * 255))) for x in c)
        where[name] = [first, len(tint) // 4 - first]; ob.to_mesh_clear()
    with open(out, "wb") as f: f.write((json.dumps(where) + "\n").encode()); f.write(at.tobytes()); f.write(way.tobytes()); f.write(tint)

def main(out, blend):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    P.MAT = bpy.data.materials.new("piece"); P.MAT.use_nodes = True
    nt = P.MAT.node_tree; vc = nt.nodes.new("ShaderNodeVertexColor"); vc.layer_name = "Color"; gamma = nt.nodes.new("ShaderNodeGamma"); gamma.inputs[1].default_value = 2.2
    pr = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"); pr.inputs["Roughness"].default_value = .6
    nt.links.new(vc.outputs[0], gamma.inputs[0]); nt.links.new(gamma.outputs[0], pr.inputs["Base Color"]); info = {}
    for i, (name, f) in enumerate(ITEMS.items()):
        p = Item(name); f(p); ob, info[name] = p.finish(False); ob["row"] = i
    store(out)
    for ob in bpy.data.objects: ob.location = (ob["row"] % 8 * 2.4, ob["row"] // 8 * 2.4, 3 if ob.name == "dome_lamp" else 0)
    bpy.ops.wm.save_as_mainfile(filepath=blend, compress=True)
    return info
if __name__ == "__main__" and "--" in sys.argv:
    a = sys.argv[sys.argv.index("--") + 1:]; print(main(a[0], a[1]))
