# Physics and mechanics: plan

**Status, 28 December 2026:** weight, wind, water, breaking and damage are built. The jerk between driving and rolling over is open (`docs/INVARIANT_CONTRACTS.md`, VehicleBody; foundation F3 in `TASK_QUEUE.md`).

The user's list of 27 December 2026, split by what is quick, safe and does not overlap with the new human bodies.
Limits set by the user: nothing that works may break, easy and quick things first, heavy things wait.
Every piece is a module of its own in `scripts/systems/` or `scripts/world/`, is tested by all bots, and is committed on its own.
Surface types and materials stand in one table that all modules read.

## Now, in this order

| Piece | State |
|---|---|
| 1. Lamps, poles, signs, traffic lights and fences break | Built. See `systems/breakage.gd`, bot `breaks` |
| 2. Vehicles: suspension, weight transfer, grip by surface and rain, gears, damage to parts | Built. See `world/drive_car.gd`, `world/ground.gd`, `data/materials.json`, bot `handling` |
| 3. Glass breaks: shop and house windows, bus shelters, windows of vehicles. Doors and indoor furniture do not break: not cheap | Built. See `systems/breakage.gd`, bot `glass` |
| 4. Objects: pick up, throw, push, drag, stack; behaviour by material | Built. See `systems/heft.gd`, `systems/lift.gd`, `world/loose.gd`, bot `heft` |
| 5. Water: floating by density, drag, currents, boats, swimming, splashes, wakes | Built. See `world/afloat.gd`, `systems/water.gd`, `systems/boats.gd`, bot `water` |
| 6. Wind on trees and light objects | Built. Trees bent with the wind before; new are gusts that push loose things and walkers. See `systems/gusts.gd`, bot `wind` |

## Waits for the new bodies and the recorded motion

Ragdoll, stumbling and recovery, balance, foot placement, reactions and walking of people. Animals may come after piece 6.

## Parked: heavy or large

Terrain that deforms, ruts, snow. Walls that break, collapse. Fire that spreads, heat damage. Live cloth and hair. Ropes, cables, chains.

## Frame time

Measured with `GROUP=fps` of `tests/shots.gd`, 1280x720, five places by day and at night.

| After piece | Average fps | Slowest 1% |
|---|---|---|
| 1. Breakables | 176-207 | 92-139 |
| 2. Vehicles | 185-214 | 121-141 |
| 3. Glass | 186-213 | 120-135 |
| 4 to 6. Objects, water, wind | 195 | 128 |

Nothing was measured before piece 1, so its own cost is not known.

## Vehicles: measured by the bot `handling`

Metres to stop from 50 km/h in the small car, dry and wet: asphalt 8.1 and 10.9, gravel 10.6 and 11.7, grass 9.9 and 14.9, mud 10.7 and 16.7, sand 11.1 and 9.6.
Two things differ from the plan: the gearbox is automatic, so that driving stays easy, and lakes, puddles and ruts do not form in the ground (parked).
