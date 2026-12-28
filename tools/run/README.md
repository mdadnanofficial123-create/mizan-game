# Test and push scripts

They work from any working copy: `env.sh` finds the paths, and each copy keeps its logs in its own `.run` folder (not in git), so several copies can test side by side.
All jobs share one queue (`mizan_run.sh`), which keeps memory free.

| Script | Does |
|---|---|
| `few.sh <bot> <bot>` | Script check and these bots. Start it in `godot_project` |
| `bots.sh` | All bots on a copy (`ONLY="a b"` for some) |
| `ship2.sh <commit> [nospeed or nopush]` | The full test of what stands in `final-set`, then the push to GitHub and into the user's own copy |
| `quick.sh <commit> <bots>` | Small changes, up to 120 lines |
| `mizan_run.sh light\|alone <command>` | The queue: two places, of these one for a run with a window; `alone` keeps all others out |
| `ab.sh <folder> <folder>` | Speed of two versions, through `mizan_run.sh alone` |
| `bl.sh <name>` | A Blender script of `tools/blender` that writes to `gear` |

`pictures/` holds small Godot scripts that set up a scene and save a picture (`-s <file>`, with a window).
`pictures/walks.gd` films a walk and a run from the side with real keys and prints what the player's camera does meanwhile: `bash tools/run/pic.sh walks .run/walks.png`.

`movie.sh <script> <name>` films every single picture (60 a second) into `.run/movies` and names moments that do not fit between their neighbours: flicker or jump. A change of camera is named too.
`pictures/step1.gd` films the faults of step 1 (`ONLY=water,camera,room,fall,wall,swim,bike,night,rain,wudu,prayer,duck,crash,sink,lampcost`); `TAG=a` lets two runs of `pic.sh` go side by side.
