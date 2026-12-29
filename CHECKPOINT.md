# Checkpoint: where the work stands right now

Whoever goes on (also after a limit or a crash) reads this first. It is rewritten and committed after every finished piece. Order of the work: `TASK_QUEUE.md`.

| | |
|---|---|
| Written | 30 December 2026 |
| Last finished | Cycle race and swimming race (`a3d5bc6`), bots `lakeside` and `sport` clean |
| Running | Full test and push of `a3d5bc6`: `.run/ship.log`. If the log does not end with a push, start again: `git -C ../final-set checkout -q --detach a3d5bc6`, then `tools/run/ship2.sh a3d5bc6` |
| In work | Noor Quarter, step 1 of `NOOR_QUARTER_PLAN.md` |
| Next small step | Whole houses in Blender: `bash tools/run/houses.sh` makes them, picture `.run/st/houses_0.png` and `_1.png`; then show them in the game, then the street layout |
| Not pushed | see `git log origin/main..HEAD` |
