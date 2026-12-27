# gate.sh <folder of the repository>: import, speed trip (alone), all bots (through the shared queue). Pushes nothing.
. "$(dirname "${BASH_SOURCE[0]}")/env.sh"
date +"start %T"; cd "$1/godot_project"
bash $Q light timeout 300 "$G" --headless --path . --import </dev/null 2>&1 | grep -A2 "ERROR" | head -8
if [ -z "$NOSOAK" ]; then SOAK_SECONDS=${SOAK:-45} bash $Q alone timeout 110 "$G" --path . --resolution 1920x1080 -s tests/soak.gd </dev/null 2>&1 | grep -E "fps|HITCH|SCRIPT|at:" | cut -c1-190 > $S/soak.txt; grep -v HITCH $S/soak.txt; echo "hitches $(grep -c HITCH $S/soak.txt)"; sort -t' ' -k2 -n -r <(grep HITCH $S/soak.txt) | head -4; fi
SRC="$(cygpath -w "$PWD")" bash $R/bots.sh </dev/null > $S/bots.out 2>&1; echo "bots exit $?"; tail -25 $S/bots.out; date +"end %T"
