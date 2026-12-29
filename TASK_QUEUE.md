# Task queue

Since 27 December 2026 tasks run one after another, to save tokens. Nothing here starts by itself: the user opens each task.
Whoever starts a task reads its entry first, and the user's words count more than the notes under them.
After each task: all bots, a speed test, pictures or a short film looked at, push, short note to the user.

Built and pushed on 27 December: **bigger world**, steps 2 and 3 (way to Crescent Heights, new maps). **The bigger world is the main priority** (the user).
Its step 4 (rooms, shops and people in Crescent Heights) was approved on 27 December ("Start step 4") and was begun, then paused by the user: Crescent Heights first, pictures to the user, then Station Quarter and Rose Hill. Every district in detailed Blender models and fast at the same time, see
"Detailed and fast at the same time" in `BIGGER_WORLD_PLAN.md`.

## THE ORDER (29 December 2026). This one counts; every list below only keeps the details

Asked for by the user: "highest ROI and priority for the game, then on quicker implementation and then also on dependency". A proposal of Claude, shown to the user; they may change it.

**How it was sorted.** First what brings the game most (**Worth**, 5 is most: what somebody notices who is shown the game, and what the story needs). Among equals the quicker one (**Size**: S, M, L, XL compared with each other, no promise of time).
But nothing stands before what it needs (**Needs**): work on a weak base would be done twice. **Beside** means: touches other files and can run at the same time.
**Yes first** = starts only after its plan was shown and the user said yes. Everything else follows from yeses already given.

**Mode** (user, 29 December): 1 = mend and perfect what exists (`mizan-fix-perfect`), 2 = new, right the first time (`mizan-feature-first-go`). Tasks with both use each for its part. Plans of T1 to T4: `NEXT_PUSH_PLAN.md`.

**NEW DIRECTION (user, 29 December, night): things to do, the whole world and the police come first. Perfecting movements, clothes and fingers is parked** (T12d, T12e, T12f, children's walk of T12b, K6 and the like; faults that break play are still mended).
Proposed order, waits for the user's yes. Each push can be played:

| Push | What | Exists already | Size |
|---|---|---|---|
| P1 | One shared base for games (start, score, opponent, leave at any time, best results), with **archery, table tennis, bowling** in the Sports Hall | hall as a room, race and wrestling in `sport.gd` | L |
| P2 | **Wanted levels and police**: witnesses and reports, five levels, officers on foot and in cars, search area, hiding, giving oneself up, arrest | `law.gd` (fines, one number `heat`), `pursuit.gd` (a shopkeeper runs after one), `mind.gd` | L |
| P3 | **Swimming race, cycle race, billiards, video games** (machines with small games of their own) | swimming, bicycle, foot race with rival and best time | L |
| P4 | **Court and jail**: hearing, fine, service or days in jail (cell, yard, work, prayer, visits), release, tawbah; **smarter people** beside it | station with a desk, theft and mind of people | L |
| P5 | **New Noor Quarter** (T4d, T35): its plan and map are drawn beside P1 and shown first | `NOOR_QUARTER_PLAN.md` (missed the wish) | XL |
| P6 on | **The whole island by its map**, a push for each group of `BIGGER_WORLD_PLAN.md` part 8: Crescent Heights, Station Quarter, Rose Hill; motorway, Glass Bay, Lantern Mile; Old Medina, Palm Estate, Sailmakers' Quay; country; coast; desert | roads, tiles, map; Crescent Heights as streets only | XL |
| when decided | **Music room** with instruments one plays (notes in time) | nothing | M |

Limits that stay: no stakes in any game; children are never hurt, chased with force or jailed; music is a disputed matter (`GAME_DESIGN.md`, fiqh switch), the user decides how it is shown; instrument sounds are recordings and need a yes for the download.
Open against this order: where story tasks T16 to T30 go. They stay behind P5 unless the user says otherwise.

**DECIDED (user, 29 December, night): quickest first, always Mode 2 for new things.** Paused before anything of it was built, because the week's allowance was nearly used. Begin here:

0. **APPROVED (user, 30 December): the new Noor Quarter, `NOOR_QUARTER_PLAN.md`. Order: point 1 (both races), one push, then steps 1 to 4 of that plan, then archery.** The whole layout anew like the other districts, same assets, still a poor quarter; nothing in the world changes before the yes. Then the races.

0b. **Blocks filled right through** (user, 30 December): gardens, back houses, courts, car parks, playgrounds, parks and squares behind the houses. Drawn for the districts round Noor Quarter (`tools/world/blocks.py`, sample `docs/blocks_sample_crescent_heights.png`); **look APPROVED by the user on 30 December.** After the races and their push, before step 1 of the new Noor Quarter: Noor Quarter (poorer: bare yards, sheds, rubble, few lawns) and the whole island drawn so, the map in the game in this look, and the same filling as a table for building the districts for real. Still missing: back lanes, drives to the parked cars.
1. **Cycle race and swimming race: BUILT** (30 December, bots `lakeside` and `sport` clean, looked at in pictures, not played by a person; controller not tried). The design was: make `sport.gd` `race()` one function over a table of courses (run, ride, swim): start, course, rival's speeds, breath, best time (`best_race` stays). Player: `player.gd` `_cycle` (5.5 and 9 m/s) and `_swim` (1.5 and 2.4 m/s) both obey `winded` already. Rival on a bicycle: a second machine from `rides.gd` `_build_bike` (make it build more than one; it sets `bike_shape`), `Saddle.new(...)`, `sit()`, then `turn_crank` and `ride` each step. Rival in the water: height, tilt and clips as in `_swim`. Swimming in the lake from the jetty (`outskirts.gd` `LAKE`, water -0.35). Look for a free bicycle course near `BIKE_HOME` first: no traffic, no walls (top view: `.run/top.gd`). Ends cleanly on: Esc, falling off, leaving the bicycle or the water, 120 s, a fight, fainting, prayer. Bot `sports` gets both.
1b. **BUILD THE WORLD, right after the races** (user, 30 December), in this order: Noor Quarter; the village and the desert; the developed city with skyscrapers. Every building and thing is made in Blender by a script (`tools/blender`), out of parts used again, with its solid shape from the model. Many more models are needed: Noor Quarter keeps the kinds and look of its houses, but each is modelled whole in Blender, walls and roof too (user, 30 December: "we build the whole asset in blender"; until now `massing.gd` draws the walls); each other district begins with the list of models it lacks, then the models, then the streets, then pictures and frame time. This comes before archery and the other activities.
2. **Archery** (M): range with butts at 18, 30 and 50 m, bow and arrow from Blender, draw, hold breath, wind from the weather, arrows that drop and stay in the target; no recording of drawing a bow is here yet, so the arms are posed until then and the user is told.
3. Then by the table above: table tennis, bowling, billiards, video games, police, jail.

**Music, alcohol, cigarettes and clubs are in the game as the player's own choice** (user): offered by people for understandable reasons, never pushed, and they affect the player afterwards (health, energy, money, trust, barakah, reflection), tawbah always open (`STORY_PLAN.md`, "Forbidden things"). Music room: playable instruments. Never for or near children's characters; children cannot buy or enter.
**Story missions** come after the places they need are built.
**Cutscenes** may be built before movements are perfect if they are made from parts: a cutscene names clips, marks, cameras, light and words and copies none of them. A better recording under the same clip name then shows in every cutscene by itself; only where its length or its hand contacts change are timing and camera looked at again. So the early ones are those that live from camera, words and place (arrivals, talks, court); close shots of hands and touching wait.

**PAUSE on movements (user, 29 December, night).** Before T12f, T12e and T12d comes a brainstorm with the user: how every movement, from the common to the small, plays like real life, and how it adapts to different things and situations.
**Decided by the user for the movements (29 December, night; not started, only the quick bundle is):** walking and running stay, only the hips a little calmer. Order: (1) opening and closing doors; (2) taking people out of vehicles; (3) jumping out of a moving vehicle;
(4) picking up and holding things; (5) jumping from standing and from running; (6) climbing over fences and obstacles of different heights; (7) ladders; then all others. **One general solution, not one for each case:** a thing can be in any state (a car door closed, half open, open) and the same logic handles it.
Where no recording exists the old movement stays and the user is told which one. How it is built (Blender, Godot, which share) is for Claude to judge.
**Quick bundle proposed for now (yes from the user, BUILT 29 December):** (1) T12c, half-tipped vehicles: `rollover.gd` `_rest` lets a vehicle lie at whatever angle it has when it is calm or 9 s are over; only above 0.8 upright it is put on its wheels (read, not filmed);
(2) T12b, hips of the men's walk: a limit for sway and tipping of the pelvis as a number in `recipes.json`, which also serves later recordings; (3) small sights: lamps in closed shops off, street signs (were no fault), hard black patches in the player's beard, straps of the apron.
Not in it: T11 sounds (large effect, but size M and a yes for downloads), T12d doors (part of the brainstorm).

**What holds up what**

| This | is only good after | because |
|---|---|---|
| Cutscenes, talks, story missions | walk and body, actions, everyday moves | A scene shows bodies from close by; every bad move would be filmed again |
| Everyday moves (doors, sitting, picking up) | walk and body, actions | They begin and end in standing and walking, and the hand must hold the thing |
| Umbrella, water, things in the hand, getting into vehicles | actions (one runner, one owner of the hand) | The same fault in many places, mended once |
| Damage, driving moves, chases | the one vehicle body | Dents and tyres would hang on a body that is replaced |
| More people, more traffic, larger map | smooth streets, stages by distance | Otherwise pictures per second fall |
| Smarter people | stages by distance, actions | They think only near by, and act through the same runner |
| Police, court | smarter people (witnesses), vehicles | Nobody could report anything |
| New shop fronts everywhere | one finished street corner | Otherwise a whole city in the wrong style |
| Districts | windows, signs, fronts as sets of pieces | They are built from these pieces |
| Story missions | their place, talks, missions as data, ages of the hero | |
| Acts II to V | the first village missions, played by the user | They prove how long and how good a mission is |
| Prayer, burial, sacred maps | a person of knowledge | |
| Voices | final text of an act | Each changed line is recorded again |

### Stage A. The base: it moves right

| | Task | Worth | Size | Needs | What you will see |
|---|---|---|---|---|---|
| **T1** | [Mode 1] **Walk and body (F1).** Real speed, start, stop, turn, stairs, falling, getting up; old and young; trial of the engine's animation tree and of matched motion (33). Audit A without A14, A15; E18 **State 29 Dec: pushed (fb11849), then elders, stick, crouching built.** Open: children, animation tree. | 5 | L | camera (done) | A walk that looks like a person. **Yes first: the plan comes next** |
| T2 | [Mode 1] Beside T1: **smooth streets**: our own scripts are the brake (N30, N31), stutters (K1). Hiding what stands behind houses is built already **State: people, lights, faces, shoes and the building of districts mended.** Open: random pauses of 10 ms, other threads. | 4 | M | | Fewer stutters, room for all that follows |
| T3 | [Mode 1, map 2] Beside T1: **names, map, shop names, also in the plan of the island** (W5, W6, W8, W14, W16, W23) **DONE, pushed.** | 3 | S | | Quiet map that shows what one can enter, "Neighbour" instead of names |
| T4 | [Mode doors 2, nights 1] Beside T1: **shops with real doors that lock at night** (W24), light from shops on the pavement (W20), nights and rain one can see in (K3, K12) **DONE, pushed.** | 4 | M | | Shops that open and close, evening streets that look alive |
| T4a | [Mode 1] Beside T1, **from the audit: plain faults one sees at once**: people walk through cars parked on the pavement (E4), city missing for a moment after a jump to another place (K4), people fading as dots close by (E15), cars set down in sight at speed (J3), rain under water (K11), car that brakes for children without a sign why (C6), small fight prompts (G6) **DONE, pushed.** | 4 | S | T3 (same file) | Fewer moments that break the picture |
| T4b | [Mode 1] **Better shop names** (user, 29 December): proper names on the signs instead of plain words such as "Phones" or "Butcher", still telling at once what is sold; same names on map, phone and in talks **BUILT**, `data/shop_names.json`; the user looks through the list. | 3 | S | T3 (done) | Streets that read like a real city. List of names shown first |
| T4c | [Mode 2] **New look of the map, version A** (user, 29 December): the world stays exactly as it is; the building blocks, streets, trees, water and the shapes of all icons are drawn anew in a modern style, on the large map and the small one. The legend is not what is meant **BUILT**, the user looks at it. | 4 | M | T3 (done) | A modern map of the same city |
| T4d | [Mode 2] **New look of the map, version B, and the plan for a new Noor Quarter** (user, 29 December): same style as A, with the quarter around home laid out anew so that it blends with the districts beside it. **PLAN OPEN AGAIN (user, 29 December, night): the plan with bent streets missed the wish. Wanted: the whole quarter laid out anew and realistic, like the other districts: kinds of roads and how they are built, plots and how buildings stand on them, shops, park, squares, everything; same assets, still a poor quarter.** **Yes first:** the plan and its map are shown, nothing in the world changes before. The building itself is T35. The quarter keeps its feel of a poor, half-finished part of town and all its assets; only the layout changes: curved roads, and shops spread at different distances as in the other districts | 4 | M | T4c | Two maps side by side, to choose from |
| **T5** | [Mode 1] **Actions (F4).** One runner, one owner of the hand; can be stopped at any time. Umbrella, water, shoes, sink, getting in and out, people who are shifted aside (audit B; D1 to D8, D11, D12; E2, E5, H13, H14, L2; N10) **State 29 Dec: umbrella, ways out of vehicles, onto cars, leap, hands at doors, knocking, saved hand built.** Open: one runner for all actions (L2), D6, D7, D8, D11, D12, B6 to B9 | 5 | L | T1 | No gliding, nothing floats, no walking through cars |
| T6 | [Mode 2] Beside T5: **game controller** (N45, L1) **BUILT 29 Dec** (`scripts/pad.gd`), tested with made-up button presses only, no real controller was there | 3 | S | | Playable with sticks |
| **T7** | [Mode 1] **Vehicles (F3).** **BUILT 29 Dec** except: a real body on four sprung wheels (rest of C2), gears by hand (C7), traffic pushed by weight (C3). One body with springs and tyres; bars, forks and front wheels that turn, also on the bicycle (C16); side stand; boat at the bank; crash by weight (C1 to C5, C7, C10, C14, J5, J6) | 5 | XL | T5 for getting in and out | Driving with weight, no jerk when tipping |
| T8 | [Mode 1] **BUILT 29 Dec.** Beside T7: **everyday moves from recordings**: doors, sitting, picking up, giving, carrying, phone, for player and people, men and women, old and young (E19, H4, H5) | 5 | L | T1, T5 | Hands and bodies one believes |
| T8a | [Mode 1] **BUILT 29 Dec.** **From the audit: wudu, prayer and Qur'an look right**: movement, sleeves, hands and page, view, close straight rows (I1 to I4, I7). Order and wording wait for a person of knowledge | 5 | M | T1, T8 | The heart of the game without stiff moves |
| T8b | [Mode 1] **BUILT 29 Dec.** **From the audit: rides without a black screen**: bus, train, lift, passengers one sees; the other dark screens that hide something (D9, D10, J4, L3) | 3 | M | T5, T8 | One gets in, sits, looks out |
| T8c | [Mode 1] **BUILT 29 Dec.** Beside T8b, **from the audit: clothes that sit**: apron, scarf, hems, gown in the vault (K6) | 3 | M | T1 | Nothing passes through clothes |
| | **You play the test street. Only when it feels right does stage B begin** | | | | |

### Stage B. The living city

| | Task | Worth | Size | Needs | What you will see |
|---|---|---|---|---|---|
| T9 | [Mode 1] **BUILT for people 29 Dec, far vehicles go with T13.** **Stages by distance for people and vehicles** (17 to 20) | 4 | L | T2 | Nothing yet; carries T10, T12, T13 |
| T10 | [Mode 2] **One finished street corner** of the present city: fronts, wooden signs with logo, windows with rooms, shutters by the hour (W4, W9, W10, W13, W19, W21; Blender batches 4 and 7) | 5 | L | | How the whole city will look. **Shown to you first** |
| T11 | [Mode 2] Beside T10: **sounds of the city** (L4, C8, part of 61): engines, steps, market, birds, sirens. Free recordings. **Yes first: downloads** | 4 | M | | A city one hears |
| T12 | [Mode 1, new cases 2] **FIRST PART PUSHED 29 Dec, `4f64ef4`** (E3, E6, E8, E10, E11, E20, C13, G7 without holding on, calls of M9). Open: M11, M23, W7, G8, filming with the phone. **Smarter people** (21 to 24, audit E3, E6, E8, E10, E11, E20, C13, G7, G8, M9, M11, M23, W7): theft, ramming, attack first, then more rows | 5 | L | T5, T9 | People who react like people |
| T12b | [Mode 1] **BUILT 29 Dec, the user judges it (children's walk still open).** **From playing, 29 Dec: the hips in the walk of men** swing too much from side to side. Measure sway and turn of the pelvis in "stroll" and "walk" against real men (sway about 4 cm, drop of the free side about 4 to 5 degrees), take the turn back or another recording; men, old men and boys together; with it the children's walk still open from T1 | 5 | S | | A man who walks like a man |
| T12e | [Mode 1] **From the user, 29 Dec: reactions and gestures from recordings** (with T12b, same tool). 42 clips are still poses set by hand (`moves.gd`): talking (`talk_open`, `talk_count`, `listen`), `calm`, `greet`, being hit (`hurt`, `reel_*`), `dodge`, `push`, `jab`, `hook`, `block`, `front_kick`, `give`, `help`, `comfort`, `shake`, `hug`. In the library already: quarrel 18_10, 18_11 with 19_10, 19_11, arguing 80_48, scared 79_73, 91_32, answering and dialling a phone 79_36, 79_37, 80_25, 80_26, directing and pointing 13_26 to 13_28, laughing 13_14, waving 141_16, talking while walking (138). Missing: being hit, frightened start, hands on the knees: search free recordings. Men and women, old and young. Engine: upper body on its own over the legs (`AnimationTree`, N1), gaze and hand with limits (N4) tried on one person first | 5 | L | T8 | Hands and bodies that move like people |
| T12e, part A (first) | [Mode 1] **From the user, 29 Dec: the recordings are good, putting them on our body is not.** Found by reading (`tools/motion/skeletons.py`, `fit.py`, `recorded.gd` `frames`, `rig.gd`): (1) fingers are not read at all, each clip has one number `curl` for the whole hand, though the Mixamo files hold every finger; (2) the collar bones are not read, `rig.gd` guesses the lift of the shoulder; (3) the middle of the spine is halfway between hips and chest, not measured; (4) arms go over by direction only, so on arms of another length a hand misses the face, the other hand or the thing; (5) hands are smoothed twice as much as the rest. To do: read collar bones, spine and fingers, keep hands where they touch, film recording and body side by side, measure the distance of hands and elbows; then all clips are built again. **Way decided by the user, 29 Dec:** cleaning, putting on our bones and baking in Blender (by script, in the background); blending, changes of state, live physics and reaching in Godot. First three clips on one man (pick up, talk, walk), old and new side by side, then two bodies of other build, then all. **TRIAL BUILT 29 Dec, the user judges the film:** `tools/blender/onto_body.py`, film `tools/run/pictures/trial.gd`; pick up, talk, walk and the phone on man, woman and child. Found: all of CMU has no collar bones and hardly any fingers, so talk and walk gain little; Mixamo has both and gains much; gestures need recordings with fingers. The sway of the hips (5.6 cm, tipping 9 degrees from side to side) is in the recording itself: T12b. **HANDS FIRST, decided by the user and BUILT 29 Dec:** the 23 clips from Mixamo, the only ones with fingers, are baked for all eight bodies (0.47 MB each) and play in the game; fingers and thumb close on the surface of a thing, phone held by both hands, palms flat on what is pushed, hands closed on the rungs. **Waits for the user:** the files (`assets/ready/motion/baked`) are kept out of the public repository; Adobe forbids handing on raw files and says nothing about converted ones. Picking up a cup as in the film (`pick_one_hand`) is no clip of the game yet: part B | 5 | L | - | Bodies that move as the recording does |
| T12f | [Mode 1] **From the user, 29 Dec: the best motion capture there is, Mixamo first; CMU goes completely once everything has a better recording; real movements, compared with large modern games.** Still from CMU, in the order one notices them: walk, stroll, brisk, jog, run, go, stop, halt, turn; idle, talk, wave; stairs up and down; carry, carry_walk, pick_up; get_up, get_up_front, fall, land, land_hard, jump, jump_run; bow, kneel, sujud, sitting on the floor, wudu (`wash`, `raise`, `lower`); step_over, step_up, climb_up, climb_stand; saddle on and off, pedal. For each: find a recording with fingers, men and women, old and young; bake it with `onto_body.py`; film old and new; then the CMU clip is taken out. From 100STYLE: walk.elder, stroll.elder. No fingers (Quaternius): roll, driving, kneel_work. The user signs in to Mixamo, nobody types a password for them. Goes together with T12b (hips) and T12e (gestures) | 5 | L | T12e A | Movements like in a large game |
| T12e, part B | [Mode 1] **From the user, 29 Dec: a hand properly holds what it uses.** Today each thing has its own way (`arms.gd`, `held.gd`, `brolly.gd`, `meals.gd`, `saddle.gd`, `alive.gd` `_grasp`). To do: one owner; every thing says where it is held, from which side, how thick, with one hand or two; the hand arrives, the fingers close until they touch, then the thing goes with the hand; a second hand follows the thing. First cup, phone, umbrella, door handle, crate; test: palm within 2 cm, no finger inside | 5 | L | part A | Nothing floats beside or through a hand |
| T12c | [Mode 1] **BUILT 29 Dec.** **From playing, 29 Dec, T7 open again: the three-wheeler hangs half tipped.** Every kind must either fall back or go all the way over, never rest in between without something under it. Film the tuktuk at rising speeds and against kerbs, then every other kind; look at the change from `drive_car.gd` `_tip` to `rollover.gd` and at `_rest`, which stops a body after 9 s at any angle | 4 | S | | It falls back or it falls over |
| T12d | [Mode 1] **From playing, 29 Dec, T5 and T8 open again: opening doors.** Cars from the driver's side are recorded; house and shop doors, the other side of cars, places beside a wall, slopes and children are led by the hand only. One recorded opening and closing for all, with the handle in the hand | 4 | M | | A hand that opens a door |
| T13 | [Mode 2] **Kits for many people and vehicles, clothes**, then higher numbers, rhythm of the day (32, 34 to 37, 40; J1, J2, E17) | 4 | L | T9 | Full streets, nobody looks twice the same |
| T14 | [Mode 2] **The new fronts over the whole present city** | 4 | M | T10 approved | Each shop known by its front |
| T15 | [Mode 1] **Damage that looks real** (26 to 28, M7, M20, M21) | 4 | L | T7 | Metal bends where it was hit |

### Stage C. The tools of the story

| | Task | Worth | Size | Needs | What you will see |
|---|---|---|---|---|---|
| T16 | [text] **Story plan approved, story bible, dialogue of the first missions** (25). Only text, can run beside everything from now on. **Yes first** | 5 | M | your yes | Texts to read |
| T17 | [Mode 2] **Missions as data, deeds over decades, trust, the ledger, quiet markers** (57 in part, W17, W18). Beside stage B | 5 | M | T16 | The ledger in your hand |
| T18 | [Mode 1] **Talks**: faces, gestures, camera, no window with a question for each talk (59 in part, E12, E14, E16, H12) | 5 | L | T1, T8 | People who look at you and speak with their hands |
| T19 | [Mode 2] **Ages of one hero**: child, student, man, grey, old | 4 | L | T1, T13 | One face that grows older |
| T20 | [Mode 2] **Large cutscenes**: rooms only for scenes (W3), storm, crowd, time jumps | 4 | M | T8, T18, T19 | First scenes of the story |

### Stage D. The first two hours of the story

| | Task | Worth | Size | Needs | What you will see |
|---|---|---|---|---|---|
| T21 | [Mode 2] **The village Qasr Rimal** with a piece of desert and farm (W1, W11, W22; 45 to 47 in part). One corner first | 5 | XL | T9, T10 | A place of its own, not the city in brown |
| T22 | [Mode 2] Beside T21: **goat, donkey, archery** (43 in part, 54 in part) | 3 | M | T8 | Needed by missions 3 and 5 |
| T23 | [Mode 2] **Missions 1, 2, 3, 5, 7, 9 and two side missions.** Wudu and prayer reviewed | 5 | L | T16 to T22 | **You play the first two hours. Only if they are good does the rest follow** |

### Stage E. Act by act (each act: yes first, you play it at the end)

| | Task | Worth | Size | Needs | Brings along |
|---|---|---|---|---|---|
| T24 | [Mode 2] Act I complete | 5 | L | T23 | horse and riding (44), black car at night, following unseen, distracting (M3, M4, M32, M33) |
| T25 | [Mode 2] Act II, the present city as student city | 5 | XL | T24, T14 | School, university, student flat, homes of friends (W2, W15, H10), sport halls (W12, 53, 54), Blender batches 3, 5, 6 |
| T26 | [Mode 1, new moves 2] **Fighting and climbing** (29, 30, 31, G1 to G3, G5, A14, A15, M5, M6, M14 to M16, M30, M47, M48), beside T25 | 4 | L | T1, T5, T12 | Missions 11, 19, 32 |
| T27 | [Mode 2] **Witnesses, police, court** (50 to 52, M2, M8, M12, E6 to E9) | 4 | XL | T12, T7 | Missions 32, 38, 43 |
| T28 | [Mode 2] Act III: Glass Bay, Lantern Mile, airport, forest, one after the other | 5 | XL | T25, T27 | Work, salary, homes one can buy (55, 58 in part), towers and stations (41, 42), forest |
| T29 | [Mode 2] Act IV, the last page | 5 | L | T28 | Marriage, children, parents (58) |
| T30 | [Mode 2] Makkah and Madinah, act V, closing (49, 56, 59) | 5 | L | T29, review | |

### Stage F. Fill and finish

| | Task | Worth | Size | Needs |
|---|---|---|---|---|
| T31 | [Mode 2] Background beyond the edge and from the air (46, K10) | 3 | M | T21; earlier if one flies much |
| T32 | [Mode 1 and 2] Touch and use everything (10, M27 to M29, M43 to M46, M49, M50, H7 to H9, H11, things with several uses) | 3 | L | T5 |
| T33 | [Mode 2] Driving extras (M10, M22, M31, M34 to M42, M45, D13, J7), radio | 3 | L | T7 |
| T34 | [Mode 2] Free time (M13, M19, M51 to M57), further animals (H6), races (M18, M24) | 2 | L | T8 |
| T35 | [Mode 2] Remaining districts, larger map, new layout of Noor Quarter (47, 48, K7) | 3 | XL | T28; plan first |
| T36 | [Mode 1] Surface relief (39), what is left of Blender batches 1 and 8 (38) | 3 | L | T10 |
| T37 | [Mode 2] Voices and music (60, 61, M17, E13, I5). **Yes first** | 4 | L | final text of an act; adhan and Qur'an only recorded from people |
| T38 | [Mode 1] Whole play-through, weak computers, release (62, K8) | 5 | L | all |

**Goes along with everything, no task of its own:** exact solid shape for each new or touched thing (12 to 16, K5), faults on the way, films that count as tests (L5 to L7), speed measured before and after, documents, review of religious things.
**Audit checked against the order (29 December):** every finding that is not mended stands at a task; four tasks were added for what had none (T4a, T8a, T8b, T8c). T1 to T38 keep their numbers.
**Next three pushes:** T1 with T2, T3, T4 and T4a; T5 with T6; T7 with T8, T8a, T8b and T8c. T16 can start at once as text.
**Against the order of before:** the four foundations stay in front, but actions now come before vehicles, because getting in and out hangs on them. One finished street corner comes before many people. The story gets its tools early and is tried with two hours before large districts are built. Fighting moves back to where missions need it.

## AFTER PUSH 3: BRAINSTORM (28 December 2026, night). Order replaced by THE ORDER above

The user: "Don't just start working let's just do a brainstorm here first". Causes: `docs/INVARIANT_CONTRACTS.md`. The story behind it: `JOURNEY.md`.

**Audit done (28 December, late evening):** `docs/AUDIT_2026-12-28.md` holds 146 findings and a proposed order in 8 steps: small faults that need no new base, camera, walk and body, one owner for all actions, vehicles, people, fights, the rest.
It takes the four foundations below, with the small faults before them. Not chosen yet.

**Godot looked through (28 December, night):** `docs/GODOT_CAPABILITIES.md`, 48 points N1 to N48: 14 to use, 25 to try first, 6 for later, 3 not. Section 3 there says what it means for the four foundations and names a first cheap package. Not chosen yet.

**Proposal: four foundations before anything new, each shown on film and judged by the user in one small test street.**

| | Foundation | What it means | Mends from the feedback |
|---|---|---|---|
| F1 | Walk and body | Real walking speed, one matching set of recordings, trial of motion matching (33) | walk, first step, jump |
| F2 | Camera (done, pushed 29 Dec as `42c1e0b`) | The mouse decides the angle; the camera only comes closer or goes farther | camera that climbs |
| F3 | Vehicles | One physical body with springs and tyres, from driving to rolling over; front wheels, bar and fork turn with the steering on every vehicle and the bicycle (C16) | jerk when tipping |
| F4 | Actions | One runner for all actions: reachable place, things hang on the hand, can be stopped at any moment | water, shoes, umbrella, passing through the car; then jumping on and sliding over a car (M30) |

Other ways offered: only F1 and F2 as a trial; the test street in Unreal first; only the faults that were named. Engine: staying with Godot is recommended, not decided.
Small ones that fit into any way: a hint that ducks and cats want bread; no movement for the shoes; film why thrown out drivers vanish.
Pushes 4 to 10 below keep their order and wait for this.

## THE WORLD FOR THE STORY (user, 29 December 2026). For later phases, nothing of it is started

User: the places of the story are those of the approved map (`BIGGER_WORLD_PLAN.md`), so the maps are built and the story uses them. "Add all these in the tasks queue along with some more suggestions on top for now. We will work on these in later phases."
Whole wording: `USER_FEEDBACK.md`. Comes after the four foundations (F1 to F4). "Today" was read from the code on 29 December.

**What the user decided** (W1 to W11, W14, W24)

| | Task | Today | What has to happen |
|---|---|---|---|
| W1 | **Build the districts of the story** | City and the way to Crescent Heights stand; step 4 of the bigger world is paused | In the order of the story: Qasr Rimal with desert and farms, then the present city as student city, Glass Bay, Lantern Mile, Mizan International, Sanobar Forest; Makkah and Madinah as separate maps after review |
| W2 | **Few real interiors** | Many rooms are built, some of them hardly used | Enterable: every **kind** of shop, homes of friends and neighbours, the own office, homes one can buy, school, university, masjid, madrasa, some places for free time (gym, clubs and those in W12). Everything else is a front |
| W3 | **Rooms only for cutscenes** | None | Built away from the city, loaded only for the scene, so they cost nothing while playing. List comes from `STORY_PLAN.md` (council hall, Zafar's office, lift, Julian's flat) |
| W4 | **Windows that seem to have rooms** | Begun: `window.gdshader` calculates a room with curtains and light at night, but the same plain room everywhere | One shared shader with an atlas of room pictures: flat, office, stairway, shop, workshop, hotel; other sizes; people as silhouettes in the evening; curtains and blinds. Bent glass and shop windows too |
| W5 | **No people on the map without a reason** | `city_map.gd` `yours()` shows family, friends and those one has wronged, always | A person is on map and minimap only while they have a mission to give or belong to a running one. The markers of relationship go |
| W6 | **Only important people have names** | `data/crowd.json` gives every passer-by a name, nearly all Muslim ones | Named: people of the story and of side missions. Everybody else by what they are: Stranger, Neighbour, Shop owner, Student, Driver, Nurse |
| W7 | **People of every background** | Names, greetings and talk take everybody for Muslim | Names of the named mixed as in `STORY_PLAN.md`; greeting, small talk, clothes and prayer times fit the person; not everybody goes to the masjid at the adhan |
| W8 | **Shops without names of persons** | "Hamza the Butcher", "Barber Salim", "Rafiq Motors", "Layla's Kitchen" and others | Barber, Butcher, Bakery, Tailor. The keeper is "Shop owner" unless the story needs them. **Ids of places stay as they are**, saves hold them |
| W9 | **Signs made properly** | Flat boards with plain written text | Present city: a wooden plank with frame, brackets and wear, a painted logo and only the word (scissors, Barber), as a Blender model with an atlas of logos; hanging signs at the side for walkers |
| W10 | **A shop is known by its front** | Mostly the same front with another colour | One front for each trade: barber's pole and mirror, bakery with warm window and trays, butcher with hooks and tiles, garage with roller door and tyres, flowers on steps, tailor's dummies. Readable from across the road with the sign hidden |
| W11 | **Every place its own feel** | One style | Village: mud brick, cloth shades, goods on the ground, signs by hand or none. Present city: wood and paint. Glass Bay: glass, metal letters, light. Lantern Mile: neon, screens. Applies to doors, lamps, street furniture, sounds and clothes as well |

**Suggestions of Claude on top** ("yes" = accepted by the user on 29 December; the others are open)

| | Idea | Why |
|---|---|---|
| W12 (yes) | More places for free time with rooms: **football and basketball hall, swimming bath, archery range and stable, cinema, arcade, tea house with board games, library, climbing hall** | Each uses something the game can do or will need for the story. Clubs only as a place of the story, not as a reward (STORY_PLAN part 4) |
| W13 | **A board of rooms:** each interior is a set of pieces (counter, shelves, light, floor) that builds several shops of one kind | Ten barbers that differ, for the price of one |
| W14 | **The map tells what can be entered** (user, 29 December, instead of signs at the doors): on map and minimap a building one can enter has a slightly different colour from one that is only a front; with a line in the legend. The plum palette stays | One sees before the way there whether it is worth it. Difference also in brightness, so that nobody has to tell colours apart |
| W15 | **A bell at closed homes:** a voice, a light, "nobody at home" | Makes closed houses live without an interior |
| W16 (yes) | **Nobody is labelled a criminal beforehand.** A drug dealer is a "Stranger" until one knows what they do | Otherwise the label spoils the story, and people would react to what they cannot know |
| W17 (yes) | **Names are learned.** Whoever tells you their name changes from "Neighbour" to it, and stays so | Getting to know somebody becomes worth something; fits the ledger |
| W18 | **Quiet markers for missions:** one sign for the main story, one for side missions, seen only near by or on the map; can be switched off | Fits the quiet screen the user wants |
| W19 | **The day shows on the fronts:** shutters go up and down, lamps go on, trays are carried in, Friday noon and Ramadan evenings look different | Much life for little work |
| W20 (yes) | **Light from inside falls onto the pavement** at night, coloured by the kind of shop | The cheapest step to a street that looks alive |
| W21 (yes) | **A test picture for each district:** one street corner built completely, shown to the user, only then the rest | Prevents a whole district in the wrong style |
| W22 | **Interiors loaded on approach** and let go again, with a fixed limit of memory; from outside the window picture (W4) matches the real room | Keeps the big map smooth; no jump at the door |
| W23 | **One look at the names of all shops in the island plan** (`plots.json`) at once, not only in the present city | The same fault would otherwise be built 165 times |
| **W24** (user) | **Real shop doors that close and lock.** Today every shop is an opening 2.2 m wide and 2.4 m high without a door (`rooms.gd`, `gaps`); at night only the keeper is missing and one walks in. Wanted: a door of real width (about 1 m, large stores a double door of 1.6 m, garages a roller door), from Blender, with solid shape, glass and handle; locked after hours with a sign "Closed", light off or dim, shutter down | To be thought of: whoever is inside at closing time is asked out and never locked in; people, keepers and missions use the same door; breaking the glass at night is burglary and is seen as such; hospital, masjid and station follow their own hours; a save made inside a closed shop opens outside or lets one out |

**Order:** see THE ORDER at the top. Inside this list: W5, W6, W8 (data and code, small, need no new models; old saves must keep trust in people whose names go) → W9 and W10 for the present city → W4 → W21 with the village → W1 district by district, each with W2, W11, W14 and W24 → W7 with the talks of the story → W3 with each act.
**Goes with:** shops in `BLENDER_LIST.md` batch 4 and 7, sets of pieces in `BIGGER_WORLD_PLAN.md`, F4 for doors, smarter people for W7 and W17. **Not to be built twice:** new interiors planned in step 4 of the bigger world are held against W2 first.
**To be tested:** no shop shows a person's name; nobody without a mission stands on the map; saves of before still know whom one has wronged; pictures per second in the densest street with the new windows and fronts.

## PUSHES (28 December 2026, fourth order; replaced by THE ORDER at the top, kept for the details)

User: "highest ROI ... means overall game experience for someone who I show the game too - What are the things that he will notice first when he starts". So: first what one notices in the first minutes (picture, smooth play, how the
character moves, how alive the streets are, how driving feels), then what one finds later. Among equals the quickest first. Tasks of one push touch different files and run side by side; whoever opens a file does all that waits for it.
Numbers are those of ORDER AND BATCHES below, M numbers those of `MECHANICS.md` (the batch numbers there are the old ones; the push here counts).

**Push 2, out on 28 December 2026 as `8be15a1`.** 1 to 5; 6 lying pieces leave the physics (`heaps.gd`), 7 stutter at the first break (coloured parts prepared ahead, dents on a second thread, lighter falling cloth); every ordinary book can be read; settings page "Credits"; the full test runs as many bots as the computer allows; umbrella and torch with two states (R); wardrobe tried on live, dyes, cap; fridge with shelves; stove with ingredients; M1 jump out of a moving vehicle; vehicle doors stay as they were left.

**IDEAS FOR THE USER** (found by Claude unasked; since 28 December 2026 obvious ones are a yes by themselves if they work properly and cost no frames; 1 goes into push 3 with wudu, 2 with the reactions of people, 3 to 7 where their files are open anyway):
(1, 2, 3, 4, 6 and 7 are built and in push 3.)
1. Water one can use: sinks, taps and the fountain only show a text. Hands under the water, a sound, drops; the same moves serve wudu and washing up. Recommended with push 3, because wudu needs it.
2. The keeper of a broken stall: today he stands in his wreckage and does nothing. He should shout, gather his fruit, and one can help him or pay; that is the game's own subject, making good what one did. Recommended with the smarter reactions.
3. Kneeling to pick up, repair or plant: the recorded move `kneel_work` lies in the game and is never used. Quick.
4. Shoes: taken off at the door of the masjid and at home, put on the rack, and on again. Small, seen at once, and right.
5. A radio one can switch on and off, with sounds of the city and nasheeds without a computer voice; needs free recordings.
6. Washing on the lines: taken in when it rains, by people too.
7. Ducks and cats one can feed with bread from the bag; now they only show a text.

**Step 1 of the audit.** Out as `eef1445`: 71 of 71 bots clean, 1498 checks, extra tests clean, 86 pictures a second (88 before in the same test). H1, H2, H3, V1, V9, K2, C11, C12, C15, E1, G4, A8, A20, I6, I8, with A5, C9, K9, and N9, N18, N19, N33, N43, N48 of `docs/GODOT_CAPABILITIES.md`.
- Open: N45 gamepad (sticks, triggers, rumble); N10 with the runner for actions (F4). Seen on the films and not mended: the free hand hangs in the air behind the back while leaning over the sink.

**Push 3, the first minutes. Out on 28 December 2026 as `38f3133`.**
- Done: slowest pictures of the long drive (18 slow ones instead of 58, `ahead.gd`); first step, stopping, turning on the spot, stairs, slopes (`paces.gd`, test `gait`); standing and getting up by gender and age; better cracks, soft worn paint, whole lamp posts; people come and go in dots.
- Moved on: 33 trial of matched motion, M15 roll after a drop, M16 slide at a run (none is in the five steps the user named for this push).
- Measured for the user's idea that broken things vanish and come back after a while: it gains neither pictures (0.6 ms with 40 broken things near, nothing when far) nor memory (10 of 1,300 MB). As the user asked, not built for that reason. Today: back after 3 minutes when one is 130 m away.
- Cutscenes (new `scripts/world/cutscene.gd`, used by all): 63 prebuilt scenes with camera shots, a soft way in and out, and a key to skip: namaz, wudu, reading the Qur'an (its own animation, never the one for books), reading in the library. Not for eating and sleeping.
  Islamic acts: the very first time in the game teaches step by step; from the second time on it is the cutscene. Skipping gives the same result as watching. Order and form of each act go to a person of knowledge before they count as finished. No voice made by a computer. (User, 28 December 2026.)
  Recorded movement, hands and things checked from close by in pictures.
  Recordings: namaz from the database of the university in Izmir (IYTE, CC BY 4.0, 10 people as BVH, `third_party/motion/iyte_adl`): SJD prostration from sitting and back, RAI bow with hands on the knees, RTS down into the sitting of the prayer and up,
  CLS sitting down cross-legged. The user said yes to a page of credits (28 December 2026): `data/credits.json`, settings page "Credits"; take the mark "waits" off the row when the recordings are in the game. Mixamo has nothing for wudu, reading or namaz (searched 28 December: praying, wash, wipe, reading, book, face); CMU has 02_10 "wash self" and 79_90 "washing". `tools/motion/sheet.py` draws recordings.
- Done, 28 December 2026 evening: prayer and wudu on recorded motion as scenes, Qur'an (`quran.gd`), an hour in the library, water at sinks, taps and fountains, shoes at the door, washing in the rain, ducks and cats.
  Still open: a dress with sleeves that roll up for wudu in the women's area; the wording and order of all acts by a person of knowledge; shoes in other people's homes and the madrasa; somebody who takes the washing down.
- Vehicles: 9 truck and bus exit, M26 indicators, hazard lights, headlights by hand; getting on and off motorbikes, scooters, quads and bicycles, pedalling from recordings (`saddle.gd`). M30, slide over the bonnet, is moved on.
  Still open: the side stand of the motorbike is part of the model and stays down while riding; for a moment a thigh dips up to 6 cm into the saddle; no pictures at night.
- Clothes, still open after T8c: a small gap at the ankle in a full run; an apron hangs a little to one side when kneeling.
- Bus and train, for T13: passengers who stand and hold on; the other buses in the city are seen with people only up to 60 m.
- Keepers of broken stalls (`keepers.gd`): they call out, gather, can be helped or paid, and remember.

**PAUSE after push 3 (user, 28 December 2026). The user has played it and sent feedback: see the top of this file.**

**Push 4, living streets.** 17 measure crowd and traffic, 18, 19, 20 distance stages for people and vehicles. 21 theft in a shop, 22 ramming, 23 attack in the street, 24 more situations. M9 passers-by film and call, M11 hands up, M23 through a crowd. 36 rhythm of the day.

**Push 5, many people and vehicles.** 34, 35 kits for people and vehicles, 37 numbers raised. 40 new clothes, 32 clothes that cut through. M8 ambulance, fire engine, tow truck. Everyday moves, part 2: doors, sitting, picking up, vehicles.

**Push 6, driving and crashes.** 26 metal that bends, 27 parts that come off, 28 smoke and fire. M7 burst tyres, M10 on a moving truck, M20 shutters broken through, M21 fire that spreads, M22 passenger, M31 seat belt, M34 to M42 lock and alarm, tow rope, pushing, wheel change, wheelie, cargo, trailers, hydrants, power cut, M45 dirt and washing.

**Push 7, fighting and climbing.** 30 fighting moves, 29 blood and bruises, 31 feet and knees in walls. M5 hang on an edge, M6 roof to roof, M14 drainpipes and ropes, M47, M48 leaning and balancing. M3 heard and seen, M4 hiding, M12 change clothes to be recognised less, M32, M33 throwing over and distracting.

**Push 8, a larger and finer city.** 45 Crescent Heights with people and shops, 46 background beyond the edge, 39 surface relief, 41, 42 large models, 38 Blender batches.

**Push 9, touch and use everything.** 10 goods on shelves can be bought. 12 small mismatches, 13 plain boxes, 14 doors, gates, lids, 15 people by part, vehicles by panel, 16 everything against everything. Things with several uses: bottle, bucket, folding chair, rug, rope. M50 trolley and wheelbarrow. M27 to M29, M46 helping people. M43, M44, M49 falling trees, traces, stuck lifts.

**Push 10, wide world and free time.** 47 further districts, map 60 % bigger. 43 animals, 44 horse. M13 diving, M19 photo mode, M51 to M57 skateboard, fishing, rowing, gardening, kites, camping, drone.

**After that, each only after a yes:** 25 story outline (text, can be read at any time) and 56 story; 50 to 52 and M2 law, police, court; 53 to 55, M18, M24 places, work, races; 48 Noor Quarter; 49 Mecca; 57 to 59 Mizan engine, home and family, dialogue; 60, 61, M17 voices, sound, music, radio; 62 finish and release.

## ORDER AND BATCHES (the numbers; the order is that of PUSHES above). Each batch is built together, gets one full test, then a push

The details are in THE COMPLETE LIST and the lists below.

**Batch 1, Second push, now:** 1 Speed: cheaper stall breaks, 10 goods of a stall with physics, hidden things not drawn. 2 Cloth roofs, torn cloth, clothes, lighter plants. 3 Bus and truck in and out, phone, reading. 4 Exact shapes: street furniture, fixed furniture, aircraft, trees. 5 Kitchen, home and office things from Blender, loose things there.

**Batch 2, Quick fixes:** 6 Lying pieces leave the physics. 7 Stutter when something breaks for the first time. 8 Shimmer of wheat, light streaks, colour tint, thin line. 9 Jump after getting out of the truck, bus driver who appears suddenly. 10 New goods on shelves can be bought. 11 Better road cracks.

**Batch 3, Collisions:** 12 The 125 small mismatches. 13 Plain boxes that code still uses. 14 Doors, gates and lids. 15 People by body part, vehicles by panel. 16 Everything against everything, tested.

**Batch 4, Base of the bustling city:** 17 Measure crowd and traffic. 18 Distance stages for people. 19 Distance stages for vehicles. 20 Far ones drawn together.

**Batch 5, Smarter people:** 21 Shared mind, with theft in a shop. 22 Ramming: leave, avoid, ram back. 23 Attack in the street: run, help, fight. 24 More situations. 25 Story outline as text, for approval.

**Batch 6, Damage that looks real:** 26 Metal that bends where it was hit. 27 Good-looking parts that come off. 28 Smoke and fire from Blender. 29 Blood and bruises.

**Batch 7, Movement and fighting:** 30 Fighting moves, combos, grabs, throws. 31 Feet and knees in walls while climbing. 32 Clothes that cut through. 33 Trial of matched motion for the player.

**Batch 8, Many people and vehicles:** 34 Kit for many characters. 35 Kit for many vehicles. 36 Rhythm of the day, mix of each district. 37 Numbers raised.

**Batch 9, Blender assets:** 38 What is left of Blender batch 1, then batches 3 to 8, breaking by material. 39 Surface relief. 40 New clothes.

**Batch 10, Large models and animals:** 41 Cargo ship, cranes, docks. 42 Towers, stations, bridges, airport, masjid tower. 43 Animals. 44 Horse and riding.

**Batch 11, Bigger world:** 45 Crescent Heights with people and shops. 46 Background beyond the edge, unseen wall. 47 Further districts, map 60 % bigger. 48 Noor Quarter (plan first). 49 Mecca (review first).

**Batch 12, Law, after a yes:** 50 Witnesses and reports. 51 Police and chases. 52 Court and prison.

**Batch 13, Places and work, after a yes:** 53 Gym, ring, barber, clothing shop. 54 Activities, sport, investigations. 55 Work, trade, factions.

**Batch 14, Life and story, after a yes:** 56 Story built. 57 Mizan engine. 58 Home, family, calendar. 59 Dialogue, childhood to old age, pilgrimage.

**Batch 15, Finish, after a yes:** 60 Voices. 61 Sound and music. 62 Final picture, whole play-through, release.

**New mechanics** (`MECHANICS.md`, 28 December 2026): 57, each with its batch; jumping out of a moving vehicle comes first, in batch 2.

## THE COMPLETE LIST (28 December 2026, 12:20; asked for by the user). This order counts, the lists below keep the details

**A. Being worked on together (second push):** speed (fewer needless checks, 10 goods of a stall with physics, hidden things behind buildings not drawn), cloth and plants, vehicles, phone and reading, exact solid shapes, kitchen, homes and offices, faults found on the way.
**B. Quick wins right after:** 1 what is slow when a stall breaks. 2 lying pieces leave the physics. 3 shimmer and light streaks still open in BUG_LOG.md. 4 better road cracks. 5 the 125 small collision mismatches, plain boxes, doors, gates, lids.
**C. The bustling city:** 1 crowd and traffic measured. 2 distance stages for people. 3 the same for vehicles. 4 far ones drawn together. 5 kit for many people and vehicles, with a budget check. 6 rhythm of the day, mix of each district. 7 numbers raised.
**D. Smarter people:** 1 the shared mind with theft in a shop, ramming, a fight in the street. 2 more situations. 3 witnesses, reports, police, court, prison (own phase).
**E. Vehicles and fighting:** 1 metal that bends where it was hit, good-looking parts that come off. 2 fighting moves, grabs, throws. 3 blood and bruises. 4 trial of matched motion for the player.
**F. Assets in Blender:** 1 batches 2 to 8 with exact shapes and breaking. 2 cargo ship, cranes, towers, stations, bridges. 3 smoke and fire. 4 surface relief. 5 clothes. 6 animals and horse.
**G. The bigger world:** 1 Crescent Heights with people and shops. 2 further districts. 3 background beyond the edge, unseen wall. 4 Noor Quarter (plan first). 5 Mecca (review first).
**H. Later phases, each after a yes:** story outline, gym, ring, barber, clothing shop, activities and investigations, work and trade, Mizan engine, home and family, voices, sound and music, childhood to old age, pilgrimage, final picture and release.

## SECOND PUSH: GO ON HERE FIRST. Points 0 to 4 and 6 are BUILT (28 December 2026, morning); point 5 is next (user's play test of 247ff43, which is on GitHub and in C:/MyVibeGame)

STATE, 28 December 2026, 12:20: points 0 to 4 are on GitHub (`4f2f5ea`) and in the user's copy. Point 5: the four jobs are joined in `mechanics-fixes`; their bots are clean one by one, `fit` and `shapes` ran; the full test over all together and the push come next.
Not looked at in pictures yet: awnings and torn cloth, clothes, fields, bus and seats, phone and reading.

00. User, 28 December 2026, midday: improve the pictures a second further, at the stalls and in other places. Stall goods are all the same and nobody picks up all of them: far fewer loose ones with physics (400 was far too many). Measured with `tools/run/pictures/costs.gd`.
0. Performance comes first (user): many assets and much physics are in now; plan it as a whole, without a loss of play or realism. Fewer objects at once are allowed where it is needed for smooth play.
   One budget for all physics (bodies awake, new bodies in one frame, soft cloths, broken pieces), shared by stock.gd, breakage.gd, wreck.gd, belongings.gd, in place of a limit in each; what is near and large goes first. Same for what is drawn and for scripts per frame.
   Worst cases as a bot with a limit on frame time: three stalls hit at speed, a crash of several vehicles, a shop knocked over, a crowd in the rain at night. Measured before and after every batch.
1. MAJOR: heavy lag as soon as one drives into a food stall; the user thinks too many loose things fall at once. Measure first (bot + window: ms of physics, script, drawing, bodies awake, before and after a crash into 1 and 3 stalls), then mend.
   Ideas: few real bodies at once (nearest, biggest), the rest fall as simple drawn things without physics and lie still; simple shape per fruit; let them sleep soon; spread the waking over frames; no fruit against fruit; fewer soft cloths.
   What fell stays lying and can still be picked up. A bot has to hold the frame time from now on: the full test did not see this lag.
2. Wardrobe: right door goes through the wall when open. Move the wardrobe in the room (the user's wish) until both doors swing free; with it its goods, spot and `props.json`; bot `hinges` checks doors against walls.
3. Lens effects look like a downgrade to the user, above all volumetric haze and motion blur: NOT simply off (user): try several strengths of each (haze thinner and only far away, blur shorter and only at speed, never when merely looking round, grain, bloom), pictures and short film strips side by side, the user chooses. What still looks worse then goes off. Measure speed again (84 against 90, more hitches).
   Purpose of the haze (user): it is there to hide the change from the simple to the detailed buildings. Windows, air conditioners and fans now pop up suddenly when one comes near. Find the best way without losing speed:
   first look which ranges and fades there are (`Kit.fade_far`, visibility ranges, `reach` in the street shaders, bot `popping`), then a soft change (dither in the shader over some metres, simple and detailed version overlapping, small parts later
   than large ones), measured against the present speed; the haze is tuned to the distance of that change. Film strips of walking and driving towards a house, day and night.
4. Umbrella and stick: (a) in the hand there is no choice to throw or to put into the bag as with other things; (b) only ONE thing in the hand (user): while something is held nothing else can be picked up, the prompt says to store or throw it first; (c) after grabbing an old person a second stick appears
   in their hand and goes seconds later: must be one and the same stick, never a copy; (d) both are weapons: attack key strikes with them, throw gets a key of its own. Look at the key table first, tell the user the new keys. Bot for all four.
5. Then the four saved jobs (below): cloth and vehicles whole, of shapes and kitchen what is finished and tested. Review their code first, it was stopped unreviewed. Not before 1 is mended: more loose things in homes would make it worse.
6. `godot_project/tests/tour.gd.uid` lies untracked in C:/MyVibeGame: commit it here; the update of the user's copy stops at untracked files.
Push 1 to 4 first by themselves if 5 takes longer.

## A bustling city (user, 28 December 2026, midday: a goal for later, shapes how everything is built from now on)

User: more traffic with more kinds of vehicles, more people of more kinds who walk, on a map 60 % bigger than today, without a loss of speed or realism. Real physics only where it is needed;
where it is too dear, a cheaper calculation that looks the same, as large modern games do. Not for every asset, but to be tried for some.

What there is already: traffic runs along its lanes by calculation, small goods fall by calculation (`tumble.gd`), far streets are simple versions, 10 goods of a stall have physics.
Measured 28 December (stalls, 1920x1080): 32 cars 0.7 ms a step (22 microseconds each), 193 people 0.9 ms, 4600 draw calls 5 ms, graphics card 11.6 ms. The card and the drawing are the tighter limits, not the physics.

User, later the same day: people, faces, sitting and vehicles simple far away and detailed near by, very far ones not drawn at all; design everything as in a modern AAA game, and look up how those do it.
What large games do (looked up 28 December 2026):
- Assassin's Creed Unity (talk of its AI programmer at GDC 2015, report: https://game.watch.impress.co.jp/docs/news/20150307_691715.html): three kinds of people by distance. Under 12 m all abilities, at most 40 of them, 0.5 to 5 ms each;
  12 to 40 m looks real but does little, under 0.15 ms; beyond 40 m not autonomous, about 2,000 triangles and 11 bones, under 0.025 ms. Thinking less also means fewer animations and less drawing.
- Unreal's crowd system "Mass" (https://dev.epicgames.com/documentation/en-us/unreal-engine/overview-of-mass-gameplay-in-unreal-engine): high, medium, low, off, with a distance and a largest number for each; far ones as instances whose walk is
  played in the shader; what is not seen is worked out less often.
- Godot (https://docs.godotengine.org/en/stable/tutorials/performance/optimizing_3d_performance.html): MultiMesh for the many, versions by distance, and not drawing what stands behind buildings (occluders).
User, same day, a requirement for later stages: many more people (faces, body shapes, clothes, gender, age) and many more kinds of vehicles; the way they are built must carry that. Looked at in the code:
- People are a kit already (`character_look.gd`): one skeleton file per body with many layers, joined into one mesh with up to four coarser versions. Weak point: every look is a mesh of its own (61 for 60 people), so nothing is
  drawn together and memory grows with each person. Wanted: new faces, bodies and clothes stay DATA plus layers from Blender, no new code; a fixed set of far figures (body kind x silhouette), coloured by number, stands for
  everybody beyond the middle distance; looks kept in a store with a fixed size; motions shared by all with the same skeleton.
- Vehicles share their meshes already (`car.gd`), 9 parts each. Wanted: chassis, wheels, inside, body and paint as parts of a table per kind; for the distance one joined mesh per kind, coloured by number.
- Damage (user, same day: distortion and damage more real, and parts that fall off should look good): every vehicle of the kit is planned with it from the start. Near by, metal gives way where it was hit and as hard as it was hit;
  doors, bumpers, bonnet, mirrors, wheels and glass come off as parts of their own with weight, torn edges and paint, and lie there with an exact solid shape. In the middle distance a ready-made bent version, far away only smoke and a stop.
- A check in the bots that a new person or vehicle stays inside its budget of triangles, parts and memory, so that variety cannot slow the game down unnoticed.
(Built on 28 December, `massing.gd` `_hides`.) Found on the way: nothing that stands behind houses is left out of the drawing (no occluders in the project). Probably the largest single gain in the streets; to be tried and measured first.
APPROVED by the user, 28 December 2026 ("These are all in the plans and I want you to work on these and keep them in plan"): people, vehicles, damage and the bustling city. Not started; begins after the second push, first with not
drawing what stands behind buildings, then the distance stages. The result is shown at each stage. Each step is measured with `costs.gd` and `clock.gd`:
1. Three stages for each person and vehicle. Near: everything as today. Middle: calculated movement, simple contact, half as many decisions. Far: only a place on a route, drawn as one of many. It changes stage unseen or softly.
   What is touched, hit or pushed goes to the first stage at once, so that every blow is still real.
2. Far people and vehicles drawn together (MultiMesh with walking baked into a texture): hundreds cost a few draw calls.
3. Parked cars, street furniture, boards: no awake body until something comes near (much of this is so already); broken pieces turn into plain drawings when they lie still.
4. What costs most in scripts moves into compiled code or onto a second thread, only if steps 1 to 3 are not enough.
5. New vehicle kinds and people from shared Blender parts and shared materials, so that variety costs little memory. Then raise the numbers in steps, with the lag test as the limit.
Order: before the bigger map and before more traffic, because both build on it.

## Beyond the edge of the map (user, 28 December 2026): in the plan, belongs to the bigger world

User: outside the map the world goes on as a realistic background that copies what is near by, and an invisible wall keeps people from leaving.
- The background is made of the simple far versions of the same streets, houses, fields and coast, chosen by what lies on this side of the edge, so that it costs little and no seam is seen. Lights at night, haze and weather lie on it too.
- The wall is only the last resort. Before it comes something that belongs there: a road closed for works, a fence, a railway, a steep slope, water. It holds the player, cars, boats and aircraft (these turn back by themselves), thrown things and the camera.
- It slows softly instead of stopping dead, does no damage (there is such an edge in the car already: meta "edge"), and people and traffic never plan a way across it.
- A bot walks and drives along the whole edge: no gap, no fall out of the world, no empty view.

## Smarter people and their reactions (user, 28 December 2026, midday): in the plan. Design below is a proposal, shown before it is built

User: people should react like people, with something like a hundred cases in every kind of situation. Examples: whoever takes or steals something in a shop has the shopkeeper after them, who attacks; whoever rams a vehicle meets
drivers who just leave, who keep out of the way, or who get angry and ram back; when somebody is attacked some run and some do something. Later, when the police and the rest are in action, a really high level: people report the player,
are witnesses, get scared, and much more.

There already, each written by itself: angry drivers, struck people who fight, flee or call for help (`nerve.gd`), robbed people who give chase (`pursuit.gd`, `theft.gd`), witnesses counted (`director.gd`), fines and patrols (`law.gd`).

Proposal: one way for all of it, `mind.gd`, instead of a script for every case.
1. **Something happens**: every deed is announced once with its place, kind, strength and who did it (theft, blow, crash, horn, scream, weapon in the hand, fire, kindness, call to prayer). Only who is near and could see or hear it is told.
2. **Who am I**: each person has a few traits (courage, temper, honesty, care for others, haste), a role (shopkeeper, driver, guard, elder, parent) and a relation to those involved (own goods, own child, friend, trust in the player).
3. **What do I do**: a table of answers per kind of event (stare, step back, shout, film, help, call for help, block the way, chase, strike, flee, hide, forgive, report). Each gets a score from traits, role, relation, danger and numbers;
   the highest is taken, with a little chance. New cases are new rows, not new code: 20 events by 13 answers by 10 roles gives far more than a hundred cases in each situation.
4. **It spreads and passes**: fear and anger jump to neighbours and fade; one brave person draws others along; a crowd gathers and breaks up. After it people go on with their day.
5. **They remember**: who saw what, how sure they are, and whether they saw the face. Later that is what witnesses tell the police and what rumours are made of (phase with police and rumours in PHASES_3_TO_13_PLAN.md).
6. **It costs little**: people think when something happens, not in every step; full minds only near the player, farther off a crowd reacts as a group (the stages of "A bustling city").
Limits that stay: nobody can hurt a child and children never fight, they run to an adult; nothing at a mosque that mocks prayer; most people are decent, so help and calming down are as common as anger; walking away and making good always work.
Order: after the distance stages, because the mind uses them. First three situations as a trial: theft in a shop, ramming a car, a fight in the street. Then more rows. Police, reports and testimony with their own phase.

## GO ON HERE (28 December 2026, 01:35, written before the usage limit was reached)

1. Stage 1 (`1001d2d` and one corrected line in the glass bot) was in its full test. `.run/finish2.sh` in `mechanics-fixes` pushes it by itself if bots, extra tests, speed and a long drive are clean. Look: `git fetch; git log -1 origin/main`, and
   `final-set/.run/ship_1001d2d.txt`, `extra_*.txt`, `soak.txt`, `speed.txt`. If it is not on GitHub: mend what failed, `ship2.sh` again, `autopush.sh`. The user's copy is only updated while the game is closed there.
2. Four unfinished jobs, each in `.claude/worktrees/agent-<id>`, branch `worktree-agent-<id>`; the last commits say what is unfinished. Not tested as a whole, not to be pushed as they are:
   a7114a8b01e10ea1e cloth, stall roofs, clothes, plants; a2834b6f1faf4f5c7 truck, bus door, phone, reading, drivers; a7b8302d558f31edd exact shapes of Blender assets, bot `contacts`; af554151028761a3c kitchen, home, loose things.
   Wish of the user: a7114a8b (cloth, plants) and a2834b6f (vehicles, phone) go out first and whole; of a7b8302d (shapes) and af554151 (kitchen) the part that is finished and tested goes with them, the rest later.
   Finish one at a time, join it into `mechanics-fixes` (things.gd, fitted.gd, play.gd and tile.gd are changed in more than one), then `AGAIN=1 tests/solids.gd`, `tests/fit.gd`, pictures, full test, push. One push for each.
3. Tests: one or two at a time (user). `MIZAN_FIRST=1` goes before all that wait. Windows need `--disable-vsync`, or they hardly move on while hidden.
4. Open: blue-green picture at the corner -90, -196 looking 1.21 (glass before the camera, or a fault? take a picture from a few steps back); small faults in BUG_LOG.md; the user decides which lens effects are on at first (proposed: grain off).

## ORDER FROM 28 DECEMBER 2026 (this one counts; the older lists below keep the details)

The user: "Half built stuffs should be completed tested and pushed. Then assets and collisions and after that we sorted all the remaining work in order of quickest and highest ROI items".
What the user reports from playing comes before the next item. The user said yes on 28 December 2026: stages 1 to 3 are worked on together, small separate jobs side by side, then one full test over all.

**Stage 1. The held batch (`mechanics-fixes`):** 1 rename one `fridge_case`, solid shapes of wardrobe and fridge into `solids.json`. 2 umbrellas and sticks. 3 wardrobe, fridge, room doors, also with somebody in the way.
4 haze, motion blur, grain, bloom: pictures on and off by day, night, fog and indoors, flicker and speed test; the user then decides what is on at first. 5 broken pieces. 6 test scripts work from the project, not from a temporary folder. 7 full test, push, note.

**Stage 2. Other half-built things:** 1 stall roofs one cannot pass, torn cloth, clothes in movement. 2 lighter plants (`claude/plants-e94426`). 3 real people at the wheel (`drivers.gd` is in the game; see what is missing).
4 truck and bus in and out. 5 phone (recording is there) and reading. 6 loose things in homes and offices. Nothing left to take over from `claude/recorded-motion-265847` (knee fix is in main), `claude/physics-mechanics-542ede`, `claude/street-models-bf12e3`; deleted only after the user's yes.
Step 4 of the bigger world is half built as well, but large: stage 4.

**Decision of the user, 28 December 2026, for stage 3:** any two things in the game meet as they would in the real world, by their exact solid shape. Whatever is not made in Blender is modelled there first and
gets its solid shape from that model afterwards, so that a new design never leaves an old shape behind. So no work goes into shapes of things that code still draws, except where one falls through or gets stuck.
Order: first the exact shapes of everything that already comes from Blender (user, 28 December 2026: now), then Blender batches 2 to 8 (`BLENDER_LIST.md`), the exact shape with each, then the 125 mismatches that are left, then everything against everything.

**Stage 3. Assets and collisions:** 1 the 125 small mismatches. 2 what code still makes solid as plain boxes. 3 every door, gate and lid. 4 people by body part, vehicles by panel. 5 Blender batches 1 (rest) to 8, breaking by material with each. 6 everything against everything (table at the end).

**Stage 4. The rest, quickest and most useful first:** 1 stutters, flicker, 60 pictures a second. 2 smarter people. 3 story outline (text, for approval). 4 fighting. 5 blood and bruises. 6 gym, ring, barber, clothing shop. 7 surface relief. 8 police, chases, court, prison.
9 animals and horse. 10 bigger world from step 4. 11 Noor Quarter (plan first). 12 voices, sound, music (plan first). 13 phases 6B (rest), 7, 6, then 8 to 13, each after a yes.

## Order by quickest win and highest return (asked for by the user on 27 December 2026, shown to them; they may still change it)

1 goods and loose things: finish, push. 2 short stutters: the goods cost nothing (87 against 87, 27 stutters against 33), the older ones are still there. 3 diagonal running: built. 4 push and pull from Mixamo: built; phone and reading open.
5 loose things in homes and offices. 6 bus and truck in and out. 7 fog, light motion blur, grain (needs a yes). 8 collision of people by body part, vehicles by panel.
9 fighting moves, combos, grabs, slams. 10 blood and bruises. 11 smarter people. 12 story outline for approval. 13 real people in cars. 14 every door, gate and lid.
15 Blender batches 2 to 8. 16 the 125 small collision mismatches. 17 surface relief. 18 clothes, last dialogue files. 19 police, court, prison. 20 animals, horse.
21 gym, ring, barber, clothing shop. 22 cargo ship, tall structures. 23 Noor Quarter. 24 bigger world, Mecca. 25 voices, sound, music.

## User, 27 December 2026 (goods and loose things, being built now)

- "each object should have their properties perfect so that cloth material (even part of a bigger asset) should be able to sway in windy conditions, rounded objects should be able to roll, and stall goods and goods in shops should be able to fall, so basically each should have some kind of physics"
- "Try to have as many loose objects for knocking down in different places. And for few assets try to some kind of damage or distortion to them if thrown or hit with punch weapon or vehicle. ... player should be able to pick the item up, if the item is a food or drink then two options throw it at someone or eat/drink it, if it is some other unconsumable object just have throw option"

- "Maybe also add option to store it in bag, it should also depend on object sizes of what we can put in bag."
- "Also push a stable version after some good amount of changes are done and tested so that I can check them in the game."

Built and tested by the bot `stock`: all of the above for goods in shops, on stalls, tables, benches and by the road. Open: loose things inside homes and offices,
the same for books and pictures, a hand that really reaches for the shelf (recording "Taking Item").

## ORDER NOW (user, 27 December 2026): assets before animations

"before we test and add animations, we should fix collisions for all assets and make sure all assets are build in blender with their proper properties.
Because if you put animation on a corrected version you may not get these many issues in all tests". And: "we have to have perfect collision and physics implemented for all assets".

1. Collision of every asset follows what is visible (furniture: `fitted.gd`, `tests/solids.gd`; everything: `tests/collisions.gd`).
2. Weight, material, balance and breaking of every loose asset.
3. A list of all assets that are not built in Blender yet, then rebuilt in batches.
4. Every door, gate and lid, part by part, for the player and for others.
5. Only then new animations (points a to f further down). Finished before that, because begun: ladder, bed, bench, fridge, crouch, throwing.
Also (user): after somebody is pulled out of a car its door closed by itself and one passed through it. It has to stay open until one sits.

Belongs to the assets too (user, 27 December 2026: "ridged terrains, roads, pavements walls"): surfaces with real relief: uneven ground, rough asphalt, raised
paving stones and kerbs, walls with joints and depth. What is big enough to feel is felt by feet and wheels. With a speed check, because it covers the whole city.
And whatever opens, bends or turns gets its hinges and separate parts when it is rebuilt in Blender.

### Towards AAA (user, 27 December 2026: "a list of things that we can do to take this game to an AAA level"), ranked

| | What | State |
|---|---|---|
| 1 | Every asset from Blender (solid as seen: done for 185 kinds), solid as seen, with weight and material (`BLENDER_LIST.md`) | in progress |
| 2 | Smarter people: they act on their own, notice, remember and answer; police with them | right after 1 (user, 27 December 2026: "smarter npcs are really needed and will level up the game") |
| 3 | A big story with tons of activities and mechanics, and Islamic depth in missions and extras | first an outline of the main arc, missions and activities for the user to approve; religious parts are read by a person of knowledge |
| 4 | Recorded animation for everything, without a glitch, fitted to the corrected assets | goes on beside the others, "might take time to perfect", as do the models |
| 5 | A steady picture: 60 frames a second as the goal (31 in the last speed test), no stutters | open, needs a task of its own |
| 6 | Surface relief (above) | next to 1 |
| 7 | Light and air: volumetric fog, very slight motion blur, grain, less shimmer | waits for the user's yes |
| 8 | Sound: recorded voices, music, rooms and streets that sound right | waits until it has been planned with the user; adhan and Qur'an only as recordings of people |
| 9 | Fewer places and activities, each finished properly; playtests and polish | always |

Ideas asked for on 27 December 2026, nothing of it starts until the user picks it: story and cutscene scripts (text, can run beside this work); a graphics
pack (volumetric fog far away, very slight motion blur, fine grain, less shimmer; each with its own switch and speed check); denser and more varied plants;
more particles (blowing leaves, spray, dust in light); more of the city put together by code from Blender parts (belongs to the bigger world, which is paused).

## New from playing `27fc3f3` (user, 27 December 2026), in this order

A. Done: speed and fuel in a ring, slimmer bars, a clearer minimap with the road ahead, markers that come in at the rim at any speed, and a new map with legend, keys, scale and compass.
A2. Done: rectangular minimap, one look for clock, prayer marks, tasks, purse, buttons, sheets and meters. User, 27 December: NO box behind subtitles, messages and prompts, only plain text with an edge.
A3. Done (user, 27 December): coins with a coin and counting number, Deen and Barakah only when they change or with Tab, missions only when they change or with Tab (Tab shows all for 9 seconds), small adhan text, names of new places and of the vehicle you enter bottom right, invented vehicle names (`badge` in `vehicles.json`), Bahnschrift as font, camera nearer and with a ball round it so it keeps off walls.
    Rule from the user: "Keep the focus on the game depth more." So after this no more HUD work unless asked: E, F, then breakable parts and the deeper systems.
A6. Done (user, 27 December): names of places and vehicles, money, time, speed and messages are smaller. Rule: the eye belongs to the game, so no large text over the picture.
A5. Done (user, 27 December): the money always shows. Deen, Barakah and missions still only when they change or with Tab.
A4. Done (user, 27 December): no border round the minimap, no box behind time, date and prayers, and the first plum colours back everywhere. "Theme colors shouldn't be changed overall": keep the plum palette of `style.gd` and `loading.gd`. Deen and Barakah stand in the journal under "What you did".
B. Stutters: door and bumper models are now read ahead, and no plant picture is sent while on a road. See the speed test for what is left.
C. Done: in rain the car slides a good third less far, the nose follows the wheel better, and tyres hold a touch more (asphalt 0.79 to 0.81). Much more grip was tried and refused by the tests: rain then made no difference at all. To be judged by the user.
D. Done: a blast tears off doors, bonnet, boot, bumpers and two wheels, for your own and for other vehicles.
E. Done: the steering takes a moment, bodies lean more, high vehicles lift their inner wheels in a hard bend, and a car goes over only when it slides sideways into a kerb or soft ground, or is rammed from the side. Feel not yet judged by the user.
F. Done: people who meet stop and talk with mouth and hands, a stranger can be asked up to three things, and family and passers-by have more to say (`data/talk.json`, `crowd.json`, `family.json`). The 45 encounters were read through and left as they are. Religious texts untouched. Not gone through line by line: `places.json`, `actions.json`, `life_stages.json`.
G. Done (user, 27 December): no names above heads. What people say stands small at the bottom as "Name: words".
H. Done (user, 27 December): everybody you share something with is on the M map and in its legend (family gold, friends green, wronged red). Names under the pointer stand in one box, so they cannot cover each other.
I. Done (user, 27 December): headlights never go under the road. The light is laid on what the picture shows there, instead of on a flat sheet.
J. Breaking (user, 27 December): "it means breaking in multiple parts and it should depend on how they are collided, so each time the break might happen a bit differently". RULE for everything breakable: several real pieces, cut where it was hit; force, place and direction decide how many and where they fly. Done for fences, rails, boards, lamps, signs, benches, the bin and market stalls (`scripts/world/shards.gd`). Next: bus shelter frame, crates, saplings and trees, then buildings, rooms, vehicles.
After the breakable parts (user, 27 December: "Move realistic police to later after breakable parts"): Police: being caught is still a cutscene with choices. Either off for now, or more real and not scripted. Goes with 13, real police.

Later, as it takes time (user, 27 December): Noor Quarter, the older city, gets a new layout and design in the world and on the map, so that it matches the rest cleanly. Goes with the bigger world. Plan and map drawing first, for approval. Saved places, missions and rooms there must keep working.

## Realistic movement and physics (user, 27 December 2026): moved up, comes next after batch 11

**State, 27 December (batch 12, first part):** built: 2 for standing, jumping, landing, rolling and getting up; 3; 4 for falls, lost balance and people who are thrown;
5; the walking stick. Partly: 1 (the body turns to what it does; not yet tested for every action), 4 (blows and vehicles come next), 10 (begun, branch `drivers-wip`).
Hand-made moves still to be replaced by recordings, with the recordings found: list in `tools/motion/README.md`.
Known gaps: fences and walls over 2.45 m and things without a level top cannot be climbed; the shin passes through the edge for up to 7 frames on things
of 1.5 to 1.65 m, the head brushes what hangs low above one 1.66 m thing; no recording of a vault, of free fall or of getting into a car could be found that a game may use.

The user's words: the animations "are not even proper like the person is doing some action/animation and he is facing in some other direction these are really bad and no where near realistic"; walking, sprinting, idle, jump, opening and leaving a vehicle, dragging people out "and all other available animations"; "We have to do something and it should be close to real world." Order:
1. Facing: whoever does something first turns to it and stands at the right distance (doors, people, things, vehicles). For every action, with a test.
2. Recorded movements in place of the made ones: idle, walk, run, sprint, start, stop, turn, diagonal, jump, land; then vehicle door, getting in and out, dragging somebody out. (The user allowed downloading free recordings on 27 December: "feel free to download them if you feel they are better". Only where the licence allows use in a game.)
3. Climbing at several heights: step over, vault (waist), climb (up to the head), jump and pull up (above the head), each with its own movement; fences as well as walls.
4. Ragdoll: falls, being hit by a vehicle, blows, blasts; and getting up again from where one lies.
5. Falling and parachute: one falls out of a plane or from a height with real air drag; a key opens the parachute; it steers and lands; without it the fall hurts as in reality.
6. Flying with real lift, stall, weight and wind; the same check for boats, two-wheelers, trains, heavy vehicles.
7. Collisions: blows, weapons and vehicles touch exactly where the picture shows it. "accurate to perfection"
8. Fighting (user, 27 December, after the seven above asked for "the same animation and realism in fighting"): recorded punches, kicks, blocks and reactions;
   the blow lands where the picture shows it and moves the body part it hits (ragdoll takes over when somebody is knocked down); it is felt: weight, sound, a short halt, stagger.
   More options: light and heavy blows, combinations, dodge, counter, grabs, throws and slams, onto the ground and onto or with things. Anything near can be used as a weapon, and each has its own way of swinging.
   Stays as it is: children cannot be hurt, striking without cause is a wrong, calming down and walking away always work.
   Weapons and things to hold (stick, umbrella, bat, pan, pipe, bottle, spade, plank, torch, rod) are still built in code. LATER, own task: make them in Blender, and more things to pick up and throw.
9. Cars (user, 27 December): breaking the window to open the door, with a real movement; better small games for the lock and for starting it without a key (in the game only: signs and timing, no real instructions).
10. Real people in vehicles in place of the dummy: same people as in the street, with clothes and faces, hands on the wheel, sitting right in every kind of vehicle; simple versions far away, so that it stays fast.
    Belongs with 2 (getting in and out, dragging out), because the one who is dragged out has to be the one who sat there.
11. Blood and bruises (user, 27 December: "make it real world level accurate, blood dripping"), built together with fighting (8), because the place of the blow comes from there:
    marks exactly where the blow landed, on the face (brow, nose, lip, cheek, eye) and all other parts of the body; by kind: fist, edge, blunt thing, fall, vehicle.
    Bruises come slowly and change: red, then blue and purple, then green and yellow, then gone over days; swelling at eye and lip. Cuts close and dry.
    Blood runs down the skin with gravity, soaks into cloth, drips from the wound while one walks or stands, leaves drops and prints, dries dark, and is washed off by water and rain.
    Heavy bleeding makes weak until it is bound. Stays: the switch "Blood: off" shows bruises only, children are never hurt, and no open body or torn limbs.
    Climbing, further (user, 27 December): "Climbing is still far from realistic. Also these animation should work on all different type of assets wherever they are applicable,
    like jumping over building, jumping over fence and other stuffs so make these exhaustive". So: a test that steps over, vaults, climbs, pulls up, catches an edge out of a jump
    and jumps a gap between roofs, on every kind of thing in the city, with a list of what fails.
    The old man's walking stick (user, 27 December): "stick should be a separate asset/item that the old man can remove and bring back from bag/inventory". With it in the hand
    he leans on it when he stands and walks; without it both arms are free.
    **Everyday moves first, all from Mixamo, in every situation** (user, 27 December: "these are few generic animations which we have to perfect in all scenarios (including edge
    cases) using mixamo. This also includes perfecting collision so that the animations works correctly. After these only we can then look at more niche animations like prayer
    tasbeeh and other stuff"). Each one: found on Mixamo (if not there, the other free libraries, and the user is told), fitted, tried at different heights, in tight places, with
    different body sizes, for player and NPCs, hands and feet on the thing itself. Order:
    a. Vehicles: open and shut the door, break the glass, low, high (truck: up by the step) and open (tuktuk) ones, bus door, get in, get out, pull somebody out.
       "This breaking in the vehicle should be tested with all different varieties except planes bikes, quads, cycle".
    b. Obstacles of every height, ladders.
    c. Doors of rooms, fridges, wardrobes. Lie on a bed, sit on a bench. Crouch, walk crouched.
    d. Pick up things small and large, pick up a weapon, push, pull, throw. Read a book, take out the phone.
    e. Fighting: blows and combinations, use of each weapon, grab, throw, slam and choke somebody.
    f. Only then niche ones: prayer, tasbeeh and others.
    **Edge cases for a later visit** (user, 27 December: "keep the edge cases (like trucks or buses) and rare edge cases for later and speed up other animations. Keep all exhaustive
    set of edge cases noted for later visit. We should not waste our time in perfecting animations where it is very difficult or is failing after multiple attempts"):
    - Bus: the driver still appears in the seat. Needs a front door of its own on the kerb side (the painted one overlaps the wheel arch), folding leaves, a step, the way across, sitting down.
    - Truck, getting out: the person "teleported a bit after exiting" (user). Moment: the end of `_step_out` in `rides.gd`, where `release(spot)` lets the body go from the recording
      ("car_out", 4.3 s) into standing. To do: measure hips and feet in the 10 pictures before and after, then lead the last 0.3 s over.
    - Truck: the window is broken with a raised fist led by code, no recording of its own. Moment: `_smash` in `theft.gd`, the 0.2 s before the blow; the body does not go with the arm. Mixamo has no climb into a truck; the recorded entry is led over the step (`climb_in.gd`).
    - Vehicle doors: getting in from the right-hand door, next to a wall, on a slope, and children still use the older made movement. A tuktuk with something beside it: no steps, one just sits.
    - The ambulance does not exist as a vehicle yet; when it comes it is a van with a high seat.
    - Van's sliding door, sport's ragged roof edge over the open door, bonnets and boots by hand.
    - Climbing walls of 2 m and more: the right foot goes up to 12 cm into the wall for 0.15 s as it steps on it (`wall_up` 0.46 to 0.6 s), a knee 4 cm at
      the edge (1.1 to 1.2 s). Vault over 1.1 m: the left knee goes into the front for 0.1 s (`vault_two` 0.15 to 0.25 s), feet touch what lies behind it.
    - Head goes under low roofs by the recording alone; very tall people not tried.
12. **Every asset checked for realism and collisions** (user, 27 December: "I don't see the accuracy part and collision check for all assets and perfect realism task"). NEXT after batch 12:
    a test goes through every building, prop, plant, vehicle, person, animal and weapon and compares the collision shape with the picture (gaps, invisible walls,
    things one can walk through, floating or sunken things); size against real measures; weight and how it slides, tips and bounces; where hands, feet and wheels touch.
    A list with the worst first, then mended. What cannot be measured is looked at in pictures.
    Further (user, 27 December): "when i say each it means it means each and every small asset, I tried jumping over fence which was knee level and it started the animation of
    overhead climbing"; "the player or npc should collide with all assets having collision whether it's fridge, wardrobe, room or vehicle door"; "go through each asset check its
    individual parts like vehicle gates and make sure it works properly same with any other gates, check collisions for all". So: `tests/collisions.gd` compares every kind of shape
    with what is seen, both ways; then every part that opens (vehicle doors, bonnet, boot, house doors, gates, fridge, wardrobe) is opened and checked: shape, hinge, solid when open.
    **Locked vehicles** (user, 27 December): no more old minigame to open them. Break the window (recorded), open, get in as recorded, hotwire in a better minigame; the vehicle never hops.
    **Mixamo everywhere** (user, 27 December): "check mixamo animations for all": every movement in the game is compared with what Mixamo has, and replaced where that is better.
13. **A large store of recorded movement** (user, 27 December: "try downloading as much realistic mocap animations and fit them as per our need, having more of those is better for future stages").
    Whole CMU library (about 2,500 recordings) and the free part of Quaternius Universal Animation 1 and 2 (CC0) on this computer, not in git; fitted as they are needed.
    "Go through all websites to get free options": looked at CMU, Quaternius, Kinemiq (its parkour moves are Quaternius' own), Rokoko, Bandai Namco, LAFAN1, 100STYLE, ACCAD, LAAS parkour. See `tools/motion/README.md`.
Then breakable parts for everything (below), 11 ragdoll, 12 and on.

## First after the reset: breakable parts for everything, not only vehicles (user, 27 December 2026)

"I think after the reset we should work these on other stuffs too and not only limit it to vehicles." Comes before 11 ragdoll.
Same way as the vehicles: parts cut in Blender, one mesh until something breaks, pieces lie on the ground, mended later (`panels.gd`, `breakage.gd`).

1. Street: benches, bins, bus shelters, market stalls, crates, letter boxes. Saplings snap; a grown tree stops a car and drops leaves.
2. Buildings: doors, shutters, awnings, fences and gates.
3. Indoors: chairs, tables, shelves, pots and dishes, television.
4. Other vehicles: motorbikes, scooter, tuk-tuk, quad, bicycle, boats, planes, trains. Sliding doors of vans, buses and trains.

## Batch 8, 9, 10: done (27 December 2026)

- 9: cracks from a drawn picture (`tools/textures/cracks.py`, `crack.gdshader`, `street_kit.gd` `worn`).
- 8: plants lie flat under wheels and feet and rise slowly (`trample.gd`), crops leave bits, bushes are crushed.
- 10: doors, bonnet, boot, bumpers and wheels come loose (`vehicle_parts.py`, `panels.gd`), blows by weight and speed (`wreck.gd` `_exchange`), rolling over (`rollover.gd`), doors when getting in and out (`rides.gd`).
- User, 27 December: traffic drove through burning vehicles and flames hung in the air. Wrecks are solid now, and flames stand on the bent sheets.

Not built yet: snapping saplings; benches, bins and stalls that break; sliding doors of vans, buses and trains; tipping in a bend was not judged by the user.

## The order for now: quickest win first

> Once the bigger world main issue is solved, let's pause it for a second and start another subtask serially in the order of quick and fastest wins

1. Built, 27 December: driving feel: slowing down without the accelerator, brake marks, exhaust smoke (physics, point 6)
2. Built, 27 December: plane controls and slowing down in the air (physics, point 6). Not built: landing gear that folds and flaps one can see, both need parts in Blender
   Built with it: no key hints and no small comments on the screen
3. Built, 27 December: smoke and fire made in Blender
4. Built, 27 December: All vehicles alike, better drifting, drivers and people who do not all react the same way ("After a hit")
5. Built, 27 December: The world never stops: questions while life goes on, short choices ("The world never stops", points 1 and 2)
6. Built, 27 December: Health and stamina only, and running that obeys the bar (same section, point 4). Look at diagonal running here too: if it is only a turning fault in the code, mend it now
7. Built, 27 December: A cleaner screen and better looking talks (same section as 3, point 5)
8. Grass and plants under wheels and feet (physics, point 4)
9. Realistic road cracks
10. Crashes between vehicles, sliding and rolling over; loose parts and doors in Blender (physics, point 5)
11. Ragdoll (rebuilt 27 December 2026 after the user: "our ragdoll is poorly implemented and the body looks messed up, there should be defined anatomy like
    knees can't be bend in opposite direction or head can' be turned fully, same with hand, right now the body looks like a toy"). Joints were limited the wrong
    way round. Now every joint has a person's range. Still open: fingers, holding on to things while falling, bodies carried or dragged.
12. Diagonal running and the other recorded movements (movement, all points)
13. Real police with own vehicles, officers and uniforms, chases and arrests
14. The rest of what is described below: animals, cargo ship and other big structures, doors, other physics

Older wishes of the user, not placed yet; the user may move any of them up:

15. Scenes instead of text: court, prison time, Jumu'ah with khutbah and a full crowd, reading the Qur'an and other books with the page readable, more short scenes
16. Shops and looks: barber, clothing shop, mutton shop, real models for every fruit and thing one buys
17. Gym with working equipment, fighting ring with boxing and grappling
18. Climbing low fences and walls, resting and sleeping under trees and on benches
19. Horse riding (needs the horse from "Animals"), sprint swimming, view from inside vehicles
20. People who talk with each other and with the player on their own
21. Voices, adhan and prayers in sound (adhan and Qur'an only as recordings of people, never a computer voice), listening through the city sound
22. Lawns and far crops made lighter (branch `claude/plants-e94426`), clothes that show skin or cut through in movement
23. The Mecca map, after a person of knowledge has looked at it
Outside this order: the bigger world (rest of step 4 and on), which goes on when the user says so. Work, trade and factions come after it.

The bigger world goes on when the user says so.

The user played `ef71d92` (nine recorded movements, wind, water) on 27 December and said the three things quoted below.

## After a hit (added by the user on 27 December)

> Few things to look at. all cars and not only player cars should have smoke and brake marks and other things in them. I also checked few more things which we have to include, if we hit other vehicle with our vehicle the other vehicle stops and don't start back. We should have options like few of them starts back normally and try to avoid other should get aggresive and start ramming in us. Same goes with fighting, if we hit someone all other npcs react in the same way and starts fighting back, some of them should just run away. All hud and dialogue and interaction updates are either not pushed or not implemented correctly (if pushed). Vehicle drift is still not at its best, I don't see the brake marks or proper smoke (again these should be there for all vehicles including npcs) either they are not pushed or implemented correctly not sure

The user said this while playing `2c8d053` or older: brake marks, exhaust and the cleaner screen were built but not yet pushed.

1. Brake marks, tyre smoke, exhaust, damage smoke and fire on every vehicle, also those in traffic. Exhaust is there for near traffic already.
2. Drifting: the back slides out under hand brake and power and can be held with steering; tyre smoke and curved marks with it.
3. A driver who was hit waits a moment, then: most drive on and keep away from the player, some get out or sound the horn, a few chase and ram. Nobody stands in the road for good.
4. People who are struck or see it differ by character: some run away, some call for help, some fight back. Children always run and are never hurt.

Added by the user on 27 December: "while driving all npcs vehicles follow a very specific pattern, we should have a bit randomness not all drivers are very good, also when they see player car coming they should try to go to other lane give way, some time try to overtake, give it a real world type feel". Built: every driver has habits (speed, distance, how straight), gives way to the player from behind, and goes round slow or standing vehicles. Not built: witnesses who run away.

Also added on 27 December: "flames on other cars should also come if they are damaged a lot, like first few crashes should deform vehicle, then after some more crash smoke starts coming then flame catches then after some time it bursts" and "I mean all vehicles too". Built for every kind, driven, in traffic or parked: dents, grey smoke, black smoke, flames, explosion after 13 seconds. The people in a burning vehicle in traffic get out and run.
"Smoke from car are coming our constantly in the same proportion ... Think about how real vehicles exhaust smoke looks". Built: a warm engine shows nothing; vapour in cool air until it is warm, one burst under a hard push, dark from heavy vehicles, haze from old ones. Damage smoke comes in gusts and thickens with the damage.

## The world never stops: questions, police, screen and one energy (added by the user on 27 December)

> Also I think we have added useless stuffs which pauses the game at random moments like there is a case where I steel a car and starts driving then the whole world stops because police asks as few questions and we have to choose, I think we have to revamp the whole thing, how modern game works in these mechanics, first don't make the whole surrounding stops or driving or movement should still be allowed but give options too. The options are very long right now so we will be making them smaller and right to point, also the dialogue and choice options are still not looking very good, no police are there, hud still is not upto the level, I think we can minimise or compact few mechanics, like hunger, tiredness, thirst all can be removed with let's say if i eat or drink anything it restores all by some amount, each of these should not have different mechanics like hunger, tired - ask me if you get what I am trying to get

Seen in the code: `encounter_popup.gd` pauses the whole game for every question, and about 30 systems ask through it. So one new way of asking changes all of them.

1. Questions while life goes on: a small box at the edge, two to four choices of two to five words on the keys 1 to 4, nothing is frozen, one can drive or walk away. Not answering is an answer too (a sensible one for each question). Only
   real scenes, such as a lesson, a prayer or a talk that the player begins, may hold the player, and never the world.
2. All texts gone through: what is said in one short line, choices in a few words. The ids of choices and missions stay as they are, old saves must open.
3. Real police, **later, as a task of its own**: officers on foot and cars that see, follow, signal to stop and arrest, with a level of attention on the screen (phase 6A, steps 4 and 5). One gives up by stopping, or gets away.
   Until then being stopped is a short choice on the screen that freezes nothing. The user:

   > Adding police chase might take time because we have to make it realistic police should have their own vehicle designs and character model designs so maybe we can work on the police part later, since we are prioritising in the quickest implementation and win order

4. Health and stamina are the only two bars. Hunger, thirst and tiredness go away. The user, on 27 December, after being asked:

   > So food and drink should heal you build muscles or fat and sleep or rest should give a boost to your stamina (temporary). Also in some cases even after stamina is depleted it is still able to run and in some cases even if the stamina is full it doesn't run so we have to work on these whole things again

   - Food and drink heal, and slowly build muscle or fat depending on what one eats and how one moves.
   - Sleep and rest give stamina a boost for some hours.
   - Running is made anew with one rule in one place: an empty bar always stops the running until a part of it is back, a full one always lets you run. Find first which systems hold it back or let it through today (`player.gd`, `sport.gd` `wind`, `body.spend`, `needs.gd`).
   - Old saves are carried over. Fasting in Ramadan must still mean something.
5. The screen and the talks drawn anew: less on it, only what matters now, one clean style. Show the user a picture of the design before it is built everywhere.

   > Also on the hud type remove the top right instruction for phone journal and bag, we will just have one control mapping setting in the map and people can learn from them no need of that instruction. Same for the bottom right set of instructions. Also right now each thing that happens gets a subtitle like 'you fell badly but nothing broken, alhamdulillah.' These type of small instructions for each small things are not needed

   - Built, 27 December: gone are the key hints at the top right (phone, bag, journal) and the row of keys at the bottom right. The page Keys in the settings is enough ("there is a key mapping for controls that setting should be enough for instructions and we don't need them on our main screen, it has nothing to do  with our game map").
   - Built, 27 December: gone are 90 small comments (`hud.comment`; they can be switched on in the settings). About 150 other lines stay (`hud.show_toast`). Text only for what one needs: people speaking, goals, real warnings, prices and results one cannot see.


## Movement and recorded motion (session "Prepare recorded motion", branch `claude/recorded-motion-265847`)

> Mocap is not working at all, complex movements like diagonal walk by pressing both movement buttons together makes the walk very bad, Other animation is also not at all close to realistic animation.

> I think walking diagonal moment should change to running diagonal moment, because walking is ok, second thing I think that might take time as it involves mocap animation (not sure though) if that is the case maybe we can send it to later step, upto you

(The user, later on 27 December. Walking is fine as it is; **running diagonally** is what looks bad.)

So the nine clips now in the game do not count as done, although their tests pass. Seen in the code, not yet proved as the cause:

- `player.gd` has one forward gait and turns the whole body to the direction of the keys. There are no clips for diagonal, sideways, backward, starting, stopping or turning on
  the spot. Two keys pressed or let go a moment apart change the direction twice.
- Foot placement and leaning (`alive.feet_on`, `alive.lean_goal`) work on top of the clip while the body turns. Check whether they twist the legs.
- Normal walking speed is 2.15 m/s, a very fast walk, so the "brisk" clip is what one mostly sees. Run, jog, sit, stand up and pick up are switched off and still worked out by code.

Do, in this order:

1. Film the player as the user plays: all eight directions, keys pressed one after the other, quick changes, start, stop, turn, on the new bodies. Find the cause from the film before changing anything.
2. Walking in all directions: recorded starts, stops, turns and sideways steps, mixed by direction and speed; no foot may slide, snap or cross. Consider a calmer walking speed (ask the user).
3. Finish the knee fix (`fb88bbd`, untested; look at the prayer poses first), then run, jog, sit down, stand up, pick up.
4. Then the rest that looks stiff: jump and landing, climbing, fighting, swimming, getting in and out of vehicles, passers-by.
5. A test that measures foot sliding and joint snapping in every direction. The user judges a short film before it is called done.

Only the 90 approved CMU recordings are there. If they do not hold what is needed, say which are missing and ask before any download.

## Physics (session "Mizan physics and mechanics", branch `claude/physics-mechanics-542ede`)

> Ragdoll and other physics that I shared are not there and some of them which are implemented are far from realistic physics

1. Ragdoll first. It was put off until the new bodies were in, and they are. Bodies fall with weight from blows, cars, heights and explosions, blend from the clip into the fall and get up again from
   the way they lie. Children are still never hurt. Agree with the movement task on who owns `rig.gd` and `postures.gd`.
2. Then the rest that waited: stumbling and recovery, balance, foot placement on slopes and stairs, reactions of passers-by to pushes and hits.
3. Go through what is built and compare it with real figures and with film, one at a time: vehicles (weight transfer, suspension, sliding, crashes), breaking poles and glass, thrown and stacked
   things, floating and boats, wind. Known: 8.1 m to stop from 50 km/h on dry asphalt is shorter than a real car needs (about 10 to 12 m), and sand brakes better wet than dry. Ask the user which felt worst.
4. Added by the user on 27 December:

   > More things for breakables like one example is - running over grasses and plants

   Grass and low plants flatten under wheels and feet and rise again slowly; bushes, flower beds and crops break and leave bits; saplings snap, a grown tree stops a car. The plants are drawn many at a time
   (`flora.gd`, `nature.gd`), so the bending belongs in their shader. Then look for more that should break: benches, bins, stalls, crates, bus shelters, furniture.
5. Added by the user on 27 December:

   > Crash system between vehicles physics not there. Actually a lot of vehicle physics like rolling over turns crash, or parts breaking apart. Same with other assets - some things should have their parts broken (these can be built properly in their respoctive blender asset)

   Vehicles hit each other with their real mass, speed and point of impact: they are pushed, spun and dented on both sides, passing traffic included. A car taken too fast into a turn slides, and tall ones tip and
   roll over; one can come to rest on its side or roof. Bumpers, doors, bonnet, mirrors, wheels and glass come loose and lie on the road. Today a vehicle is a steered body (`drive_car.gd`), damage is kept by part
   (`wreck.gd`) and both cars take damage; check first whether rolling over needs a real rigid body once control is lost. Driving normally must stay easy. Needs the separate parts from "Breakable parts in Blender" below.
6. Added by the user on 27 December, on driving and flying:

   > In the physics section - vehicle friction (like slowing down if button accelerate button is not held). Front brake or brake marks on the road, smoke from the rear of vehicle when moving (usual ignition smoke whenever car engine is on), plane slow down option is not there at all, plane controls can be improved with more control options.

   - A vehicle slows down by itself when the accelerator is let go: engine braking by gear, rolling and air resistance. The code has a weak form of it (`drive_car.gd`, about 1 to 2 m/s each second), which the user does not feel.
   - Braking: nose dips, front wheels brake harder and lock without grip, dark tyre marks that follow the wheels, start and end softly, bend with the slide, fade with time; tyre smoke and sound. Other marks on grass, sand and mud.
   - Exhaust from the real pipe whenever an engine runs: thin when idling, a puff when starting and pulling away, thicker in the cold and from old or damaged engines; none from electric ones. Passing traffic near the player as well.
   - Planes: throttle that stays where it is set, slowing down in the air (throttle back, flaps, air brakes), wheel brakes and reverse on the ground, pitch, roll and rudder on their own keys, trim, landing gear, stall and
     its warning. Speed, height and throttle on the screen, keys shown in the help and changeable in the settings. An easy and a full way of flying.
7. Parked before and asked for by the user as well: ground that deforms, walls that break, spreading fire, live cloth and hair, ropes and chains. Say what each costs in speed, then let the user choose.

## Big structures in Blender (no session yet; a task of its own)

> Few assets are still not blender generated and we have to work on that, like the big cargo ship or other building structure (not aprtments or homes but other tall building like structures).

1. List first: go through the whole city and the open part of the island and write down everything still built from code. Known from the code: the cargo ship, the cranes and the docks (`outskirts.gd` `_ship`,
   `_crane`, `_docks`), the towers downtown and in the skyline (`outskirts.gd` `_tower`, `massing.gd`, `skyline.gd`), tower of the masjid (`halls.gd` `_tower`), railway stations (`railway.gd`), bridges
   (`streets.gd` `_bridge`), the airport's buildings, warehouses and the farm's buildings.
2. Order: ship, cranes and docks; towers; masjid; stations and airport; bridges; the rest. Pictures to the user after the first.
3. Same rules as the other Blender models: modular parts, detail in the shape and not only in the texture, simpler versions for the distance, collision, breaking and sound as before, `ASSET_MANIFEST.json`.
   The generic kits (tower, terminal) should also serve the island's districts, see `BIGGER_WORLD_PLAN.md`.

## Breakable parts in Blender (goes before points 4 and 5 of the physics)

From the same words of the user: "these can be built properly in their respective blender asset".

- Vehicles: bumpers, doors, bonnet, boot, mirrors, wheels, lamps and glass as separate named parts with hinges or pivots, an inside behind each door, and dented forms of the large panels.
- Doors that open and close, while the parts are being made:

  > also on my previous instruction of breakable parts of assets like vehicle parts and other while you are making try to make the door animation too, door open and close when entering

  Getting in and out: walk to the right door, hand on the handle, door swings open on its hinge, sit in, pull it shut; the same the other way round, with sound. Sliding doors for vans, buses and trains, a hatch or canopy
  for aircraft. Passers-by and passengers use them too. A door opened against a wall or a car stops there; one that is dented jams or hangs, a torn off one is simply missing. The hand and body movement belongs with the
  movement task. Look at the doors of houses and shops at the same time, so that all doors behave alike.
- Other things: benches, bins, stalls, crates, shelters, signs and fences in pieces that break where the real thing would; bushes and saplings with a stump and loose branches.
- One naming rule for all, so that the physics finds the parts by itself. Joined into one mesh until something breaks, so that the speed stays.

## Smoke and fire made in Blender

> Smoke assets and fire assets can and should also be built in blender.

Smoke and fire worked out in Blender's own simulation and drawn into picture sheets with depth, or as moving shapes: exhaust, tyre smoke, engine smoke in its stages, car fire, cooking and camp fires, chimneys, dust,
explosion. One set used by every system (`wreck.gd`, vehicles, kitchens, camps). They light what is near, move with the wind, cost little and are never flat squares when seen from the side.
Check the simulation's time and size on a small one first.

## Animals

> Animal models also needs to be created using blender, try looking for online realistic assets too if there are to speed up stuff. Add these in the instructions too

1. List what the game has (cats, birds and others are built from code) and what each place needs: cats, stray and herding dogs, sheep, goats, cows, donkeys, horses, camels in the desert, chickens, doves, gulls, storks, fish.
2. Look for free realistic models with bones and movements whose licence allows use in a sold game. Show the user the list with pictures and licences and **ask before any download**. No money is spent.
   Credits pages: CC0 first; CC-BY is allowed since 28 December 2026 with a row in `data/credits.json`.
3. What is not found is made in Blender: body with fur or feathers, bones, walk, run, eat, rest, look, flee. Several colours and sizes of each, simpler forms for the distance.
4. Horse riding, asked for earlier, builds on the horse. Animals are treated kindly in the game; no scenes of cruelty.

## Also waiting

- **Streets** (`claude/street-models-bf12e3`): the curved pieces were taken over by the bigger world; compare before going on.

  > road textures are good but cracks can be made much more realistic, the crack part is not that good

  Keep the road textures. Cracks: thin branching lines of uneven width, crocodile skin where wheels run, long seams beside old repairs, broken edges at kerbs and drains, sealed cracks with dark tar; sunk in
  with real depth and dirt, not drawn on top; nowhere the same twice, fewer on new roads. Compare with photographs from the height of a walker and of a driver, dry and wet, in the city and on the island.
- **Plants** (`claude/plants-e94426`, `d8b0af1`): lighter grass, crops seen from far, trees by kind of place. To do: picture of the fields, bots `walk`, `breaks`, `popping`, `twice`, 0.4 ms in the big parks.
- **City sound**: finished; the user has not judged it yet.

## Collisions: everything against everything (user, 27 December 2026)

Rule (user, 27 December 2026): "If the objects are not interactable it is fine for them to vanish." And: "Only what we can interact with or bigger objects or parts that are broken and have their own collision polygon they need to stay." So small bits (under 35 cm) may be cleared away, out of sight first; everything else stays where it landed.

Rule: check the solid shape of each asset, one by one. What is still made by game code is modelled in Blender first, then its solid shape comes from the model.
- [x] vehicles as hulls, three-wheeler window and mirrors
- [x] umbrellas and walking sticks of people fall when they are hit and can be picked up (bot `belongings`)
- [ ] wardrobe and fridge at home: model in Blender, doors on hinges, solid when open; room doors solid while they move
- [x] built, to be judged by the user: what falls stays (`footing.gd`, bot `resting`), cloth and plants no longer jump with the wind. Left: torn cloth, clothes of people. The order was (user, 27 December 2026): loose things. Some sink through the floor and are gone. What fell properly has to stay there to be picked up;
  vanishing before the fall is all right only where memory needs it: few things, and hardly to be seen. And the cloth of the stalls glitches too much: calm it, and look at every other cloth in the game as well
- [ ] beside it: fog, light motion blur, grain and bloom ("add bloom effects too"), each with a switch of its own in the settings (user, 27 December 2026)
- Offered, waits for a yes: shadows that are sharp at the foot and softer further away, with a switch, a speed test and a flicker test. Now the edges are blurred evenly (`shadow_blur` 1.8); `light_angular_distance` above 0 made edges breathe while walking
- [ ] broken pieces of vehicles and of everything else: the shape of the piece, not a box
- [ ] list of all assets still made by game code; model them, then their shapes; the 125 small mismatches; stall cloth roof

"Collision check should be done for everything in each case along with edge cases." Each pair is a bot check, so that it stays right.

Made clearer the same day: the solid shape of every asset follows its Blender model exactly, and player, people, vehicles and things meet each other with these
shapes, so that passing through is not possible. First the shapes (tests/collisions.gd: about 125 small mismatches, the cloth roof of the stalls, vehicles as hulls), then each pair:

| Who or what moves | Against | Edge cases |
| --- | --- | --- |
| Every vehicle type (own, traffic, parked) | wall, every other type, people, fences, breakables, loose things | top speed, sideways, in reverse, two or three hits in one moment, on its side, falling |
| People: walking, running away, thrown out, thrown by a blow, lying, getting up, dead | wall, fence, vehicle standing and moving, each other | thrown at top speed, thrown between two things, more falling at once than there are loose bodies |
| Player: walking, running, jumping, climbing, on the bonnet and roof, on a bicycle | all of the above | the vehicle drives off under them, it turns over, somebody opens a door on them |
| Loose things and broken pieces | floor, wall, vehicle, people | thrown hard, thin things, many at once |
