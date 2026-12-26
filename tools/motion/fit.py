"""Turns one recording into one clip that fits every body of the game.

Nothing here knows the size of a body. Lengths are shares of the length of a leg, turns are measured from standing
upright, and a foot is told by the place on the ground where it would stand flat. The game puts its own bones on that
(godot_project/scripts/world/recorded.gd), so new bodies need no new fitting.

Axes as in the game: +Y up, +Z forward, +X the person's left.
"""
import numpy as np

import skeletons
from turns import between, mat, part, quat, soft, soft_turn, unit, yaw_turn

TRUNK = ["pelvis", "spine", "chest", "neck", "head"]
SIDES = ["L", "R"]
UP = np.array([0.0, 1.0, 0.0])


def yaw_of(front):
    return np.arctan2(front[..., 0], front[..., 2])


def smooth(x):
    x = np.clip(x, 0, 1)
    return x * x * (3 - 2 * x)


def body(m, tpose):
    """What the recording says about a body, free of its skeleton. tpose: "rest" or the number of the frame with the T-pose."""
    ix = skeletons.find(m.names)
    if tpose == "rest":
        at0, turn0, first = m.rest_at(), np.tile(np.eye(3), (len(m.names), 1, 1)), 0
    else:
        at0, turn0, first = m.at[tpose], m.turn[tpose], tpose + 1
    across = at0[ix["hip.L"]] - at0[ix["hip.R"]]
    ahead = np.cross(across, UP)
    home = yaw_turn(-yaw_of(ahead))
    p0 = at0 @ home.T
    at = m.at[first:] @ home.T
    turned = lambda bone: home @ m.turn[first:, bone] @ turn0[bone].T @ home.T
    leg = np.mean([np.linalg.norm(p0[ix["hip." + s]] - p0[ix["knee." + s]]) + np.linalg.norm(p0[ix["knee." + s]] - p0[ix["ankle." + s]]) for s in SIDES])
    at, p0 = at / leg, p0 / leg
    b = {"fps": m.fps, "leg": leg}
    b["hips"] = (at[:, ix["hip.L"]] + at[:, ix["hip.R"]]) / 2
    pelvis, chest, head = turned(ix["hips"]), turned(ix["chest"]), turned(ix["head"])
    neck = turned(ix["neck"]) if "neck" in ix else between(chest, head, 0.4)
    b.update(pelvis=pelvis, spine=between(pelvis, chest, 0.5), chest=chest, neck=neck, head=head)
    for s in SIDES:
        side = 1.0 if s == "L" else -1.0
        hip, knee, ankle = (at[:, ix[k + s]] for k in ("hip.", "knee.", "ankle."))
        # The knee points where it bends. A straight leg does not say, so there the thigh does.
        line = unit(ankle - hip)
        off = knee - hip
        off = off - line * np.sum(off * line, -1, keepdims=True)
        bend = np.degrees(np.arccos(np.clip(np.sum(unit(knee - hip) * unit(ankle - knee), -1), -1, 1)))
        w = smooth((bend - 8) / 20)[:, None]
        b["knee." + s] = unit(unit(off) * w + turned(ix["hip." + s])[:, :, 2] * (1 - w))
        foot0 = p0[ix["toe." + s]] - p0[ix["ankle." + s]]
        # The flat foot: how high the ankle is over the sole, and how far the ball and the heel are from it.
        long = np.hypot(foot0[0], foot0[2])
        b["foot." + s] = turned(ix["ankle." + s])
        b["shape." + s] = np.array([max(-foot0[1], 0.02) + 0.02, long, -0.30 * long])  # ankle height, ball, heel
        b["ankle." + s] = ankle
        shoulder, elbow, hand = (at[:, ix[k + s]] for k in ("shoulder.", "elbow.", "hand."))
        b["up." + s] = unit(elbow - shoulder)
        b["fore." + s] = unit(hand - elbow)
        rest = unit(p0[ix["hand." + s]] - p0[ix["elbow." + s]])
        inward = np.array([-side, 0, 0]) if abs(rest[1]) > 0.7 else -UP
        inward = unit(inward - rest * (inward @ rest))
        turn = turned(ix["hand." + s])
        b["hand." + s], b["palm." + s] = turn @ rest, turn @ inward
    return b


def frames(b):
    return len(b["hips"])


def turns_in(b):
    return TRUNK + ["foot.L", "foot.R"]


def arrows_in(b):
    return [k + "." + s for k in ("knee", "up", "fore", "hand", "palm") for s in SIDES]


def cut(b, i, j):
    return {k: (v[i:j] if isinstance(v, np.ndarray) and not k.startswith("shape") else v) for k, v in b.items()}


def mirror(b):
    out = dict(b)
    flip = np.diag([-1.0, 1.0, 1.0])
    other = {"L": "R", "R": "L"}
    for k, v in b.items():
        to = k[:-1] + other[k[-1]] if k[-2:] in (".L", ".R") else k
        if not isinstance(v, np.ndarray) or k.startswith("shape"):
            out[to] = v
        elif v.ndim == 3:
            out[to] = flip @ v @ flip
        else:
            out[to] = v @ flip
    return out


def calm(b, seconds):
    """Takes the tremble of the cameras out. Hands are noisier than the rest."""
    s = seconds * b["fps"]
    for k in turns_in(b):
        b[k] = soft_turn(b[k], s)
    for k in arrows_in(b):
        b[k] = unit(soft(b[k], s * (2 if k[:4] in ("hand", "palm") else 1)))
    for k in ("hips", "ankle.L", "ankle.R"):
        b[k] = soft(b[k], s)


# --- Feet ---------------------------------------------------------------------------------------------------------

def foot_parts(turn):
    """The way a foot points, as an angle, and how far its toes are down (above 0) or up."""
    front = turn[:, :, 2]
    flat = np.hypot(front[:, 0], front[:, 2])
    yaw = np.where(flat > 0.25, yaw_of(front), yaw_of(turn[:, :, 1] * np.sign(-front[:, 1])[:, None]))
    return np.unwrap(yaw), np.arctan2(-front[:, 1], flat)


def pivot(turn, shape):
    """From where the flat foot stands to the ankle, for a foot that stands on its heel or on its ball."""
    yaw, pitch = foot_parts(turn)
    high, ball, heel = shape
    p = np.where((pitch > 0)[:, None], np.array([0, 0, ball]), np.array([0, 0, heel]))
    ankle = np.array([0, high, 0])
    return np.einsum("fab,fb->fa", yaw_turn(yaw), p) + np.einsum("fab,fb->fa", turn, ankle - p)


def runs(on):
    """[first, after last] of every stretch where `on` is true."""
    edge = np.flatnonzero(np.diff(np.concatenate([[0], on.astype(int), [0]])))
    return [list(x) for x in edge.reshape(-1, 2)]


def stands(place, fps, quick, high):
    """When a foot is on the ground: low and slow. Tiny gaps are closed and tiny touches dropped."""
    v = np.linalg.norm(np.gradient(soft(place, 0.012 * fps), axis=0), axis=-1) * fps
    on = (v < quick) & (place[:, 1] < high)
    for a, b in runs(~on):
        if b - a < 0.05 * fps and a > 0 and b < len(on):
            on[a:b] = True
    for a, b in runs(on):
        if b - a < 0.07 * fps:
            on[a:b] = False
    return on


def feet(b, planted, r):
    """Finds the ground and the steps, levels the feet, and holds every foot that is down on one spot."""
    fps = b["fps"]
    pace = np.linalg.norm(np.gradient(soft(b["hips"], 0.1 * fps), axis=0)[:, [0, 2]], axis=-1).mean() * fps
    quick = r.get("quick", max(0.40, 0.22 * pace))
    for again in range(2):
        for s in SIDES:
            b["stand." + s] = b["ankle." + s] - pivot(b["foot." + s], b["shape." + s])
        low = np.minimum(b["stand.L"][:, 1], b["stand.R"][:, 1])
        ground = np.percentile(low, r.get("ground", 15))
        for k in ("stand.L", "stand.R", "ankle.L", "ankle.R", "hips"):
            b[k][:, 1] -= ground
        for s in SIDES:
            b["down." + s] = stands(b["stand." + s], fps, quick, 0.06)
        if again == 0:
            # A foot that rests should lie flat. Recordings are often a few degrees off all the time.
            for s in SIDES:
                turn = b["foot." + s]
                spin = np.linalg.norm(np.gradient(turn, axis=0).reshape(len(turn), -1), axis=-1) * fps
                still = b["down." + s] & (spin < 1.2)
                if still.sum() < 0.08 * fps:
                    continue
                yaw, _ = foot_parts(turn)
                level = np.swapaxes(yaw_turn(yaw), 1, 2) @ turn
                usual = mat(np.median(quat(level[still]) * np.sign(quat(level[still])[:, 3:]), 0))
                if np.degrees(np.arccos(np.clip((np.trace(usual) - 1) / 2, -1, 1))) < 30:
                    b["foot." + s] = turn @ usual.T
    slid = []
    for s in SIDES:
        key = "stand." + s
        place, turn, down = b[key], b["foot." + s], b["down." + s]
        yaw, _ = foot_parts(turn)
        if planted:
            down = b["down." + s] = np.ones(len(down), bool)
        move, twist = np.zeros_like(place), np.zeros(len(place))
        spans = runs(down)
        for i, j in spans:
            slid.append(np.linalg.norm(np.ptp(place[i:j, [0, 2]], 0)))
            spot = np.median(place[i:j], 0)
            spot[1] = 0.0
            move[i:j] = spot - place[i:j]
            twist[i:j] = np.median(yaw[i:j]) - yaw[i:j]
        # In the air the foot goes from one held spot to the next, so the corrections run over into each other.
        for i, j in runs(~down):
            a = i - 1 if i > 0 else None
            c = j if j < len(down) else None
            k = smooth((np.arange(i, j) - i + 1) / (j - i + 1))
            for x in (move, twist):
                begin = x[a] if a is not None else (x[c] if c is not None else x[0] * 0)
                end = x[c] if c is not None else begin
                x[i:j] = begin + np.multiply.outer(k, end - begin)
        b[key] = place + move
        b[key][:, 1] = np.maximum(b[key][:, 1], 0.0)
        b["foot." + s] = yaw_turn(twist) @ turn
        if planted:
            b["foot." + s] = yaw_turn(np.full(len(turn), np.median(yaw)))
    return float(max(slid)) if slid else 0.0


# --- Where it goes ---------------------------------------------------------------------------------------------------

def turn_all(b, by):
    """Turns the whole recording about the upright axis."""
    t = yaw_turn(by)
    for k in turns_in(b):
        b[k] = t @ b[k]
    for k in arrows_in(b) + ["hips", "stand.L", "stand.R"]:
        b[k] = b[k] @ t.T


def shift(b, by):
    for k in ("hips", "stand.L", "stand.R"):
        b[k] = b[k] - by


def shape_of(b, step=1):
    """The pose of every frame as a row of numbers, to compare moments."""
    rows = [b[k][::step].reshape(len(b[k][::step]), -1) for k in ["pelvis", "chest", "head"] + arrows_in(b) if not k.startswith("palm")]
    return np.concatenate(rows + [b["hips"][::step, 1:2] * 4], 1)


def close(b, ramps):
    """Makes the last frame the same as the first, a little in every frame. ramps: for each foot, when it may move."""
    n = frames(b)
    line = np.linspace(0, 1, n)
    for k in turns_in(b):
        w = ramps[k[-1]] if k.startswith("foot") else line
        b[k] = b[k] @ part(np.tile(b[k][-1].T @ b[k][0], (n, 1, 1)), w)
    for k in arrows_in(b):
        b[k] = unit(b[k] + np.outer(line, b[k][0] - b[k][-1]))
    b["hips"] = b["hips"] + np.outer(line, b["hips"][0] - b["hips"][-1])
    for s in SIDES:
        b["stand." + s] = b["stand." + s] + np.outer(ramps[s], b["stand." + s][0] - b["stand." + s][-1])


def gait(b):
    """One pair of steps that comes round again, on the spot, from the moment the left heel lands."""
    fps = b["fps"]
    lands = [i for i, _ in runs(b["down.L"]) if i > 0]
    if len(lands) < 2:
        raise ValueError("no two landings of the left foot were found")
    look = shape_of(b)
    v = np.gradient(look, axis=0) * fps * 0.1
    look = np.concatenate([look, v], 1)
    mid = np.median(np.diff(lands))
    ways = [(np.linalg.norm(look[i] - look[j]) + 4.0 * abs(np.log((j - i) / mid)), i, j) for i, j in zip(lands, lands[1:])
            if 0.35 * fps < j - i < 2.2 * fps]
    if not ways:
        raise ValueError("no pair of steps has a likely length")
    seam, i, j = min(ways)
    c = cut(b, i, j + 1)
    t = np.arange(j - i + 1) / (j - i)
    trip = c["stand.L"][-1] - c["stand.L"][0]
    trip[1] = 0.0
    for k in ("hips", "stand.L", "stand.R"):
        c[k] = c[k] - np.outer(t, trip)
    ramps = {}
    for s in SIDES:
        free = np.concatenate([[0.0], np.cumsum(~c["down." + s][1:])])
        ramps[s] = free / free[-1] if free[-1] > 0 else t
    turn_all(c, -yaw_of(trip))
    close(c, ramps)
    middle = np.array([np.mean([np.mean(c["stand." + s][c["down." + s]][:, 0]) for s in SIDES]), 0, c["hips"][:, 2].mean()])
    shift(c, middle)
    return c, {"trip": float(np.linalg.norm(trip)), "seconds": (j - i) / fps, "seam": float(seam)}


def loop(b, least, most):
    """A stretch whose end looks like its beginning, faded into it."""
    fps = b["fps"]
    step = max(1, int(fps / 15))
    fade = int(min(0.5, least / 4) * fps)
    look = shape_of(b, step)
    v = np.gradient(look, axis=0) * 0.4 * 15
    look = np.concatenate([look, v], 1)
    a, z = int(least * fps / step), int(most * fps / step)
    best = (1e9, 0, 0)
    for i in range(int(np.ceil(fade / step)), len(look) - a):
        d = np.linalg.norm(look[i + a:i + z] - look[i], axis=1) - 0.0005 * np.arange(len(look[i + a:i + z]))
        k = int(np.argmin(d))
        if d[k] < best[0]:
            best = (d[k], i * step, (i + a + k) * step)
    seam, i, j = best
    if j == 0:
        raise ValueError("the recording is too short for a loop of %.1f s" % least)
    c, before = cut(b, i, j + 1), cut(b, i - fade, i + 1)
    k = smooth(np.linspace(0, 1, fade + 1))
    for key in turns_in(b):
        c[key][-fade - 1:] = between(c[key][-fade - 1:], before[key], k)
    for key in arrows_in(b):
        c[key][-fade - 1:] = unit(c[key][-fade - 1:] * (1 - k)[:, None] + before[key] * k[:, None])
    for key in ("hips", "stand.L", "stand.R"):
        c[key][-fade - 1:] = c[key][-fade - 1:] * (1 - k)[:, None] + before[key] * k[:, None]
    return c, {"seconds": (j - i) / fps, "seam": float(seam)}


def busy(b):
    """From just before the first movement to just after the last."""
    fps = b["fps"]
    v = np.linalg.norm(np.gradient(soft(np.concatenate([shape_of(b), b["hips"] * 3], 1), 0.05 * fps), axis=0), axis=1) * fps
    on = np.flatnonzero(v > max(0.25 * np.percentile(v, 90), 0.3))
    pad = int(0.1 * fps)
    return max(0, on[0] - pad), min(len(v), on[-1] + pad)


def settle(b, where):
    """Faces the person forward and puts the feet over the middle, as they are at the start or at the end."""
    i = {"first": 0, "last": -1}.get(where)
    front = b["pelvis"][:, :, 2]
    yaw = yaw_of(front[i]) if i is not None else yaw_of(np.mean(front, 0))
    turn_all(b, -yaw)
    spots = [(b["stand." + s][i] if i is not None else b["stand." + s].mean(0)) for s in SIDES]
    shift(b, (spots[0] + spots[1]) / 2 * np.array([1, 0, 1]))


# --- The whole way ---------------------------------------------------------------------------------------------------

def clip(m, r, tpose):
    """One clip. r is its recipe: kind "gait", "loop" or "once", and what README.md lists."""
    b = body(m, tpose)
    fps = b["fps"]
    if "from" in r or "to" in r:
        b = cut(b, int(r.get("from", 0) * fps), int(r["to"] * fps) if "to" in r else frames(b))
    if r.get("mirror"):
        b = mirror(b)
    calm(b, r.get("calm", 0.022))
    kind = r["kind"]
    if kind == "once" and "from" not in r and "to" not in r:
        b = cut(b, *busy(b))
    facts = {}
    slid = feet(b, r.get("planted", kind == "loop"), r)
    if kind == "gait":
        b, facts = gait(b)
    elif kind == "loop":
        b, facts = loop(b, r.get("least", 3.0), r.get("most", 9.0))
        settle(b, "mean")
    else:
        facts = {"seconds": (frames(b) - 1) / fps}
        settle(b, r.get("face", "first"))
    facts["slid_before"] = slid
    # Measured again on what comes out, against ground that moves back evenly.
    back = np.outer(np.linspace(0, 1, frames(b)), [0, 0, facts.get("trip", 0.0)])
    facts["slid_after"] = max([float(np.linalg.norm(np.ptp((b["stand." + s] + back)[i:j, ::2], 0)))
                               for s in SIDES for i, j in runs(b["down." + s])] or [0.0])
    return pack(b, r, facts), facts


def pack(b, r, facts):
    """Fewer frames, evenly spread, as plain numbers in the order the game reads them."""
    seconds = facts["seconds"]
    count = max(24, int(round(seconds * (40 if r["kind"] == "gait" else 30))))
    n = frames(b)
    x = np.linspace(0, n - 1, count + 1)
    a = np.minimum(x.astype(int), n - 2)
    k = x - a
    mix = lambda v: v[a] * (1 - k)[:, None] + v[a + 1] * k[:, None]
    cols = [mix(b["hips"])]
    for t in TRUNK:
        cols.append(unit(mix(quat(b[t]))))
    for s in SIDES:
        rest = b["down." + s].astype(float)[:, None]
        if r["kind"] != "once":  # What comes after the last frame is the first again.
            rest = soft(np.concatenate([rest[:-1]] * 3), 0.02 * b["fps"])[n - 1:2 * n - 1]
        else:
            rest = soft(rest, 0.02 * b["fps"])
        cols += [mix(b["stand." + s]), unit(mix(quat(b["foot." + s]))), unit(mix(b["knee." + s])), mix(rest)]
        cols += [unit(mix(b[q + "." + s])) for q in ("up", "fore", "hand", "palm")]
    rows = np.concatenate(cols, 1)
    out = {"kind": r["kind"], "seconds": round(seconds, 4), "wide": rows.shape[1]}
    if "trip" in facts:
        out["trip"] = round(facts["trip"], 4)
    # The ankles over the ground when the foot is flat, as the hips are measured from there.
    out["ankle"] = round(float(np.mean([b["shape." + s][0] for s in SIDES])), 4)
    for q in ("arms", "time", "curl", "ends"):
        if q in r:
            out[q] = r[q]
    out["rows"] = [round(float(v), 4) + 0.0 for v in rows.ravel()]
    return out
