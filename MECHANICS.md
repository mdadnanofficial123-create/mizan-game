# Mechanics: what is there, what is missing

**Status, 28 December 2026, after push 3:** M1 (push 2) and M26 (push 3) are built. M30, slide over the bonnet, and jumping onto a car from front or back were asked for again by the user; they come with foundation F4 (`TASK_QUEUE.md`). Nothing new is begun before the user chooses the way ahead.

Asked for by the user on 28 December 2026. The code was searched for each point; where something related exists it stands under "Already there". The comparison with other games (GTA, Watch Dogs, Sleeping Dogs, Mafia, Mirror's Edge, Dying Light and others) is from general knowledge, not looked up; look a mechanic up before it is built.
Rules that hold for all: nobody can hurt a child, no gambling, no stakes, motion from recordings, solid shapes from Blender, a budget of frame time.

## Already there

- **Moving:** run, jump, crouch, low walls and fences up to 2.4 m, ladders, swimming, slipping in rain, dodging, pushing and pulling, lifting, throwing.
- **Vehicles:** car, van, pickup, truck, bus, sports car, motorbike, scooter, quad, three-wheeler, bicycle, boats, aeroplanes, helicopters, train; crashes, dents, parts that come off, fire, turning over, sinking, fuel, repair, paint, taxi, lift from Father.
- **Air:** jumping out in flight, free fall, parachute.
- **People:** talking, greetings, helping up, fighting, grabbing, choking, theft, pulling drivers out, being chased by the robbed, witnesses, forgiveness, first aid by choice.
- **World:** weather, wind, breakable street furniture and stalls, goods with physics, shops, cooking, homes to visit, prayer, wudu, repairs, promises, sport, gym.

Order (user, 28 December 2026): first what an open world of this kind should really have, the most common and obvious on top; then what is optional and makes play richer. The number behind each is its batch in `TASK_QUEUE.md`.

## Things with several states or uses

User, 28 December 2026: "you should see things in a more wider way like multi option things too". One key (R) changes the state of what is in the hand; the table is `STATES` in `arms.gd`. Only where it makes sense.

| Thing | States and uses | Stage |
|---|---|---|
| Umbrella | open: shelter from rain, flies off in the wind when let go; closed: strikes, is thrown, goes into the bag; picked up as it lay | push 2 |
| Torch | on: lights the way; off; strikes either way | push 2 |
| Door of a vehicle | open, half open, shut, torn off; left open by a change of mind, by walking off at once, by jumping out, by pulling a driver out; pushed by whoever walks against it, falls shut when driving off | push 2 |
| Bottle | full: drink or give; empty: fill at a tap, throw, strike; broken: sharp | push 3 |
| Bucket | carry water, pour it out, put out a fire, stand on it upside down | push 3 |
| Folding chair | folded: carry, strike; open: sit on it, give a seat to an elder | push 3 |
| Trolley, wheelbarrow | push, load, ride, let it roll | push 3 |
| Scarf, cloth | wear, cover the face, bandage, sling for the arm | push 6 |
| Rope | tie down cargo, tow, climb down | push 5 |
| Rug | roll out to pray or sit, roll up and carry | push 4 |

## Should be there

1. (BUILT for cars and motorbikes, push 2; bicycle and boat open) Jump out of a moving vehicle: holding E at speed opens the door, one tumbles with the speed of the vehicle and is hurt by it; the vehicle rolls on and hits what is in its way. Same for bicycle, motorbike and boat (batch 2)
2. Search area, road blocks and spike strips of the police (batch 12)
3. Being heard and seen: crouching is quiet, running is loud, darkness hides (batch 5)
4. Hide in bins, behind cars, in a market crowd (batch 5)
5. Hang on an edge, move along it, pull up or drop (batch 7)
6. Jump from roof to roof and catch the edge (batch 7)
7. Tyres that burst on glass and kerbs, driving on the rim (batch 6)
8. Ambulance, fire engine and tow truck that really drive up and do their work (batch 5)
9. Passers-by who film, call for help, or stand in a circle (batch 5)
10. Stand on a roof or in the bed of a moving truck, hang on at the back, be thrown off in bends (batch 6)
11. Hands up: give up and be led away (batch 5)
12. Change clothes to be recognised less (batch 5)
13. Jump head first into water, dive below, look for things on the ground (batch 7)
14. Climb drainpipes and ropes, slide down a rope (batch 7)
15. Roll after a drop: Ctrl just before landing takes most of the hurt (batch 2)
16. Slide while running: Ctrl at a run, under barriers and stalls (batch 2)
17. Car radio with news, talk and nasheeds, all from recordings (batch 15)
18. Taxi, bus, delivery and ambulance as work (batch 13)
19. Photo mode, and photos as tasks (batch 10)
20. Shutters, doors and thin walls that a vehicle breaks through (batch 6)
21. Fire that spreads to stalls and grass; put out with extinguisher, bucket or rain (batch 6)
22. Passenger: be driven, look round, talk; take somebody behind on the motorbike (batch 6)
23. Press through a crowd, stumble when one runs into people (batch 7)
24. Races with bicycle, kart and boat, without stakes (batch 13)
25. Torch of the phone in dark places (batch 2)
26. Indicators, hazard lights, headlights by hand, flashing the lamps (batch 2)

## Optional, makes play richer

27. Carry or support an injured person to a car or the hospital (batch 5)
28. Heart massage and bandages by hand and in time (batch 5)
29. Pull somebody out of a burning car or out of the water (batch 5)
30. Slide over a bonnet instead of stopping at it (batch 2)
31. Seat belt: with it less hurt in a crash, without it through the windscreen (batch 2)
32. Throw things over behind oneself to stop whoever follows (batch 5)
33. Distract somebody with a thrown stone or a horn (batch 5)
34. Lock the car, alarm that rings when somebody touches it (batch 6)
35. Tow rope: pull another vehicle (batch 6)
36. Push a broken-down car, alone or with helpers (batch 6)
37. Change a wheel, jump-start, refuel from a can with one's own hands (batch 6)
38. Wheelie and stoppie, jumps over ramps (batch 6)
39. Cargo that really lies in the truck: load it, tie it down, or lose it on the road (batch 6)
40. Trailers (batch 6)
41. A broken hydrant or pipe that sprays water and floods the street (batch 6)
42. Power cut after a mast is hit: dark street, dead traffic lights (batch 6)
43. Trees that break and fall across the road (batch 9)
44. Traces that stay for a while: footprints, wet clothes, skid marks, mud (batch 9)
45. Dirt and mud on vehicles, washing them (batch 6)
46. Guide traffic round an accident, set up a warning triangle (batch 5)
47. Lean on walls and railings, sit on edges (batch 7)
48. Balance on narrow walls and beams (batch 7)
49. Lifts that get stuck, doors that jam (batch 9)
50. Pushing a shopping trolley or a wheelbarrow, riding on it, letting it roll (batch 2)
51. Skateboard and roller skates (batch 7)
52. Fishing (batch 10)
53. Rowing boat, kayak (batch 10)
54. Gardening and small farming, selling the harvest (batch 10)
55. Kite flying against others (batch 10)
56. Camping: tent, fire, night under the stars (batch 10)
57. Drone for pictures and searching (batch 10)

## Scene, guided scene or small animation (28 December 2026, proposal, the user decides)

| Kind | What it is | Camera and control | In Mizan |
|---|---|---|---|
| Cutscene | A directed, rare moment that matters | Own camera, soft way in and out, a key to skip; skipping gives the same result | Namaz, wudu, reading the Qur'an, sitting down to read in the library; beginning and end of a chapter |
| Small things of a day (push 3) | Water at every sink, tap and fountain; shoes at the door; washing before the rain; ducks and cats | Short, one can walk on at any time | `taps.gd`, `shoes.gd`, `washing.gd`, `feeding.gd` |
| Guided scene | The player acts, step by step, and learns | Own camera, waits for the player | The very first namaz, wudu and Qur'an reading |
| Small animation set off by the player | Happens where one stands, one to five seconds, walking off ends it | The usual camera, control comes back at once | Eating, drinking, sleeping, sitting, greeting, giving, paying, doors, picking up, a book from a shelf, phone, changing clothes |
| Move layered over walking | Upper body only, never stops the player | Control stays | Waving, umbrella, torch, holding something, a short look at the phone |
