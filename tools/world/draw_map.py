"""Draws the island as a map, in the look the map of the game should get.
python tools/world/draw_map.py          Writes docs/bigger_world_map.png and docs/bigger_world_map_near.png"""
import json, math, os, random, sys
import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont
from modern_map import paint
from shape import HERE, coast, height, load, noise, smooth

DOCS = os.path.normpath(os.path.join(HERE, "..", "..", "docs"))
L, S, B = load("layout.json"), load("streets.json"), load("plots.json")
KINDS = L["road_kinds"]
INK, CREAM, BRASS = (54, 38, 40), (251, 244, 228), (201, 146, 52)
C = lambda h: tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))
PAPER = C("efe6d2")
ZONE = {"forest": C("8fae7c"), "desert": C("ead09c"), "farmland": C("cbd59b"), "gardens": C("b3cc93"), "great_park": C("a9ca8d"), "olives": C("c3cb98"), "dunes_beach": C("f3e2b4"), "marsh": C("a9c4a4")}
TOWN = {"downtown": C("dcdde2"), "neon": C("ead3dd"), "midrise": C("e9dfcf"), "suburb": C("dfe3c6"), "old": C("e8cfa6"), "estate": C("e6d6c4"), "industry": C("d3cfcb"), "port": C("cfd0d2"), "resort": C("f1e7cf"), "town": C("ecd7ae"), "village": C("ecdab6"), "airport": C("d9dccd"), "present": C("e6e0cd")}
ROOF = {"downtown": C("8b9bb0"), "neon": C("b27a99"), "midrise": C("bd9f88"), "suburb": C("c48f76"), "old": C("b98a55"), "estate": C("ad9384"), "industry": C("8e8f94"), "port": C("a07b68"), "resort": C("cda274"), "town": C("ba8f5c"), "village": C("c29c6e"), "farm": C("a87f5c")}
FAMILY = {"faith": C("1f8a80"), "food": C("d8762b"), "shop": C("3f8a4f"), "care": C("c23b44"), "learn": C("5b5fa8"), "city": C("33506e"), "car": C("6a6d71"), "sight": C("8a5a3c"), "fun": C("a5478a")}
USES = {"masjid": ("faith", "Masjid"), "cafe": ("food", "Cafe"), "restaurant": ("food", "Restaurant"), "bakery": ("food", "Bakery"), "grocer": ("shop", "Grocer"), "clothes": ("shop", "Clothes"), "market": ("shop", "Market"), "bookshop": ("learn", "Books"), "barber": ("shop", "Barber"), "pharmacy": ("care", "Pharmacy"),
    "clinic": ("care", "Clinic, hospital"), "school": ("learn", "School"), "police": ("city", "Police"), "bank": ("city", "Bank"), "gym": ("fun", "Gym, sport"), "fuel": ("car", "Fuel"), "garage": ("car", "Garage")}
SIGHTS = {"tower": "sight", "bridge": "sight", "masjid": "faith", "gate": "sight", "fort": "sight", "craft": "sight", "train": "city", "sport": "fun", "school": "learn", "hospital": "care", "wheel": "fun", "factory": "car", "port": "city", "prison": "city", "light": "sight", "dam": "sight", "peak": "sight", "water": "sight", "view": "sight", "mill": "sight", "market": "shop", "camp": "fun", "wreck": "sight", "beach": "fun"}

def font(size, face="georgia"):
    for name in (face + ".ttf", "georgia.ttf", "DejaVuSerif.ttf"):
        try:
            return ImageFont.truetype(name, int(size))
        except OSError:
            pass
    return ImageFont.load_default(size)

# --- Icons, drawn in a box from -1 to 1 --------------------------------------
NEW_FAMILY = {"faith": C("0f9d8a"), "food": C("ee7d33"), "shop": C("2f9e58"), "care": C("e0474c"), "learn": C("6760d2"), "city": C("33689f"), "car": C("66707d"), "sight": C("9a6b44"), "fun": C("bb4a9b")}

def icon(im, x, y, r, what, family, modern=False):
    k = 4
    n = int(r * 2.6 * k)
    t = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    d = ImageDraw.Draw(t)
    c, R = n / 2, r * k
    if modern:  # A rounded badge with a white rim and a soft shadow.
        FAMILIES, white = NEW_FAMILY, (255, 255, 255)
        shade = Image.new("L", (n, n), 0)
        ImageDraw.Draw(shade).rounded_rectangle((c - R * 1.08, c - R * 0.98, c + R * 1.08, c + R * 1.18), R * 0.46, fill=90)
        t.putalpha(shade.filter(ImageFilter.GaussianBlur(R * 0.07)))
        d = ImageDraw.Draw(t)
        d.rounded_rectangle((c - R * 1.08, c - R * 1.08, c + R * 1.08, c + R * 1.08), R * 0.46, fill=white + (255,))
        d.rounded_rectangle((c - R * 0.94, c - R * 0.94, c + R * 0.94, c + R * 0.94), R * 0.34, fill=NEW_FAMILY[family] + (255,))
        R *= 0.86
    else:
        FAMILIES, white = FAMILY, CREAM
        d.ellipse((c - R * 1.14, c - R * 1.14, c + R * 1.14, c + R * 1.14), fill=CREAM + (255,))
        d.ellipse((c - R, c - R, c + R, c + R), fill=FAMILY[family] + (255,))
    w = white + (255,)
    bg = FAMILIES[family] + (255,)
    P = lambda *q: [(c + a * R, c + b * R) for a, b in q]
    poly = lambda *q, f=w: d.polygon(P(*q), fill=f)
    line = lambda *q, t=0.13, f=w: d.line(P(*q), fill=f, width=max(1, int(t * R)), joint="curve")
    def ball(a, b, s, f=w): d.ellipse((c + (a - s) * R, c + (b - s) * R, c + (a + s) * R, c + (b + s) * R), fill=f)
    def ring(a, b, s, t=0.13): d.ellipse((c + (a - s) * R, c + (b - s) * R, c + (a + s) * R, c + (b + s) * R), outline=w, width=max(1, int(t * R)))
    def rect(a, b, e, g, f=w): d.rectangle((c + a * R, c + b * R, c + e * R, c + g * R), fill=f)
    if what == "masjid":
        ball(-0.05, 0, 0.62); ball(0.2, -0.12, 0.5, bg)
    elif what == "cafe":
        rect(-0.5, -0.25, 0.25, 0.4); ring(0.3, 0.02, 0.24); line((-0.3, -0.42), (-0.22, -0.66)); line((0.05, -0.42), (0.13, -0.66))
    elif what == "restaurant":
        line((-0.3, -0.6), (-0.3, 0.6), t=0.15); line((-0.48, -0.6), (-0.48, -0.2), (-0.12, -0.2), (-0.12, -0.6), t=0.1); line((0.32, -0.1), (0.32, 0.6), t=0.15); poly((0.2, -0.62), (0.48, -0.5), (0.48, 0.05), (0.2, 0.05))
    elif what == "bakery":
        d.pieslice((c - 0.62 * R, c - 0.45 * R, c + 0.62 * R, c + 0.8 * R), 180, 360, fill=w); rect(-0.62, 0.15, 0.62, 0.4); line((-0.25, -0.2), (-0.12, 0.08), t=0.08, f=bg); line((0.12, -0.2), (0.25, 0.08), t=0.08, f=bg)
    elif what == "grocer":
        poly((-0.55, -0.1), (0.55, -0.1), (0.38, 0.55), (-0.38, 0.55)); d.arc((c - 0.36 * R, c - 0.6 * R, c + 0.36 * R, c + 0.35 * R), 180, 360, fill=w, width=int(0.12 * R))
    elif what == "clothes":
        poly((-0.25, -0.5), (0.25, -0.5), (0.68, -0.18), (0.46, 0.1), (0.32, 0.0), (0.32, 0.55), (-0.32, 0.55), (-0.32, 0.0), (-0.46, 0.1), (-0.68, -0.18))
    elif what == "market":
        poly((-0.6, -0.5), (0.6, -0.5), (0.72, -0.05), (-0.72, -0.05)); rect(-0.55, -0.05, -0.42, 0.55); rect(0.42, -0.05, 0.55, 0.55); rect(-0.5, 0.2, 0.5, 0.33)
    elif what == "bookshop":
        poly((-0.62, -0.4), (-0.05, -0.25), (-0.05, 0.5), (-0.62, 0.35)); poly((0.62, -0.4), (0.05, -0.25), (0.05, 0.5), (0.62, 0.35))
    elif what == "barber":
        ring(-0.35, 0.42, 0.2, 0.11); ring(0.35, 0.42, 0.2, 0.11); line((-0.26, 0.24), (0.3, -0.62), t=0.12); line((0.26, 0.24), (-0.3, -0.62), t=0.12)
    elif what == "pharmacy":
        poly((-0.55, -0.15), (0.55, -0.15), (0.3, 0.42), (-0.3, 0.42)); rect(-0.35, 0.42, 0.35, 0.56); line((0.05, -0.15), (0.45, -0.65), t=0.14)
    elif what in ("clinic", "hospital"):
        rect(-0.17, -0.58, 0.17, 0.58); rect(-0.58, -0.17, 0.58, 0.17)
    elif what == "school":
        poly((0, -0.5), (0.72, -0.15), (0, 0.2), (-0.72, -0.15)); poly((-0.4, 0.1), (0, 0.32), (0.4, 0.1), (0.4, 0.4), (0, 0.6), (-0.4, 0.4)); line((0.62, -0.1), (0.62, 0.35), t=0.08)
    elif what == "police":
        poly((0, -0.65), (0.55, -0.42), (0.48, 0.2), (0, 0.66), (-0.48, 0.2), (-0.55, -0.42)); ball(0, -0.05, 0.2, bg)
    elif what == "bank":
        poly((0, -0.62), (0.65, -0.25), (-0.65, -0.25)); [rect(a, -0.16, a + 0.16, 0.34) for a in (-0.5, -0.08, 0.34)]; rect(-0.62, 0.4, 0.62, 0.55)
    elif what in ("gym",):
        rect(-0.4, -0.07, 0.4, 0.07); [rect(a, -0.36, a + 0.15, 0.36) for a in (-0.5, 0.35)]; [rect(a, -0.2, a + 0.12, 0.2) for a in (-0.67, 0.55)]
    elif what == "fuel":
        rect(-0.42, -0.55, 0.15, 0.55); rect(-0.3, -0.42, 0.03, -0.12, bg); line((0.15, 0.1), (0.4, 0.1), (0.4, 0.35), (0.55, 0.35), (0.55, -0.25), (0.35, -0.45), t=0.09)
    elif what == "garage":
        line((-0.4, 0.45), (0.25, -0.2), t=0.24); ball(0.33, -0.3, 0.32); poly((0.3, -0.35), (0.75, -0.6), (0.5, -0.8), f=bg)
    elif what == "train":
        rect(-0.4, -0.55, 0.4, 0.3); rect(-0.28, -0.4, 0.28, -0.08, bg); ball(-0.2, 0.12, 0.08, bg); ball(0.2, 0.12, 0.08, bg); line((-0.25, 0.3), (-0.45, 0.62)); line((0.25, 0.3), (0.45, 0.62))
    elif what == "plane":
        poly((0, -0.7), (0.1, -0.2), (0.7, 0.15), (0.7, 0.3), (0.1, 0.12), (0.07, 0.45), (0.25, 0.6), (0.25, 0.7), (0, 0.62), (-0.25, 0.7), (-0.25, 0.6), (-0.07, 0.45), (-0.1, 0.12), (-0.7, 0.3), (-0.7, 0.15), (-0.1, -0.2))
    elif what == "tower":
        rect(-0.1, -0.7, 0.1, 0.65); line((-0.5, -0.42), (0.5, -0.42), t=0.1); poly((-0.5, -0.42), (-0.32, -0.1), (-0.68, -0.1)); poly((0.5, -0.42), (0.68, -0.1), (0.32, -0.1))
    elif what == "bridge":
        line((-0.75, 0.25), (0.75, 0.25)); line((-0.3, 0.5), (-0.3, -0.55)); line((0.3, 0.5), (0.3, -0.55)); line((-0.75, 0.2), (-0.3, -0.5), (0, 0.1), (0.3, -0.5), (0.75, 0.2), t=0.07)
    elif what == "gate":
        rect(-0.55, -0.5, 0.55, 0.55); d.pieslice((c - 0.28 * R, c - 0.3 * R, c + 0.28 * R, c + 0.3 * R), 180, 360, fill=bg); rect(-0.28, 0, 0.28, 0.55, bg)
    elif what in ("fort", "prison"):
        rect(-0.6, -0.2, 0.6, 0.55); [rect(a, -0.5, a + 0.24, 0) for a in (-0.6, -0.12, 0.36)]
        if what == "prison": [rect(a, -0.05, a + 0.09, 0.42, bg) for a in (-0.36, -0.05, 0.26)]
        else: rect(-0.13, 0.15, 0.13, 0.55, bg)
    elif what == "craft":
        poly((-0.35, -0.5), (0.35, -0.5), (0.25, -0.3), (0.5, 0.1), (0.25, 0.55), (-0.25, 0.55), (-0.5, 0.1), (-0.25, -0.3))
    elif what == "sport":
        ring(0, 0, 0.6, 0.12); poly((0, -0.25), (0.25, -0.05), (0.15, 0.24), (-0.15, 0.24), (-0.25, -0.05))
    elif what == "wheel":
        ring(0, -0.1, 0.5, 0.1); [line((0, -0.1), (0.5 * math.cos(a), -0.1 + 0.5 * math.sin(a)), t=0.06) for a in np.linspace(0, math.tau, 9)]; line((0, -0.1), (-0.3, 0.65), t=0.1); line((0, -0.1), (0.3, 0.65), t=0.1)
    elif what == "factory":
        poly((-0.65, 0.5), (-0.65, 0.0), (-0.25, -0.2), (-0.25, 0.0), (0.15, -0.2), (0.15, 0.5)); poly((0.25, 0.5), (0.32, -0.6), (0.52, -0.6), (0.6, 0.5))
    elif what == "port":
        line((0, -0.5), (0, 0.55)); ring(0, -0.55, 0.14, 0.09); line((-0.25, -0.25), (0.25, -0.25)); d.arc((c - 0.52 * R, c - 0.4 * R, c + 0.52 * R, c + 0.6 * R), 10, 170, fill=w, width=int(0.13 * R))
    elif what == "light":
        poly((-0.14, -0.35), (0.14, -0.35), (0.28, 0.6), (-0.28, 0.6)); rect(-0.17, -0.62, 0.17, -0.4); poly((-0.25, -0.5), (-0.75, -0.7), (-0.75, -0.32)); poly((0.25, -0.5), (0.75, -0.7), (0.75, -0.32))
    elif what == "dam":
        poly((-0.65, -0.4), (0.65, -0.4), (0.45, 0.2), (-0.45, 0.2)); [line((a, 0.3), (a, 0.62), t=0.09) for a in (-0.25, 0, 0.25)]
    elif what == "peak":
        poly((-0.72, 0.5), (-0.1, -0.6), (0.2, -0.1), (0.35, -0.3), (0.75, 0.5)); poly((-0.1, -0.6), (0.06, -0.33), (-0.08, -0.2), (-0.26, -0.32), f=bg)
    elif what == "water":
        poly((0, -0.65), (0.42, 0.12), (-0.42, 0.12)); ball(0, 0.18, 0.43)
    elif what == "view":
        poly((-0.72, 0), (-0.3, -0.36), (0.3, -0.36), (0.72, 0), (0.3, 0.36), (-0.3, 0.36)); ball(0, 0, 0.24, bg)
    elif what == "mill":
        poly((-0.16, 0), (0.16, 0), (0.28, 0.65), (-0.28, 0.65)); [line((0, -0.08), (0.62 * math.cos(a), -0.08 + 0.62 * math.sin(a)), t=0.15) for a in (0.5, 2.07, 3.64, 5.21)]
    elif what == "camp":
        poly((0, -0.5), (0.65, 0.5), (-0.65, 0.5)); poly((0, 0.0), (0.2, 0.5), (-0.2, 0.5), f=bg)
    elif what == "wreck":
        poly((-0.7, 0.0), (0.7, -0.3), (0.5, 0.35), (-0.45, 0.5)); line((0, -0.1), (-0.15, -0.68), t=0.1)
    elif what == "beach":
        d.pieslice((c - 0.6 * R, c - 0.6 * R, c + 0.6 * R, c + 0.6 * R), 180, 360, fill=w); line((0, 0), (0, 0.65), t=0.1)
    elif what == "pillar":
        rect(-0.2, -0.62, 0.2, 0.32); d.arc((c - 0.6 * R, c + 0.1 * R, c + 0.6 * R, c + 0.62 * R), 0, 360, fill=w, width=int(0.11 * R))
    elif what == "bed":
        rect(-0.65, -0.35, -0.5, 0.5); rect(-0.65, 0.1, 0.65, 0.3); rect(0.5, 0.1, 0.65, 0.5); ball(-0.3, -0.08, 0.15); rect(-0.1, -0.12, 0.6, 0.05)
    t = t.resize((max(1, n // k), max(1, n // k)), Image.LANCZOS)
    im.paste(t, (int(x - t.width / 2), int(y - t.height / 2)), t)

# --- The land ----------------------------------------------------------------
def draw(view, scale, near=False, land_only=False):
    """The part `view` (x0, z0, x1, z1) with `scale` dots for a metre. Drawn twice as large and made smaller, which gives soft edges."""
    rng = random.Random(5)
    k = scale * 2
    W, H = int((view[2] - view[0]) * k), int((view[3] - view[1]) * k)
    pt = lambda p: ((p[0] - view[0]) * k, (p[1] - view[1]) * k)
    pts = lambda l: [pt(p) for p in l]
    inside = lambda x, z, m=40: view[0] - m < x < view[2] + m and view[1] - m < z < view[3] + m
    def mask(polys):
        m = Image.new("L", (W, H), 0)
        for p in polys:
            ImageDraw.Draw(m).polygon(pts(p), fill=255)
        return m
    edge = coast(L)
    shores = [edge] + [smooth(i["outline"], True) for i in L["islands"]]
    land = mask(shores)
    # Sea: paler towards the shore, with lines that follow it.
    q = max(1, int(8 * k / 1.0)) if False else 8
    small = land.resize((W // q, H // q), Image.BILINEAR)
    sea = Image.new("RGB", (W, H), C("86b4c4"))
    for i, (metres, tone) in enumerate(((210, "8ebac8"), (130, "99c3ce"), (75, "a8cdd4"), (34, "bcd9d9"))):
        ring = small.filter(ImageFilter.GaussianBlur(metres * k / q)).resize((W, H), Image.BICUBIC).point(lambda v: 255 if v > 38 else 0)
        sea.paste(C(tone), (0, 0), ring.filter(ImageFilter.GaussianBlur(1)))
    im = Image.new("RGB", (W, H), C("dcdcb4"))
    # Zones melt into each other.
    for z in L["zones"]:
        m = mask([smooth(z["outline"], True)]).resize((W // 4, H // 4)).filter(ImageFilter.GaussianBlur(22 * k / 4)).resize((W, H), Image.BICUBIC)
        im.paste(ZONE[z["id"]], (0, 0), m)
    d = ImageDraw.Draw(im)
    zones = {z["id"]: smooth(z["outline"], True) for z in L["zones"]}
    # The fields of the valley, a patchwork.
    fields = np.array(mask([zones["farmland"]]).filter(ImageFilter.GaussianBlur(6 * k))) > 128
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    xm, zm = xx / k + view[0], yy / k + view[1]
    step = 2
    xs, zs = xm[::step, ::step], zm[::step, ::step]
    wx, wz = xs * 0.94 + zs * 0.34 + 26 * noise(xs, zs, 260, 21), zs * 0.94 - xs * 0.34 + 26 * noise(xs, zs, 240, 22)
    row = np.floor(wz / 74)
    ident = (np.floor((wx + row * 41) / 118) * 7 + row * 13).astype(np.int64)
    tones = np.array([C(c) for c in ("c3d08f", "d6d79a", "b4c783", "dfd79c", "cad8a2", "bcc98a", "e2d391")], np.uint8)
    patch = tones[ident % len(tones)]
    line_ = (np.abs((wz / 74) % 1 - 0.5) > 0.47) | (np.abs(((wx + row * 41) / 118) % 1 - 0.5) > 0.482)
    patch[line_] = C("93a868")
    furrow = ((wx / 9).astype(np.int64) % 2 == 0) & (ident % 3 == 0)
    patch[furrow] = (patch[furrow] * 0.965).astype(np.uint8)
    patch = np.repeat(np.repeat(patch, step, 0), step, 1)[:H, :W]
    a = np.array(im)
    fields = fields[:patch.shape[0], :patch.shape[1]]
    a[:patch.shape[0], :patch.shape[1]][fields] = patch[fields]
    # Shade of the hills, light from the north-west, and lines of height.
    n = max(1, int(6 * k))
    gx, gz = np.arange(view[0], view[2] + 6, 6.0), np.arange(view[1], view[3] + 6, 6.0)
    h = height(L, gx[None, :], gz[:, None])
    dune = np.array(Image.fromarray(np.array(mask([zones["desert"]]).filter(ImageFilter.GaussianBlur(30 * k)))).resize((len(gx), len(gz)))) / 255.0
    ridge = noise(gx[None, :] + gz[:, None] * 0.5 + 60 * noise(gx[None, :], gz[:, None], 300, 31), gz[:, None] * 0.35 - gx[None, :] * 0.2, 62, 33)
    h2 = h + dune * (1 - np.abs(ridge)) * 13
    dz, dx = np.gradient(h2, 6.0)
    light = np.clip(1.0 - (dx * 0.8 + dz * 0.8) * -0.62, 0.62, 1.25)
    light = np.array(Image.fromarray(light.astype(np.float32)).resize((W, H), Image.BICUBIC))
    tall = np.array(Image.fromarray(h.astype(np.float32)).resize((W, H), Image.BICUBIC))
    rock = np.clip((tall - 170) / 130, 0, 0.8)[..., None]
    a = a * (1 - rock) + np.array(C("cfc6b4")) * rock
    a = a * light[..., None]
    lines = np.floor(tall / 30)
    cut = (lines != np.roll(lines, 1, 0)) | (lines != np.roll(lines, 1, 1))
    a[cut] = a[cut] * 0.88 + np.array(C("8a6d4b")) * 0.12
    im = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))
    d = ImageDraw.Draw(im)

    # Ground of the towns.
    dist = {x["id"]: x for x in L["districts"]}
    ground = im.copy()
    g = ImageDraw.Draw(ground)
    for x in L["districts"]:
        g.polygon(pts(x["outline"]), fill=TOWN[x["kind"]])
    m = Image.new("L", (W, H), 0)
    md = ImageDraw.Draw(m)
    for x in L["districts"]:
        o = pts(x["outline"])
        md.polygon(o, fill=235)
    soft = m.resize((W // 4, H // 4)).filter(ImageFilter.GaussianBlur(12 * k / 4)).resize((W, H), Image.BICUBIC)
    for e in S["edges"]:
        if e["district"] in dist:
            kind = dist[e["district"]]["kind"]
            g.line(pts(e["line"]), fill=TOWN[kind], width=int(60 * k), joint="curve")
    im.paste(ground, (0, 0), soft)
    d = ImageDraw.Draw(im)

    # Beach and shore.
    rim = mask(shores).filter(ImageFilter.GaussianBlur(1))
    band = Image.new("L", (W, H), 0)
    bd = ImageDraw.Draw(band)
    for s in shores:
        bd.line(pts(list(s) + [s[0]]), fill=255, width=int(30 * k), joint="curve")
    city_side = [p for p in edge if math.hypot(p[0] - 1250, p[1] + 60) < 640 or (p[0] > 1050 and 300 < p[1] < 1150)]
    im.paste(C("f0e0b6"), (0, 0), band.point(lambda v: int(v * 0.75)))
    for p, q_ in zip(edge, np.roll(edge, -1, 0)):  # Quays of the city are stone.
        if (-1060 < p[1] < 1120 and p[0] > 1000) and inside(*p):
            d.line(pts([p, q_]), fill=C("bdb8ad"), width=int(20 * k))
    sea.paste(im, (0, 0), land)
    im = sea
    d = ImageDraw.Draw(im)
    for s in shores:
        d.line(pts(list(s) + [s[0]]), fill=C("5b7f8c"), width=max(1, int(2.2 * k)), joint="curve")

    # Water on the land. What a river draws beyond the shore is taken away again below.
    before = im.copy()
    def flow(points, tone, more):
        for a_, b_ in zip(points, points[1:]):
            r_ = ((a_[2] + b_[2]) / 4 + more) * k
            p, q_ = pt(a_), pt(b_)
            d.line([p, q_], fill=tone, width=max(1, int(r_ * 2)))
            d.ellipse((q_[0] - r_, q_[1] - r_, q_[0] + r_, q_[1] + r_), fill=tone)
    wet = Image.new("L", (W, H), 0)
    for r in L["rivers"]:
        line = smooth(r["points"], False, 6.0)
        if r.get("dry"):
            flow(line, C("d9b982"), 0)
            continue
        flow([p for p in line if p[0] < 1040 or r["id"] != "river"], C("5b7f8c"), 2.0)
    for lake in L["lakes"]:
        o = smooth(lake["outline"], True)
        d.polygon(pts(o), fill=C("f4ead2") if lake.get("dry") else C("a8cdd4"), outline=C("c9b688") if lake.get("dry") else C("5b7f8c"), width=max(1, int(3 * k)))
    for r in L["rivers"]:
        if not r.get("dry"):
            flow(smooth(r["points"], False, 6.0), C("a8cdd4"), 0)
    im.paste(before, (0, 0), ImageChops.invert(land))
    mouth = [p for p in smooth(L["rivers"][0]["points"], False, 6.0) if 940 < p[0] < 1075]
    for i, p in enumerate(mouth):  # The river opens softly into the gulf.
        r_ = p[2] / 2 * k
        d.ellipse((pt(p)[0] - r_, pt(p)[1] - r_, pt(p)[0] + r_, pt(p)[1] + r_), fill=C("a8cdd4"))

    # Trees, olives, palms, dunes, reeds.
    def scatter(zone, every, each, keep=lambda x, z: True):
        o = zones[zone] if isinstance(zone, str) else zone
        z_mask = np.array(mask([o]).resize((W // 4, H // 4)))
        x0, z0 = o.min(0)
        x1, z1 = o.max(0)
        zz = z0
        while zz < z1:
            xx_ = x0
            while xx_ < x1:
                x, z = xx_ + rng.uniform(-0.45, 0.45) * every, zz + rng.uniform(-0.45, 0.45) * every
                xx_ += every
                if inside(x, z, 0):
                    i, j = int((z - view[1]) * k / 4), int((x - view[0]) * k / 4)
                    if i < z_mask.shape[0] and j < z_mask.shape[1] and z_mask[i, j] and im.getpixel((min(W - 1, int(pt((x, z))[0])), min(H - 1, int(pt((x, z))[1])))) != C("a8cdd4") and keep(x, z):
                        each(x, z)
            zz += every
    def tree(tone, dark, r0, r1):
        def one(x, z):
            r = rng.uniform(r0, r1) * k
            p = pt((x, z))
            d.ellipse((p[0] - r + r * 0.35, p[1] - r + r * 0.4, p[0] + r + r * 0.35, p[1] + r + r * 0.4), fill=dark)
            d.ellipse((p[0] - r, p[1] - r, p[0] + r, p[1] + r), fill=tone[rng.randrange(len(tone))])
        return one
    woods = [C("6f9a62"), C("7ba56b"), C("648f5a"), C("86ad72")]
    high = lambda x, z: float(height(L, x, z)) < 235 and noise(x, z, 190, 51) > -0.62
    scatter("forest", 21, tree(woods, C("55784f"), 7, 11), high)
    scatter("olives", 24, tree([C("93a86f"), C("a0b27a")], C("7c8f5c"), 4.5, 6))
    scatter("great_park", 27, tree(woods, C("6a8f5c"), 6, 9), lambda x, z: noise(x, z, 90, 52) > -0.1)
    scatter("gardens", 17, tree([C("8bb172"), C("9dbb7c")], C("6f945a"), 4, 6), lambda x, z: noise(x, z, 60, 53) > 0.0)
    scatter("marsh", 25, lambda x, z: d.line([(pt((x, z))[0] - 6 * k, pt((x, z))[1]), (pt((x, z))[0] + 6 * k, pt((x, z))[1])], fill=C("7fa3a0"), width=max(1, int(1.8 * k))))
    def dune_line(x, z):
        p, r = pt((x, z)), rng.uniform(16, 30) * k
        d.arc((p[0] - r, p[1] - r * 0.5, p[0] + r, p[1] + r * 0.7), 200, 335, fill=C("d0ad6e"), width=max(1, int(2.0 * k)))
    scatter("desert", 72, dune_line)
    everywhere = np.array(L["coast"], float)
    all_zones = np.array(mask([zones[z] for z in zones]).resize((W // 4, H // 4)))
    town = np.array(soft.resize((W // 4, H // 4)))
    scatter(everywhere, 46, tree([C("a5b884"), C("98ae78")], C("8a9e6c"), 5, 8), lambda x, z: noise(x, z, 130, 54) > 0.12 and not all_zones[min(all_zones.shape[0] - 1, int((z - view[1]) * k / 4)), min(all_zones.shape[1] - 1, int((x - view[0]) * k / 4))] and town[min(town.shape[0] - 1, int((z - view[1]) * k / 4)), min(town.shape[1] - 1, int((x - view[0]) * k / 4))] < 40)
    scatter(np.array(dist["rose"]["outline"], float), 24, tree(woods, C("7c9a68"), 4, 6), lambda x, z: noise(x, z, 60, 55) > -0.1)
    oasis = smooth(L["lakes"][1]["outline"], True)
    for p in oasis[::2]:
        tree([C("6f9a62")], C("b0925a"), 6, 9)(p[0] + rng.uniform(-14, 14), p[1] + rng.uniform(-14, 14))

    # The present city, by hand.
    for box, tone in (((-222, 146, 222, 342), "c3d08f"), ((-86, 41, -4, 85), "a9ca8d"), ((-31, 7, -6, 32), "a9ca8d"), ((92, 146, 206, 214), "cfd0d2")):
        d.rectangle(pts([box[:2], box[2:]])[0] + pts([box[:2], box[2:]])[1], fill=C(tone))
    d.rectangle(pt((-228, 100)) + pt((228, 144)), fill=C("a8cdd4"))
    d.polygon(pts(smooth([[-182, 270], [-150, 262], [-120, 272], [-122, 300], [-160, 306], [-184, 296]], True)), fill=C("a8cdd4"))
    for hill in ((0, 288, 26), (-46, 280, 18), (42, 300, 20)):
        for r, t_ in ((1.0, "b0c37d"), (0.6, "a0b56e")):
            x, y = pt(hill[:2])
            d.ellipse((x - hill[2] * r * k, y - hill[2] * r * k, x + hill[2] * r * k, y + hill[2] * r * k), fill=C(t_))
    for f in L["airfields"]:
        a_, b_ = f["runway"]
        d.line(pts([a_, b_]), fill=C("8b8d90"), width=int(f["wide"] * k))
        d.line(pts([a_, b_]), fill=CREAM, width=max(1, int(2 * k)))
        if not f.get("present"):
            for off in (-90,):
                t_ = np.array([b_[0] - a_[0], b_[1] - a_[1]], float)
                n_ = np.array([-t_[1], t_[0]]) / np.linalg.norm(t_) * off
                p, q_ = np.array(a_) + t_ * 0.04 + n_, np.array(b_) - t_ * 0.04 + n_
                d.line(pts([p, q_]), fill=C("a3a5a6"), width=int(20 * k))
                for s_ in (0.05, 0.35, 0.65, 0.95):
                    c_ = np.array(a_) + t_ * s_
                    d.line(pts([c_, c_ + n_]), fill=C("a3a5a6"), width=int(18 * k))
            tx, tz = f["terminal"]
            d.rectangle(pt((tx - 130, tz + 20)) + pt((tx + 130, tz + 85)), fill=C("b9babb"))
            d.rectangle(pt((tx - 100, tz - 20)) + pt((tx + 100, tz + 18)), fill=C("7f93a6"))

    if land_only:  # The game draws roads, houses and names itself.
        return im.resize((int((view[2] - view[0]) * scale), int((view[3] - view[1]) * scale)), Image.LANCZOS)

    # Roads: first all the edges, then all the fillings, the great ones on top.
    paint = {"track": ("b08e5e", None), "alley": ("c4a678", "f4e3c0"), "street": ("b3a68f", "fdf8ea"), "avenue": ("a08a62", "fbe3a0"), "highway": ("a9763a", "f7c667"), "motorway": ("9c5a2c", "f0a04b")}
    more = {"track": 0, "alley": 0.8, "street": 1.0, "avenue": 1.3, "highway": 1.6, "motorway": 2.0} if not near else {"track": 0, "alley": 0.4, "street": 0.5, "avenue": 0.7, "highway": 0.9, "motorway": 1.1}
    wide = {i: (KINDS[i]["drawn"] * 1.55 if not near else KINDS[i]["half"] * 1.0) for i in KINDS}
    seen = [e for e in S["edges"] if any(inside(*p, 200) for p in e["line"])]
    order = ("track", "alley", "street", "avenue", "highway", "motorway")
    for level in (("track",), ("alley", "street"), ("avenue", "highway"), ("motorway",)):
        for filling in (False, True):
            for kind in level:
                for e in seen:
                    if e["kind"] != kind:
                        continue
                    p = pts(e["line"])
                    if kind == "track":
                        if not filling:
                            continue
                        run, on = 0.0, True
                        for a_, b_ in zip(p, p[1:]):
                            long = math.dist(a_, b_)
                            pos = 0.0
                            while pos < long:
                                n_ = min(long - pos, (11 if on else 7) * k - run)
                                if on:
                                    f0, f1 = pos / long, (pos + n_) / long
                                    d.line([(a_[0] + (b_[0] - a_[0]) * f0, a_[1] + (b_[1] - a_[1]) * f0), (a_[0] + (b_[0] - a_[0]) * f1, a_[1] + (b_[1] - a_[1]) * f1)], fill=C(paint[kind][0]), width=max(1, int(4.0 * k)))
                                pos += n_
                                run += n_
                                if run >= (11 if on else 7) * k - 1e-6:
                                    run, on = 0.0, not on
                        continue
                    half = (wide[kind] + (0 if filling else more[kind] * 1.6)) * k
                    if e.get("bridge") and not filling:
                        d.line(p, fill=C("7a5a3a"), width=max(1, int((half + 2.4 * k) * 2)), joint="curve")
                    tone = C(paint[kind][1 if filling else 0])
                    d.line(p, fill=tone, width=max(1, int(half * 2)), joint="curve")
                    for x, y in (p[0], p[-1]):
                        d.ellipse((x - half, y - half, x + half, y + half), fill=tone)
                    if filling and kind == "motorway":
                        d.line(p, fill=C("9c5a2c"), width=max(1, int(1.3 * k)), joint="curve")

    # Railways: a dark line with sleepers.
    def rail(line, tone):
        p = pts(line)
        d.line(p, fill=CREAM, width=max(1, int(8.5 * k)), joint="curve")
        d.line(p, fill=tone, width=max(1, int(3.4 * k)), joint="curve")
        run = 0.0
        for a_, b_ in zip(p, p[1:]):
            long = math.dist(a_, b_)
            while run < long:
                f = run / max(long, 1e-6)
                x, y = a_[0] + (b_[0] - a_[0]) * f, a_[1] + (b_[1] - a_[1]) * f
                nx, ny = -(b_[1] - a_[1]) / long * 5.5 * k, (b_[0] - a_[0]) / long * 5.5 * k
                d.line([(x - nx, y - ny), (x + nx, y + ny)], fill=tone, width=max(1, int(2.4 * k)))
                run += (14 if near else 24) * k
            run -= long
    for r in L["rails"]:
        if not r.get("present"):
            rail(smooth(r["points"], False, 7.0), C("4c4a50"))
    q_ = L["present_city"]["railway"]
    ring = []
    for cx, cz, a0 in ((-1, -1, 180), (1, -1, 270), (1, 1, 0), (-1, 1, 90)):
        mx, mz = cx * (q_["x"] - q_["corner"]), (q_["north"] + q_["corner"] if cz < 0 else q_["south"] - q_["corner"])
        ring += [[mx + q_["corner"] * math.cos(math.radians(a0 + i * 15)), mz + q_["corner"] * math.sin(math.radians(a0 + i * 15))] for i in range(7)]
    rail(ring + ring[:1], C("2f6f7a"))
    for f in L["ferries"]:
        line = smooth(f["points"], False, 26.0)
        for p in line:
            x, y = pt(p)
            d.ellipse((x - 3 * k, y - 3 * k, x + 3 * k, y + 3 * k), fill=C("e9f2f0"))

    # Houses, each with a small shadow as long as it is high.
    names = B["districts"]
    if near:
        old = [(-18, -14.5, 18, 11), (19, -17, 20, 20), (13, 12, 10, 9), (20, -66, 20, 14), (-63, -20, 30, 22), (63, -20, 28, 24), (20, 66, 22, 16)]
        old += [(-193 + i * 13, -193 + j * 13, 10, 10) for i in range(8) for j in range(8) if (i, j) not in ((3, 3), (4, 3), (3, 4), (4, 4))]
        old += [(-44 + s * 9, -192 + i * 11.6 + (4 if i > 3 else 0), 9.6, 11) for i in range(8) for s in (-1, 1)]
        old += [(x, z, 15, 15) for x in (106, 130, 166, 190) for z in (-190, -166, -106, -63, -20)] + [(x, z, 16, 16) for x in (106, 132, 168, 192) for z in (22, 66)]
        old += [(x, z, 13, 14) for x in (19, 54, 73) for z in (-186, -130, -105)] + [(x, z, 9, 8) for x in (-194, -168, -130, -106) for z in (-64, -20, 20, 64)] + [(x, z, 12, 12) for x in (-72, -54, -24, 54, 72) for z in (-72, -54, 20, 26)]
        for x, z, w_, d_ in old:
            d.rectangle(pt((x - w_ / 2 + 2, z - d_ / 2 + 2)) + pt((x + w_ / 2 + 2, z + d_ / 2 + 2)), fill=C("b9ad97"))
        for x, z, w_, d_ in old:
            d.rectangle(pt((x - w_ / 2, z - d_ / 2)) + pt((x + w_ / 2, z + d_ / 2)), fill=C("b99c80"), outline=C("9a7f66"))
    for shadow in (True, False):
        for x, z, w_, d_, h_, yaw, use, di, tone in B["plots"]:
            if not inside(x, z):
                continue
            kind = "farm" if names[di] == "farm" else dist[names[di]]["kind"]
            c_, s_ = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
            off = min(h_ * (0.22 if not near else 0.16), 16) if shadow else 0
            box = [(x + a_ * w_ / 2 * c_ + b_ * d_ / 2 * s_ + off, z - a_ * w_ / 2 * s_ + b_ * d_ / 2 * c_ + off) for a_, b_ in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
            base = ROOF[kind]
            f = 1.0 + ((x * 7 + z * 3) % 11 - 5) * 0.012
            d.polygon(pts(box), fill=tuple(int(v * 0.72 + 30) for v in TOWN.get(kind, PAPER)) if shadow else tuple(min(255, int(v * f)) for v in base), outline=None if shadow or not near else tuple(int(v * 0.8) for v in base))
    # The wall of the medina.
    wall = np.array(dist["medina"]["outline"], float)
    im_ = im.resize((int((view[2] - view[0]) * scale), int((view[3] - view[1]) * scale)), Image.LANCZOS)
    return im_

def label(im, x, y, text, size, tone=INK, halo=CREAM, face="georgia", spread=0, anchor="mm", thick=3):
    d = ImageDraw.Draw(im)
    f = font(size, face)
    if spread:
        text = (" " * spread).join(text)
    d.text((x, y), text, font=f, fill=tone, stroke_width=thick, stroke_fill=halo, anchor=anchor)

def main_map():
    scale = 0.5
    view = L["frame"]
    im = draw(view, scale)
    pt = lambda p: ((p[0] - view[0]) * scale, (p[1] - view[1]) * scale)
    d = ImageDraw.Draw(im)
    for x, z, w, dd, h, yaw, use, di, tone in B["plots"]:
        if use in USES:
            a, b = pt((x, z))
            r = 3.4 if use == "masjid" else 2.3
            d.ellipse((a - r - 1, b - r - 1, a + r + 1, b + r + 1), fill=CREAM)
            d.ellipse((a - r, b - r, a + r, b + r), fill=FAMILY[USES[use][0]])
    for s in L["stations"]:
        icon(im, *pt(s["at"]), 7.5, "train", "city")
    shift = {"scale_tower": (0, -20), "river_bridge": (62, 14), "central_hall": None, "big_wheel": (58, 4), "grand_mosque": (56, -4), "tanneries": (0, 20), "lighthouse": (0, -22), "summit": (0, -24), "dam": (-52, 10), "cranes": (62, 0), "observatory": (58, 4), "waterfall": (54, -2), "olive_press": (56, -8), "seven_gates": (60, 4), "citadel": (0, -20), "university": (0, 21), "stadium": (0, 21), "marina": (46, 0), "beach": (70, 4), "caravanserai": (-20, 22), "desert_fort": (0, 21), "arches": (14, -21), "windmills": (0, 21)}
    names = {m["id"]: m["name"] for m in L["landmarks"]}
    for m in L["landmarks"]:
        if m["id"] == "central_hall":
            continue
        x, y = pt(m["at"])
        icon(im, x, y, 11, m["icon"], SIGHTS[m["icon"]])
    for m in L["landmarks"]:
        s = shift.get(m["id"], (0, 21))
        if s:
            x, y = pt(m["at"])
            label(im, x + s[0], y + s[1], m["name"], 14, C("5a3f34"), face="georgiai", thick=3)
    for f in L["airfields"]:
        x, y = pt((f["terminal"][0], f["terminal"][1] - (0 if f.get("present") else 60)))
        icon(im, x - (26 if f.get("present") else 0), y, 13, "plane", "city")
    big = {"glass": (0, 34), "lantern": (0, 8), "station": (14, 26), "crescent": (-20, 34), "rose": (0, 0), "medina": (0, 34), "palm": (0, 0), "quay": (10, 8), "foundry": (0, 60), "port": (-20, 10), "sands": (0, 10), "midtown": (0, 46), "khamis": (0, 62), "zaytun": (0, 56), "marsa": (0, -54), "rimal": (0, 74), "sidi": (0, -44), "airport": (-150, 20), "noor": (-16, 0), "southbank": (0, 0)}
    for x in L["districts"]:
        o = np.array(x["outline"], float)
        a, b = pt(o.mean(0))
        s = big[x["id"]]
        label(im, a + s[0], b + s[1], x["name"].upper(), 17 if x["kind"] in ("village", "neon", "present") else 20, C("4a2430"), face="georgiab", thick=4)
    for z in L["zones"]:
        a, b = pt(np.array(z["outline"], float).mean(0))
        off = {"dunes_beach": None, "forest": (-40, 60), "desert": (60, 40), "farmland": (40, 60), "olives": (0, -8), "marsh": (-10, 0), "gardens": (10, 0), "great_park": (0, 0)}[z["id"]]
        if off:
            label(im, a + off[0], b + off[1], z["name"], 28 if z["id"] in ("forest", "desert", "farmland") else 17, C("3f5a37") if z["id"] != "desert" else C("8a5f28"), face="georgiai", spread=1 if z["id"] in ("forest", "desert", "farmland") else 0, thick=3)
    for text, p in (("Mizan River", (-1190, 80)), ("Lake Sakina", (-1640, -930)), ("Lighthouse Isle", (2150, 470)), ("Bird Rocks", (-2060, -2170)), ("Palm Cay", (-190, 2410)), ("Salt Flat", (-2370, 975)), ("Seal Rock", (2140, -1220))):
        label(im, *pt(p), text, 15, C("2f5d70") if text != "Salt Flat" else C("8a7a50"), C("e6f0ee"), "georgiai", thick=2)
    for text, p, s in (("Gulf of Salam", (1950, -560), 34), ("Western Sea", (-2790, -2050), 26), ("Southern Sea", (1650, 2150), 30), ("North Sound", (-60, -2230), 28)):
        label(im, *pt((p[0] + (190 if text == "Western Sea" else 0), p[1])), text, s, C("41707f"), C("93bfca"), "georgiai", spread=1, thick=0)
    for name, p in (("Island Motorway", (-905, 700)), ("Valley Road", (-1260, 262)), ("Mountain Road", (-1290, -590)), ("Desert Road", (-1840, 1505)), ("North Coast Road", (760, -1850)), ("Noor Avenue", (-640, -46))):
        label(im, *pt(p), name, 12, C("7a4a22"), thick=2)
    # Frame with a side panel.
    pad, side = 40, 560
    out = Image.new("RGB", (im.width + side + pad * 3, im.height + pad * 2), PAPER)
    out.paste(im, (pad, pad))
    d = ImageDraw.Draw(out)
    d.rectangle((pad - 6, pad - 6, pad + im.width + 5, pad + im.height + 5), outline=INK, width=3)
    d.rectangle((pad - 12, pad - 12, pad + im.width + 11, pad + im.height + 11), outline=BRASS, width=2)
    x = pad * 2 + im.width
    d.text((x, 44), "Jazirat al-Mizan", font=font(56, "georgiab"), fill=C("4a2430"))
    d.text((x, 114), "The bigger world of the game. A plan to approve or change.", font=font(18, "georgiai"), fill=INK)
    y = 172
    def head(t):
        nonlocal y
        d.text((x, y), t, font=font(24, "georgiab"), fill=C("4a2430"))
        d.line((x, y + 33, x + side - 10, y + 33), fill=BRASS, width=2)
        y += 46
    head("Places")
    kinds = [("masjid", "faith", "Masjid"), ("cafe", "food", "Cafe"), ("restaurant", "food", "Restaurant"), ("bakery", "food", "Bakery"), ("grocer", "shop", "Grocer"), ("clothes", "shop", "Clothes"), ("market", "shop", "Market"), ("barber", "shop", "Barber"), ("bookshop", "learn", "Books"), ("school", "learn", "School, university"), ("clinic", "care", "Clinic, hospital"), ("pharmacy", "care", "Pharmacy"), ("police", "city", "Police"), ("bank", "city", "Bank"), ("train", "city", "Station"), ("plane", "city", "Airport"), ("port", "city", "Harbour"), ("fuel", "car", "Fuel"), ("garage", "car", "Garage"), ("gym", "fun", "Gym"), ("sport", "fun", "Stadium"), ("beach", "fun", "Beach"), ("camp", "fun", "Camp"), ("view", "sight", "View, wonder"), ("peak", "sight", "Summit"), ("fort", "sight", "Fort"), ("craft", "sight", "Craft"), ("light", "sight", "Lighthouse")]
    for i, (w, f, t) in enumerate(kinds):
        a, b = x + 16 + (i % 2) * 275, y + 14 + (i // 2) * 37
        icon(out, a, b, 13, w, f)
        d.text((a + 26, b), t, font=font(18), fill=INK, anchor="lm")
    y += (len(kinds) + 1) // 2 * 37 + 6
    d.text((x, y), "On this map each shop and service is a small dot in its colour.", font=font(16, "georgiai"), fill=INK)
    d.text((x, y + 21), "Closer in, as on the second picture, every one shows its sign.", font=font(16, "georgiai"), fill=INK)
    y += 62
    head("Ways")
    ways = [("Motorway, no crossings", "f0a04b", "9c5a2c", 13), ("Highway", "f7c667", "a9763a", 9), ("Avenue", "fbe3a0", "a08a62", 9), ("Street", "fdf8ea", "b3a68f", 6), ("Alley, on foot", "f4e3c0", "c4a678", 4)]
    for t, a, b, w in ways:
        d.line((x + 4, y + 12, x + 96, y + 12), fill=C(b), width=w + 4)
        d.line((x + 4, y + 12, x + 96, y + 12), fill=C(a), width=w)
        d.text((x + 118, y + 12), t, font=font(18), fill=INK, anchor="lm")
        y += 32
    for i in range(6):
        d.line((x + 4 + i * 17, y + 12, x + 14 + i * 17, y + 12), fill=C("b08e5e"), width=4)
    d.text((x + 118, y + 12), "Track", font=font(18), fill=INK, anchor="lm")
    y += 32
    for t, c in (("Railway", "4c4a50"), ("City Line, the ring of today", "2f6f7a")):
        d.line((x + 4, y + 12, x + 96, y + 12), fill=C(c), width=3)
        for i in range(8):
            d.line((x + 8 + i * 12, y + 6, x + 8 + i * 12, y + 18), fill=C(c), width=2)
        d.text((x + 118, y + 12), t, font=font(18), fill=INK, anchor="lm")
        y += 32
    for i in range(7):
        d.ellipse((x + 4 + i * 15, y + 9, x + 10 + i * 15, y + 15), fill=C("7fb0bf"))
    d.text((x + 118, y + 12), "Boat", font=font(18), fill=INK, anchor="lm")
    y += 50
    head("Kinds of place")
    for i, (t, c) in enumerate((("Glass towers", TOWN["downtown"]), ("Neon", TOWN["neon"]), ("City blocks", TOWN["midrise"]), ("Villas and gardens", TOWN["suburb"]), ("Medina, old towns", TOWN["old"]), ("Estate", TOWN["estate"]), ("Port and industry", TOWN["industry"]), ("Seafront", TOWN["resort"]), ("Forest", C("7ba56b")), ("Fields and olives", C("cad8a2")), ("Desert", ZONE["desert"]), ("Marsh", ZONE["marsh"]))):
        a, b = x + (i % 2) * 275, y + (i // 2) * 32
        d.rectangle((a, b, a + 34, b + 22), fill=c, outline=C("8a7a64"))
        d.text((a + 46, b + 11), t, font=font(18), fill=INK, anchor="lm")
    y += 6 * 32 + 26
    head("Size")
    present = 430 * 550 / 1e6
    land = 0.0
    e = coast(L)
    land = abs(np.dot(e[:, 0], np.roll(e[:, 1], 1)) - np.dot(e[:, 1], np.roll(e[:, 0], 1))) / 2e6
    roads = sum(q["long"] for q in S["edges"]) / 1000
    for t in ("%.0f square kilometres of land, today %.2f" % (land, present), "%d km of roads and alleys, %d buildings" % (roads, len(B["plots"])), "The red frame is the whole world of today."):
        d.text((x, y), t, font=font(18), fill=INK)
        y += 28
    y += 24
    d.line((x + 4, y, x + 504, y), fill=INK, width=3)
    for i, t in ((0, "0"), (250, "500 m"), (500, "1 km")):
        d.line((x + 4 + i, y - 8, x + 4 + i, y + 8), fill=INK, width=3)
        d.text((x + 4 + i, y + 24), t, font=font(16), fill=INK, anchor="mm")
    # North, which is the way of the qibla.
    cx, cy = x + 480, 2470
    d.polygon([(cx, cy - 64), (cx + 15, cy), (cx, cy - 12), (cx - 15, cy)], fill=C("4a2430"))
    d.polygon([(cx, cy + 46), (cx + 11, cy), (cx, cy - 12), (cx - 11, cy)], fill=BRASS)
    d.text((cx - 34, cy - 30), "North and qibla", font=font(18, "georgiai"), fill=INK, anchor="rm")
    a, b = pt((-352, -228)), pt((228, 560))
    d.rectangle((pad + a[0], pad + a[1], pad + b[0], pad + b[1]), outline=C("b3202c"), width=3)
    near = Image.open(os.path.join(DOCS, "bigger_world_map_near.png"))
    y += 62
    head("Closer in")
    small = near.crop((620, 0, 2080, 1010)).resize((side - 10, int((side - 10) * 1010 / 1460)), Image.LANCZOS)
    out.paste(small, (x, y))
    d.rectangle((x, y, x + small.width, y + small.height), outline=INK, width=2)
    os.makedirs(DOCS, exist_ok=True)
    out.save(os.path.join(DOCS, "bigger_world_map.png"), optimize=True)
    print("map", out.size)

def for_game():
    """What scripts/ui/map_art.gd needs: the painted land, once for all and once finer where one can walk now, and the signs."""
    home = os.path.normpath(os.path.join(HERE, "..", "..", "godot_project"))
    out = os.path.join(home, "assets", "ready", "map")
    os.makedirs(out, exist_ok=True)
    near_view = [-480, -760, 480, 440]
    paint(L["frame"], 0.4).save(os.path.join(out, "land.webp"), quality=86)
    paint(near_view, 2.0).save(os.path.join(out, "land_near.webp"), quality=86)
    signs = {u: USES[u] for u in USES}
    for m in L["landmarks"]:
        signs.setdefault(m["icon"], (SIGHTS[m["icon"]], m["icon"]))
    signs["train"], signs["plane"] = ("city", "Station"), ("city", "Airport")
    size, cols = 128, 8
    sheet = Image.new("RGBA", (size * cols, size * math.ceil(len(signs) / cols)), (0, 0, 0, 0))
    places = {}
    for i, (what, (family, text)) in enumerate(signs.items()):
        icon(sheet, (i % cols + 0.5) * size, (i // cols + 0.5) * size, 48, what, family, True)
        places[what] = [i % cols, i // cols, "%02x%02x%02x" % NEW_FAMILY[family], text]
    sheet.save(os.path.join(out, "signs.webp"), lossless=True)
    flat = lambda line: [[round(float(p[0]), 1), round(float(p[1]), 1)] for p in line]
    data = {"about": "Made by tools/world/draw_map.py for scripts/ui/map_art.gd.", "land": L["frame"], "near": near_view, "sign_size": size, "signs": places,
        "shores": [flat(coast(L))] + [flat(smooth(i["outline"], True)) for i in L["islands"]],
        "rails": [flat(smooth(r_["points"], False, 7.0)) for r_ in L["rails"] if not r_.get("present")], "ferries": [flat(smooth(f["points"], False, 26.0)) for f in L["ferries"]]}
    with open(os.path.join(home, "data", "world", "map.json"), "w", encoding="utf-8") as f:
        json.dump(data, f, separators=(",", ":"))
    print("for the game", len(signs), "signs")

def near_map():
    view, scale = (-520, -820, 780, 80), 1.6
    im = draw(view, scale, True)
    pt = lambda p: ((p[0] - view[0]) * scale, (p[1] - view[1]) * scale)
    for x, z, w, dd, h, yaw, use, di, tone in B["plots"]:
        if use in USES and view[0] < x < view[2] and view[1] < z < view[3]:
            icon(im, *pt((x, z)), 9.5, use, USES[use][0])
    for p, what, fam in (((19, -17), "masjid", "faith"), ((-18, -14), "home", "sight"), ((13, 12), "grocer", "shop"), ((20, -66), "clinic", "care"), ((-63, -20), "school", "learn"), ((63, -60), "fuel", "car"), ((63, 17), "market", "shop"), ((166, -165), "police", "city"), ((107, -57), "bank", "city"), ((20, -118), "clinic", "care"), ((20, -186), "school", "learn"), ((-167, -154), "masjid", "faith"), ((-44, -150), "market", "shop")):
        icon(im, *pt(p), 9.5, what if what != "home" else "gate", fam)
    for s in L["stations"]:
        icon(im, *pt(s["at"]), 13, "train", "city")
    done = {}
    for e in S["edges"]:
        if e["name"] and e["kind"] in ("street", "avenue", "motorway") and e["long"] > (70 if e["kind"] == "street" else 100) and all(math.dist(e["line"][0], q) > 330 for q in done.get(e["name"], [])):
            line = np.array(e["line"], float)
            i = len(line) // 2
            m = (line[i - 1] + line[i]) / 2
            if not (view[0] + 60 < m[0] < view[2] - 60 and view[1] + 30 < m[1] < view[3] - 30):
                continue
            done.setdefault(e["name"], []).append(e["line"][0])
            t = line[i] - line[i - 1]
            ang = -math.degrees(math.atan2(t[1], t[0]))
            ang = (ang + 90) % 180 - 90
            f = font(17 if e["kind"] == "street" else 21, "georgia")
            box = f.getbbox(e["name"], stroke_width=3)
            t_ = Image.new("RGBA", (box[2] + 12, box[3] + 12), (0, 0, 0, 0))
            ImageDraw.Draw(t_).text((6, 4), e["name"], font=f, fill=C("6a5238") + (255,), stroke_width=3, stroke_fill=CREAM + (255,))
            t_ = t_.rotate(ang, expand=True, resample=Image.BICUBIC)
            x, y = pt(m)
            im.paste(t_, (int(x - t_.width / 2), int(y - t_.height / 2)), t_)
    for i, p in (("Crescent Heights", (40, -455)), ("Old Medina", (-445, -470)), ("Noor Quarter", (0, 45)), ("Glass Bay", (610, -420)), ("Station Quarter", (350, -30))):
        label(im, *pt(p), i.upper(), 30, C("4a2430"), face="georgiab", thick=5)
    im.save(os.path.join(DOCS, "bigger_world_map_near.png"), optimize=True)
    print("near", im.size)

if __name__ == "__main__":
    which = sys.argv[1:] or ["main", "near", "game"]
    if "game" in which:
        for_game()
    if "near" in which:
        near_map()
    if "main" in which:  # It shows a piece of the other one.
        main_map()
