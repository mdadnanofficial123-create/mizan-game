"""Writes motion files by calculation, with the faults that real recordings have, to prove the pipeline without
downloading anything. The skeleton is not ours: other proportions, other names, inches, 120 pictures a second,
a T-pose in the first frame, walking off at an angle, feet that slide and tremble and are held a few degrees wrong.
"""
import os

import numpy as np

from turns import soft, unit, yaw_turn

FPS = 120
INCH = 39.37
HEADING = np.radians(37)
SLIDE, TREMBLE, TILT = 0.035, 0.0015, 5.0  # metres, metres, degrees
WALK = {"seconds": 1.06, "speed": 1.32, "ground": 0.62}
# name, parent, offset in metres in the T-pose
BONES = [("Hips", -1, (0, 0, 0)), ("LeftUpLeg", 0, (0.10, -0.04, 0)), ("LeftLeg", 1, (0, -0.46, 0)), ("LeftFoot", 2, (0, -0.44, 0)), ("LeftToeBase", 3, (0, -0.06, 0.15)),
         ("RightUpLeg", 0, (-0.10, -0.04, 0)), ("RightLeg", 5, (0, -0.46, 0)), ("RightFoot", 6, (0, -0.44, 0)), ("RightToeBase", 7, (0, -0.06, 0.15)),
         ("Spine", 0, (0, 0.12, 0)), ("Spine1", 9, (0, 0.14, 0)), ("Neck", 10, (0, 0.24, 0)), ("Head", 11, (0, 0.10, 0)),
         ("LeftShoulder", 10, (0.03, 0.18, 0)), ("LeftArm", 13, (0.15, 0, 0)), ("LeftForeArm", 14, (0.30, 0, 0)), ("LeftHand", 15, (0.26, 0, 0)),
         ("RightShoulder", 10, (-0.03, 0.18, 0)), ("RightArm", 17, (-0.15, 0, 0)), ("RightForeArm", 18, (-0.30, 0, 0)), ("RightHand", 19, (-0.26, 0, 0))]
NAMES = [b[0] for b in BONES]
ANKLE = 0.08
THIGH, SHIN = 0.46, 0.44


def tip(deg, axis="x"):
    """Turns about X (forward), Y (left) or Z (tilt), one for each frame."""
    a = np.radians(np.asarray(deg, float))
    c, s, o, z = np.cos(a), np.sin(a), np.ones_like(a), np.zeros_like(a)
    rows = {"x": [o, z, z, z, c, -s, z, s, c], "y": [c, z, s, z, o, z, -s, z, c], "z": [c, -s, z, s, c, z, z, z, o]}[axis]
    return np.stack(rows, -1).reshape(a.shape + (3, 3))


def aimed(way, front, rest_way):
    """A bone that points along `way`, its front towards `front`. rest_way: where it points in the T-pose."""
    def frame(y, z):
        y = unit(np.broadcast_to(y, way.shape).astype(float))
        z = np.broadcast_to(z, way.shape).astype(float)
        z = unit(z - y * np.sum(y * z, -1, keepdims=True))
        return np.stack([np.cross(y, z), y, z], -1)
    rest_front = np.array([0, 0, 1.0])
    return frame(way, front) @ np.swapaxes(frame(np.array(rest_way, float), rest_front), 1, 2)


def leg(turn, hips, side, ankle):
    """Thigh and shin that reach from the hip to the ankle, knee to the front."""
    m = 1.0 if side == "Left" else -1.0
    hip = hips + np.einsum("fab,b->fa", turn["Hips"], np.array([0.10 * m, -0.04, 0]))
    d = ankle - hip
    far = np.minimum(np.linalg.norm(d, axis=1), (THIGH + SHIN) * 0.9995)
    n = unit(d)
    c = np.clip((THIGH ** 2 + far ** 2 - SHIN ** 2) / (2 * THIGH * far), -1, 1)
    front = unit(np.array([0, 0, 1.0]) - n * n[:, 2:3])
    a = n * c[:, None] + front * np.sqrt(1 - c * c)[:, None]
    b = unit(n * far[:, None] - a * THIGH)
    turn[side + "UpLeg"] = aimed(a, np.array([0, 0.2, 1.0]), (0, -1, 0))
    turn[side + "Leg"] = aimed(b, np.array([0, 0.2, 1.0]), (0, -1, 0))


def write(path, turn, hips, count):
    """turn: turns in the world of every bone that has any; the others follow the bone above."""
    world = []
    for j, (name, p, _) in enumerate(BONES):
        world.append(turn[name] if name in turn else (world[p] if p >= 0 else np.tile(np.eye(3), (count, 1, 1))))
    out = ["HIERARCHY"]

    def bone(j, deep):
        pad = "\t" * deep
        kids = [k for k, b in enumerate(BONES) if b[1] == j]
        off = np.array(BONES[j][2]) * INCH
        out.append("%s%s %s\n%s{" % (pad, "ROOT" if j == 0 else "JOINT", NAMES[j], pad))
        out.append("%s\tOFFSET %.6f %.6f %.6f" % (pad, *off))
        out.append(pad + ("\tCHANNELS 6 Xposition Yposition Zposition Zrotation Yrotation Xrotation" if j == 0 else "\tCHANNELS 3 Zrotation Yrotation Xrotation"))
        for k in kids:
            bone(k, deep + 1)
        if not kids:
            out.append("%s\tEnd Site\n%s\t{\n%s\t\tOFFSET 0 0 2\n%s\t}" % ((pad,) * 4))
        out.append(pad + "}")
        order.append(j)
    order = []
    bone(0, 0)
    order = []

    def walk(j):
        order.append(j)
        for k, b in enumerate(BONES):
            if b[1] == j:
                walk(k)
    walk(0)
    head = yaw_turn(HEADING)
    cols = []
    for j in order:
        p = BONES[j][1]
        r = head @ world[j] if p < 0 else np.swapaxes(world[p], 1, 2) @ world[j]
        if p < 0:
            cols.append(hips @ head.T * INCH)
        z, y, x = np.arctan2(r[:, 1, 0], r[:, 0, 0]), np.arcsin(np.clip(-r[:, 2, 0], -1, 1)), np.arctan2(r[:, 2, 1], r[:, 2, 2])
        cols.append(np.degrees(np.stack([z, y, x], 1)))
    rows = np.concatenate(cols, 1)
    still = np.zeros((1, rows.shape[1]))
    still[0, 1] = (0.04 + THIGH + SHIN + ANKLE) * INCH
    out.append("MOTION\nFrames: %d\nFrame Time: %.8f" % (count + 1, 1.0 / FPS))
    out += [" ".join("%.4f" % v for v in row) for row in np.concatenate([still, rows])]
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as f:
        f.write("\n".join(out) + "\n")


def arms_down(turn, chest, swing, bend):
    for side, m in (("Left", 1.0), ("Right", -1.0)):
        s = np.radians(-m * swing)
        up = np.stack([0.14 * m * np.ones_like(s), -np.cos(s), np.sin(s)], 1)
        e = s + np.radians(bend + 10 * np.maximum(np.sin(s), 0))
        fore = np.stack([0.02 * m * np.ones_like(s), -np.cos(e), np.sin(e)], 1)
        up, fore = (np.einsum("fab,fb->fa", chest, unit(v)) for v in (up, fore))
        for bone, way in (("Arm", up), ("ForeArm", fore), ("Hand", fore)):
            # In the T-pose the palm looks down. With the arm hanging it looks to the body, so the front (Z) stays ahead.
            turn[side + bone] = aimed(way, np.array([0, 0.3, 1.0]), (m, 0, 0))


def walk(path, noise):
    T, V, down = WALK["seconds"], WALK["speed"], WALK["ground"]
    n = int(6.4 * T * FPS)
    t = np.arange(n) / FPS
    k = t / T
    turn = {}
    side, swing = np.sin(2 * np.pi * k), np.cos(2 * np.pi * k)
    turn["Hips"] = tip(-5 * swing, "y") @ tip(np.full(n, 2.0)) @ tip(-3 * side, "z")
    turn["Spine"] = tip(1 * swing, "y") @ tip(np.full(n, 2.0))
    chest = turn["Spine1"] = tip(5 * swing, "y") @ tip(np.full(n, 3.0)) @ tip(1.5 * side, "z")
    turn["Neck"] = turn["Head"] = tip(1 * swing, "y")
    arms_down(turn, chest, 20 * swing, 14.0)
    ankles, high = {}, []
    for s, m, late in (("Left", 1.0, 0.0), ("Right", -1.0, 0.5)):
        c = np.floor(k - late)
        u = k - late - c
        spot = (c + late) * T * V + 0.50 * down * T * V  # Where the flat foot stands in this step.
        x = (u - down) / (1 - down)
        air = u > down
        s3 = np.clip(x, 0, 1) ** 2 * (3 - 2 * np.clip(x, 0, 1))
        z = spot + np.where(air, s3 * T * V, 0)
        pitch = np.interp(u, [0, 0.10, 0.36, down, 0.72, 0.90, 1.0], [-20, 0, 0, 52, 40, -8, -20])
        lift = np.where(air, 0.045 * np.sin(np.pi * np.clip(x, 0, 1)), 0)
        # The recording's faults: the foot creeps while it is down.
        z = z + np.where(~air, SLIDE * (u / down - 0.5), SLIDE * (0.5 - s3))
        ball, heel = np.array([0, 0.02 - ANKLE, 0.15]), np.array([0, -ANKLE, -0.045])
        r = tip(pitch)
        p = np.where((pitch > 0)[:, None], ball, heel)
        ankle = np.stack([np.full(n, 0.085 * m), ANKLE + lift, z], 1) + p - np.einsum("fab,fb->fa", r, p)
        ankles[s] = ankle
        turn[s + "Foot"] = r @ tip(np.full(n, TILT))
    hips = np.stack([0.018 * side, np.zeros(n), V * t], 1)
    for s in ankles:
        flat = ankles[s][:, 2] - hips[:, 2]
        reach = ankles[s][:, 1] + np.sqrt(np.maximum(((THIGH + SHIN) * 0.985) ** 2 - flat ** 2 - 0.0006, 0.2)) + 0.04
        u = (k - (0 if s == "Left" else 0.5)) % 1
        high.append(np.where(u <= down, reach, 9))
    hips[:, 1] = soft(np.min(high, 0)[:, None], 6)[:, 0] - 0.006
    hips += noise.normal(0, TREMBLE, hips.shape)
    for s in ankles:
        leg(turn, hips, s, ankles[s] + noise.normal(0, TREMBLE, hips.shape))
    write(path, turn, hips, n)


def stand(path, noise, wave):
    """Standing at ease for some seconds with slow sways that never repeat, or waving once with the right arm."""
    n = int((4.5 if wave else 14) * FPS)
    t = np.arange(n) / FPS
    turn = {}
    sway = np.sin(t * 1.31) + 0.5 * np.sin(t * 2.17 + 1)
    turn["Hips"] = tip(1.5 * sway, "z")
    turn["Spine"] = tip(1.0 * np.sin(t * 1.9))
    chest = turn["Spine1"] = tip(1.5 * np.sin(t * 1.9)) @ tip(2 * sway, "y")
    turn["Neck"] = turn["Head"] = tip(6 * np.sin(t * 0.83), "y")
    arms_down(turn, chest, 1.0 * sway, 12.0)
    if wave:
        k = np.clip((t - 1.0) / 0.5, 0, 1) * np.clip((3.4 - t) / 0.5, 0, 1)
        k = (k * k * (3 - 2 * k))[:, None]
        rock = 0.35 * np.sin((t - 1.5) * 9) * k[:, 0]
        up = unit(np.array([-0.14, -1, 0]) * (1 - k) + np.array([-0.8, 0.1, 0.35]) * k)
        fore = unit(np.array([-0.05, -1, 0.2]) * (1 - k) + (np.array([0, 1, 0.15]) + np.stack([rock, 0 * t, 0 * t], 1)) * k)
        for bone, way in (("Arm", up), ("ForeArm", fore), ("Hand", fore)):
            turn["Right" + bone] = aimed(way, np.array([-0.4, 0.2, 1.0]) * (1 - k) + np.array([0, 0.2, 1.0]) * k, (-1, 0, 0))
    hips = np.stack([0.012 * sway, 0.04 + ANKLE + (THIGH + SHIN) * 0.99 - 0.002 * sway, 0 * t], 1) + noise.normal(0, TREMBLE, (n, 3))
    for s, m in (("Left", 1.0), ("Right", -1.0)):
        turn[s + "Foot"] = tip(np.full(n, TILT))
        leg(turn, hips, s, np.array([0.11 * m, ANKLE, 0.02 * m]) + noise.normal(0, TREMBLE, (n, 3)))
    write(path, turn, hips, n)


def make(folder):
    noise = np.random.default_rng(7)
    walk(os.path.join(folder, "synthetic_walk.bvh"), noise)
    stand(os.path.join(folder, "synthetic_stand.bvh"), noise, False)
    stand(os.path.join(folder, "synthetic_wave.bvh"), noise, True)
