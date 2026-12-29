"""The map of the island with the approved new Noor Quarter in it, before it is built. python tools/world/noor_on_map.py [all: the whole island too]
Writes docs/island_with_new_noor.png and docs/island_with_new_noor_near.png. The maps of the game and docs/bigger_world_map*.png stay as they are."""
import math, os, random, shutil, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); ARGS, sys.argv = sys.argv[1:], sys.argv[:1]
import noor_new, draw_map as M
import blocks
import roofs as R
from PIL import Image, ImageDraw
base, docs = M.draw, M.DOCS


def draw(view, scale, *more, **k):
    im = base(view, scale, *more, **k); p = noor_new.PLAIN
    im.paste(p.resize((round(422 * scale), round(308 * scale)), Image.LANCZOS), (round((-211 - view[0]) * scale), round((-211 - view[1]) * scale)))
    return im


def near(view, scale, names):
    fine = 2; k = scale * fine; look = random.Random(3); im = base(view, scale, True); im = im.resize((im.width * fine, im.height * fine), Image.LANCZOS); d = ImageDraw.Draw(im)
    pt = lambda x, z: ((x - view[0]) * scale, (z - view[1]) * scale); px = lambda p: ((p[0] - view[0]) * k, (p[1] - view[1]) * k); kinds = {q["id"]: q["kind"] for q in M.L["districts"]}; here = []
    for e in M.S["edges"]:  # Lines on the roads and cars at the kerb; the new quarter brings its own.
        if e["kind"] not in ("street", "avenue", "motorway") or e["district"] == "noor" or not any(view[0] < p[0] < view[2] and view[1] < p[1] < view[3] for p in e["line"]): continue
        R.dashes(d, [px(p) for p in e["line"]], k, "#ffffff" if e["kind"] != "street" else "#d6cdb8", wide=.35)
        for p, q in zip(e["line"], e["line"][1:]):
            if e["kind"] != "motorway" and math.dist(p, q) > 8 and look.random() < .5:
                t, a = look.uniform(.2, .8), math.atan2(q[1] - p[1], q[0] - p[0]); o = M.KINDS[e["kind"]]["half"] - 1.2; s = look.choice((-1, 1)); R.car(d, px((p[0] + (q[0] - p[0]) * t - math.sin(a) * o * s, p[1] + (q[1] - p[1]) * t + math.cos(a) * o * s)), a, k, look.choice(("#c94f43", "#e9e6df", "#3f6f8c", "#5b6066", "#d9a441", "#2f7d6b")))
    for x, z, w, dd, h, yaw, use, di, tone in M.B["plots"]:
        if view[0] - 30 < x < view[2] + 30 and view[1] - 30 < z < view[3] + 30:
            a = -math.radians(yaw); here.append(([px((x + u * w / 2 * math.cos(a) - v * dd / 2 * math.sin(a), z + u * w / 2 * math.sin(a) + v * dd / 2 * math.cos(a))) for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1))], min(h * .22, 14) * k, kinds.get(M.B["districts"][di], "farm"), use, w, dd))
    size = (view[2] - view[0], view[3] - view[1]); allowed, taken = Image.new("L", size, 0), Image.new("L", size, 0); ad, td = ImageDraw.Draw(allowed), ImageDraw.Draw(taken); one = lambda p: (p[0] - view[0], p[1] - view[1])
    for q in M.L["districts"]:
        if q["id"] not in ("noor", "southbank") and q.get("outline"): ad.polygon([one(p) for p in q["outline"]], fill=255)
    td.rectangle([*one((-226, -232)), *one((226, 360))], fill=255); near_by = []
    for e in M.S["edges"]:
        g = M.KINDS[e["kind"]]; r = g["half"] + g["walk"] + 1; line = [one(p) for p in e["line"]]; td.line(line, fill=255, width=round(2 * r), joint="curve"); [td.ellipse([a - r, b - r, a + r, b + r], fill=255) for a, b in line]
    for l in (r for r in M.L["rails"] if not r.get("present")): td.line([one(p) for p in M.smooth(l["points"], False, 7.0)], fill=255, width=16)
    for x, z, w, dd, h, yaw, use, di, tone in M.B["plots"]:
        if view[0] - 30 < x < view[2] + 30 and view[1] - 30 < z < view[3] + 30: td.polygon([one(p) for p in blocks.quad((x, z), w + 1, dd + 1, -math.radians(yaw))], fill=255); near_by.append((x, z, w, dd, h, yaw, kinds.get(M.B["districts"][di], "farm")))
    for q, h, what in blocks.fill(d, px, k, view, allowed, taken, near_by, look): here.append(([px(p) for p in q], h * .22 * k, "industry" if what == "shed" else "midrise", "", 9, 8))
    R.cast(im, R.shades(im.size, [(q, far) for q, far, *_ in here]))
    for q, far, kind, use, w, dd in here: R.roof(d, q, k, R.pick(kind, use, w, dd, look), look)
    p = noor_new.PLAIN; im.paste(p.resize((round(422 * k), round(308 * k)), Image.LANCZOS), tuple(map(round, px((-211, -211))))); im = im.resize((im.width // fine, im.height // fine), Image.LANCZOS)
    for x, z, w, dd, h, yaw, use, di, tone in M.B["plots"]:
        if use in M.USES and use != "masjid" and view[0] < x < view[2] and view[1] < z < view[3]: M.icon(im, *pt(x, z), 9.5, use, M.USES[use][0])
    for s in M.L["stations"]: M.icon(im, *pt(*s["at"]), 13, "train", "city")
    for n, x, z in names: M.label(im, *pt(x, z), n, 38, M.C("4a2430"), face="georgiab", thick=4)
    return im


M.draw = draw
if "all" in ARGS:
    out = os.path.join(docs, "noor_tmp"); os.makedirs(out, exist_ok=True); M.DOCS = out
    near((-520, -820, 780, 80), 1.6, []).save(os.path.join(out, "bigger_world_map_near.png"))
    M.main_map(); os.replace(os.path.join(out, "bigger_world_map.png"), os.path.join(docs, "island_with_new_noor.png")); shutil.rmtree(out)
near((-620, -560, 680, 330), 3.0, [("NOOR QUARTER", 0, -238), ("CRESCENT HEIGHTS", -20, -440), ("OLD MEDINA", -520, -300), ("STATION QUARTER", 390, 60), ("SOUTH BANK", 0, 215)]).save(os.path.join(docs, "island_with_new_noor_near.png"), optimize=True)
