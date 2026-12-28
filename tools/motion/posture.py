"""How somebody carries themselves in the fitted clips: python posture.py [folder] [clip ...]
Degrees. lean: how far pelvis, chest and head tip forward (mean, most). out: how far the upper arm and the forearm stand away from the trunk to the side (mean of both arms).
swing: how far the upper arm goes back and forth. bend: the elbow."""
import json, sys, os
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__))
def m(q):
    x, y, z, w = (q / np.linalg.norm(q, axis=-1, keepdims=True)).T
    return np.stack([np.stack([1-2*(y*y+z*z), 2*(x*y-z*w), 2*(x*z+y*w)], -1), np.stack([2*(x*y+z*w), 1-2*(x*x+z*z), 2*(y*z-x*w)], -1), np.stack([2*(x*z-y*w), 2*(y*z+x*w), 1-2*(x*x+y*y)], -1)], 1)
def look(path):
    d = json.load(open(path)); r = np.array(d["rows"]).reshape(-1, d["wide"])
    side = (d["wide"] - 23) // 2
    out = {}
    for i, k in ((0, "pelvis"), (2, "chest"), (4, "head")):
        t = m(r[:, 3 + 4 * i:7 + 4 * i]); p = np.degrees(np.arctan2(t[:, 2, 1], t[:, 1, 1])); out[k] = (p.mean(), p.max())
        if k == "chest": chest = t
    away, fore, swing, bend = [], [], [], []
    for s in (0, 1):
        c = 23 + s * side; sg = 1 if s == 0 else -1
        u = np.einsum("nji,nj->ni", chest, r[:, c + 11:c + 14]); f = np.einsum("nji,nj->ni", chest, r[:, c + 14:c + 17])
        away.append(np.degrees(np.arcsin(np.clip(u[:, 0] * sg, -1, 1)))); fore.append(np.degrees(np.arcsin(np.clip(f[:, 0] * sg, -1, 1))))
        swing.append(np.ptp(np.degrees(np.arctan2(u[:, 2], -u[:, 1])))); bend.append(np.degrees(np.arccos(np.clip((u * f).sum(1), -1, 1))))
    return out, np.mean(away), np.min(away), np.mean(fore), np.mean(swing), np.mean(bend)
if __name__ == "__main__":
    a = sys.argv[1:]; folder = a.pop(0) if a and os.path.isdir(a[0]) else os.path.join(HERE, "../../godot_project/assets/ready/motion")
    for k in a or ["stroll", "walk", "brisk", "jog", "run", "go", "stop_l", "halt_l", "idle"]:
        o, w, wm, f, s, b = look(os.path.join(folder, k + ".json"))
        print("%-10s lean pelvis %5.1f chest %5.1f (most %5.1f) head %5.1f   out: upper %5.1f (least %5.1f) fore %5.1f   swing %5.1f  bend %5.1f" % (k, o["pelvis"][0], *o["chest"], o["head"][0], w, wm, f, s, b))
