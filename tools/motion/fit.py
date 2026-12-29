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


def body(m, tpose, askew=True):
    """What the recording says about a body, free of its skeleton. tpose: "rest" or the number of the frame with the T-pose.
    askew: whether the head may have been measured askew. Not where somebody looks down all the time."""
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
    # The markers of the head are often put on askew. Over a whole recording people look ahead, so that is taken as straight.
    upright = chest[:, 1, 1] > 0.85
    if askew and upright.sum() > 0.5 * m.fps:
        q = quat(np.swapaxes(chest[upright], 1, 2) @ head[upright])
        askew = mat(np.median(q * np.sign(q[:, 3:]), 0))
        b["askew"] = float(np.degrees(np.arccos(np.clip((np.trace(askew) - 1) / 2, -1, 1))))
        head = head @ askew.T
    neck = between(chest, head, 0.4)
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
    b.update(finer(m, at0, at, turned, b))
    return b


def finer(m, at0, at, turned, b):
    """What the clips of the game leave out and the bodies in Blender take (tools/blender/onto_body.py): the middle of the back and the
    neck as measured, the collar bones, every finger, and where the hands are. The turns are told from what they hang on, so that they
    stay right when the bearing is changed later."""
    small = skeletons.finer(m.names)
    ix, out = skeletons.find(m.names), {}
    back = lambda v: np.swapaxes(v, 1, 2)
    if "middle" in small:
        out["bend"] = back(b["spine"]) @ turned(small["middle"])
    if "nape" in small:
        out["nape"] = back(b["neck"]) @ turned(small["nape"])
    for s in SIDES:
        m_ = 1.0 if s == "L" else -1.0
        if "collar." + s in small:
            c = back(b["chest"]) @ turned(small["collar." + s])
            low = np.einsum("nji,nj->ni", b["chest"], b["up." + s])[:, 1] < -0.85  # The arm hangs: that is how our bodies are modelled.
            measured = np.trace(c, axis1=1, axis2=2).min() < 2.9997  # In all of CMU the joint is there but was never measured.
            if measured and low.sum() > 5:
                q = quat(c[low])
                c = c @ mat(np.median(q * np.sign(q @ q[0])[:, None], 0)).T
            if measured:
                out["collar." + s] = c
        hand = turned(ix["hand." + s])
        grip = []
        for finger in ("index", "middle", "ring", "pinky", "thumb"):
            chain = [small.get("%s%d.%s" % (finger, i, s)) for i in (1, 2, 3)]
            if None in chain:
                break
            before = hand
            for bone in chain:
                now = turned(bone)
                own = back(before) @ now
                if finger == "thumb":  # How far each joint is bent, whichever way.
                    grip.append(np.arccos(np.clip((np.trace(own, axis1=1, axis2=2) - 1) / 2, -1, 1)))
                else:  # The hand lies flat with the palm down in the pose it is measured from. Bent is towards the palm.
                    grip.append(np.arctan2(-own[:, 1, 0] * m_, own[:, 0, 0]))
                before = now
        if len(grip) == 15:
            out["grip." + s] = np.stack(grip, 1)
        thumb = [small.get("thumb%d.%s" % (i, s)) for i in (2, 3, 4)]
        if None not in thumb and "middle2." + s in small:
            # The last two bones of the thumb, told along the hand, towards the side of the thumb and out of the palm.
            axes = np.stack([b["hand." + s], np.cross(b["palm." + s], b["hand." + s]) * m_, b["palm." + s]], 1)
            out["thumb." + s] = np.concatenate([np.einsum("nij,nj->ni", axes, unit(at[:, thumb[i + 1]] - at[:, thumb[i]])) for i in (0, 1)], 1)
            # The middle of the grip: between the second joint of the middle finger and the last of the thumb.
            mid = (at[:, small["middle2." + s]] + at[:, thumb[1]]) / 2
            out["touch." + s] = np.einsum("nji,nj->ni", b["pelvis"], mid - b["hips"])
        # Where the wrist is: seen from the hips, from the head, and how high over the ground.
        wrist = at[:, ix["hand." + s]]
        out["wrist." + s] = np.einsum("nji,nj->ni", b["pelvis"], wrist - b["hips"])
        out["face." + s] = np.einsum("nji,nj->ni", b["head"], wrist - at[:, ix["head"]])
        out["high." + s] = wrist[:, 1:2]
    out["apart"] = np.einsum("nji,nj->ni", b["chest"], at[:, ix["hand.R"]] - at[:, ix["hand.L"]])
    return out


def frames(b):
    return len(b["hips"])


def turns_in(b):
    """Every turn there is. The last four are told from what they hang on, so whoever turns the whole person leaves them alone."""
    return TRUNK + ["foot.L", "foot.R"] + [k for k in ("bend", "nape", "collar.L", "collar.R") if k in b]


def rest_in(b):
    """Numbers that only have to be led over the seam of a loop."""
    return [k for k in ("grip.L", "grip.R", "thumb.L", "thumb.R", "touch.L", "touch.R", "wrist.L", "wrist.R", "face.L", "face.R", "high.L", "high.R", "apart") if k in b]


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
        elif v.ndim == 1 or k[:4] in ("grip", "high", "thum"):
            out[to] = v
        elif k == "apart":  # From the left hand to the right one: seen in the mirror it goes the other way.
            out[to] = -(v @ flip)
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
        b[k] = unit(soft(b[k], s * (b.get("shaky", 2) if k[:4] in ("hand", "palm") else 1)))
    for k in rest_in(b):
        b[k] = soft(b[k], s)
    for k in ("hips", "ankle.L", "ankle.R"):
        b[k] = soft(b[k], s)


# --- Feet ---------------------------------------------------------------------------------------------------------

def foot_parts(turn):
    """The way a foot points, as an angle, and how far its toes are down (above 0) or up.
    Told by the axis across the foot: a runner's foot points straight down and further, where its front says nothing."""
    across, front = turn[:, :, 0], turn[:, :, 2]
    yaw = np.arctan2(-across[:, 2], across[:, 0])
    ahead = front[:, 0] * np.sin(yaw) + front[:, 2] * np.cos(yaw)
    return np.unwrap(yaw), np.arctan2(-front[:, 1], ahead)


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


def treads(b):
    """For somebody on stairs: takes the steps out from under the feet. What is left of a foot's height is how far it is over the
    step it goes to or comes from, and the hips are as high as over level ground. The game puts the real steps back under it."""
    fps, under = b["fps"], []
    for s in SIDES:
        place = b["ankle." + s] - pivot(b["foot." + s], b["shape." + s])
        spans = runs(stands(place, fps, 0.45, 1e9))
        high = np.zeros(len(place))
        for i, j in spans:
            high[i:j] = np.median(place[i:j, 1])
        for i, j in runs(~stands(place, fps, 0.45, 1e9)):
            a = high[i - 1] if i > 0 else high[min(j, len(high) - 1)]
            z = high[j] if j < len(high) else a
            # The edge of the step lies not far before the toes of the foot that leaves it.
            on = np.linalg.norm((place[i:j] - place[max(i - 1, 0)])[:, [0, 2]], axis=1) / max(np.linalg.norm((place[min(j, len(place) - 1)] - place[max(i - 1, 0)])[[0, 2]]), 0.05)
            high[i:j] = a + (z - a) * smooth((np.maximum.accumulate(on) - 0.15) / 0.40)
        b["ankle." + s] = b["ankle." + s] - np.outer(high, UP)
        under.append(high)
    b["hips"] = b["hips"] - np.outer(soft(np.mean(under, 0)[:, None], 0.16 * fps)[:, 0], UP)


def feet(b, r):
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
                off = np.degrees(np.arccos(np.clip((np.trace(usual) - 1) / 2, -1, 1)))
                b["crooked"] = max(b.get("crooked", 0.0), float(off))
                if off < 30:
                    b["foot." + s] = turn @ usual.T
    slid = []
    for s in SIDES:
        key = "stand." + s
        place, turn, down = b[key], b["foot." + s], b["down." + s]
        yaw, _ = foot_parts(turn)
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
    return float(max(slid)) if slid else 0.0


# --- Where it goes ---------------------------------------------------------------------------------------------------

def turn_all(b, by):
    """Turns the whole recording about the upright axis."""
    t = yaw_turn(by)
    for k in TRUNK + ["foot.L", "foot.R"]:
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


def close(b, ramps, goal=None):
    """Makes the last frame the same as the first (or as the first of `goal`), a little in every frame.
    ramps: for each foot, when it may move."""
    n = frames(b)
    goal = goal or b
    line = np.linspace(0, 1, n)
    for k in turns_in(b):
        w = ramps[k[-1]] if k.startswith("foot") else line
        b[k] = b[k] @ part(np.tile(b[k][-1].T @ goal[k][0], (n, 1, 1)), w)
    for k in arrows_in(b):
        b[k] = unit(b[k] + np.outer(line, goal[k][0] - b[k][-1]))
    b["hips"] = b["hips"] + np.outer(line, goal["hips"][0] - b["hips"][-1])
    for s in SIDES:
        b["stand." + s] = b["stand." + s] + np.outer(ramps[s], goal["stand." + s][0] - b["stand." + s][-1])


def when_free(b, t):
    """For each foot a ramp from 0 to 1 that rises only while the foot is in the air."""
    out = {}
    for s in SIDES:
        free = np.concatenate([[0.0], np.cumsum(~b["down." + s][1:])])
        out[s] = free / free[-1] if free[-1] > 0 else t
    return out


def join(a, b):
    """b after a. The first frame of b is the last of a."""
    return {k: (np.concatenate([v, b[k][1:]]) if isinstance(v, np.ndarray) and not k.startswith("shape") else v) for k, v in a.items()}


def one_step(b):
    """For a recording so short that no foot lands twice: one step, and the same step mirrored after it."""
    left, right = ([i for i, _ in runs(b["down." + s]) if i > 0] for s in SIDES)
    ways = [(i, j, False) for i in left for j in right if 0.17 * b["fps"] < j - i < 1.1 * b["fps"]]
    ways += [(i, j, True) for i in right for j in left if 0.17 * b["fps"] < j - i < 1.1 * b["fps"]]
    if not ways:
        raise ValueError("no two landings were found")
    i, j, other = min(ways, key=lambda w: w[1] - w[0])
    if other:
        b = mirror(b)
    b = cut(dict(b), i, j + 1)
    turn_all(b, -yaw_of(b["hips"][-1] - b["hips"][0]))
    shift(b, np.array([(b["hips"][0][0] + b["hips"][-1][0]) / 2, 0, 0]))
    far = np.array([0, 0, b["stand.R"][-1][2] - b["stand.L"][0][2]])
    ahead = mirror(b)
    shift(ahead, -far)
    close(b, when_free(b, np.linspace(0, 1, frames(b))), ahead)
    second = mirror(b)
    shift(second, -far)
    return join(b, second)


def gait(b):
    """One pair of steps that comes round again, on the spot, from the moment the left heel lands."""
    fps = b["fps"]
    lands = [i for i, _ in runs(b["down.L"]) if i > 0]
    if len(lands) < 2:
        others = [i for i, _ in runs(b["down.R"]) if i > 0]
        if len(others) > 1:
            b, lands = mirror(b), others
        else:
            b = one_step(b)
            lands = [0, frames(b) - 1]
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
    ramps = when_free(c, t)
    turn_all(c, -yaw_of(trip))
    close(c, ramps)
    middle = np.array([np.mean([np.mean(c["stand." + s][c["down." + s]][:, 0]) for s in SIDES]), 0, c["hips"][:, 2].mean()])
    shift(c, middle)
    return c, {"trip": float(np.linalg.norm(trip)), "seconds": (j - i) / fps, "seam": float(seam)}


def whole(b):
    """A recording that is one round of steps already, as those of Mixamo are, whichever way the person leans or walks. Whoever walks
    backwards in it comes out walking ahead, and the game plays it the other way round."""
    settle(b, "mean")
    if b["hips"][-1][2] < b["hips"][0][2]:
        b = {k: v[::-1].copy() if isinstance(v, np.ndarray) and len(v) == frames(b) else v for k, v in b.items()}
    n = frames(b)
    t = np.linspace(0, 1, n)
    trip = (b["hips"][-1] - b["hips"][0]) * np.array([1, 0, 1])
    for k in ("hips", "stand.L", "stand.R"):
        b[k] = b[k] - np.outer(t, trip)
    close(b, {q: t for q in SIDES})
    shift(b, np.array([b["hips"][:, 0].mean(), 0, b["hips"][:, 2].mean()]))
    return b, {"trip": float(abs(trip[2])), "seconds": (n - 1) / b["fps"], "seam": 0.0}


def loop(b, least, most, still):
    """A stretch whose end looks like its beginning, faded into it."""
    fps = b["fps"]
    step = max(1, int(fps / 15))
    fade = int(min(0.5, least / 4) * fps)
    look = shape_of(b, step)
    v = np.gradient(look, axis=0) * 0.4 * 15
    look = np.concatenate([look, v], 1)
    a, z = int(least * fps / step), int(most * fps / step)
    best = (1e9, 0, 0)
    back = int(np.ceil(fade / step))
    spots = np.concatenate([b["stand.L"], b["stand.R"]], 1)[::step]
    for i in range(back, len(look) - a):
        if still:
            # Only as far as both feet stay where they are.
            off = np.abs(spots[i - back:i + z] - spots[i - back]).max(1) > still
            z_now = min(z, (int(np.argmax(off)) if off.any() else len(off)) - back)
            if z_now <= a:
                continue
        else:
            z_now = z
        d = np.linalg.norm(look[i + a:i + z_now] - look[i], axis=1) - 0.0005 * np.arange(len(look[i + a:i + z_now]))
        if not len(d):
            continue
        k = int(np.argmin(d))
        if d[k] < best[0]:
            best = (d[k], i * step, (i + a + k) * step)
    seam, i, j = best
    if j == 0:
        raise ValueError("no stretch of %.1f s for a loop" % least)
    c, before = cut(b, i, j + 1), cut(b, i - fade, i + 1)
    k = smooth(np.linspace(0, 1, fade + 1))
    for key in turns_in(b):
        c[key][-fade - 1:] = between(c[key][-fade - 1:], before[key], k)
    for key in arrows_in(b):
        c[key][-fade - 1:] = unit(c[key][-fade - 1:] * (1 - k)[:, None] + before[key] * k[:, None])
    for key in ["hips", "stand.L", "stand.R"] + rest_in(b):
        c[key][-fade - 1:] = c[key][-fade - 1:] * (1 - k)[:, None] + before[key] * k[:, None]
    if still:
        for s in SIDES:
            c["stand." + s] = np.tile(np.median(c["stand." + s], 0) * [1, 0, 1], (frames(c), 1))
            c["foot." + s] = yaw_turn(np.full(frames(c), np.median(foot_parts(c["foot." + s])[0])))
            c["down." + s] = np.ones(frames(c), bool)
    return c, {"seconds": (j - i) / fps, "seam": float(seam)}


def crank(b, steps=32):
    """One turn of the cranks of somebody who cycles, the left pedal on top at the beginning. The mean of all whole turns of the
    stretch, each stretched to the same angle of the crank: what a turn has of chance goes out, what the body does every time stays."""
    ball = b["ankle.L"] + np.einsum("fab,b->fa", b["foot.L"], np.array([0, -b["shape.L"][0], b["shape.L"][1]]))
    y, z = ball[:, 1], ball[:, 2]
    a = np.unwrap(np.arctan2(z - (z.max() + z.min()) / 2, y - (y.max() + y.min()) / 2))
    if a[-1] < a[0]:
        raise ValueError("the crank turns backwards")
    first, last = int(np.ceil(a[0] / (2 * np.pi))), int(np.floor(a[-1] / (2 * np.pi)))
    if last - first < 2:
        raise ValueError("fewer than two whole turns")
    a = np.maximum.accumulate(a) + np.arange(len(a)) * 1e-9
    t = np.interp(2 * np.pi * (first + np.arange((last - first) * steps) / steps), a, np.arange(len(a)))
    i = np.minimum(t.astype(int), len(a) - 2)
    k = t - i

    def mean(v):
        v = v[i] * (1 - k)[:, None] + v[i + 1] * k[:, None]
        v = v.reshape(last - first, steps, -1).mean(0)
        return np.concatenate([v, v[:1]])
    out = {q: v for q, v in b.items() if q.startswith("shape") or not isinstance(v, np.ndarray)}
    for q in turns_in(b):
        v = quat(b[q])
        out[q] = mat(unit(mean(v * np.sign(v @ v[0])[:, None])))
    for q in arrows_in(b):
        out[q] = unit(mean(b[q]))
    for q in ("hips", "stand.L", "stand.R", "ankle.L", "ankle.R"):
        out[q] = mean(b[q])
    for s in SIDES:
        out["down." + s] = np.zeros(steps + 1, bool)
    seconds = float(t[-1] - t[0]) / b["fps"] / (last - first - 1.0 / steps)
    return out, {"seconds": seconds, "turns": last - first}


def tilt(pitch, yaw, roll):
    """Degrees: forward, to the left, and leaning to the right."""
    x, y, z = np.radians([pitch, yaw, roll])
    rx = np.array([[1, 0, 0], [0, np.cos(x), -np.sin(x)], [0, np.sin(x), np.cos(x)]])
    ry = np.array([[np.cos(y), 0, np.sin(y)], [0, 1, 0], [-np.sin(y), 0, np.cos(y)]])
    rz = np.array([[np.cos(z), -np.sin(z), 0], [np.sin(z), np.cos(z), 0], [0, 0, 1]])
    return ry @ rx @ rz


# How somebody stands: upright, the weight on both feet a little apart, the hips level and over them, the arms hanging with the
# palms towards the thighs. Until December 2026 the weight was on the right leg and that hip pushed out, which looked like
# posing (user, 28 December 2026). Lengths in legs.
ALL = {
    "pelvis": tilt(1, 0, 0), "spine": tilt(-1, 0, 0), "chest": tilt(0, 0, 0), "neck": tilt(3, 0, 0), "head": tilt(0, 0, 0),
    "stand.L": [0.140, 0, 0.022], "stand.R": [-0.140, 0, -0.018], "yaw.L": 13, "yaw.R": -11, "hips": [0.0, 0, 0.0],
    "up.L": [0.15, -1, -0.03], "up.R": [-0.15, -1, -0.03], "fore.L": [0.02, -1, 0.17], "fore.R": [-0.02, -1, 0.18],
    "hand.L": [-0.02, -1, 0.16], "hand.R": [0.02, -1, 0.17], "palm.L": [-1, 0.05, -0.30], "palm.R": [1, 0.05, -0.30],
}


# What is different for others (recipe "stance"). Women stand with the feet closer together and the arms nearer; the old are a little bent, in the
# knees too; children stand lightly.
STANCE = {
    "f": {"stand.L": [0.098, 0, 0.016], "stand.R": [-0.098, 0, -0.012], "yaw.L": 9, "yaw.R": -8, "up.L": [0.11, -1, -0.02], "up.R": [-0.11, -1, -0.02],
          "fore.L": [0.0, -1, 0.16], "fore.R": [0.0, -1, 0.17]},
    "elder": {"pelvis": tilt(3, 0, 0), "spine": tilt(5, 0, 0), "chest": tilt(9, 0, 0), "neck": tilt(13, 0, 0), "head": tilt(4, 0, 0), "stand.L": [0.135, 0, 0.03],
              "stand.R": [-0.130, 0, -0.02], "yaw.L": 16, "yaw.R": -14, "up.L": [0.13, -1, 0.06], "up.R": [-0.13, -1, 0.05], "fore.L": [-0.02, -1, 0.26], "fore.R": [0.02, -1, 0.27], "leg": 0.978},
    "child": {"stand.L": [0.112, 0, 0.02], "stand.R": [-0.112, 0, -0.015], "yaw.L": 14, "yaw.R": -11, "up.L": [0.17, -1, -0.02], "up.R": [-0.17, -1, -0.03]},
}


def at_ease(b, arms, stance=""):
    """The recorded sway, breath and looks, on the stance above. The recordings of standing people have hips pushed
    forward and bent knees, all of them, which comes from how their skeletons were made and not from the people.
    arms: how much of the recorded movement of the arms is kept."""
    EASE = {**ALL, **STANCE.get(stance, {})}
    n = frames(b)
    for k in TRUNK:
        q = quat(b[k])
        usual = mat(unit(np.mean(q * np.sign(np.sum(q * q[0], -1, keepdims=True)), 0)))
        b[k] = b[k] @ usual.T @ EASE[k]
    for k in arrows_in(b):
        if k.startswith("knee"):
            a = np.radians(EASE["yaw." + k[-1]])
            b[k] = np.tile([np.sin(a), 0, np.cos(a)], (n, 1))
            continue
        if arms is True:  # The arms are what this clip is about.
            continue
        usual, want = unit(np.mean(b[k], 0)), unit(np.array(EASE[k], float))
        b[k] = unit(want + (b[k] - usual) * arms)
    sway = (b["hips"] - b["hips"].mean(0)) * [1, 0, 0.6]
    b["hips"] = np.array(EASE["hips"], float) + np.clip(sway * [0.5, 1, 1], -0.03, 0.03)
    for s in SIDES:
        b["stand." + s] = np.tile(np.array(EASE["stand." + s], float), (n, 1))
        b["foot." + s] = yaw_turn(np.full(n, np.radians(EASE["yaw." + s])))
    # As high as the leg that carries reaches when it is straight, but not locked.
    joint = b["hips"] + b["pelvis"] @ np.array([-0.105, 0, 0])
    flat = (joint - b["stand.R"])[:, [0, 2]]
    high = b["shape.R"][0] + np.sqrt(EASE.get("leg", 0.991) ** 2 - np.sum(flat ** 2, -1))
    b["hips"][:, 1] = high - (joint - b["hips"])[:, 1]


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


def straight(b):
    """Takes out every turn to the side: at each moment the person is turned about the hips until they face the front."""
    front = soft(b["pelvis"][:, :, 2], 0.05 * b["fps"])
    b["yaw"] = np.unwrap(yaw_of(front)) - yaw_of(front[0])
    t = yaw_turn(-b["yaw"])
    for k in TRUNK + ["foot.L", "foot.R"]:
        b[k] = t @ b[k]
    for k in arrows_in(b):
        b[k] = np.einsum("fab,fb->fa", t, b[k])
    for k in ("stand.L", "stand.R", "ankle.L", "ankle.R"):
        b[k] = np.einsum("fab,fb->fa", t, b[k] - b["hips"]) + b["hips"]


def along(b):
    """Turns everything so that the way from the first to the last frame leads straight ahead, whichever way the person looks."""
    go = b["hips"][-1] - b["hips"][0]
    a = -np.arctan2(go[0], go[2])
    t = np.array([[np.cos(a), 0, np.sin(a)], [0, 1, 0], [-np.sin(a), 0, np.cos(a)]])
    for k in TRUNK + ["foot.L", "foot.R"]:
        b[k] = t @ b[k]
    for k in arrows_in(b) + ["hips", "stand.L", "stand.R", "ankle.L", "ankle.R"]:
        b[k] = b[k] @ t.T
    shift(b, b["hips"][0] * np.array([1, 0, 0]))


def travel(b, r, fps):
    """Takes the way of the body out of the clip, so that the game can move the person itself: over the ground as the
    hips go, and up "flight" (seconds from the start of the clip when the feet leave and touch the ground, falling
    freely between) or "climb" (from the ground up onto where it ends)."""
    n = frames(b)
    hips = b["hips"]
    way = np.zeros((n, 3))
    way[:, 2] = soft(hips[:, 2:3], 0.08 * fps)[:, 0] if r["travel"] != "even" else np.linspace(hips[0, 2], hips[-1, 2], n)
    way[:, 2] -= way[0, 2]
    if "flight" in r:
        t = np.arange(n) / fps
        a, z = r["flight"]
        fall = 9.81 / 0.88  # In legs, as everything here: the files do not say how long theirs are in metres.
        way[:, 1] = np.where((t > a) & (t < z), 0.5 * fall * (t - a) * (z - t), 0.0)
    if r["travel"] == "climb":
        end = r["top"] if "top" in r else max(b["stand." + s][-1, 1] for s in SIDES)
        k = (hips[:, 1] - hips[0, 1]) / (hips[-1, 1] - hips[0, 1])
        way[:, 1] = end * np.maximum.accumulate(np.clip(soft(k[:, None], 0.1 * fps)[:, 0], 0, 1))
        way[-1, 1] = end
    if "hips_to" in r:  # [to the left, ahead]: the hips end where the next clip begins with them. The game moves the
        # person aside by as much, evenly eased over the clip (player.gd, _climb_on).
        ease = smooth(np.linspace(0, 1, n))
        way[:, 2] += ease * (hips[-1, 2] - way[-1, 2] - r["hips_to"][1])
        way[:, 0] -= ease * (r["hips_to"][0] - hips[-1, 0])
    for k in ("hips", "stand.L", "stand.R", "ankle.L", "ankle.R"):
        b[k] = b[k] - way
    b["way"] = way


# --- The whole way ---------------------------------------------------------------------------------------------------

def clip(m, r, tpose):
    """One clip. r is its recipe: kind "gait", "loop" or "once", and what README.md lists."""
    b, facts = clean(m, r, tpose)
    return pack(b, r, facts), facts


def clean(m, r, tpose):
    """The recording made clean, still with everything that was measured."""
    b = body(m, tpose, r.get("askew", True))
    b["shaky"] = r.get("shaky", 2)
    b["frame"] = np.arange(len(m.at) - frames(b), len(m.at), dtype=float)  # Which picture of the recording this is.
    fps = b["fps"] = r.get("fps", b["fps"])
    if "from" in r or "to" in r:
        b = cut(b, int(r.get("from", 0) * fps), int(r["to"] * fps) if "to" in r else frames(b))
    if r.get("backwards"):  # Somebody who climbs down slowly is, the other way round, somebody who climbs up.
        b = {k: v[::-1].copy() if isinstance(v, np.ndarray) and len(v) == frames(b) else v for k, v in b.items()}
    if r.get("mirror"):
        b = mirror(b)
    if "gaze" in r:  # Less looking about: the head stays closer to where the chest points.
        b["head"] = between(b["chest"], b["head"], r["gaze"])
        b["neck"] = between(b["chest"], b["head"], 0.4)
    calm(b, r.get("calm", 0.022))
    kind = r["kind"]
    if kind == "once" and "from" not in r and "to" not in r:
        b = cut(b, *busy(b))
    facts = {}
    if r.get("stairs"):
        treads(b)
    slid = feet(b, r)
    if kind == "gait":
        b, facts = whole(b) if r.get("whole") else gait(b)
        # Whoever goes faster takes longer steps too, so a slower run can stand in for a fast one.
        long = r.get("stretch", 1.0)
        facts["trip"] *= long
        for s in SIDES:
            mid = b["stand." + s][:, 2].mean() if r.get("whole") else 0.0  # Whoever leans has the feet behind, and they stay there.
            b["stand." + s] = (b["stand." + s] - [0, 0, mid]) * [1, 1, long] + [0, 0, mid]
    elif kind == "crank":
        b, facts = crank(b)
        settle(b, "mean")
    elif kind == "loop":
        b, facts = loop(b, r.get("least", 3.0), r.get("most", 9.0), 0.0 if r.get("planted") is False else r.get("still", 0.08))
        settle(b, "mean")
        if "ease" in r:
            at_ease(b, r["ease"], r.get("stance", ""))
    else:
        facts = {"seconds": (frames(b) - 1) / fps / r.get("speed", 1.0)}
        if r.get("straight"):
            straight(b)
        settle(b, r.get("face", "first"))
        facts["hips_first"], facts["hips_last"] = b["hips"][0].copy(), b["hips"][-1].copy()
        if r.get("along"):
            along(b)
        if "travel" in r:
            travel(b, r, fps)
    facts["slid_before"] = slid
    facts.update({k: b[k] for k in ("askew", "crooked") if k in b})
    # Measured again on what comes out, against ground that moves back evenly.
    back = np.outer(np.linspace(0, 1, frames(b)), [0, 0, facts.get("trip", 0.0)])
    facts["slid_after"] = max([float(np.linalg.norm(np.ptp((b["stand." + s] + back)[i:j, ::2], 0)))
                               for s in SIDES for i, j in runs(b["down." + s])] or [0.0])
    facts["sits"] = float(b["hips"][:, 1].mean())
    if "sits" in r:  # How high the hips are on average, in legs: 1 is standing. The feet stay where they are, the knees give.
        b["hips"] = b["hips"] + [0, r["sits"] - facts["sits"], 0]
    bearing(b, r)
    return b, facts


def bearing(b, r):
    """How somebody carries themselves, set right on average while every movement stays as recorded (user, 29 December 2026: less lean in the
    first step, hands and elbows not so close to the body).
    "upright": [pelvis, chest, head] how far they tip forward on average, in degrees. "room": [upper arm, forearm or null] how far each arm
    stands away from the trunk on average. The arms of the recorded people hang close because their markers sit on thin suits."""
    if "upright" in r:
        lean = lambda k: float(np.degrees(np.arctan2(b[k][:, 2, 1], b[k][:, 1, 1])).mean())
        off = {k: want - lean(k) for k, want in zip(("pelvis", "chest", "head"), r["upright"])}
        off["spine"], off["neck"] = (off["pelvis"] + off["chest"]) / 2, (off["chest"] + off["head"]) / 2
        for k, by in off.items():
            b[k] = tilt(by, 0, 0) @ b[k]
    if "hips" in r:
        calm_hips(b, *r["hips"])
    if r.get("even"):  # Both arms alike, half a cycle apart: what one recorded person does with one arm only is not how people walk.
        both(b)
    if "room" in r:
        chest = b["chest"]
        for s in SIDES:
            m = 1.0 if s == "L" else -1.0
            for first, want in zip(("up", "fore"), r["room"]):
                if want is None:
                    continue
                side = lambda v: float(np.degrees(np.arcsin(np.clip(np.einsum("nj,nj->n", v, chest[:, :, 0]) * m, -1, 1))).mean())
                for again in range(3):  # An arm that is held forward goes out less than it is turned.
                    out = chest @ tilt(0, 0, m * (want - side(b[first + "." + s]))) @ np.swapaxes(chest, 1, 2)
                    for q in ("up", "fore", "hand", "palm")[0 if first == "up" else 1:]:
                        b[q + "." + s] = unit(np.einsum("nij,nj->ni", out, b[q + "." + s]))


def calm_hips(b, sway, drop):
    """The hips go no farther to the side than `sway` cm (for a leg of 0.90 m) and tip no more than `drop` degrees, both from one end to the
    other. Smaller movement stays as recorded, larger keeps its shape and is only made smaller. The feet stay where they stand."""
    x = b["hips"][:, 0]
    k = min(1.0, sway / 90.0 / max(np.ptp(x), 1e-6))
    b["hips"] = np.concatenate([(x.mean() + (x - x.mean()) * k)[:, None], b["hips"][:, 1:]], 1)
    p = b["pelvis"]
    tip = np.degrees(np.arcsin(np.clip(p[:, 1, 0], -1, 1)))
    k = min(1.0, drop / max(np.ptp(tip), 1e-6))
    for i in range(len(p)):
        a = np.radians((tip.mean() - tip[i]) * (1 - k))
        f = p[i][:, 2] / np.linalg.norm(p[i][:, 2])
        c = np.array([[0, -f[2], f[1]], [f[2], 0, -f[0]], [-f[1], f[0], 0]])
        p[i] = (np.eye(3) + np.sin(a) * c + (1 - np.cos(a)) * c @ c) @ p[i]
    b["pelvis"] = p


def both(b):
    """The left arm and the right one, seen in the mirror half a cycle later, become their mean. To the side an arm moves half as far
    as recorded, and the palm looks at the thigh."""
    n, chest, other = frames(b), b["chest"], np.array([-1.0, 1.0, 1.0])
    at = lambda v: (np.arange(n) + (n - 1) // 2) % (n - 1)
    seen = {q: [np.einsum("nji,nj->ni", chest, b[q + ".L"]), np.einsum("nji,nj->ni", chest, b[q + ".R"]) * other] for q in ("up", "fore", "hand", "palm")}
    made = {q: unit(l + r_[at(n)]) for q, (l, r_) in seen.items()}
    for q in ("up", "fore", "hand"):
        made[q][:, 0] = made[q][:, 0].mean() + (made[q][:, 0] - made[q][:, 0].mean()) * 0.5
        made[q] = unit(made[q])
    palm = unit(made["palm"] * 0.35 + np.array([-0.98, 0.0, -0.2]) * 0.65)
    made["palm"] = unit(palm - made["hand"] * np.sum(palm * made["hand"], 1, keepdims=True))
    for q, v in made.items():
        v[-1] = v[0]
        b[q + ".L"] = unit(np.einsum("nij,nj->ni", chest, v))
        b[q + ".R"] = unit(np.einsum("nij,nj->ni", chest, v[at(n)] * other))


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
    for q in ("arms", "drop", "room", "time", "curl", "ends", "lead", "not"):
        if q in r:
            out[q] = r[q]
    if "yaw" in b:  # The turn that was taken out, for a game that turns the person itself.
        out["turn"] = [round(float(v), 4) + 0.0 for v in b["yaw"][a] * (1 - k) + b["yaw"][a + 1] * k]
    if "way" in b:
        out["way"] = [round(float(v), 4) + 0.0 for v in mix(b["way"])[:, 1:].ravel()]
    out["rows"] = [round(float(v), 4) + 0.0 for v in rows.ravel()]
    return out
