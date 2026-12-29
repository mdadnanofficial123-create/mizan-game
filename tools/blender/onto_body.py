"""Puts a cleaned recording onto the real skeleton of one of our bodies and bakes it: trunk with every measured joint, collar bones,
fingers, feet on their place, and hands where they touched something.

blender -b --factory-startup -P tools/blender/onto_body.py -- <job.json>
job: {"raw": folder of the recordings, "out": folder, "bodies": ["adult_m"], "clips": {name: recipe as in tools/motion/recipes.json},
      "blend": true to keep a .blend with the baked body}
Writes <out>/<clip>_<body>.glb (skeleton and movement), <out>/<clip>.rec.json (the recording itself as joints, for a film) and prints
what it measured. The cleaning is that of tools/motion/fit.py.

All sums are in the axes of the game (+Y up, +Z forward, +X left); Blender has x, -z, y.
"""
import json
import os
import sys

import bpy
import numpy as np
from mathutils import Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(ROOT, "tools", "motion"))
import bvh, fit, gltf, skeletons  # noqa: E402
from turns import between, mat, quat, soft, unit, yaw_turn  # noqa: E402

C = np.array([[1.0, 0, 0], [0, 0, 1], [0, -1, 0]])  # Blender to game.
PEOPLE = os.path.join(ROOT, "godot_project", "assets", "ready", "people")
THUMB = [0.982, -0.145, 0.125, 0.977, -0.204, 0.055]  # Where the last two bones of a resting thumb point (Mixamo, a man who stands): along the hand, to its side, out of the palm.
RELAXED = [0.30, 0.34, 0.42, 0.46, 0.12, 0.20]  # index1, index2, fingers1, fingers2, thumb1, thumb2 of a hand that does nothing.
BONES = ["hips", "spine", "chest", "neck", "head"] + [b + s for s in (".L", ".R") for b in (
    "shoulder", "upper_arm", "forearm", "hand", "index1", "index2", "fingers1", "fingers2", "thumb1", "thumb2", "thigh", "shin", "foot", "toes")]


def ease(x):
    x = np.clip(x, 0, 1)
    return x * x * (3 - 2 * x)


def axis_turn(axis, a):
    """Turns about an axis (n x 3 or 3) by angles a (n)."""
    axis = unit(np.broadcast_to(np.asarray(axis, float), (len(a), 3)))
    return mat(np.concatenate([axis * np.sin(a / 2)[:, None], np.cos(a / 2)[:, None]], 1))


def swing(a, b):
    """The shortest turn that brings direction a to b."""
    c = np.cross(a, b)
    w = 1 + np.sum(a * b, -1, keepdims=True)
    return mat(unit(np.concatenate([c, np.maximum(w, 1e-6)], -1)))


def frame(front, side):
    """A turn whose y goes along front and whose z goes as near to side as it can."""
    y = unit(front)
    z = unit(side - y * np.sum(side * y, -1, keepdims=True))
    return np.stack([np.cross(y, z), y, z], -1)


class Body:
    def __init__(self, name):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.gltf(filepath=os.path.join(PEOPLE, name + ".glb"))
        self.arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
        self.rest, self.at, self.parent = {}, {}, {}
        for b in self.arm.data.bones:
            m = np.array(b.matrix_local)
            self.rest[b.name], self.at[b.name] = C @ m[:3, :3], C @ m[:3, 3]
            self.parent[b.name] = b.parent.name if b.parent else None
        a = self.at
        self.leg = np.linalg.norm(a["shin.L"] - a["thigh.L"]) + np.linalg.norm(a["foot.L"] - a["shin.L"])
        self.upper = np.linalg.norm(a["forearm.L"] - a["upper_arm.L"])
        self.fore = np.linalg.norm(a["hand.L"] - a["forearm.L"])

    def hang(self, bone, turn, at):
        """Where a bone begins, given its parent's turn and place."""
        p = self.parent[bone]
        return at[p] + np.einsum("nij,j->ni", turn[p] @ self.rest[p].T, self.at[bone] - self.at[p])


def sample(b, seconds, kind):
    """The clean recording at 30 pictures a second."""
    n = fit.frames(b)
    count = max(12, int(round(seconds * 30)))
    x = np.linspace(0, n - 1, count + 1)
    i = np.minimum(x.astype(int), n - 2)
    k = (x - i)[:, None]
    mix = lambda v: v[i] * (1 - k) + v[i + 1] * k
    out = {}
    for q, v in b.items():
        if q.startswith("shape") or not isinstance(v, np.ndarray) or len(v) != n:
            out[q] = v
        elif v.ndim == 3:
            out[q] = mat(unit(mix(quat(v))))
        elif q[:4] in ("knee", "up.L", "up.R", "fore", "hand", "palm"):
            out[q] = unit(mix(v))
        else:
            out[q] = mix(v.astype(float).reshape(n, -1))
    return out, count + 1


def trunk(d, g, b, n):
    turn, at = g
    turn["root"], at["root"] = np.tile(d.rest["root"], (n, 1, 1)), np.tile(d.at["root"], (n, 1))
    ways = {"hips": b["pelvis"], "spine": b["spine"] @ b.get("bend", np.eye(3)), "chest": b["chest"], "neck": b["neck"] @ b.get("nape", np.eye(3)), "head": b["head"]}
    for k in ("hips", "spine", "chest", "neck", "head"):
        turn[k] = ways[k] @ d.rest[k]
        if k != "hips":
            at[k] = d.hang(k, turn, at)
    return ways


def legs(d, b, n, kind):
    """The feet stand where the person stood, in lengths of the leg; the hips come down where a straight leg would not reach."""
    leg, goals, held = d.leg, {}, {}
    for s in ("L", "R"):
        ankle, ball = d.at["foot." + s], d.at["toes." + s] - d.at["foot." + s] * [1, 0, 1]
        high, heel = np.array([0, ankle[1], 0]), np.array([0, 0, -0.018 * leg / 0.5])
        stand, foot = b["stand." + s] * leg, b["foot." + s]
        flat = yaw_turn(np.arctan2(-foot[:, 2, 0], foot[:, 0, 0]))
        hold = np.where(foot[:, 1, 2:3] < 0, ball[None], heel[None])
        goals[s] = stand + np.einsum("nij,nj->ni", flat, hold) + np.einsum("nij,nj->ni", foot, high - hold)
        held[s] = b["down." + s][:, 0] > 0.5
    mid = (d.at["thigh.L"] + d.at["thigh.R"]) / 2
    centre = b["hips"] * leg
    centre[:, 1] = d.at["foot.L"][1] + (b["hips"][:, 1] - np.mean([b["shape." + s][0] for s in "LR"])) * leg
    full, drop = leg * 0.994, np.zeros(n)
    for s in ("L", "R"):
        joint = centre + np.einsum("nij,j->ni", b["pelvis"], d.at["thigh." + s] - mid)
        way = joint - goals[s]
        flat = np.hypot(way[:, 0], way[:, 2])
        drop = np.maximum(drop, np.where(held[s], way[:, 1] - np.sqrt(np.maximum(0, full ** 2 - flat ** 2)), 0))
    wide = 4
    pad = np.concatenate([drop[-wide * 2 - 1:-1], drop, drop[1:wide * 2 + 1]]) if kind != "once" else np.pad(drop, wide * 2, "edge")
    top = np.array([pad[i:i + 2 * wide + 1].max() for i in range(n + 2 * wide)])
    centre[:, 1] -= np.array([top[i:i + 2 * wide + 1].mean() for i in range(n)])
    return goals, held, centre + np.einsum("nij,j->ni", b["pelvis"], d.at["hips"] - mid)


def limb(start, goal, l1, l2, pole):
    """Upper and lower direction of a limb of two bones that ends at goal and bends towards pole."""
    way = goal - start
    far = np.linalg.norm(way, axis=-1, keepdims=True)
    long = np.clip(far, abs(l1 - l2) + 1e-3, (l1 + l2) * 0.998)
    y = way / np.maximum(far, 1e-6)
    out = unit(pole - y * np.sum(pole * y, -1, keepdims=True))
    c = np.clip((l1 ** 2 + long ** 2 - l2 ** 2) / (2 * l1 * long), -1, 1)
    up = y * c + out * np.sqrt(1 - c * c)
    return up, unit(y * long - up * l1)


def palm_of(d, s):
    """Along the hand and out of its palm, in the resting pose of our body."""
    a, m_ = d.at, 1.0 if s == "L" else -1.0
    along = unit((a["fingers1." + s] + a["index1." + s]) / 2 - a["hand." + s])
    return along, unit(np.cross(along, a["index1." + s] - a["fingers1." + s]) * m_)


def fingers(d, b, turn, at, s, n, told):
    """Every finger as far bent as it was, the thumb pointing where it pointed."""
    grip = b.get("grip." + s)
    bend = np.tile(RELAXED, (n, 1)).astype(float)
    if grip is not None:
        two = lambda f: (grip[:, 3 * f], grip[:, 3 * f + 1] + 0.55 * grip[:, 3 * f + 2])
        rest_ = [two(f) for f in (1, 2, 3)]
        bend = np.stack([*two(0), np.mean([q[0] for q in rest_], 0), np.mean([q[1] for q in rest_], 0), grip[:, 12] * 0.5, grip[:, 13] + 0.5 * grip[:, 14]], 1)
        told["fingers bent " + s] = [round(float(v)) for v in np.degrees([bend[:, 2:4].sum(1).min(), bend[:, 2:4].sum(1).max()])]
    for i, f in enumerate(("index1", "index2", "fingers1", "fingers2", "thumb1", "thumb2")):
        f += "." + s
        p = d.parent[f]
        at[f] = d.hang(f, turn, at)
        turn[f] = turn[p] @ d.rest[p].T @ d.rest[f]
        if i > 3:
            hand = b["hand." + s], np.cross(b["palm." + s], b["hand." + s]) * (1.0 if s == "L" else -1.0), b["palm." + s]
            v = b.get("thumb." + s, np.tile(THUMB, (n, 1)))[:, 3 * (i - 4):3 * (i - 4) + 3]
            want = unit(sum(hand[k] * v[:, k:k + 1] for k in range(3)))
            turn[f] = swing(turn[f][:, :, 1], want) @ turn[f]
        else:
            turn[f] = turn[f] @ axis_turn([1, 0, 0], np.clip(bend[:, i] - (0.10 if i in (0, 2) else 0.0), -0.2, 1.9))


def put(clip, recipe, raw, d, out, name, body):
    path = os.path.join(raw, recipe["file"])
    m = gltf.read(path) if path.endswith(".glb") else bvh.read(path)
    recipe = {"shaky": 1, **recipe}
    b, facts = fit.clean(m, recipe, recipe.get("tpose", "rest" if path.endswith(".glb") else 0))
    kind = recipe["kind"]
    b, n = sample(b, facts["seconds"], kind)
    turn, at = {}, {}
    goals, held, at["hips"] = legs(d, b, n, kind)
    ways = trunk(d, (turn, at), b, n)
    told = {}
    # --- Arms: first as they were measured, by direction.
    way, wrist = {}, {}
    for s in ("L", "R"):
        collar = b.get("collar." + s)
        if collar is None:  # Not measured. The shoulder goes with the arm: up with a raised one, ahead with one that reaches.
            m_ = 1.0 if s == "L" else -1.0
            arm = np.einsum("nji,nj->ni", b["chest"], b["up." + s])
            collar = axis_turn([0, 0, 1], m_ * ease((arm[:, 1] + 0.6) / 1.2) * 0.42) @ axis_turn([0, 1, 0], -m_ * np.clip(arm[:, 2], -0.3, 1) * 0.30)
        turn["shoulder." + s] = ways["chest"] @ collar @ d.rest["shoulder." + s]
        at["shoulder." + s] = d.hang("shoulder." + s, turn, at)
        at["upper_arm." + s] = d.hang("upper_arm." + s, turn, at)
        way[s] = [b["up." + s], b["fore." + s]]
        wrist[s] = at["upper_arm." + s] + way[s][0] * d.upper + way[s][1] * d.fore
        told["collar." + s] = float(np.degrees(np.arccos(np.clip((np.trace(collar, axis1=1, axis2=2) - 1) / 2, -1, 1))).max())
    # --- Then the hands go where they were, the more so the closer they are to what they touch.
    plain = {s: wrist[s].copy() for s in wrist}
    if kind != "gait":
        for s in ("L", "R"):
            low = ease((0.62 - b["high." + s][:, 0]) / 0.30)[:, None] if kind == "once" else 0.0
            world = at["hips"] + np.einsum("nij,nj->ni", b["pelvis"], b["wrist." + s] * d.leg - (d.at["hips"] - (d.at["thigh.L"] + d.at["thigh.R"]) / 2))
            face = at["head"] + np.einsum("nij,nj->ni", b["head"], b["face." + s] * d.leg)
            near = ease((0.42 - np.linalg.norm(b["face." + s], axis=1)) / 0.15)[:, None]
            t = np.linspace(0, facts["seconds"], n)
            for side, a_, z_, thick in recipe.get("holds", []):
                if side == s and "touch." + s in b:  # Not the wrist: the palm lies on the thing, whose middle is where it was.
                    along0, palm0 = palm_of(d, s)
                    long = np.linalg.norm(d.at["fingers1." + s] - d.at["hand." + s])
                    middle = b["hand." + s] * long * 0.92 + b["palm." + s] * (long * 0.17 + thick)
                    world = world + np.einsum("nij,nj->ni", b["pelvis"], (b["touch." + s] - b["wrist." + s]) * d.leg) - middle
            for side, a_, z_, _ in recipe.get("holds", []):  # [side, from, to, how thick]: seconds in which the hand takes hold of a thing, metres.
                if side == s:
                    low = np.maximum(low, ease(1 - np.maximum(a_ - t, t - z_) / 0.45)[:, None])
            wrist[s] = wrist[s] + (world - wrist[s]) * low
            wrist[s] = wrist[s] + (face - wrist[s]) * near
        close = ease((0.62 - np.linalg.norm(b["apart"], axis=1)) / 0.28)[:, None]
        want = np.einsum("nij,nj->ni", b["chest"], b["apart"] * d.leg)
        off = (want - (wrist["R"] - wrist["L"])) * close / 2
        wrist["R"], wrist["L"] = wrist["R"] + off, wrist["L"] - off
        for s in ("L", "R"):  # What was set right comes and goes softly.
            wrist[s] = plain[s] + soft(wrist[s] - plain[s], 0.05 * (n - 1) / facts["seconds"])
    for s in ("L", "R"):
        m_ = 1.0 if s == "L" else -1.0
        up, fore = way[s]
        shift = np.linalg.norm(wrist[s] - plain[s], axis=1)
        told["hand moved " + s] = float(shift.max())
        start = at["upper_arm." + s]
        pole = up - fore  # Where the elbow is, seen from the line between shoulder and wrist.
        weak = np.linalg.norm(np.cross(up, fore), axis=1, keepdims=True)
        pole = pole + ways["chest"] @ np.array([m_ * 0.4, -0.3, -0.8]) * ease((0.25 - weak) / 0.25) * 0.6
        up2, fore2 = limb(start, wrist[s], d.upper, d.fore, pole)
        k = ease(shift / 0.004)[:, None]
        up, fore = unit(up * (1 - k) + up2 * k), unit(fore * (1 - k) + fore2 * k)
        # The hand: along the measured fingers, the palm as measured.
        r, a = d.rest["hand." + s], d.at
        along0, palm0 = palm_of(d, s)
        hand = frame(b["hand." + s], b["palm." + s]) @ frame(along0[None], palm0[None])[0].T
        # The upper arm turns until the elbow folds like a hinge; the forearm takes half of the twist of the hand.
        r_up, r_fo = d.rest["upper_arm." + s], d.rest["forearm." + s]
        up0, fore0 = unit(a["forearm." + s] - a["upper_arm." + s]), unit(a["hand." + s] - a["forearm." + s])
        still = swing(np.tile(ways["chest"] @ up0, 1), up) @ ways["chest"]
        fold = fore - up * np.sum(fore * up, 1, keepdims=True)
        size = np.linalg.norm(fold, axis=1)
        ahead = still[:, :, 2]
        ahead = unit(ahead - up * np.sum(ahead * up, 1, keepdims=True))
        by = np.arctan2(np.sum(np.cross(ahead, unit(fold)) * up, 1), np.sum(ahead * unit(fold), 1))
        by = soft(np.unwrap(by)[:, None], 1.5)[:, 0]
        upper = axis_turn(up, by * ease((size - 0.12) / 0.45) * 0.85) @ still
        lower = swing(upper @ fore0, fore) @ upper
        rel = np.einsum("nij,nj->ni", hand, np.tile(palm0, (n, 1)))
        mine = np.einsum("nij,nj->ni", lower, np.tile(palm0, (n, 1)))
        flat = lambda v: unit(v - fore * np.sum(v * fore, 1, keepdims=True))
        roll = np.arctan2(np.sum(np.cross(flat(mine), flat(rel)) * fore, 1), np.sum(flat(mine) * flat(rel), 1))
        roll = np.unwrap(roll)
        roll = roll - 2 * np.pi * np.round(np.median(roll) / (2 * np.pi))
        lower = axis_turn(fore, roll * 0.55) @ lower
        told["twist at the wrist " + s] = float(np.degrees(np.abs(roll * 0.45)).max())
        told["bend at the wrist " + s] = float(np.degrees(np.arccos(np.clip(np.sum((hand @ along0) * fore, 1), -1, 1))).max())
        turn["upper_arm." + s], turn["forearm." + s], turn["hand." + s] = upper @ r_up, lower @ r_fo, hand @ r
        at["forearm." + s] = start + up * d.upper
        at["hand." + s] = at["forearm." + s] + fore * d.fore
        fingers(d, b, turn, at, s, n, told)
        # --- The leg.
        h = d.hang("thigh." + s, turn, at)
        l1, l2 = np.linalg.norm(a["shin." + s] - a["thigh." + s]), np.linalg.norm(a["foot." + s] - a["shin." + s])
        far = goals[s] - h
        long = np.linalg.norm(far, axis=1, keepdims=True)
        most, give = d.leg * 0.99, d.leg * 0.07
        less = most - give * np.exp(-(np.maximum(long, most - give) - most + give) / give)
        air = 1.0 - b["down." + s]
        goal = h + far * np.where(long > most - give, 1 + (less / long - 1) * air, 1)
        up, low = limb(h, goal, l1, l2, b["knee." + s])
        at["thigh." + s] = h
        for q, v, nxt in (("thigh.", up, "shin."), ("shin.", low, "foot.")):
            along = unit(a[nxt + s] - a[q + s])
            turn[q + s] = frame(v, b["knee." + s]) @ frame(along[None], np.array([[0, 0, 1.0]]))[0].T @ d.rest[q + s]
            at[nxt + s] = at[q + s] + v * np.linalg.norm(a[nxt + s] - a[q + s])
        foot = b["foot." + s]
        turn["foot." + s] = foot @ d.rest["foot." + s]
        level = yaw_turn(np.arctan2(-foot[:, 2, 0], foot[:, 0, 0]))
        toe = np.where(foot[:, 1, 2] < 0, 0.55 * (1 - b["down." + s][:, 0]), 0.8)
        turn["toes." + s] = between(level, foot, toe) @ d.rest["toes." + s]
        at["toes." + s] = d.hang("toes." + s, turn, at)
        told["knee off its place " + s] = float(np.linalg.norm(at["foot." + s] - goals[s], axis=1)[held[s]].max()) if held[s].any() else 0.0
    bake(d, turn, at, n, facts["seconds"], name)
    # --- What came out.
    hips = at["hips"]
    told["sway"] = float(np.ptp(hips[:, 0]))
    told["pelvis tips"] = float(np.degrees(np.ptp(np.arcsin(b["pelvis"][:, 1, 0]))))
    told["pelvis turns"] = float(np.degrees(np.ptp(np.arctan2(b["pelvis"][:, 0, 2], b["pelvis"][:, 2, 2]))))
    told["lowest wrist"] = float(min(at["hand.L"][:, 1].min(), at["hand.R"][:, 1].min()))
    told["lowest wrist, recorded, scaled"] = float(min(b["high.L"].min(), b["high.R"].min()) * d.leg)
    told["hands closest"] = float(np.linalg.norm(at["hand.L"] - at["hand.R"], axis=1).min())
    told["hands closest, recorded, scaled"] = float(np.linalg.norm(b["apart"], axis=1).min() * d.leg)
    for q in ("hand.L", "hand.R"):
        v = np.diff(at[q], 2, axis=0) * (n / facts["seconds"]) ** 2
        told["hardest jerk " + q] = float(np.linalg.norm(v, axis=1).max())
    film(d, m, b, n, kind, os.path.join(out, "%s_%s.rec.json" % (name, body)))
    export(d, os.path.join(out, "%s_%s.glb" % (name, body)))
    print("CLIP", name, body, "%.2f s" % facts["seconds"], "trip %.3f" % facts.get("trip", 0), json.dumps({k: round(v, 3) if isinstance(v, float) else v for k, v in told.items()}))
    return facts


def bake(d, turn, at, n, seconds, name):
    """Every bone gets a key in every picture."""
    arm = d.arm
    scene = bpy.context.scene
    scene.render.fps = 30
    scene.frame_start, scene.frame_end = 0, n - 1
    arm.animation_data_clear()
    for a in list(bpy.data.actions):
        bpy.data.actions.remove(a)
    arm.animation_data_create().action = bpy.data.actions.new("motion")
    for pb in arm.pose.bones:
        pb.rotation_mode = "QUATERNION"
        pb.matrix_basis = Matrix.Identity(4)
    for bone in BONES:
        p = d.parent[bone]
        pb = arm.pose.bones[bone]
        local = (d.rest[p].T @ d.rest[bone]).T @ (np.swapaxes(turn[p], 1, 2) @ turn[bone])
        q = quat(local)
        for i in range(n):
            pb.rotation_quaternion = (q[i, 3], q[i, 0], q[i, 1], q[i, 2])
            pb.keyframe_insert("rotation_quaternion", frame=i, group=bone)
        if bone == "hips":
            off = np.einsum("nji,nj->ni", np.tile(d.rest[bone], (n, 1, 1)), at[bone] - d.at[bone])
            for i in range(n):
                pb.location = off[i]
                pb.keyframe_insert("location", frame=i, group=bone)


def export(d, path):
    for o in list(bpy.data.objects):
        if o.type == "MESH":
            bpy.data.objects.remove(o)
    me = bpy.data.meshes.new("m")
    me.from_pydata([(0, 0, 0), (.001, 0, 0), (0, .001, 0)], [], [(0, 1, 2)])
    ob = bpy.data.objects.new("m", me)
    bpy.context.collection.objects.link(ob)
    ob.parent = d.arm
    for b in d.arm.data.bones:
        ob.vertex_groups.new(name=b.name).add([0, 1, 2], 1.0 / len(d.arm.data.bones), "REPLACE")
    ob.modifiers.new("Armature", "ARMATURE").object = d.arm
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_animations=True, export_force_sampling=True, export_animation_mode="ACTIVE_ACTIONS", export_def_bones=False, export_optimize_animation_size=False)


def film(d, m, b, n, kind, path):
    """The recording as it is: its joints in the same stretch, as large as our body and facing the same way. For a figure of sticks."""
    x = b["frame"][:, 0]
    i = np.clip(x.astype(int), 0, len(m.at) - 2)
    k = (x - i)[:, None, None]
    at = (m.at[i] * (1 - k) + m.at[i + 1] * k) / b["leg"] * d.leg
    ix = skeletons.find(m.names)
    side = at[0, ix["hip.L"]] - at[0, ix["hip.R"]]
    turn = np.arctan2(b["pelvis"][0, 0, 2], b["pelvis"][0, 2, 2])
    at = at @ yaw_turn(turn - np.arctan2(-side[2], side[0])).T
    hips = (at[:, ix["hip.L"]] + at[:, ix["hip.R"]]) / 2
    off = b["hips"] * d.leg - hips if kind == "gait" else np.tile(np.mean(b["hips"] * d.leg - hips, 0), (n, 1))
    off[:, 1] = -np.percentile(at[:, [ix["toe.L"], ix["toe.R"]], 1], 5) + 0.02
    json.dump({"names": m.names, "parent": [int(p) for p in m.parent], "at": np.round(at + off[:, None], 4).tolist()}, open(path, "w"))


if __name__ == "__main__":
    job = json.load(open(sys.argv[-1]))
    os.makedirs(job["out"], exist_ok=True)
    for name, recipe in job["clips"].items():
        for body in job["bodies"]:
            put(None, recipe, job["raw"], Body(body), job["out"], name, body)
            if job.get("blend"):
                bpy.ops.wm.save_as_mainfile(filepath=os.path.join(job["out"], "%s_%s.blend" % (name, body)))
    print("DONE")
