"""Makes the game's recorded clips out of motion files.

    python tools/motion/build.py             every clip of recipes.json whose recording is in third_party/motion/
    python tools/motion/build.py walk talk   only these
    python tools/motion/build.py --proof     writes its own motion files, fits them and checks the result

See README.md in this folder.
"""
import json
import os
import sys

import numpy as np

import bvh
import fit
import gltf

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
RAW = os.environ.get("MOTION_RAW") or os.path.join(ROOT, "third_party", "motion")  # A second working copy has none of its own.
GAME = os.path.join(ROOT, "godot_project", "assets", "ready", "motion")
FIXTURE = os.path.join(ROOT, "godot_project", "tests", "fixtures", "motion")
PROOF = {
    "walk": {"file": "synthetic_walk.bvh", "kind": "gait"},
    "idle": {"file": "synthetic_stand.bvh", "kind": "loop", "least": 3, "most": 7},
    "wave": {"file": "synthetic_wave.bvh", "kind": "once"},
}


def save(folder, name, clip, credit):
    os.makedirs(folder, exist_ok=True)
    clip = {"credit": credit, **clip}
    with open(os.path.join(folder, name + ".json"), "w", newline="\n") as f:
        json.dump(clip, f, separators=(",", ":"))
        f.write("\n")


def lend(clip, path):
    """The arms of another gait on this one: both cycles begin as the left heel lands, so they swing in time with the legs."""
    with open(path) as f:
        other = json.load(f)
    a, b = (np.array(c["rows"]).reshape(-1, c["wide"]) for c in (clip, other))
    x = np.linspace(0, len(b) - 1, len(a))
    i = np.minimum(x.astype(int), len(b) - 2)
    k = (x - i)[:, None]
    for side in (23, 46):
        for at in range(side + 11, side + 23, 3):
            v = b[i, at:at + 3] * (1 - k) + b[i + 1, at:at + 3] * k
            a[:, at:at + 3] = v / np.linalg.norm(v, axis=1, keepdims=True)
    clip["rows"] = [round(float(v), 4) + 0.0 for v in a.ravel()]
    clip["curl"] = other.get("curl", 0.26)


def lies(raw, file):
    """Where a recording lies: in the folder itself or, as the CMU library was fetched, under its subject."""
    path = os.path.join(raw, file)
    if not os.path.exists(path) and file[:2].isdigit() and "_" in file:
        path = os.path.join(raw, "cmu-mocap", "data", file.split("_")[0].zfill(3), file)
    return path


def make(clips, raw, out, tpose, credit):
    done, failed, seen = {}, [], {}
    for name, r in clips.items():
        path = lies(raw, r["file"])
        try:
            key = (path, r.get("part"))
            if key not in seen:
                seen = {key: gltf.read(path, r.get("part")) if path.endswith(".glb") else bvh.read(path)}
            clip, facts = fit.clip(seen[key], r, r.get("tpose", "rest" if path.endswith(".glb") else tpose))
        except Exception as e:  # One bad recording must not stop the others. It is named at the end.
            failed.append("%s (%s): %s" % (name, r["file"], e))
            continue
        if "arms_of" in r:
            lend(clip, os.path.join(out, r["arms_of"] + ".json"))
        save(out, name, clip, r.get("credit", credit))
        done[name] = (clip, facts)
        if "hips_first" in facts and "-v" in sys.argv:
            print("  hips from", facts["hips_first"].round(3), "to", facts["hips_last"].round(3))
        print("%-14s %5.2f s  feet slid up to %4.1f %% of a leg, now %.1f%s%s" % (name, facts["seconds"], 100 * facts["slid_before"], 100 * facts["slid_after"],
              "  steps %.2f legs" % facts["trip"] if "trip" in facts else "", "  seam %.2f" % facts["seam"] if "seam" in facts else ""),
              " head %.0f, feet %.0f degrees askew" % (facts.get("askew", 0), facts.get("crooked", 0)))
    return done, failed


def check(done):
    """The proof knows what it put in, so it can tell whether the same came out."""
    import synthetic as s
    bad = []

    def want(ok, text):
        print(("ok    " if ok else "WRONG ") + text)
        if not ok:
            bad.append(text)
    clip, facts = done["walk"]
    legs = s.THIGH + s.SHIN
    want(abs(facts["seconds"] - s.WALK["seconds"]) < 0.02, "a pair of steps takes %.3f s, made with %.3f" % (facts["seconds"], s.WALK["seconds"]))
    trip = s.WALK["seconds"] * s.WALK["speed"] / legs
    want(abs(facts["trip"] - trip) < 0.02 * trip, "it goes %.3f legs far, made with %.3f" % (facts["trip"], trip))
    want(facts["slid_before"] > 0.6 * s.SLIDE / legs, "the feet did slide in the recording (%.1f %%)" % (100 * facts["slid_before"]))
    rows = np.array(clip["rows"]).reshape(-1, clip["wide"])
    want(np.abs(rows[0] - rows[-1]).max() < 0.002, "the last frame is the first again")
    for side, col in (("left", 23), ("right", 46)):
        place, down = rows[:, col:col + 3], rows[:, col + 10] > 0.5
        speed = np.diff(place[:, 2]) * (len(rows) - 1)
        held = (rows[1:, col + 10] > 0.99) & (rows[:-1, col + 10] > 0.99)
        want(np.abs(speed[held] + facts["trip"]).max() < 0.02, "the %s foot goes back exactly with the ground while it is down" % side)
        want(abs(down.mean() - s.WALK["ground"]) < 0.12, "the %s foot is down %.0f %% of the time, made with %.0f" % (side, 100 * down.mean(), 100 * s.WALK["ground"]))
        want(np.ptp(place[held.nonzero()[0], 1]) < 0.001 and place[:, 1].max() > 0.02, "and stays on the floor, and is lifted in between")
    rows = np.array(done["idle"][0]["rows"]).reshape(-1, done["idle"][0]["wide"])
    want(np.abs(rows[0] - rows[-1]).max() < 0.01, "standing comes round without a jump")
    rows = np.array(done["wave"][0]["rows"]).reshape(-1, done["wave"][0]["wide"])
    want(rows[:, 46 + 11 + 3 + 1].max() > 0.9 and rows[:, 23 + 11 + 3 + 1].max() < -0.5, "the right hand waves, the left one hangs")
    return bad


def main(args):
    if "--proof" in args:
        import synthetic
        raw = os.path.join(HERE, "proof")
        synthetic.make(raw)
        done, failed = make(PROOF, raw, FIXTURE, 0, "made by tools/motion/synthetic.py")
        failed += check(done) if len(done) == len(PROOF) else []
    else:
        with open(os.path.join(HERE, "recipes.json"), encoding="utf-8") as f:
            book = json.load(f)
        clips = {k: v for k, v in book["clips"].items() if not args or k in args or k.split(".")[0] in args}
        here = {k: v for k, v in clips.items() if os.path.exists(lies(RAW, v["file"]))}
        if len(here) < len(clips):
            print("No recording yet for: " + ", ".join(sorted(set(clips) - set(here))))
        done, failed = make(here, RAW, GAME, book["tpose"], book["credit"])
        for f in os.listdir(GAME) if os.path.isdir(GAME) else []:
            if f.endswith(".json") and f[:-5] not in book["clips"]:
                os.remove(os.path.join(GAME, f))
                print("taken out, no longer in recipes.json: " + f)
    for text in failed:
        print("FAILED " + text)
    print("%d clips made, %d failed" % (len(done), len(failed)))
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main([a for a in sys.argv[1:] if a != "-v"]))
