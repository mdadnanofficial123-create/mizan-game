# Plan: a new layout for Noor Quarter (T4d, building it is T35)

**Status, 29 December 2026, night: set aside. The user: this misunderstood them. Not only curved roads are meant but the whole layout made anew and realistic, matching the other parts of the world: how each road is built, how each building stands, shops, park and everything else. A new plan comes in place of this one; what still holds: the feel of a poor, underdeveloped quarter and the assets stay the same. Nothing in the world was changed.**
Picture, today beside the proposal: `docs/noor_quarter_plan.png`, drawn from the real houses of the game by `tools/world/noor_bend.py`.

**The user's words:** the redesign "should not remove the overall under developed city vibe, it should be more on how the curved roads and different shops at distance and these are designed in other places happens same with the noor quarter, assets remains same".

## The idea: bend it, do not build it anew

The quarter is a net of straight streets with houses in every square. The proposal keeps every street, crossing, name and house, and only bends the net, up to about 14 m in the middle and nothing at the ring line, the bridges and the river.
Whole blocks shift and turn a little (at most 11 degrees), so what stands inside a block fits as today: home, masjid, school, shops, their rooms and doors.
Small streets, worn walls, empty lots and the medina stay. It looks grown instead of drawn with a ruler, like the districts beside it.

**Shops:** 11 ordinary houses, spread over the quarter, get a small shop on the ground floor out of the sets that exist (tailor, tea, repairs, phone and so on), 60 to 120 m apart instead of all round the market.

## What was measured on the drawing

- 209 houses. Today 3 stand nearer than 5 m to the middle of a road. Bent as proposed: 33, of them 11 reach into the road itself. Those get their place by hand, or their block turns less.
- Stronger bend (a third more): 41 and 23. Gentler (a quarter less): 24 and 3. The proposal lies between.

## Steps, once approved

| Step | What | Size |
|---|---|---|
| 1 | One function that says where a point of the old quarter lies now, used by everything (`bend`), and the net of roads through it. Curved streets with the road pieces that the districts beside it use already | M |
| 2 | Blocks turn as a whole; the 33 houses put right; pavements, lamps, signs, crossings, parked cars follow | L |
| 3 | Places in code: missions, homes, shops, posts of people, prayer rows, doors. More than 300 fixed points in about a dozen scripts have to go through the function. **The greatest risk** | L |
| 4 | The 11 shops, map and small map, all bots, a drive on film | M |

**Limits:** no loss of pictures per second; prayer rows keep facing the qibla of the game, also when the masjid turns (or the masjid's block stays straight: recommended); saves from before need not open.
**Order:** after the kits for fronts and signs (T14), because the new shops come from them. Doing it earlier is possible, but the fronts would be touched twice.

## What the user decides

1. Bend it like the picture, stronger, or gentler?
2. Does the masjid's block stay straight? Recommended: yes.
3. Now, or in the order above?
