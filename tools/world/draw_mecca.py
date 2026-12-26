"""Draws the small map of Mecca in the same look as the island.
python tools/world/draw_mecca.py        Writes docs/mecca_map.png"""
import math, os, random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from draw_map import BRASS, C, CREAM, DOCS, FAMILY, INK, PAPER, USES, font, icon, label
from shape import height, load, noise, smooth

L, S, B = (load("mecca/" + n) for n in ("layout.json", "streets.json", "plots.json"))
X0, Z0, X1, Z1 = L["frame"]
H = L["haram"]
GROUND = {"lodging": C("eadfc9"), "village": C("ecdab6"), "tents": C("e9dcbc")}
ROOF = {"lodging": C("bd9f88"), "village": C("c29c6e"), "tents": C("fbf9f2")}
ZONE = {"mina": C("ecdfba"), "muhassir": C("dcc79b"), "muzdalifah": C("efe0b4"), "uranah": C("dcc79b"), "arafat": C("f0e2b8")}

def land(view, scale):
    """The part `view` with `scale` dots for a metre. Drawn twice as large and made smaller."""
    k = scale * 2
    w, h = int((view[2] - view[0]) * k), int((view[3] - view[1]) * k)
    pt = lambda p: ((p[0] - view[0]) * k, (p[1] - view[1]) * k)
    pts = lambda l: [pt(p) for p in l]
    gx, gz = np.arange(view[0], view[2] + 4, 4.0), np.arange(view[1], view[3] + 4, 4.0)
    tall = height(L, gx[None, :], gz[:, None])
    dz, dx = np.gradient(tall, 4.0)
    up = lambda a: np.array(Image.fromarray(a.astype(np.float32)).resize((w, h), Image.BICUBIC))
    light, tall = up(np.clip(1.0 + (dx + dz) * 0.42, 0.66, 1.2)), up(tall)
    rock = np.clip((tall - 6) / 60, 0, 1)[..., None]
    a = np.array(C("e8d9b4")) * (1 - rock) + np.array(C("c2a988")) * rock
    im = Image.fromarray(a.astype(np.uint8))
    for z in L["zones"]:
        m = Image.new("L", (w, h), 0)
        ImageDraw.Draw(m).polygon(pts(smooth(z["outline"], True)), fill=255)
        im.paste(ZONE[z["id"]], (0, 0), m.filter(ImageFilter.GaussianBlur(5 * k)))
    m = Image.new("L", (w, h), 0)
    town = im.copy()
    for x in L["districts"]:
        ImageDraw.Draw(town).polygon(pts(x["outline"]), fill=GROUND[x["kind"]])
        ImageDraw.Draw(m).polygon(pts(x["outline"]), fill=230)
    im.paste(town, (0, 0), m.filter(ImageFilter.GaussianBlur(8 * k)))
    a = np.array(im) * light[..., None]
    step = np.floor(tall / 15)
    cut = (step != np.roll(step, 1, 0)) | (step != np.roll(step, 1, 1))
    a[cut] = a[cut] * 0.86 + np.array(C("7d5f42")) * 0.14
    im = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))
    d = ImageDraw.Draw(im)
    # Borders of the holy sites, dashed. In the place itself large signs stand on them.
    for z in L["zones"]:
        if z.get("border"):
            line = smooth(z["outline"], True, 3.0)
            for i in range(0, len(line) - 3, 6):
                d.line(pts(line[i:i + 4]), fill=C("1f7a6c"), width=int(3.4 * k))
    # Roads.
    paint = {"track": ("8a6a45", "8a6a45"), "street": ("b3a68f", "fdf8ea"), "avenue": ("a08a62", "fbe3a0"), "highway": ("a9763a", "f7c667"), "walkway": ("6f9c90", "d9efe4")}
    for level in (("track", "street"), ("avenue", "highway"), ("walkway",)):
        for fill in (0, 1):
            for e in S["edges"]:
                if e["kind"] in level:
                    half = (L["road_kinds"][e["kind"]]["half"] + (0 if fill else 1.6)) * k
                    p = pts(e["line"])
                    d.line(p, fill=C(paint[e["kind"]][fill]), width=max(2, int(half * 2)), joint="curve")
                    for x, y in (p[0], p[-1]):
                        d.ellipse((x - half, y - half, x + half, y + half), fill=C(paint[e["kind"]][fill]))
    for r in L["rails"]:
        line = smooth(r["points"], False, 7.0)
        d.line(pts(line), fill=CREAM, width=int(7 * k), joint="curve")
        d.line(pts(line), fill=C("4c4a50"), width=int(2.6 * k), joint="curve")
        for p, q in zip(line[::2], line[1::2]):
            t = (q - p) / max(np.linalg.norm(q - p), 1e-6) * 4.5
            d.line(pts([(p[0] - t[1], p[1] + t[0]), (p[0] + t[1], p[1] - t[0])]), fill=C("4c4a50"), width=int(2 * k))
    # Buildings and tents.
    kinds = {x["id"]: x["kind"] for x in L["districts"]}
    for shadow in (True, False):
        for x, z, pw, pd, ph, yaw, use, di, tone in B["plots"]:
            kind = kinds[B["districts"][di]]
            c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
            off = min(ph * 0.14, 6) if shadow else 0
            q = pts([(x + a * pw / 2 * c + b * pd / 2 * s + off, z - a * pw / 2 * s + b * pd / 2 * c + off) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
            d.polygon(q, fill=C("c3b08c") if shadow else ROOF[kind], outline=None if shadow else tuple(int(v * 0.8) for v in ROOF[kind]))
            if kind == "tents" and not shadow:
                d.line([q[0], q[2]], fill=C("d8d3c2")); d.line([q[1], q[3]], fill=C("d8d3c2"))
    # The Haram: court, mosque, place of tawaf, Safa and Marwa, the Kaaba.
    d.polygon(pts(smooth(L["keep_free"][0]["outline"], True)), fill=C("f1ece0"), outline=C("b9ae98"), width=int(1.5 * k))
    d.polygon(pts([(x + 3, z + 4) for x, z in H["mosque"]]), fill=C("c9bfa9"))
    d.polygon(pts(H["mosque"]), fill=C("d5ccba"), outline=C("8d8069"), width=int(1.6 * k))
    r = H["mataf"]["radius"]
    for more, tone in ((12, "c2b69e"), (0, "fbf9f3")):
        d.ellipse(pt((-r - more, -r - more)) + pt((r + more, r + more)), fill=C(tone))
    for f in (0.42, 0.62, 0.82):
        d.ellipse(pt((-r * f, -r * f)) + pt((r * f, r * f)), outline=C("d9d2c2"), width=max(1, int(0.8 * k)))
    a, b = H["masa"]["safa"], H["masa"]["marwa"]
    d.line(pts([a, b]), fill=C("8d8069"), width=int((H["masa"]["wide"] + 3) * k))
    d.line(pts([a, b]), fill=C("cfe3da"), width=int(H["masa"]["wide"] * k))
    d.line(pts([H["corners"]["black_stone"]["at"], (r, 0.6)]), fill=C("2f8f6a"), width=max(1, int(1.1 * k)))
    hx, hz = H["hijr"]["wall_middle"]
    q = H["hijr"]["radius"]
    line = [(hx + q * math.cos(math.radians(g)), hz + q * math.sin(math.radians(g))) for g in range(140, 311, 10)]
    d.line(pts(line), fill=C("9b917d"), width=max(1, int(1.3 * k)), joint="curve")
    kw, _, kd = H["kaaba"]["size"]
    y = math.radians(H["kaaba"]["yaw"])
    box = lambda f, g: (f * kw / 2 * math.cos(y) + g * kd / 2 * math.sin(y), -f * kw / 2 * math.sin(y) + g * kd / 2 * math.cos(y))
    d.polygon(pts([box(-1, -1), box(1, -1), box(1, 1), box(-1, 1)]), fill=C("1d1b1c"), outline=C("c9a24a"), width=max(1, int(0.9 * k)))
    x, z = H["maqam_ibrahim"]["at"]
    d.ellipse(pt((x - 1.5, z - 1.5)) + pt((x + 1.5, z + 1.5)), fill=C("c9a24a"))
    # The jamarat: three walls on one deck.
    marks = {m["id"]: m["at"] for m in L["landmarks"]}
    d.line(pts([(462, 6), (620, 52)]), fill=C("a79c86"), width=int(27 * k))
    d.line(pts([(462, 6), (620, 52)]), fill=C("ddd5c3"), width=int(24 * k))
    for i in ("aqabah", "wusta", "sughra"):
        x, z = marks[i]
        d.ellipse(pt((x - 9, z - 6)) + pt((x + 9, z + 6)), fill=C("fbf9f3"), outline=C("8d8069"), width=int(1 * k))
        d.line(pts([(x - 4, z - 1), (x + 4, z + 1)]), fill=C("6d6455"), width=int(2.4 * k))
    return im.resize((w // 2, h // 2), Image.LANCZOS)

def main():
    im = land(L["frame"], 1.0)
    pt = lambda p: (p[0] - X0, p[1] - Z0)
    d = ImageDraw.Draw(im)
    for x, z, w, dd, h, yaw, use, di, tone in B["plots"]:
        if use in USES:
            icon(im, *pt((x, z)), 6.5, use, USES[use][0])
    for s in L["stations"]:
        icon(im, *pt(s["at"]), 12, "train", "city")
        label(im, pt(s["at"])[0], pt(s["at"])[1] + 24, s["name"] + ("" if "Station" in s["name"] else " station"), 14, C("33506e"), face="georgiai")
    where = {"aqabah": (-18, -30), "wusta": (12, -34), "sughra": (52, -30), "khayf": (30, 28), "mashar": (0, -26), "namirah": (-98, 0), "rahmah": (0, -30), "nour": (0, -30), "thawr": (0, 28), "tanim_masjid": (0, 27), "hospital": (0, 27), "sacrifice": (0, 26)}
    for m in L["landmarks"]:
        if m["id"] in where:
            x, y = pt(m["at"])
            fam = {"masjid": "faith", "pillar": "faith", "hospital": "care", "craft": "shop"}.get(m["icon"], "sight")
            icon(im, x, y, 9 if m["icon"] == "pillar" else 13, m["icon"], fam)
            label(im, x + where[m["id"]][0], y + where[m["id"]][1], m["name"], 16, C("5a3f34"), face="georgiai")
    label(im, *pt((-5, -118)), "Masjid al-Haram", 19, C("145f57"), face="georgiab")
    label(im, *pt((92, 56)), "Safa", 15, C("145f57"), face="georgiab")
    label(im, *pt((106, -160)), "Marwa", 15, C("145f57"), face="georgiab")
    for i, p in (("ajyad", (120, 205)), ("misfalah", (-215, 395)), ("shubaikah", (-232, -60)), ("jarwal", (-440, -60)), ("hujun", (20, -330)), ("aziziyah", (372, 125)), ("tanim", (-270, -590))):
        label(im, *pt(p), next(x["name"] for x in L["districts"] if x["id"] == i).upper(), 19, C("4a2430"), face="georgiab", thick=4)
    for t, p, s in (("Mina", (770, 118), 34), ("Muzdalifah", (1115, 492), 34), ("Arafat", (1735, 800), 38)):
        label(im, *pt(p), t, s, C("145f57"), face="georgiab", spread=1, thick=4)
    for t, p in (("Wadi Muhassir", (955, 105)), ("Wadi Uranah", (1375, 885)), ("Pilgrims' Way", (1200, 612)), ("North Arafat Road", (1185, 262)), ("South Arafat Road", (1290, 855)), ("Haram Ring Road", (-55, 322)), ("Tan'im Road", (-150, -430))):
        label(im, *pt(p), t, 15, C("7a4a22"), face="georgiai")
    pad, side = 40, 660
    out = Image.new("RGB", (im.width + side + pad * 3, im.height + pad * 2), PAPER)
    out.paste(im, (pad, pad))
    d = ImageDraw.Draw(out)
    d.rectangle((pad - 6, pad - 6, pad + im.width + 5, pad + im.height + 5), outline=INK, width=3)
    d.rectangle((pad - 12, pad - 12, pad + im.width + 11, pad + im.height + 11), outline=BRASS, width=2)
    x, y = pad * 2 + im.width, 40
    d.text((x, y), "Makkah", font=font(52, "georgiab"), fill=C("4a2430"))
    d.text((x, y + 66), "A small map of its own for the pilgrimage. Layout only.", font=font(18, "georgiai"), fill=INK)
    d.rectangle((x, y + 100, x + side - 10, y + 166), fill=C("fbe9e4"), outline=C("b3202c"), width=2)
    d.text((x + 14, y + 110), "Not reviewed. Everything religious here needs review", font=font(19, "georgiab"), fill=C("8c1d27"))
    d.text((x + 14, y + 134), "by a person of knowledge before it is built.", font=font(19, "georgiab"), fill=C("8c1d27"))
    y += 186
    def head(t):
        nonlocal y
        d.text((x, y), t, font=font(23, "georgiab"), fill=C("4a2430"))
        d.line((x, y + 31, x + side - 10, y + 31), fill=BRASS, width=2)
        y += 42
    # The Haram, closer.
    head("Inside the Haram")
    view = (-62, -82, 82, 62)
    sc = 3.6
    near = land(view, sc)
    out.paste(near, (x, y))
    p2 = lambda p: (x + (p[0] - view[0]) * sc, y + (p[1] - view[1]) * sc)
    d.rectangle((x, y, x + near.width, y + near.height), outline=INK, width=2)
    for t, p, to in (("Black Stone corner", (20, 16), (8.4, 1.2)), ("Door", (19, -5.5), (6.6, -1.6)), ("Maqam Ibrahim", (27, -20), (11.7, -11.7)), ("Hijr", (-22, -15), (-11, -9)), ("Kaaba", (-17, 8), (-5, 3)), ("Mataf, place of tawaf", (0, 31), None), ("start of each round", (27, 4), None), ("Sa'i, Safa to Marwa", (56, -30), None)):
        if to:
            d.line((p2(p), p2(to)), fill=C("7a4a22"), width=2)
        label(out, *p2(p), t, 15, C("145f57"), face="georgiab", thick=3)
    pts = [p2((23 * math.cos(math.radians(g)), 23 * math.sin(math.radians(g)))) for g in range(100, 176, 5)][::-1]  # Against the clock.
    d.line(pts, fill=C("2f8f6a"), width=4)
    (ax, ay), (ex, ey) = pts[-2:]
    n = math.hypot(ex - ax, ey - ay)
    ux, uy = (ex - ax) / n, (ey - ay) / n
    d.polygon([(ex + ux * 13, ey + uy * 13), (ex - uy * 9, ey + ux * 9), (ex + uy * 9, ey - ux * 9)], fill=C("2f8f6a"))
    tx = x + near.width + 12
    for i, t in enumerate(("Kaaba in", "its true size,", "the rest", "about 1 : 2.", "", "Arrow: way", "of the tawaf,", "the Kaaba on", "the left.")):
        d.text((tx, y + 6 + i * 22), t, font=font(16, "georgiai"), fill=INK)
    y += near.height + 18
    head("The days of Hajj, order of places")
    for t in ("8th: Mina", "9th: Arafat, from noon until after sunset", "Night of the 10th: Muzdalifah", "10th: Jamrat al-Aqabah, sacrifice, hair, tawaf and sa'i", "11th to 13th: Mina, the three jamarat, small to large", "Before leaving: farewell tawaf"):
        d.ellipse((x + 2, y + 6, x + 12, y + 16), fill=C("1f7a6c"))
        d.text((x + 24, y), t, font=font(17), fill=INK)
        y += 25
    y += 12
    head("Signs")
    rows = [("masjid", "faith", "Masjid"), ("pillar", "faith", "Jamrah"), ("train", "city", "Station"), ("clinic", "care", "Clinic, hospital"), ("pharmacy", "care", "Pharmacy"), ("police", "city", "Police"), ("restaurant", "food", "Food"), ("grocer", "shop", "Grocer"), ("barber", "shop", "Barber"), ("clothes", "shop", "Ihram cloth, clothes"), ("bookshop", "learn", "Books"), ("peak", "sight", "Mountain")]
    for i, (w, f, t) in enumerate(rows):
        a, b = x + 14 + (i % 3) * 216, y + 10 + (i // 3) * 31
        icon(out, a, b, 11, w, f)
        d.text((a + 20, b), t, font=font(16), fill=INK, anchor="lm")
    y += 4 * 31 + 8
    for i, (t, tone, dash) in enumerate((("Pilgrims' Way, on foot", "6f9c90", 0), ("Border of a holy site", "1f7a6c", 1), ("Road", "a9763a", 0), ("Railway", "4c4a50", 0))):
        a, b = x + (i % 2) * 325, y + 10 + (i // 2) * 28
        for n in range(4 if dash else 1):
            d.line((a + n * 16, b, a + (n * 16 + 10 if dash else 58), b), fill=C(tone), width=5)
        d.text((a + 72, b), t, font=font(16), fill=INK, anchor="lm")
    y += 72
    head("Scale")
    for t in ("Between the holy sites 1 : 10, in their real directions.", "The game tells the player that the way is shortened.", "%d buildings and tents, %.0f km of ways" % (len(B["plots"]), sum(e["long"] for e in S["edges"]) / 1000)):
        d.text((x, y), t, font=font(17), fill=INK)
        y += 24
    y += 20
    d.line((x + 4, y, x + 504, y), fill=INK, width=3)
    for i, t in ((0, "0"), (250, "250 m in the game"), (500, "500 m")):
        d.line((x + 4 + i, y - 7, x + 4 + i, y + 7), fill=INK, width=3)
        d.text((x + 4 + i, y + 20), t, font=font(15), fill=INK, anchor="mm")
    cx, cy = x + 600, y - 16
    d.polygon([(cx, cy - 44), (cx + 12, cy), (cx, cy - 8), (cx - 12, cy)], fill=C("4a2430"))
    d.polygon([(cx, cy + 34), (cx + 9, cy), (cx, cy - 8), (cx - 9, cy)], fill=BRASS)
    d.text((cx, cy + 46), "North", font=font(16, "georgiai"), fill=INK, anchor="mm")
    print("panel ends at", y + 40, "of", out.height)
    out.save(os.path.join(DOCS, "mecca_map.png"), optimize=True)
    print("mecca", out.size)

if __name__ == "__main__":
    main()
