# Plan of the next push: T1 to T4a

**Status, 29 December 2026, night:** T1, T3, T4, T4a and the first part of T2 are pushed as `fb11849`. After it, on the branch: elders and sneaking (rest of T1), stutters (T2), shop names (T4b), map look A (T4c). Open: children's walk, trial of the animation tree, pauses of about 10 ms.
Order of T1 to T38: `TASK_QUEUE.md`. "Today" was read from the code and the audit on this day.

---

# T1. Walk and body (Mode 1)

**Trial, 29 December 2026.** 100STYLE (Zenodo record 8127870, CC BY 4.0, 1.47 GB, checksum right) was fetched. Its "Neutral" person walks at 0.8 to 1.0 m/s in a small room and "runs" at 1.9 m/s at most, so only the walk is of use (sped up to 1.5).
Subject 16 of CMU does everything as one person: 1.02 (16_34), 1.36 (16_58), 1.75 (16_21), 2.98 (16_35), 4.32 m/s (16_46), besides turns, veering, sudden stops and jumps. Film: `tools/run/pictures/gaits.gd` on a track with a line at every metre; today beside A (100STYLE walk, jog and run of B) and B (subject 16). **The user chose today's walk (2.15 m/s), mended, and jog and run of B.** 100STYLE is not used.
**Built:** first step out of the gait itself, lean and arms by recipe, no dragged foot, softer change into a run, jump out of a walk, forgiving jump key, upright stop, relaxed hands. Judged on film from the side and the front, man and woman.
**Still open in T1:** one owner `gait.gd` (step 3), getting up without sliding (A10), elders and children, crouch speed, swimming under water, trials of the engine's animation tree and joint limits.

## What is wrong, and why

| What one sees | Cause |
|---|---|
| Everybody seems about to break into a run | Ordinary walking is 2.15 m/s. People walk at 1.3 to 1.5 and change to running at about 2.0 (A1) |
| Bent knees, leaning forward, posture changes with the speed | `walk` and `brisk` are recordings of different people; so are `jog`, `run` and `idle` (subjects 104, 35, 07, 09, 140 of CMU), which is why the person changes with the speed (A2, A3) |
| A twitch at the first step | The recording of the first step plays up to 2.1 times as fast (A4) |
| Jump: deep squat, one stiff arm; knees like a hop over a box | Clips that do not follow speed and height (A6, A7) |
| Getting up: the body slides 0.8 to 1.5 m | Loose body and recording do not begin at the same place (A10) |
| Old man squats while he walks | One stoop laid over a young person's walk (E18) |

One cause behind it: who moves the body, which clip plays and where the feet stand is decided in three places (`player.gd`, `paces.gd`, `alive.gd`), and people in the street have a way of their own.

## How it is in life, and how large games do it

- Walking 1.3 to 1.5 m/s with about 110 to 120 steps a minute; jogging 2.5 to 3.5; running 5 to 6. The knee is nearly straight when the foot carries the body.
- From standing one is at walking speed after one to two steps, and stands after one to two steps.
- Good games let the keys answer at once and let the body follow within a tenth of a second. Weight must not feel like delay.

## Speeds

| | Today | Planned |
|---|---|---|
| Walk (W) | 2.15 m/s | **1.5 m/s** |
| Jog (Shift, first second) | none | **3.2 m/s** |
| Run (Shift held on) | 5.8 m/s | **5.6 m/s**, takes breath as today |
| Crouched | 1.3 m/s | 1.0 m/s |

Walking gets slower. So that ways do not become boring: jogging costs no breath, and a key switches it on for good (key can be changed).

## Steps

| Step | What | Result |
|---|---|---|
| 1 | **Measure and film today.** New bot `walk`: speed, length of step, knee while standing on it, lean, sliding of the foot, jump between two pictures | Numbers to hold against |
| 2 | **Choose the recordings.** Two sets on the same body, side by side on film: 100STYLE (one actor walks, runs, goes sideways and backwards, stands; CC BY 4.0, a row in the credits, 1.5 GB download) and the best single person of CMU. **You look at the film and choose** | One posture at every speed |
| 3 | **One owner of moving**, `gait.gd`: STAND, START, WALK, JOG, RUN, STOP, TURN, STAIRS, AIR, LAND, DOWN, GET_UP. Player and people in the street use the same. Trial on one body: the engine's animation tree with movement taken from the recording (N1, N2) against our own way; the better one stays. Matched motion only if both look wrong | No second way of walking left |
| 4 | Start, stop, turn, slopes, stairs, sideways and backwards; feet stay where they stand (N4 against `alive.gd`) | Weight |
| 5 | Jump, running jump, fall, landing by height; a short grace after an edge and before landing (A9); stumbling at a kerb or a push (A13) | Jump that belongs to the run |
| 6 | Falling loose and getting up from exactly where one lies (A10, A11); crouching and sneaking (A12); swimming under water (A21) | Nothing shifts |
| 7 | Women, men, elderly with and without stick, children: recordings of their own where there are any, else length and rhythm of the step by height. Tired, hurt, loaded, wet (A17) | One sees from far who comes |
| 8 | All people in the street, measured with a full crowd | No loss of pictures per second |

## What must hold at the end

Foot slides less than 2 cm a step · knee nearly straight in the middle of the step · no jump of a joint between two pictures · key to first movement under 0.1 s · standing after at most 0.6 s from walking · stopped, pushed, hit or falling at any moment without a stuck pose · walls, slopes, stairs, water, umbrella, load, narrow rooms, slow computer · old saves open · the crowd costs no more than today.
All moves are filmed from the side and through the player's camera. **Then you play it.**

**Not in it:** climbing and ladders (T26), doors and things in the hand (T5, T8), cloth.
**Risk:** the walk looks right and feels slow. Therefore step 2 and the speeds come to you early.

---

# T2. Smooth streets (Mode 1)

**Correction.** The queue said nothing hides what stands behind houses. That is out of date: it is built since 28 December (`massing.gd`, `_hides`). The task keeps its aim, more pictures per second, but takes the real brake.

**Measured (28 December, by day, standing still):** a picture takes 12.9 ms, of which the graphics card needs 10.1. The rest is our own scripts; one step of the physics costs about 5 ms, nearly all of it scripts. One view of the city holds 42,900 nodes. The slow moments are what one feels: 28 to 46 stutters in the last drive.

| Step | What |
|---|---|
| 1 | Measure each system by itself in the worst cases: crowd, traffic, stalls, rain at night (`clock.gd`, `costs.gd`). A list, dearest first |
| 2 | The three dearest: think in turns, only near by, or on other threads (N31) |
| 3 | Find what causes the stutters and spread it over several pictures |
| 4 | Fewer nodes for things that only stand there (N30), first on one street as a trial |
| 5 | Look whether houses built as rooms hide what is behind them as well (closed houses do) |

**Measured by script, 29 December 2026** (`clock.gd`, `clock_traffic.gd`, microseconds for one step): traffic 1021 (of it the lights 345, who is on foot 160, about 40 for each car that thinks), crowd 793, player 335, stalls 149, gusts 139, trains 136. For one picture: faces 216, courtyard 173, wheels 98, sounds 92 (longest 1303).
**Built:** lights think 15 times a second in turns and touch their lamps only when something changes; drivers look at people in the squares near by; a face that does not move is not worked out again; people beyond 100 m decide less often whether they must be seen moving. Before and after under the same load: traffic 1170 to 919, crowd 1083 to about 910, faces 223 to 175.
**Stutters, found with `WHY=1` in `tests/soak.gd`:** (1) somebody who takes off or puts on shoes had the whole body joined anew in one picture, 10 to 23 ms: now one layer at a time, 1 ms for each picture (`character_look.gd` `sew`), same body corner for corner. (2) The main thread waited 2 to 12 ms for the thread that builds districts: it keeps what it has asked for once, and meshes nobody else knows are sent without the lock. (3) That thread now rests 2 ms after each millisecond of work. Pictures over 25 ms in a drive of 24 s: 19 before, 15 and 16 after, at the same 86 pictures a second.
**Open:** about ten pauses of 10 ms in 24 s that fall on any script at random. Ruled out: the computer itself, the sound, the building thread. Also the change of the hour by a jump (26 ms, only in the test) and the first use of a new look of a surface. Steps 4 and 5.

**Goal:** the slowest pictures shorter, at least as many pictures per second as now, nothing missing in the picture. No number is promised before step 1.
**Not taken:** drawing on its own thread. It gave 78 to 98 pictures a second, but the manual calls it experimental and names crashes. Only as a switch, later, after long tests.

---

# T3. Names, map, shop names (Mode 1, the colour on the map Mode 2)

| Step | What | Today |
|---|---|---|
| 1 | **People:** everybody in the street is called by what they are: Student, Worker, Trader, Elderly man, Grandmother, Neighbour; keepers by trade, Baker, Barber. With a name: the family, Yusuf, people of missions | `crowd.gd` gives each of them one of 33 Muslim names |
| 2 | "Stranger" for whoever hides what they do | - |
| 3 | **Names learned** get their place in the save now; learning them comes with T17 | - |
| 4 | **Shops:** trade only (Butcher, Barber, Car dealer, Restaurant). Masjids, hospital, schools and offices keep theirs | "Hamza the Butcher", "Rafiq Motors", "Layla's Kitchen", "Cafe Yasmin" |
| 5 | **Map and minimap:** people only while they have a mission or belong to one | Family, friends and wronged people always |
| 6 | **Enterable buildings** in a warmer, somewhat lighter tone, the rest quieter; line in the legend; also for the island | All houses alike |
| 7 | Same for the shop names in the plan of the island | 4,816 buildings |

**Cases:** trust hangs on a hidden number and not on the name, so old saves keep who was wronged · subtitles, phone, letters, errands and questions use the same names · two barbers may both be called Barber, the map tells them apart by street · somebody in a running mission stays on the map also at the edge · a shop that is shut tonight still counts as enterable.
**Checks:** a bot reads every sign, prompt and list for names of persons; pictures of map and minimap by day and night, also in grey.

---

# T4. Shops that close, streets at night (doors Mode 2, nights Mode 1)

## Doors

**Today:** every room is built with an opening 2.2 m wide, 2.4 m high and no door (`rooms.gd`). The hours only take the keeper away. A working door exists for homes (`door.gd`) and is used again.

- **Three kinds from Blender, with solid shape:** single door 1.0 m with glass; double door 1.6 m for large stores, library, hospital; roller door for garages and warehouses. Handle, frame, threshold, sign "Open / Closed".
- **Going in:** one pushes it open by walking against it, it falls shut by itself. No key press, no waiting. People do the same.
- **States:** OPEN → CLOSING (15 minutes before: keeper says so, light dims) → CLOSED (locked, shutter down, one lamp left) → FORCED.

| Case | What happens |
|---|---|
| Inside at closing time | The keeper asks you out and holds the door. Whoever stays can always get out from inside; staying is noticed |
| Shop talk or mission open at closing time | Is finished first |
| At the locked door | "Closed, opens at 8". No other text |
| Glass broken at night | One can climb in; counts as burglary, is heard and seen |
| Something stands in the door | It stops and does not push through; it never closes on a person |
| Cart, crate, umbrella, stick, wheelchair | Tried for width; double doors where it does not fit |
| Hospital, masjid, station, airport | Own hours, never locked for somebody in need |
| Prayer time | A keeper who prays turns the sign for some minutes |
| Saved inside a closed shop | One wakes inside and can leave |
| Missions that lead into a shop | Bots visit all of them, by day and at closing time |

## Nights

1. Light from windows and doors onto the pavement, in the colour of the shop, off when it is closed. Few real lamps near by, a cheap picture of light farther off.
2. Faces and people readable under lamps, and as shapes with an edge of light between them (K3).
3. Rainy night: wet road carries the light of lamps, shops and cars, so that one sees road and people (K12). It stays night.
4. Measured in the densest street at night in the rain.

**Built otherwise than planned:** the brightness that adapts and the bouncing light were tried or weighed and left out (`docs/GODOT_CAPABILITIES.md` 3b): the glow of the city sky as light of the surroundings is enough and free. A steel shutter comes down in front of small shops, not cafes, books or offices; only there can a broken pane be used to get in. A shutter cannot be forced. The keeper does not hold the door by hand. While the keeper prays the board is turned, the door stays open.

**Checks:** new bot `shops` (every shop: open, closing, closed, way out); film of closing time and of one street at night, dry and wet.

---

# T4a. Plain faults from the audit (Mode 1, small)

| Fault | Planned |
|---|---|
| People walk through cars parked on the pavement (E4) | Ask for solid things ahead, step round them or wait; cheap, only near by |
| City missing for a moment after a jump to another place (K4) | Picture opens only when the ground and the houses near by are there |
| People fade as dots close by, also in rooms (E15) | Nobody fades nearer than 32 m; they leave through a door or stay |
| Cars set down in sight at speed (J3) | Distance grows with the speed driven |
| Rain falls under water (K11) | Ends at the surface |
| Car brakes for children, looks like a fault (C6) | A short sign and sound; the rule stays |
| Fight prompts too small (G6) | Readable, near the opponent |

---

# How it is worked

1. **T3**, then **T4a**, both small, and out of the way of the others (it changes `crowd.gd` before T1 does).
2. **T2 step 1** and **T4 doors** beside the first two steps of T1.
3. You choose the recordings of the walk from the film.
4. T1 steps 3 to 8, T4 nights, T2 the rest.
5. You play it. Mend what you find. One full test, push.

T1 is by far the largest. If T2 to T4 are ready much earlier, they go out as a push of their own.
