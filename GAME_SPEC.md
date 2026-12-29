# Mizan: game spec

**Who owns which state, and what is known to be broken:** `docs/INVARIANT_CONTRACTS.md`. This file says what exists, not that it feels right; faults from playing stand in `BUG_LOG.md`.

What the game is and how it is built. For progress and the next step, see PROJECT_ONE_PAGER.txt.

## Premise

A 3D Muslim life simulation for adults, in a fictional modern city in a Muslim-majority country. The player lives
one whole life, from the adhan at birth to janazah and the Book of Deeds, balancing good deeds against sins.

This file describes what exists now. The full design is in `GAME_DESIGN.md`, and the order of building is in
`PHASES_3_TO_13_PLAN.md`.

## Life stages

| Stage | Ages | Built in | Themes |
|---|---|---|---|
| Childhood | 7-10 | Working now. Becomes a short prologue in phase 10 | Honesty, helping elders, sharing, learning prayer |
| Youth | 14-17 | Phase 10 | Accountability, school, friends, phone, Ramadan |
| Adulthood | 18-44 | Phase 11 | Work, halal income, marriage, parents, zakat, Hajj |
| Old age | 45 and over | Phase 12 | Mentoring, forgiveness, debts, a will, departure |

`CHAPTERS.json` still lists the older ages 22-28 for adulthood. This changes in phase 11.

A stage has main missions, side missions, daily habits and surprise moral choices.

## Rules of the game

- **Deen** runs from -100 to +100 and starts at 0. **Barakah** runs from 0 to 100 and starts at 50. **Coins** are money.
- In childhood, deeds are scaled down by `deen_scale` and slips are marked not accountable.
- Tawbah through Mother restores 60% of what was lost. This is redesigned in phase 8.
- Harm to a person is a ledger entry with `harmed`. Only that person can forgive it (60% returns). `GameState.trust(id)` runs from -100 to 100.
- Adults can be bruised, bleed and die. Children can never be hurt: they always get clear. Family and story characters do not die. The player
  never dies in the street but faints and wakes in hospital. A death leads to police and court, and stays in the ledger.
- Defending yourself or someone weaker costs nothing while it is needed. Hitting someone who is down always costs.
- Kind acts count once a day for each person, and at most eight a day. A child can never be hit, and a child can only push.
- **Open city:** two bars, health and stamina. Food and drink heal (0.4 of food, 0.25 of water) and feed muscle or fat; sleep, a seat and coffee give up to 8 hours of stronger breath (`rested`). Nothing runs down by itself. Running takes breath, at zero the player walks until a fifth is back. A heavy bag slows, and never stops running. Stress is still counted, but takes nothing away.
  the player falls asleep for an hour and a half. The pace can be halved or turned off.
- A missed prayer costs Deen and is owed (`city.qada`) until it is made up on a prayer mat with wudu.
- Money is recorded as clean, doubtful or wrong. Skills need 8 points for level 1, then 32, 72 and so on.
- Every deed in the open city has an axis: `allah`, `people`, `barakah`, `intention` or `self`. Phase 8 will weigh them.
- The player picks a fiqh ruleset (Strict, Moderate or Custom) for matters scholars differ on.
- Hardship is never shown as proof of sin, or wealth as proof of good. Both can be tests.
- Prophets and angels are never depicted.

A person of knowledge must review the Arabic, transliteration, translations and point values before release.

## Where things live

All paths are inside `godot_project/`.

| What | Where |
|---|---|
| Missions, choices, points | `CHAPTERS.json` |
| Ages, title cards, clothes, player model, homes | `data/life_stages.json` |
| People, their places and lines | `data/family.json` |
| Fiqh rules, lesson and adhan text | `data/fiqh_rules.json`, `data/lessons.json` |
| Life state, saves, memory of choices | `autoload/game_state.gd` |
| Open city: all systems | `scripts/systems/city_life.gd` brings together `needs`, `bag`, `trade`, `kitchen`, `promises`, `phone`, `repairs`, `garage`, `law`, `atlas`, `folk`, `works`, `director`, `body`, `harm`, `impact`, `wreck`, `meals`, `gym`, `homes`, `trains`, `flights`, `boats`, `arms`, `grapple`, `theft`, `breakage`. Each is a module of its own |
| Encounters | `data/encounters.json`, `scripts/systems/director.gd` |
| People talking with each other, questions to strangers | `data/talk.json`, `scripts/systems/banter.gd`; shown by `overhear` in `scripts/hud.gd` as "Name: words" |
| What falls stays above the ground, and which things may go when there are too many | `scripts/systems/footing.gd`, `scripts/systems/heaps.gd`; bots `resting`, `heaps` |
| Cutting things into pieces | `scripts/world/shards.gd` (planes through the place of the blow; runs on a second thread), used by `_wreckage` in `scripts/systems/breakage.gd` |
| Rolling over | `TIPS` and `_tip` in `scripts/world/drive_car.gd`; bots `rolls` and `banter` in `tests/play.gd` |
| Homes, friends, rumours | `scripts/systems/folk.gd` |
| Health, stamina, falls | `scripts/systems/body.gd`, `scripts/world/tumble.gd` |
| Wounds, blood, death | `scripts/systems/harm.gd`, `scripts/world/wounds.gd`, `scripts/ui/harm_bars.gd` |
| Vehicles hitting people, damage, fire | `scripts/systems/impact.gd`, `wreck.gd` |
| Breaking lamps, poles, signs, traffic lights, fences and glass | `scripts/systems/breakage.gd`: `KINDS` holds how much energy each takes, `WEIGHT` the weight of vehicles. The city makes such a thing with `world.frail(kind, at, size, middle, build)`; `merge_since` remembers where it lies in the joined mesh, so that it can be taken out and put back. Mended out of sight after 3 minutes or by morning, never saved. Bot `breaks`; `tests/breaks.gd` (needs a window, `SHOT_DIR`) takes pictures. Glass is made with `world.pane(at, size, owner)`: a thrown thing breaks it by its weight, speed and how `hard` its material is; `owner` loses trust in who threw it. Nobody climbs in through a broken shop window. Bot `glass`, pictures `tests/glass.gd` |
| Grappling, things as weapons, stealing | `scripts/systems/grapple.gd`, `arms.gd`, `theft.gd`, `scripts/world/brawl.gd` (movements) |
| Homes to visit | `scripts/world/house.gd`, `scripts/systems/homes.gd` |
| Railway, trains | `scripts/world/railway.gd`, `scripts/systems/trains.gd`. A paid ticket is kept in the save as `city["ticket"]` = `{to, paid}` until it is used or given back |
| Airport, aeroplanes, boats | `scripts/world/airport.gd`, `scripts/systems/flights.gd`, `boats.gd` |
| Swimming, climbing, cycling clips | `scripts/world/strokes.gd` |
| Good works | `scripts/systems/works.gd` |
| Getting stuck | `rides.let_go()` ends any ride at once (also `trains`, `boats`); use it whenever the player is taken elsewhere. `courtyard.gd` `_watch()` frees a player who walks freely for 6 s while the game still counts as busy, and prints `STUCK`: a bot that prints it has found a fault |
| Damage to other vehicles | `scripts/systems/wreck.gd`: `others` holds dents, marks, push and smoke of traffic and parked vehicles, `inherit()` passes them on when one is taken. Not saved |
| Vehicles to own | `data/vehicles.json`, `scripts/systems/garage.gd`, `scripts/world/drive_car.gd` |
| How vehicles handle | `scripts/world/drive_car.gd`: automatic gears, weight on the springs, grip and drag by what is under the wheels, damage to parts (`take()`). `scripts/world/ground.gd` knows the surface at any place (`at()`), drawn once from the map; `scripts/world/trail.gd` is dust, spray and tyre smoke. An owned vehicle keeps `steering`, `gearbox`, `lamps` and `glass` (0 to 100) and `pulls` in its state; older saves get full marks. Bot `handling`, `jumping` (out of a moving car, doors left open); `tests/handling.gd` (needs a window, `SHOT_DIR`) takes pictures |
| Water | `scripts/world/afloat.gd` says how water carries a thing: the waves of `water.gdshader`, lift by weight and room, drag, and a current that is fast in the middle of the river. Loose things, wreckage, boats and swimmers use it. `scripts/systems/water.gd` makes splashes, rings and wakes and brings back what drifted away. Bot `water`, pictures `tests/water.gd` |
| Wind on things | `scripts/systems/gusts.gd` pushes loose things, wreckage and whoever walks, in the same gusts that bend the trees; walls give shelter. Strength comes from `nature.wind`, which the weather sets. What was blown away comes back while nobody is near. Bot `wind` |
| Surfaces and materials | `data/materials.json`, read by `ground.gd`: `surfaces` (grip, wet, drag, bumps, dust) and `materials` (density, how hard, friction, bounce, sound). Every module that needs such numbers takes them from here |
| Wide city: districts and rooms | `scripts/world/outskirts.gd`, `rooms.gd`; places are listed in `venues` of `city_world.gd` |
| Movement layer on every body | `scripts/world/alive.gd` |
| First step, stopping, turning on the spot, stairs | `scripts/world/paces.gd` (player only). Steps up to 0.25 m are walked. A solid shape with the meta `steps` is a ramp that stands for stairs; `kit.gd` `tread` says where its treads are |
| Work ahead on a second thread | `scripts/world/ahead.gd`: one job after the other |
| People who come and go | `character_look.gd` `gone`: fine dots (`assets/shaders/dots.gdshaderinc`); the shaders `*_soft` are only used while it happens |
| Whose work is in the game | `data/credits.json`, shown on the settings page "Credits"; every new source gets a row |
| Sound files, volumes | `assets/audio/sfx/`, `tools/make_audio.py`, `assets/audio/CREDITS.md`, `scripts/options.gd` |
| Items, shops, recipes, repairs | `data/items.json`, `shops.json`, `recipes.json`, `repairs.json` (same folder) |
| List window, hand tasks | `scripts/ui/sheet.gd`, `scripts/ui/hands.gd` |
| Weather, wind, rain, grass, leaves | `scripts/world/weather.gd`, `nature.gd`, `assets/shaders/` |
| Loose things that can be pushed | `scripts/world/loose.gd` |
| Prayer times | `autoload/prayer_clock.gd` |
| Deen score | `scripts/honor_manager.gd` |
| The neighbourhood | `scripts/world/city_world.gd` |
| Home and furniture | `scripts/world/home.gd`, `furnish.gd`, `tv_screen.gd`, `wall_clock.gd` (same folder) |
| Roads, streets, traffic | `scripts/world/roads.gd` (what everybody asks), `road_graph.gd` (the net behind it: roads may bend and meet at any angle, the city is a grid in it), `streets.gd`, `traffic.gd`, `car.gd` (same folder). `Roads.use(net)` puts another net in place of the city; only `tests/roads.gd` does so, with the island of `BIGGER_WORLD_PLAN.md` |
| Lines on the screen | `hud.show_toast` for speech, goals, warnings and refusals; `hud.comment` for small remarks, shown only if switched on (settings, Content). Keys are explained only on the page Keys (`Controls.LIST`, `Controls.WAYS`) |
| Smoke and fire | `tools/blender/smoke.py` works them out and writes `assets/textures/fx/` (8 x 8 pictures; light from six sides, thickness, heat); `assets/shaders/smoke.gdshader`, `scripts/world/smoke.gd` (`dress`), used by `scripts/systems/wreck.gd` and `fumes.gd` |
| Tyre marks and exhaust | `scripts/world/tyre_marks.gd` (one shared mesh, the oldest mark goes first), `scripts/systems/fumes.gd` (the eight nearest engines); where the smoke comes out is an `exhaust` point in each vehicle file (`ENDS`, `PIPES` in `tools/blender/vehicles.py`) |
| The island (open: Crescent Heights) | `scripts/bigger/island.gd` (joins tiles to the city), `streamer.gd`, `tile.gd`, `ribbons.gd`; `scripts/world/street_line.gd` (street pieces along bends); `Roads.OPEN` is the part one can enter, `scripts/bigger/edge.gd` closes the roads at its edge and stops vehicles before it without harm; data in `data/world/` (made by `tools/world/make_world.py`). Bus line 7: `streets.gd` HEIGHTS |
| No building on a road | `python tools/world/off_road.py` after each `make_world.py`: must say 0 and 0 |
| People on the street | `data/crowd.json`, `scripts/world/crowd.gd`, `walker.gd`, `pavements.gd` (same folder) |
| Bicycle, lifts, driving | `scripts/rides.gd`, `scripts/world/drive_car.gd`; bots `machines`, `rides` |
| People far away | `scripts/world/afar.gd`: light figures from `assets/ready/people/afar.bin` (made by `tools/people_afar.gd`), drawn at once; `crowd.gd` `take_over` puts a real person in their place at 74 m. Bot `afar` |
| Riding by bus and train | `scripts/coach.gd` (bus), `scripts/systems/trains.gd`, `scripts/world/passenger.gd` (steps, seats, passengers) |
| Masjid, wudu area, wudu | `scripts/world/masjid.gd`, `scripts/wudu.gd` |
| Shop, errands, cats, football | `scripts/world/shops.gd`, `scripts/errands.gd`, `data/errands.json`, `scripts/world/cat.gd`, `football.gd` |
| Clothes | `data/outfits.json`, `scripts/clothes.gd` (wardrobe: camera before the person, tried on live, dyes kept in `GameState.body["dyes"]` by group and outfit), `scripts/ui/wardrobe_screen.gd`, `scripts/world/character_look.gd` |
| Kitchen | `scripts/systems/kitchen.gd`, `scripts/ui/fridge_screen.gd` (shelves, how fresh), `scripts/ui/stove_screen.gd` (dishes, ingredients that are there or missing) |
| Reading ordinary books | `scripts/systems/books.gd`: every bookcase (`Interiors.library` marks it), R on a seat near one, the schoolbooks, a book in the hand or in the bag. The animation is `phone.read()`. The Qur'an is left out, it gets one of its own. Bot `reading` |
| The player's camera | `scripts/world/view.gd`, the only one that writes it. `VIEWS` holds distance, height, width and shoulder of every view; others `ask`, `change`, `leave`. Thin things before the player fade by `assets/shaders/before.gdshaderinc`. Settings: `wide`, `distance`, `left_side`, `centre`, `lean`, `shake`. On a train R looks from outside and back |
| Scenes with a camera of their own | `scripts/world/cutscene.gd` (`game.scene`): shots, bars, soft light, E skips with the same result; as a lesson E goes on step by step. Used by `salah.gd`, `wudu.gd`, `systems/quran.gd`, `systems/books.gd` `library()`. The first time of an act of worship is the lesson. `hud.bare` hides the display. Pictures: `tools/run/pictures/scenes.gd`, `pray.gd` |
| Held postures that live | `postures.gd` `take(..., lives)`: the sway of a recording on a posture that is held; `HANDS`: where hands go on recorded ways; `on_seat` and `at_water`: hands in running water |
| Water one can use | `systems/taps.gd`: sink (a mug is filled and drunk), basin, tap at the masjid, rim of every fountain (`world.pools`). Bot `taps` |
| Reading the Qur'an | `systems/quran.gd` at every folding stand (group `rehal`): wudu first, recorded sitting down (`cross_down`), a finger along the lines from the right, the leaf turned from left to right. No voice, no verse quoted. Bot `taps`. Waits for a person of knowledge |
| Shoes at the door | `systems/shoes.gd`: masjid and home, on the rack with E, worn again outside; nothing is saved, it follows from where one is. Bot `kindness` |
| Washing | `systems/washing.gd`, `world/washing.gd`: taken in when it rains, never before one's eyes. Bot `kindness` |
| Feeding ducks and cats | `systems/feeding.gd`, `world/duck.gd`, `world/cat.gd`: bread from the bag. Bot `kindness` |
| Keepers of broken stalls | `systems/keepers.gd`: calls out, gathers, is helped, paid or left, and remembers. Bot `keepers` |
| Getting on and off motorbike, scooter, quad, bicycle; pedalling | `world/saddle.gd` (places of saddle, bar and pegs in `AT`), one path round every vehicle in `rides.gd`. Bot `seats` with `tests/saddle_watch.gd`: no jump of a limb, hand or camera |
| Clothes in layers | `tools/people_weights.py` fits the outer cloth to the one beneath; `assets/ready/people/<body>_hid.bin` lists the faces that are wholly covered and not drawn (`character_look.gd`). Test `tests/people_layers.gd` |
| Lights of vehicles by hand | Z and X indicators, K hazard lights, L headlights (`controls.gd`); brake lamps; traffic blinks too |
| Doors of vehicles left open, jumping out | `scripts/world/ajar.gd`, `rides.gd` `jump_out`, `under_way()` = the player's vehicle that moves, also without a driver (`drive_car.gd` `alone`) |
| Districts and skyline | `scripts/world/districts.gd`, `skyline.gd` (same folder) |
| Sky, time of day, night lights | `scripts/world/day_light.gd`, `assets/shaders/city_sky.gdshader`, `window.gdshader` |
| City sound | `scripts/soundscape.gd` |
| Echo and tone by place | `scripts/systems/acoustics.gd`: `PLACES` holds the echo of each kind of place (field, street, under a bridge, court, small room, room, hall, masjid, stairwell, cabin). Rooms are known by `world.rooms`, streets by a few rays. `behind(at)` tells how much wall stands before a sound and `veil` makes it soft and dull; engines that go on belong to the group `hum`. `_step_back` lowers the city for a voice, a loud sound close by and the adhan. Loops from outside play on the bus `Outside`, which goes on to `Ambience`. Bot `acoustics` |
| Layers of sound | `scripts/systems/layers.gd` says how much is heard of rain on roofs, cars and the umbrella, tyres by speed, ground and wet, wind by height and speed, people close by and the far city by the hour (`BUSY`). The loops in `assets/audio/layers/` are made from noise by `tools/make_layers.py`. Bot `layers` |
| Doors and usable objects | `data/props.json`, `scripts/props.gd`, `scripts/world/fittings.gd`, `scripts/world/door.gd` |
| HUD, maps, dialogue | `scripts/hud.gd`, `scripts/ui/minimap.gd`, `scripts/ui/city_map.gd` (both drawn from `scripts/ui/map_art.gd`; its land, signs and `data/world/map.json` come from `python tools/world/draw_map.py game`), `scripts/encounter_popup.gd` |
| Look of the map | `tools/world/modern_map.py` paints land, streets and badges for `draw_map.py`; names, houses and people are drawn by `scripts/ui/map_art.gd` and `city_map.gd` |
| Lists on the left, phone screen, drawn icons | `scripts/ui/sheet.gd`, `phone_screen.gd`, `bag_screen.gd`, `book_screen.gd`, `glyphs.gd`; `shelf_screen.gd` is the base of the wardrobe, fridge and stove. `sheet.skin = "phone"` shows any list on the phone |
| A model for every item, and pictures of them | `scripts/world/goods.gd`, `scripts/ui/snapshots.gd`. A new item in `items.json` needs a model in `tools/blender/goods.py` |
| Route guidance | `scripts/systems/guide.gd`, `scripts/ui/guide_panel.gd`. `guide.facing()` is where the player or the vehicle points |
| Fat, muscle and body shape | `scripts/systems/physique.gd` (rules), `scripts/world/figure.gd` (shape). Saved as `fat` and `muscle` in `GameState.city`, 0 to 100, 35 is the modelled body |
| Damage stages of all vehicles (dents, smoke from 48, black from 78, flames from 92, explosion), exhaust | `scripts/systems/wreck.gd` (`_catch_fire`, `_burst_other` for traffic and parked ones), `scripts/world/gusts.gd`, `scripts/systems/fumes.gd` |
| Drivers and people who were hit: drive on, ram, run, fight or call | `scripts/systems/nerve.gd`; habits, giving way and overtaking in `scripts/world/traffic.gd` |
| People who see a deed or have suffered it: look on, scold, help, run, call; witnesses, drivers after a crash or a robbery | `scripts/systems/mind.gd` (`DEEDS`: from how far, how wrong, what the police write down); getting out and in for others `scripts/world/alight.gd`. The police hear of a deed when a call is finished (about 12 s); bot `mind` |
| Furniture of special rooms, goods on shelves | `scripts/world/interiors.gd`, called by `rooms.gd` |
| Front doors and shared insides of closed buildings | `scripts/world/halls.gd` builds them beyond the map at x = -430, `scripts/systems/blocks.gd` moves the player |
| What can be done in places and at flat doors | `data/places.json` (same form as `encounters.json`), `scripts/systems/places.gd` |
| Sinking vehicles, air, death of the player, saving now and then | `scripts/systems/peril.gd`; the sinking itself is in `scripts/world/drive_car.gd` |
| Plants | `tools/blender/plants.py` models them: `blender -b --factory-startup -P tools/blender/plants.py -- olive` (a kind, `leaf_<name>`, `bark_<name>`, `pictures`, or a group: `city`, `low`, `forest`, `desert`). One `assets/ready/plants/<kind>.glb` for each kind, forms `a` to `d`, each with `_near`, `_mid` and (trees, bushes, rocks) `_far`. The name of a surface is the name of its picture beside it. A swapped file must keep these names |
| Placing plants | `scripts/world/flora.gd`: `tree()`, `bush()`, `fit()` (exact size), `stand()`, and `many()` for beds, rows and forests in MultiMeshes. `KINDS` lists all, `MIXED` what comes where nothing is named (also `forest`, `desert`, `conifer`), `reach()` where the levels change. A new kind needs a line in `KINDS`. The change from level to level is done dot by dot in `assets/shaders/plants.gdshaderinc`; wind, rain and stepping aside are there too. `far.gdshader` turns the flat picture of a far plant to the eye, and to the sun for its shadow |
| Low growth | `scripts/world/undergrowth.gd`: fallen leaves, beds round trees, weeds at walls, reeds at the lake. Nothing in it is solid. Blades of grass and wild flowers are laid round the camera by `nature.gd`: a picture made from `map_shapes` says where grass grows |
| Shapes of buildings | `scripts/world/massing.gd`. `world._mass(c, size, color, kind)` picks a shape from `SHAPES`, always the same for the same place. `_block` is still a plain box. Kind "front" keeps the front wall flat for signs and balconies |
| Windows, ledges, coolers | `scripts/world/facade.gd`, each with a simple version for the distance |
| Bridges | `scripts/world/bridges.gd` |
| Furniture and rooms | `scripts/world/joinery.gd`. `Joinery.stamp(parent, key, at, yaw, build)` builds a piece once and reuses it. `furnish.gd` uses these instead of the Kenney models listed in `MADE`. Nodes with the meta "inside" are joined per 20 m and fade out at 48 m |
| Equipment | `scripts/world/equipment.gd`: gym, hospital, butcher, police, halls, flowers. Used through `Joinery.stamp`. A stamp on the floor gets a solid box of its own size; chairs and seats only up to the seat; keys that start with "open " get none, and the caller adds `Kit.block` |
| Building the city | While `Kit.building` is true, meshes stay off the graphics card until `Kit.finish()`. Use `Kit.real(mesh)` where the surfaces are needed at once and `Kit.bounds(mesh)` for the size |
| Signs | `world.sign_board` remembers every board in `world.signs`; `tests/signs.gd` finds boards that are covered, and meshes that would be invisible |
| Solid furniture | `tests/solid.gd` (headless) lists furniture in any room that can be walked through. Leaves of trees are left out |
| Rain and rooms | `tests/rain.gd` (needs a window) walks into 11 places during a storm and counts how much rain shows. All rooms should be near 0 |
| Voices | `scripts/speech.gd` speaks what stands in quotation marks in `popup.ask`. `SACRED` lists words that keep a line silent. `tests/speech.gd` checks this (headless; `SPEAK=1` in a window also tries the voices) |
| Shops and theft | `systems/service.gd` hands goods over the counter, `systems/pursuit.gd` runs the chase after a theft. The `brawl` bot checks both. `tests/service.gd` (needs a window, `SHOT_DIR`, `FOOD`) takes pictures |
| Loose things | `systems/lift.gd` picks up everything in `world.loose` up to 12 kg. `OUTSIDE` lists what stands in front of shops; what is set down in front of something flat goes on top of it. `systems/heft.gd` drags and pushes what is heavier, by weight, material and strength, and makes things sound when they hit. `world/loose.gd` makes crates, balls, cones, tyres and barrels; `of` is the material from `data/materials.json`, and a crate weighs what its boards do. Bots `lift` and `heft`, pictures `tests/heft.gd` |
| Memory | A bot in the open city needs about 2 GB. `LEAN_MESHES=1` keeps only outlines of joined shapes and halves that. Never set it for `solid`, `signs` or `loading` |
| Built twice | The main menu builds a city, and the game builds it again from the same kept pieces. `tests/twice.gd` (headless, never with `LEAN_MESHES`) checks that both are the same. `TWICE=1` does this for `tests/places.gd` pictures. The bots start without the menu and cannot see such faults |
| Blender furniture | `tools/blender/indoor.py` models it and writes `assets/ready/building/indoor.bin` (plain numbers, format in its head) and `indoor.blend`. `scripts/world/indoor.gd` `model()` puts a piece in a draft; `Interiors.piece()` places it, solid. Up to three colours are given by the game. `Rooms.ROOMY` limits how much of a building is open, `Interiors.fill()` furnishes the middle |
| Shop fronts | `shop_...` pieces in `tools/blender/indoor.py`; `scripts/world/shop_door.gd` (leaves, shutter, lock, board, light on the pavement), `scripts/systems/closing.gd` (opening hours). Kinds with two leaves, a shutter or only a roller door: `DOUBLE`, `SHUTTERED`, `ROLLER`. Bots `shops`, `closing` |
| Names of shops | `data/shop_names.json` (kinds and streets), read only through `scripts/world/shop_names.gd`: sign, map, phone and trade ask the same list, streets by place |
| Blender pieces | `tools/blender/pieces.py` models the shared building pieces and writes `assets/ready/building/pieces.glb` (used by `scripts/world/facade.gd`) and `tools/blender/pieces.blend`. Each piece has a `_near` and a `_far` version. The colour of a corner holds the paint, with alpha = texture * 12 / 255. `tests/to_blender.gd` takes a building of the game out to Blender. `tests/street.gd` takes pictures of house fronts to compare versions |
| Wall sections | `tools/blender/bays.py` writes `assets/ready/building/bays.glb`: sections of 2.6 x 3.1 m, `<kind>_near` and `<kind>_far`, glass 0.2 m behind the face. `massing.gd` `_sections` lays them on a house, `cover` puts them on the bare walls of ground floors, `on_roof` places things on roofs, `facade.gd` `draw_bays` draws them and `hang` sets the front doors in. Texture index 15 means "the wall of this house": colour and texture come with each section |
| Vehicles | `tools/blender/vehicles.py` models every vehicle and writes `assets/ready/vehicles/<kind>.glb`: `body`, `body_glass`, `driver` and one `wheel<n>` for each place. The colour of a corner holds the paint, alpha says the material (KINDS). `scripts/world/car.gd` builds them, two-wheelers and the quad also have `steer` (fork, bar, lamp), the motorbike `stand`. `scripts/world/wheels.gd` alone turns wheels, fork and stand, `AXIS` there must match the model, `assets/shaders/vehicle.gdshader` is the paint. `Car.SIZE` holds the room each takes and must match `half` and `wide` in `data/vehicles.json`. `tests/cars.gd` takes pictures of all, by day, at night and crashed, `tests/riders.gd` of the player on the open ones. `tools/blender/vehicles.blend` holds all of them side by side |
| Streets | `tools/blender/streets.py` models every piece of the street and writes one file each to `assets/ready/streets/`, with `<part>_near` and `<part>_far`. `MADE_OF` there and `assets/shaders/street.gdshader` agree on the materials (the alpha of a corner). `scripts/world/street_kit.gd` is the only place that loads them: `lay(w, "manhole", place)` for what only lies there, `stand(w, "sign", [["sign_stop", turn]], at, size, middle)` for what a vehicle can break, and `draw(w)` once at the end puts all of a kind into shared meshes. `piece()` gives nodes of its own, `lens()` the glass of a traffic light |
| Planes, helicopter, train cars | `tools/blender/crafts.py` writes `jet`, `small`, `heli`, `train_front`, `train_mid`, `train_back` to `assets/ready/vehicles/`, with the same materials as the cars. Parts `prop`, `rotor`, `tailrotor`, `door`, `gear_*` and `flap_*` move (`Airport.moving`, `work`). `Airport.craft()` and `piece()` put them together; each file can be replaced by itself |
| Light | `day_light.gd` `rich()`: AgX tone, SSIL, SSR. `is_room` makes rooms warmer. Settings flag `light`. SDFGI was tried and left out: it drew a dark band on walls in rooms. Shadows: 170 m, `light_angular_distance` must stay 0 (above it the edges breathe while the camera moves), reach never changes. `_turn` moves sun and moon in every frame |
| Far city | `massing.gd` collects blocks nobody comes near in `w.towers`; `facade.gd` `draw_towers` makes one mesh for each quarter of the horizon; `tower.gdshader` calculates the windows. `surface.gdshader` `part` shows either the near or the far version of a wall section |
| Textures | Made by `tools/make_textures.py` into `assets/textures/` (R brightness, G and B relief, A roughness). `Kit.skin_for` picks one by colour and size; `set_meta("skin", n)` on a piece decides it by hand |
| Flying alone, helicopters, parachute | `scripts/systems/pilot.gd`. Lessons and the timetable stay in `flights.gd` |
| Things held, carried, kicked | `scripts/world/things.gd` (`whole`, `build` part by part, `hull`, `kilos`, `balance`, `of`, `light` for shelves) reads `assets/ready/gear/things.glb` and `things.json` (material, weight and place of each part), made by `tools/blender/things.py`. Loose ones: `loose.gd` `thing`. Shader `thing.gdshader`: the texture moves with the thing |
| Goods on shelves, stalls, tables and by the road | `assets/ready/gear/goods.glb` and `goods.json` (parts, materials, weight, `kinds` = varieties, `skin` = solid outline, `groups` = what falls apart into separate things), made by `tools/blender/goods.py`. `interiors.gd` `row`, `heap`, `single`, `set_out` draw many as one MultiMesh (group `stock`). `systems/stock.gd` wakes one of them into a body, dents, breaks, spills, sells nothing. `data/shelves.json`: what stands beside the things for sale, outside shops, on tables, benches and by bins. Bot `stock` |
| Free fall and parachute | `pilot.gd` `_fall` (drag: about 53 m/s flat, 78 head down), `open_chute`, `_hang`, `_hit_ground` (hurt by real speed). `scripts/world/parasail.gd` leads the shape keys of `assets/ready/gear/parachute.glb` (canopy, lines, slider, pack), made by `tools/blender/parachute.py` |
| Bodies that fall loose | `scripts/world/ragdoll.gd` (15 parts; `LIMITS` holds how far each joint goes, `carry` never shows one past it; at most 7 people at once), used by `tumble.gd`; `alive.gd` `limp` and `settle` lead over into getting up |
| Climbing | `scripts/player.gd` `mantle`: `_step_over`, `_step_up`, vault, `_wall_up` (Mixamo, everything from 0.65 m that is not vaulted), `_climb_on`, `_pull_up`, `_swing_over`; `alive.gd` `solid` keeps feet and knees out of the thing. `_balance` lets somebody fall whose middle is over nothing |
| Walking stick | `scripts/systems/stick.gd`: item `stick`, `city.leans` (absent: in the hand). `alive.gd` `_stick` lays the arm on it while it is seen |
| Settings, keys | `scripts/ui/settings.gd` (pages), `scripts/options.gd` (switches and values), `scripts/controls.gd` (keys). Kept in `user://options.cfg`. Ask with `Options.on("deaths")`; show a key with `Controls.named("grab")` |
| Game controller | `scripts/pad.gd` turns buttons and sticks into the actions of the keys; which button does what stands in `controls.gd` `PAD`, by situation (foot, drive, bike, fly, heli, chute), two actions are a short and a long press. In menus the left stick moves the pointer. `Controls.named` and `words` name the button while somebody plays with it. Bot `pad` |
| Umbrella | `scripts/world/brolly.gd`, one for player and people, fixed to the hand; the arm is led in `alive.gd` `_brolly` |
| What was in the hand | `GameState.city["in_hand"]`, kept by `arms.gd` |
| Loading screen | `scripts/ui/loading.gd`. `Loading.go(tree, scene)` changes scene, `Loading.step(share, words)` moves the bar |
| Main scene, connecting places to actions | `scripts/courtyard.gd` |
| Prayers: order, imam, khushu | `scripts/salah.gd`, `scripts/world/postures.gd` |
| Action wheel, helping people | `data/actions.json`, `scripts/actions.gd`, `scripts/ui/wheel.gd` |
| Harm, defence, anger | `scripts/fight.gd` |
| Wrestling, races on foot, by bicycle and swimming (table `RACES`; the last two at the lake, open city only) | `scripts/sport.gd` |
| People: bodies, dressing, faces | `tools/blender/humans.py` builds each body (`blender -b --factory-startup -P tools/blender/humans.py -- adult_m`) from the MakeHuman base (`humanbase.py`, needs the MPFB add-on) and the CC0 packs (`packs.py`; which parts belong to what is in `packs_parts.json`; the packs lie in `third_party/makehuman_packs`, not on GitHub). `tools/people_textures.py` makes `skin.png`, `cloth.png` and `hair.png`. Results in `assets/ready/people/`, put together by `scripts/world/character_look.gd` with `assets/shaders/person.gdshader` and `hair.gdshader`; `face.gd` moves the face. Every hairstyle, beard and piece of clothing is a layer of its own and can be replaced. `blender_src/people.py` holds the older makers that `humans.py` still uses |
| Poses and movement clips | `scripts/world/rig.gd` (solver), `postures.gd`, `moves.gd` (same folder) |
| Getting in, out and breaking in | `scripts/world/climb_in.gd` (steps, sills and floors of every kind), `wheel.gd` `act`, `scripts/rides.gd` `_step_in`/`_step_out`, `scripts/systems/theft.gd` `_smash`, `scripts/ui/wires.gd` (wiring by signs and timing) |
| Recorded movements | Clips with recorded fingers come from `assets/ready/motion/baked/<body>.bin` where that is there (not in git, see `tools/motion/README.md`). `scripts/world/recorded.gd` lays clips from `assets/ready/motion/*.json` over the worked out ones of the same name, clip by clip; switches in `data/motion.json`. Made by one command, `python tools/motion/build.py`, from BVH files (`tools/motion/README.md`). 45 clips are recorded (CMU library and Mixamo), of which only `pick_up` is switched off in `data/motion.json`; `MOTION=off` plays the worked out ones for a test. `--proof` and `tests/recorded.gd` (headless) check it all with synthetic files |
| Choosing a look | `data/looks.json`, `scripts/main_menu.gd` |
| Seats | `scripts/seats.gd` |

## How missions are written

- A step has `at` (a place id), `prompt` and `hint`, and may have `options`, `lesson`, `carry`, `drop` or `collect`.
- A mission has `who`: the people it affects.
- Every choice has a fixed `id`. Text may change, but ids must not, because saves and later events refer to them.
- Place ids are registered in `places` by `city_world.gd`, and by `courtyard.gd` for people.

## How encounters are written

- An entry in `data/encounters.json` has a fixed `id`, `where` (street, road, market, country, docks, home, phone), `cast`, `prompt`,
  `text` and at least three `ways`. Going on is always offered, so do not write it.
- A way has a fixed `id`, `text` and `ok`. `need` asks for an item, coins or a vehicle. `play` is a hand task, and `bad` is what
  happens when it fails. `secret` means nobody saw it. `later` sends a message, and coins, days afterwards.
- `{he} {him} {his}` follow the person who is there. The `events` bot plays everything, so run it after any change.

## Screens and objects

- `popup.ask(who, text, options, leave, seconds)` is for conversations. With `leave` (the index of an answer, or `LAST`) the player can walk or drive on, and going 5 m away, Esc or the end of the time gives that answer. Without it the player stands still. The world never waits. Options have two to five words. `popup.menu()` is for panels and pauses.
- A choice between answers never starts with one selected.
- An object needs an entry in `data/props.json` and a shape in `fittings.gd`. Its `kind` is one of `look`, `open`,
  `light`, `switch`, `rest`, `daily`, `buy`, `swing`, `wudu` or `wardrobe`.
- People, missions and doors win over objects when several are in reach.

## Saves

- Saves carry a `version`. When the save format changes, raise `SAVE_VERSION` and convert older saves in `_upgrade()`.
- `tests/fixtures/save_v1.json` (desert version), `save_v2.json` (before clothes) `save_v3.json` (end of phase 1, before chosen looks) and `save_v4.json` (end of phase 2) are test saves. Keep them, and
  add one for each new version. The game now writes version 5, which adds `city`,
  `prayed` and `wudu`. The open city is saved beside the story as `..._city.json`, with the hour and the place.

## Conventions

- 1 Blender unit is 1 metre. Y is up in Godot. The qibla is north (-Z).
- Finished `.glb` files go in `assets/ready/`, with their origin at the bottom centre.
- Keep scripts short, each with one job.

## Sound and movement

- `game.sound.play("door_open", place)` picks one of the recordings with that name. Leave the place out for the player's own sounds.
- `player.touch(point)` sends the nearer hand to a point. `Alive.of(model).flow(0.3)` blends over whatever comes next.
- Things that move in `_physics_process` are shown smoothly between steps. A hidden node is not updated, so hide
  `player.model`, never the player.

## Speed

- People and cars look only at who is near: `crowd.around(point)`, `traffic.on_lane`. Do not loop over everyone for everyone.
- `PLAN=island` walks and drives into Crescent Heights and counts the street pieces there. `tests/street_line.gd` (headless) checks that a road cut into tiles gets each piece once.
- `tests/map.gd` tries the big map and the small one (SHOT_DIR for pictures). `tests/island_views.gd` takes pictures of island streets, `tests/island_speed.gd` measures frames there.
  `tests/island_stress.gd` (with a window) jumps in and out so that tiles are built on the second thread all the time. Without a window they are built on the main thread: Godot's headless mesh lists are not safe for two. `tests/leave.gd` (with a window) goes to the menu and closes
  the game at the moment a tile is being built; a freeze is a fault. The main thread takes the shared lock only through `Kit.take()`.
- `tests/climbs.gd` (headless, `--fixed-fps 60`; `PART` and `PARTS` share it out over several processes) tries every kind of thing in 12 places and gaps between roofs, and counts frames in which the body is inside something.
- `tests/ragdoll.gd` (headless, `--fixed-fps 60`, `RUNS`) throws bodies about and measures every joint: range, snaps, whether they come apart.
- Solid shapes: `scripts/world/fitted.gd` cuts a thing into small cubes, keeps those with something in them and joins them into boxes that lie on the
  visible surface. `Joinery.stamp` does it for all furniture, `Fitted.around` for loose pieces (stalls, benches, parked vehicles, aircraft, roofs). The finished
  lists are in `assets/ready/solids.json`; after a change of shape run `tests/solids.gd` (`AGAIN=1` works all out anew).
- `tests/properties.gd` lists every loose thing with weight and material and measures its shape against what is seen.
- `tests/collisions.gd` (needs a window) looks for things without collision and for collision without a thing (`ONLY=air|open`, `PART`/`PARTS`). `tests/camera.gd` looks for views through things.
- `tests/bones.gd` (headless) checks rest pose, scale, directions of the limbs against the recordings, joints that fold the wrong way and jumps between frames.
- `tests/roads.gd` (headless) checks the roads of the city, then lets traffic and the guide loose on the curved roads of the island.
- `tests/sky.gd` checks that sun, moon and brightness never jump, with pictures of the sky. `tests/flicker.gd` and `flicker.py` measure flicker. `tests/tour.gd` and `tour.py` look for it at 60 places of the city, by day and by night, and show the worst close up.
- Bot `hinges`: doors of wardrobe, fridge and rooms push whoever stands in the way, stop at what cannot move, are solid when open and keep what is behind them out of reach when shut (`world/hinged.gd`).
- `tests/tower_doors.gd` checks that every downtown tower has its front door in the outer wall. `tests/light_cost.gd` measures what shadows and other light effects cost.
- `tests/cost.gd` shows what each part of a frame costs. `tests/soak.gd` drives through the whole city for a minute.
- Movement clips are kept in `user://clips` after they are first worked out. A changed script or body makes new ones.

## Smooth play, soft changes, one thing in the hand (28 December 2026)

- **Budget:** `scripts/systems/footing.gd` holds how many loose bodies may be awake and how many new ones may come (`GOODS`, `BITS`, `REST`). What is near and large gets a body; small goods beyond it fall in `scripts/systems/tumble.gd` without one, lie there and can be picked up.
- **What lies still leaves the physics:** `scripts/systems/heaps.gd` takes the wreckage of one broken thing out of the physics as a whole once all of it is calm, and back in before a person, a vehicle, a flying thing or a strong wind reaches it. Seen it stays all the time. Bot `heaps`.
- **Prepared ahead:** what breaks often is worked out in its real colours right after the start (`breakage.gd` `_soon`); dents are bent on a second thread (`wreck.gd` `_press`). Never read a mesh back from the graphics card during play: keep its arrays (`Shards.read`, `_sheets`, `Drape.light`). `TRACE=1 ONLY=stalls` with `tests/lag.gd` prints a line for every picture.
- **Goods of a stall:** at most 10 small ones of one stall get a body with physics (`STALL` in `stock.gd`), and only beside the player; all others only fall (`tumble.gd`), lie there and can be picked up. What breaks or is heavy gets a body up to `BITS`. (User, 28 December 2026.)
- **Where the time goes:** `tools/run/pictures/costs.gd` (window, alone: what each part of the picture costs) and `tools/run/pictures/clock.gd` (headless: microseconds of every script). A new script that asks about everybody or everything does it a few times a second, or only about `footing.moving` and `crowd.around`.
- **Hidden behind buildings:** `_hides` in `scripts/world/massing.gd` puts a plain body inside every closed building, and what it covers is not drawn. A building one can look into must not get one. Check: `tools/run/pictures/hidden.gd` (speed and picture, with and without).
- **Soft change:** `assets/shaders/soft_change.gdshaderinc` with `surface_soft` and `street_soft`; `Kit.SOFT` is its length in metres. Tiles of the island: `_turn` in `scripts/bigger/streamer.gd`.
- **Lens effects:** strengths are `haze_share` and `bloom_share` in `day_light.gd`, `blur_share` and `grain_share` in `lens.gd`; `Lens.pace` lets blur through only at speed. Pictures: `tools/run/pictures/tuned.gd`.
- **One thing in the hand:** `scripts/systems/arms.gd` (`hand`, `ready`, `throw`, `words`). The umbrella that opens in the rain counts. Left mouse strikes, T (`throw`) throws, B (`weapon`) puts it into the bag or takes the last thing out again. While something is held, nothing else can be picked up. Things with two states stand in `STATES` (umbrella, torch); R (`handle`) changes them, and an umbrella picked up open stays open.
  What is thrown is a body of its own (`belongings.gd` `thrown`), not a copy. What needs both hands is thrown with T or left mouse, as before.

## Tests

- **Gait:** `--headless --fixed-fps 60 -s tests/gait.gd` (20 s, part of `tools/run/extra.sh`): fourteen everyday moves; feet that slide, turn or go into the ground, and jerks.
- **Models:** `python tools/check_faces.py` finds faces turned inside out in all models (7 s). After `humans.py` run `tools/blender/plain_front.py`.
- **Pictures of people:** `CLIP=idle bash tools/run/pic.sh bodies out.png` shows any clip on all eight bodies.
- **What the player sees:** `PLAN=<bot> OUT=<path> EVERY=0.7` with a window and `-s ../tools/run/pictures/watch.gd` films a bot and prints jumps of camera, player and people; `tools/run/pic.sh closeup out.png` and `brolly` show moves from the side. Not part of the full test yet.
- **Cost of picture options, and where the processor time goes:** `--resolution 1920x1080 --disable-vsync -s ../tools/run/pictures/options_cost.gd` (about 80 s) and `processor_cost.gd` (about 25 s), alone. Not part of the full test.
- **Lag:** `--resolution 1920x1080 --disable-vsync -s tests/lag.gd`, alone on the computer. Three stalls hit at speed, a shop knocked over, crashes, a crowd in the rain at night (`ONLY=stalls,shop,cars,crowd`). The slowest 5 % of the pictures must stay under 55 ms.
- **Stutters:** `SOAK_SECONDS=24 WHY=1` with `--resolution 1920x1080 --disable-vsync -s tests/soak.gd`, alone: names the system behind each slow picture; `TRIP=700` with `tools/run/pictures/clock.gd` names single calls over 2 ms.
- **Soft change:** `--resolution 1280x720 --disable-vsync -s tests/approach.gd`, alone. Walks the distance of the change past house fronts and looks for jumps in the picture.
- **All scripts load:** run Godot with `--headless --path godot_project -s tests/check.gd`.
- **Screen layout:** run Godot with `--path godot_project --resolution 1280x720 -s tests/hud.gd`. It fails when one part covers another.
- **Phone, bag, journal and map pages:** `--resolution 1280x720 -s tests/screens.gd` opens each page and checks that it fits.
- **Item pictures:** `--resolution 1280x960 -s tests/goods.gd` draws all items and checks that each has a model.
- **People up close:** `--resolution 1600x900 -s tests/people_look.gd` with `SHOT_DIR` and `BODIES` ("adult_m elder_f"); `tests/people_moves.gd` shows eight outfits in chosen movements (`MOVES`).
- **Clothes in every movement:** `--headless -s tests/people_shapes.gd` (`BODIES` for some) counts places where cloth stretches more than five times and 10 cm. It does not pass yet; see the known gaps.
- **Body shapes:** `--resolution 1280x720 -s tests/figures.gd` draws thin, full and strong bodies side by side.
- **Streets:** `--resolution 1280x720 -s tests/streets.gd` with `SHOT_DIR` set takes pictures in the city (`HOUR=21`, `ONLY=corner,old`); `PIECES=lamp,signal` or `all` shows pieces by themselves, beside their simple version.
- **Plants by themselves:** `--resolution 1280x720 -s tests/plants.gd` with `SHOT_DIR` set (`ONLY=olive,pine`, `NIGHT=1`, `LEVELS=near,mid,far`). `tests/look.gd` looks at them in the city.
- **Planes and trains by themselves:** `--resolution 1600x900 -s tests/crafts.gd` with `SHOT_DIR` set (`ONLY=jet,train` for some).
- **Aircraft:** `--resolution 1280x720 --fixed-fps 30 -s tests/aircraft.gd` takes pictures of all of them, the parachute and the cab.
- **The camera:** bot `view`; `ONLY=foot,room,posts,car,bikes,heavy,bus,fight,talk,rail,craft,scene TAIL=/ bash ../tools/run/pic.sh views <folder>` films every view and prints what `tests/view_watch.gd` saw.
- **Steadiness:** `--headless --fixed-fps 144 -s tests/steady.gd` measures how much aircraft jump in front of the camera (should be under 1 mm).
- **Sinking car and end screen:** `--resolution 1280x720 --fixed-fps 30 -s tests/sink.gd` with `SHOT_DIR` set.
- **Rooms and front doors:** `--resolution 1280x720 -s tests/places.gd` with `SHOT_DIR` set.
- **Wide views:** `--resolution 1280x720 -s tests/views.gd` with `SHOT_DIR` set.
- **Loading screen:** `--resolution 1280x720 -s tests/loading.gd` prints how long every part of the start takes.
- **Film strips of movements:** `--resolution 420x560 --fixed-fps 30 -s tests/strip.gd` with `SHOT_DIR` set.

- **Bots:** set `PLAN` to `good`, `bad`, `walk`, `save`, `start`, `objects`, `city`,
  `view`, `people`, `paths`, `rides`, `drive`, `clothes`, `life`, `moves`, `acts`, `fight`, `sport`, `lakeside`, `salah`, `nature`, `living`, `motor`, `events`, `street`, `harm`, `visit`, `travel`, `brawl`, `guide`, `physique`, `pilot`, `blocks`, `peril`, `popping`, `settings`, `lift`, `stock`, `bridges`, `breaks`, `glass`, `heft`, `water`, `steady` (camera, wall, fall, motorbike without rider, end of a fight), `handling`, `jumping` (out of a moving car, doors left open), `acoustics`, `layers`, `shops`, `closing`, `wind` or `wheels`, then run Godot with
  `--headless --fixed-fps 60 --path godot_project -s tests/play.gd`. How many run at a time follows the free memory and the processor, up to six (`tools/run/mizan_run.sh`).
- **Screenshots and frame rate:** set `SHOT_DIR` and `GROUP` (listed at the top of `tests/shots.gd`), then run
  Godot with `--path godot_project -s tests/shots.gd`. Run the `fps` group alone.

## Vehicles that break, and pressed plants

A blast (`_tear` in `wreck.gd`) throws off every door, bonnet, boot, bumper and two wheels, scorched, as loose parts.

- `assets/ready/vehicles/<kind>_parts.glb` holds the same vehicle cut into parts: `door_fl/fr/rl/rr`, `door_sr`, `bonnet`, `boot`, `bumper_f/r`, `engine`. One mesh is drawn until something opens or breaks (`panels.gd`).
- A saved vehicle keeps `lost` (part: "hang" or "off") and `lame` (a wheel is gone). Both go when the garage straightens the body.
- `rollover.gd`: a hard blow or a bend that is too fast makes a vehicle a real body until it rests. `trample.gd`: one picture of 64 m that all plants read.
- Bot `crashes` tests all of this.
- What a vehicle hits decides the damage (`drive_car.gd`, `breakage.gd`, `impact.gd`): what stands fast most, another vehicle by weight, what breaks a small share, a person next to nothing. A blow counts once, by how fast the two come together; leaning on each other is no new blow.
- What is solid of a vehicle: hulls in `assets/ready/vehicles/hulls.json`, cut from its model by `tests/hulls.gd`. Run that again after every change of a vehicle model. The driven
  one begins 30 cm above the road, for the kerbs. Bots `smash` (walls, people, rolling on, bonnet, fences) and `smash_car`, `_truck`, `_motorbike`, `_tuktuk`, `_sport`, `_bus` (into every kind of parked vehicle) test it.
