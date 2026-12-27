# Task queue

Since 27 December 2026 tasks run one after another, to save tokens. Nothing here starts by itself: the user opens each task.
Whoever starts a task reads its entry first, and the user's words count more than the notes under them.
After each task: all bots, a speed test, pictures or a short film looked at, push, short note to the user.

Built and pushed on 27 December: **bigger world**, steps 2 and 3 (way to Crescent Heights, new maps). **The bigger world is the main priority** (the user).
Its step 4 (rooms, shops and people in Crescent Heights) was approved on 27 December ("Start step 4") and is running: Crescent Heights first, pictures to the user, then Station Quarter and Rose Hill. Every district in detailed Blender models and fast at the same time, see
"Detailed and fast at the same time" in `BIGGER_WORLD_PLAN.md`.

The user played `ef71d92` (nine recorded movements, wind, water) on 27 December and said the three things quoted below.

## Movement and recorded motion (session "Prepare recorded motion", branch `claude/recorded-motion-265847`)

> Mocap is not working at all, complex movements like diagonal walk by pressing both movement buttons together makes the walk very bad, Other animation is also not at all close to realistic animation.

So the nine clips now in the game do not count as done, although their tests pass. Seen in the code, not yet proved as the cause:

- `player.gd` has one forward gait and turns the whole body to the direction of the keys. There are no clips for diagonal, sideways, backward, starting, stopping or turning on
  the spot. Two keys pressed or let go a moment apart change the direction twice.
- Foot placement and leaning (`alive.feet_on`, `alive.lean_goal`) work on top of the clip while the body turns. Check whether they twist the legs.
- Normal walking speed is 2.15 m/s, a very fast walk, so the "brisk" clip is what one mostly sees. Run, jog, sit, stand up and pick up are switched off and still worked out by code.

Do, in this order:

1. Film the player as the user plays: all eight directions, keys pressed one after the other, quick changes, start, stop, turn, on the new bodies. Find the cause from the film before changing anything.
2. Walking in all directions: recorded starts, stops, turns and sideways steps, mixed by direction and speed; no foot may slide, snap or cross. Consider a calmer walking speed (ask the user).
3. Finish the knee fix (`fb88bbd`, untested; look at the prayer poses first), then run, jog, sit down, stand up, pick up.
4. Then the rest that looks stiff: jump and landing, climbing, fighting, swimming, getting in and out of vehicles, passers-by.
5. A test that measures foot sliding and joint snapping in every direction. The user judges a short film before it is called done.

Only the 90 approved CMU recordings are there. If they do not hold what is needed, say which are missing and ask before any download.

## Physics (session "Mizan physics and mechanics", branch `claude/physics-mechanics-542ede`)

> Ragdoll and other physics that I shared are not there and some of them which are implemented are far from realistic physics

1. Ragdoll first. It was put off until the new bodies were in, and they are. Bodies fall with weight from blows, cars, heights and explosions, blend from the clip into the fall and get up again from
   the way they lie. Children are still never hurt. Agree with the movement task on who owns `rig.gd` and `postures.gd`.
2. Then the rest that waited: stumbling and recovery, balance, foot placement on slopes and stairs, reactions of passers-by to pushes and hits.
3. Go through what is built and compare it with real figures and with film, one at a time: vehicles (weight transfer, suspension, sliding, crashes), breaking poles and glass, thrown and stacked
   things, floating and boats, wind. Known: 8.1 m to stop from 50 km/h on dry asphalt is shorter than a real car needs (about 10 to 12 m), and sand brakes better wet than dry. Ask the user which felt worst.
4. Added by the user on 27 December:

   > More things for breakables like one example is - running over grasses and plants

   Grass and low plants flatten under wheels and feet and rise again slowly; bushes, flower beds and crops break and leave bits; saplings snap, a grown tree stops a car. The plants are drawn many at a time
   (`flora.gd`, `nature.gd`), so the bending belongs in their shader. Then look for more that should break: benches, bins, stalls, crates, bus shelters, furniture.
5. Added by the user on 27 December:

   > Crash system between vehicles physics not there. Actually a lot of vehicle physics like rolling over turns crash, or parts breaking apart. Same with other assets - some things should have their parts broken (these can be built properly in their respoctive blender asset)

   Vehicles hit each other with their real mass, speed and point of impact: they are pushed, spun and dented on both sides, passing traffic included. A car taken too fast into a turn slides, and tall ones tip and
   roll over; one can come to rest on its side or roof. Bumpers, doors, bonnet, mirrors, wheels and glass come loose and lie on the road. Today a vehicle is a steered body (`drive_car.gd`), damage is kept by part
   (`wreck.gd`) and both cars take damage; check first whether rolling over needs a real rigid body once control is lost. Driving normally must stay easy. Needs the separate parts from "Breakable parts in Blender" below.
6. Parked before and asked for by the user as well: ground that deforms, walls that break, spreading fire, live cloth and hair, ropes and chains. Say what each costs in speed, then let the user choose.

## Big structures in Blender (no session yet; a task of its own)

> Few assets are still not blender generated and we have to work on that, like the big cargo ship or other building structure (not aprtments or homes but other tall building like structures).

1. List first: go through the whole city and the open part of the island and write down everything still built from code. Known from the code: the cargo ship, the cranes and the docks (`outskirts.gd` `_ship`,
   `_crane`, `_docks`), the towers downtown and in the skyline (`outskirts.gd` `_tower`, `massing.gd`, `skyline.gd`), tower of the masjid (`halls.gd` `_tower`), railway stations (`railway.gd`), bridges
   (`streets.gd` `_bridge`), the airport's buildings, warehouses and the farm's buildings.
2. Order: ship, cranes and docks; towers; masjid; stations and airport; bridges; the rest. Pictures to the user after the first.
3. Same rules as the other Blender models: modular parts, detail in the shape and not only in the texture, simpler versions for the distance, collision, breaking and sound as before, `ASSET_MANIFEST.json`.
   The generic kits (tower, terminal) should also serve the island's districts, see `BIGGER_WORLD_PLAN.md`.

## Breakable parts in Blender (goes before points 4 and 5 of the physics)

From the same words of the user: "these can be built properly in their respective blender asset".

- Vehicles: bumpers, doors, bonnet, boot, mirrors, wheels, lamps and glass as separate named parts with hinges or pivots, an inside behind each door, and dented forms of the large panels.
- Doors that open and close, while the parts are being made:

  > also on my previous instruction of breakable parts of assets like vehicle parts and other while you are making try to make the door animation too, door open and close when entering

  Getting in and out: walk to the right door, hand on the handle, door swings open on its hinge, sit in, pull it shut; the same the other way round, with sound. Sliding doors for vans, buses and trains, a hatch or canopy
  for aircraft. Passers-by and passengers use them too. A door opened against a wall or a car stops there; one that is dented jams or hangs, a torn off one is simply missing. The hand and body movement belongs with the
  movement task. Look at the doors of houses and shops at the same time, so that all doors behave alike.
- Other things: benches, bins, stalls, crates, shelters, signs and fences in pieces that break where the real thing would; bushes and saplings with a stump and loose branches.
- One naming rule for all, so that the physics finds the parts by itself. Joined into one mesh until something breaks, so that the speed stays.

## Also waiting

- **Streets** (`claude/street-models-bf12e3`): the curved pieces were taken over by the bigger world; compare before going on.

  > road textures are good but cracks can be made much more realistic, the crack part is not that good

  Keep the road textures. Cracks: thin branching lines of uneven width, crocodile skin where wheels run, long seams beside old repairs, broken edges at kerbs and drains, sealed cracks with dark tar; sunk in
  with real depth and dirt, not drawn on top; nowhere the same twice, fewer on new roads. Compare with photographs from the height of a walker and of a driver, dry and wet, in the city and on the island.
- **Plants** (`claude/plants-e94426`, `d8b0af1`): lighter grass, crops seen from far, trees by kind of place. To do: picture of the fields, bots `walk`, `breaks`, `popping`, `twice`, 0.4 ms in the big parks.
- **City sound**: finished; the user has not judged it yet.
