# Phase 1 plan: the modern world

Status: step 1 of 8 is built and waiting for your check. The four rewritten missions from step 6 were done early,
because the new places needed them.

## Roadmap

Phases 2 to 6 are planned in PHASES_2_TO_6_PLAN.md.

1. **Modern world** (this plan)
2. Movement and worship: new skeleton, full wudu and namaz animation
3. Mizan consequences
4. Adult tone, with childhood as a short prologue
5. Youth (14-17)
6. Adulthood (18-44)
7. Old age and departure
8. Final graphics, sound and performance

## Goal

The story that exists today plays from birth to the childhood review in a modern city
neighbourhood, with nothing of the desert left.

## The place

A fictional city in a Muslim-majority country. No real city, flag or brand is used.
The area grows from about 40 x 40 m to about 70 x 70 m.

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

- Cars drive only on an outer road behind a barrier, so the player cannot be hit.
- Six to eight passers-by walk fixed routes, so the street does not feel empty.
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
2. **Streets and sky.** Roads, pavements, lights, cars, skyline, city haze and city sound.
3. **Masjid and wudu area.**
4. **Home interior**, using the free Kenney furniture already in the project, recoloured to match.
5. **Shop, water station and park**, with cats, a road worker and passers-by.
6. **Story.** The missions and text above, and modern clothing colours for the family.
7. **Menu and birth scene** in the new setting.
8. **Testing and clean-up.** Remove unused desert code (git keeps a copy), update the docs.
   **Check with you:** you play it and tell me what feels wrong.

## Technical notes

- `scripts/world/desert_world.gd` is replaced by a short `city_world.gd` for the layout, with
  separate files for streets, masjid, home, and shop and park.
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
- New checks pass: walking into the home, shop and masjid, and not leaving the map.
- A save from the current version loads and continues.
- No desert references remain on screen, except the aqeeqah sheep.
- It holds about 60 frames per second at 1080p on this computer.
- You have played it and are happy with it.

## Not in this phase

- Wudu and namaz animation (phase 2). They look the same as now, in the new places.
- Consequences (phase 3) and more mature writing (phase 4). New text here is only what the setting needs.
- Realistic textures, detailed characters and new clothing models (phase 8).

## Risks

- **The camera indoors.** It can clip through walls in small rooms. The home gets generous rooms and a
  closer indoor camera.
- **Speed.** A city has far more objects than a desert. Windows and repeated parts are drawn in batches,
  and frame rate is measured from step 2 onwards.
- **Furniture style.** If the Kenney pieces do not match, I will build simple ones instead.

## Progress notes

- **Step 1, 26 December 2026.** Built and committed. All five bots pass. 375 to 405 frames per second at 1080p.
  The indoor camera was checked in the home, shop and masjid. The layout is waiting for the user's approval.
