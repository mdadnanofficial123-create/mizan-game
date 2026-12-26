"""Numbers for tests/flicker.gd: how much of the picture jumps back and forth. python flicker.py DIR TAG [TAG...]"""
import sys, glob, os, numpy as np
from PIL import Image
d, tags = sys.argv[1], sys.argv[2:]
for tag in tags:
    for f in sorted(glob.glob(f"{d}/fl_{tag}_*_*.raw")):
        a = np.fromfile(f, np.uint8).reshape(-1, 720, 1280).astype(np.int16)
        j = np.minimum(abs(a[1:-1] - a[:-2]), abs(a[1:-1] - a[2:])) * (np.sign(a[1:-1] - a[:-2]) == np.sign(a[1:-1] - a[2:]))
        s = np.diff(a, axis=0); step = abs(s)
        print(f"{os.path.basename(f)[3:-4]:24s} flicker {j.mean()*100:6.2f}  strong pixels {(j > 12).mean()*100:5.2f} %  step {step.mean()*100:7.2f}  biggest step {step.reshape(len(s), -1).mean(1).max()*100:7.2f}")
        Image.fromarray(np.clip(j.mean(0) * 12, 0, 255).astype(np.uint8)).save(f[:-4] + "_map.png")

    f = f"{d}/fl_{tag}_walk.raw"
    if os.path.exists(f):
        a = np.fromfile(f, np.uint8).reshape(-1, 360, 640).astype(np.int16); e = abs(np.diff(a, axis=0)).reshape(len(a) - 1, 18, 20, 32, 20).mean((2, 4)); jumps = []
        for i in range(3, len(e) - 3):  # A tile that changes far more than just before and after: something jumped there.
            if i in (298, 299, 300): continue
            over = e[i] - 1.6 * np.maximum(e[i - 3:i].max(0), e[i + 1:i + 4].max(0)); jumps.append((np.clip(over - 1.5, 0, None).sum(), i))
        print(f"{tag} walk: jumps {sum(j for j, _ in jumps):.0f}, worst:", [(i, round(float(j), 1)) for j, i in sorted(jumps)[::-1][:12]])
        rows = []
        for j, i in sorted(jumps)[::-1][:4]:
            x = a[i]; y = a[i + 1]; rows.append(np.hstack([x, y, np.clip(abs(y - x) * 4, 0, 255)]))
        Image.fromarray(np.vstack(rows).astype(np.uint8)).save(f"{d}/fl_{tag}_jumps.png")
