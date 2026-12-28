"""What one holds before the eyes: the phone and an open book. Each of parts, each part of one real material. Own work.

blender -b --factory-startup -P tools/blender/reading.py -- <reading.glb> <reading.json> <file.blend>

As goods.py, whose helpers it uses. They lie on their back at the origin, the top away from the reader (-Z), what one reads looks up.
The phone: 74 x 154 x 8 mm. The book: two halves of 128 x 190 mm that meet at the spine, and one leaf of its own ("leaf") that turns
about the spine. scripts/world/held.gd puts them into the hands."""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import goods, things
from goods import good, P, CREAM, tone, rx, ry, rz
from things import WHITE, OWN, BLACK, BRASS, STEEL, BARE, hexa
FIRST = len(goods.ALL)
INK = hexa("4a463e")

@good("23262b", "d9d6cc", "4a6a8c")
def phone_open():
    with P("back", "steel", .0012) as p: p.box((.0740, .0066, .1540), (0, .0034, 0), WHITE, OWN, .0032, None, 4)
    with P("front", "glass", .0010) as p: p.box((.0722, .0014, .1522), (0, .0070, 0), BLACK, 0, .0006, None, 2)
    with P("screen", "plastic", .0002) as p: p.box((.0684, .0003, .1470), (0, .0078, 0), WHITE, 0, 0)
    with P("camera", "plastic") as p:
        p.box((.0300, .0018, .0330), (-.0185, -.0004, -.0565), BLACK, 0, .0007, None, 2)
        for x, z in ((-.0255, -.0635), (-.0255, -.0500), (-.0120, -.0565)): p.box((.0100, .0010, .0100), (x, -.0016, z), STEEL, BARE, .0004)
    with P("keys", "steel") as p: p.box((.0010, .0022, .0110), (.0373, .0034, -.0250), STEEL, BARE, 0); p.box((.0010, .0022, .0240), (-.0373, .0034, -.0280), STEEL, BARE, 0)

def page(side, x):
    """How high the open pages lie at this distance from the spine: they rise out of the fold and fall to the edge."""
    k = max(0, min(1, x / .126)); return .0035 + .0125 * math.sin(min(1, k * 3.2) * math.pi / 2) * (1 - .55 * k * k)

def sheet(p, side, low, high, c, z0=.0935, x0=.001, x1=.126, n=14):
    """A curved block of paper from `low` to `high`, both told by the distance from the spine."""
    rows = []
    for i in range(n + 1):
        x = x0 + (x1 - x0) * i / n
        rows.append([p.bm.verts.new((side * x, f, z)) for f, z in ((low(x), -z0), (high(x), -z0), (high(x), z0), (low(x), z0))])
    old = set(p.bm.faces)
    for a, b in zip(rows, rows[1:]):
        for j in range(4): p.bm.faces.new((a[j], a[(j + 1) % 4], b[(j + 1) % 4], b[j]) if side > 0 else (b[j], b[(j + 1) % 4], a[(j + 1) % 4], a[j]))
    for r in (rows[0], rows[-1]): p.bm.faces.new(r)
    p._own(set(p.bm.faces) - old, c, 0)

def lines(p, side, up=.0004):
    """Print: lines of words of uneven length. No letters that anybody could read."""
    for i in range(17):
        z = -.074 + i * .0092
        if i in (6, 12): continue
        a, b = .016 + (.006 if i in (7, 13) else 0), .112 - (.03 if i in (5, 11, 16) else 0); x = a
        while x < b - .004:
            w = min(goods.rnd.uniform(.006, .019), b - x); sheet(p, side, lambda q: page(side, q), lambda q: page(side, q) + up, INK, .0011, x, x + w, 2)
            shift(p, z); x += w + .0030

def shift(p, z):
    """The last piece that was laid goes to its line."""
    p.bm.verts.ensure_lookup_table()
    for v in p.bm.verts[-12:]: v.co.z += z

@good("2f4a6e", "7a2f3a", "2f5f4a")
def book_open():
    with P("cover", "card") as p:
        for s in (-1, 1): p.box((.134, .0030, .200), (s * .0705, .0016, 0), WHITE, OWN, .001, None, 1)
        p.box((.012, .0026, .200), (0, .0013, 0), WHITE, OWN, .0008, None, 1)
    with P("pages", "card", None, .35, .8) as p:
        for s in (-1, 1): sheet(p, s, lambda x: .0031, lambda x, s=s: page(s, x), CREAM)
        for s in (-1, 1):
            for i in range(4): sheet(p, s, lambda x, i=i: .0040 + i * .0022, lambda x, i=i: .0043 + i * .0022, tone(CREAM, .75, .82), .0938, .118, .1263, 1)
    with P("print", "card", .0001) as p:
        for s in (-1, 1): lines(p, s)
    with P("leaf", "card", .0002, .35, .8) as p: sheet(p, 1, lambda x: page(1, x) + .0006, lambda x: page(1, x) + .0009, CREAM, .0930, .001, .125, 16)

if __name__ == "__main__" and "--" in sys.argv: things.run(goods.ALL[FIRST:])
