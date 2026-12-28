# Phase 1 plan: the modern world

**Status, 28 December 2026:** built, kept as a record. Where the project stands: `PROJECT_ONE_PAGER.txt`.

Note: later phases were renumbered on 26 December 2026. Numbers above 2 in this file follow the old plan.

Status: steps 1 to 13 of 13 are built. On 26 December 2026 the user asked for much more: a detailed home, walking
people, a bigger map, proper traffic, vehicles to use, and clothes to change. Steps 4 to 13 are new or reordered and
were approved the same day, to be built in one go.

## Roadmap

This is the old list. The current one is in PHASES_3_TO_13_PLAN.md.

1. **Modern world** (this plan)
2. Characters, actions and worship: new character models, more actions, full wudu and namaz
3. Mizan consequences
4. Adult tone and voices, with childhood as a short prologue
5. Youth (14-17)
6. Adulthood (18-44)
7. Old age and departure
8. Final graphics, sound and performance

## Goal

The story that exists today plays from birth to the childhood review in a modern city
neighbourhood, with nothing of the desert left.

## The place

A fictional city in a Muslim-majority country. No real city, flag or brand is used.
The area is about 70 x 70 m today. Step 6 makes it about 220 x 220 m.

| Area | What is there | Replaces |
|---|---|---|
| Home | Ground-floor flat you can walk into: living room, kitchen, bedroom, prayer corner. Flats above. | Clay house |
| Masjid | Modern building with glass, dome and minaret, carpeted hall, shoe racks | Old masjid |
| Wudu area | Row of taps with seats beside the masjid entrance | Fountain |
| Grocery shop | Lit shopfront, shelves, counter, drinks fridge | Market stall |
| Water station | Public drinking-water refill point | Well |
| Park | Grass, trees, benches, playground, a corner for street cats | Animal pen and camels |
| Streets | Roads, pavements, crossings, parked cars, street lights, signs | Sand and dunes |
| Backdrop | Apartment blocks and a skyline, lit at night | Desert horizon |

- Until step 7, cars drive only on an outer road behind a barrier. After it they use every main road.
- The qibla direction stays the same, so prayer rows keep working.

## Story changes

Four of the ten missions are rewritten (done). Number of steps and points stay the same.

| Desert version | City version |
|---|---|
| Return Yusuf's wooden camel | Return the model car his father sent from abroad, found in the park |
| Fetch water from the well | Fill the drinking-water bottle at the station for Mother |
| Feed the sheep and goats | Feed the street cats: get food from the shop, fill their bowl |
| Water the camels with Father | Father asks you to take cold water to a road worker in the heat |

Smaller text changes:
- Grandfather's groceries come from the shop, and the charity family lost their home in a fire.
- The merchant's dates sit on the shop counter. The broken flower pot is blamed on a cat.
- Family homes become a teacher's, a shopkeeper's and a bus driver's. Bonuses stay the same.
- Family dialogue, the menu text and place names lose their desert references.
- The aqeeqah scene keeps its sheep, because that is part of the sunnah.

## Screens

The game should look like a modern story game, not a page of boxes.

- **Dialogue and choices** sit in the subtitle area at the bottom, on a soft transparent shade. The world stays
  visible and alive behind them. No box in the middle of the screen.
- **Smaller text** for subtitles, prayer lines, messages and the HUD.
- **Minimap** in the bottom left. It turns with the camera and shows roads, buildings, rooms, people, goals and the
  qibla. It zooms in indoors. The time and the five prayers sit above it.
- **Goals** in the top right show only the most important ones. Tab shows all of them.
- Only the pause menu and the life review use a panel.

## Doors and things to use

- **Doors** open and close: hinged at home, glass at the masjid, sliding at the shop.
- **Objects** in each place can be used: lights, television, fridge, sink, wardrobe, desk, bookshelf, sofa, shop
  drinks and shelves, shoe rack, Qur'an shelf, swings.
- They are listed in data, so later places add more without new code. A mission always comes before an object
  when both are in reach.
- Every new building in later steps and phases gets working doors and a few objects.

## The bigger, living city (added 26 December 2026)

**Home**
- Fridge with a lit inside, shelves and food. Television with a moving picture and channels to change.
- Real furniture from the 140 free models already in the project: sofa, tables, beds, kitchen units, lamps, rugs, plants.
- A bathroom with a basin, so wudu can be made at home. Curtains, family pictures, a clock that shows the game time.

**People**
- 25 to 30 people walk the streets, wait at crossings, sit on benches, shop, and go to the masjid at the adhan.
- They differ in age, height, build, skin, hair, beard, headwear and clothes. Several outfits each for men and women.
- They walk around the player and each other, look when greeted, and answer.
- Family members follow a simple day instead of standing in one place.

**Map**
- About nine times the area of today, in districts: home quarter, main masjid, market street, a second housing
  quarter, a large park with a football pitch, a clinic, a fuel station, and the plots for the school and shopping street.
- Alleys, small yards and a riverside path, so walking is interesting and not only longer.
- The minimap gets a full-screen version with place names.

**Traffic**
- Cars drive on every main road, keep their lane and distance, turn at junctions and obey traffic lights.
- They stop for people on crossings and for the player. A child is never shown being hurt: cars brake and hoot.

**Vehicles you can use**
- Bicycle: from childhood. City bus: get on, ride and get off at stops. Passenger in Father's car.
- Car: enter, drive, park and get out. In the story it opens at 18.
- **Explore mode** in the main menu: walk or drive the whole city as an adult, with no story and no save, so driving
  can be enjoyed now.

**Clothes**
- Take the cap off and put it on with one key. Change outfits at the wardrobe: everyday, thobe or abaya, school, Eid, sleepwear.
- Clothes are saved and people sometimes remark on them. Prayer asks for proper covering first.
- These use the present character models. Phase 2 brings new models, and the wardrobe carries over.

## Preparing for later phases

Small pieces of groundwork that would be costly to add later. The player will not notice them.

- **Life stages in data.** Ages, days, title cards, people and the player model are read from data.
- **Save version.** Each save records its version, so later phases can convert it.
- **Deed memory.** Each choice is saved with a fixed id and who it affected, not only its display text.
- **Indoor areas.** The way of entering the home is reused for the school and workplaces.
- **Space on the map** is reserved for the school and the shopping street in phase 5.

## Order of work

Each step leaves the game playable and gets its own git commit.

1. **Groundwork and layout. Built.** The preparation above, then plain blocks for streets, buildings and all
   mission places. **Check with you:** screenshots of the layout before any detail is added.
2. **Screens, minimap, doors and objects. Built.** Everything in the two sections above, with plain shapes for the objects.
   **Check with you:** screenshots of the new screens.
3. **Streets and sky. Built.** Roads, pavements, lights, cars, skyline, city haze and city sound.
4. **Home, properly furnished.** Built. Everything under Home above. **Check with you.**
5. **Walking people** Built. with different looks, and the family's daily routine. **Check with you.**
6. **Bigger map** Built. with its districts and the full-screen map. **Check with you:** the layout first, then the detail.
7. **Traffic on every main road,** Built. with lights, crossings and safe braking.
8. **Vehicles you can use,** Built. and Explore mode. **Check with you.**
9. **Clothes and wardrobe.** Built.
10. **Masjid and wudu area:** Built. mihrab, minbar, women's area, shoe racks, and a detailed place for wudu.
11. **Shop, water station, park and market,** Built. with cats, football and small errands that pay coins.
12. **Story, menu and birth scene** Built. in the new setting and screen style.
13. **Testing and clean-up.** Built. Remove unused desert code (git keeps a copy), update the docs.
    **Check with you:** you play it and tell me what feels wrong.

## Technical notes

- `scripts/world/desert_world.gd` is replaced by a short `city_world.gd` for the layout, with
  separate files for streets, masjid, home, and shop and park.
- Doors are `scripts/world/door.gd`. Objects are listed in `data/props.json`, built in `scripts/world/fittings.gd` and
  run by `scripts/props.gd`. The minimap is `scripts/ui/minimap.gd`.
- The world keeps moving during dialogue. Only the player and the clock stop.
- Missions find places by id in `places`. Ids change to match: `fountain` to `wudu_area`, `well` to
  `water_station`, `stall` to `shop`, `trough` to `cat_bowl`, `hay` to `cat_food`, `camel` to `worker`.
  `courtyard.gd`, `CHAPTERS.json` and the tests change together.
- Mission ids and step counts stay, so existing saves still load. A save made while carrying hay or a
  bucket needs a small conversion.
- `day_light.gd` keeps its timing and gets city sky colours. Street lamps reuse the lantern switch.
- `courtyard.tscn` loses its old walls, benches and bins where they clash with the new layout.

## Finished when

- Childhood plays start to finish as a boy and as a girl, with every mission completable.
- The existing bots pass (good, bad, walk, save, start), updated for the new places.
- New checks pass: opening doors, walking into the home, shop and masjid, using every object, not leaving the map, traffic never touching a person, and every vehicle being usable.
- A save from the current version loads and continues.
- No desert references remain on screen, except the aqeeqah sheep.
- It holds about 60 frames per second at 1080p on this computer.
- You have played it and are happy with it.

## Not in this phase

- Wudu and namaz animation, new character models, and the fuller set of actions including defending yourself (phase 2).
- Spoken voices (phase 4). People in step 5 speak in subtitles.
- Consequences (phase 3) and more mature writing (phase 4). New text here is only what the setting needs.
- Realistic textures and lighting (phase 8).

## Risks

- **The camera indoors.** It can clip through walls in small rooms. The home gets generous rooms and a
  closer indoor camera.
- **Speed.** A city has far more objects than a desert. Windows and repeated parts are drawn in batches,
  and frame rate is measured from step 3 onwards.
- **Size.** This phase is now much larger than first planned. Each step stays playable, so we can stop or reorder at any point.
- **Many people and cars.** Those far away are simplified or paused. Frame rate is measured in steps 5, 6, 7 and 13.
- **Old saves.** The bigger map keeps today's places where they are, so saves and missions still work.
- **Furniture style.** If the Kenney pieces do not match, they are recoloured or replaced with simple ones.

## Progress notes

- **Step 1, 26 December 2026.** Built and committed. All five bots pass. 375 to 405 frames per second at 1080p.
  The indoor camera was checked in the home, shop and masjid. The user approved it by moving on, and asked for the screens, minimap, doors and objects.
- **Step 2, 26 December 2026.** Built: subtitle dialogue, smaller text, minimap, 4 doors and 17 usable objects.
  All six bots pass. 328 to 404 frames per second at 1080p. Changes from the plan: a choice starts with no answer
  selected, so a second press of E cannot pick by accident. The title menu keeps its old style until the menu step (now step 12).
  The user approved it by asking for step 3.
- **Step 3, 26 December 2026.** Built: paving and asphalt, kerbs, signs, bus stop, new cars, 14 moving vehicles,
  skyline, lit windows, city sky and city sound. All six bots pass. 311 to 425 frames per second at 1080p, slowest
  1% at 230 or more. Traffic stays on the outer road, behind a rail, so no car can reach the player. The sound has
  not been listened to by a person yet.
  The user did not object to it, but asked for traffic on all roads, more people and a bigger map. See above.
- **Step 4, 26 December 2026.** Built: hollow fridge and wardrobe with things inside, a television with four channels,
  furniture from the Kenney kit, a bathroom with a basin for wudu, windows, a clock that keeps game time. 47 files
  were copied to assets/ready/furniture. All six bots pass, and every object and door is reached and used by the
  objects bot. A save from this version (v2) is now a test fixture.
- **Step 6, 26 December 2026.** Built: a grid of five by five main roads, 16 blocks, about 190 by 195 m to walk.
  Districts: Garden Street flats, clinic, fuel station, school plot, East Side shops (shutters down until phase 5),
  small houses, market, City Park with football pitch and pond, library, river flats and riverside. Only their
  outsides are built. Still pieces are joined by material and by tile to keep drawing cheap. Steps 6 and 7 were built
  before step 5, because people need the pavements and crossings.
- **Step 7, 26 December 2026.** Built: right-hand lanes on every road, turns, lights that let one road go at a time
  and then people, cars that keep their distance, never block a junction and stop for the player. The closed street by
  the road works has no traffic. A seventh test bot, city, watches 50 seconds of traffic: no overlap, nobody enters on
  red, all 6 test cars stopped. The bots now use Godot's fixed clock, so all seven finish in about 35 seconds. Frame
  rate at 1080p: average 206 to 261, slowest 1% never under 124.
- **Step 5, 26 December 2026.** Built: pavements.gd finds the way over pavements and crossings, walker.gd moves
  anyone, crowd.gd runs the strangers. 12 kinds of people differ in skin, hair, beard, headwear, thobe, abaya, scarf,
  bag, height and build. They wait for the lights, pass on the right, answer a salam in words that fit them, and those
  near the masjid walk there after the adhan and pray together. Mother, Father, Grandfather, Yusuf and the road worker
  follow a day, and stay put while a mission needs them. New bots: people and paths. Faces and bodies still come from
  the four simple models until phase 2.
- **Step 8, 26 December 2026.** Built: rides.gd and drive_car.gd. The bicycle stays outside buildings and is home
  again each morning. The bus and lifts drive through real traffic, and E skips the ride. The car brakes by itself for
  people, so nobody can be run over. Children cannot drive. Tested by the bots rides and drive.
- **Step 9, 26 December 2026.** Built: data/outfits.json, clothes.gd. Clothes are saved, so saves are now version 3,
  and version 1 and 2 saves still open. A girl can take her scarf off at home only, and it goes on by itself at the
  door and for prayer. Tested by the bot clothes.
- **Step 10, 26 December 2026.** Built: masjid.gd (mihrab, minbar, carved screen for the women's area, chandelier,
  writing, prayer times, shoe racks, minaret) and wudu.gd. Men's and women's taps are screened from each other. Wudu
  takes about 15 seconds, and E moves on sooner. The words said after wudu and the verse on the wall need checking.
- **Step 11, 26 December 2026.** Built: shops.gd, cat.gd, football.gd, errands.gd. Eight new objects. The shopkeeper
  gives one errand a day for 2 or 3 coins. Boys in City Park play football and pass to you. Doors now step aside for a
  person standing in the doorway. Tested by the bot life.
- **Step 12, 26 December 2026.** Built: menu on the pavement facing the masjid, without a box behind the text. Birth
  in a clinic room with the city outside the window. Story text no longer mentions wells, stalls or merchants. The
  merchant and shepherd homes are now a shopkeeper's and a bus driver's, with the same ids.
- **Step 13, 26 December 2026.** Removed desert_world.gd, animal.gd and the desert sky and sand shaders (still in
  git). Added a version 3 test save. Up to 12 people now come to the masjid, and latecomers join the row. 13 bots, 0
  failures. 207 to 239 frames per second on average at 1080p, slowest 1% at 90 or more. Not yet played by the user.
