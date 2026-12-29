# Recorded motion

Turns motion recorded from people into clips for the bodies of the game. Everything is done by scripts.
**State:** 48 clips. The whole CMU library (2548 files) and two packs of Quaternius lie on the computer, allowed by the user on 27 December 2026.
The CMU files come from github.com/una-dinosauria/cmu-mocap, `data/<subject>/<subject>_<number>.bvh`, and lie in
`third_party/motion/` on the computer they were fetched on. Only the fitted clips (0.8 MB) are in git.

## Use

```
python tools/motion/build.py             every clip of recipes.json whose recording is there
python tools/motion/build.py walk talk   only these
MOTION_RAW=<folder> python tools/motion/build.py walk     the recordings lie somewhere else (a second working copy has none)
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

## Baked in Blender (29 December 2026)

`tools/blender/onto_body.py` takes the same cleaned recording (`fit.clean`) and puts it on the real skeleton of a body, with what the clips above leave
out: middle of the back, lower neck, collar bones, every finger, the direction of the thumb, and hands that go where they were. `holds`: [["R", 0.85, 1.6, 0.033]]
says that the right hand takes hold of a thing 3.3 cm in radius between those seconds. `shaky`: how much more hands are smoothed than the rest (1 there, 2 here).
Where a recording has no collar bones or fingers (all of CMU) the shoulder follows the arm and the hand rests as a recorded resting hand does.

For the game: a job {"raw", "game": "<...>/godot_project/assets/ready/motion/baked", "bodies": [...], "clips": [names]} writes one <body>.bin with all
clips named (about 25 seconds for four bodies). `recorded.gd` takes a clip from there and else from the .json; a clip cut anew has to be baked again, otherwise it is left out
with a warning. `BAKED=off` plays the game without them. Compare: `tools/run/pictures/baked.gd` (stills or film), `fingers.gd` (in the running game).
Keys in a recipe: `palms` (hands lie flat), `wraps` (closes round a bar of this radius unless opened), `phone` (`here`: this clip says where the phone lies; `held`).
**The baked files are not in git**: they come from Mixamo, whose terms forbid handing on raw files and are silent on converted ones. The user decides.
Only recordings with fingers gain from it: the 23 clips from Mixamo.

## Recipes

`kind`: `gait` (one pair of steps, on the spot), `loop` (standing, talking) or `once`.

| Key | Means |
|---|---|
| `from`, `to` | Seconds of the recording to use. Without them `once` finds the movement by itself |
| `fps` | Pictures a second, where the file is wrong about it (subject 143 of CMU says 120 and is 60) |
| `stretch` | Longer steps for a gait, 1.2 is a fifth more. For a run slower than ours |
| `sits` | Mean height of the hips in lengths of the leg, for crouching: 0.82 sneaking, 0.72 resting |
| `arms_of` | Arms and hands come from this other recording, stretched to the same step, where the first holds a stick or plays a part |
| `mirror` | Swap left and right |
| `whole` | For a gait: the recording is one full round of steps already (pushing, pulling), taken as it is, whichever way the person leans |
| `least`, `most` | Length of a loop in seconds |
| `planted` | `false` lets the feet move in a loop. Usually only a stretch is taken in which both feet stay (`still`: how far they may stray, 0.08 of a leg) |
| `stairs` | a gait on stairs: the feet follow the treads, `stretch` fits it to the steps of the game |
| `hips` | [sway in cm, tipping in degrees]: most from one end to the other for the hips in a gait. Men walk with about 4 to 5 cm and 8 to 10 degrees; larger recorded movement is made smaller (user, 29 December 2026) |
| `stance` | With `ease`: whose stance, `f`, `elder` or `child` (`STANCE` in `fit.py`) |
| `face` | `first`, `last` or `mean`: when the person faces forward |
| `arms` | `carry` or `fists` take the arms of the game, `free` keeps the stick of an old man away |
| `time`: `own` | Keep the length of the recording. Otherwise `once` gets the length of the clip it stands in for |
| `ends`: `own` | Do not lead over to the first and last pose of that clip |
| `gaze` | How much of the turning of the head is kept, 0 to 1 |
| `askew` | `false`: the head is taken as it was measured. For somebody who looks down nearly all the time, whose bent neck would otherwise count as a marker put on askew |
| `not` | Bodies that keep the worked out clip, such as `["elder_m"]`, who has a stick in his hand |
| `lead` | Share of the clip spent on leading over at each end, 0.2 unless said otherwise |
| `tpose` | Number of the frame with the T-pose, or `rest` if the zero pose is one |
| `ease` | Lays the sway of the recording on a relaxed stance: a share of it, or `true` to leave the arms as recorded. The CMU conversion stands with bent knees |
| `straight` | Takes out turning on the way |
| `backwards`, `speed` | Plays the recording from the end, or faster |
| `travel` | `hips`, `even` or `climb`: how the body moves on. `climb` needs `top` (height of the ledge in legs), and takes `hips_to` (left, ahead) |
| `flight` | From when to when the body is in the air |
| `part` | Name of the movement inside a `.glb` |
| `quick`, `ground`, `calm` | Fine tuning, see `fit.py` |

Clips can also be made in the game out of a recording and something else (`Recorded.mixed`): the phone on a seat has the arms, back and
head of `phone_use` over the legs of the seat, reading has the standing or sitting body of `idle` under made arms (`scripts/world/held.gd`).

A name like `walk.elder` or `walk.elder_m` is only for those bodies and comes before `walk`.

A clip may have versions of its own: `idle.f` for women, `idle.elder`, `idle.child`, `get_up.elder_f` for one body. The game takes the closest one (`recorded.gd` `_file_for`).
**Look at who was recorded:** CMU 106, 111, 113, 114 and 144 are women (111, 113, 114 pregnant); men do not get their moves. The stairs (113_20) were compared with ordinary walks and sway no more.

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

## What came out of the 90 files

| Clip | Taken from | Why |
|---|---|---|
| `walk` | 35_28 | 1.2 m/s, comes round best of all walks |
| `stroll`, `brisk`, `jog` | 104_02, 07_12, 35_17 | Speed and rhythm closest to our gaits |
| `run` | 09_01 | No run in the 90 files is as fast as ours (5.4 m/s). This one has 3.7, one step is mirrored, and its steps are made a fifth longer |
| `carry_walk`, `carry` | 35_28, 113_21 | Legs and trunk recorded, arms from the game, so that they hold what is carried |
| `idle` | 113_21 | Longest quiet standing with both feet in place |
| `talk` | 18_08 | Explaining with the hands, 8 seconds |
| `sit_down`, `stand_up` | 113_15, 111_09 | Chair of usual height |
| `pick_up`, `wave`, `fall` | 63_17, 113_27, 90_18 | A golfer picks up the ball: found among all 2,548 by measuring a hand on the ground between two moments of standing (29 December 2026). Elders get it slower. |

The markers of the head were on askew by 5 to 66 degrees. The fitting takes the usual way the head points over a recording
as straight ahead, and `build.py` prints how much it put right.

(State of the first 14 clips. Since batch 12 all 45 clips are in use but `pick_up`, see `data/motion.json`.)

**In use (9):** `stroll`, `walk`, `brisk`, `carry_walk`, `idle`, `carry`, `talk`, `wave`, `fall`. Looked at in pictures and, for the gaits,
measured on the new bodies (`tests/recorded.gd`, all well).

**Switched off (5):** `run`, `jog`, `sit_down`, `stand_up`, `pick_up`. `rig.gd` turns the shin half round when a knee bends past
90 degrees, and the foot snaps. The worked out crouches have the same fault. A likely repair, not tested yet: the front of the shin is
`a - b * a.dot(b)` in `_leg()`. It changes all deep poses, prayer too, so look at those first. `pick_up` also stays too high over the floor.

Not taken: `rise` (140_08 turns sideways while getting up, ours looks better), `sneak` (the recorded ones do not go low, ours does), `shake` and `hug` (two hands must meet at a fixed place),
old man's walk 137_33 (acted, 0.4 m/s; elders get the usual walk with a stoop).

## Open

- Falling after a crash or a blow uses poses in `tumble.gd`, not the clip `fall`.
- Fingers are not recorded in these libraries and stay softly bent.

## Where recordings come from

| Library | Licence | Used |
|---|---|---|
| CMU, github.com/una-dinosauria/cmu-mocap | free for games, not to be sold as data | yes |
| Quaternius Universal Animation Library 1 and 2 | CC0 | yes |
| Cinevva, app.cinevva.com/tools/animations (260 clips) | CC0 | looked at, nothing for cars, vaults or falling |
| ACCAD, 100STYLE (also through kinemiq.app) | CC BY | allowed, with a row in `data/credits.json` |
| Bandai Namco, LAFAN1, SFU | not for commercial use | no |
| LAAS parkour | no licence stated | no |

Searched on 27 December 2026 without a free result a game may use: free fall and parachute (only a paid pack).

## Mixamo

Free to use in games; the raw files stay out of git and are downloaded one by one with the normal button (Adobe forbids scraping). FBX, without skin,
30 frames, into `third_party/motion/mixamo/`. `from_fbx.py` turns them into `.glb` in Blender. `"along": true` in a recipe takes the way along.
There so far: climb_box, climb_fence, climb_hang, crouch_to_stand, stand_to_crouch, crouch_walk, elbow_back, enter_car, exit_car, ladder_up, pull_from_seat,
pulled_from_seat, texting (one recording: out of the pocket, 20 seconds of use, back into the pocket: `phone_out`, `phone_use`, `phone_away`), vault_box, vault_one_hand, vault_two_hands, wall_sprint_climb.
Found and wanted: Open Door Outwards, Opening Door Inwards, Opening and Closing Cabinet Door, Lying Down, Sleeping Idle, Stand To Sit, Sit To Stand, Picking Up Object,
Lifting Object, Putting Down, Push Start/Push/Push Stop, Pull Heavy Object (start, stop), Throw, Throw Object, Shoulder Throw (both), Getting Thrown, Grab And Slam,
Hell Slammer (both), Talking On A Cell Phone, Punching, Hook, Uppercut, Cross Punch, MMA kicks, Head Hit, Hit To Body, Injured Run.
Not there: a choke hold of an ordinary kind (only a one-handed lift), reading a book standing up, climbing up into a truck.

## Prayer, wudu and sitting on the floor (28 December 2026)

`bow, bow_up, kneel, kneel_up, sujud_down, sujud_up` (men S0053, women S0054) and `cross_down, cross_up` (S0053, S0060): daily activities recorded by the Izmir Institute of Technology, CC BY 4.0, named on the page Credits.
`raise, lower` (CMU 26_07): hands up for the takbir and down. `wash` (CMU 79_67): hands rubbing each other, laid over the poses of wudu and of the taps.
Wudu itself: searched were all 2,548 CMU recordings by measurement (arms raised, hands rubbing, hands at the face), the Izmir set, Mixamo and the web. No free recording of wudu exists. Where the hands go in wudu and along the lines
of the Qur'an is therefore made by hand, over a recorded body that sways and rubs. Paid and not bought: "Body Wash Pack" by Ailive on Fab.

## Moves still made by hand, and the recording that can replace them

Moves of the arms alone (`ARMS` in `recorded.gd`: give, greet, shake, comfort, calm, hug, knock, cap, talking) are laid over the recorded `idle`: legs, hips and
breath are recorded, only the arms are worked out. `pick_one_hand` of Mixamo is a reach to a shelf, not to the ground.

| Move | Recording |
|---|---|
| `pull_up`, `mantle`, `canopy` (hanging) | 01_09, 01_12 (hang, pull up on bars) |
| `limp` | 77_19 to 77_24, 91_16 |
| `dodge` | 77_09 |
| `jab`, `hook`, `strike`, `guard`, `block`, `warm_up` | 13_17, 14_01 to 14_03, 15_13, 17_10, 79_08, 80_10 |
| `kick`, `front_kick` | 74_03 to 74_06, 111_19, 113_13 |
| `clinch`, dragging somebody | 18_03 to 18_06 with 19_03 to 19_06 (two people) |
| `shake`, `greet` | 18_01 with 19_01 |
| `comfort`, `hug` | 22_03 to 22_07 with 23_03 to 23_07 |
| `push`, `heave` | 81_05 to 81_11, 82_06 |
| `crouch` | 77_33, 120_08 to 120_13 |
| `tidy` | 79_55, 80_61 (sweeping) |
| `hurt`, `reel_*` | ragdoll with a push, 91_26 |
| `vault`, `skydive`, `plunge`, `cap_on`, `cap_off`, `cuffed`, `cuffing`, `hands_up`, `help`, `give`, `choke` | none found yet |
| falling from a low height (`drops`): a loop between two recorded moments, `touch_down` and `bound3` | none found when free fall was searched for before |
| reading a book (`held.gd`, `read_book`): arms, bend of the neck and the turning of the page | none. Searched on 28 December 2026: the index of the whole CMU library (read, book, page, paper, newspaper), all clips of Quaternius 1 and 2, the Mixamo files that are here. The body under it is the recorded `idle` |
| stepping over the floor of a bus (`strides.gd`): where the feet go | trunk and arms are the recorded `stroll`, the feet are led onto the step. 83_27 to 83_35, 111_27 and 113_19 (stairs) could replace it |
| holding the phone to the ear and to photograph | `Idle_TalkingPhone_Loop` in Quaternius 2, 79_36 and 80_25 (answering the phone) |
| getting on and off motorbike, scooter, quad, bicycle (`saddle.gd`): hand to the bar, extra height and reach of the crossing foot, sitting down and sliding back, step onto the footboard, foot down at a stop | the leg over the saddle is recorded (CMU 40_08, best of 2,548 CMU and 119 IYTE files). CMU has only still poses on a motorbike |
| riding pose, and the upright trunk while pedalling | the legs are recorded: `cyclist_m42` of "Dataset of Motion Capture of Cyclists" (Zenodo 10668611, CC BY 4.0). Those cyclists bend over a racing bar, ours sits upright |
