"""Reads one animation of a .glb file into the same arrays as bvh.py, centimetres and all."""
import json
import struct

import numpy as np

from bvh import Motion

KIND = {5126: np.float32, 5123: np.uint16, 5125: np.uint32, 5121: np.uint8}
WIDE = {"SCALAR": 1, "VEC3": 3, "VEC4": 4, "MAT4": 16}
_open = {}


def _load(path):
    if path not in _open:
        with open(path, "rb") as f:
            data = f.read()
        if data[:4] != b"glTF":
            raise ValueError("%s is not a .glb file" % path)
        n = struct.unpack("<I", data[12:16])[0]
        _open[path] = (json.loads(data[20:20 + n]), data[28 + n:])
    return _open[path]


def _numbers(g, raw, i):
    a = g["accessors"][i]
    v = g["bufferViews"][a["bufferView"]]
    start = v.get("byteOffset", 0) + a.get("byteOffset", 0)
    w = WIDE[a["type"]]
    return np.frombuffer(raw, KIND[a["componentType"]], a["count"] * w, start).reshape(a["count"], w).astype(float)


def matrix(q):
    """Turns of quaternions x, y, z, w."""
    x, y, z, w = np.moveaxis(q / np.linalg.norm(q, axis=-1, keepdims=True), -1, 0)
    return np.stack([1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w), 2 * (x * y + z * w), 1 - 2 * (x * x + z * z),
                     2 * (y * z - x * w), 2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)], -1).reshape(q.shape[:-1] + (3, 3))


def names(path):
    g, raw = _load(path)
    return {a["name"]: max(g["accessors"][s["input"]]["max"][0] for s in a["samplers"]) for a in g["animations"]}


def read(path, clip=None, fps=60.0):
    """The turns are measured from the pose the skeleton is bound in (a T-pose or close to one)."""
    g, raw = _load(path)
    skin = g["skins"][0]
    joints = skin["joints"]
    nodes = g["nodes"]
    up = {c: i for i, n in enumerate(nodes) for c in n.get("children", [])}
    chain, order = set(), []  # The joints and what they hang from, parents first.
    for j in joints:
        while j is not None:
            chain.add(j)
            j = up.get(j)
    todo = [j for j in chain if up.get(j) is None]
    while todo:
        j = todo.pop(0)
        order.append(j)
        todo += [c for c in nodes[j].get("children", []) if c in chain]
    anim = next(a for a in g["animations"] if clip in (None, a["name"]))
    ways = {}
    for c in anim["channels"]:
        s = anim["samplers"][c["sampler"]]
        ways[(c["target"]["node"], c["target"]["path"])] = (_numbers(g, raw, s["input"])[:, 0], _numbers(g, raw, s["output"]))
    long = max(t[-1] for t, _ in ways.values())
    when = np.arange(0, int(round(long * fps)) + 1) / fps

    def track(node, path, still):
        if (node, path) not in ways:
            return np.repeat(np.array(still, float)[None], len(when), 0)
        t, v = ways[(node, path)]
        if path == "rotation":  # The short way round.
            v = v.copy()
            for i in range(1, len(v)):
                if v[i] @ v[i - 1] < 0:
                    v[i] = -v[i]
        return np.stack([np.interp(when, t, v[:, k]) for k in range(v.shape[1])], -1)
    bound = {j: np.linalg.inv(m.reshape(4, 4).T) for j, m in zip(joints, _numbers(g, raw, skin["inverseBindMatrices"]))}
    at, turn, scale, rest_at, rest_turn = {}, {}, {}, {}, {}
    for j in order:
        n = nodes[j]
        p = track(j, "translation", n.get("translation", [0, 0, 0]))
        r = matrix(track(j, "rotation", n.get("rotation", [0, 0, 0, 1])))
        s = float(np.mean(n.get("scale", [1, 1, 1])))
        q = up.get(j)
        if q is None:
            at[j], turn[j], scale[j] = p, r, s
        else:
            at[j] = at[q] + scale[q] * np.einsum("fij,fj->fi", turn[q], p)
            turn[j] = turn[q] @ r
            scale[j] = scale[q] * s
        if j in bound:
            m = bound[j]
            rest_at[j] = m[:3, 3]
            rest_turn[j] = m[:3, :3] / np.cbrt(np.linalg.det(m[:3, :3]))
    use = [j for j in order if j in bound]
    m = Motion()
    m.fps = fps
    m.names = [nodes[j]["name"] for j in use]
    m.parent = []
    for j in use:
        q = up.get(j)
        while q is not None and q not in bound:
            q = up.get(q)
        m.parent.append(use.index(q) if q is not None else -1)
    m.offset = np.array([(rest_at[j] - (rest_at[use[p]] if p >= 0 else 0)) * 100 for j, p in zip(use, m.parent)])
    m.at = np.stack([at[j] * 100 for j in use], 1)
    m.turn = np.stack([turn[j] @ rest_turn[j].T for j in use], 1)
    return m
