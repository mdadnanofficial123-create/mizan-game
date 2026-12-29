"""The land under the map of the game, in a modern look: flat clear colours, soft canopies, no drawn shadows (user, 29 December 2026, version A).
Used by draw_map.py for_game(); python tools/world/modern_map.py writes .run/modern_land.png to look at."""
import math, os, random, sys
import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter
from shape import coast, height, load, noise, smooth

L, S = load("layout.json"), load("streets.json")
C = lambda h: tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))
SEA, SHALLOW, SHORE, LAND = "9fcfe8", "b7dcee", "79b4d3", "eef0e4"
ZONE = {"forest": "c3e0b2", "desert": "f6e7c1", "farmland": "e2ebc4", "gardens": "cde6ba", "great_park": "bfe1ab", "olives": "dae5c0", "dunes_beach": "f9edcc", "marsh": "cbe2d5"}
TOWN = {"downtown": "e4e7ee", "neon": "f1e6ee", "old": "f3eadb", "industry": "e3e4e7", "port": "e0e4e9", "resort": "f6efdf", "airport": "e4e8e4", "village": "f1ece0", "town": "f1ece0"}
FIELDS = ("dfeabf", "ebefc9", "d6e5b4", "f0ecc6", "e3ecc8")


def paint(view, scale):
    """The part `view` (x0, z0, x1, z1) with `scale` dots for a metre, drawn twice as large and made smaller."""
    rng = random.Random(5)
    k = scale * 2
    W, H = int((view[2] - view[0]) * k), int((view[3] - view[1]) * k)
    pt = lambda p: ((p[0] - view[0]) * k, (p[1] - view[1]) * k)
    pts = lambda l: [pt(p) for p in l]

    def mask(polys, round_=0.0):
        """`round_`: corners as round as that many metres."""
        m = Image.new("L", (W, H), 0)
        for p in polys:
            ImageDraw.Draw(m).polygon(pts(p), fill=255)
        if round_:
            q = max(1, int(round_ * k / 6))
            m = m.resize((max(1, W // q), max(1, H // q)), Image.BILINEAR).filter(ImageFilter.GaussianBlur(round_ * k / q))
            m = m.resize((W, H), Image.BICUBIC).point(lambda v: max(0, min(255, (v - 128) * 12 + 128)))
        return m

    shores = [coast(L)] + [smooth(i["outline"], True) for i in L["islands"]]
    land = mask(shores)
    small = land.resize((max(1, W // 8), max(1, H // 8)), Image.BILINEAR)
    sea = Image.new("RGB", (W, H), C(SEA))
    for metres, tone in ((90, "abd6eb"), (34, SHALLOW)):
        sea.paste(C(tone), (0, 0), small.filter(ImageFilter.GaussianBlur(metres * k / 8)).resize((W, H), Image.BICUBIC).point(lambda v: max(0, min(255, (v - 30) * 10))))
    im = Image.new("RGB", (W, H), C(LAND))
    zones = {z["id"]: smooth(z["outline"], True) for z in L["zones"]}
    for id_, o in zones.items():
        im.paste(C(ZONE[id_]), (0, 0), mask([o], 8.0))
    # Fields: a quiet patchwork.
    a = np.array(im).astype(np.float32)
    inside = np.array(mask([zones["farmland"]], 8.0)) > 128
    zz, xx = np.mgrid[0:H:2, 0:W:2].astype(np.float32)
    xs, zs = xx / k + view[0], zz / k + view[1]
    wx, wz = xs * 0.94 + zs * 0.34 + 26 * noise(xs, zs, 260, 21), zs * 0.94 - xs * 0.34 + 26 * noise(xs, zs, 240, 22)
    row = np.floor(wz / 74)
    ident = (np.floor((wx + row * 41) / 118) * 7 + row * 13).astype(np.int64)
    patch = np.array([C(c) for c in FIELDS], np.float32)[ident % len(FIELDS)]
    patch[(np.abs((wz / 74) % 1 - 0.5) > 0.475) | (np.abs(((wx + row * 41) / 118) % 1 - 0.5) > 0.485)] = C("f7f8ec")
    patch = np.repeat(np.repeat(patch, 2, 0), 2, 1)[:H, :W]
    a[inside] = patch[inside]
    # Hills and dunes: a breath of light from the north-west, and fine lines of height.
    gx, gz = np.arange(view[0], view[2] + 6, 6.0), np.arange(view[1], view[3] + 6, 6.0)
    h = height(L, gx[None, :], gz[:, None])
    dune = np.array(mask([zones["desert"]], 20.0).resize((len(gx), len(gz)))) / 255.0
    ridge = noise(gx[None, :] + gz[:, None] * 0.5 + 60 * noise(gx[None, :], gz[:, None], 300, 31), gz[:, None] * 0.35 - gx[None, :] * 0.2, 62, 33)
    dz, dx = np.gradient(h + dune * (1 - np.abs(ridge)) * 5, 6.0)
    grow = lambda v: np.array(Image.fromarray(v.astype(np.float32)).resize((W, H), Image.BICUBIC))
    a *= grow(np.clip(1.0 + (dx + dz) * 0.13, 0.86, 1.05))[..., None]
    tall = grow(h)
    rock = np.clip((tall - 180) / 120, 0, 0.75)[..., None]
    a = a * (1 - rock) + np.array(C("e6e4dd")) * rock
    lines = np.floor(tall / 40)
    a[(lines != np.roll(lines, 1, 0)) | (lines != np.roll(lines, 1, 1))] *= 0.955
    im = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))
    town = mask([x["outline"] for x in L["districts"]], 16.0)
    for x in L["districts"]:
        im.paste(C(TOWN.get(x["kind"], "ebebe8")), (0, 0), mask([x["outline"]], 16.0))
    d = ImageDraw.Draw(im)
    for s in shores:  # Beach, and quays of stone along the city.
        d.line(pts(list(s) + [s[0]]), fill=C("f9edcc"), width=int(22 * k), joint="curve")
        for p, q in zip(s, np.roll(s, -1, 0)):
            if -1060 < p[1] < 1120 and p[0] > 1000:
                d.line(pts([p, q]), fill=C("d9dee4"), width=int(18 * k))

    # Trees: round crowns that grow together, two greens, no shadow. In the forest they are one canopy.
    keep_out = np.array(town.resize((W // 4 + 1, H // 4 + 1)))

    def trees(o, every, r0, r1, tones, keep=lambda x, z: True, towns=True):
        where = np.array(mask([o]).resize((W // 4 + 1, H // 4 + 1)))
        spots = []
        for z in np.arange(max(o[:, 1].min(), view[1] - 20), min(o[:, 1].max(), view[3] + 20), every):
            for x in np.arange(max(o[:, 0].min(), view[0] - 20), min(o[:, 0].max(), view[2] + 20), every):
                x_, z_ = x + rng.uniform(-0.45, 0.45) * every, z + rng.uniform(-0.45, 0.45) * every
                i, j = int((z_ - view[1]) * k / 4), int((x_ - view[0]) * k / 4)
                if 0 <= i < where.shape[0] and 0 <= j < where.shape[1] and where[i, j] and (towns or not keep_out[i, j]) and keep(x_, z_):
                    spots.append((x_, z_, rng.uniform(r0, r1)))
        for ring, tone in enumerate(tones):  # All dark crowns first, then a lighter one inside each: neighbours melt together.
            for x, z, r in spots:
                p, q = pt((x - ring * r * 0.16, z - ring * r * 0.2)), r * k * (1.0 - ring * 0.32)
                d.ellipse((p[0] - q, p[1] - q, p[0] + q, p[1] + q), fill=C(tone))
    all_zones = np.array(mask(list(zones.values())).resize((W // 4 + 1, H // 4 + 1)))
    in_zone = lambda x, z: all_zones[int((z - view[1]) * k / 4), int((x - view[0]) * k / 4)]
    trees(zones["forest"], 22, 11, 16, ("a4cf90", "b1d89e"), lambda x, z: float(height(L, x, z)) < 235 and noise(x, z, 190, 51) > -0.55)
    trees(zones["olives"], 26, 4.5, 6, ("bfd3a0", "cbdcae"))
    trees(zones["great_park"], 25, 7, 11, ("9ccb87", "abd597"), lambda x, z: noise(x, z, 90, 52) > -0.05)
    trees(zones["gardens"], 18, 4.5, 7, ("a9d194", "b7daa4"), lambda x, z: noise(x, z, 60, 53) > 0.05)
    trees(np.array(L["coast"], float), 50, 5, 9, ("c2dab0", "cee2be"), lambda x, z: noise(x, z, 130, 54) > 0.2 and float(height(L, x, z)) < 235 and not in_zone(x, z), False)
    for x in L["districts"]:
        if x["id"] == "rose":
            trees(np.array(x["outline"], float), 26, 4.5, 7, ("b4d8a2", "c1dfb1"), lambda x_, z_: noise(x_, z_, 60, 55) > -0.05)

    # Fresh water, one colour with the sea.
    def flow(points, tone, more):
        for a_, b_ in zip(points, points[1:]):
            r = ((a_[2] + b_[2]) / 4 + more) * k
            p, q = pt(a_), pt(b_)
            d.line([p, q], fill=tone, width=max(1, int(r * 2)))
            d.ellipse((q[0] - r, q[1] - r, q[0] + r, q[1] + r), fill=tone)
    for r in L["rivers"]:
        if r.get("dry"):
            flow(smooth(r["points"], False, 6.0), C("eddcb0"), 0)
        else:
            flow(smooth(r["points"], False, 6.0), C(SHORE), 1.4)
    for lake in L["lakes"]:
        dry = lake.get("dry")
        d.polygon(pts(smooth(lake["outline"], True)), fill=C("faf3df") if dry else C(SEA), outline=C("e6d6ab") if dry else C(SHORE), width=max(1, int(2 * k)))
    for r in L["rivers"]:
        if not r.get("dry"):
            flow(smooth(r["points"], False, 6.0), C(SEA), 0)
    # The present city, by hand.
    def box(b, tone, r=6.0):
        d.rounded_rectangle(pt(b[:2]) + pt(b[2:]), r * k, fill=C(tone))
    for b, tone in (((-222, 146, 222, 342), "d9eac2"), ((-86, 41, -4, 85), "bfe1ab"), ((-31, 7, -6, 32), "bfe1ab"), ((92, 146, 206, 214), "dfe3e8")):
        box(b, tone)
    d.rectangle(pt((-228, 100)) + pt((228, 144)), fill=C(SEA))
    for z in (100, 144):
        d.line(pts([(-228, z), (228, z)]), fill=C(SHORE), width=max(1, int(1.4 * k)))
    d.polygon(pts(smooth([[-182, 270], [-150, 262], [-120, 272], [-122, 300], [-160, 306], [-184, 296]], True)), fill=C(SEA), outline=C(SHORE), width=max(1, int(1.4 * k)))
    for x, z, r in ((0, 288, 26), (-46, 280, 18), (42, 300, 20)):
        for part, tone in ((1.0, "cbe0b2"), (0.62, "bdd7a2"), (0.3, "b0cd94")):
            p = pt((x, z))
            d.ellipse((p[0] - r * part * k, p[1] - r * part * k, p[0] + r * part * k, p[1] + r * part * k), fill=C(tone))
    for f in L["airfields"]:
        a_, b_ = (np.array(p, float) for p in f["runway"])
        t = b_ - a_
        n = np.array([-t[1], t[0]]) / np.linalg.norm(t) * -90
        if not f.get("present"):
            d.line(pts([a_ + t * 0.04 + n, b_ - t * 0.04 + n]), fill=C("c9ced6"), width=int(20 * k))
            for s in (0.05, 0.35, 0.65, 0.95):
                d.line(pts([a_ + t * s, a_ + t * s + n]), fill=C("c9ced6"), width=int(18 * k))
            x, z = f["terminal"]
            box((x - 130, z + 20, x + 130, z + 85), "d3d7de")
            box((x - 100, z - 20, x + 100, z + 18), "aebccd")
        d.line(pts([a_, b_]), fill=C("b4bbc6"), width=int(f["wide"] * k))
        d.line(pts([a_, b_]), fill=(255, 255, 255), width=max(1, int(2 * k)))
    sea.paste(im, (0, 0), land)
    d = ImageDraw.Draw(sea)
    mouth = [p for p in smooth(L["rivers"][0]["points"], False, 6.0) if p[0] > 940]
    for s in shores:
        d.line(pts(list(s) + [s[0]]), fill=C(SHORE), width=max(1, int(1.6 * k)), joint="curve")
    for p in mouth:  # The river opens into the gulf without a line across.
        r = p[2] / 2 * k
        x, y = pt(p)
        d.ellipse((x - r, y - r, x + r, y + r), fill=C(SEA))
    return sea.resize((int((view[2] - view[0]) * scale), int((view[3] - view[1]) * scale)), Image.LANCZOS)


if __name__ == "__main__":
    a = paint(L["frame"], 0.4)
    b = paint([-480, -760, 480, 440], 2.0)
    out = Image.new("RGB", (1810, 900), "#888")
    a.thumbnail((900, 900)); b.thumbnail((900, 900))
    out.paste(a, (0, 0)); out.paste(b, (905, 0))
    out.save(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".run", "modern_land.png"))
