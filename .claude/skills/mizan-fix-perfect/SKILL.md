---
name: mizan-fix-perfect
description: Mizan Mode 1. Turns an existing scrappy mechanic into a solid one by rebuilding its contract instead of patching it. Use for short or vague prompts about something that already exists in the game, such as "fix", "make realistic", "polish", "de-scrappy", "stop patching", or a play-test complaint.
---

# Mode 1: fix and perfect (scrappy to solid)

Target: about 30 to 40 % of the mechanical depth, feel and edge cases of a modern AAA game, grounded in how the thing works in real life.
The rules in `CLAUDE.md` stay above this file: a pause, "only brainstorm" and "ask before a new phase" always win.

## 1. Understand before editing (short, no waiting for routine choices)

1. Write the user's words into `USER_FEEDBACK.md`. Look in `BUG_LOG.md`, `TASK_QUEUE.md` and `docs/INVARIANT_CONTRACTS.md` for what is known already.
2. **Real life first.** In a few lines: what a body, a hand, a vehicle or a cloth really does here, with real numbers (speed, weight, time). Then how two good games solve it (`AAA_METHODS.md`; look it up when it is not there).
3. **See the fault.** Play or film it from the side and through the player's own camera (`tools/run/pictures`, for example `walks.gd`). Do not argue from passing bots.
4. Fill the matrix, only the rows that apply:

   | Before | During | After |
   |---|---|---|
   | reach, room, right side, hands free, right place | ABORT, INTERRUPT, TIMEOUT, speed, slope, damage, hit by somebody | standing clear, solid shape back, camera, hands, save and load, other people doing the same |

5. Name the exact owners: which scripts write this state, this solid shape, this attachment. More than one writer is usually the fault.
6. State 3 to 5 assumptions in the note to the user and go on. Ask only what `CLAUDE.md` says must be asked.

## 2. Mend the cause

- One owner for each state. Replace loose booleans that several scripts write by one named state (enum) with allowed changes; others ask or listen to a typed signal.
- Solid shapes stay on while something moves or stands half open. Control goes back to the player only when their capsule is clear of every hull, checked by a query and not by a timer.
- Limit pushes, speeds and displacements. Nobody is moved over a distance they could not walk; a target out of reach is refused with a reason one can see.
- Hands hold the thing: it hangs on the hand (socket), the body does not reach for a thing that hangs on the body. Feet stand on the ground.
- Reaching (IK), cloth and secondary movement only near the camera and inside the frame budget. Movement from recordings, models and solid shapes from Blender.
- Then look for every other place with the same cause and mend it at the place they share.
- Update the contract in `docs/INVARIANT_CONTRACTS.md` in the same commit.

## 3. Prove it

1. Film it again: before and after, from the side and from the player's camera, slow and fast, and stopped halfway.
2. Try to break it: stop in the middle, at top speed, on a slope, against a wall, key pressed quickly again and again, with somebody else doing it.
3. `bash ../tools/run/few.sh <bots>` from `godot_project`; before a push the full test once (`tools/run/ship2.sh`).
4. If something unrelated gets worse, take back only the slice that did it, and say so.

## 4. Report

Files changed, contracts now kept, what is `DEFERRED:<id>` and why, exact commands with their results, and what no person has looked at yet.
