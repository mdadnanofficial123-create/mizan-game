# Mizan (Godot 4.7.2): working rules

Target (user, 28 December 2026): about 30 to 40 % of the mechanical depth, feel and edge cases of a modern AAA game, grounded in real-world physics and open-world systems, always within Mizan's limits:
its ethics, the safety of children, tawbah always open, and the line between the open city and the story.

## Which way to work, also for short or vague prompts

- **Mode 1, fix and perfect:** "fix", "make realistic", "polish", "de-scrappy", "stop patching", or a complaint from playing. Load and follow `.claude/skills/mizan-fix-perfect/SKILL.md`.
- **Mode 2, new feature right the first time:** "add", "build", "implement", "introduce". Load and follow `.claude/skills/mizan-feature-first-go/SKILL.md`.
- Unclear: Mode 1 for what exists, Mode 2 for what is new.
- Above both stand the user's words and the rules below: a pause, "just brainstorm" and "ask first" are kept. The modes save questions about routine engineering, nothing else.

## Never broken

1. **One owner** for each state and its changes, one for each solid shape, one for where a thing is (`WORLD`, `HELD`, `SEATED`, `STORED`). Nothing exists twice, no script changes the state of another behind its back.
2. **Every action can be stopped:** `ABORT`, `INTERRUPT`, `TIMEOUT`, speed and damage each have a way out. Nobody is teleported, no solid shape is dropped in the middle, control comes back only when the body stands free.
3. **Clean bots are not "done".** They do not see a bad walk, things passing through each other, jumps in place or slow pictures. Film it and look.
4. **Honest gaps:** what needs recorded sound, a Blender model or rig, or a person of knowledge gets the contract and the mark `DEFERRED:<id>`. Never fake it.
5. **Proof before "finished":** run the checks that fit and give their exact result.

The state of each contract: `docs/INVARIANT_CONTRACTS.md`. Change it in the same commit as the system.

## Where to read

New here, or without context: read `HANDOVER.md` first, it explains everything from the start. How the game came to be and where it goes: `JOURNEY.md`.

Read `PROJECT_ONE_PAGER.txt` first for progress and the next step, then `GAME_SPEC.md`, then the plan for the current phase.

## Keep the project files current

At the end of every step, before committing, and in the same commit:

1. `PROJECT_ONE_PAGER.txt`: date, NOW, step checklist, known gaps, decisions and history. Keep it to about one page.
2. The current phase plan: its status line, and anything that turned out different from the plan.
3. `GAME_SPEC.md`: only if a game rule, file location, data format or test changed.
4. `HANDOVER.md`: sections 3, 4, 8 and 9 when the state, the next steps, a branch or a known fault changed.
5. `ASSET_MANIFEST.json`: only if an asset was added, replaced or retired.
6. `docs/INVARIANT_CONTRACTS.md`: when a system named there changed. `JOURNEY.md`: after each push and each change of direction.

Every feedback of the user goes into `USER_FEEDBACK.md` at once, word for word with date and status, before the work on it begins; nothing in it is ever removed (user, 28 December 2026).
Write down the user's decisions as soon as they are made. Record only what was really built and tested.
Write what is not tested or not finished as plainly as what is.

## Working with the user

- Explain each phase and get approval before starting it. Show the result at every "Check with you" point.
- Push each new feature or fix to GitHub on its own, once its tests pass and it has been checked, and tell the user
  in a short note what was pushed. They test it on another computer. (User, 26 December 2026.)

- Work in batches: build 5 to 6 things, then one complete test of them together, and mend what it finds in one go. Go fast where work
  repeats or cannot break anything; go step by step where something could break. Give a short overview of all tasks and
  their stage at regular intervals. (User, 27 December 2026; before that it was 3 to 4.)

- Small tasks that do not touch the same files run side by side, each in a working copy of its own; one place joins them, and one full test covers all of it together. Look at pictures and film strips of
  what was built and judge them, not only the bots. Code is modular and used again; tokens are spent sparingly. A stable version goes to GitHub and into the user's own copy. (User, 28 December 2026.)

- Glitches, flickers and bugs are mended on the way, one at a time, wherever they are found. Each goes into `BUG_LOG.md` and into the note to the user: where, what one saw, the cause, what was changed.
  If it may be meant to be so, ask before changing it. (User, 28 December 2026.)
  A fault is solved as a class, not as the one case that was found: find the cause, look for every other place in the game with the same cause, think through the edge cases, mend it at the one place all of them share,
  and let a test look for the whole class. `BUG_LOG.md` says which other places were looked at. (User, 28 December 2026.)
  Before going after a fault, look whether a task in `TASK_QUEUE.md`, `MECHANICS.md` or `BLENDER_LIST.md` will solve it anyway, also indirectly; then only note it there. (User, 28 December 2026.)

- Nothing pops up or vanishes suddenly in sight: between the simple and the detailed version of a thing there is a soft change, without a loss of speed. The haze (volumetric fog) is there to help hide it. (User, 28 December 2026.)

- Smooth play comes before the number of things: every new asset or physics feature has to stay inside a budget of frame time, measured in the worst case (stalls broken, crashes, crowds), not only on a quiet drive.
  The number of loose things may be limited for it, as long as it still feels real. (User, 28 December 2026.)

- Think of Mizan as a modern AAA open-world game, and design every part that way: realistic high-quality assets and picture, and physics that is real where one can notice it and calculated cheaply where one cannot.
  When in doubt how large games solve something, look it up and take what fits this engine and the user's computer. (User, 28 December 2026.)

- Work ahead without being asked: smallest and quickest wins first, several small tasks side by side where they do not touch the same files, and what a look-up of large games teaches (`AAA_METHODS.md`).
  Only what has to open the game in Godot is held to one or two at a time. Faster work never costs quality, realism, picture, physics or pictures per second. (User, 28 December 2026.)

- Order of work: first what brings most, which is what somebody who is shown the game notices in the first minutes (picture, smooth play, movement, living streets, driving), and among things of like worth the quickest first. Each push takes as many tasks as can run side by side: tasks are sorted into lanes by the files
  they touch, and whoever opens a file does everything that waits for the same file in one go. Computer first: one or two copies of the game at a time. (User, 28 December 2026.)
- Mechanics are thought of widely: a thing may have several states and uses (an umbrella is open against rain or closed to strike with), where it makes sense, not everywhere. (User, 28 December 2026.)

- Use what Godot offers: before each task look into `docs/GODOT_CAPABILITIES.md` and take the feature of the engine that fits before writing one's own, provided that it looks better or runs smoother, is stable and stays inside
  the budget of frame time. Where it is experimental or faulty, take a safer way and write the reason into that file. (User, 28 December 2026.)

- Look at the game as somebody who plays it for the first time, and bring gaps and ideas unasked: a move that nothing sets off, a thing that only shows text, a scene that deserves more. A short list with a recommendation for each;
  it stands in `TASK_QUEUE.md` under IDEAS FOR THE USER, and the user decides. (User, 28 December 2026.)

- An obvious addition is always a yes and is built without asking, provided that it is implemented correctly, makes the game as a whole better, costs no frames and makes nothing worse in any way.
  Still asked first: what is not obvious, new phases, downloads, money, licences with new conditions, and what religious content says. (User, 28 December 2026.)

## Assets

- Every asset is modelled in high quality in Blender by a script in `tools/blender`, not drawn by game code. It is made of
  separate, named parts that similar objects can use again (a canopy, its lines, its slider, its pack), and its behaviour sits
  in a script of its own that other objects can use too. Every object behaves with real-world physics: weight, momentum,
  drag, balance, contact, breaking. (User, 27 December 2026.)

- That holds for everything one sees: whole buildings with walls and roof, landmarks, roads, pavements, bridges, walls, ground details. Game code only places, joins and moves models.
  What code still draws stands in `BLENDER_LIST.md` and is replaced district by district. (User, 30 December 2026.)

- Every animation comes from real motion capture. Make one by hand only when a search of the libraries in `third_party/motion`
  and of the web found no recording whose licence allows use in a game, and write it into the list of hand-made moves in
  `tools/motion/README.md` with what was searched. (User, 27 December 2026.)

- The solid shape is checked for every single asset, and it is taken from the Blender model. An asset that is not modelled in Blender yet is modelled first and
  gets its solid shape then. A broken piece has the shape of the piece. (User, 27 December 2026.)

## Checks

- Bots are not enough: whoever builds something also plays it through like an expert tester of a large studio, from close by and in motion (hands, feet, weight, camera, light, odd cases). What does not look real is mended or stays out of the push. (User, 28 December 2026.)
- Run all the bots after each batch of 5 to 6 changes and always before a push (see Tests in `GAME_SPEC.md`).
- Small updates (at most about 120 changed lines, nothing that touches saves, streets or the world) go faster: script check,
  the bots `start travel drive save settings` and those that fit the change, then push. The next batch gets the full test
  over them. (User, 27 December 2026: "test the small updates fast and push them quickly".)
- Never change the `id` of an existing choice or mission without need. Saves from before a push need not open after it (user, 29 December 2026: "Remove old saves don't worry about them"); a save made in the current version must.
