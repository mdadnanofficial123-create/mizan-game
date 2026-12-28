# The bigger world: plan

**Status, 28 December 2026:** paused. Steps 1 to 3 built, step 4 approved and begun, not finished. It waits until the foundations are settled.

Status, 27 December 2026: **the island map is approved by the user** ("Yes, approve this island map for the bigger world"): layout, size,
districts, desert and names stand. Steps 1 to 3 of part 8 are built; step 4 (rooms, shops and people in Crescent Heights) is next and needs approval. The layout of Mecca (part 10) is approved by the user as well
("Approve the Mecca map"); nothing of it is built before a person of knowledge has reviewed it. No model has been made in Blender for this yet.

![Map](docs/bigger_world_map.png)

Closer in, with shop signs and street names: `docs/bigger_world_map_near.png`.

## 1. The idea

An island, *Jazirat al-Mizan*. The present city stays exactly where it is, at the heart of it, and the world grows
around it. The sea on all sides is the natural edge: no invisible wall in the middle of a street.

| | Today | Bigger world |
|---|---|---|
| Land | 0.24 km² | 16 km², about 68 times as much |
| Roads | square grid | 138 km: motorway 8, highway 12, avenue 23, street 62, alley 19, track 14 |
| Buildings | present city | 4,816 more, each with a place, size, turn, colour and use |
| Tallest | | 182 m from the generator; Scale Tower is planned at 260 m |

The figures come from `tools/world/make_world.py` and change if the layout does. The size is a choice: large enough that districts
feel far apart (about 3 minutes by motorway from coast to coast, 50 minutes on foot), small enough to fill. An empty map would be worse than a
smaller one.

**Desert.** The user first asked for none, later wished for one, and approved it with this map.

## 2. Districts

| Place | Character | What fills it |
|---|---|---|
| Noor Quarter, South Bank | The present city, kept | Everything of today: home, masjid, shop, school, bazaar, docks, farms |
| Glass Bay | Glass towers, plazas | Offices, banks, sky bridges, light bands, Scale Tower |
| Lantern Mile | Neon, loud at night, tired in the morning | Food streets, arcades, theatres, late shops, the big wheel |
| Station Quarter | Hotels, courts, ministries | Central Station |
| Crescent Heights | Curved streets, flats over shops | Schools, a masjid every few blocks, Shifa Hospital |
| Rose Hill | Villas and gardens on bends and dead ends | Corner shops, families |
| Old Medina | Walled town of alleys too narrow for cars | Courtyards, workshops, tanners, citadel, seven gates |
| Palm Estate | Dense flats of working families | Football yards, workshops, market |
| Garden Bay | Between towers and beach | University, stadium, clinics, embassies |
| White Sands | Seafront | Hotels, promenade, beach |
| Sailmakers' Quay | Old warehouses on the water | Workshops, cafes |
| The Foundry | Mills and sheds | Power station, scrap yards, night shifts |
| Deepwater Port | Cranes and containers | Customs, fish market; the prison of phase 6A on the headland |
| Suq al-Khamis | Market town of the Green Valley | Animal market, grain, farms around it |
| Qasr Rimal | Mud-brick town at an oasis | Fort, wells, caravanserai, star camp |
| Ain Zaytun, Marsa, Sidi Bahr | Mountain, fishing and north coast villages | Olive press, boats, small harbours |

Nature: Sanobar Forest with Jabal Nur (330 m), a lake, dam and waterfall; Green Valley with fields; Olive Hills; Great Park and River
Gardens; Heron Marsh; Rimal Desert with a salt flat; beaches; four small islands, two of them reached by boat.

Daily needs are spread by distance, not put on one shopping street. The aim is a masjid within about 260 m, a grocer within 150 m, a
clinic within 520 m. The generator gave 64 masjids, 165 grocers, 125 cafes, 21 clinics, 19 schools and 10 police posts.
Most buildings are only fronts at first. Doors open district by district, as rooms are made for them.

## 3. Roads, railway, air and water

- **Motorway:** a ring without level crossings, six lanes, joined only at interchanges. **Highways** lead out to the coast, mountain and
  desert. **Avenues** shape the districts. **Streets** bend. **Alleys** are for walking. **Tracks** cross the land.
- Curves are smooth lines through a few points; junctions take any number of roads at any angle.
- **Railway:** the present ring stays and becomes the City Line, raised on a viaduct so that new avenues can pass below it. A Coast Line and a
  Valley Line join it, with 11 new stations. There are 21 places where a line and a road cross; each needs a bridge or a gate.
- **Air:** the present airfield stays as the Old Airfield. Mizan International lies in the south with a long runway.
- **Water:** the present river goes on west to the lake and east to the gulf. Two boat lines.

## 4. What stands in the way today

Found by reading the code.

**A square grid is assumed in**

| File | What |
|---|---|
| `world/roads.gd` | Nodes are column and row, four directions, straight links, one road width; `lane()`, `route()`, `nearest_lane()`, `bridge()` |
| `world/streets.gd` | Kerbs, dashes, crossings and corners along x or z only; the bridge at a fixed z |
| `world/traffic.gd` | Cars, bus route and ring as lists of columns and rows. Turning inside a junction is already a curve |
| `world/pavements.gd` | Four corners at each junction, neighbours must share x or z |
| `systems/guide.gd`, `drive_car.gd`, `law.gd`, `director.gd`, `rides.gd`, `halls.gd` | Straight links, or a heading rounded to four directions |
| `world/city_world.gd` | Ground, walls and buildings along the axes; rooms, water and map shapes as upright rectangles; one flat floor; invisible walls |
| minimap, city map, `ground.gd`, `nature.gd` | Draw or sample those rectangles |
| `world/railway.gd` | One ring from a formula. All else asks `Railway.at(d)`, which is good: only that function has to learn new lines |
| `world/airport.gd`, `flights.gd` | One runway, a 640 m circle, limits of the map |

Some 35 files also hold places typed by hand (most in `districts.gd` and `outskirts.gd`). They stay right, because the city does not move.

**The whole map is kept in memory**

- `city_world.build()` builds all of it at the start: about 20 s of loading for 0.24 km².
- Every map shape, breakable thing, tree, seat, window, lamp, junction and shopkeeper is in one list for the whole city.
- `ground.gd` keeps one dot for each metre and `nature.gd` one for each half metre. For the island that would be 27 and 110 million.
- `skyline.gd` draws a ring of false towers 236 to 305 m out, exactly where real districts will stand.
- The insides of shared buildings stand at x = −430, inside the future Old Medina. They must move; `blocks.gd` expects them there.

## 5. How it will work

**Data.** `data/world/layout.json` is drawn by hand: coast, districts, main roads, railways, landmarks. `tools/world/make_world.py`
makes `streets.json` (892 junctions, 1,419 roads) and `plots.json` (4,816 buildings) from it, always the same for the same layout.
The game, map, minimap and guide all read these files, so that what is drawn is what is built.

**Parts.** The island is cut into tiles of 128 m.

| Ring | What stands there |
|---|---|
| Near, up to about 190 m | Everything: full buildings, streets, lamps, trees, things that collide and break |
| Far, the whole island | One light mesh for each tile with painted windows, always in memory, so the towers are seen from the mountain |

A tile is let go beyond 270 m; the gap keeps tiles from coming and going at a border. Tiles are built on a second thread and handed over in
small pieces. People and traffic exist only round the player, as cars do today. What must be remembered about a far tile (a broken lamp, a
parked car, an open door) is kept as a few numbers, not as a scene.

**Old saves and ids.** These rules keep them working:

1. The present city keeps its coordinates. The place of the player, cars, homes and the map mark in a save stay right.
2. Ids of places, choices and missions never change. New places get ids with the district in front, such as `rose_grocer_3`.
3. Old junctions keep their column and row as a second name in the data.
4. New fields in a save have defaults. The save version goes up, and an old save opens with the new districts not yet discovered.
5. A bot opens saves of each earlier version at every step.

**Hills.** Cities are flat at height 0 as now. Outside them the height is a sum of smooth peaks, the same in Python and in the game.
Roads there follow the ground, with cuttings where it is too steep.

## 6. The proof, and what it measured

`godot_project/scenes/proofs/bigger_world.tscn`; open it in Godot and press F6. W A S D and the mouse move, Shift is fast, E and Q go up and
down. Code in `scripts/bigger/`. It reads the real plan, builds curved streets, junctions, kerbs and pavements, places houses of the present
kit turned to their street, and loads and lets go of tiles on the way.

![Proof](docs/bigger_world_proof.jpg)

Measured on this laptop (16 GB, RTX 5050, 1280 x 720, other programs running at the same time, so figures vary between runs):

| | Result |
|---|---|
| Reading the plan, road curves, light far city of 4,816 buildings | about 0.5 to 0.7 s together |
| The first 14 tiles round the player | 4.0 to 4.8 s |
| Building one tile with the present kit, second thread | 0.36 to 0.46 s in the middle, 0.97 s at worst, about 30 ms for a house |
| Standing still | about 300 frames a second |
| Driving 22 s at 30 m/s (108 km/h) | 174 frames a second; 5 of 3,825 frames over 33 ms, the worst 148 ms |
| Driving 22 s at 15 m/s | 103 frames a second; no frame over 33 ms |
| Nearest tile that was not ready yet | 153 m away at 30 m/s, 170 m at 15 m/s |
| Memory counted by Godot | 107 MB empty, about 290 MB with 14 to 18 tiles, 437 MB at the highest |
| Memory of the graphics card | about 1.25 GB, which is much and has to come down |

What this shows:

- Loading while moving works with the present kit, also for houses turned to any angle.
- **Speed of building decides.** An earlier version built each tile in 0.75 s, and in a drive of 1.7 km at 30 m/s it once came too late: the
  camera stood in a tile that was not there. A mistake in the joining of pieces was the cause and is mended. The long drive was not
  repeated after that, only the 22 seconds above.
- **Tiles saved as files are no gain in the simple form:** 0.65 to 0.78 s to load and 60 MB each, because every file holds its own copy of the shared
  textures. So tiles are built, not saved, until a form without those copies is measured.
  A test of that form is in `proof.gd` but has not been run: the computer was busy with other work.
- Rare long frames remain. They probably come from new materials being prepared for the first time; this was not looked into.

In the far city only buildings are drawn, no roads or trees yet. Not in the proof: people, traffic, physics of vehicles, breaking, sounds, insides, hills, water, saves. Their cost comes on top. Not tested on a
weaker computer. Where two junctions lie very close, kerbs and crossings still overlap.

## 7. Budget

For an ordinary computer with 8 GB of memory, of which about 3.4 GB are free. Targets, not results:

| | Target |
|---|---|
| Memory of the whole game | under 2.5 GB, and it must not grow while one drives |
| Frame | 16 ms on average, 33 ms at worst while tiles load |
| Work on the main thread for loading | 2 ms in each frame |
| A tile ready | before the player is within 60 m of it, at 30 m/s |
| Start of the game | not longer than today |

## 8. Building steps

Each one leaves a game that can be played and pushed. All bots run after each.

| Step | What | Playable result |
|---|---|---|
| 1 | Roads as a graph of curves behind the present functions of `roads.gd`; traffic, guide, pavements, police and rides use it. City unchanged | The same city; the bots prove that nothing changed |
| 2 | Tiles: loading, letting go, far city. Shared insides moved. False skyline removed where real tiles stand | One can walk out of the city into Crescent Heights |
| 3 | The new map and minimap drawn from the data, with signs, legend and route | The map of this plan inside the game |
| 4 | Crescent Heights, Station Quarter and Rose Hill filled: people, traffic, shops that open | First ring of new neighbourhoods |
| 5 | Motorway, Glass Bay, Lantern Mile | Skyscrapers, neon, fast driving |
| 6 | Old Medina, Palm Estate, Sailmakers' Quay | Alleys, courtyards, workshops |
| 7 | Hills, forest, valley, lake; Suq al-Khamis and Ain Zaytun | First countryside |
| 8 | Coast, sea, Port, Foundry, White Sands, Garden Bay | The whole east |
| 9 | Desert, Qasr Rimal, Marsa, Sidi Bahr, small islands, boats | The whole island |
| 10 | Coast and Valley Lines, Mizan International | Trains and planes across the island |

Missions and story move into a district when it is built, not before. Steps 1 to 3 are the ground for everything else and
show little that is new; from step 4 on each step shows a new place.

### Everything new must meet on the island

Asked for by the user on 27 December 2026: work done side by side has to come together in one game, not only merge without a clash.
The island is built from the same pieces as the city, through the same functions, never from copies.

| Piece | On the island today (checked in the code, 27 December) | Needed in step 2 |
|---|---|---|
| Lamps, trees | come from the functions of the city; the new Blender lamps and trees are connected (27 December) | keep it so |
| Kerbs, gutters, road surface, paint, crossings, paving | from `world/street_line.gd` and `street_kit.gd` (step 2) | done |
| Traffic lights, street names, signs, bollards, drains, utility poles, bus stops | placed along every road by its kind (step 2) | done; poles only at highways and tracks |
| Breaking, tyre grip and sound by ground | the same lists as in the city (step 2) | done; puddles come from the shared shader of the ground |

Before each merge: pictures of the same kind of street in the city and on the island side by side, and a bot that counts these pieces on island streets
and fails when one kind is missing.

### Step 1: built and tested, 27 December 2026

`scripts/world/road_graph.gd` holds roads as lines that may bend and meet at any angle; `roads.gd` answers from it with the same functions
as before. Traffic, the guide, police (parking), the director, halls and the lights for the player's car use it.

- **City unchanged.** Old and new code were recorded and compared: every road and lane, 60 s of 32 cars, the poles of all lights, walkers' routes and
  300 routes of the guide, for the neighbourhood and for the whole city. No difference above 2 mm.
- **Roads of the island.** `tests/roads.gd` reads all 1,419 roads from `streets.json` (about 0.1 s) and lets traffic and the guide loose in Crescent
  Heights and around Glass Bay: cars stay on their lanes, turns stay on the tarmac, nothing jumps or stands in anything else. The guide finds the way to six districts in about 25 ms.
- **Bots.** `city`, `drive`, `travel`, `motor`, `guide`, `paths`, `rides` and `save` pass, and all scripts load. The other bots have not run on this change.
- **Not tested.** No bot checks the fine for the player who runs a red light, though that code changed a little. The proof scene of part 6 shares its curves with the new net now and was not driven again.
- The island is used by the test only. **Nothing in the game shows or uses the island yet.**

Different from the plan, and still open:

- Pavements and the building of streets (`pavements.gd`, `streets.gd`) still know only straight roads of the grid. They come with step 2, together with the ground they need.
- 39 pairs of junctions are joined by two different roads. The second one gets a node in its middle, because a road is known by its two ends.
- A few streets leave a junction almost side by side. No junction reaches farther than 24 m into a road, and traffic takes no hairpins. Such corners need a look when their tile is built.
- Cars that are far away move to a random road of the whole net. On the island few of these lie near the player, so only 8 to 14 cars were within 110 m, against 22 in the city.
  Step 2 must choose among near roads.
- Setting up all traffic lights of the island at once takes about 0.3 s. In step 2 they belong to the tiles.

### Step 2: built and tested, 27 December 2026: the way into Crescent Heights

- Rose Avenue and College Avenue lead out of the city over two new level crossings, which stop traffic for trains. `Roads.OPEN` is the part one can enter; walls nobody sees close it.
- `bigger/island.gd` joins the tiles to the game: what breaks, parked cars, traffic lights and lamps belong to the city while their tile stands, and are taken out when it goes.
- The streets are made of the pieces of the city (`world/street_line.gd`, begun by the street-models session): kerbs, drains, paint, crossings, covers, wear, lamps, signs, tree pits.
  Overhead lines stand only along highways and tracks, so there are none in Crescent Heights.
- Bus line 7: two buses, four stops. Steps sound by ground, and grip of tyres too.
- Island streets lie at the height of the city. The false towers in the north are gone. `Kit.lock` guards shared lists, because tiles are built on a second thread.
- Mended on the way: vehicles that came to a road shorter than themselves did not look before the next junction and could stand in one another; lanes widen together with an avenue that leaves the city.

Tests: `tests/roads.gd`, `tests/street_line.gd` and the bot `island` (counts 11 kinds of pieces), all without a failure; the bots city, drive, travel, rides, guide, motor, street, paths, people, breaks, save, walk, visit too.

Speed (1920 x 1080, alone on the laptop, `tests/island_speed.gd`):

| Where | Mean | 99 of 100 frames under | Longest |
|---|---|---|---|
| Home | 13.3 ms | 16.2 ms | 17.3 ms |
| Driving in at 14 m/s | 10.9 ms | 27.3 ms | 47.1 ms |
| Standing in Crescent Heights | 9.7 ms | 12.9 ms | 13.1 ms |
| Big map open | 12.7 ms | 16.7 ms | 17.5 ms |

Graphics memory rises from 4.1 to 4.8 GB on the way in.

Not there yet: people on the pavements of Crescent Heights (step 4), rooms behind its shop doors (step 4). Stutter near the northern edge of the city was found in the last test and removed
(27 December): old pieces are deleted on the second thread, few pieces come into the world in each frame, the graphics card gets its work in portions, one tile is built during loading, and the limits for solid
bodies and graphics resources are higher. The table above was measured before that.
Not measured: how the speed at home compares with the version before. The rooms at x = -430 must move before Old Medina opens; they are not in the way of Crescent Heights.

### Step 3: built and tested, 27 December 2026: the new maps

Asked for by the user on 27 December 2026: "update the map and minimap with the new world design".

- `scripts/ui/map_art.gd` makes one drawing for both maps: painted land from `tools/world/draw_map.py` (run it with `game`), and roads, railways, houses and the old city as meshes from `data/world`.
- The big map (M): wheel, drag, click for your mark, right click takes it away; districts, landmarks, street names closer in, signs of shops and services, legend, ruler. The mouse over a sign shows its name.
- What cannot be entered yet lies under a pale veil and says "not open yet"; a click there sets no mark. Planned roads inside today's city are faded.
- The small map turns with the player and shows 34 m on foot, and 44 to about 120 m by the speed of the car. At speed it keeps only masjids, clinics, pharmacies, police, fuel, stations and markets.
- The way of the guide follows the bends of the roads on both maps.
- The shops shown in Crescent Heights are the ones of the plan. One cannot go in yet, and the map says so.

Tests: `tests/map.gd`, 9 checks, no failure. The story of the neighbourhood (without the open city) keeps its small, still map in the new colours (`STORY=1`).

### The closed edge: built and tested, 27 December 2026

The user's car suddenly smoked and swerved in the new region. Cause found by driving there: at the edge of `Roads.OPEN` stood an unseen wall while the road went on for the eye, and hitting it counted as a full crash (engine and steering damaged).
Now `scripts/bigger/edge.gd` closes every road there with rails, no-entry signs and cones, vehicles roll to a stop before them and can go back, and the unseen wall never damages anything. When a district opens and `Roads.OPEN` grows, the
closures move along by themselves. Also looked for and not found: unseen things on the lanes (4,944 places) and tiles that stand there without being drawn.
Step 4 is paused by the user since then, see `TASK_QUEUE.md`.

### Detailed and fast at the same time (the user, 27 December 2026)

> Bigger world and map is our main priority with blender made detailed assets, but try to make sure we are using optimisation strategies and also they should not make the world look less realistic in any way so subtle optimisations needs to be added parallely in the world making

A fixed rule for every district, built in while it is made and not added afterwards:

- Models come from Blender in full detail for close up, with simpler forms for the distance. The change between them is soft and must not be seen while walking or driving.
- What is alike is drawn together (one mesh for many lamps, trees, windows). Shared materials and textures; textures no larger than can be seen.
- What stands behind houses or far away is not drawn. Small things and their shadows end earlier than large ones. Far people and cars think and move less often.
- Loading never stops a frame: built on the second thread, handed over in small portions, deleted there as well.
- Limits: at least 90 fps on average at 1920 x 1080 on the user's computer, no more than the city's 4 or so stutters in the 20 second trip, no more than about 5 GB of graphics memory.
- Proof for each district before it is merged: pictures before and after from the same places, close, middle and far, by day, night and rain, plus the speed test. If a difference can be seen, the optimisation is changed, not the look.

## 9. Risks

- **Sameness.** Nearly 5,000 buildings from one kit can look alike. Each district needs a few forms of its own and hand-made landmarks.
- **Emptiness.** Land without anything to do is worse than none. A district opens only with shops, people and some errands in it.
- **Bots.** Many tests know places by coordinates and expect everything to be loaded. They need a way to ask for a tile.
- **Not tested.** No bot checks the fine for the player who runs a red light, though that code changed a little. The proof scene of part 6 shares its curves with the new net now and was not driven again.
- **Other work.** Physics, people, vehicles and sound are changed in other sessions at the same time. Step 1 touches files they use, so it needs a moment
  when they are merged.

## 10. Mecca, a small map of its own

![Mecca](docs/mecca_map.png)

**Not reviewed. Everything religious in this section, in the data and on the map needs review by a person of knowledge before it is built.**
The user asked for the layout now; the pilgrimage itself is phase 11 and is not started.

It is a separate world of 2.7 x 1.8 km with its own origin, loaded instead of the island and never together with it. The data is in
`data/world/mecca/` in the same three files and the same format as the island. `python tools/world/make_world.py mecca` makes the
streets, 599 buildings and 493 tents; `python tools/world/draw_mecca.py` draws the map.

| Place | On the map |
|---|---|
| Masjid al-Haram | The Kaaba in its true size, door, Black Stone corner, Hijr, Maqam Ibrahim, place of tawaf, Safa and Marwa |
| Around it | Ajyad, Misfalah, Shubaikah, Jarwal, Hujun, Aziziyah: lodgings, food, barbers, clinics, shops for ihram cloth |
| Mina | Tents, the three jamarat in their order, Masjid al-Khayf |
| Muzdalifah | Open ground, the mosque al-Mash'ar al-Haram |
| Arafat | Tents, Jabal al-Rahmah, Masjid Namirah on the border |
| Further | Tan'im, Jabal al-Nour, Jabal Thawr; two valleys between the sites; a walkway, two roads and a railway |

**Scale, told openly to the player.** Between the sites 1 : 10 with the real directions; inside the Haram about 1 : 2; the Kaaba 1 : 1.

**How sure the places are.** Positions of the jamarat, Mina, Namirah, Jabal al-Rahmah, Jabal al-Nour and Jabal Thawr come from published
coordinates. Not confirmed: Tan'im (from memory); the mosque of Muzdalifah (published points differ by up to 3 km; the one used fits the
distances in the guide of the Hajj ministry); the spaces between the jamarat (sources give 116 to 247 m); the length from Safa to Marwa (394 or
450 m); outlines of Mina, Muzdalifah and Arafat, which are only sketched. The real borders matter for the rites and must be
taken from an official map. Each landmark in the data says where its place comes from.

**Limits kept:** no rite is invented, no prophet or angel is shown, the Kaaba is closed and never entered, no game marks or points lie in the
Haram, sacrifice is only mentioned.

**For the person of knowledge:**

1. Is it right to let a player walk in the Haram and do tawaf in a game at all, and in what form?
2. Are the order of places and the short notes in `journey` right? They describe only the kind of Hajj with Umrah first.
3. Is it clear enough that doing this in a game is not worship and does not count as Hajj?
4. Shortened distances, a smaller mosque and fewer people: is that acceptable?
5. What must be marked at the borders of Arafat, Muzdalifah and Mina?

**For the code:** the whole game takes north as the qibla. In Mecca it is the direction of the Kaaba from where one stands, so
prayer, rows and the compass need one function that answers this for each world.

## 11. Models to make in Blender

The user's decision of 27 December 2026: Blender is used for everything, from buildings to people, animals, roads, alleys, pavements, poles and
signs. **Only the list for now. Nothing is modelled before the layout is approved.**

Rules for all of them:

- One thing, one file, which can be replaced alone: `assets/ready/world/<group>/<name>.glb`, made by a script in `tools/blender/` as today, with its
  `.blend` beside the script. Each gets a line in `ASSET_MANIFEST.json`.
- 1 unit is 1 metre, the front looks to +Z, the origin is on the ground in the middle.
- Three forms where it is seen from afar: near, middle and far. Shared materials, so that tiles stay small in memory.
- Buildings are sets of pieces (ground floor, upper floor, corner, roof, door, shop front), not whole houses. A set gives many different houses.
- Curves: a road cannot be one fixed model, since each bend is different. Blender gives the **cross-section and a short piece** of road, kerb and
  pavement, and the game lays it along the curve, as it does now with plain shapes. Junction corners come from the same profile.

### Shared by all places

| Group | Files |
|---|---|
| `roads` | motorway, highway, avenue, street, alley with stone, alley of earth, track, bridge deck, tunnel mouth, interchange ramp |
| `edges` | kerb, dropped kerb, kerb corner, pavement slab, pavement of brick, gutter, drain, manhole, tree pit, crash barrier, retaining wall, quay wall |
| `poles` | street lamp, avenue lamp, motorway lamp, old wall lantern, traffic light, light for people, power pole, wires, pylon, bollard, camera |
| `signs` | stop, give way, speed, no entry, crossing, street name, motorway board, district board, station, bus stop, shop sign box, hanging sign, neon letters, map stand |
| `street_things` | bench, bin, bus shelter, letter box, hydrant, drinking fountain, planter, bicycle stand, kiosk, food cart, market stall, scaffold, skip |
| `trees` | pine, cypress, oak, olive, date palm, street tree, fruit tree, bush, hedge, reeds, dry shrub, cactus, grass |
| `rocks` | boulder, cliff piece, scree, shore rock, arch |
| `animals` | cat, dog, sheep, goat, cow, horse, donkey, camel, hen, pigeon, gull, stork, sparrow, fish; each with its bones and movements |
| `boats` | rowing boat, fishing boat, ferry, yacht, tug, container ship |
| `rail` | track, viaduct span, platform, station roof, barrier, tram stop |

People and the present vehicles are made in other sessions and are not listed here.

### Building sets by district

| Order | District | Set to model | Landmarks |
|---|---|---|---|
| 1 | Crescent Heights, Station Quarter, Garden Bay | `city`: flats over shops, bay windows, balconies, mansard and flat roofs, courtyards, school, clinic, hotel front | Central Station, Shifa Hospital, university, stadium |
| 2 | Rose Hill | `villa`: six house forms, porch, garage, garden wall, gate, shed, pool, swing | |
| 3 | Glass Bay | `tower`: three glass skins, lobby, plaza, crown with light band, sky bridge, roof plant, parking deck | Scale Tower, marina |
| 4 | Lantern Mile | `neon`: narrow fronts, neon signs, screens, awnings, arcade, theatre front, food counter, outer stairs | Lantern Wheel, Jami al-Bahr |
| 5 | Old Medina | `old`: thick plaster walls, arches, carved doors, covered alley, courtyard with fountain, wooden screens, roof terrace, town wall and gate | Citadel, Gate of Mercy, tanneries |
| 6 | Palm Estate | `estate`: long and high blocks, open stairs, washing lines, football cage, workshop row | |
| 7 | Sailmakers' Quay | `warehouse`: brick halls, hoists, iron windows, wooden jetty | Mizan Bridge |
| 8 | Suq al-Khamis, farms | `market_town`: low stone and plaster houses, arcades; barn, silo, animal pen, well, field wall | Animal market, windmills |
| 9 | Ain Zaytun, Sanobar Forest | `mountain`: rough stone houses, slate roofs; log cabin, wooden bridge, hide, camp | Olive press, observatory, dam, waterfall |
| 10 | Deepwater Port | `dock`: containers, sheds, tanks, gantry crane, bollards, customs house | Berth cranes, harbour prison |
| 11 | The Foundry | `works`: saw-tooth roofs, chimneys, pipes, conveyors, scrap heaps | Power station |
| 12 | White Sands | `seafront`: white hotels, promenade rail, beach huts, umbrellas, pier | Cape Lighthouse |
| 13 | Marsa, Sidi Bahr | `fishing`: white walls, blue doors, net racks, smokehouse, slipway | Old Light, the wreck |
| 14 | Qasr Rimal, Rimal Desert | `mud_brick`: earth walls, wooden beams, wind towers, tents of cloth, well | Caravanserai, fort, red arches |
| 15 | Mizan International | `airport`: terminal, jet bridge, tower, hangar, cargo shed, runway lights | |
| last | Mecca, only after the review and in phase 11 | `makkah`: lodging fronts, white tents, walkway shades, border signs; mosque arcades, minarets, the jamarat | Kaaba, Safa and Marwa, the mosques |

**Order.** First the shared `roads`, `edges`, `poles` and `signs`, because each district needs them; then the sets as numbered, which follows
the building steps in part 8; `animals` with Suq al-Khamis, except cat and birds, which come with the first district. The present kit stands in for
every set until its Blender set is finished, so no step waits for models.

## 12. Open questions for the user

1. Who can be the person of knowledge who reviews the map of Mecca?
