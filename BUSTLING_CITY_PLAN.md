# The bustling city: plan

Status, 28 December 2026: **proposal, nothing of it is approved or built.** The user picks what is wanted; every stage is shown and approved before it starts.

What the user wants: more traffic and more kinds of vehicles, more people of more kinds who walk, on a map 60 % bigger, with the highest quality of play and picture, no less realism and no loss of speed.
People and cars are simple far away and detailed near by, and very far ones are not drawn at all. Real physics only where it counts, cheaper calculation elsewhere.

## 1. Where the time goes today

Measured 28 December 2026 on the user's computer (RTX 5050 laptop, 1920x1080) with `tools/run/pictures/costs.gd` and `clock.gd`:

| | At the stalls | What it means |
|---|---|---|
| Graphics card | 11.6 ms | The first wall. 60 pictures a second allow 16.7 ms |
| Drawing on the processor | 5 ms, about 4,600 draw calls | The second wall: every person and car adds calls of its own |
| Scripts, each step | about 3.5 ms | 32 cars 0.7 ms, 193 people 0.9 ms |
| Graphics memory | about 5 GB in the long drive | Of 8 GB. New models must share materials and textures |

What one of them consists of today (counted in the running game, 60 people and 32 cars):

| | Person | Car |
|---|---|---|
| Triangles close by | about 37,000 | about 48,000 |
| Coarser versions for the distance | yes, made by the engine | yes, for the main parts |
| Parts drawn by themselves | 2, and nearly everybody has a mesh of their own (61 meshes for 60 people) | 9 |
| Skeleton | 41 bones, limbs move up to 85 m | none |
| Shares materials with others | yes, 2 for all 60 | yes, 13 for all 32 |

So the triangles are not the weak point. It is the **number of single drawings**, and that each person keeps a whole skeleton, a face and scripts at every distance.
Because materials are shared already, drawing many together is within reach. In one place at the stalls 80 people were shown: 6 within 15 m, 30 within 60 m, 50 within 120 m.
Most of what we pay for is therefore far away.

## 2. One idea for everything: three stages

Every person and vehicle is a small record first (who, where, going where, doing what). What one sees of it depends on how near it is. The distances are first guesses; pictures decide.

| | Near, to about 25 m | Middle, to about 80 m | Far, to about 200 m | Beyond |
|---|---|---|---|---|
| Person, look | Everything as today: face, eyes, fingers, cloth | One mesh with few triangles, no face movement, same clothes and colours | One of many in a shared drawing, walking baked into a texture | Not drawn |
| Person, thinking | Every step | A few times a second, moves on smoothly in between | Only a place on a route | A number: how many are in this street |
| Person, touch | Real body, falls and stumbles | Simple capsule | None | None |
| Vehicle, look | Everything: inside, driver, wheels that turn and spring | Outside in one mesh, driver as a simple figure | One of many in a shared drawing | Not drawn, at night only its lights |
| Vehicle, movement | Real when touched or driven, otherwise its lane | Its lane by calculation | A place on its lane | A number for the road |

Rules that keep it honest:

- **Nobody sees the change.** It happens out of sight where possible, otherwise by the soft change that house fronts already use. Two distances, one for coming and one for going, so that nothing flickers between stages.
- **Size on the screen counts, not metres.** Through a car window at speed less detail is enough; with a camera zoomed in more is needed.
- **Whatever is touched, hit, shot at, spoken to or looked at closely becomes real at once.** So every blow, crash and talk is as real as today.
- **The same person stays the same.** Whoever goes round a corner and comes back wears the same clothes and goes to the same place.
- **A fixed budget.** For instance 25 near and 60 middle people. If more are near, the nearest and those in view get the places. So a crowd can never pull the speed down.

People who sit: a sitting person hardly moves. In the middle stage they are one still mesh that breathes a little and turns the head now and then; the whole skeleton only comes when one is near.

## 3. Cheap calculation instead of physics

| Thing | Today | Proposal |
|---|---|---|
| Stall goods | At most 10 of a stall with physics, others fall by calculation (built, being tested) | Keep |
| Broken pieces | Real bodies that go to sleep | When they lie still they become plain drawings; touched, they wake |
| Boxes, chairs, bins on the pavement | Sleeping bodies | No body until something comes within a few metres |
| Hanging cloth, awnings, washing | Calculated per piece near by | Far ones move in the shader only |
| Car springs and tyres | Real for the player's car, calculated for others | Keep |
| Crashes far away | The same as near | A simple push and a dent; full breaking only near |
| Crowd giving way | Each pushes away from neighbours | Near as today; farther off a field of walking directions for each street, shared by all |

## 4. Technique, in the order of return for the work

1. Stages for people and vehicles (`stage.gd`, one script that both use, and later animals too).
2. Shared drawings for the far stage: MultiMesh with baked walking. Hundreds of people in a handful of draw calls.
3. Fewer pieces per person and car in the middle stage: one mesh, one material, colours by number.
4. Fewer draw calls for the city itself: small street things of a block joined, shadows of small things end early.
5. Everything that asks about everybody uses the cells (`crowd.around`) or takes turns.
6. Only if still needed: the crowd's movement in compiled code or on a second thread.

Every stage of the work keeps the rule: measured before and after, pictures from the same places side by side. If one can see a difference, the technique is changed, not the look.

## 5. Ideas: how the city should feel

For the user to choose from. None is decided.

**Life with a rhythm**
- Streets fill and empty with the hour: bakers and sweepers before sunrise, school children in the morning, a quiet hot noon, a full market towards evening, families strolling at night.
- Before each prayer people come out of shops and houses towards the masjid, shopkeepers draw a cloth over their goods, and afterwards the street fills all at once. Friday noon is the fullest hour of the week.
- Ramadan turns the day round: slow afternoons, a rush for bread before sunset, empty streets at iftar, a second evening full of light. Both Eids with new clothes and visits.
- Rain sends people under awnings, wind empties the seats outside, heat moves everybody to the shady side.

**Districts with a face of their own**
- Market: dense crowds, handcarts, scooters, porters. Harbour: lorries, forklifts, dock workers. Crescent Heights: quiet, few cars, joggers, gardeners. Station: waves of people with every train. Old town: narrow, on foot, children playing, cats.
- Each district has its own mix of people, vehicles and sounds, given in one table. A new district is then filled by data, not by new code.

**People one knows again**
- About 40 regulars with a name, a home, work and habits: the tea seller, the bus driver, the old man on his bench. The player meets them at the same places and they remember. The far crowd around them is only calculated.
- Small scenes that need nobody's help: two greet each other, someone helps carry, a child is fetched from school, a driver argues over a parking place, someone drops a coin purse and the player can give it back.

**Traffic with character**
- New kinds: minibus, pick-up, delivery van, ambulance, fire engine, water tanker, garbage lorry, bicycle, cargo bike, school bus, old and new saloon cars, a donkey cart on the edge of the city.
- Vehicles with a purpose: the garbage lorry in the early morning, deliveries at the shops before noon, the school bus twice a day, an ambulance for which everybody makes way (and so should the player).
- Rush hour on the large roads, quiet lanes behind them, parked cars that really drive off and leave a gap.

**The player matters**
- Help, honesty and harm change how people of a street greet the player. This fits trust and the ledger that the game has already.

## 6. Stages of the work

| | What | Seen as done when |
|---|---|---|
| A | Counting tool and a crowd test: 100, 200, 400 people and 30, 60, 120 cars in view, with today's code | The user has a table with the pictures per second |
| B | Stages for people, standing, walking and sitting | Same picture near by; 200 people in view cost no more than 85 today |
| C | Stages for vehicles | Same picture near by; 80 cars cost no more than 32 today |
| D | More kinds of people and vehicles from shared parts in Blender | Picture sheet approved by the user, graphics memory under 6 GB |
| E | Rhythm of the day and mix of each district, as data | A film of the same street at five hours |
| F | Numbers raised step by step | The lag test stays clean in every district |

Only then the bigger map goes on: it uses all of this from the first new street. The numbers under "seen as done" are targets, not results.

What may go wrong: a baked walk can look stiff, so the far stage begins only where a person is small on the screen. Prayer rows, police, missions and old saves look for real people; those people always stay in the near stage.
Everything religious in part 5 is looked at by a person of knowledge before it is built, as the rules of the project say.
