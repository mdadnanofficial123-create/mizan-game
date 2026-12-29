"""Clothes that do not tear when somebody moves: evens out how the bones pull at each piece of clothing.

python tools/people_weights.py [adult_m child_f ...]

Where neighbouring corners of a cloth follow different bones (one the left thigh, one the right), a deep pose pulls them apart into spikes
and holes. An apron or vest lay partly inside the shirt. Here the pull may change only so fast along the cloth, as stretching cloth would share it out. Reads assets/ready/people/<body>.glb and
writes only the changed corners to assets/ready/people/<body>_pull.bin, which scripts/world/character_look.gd lays over the model. <body>_hid.bin says which corners
of a cloth lie beneath another cloth. The models stay as humans.py made them; run this again after it."""
import json, os, struct, sys
import numpy as np
HOME = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../godot_project/assets/ready/people/")
BODIES = [k + s for k in ("child", "young_adult", "adult", "elder") for s in ("_m", "_f")]
# How much the pull may change in one metre of cloth (2 is from one bone wholly to another): 2 / 12 is a change within 17 cm.
HEADS = tuple("head_" + k for k in "abcdef")
FAST = {"scarf": 16.0, **dict.fromkeys(("kurta", "abaya", "thobe", "kurta_trim", "thobe_trim", "apron", "vest", "vest_trim"), 12.0), **dict.fromkeys(("wool", "jeans", "suit_trousers", "overalls", "shorts"), 16.0),
    **dict.fromkeys(("shirt", "tee", "polo", "sweater", "jacket", "jacket_shirt", "suit", "suit_shirt", "overalls_tee"), 20.0)}
# Worn over something else: laid over all of these, and pulled along by them.
OVER = {**dict.fromkeys(("apron",), ("kurta", "tee", "polo", "shirt", "sweater", "wool", "jeans")), "vest": ("kurta", "tee", "polo", "shirt", "sweater"), "vest_trim": ("vest",)}
ROOM = {"apron": .012, "vest": .012, "vest_trim": .007}  # Metres between the two.
# What is worn beneath what. Where a cloth lies wholly beneath another it is not drawn: nothing can come through that is not there, and there is less to draw.
TOPS = ("shirt", "tee", "polo", "sweater", "jacket", "suit", "overalls_tee", "jacket_shirt", "suit_shirt"); LEGS = ("wool", "jeans", "suit_trousers"); GOWNS = ("abaya", "thobe", "kurta")
COVERS = {**dict.fromkeys(GOWNS, LEGS), **dict.fromkeys(("shirt", "tee", "polo", "sweater", "jacket", "suit"), LEGS), "jacket": LEGS + ("jacket_shirt",), "suit": LEGS + ("suit_shirt",), "overalls": ("overalls_tee",),
    "vest": TOPS + GOWNS, "apron": TOPS + GOWNS + LEGS + ("overalls",), "scarf": TOPS + GOWNS + HEADS + ("kurta_trim", "thobe_trim")}  # The order is that of COVERS in character_look.gd.
TYPES = {5126: "<f4", 5121: "u1", 5123: "<u2", 5125: "<u4"}; WIDTH = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}

def layers(path):
    d = open(path, "rb").read(); n = struct.unpack("<I", d[12:16])[0]; j = json.loads(d[20:20 + n]); start = 28 + n
    def read(i):
        a = j["accessors"][i]; b = j["bufferViews"][a["bufferView"]]; k = WIDTH[a["type"]]
        return np.frombuffer(d, TYPES[a["componentType"]], a["count"] * k, start + b.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, k)
    for node in j["nodes"]:
        if (node["name"] in FAST or node["name"] in HEADS) and "mesh" in node:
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

def arms(path):
    """Which bones are arms: a sleeve beside the body is not something an apron lies on."""
    d = open(path, "rb").read(); n = struct.unpack("<I", d[12:16])[0]; j = json.loads(d[20:20 + n])
    return [i for i, k in enumerate(j["skins"][0]["joints"]) if any(w in j["nodes"][k]["name"].lower() for w in ("upper_arm", "forearm", "hand", "finger", "thumb", "index", "middle", "ring", "pinky"))]

def skin_of(under, arm):
    """Points spread over the outer side of all that lies beneath: place, way out, pull."""
    P, N, W = [], [], []
    for at, w, f in under:
        f = f[w[f][:, :, arm].sum(2).mean(1) < .45]; t = at[f]; n = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]); size = np.linalg.norm(n, axis=1); f, t, n = f[size > 1e-9], t[size > 1e-9], (n / np.maximum(size, 1e-12)[:, None])[size > 1e-9]
        for k in ((1/3, 1/3, 1/3), (.8, .1, .1), (.1, .8, .1), (.1, .1, .8), (.45, .45, .1), (.1, .45, .45), (.45, .1, .45)):
            k = np.array(k); P.append((t * k[:, None]).sum(1)); N.append(n); W.append((w[f] * k[:, None]).sum(1))
    P, N, W = map(np.concatenate, (P, N, W)); out = N[:, 0] * P[:, 0] + N[:, 2] * (P[:, 2] - .02) + N[:, 1] * .12 * (P[:, 1] > P[:, 1].max() * .88) > 0
    return P[out], N[out], W[out]

def hung(P, room):
    """How far out a cloth hangs, seen from the middle of the body: rows from low to high, one for each way (degrees from the front).
    It spans from leg to leg and falls straight from the belly."""
    ways = np.radians(np.arange(-180, 180, 3)); rows = np.arange(P[:, 1].min(), P[:, 1].max(), .01); r = np.zeros((len(rows), len(ways)))
    for i, y in enumerate(rows):
        q = P[np.abs(P[:, 1] - y) < .012][:, [0, 2]] - [0, .02]
        if len(q) < 3: continue
        # The hull: the furthest reach of all lines that touch the points from outside.
        turn = np.radians(np.arange(0, 360, 3)); reach = (q @ np.stack([np.sin(turn), np.cos(turn)])).max(0) + room; c = np.cos(ways[:, None] - turn[None]); r[i] = np.where(c > .05, reach[None] / np.maximum(c, .05), 9).min(1)
    for i in range(len(rows) - 2, -1, -1): r[i] = np.maximum(r[i], r[i + 1] - .0015)
    pad = np.pad(r, ((3, 3), (0, 0)), mode="edge"); return ways, rows, np.maximum(r, sum(pad[k:k + len(rows)] for k in range(7)) / 7)

def drape(at, group, P, room):
    """The sheet, pocket and belt of an apron, laid round the body: what was a place to the side becomes a way round it."""
    ways, rows, r = hung(P, room); out = at.copy()
    for i in np.nonzero(group)[0]:
        x, y, z = at[i]; row = r[int(np.clip(round((y - rows[0]) / .01), 0, len(rows) - 1))]
        if group[i] == 2: way = np.arctan2(x, z - .02)
        else:  # As long a way round as it was wide.
            arc = np.concatenate([[0], np.cumsum(np.radians(3) * row[60:119])]); way = np.sign(x) * np.interp(abs(x), arc, ways[60:120])
        far = np.interp(way, ways, row, period=2 * np.pi) + (.004 if group[i] > 1 else 0); out[i] = [np.sin(way) * far, y, .02 + np.cos(way) * far]
    return out

def lift(at, faces, P, N, room):
    """Pushes a cloth straight off what lies beneath, only where it is too near."""
    a, b = np.concatenate([faces[:, [0, 1]], faces[:, [1, 2]], faces[:, [2, 0]]]).T; many = np.maximum(np.bincount(a, minlength=len(at)) + np.bincount(b, minlength=len(at)), 1)[:, None]; at = at.copy()
    for turn in range(6):
        move = np.zeros_like(at)
        for i, p in enumerate(at):
            d = np.linalg.norm(P - p, axis=1); k = np.argsort(d)[:12]
            if d[k[0]] > .05: continue
            w = np.exp(-(d[k] / max(d[k[0]], .006)) ** 2); n = (N[k] * w[:, None]).sum(0); n /= max(np.linalg.norm(n), 1e-9); lack = room - ((p - P[k]) * n).sum(1).min(); move[i] = n * np.clip(lack, 0, .03)
        for _ in range(2):  # No dents: the corners beside one that moved go along.
            near = np.zeros_like(at); np.add.at(near, a, move[b]); np.add.at(near, b, move[a]); near /= many; more = np.linalg.norm(near, axis=1) > np.linalg.norm(move, axis=1); move[more] = near[more]
        at += move
        if np.linalg.norm(move, axis=1).max() < .001: break
    return at

def pull_of(at, P, W):
    """The pull of what lies beneath each corner."""
    out = np.zeros((len(at), W.shape[1]))
    for i, p in enumerate(at):
        d = np.linalg.norm(P - p, axis=1); w = np.exp(-((d - d.min()) / .02) ** 2); out[i] = (W * w[:, None]).sum(0) / w.sum()
    return out

def four(w):
    top = np.argsort(-w, axis=1)[:, :4]; return top, np.take_along_axis(w, top, 1)

def pieces(n, faces):
    """Which piece each corner belongs to: the lowest corner that hangs together with it."""
    lab = np.arange(n)
    while True:
        new = lab.copy(); low = lab[faces].min(1)
        for k in range(3): np.minimum.at(new, faces[:, k], low)
        if (new == lab).all(): return lab
        lab = new

def round_neck(q, by, P, room):
    """One strap of an apron, as made: ten pairs of corners, from the front to the back. Laid as half a loop round the neck, on top of the collar."""
    order = np.lexsort((q[:, 0], -np.round(q[:, 2], 3))); n = len(q) // 2; m = np.sign(q[:, 0].mean()); size = (P[:, 1].max() - P[:, 1].min()) / 1.5
    half = np.ptp(q[order[:2], 0]) / 2; start = q[order[:2]].mean(0) + by; r = .078 * size; mid = 0.0
    turn = np.radians(np.linspace(112, -4, n - 3)); loop = np.stack([m * np.sin(turn) * r, turn * 0, mid - np.cos(turn) * r], 1)
    for p in loop:  # As high as the highest cloth just there.
        near = np.hypot(P[:, 0] - p[0], P[:, 2] - p[2]) < .013 * size; near &= P[:, 1] > P[:, 1].max() - .12 * size
        p[1] = P[near][:, 1].max() if near.any() else np.nan
    ok = ~np.isnan(loop[:, 1]); loop[:, 1] = np.interp(np.arange(len(loop)), np.nonzero(ok)[0], loop[ok, 1]) + room * .5
    for _ in range(2): loop[1:-1, 1] = np.maximum(loop[1:-1, 1], (loop[:-2, 1] + loop[2:, 1]) / 2)
    front = [start + (loop[0] - start) * t for t in (0, .36, .70)]; path = np.array(front + list(loop))
    out = np.concatenate([np.tile([m, 0., 0.], (3, 1)), np.stack([m * np.sin(turn) * .8, turn * 0 - .6, -np.cos(turn) * .8], 1)]); out[2] = (out[1] + out[3]) / 2; out /= np.linalg.norm(out, axis=1)[:, None]
    new = q.copy()
    for k in range(n): new[order[2 * k]], new[order[2 * k + 1]] = path[k] - out[k] * m * half, path[k] + out[k] * m * half
    return new

def lay_over(name, at, faces, under, arm):
    room = ROOM[name]; P, N, W = skin_of(under, arm)
    if name == "apron":
        lab = pieces(len(at), faces); group = np.zeros(len(at), int); strap = []; sheet = None
        for l in sorted(np.unique(lab), key=lambda l: -(lab == l).sum()):  # The sheet is the largest; the belt goes all the way round; the straps go over the shoulders.
            k = lab == l
            if sheet is None: sheet = k; group[k] = 1
            elif at[k][:, 2].min() < -.03 and np.ptp(at[k][:, 1]) < .06: group[k] = 2
            elif np.ptp(at[k][:, 1]) > .12 and at[k][:, 1].min() > at[sheet][:, 1].max() - .02: strap.append(k)
            else: group[k] = 3
        new = drape(at, group, P, room)
        for k in strap:  # Each begins at its corner of the sheet, goes over the shoulder and meets the other behind the neck.
            i = np.nonzero(k)[0]; first = i[np.argmin(at[i][:, 1])]; corner = np.nonzero(sheet)[0][np.argmin(np.linalg.norm(at[sheet] - at[first], axis=1))]
            new[i] = round_neck(at[i], new[corner] - at[corner], P, room)
        # Behind, the belt lies in the small of the back, as it was made; only in front it lies on the sheet.
        back = (group == 2) & (np.abs(np.arctan2(at[:, 0], at[:, 2] - .02)) > 1.25); new[back] = at[back]; group[back] = 0
        rest = group == 0; new[rest] = lift(new, faces, P, N, room * .6)[rest]
        return new, pull_of(new, P, W)
    new = lift(at, faces, P, N, room); return new, pull_of(new, P, W)

def straight(at):
    """A long gown no wider in its last hand's breadth than just above it."""
    at = at.copy(); low, high = at[:, 1].min(), at[:, 1].max(); tall = high - low; x, z = at[:, 0], at[:, 2] - .02; way = np.arctan2(x, z); r = np.hypot(x, z)
    ref = (at[:, 1] > low + .20 * tall) & (at[:, 1] < low + .30 * tall); ways = np.radians(np.arange(-180, 180, 10)); wide = []
    for w in ways:
        near = ref & (np.abs(np.angle(np.exp(1j * (way - w)))) < .22); wide.append(np.percentile(r[near], 85) if near.any() else np.nan)
    wide = np.array(wide); wide = np.where(np.isnan(wide), np.nanmean(wide), wide); most = np.interp(way, ways, wide, period=2 * np.pi) * 1.03
    k = np.clip((low + .22 * tall - at[:, 1]) / (.05 * tall), 0, 1); to = np.where(r > most, most + (r - most) * .12, r); s = 1 + (to / np.maximum(r, 1e-6) - 1) * k
    at[:, 0] = x * s; at[:, 2] = .02 + z * s; return at

def rays(o, d, tri, far):
    """Whether each ray meets a face within `far`, from either side."""
    hit = np.zeros(len(o), bool); a, e1, e2 = tri[:, 0], tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0]; mid = tri.mean(1); wide = np.linalg.norm(tri - mid[:, None], axis=2).max(1)
    for i in range(len(o)):
        k = np.linalg.norm(mid - o[i] - d[i] * far / 2, axis=1) < far / 2 + wide
        if not k.any(): continue
        p = np.cross(d[i], e2[k]); det = (e1[k] * p).sum(1); det = np.where(np.abs(det) < 1e-12, 1e-12, det); t = o[i] - a[k]; u = (t * p).sum(1) / det; q = np.cross(t, e1[k]); v = (q @ d[i]) / det; w = (e2[k] * q).sum(1) / det
        hit[i] = ((u >= -.001) & (v >= -.001) & (u + v <= 1.001) & (w > -.012) & (w < far)).any()
    return hit

def covered(at, faces, over, over_faces, gown, narrow):
    """Which corners lie beneath a cloth, far enough from its edge that no movement uncovers them."""
    n = np.zeros_like(at); t = at[faces]; c = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0])
    for k in range(3): np.add.at(n, faces[:, k], c)
    n /= np.maximum(np.linalg.norm(n, axis=1), 1e-12)[:, None]
    lab = pieces(len(over), over_faces); over_faces = over_faces[lab[over_faces[:, 0]] == np.bincount(lab).argmax()]  # Without pockets, belts and buttons: their edges uncover nothing.
    e = np.sort(np.concatenate([over_faces[:, [0, 1]], over_faces[:, [1, 2]], over_faces[:, [2, 0]]]), axis=1); e = e[e[:, 0] != e[:, 1]]; e, many = np.unique(e, axis=0, return_counts=True); rim = over[np.unique(e[many == 1])]
    edge = np.array([np.linalg.norm(rim - p, axis=1).min() for p in at]) if len(rim) else np.full(len(at), 9.)
    ok = edge > np.where(gown & (at[:, 1] < at[:, 1].max() * .8), .06, .022 if narrow else .035); tri = over[over_faces]
    side = np.cross(n, [0, 1, 0]); side /= np.maximum(np.linalg.norm(side, axis=1), 1e-9)[:, None]; up = np.cross(side, n)
    def fan(n, side, up, ok):
        ok = ok.copy()
        for a, b in np.array(((0, 0), (.6, 0), (-.6, 0), (0, .6), (0, -.6))) * (.4 if narrow else 1):  # An apron and a scarf end at the sides.
            i = np.nonzero(ok)[0]
            if not len(i): break
            d = n[i] + side[i] * a + up[i] * b; ok[i] = rays(at[i], d / np.linalg.norm(d, axis=1)[:, None], tri, .16 if not gown else .30)
        return ok
    out = fan(n, side, up, ok)
    if gown:  # The inner side of a leg looks at the other leg: a gown closes round both.
        w = at * [1, 0, 1] - [0, 0, .02]; w /= np.maximum(np.linalg.norm(w, axis=1), 1e-9)[:, None]; out |= fan(w, np.cross(w, [0, 1, 0]), np.tile([0., .3, 0], (len(at), 1)), ok & ~out)
    return out

def main(bodies):
    for body in bodies:
        out, told = [], []
        all_ = {l[0]: l[1:] for l in layers(HOME + body + ".glb")}; most = max(l[1].max() for l in all_.values()) + 1; arm = arms(HOME + body + ".glb")
        def full(name):
            at, bones, weights, _ = all_[name]; w = np.zeros((len(at), most))
            for k in range(4): np.add.at(w, (np.arange(len(at)), bones[:, k]), weights[:, k])
            return at, w
        final = {n: l[0] for n, l in all_.items()}  # Where the corners lie in the end.
        for name in GOWNS:  # The hem hangs straight down. The simulation left it standing out like a bell.
            if name in all_: final[name] = straight(all_[name][0])
        for name, (at, bones, weights, faces) in sorted(all_.items(), key=lambda l: list(OVER).index(l[0]) + 1 if l[0] in OVER else 0):
            if name in HEADS: continue
            moved = final[name]
            if name in OVER:
                place, which = np.unique(np.round(at, 4), axis=0, return_inverse=True); which = which.reshape(-1); f = which[faces]
                place, w = lay_over(name, place, f, [(*full(u), all_[u][3]) for u in OVER[name] if u in all_], arm)
                moved = place[which]; final[name] = moved; bones = np.argsort(-w, axis=1)[:, :4]; weights = np.take_along_axis(w, bones, 1); weights /= weights.sum(1, keepdims=True); bones, weights = bones[which], weights[which]
            which, was, now = even(at, bones, weights, faces, FAST[name])
            if name in GOWNS + ("vest",): all_[name] = (moved, *four(now[which]), faces)  # What lies over it is pulled along as it is in the end.
            at, first = np.unique(at, axis=0, return_index=True); which = which[first]
            moved = moved[first]; new = (np.abs(now - was).sum(1) > .02)[which] | (name in OVER) | (np.linalg.norm(moved - at, axis=1) > .001)
            if not new.any(): continue
            now = now[which]
            top = np.argsort(-now[new], axis=1)[:, :4]; share = np.take_along_axis(now[new], top, 1)
            tag = name.encode().ljust(16, b"\0")
            out.append(tag + struct.pack("<I", int(new.sum())) + at[new].astype("<f4").tobytes() + moved[new].astype("<f4").tobytes() + top.astype("<i4").tobytes() + share.astype("<f4").tobytes())
            told.append("%s %d/%d" % (name, new.sum(), len(at)))
        open(HOME + body + "_pull.bin", "wb").write(b"".join(out)); print(body, ", ".join(told))
        out, told, whole = [], [], {l[0]: l[1:] for l in layers(HOME + body + ".glb")}
        for name in whole:
            mask = np.zeros(len(whole[name][0]), "<u4"); place, first, which = np.unique(np.round(whole[name][0], 4), axis=0, return_index=True, return_inverse=True); which = which.reshape(-1)
            for bit, (over, under) in enumerate(COVERS.items()):
                if name in under and over in whole:
                    o, back = np.unique(np.round(final[over], 4), axis=0, return_inverse=True); hid = covered(final[name][first], which[whole[name][3]], o, back.reshape(-1)[whole[over][3]], over in GOWNS, over in ("apron", "scarf")); mask |= (hid[which].astype("<u4") << bit); told.append("%s<%s %d%%" % (name, over, hid.mean() * 100))
            if mask.any(): at, first = np.unique(whole[name][0], axis=0, return_index=True); k = mask[first] > 0; out.append(name.encode().ljust(16, b"\0") + struct.pack("<I", int(k.sum())) + at[k].astype("<f4").tobytes() + mask[first][k].tobytes())
        open(HOME + body + "_hid.bin", "wb").write(b"".join(out)); print(body, "covered:", ", ".join(told))
main(sys.argv[1:] or BODIES)
