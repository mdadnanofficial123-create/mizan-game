"""Which bone of a recording is which part of a body. Names are compared in small letters without spaces and signs."""
import re

# part: every name it goes by. The first that is found wins.
NAMES = {
    "hips": ["hips", "pelvis", "hip", "root"],
    "chest": ["chest4", "spine3", "spine03", "spine003", "chest3", "spine2", "chest2", "spine1", "thorax", "upperback", "chest", "spine"],
    "neck": ["neck1", "neck", "upperneck", "lowerneck"],
    "head": ["head"],
    "shoulder": ["{s}arm", "{s}shoulder*", "{s}uparm", "{s}upperarm", "upperarm{s}", "{s}humerus"],
    "elbow": ["{s}forearm", "{s}elbow", "{s}lowarm", "{s}lowerarm", "lowerarm{s}", "{s}radius", "forearm{s}"],
    "hand": ["{s}hand", "{s}wrist", "hand{s}"],
    "hip": ["{s}upleg", "{s}hip", "{s}thigh", "thigh{s}", "{s}upperleg", "{s}femur"],
    "knee": ["{s}leg", "{s}knee", "{s}lowleg", "{s}shin", "calf{s}", "{s}lowerleg", "{s}tibia", "shin{s}"],
    "ankle": ["{s}foot", "{s}ankle", "foot{s}"],
    "toe": ["{s}toebase", "{s}toe", "ball{s}", "toe{s}", "{s}toes", "{s}foot_end", "{s}ankle_end"],
}
SIDES = {"L": ["left", "l"], "R": ["right", "r"]}


def plain(name):
    end = name.endswith("_end")
    name = re.sub(r"^(.*:|DEF-)", "", name[:-4] if end else name).lower()
    return re.sub(r"[^a-z0-9]", "", name) + ("_end" if end else "")


def find(names):
    """{part: number of the bone}, with .L and .R on parts that come in pairs."""
    have = {}
    for i, n in enumerate(names):
        have.setdefault(plain(n), i)
    out = {}
    for part, ways in NAMES.items():
        for side, words in (SIDES.items() if "{s}" in ways[0] else [("", [""])]):
            for way in ways:
                # In some files LeftShoulder is the collar bone and LeftArm the upper arm, in others it is the upper arm itself.
                hit = [have[way.rstrip("*").format(s=w)] for w in words if way.rstrip("*").format(s=w) in have]
                if hit:
                    out[part + ("." + side if side else "")] = hit[0]
                    break
    missing = [p + ("." + s if s else "") for p, w in NAMES.items() for s in (SIDES if "{s}" in w[0] else [""])
               if p + ("." + s if s else "") not in out and p not in ("neck",)]
    if missing:
        raise ValueError("bones not found: %s\nThe file has: %s" % (", ".join(missing), ", ".join(names)))
    return out


def finer(names):
    """The small bones, where the recording has them: the middle of the back, the lower neck, collar bones and fingers."""
    have = {}
    for i, n in enumerate(names):
        have.setdefault(plain(n), i)
    big, out = find(names), {}
    chain = [k for k in ("lowerback", "spine", "spine1", "spine2", "spine3", "chest", "chest2", "chest3", "chest4") if k in have]
    if big["chest"] in [have[k] for k in chain]:
        below = [have[k] for k in chain if have[k] < big["chest"]]
        if below:
            out["middle"] = below[-1]
    if "neck" in have and have["neck"] != big["chest"]:
        out["nape"] = have["neck"]
    for side, word in (("L", "left"), ("R", "right")):
        if word + "shoulder" in have and have[word + "shoulder"] != big["shoulder." + side]:
            out["collar." + side] = have[word + "shoulder"]
        for finger in ("index", "middle", "ring", "pinky", "thumb"):
            for i in (1, 2, 3, 4):
                if "%shand%s%d" % (word, finger, i) in have:
                    out["%s%d.%s" % (finger, i, side)] = have["%shand%s%d" % (word, finger, i)]
    return out
