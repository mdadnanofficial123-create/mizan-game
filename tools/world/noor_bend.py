"""Plan for a new Noor Quarter: the same streets and blocks, bent. Draws docs/noor_quarter_plan.png, today beside the proposal.
Nothing in the game reads this yet. python tools/world/noor_bend.py tools/world/data/noor_shapes.txt [how much, 0.6] (the shapes were written from world.map_shapes)"""
import math, re, sys
from PIL import Image, ImageDraw, ImageFont
COL = [-208, -148, -88, -39.5, 0, 39.5, 88, 148, 208]
ROW = [-208, -148, -88, -39.5, 0, 39.5, 88]
SHUT = {((1 + 2, 3 + 2), (1 + 2, 4 + 2))}
NONE = {((-1,-1),(-2,-1)),((-1,-1),(0,-1)),((-1,-1),(-1,-2)),((-1,-1),(-1,0)),((1,-1),(0,-1)),((1,-1),(2,-1)),((1,-1),(1,-2)),((1,-1),(1,0)),((1,3),(1,4))}
S, PAD = 2.6, 40
MUCH = float(sys.argv[2]) if len(sys.argv) > 2 else 0.6


def bend(x, z):
    """Where a point of today goes. Nothing moves at the ring line, at the bridges and along the river."""
    e = lambda a, w: max(0.0, min(1.0, a / w))
    s = lambda t: t * t * (3 - 2 * t)
    k = s(e(208 - abs(x), 75)) * s(e(z + 208, 75)) * s(e(88 - z, 62))
    dx = 17 * math.sin(z / 62 + 0.5) + 6 * math.sin(x / 95 + z / 48)
    dz = 15 * math.sin(x / 66 - 0.3) + 6 * math.cos(z / 80 + x / 50)
    return x + dx * k * MUCH, z + dz * k * MUCH


def moved(cell, on):
    """A whole block shifts and turns, and stays as it is in itself."""
    if not on:
        return lambda x, z: (x, z), 0.0
    x0, x1, z0, z1 = cell
    m = ((x0 + x1) / 2, (z0 + z1) / 2)
    ring = [(x0, z0), (x1, z0), (x1, z1), (x0, z1)]
    to = [bend(*p) for p in ring]
    c = (sum(p[0] for p in to) / 4, sum(p[1] for p in to) / 4)
    a = sum(math.atan2((p[0] - m[0]) * (q[1] - c[1]) - (p[1] - m[1]) * (q[0] - c[0]), (p[0] - m[0]) * (q[0] - c[0]) + (p[1] - m[1]) * (q[1] - c[1])) for p, q in zip(ring, to)) / 4
    return lambda x, z: (c[0] + (x - m[0]) * math.cos(a) - (z - m[1]) * math.sin(a), c[1] + (x - m[0]) * math.sin(a) + (z - m[1]) * math.cos(a)), a


def main():
    houses, seen = [], set()
    for l in open(sys.argv[1], encoding="utf-8"):
        n = [float(v) for v in re.findall(r"-?\d+\.?\d*", l)]
        x, z, w, d = n[:4]
        if "true" in l or not (5 < w < 45 and 5 < d < 45) or abs(x) > 206 or not -206 < z < 86 or (x, z) in seen:
            continue
        if min(abs(x - c) for c in COL) < 4.5 or min(abs(z - r) for r in ROW) < 4.5 or (w > 34 and d > 30):  # Road surfaces, lawns.
            continue
        seen.add((x, z))
        houses.append((x, z, w, d))
    font = lambda s, b=True: ImageFont.truetype("C:/Windows/Fonts/segoeui%s.ttf" % ("b" if b else ""), int(s))
    W, H = int(440 * S), int(330 * S)
    out = Image.new("RGB", (2 * W + 3 * PAD, H + 150), "#ffffff")
    turn = 0.0
    tight = [{}, {}]
    for side, on in enumerate((False, True)):
        im = Image.new("RGB", (W * 2, H * 2), "#eef0e4")
        d = ImageDraw.Draw(im)
        pt = lambda p: ((p[0] + 220) * S * 2, (p[1] + 220) * S * 2)
        d.rectangle([0, pt((0, 100))[1], W * 2, H * 2], fill="#9fcfe8")
        edges = []
        for i in range(9):
            for j in range(7):
                for a, b in (((i, j), (i + 1, j)), ((i, j), (i, j + 1))):
                    p, q = (a[0] - 2, a[1] - 2), (b[0] - 2, b[1] - 2)
                    if b[0] < 9 and b[1] < 7 and (p, q) not in NONE and (q, p) not in NONE:
                        line = [(COL[a[0]] + (COL[b[0]] - COL[a[0]]) * t / 14, ROW[a[1]] + (ROW[b[1]] - ROW[a[1]]) * t / 14) for t in range(15)]
                        edges.append([bend(*p) if on else p for p in line])
        for w, tone in ((13.5, "#d9dbd3"), (10.5, "#ffffff")):
            for e in edges:
                d.line([pt(p) for p in e], fill=tone, width=int(w * S * 2), joint="curve")
                for p in (e[0], e[-1]):
                    c, r = pt(p), w * S
                    d.ellipse([c[0] - r, c[1] - r, c[0] + r, c[1] + r], fill=tone)
        cells = [(COL[i], COL[i + 1], ROW[j], ROW[j + 1]) for i in range(8) for j in range(6)]
        park = moved((-39.5, 0, 39.5, 88), on)[0]
        d.polygon([pt(park(*p)) for p in ((-33, 46), (-6, 46), (-6, 82), (-33, 82))], fill="#bfe1ab")
        road = [p for e in edges for p in e]
        for x, z, w, dd in houses:
            cell = next((c for c in cells if c[0] <= x <= c[1] and c[2] <= z <= c[3]), None)
            if not cell:
                continue
            f, a = moved(cell, on)
            if on and x < 0 and z < -88:  # Medina and bazaar have lanes of their own: there each house follows by itself.
                f, a = moved((x - 8, x + 8, z - 8, z + 8), on)
            turn = max(turn, abs(math.degrees(a)))
            box = [f(x + sx * w / 2, z + sz * dd / 2) for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
            near = min(math.hypot(box[k][0] + (box[(k + 1) % 4][0] - box[k][0]) * s / 8 - r[0], box[k][1] + (box[(k + 1) % 4][1] - box[k][1]) * s / 8 - r[1]) for k in range(4) for s in range(9) for r in road)
            for limit in (3.5, 5.0):
                tight[side][limit] = tight[side].get(limit, 0) + int(near < limit)
            d.polygon([(p[0] + 7, p[1] + 9) for p in map(pt, box)], fill="#cfd0c8")
            d.polygon([pt(p) for p in box], fill="#d9c7ae", outline="#b9a488")
        spots = [(-18, -14.5, "Home", "#7a2e4d"), (19, -17, "Masjid", "#1c8f84"), (-63.7, -26, "School", "#5b5aa8"), (19.7, -66, "Clinic", "#d0383f"), (63.7, 17, "Market", "#3a8f45"), (20, 66, "Library", "#5b5aa8"), (13, 12, "Shop", "#3a8f45")]
        new = [(-70, -58, 0), (-118, -58, 0), (-118, 18, 0), (-62, 12, 0), (-30, -58, 0), (66, -110, 0), (118, -58, 0), (118, 20, 0), (28, 26, 0), (178, -20, 0), (118, 66, 0)]
        for x, z, *_ in new if on else []:
            c = next(c for c in cells if c[0] <= x <= c[1] and c[2] <= z <= c[3])
            q = pt(moved(c, on)[0](x, z))
            d.ellipse([q[0] - 21, q[1] - 21, q[0] + 21, q[1] + 21], fill="#e2761f", outline="#ffffff", width=5)
        for x, z, name, tone in spots:
            c = next(c for c in cells if c[0] <= x <= c[1] and c[2] <= z <= c[3])
            q = pt(moved(c, on)[0](x, z))
            d.ellipse([q[0] - 24, q[1] - 24, q[0] + 24, q[1] + 24], fill=tone, outline="#ffffff", width=5)
            d.text((q[0], q[1] - 46), name, font=font(34), fill="#2b2b33", anchor="mm", stroke_width=6, stroke_fill="#ffffff")
        out.paste(im.resize((W, H), Image.LANCZOS), (PAD + side * (W + PAD), 90))
        ImageDraw.Draw(out).text((PAD + side * (W + PAD), 26), ("Today: straight grid", "Proposal: the same quarter, bent")[side], font=font(40), fill="#2b2b33")
    ImageDraw.Draw(out).text((PAD + W + PAD, H + 100), "Orange: ordinary houses that would get a small shop. Same houses, streets, crossings and names.", font=font(24, False), fill="#4a4a55")
    out.save("docs/noor_quarter_plan.png")
    print("houses", len(houses), "largest turn %.1f degrees; walls in the road (3.5 m) or on the pavement (5 m), today and then:" % turn, tight)


main()
