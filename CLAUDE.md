# Mizan: working rules

Read `PROJECT_ONE_PAGER.txt` first for progress and the next step, then `GAME_SPEC.md`, then the plan for the current phase.

## Keep the project files current

At the end of every step, before committing, and in the same commit:

1. `PROJECT_ONE_PAGER.txt`: date, NOW, step checklist, known gaps, decisions and history. Keep it to about one page.
2. The current phase plan: its status line, and anything that turned out different from the plan.
3. `GAME_SPEC.md`: only if a game rule, file location, data format or test changed.
4. `ASSET_MANIFEST.json`: only if an asset was added, replaced or retired.

Write down the user's decisions as soon as they are made. Record only what was really built and tested.
Write what is not tested or not finished as plainly as what is.

## Working with the user

- Explain each phase and get approval before starting it. Show the result at every "Check with you" point.
- Push each new feature or fix to GitHub on its own, once its tests pass and it has been checked, and tell the user
  in a short note what was pushed. They test it on another computer. (User, 26 December 2026.)

- Work in batches: build 3 to 4 things, then one full test of them together, and mend what it finds in one go. Give a short
  overview of all tasks and their stage at regular intervals. (User, 27 December 2026.)

## Checks

- Run all the bots after each batch of 3 to 4 changes and always before a push (see Tests in `GAME_SPEC.md`).
- Small updates (at most about 120 changed lines, nothing that touches saves, streets or the world) go faster: script check,
  the bots `start travel drive save settings` and those that fit the change, then push. The next batch gets the full test
  over them. (User, 27 December 2026: "test the small updates fast and push them quickly".)
- Never change the `id` of an existing choice or mission. Old saves must keep opening.
