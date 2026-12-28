"""Clothes that do not tear when somebody moves: evens out how the bones pull at each piece of clothing.

python tools/people_weights.py [adult_m child_f ...]

Where neighbouring corners of a cloth follow different bones (one the left thigh, one the right), a deep pose pulls them apart into spikes
and holes. An apron or vest lay partly inside the shirt. Here the pull may change only so fast along the cloth, as stretching cloth would share it out. Reads assets/ready/people/<body>.glb and
writes only the changed corners to assets/ready/people/<body>_pull.bin, which scripts/world/character_look.gd lays over the model. The models
stay as humans.py made them; run this again after it."""
import json, os, struct, sys
import numpy as np
HOME = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../godot_project/assets/ready/people/")
BODIES = [k + s for k in ("child", "young_adult", "adult", "elder") for s in ("_m", "_f")]
# How much the pull may change in one metre of cloth (2 is from one bone wholly to another): 2 / 12 is a change within 17 cm.
FAST = {**dict.fromkeys(("kurta", "abaya", "thobe", "kurta_trim", "thobe_trim", "apron", "vest", "vest_trim"), 12.0), **dict.fromkeys(("wool", "jeans", "suit_trousers", "overalls", "shorts"), 16.0),
    **dict.fromkeys(("shirt", "tee", "polo", "sweater", "jacket", "jacket_shirt", "suit", "suit_shirt", "overalls_tee"), 20.0)}
# Worn over something else: laid over the outermost of these, and pulled along by them.
OVER = {**dict.fromkeys(("apron",), ("tee", "polo", "shirt", "sweater", "wool", "jeans")), **dict.fromkeys(("vest", "vest_trim"), ("kurta", "tee", "polo", "shirt", "sweater"))}
ROOM = {"apron": .012, "vest": .012, "vest_trim": .016}  # Metres between the two.
TYPES = {5126: "<f4", 5121: "u1", 5123: "<u2", 5125: "<u4"}; WIDTH = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}

def layers(path):
    d = open(path, "rb").read(); n = struct.unpack("<I", d[12:16])[0]; j = json.loads(d[20:20 + n]); start = 28 + n
    def read(i):
        a = j["accessors"][i]; b = j["bufferViews"][a["bufferView"]]; k = WIDTH[a["type"]]
        return np.frombuffer(d, TYPES[a["componentType"]], a["count"] * k, start + b.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, k)
    for node in j["nodes"]:
        if node["name"] in FAST and "mesh" in node:
            p = j["meshes"][node["mesh"]]["primitives"][0]; a = p["attributes"]
            yield node["name"], read(a["POSITION"]), read(a["JOINTS_0"]).astype(int), read(a["WEIGHTS_0"]), read(p["indices"]).reshape(-1, 3).astype(int)

def even(at, bones, weights, faces, fast):
    """Corners in one place count as one. Returns which place each corner is in, and for every place the pull before and after."""
    place, which = np.unique(np.round(at, 4), axis=0, return_inverse=True); which = which.reshape(-1); n = len(place)
    was = np.zeros((n, bones.max() + 1)); many = np.bincount(which, minlength=n)[:, None]
    for k in range(4): np.add.at(was, (which, bones[:, k]), weights[:, k])
    was /= many; was /= was.sum(1, keepdims=True); f = which[faces]
    edges = np.unique(np.sort(np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]), axis=1), axis=0); a, b = edges[edges[:, 0] != edges[:, 1]].T
    most = np.linalg.norm(place[a] - place[b], axis=1) * fast; w = was.copy()
    def ease(w, turns):
        for _ in range(turns):
            d = w[a] - w[b]; gap = np.abs(d).sum(1); over = np.clip(1 - most / np.maximum(gap, 1e-9), 0, 1)
            if over.max() < .02: break
            push = d * over[:, None] * .5; hit = np.bincount(a, over > .001, n) + np.bincount(b, over > .001, n); go = np.zeros_like(w)
            np.add.at(go, a, -push); np.add.at(go, b, push); w = w + go / np.maximum(hit, 1)[:, None] * 1.4
            w = np.clip(w, 0, None); w /= w.sum(1, keepdims=True)
        return w
    w = ease(w, 1500)
    small = np.sort(w, axis=1)[:, [-4]]; w = np.where(w >= small, w, 0); w /= w.sum(1, keepdims=True)  # The graphics card takes four bones a corner.
    return which, was, w

def lay_over(at, weights, faces, under, room):
    """Pushes the corners out from the middle of the body until nothing beneath looks through, and lets the cloth beneath pull at them."""
    low = np.concatenate([u[0] for u in under]); pull = np.concatenate([u[1] for u in under]); ways = lambda p: np.arctan2(p[:, 0], p[:, 2]); far = lambda p: np.hypot(p[:, 0], p[:, 2])
    turn, r, lt, lr, need, share = ways(at), far(at), ways(low), far(low), np.zeros(len(at)), weights.copy()
    for i in range(len(at)):
        aside = np.abs((lt - turn[i] + np.pi) % (2 * np.pi) - np.pi) * np.maximum(r[i], .08); near = np.hypot(aside, low[:, 1] - at[i, 1]); hit = near < .035
        if not hit.any(): continue
        need[i] = max(0, lr[hit].max() + room - r[i]); k = np.exp(-(near[hit] / .015) ** 2) * (lr[hit] > lr[hit].max() - .03); share[i] = (pull[hit] * (k + 1e-9)[:, None]).sum(0) / (k + 1e-9).sum()
    a, b = np.concatenate([faces[:, [0, 1]], faces[:, [1, 2]], faces[:, [2, 0]]]).T; out = np.minimum(need, .16); goal = out.copy()
    for _ in range(12):  # No dents: the corners beside one that moved go along.
        sums = np.bincount(a, out[b], len(at)) + np.bincount(b, out[a], len(at)); out = np.maximum(goal, sums / np.maximum(np.bincount(a, minlength=len(at)) + np.bincount(b, minlength=len(at)), 1))
    way = np.stack([np.sin(turn), 0 * turn, np.cos(turn)], 1); return at + way * out[:, None], share

def main(bodies):
    for body in bodies:
        out, told = [], []
        all_ = {l[0]: l[1:] for l in layers(HOME + body + ".glb")}; most = max(l[1].max() for l in all_.values()) + 1
        def full(name):
            at, bones, weights, _ = all_[name]; w = np.zeros((len(at), most))
            for k in range(4): np.add.at(w, (np.arange(len(at)), bones[:, k]), weights[:, k])
            return at, w
        for name, (at, bones, weights, faces) in all_.items():
            moved = at
            if name in OVER:
                under = []
                for u in OVER[name]:  # Without the sleeves.
                    if u in all_: p, w = full(u); keep = np.abs(p[:, 0]) < .24 * p[:, 1].max() / 1.45; under.append((p[keep], w[keep]))
                place, which = np.unique(np.round(at, 4), axis=0, return_inverse=True); which = which.reshape(-1); w = np.zeros((len(place), most)); w[which] = full(name)[1]
                place, w = lay_over(place, w, which[faces], under, ROOM[name]); moved = place[which]; bones = np.argsort(-w, axis=1)[:, :4]; weights = np.take_along_axis(w, bones, 1); weights /= weights.sum(1, keepdims=True); bones, weights = bones[which], weights[which]
            which, was, now = even(at, bones, weights, faces, FAST[name]); at, first = np.unique(at, axis=0, return_index=True); which = which[first]
            moved = moved[first]; new = (np.abs(now - was).sum(1) > .02)[which] | (name in OVER)
            if not new.any(): continue
            now = now[which]
            top = np.argsort(-now[new], axis=1)[:, :4]; share = np.take_along_axis(now[new], top, 1)
            tag = name.encode().ljust(16, b"\0")
            out.append(tag + struct.pack("<I", int(new.sum())) + at[new].astype("<f4").tobytes() + moved[new].astype("<f4").tobytes() + top.astype("<i4").tobytes() + share.astype("<f4").tobytes())
            told.append("%s %d/%d" % (name, new.sum(), len(at)))
        open(HOME + body + "_pull.bin", "wb").write(b"".join(out)); print(body, ", ".join(told))
main(sys.argv[1:] or BODIES)
