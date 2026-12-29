# The journey of Mizan

How the game came to be, what was learned, and where it may go. Written on 28 December 2026 from git, the project files and the user's own words.
State in short: `PROJECT_ONE_PAGER.txt`. Everything the user said, word for word: `USER_FEEDBACK.md`. Every pushed step: `HANDOVER.md`, section 10.

## What Mizan is

A Muslim life simulation for adults in a modern city that does not exist. One is born to the adhan, grows up, grows old, dies and is prayed for. Choices tilt the scale (mizan), people remember them, and tawbah is always open.
Beside the story there is an open city. The user wants it to stand beside big commercial games: real physics, recorded movement, models from Blender, smooth play.

## The way so far

| When | Chapter | What came | What it taught |
|---|---|---|---|
| 25 to 26 Dec 2026 | A desert quarter | First version: birth and childhood. Put on GitHub on 26 December | The user wanted a modern city, not a desert |
| 26 Dec, midday | Phase 1: the modern world | City with districts, traffic, people with a daily rhythm, furnished home, bicycle, bus, car, masjid, shop and market | The wishes grew faster than the plan: from 8 phases to 13, open world first, story later |
| 26 Dec, afternoon | Phases 2 to 5 | New bodies, action wheel, wudu and prayers, bag, phone, cooking, weather, water, wide city, 45 encounters | Very much in very little time, tested by bots, hardly played |
| 26 Dec, evening | Phase 5B, after the first play test | Blood, fighting, homes, railway, airport, boats, theft, settings, every building can be entered | "Clunky" movement, harsh sound and slow pictures came first in the feedback |
| 26 to 27 Dec, night | The look | Textures with relief, models from Blender for vehicles, houses, furniture; new sky and light; new people with real skin and hair | Things drawn by code never look good enough: Blender first, always |
| 27 Dec | Physics and sound | Gears, grip, damage, breaking glass, weight, wind, water that carries, echo and distance in sound; first recorded movements | Several sessions side by side need one place that joins them |
| 27 Dec | The bigger world | Island map and map of Mecca approved, curved roads, tiles that load, way to Crescent Heights | Paused by the user: first make what is there good |
| 27 Dec, evening | Things and crashes | 153 goods that fall, roll and break, stalls that break by material, vehicles solid as they are seen, people who fall loose | The game could hang after a crash; found and mended. Exact shapes for every asset became a rule |
| 28 Dec, morning | Push 1 (`4f2f5ea`) | No more heavy lag at stalls (11 to 14 pictures a second before, 35 to 50 after), houses change softly, tuned lens effects, one thing in the hand | Fewer things with real physics, as long as nobody can tell |
| 28 Dec, afternoon | Push 2 (`8be15a1`) | Stalls without a jerk, books, umbrella and torch with two states, live wardrobe, fridge and stove, jumping out of a moving vehicle | Order by what somebody notices first |
| 28 Dec, night | Push 3 (`38f3133`) | Everyday moves with stairs, scenes for namaz, wudu, Qur'an and library, keepers who can be helped, bikes one gets on and off, ducks and cats, 87 pictures a second | 70 of 70 bots clean, and still a few minutes of play showed many faults |
| 28 Dec, late evening | Audit, no push of game code | 60 play scripts filmed and looked at, 146 findings (`docs/AUDIT_2026-12-28.md`) | A clean test says nothing about how it looks |
| 28 Dec, night | Godot looked through, no push of game code | 48 points of the engine compared with Mizan, real life and large games; costs measured (`docs/GODOT_CAPABILITIES.md`) | Measure first where the time goes: the processor, not the graphics card, was the brake |
| 28 Dec, late night | Step 1 of the audit (`eef1445`) | The 15 small faults and the cheap features of Godot: water, camera, motorbike that falls, headlights, dents, room reflections, ground marks | A bot can pass without asking anything: the one for the water stall never measured the hand |
| 29 Dec | Camera (`42c1e0b`) | One owner for every view, gliding instead of jumping, thin things fade before the player, train from inside, new settings. The story gets a full plan, the world its tasks | The bots had been clean before; only the films showed the camera inside a house wall and a wudu without hands |

Size at push 3: about 50,000 lines of game code in 210 scripts, 70 bots with 1477 checks.

## The turning point: feedback on push 3

The user played for a few minutes and found: a walk that looks bad, a jerk when a vehicle tips over, a camera that climbs, an umbrella that does not follow the hand, water that moves one across the city, people who vanish,
passing through a car, and "thousands and thousands of issues" more. Their question: are we building on the right foundation?

What was found when looking for the causes (details: `docs/INVARIANT_CONTRACTS.md`, `BUG_LOG.md`):

1. **Features were stacked on weak foundations.** 31 scripts take over the player, each in its own way. Driving and rolling over are two systems. Four places know what is in the hand.
2. **The tests asked the wrong question.** They ask whether something happens, not whether it looks and feels right. The movement test was clean while the walk looked like a crouched stride.
3. **Tasks were finished, not thought through.** How a thing happens in real life has to come before the code.

## What stays true from all of it

- Real life first, then good games, then code. Film first, bots second.
- Blender for models, recordings for movement, one exact solid shape for each thing.
- Smooth play before the number of things.
- One owner for each state, and every action can be stopped halfway.
- Small finished pushes instead of many half good ones.
- Religion with care: a person of knowledge checks before anything counts as finished; nobody can hurt a child; tawbah is always open.

## Where it goes

**Decided on 28 December 2026:** Mode 1, in the order of the audit. First the small faults (built), then the four foundations, each after its plan was shown:

1. **Four foundations first:** walk and body, camera, one physical body for vehicles, one system for all actions.
2. **One test street** with one person, one car, one stall and one umbrella. Only when it feels right to the user does the rest follow.
3. **Engine:** stay with Godot, because the faults found lie in our own foundations. If the street still does not feel right, the same street is tried in Unreal before more is built.

The other ways on offer: only walk and camera as a trial; the test street in Unreal first; only the faults that were named.

**After that, as planned before** (order and details in `TASK_QUEUE.md`): living streets with smarter people; many more people and vehicles; driving and crashes; fighting and climbing; a larger and finer city; touch and use everything; wide world and free time.

**Later, each only after a yes:** police, court and prison; places, work and trade; the Mizan engine; home, family and calendar; story from childhood to old age, pilgrimage; Noor Quarter and Mecca (after review); voices, music, final picture and release.

**29 December 2026, night:** push `fb11849` brought the walk the user chose (three rounds of films until it was right), quiet map, shops that close at night. After it: old people with their own walk, sneaking, proper shop names, a modern map, and stutters found by asking each system by itself. Lesson: what felt like slow physics was somebody taking off their shoes.

**29 December 2026, morning:** `5187f52` went out while the user slept, and the actions were begun: the umbrella became one thing in the hand, nobody ends inside a car any more, and the game can be played with a controller. Lesson: a mended thing (the forgiving jump key) can break another one (a hop after each climb); only watching the height of the feet showed it.

**29 December 2026, midday:** `9d0695e` brought the actions and the controller. Then the vehicles: the jerk the user felt on tipping was one single picture in which the model stood upright again. Lesson: measure the place of the model from step to step; the number showed 1.3 m where the eye only felt a jerk.

**29 December 2026, afternoon:** `3adb810` brought vehicles and everyday moves. Then prayer rows, sleeves, the bus and the train without a dark screen, and clothes. Lesson: an old line that carried the player along the middle of the bus lived on beside the new owner and made a jump of 3 m; look for the old owner first.

**29 December 2026, night:** `afda39d` filled the far streets with light figures at no cost. Then people began to think: who sees a wrong, decides by who they are, and the police know only what somebody has told them. Lesson: the user said people still vanish; the case first suspected was innocent, the real one was a clock that took the hurt away in full view. Ask for every place where a person is switched off, not only the one named.

**29 December 2026, `ef553c8`, hands as recorded:** the user saw it rightly: the recordings were good, the way onto our bodies lost the fingers. Now Blender puts them on each body. Direction from here: better recordings with fingers, CMU goes when everything has one. Lesson: some recordings are weak themselves (claws on a pushed crate); look at the recording before blaming the transfer.

**29 December 2026, `1ffb2b5`, three quick tasks, and a change of direction:** vehicles fall all the way, hips are calmer, small sights mended. The user parks the polishing of movements and models: from here the game grows by things to do, police and jail, the whole island and the story.

**What only others can give:** a person of knowledge for wudu, prayer, Arabic, tawbah and texts; a recorded adhan; somebody who plays it often and says what feels wrong.
