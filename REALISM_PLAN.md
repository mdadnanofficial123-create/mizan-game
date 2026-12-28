# Realism upgrade (for later)

**Status, 28 December 2026:** still for later. Road cracks and worn paint were built on another way in pushes 1 to 3; check before the draft is used.

Asked for by the user on 27 December 2026, then moved to later the same day: Blender work comes first. Nothing of it is in the game.
The user said the numbers may need adjusting. The message spoke of 5 passes and listed 4.

`tools/later/realism.patch` holds a first draft of pass 2 and 3 (worn roads and paint, car and shop glass, painted wood), made on commit 59ed95f.
It was never run. `git apply --3way tools/later/realism.patch` brings it back.

Rules: do not move buildings, change roads or change existing colliders. Keep it fast.

| Pass | Asked for | Our game today, and what fits |
|---|---|---|
| 1 Light | ACES, balanced exposure and white | AgX now. Compare both in pictures, then choose |
| | SSAO with crisp contact shadows, SSIL | Both on (SSAO radius 1, intensity 2). Try stronger SSAO |
| | Subtle fog, aerial perspective near 1.0, sky affect 0 | Fog on, sky affect 0. Aerial perspective is missing |
| | Subtle glow, HDR threshold above 1.0 | Glow 0.35 with bloom 0.03. Set bloom 0 and the threshold |
| | Sun at 22-28 degrees, warmer, soft blur, energy 2.5-3.2 | The sun follows the clock and is there from about 16:20 to 16:55. Give that hour the warm, strong light. About 2.15 at noon now |
| | ReflectionProbes or SSR on main streets | SSR is on. A probe would keep the light of one hour |
| 2 Roads | Rough and worn asphalt, sheen along the lanes | `ground.gdshader`, not StandardMaterial3D |
| | Crosswalks off-white and worn | In the draft |
| | Reusable `Decal` spawner: grime at walls, oil at junctions, manholes, drains | Not begun. Walls already have splashes of dirt in `surface.gdshader` |
| 3 Paint and glass | Clearcoat, matte tyres, tinted mirror glass | Clearcoat and matte tyres exist in `vehicle.gdshader`. Glass is in the draft |
| | Shop windows with Fresnel and a warm inside | In the draft |
| | Painted wood and plaster roughness 0.65-0.85, fine normals | In the draft |
| 4 Clutter | Bollards, bins, planters, junction boxes, kerb details as MultiMesh, not blocking, paths clear | Not begun. Walkers use 5.0 m from the middle of the road, lamps 4.0 |
