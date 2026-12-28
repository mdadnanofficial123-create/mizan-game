"""Finds single pictures that do not fit between their neighbours in a film of movie.sh (AVI of JPEG pictures).
python movie_jumps.py film.avi   A picture is named when it differs from the one before AND the one after, while those two are alike (flicker),
or when a step is far larger than all steps around it (jump, cut)."""
import io, sys
import numpy as np
from PIL import Image

def pictures(path):
    data = open(path, "rb").read(); at = data.find(b"movi")
    while True:
        at = data.find(b"00d", at)
        if at < 0 or data[at + 3:at + 4] not in (b"b", b"c"): 
            if at < 0: return
            at += 3; continue
        size = int.from_bytes(data[at + 4:at + 8], "little"); body = data[at + 8:at + 8 + size]
        if body[:2] != b"\xff\xd8": at += 3; continue
        yield np.asarray(Image.open(io.BytesIO(body)).convert("L").resize((160, 90)), np.float32)
        at += 8 + size

def main(path):
    p = list(pictures(path)); print(f"{len(p)} pictures")
    if len(p) < 5: sys.exit(1)
    step = [0.0] + [float(np.abs(a - b).mean()) for a, b in zip(p, p[1:])]
    found = 0
    for i in range(2, len(p) - 2):
        round_ = sorted(step[max(1, i - 8):i] + step[i + 2:i + 9]); usual = round_[len(round_) // 2] + 0.4
        over = float(np.abs(p[i - 1] - p[i + 1]).mean())
        what = "flicker" if min(step[i], step[i + 1]) > 4 * usual and over < 0.4 * min(step[i], step[i + 1]) else "jump" if step[i] > 8 * usual else ""
        if what: found += 1; print(f"{what} at {i / 60:.2f} s (picture {i}): {step[i]:.1f}, usual {usual:.1f}")
    print(f"{found} moments")

main(sys.argv[1])
