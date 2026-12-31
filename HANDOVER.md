# Mizan: full handover

**1 January 2027: the game is now made in Unreal, in `C:\MizanUnreal`. Read `C:\MizanUnreal\HANDOVER.md` first.** This file is about the older Godot version, which is kept as it is.

For whoever goes on with this project and knows nothing about it: another model, a new session, or a person. Written on 27 December 2026, late evening,
as a full handover, and brought up to date on 28 December 2026. Everything here was read from the code, git and the project files, or happened in the session that wrote it.
What was not tested is called not tested.

Read in this order: this file; `CLAUDE.md` (rules of work); `PROJECT_ONE_PAGER.txt` (state and decisions); `JOURNEY.md` (how it came to be, where it goes); `docs/INVARIANT_CONTRACTS.md` (who owns what, what is broken); `TASK_QUEUE.md` (all wishes in the user's own words);
`GAME_SPEC.md` (what exists, which file does what, tests). Plans: `PHASES_3_TO_13_PLAN.md`, `BIGGER_WORLD_PLAN.md`, `PHYSICS_PLAN.md`, `REALISM_PLAN.md`, `STORY_NOTES.md`,
`GAME_DESIGN.md`. Blender: `BLENDER_LIST.md`. Movement recordings: `tools/motion/README.md`.

Everything the user said, word for word with its status: `USER_FEEDBACK.md`. The order of all work: THE COMPLETE LIST at the top of `TASK_QUEUE.md`. How large games solve things: `AAA_METHODS.md`.

## 1. What the game is

A 3D Muslim life simulation for adults in a fictional modern city, in Godot 4.7.2 (GDScript, Jolt physics at 60 ticks, Direct3D 12 on the user's computer).
One is born to the adhan, grows up, grows old and dies, and is prayed for. Choices tilt the scale (mizan), people remember, tawbah is always open.
Beside the story there is an open city ("Explore") with vehicles, shops, homes, work for others, crime and its consequences.
The user judges it against big commercial games and wants AAA quality step by step, with real physics, real recordings for movement and models from Blender.

## 2. Where everything is

| What | Where |
|---|---|
| Repository (public, and stays so: decision of the user, 28 December 2026) | GitHub `mdadnanofficial123-create/mizan-game`, branch `main` |
| The user's own copy, always equal to `main` | `C:\MyVibeGame`, project in `godot_project`. The user plays and has the editor open here. Never work in it, never stop their Godot |
| Working copy | `C:\MyVibeGame\.claude\worktrees\mechanics-fixes`, branch `mechanics-fixes` |
| Copy for the full test and the push | `C:\MyVibeGame\.claude\worktrees\final-set`, branch `final-set`. Do not touch it while a test runs |
| Paused work of earlier sessions | the other folders in `.claude\worktrees`, see section 8 |
| Godot | `C:\Users\minis\Downloads\Godot_v4.7.2-stable_win64.exe\` (a folder), in it `Godot_v4.7.2-stable_win64_console.exe` |
| Blender | started by `%LOCALAPPDATA%\Microsoft\WindowsApps\blender-launcher.exe`, always in the background with `-b --factory-startup`. Never touch the user's open Blender |
| Recordings of movement (raw, NOT in git, must never be) | `C:\MyVibeGame\third_party\motion` (Mixamo, CMU, Quaternius) |
| Scripts for testing and pushing | `tools/run`, usable from every working copy (28 December 2026); logs in `<copy>/.run` |

The branches of the working copies exist only on this computer. GitHub has `main` and the tags.

## 3. State on 28 December 2026

**29 December 2026, late: `afda39d` is out** (T9, people far off). `4f64ef4` is out: T12, first part. `scripts/systems/mind.gd` is the one owner of what people make of a deed: `happened(deed, place, victim)` for those who see it, `wronged(person, deed)` for the one it was done to, `crashed(car, force)` for the other driver, `lost_car(person)` for a driver pulled out. `always`, `driver_does` fix the answers for tests. `scripts/world/alight.gd` lets anybody get out of a car and in again. Bot `mind`, film `tools/run/pictures/mind.gd` (SCENE=crash, door, seen). **The user wants a pause after this push; begin nothing new until they say so.** Then T12e part A first (recordings baked in Blender, a trial with three clips), T12b with gestures, T12e B, T12d, T12c.

**29 December 2026, night: `fb11849` is out** (walk, names and map, shop doors and nights, small faults, first part of speed; 74 of 74 bots, 1565 checks). The next push holds elders, sneaking, shop names (`data/shop_names.json`), the map in a modern look (`tools/world/modern_map.py`) and fewer stutters. How to find a stutter: `WHY=1` with `tests/soak.gd` names the system, `TRIP=700` with `tools/run/pictures/clock.gd` the single call. Then T4d (plan only), T5, T6, T7.

**29 December 2026, evening: `e94eb30` is out** (T8a to T8c; passengers made cheap after `deb265a` had cost 8 pictures a second). On the branch: T9, `scripts/world/afar.gd` with `assets/shaders/afar.gdshader`; figures baked by `tools/people_afar.gd` (run again after new people or a new walk); bot `afar`, film `afar.gd`. T10 is to be shown first and T11 needs a yes for downloads, so T12 comes next.

**29 December 2026, afternoon: `3adb810` is out** (T7 vehicles, T8 everyday moves; 1663 checks). On the branch after it T8a to T8c: `scripts/coach.gd` is the one owner of the bus ride, `scripts/world/passenger.gd` knows the steps and seats of bus and train, `trains.gd` does the same on rails; rows of the masjid in `crowd.gd` (`row_place`, `back_place`, exact places in `walker.gd`); clothes beneath others give way in depth (`character_look.gd` `_give_way`, `person.gdshaderinc`), gowns straightened in `tools/people_weights.py`. Films: `rows.gd`, `coach.gd` (`RIDE=bus|train`, `PART=off`, `WHO=girl`), `clothes.gd` (`MOVES`, `SET`). Then T9.

**29 December 2026, midday: `9d0695e` is out** (T5 first part and the controller T6). On the branch after it: vehicles T7 (`wheels.gd` is the one owner of wheels, bar, fork and side stand, also of the bicycle; tipping in `drive_car.gd` `_tip`, `balance`, `HIGH`; `rollover.gd` takes over at the same place and speed; `breakage.gd` `_rolls`; `airport.gd` `work` for legs and flaps; bot `machines`; films `bars.gd`, `over.gd`, `drive.gd`, `limbs.gd` in `tools/run/pictures`). `ship2.sh <commit> rest <tested commit>` goes on behind the bots when only a test was at fault.

**29 December 2026, morning: `5187f52` is out** (what is named above; 74 of 74 bots, 1569 checks). On the branch after it: T5 first part (umbrella `scripts/world/brolly.gd`, ways out of vehicles in `rides.gd`, hands at doors) and T6 controller (`scripts/pad.gd`, buttons in `controls.gd` `PAD`). Films: `tools/run/pictures/umbrella.gd`, `getout.gd`, `onto.gd`, `hands.gd`. The hips of a recording, not the model, tell where a body is (`Wheel.hips_at`).

**PLAN OF THESE PUSHES: `NEXT_PUSH_PLAN.md`** (walk and body, smooth streets, names and map, shop doors and nights, small faults of the audit). Plans only, waits for the user's yes. Order with modes: top of `TASK_QUEUE.md`. **NEWEST (29 December 2026): the camera (F2) is out as `42c1e0b`** (72 of 72 bots, 1522 checks, 87 pictures a second (82 before in the same test)). Played through on film by the builder at the user's wish; the user has not played it yet. Story: `STORY_PLAN.md` waits for approval; what the world needs for it: W1 to W23 in `TASK_QUEUE.md`. Order of all work: "THE ORDER" (T1 to T38) at the top of `TASK_QUEUE.md`. Next: show the plan of walk and body (T1). Everything about it: `CAMERA_PLAN.md`; code `scripts/world/view.gd` (replaces `boom.gd`), `assets/shaders/before.gdshaderinc`, watcher `tests/view_watch.gd`, bot `view`, films `tools/run/pictures/views.gd`. Two copies must not start at the same time right after a shader was changed: both crash while they translate it; one start alone first.

**Last (29 December 2026): hands first.** After the film the user chose to convert the clips with recorded fingers. 23 clips from Mixamo are baked for all eight bodies by `tools/blender/onto_body.py`
and read by `recorded.gd`. The files lie only on this computer (`godot_project/assets/ready/motion/baked`, left out by `.gitignore`), copied by hand into the user's copy, until the user decides about the public repository.
Out as `ef553c8`: 78 of 78 tests clean with the new files in place, 82 pictures a second against 83 before (within the scatter). After it three quick tasks: vehicles never rest half tipped, calmer hips, small sights (`BUG_LOG.md`).
Out as `1ffb2b5` (77 of 78 bots, the last one clean when run again; 85 against 84 pictures a second).
Not pushed yet: 21 buildings of the island made a little smaller so that none stands on a road (`plots.json`); it needs the next full test.
**Movements are parked. New direction (user, 29 December, night):** activities one can play, police and jail, the whole world, then story. Paused before the first of it; begin at "DECIDED" in `TASK_QUEUE.md`: the map of the new Noor Quarter is approved (`NOOR_QUARTER_PLAN.md`); order: cycle and swimming race, then the quarter, then archery.

**NOW (28 December 2026, late night): the user chose Mode 1 and the order recommended by the audit.** Step 1 is built and out as `eef1445` (71 of 71 bots clean, 1498 checks): the 15 small faults, with A5, C9 and K9, and the cheap features of Godot. What was wrong and why: the last rows of `BUG_LOG.md`.
New: `player.gd` `step_to` (the one way the game walks the player), `world/low_beam.gd`, `world/pour.gd`, `systems/stains.gd` (decals), `systems/mirrors.gd` (room reflections), bot `steady`, `tools/run/movie.sh` (every single picture, finds flicker), `pictures/step1.gd`.
Open from that package: gamepad (N45), asking whether a body fits before each shift (N10).

**Push 3, out as `38f3133`, 70 of 70 bots clean:** `cutscene.gd` (scenes with camera, shared), `quran.gd`, `books.gd` `library()`, `taps.gd` (water), `shoes.gd`, `washing.gd`, `feeding.gd`, `cat.gd` and `duck.gd` (models in `tools/blender/outdoors.py`), `keepers.gd`,
`saddle.gd` (getting on and off what is sat on astride, pedalling), lights of vehicles; `paces.gd` (first step, stopping, turning, stairs). Tests for it: bots `taps kindness keepers salah park_life rides`, `tests/gait.gd`, pictures in `tools/run/pictures`.
What is still open in it: `TASK_QUEUE.md`, push 3. The acts of worship wait for a person of knowledge.

**First, `git log origin/main` tells what is out.** `38f3133` (28 December 2026, night) is the last push looked up; `8be15a1` before it was push 2, with the bundle below in it. The one before, `4f2f5ea`: no more lag at stalls (one budget, `tumble.gd`), wardrobe moved, soft change between simple and detailed houses,
lens effects tuned (user: keep the tuned ones, on at first, each with its switch in the settings), one thing in the hand with the key T. Files: `GAME_SPEC.md`, section "Smooth play, soft changes, one thing in the hand". What was wrong and why: `BUG_LOG.md`.

**The bundle after it, on `mechanics-fixes`:** four jobs joined (stall roofs and awnings carry, torn cloth, clothes, lighter plants; front door of the bus, steps of the truck, phone as recorded, reading; exact solid shapes of street furniture, fixed furniture, aircraft, trees;
kitchen, home and offices as Blender models with loose things that belong to somebody) and speed: at most 10 goods of a stall with physics, scripts that ask less often, many moving bodies take turns, what stands behind buildings is not drawn.
`solids.json` holds only what moves; what is fixed gets the very mesh that is seen (`fitted.gd` `exact`), so 4 entries there are right.
Then every ordinary book can be read (`books.gd`), and the last parts of the stalls: `heaps.gd` (wreckage at rest leaves the physics), shapes prepared in the real colours, dents on a second thread.
Next: "PUSHES" at the top of `TASK_QUEUE.md`. Older state:

**Crash version:** `198941f`, the crash version with solid broken pieces. Full test: 59 of 59 bots clean, 1157 checks. `C:\MyVibeGame` and `final-set` stand at the same commit.

**The crash version (branch `final-set`):**

- Heavy things are pushed and pulled as in Mixamo recordings, with both hands on them.
- Damage goes by what is hit: walls most, vehicles by weight, breakables little, people next to none; the person gets the injury.
- All ten vehicle types are solid as hulls cut from their Blender model (`tests/hulls.gd`), driven, in traffic and parked.
- Several people hit at once all stay and need help; nobody turns into an unseen obstacle. People thrown out walk round fences and vehicles.
- A scooter that is hit stays a whole scooter with dents of its size. A car that nearly turned over rolls on with its speed.
- One stands on the bonnet and roof as they are seen. Smoke hangs together, no balls. Rear window and mirrors of the three-wheeler are attached.
- Vehicles that stay in touch no longer count as crashing 60 times a second (it burnt cars after a small bump).
- **The hang:** the game could stand still for ever after a crash. Cause: `for c in known` over a Dictionary whose keys are vehicles. Two freed objects count as the same key in Godot,
  so stepping from key to key goes round in a circle. **Rule: never loop directly over a Dictionary with nodes as keys; loop over `.keys()` and throw freed ones out.** Mended in `wreck.gd` for `known` and `others`.
  Tests `smash_car, smash_truck, smash_motorbike, smash_tuktuk, smash_sport, smash_bus`, `smash`, `tempers` guard all this.

- **Things that fall:** `scripts/systems/footing.gd` looks back on the way of every awake thing; what passed a floor or wall between two steps is set down on the side it came from (at most three times in 4 seconds, or wedged things tremble).
  A broken piece made only of small parts had no solid shape at all and fell through the ground (`_loose` in `breakage.gd`): now every piece has one, checked by the bot `breaks`.
  What fell stays until the morning; beyond 160 goods or 140 broken pieces some go that are far away or out of sight. User: what one can pick up or use and larger broken parts have to stay; small bits (under 35 cm) may vanish (`make_room` in `breakage.gd`, in `mechanics-fixes`). Bot `resting`.
- **Cloth, leaves, grass:** the shaders took time times strength of the wind, so everything jumped with every change of the wind, worse the longer one played. They now follow `wind_way`, the strength added up (`nature.gd`). **Rule: never multiply TIME by something that changes.**

**The batch of 28 December 2026 (umbrellas, hinged doors, exact broken pieces, lens effects), from `mechanics-fixes`; `git log origin/main` tells whether it is on GitHub. What was open in it and is done now: wardrobe and fridge doors (solid shape follows the door, bot `hinges`), pictures and cost of the lens effects (`tools/run/pictures/lens.gd`, 1.1 ms together, flicker measured in one view), flicker of lit windows. Faults: `BUG_LOG.md`. Four jobs run side by side in `.claude/worktrees/agent-*`, branches `worktree-agent-*` (cloth and plants; vehicles and phone; exact shapes; kitchen and home). As it stood before:**

| Part | State | Files |
|---|---|---|
| Umbrellas and walking sticks of people fall when they are hit, roll, can be picked up; the owner takes them back | built, seen in a picture; bot `belongings` passed at 23:44 on 27 December | `scripts/systems/belongings.gd`, `walker.gd`, `alive.gd`, `player.gd`, `tools/blender/things.py` (`umbrella_open`) |
| Wardrobe and fridge as Blender models with doors on hinges, real goods inside; room doors solid while they move and push people back a step | built, script check clean; seen in one picture (23:54, 27 December): both wardrobe doors open fully (1.85), clothes and food inside. The solid shapes are not in `solids.json` yet (`FITTED only now` in the logs) | `tools/blender/indoor.py`, `scripts/world/hinged.gd`, `fittings.gd`, `prop.gd`, `props.gd`, `door.gd` |
| Haze, light motion blur, grain and bloom, each with a switch (settings, Picture; the user said yes) | built, script check clean. One set of pictures exists, one rough timing: 11 to 17 ms a picture in all settings, too uneven to judge. The last change (`0c9a71c`: a shader of its own copies the picture, stronger bloom) is not tested as a whole | `assets/shaders/lens.glsl`, `lens_copy.glsl`, `scripts/world/lens.gd`, `options.gd`, `day_light.gd` |
| Broken pieces and torn off vehicle parts are solid in their own shape, not as a box; small bits (under 35 cm) go first when there are too many | built, bots `breaks`, `smash`, `crashes` passed; no full test | `piece_shape` and `make_room` in `breakage.gd`, `_fling_part` in `wreck.gd` |

## 4. What to do next, in this order

**Read `docs/AUDIT_2026-12-28.md` first:** 146 findings from filming the whole open world, with proof, comparison and a proposed order. Beside it `docs/GODOT_CAPABILITIES.md`: what the engine can do and Mizan does not use, with measured costs. Step 1 of its order is built. The camera plan is written (`CAMERA_PLAN.md`) and waits for the yes. **Next: show the user the plan of each of the four foundations before starting it:** camera (F2), walk and body (F1), actions (F4), vehicles (F3).

The list below is older and comes after that choice. Since 28 December 2026, midday, "PUSHES" at the top of `TASK_QUEUE.md` counts. The list here gives details for it.

1. Done: `198941f` is pushed.
2. Done: `mechanics-fixes` holds all of `main`.
3. Loose things, what is left: the user plays it and says whether anything still sinks or vanishes; the bot covers goods, not yet things in homes and offices, vehicles driving over things, or a person standing on them.
4. Cloth, what is left: torn cloth that falls (`_drape` in `breakage.gd`, a soft body, at most 6; the oldest vanishes in sight) was not looked at; clothes of people in movement; the roof of a stall lets one through.
5. Finish the three parts of the table in section 3. Pictures with `tools/run/pictures/drop.gd` and `cup.gd` (its camera uses places local to the house as if they were in the world: take the global place of the door).
   New shapes: `AGAIN=1 -s tests/solids.gd` with a window (about 80 s), then `tests/fit.gd` headless. Haze, blur, grain, bloom: a picture with each switch on and off, and the speed test.
6. Built, see the table in section 3: broken pieces have the shape of the piece.
7. Every asset: "if you are doing it for assets which are not yet built in blender first build the blender design then put the collision polygon". List in `BLENDER_LIST.md`. Boxes still used by code:
   `rides.gd`, `boats.gd`, `gym.gd`, `lift.gd`, `pilot.gd`, `theft.gd`, `trains.gd`, `bridges.gd`, `kit.gd` `block`, `panels.gd`, `railway.gd`, the body of `walker.gd`. And about 125 small mismatches named by `tests/collisions.gd`.
8. Everything against everything, with top speed and edge cases: table at the end of `TASK_QUEUE.md`.
9. Full test, push, short note.
10. Then the list "Order by quickest win and highest return" in `TASK_QUEUE.md`: stutters (50 to 85 ms at the first breaking); phone and reading open; loose things in homes and offices; bus and truck in and out; fighting moves;
    blood and bruises; smarter people; story outline for approval; real people in cars (branch `drivers-wip`); every door and lid; Blender batches 2 to 8 with breaking by material; surface relief; clothes; police, court, prison;
    animals and horse; gym, ring, barber, clothing shop; cargo ship; Noor Quarter (plan first); bigger world and Mecca (paused); voices, sound, music (plan with the user).

Owed to the user: a list of all motion libraries with links; the list of the recordings in store by movement; the walking stick tried in the running game; at the very end the list of everything made or corrected in Blender (kept in `BLENDER_LIST.md`, still to add:
open umbrella, wardrobe case, doors and clothes, fridge case and doors); and to be told that Mixamo has no ordinary choke hold, no reading while standing and no climb up into a truck.

## 5. How the user wants to work

Their words are in `TASK_QUEUE.md`; `CLAUDE.md` has the rules. The most important ones:

- Every asset from Blender by a script in `tools/blender`, in named parts, each part of one real material with weight, exact solid shape, breaking by material. Collision is checked again after every change of a model.
- Every movement from real recordings (Mixamo first); by hand only when none exists. Raw Mixamo files never go into git. They are downloaded one by one with the ordinary button on the site, signed in by the user; no scraping, never type a password, never sign out.
- Build 5 to 6 things, one complete test, mend, push, short note with what was pushed. Each push has to be stable: "no errors or issues or bugs". Small changes (up to 120 lines) go faster.
- One task at a time, the parallel sessions stay paused. Save tokens: read only what is needed, print only failures.
- No money is spent. Licences must allow use in a game; CC-BY needs a row in `data/credits.json` (settings page "Credits", agreed by the user on 28 December 2026). Downloads need a yes (free motion recordings have it; Microsoft Rocketbox people and Poly Haven do not yet).
- Screen: small texts, subtitles as "Name: words" without a box, no names above heads, the plum colours stay, money always shown, no more HUD work unless asked.
- New phases (8 and later), the story, new district layouts and the use of Mecca are explained first and wait for a yes.
- Never change the `id` of a choice or mission; old saves must open.
- Religion: no picture of prophets, angels or the unseen; adhan and Qur'an never by a computer voice; hardship is never proof of sin; no gambling or interest as fun; a person of knowledge has to check Arabic, rules of worship and the Mecca map.
- Nobody can hurt a child. Blood without torn limbs or open bodies, with a switch that leaves only bruises. Previews show people dressed. Hot-wiring is a game of signs and timing, never real instructions.
- Answers in plain words, short, with what is not finished said openly.

Ideas that wait for a pick by the user: shadows that get softer with distance from the thing (with a switch; tried once as `light_angular_distance`, the edges breathed), denser plants, more particles, more of the city put together by code from Blender parts.

## 6. How to test and push

Commands are for Git Bash. `G=/c/Users/minis/Downloads/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe`. Always add `</dev/null`.

1. After new scripts or assets once: `"$G" --headless --path godot_project --import`.
2. Script check: `"$G" --headless --path godot_project -s tests/check.gd`. It must say `CHECK 0 scripts cannot be loaded`.
3. One bot: `PLAN=smash LEAN_MESHES=1 "$G" --headless --fixed-fps 60 --path godot_project -s tests/play.gd`. It ends with `RESULT smash: 0 failures`. Some at once: `few.sh <bot> <bot>` from `godot_project`; 4 to 7 at a time, about 1 to 2 GB each.
   A new bot is a function in `tests/play.gd` and one line of its own `"name": await name()` in its list; `bots.sh` finds it there. For the open city its name also has to stand in the two lists above it in `_initialize` (normal speed, `start_exploring`); without that it runs in the story at 16 times the speed and proves nothing.
4. Full test and push: commit in `mechanics-fixes`, `git -C .../final-set merge --ff-only <commit>`, then `bash tools/run/ship2.sh <commit>` (add `nospeed` to leave out the speed comparison). About 12 minutes: import, all bots on a copy, roads, map, street line, leaving, island stress, speed
   against the user's copy. It pushes to `main` only when everything is clean and at most 20 % slower, then updates `C:\MyVibeGame` if that is clean and the game is closed.
5. Small change: `quick.sh <commit> <bots>`.
6. Speed by hand, only while the user is not playing: `mizan_run.sh alone bash ab.sh /c/MyVibeGame <working copy>`.

All jobs go through `mizan_run.sh light|alone <command>`, a queue that keeps memory free. The scripts stand in `tools/run` and find their paths by themselves (`env.sh`).
Stop only processes you started, by their number; the user's editor is a Godot process too.
With every step the project files are brought up to date in the same commit (rules in `CLAUDE.md`). Commits end with a co-author line of the model.

## 7. How the code is built, and traps

- `scripts/courtyard.gd` is the main scene; `world` (`city_world.gd`) builds the city; `scripts/systems/city_life.gd` holds all systems of the open city, one file each, reached as `game.city.<name>`. The full table is in `GAME_SPEC.md`.
- Use explicit types. A typed loop `for c: CharacterBody3D in list` fails on freed objects: loop as `Variant` and ask `is_instance_valid`. Lambdas take a copy of local values: share through a Dictionary.
- No node calls on worker threads. The shared lock only through `Kit.take()`. While `Kit.building` is true meshes are not on the graphics card.
- Models look along +Z; +X is the person's left. Everything of the city that is "inside" and the halls stand outside the map (x = -430).
- Only one person at a time can be the fallen one of `impact.knock_down`; further ones go through `impact.struck`.
- Tests must limit every wait, and a test that runs longer than usual is looked into, not started again: that is how the hang was found.
- To find a hang: a thread in the test that watches `Engine.get_physics_frames()` and prints a mark (`Engine.set_meta`) that the suspected code sets.
- Python on Windows does not know `/tmp`. Generated `.bin`, `.glb` and `.json` in `assets/ready` come from the scripts in `tools`, never edit them by hand.

## 8. Unfinished branches (only on this computer)

| Branch | Last commit | What it holds |
|---|---|---|
| `mechanics-fixes` | see `git log` | section 3, the current work |
| `claude/bigger-world-82e614` | `0d22a3f` | step 4 of the bigger world: first street of Crescent Heights. Paused by the user, last loading change not tested |
| `claude/recorded-motion-265847` | `fb88bbd` | knee fix in `rig.gd`, not tested, do not merge |
| `claude/physics-mechanics-542ede` | `9febf7c` | wind and wake; the content was merged to main later, compare before use |
| `claude/plants-e94426` | `d8b0af1` | lighter grass, crops seen from far, trees by place |
| `claude/street-models-bf12e3` | `4b40716` | street pieces on curved roads; taken over by the bigger world, compare before use |
| `drivers-wip` | `2c14724` | real people at the wheel, begun |
| `batch12-steps` | | single steps of batch 12, already in main as one commit |

## 9. Known faults

The newest, from the user's play test of push 3, stand at the top of `BUG_LOG.md` and in `docs/INVARIANT_CONTRACTS.md`. Below the older ones, some mended since.

- `tools/blender/indoor.py` has two functions called `fridge_case` (the shop's glass-door fridge and the new hollow one at home). The later one wins, so the shop fridge is missing from `indoor.bin`. Nothing in the game places it now. Give one of them another name before the file is built again.
- Stall roofs let one through; torn cloth was not checked for trembling (section 4).
- Stutters of 50 to 60 ms when something breaks for the first time (more than that fails `tests/lag.gd`). About 31 pictures a second in the slow parts of the last speed test; the goal is 60. Much graphics memory in Crescent Heights.
- New goods on shelves can be bought only where the shop sold them before. Things in homes and offices are not loose yet.
- Truck window broken with a raised fist, not a recording. Children and the right-hand door use older movements.
- Feet and knees go into walls for some frames while climbing (`tests/climbs.gd`). Fences and walls above 2.45 m cannot be climbed.
- Clothes cut through or stretch in some movements (`tests/people_shapes.gd` does not pass). Somebody who was hit may get up right beside the traffic.
- Landing gear and flaps cannot be seen. Being caught by the police is still a scene of text.
- About ten pauses of 10 ms in 24 seconds of driving, at random places; cause not found (`NEXT_PUSH_PLAN.md`, T2). Children walk with recordings of adults.
- Never played by a person as a whole: phases 1 to 5 were tested by bots; the user plays parts of it and reports.

## 10. What was built, from the start

Phases: 1 modern world, 2 characters, actions and worship, 3 core mechanics, 4 bigger map and vehicles, 5 living streets, 5B play test batch: built. 6A crime and police: stealing, grappling and weapons built, police, court and prison not.
The desert of the first version was replaced by the city on 26 December. Every pushed step, oldest first (read from git; merges and pure notes left out):

- 26 Dec 12:58 `bd56ab5` Initial commit: Mizan with phase 1 (birth and childhood)
- 26 Dec 13:16 `46a2c81` Add plans for phases 1 to 6
- 26 Dec 13:23 `85fc2a8` Phase 1 step 1: city layout, life stages in data, versioned saves, deed memory
- 26 Dec 13:25 `0b8163e` Bring progress and game plan files up to date, and add rules to keep them so
- 26 Dec 13:37 `ed3036b` Phase 1 step 2: modern HUD, subtitle dialogue, minimap, doors and usable objects
- 26 Dec 13:53 `f817df5` Phase 1 step 3: streets, traffic, city sky, skyline and city sound
- 26 Dec 14:00 `677860e` Widen the plan: furnished home, walking people, bigger map, vehicles, clothes, actions and voices
- 26 Dec 14:15 `6315a9a` Phase 1 step 4: furnished home
- 26 Dec 14:20 `841881f` Phase 1 steps 6 and 7: bigger city with districts, full map and traffic on every road
- 26 Dec 14:31 `4ce434a` Phase 1 step 5: walking people with different looks and daily routines
- 26 Dec 14:37 `c529c27` Phase 1 steps 8 and 9: bicycle, bus, car, Explore mode and clothes
- 26 Dec 14:44 `8f0862c` Phase 1 steps 10 and 11: masjid, acted-out wudu, stocked shop, market, cats, football, errands
- 26 Dec 14:59 `318d6e0` Phase 1 steps 12 and 13: modern menu, birth room and story, desert code removed, fuller congregation. Phase 2 plan
- 26 Dec 15:35 `5b7355f` Phase 2 steps 1 to 4: new people, movement, sitting and choosing your look
- 26 Dec 15:55 `df4c0f4` Phase 2 steps 5 to 10: action wheel, defence, sport, full wudu and prayers
- 26 Dec 16:19 `353660a` Widen the game plan to 13 phases, open world first
- 26 Dec 16:49 `e97e7d5` Phase 3: open city, body, bag, shops, cooking, phone, repairs, weather, water and climbing
- 26 Dec 17:23 `bda81f4` Phase 4: wide city, vehicles, traffic law, discovery; lag removed, recorded sound, animation layer
- 26 Dec 17:40 `ab955b8` Phase 5: living streets with 45 encounters, an event director, people who talk, and good works
- 26 Dec 18:04 `1a4cbd7` Backup: real gaits, wudu at low taps, health, vehicle hits and damage, meals, fighting and training corner
- 26 Dec 18:34 `151171f` Phase 5B: body and blood, fighting, homes, railway, airport, boats, new vehicles, better climbing
- 26 Dec 18:41 `ccf3fe1` HUD: nothing covers anything else, new look for the bars
- 26 Dec 18:47 `8725d2b` Stealing, grappling and things used as weapons
- 26 Dec 18:54 `1ae3fc1` Loading screen with a real progress bar, date on the HUD, faster start
- 26 Dec 19:01 `bae5e6c` Phone that looks like a phone, raised in the hand
- 26 Dec 19:11 `d8bc76f` Bag and journal designs, a model for every item, right map arrow, route guidance
- 26 Dec 19:16 `03fde27` Six meters that change the game, fat and muscle that show on the body
- 26 Dec 19:29 `69c69d4` Every vehicle and aircraft can be used, settings menu with key mapping and content switches
- 26 Dec 19:57 `8af01e1` Every building can be entered: hospital, police, school, madrasa, gym, shops with real goods, stairwells and towers
- 26 Dec 20:05 `ad4fb70` Vehicles flood and sink, drowning and blasts can end the life, aircraft move smoothly, quiet autosave
- 26 Dec 20:13 `45274d3` Smooth draw distance: houses always drawn, small things and people fade, still pieces share one material
- 26 Dec 20:16 `781c697` People fade with a margin around the view
- 26 Dec 20:26 `faa8538` Textures with relief on walls, roofs, floors, roads and lawns
- 26 Dec 21:02 `112c542` Real shapes: trees, grass, a mix of buildings, windows, overbridges, soft edges; quicker loading
- 26 Dec 21:23 `efa7e26` Detailed furniture and interiors, no covered signs, City Hall porch, lighter loading
- 26 Dec 21:44 `d7979ba` Solid furniture in every room, Quran bookcases and the other simple pieces rebuilt in detail
- 26 Dec 21:56 `cbd36e4` Rain stays outside, warmer and richer light, a solid bicycle, still plants in rooms
- 26 Dec 22:03 `93f0a4d` People speak their lines aloud in conversations
- 26 Dec 22:11 `ae23186` Goods handed over the counter, real food in the hand, and a chase after a theft
- 26 Dec 22:24 `aa90d65` Pick up, carry and throw loose things, and 200 MB less memory
- 26 Dec 22:56 `283422f` Fix white and missing furniture after the main menu, with a test that builds the city twice
- 26 Dec 23:09 `1caa6ad` Building pieces modelled in Blender, weathered walls, stronger daylight, and Claude connected to Blender
- 26 Dec 23:22 `6e1a184` First version of all vehicles modelled in Blender, with rolling wheels, lamps and drivers
- 26 Dec 23:40 `71de902` Vehicles remade after real ones, with lamps that light the road, better paint and fitting collision
- 26 Dec 23:49 `3005eb1` Houses built from wall sections modelled in Blender: set-back windows, real front doors, shutters, glass fronts
- 27 Dec 00:12 `85ace91` Steady shadows and smooth sun and moon, new sky with drifting clouds, shop fronts, roofs and windows from Blender
- 27 Dec 00:21 `59ed95f` Far city with real window fronts, smooth change to the light version, glass lobbies with working front doors
- 27 Dec 00:47 `0ed9948` Rooms refurnished with 49 pieces from Blender, large rooms made smaller and filled, no hang when a new life begins while the plane moves; realism upgrade written down for later
- 27 Dec 01:43 `e030d40` Lamps, poles, signs, traffic lights and fences lean or break when a vehicle hits them; plan for the physics list
- 27 Dec 01:59 `b77d1fe` Vehicles have gears, weight on the springs, grip by surface and rain, and parts that suffer in a crash; cars sit on slopes
- 27 Dec 02:24 `8b88fb6` Shop and house windows, bus shelters and car windows break, by vehicles and by hard throws; the garage puts in new ones
- 27 Dec 03:52 `bb20657` Rooms, halls, stairwells, streets and bridges each have their own echo and tone, blended smoothly
- 27 Dec 03:54 `0ee9ccd` Layout of the bigger world as data, and the map drawn from it
- 27 Dec 03:55 `ff2ba45` Train tickets stay in your pocket, no more stuck rides, calmer rain, and a crash damages both vehicles
- 27 Dec 03:55 `016d26c` Passenger plane, small plane, helicopter and train modelled in Blender
- 27 Dec 03:57 `e6b6a47` Sounds behind walls are soft and dull, open doors let the street in, engines answer to the volume of the world
- 27 Dec 04:08 `8d15dec` Headlights no longer show a pale rectangle on the road in fog and rain
- 27 Dec 04:08 `cf8ec9a` The sound of a car that has left the street no longer raises an error
- 27 Dec 04:09 `ce1754b` New people: eight bodies with six faces each, picture-based skin and eyes, real hair, beards and clothes
- 27 Dec 04:10 `4d611b5` Recorded motion: fitting pipeline and loader, proved with synthetic files
- 27 Dec 04:15 `1a65920` Loose things have weight by size and material; heavy ones are dragged and pushed, things stack, tip over and sound like what they are
- 27 Dec 04:28 `d818d91` Plan of the bigger world with the list of Blender models, layout and map of Mecca, proof of curved streets that load while moving
- 27 Dec 04:29 `e8f5243` Island map approved by the user; every district is checked for Blender models before it is merged
- 27 Dec 04:32 `e18f59d` 15 recorded movements from the CMU library play in the game, with credits; heads put straight, steps lengthened for the run
- 27 Dec 04:34 `0f92e63` Picture and results of the streaming proof in the plan of the bigger world
- 27 Dec 04:35 `db6ef31` The island map is approved; the desert stands in the design
- 27 Dec 04:36 `e1c0d5c` Rain drums on roofs, cars and the umbrella; tyres, wind, people close by and the far city are heard by place, speed and hour
- 27 Dec 04:36 `c771044` The city steps back gently for a voice, for something loud close by and for the adhan
- 27 Dec 04:36 `f8159d8` No sound plays twice alike in a row, and no two engines of the traffic hum alike
- 27 Dec 04:37 `67302c9` Cars that leave the traffic no longer raise an error in the sound; bots remove cars and fail on script errors
- 27 Dec 04:40 `df54735` Test script: comment back at its place
- 27 Dec 04:40 `4528db1` Street lamps, traffic lights, street names and bus stop flags modelled in Blender; one kit for all street pieces
- 27 Dec 04:43 `9d2a877` The layout of Mecca is approved by the user; it waits for the review by a person of knowledge
- 27 Dec 04:44 `e1f0738` Water: things float or sink by weight, the river carries them and swimmers, splashes and wakes, boats gather and lose speed
- 27 Dec 04:49 `18d5a29` Kerbs with gutters and drains, worn road paint, covers, patches, tree pits, bollards, old quarter alleys and utility lines modelled in Blender
- 27 Dec 04:53 `0fcd3aa` Roads are a net of lines that may bend and meet at any angle; the city itself is unchanged
- 27 Dec 04:55 `b6c98e8` The layers bot measures the cost of the sound on a full street at noon
- 27 Dec 04:59 `776cc86` Step 1 of the bigger world in the plan and the spec: what was compared, tested and left open
- 27 Dec 05:03 `e1536e0` Rule: work done side by side must meet in the game; what the island still has to take from the street models
- 27 Dec 05:04 `8239bb5` Street and park trees, palms, fruit trees and bushes modelled in Blender, in three levels with a flat picture far away
- 27 Dec 05:04 `88a2943` Grass, wild flowers, flower beds, weeds at walls, reeds, fallen leaves and branches modelled in Blender
- 27 Dec 05:04 `82d0a10` Crops, vegetable beds and plants in pots modelled in Blender
- 27 Dec 05:04 `e43047a` Forest and desert plants for the bigger map: pine, fir, oak, birch, undergrowth, dead trunks, mossy rocks, acacia, tamarisk, succulents
- 27 Dec 05:04 `adc4d47` Plants in the spec and in the asset list
- 27 Dec 05:07 `5efb00b` Plan for street models on the island's curved roads
- 27 Dec 05:11 `dea1592` Keep the kerb colour and the short form of the street lamp, which the bigger world uses
- 27 Dec 05:12 `5db949b` Street models and curved roads fit together: junction check and kerb colour restored
- 27 Dec 10:41 `34741d4` Nine recorded movements in use, seen and measured on the new bodies; five more fitted but switched off
- 27 Dec 10:41 `8331165` A boat leaves a V of foam instead of rings, and an empty barrel lies deeper in the water
- 27 Dec 10:41 `612625f` Wind: gusts push loose things, wreckage and walkers, walls give shelter, and what was blown away comes back
- 27 Dec 10:45 `b5112e9` Island: the first row of tiles counts from beyond the ring line; road test knows the new street pieces (first bot run: 3 faults, these are the repairs, not run again yet)
- 27 Dec 10:55 `cfe4509` Blender pieces on the curved roads, bus line 7, tree pits, step sounds and a stricter bot (scripts load; bot not through yet)
- 27 Dec 11:03 `30cb59e` The big map and the small one in the look of the plan, drawn from data/world (map test passes; touched bots not run yet)
- 27 Dec 11:17 `ef71d92` Tyre test: up to three throws, since each spins differently; one task at a time from now on
- 27 Dec 11:19 `135a2e9` The bigger world, steps 2 and 3: the way into Crescent Heights, and the new maps
- 27 Dec 11:36 `39a2f00` Island tiles are built on the main thread when there is no window, whose mesh lists crash with two; stress test; ten city walls
- 27 Dec 11:36 `c16e47c` The map of the story ends at its frame
- 27 Dec 12:02 `c19900b` No freeze when the game is left while a tile is being built; rule: districts detailed and fast at the same time
- 27 Dec 12:16 `ca8e8d2` Step 4 of the bigger world approved by the user
- 27 Dec 12:46 `2c8d053` Roads that are not open yet are closed with rails and signs, and no unseen wall damages a car
- 27 Dec 12:58 `36dedad` Driving feel: slowing down off the accelerator, brake marks, exhaust smoke; the queue in the order of quickest win
- 27 Dec 13:14 `4150dec` Planes: a throttle that stays, air brake, flaps and rudder; a screen without key hints and small comments
- 27 Dec 13:41 `5470441` Smoke and fire worked out in Blender, lit by the sun, lamps and the flames; a crash always counts in full
- 27 Dec 13:56 `3fb0127` Drivers and people react in their own way, questions never stop the game, health and stamina only, cleaner screen
- 27 Dec 14:06 `a100d24` Every vehicle dents, smokes, burns and explodes in stages; exhaust like a real engine; nobody runs on an empty bar
- 27 Dec 14:34 `eb1f61e` Mended the shader for pressed plants
- 27 Dec 14:43 `5a06719` Plants bend and break, realistic road cracks, vehicles crash, roll over and lose parts, doors open; wrecks are solid and burn from the bodywork
- 27 Dec 14:51 `6014e0e` Late flames go out with their fire; the wheels test reads the new flames
- 27 Dec 14:53 `27fc3f3` Cracks are the same whether a road is built whole or in stretches
- 27 Dec 15:25 `86b0703` Modern HUD and map: speed ring, clear legend, minimap markers at any speed
- 27 Dec 15:46 `966dab7` Rectangular minimap, one modern look for the HUD, better grip in rain, blasts throw parts off, fewer stutters
- 27 Dec 15:52 `a043cb6` Quieter HUD: coins, Deen, Barakah and missions only when they change; vehicle and place names; new font; nearer camera
- 27 Dec 15:56 `dbc9681` Clean time and prayer line, no border round the minimap, first theme colours back, Deen and Barakah in the journal
- 27 Dec 16:06 `8687d62` The money always shows
- 27 Dec 16:11 `828511b` Rule: small updates are tested fast and pushed at once
- 27 Dec 16:15 `914bfe2` Smaller text over the picture: places, vehicles, money, time, speed, messages
- 27 Dec 16:44 `452c7b8` Batch 11: rolling over, people who talk, things that break differently each time, your people on the map, headlights on the road
- 27 Dec 16:53 `a9b72d2` Nobody chats right after a quarrel
- 27 Dec 17:49 `95db43f` Batch 12, first part: recorded standing, jumping, climbing and getting up, bodies that fall loose, walking stick in the bag, free fall and a parachute that one opens
- 27 Dec 18:05 `9fcef16` The ladder check waits until the climb out of the water is over
- 27 Dec 17:57 `222e3c2` Knock-downs from blows, kicks, trips and wrestling fall loose; muscles hold on while falling; a car takes the legs first
- 27 Dec 19:31 `0222d3d` Batch 12, second part: loose bodies with a person's joints, climbs of every height from recordings, solid planes and trains
- 27 Dec 19:47 `61c989f` Trains hit whoever stands before them, tests wait as long as the recorded moves take
- 27 Dec 20:51 `c0da355` Everything is solid as it is seen, ladders by the rungs, lying, sitting, lifting and throwing as recorded, car door stays open until one sits
- 27 Dec 20:52 `dfe3efb` Shapes that are not ready beforehand are named
- 27 Dec 21:07 `9bc5c8f` Things in the hand and loose things from Blender, each part of a real material with its real weight; taken vehicles no longer hop
- 27 Dec 21:25 `be93c07` Market stall from Blender that breaks by material: beams crack, cloth tears and falls as cloth, fruit rolls off
- 27 Dec 21:44 `86225ca` A street scene finds another man when its trader is busy
- 27 Dec 22:07 `23082f4` 153 goods from Blender on shelves, stalls, tables and by the road: they fall, roll, are dented, break and spill, and can be eaten, thrown or put into the bag; cloth sways
- 27 Dec 22:18 `038c0af` Goods in heaps are drawn lighter, and those close by are looked up in small steps
- 27 Dec 22:22 `e4e3d58` Running diagonally bends in a curve without losing speed, and letting go of two keys no longer turns one round
- 27 Dec 22:33 `244b9a6` Heavy things are pushed and pulled as recorded, with both hands on them
- 27 Dec 22:50 `2782847` Crashes: damage by what is hit, vehicles solid as their models, nobody vanishes, rolls on after nearly turning over, smoke without balls
- 27 Dec 23:19 `2f90f70` Vehicles that stay in touch no longer crash again and again; crash bots one per vehicle
- 27 Dec 23:21 `e233171` WIP, not tested as a whole: umbrellas and sticks fall, wardrobe and fridge from Blender, solid doors on hinges, haze, motion blur and grain
- 27 Dec 23:25 `86a62ec` The game no longer stands still when a crashed vehicle is taken away
- 27 Dec 23:27 `a343387` Handover for whoever goes on without context, test and push scripts in the project; bloom with a switch (not looked at yet)
- 27 Dec 23:38 `87bfc4c` What falls stays above the ground and stays there; cloth and plants no longer jump when the wind changes
- 27 Dec 23:40 `a6e8b0a` What falls stays above the ground and stays there, cloth and plants no longer jump when the wind changes; full handover for whoever goes on
- 27 Dec 23:44 `7f7312d` Broken pieces are solid in their own shape
- 27 Dec 23:48 `198941f` No broken piece comes loose without a solid shape
- 27 Dec 23:48 `8eb0568` No broken piece comes loose without a solid shape
- 27 Dec 23:49 `ca0ea8d` Broken bits that nobody can use go first
- 27 Dec 23:50 `07ec59a` Larger broken parts stay where they landed, only small bits may go
- 28 Dec 00:26 `0c9a71c` UNFINISHED: blur and grain copy the picture with a shader of their own, stronger bloom; not tested as a whole
- 28 Dec 00:29 `c5b415e` Notes brought up to date: what is on GitHub, what is held, broken pieces, motion clips, the doubled fridge name
- 28 Dec 00:39 `bc4e006` Order of work from 28 December 2026 and the user's decisions
- 28 Dec 00:46 `6430905` Test and push scripts run from any working copy; small jobs side by side, one full test over all
- 28 Dec 00:48 `38ef284` Bug log: each fault with place, look, cause and repair; pictures and cost of haze, blur, grain and bloom
- 28 Dec 00:55 `4560692` Blender first, then the exact solid shape; bot for hinged doors, flicker tour of the city, no dark haze in fog (not yet tested)
- 28 Dec 00:55 `b9ded09` Shapes of what already comes from Blender come first
- 28 Dec 01:01 `f9a86e9` Queue: one or two tests at a time, one of them with a window
- 28 Dec 01:06 `ffacb97` WIP exact solid shapes
- 28 Dec 01:14 `54197a2` Lit windows no longer break up into noise at night, open doors are solid where they are seen, doors push people along walls, no dark haze in fog
- 28 Dec 01:16 `56c69c1` Bug log: cracks, stains and worn paint on roads are meant to be there
- 28 Dec 01:19 `bcb0136` Bot for hinged doors: a door may come to rest against somebody who stands at the counter
- 28 Dec 01:20 `63800d1` Crescent Heights: may not be from Blender everywhere yet
- 28 Dec 01:26 `1001d2d` Umbrellas and sticks that fall, doors on hinges, exact broken pieces, lens effects: solid shapes worked out anew, notes brought up to date
- 28 Dec 01:31 `0b89be6` Where to go on after the break
- 28 Dec 01:33 `95b0b1d` WIP, unfinished: kitchen, home and office things from Blender, loose things belong to somebody, solid indoor floors; full bots still to run
- 28 Dec 01:33 `f855c23` WIP, unfinished: bus front door and way in and out, truck steps, phone as recorded, reading, seats bot
- 28 Dec 01:34 `d935b77` WIP, unfinished: exact solid shapes of what comes from Blender (trees, house bays, balconies, trains, crafts, loose things in pieces), tests shapes and contacts
- 28 Dec 01:34 `4f681f3` Which of the four jobs go out first
- 28 Dec 01:34 `0ff92ef` WIP, unfinished: stall roofs and awnings carry, torn cloth lies still, clothes tear less, lighter plants
- 28 Dec 01:36 `edc9344` WIP: even pull of the clothes for all eight bodies
- 28 Dec 01:40 `c59bfd1` WIP, unfinished: things on the kitchen counter stand on it, not 9 cm above; round earth in the plant pot (model still to be rebuilt)
- 28 Dec 01:43 `247ff43` Bot glass: large parts and small bits each have a limit of their own
- 28 Dec 01:43 `dd5cd40` Where to go on: name of the script
- 28 Dec 01:44 `d294f49` Exact solid shapes for street furniture, fixed furniture, aircraft and trees; half-done parts taken out again
- 28 Dec 01:46 `c2c2a7b` WIP, unfinished: saved for the break
- 28 Dec 01:46 `6d49596` WIP, unfinished: saved for the break
- 28 Dec 01:46 `f70316b` WIP, unfinished: saved for the break
- 28 Dec 02:17 `e0e1572` Plan of the second push from the user's play test
- 28 Dec 02:20 `e92befc` Second push: effects are tuned, not just switched off; one thing in the hand at a time
- 28 Dec 02:23 `b5fd2db` Rule: soft change between simple and detailed versions; what the haze is for
- 28 Dec 02:25 `2deeaff` Performance first: one budget for all physics, measured in the worst case
- 28 Dec 05:20 `8fb2d45` Stall lag: one budget for moving bodies, small goods tumble without one, what lies still rests, torn cloth keeps its folds, shapes read once
- 28 Dec 05:23 `58d70f3` Lag test: shop, crash and crowd
- 28 Dec 05:28 `f5b5121` Bot stock: spilled fruit; the background task is fetched before the game closes
- 28 Dec 05:31 `c9ce7eb` Wardrobe stands clear of the corner; bot hinges looks for doors in walls
- 28 Dec 05:44 `575fb40` Soft change between detailed and light houses, street furniture and tiles; test approach
- 28 Dec 05:45 `70fd060` Lens effects tuned: clear air close by, blur only at speed, softer glow and grain; picture sheet
- 28 Dec 05:54 `6ec433b` One thing in the hand: umbrella and stick strike, are thrown with T and stored with B; one and the same stick; slim things in the wind
- 28 Dec 05:55 `b4f17c5` Notes for the second push; lag, soft change and long drive belong to the full test
- 28 Dec 05:56 `9958f3c` Bug log: the wardrobe moved by 42 cm
- 28 Dec 11:20 `4f2f5ea` Bot layers: an umbrella in the hand has to be there; ids of the new files
- 28 Dec 11:20 `445b822` Ids of new test files
- 28 Dec 11:20 `d32fc6d` Task queue: where the second push stands
- 28 Dec 11:25 `38944cb` User's choice: tuned lens effects stay on, each with a switch
- 28 Dec 11:27 `895487c` Bot settings: haze, blur, grain and glow each go off and on by themselves
- 28 Dec 11:47 `24c6ff2` Faster: at most 10 goods of a stall with physics; seats, faces, wind, shelves and far drivers ask less often; tools that show where the time goes
- 28 Dec 11:49 `9677755` Goal of the user: a bustling city; proposal how to carry it
- 28 Dec 11:58 `70500c9` Plan of the bustling city: three stages by distance, what is calculated instead of physics, ideas for the life of the city; first push noted
- 28 Dec 12:00 `a601c9a` Revert "Plan of the bustling city: three stages by distance, what is calculated instead of physics, ideas for the life of the city; first push noted"
- 28 Dec 12:08 `d9c77b0` Kerbs under a car scrape instead of stopping it; no question about a shelf that is gone; goods searched as fast as before; bots canvas and homely; research and requirements for the bustling city, approved by the user
- 28 Dec 12:09 `bb0238d` Plan: smarter people and their reactions, as asked for by the user
- 28 Dec 12:11 `a66aabe` How large games do it, compared with ours; solid boxes only for what moves
- 28 Dec 12:12 `43c6763` Rule of the user: work ahead, quick wins first, side by side
- 28 Dec 12:16 `b38823b` Hidden things behind buildings are not drawn; many moving bodies take turns; fruit does not hang in the air; feedback of the user word for word, one complete list of tasks
- 28 Dec 12:17 `fe7b5bd` Order and bundles of all tasks
- 28 Dec 12:17 `7f236c8` Awning checked as a thing that hangs on a wall; notes, assets and state brought up to date
- 28 Dec 12:18 `0012d94` Hidden things: what the trial showed
- 28 Dec 12:18 `b5fd7ac` All tasks in 15 batches, quickest and highest return first
- 28 Dec 12:27 `a9366fc` Mechanics: what is there and what is missing
- 28 Dec 12:29 `c7c2d0c` Mechanics in the order of the user: must-haves first, then optional
- 28 Dec 12:31 `a263018` Glass lies over hair and beards behind it; rule: first look whether a planned task solves a fault
- 28 Dec 12:32 `e3084fa` Rule of the user: solve the class of a fault, not the first case
- 28 Dec 12:58 `17a95ad` Umbrella and torch with two states, live wardrobe, fridge and stove screens, jump out of moving vehicles, doors stay as they were left; order by first impression
- 28 Dec 13:15 `41dc59a` Every ordinary book can be read; the full test follows free memory and processor; plan with cutscenes and prayer recordings
- 28 Dec 13:43 `46bfb20` Stalls break without a jerk: shapes prepared in their real colours, dents on a second thread, lighter falling cloth; wreckage at rest leaves the physics; piles come to rest; floors of rooms, library sofas; bot heaps
- 28 Dec 13:44 `94d35e7` Ids of the new files
- 28 Dec 13:56 `8be15a1` Settings page Credits with the licence of the engine; rule: obvious additions are a yes; bot heaps waits for the piles
- 28 Dec 14:18 `7c3ba07` Notes after push 2
- 28 Dec 15:31 `a602a30` Everyday moves from recordings with stairs and slopes; standing and getting up by gender and age; people come and go in dots; better cracks; whole lamp posts; slow pictures of the first drive
- 28 Dec 15:58 `6bbd74c` Prayer and wudu as scenes on recorded motion (in work)
- 28 Dec 16:26 `72e9ac2` Indicators, hazard lights, headlights by hand and brake lamps, traffic too; nobody drops onto the road when getting out
- 28 Dec 16:26 `c30e069` Shoes at the door, washing taken in before the rain, bread for ducks and cats
- 28 Dec 16:44 `577d63f` Usable water, reading the Qur'an, an hour in the library as scenes; bots for them (work in progress)
- 28 Dec 16:59 `93b3c0f` The first reading of the Qur'an is taught with a camera of its own; notes
- 28 Dec 17:03 `0cc7fd3` The keeper of a broken stall calls out and gathers his fruit; one can help, pay, or go away and be remembered
- 28 Dec 17:04 `6a78014` Cats from Blender: joints, paws that stay where they stand, sitting, walking, eating
- 28 Dec 17:14 `5e55845` Project files brought up to push 3; helping a keeper always finds a place
- 28 Dec 17:47 `b18e1fc` Getting on and off motorbike, scooter, quad and bicycle on recorded motion; pedalling from a recorded cyclist; knees, sleeves, camera and machine no longer jump
- 28 Dec 17:52 `81b1670` Join: getting on and off what is sat on astride, recorded pedalling, lights by hand; notes
- 28 Dec 18:02 `05364a8` Clothes that lie over others fit: aprons hang flat, vests lie close, nothing comes through from beneath
- 28 Dec 18:09 `0f15d62` Join: clothes in layers fitted anew; two checks follow the new movements; notes
- 28 Dec 18:15 `04d9c21` Dents belong to one thing alone; wreckage never stays switched off; no force on what has left the physics
- 28 Dec 18:39 `38f3133` A turn that is cut short is finished at once; the keeper does not give up early
- 28 Dec 19:03 `28fca95` Notes after push 3; bot heaps compares the same pieces
- 28 Dec 19:33 `a0a19cd` Feedback on push 3, word for word; a script that films a walk and logs the camera
