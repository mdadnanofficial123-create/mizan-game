# Checkpoint: where the work stands right now

Whoever goes on (also after a limit or a crash) reads this first. It is rewritten and committed after every finished piece. Order of the work: `TASK_QUEUE.md`.

| | |
|---|---|
| Written | 30 December 2026 |
| Last finished | Six whole houses in Blender out of the parts there are (`tools/blender/houses.py`, `bash tools/run/houses.sh`): medina, terrace with shop, small, half built, flats, workshop |
| Running | Full test and push of `a3d5bc6`: `.run/ship.log`. If the log does not end with a push, start again: `git -C ../final-set checkout -q --detach a3d5bc6`, then `tools/run/ship2.sh a3d5bc6` |
| In work | Noor Quarter, step 1 of `NOOR_QUARTER_PLAN.md` |
| Next small step | `scripts/world/whole_house.gd`: puts such a house into the game (materials, panes, solid boxes, light version far away); picture; then the street layout |
| Not pushed | see `git log origin/main..HEAD` |
