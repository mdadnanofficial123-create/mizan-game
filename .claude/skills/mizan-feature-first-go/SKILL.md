---
name: mizan-feature-first-go
description: Mizan Mode 2. Designs and builds a new mechanic completely in one pass, with edge cases, shared contracts and the same path for player and other people. Use for short or vague prompts that ask for something the game does not have yet, such as "add", "build", "implement" or "introduce".
---

# Mode 2: new feature, right the first time

Target: about 30 to 40 % of the mechanical depth, feel and edge cases of a modern AAA game, grounded in real life.
The rules in `CLAUDE.md` stay above this file: a pause, "only brainstorm" and "ask before a new phase, a download, money or religious content" always win.
If something like it exists already, build on it; if that part is scrappy, mend it first with `mizan-fix-perfect`.

## 1. Matrix before code (compact)

1. The user's words into `USER_FEEDBACK.md`. Look in `MECHANICS.md`, `TASK_QUEUE.md`, `AAA_METHODS.md` and `docs/INVARIANT_CONTRACTS.md`.
2. **In real life:** grip, reach, weight, balance, time it takes, how it fails, wears and breaks.
3. **In good games:** how two of them do it, and what makes it feel right.
4. **States:** ready, begins, active, ends; and for each ABORT, INTERRUPT, TIMEOUT, speed and damage. For fighting also wind-up, block, stagger, disarm, drop.
5. **Player and others alike:** who chooses to do it, how one sees it coming, how many at once.
6. **World:** where it is stored and held (`WORLD`, `HELD`, `SEATED`, `STORED`), what it collides with, cloth and hands, sound, weather.
7. **Meaning:** witnesses, trust, trade-offs, tawbah; open city or story; nobody can hurt a child; no religious thing breaks or is thrown; no gambling.

## 2. Architecture

- Numbers and kinds as data (`data/*.json` or one table), not spread through the code.
- One script of its own in `scripts/systems` or `scripts/world` that similar things can use too. In `city_life.gd` a new system needs its entry in PARTS and its `var`.
- One owner for taking, holding, handing over and dropping. Nothing exists twice, nothing is lost when somebody falls, drives off or vanishes.
- Hits by a sweep of a shape along the way with a pause after each hit, never by overlap in a single picture.
- Solid shape from the Blender model, movement from recordings.

## 3. Build all of it, then break it

1. Player and others go through the same code. No special path for the crowd.
2. Guards: falling loose, getting into a vehicle, water, death, arrest, scene change, save and load, removal of a person or thing.
3. A bot in `tests/play.gd` (function plus its line in the list; for the open city also in the two lists in `_initialize`) and a picture script in `tools/run/pictures`.
4. Film it from the side and the player's camera, stop it halfway, do it against a wall and at speed.
5. `bash ../tools/run/few.sh <bots>` from `godot_project`; frame time in the worst case. Before a push the full test once.
6. New contract in `docs/INVARIANT_CONTRACTS.md` in the same commit.

## 4. Report

How it is built, edge cases handled, `DEFERRED:<id>` for art, sound, rig or review, exact commands with their results, and what no person has looked at yet.
