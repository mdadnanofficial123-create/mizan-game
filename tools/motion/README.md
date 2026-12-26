# Recorded motion

Turns motion recorded from people into clips for the bodies of the game. Everything is done by scripts.
**State:** proved with files the scripts wrote themselves. No recording from a library has been downloaded or tried.

## Use

```
python tools/motion/build.py             every clip of recipes.json whose recording is there
python tools/motion/build.py walk talk   only these
python tools/motion/build.py --proof     writes synthetic files, fits them, checks the result (1 second)
```

Needs Python with numpy. Recordings (BVH) go into `third_party/motion/`, which git leaves out. The fitted clips go to
`godot_project/assets/ready/motion/<clip>.json`, 20 to 100 KB each. The game picks them up at its next start.

Then: `<godot> --headless --path godot_project -s tests/recorded.gd` measures the clips on all eight bodies. With
`MOTION_DIR=res://assets/ready/motion` it takes the real ones, and in a window with `SHOT_DIR` it draws the walk,
worked out above and recorded below.

## What happens

| File | Does |
|---|---|
| `bvh.py` | Reads the file: where every joint is, how it is turned |
| `skeletons.py` | Finds hips, knees and so on by name. Knows the names of CMU, ACCAD, 100STYLE, Mixamo and Unreal |
| `fit.py` | Takes the tremble out, finds the ground, levels feet that are a few degrees off, holds each foot that is down on one spot, cuts one clean pair of steps or a loop, mirrors, trims, faces it forward |
| `build.py` | Goes through `recipes.json` and writes the clips |
| `synthetic.py` | The proof: a walk, standing and a wave on a foreign skeleton, with sliding, trembling and tilted feet |

The clips hold no body. `scripts/world/recorded.gd` puts them on ours when the game loads them: legs by where the feet
stand, so they are planted whatever the length of the legs; hips lowered where a foot would be out of reach; arms and
trunk by direction. New bodies with the same bone names need no new fitting. The result is kept in `user://clips`.

## Recipes

`kind`: `gait` (one pair of steps, on the spot), `loop` (standing, talking) or `once`.

| Key | Means |
|---|---|
| `from`, `to` | Seconds of the recording to use. Without them `once` finds the movement by itself |
| `mirror` | Swap left and right |
| `least`, `most` | Length of a loop in seconds |
| `planted` | Both feet stay where they are. Usual for loops |
| `face` | `first`, `last` or `mean`: when the person faces forward |
| `arms` | `carry` or `fists` take the arms of the game, `free` keeps the stick of an old man away |
| `time`: `own` | Keep the length of the recording. Otherwise `once` gets the length of the clip it stands in for |
| `ends`: `own` | Do not lead over to the first and last pose of that clip |
| `tpose` | Number of the frame with the T-pose, or `rest` if the zero pose is one |
| `quick`, `ground`, `calm` | Fine tuning, see `fit.py` |

A name like `walk.elder` or `walk.elder_m` is only for those bodies and comes before `walk`.

## Switches

`godot_project/data/motion.json`: `"on": false` turns all off, `"clips": {"walk": false}` one. In code
`Recorded.switch("walk", false)`, at once. `MOTION=off` in the environment turns all off for a test.
Without a file or with the switch off, the clip worked out in `moves.gd` plays as before.

`sit_down` and `stand_up` are special: the game works these out by itself, so a recording bends its way (for the player only).

## Libraries compared (27 December 2026)

| Library | Licence, from its own page | Covers | Quality | Size, format |
|---|---|---|---|---|
| **CMU Motion Capture Database** | "Free for all uses", may be copied, changed and passed on, may be in sold products. Not allowed: selling the motion data itself, also converted. Credit wished for. The site did not answer today; read in its copy of late 2023 at web.archive.org | All: walk, slow, brisk, jog, run, turn, sneak, sit, stand up, talk, wait, carry, pick up, wave, shake hands, fall, get up, also old people's walk and wait | Real people, 120 a second. Hands and toes noisy, no fingers, feet slide a little. The scripts are made for this | 2548 BVH, 3.2 GB. The 90 we would look at: 80 MB |
| **ACCAD Open Motion**, Ohio State | CC BY 3.0: any use, name them | Walk, run, turns, side steps, carry a box, crouch, lie down, one talk, fighting. No sitting, waving or falling | Clean, one woman and two men | 299 BVH, 16 MB |
| **100STYLE** | CC BY 4.0: any use, name them | Walk, run, side steps and standing in 100 styles, one actor | Clean, 60 a second | 1.5 GB BVH |
| Quaternius Universal Animation 1 and 2 | CC0 | Walk, run, sit, swim, push, fight, farm | Good, but the page does not say that it is recorded, and an animator is thanked | 13 and 10 MB, glTF. Needs a reader we have not written |
| Bones SEED | Behind a sign-in, terms could not be read | Very wide | Studio | Unknown |
| SFU, Bandai Namco, LAFAN1 | Not for commercial use (SFU and Bandai from search results; LAFAN1 from memory, not checked) | | | |

**Choice:** CMU, 90 files, from the BVH conversion by Bruce Hahne (cgspeed), who adds no terms of his own. It is the only one
that covers the whole list. ACCAD is the best addition for turns and walking with a box.

FBX and glTF are not read: neither CMU, ACCAD nor 100STYLE needs it.

## Open

- Recipes are written from the published list of the CMU recordings. Which take is best, and `from`/`to`, can only be settled with the files.
- Turning on the spot: the game turns the body by itself and plays no clip for it. That needs a small addition to `player.gd` once there is a recording.
- Falling after a crash or a blow uses poses in `tumble.gd`, not the clip `fall`.
- Fingers are not recorded in these libraries and stay softly bent.
