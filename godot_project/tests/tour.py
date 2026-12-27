"""Ranks the places of tests/tour.gd by flicker and shows the worst ones close up. python tour.py DIR TAG [how many]"""
import sys, glob, json, numpy as np
from PIL import Image, ImageDraw
d, tag, most = sys.argv[1], sys.argv[2], int(sys.argv[3]) if len(sys.argv) > 3 else 8
W, H, N, B = 1280, 720, 8, 80
found = []
for about in sorted(glob.glob(f"{d}/tour_{tag}_*.json")):
    base = about[:-5]; places = json.load(open(about))
    a = np.memmap(base + ".raw", np.uint8, "r")
    if not places: continue
    a = a[:len(places) * N * W * H].reshape(len(places), N, H, W)
    for k, (i, x, z, yaw) in enumerate(places):
        p = a[k].astype(np.int16); one = p[1:-1] - p[:-2]; two = p[1:-1] - p[2:]
        j = np.minimum(abs(one), abs(two)) * (np.sign(one) == np.sign(two)); j = j.mean(0)
        tiles = j.reshape(H // B, B, W // B, B).mean((1, 3)); r, c = np.unravel_index(tiles.argmax(), tiles.shape)
        found.append((float(tiles.max()), float(j.mean()), int(i), x, z, yaw, int(r), int(c), f"{base}_{int(i)}.jpg", j))
found.sort(key=lambda f: -f[0])
rows = []
for f in found[:most]:
    worst, all_, i, x, z, yaw, r, c, jpg, j = f
    print(f"place {i:3d} at {x:.0f},{z:.0f},{yaw:.2f}: worst spot {worst:.2f}, whole picture {all_:.2f}")
    im = Image.open(jpg); y0 = min(max(r * B - 60, 0), H - 200); x0 = min(max(c * B - 135, 0), W - 350); box = (x0, y0, x0 + 350, y0 + 200)
    ImageDraw.Draw(im).rectangle(box, outline=(255, 0, 0), width=3)
    row = Image.new("RGB", (1200, 230)); row.paste(im.resize((409, 230)), (0, 0)); row.paste(Image.open(jpg).crop(box).resize((402, 230)), (409, 0))
    row.paste(Image.fromarray(np.clip(j * 10, 0, 255).astype(np.uint8)).crop(box).resize((389, 230)), (811, 0)); ImageDraw.Draw(row).text((4, 4), f"{i} {worst:.1f}", fill=(255, 0, 0)); rows.append(np.array(row))
if rows: Image.fromarray(np.vstack(rows)).save(f"{d}/tour_{tag}.png")
print(f"{len(found)} places, mean {np.mean([f[1] for f in found]):.3f}")
