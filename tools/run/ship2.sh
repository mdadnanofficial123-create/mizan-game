# ship2.sh <commit> [nospeed|nopush]: the full test of what stands in final-set, then the push. The light extra tests run beside the bots; a fault stops it before the slow rest.
# "nospeed" leaves out the speed comparison, "nopush" stops when all is clean.
. "$(dirname "${BASH_SOURCE[0]}")/env.sh"; W="$SHIP"; O="$S/ship_$1.txt"
[ "$(git -C "$W" rev-parse --short HEAD)" = "$1" ] || { echo "NOT PUSHED: final-set is not at $1"; exit 1; }
rm -f "$S"/extra_*.txt "$S/bots.out" "$S"/run/*.log; t0=$SECONDS
NOSOAK=1 bash "$R/gate.sh" "$W" > "$O" 2>&1 & GATE=$!
extra() { t=$1; shift; LEAN_MESHES=1 bash "$Q" light timeout 200 "$G" "$@" --path "$S/snap/godot_project" -s tests/$t.gd </dev/null > "$S/extra_$t.txt" 2>&1; echo "EXIT $?" >> "$S/extra_$t.txt"; }
# The copy of the project is ready once the first bot has written its log.
while kill -0 $GATE 2>/dev/null && { [ ! -e "$S/bots.out" ] || ! ls "$S"/run/*.log >/dev/null 2>&1; }; do sleep 2; done
extra roads --headless & extra map --headless & extra street_line --headless & extra leave --resolution 640x360 &
wait
grep -q "^bots exit 0" "$O" || { echo "NOT PUSHED: bots not clean, $((SECONDS-t0)) s"; grep -E "FAIL|SCRIPT|clean:" "$O" | head -8 | cut -c1-220; exit 1; }
extra island_stress --resolution 640x360   # It counts stutters, so nothing runs beside it.
r=0; for t in roads map street_line leave island_stress; do f="$S/extra_$t.txt"
  grep -q "^EXIT 0" "$f" && grep -q PASS "$f" && ! grep -qE "FAIL|SCRIPT ERROR|Failed to create|not enough room" "$f" || { r=1; echo "$t: $(grep -E 'FAIL|SCRIPT ERROR|EXIT' "$f" | head -3 | cut -c1-200)"; }; done
[ $r = 0 ] || { echo "NOT PUSHED: extra tests"; exit 1; }
echo "bots and extra tests clean after $((SECONDS-t0)) s"
if [ "$2" = nospeed ]; then echo "speed not compared this time"
else echo "=== SPEED old new old new" >> "$O"; bash "$Q" alone bash "$R/ab.sh" "$MAIN" "$W" >> "$O" 2>&1; grep "mean fps" "$O"; fi
[ "$2" = nopush ] || bash "$R/autopush.sh" "$1" "$W" "$O"; echo "$((SECONDS-t0)) s in all"
