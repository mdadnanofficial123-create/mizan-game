# Plan for phases 3 to 13: open world first

**Status, 28 December 2026:** phases 1 to 5B built, 6A half (theft, grappling, weapons; no police, court, prison). All further phases wait: first the foundations are talked over (`TASK_QUEUE.md`, top; `JOURNEY.md`).

Status: approved by the user on 26 December 2026. Phases 3 to 5 are built, and so is the batch 5B from the
user's playtest. Phase 6A (crime and justice) was added on 26 December 2026 and comes next. Phases 6B and 7, and then 6, follow without stopping, each pushed when it
passes its tests. Phases 8 and later still need approval.
Replaces the old order of phases 3 to 8. The full design is in `GAME_DESIGN.md`. Story details are in `STORY_NOTES.md`.

## The order, and why

| Phase | Name | Why here |
|---|---|---|
| 1 | Modern world | Built |
| 2 | Characters, actions and worship | Built |
| 3 | Core mechanics | Everything later costs energy, time, money or space in a bag |
| 4 | Bigger map and vehicles | Work, encounters and activities need places and roads |
| 5 | Living streets and random encounters | Fills the map with reasons to stop |
| 5B | Playtest batch: body, homes, trains, airport | Built. Asked for by the user after playing |
| 6A | Crime, police and justice; detailed vehicles | Asked for by the user after playing. Wrongs need a full answer |
| 6B | Shops, looks and real goods | Asked for by the user after playing |
| 7 | Activities, sport and investigations | Rests on skills, vehicles, items and encounters |
| 6 | Work, trade and factions | Moved behind phase 7 by the user: open world first |
| 8 | The Mizan engine | Can weigh a life only when there is much to do right or wrong |
| 9 | Home, family and calendar | Uses money, needs, trust and the city together |
| 10 | Dialogue, voices, childhood and youth | Story begins on a finished open world |
| 11 | Adulthood and pilgrimage | Needs work, marriage, debts and travel |
| 12 | Elderhood, departure and lineage | Needs a whole life behind it |
| 13 | Final graphics, sound and release | Last, so nothing is polished twice |

**Open-world block: phases 3 to 9. Story block: phases 10 to 12.** No new chapters or main missions are written before
phase 10. The childhood that exists stays playable and tested.

**Where you play until then:** Explore mode becomes **Open city**, an adult life with its own save. Mechanics
that suit a child also work in childhood.

**Written down from the start:** phase 3 begins recording each act with its axis, who was affected and who saw it. Phase 8 can then
use it without rebuilding earlier phases.

## Phase 3: core mechanics

**Built on 26 December 2026.** Different from the plan: wind, grass, falling leaves, rain, wet streets and river water were added at
the user's wish, and weather came here from phase 5. Bills, debts and more phone apps wait for phase 6, which gives them a use.
Pushing works on loose things only, not on furniture. In childhood the needs, bag and shops stay off.

**Goal:** a normal day has choices, because energy, time, money and space are limited.

1. Open city mode with its own save slot, and a clock that slows in talks and near the end of a prayer time.
2. Energy, hunger, thirst, stress and temper, with quiet signs instead of many bars. Sleep, naps and missed prayers.
3. Inventory: pockets, bag, storage at home, weight, using, giving, dropping, and food that spoils.
4. Money and shops: buy, sell, haggle, wrong change, bills, and a record of where money came from.
5. Fridge and cooking, with ten first recipes and effects.
6. Phone and journal: messages, map, camera, leads, promises and debts.
7. Skills that grow by doing, and hands-on repair tasks.
8. Climbing low walls and ladders, swimming, and carrying or pushing together.
9. The record of deeds by axis, tests, frame rate and documents.

**You can then:** live a day as an adult: sleep, eat, shop, cook, repair, keep promises, and run short of time.

## Phase 4: bigger map and vehicles

**Built on 26 December 2026.** Different from the plan: the map is not loaded in parts. Far buildings are hidden, and far cars,
lights and people rest, which was enough. The bicycle keeps its simple handling. There is no charging and no highway.
Added at the user's wish: the causes of lag were measured and removed, all sound was replaced by recordings, and
a new layer makes every movement flow.

**Goal:** driving somewhere is enjoyable, and there is somewhere to go.

1. Loading the map in parts, so that it can grow without losing speed.
2. Old Quarter and Grand Bazaar, with rooftops, lanes and shops to enter.
3. Downtown and suburbs, with bank, clinic, library, school, barber and cafes to enter.
4. Dockyard, industrial belt, highways and countryside with farms and hills.
5. Vehicle handling: grip, weight, brakes, damage, rain and mud, for bicycle, motorbike, car and van.
6. Fuel or charging, tyre wear, garage, repair, paint, upgrades, buying and selling, parking.
7. Traffic rules, police stops, fines, and quiet near the masjid.
8. Taxi and bus travel between districts, map with your own marks, viewpoints, tests and frame rate.

**You can then:** buy a vehicle, look after it and explore seven kinds of place.

## Phase 5: living streets and random encounters

**Built on 26 December 2026.** 45 encounters instead of 40. Different from the plan: people have a home district, a job and
friends on paper and in what they say, and walk there morning and evening, but have no room of their own to enter. Wrongs
nobody saw stay with the player and do not become rumours.

**Goal:** no two trips across the city are the same.

1. The event director: place, hour, weather, history, quiet stretches and no early repeats.
2. Weather, and how it changes roads, crowds and prices.
3. People with their own homes, jobs, friends and routes, who pass on news.
4. The first twenty encounters on roads and streets.
5. Twenty more in markets, homes, on the phone and in the countryside.
6. Witnesses, cameras and rumours. Trust changes prices, greetings and help.
7. Good works: food bank, first aid, blood donation, trees, visiting the sick.
8. Tests that run every encounter through every way out.

**You can then:** roam without a goal and come home with a story.

## Phase 5B: what the user asked for after playing

**Built on 26 December 2026.** Added as separate modules in `scripts/systems/`, so that one can change without breaking another.

- Walking, running, wudu at taps of any height, slipping in rain, falls, ladders and low walls, swimming, cycling, phone in the hand.
- Health and stamina on screen, health bars over people who are hurt, bruises and blood that can be washed off, and death of adults.
- Fighting with punches, blocks and dodges, and a training corner.
- Vehicles hit and run over people. They dent, smoke and burn. Eating and drinking are acted out.
- 16 homes that can be entered by invitation or by force, a walk-in hospital and five more bazaar shops.
- A ring railway with seven stations, two trains and a crossing. An airport with a passenger plane, a sightseeing flight and flying
  lessons. Two boats. Scooter, quad bike, three-wheeler, box truck and sports car.

Different from what may be expected: family and people of the story can be badly hurt but do not die. A person who was killed is
replaced by somebody new after three days. The trains and planes run only in the open city.

## Phase 6A: crime, police and justice

Status: steps 1 to 3 are built and tested by the `brawl` bot. Steps 4 to 8 are not started. Food is taken from a shop's
list, not yet picked off the stall by hand, and the driver's fall was tested but not looked at in pictures.

**Goal:** a wrong has a full answer that you see and play, and does not end in a line of text.

1. Stealing: cars from the street (with or without a driver), umbrellas, food and other things from stalls and people.
2. Grappling: hold, punch while holding, throw, choke, and break free. The other person can do it too.
3. Things as weapons: walking stick, umbrella, bat, pan, bottle and what lies about.
4. Police: officers on foot, police cars with lights, people who raise their hands or run, and searches.
5. Chases on foot and by car, giving up, hand cuffs, and the ride to the station.
6. Court as an acted scene in a real courtroom, and prison with days to live through: cell, yard, work, prayer, visits.
7. More detailed vehicles, and a view from the driver's seat with wheel, dials and mirrors.
8. A player for short acted scenes, tests and documents.

**You can then:** do wrong, run, be caught, stand before a judge, serve the time and come out to face people.

### Added by the user on 26 December 2026, after more playing

- [x] The phone looks like a phone, the bag like a bag and the journal like a book.
- [x] The arrow for the player on the map points the right way, also inside vehicles. Route guidance like a GPS.
- [x] Every vehicle can be used, planes included.
- [x] Meters for tiredness and the other needs on the screen, and they change how the game plays. A line of text is not enough.
- [x] Fat and muscle change with food, water and exercise, and the body shows it.
- [x] Fences, steel fences, poles and traffic signs can be broken (27 December 2026, by the player's vehicles; the big boards on the footbridge stay).
- [x] Esc opens a short pause menu, and all settings move to a settings menu of their own.
- [x] Control mapping: every key can be changed in the settings.
- [x] Content options that can be turned on and off, such as whether people can be killed and animals hit.
  Hurting children is not an option: a child is never hurt, whatever the settings (user, earlier: "Let children not be hurt").
- [x] Many more buildings can be entered and used: hospitals, police stations, a madrasa and different shops.
  Every building has a way in. 91 of them share three insides (stairwell, courtyard house, tower lobby).
- [ ] Gyms with equipment to train on, which builds muscle. A fighting ring for boxing and grappling as a side activity.
- [ ] People talk with each other, and come up to the player to talk on their own.

Reported in a later message on the same day. Bugs first, right after the buildings:

- [x] Bug: a vehicle in deep water floats and still drives. It should flood, stall and sink, and the player can drown in it.
- [x] Bug: planes shake too much.
- [x] Bug: buildings and people pop in and out. They should fade with distance, with a proper draw distance.
- [x] A big blast, such as a plane or a vehicle exploding close by, kills the player at once. The health system is too lenient.
  (User. This replaces the earlier rule that the player never dies and only faints.)
- [ ] Low fences and walls can be climbed, with a proper animation.
- [ ] Rest or sleep in the shade of a tree or on a bench.
- [ ] The edge of the map looks natural, for example open water that goes on, instead of a visible end.
- [ ] The world is much bigger and more realistic. Planned together with the map edge and the draw distance.
  User, 27 December 2026: a blend of places that differ, from a centre with skyscrapers and neon lights to forest and desert, with curved
  roads. Layout approved by the user on 27 December 2026; details in `BIGGER_WORLD_PLAN.md`. All of it is
  modelled in Blender: buildings for each kind of place, roads, alleys, pavements, poles, signs and animals. A separate small map of Mecca is laid
  out at the same time and used in the pilgrimage phase (11).
- [ ] The map and the minimap get a realistic design: drawn roads, water, parks and building shapes, not plain boxes.

Added in the next message, to be done right after the draw distance:

- [ ] Any object can be picked up, or snatched from the hands of other people (umbrella, stick, bag, phone, food).
- [ ] Every object has a model and a use: as a weapon, as a tool, or to eat and drink.
- [ ] Shops look full. The shopkeeper moves: takes the thing, wraps it, hands it over, and takes the money. You see both.
- [ ] Being caught stealing gives real choices that are played out: run and be chased, give it back, pay, talk, fight.

Added after that. Textures start now, directly after the draw distance:

- [ ] Better graphics, little by little: textures for a few surfaces at a time (roads, walls, ground first), frame rate measured
  after every batch, and made faster before more is added.
  First batch done: 13 textures of our own (tools/make_textures.py) on walls, roofs, floors, roads and lawns.
- [ ] Real shapes, not blocks with pictures on them (User): buildings with frames, ledges, balconies and soft edges, trees with
  branches and leaves, thick natural grass, objects with more detail. Group by group, with the frame rate measured, and
  simpler versions far away. Done: trees, grass, windows, building shapes, bridges, soft edges. Furniture and equipment too. Open: market stalls, garage, goods, vehicles.
- [x] A good mix of building shapes, not one block with other balconies and ledges (User): L and U shapes, stepped towers,
  round corners, courtyards, domes, arcades, pitched and flat roofs.
- [x] A detailed overbridge (User). Three over roads, and the footbridge over the river is open.
- [x] Detailed furniture and interior decoration in homes, shops and halls (User). All of it is solid, checked by `tests/solid.gd`.
- [ ] Closer to present-day graphics (User, 26 December 2026: "way behind", and realistic characters and mocap are needed).
  In this order, each measured and shown to the user:
  1. Light: bounced light, reflections, better shadows and tone. Needs no files. Done: bounced light on screen, reflections, camera tone, warm rooms.
  2. Photographed surfaces (brick, plaster, wood, cloth, ground) instead of self-made ones. Needs files, user approves first.
  3. Realistic people on a proper human base, with our clothes and choices kept. Needs files, user approves first.
  4. Mocap for walking, running, sitting, talking, fighting, falling. Prayer and wudu stay hand-made until checked by a
     person of knowledge, or are recorded with one. Needs files, user approves first.
  5. Realistic buildings and vehicles as ready-made or AI-made assets, not drawn by code (User, 26 December 2026). Code only
     places them and adds doors, rooms, collision and window light. Nothing may cost money. AI-made models are fine if a
     free tool runs on the user's computer or its free licence allows use in a game.
  6. Vehicles and bicycles in detail, with collision that follows their shape instead of one plain box (User).
  Nothing is downloaded yet: the user wants points 2 to 5 planned for later (26 December 2026). First batch when it starts, about
  640 MB: Microsoft Rocketbox (MIT, keep the notice): 4 people, 115 preview pictures, 24 animations. Poly Haven (CC0): 12
  surfaces, modular_urban_apartments_facade, a shutter door and window. Tried in one street and one room first. Until then
  new work keeps looks apart from rules, so that a model can be swapped without touching the game. Open: modest clothes
  (hijab, thobe), prayer and wudu movements, vehicles.
  Can wait for phase 13: faces that act in close-up, hair strands, cloth that moves by itself.
- [ ] Before drawing the bigger map, study the maps of GTA, Assassin's Creed and Red Dead Redemption online, for
  inspiration only (User).
- [ ] When the map grows (User): curved roads, bends, winding alleys and uneven blocks as in a real city, not a grid.
  Shops spread through the neighbourhoods, not all in one place. Shops with their own icons on the map, and a legend.
- [ ] Voices for people and their dialogue (first version done with the voices of the computer, `scripts/speech.gd`), then the adhan and the prayers. The adhan and the Qur'an are never spoken by a computer
  voice. They need real recordings that may be used, and the user sees every file before it is downloaded.

## Phase 6B: shops, looks and real goods

**Goal:** everything you can buy is a thing you can see, and your looks can change through life.

1. A barber: hair, beard and colour, cut while you sit in the chair.
2. Clothing shops with a mirror: single pieces and colours, worn at once or taken home.
3. A mutton shop with cuts on hooks and a counter, halal and clean, and what a bad butcher does.
4. A model of its own for every fruit, dish and item, on shelves, in the hand and in the bag.
5. Fast swimming with Shift, which costs breath.
6. Tests and documents.

## Phase 7: activities, sport and investigations

**Goal:** many things to do for their own sake.

1. Football matches and a tournament, cycling races, and better wrestling and running.
2. Archery with wind and range, horse riding with trails, and more animals: horses, sheep, goats, dogs, birds, camels.
3. Fishing, camping, stargazing, kites, photography and table games.
4. Discovery: inscriptions, journals, viewpoints and hidden charity boxes.
5. Investigations with clues, testimony and a judgement that can be wrong.
6. Three long mysteries: the false charity, the bad food, the disputed house.
7. Qur'an circle, library, gardening and a cat of your own.
8. Jumu'ah with a khutbah acted out and a full masjid. Reading the Qur'an and other books in the hand, with a close view of the page
   so that the player can read too.
9. Rewards that lead back into skills, home, trust and factions, then tests.

**You can then:** spend an evening on one hobby, or follow a mystery for a week.

## Phase 6: work, trade and factions (after phase 7)

Moved behind phase 7 by the user on 26 December 2026: the open world comes first. The number stays, so older notes remain right.

**Goal:** several honest ways to earn, and dishonest ones that are truly tempting.

1. Job board and short jobs: courier, taxi, shop, kitchen, garage, farm, dock night shift.
2. Contracts with deadlines, fragile goods, escorts and time trials.
3. Prices that move with supply and news, buying low and selling high, and licences.
4. Five factions with standing, favours, conflicts and doors that open or close.
5. Bank, rent, bills, tax, debt, and interest loans beside lawful ones.
6. The shadow network: fast cash, forged papers, and the difficulty of leaving.
7. Your own stall, then a business with staff who must be paid.
8. Tests for each way of earning, balance and documents.

**You can then:** build a living as a driver, trader, mechanic, cook or something worse.

## Phase 8: the Mizan engine

**Goal:** you feel which way a life leans without reading a number.

1. The five axes drawn from everything recorded since phase 3.
2. The scale symbol, and inside signs in posture, sound, sleep and prayer focus.
3. Signs around you: greetings, doors, invitations, silence. Private wrongs never reach people who cannot know.
4. The ledger of people's rights, with justice, claims and choices that return years later.
5. Temptation that grows with fatigue, anger, greed and screens.
6. Tawbah as a quest: recognise, stop, give back, live with the memory.
7. Fiqh switches for each disputed matter, and the reflection that explains.
8. Two test lives, one good and one bad, that can both turn around.

## Phase 9: home, family and calendar

**Goal:** a year has a shape, and somebody waits for you at home.

1. Civil and Hijri calendars, with Jumu'ah each week.
2. Your own home: rent or buy, furnish, host guests, keep a budget.
3. Friendship, courtship within its limits, nikah and walimah.
4. Married life: shared plans, arguments, listening, trust.
5. Children who copy your habits, and parents who grow old.
6. Ramadan with suhoor, fasting, iftar and taraweeh, then Eid al-Fitr.
7. Dhul Hijjah, choosing and sharing the qurbani, and Eid al-Adha.
8. A full tested year, married and single.

## Phase 10: dialogue, voices, childhood and youth

The open world is complete. Now the chapters are refined.

1. Writing rules for adults, one rewritten mission first, for the user to check.
2. Personality and dialogue for every named character, and types for passers-by.
3. Voices: temporary ones, then one family member to check, then all.
4. Childhood as a short prologue, with the broken window story.
5. Youth: school, bicycle crews, wagers against honest work, the rival friend, the parent's scare.
6. Older saves continue. Birth to 17 is tested as a boy and a girl.

## Phase 11: adulthood and pilgrimage

1. Career paths that grow out of phase 6.
2. The Partner's Ledger. 3. The Inheritance Split. 4. The Pilgrimage Call: savings, debts and permits.
5. Umrah and Hajj as a separate journey, reviewed by a person of knowledge.
6. Hardcore mode, and birth to 44 tested on each path.

## Phase 12: elderhood, departure and lineage

1. An older body, hikmah in dialogue, and mentoring.
2. Estranged children, an old rival, debts and forgiveness.
3. Waqf: clinic, library, well or masjid wing that changes the city.
4. The will, the last days, the janazah and who comes to it.
5. The ledger and the reflection.
6. Lineage: play as your child in the city you left behind.

## Phase 13: final graphics, sound and release

Materials, lighting, animation, final voices and sounds, controller, comfort settings, photo mode, graphics settings,
performance on weaker computers, a full religious review, and tests with people who have never seen the game.

## How each phase works

1. I explain the phase and the user approves it.
2. It is built in small steps. Bots replay the whole game after each one, and every step is committed and pushed.
3. The user plays it. We fix what feels wrong and correct the next plan.

A phase is finished when its bots pass, older saves open, the frame rate stays above 60 on the main computer, and the user has played it.

## Things to watch

| Risk | How we handle it |
|---|---|
| Too much to build | Each phase is playable alone, and we can stop or reorder after any of them |
| Many shallow features | A feature must connect to at least two others, or it waits |
| Chores instead of play | Needs create choices, not constant refilling. They can be made gentler |
| A large map with nothing in it | Places are filled in phases 4 and 5 before more land is added |
| Slow frame rate | The map is loaded in parts before it grows |
| Mistakes in religious content | Review after phases 8, 9, 10, 11 and 12, as well as before release |

## Decisions for the user

The suggestion is used unless the user says otherwise.

| Before phase | Question | Suggestion |
|---|---|---|
| 3 | Play the open world as an adult first? | Yes, in Open city with its own save |
| 3 | How strict are hunger and tiredness? | Moderate, with a gentler setting |
| 4 | Countryside with desert? | Farmland and dry hills, because the first wish was no desert |
| 8 | May low barakah cause illness or breakdowns? | No. It changes how far money and food stretch |
| 8 | Is the Deen number hidden until the end? | Yes |
| 10 | Where do final voices come from? | Decide after hearing temporary ones |
| 11 | Is Hajj playable? | Yes, as a guided journey |
