# What Godot 4.7.2 can do, and what Mizan does not use yet

Asked for by the user on 28 December 2026, before the way ahead is chosen. **Research only: nothing in the game was changed.**
Entries A1 to V12 are those of `docs/AUDIT_2026-12-28.md`; F1 to F4 are the four foundations in `TASK_QUEUE.md`.

**How it was checked.** The installed engine was asked for its whole list: 1,036 classes, and 272 settings for picture, physics, sound, screen and threads. The names were compared with all code and scenes of the game:
**187 classes are used by name.** Of the 849 others most do not concern a 3D game on a computer (section 5). The manual of 4.7 was read for the points marked [M]. Costs were measured in the running city at 1920x1080 on the RTX 5050 Laptop.
**Limits.** Two places, one computer, one run each (the drawing thread twice). "Not used" means the name does not stand in the code; the game may do the same in its own way, and that is said. References to other games are from articles and summaries, not from the studios' code.

## 1. What was measured

| Option | Graphics card, day | Rainy night | What it means |
|---|---|---|---|
| As it is | 10.1 ms | 10.2 ms | A picture takes 12.9 ms by day, about 78 pictures a second |
| Upscaling FSR 2.2 at 77 % | -1.8 ms | -1.9 ms | **The picture is not faster here:** the processor needs 12.9 ms and the card waits for it |
| Upscaling FSR 2.2 at 67 % | -2.5 ms | -2.4 ms | Same. Signs a little softer; trails behind moving things not yet looked for |
| SMAA instead of 4x MSAA | -1.5 ms | -1.2 ms | About 120 MB of graphics memory less; thin lines have to be looked at in motion |
| SDFGI (light that bounces) | +1.6 ms | +2.0 ms | About 530 MB more. In the night picture car and people are readable instead of black (one pair of pictures) |
| One reflection probe, 60 m | +0.1 ms | +0.4 ms | Nearly free once it is made |
| 60 decals | none | +0.3 ms | Nearly free |
| 8 fog volumes | none | +0.1 ms | Nearly free |
| 12 area lights | +5.0 ms | +2.3 ms | Dear: at most one or two near ones |
| Anisotropic 16x, debanding | up to 0.2 ms | up to 0.2 ms | Within the noise of the measurement |

**Where the processor time goes** (day, standing still): with all scripts paused the picture takes 10.1 ms, which is the time of the card. So the game's own scripts and their physics steps bring it to 12.9 ms.
A physics step costs about 5 ms, 0.1 ms when paused, so nearly all of it is our own scripts and what they ask of the physics.

| Thread option | Result |
|---|---|
| Drawing on its own thread | 12.9 to 10.2 ms, **78 to 98 pictures a second**, seen twice. The slowest 5 % hardly better (15.0 instead of 15.4 to 16.5 ms). The manual: "Experimental", known crashes with particles and on resizing, not recommended for a finished game [M] |
| Physics on its own thread | **Not usable now:** 1,387 errors, because the game asks the physics outside the physics step, which is then forbidden [M] |

**So the order for speed is:** first our own scripts, then the thread, and upscaling only for weaker graphics cards and larger screens. Upscaling alone brings nothing at this place on this computer.

## 2. The list

**Value:** 1 seen in the first minutes · 2 often · 3 now and then. **Stage:** USE take it when that part is built · TRIAL try first, in the test street · LATER · NO.

### Body and movement (F1)

| Id | Godot can | Mizan today | Real life and large games | For Mizan | Value | Stage |
|---|---|---|---|---|---|---|
| N1 | `AnimationTree`: blends by speed and direction, mixes legs and upper body, one-shot moves with a built-in **abort** | One `AnimationPlayer`, blends written by hand in `alive.gd` | Paces flow into one another; The Last of Us Part II goes further with motion matching [1] | The base for A1 to A4, A12, A16, A17; the abort is what F4 needs | 1 | TRIAL |
| N2 | Root motion: the recording itself moves the body | The code moves the body, the clip runs beside it | A foot that stands does not slide | A4, A6, A7, A10, D1: getting up and getting in without a shift | 1 | TRIAL |
| N3 | `play_with_capture`: any pose flows into the next clip | Own version in `alive.gd` | The last loose pose is kept and blended into getting up (audit, section 3) | A10 to A12; compare with our own before changing | 2 | TRIAL |
| N4 | `TwoBoneIK3D`, `LookAtModifier3D` with limits, `ModifierBoneTarget3D`: hand, foot and gaze on a target, new in 4.6 [2] | One script does all of it by hand for each body | A hand touches where the thing is | Hand on door, tap, shaft (B1, I2, D1); compiled code instead of script, so possibly cheaper with many people | 1 | TRIAL |
| N5 | `LimitAngularVelocityModifier3D`: no joint turns faster than allowed | Nothing | Joints have a top speed | A net against twitches (A4, A10), not instead of mending the cause | 2 | TRIAL |
| N6 | `SpringBoneSimulator3D`: chains that swing and come back, with simple shapes against the body | Nothing by that name | Scarves, hems and bags swing after the body; Ghost of Tsushima feeds cloth from the same wind as leaves [3] | K6: scarf, gown, straps, bag. Needs extra bones from Blender | 1 | TRIAL |
| N7 | `BoneTwistDisperser3D`: spreads the turn of the wrist over the forearm | Nothing | The forearm turns along | Pinched sleeves, wudu, steering wheel | 3 | TRIAL |
| N8 | `PhysicalBoneSimulator3D`: only part of the body loose, with a strength [M] | Own loose body (`ragdoll.gd`), whole or not at all | RDR2 mixes physics and movement [4] | A13 stumbling, G fights. Reports of unstable results with Jolt [5], so our own may stay the better base | 1 | TRIAL |
| N9 | `get_real_velocity`, constant speed on slopes, rules for moving platforms | Used since step 1 (`get_real_velocity` in `player.gd`): one stands still at a wall | Who runs into a wall stops | A5: legs follow the true speed. Small | 1 | USE |
| N10 | `body_test_motion`: asks whether a body fits before it moves | Places set by formula | One does not stand up inside a car | A18, D1, D7, E5: check before each shift | 1 | USE |

### Vehicles and solid things (F3, F4)

| Id | Godot can | Mizan today | Real life and large games | For Mizan | Value | Stage |
|---|---|---|---|---|---|---|
| N11 | `VehicleBody3D` with wheels | Moved by formula, real body only when rolling over | | The manual itself says it is not made for realistic vehicles [M] | | NO |
| N12 | `RigidBody3D` with own forces per wheel, own centre of mass and inertia | Used for rolling over only | Grip is highest at about 10 to 30 % slip and falls after it [6]; one study reckons about 30 % less grip in the wet [7] | The right base for C1 to C5, C9, C10, C15 | 1 | USE |
| N13 | `HingeJoint3D`, `SliderJoint3D` with motor and limit | Doors and lids turned by script (`hinged.gd`) | A door is pushed, swings and shuts | Doors knocked open or torn off, bonnets, gates. Jolt does not know the soft limits [M] | 2 | TRIAL |
| N14 | Wind of an `Area3D` on cloth | `drape.gd` has cloth; wind reaches leaves, sound and loose things | One wind for everything [3] | Stall roofs, flags and washing move with the same gust. Works only on `SoftBody3D` [M] | 2 | TRIAL |
| N15 | `HeightMapShape3D` for ground | Triangles | | Only when the land outside the city is built (K10) | 3 | LATER |
| N16 | Jolt settings: steps, margins, face number of a ray | Only the number of bodies was changed | Death Stranding 2 uses Jolt [2] | The face number tells tyre and shoe what they stand on; costs memory [M] | 3 | TRIAL |

### Light and picture

| Id | Godot can | Mizan today | Real life and large games | For Mizan | Value | Stage |
|---|---|---|---|---|---|---|
| N17 | `CameraAttributes`: brightness that adapts, soft foreground and background | Brightness by the hour (`day_light.gd`) | The eye adapts within minutes, fully after 30 minutes and more [8] | K3, K12: coming out of a dark room, driving into the night. Gently, or it pumps | 1 | TRIAL |
| N18 | `ReflectionProbe` | Used since step 1 in rooms (`systems/mirrors.gd`, two probes, made once); not in the streets yet | GTA V draws a small picture of the surroundings for reflections every frame [9] | Car paint, windows, wet road, rooms. One per district or room, made once | 1 | USE |
| N19 | `Decal` | Used since step 1 for oil, soot and scuffs (`systems/stains.gd`, at most 24); tyre marks are still meshes | | Puddles, oil, dirt, posters, scratches, shoe prints. Cheap (measured) | 1 | USE |
| N20 | `FogVolume` | One haze for all | | Exhaust and steam that are not white balls (C11), mist over water, dusty rooms | 1 | TRIAL |
| N21 | SDFGI | In the code, switched off | Light bounces: headlights light the road and the car in front | K3, K9, K12. +2 ms and 530 MB, with 5.5 of 8 GB in use already | 1 | TRIAL |
| N22 | `LightmapGI` or `VoxelGI` for rooms | None | A room is lit by its window | Rooms that look flat. Needs time to bake and space on the disk | 2 | LATER |
| N23 | `AreaLight3D`, new in 4.7 [10] | None | Shop windows and signs light the pavement | One or two near the player at night (dear, measured) | 2 | TRIAL |
| N24 | Light with a picture (`light_projector`), colour by temperature, size of the source | Tried in step 1 and **not used**: when such a light goes out, 4.7.2 reports "projector_count==0 - BUG!". Own headlights are a `SpotLight3D` with shadows, the pattern on the road comes from `headlight.gdshader` | Headlights have a sharp upper edge | K9: real headlight on the road, lamps through leaves | 1 | USE |
| N25 | Skin that lets light through (`SSS_STRENGTH`) | None in the person shader | GTA V marks skin apart in its picture data [9] | Ears, noses and hands in the sun, scenes from close by | 2 | TRIAL |
| N26 | Stencil, new in 4.5 [11] | None | | See through what stands between camera and player (V6) without blinking | 2 | NOT TAKEN: a rule by place in the shaders does it without any switching (`before.gdshaderinc`, 29 Dec) |
| N27 | `PhysicalSkyMaterial` | Own sky shader with clouds | | Ours can do more | | NO |
| N28 | HDR output to the screen, new in 4.7 [10] | Off | | This screen does not offer it. A switch for others | 3 | LATER |
| N29 | Tracing of light rays (only the low-level tools) | None | Cyberpunk 2077 has it built in | No ready light in 4.7, a large work of its own, dear on this card | | NO |

### Speed and loading

| Id | Godot can | Mizan today | Real life and large games | For Mizan | Value | Stage |
|---|---|---|---|---|---|---|
| N30 | Things drawn straight by the `RenderingServer`, without a node each | **42,900 nodes** in one city view | Unreal's crowds draw far ones as mere pictures of a shape (`AAA_METHODS.md`) | Fewer nodes, faster loading; helps K1 | 1 | TRIAL |
| N31 | `WorkerThreadPool` for groups of work | 8 scripts use it | Horizon runs nearly all code in jobs (`AAA_METHODS.md`) | Thinking of people and traffic off the main thread: at least the 2.8 ms measured above | 1 | USE |
| N32 | Drawing on its own thread | Off | | The largest single gain measured. Only after long tests for crashes, with a switch | 1 | TRIAL |
| N33 | Upscaling FSR 1 and 2.2 with a scale | Used since step 1: slider "Points worked out" in the settings, FSR 2 below 1.0 | | A menu entry for weaker cards and larger screens | 2 | USE |
| N34 | Coarser shading at the edge of the picture (VRS) | Off | | +10.7 % at 1080p in the manual's example on another card [M]; nothing here while the processor is the brake | 3 | LATER |
| N35 | Coarser meshes far away by a threshold for each thing (`lod_bias`) | Automatic, never tuned | GTA V is praised for its stages of detail [9] | Trees, vehicles, furniture; watch for popping | 2 | TRIAL |
| N36 | Shader baker on export, new in 4.5 [11] | No export set up | | When the game is handed out as a program: shorter first start | 2 | LATER |
| N37 | `VisibleOnScreenNotifier3D` | Own distance checks | | Stop what nobody sees. Never lets anyone vanish (E1) | 2 | TRIAL |

### People and ways

| Id | Godot can | Mizan today | Real life and large games | For Mizan | Value | Stage |
|---|---|---|---|---|---|---|
| N38 | `NavigationServer3D` with walkable areas made while playing | Own way-finding on points (`pavements.gd`, `keepers.gd`) | One walks round a fallen stall | Ways round new obstacles, in parks and rooms | 2 | TRIAL |
| N39 | Avoidance (`NavigationAgent3D`): people make room for each other | By hand | People step aside early | Crowding in doorways, E20. First measure with 60 people | 2 | TRIAL |
| N40 | AI in stages of detail (own work, no feature of Godot) | Partly, by distance | Assassin's Creed Unity swaps simple for detailed people unnoticed [12] | Persons stay the same person (E1, E2) | 1 | USE |

### Sound

| Id | Godot can | Mizan today | Real life and large games | For Mizan | Value | Stage |
|---|---|---|---|---|---|---|
| N41 | `AudioStreamRandomizer`: several recordings, slightly changed each time | One player per sound, own code | No two steps sound the same | Steps, doors, crashes, goods. Needs more recordings (`DEFERRED:AUDIO-01`) | 1 | USE |
| N42 | `Area3D` with its own echo and sound bus | Muffled outside sound by one filter (`acoustics.gd`) | Hitman treats rooms and doors as a net through which sound travels [13] | Masjid, tunnel, stairs, small room each sound their own way | 2 | USE |
| N43 | Doppler, direction in which a source speaks | Doppler used since step 1 for traffic, trains and the camera | A passing car changes its pitch | Traffic, trains, sirens. Small | 2 | USE |
| N44 | `AudioStreamInteractive`, `AudioStreamSynchronized` | Not used | | Layers of an engine by speed and load (C8); music only if the user wants it | 2 | TRIAL |

### Hand, screen, tests

| Id | Godot can | Mizan today | Real life and large games | For Mizan | Value | Stage |
|---|---|---|---|---|---|---|
| N45 | **Gamepads:** sticks, triggers, rumble, tilt | **Nothing at all: not one line** | Usual in large games; driving with finely dosed pedals | Walking at any pace with the stick (A1), steering, rumble for kerb and crash | 1 | USE |
| N46 | `DrawableTexture2D`, new in 4.7 [10] | None | Death Stranding redraws a map of prints as people walk [14]; in RDR2 mud keeps the prints [15] | Prints in sand and wet ground, dirt on cars, fogged glass | 2 | TRIAL |
| N47 | Reading aloud of menus, other languages (`TranslationServer`) | English in the code; people can be spoken by the system voice | | Before the texts grow further. Arabic runs from right to left; its texts go to a person of knowledge | 3 | LATER |
| N48 | `MovieWriter`: films with every single picture | Films with a picture each 0.7 to 0.9 s | | Finds flicker and twitches of one picture, the gap named in the audit (L5) | 1 | USE |

## 3. What this changes in the way ahead

- **F1 walk and body:** build on `AnimationTree` with root motion (N1, N2) and the new hand and foot solvers (N4), and compare it with our own `alive.gd` on one body in the test street before replacing anything.
- **F2 camera:** Godot has no ready one. Rays that feel ahead for what will come between camera and player are the known way [16]; stencil (N26) and adapting brightness (N17) help.
- **F3 vehicles:** one `RigidBody3D` with our own wheels (N12), not `VehicleBody3D` (N11).
- **F4 actions:** abort of the one-shot (N1), check before each shift (N10), hand on a target (N4).
- **Speed:** our scripts first (N31, N30), then the drawing thread as a trial (N32).

**The first package I would take,** cheap and seen at once: N48 (so that we see faults), N18 reflections, N19 decals, N24 headlights, N9 and N10, N43 Doppler, N33 as a menu entry. Then N45 gamepad. The trials belong to the foundation they serve.

## 3b. Checked for T1 to T4a (the user, 29 December 2026)

"Tried" means measured or filmed against what we have; the result is written here when it is done.

| Task | Feature | Decision |
|---|---|---|
| T4 light on the pavement | `Decal` that shines (N19) | **Taken:** lies on kerb and slabs without a sheet of its own, fades by itself, nearly free (measured above) |
| T4 light on the pavement | `AreaLight3D` (N23) | To be tried for the one shop next to the player; 12 of them cost 2.3 ms at night, so never for all |
| T4 doors | `HingeJoint3D` (N13) | **Not taken for shops:** Jolt has no soft limits, and `hinged.gd` already stops for people and stays solid |
| T4 nights | SDFGI (N21, +2.0 ms and 530 MB) | **Tried and not taken:** 16 pictures side by side (`tools/run/pictures/nights.gd`). Hardly more to see than without; the true glow of the city sky as light of the surroundings shows people and road, for nothing |
| T4 nights | Brightness that adapts (N17) | Not taken now: with the glow of the sky nothing is too dark any more, and it can pump |
| T1 walk | `AnimationTree` with blend by speed and abort (N1), root motion (N2) | Not tried yet. The faults of the walk were in our own data and foot holding, a tree would have shown the same; comes with `gait.gd` |
| T1 feet and hands | `TwoBoneIK3D` (N4), `LimitAngularVelocityModifier3D` (N5) | To be compared with `alive.gd` for look and for cost with many people |
| T2 speed | `WorkerThreadPool` (N31), drawing thread (N32), `VisibleOnScreenNotifier3D` (N37), no node per thing (N30) | N31 first, on traffic and people; N32 only as a switch after a long test for crashes |

## 4. Not found or not proven

How GTA, RDR2 or Forza compute grip and springs; how large games set adapting brightness; figures for `SpringBoneSimulator3D`, avoidance or the new solvers with many people in Godot; whether a motion matching add-on runs on 4.7.
Whether trails appear with FSR 2.2 behind people and leaves; whether the drawing thread crashes in Mizan; all costs on another computer.

## 5. Not for Mizan

Looked at as groups by name, not one by one: 2D (`Node2D`, `Shape2D`, tile maps), virtual reality (`XR`, `OpenXR`), playing together over a network, phones and browsers (Java, JavaScript, touch), editor tools and visual shaders (111 classes), building with simple solids (`CSG`, `GridMap`: our things come from Blender),
import and packing helpers, stand-ins, encryption, camera and microphone. Playing together could become a question of its own one day; it would change nearly every system.

## Sources

[M] Manual of Godot 4.7: https://docs.godotengine.org/en/4.7/ (pages on resolution scaling, variable rate shading, Jolt, ragdolls, soft bodies, light, `VehicleBody3D`, `ProjectSettings`) ·
[1] https://www.naughtydog.com/blog/naughty_dog_at_gdc_2021 · [2] https://godotengine.org/releases/4.6/ · [3] https://gamedeveloper.com/design/using-vorticles-to-simulate-wind-in-i-ghost-of-tsushima-i- ·
[4] https://wccftech.com/rockstar-euphoria-evolved-rdr2/ · [5] https://forum.godotengine.org/t/active-ragdolls-in-godot-jolt-is-it-even-possible/117047 ·
[6] https://arxiv.org/pdf/2306.14730 and https://image-ppubs.uspto.gov/dirsearch-public/print/downloadPdf/11203354 · [7] https://nrl.northumbria.ac.uk/44339/ ·
[8] https://www.ncbi.nlm.nih.gov/books/NBK11525/ and https://en.wikipedia.org/wiki/Adaptation_(eye) · [9] https://www.adriancourreges.com/blog/2015/11/02/gta-v-graphics-study/ (and part 2) ·
[10] https://godotengine.org/releases/4.7/ · [11] https://godotengine.org/releases/4.5/ · [12] https://www.gdcvault.com/play/1022141/Massive-Crowd-on-Assassin-s ·
[13] https://twvideo01.ubm-us.net/o1/vault/gdceurope2015/Boev_Stepan_Sound%20Propagation%20in.pdf · [14] https://mamoniem.com/behind-the-pretty-frames-death-stranding/ ·
[15] https://gamedev.net/forums/topic/700247-snow-physics-in-red-dead-redemption-2/5396779/ (a player's observation) · [16] https://www.unrealengine.com/tech-blog/six-ingredients-for-a-dynamic-third-person-camera

Read in full or in the passages used: the release pages, the manual pages, the GTA V study. The others as search summaries. Where "Real life and large games" has no number, it is everyday knowledge or our own view.
