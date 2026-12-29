# What is not built in Blender yet

**Status, 28 December 2026, after push 3:** cats, ducks, washing, umbrella, wardrobe and fridge are built. Wanted by the contracts next: side stand of the motorbike as a part of its own, an umbrella with ribs that fold (today it is only made wider). Nothing is begun before the user chooses the way ahead.

Rule (user, 27 December 2026): every asset is modelled in high quality in Blender, made of separate named parts that others can use again, with real weight,
material and collision. This list was read out of the code on 27 December 2026: every function that still puts a thing together from simple shapes.
Already from Blender: vehicles and their parts, people, plants, street furniture, planes and boats, bays of houses, most furniture (`indoor.blend`), parachute.

Each part gets its own real material (user, 27 December 2026): a market stall has a wooden base and a roof of thick cloth, so the wood is hard, heavy and
splinters, and the cloth hangs, gives way and tears. **Breakage comes on top of that** as the last step of every batch: wood splinters, glass shatters, metal
bends, cloth tears, by where and how hard it was hit. The assets that are already from Blender get the same: material of each part, weight, better breaking.

Order: what one holds and touches first, then what stands in rooms, then what belongs to buildings. Each batch: script in `tools/blender`, picture, weight and
material, solid shape (`tests/solids.gd`, `tests/properties.gd`), then the code version goes.

**Next (user, 27 December 2026): about 100 different small real-world things for stalls and shop interiors, each in several varieties,** from Blender with real
material and weight per part and a collision shape as tight as what is seen. The collisions of everything that was made before are perfected too, down to the
small mismatches that `tests/collisions.gd` still names (ropes, wire fences, trim of aircraft). The same for the player, all
people (body part by body part, in every pose) and all vehicles (panel by panel): checked against what is seen, for the player and for everybody else.

After every change in Blender the collision is checked again, because places can shift (user, 27 December 2026): `AGAIN=1 -s tests/solids.gd`, then `tests/fit.gd`.

Batch 1 done on 27 December 2026 (`tools/blender/things.py`, 16 things) except: open umbrella (done since), cat (done on 28 December 2026 with joints and four colours, `tools/blender/outdoors.py`, together with ducks and washing), sheep and trough among the finds in `director.gd` `_prop`, and the breaking by material.

Batch 2 done on 28 December 2026 (`indoor.py`, `goods.py`): nothing in `fittings.gd`, `joinery.gd` and `home.gd` is drawn by code any more except floors, walls, ceilings and roofs, and the few
helpers of `joinery.gd` (`_box _wood _turned _rod cushion front leg case`) that `equipment.gd`, `masjid.gd` and `interiors.gd` still use. They go with batches 3 to 6.

Counted on 28 December 2026: places in the code that still put a visible shape together, by file (some only draw ground, walls or effects and may stay; to be sorted with each batch):
outskirts 69, bridges 53, masjid 52, interiors 46, districts 40, halls 39, home 31, city_world 31, shops 26, massing 26, birth 26, joinery 19, railway 17, airport 12, director 12, rooms 10, house 9, fittings 8, facade 8,
missions 8, boats 7, goods 6, breakage 6, tile 6, thirty more files with 1 to 4. A batch is done when none of its things is drawn by code any more and `tests/collisions.gd` names none of them.

Crescent Heights was still in an early phase and may not be made in Blender everywhere (user, 28 December 2026). It is gone through piece by piece: model first, then the solid shape.

**Everything (user, 30 December 2026): "all buildings and actually everything is a blender asset".** Counted again that day: 898 places in 60 scripts still build shapes in code (some are effects or invisible
solid shapes and may stay). Order, together with building the world:

| Step | What | Drawn by code today in |
|---|---|---|
| A | Whole houses of Noor Quarter: medina, terrace with shop, small house, half built, flats, workshop (`tools/blender/houses.py`, in work); then more varieties of each | `massing.gd`, `facade.gd`, `house.gd`, `tile.gd` |
| B | Landmarks of the quarter: masjid with wudu area, home, school, clinic, market hall and stalls, library, police with cells, sports hall | `masjid.gd`, `districts.gd`, `home.gd`, `halls.gd`, `shops.gd` |
| C | Ground: road pieces (straight, bend, junction), pavements, walls, park, river bank, bridges | `streets.gd`, `roads.gd`, `bridges.gd`, `city_world.gd`, `island.gd` |
| D | Village and desert, then the developed city with skyscrapers | `outskirts.gd`, `skyline.gd`, `railway.gd`, `airport.gd` |
| E | Rooms and what is left inside them | `interiors.gd`, `equipment.gd`, `rooms.gd`, `joinery.gd`, `birth.gd` |

| Batch | Things | Where they are made now |
|---|---|---|
| 1. In the hand and loose | walking stick, umbrella, bat, pan, pipe, bottle, spade, plank, torch, fishing rod; cone, crate, ball, tyre; wallet and other finds | `arms.gd` thing, `loose.gd`, `director.gd` _prop, `walker.gd` umbrella, `goods.gd` |
| 2. Kitchen and home | done | `indoor.py`, `goods.py` |
| 3. Gym | treadmill, bench press, squat rack, barbell, dumbbells, pull-up bar, bench, boxing ring posts | `equipment.gd`, `interiors.gd` _gym, `gym.gd` |
| 4. Shops | butcher's counter and hooks, juice machine, cooler, flower steps, buckets, shelves, counters, barber's chair and station, racks, water station | `equipment.gd`, `joinery.gd`, `shops.gd`, `interiors.gd` |
| 5. School and clinic | pupils' desks, lockers, globe, bunk, medicine case, drip, ward curtain, wheelchair, trolley, reception, letter boxes | `equipment.gd`, `joinery.gd`, `interiors.gd`, `districts.gd` |
| 6. Mosque | pulpit, mihrab, washing place with taps, chandelier, book stands, Qur'an case, shoe racks, coat racks (shapes to be looked at by a person of knowledge) | `masjid.gd`, `joinery.gd` |
| 7. Streets and play | market stalls, bus stop, park things, playhouse with slide, swings, fuel pumps, shop fronts, road works | `districts.gd`, `city_world.gd`, `streets.gd`, `joinery.gd` slide |
| 8. Big structures | road and foot bridges, railway station and crossing, airport hall, crane, docks, camp, farms, fountain, halls with stairs and lift, roofs | `bridges.gd`, `railway.gd`, `airport.gd`, `outskirts.gd`, `halls.gd`, `massing.gd` |

## Done: the list for the user

The user wants at the end one list of everything that was made in Blender and everything that was corrected (27 December 2026). It is kept here.

- Made in Blender, batch 1: walking stick, folded umbrella, bat, pan, pipe, bottle, spade, plank, torch, fishing rod, traffic cone, crate, football, tyre, barrel, wallet.
- Corrected with them: tyre 9.9 kg and crates by the weight of their boards; heavy things thrown with both hands; parked vehicles no longer hop when taken; the door of a parked bus can be reached.
- Made in Blender, market (`tools/blender/market.py`): market stall (wooden frame and boards, cloth roof and skirt that sway), trays of 2, 3 and 4, loose fruit.
- Made in Blender, 153 goods (`tools/blender/goods.py`), most in several colours or kinds: alarm clock, apple, aubergine, baguette, bait, banana, basket, bean sack, bean tin, book, bowl, bread, broom, brush, bucket, bulb, butter, cabbage, camera, candles, cap, carpet, carrot, cat food, cereal, cheese, chicken, chicken rice, chillies, chocolate, cloth, coffee, coffee cup, cola, cookies, corn, crisps, cucumber, cushion, cutting board, date box, date cake, dates, detergent, eggs, figs, first aid, fish, fish rice, flour, flowers, fresh bread, garlic, glasses, globe, grapes, hammer, handbag, headphones, honey, honey crate, ice cream, jam, jerrycan, juice, kebab, kettle, kite, knives, lamb, lamb stew, lantern, leather, lemon, lentil soup, lentils, mango, melon, milk, mint tea, mortar, mug, notebook, oil, omelette, onion, orange, padlock, paint, pasta, pastry, pear, pens, pepper, perfume, phone, pickles, pineapple, plates, pomegranate, potato, pots, prayer mat, pumpkin, radio, rice, ring, rope, salad, salt, sandwich, sapling, scarf, screwdriver, screws, seeds, sesame rings, shakshuka, shirt, shoes, slippers, soap, soda, spanner, spice sack, spices, sponge, stolen watch, sugar, sunglasses, sweets, tape, tea, teapot, teddy, tent, tissues, tomato, tomato tin, toolbox, toothbrush, toothpaste, towels, toy car, trainers, tuna, tyre kit, vase, vinegar, watch, water bottle, watermelon, yogurt.
- Made in Blender, kitchen and home (28 December 2026). Fixed (`tools/blender/indoor.py`): drinks fridge with glass door, lanterns, crown and panel lamps, wall clock with hands, curtains, woven rug, prayer rug, doormat, cooker hood, bookcase, loudspeaker, coat rack, bin, television, window frame, writing frame, light switch, mirror, drain, towel rail, shower, money tin, tiles, plant pot, skirting, cornice, ceiling and wall trim, door leaves and handles, goods rack, tables, wheelchair, trolley, barber's station and chair, Qur'an case, book stand, shoe rack, slide.
  Loose (`tools/blender/goods.py`, 23 new): novel, thick book, fruit bowl, flower vase, table lamp, desk lamp, four pictures, toaster, microwave, kitchen jar, monitor, keyboard, mouse, papers, folder, stapler, telephone, desk bell, broken pot.
- Corrected with them: the shop's drinks fridge is back, with real drinks behind a pane that breaks; books on shelves are single real books; loose things in homes and offices can be taken, knocked over and broken, and belong to somebody; floors indoors are as solid as they look.
- Corrected with them: the stall breaks by material; goods in shops and on stalls are the real things and no longer painted shapes; the hanging edge of shop blinds is free cloth; every good stands on its foot and is balanced over it (`tests/fit.gd`).
- Three-wheeler (corrected 27 December 2026): the rear window sits in a frame between the posts, the arms of the mirrors reach the windscreen posts.
- All ten vehicles: solid hulls cut from the model (`assets/ready/vehicles/hulls.json`).
- Made in Blender (28 December 2026, `tools/blender/outdoors.py`): duck, drake, washing (shirts, trousers, towels).
- Still needed: a dress whose sleeves roll up, for wudu in the women's area.
