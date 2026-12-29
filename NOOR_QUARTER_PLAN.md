# Plan: a new Noor Quarter from an empty sheet (T4d, building it is T35)

**Status, 29 December 2026, night: map APPROVED by the user on 30 December. Building starts after the cycle and swimming races. Nothing in the game was changed yet.** It replaces the plan with bent streets, which missed the wish.
Pictures: `docs/noor_quarter_new.png` (the plan), `docs/noor_quarter_compare.png` (today beside it), `docs/island_with_new_noor.png` and `docs/island_with_new_noor_near.png` (in the map of the island, `tools/world/noor_on_map.py`; there one saw that River Road has to meet the avenue from the Station Quarter), drawn by `tools/world/noor_new.py` (seeded, one table of roads, one of places).

**The user's words:** "a realistic revamp of the whole layout which matches the other parts of the world design. So how each road are constructed along with how each building are put, shops park and everything else"; it "should not remove the overall under developed city vibe", "assets remains same".

## What it says

- **Fixed:** the ring line, the ways out (Rose and College Avenue north, Justice Avenue, Noor Avenue and River Road east, Noor Avenue west, two bridges at x -88 and 88) and the river.
- **Roads by kind:** 4 avenues (about 1320 m), streets (1550 m), lanes (860 m), earth tracks (450 m), alleys on foot in the medina (590 m); three dead ends. Rose and College Avenue lean towards the middle, as they do in Crescent Heights.
- **Middle:** market with hall and stalls between the avenues, masjid on Noor Square across from it (straight, so that the prayer rows stay as they are), library and football pitch below, home across the avenue from the park.
- **Police (the user: "not properly placed"):** the station has a walled plot of its own between Justice Avenue and Station Street, set back from the road, with cells behind it, room for seven patrol cars and a drive through two gates (Justice Avenue, College Avenue). Two small posts, at the market and in the west on Noor Avenue. It is the base for wanted levels, chases and arrest. The prison stays at Deepwater Port.
- **No building stands on a road or pavement:** the script measures every one and says so (user, 30 December).
- **How houses stand:** terraces on the avenues, gaps and front yards in side streets, blocks of flats in the north-east, one wall to the next in the medina, crooked and scattered at the edges. About 310 houses (209 today) in the sizes there are, about 17 half built, 41 empty plots, small houses in back yards.
- **Shops:** about 50, close together round the market and in Bazaar Street, elsewhere one here and there, at least 44 m apart (medina 34 m).
- **Poor and unfinished:** earth tracks and half-built houses in the west and south-east, workshops, boat sheds.

## Risks and how they are met

- More than 300 fixed points in about a dozen scripts (missions, homes, posts, doors). First they are moved out of the code into one table of places; then the layout only changes the table.
- More houses than today: built as tiles that load, as in Crescent Heights; the measured pictures per second must not fall.
- Traffic, police, guide and walkers use the road graph already, which knows curves.
- The drawing knows no doors, heights or parking yet; places may move by some metres when built.

## Steps, once approved

| Step | What | Size |
|---|---|---|
| 1 | All fixed places of today into one table, city unchanged, all bots | L |
| 2 | Roads, pavements, crossings, lamps and signs of the new net in a test scene; drive on film | M |
| 3 | Houses, shops, medina, park, square, market on their plots | L |
| 4 | Missions, homes, people, prayer rows and vehicles to their new places; map and small map; full test | L |

Each step can stop by itself; the old quarter stays in the game until step 4 is clean.
