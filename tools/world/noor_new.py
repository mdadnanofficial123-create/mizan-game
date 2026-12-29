"""Plan for a new Noor Quarter from an empty sheet (T4d). Draws docs/noor_quarter_new.png (the plan) and docs/noor_quarter_compare.png (today beside it).
Nothing in the game reads this yet. python tools/world/noor_new.py"""
import math, random
from PIL import Image, ImageDraw, ImageFont
rnd = random.Random(11)
S, X0, Z0, W, H = 5, -220, -220, 440, 330  # Pixels a metre, corner, size in metres.
# kind: half width of the carriageway, pavement
KIND = {"avenue": (5.5, 2.5), "street": (3.6, 1.6), "lane": (2.4, .6), "track": (2.2, 0), "walk": (1.3, 0)}
# name, kind, fronts (how houses stand), points
ROADS = [
 ("Noor Avenue", "avenue", "shops", [(-222, 0), (-180, 2), (-140, -6), (-100, -20), (-62, -26), (-26, -22), (6, -20), (44, -26), (84, -22), (130, -8), (175, -1), (222, 0)]),
 ("Rose Avenue", "avenue", "row", [(-88, -222), (-87, -190), (-78, -150), (-60, -112), (-38, -78), (-22, -50), (-14, -22), (-20, 10), (-40, 40), (-62, 62), (-84, 80), (-88, 112)]),
 ("College Avenue", "avenue", "flats", [(88, -222), (89, -190), (98, -150), (94, -112), (74, -76), (52, -50), (44, -26), (50, 6), (68, 38), (84, 66), (88, 112)]),
 ("Justice Avenue", "avenue", "flats", [(222, -88), (180, -90), (140, -98), (94, -112)]),
 ("River Road", "street", "loose", [(-192, 1), (-203, 26), (-202, 54), (-180, 72), (-130, 74), (-84, 80), (-40, 82), (10, 76), (50, 78), (88, 80), (140, 74), (180, 79), (222, 88)]),
 ("Wharf Street", "street", "loose", [(178, 79), (199, 58), (203, 26), (194, 0)]),
 ("Old Wall Street", "street", "row", [(-202, -84), (-180, -88), (-140, -96), (-104, -104), (-60, -112)]),
 ("Clinic Street", "street", "row", [(-60, -112), (-24, -118), (14, -112), (50, -118), (94, -112)]),
 ("Lantern Crescent", "street", "flats", [(89, -186), (124, -180), (160, -168), (180, -140), (180, -90)]),
 ("School Street", "street", "row", [(-140, -96), (-126, -66), (-104, -44), (-100, -20), (-112, 14), (-108, 46), (-84, 80)]),
 ("Date Street", "street", "row", [(-38, -78), (-4, -84), (34, -80), (74, -76)]),
 ("Station Street", "street", "flats", [(74, -76), (112, -62), (150, -54), (186, -56), (200, -70), (199, -89)]),
 ("Mill Street", "street", "loose", [(130, -8), (126, 26), (138, 52), (140, 74)]),
 ("Bazaar Street", "lane", "stalls", [(-87, -190), (-62, -180), (-36, -168), (-14, -146), (-24, -118)]),
 ("Fig Street", "lane", "row", [(89, -186), (54, -178), (22, -160), (14, -112)]),
 ("Ink Lane", "lane", "row", [(-14, -146), (22, -160)]),
 ("Mint Lane", "lane", "row", [(-36, -168), (-22, -196), (20, -198), (54, -178)]),
 ("Weavers' Lane", "lane", "row", [(-104, -44), (-72, -58), (-38, -78)]),
 ("Baker's Lane", "lane", "row", [(-20, 10), (4, 16), (28, 12), (50, 6)]),
 ("Garden Lane", "lane", "loose", [(50, 6), (78, 4), (104, 12), (126, 26)]),
 ("Amber Close", "lane", "flats", [(112, -62), (124, -40), (150, -32), (176, -34)]),
 ("Olive Close", "lane", "flats", [(140, -98), (136, -128), (118, -142)]),
 ("Reed Lane", "lane", "loose", [(68, 38), (94, 40), (108, 52)]),
 ("Heron Lane", "lane", "loose", [(4, 16), (8, 46), (10, 76)]),
 ("", "track", "poor", [(-180, 2), (-172, 30), (-150, 48), (-130, 74)]),
 ("", "track", "poor", [(-172, 30), (-188, 38), (-202, 54)]),
 ("", "track", "poor", [(-112, 14), (-136, 22), (-150, 48)]),
 ("", "track", "poor", [(-180, 2), (-176, -28), (-150, -46), (-126, -66)]),
 ("", "track", "poor", [(-176, -28), (-200, -44), (-202, -84)]),
 ("", "track", "poor", [(175, -1), (180, 26), (168, 50), (178, 72)]),
 ("", "track", "poor", [(180, 26), (203, 24)]),
]
# The medina: alleys between a gate at Rose Avenue, one at Old Wall Street and one square.
MEDINA = [[(-84, -168), (-104, -164), (-122, -154), (-142, -150), (-166, -156), (-190, -150)], [(-142, -150), (-146, -128), (-140, -96)], [(-122, -154), (-126, -178), (-116, -200)], [(-126, -178), (-154, -184), (-180, -192)], [(-166, -156), (-168, -176), (-180, -192), (-196, -178), (-190, -150), (-196, -122), (-180, -88)], [(-146, -128), (-168, -126), (-196, -122)], [(-146, -128), (-118, -126), (-100, -132), (-78, -146)], [(-118, -126), (-112, -106)], [(-154, -184), (-150, -202)]]
OPEN = {  # Kept free of houses: outline, colour
 "park": ([(-90, 2), (-60, -12), (-30, -8), (-28, 12), (-46, 34), (-68, 54), (-96, 54), (-98, 24)], "#bfe1ab"),
 "pitch": ([(20, 40), (55, 35), (67, 60), (28, 66)], "#a9d391"),
 "square": ([(-10, -16), (39, -19), (43, 2), (24, 7), (4, 10), (-13, 5)], "#f1e3c4"),
 "medina square": ([(-154, -160), (-134, -162), (-130, -146), (-150, -142)], "#f1e3c4"),
 "police yard": ([(104.5, -95.5), (130, -89.4), (157, -83.8), (155, -67.5), (128, -67.5), (99, -77)], "#cfd4de"),
 "market": ([(-12, -72), (30, -71), (34, -36), (-6, -34)], "#f1e3c4"),
}
BIG = [  # name, middle, size, turned, colour of the pin
 ("Masjid", (17, -4), (18, 14), 0, "#1c8f84"), ("Home", (-15, 34), (13, 12), -56, "#7a2e4d"), ("School", (-128, -38), (28, 18), 52, "#5b5aa8"), ("Clinic", (32, -131), (24, 14), 3, "#d0383f"),
 ("Market hall", (13, -53), (26, 15), 2, "#3a8f45"), ("Library", (32, 24), (18, 14), -8, "#5b5aa8"), ("Sports Hall", (153, -122), (26, 18), 78, "#5b5aa8"), ("Police Station", (142, -78.6), (24, 10), 11, "#2456a6"), ("Cells", (139, -70.6), (16, 4.6), 11, "#2456a6"), ("Police post", (38, -64), (8, 7), -8, "#2456a6"), ("Police post", (-150, 10), (9, 7), -4, "#2456a6"),
 ("Hospital", (118, -204), (34, 14), 0, "#d0383f"), ("City College", (54, -199), (28, 16), 12, "#5b5aa8"), ("Workshops", (185, 48), (17, 14), 8, "#8a6a3a"), ("Boat sheds", (-30, 92.5), (22, 8), 0, "#8a6a3a")]
HOW = {  # widths, depths, distance from the pavement, gaps, share left empty, storeys look
 "shops": ((9, 15), (10, 13), (0, .8), (0, 1.5), .06), "row": ((8, 13), (9, 12), (0, 1.5), (0, 2.5), .10), "stalls": ((5, 8), (7, 9), (0, .5), (0, .8), .05),
 "flats": ((14, 23), (12, 15), (2, 5), (4, 9), .10), "loose": ((9, 13), (8, 11), (1.5, 6), (3, 10), .22), "poor": ((6, 10), (6, 9), (.5, 5), (2, 9), .22), "medina": ((8, 12), (8, 11), (0, .3), (0, .4), .03)}


def curve(p, n=14):
    q = [p[0]] + p + [p[-1]]; o = []
    for i in range(1, len(q) - 2):
        a, b, c, d = q[i - 1:i + 3]
        for k in range(n):
            t = k / n; o.append(tuple(.5 * (2 * b[j] + (c[j] - a[j]) * t + (2 * a[j] - 5 * b[j] + 4 * c[j] - d[j]) * t * t + (3 * b[j] - a[j] - 3 * c[j] + d[j]) * t ** 3) for j in (0, 1)))
    return o + [p[-1]]


pt = lambda p: ((p[0] - X0) * S, (p[1] - Z0) * S)
font = lambda s, b=True: ImageFont.truetype("C:/Windows/Fonts/segoeui%s.ttf" % ("b" if b else ""), int(s))
M = 3  # Pixels a metre of the sheet that knows what is taken.
taken = Image.new("L", (W * M, H * M), 0); td = ImageDraw.Draw(taken)
tp = lambda p: ((p[0] - X0) * M, (p[1] - Z0) * M)


def band(d, line, r, tone, f, s):
    d.line([f(p) for p in line], fill=tone, width=max(1, round(2 * r * s)), joint="curve")
    for p in line[:: max(1, len(line) // 40)] + [line[-1]]:
        c = f(p); d.ellipse([c[0] - r * s, c[1] - r * s, c[0] + r * s, c[1] + r * s], fill=tone)


def box(m, w, h, a):
    return [(m[0] + x * w / 2 * math.cos(a) - y * h / 2 * math.sin(a), m[1] + x * w / 2 * math.sin(a) + y * h / 2 * math.cos(a)) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))]


def free(poly):
    if any(abs(p[0]) > 206 or p[1] < -206 or p[1] > 96 for p in poly): return False
    q = [tp(p) for p in poly]; x0, y0 = int(min(p[0] for p in q)), int(min(p[1] for p in q)); x1, y1 = int(max(p[0] for p in q)) + 2, int(max(p[1] for p in q)) + 2
    m = Image.new("L", (x1 - x0, y1 - y0), 0); ImageDraw.Draw(m).polygon([(p[0] - x0, p[1] - y0) for p in q], fill=255)
    from PIL import ImageChops
    return ImageChops.multiply(m, taken.crop((x0, y0, x1, y1))).getbbox() is None


def along(line, how, half, out):
    ws, ds, back, gaps, empty = HOW[how]
    for side in (1, -1):
        dist, seg = [0], list(zip(line, line[1:]))
        for a, b in seg: dist.append(dist[-1] + math.dist(a, b))
        def at(s):
            i = next((k for k in range(len(seg)) if dist[k + 1] >= s), len(seg) - 1); a, b = seg[i]; t = (s - dist[i]) / max(dist[i + 1] - dist[i], .01)
            return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t), math.atan2(b[1] - a[1], b[0] - a[0])
        s = rnd.uniform(2, 6)
        while s < dist[-1] - 4:
            w, d = rnd.uniform(*ws), rnd.uniform(*ds); done = False
            for shrink in (1, .8, .65):
                ww, dd = w * shrink, d * shrink; (m, a) = at(min(s + ww / 2, dist[-1])); r = half + rnd.uniform(*back) + dd / 2
                a += rnd.uniform(-.05, .05) * (2 if how in ("poor", "loose") else .4); c = (m[0] - math.sin(a) * r * side, m[1] + math.cos(a) * r * side); poly = box(c, ww, dd, a)
                if free(poly):
                    if rnd.random() < empty: out.append(("empty", poly, c, how)); td.polygon([tp(p) for p in poly], fill=255)
                    else:
                        out.append(("raw" if how in ("poor", "loose") and rnd.random() < .22 else "house", poly, c, how)); td.polygon([tp(p) for p in poly], fill=255)
                    s += ww + rnd.uniform(*gaps); done = True; break
            if not done: s += 2.5


roads = [(n, k, h, curve(p)) for n, k, h, p in ROADS] + [("", "walk", "medina", curve(p, 8)) for p in MEDINA]
for n, k, h, l in roads: band(td, l, sum(KIND[k]) + .2, 255, tp, M)
streets_only = taken.copy()  # Roads with their pavements, before anything else.
DRIVE = curve([(127.6, -96), (125, -88), (117, -82), (102, -80), (88, -83)]); band(td, DRIVE, 2.6, 255, tp, M)  # In and out of the police yard.
for o, _ in OPEN.values(): td.polygon([tp(p) for p in o], fill=255)
for n, m, z, a, t in BIG: td.polygon([tp(p) for p in box(m, z[0] + 3, z[1] + 3, math.radians(a))], fill=255)
houses = []
for n, k, h, l in sorted(roads, key=lambda r: list(KIND).index(r[1])): along(l, h, sum(KIND[k]) + .3, houses)
# Houses in the second row of the medina, so that it is dense.
for _ in range(2500):
    c = (rnd.uniform(-204, -92), rnd.uniform(-204, -100)); z = (rnd.uniform(7, 10), rnd.uniform(7, 10)); p = box(c, *z, rnd.uniform(0, 1.5))
    if c[1] < -108 and free(p): houses.append(("house", p, c, "medina")); td.polygon([tp(q) for q in p], fill=255)

# Small houses in the back yards, reached by a gate, and trees between them.
for _ in range(1500):
    c = (rnd.uniform(-200, 200), rnd.uniform(-200, 78)); p = box(c, rnd.uniform(6, 10), rnd.uniform(6, 9), rnd.uniform(0, 1.5))
    if rnd.random() < .16 and free(box(c, 14, 14, 0)): houses.append(("house", p, c, "back")); td.polygon([tp(q) for q in box(c, 13, 13, 0)], fill=255)
yard = []
for _ in range(1500):
    c = (rnd.uniform(-204, 204), rnd.uniform(-204, 80))
    if rnd.random() < .3 and free(box(c, 5, 5, 0)): yard.append(c); td.polygon([tp(q) for q in box(c, 5, 5, 0)], fill=255)

im = Image.new("RGB", (W * S * 2, H * S * 2), "#e4dfc8"); d = ImageDraw.Draw(im); S *= 2
d.polygon([pt(p) for p in curve([(-222, 98), (-120, 101), (0, 99), (110, 102), (222, 98)]) + [(222, 112), (-222, 112)]], fill="#9fcfe8")
for area in ([(-208, -30), (-176, -32), (-128, -60), (-150, -90), (-208, -90)], [(-208, 6), (-120, 8), (-116, 50), (-130, 70), (-208, 64)], [(140, 0), (208, 6), (208, 66), (146, 68), (130, 30)]): d.polygon([pt(p) for p in curve(area + area[:1])], fill="#e3d6b6")
d.polygon([pt(p) for p in curve([(-207, -206), (-110, -206), (-108, -165), (-98, -140), (-110, -117), (-140, -108), (-207, -98), (-207, -206)], 6)], fill="#ecd7ae", outline="#a9855a", width=14)
for o, c in OPEN.values(): d.polygon([pt(p) for p in o], fill=c)
for k in list(KIND)[::-1]:
    r, e = KIND[k]
    for n, kk, h, l in roads:
        if kk == k: band(d, l, r + e + .4, "#d9c9a0" if k in ("track", "walk") else "#c9cbc2", pt, S)
for k in list(KIND)[::-1]:
    for n, kk, h, l in roads:
        if kk == k: band(d, l, KIND[k][0], {"avenue": "#fbe3a0", "track": "#d9c08c", "walk": "#f7ecd2"}.get(k, "#dcd9d2"), pt, S)
for s in ((-208, -208), ): d.rounded_rectangle([*pt((-214, -214)), *pt((214, 112))], 60, outline="#2f6f7a", width=14)
tone = {"house": "#c9aa8c", "raw": "#efe6d3"}
built = [h for h in houses if h[0] != "empty"]
def inside(p, o):
    return sum((a[1] > p[1]) != (b[1] > p[1]) and p[0] < (b[0] - a[0]) * (p[1] - a[1]) / (b[1] - a[1]) + a[0] for a, b in zip(o, o[1:] + o[:1])) % 2 == 1
for o in ("square", "market", "medina square"):  # Paving stones.
    o = OPEN[o][0]; x = min(p[0] for p in o)
    while x < max(p[0] for p in o):
        z = min(p[1] for p in o)
        while z < max(p[1] for p in o):
            if all(inside(p, o) for p in box((x, z), 2.2, 2.2, 0)) and all(min(math.dist((x, z), q) for q in l) > sum(KIND[k]) + 1.6 for n, k, h, l in roads if k != "walk"): d.polygon([pt(p) for p in box((x, z), 1.9, 1.9, 0)], fill=rnd.choice(["#ecdcba", "#f1e3c4", "#e6d4b0", "#eedfc2"]))
            z += 2.1
        x += 2.1
PATHS = [curve(p) for p in ([(-93, 32), (-76, 22), (-60, 20), (-44, 8), (-31, 2)], [(-60, -10), (-62, 6), (-60, 20), (-66, 36), (-72, 52)])]
for p in PATHS: band(d, p, 1.0, "#ecdfbd", pt, S)
d.polygon([pt(p) for p in curve([(-54, 24), (-46, 20), (-43, 27), (-50, 33), (-57, 31), (-54, 24)])], fill="#9fcfe8", outline="#d8c79c", width=9)
# Everything stands with its roof, its yard and its shadow (roofs.py).
import roofs as R
look = random.Random(5)
for n, k, h, l in roads:  # Lines on the road, crossings, parked cars.
    if k in ("track", "walk"): continue
    q = [pt(p) for p in l]
    if k != "lane": R.dashes(d, q, S, "#ffffff")
    seg = 0.0; at_next = 14.0
    for i, (a, b) in enumerate(zip(l, l[1:])):
        far = math.dist(a, b); ang = math.atan2(b[1] - a[1], b[0] - a[0])
        while seg + far > at_next:
            t = (at_next - seg) / far; side = look.choice((-1, 1)); o = KIND[k][0] - 1.15; c = (a[0] + (b[0] - a[0]) * t - math.sin(ang) * o * side, a[1] + (b[1] - a[1]) * t + math.cos(ang) * o * side)
            clear = all(kk in ("track", "walk") or ll is l or min(math.dist(c, z) for z in ll) > sum(KIND[kk]) + 3 for _, kk, _, ll in roads)
            if clear and look.random() < .55: R.car(d, pt(c), ang + (math.pi if side < 0 else 0), S, look.choice(("#c94f43", "#e9e6df", "#3f6f8c", "#5b6066", "#d9a441", "#2f7d6b", "#f2f2f0", "#8d2f2f")))
            at_next += look.uniform(6, 22)
        seg += far
for n, k, h, l in roads:
    if k in ("track", "walk") or n.endswith("Close") or n == "Reed Lane": continue
    for line in (l, l[::-1]):
        if k == "avenue" or abs(line[0][0]) > 205: continue
        for i, p in enumerate(line):
            if math.dist(p, line[0]) > 11: R.zebra(d, pt(p), math.atan2(line[i][1] - line[i - 1][1], line[i][0] - line[i - 1][0]), KIND[k][0], S); break
TALL = {"flats": 5.5, "shops": 3.6, "row": 2.8, "medina": 2.4, "stalls": 1.6}
sheet = R.shades(im.size, [([pt(q) for q in p], TALL.get(h, 1.8) * S * (.5 if t == "raw" else 1)) for t, p, c, h in built] + [([pt(q) for q in box(m, *z, math.radians(a))], 3.6 * S) for n, m, z, a, t in BIG])
R.cast(im, sheet)
d.line([pt(p) for p in OPEN["police yard"][0] + OPEN["police yard"][0][:1]], fill="#7d8597", width=9, joint="curve")  # The wall, and its two gates.
band(d, DRIVE, 1.9, "#dcd9d2", pt, S)
for x, z in ((107, -92.5), (111, -91.4), (115, -90.3), (119, -89.2), (113, -75), (117, -73.8), (121, -72.6)):  # Patrol cars in the yard.
    R.car(d, pt((x, z)), .26 + math.pi / 2, S, "#2456a6")
for t, p, c, h in houses:
    what = t if t in ("empty", "raw") else R.pick("medina", "", 10, 10, look) if h == "medina" else "flat" if h in ("flats", "shops") else "shed" if h == "poor" and look.random() < .35 else "gable" if h == "loose" and look.random() < .45 else "flat"
    R.roof(d, [pt(q) for q in p], S, what, look, h == "flats")
    if t == "house" and h in ("shops", "stalls") or t == "house" and h == "row" and look.random() < .2:  # Awnings towards the street.
        e = min(((p[k], p[(k + 1) % 4]) for k in range(4)), key=lambda e: min(math.dist(((e[0][0] + e[1][0]) / 2, (e[0][1] + e[1][1]) / 2), z) for _, kk, _, ll in roads if kk != "track" for z in ll)); a, b = pt(e[0]), pt(e[1]); mid = pt(c); far = math.dist(((a[0] + b[0]) / 2, (a[1] + b[1]) / 2), mid)
        v = [((a[k] + b[k]) / 2 - mid[k]) / far * 1.1 * S for k in (0, 1)]; col = look.choice(("#c94f43", "#2f7d6b", "#d9a441", "#3f6f8c")); n = 8
        for k in range(n): g0, g1 = [tuple(a[w] + (b[w] - a[w]) * x / n for w in (0, 1)) for x in (k, k + 1)]; d.polygon([g0, g1, (g1[0] + v[0], g1[1] + v[1]), (g0[0] + v[0], g0[1] + v[1])], fill=col if k % 2 else "#f6f1e4")
for n, m, z, a, t in BIG:
    q = [pt(o) for o in box(m, *z, math.radians(a))]
    if n == "Masjid": R.masjid(d, q, S, *z)
    elif n in ("Sports Hall", "Workshops", "Boat sheds", "Market hall"): R.shed(d, q, S, {"Sports Hall": "#7f9ab0", "Market hall": "#b4684e"}.get(n, "#a89a86"), *z)
    elif n == "Home": R.gable(d, q, S, "#8d3f52", *z)
    else:
        R.flat(d, q, S, {"School": "#d9b98a", "Hospital": "#e8e6e0", "Clinic": "#e8e6e0"}.get(n, "#cfc4b2"), look, *z)
        if n == "School": d.polygon(R.part(q, -.45, -.3, .6, .75), fill="#c98f66"); d.line(R.part(q, -.35, -.2, .5, .65) + R.part(q, -.35, -.2, .5, .65)[:1], fill="#ffffff", width=4)
        if n in ("Hospital", "Clinic"):
            c = R.at(q, .35, 0); u = 1.0 * S; d.rectangle([c[0] - 3 * u, c[1] - u, c[0] + 3 * u, c[1] + u], fill="#d0383f"); d.rectangle([c[0] - u, c[1] - 3 * u, c[0] + u, c[1] + 3 * u], fill="#d0383f")
# The pitch, trees, stalls on the market square.
d.polygon([pt(p) for p in box((43, 50), 32, 20, -.12)], outline="#ffffff", width=6)
for _ in range(900):
    o = rnd.choice([OPEN["park"][0]] * 3 + [[(-206, 84), (206, 84), (206, 96), (-206, 96)]]); x, z = rnd.uniform(min(p[0] for p in o), max(p[0] for p in o)), rnd.uniform(min(p[1] for p in o), max(p[1] for p in o)); g = im.getpixel(tuple(int(v) for v in pt((x, z))))
    if g in ((191, 225, 171), (228, 223, 200)) and rnd.random() < .22 and math.dist((x, z), (-50, 27)) > 9: a = pt((x, z)); r = rnd.uniform(1.6, 2.6) * S; R.tree(d, a, r, look)
for c in yard: a = pt(c); r = rnd.uniform(1.4, 2.4) * S; R.tree(d, a, r, look)
for x in range(-6, 32, 6):
    for z in (-66, -40): c = pt((x + 1, z)); d.rectangle([c[0] - 18, c[1] - 14, c[0] + 18, c[1] + 14], fill=rnd.choice(["#c98a2e", "#b5552e", "#2f7d6b", "#3f6f8c"]))
# Shops: many by the market, elsewhere one here and there, never nearer to the next than `gap`.
shops = []
for near, gap in ((True, 13), (False, 44)):
    for t, p, c, h in sorted(built, key=lambda h: hash((round(h[2][0]), round(h[2][1]))) % 997):
        core = math.dist(c, (8, -46)) < 62 or h == "stalls"
        if t == "house" and core == near and h not in ("medina", "back") and all(math.dist(c, o) > gap for o in shops): shops.append(c)
        if t == "house" and not near and h == "medina" and all(math.dist(c, o) > 34 for o in shops): shops.append(c)
for c in shops: a = pt(c); d.ellipse([a[0] - 13, a[1] - 13, a[0] + 13, a[1] + 13], fill="#e2761f", outline="#ffffff", width=4)
PLAIN = im.crop((*map(int, pt((-211, -211))), *map(int, pt((211, 97))))).copy()  # Without names, for the map of the island.
def text(s, at, size, tone="#2b2b33", edge=9): d.text(pt(at), s, font=font(size), fill=tone, anchor="mm", stroke_width=edge, stroke_fill="#ffffff")
for n, k, h, l in roads:
    if not n: continue
    i = len(l) // 2 if n not in ("Noor Avenue", "Rose Avenue", "College Avenue") else {"N": len(l) // 5, "R": len(l) // 5, "C": len(l) // 5}[n[0]]
    a, b = l[max(0, i - 6)], l[min(len(l) - 1, i + 6)]; ang = -math.degrees(math.atan2(b[1] - a[1], b[0] - a[0])); ang = ang + 180 if ang < -90 else ang - 180 if ang > 90 else ang
    f = font(44 if k == "avenue" else 34, False); w = f.getlength(n); g = Image.new("RGBA", (int(w) + 30, 70), (0, 0, 0, 0)); ImageDraw.Draw(g).text((15, 35), n, font=f, fill="#6b5a3a", anchor="lm", stroke_width=5, stroke_fill="#ffffff"); g = g.rotate(ang, expand=True, resample=Image.BICUBIC); c = pt(l[i]); im.paste(g, (int(c[0] - g.width / 2), int(c[1] - g.height / 2)), g)
for n, m, z, a, t in BIG: text(n, (m[0], m[1] + (z[1] / 2 + 2.6 if n in ("Library", "Cells") else -z[1] / 2 - 2.6)), 44)
for n, at in (("Park", (-66, 24)), ("Football pitch", (43, 50)), ("Noor Square", (17, 5)), ("OLD MEDINA", (-150, -172)), ("Unfinished edge", (-172, 58)), ("Bazaar", (-66, -190)), ("To Crescent Heights", (-88, -211)), ("To Crescent Heights", (88, -211)), ("To Station Quarter", (184, -7)), ("South bank", (-88, 103)), ("South bank", (88, 103)), ("To Station Quarter", (184, 88))): text(n, at, 50 if n.isupper() else 40, "#7a2e4d" if n.isupper() else "#3b5340")
big = im.resize((W * S // 2, H * S // 2), Image.LANCZOS)
S //= 2
leg = Image.new("RGB", (big.width + 60, big.height + 190), "#ffffff"); leg.paste(big, (30, 100)); g = ImageDraw.Draw(leg)
g.text((30, 24), "Noor Quarter, new layout (proposal)", font=font(48), fill="#2b2b33")
x = 34
for c, s in (("#fbe3a0", "Avenue"), ("#dcd9d2", "Street, lane"), ("#d9c08c", "Earth track"), ("#d3bba6", "House"), ("#b9bfc8", "Block of flats"), ("#d2a874", "Medina house"), ("#c4c0b8", "Half built"), ("#e2761f", "Small shop")):
    g.rectangle([x, big.height + 124, x + 34, big.height + 154], fill=c, outline="#8a8a80", width=2); g.text((x + 44, big.height + 139), s, font=font(26, False), fill="#2b2b33", anchor="lm"); x += 64 + int(font(26, False).getlength(s)) + 26
leg.save("docs/noor_quarter_new.png")
old = Image.open("docs/noor_quarter_plan.png").convert("RGB").crop((40, 90, 1184, 948)); new = big.resize((1144, 858), Image.LANCZOS)
two = Image.new("RGB", (2408, 980), "#ffffff"); two.paste(old, (40, 90)); two.paste(new, (1224, 90)); g = ImageDraw.Draw(two); g.text((40, 26), "Today", font=font(40), fill="#2b2b33"); g.text((1224, 26), "Proposal: laid out anew", font=font(40), fill="#2b2b33"); two.save("docs/noor_quarter_compare.png")
def on_road(p):
    from PIL import ImageChops
    m = Image.new("L", streets_only.size, 0); ImageDraw.Draw(m).polygon([tp(q) for q in p], fill=255)
    return round(sum(ImageChops.multiply(m, streets_only).histogram()[128:]) / M / M, 1)
bad = [(n, m, on_road(box(m, *z, math.radians(a)))) for n, m, z, a, t in BIG] + [(n, "", on_road(o)) for n, (o, c) in OPEN.items() if n in ("police yard", "pitch")]  # Squares and the park lie under their roads. + [(h, c, on_road(p)) for t, p, c, h in built]
print("on a road or pavement, square metres:", [b for b in bad if b[2] > 0] or "nothing")
L = {k: round(sum(sum(math.dist(a, b) for a, b in zip(l, l[1:])) for n, kk, h, l in roads if kk == k)) for k in KIND}
print("houses", len(built), "of them half built", sum(h[0] == "raw" for h in built), "empty plots", len(houses) - len(built), "shops", len(shops), "metres of road", L)
