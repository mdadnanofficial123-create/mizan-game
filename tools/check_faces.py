"""Finds faces of a model that look the wrong way, so that one sees through it:  python tools/check_faces.py [files .glb]     (all of assets/ready without a name)
Two faces that share an edge must run along it in opposite directions. If they run the same way, one of them is turned. Prints the area of the
smaller side of each such seam and ends with 1 if a model has more than MOST of it."""
import glob, json, os, struct, sys
from collections import defaultdict
import numpy as np

MOST = 0.0004  # Square metres.
HERE = os.path.dirname(os.path.abspath(__file__))
KIND = {5126: "f4", 5125: "u4", 5123: "u2", 5121: "u1", 5122: "i2", 5120: "i1"}
WIDE = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


def read_uv(f):
    return read(f, True)


def read(f, uv=False):
    b = open(f, "rb").read(); n = struct.unpack("<I", b[12:16])[0]; j = json.loads(b[20:20 + n]); d = b[20 + n + 8:]
    def values(i):
        a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]; c = WIDE[a["type"]]; t = np.dtype("<" + KIND[a["componentType"]])
        at = v.get("byteOffset", 0) + a.get("byteOffset", 0); step = v.get("byteStride", t.itemsize * c)
        return np.ndarray((a["count"], c), t, d, at, (step, t.itemsize)).copy()
    for m in j.get("meshes", []):
        for p in m["primitives"]:
            if p.get("mode", 4) == 4 and "indices" in p:
                out = [m.get("name", "?"), values(p["attributes"]["POSITION"]).astype(float), values(p["indices"]).reshape(-1, 3).astype(int)]
                if uv: out.insert(2, values(p["attributes"]["TEXCOORD_0"]).astype(float) if "TEXCOORD_0" in p["attributes"] else np.zeros((len(out[1]), 2)))
                yield tuple(out)


def turned(v, t):
    """Area of the faces that disagree with most of the piece that they belong to."""
    _, ids = np.unique(np.round(v, 4), axis=0, return_inverse=True); q = ids.reshape(-1)[t]
    good = (q[:, 0] != q[:, 1]) & (q[:, 1] != q[:, 2]) & (q[:, 0] != q[:, 2]); q, t = q[good], t[good]
    area = np.linalg.norm(np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]), axis=1) / 2
    edges = defaultdict(list)
    for i, (a, b, c) in enumerate(q.tolist()):
        for x, y in ((a, b), (b, c), (c, a)): edges[(min(x, y), max(x, y))].append((i, x < y))
    near = defaultdict(list)
    for e in edges.values():
        if len(e) == 2 and e[0][0] != e[1][0]: near[e[0][0]].append((e[1][0], e[0][1] == e[1][1])); near[e[1][0]].append((e[0][0], e[0][1] == e[1][1]))
    side = {}; bad = 0.0; lists = []
    for s in range(len(q)):
        if s in side: continue
        side[s] = 0; todo = [s]; both = [[s], []]
        while todo:
            i = todo.pop()
            for k, against in near[i]:
                if k not in side: side[k] = side[i] ^ int(against); both[side[k]].append(k); todo.append(k)
        less = min(both, key=lambda x: area[x].sum() if x else 0.0)
        if less: bad += area[less].sum(); lists += less
    return bad, len(lists), (np.round(v[t[lists]].reshape(-1, 3).min(0), 2).tolist(), np.round(v[t[lists]].reshape(-1, 3).max(0), 2).tolist()) if lists else None


if __name__ == "__main__":
    files = sys.argv[1:] or sorted(glob.glob(os.path.join(HERE, "../godot_project/assets/ready/**/*.glb"), recursive=True)); wrong = 0
    for f in files:
        for name, v, t in read(f):
            if len(t) > 150000: print("LARGE", os.path.basename(f), name, len(t)); continue
            bad, n, where = turned(v, t)
            if bad > MOST: wrong += 1; print("TURNED %s %s: %d faces, %.4f m2, %s" % (os.path.relpath(f, os.path.join(HERE, "../godot_project/assets/ready")).replace("\\", "/"), name, n, bad, where))
    print("FACES", len(files), "files,", wrong, "pieces with turned faces")
    sys.exit(1 if wrong else 0)
