"""The wool trousers have a modelled fly that catches the light like a bump:  python tools/blender/plain_front.py [files]    (all bodies without a name)
Works on the finished models in assets/ready/people, after humans.py. No corner is moved; only the direction that each one shows to the light
follows the cloth to the left and right of the fly."""
import glob, json, os, struct, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.dirname(HERE))
from check_faces import KIND, WIDE


def load(f):
    b = bytearray(open(f, "rb").read()); n = struct.unpack("<I", b[12:16])[0]; return b, json.loads(bytes(b[20:20 + n])), 20 + n + 8


def view(b, j, i, base):
    a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]; t = np.dtype("<" + KIND[a["componentType"]]); c = WIDE[a["type"]]
    return np.ndarray((a["count"], c), t, b, base + v.get("byteOffset", 0) + a.get("byteOffset", 0), (v.get("byteStride", t.itemsize * c), t.itemsize))


def plain(v, n):
    """New directions. Every corner of the fly takes the mean of the cloth within some centimetres, most of all of that beside it."""
    k = v[:, 1].max() / 1.05; p = v.astype(float) / k; x, y, z = p.T  # Measured in bodies whose trousers end at 1.05 m.
    split = y[(np.abs(x) < .009) & (z > .068)].min(); belt = 1.05 - .066
    w = np.clip((.050 - np.abs(x)) / .020, 0, 1) * (z > .04) * np.clip((y - split + .045) / .045, 0, 1) * (y < belt)
    d = n.astype(float); near = np.nonzero((z > .04) & (y > split - .05) & (y < belt - .012) & (np.abs(x) < .12) & (n[:, 2] > -.2))[0]
    far = np.linalg.norm((p[:, None, :2] - p[None, near, :2]) if len(p) < 6000 else 0, axis=2); pull = np.exp(-(far / .022) ** 2) * np.clip((np.abs(x[near]) - .012) / .03, .01, 1)
    for turn in range(4):
        m = pull @ d[near]; m /= np.maximum(np.linalg.norm(m, axis=1), 1e-9)[:, None]; d = d * (1 - w[:, None]) + m * w[:, None]; d /= np.maximum(np.linalg.norm(d, axis=1), 1e-9)[:, None]
    return d, int((w > 0).sum())


if __name__ == "__main__":
    out = os.environ.get("OUT_DIR")
    for f in sys.argv[1:] or sorted(glob.glob(os.path.join(HERE, "../../godot_project/assets/ready/people/*_[mf].glb"))):
        b, j, base = load(f)
        for m in j["meshes"]:
            if m["name"].split(".")[0] == "wool":
                for p in m["primitives"]:
                    v, n = (view(b, j, p["attributes"][i], base) for i in ("POSITION", "NORMAL")); d, many = plain(v, n); n[:] = d
                    print("PLAIN %-20s %3d corners" % (os.path.basename(f), many))
        open(os.path.join(out, os.path.basename(f)) if out else f, "wb").write(b)
