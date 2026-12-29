"""The map of the island with the approved new Noor Quarter in it, before it is built. python tools/world/noor_on_map.py
Writes docs/island_with_new_noor.png and docs/island_with_new_noor_near.png. The maps of the game and docs/bigger_world_map*.png stay as they are."""
import os, shutil, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); sys.argv = sys.argv[:1]
import noor_new, draw_map as M
from PIL import Image
base, docs = M.draw, M.DOCS


def draw(view, scale, *more, **k):
    im = base(view, scale, *more, **k); p = noor_new.PLAIN
    im.paste(p.resize((round(422 * scale), round(308 * scale)), Image.LANCZOS), (round((-211 - view[0]) * scale), round((-211 - view[1]) * scale)))
    return im


def near(view, scale, names):
    im = draw(view, scale, True); pt = lambda x, z: ((x - view[0]) * scale, (z - view[1]) * scale)
    for x, z, w, d, h, yaw, use, di, tone in M.B["plots"]:
        if use in M.USES and view[0] < x < view[2] and view[1] < z < view[3]: M.icon(im, *pt(x, z), 9.5, use, M.USES[use][0])
    for s in M.L["stations"]: M.icon(im, *pt(*s["at"]), 13, "train", "city")
    for n, x, z in names: M.label(im, *pt(x, z), n, 25, M.C("4a2430"), face="georgiab", thick=4)
    return im


out = os.path.join(docs, "noor_tmp"); os.makedirs(out, exist_ok=True); M.draw, M.DOCS = draw, out
near((-520, -820, 780, 80), 1.6, []).save(os.path.join(out, "bigger_world_map_near.png"))
M.main_map(); os.replace(os.path.join(out, "bigger_world_map.png"), os.path.join(docs, "island_with_new_noor.png")); shutil.rmtree(out)
near((-620, -560, 680, 330), 2.0, [("NOOR QUARTER", 0, -238), ("CRESCENT HEIGHTS", -20, -440), ("OLD MEDINA", -520, -300), ("STATION QUARTER", 390, 60), ("SOUTH BANK", 0, 215)]).save(os.path.join(docs, "island_with_new_noor_near.png"), optimize=True)
