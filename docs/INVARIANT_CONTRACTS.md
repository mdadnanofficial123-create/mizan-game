# Contracts: what must always be true

A living ledger, begun on 28 December 2026 from the code at push 3 (`38f3133`). It says who owns what **today**, not how it should be.
Whoever changes a system changes its entry in the same commit. "Read" means found in the code; "measured" and "tested" name the test.

**State words:** KEPT, PARTLY KEPT, BROKEN, UNKNOWN. `DEFERRED:<id>` marks what waits for something from outside; the list is at the end.

**Words for every action of several steps:** ABORT (the player changes their mind), INTERRUPT (somebody or something stops it), TIMEOUT (it takes too long), SPEED and DAMAGE (what happens when it moves or breaks).
**Where a thing is:** WORLD, HELD, SEATED, STORED. These four are the goal. The code has no such state yet; it is spread over several variables.

## Overview

| Contract | State | Main fault |
|---|---|---|
| [PlayerControl](#playercontrol) | BROKEN | 31 scripts freeze the player (48 places), about 50 places set their position |
| [VehicleDoorSeat](#vehicledoorseat) | MOSTLY KEPT | Whoever gets out is given back only where the whole body stands free (`rides.gd` `fits`). Open: getting in on the right and beside walls is made by hand (D11), place of the player jumps on getting in (D7) |
| [HeldItemOwnership](#helditemownership) | MOSTLY KEPT | `arms.gd` owns what is in the hand, also in the save; one umbrella, in the hand (`brolly.gd`). Open: stick for walking and heavy things have owners of their own |
| [GroundClothContact](#groundclothcontact) | PARTLY KEPT | Feet hold, but the walk looks wrong; small cloth faults |
| [BreakableBudget](#breakablebudget) | KEPT | Limits stand in several files |
| [LODCullHysteresis](#lodcullhysteresis) | PARTLY KEPT | The crowd changes nobody who is watched (step 1); the hurt and the dead go only when far off and unseen (`crowd.gd` `may_go`); to be confirmed by the user |
| [VehicleBody](#vehiclebody) | PARTLY KEPT | Going over is one movement now, with the same place, speed and turn on both sides of the change. Open: one body for both; coming down on the wheels keeps only the speed along the vehicle for whoever does not drive |
| [Locomotion](#locomotion) | PARTLY | Three scripts share it; elders and children lack recordings of their own |
| [CameraOwnership](#cameraownership) | KEPT, not played by a person yet | One owner (`world/view.gd`); bot `view` looks for anybody else in the code |

## PlayerControl

- **Must hold:** one owner decides who moves the player. Every action can be stopped safely, and control comes back only when the body stands free.
- **Today (read):** `player.gd` `set_frozen`; each feature freezes, moves and releases by itself (`rides.gd`, `taps.gd`, `shoes.gd`, `books.gd`, `theft.gd` and others).
- **Since step 1:** `player.gd` `step_to` is the one way in which the game walks the player to a place: at most 2.4 m, at walking speed, against solid things, refused when blocked or down. Used by `taps.gd`, cupboards (`props.gd`) and knocking (`player.gd` `knock`). Tested by bots `taps`, `steady`, `homely`.
- **Broken:** `rides.gd`, `books.gd`, `theft.gd`, seats and others still move the player by themselves.
- **Goal:** one action runner with begin, steps, end and stop, a reachable place, and the largest distance one is led.

## VehicleDoorSeat

- **Must hold:** a door is shut, moving or open and is solid in each; a seat has at most one person; after any way out nobody overlaps the hull; a door left open stays where it was.
- **Owners (read):** `rides.gd` (`mode`, `car`, `stepping`: the player), `world/panels.gd` (angle and solid shape of a door), `world/ajar.gd` (doors left open: pushed, slammed, torn off), `systems/drivers.gd` and `systems/theft.gd` (other people), `world/saddle.gd` (what one sits on astride).
- **Branches:** ABORT getting in `_think_better`; INTERRUPT getting out: walking away ends the clip (`_step_out`, `runs`); SPEED `jump_out`; DAMAGE `thrown_off`, `let_go`.
- **Mended 29 December:** `fits` asks with the whole body, `_clear_of` steps farther out until it is free, `_apart` keeps player and vehicle passable only until they no longer touch (`jump_out`, `thrown_off`); `let_go` puts one beside the vehicle. **Open:** the place of the player jumps on getting in (D7); right-hand door and walls by hand (D11).
- **Tests:** bots `rides`, `seats`, `jumping` (stopped at four moments, no step inside; up onto the car from each side), `hinges`, `tests/saddle_watch.gd`.

## HeldItemOwnership

- **Must hold:** one thing in the hand at a time; it is in exactly one of WORLD, HELD, SEATED, STORED; it hangs on the hand; when its holder falls it falls.
- **Owners (read):** `systems/arms.gd` `hand` (tools, umbrella, torch), `systems/lift.gd` `held` (loose things), `player.gd` `carrying` (written from `courtyard.gd`, `books.gd`, `heft.gd`, `lift.gd`), `player.gd` `brolly`. `lift.gd` `hand_free()` puts three of them together. For others: `walker.gd` `brolly`, `systems/belongings.gd` when they fall.
- **Mended 29 December:** one umbrella (`world/brolly.gd`), fixed to the hand of player or passer-by, for every state from hanging to open. What is in the hand is saved (`in_hand`). **Open:** walking stick and heavy things have owners of their own; `carrying` is still written from four places.
- **Tests:** bots `belongings` (shaft in the fist in every state; save and load), `lift`, `heft`, `brawl`.

## GroundClothContact

- **Must hold:** a foot that carries neither slides nor sinks; cloth beneath never stands out through cloth above; hems do not go through legs, shoes or the ground.
- **Owners (read):** `world/alive.gd` `_plant` (feet), `world/paces.gd` (first step, stop, turn, stairs), `world/character_look.gd` with `tools/people_weights.py` (layers of clothes).
- **Limits measured by `tests/gait.gd`:** slip 25 cm/s, twist 140 degrees/s, 3.5 cm under the ground, change of joint speed 1300 (quick moves 1900). Clean at push 3.
- **Lesson:** `gait` was clean and the walk still looks wrong. These numbers say that feet hold, not that a person walks well.
- **Open:** `tests/people_layers.gd` fails 1 of 56 (apron of a boy over a kurta); belt of the apron when bending low; fold at the nape of the scarf; shoes through the hem when kneeling; bell-shaped hem of the abaya; gowns tear in the vault (`DEFERRED:CLOTH-01`).

## BreakableBudget

- **Must hold:** a crash never costs more than the picture can take; what is large or useful stays where it fell; only small bits, or what is far and unseen, may go.

| What | Most | Where |
|---|---|---|
| Things in the air without a body | 170 | `systems/tumble.gd` `MOST` |
| Goods of one stall with a body of their own | 10 | `systems/stock.gd` `STALL` |
| Goods out of their places | 90 | `systems/stock.gd` `MOST` |
| Large broken parts | 120 | `systems/breakage.gd` `MOST` |
| Small bits under 35 cm | 45 | `systems/breakage.gd` `BITS` |
| Pieces of torn cloth | 24 | `systems/breakage.gd` `CLOTHS` |
| Vehicles rolling over | 7 | `systems/rollover.gd` `MOST` |
| People who fall loose | 7 | `world/ragdoll.gd` `MOST` |

- What lies still for 1.5 seconds leaves the physics (`systems/heaps.gd`) and wakes when somebody comes near.
- **Measured at push 3** (`tests/lag.gd`, the user's computer): stalls 45 to 48 pictures a second at the hit, worst 34.8 ms; cars 65 to 67, worst 41.9 ms.
- **Tests:** `lag`, bots `breaks`, `heaps`, `resting`, `stock`, `smash`.

## LODCullHysteresis

- **Must hold:** nothing pops up or vanishes in sight; the distance at which something goes away is larger than the one at which it comes; nobody who is part of something going on is taken away.
- **Owners (read):** `world/kit.gd` (`SOFT` 14 m between detailed and simple, `fade_far`), `world/facade.gd`, `street_kit.gd`, `flora.gd`, `nature.gd` (distances of their own), `world/crowd.gd` `appear` and `watched` (people, dots for 0.9 s), `systems/heaps.gd` (goes to rest farther out than it wakes).
- **Weak:** `crowd.gd` has one single distance of 32 m and no band between coming and going; whether somebody is seen protects only those without a post.
- **Broken, cause not proved:** people thrown out of a vehicle vanish (user). Suspect: after getting up they go back to the crowd (`theft.gd` `_thrown`, `fight._resume`), which then fades them out by its own rules. To be filmed first.
- **Tests:** bot `popping`, `tests/approach.gd`, `tests/flicker.gd`.

## VehicleBody

- **Must hold:** speed, direction and turning never jump, whichever way the vehicle is being moved.
- **Owners (read):** `world/drive_car.gd` (a body moved by code, with a lean `tip` worked out beside it) and, above a lean of 0.52, `systems/rollover.gd` (a real body).
- **Mended 29 December (T7):** tipping follows from half the track and the height of the weight (`HIGH`, `balance()`), over the outer wheels; only when the weight is past them does the loose body take over, at the same place, with the same speed, turning about the same wheels (`wreck.gd` `over`, `rollover.gd` `let_go`). The upright picture in between is gone. A kerb turns the speed sideways into a turn. Each wheel goes up and down by itself (`_hang`), the body follows on its springs.
- **Wheels, bar, fork, stand:** `world/wheels.gd` is the only owner, for every vehicle and the bicycle. Hands ask it where the grip is (`saddle.gd` `grip`).
- **Open:** driving is still worked out by formula, not by four sprung wheels of a real body; what is pushed over the road in traffic goes by an amount (`o["push"]`).
- **Must hold:** with only ground under it a vehicle ends on its wheels, a side or the roof, never between (`rollover.gd` `_gives_way`; bot `rolls`, many throws: `tools/run/pictures/settles.gd`). Leaning on something solid it may stay.
- **Goal:** one body with springs and tyres for driving, tipping and rolling (proposal, not decided).

## Locomotion

- **Must hold:** speed and stride fit a real person; start, stop and turn have weight.
- **Chosen by the user, 29 December 2026:** the walk of today (2.15 m/s) stays, upright and with room for the arms; jog and run come from one person (CMU subject 16).
- **First step:** `paces.gd` `_set_off`: the coming gait from where a foot leaves the ground, 5 m/s for each second; from a walk into a run 10. No recording of its own.
- **Feet:** `alive.gd` `_plant` holds a standing foot by at most a tenth of the height; one that got out of reach is lifted before it is held again.
- **Fingers:** a clip baked in Blender (`onto_body.py`, `<body>.bin`) owns its fingers and says where the phone lies in the hand; `alive.gd` closes a hand over it only while it holds on to something in the world. Without the file the fitted clip plays.
- **Bearing:** lean and distance of the arms are numbers in `tools/motion/recipes.json` ("upright", "room", "even"), measured with `tools/motion/posture.py`.
- **Open:** still one owner too many (`player.gd`, `paces.gd`, `alive.gd`); step 3 of T1. Children walk with recordings of adults; elders have their own since 29 December.
- **Solid shape of the player:** only `player.gd` `_fit` sets it: as tall as the body, 0.72 of it crouched; standing up asks for room first. Tested by bot `steady` (beam at 1.45 m).
- **The body one sees:** only `character_look.gd` joins it, at once (`apply`) or bit by bit (`shoes(..., soon)`, worked off by `sew` from `crowd.gd`). The later wish wins.

## People far away

- **Must hold:** nobody vanishes or appears close by; a light figure becomes a real person of the same outfit in the same place; nobody is there twice; nobody the player has something open with is moved.
- **Owner:** `scripts/world/afar.gd` alone moves and shows the figures. `crowd.gd` `take_over` alone decides which real person steps in.
- **Way out:** nobody free or enough people near: the figure turns back; nearer than 60 m it fades in dots.
- **Tested:** bot `afar`.

## What people make of a deed

- **Must hold:** the police know only what somebody has told them; every call can be stopped (words, a blow, a fright); nobody does two things at once; children only look or run; a driver who has got out gets in again or leaves the car for good reason.
- **Owner:** `scripts/systems/mind.gd` alone (`acts`, `scene`). Others announce (`happened`, `wronged`, `crashed`) or take a person over (`let_go`).
- **Way out:** down, dead, in a fight, in a chase, in prayer or spoken to: the phone goes away and only what was given here is taken back. At most 7 at once, one driver on foot at a time, 45 s to come to rest.
- **Tested:** bot `mind`; films crash, door, seen. **Open:** `harm.gd` `scare` still sends people away by itself after a death.

## Riding as a passenger

- **Must hold:** one is seen walking in, sitting and walking out; nobody is moved further than a step; the vehicle stands with its door open meanwhile.
- **Owner:** the bus ride is `scripts/coach.gd` alone (phase wait, in, ride, out), the train `scripts/systems/trains.gd` (`moving`). Steps and seats of both are in `scripts/world/passenger.gd`. `rides.gd` only carries the player in Father's lift.
- **Way out:** while waiting one may walk away; `let_go` ends every phase and sets one down on the pavement; E skips a ride (dark, because time jumps).
- **Tested:** bots `rides` and `travel` (largest step, place of the seat, distance from the sign).

## CameraOwnership

- **Must hold:** the mouse decides the angle; the camera never climbs or tips by itself.
- **Owner:** `world/view.gd` alone writes angle, distance, width, shoulder, lean and shake. `player.yaw` and `player.pitch` only pass on. Scenes with a camera of their own stay in `world/cutscene.gd`.
- **Way in and out:** `ask(name, {...})`, `change`, `leave`, `look` for one turn, `cut` only behind a dark screen. `as_long` gives a view back by itself, whatever ended the thing; `back` also the old angles.
- **ABORT / INTERRUPT:** a hand on the mouse ends every turn at once and keeps the view still for 1.5 s.
- **Proof:** bot `view` (source of all scripts, jumps, turning by itself, being hidden, mouse, settings, car, fight), `tests/view_watch.gd` looks at every picture, film `tools/run/pictures/views.gd`.

## DEFERRED

Never faked, only marked. The contract around it is built, the missing part is named.

| Id | What is missing | Waits for |
|---|---|---|
| `DEFERRED:REVIEW-01` | Wording, order and form of wudu, prayer, Qur'an reading, tawbah, janazah, madrasa texts, Arabic, map of Mecca | a person of knowledge |
| `DEFERRED:AUDIO-01` | Recorded adhan; recitation (never a computer voice) | a recording with a licence |
| `DEFERRED:AUDIO-02` | Voices of people, music, radio | plan with the user |
| `DEFERRED:MOTION-01` | A complete wudu; reaching for a handlebar, sitting down astride, putting a foot down | recordings; made by hand today (`tools/motion/README.md`) |
| `DEFERRED:MESH-01` | Side stand of the motorbike as a part of its own; landing gear and flaps | Blender |
| `DEFERRED:CLOTH-01` | The cloth faults under GroundClothContact; sleeves that roll up for wudu | Blender and skin weights |

## Checks

From `godot_project` in Git Bash:

- Scripts load: `. ../tools/run/env.sh; "$G" --headless --path . -s tests/check.gd` must say `CHECK 0`.
- Some bots: `bash ../tools/run/few.sh rides hinges`.
- Full test: see `tools/run/README.md` (`ship2.sh`, about 23 minutes, it pushes by itself when clean).

There is no automatic hook on purpose: every check opens the game, which would take memory after each answer while the user may be playing.

## Shop fronts (29 December 2026)

- **Owner of leaves, shutter, lock and board:** `scripts/world/shop_door.gd`, one for each room of `rooms.gd` (`world.shop_doors`). **Owner of the hour:** `scripts/systems/closing.gd`; the hours stand only in `world.venues` and on the door, `trade.gd` asks there.
- **States:** `OPEN`, `CLOSING` (a quarter of an hour before, and as long as a guest or a mission is inside), `CLOSED`, `FORCED` until the next opening.
- Always out: a locked door opens from the inside. Never locked: masjid, police, and what is open day and night. In the story nothing is locked.
- Leaf and shutter are solid the whole way (hull of frame and pane, the pane breaks). A leaf shuts before it opens to the other side, and frees whoever stands behind it. The shutter waits for people and loose things.
- **Proof:** bots `shops` (66 doors, in and out, walking and running) and `closing`; pictures `tools/run/pictures/shopfronts.gd`.

## Races (`sport.gd`, 30 December 2026)

- One function `contest(id)` over one table `RACES`: rings, laps, breath, pace of the rival, longest time, how far one may stray. A new race is a new line.
- One owner steers the friend at any time: `_get_ready`, then the race, then `_back`. The race waits until `_get_ready` has ended.
- The friend walks to the bicycle, gets on, rides to the line, and rides home and gets off; slips into the water from the bank. Out of the water only while nobody looks (DEFERRED:climb-out-rival).
- Ways out: Esc (also while waiting), a fall, off the bicycle or out of the water for 2 s, straying, the longest time, 90 s without coming to the line. Nothing is wagered.
- **Proof:** bots `lakeside` (both races from the word to the friend being home, no step above 1.2 m in 0.1 s) and `sport`.
