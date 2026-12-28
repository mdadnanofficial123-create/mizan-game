# Plan for the camera (foundation F2)

Status: **approved whole by the user on 29 December 2026, steps 1 to 6 built on 29 December, waits for step 7: the user plays it.** Only then the full test and the push. Mode 1. Findings: V1 to V12 in `docs/AUDIT_2026-12-28.md`; V1 and V9 were mended in step 1.

## What is wrong today (read in the code)

1. 16 scripts write angle, distance or place of the camera (`rides`, `trains`, `pilot`, `boats`, `flights`, `sport`, `peril`, `salah`, `wudu`, `quran` and others). Each sets it at once or by a glide of its own. That fits the jumps (V7, part of V3).
2. The view is 75 degrees high, about 107 across on a wide screen. That bends what stands at the edge (V11).
3. The mouse turns the view in the physics step, 60 times a second, while about 86 pictures are drawn. It should be every picture.
4. One distance and height for nearly everything; standing, running and a small room hardly differ (V8), a truck and a bus hide the road (V12).
5. Only the way straight back is asked. A thin post pulls the camera in as a house does, or stands before the picture (V6).

## Rules

- The hand on the mouse always wins. Nothing turns or tips the view while it moves, nor for 1.5 s after.
- One owner, `world/view.gd`. Others ask for a view by name (`ask("drive", {...})`) and give it back (`leave`). Nobody else writes angle, distance, width or shake; a test looks for it in the code.
- From one view to another it glides, 0.3 to 0.8 s. A cut only behind a dark screen or in a scene.
- Never inside a body, a wall or a vehicle. Never lifted because it is tight.
- A script or vehicle that ends in any way (stop, crash, death, loading) gives the view back by itself.

## Views (first values, tuned on film)

| View | Distance | Height of the pivot | Width (up and down) | Special |
|---|---|---|---|---|
| Standing, walking | 3.0 m | 1.5 m | 58 degrees | player a little left of the middle, 0.35 m |
| Running | 3.4 m | 1.45 m | 62 | follows a little later |
| Room | 2.0 to 2.4 m | 1.5 m | 60 | walls decide, softly |
| Talking, using a thing | 2.2 m | eyes | 52 | both in the picture |
| Fight | 3.4 m | between the two | 60 | both seen, view to the side of the line between them; mouse wins |
| Car | half length + 3.2 m | roof | 60, up to 68 at speed | looks ahead into the bend, comes back behind after 1.5 s |
| Motorbike, bicycle | 3.6 m | head | 60 to 68 | leans a little, at most 4 degrees; can be switched off |
| Truck, bus | half length + 5 m | roof + 1 m | 60 | road ahead free |
| Getting in and out | 3.5 m from the side of the door | chest | 58 | never through the roof |
| Train, passenger | inside the carriage | head | 62 | key to look from outside |
| Aircraft, boat, parachute, swimming, climbing | as now, by glide | | 60 to 68 | |

The setting "Width of the view" stays and moves all of them together. New settings: distance near, middle, far; side of the shoulder; shake; coming back behind the vehicle on or off.

## Obstacles

- Feelers: five balls thrown a little to both sides and up, beside the one straight back. They see a wall coming and the camera moves in before it is hit, instead of jumping.
- Large and solid (house, wall, vehicle): it comes closer. Thin or leafy (post, lamp, traffic light, tree, bush): it fades by soft dots and comes back. Trial of the stencil of Godot 4.5 and later for it (N26).
- Coming closer is quick, going back slow, and a small gap between two posts does not make it pump.

## Steps (each filmed with every picture by `tools/run/movie.sh`)

1. `view.gd`: one owner, glides, mouse in every picture, all 16 scripts moved over. Look unchanged otherwise.
2. Width, distances and pivots on foot; rooms; the settings.
3. Feelers and fading of what is thin.
4. Vehicles: car, two wheels, truck, bus; getting in and out.
5. Fight and talk.
6. Train from inside; aircraft, boats, sport, prayer checked.
7. **Check with you:** you play it. Then full test, push, next foundation.

## How it is proved

- New bot `view`, over a walk through market, houses, rooms and doors, a drive, a fight, a train: no turn without the mouse, no jump above 0.4 m in one picture except a cut, never inside something solid, player seen at least 95 % of the time, view given back after every way out.
- Films before and after of V2 to V12, judged by eye. Cost at most 0.3 ms a picture, measured.

## What turned out different

- Not five feelers but two that look ahead: where the view will be in 0.28 s by the turn of the mouse and by the walk. Less work for the processor, and the films show no jump.
- Fading is a rule in the shaders by the place alone (`assets/shaders/before.gdshaderinc`), not the stencil: no switching, so nothing can blink. It covers street furniture, signals, trees, leaves, bushes, awnings and goods.
- Values after the films: walking 3.4 m, running 3.9 and 63 degrees, room 2.6, talking 2.5 and 50, fight 3.4 to 5.8, car half length + 3.7 m and just below the roof (higher, it stood on the edge of the picture).
- With the back tight against a wall the player still fades away for that moment; there is no room for a camera.
- If a corner would hide the player, the camera gives up the shoulder and stands straight behind.
- The setting for the width has a new name in the file, so an old value (75) does not spoil the new views.

## Result (29 December)

19 bots clean, among them the new `view`; no jump above 0.4 m in any film; cost 0.02 to 0.07 ms a picture; drive through the city 85 and 85 pictures a second before, 96 and 85 after. Not yet: the full test, and a person who plays it.
Not filmed: aircraft and parachute (bots `pilot` and steadiness test only), sport, the way out of a burning or overturned vehicle.

## Not in it

View through the eyes of the player and from the driver's seat (needs detailed vehicles, step 7 of phase 6A), photo mode, brightness that adapts to dark rooms (N17, belongs to light). The jerk when a vehicle tips over is F3.

## From where

- The player's own hand overrides the camera, a pause after it, rays fanned out to both sides, softly in and out: https://www.unrealengine.com/tech-blog/six-ingredients-for-a-dynamic-third-person-camera
- Asking ahead is better than reacting: https://gamedeveloper.com/design/real-time-cameras---navigation-and-occlusion
- Numbers in the table are our own first values, not taken from another game.

## Played through on film, 29 December

At the user's wish the builder played it in place of the user: swimming and climbing out, ladder, fall and getting up, sitting, bicycle, plane, helicopter, free fall, parachute and landing, sinking car, coach, night on foot and in a car, race, market with the mouse going round, first wudu, wall edges; posts, trees and the bus once more. Found and mended: the camera went into a house along its wall; the first wudu showed only the head. Not played: wrestling, burning and overturned exits. Seen, not mended: a car that drives between camera and player may push the view closer at once.
