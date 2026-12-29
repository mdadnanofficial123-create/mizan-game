# ship2.sh <commit> [nospeed|nopush]: the full test of what stands in final-set, then the push. The light extra tests run beside the bots; a fault stops it before the slow rest.
# "rest <tested commit>": after a full run whose fault lay in a test. Only if nothing but tests changed since then: the bots that failed
# run again, and it goes on behind the bots.
# "nospeed" leaves out the speed comparison, "nopush" stops when all is clean.
. "$(dirname "${BASH_SOURCE[0]}")/env.sh"; W="$SHIP"; O="$S/ship_$1.txt"
[ "$(git -C "$W" rev-parse --short HEAD)" = "$1" ] || { echo "NOT PUSHED: final-set is not at $1"; exit 1; }
t0=$SECONDS
extra() { t=$1; shift; LEAN_MESHES=1 bash "$Q" light timeout 200 "$G" "$@" --path "$S/snap/godot_project" -s tests/$t.gd </dev/null > "$S/extra_$t.txt" 2>&1; echo "EXIT $?" >> "$S/extra_$t.txt"; }
if [ "$2" != rest ]; then rm -f "$S"/extra_*.txt "$S/bots.out" "$S"/run/*.log
NOSOAK=1 bash "$R/gate.sh" "$W" > "$O" 2>&1 & GATE=$!
# The copy of the project is ready once the first bot has written its log.
while kill -0 $GATE 2>/dev/null && { [ ! -e "$S/bots.out" ] || ! ls "$S"/run/*.log >/dev/null 2>&1; }; do sleep 2; done
extra roads --headless & extra map --headless & extra street_line --headless & extra leave --resolution 640x360 &
wait
grep -q "^bots exit 0" "$O" || { echo "NOT PUSHED: bots not clean, $((SECONDS-t0)) s"; grep -E "FAIL|SCRIPT|clean:" "$O" | head -8 | cut -c1-220; exit 1; }
else
  git -C "$W" diff --name-only "$3" "$1" | grep -vE '^(godot_project/tests/|tools/run/)|\.uid$' | grep -q . && { echo "NOT PUSHED: more than tests changed since $3"; exit 1; }
  cp "$S/ship_$3.txt" "$O"; cd "$W/godot_project"
  for b in $(grep -oE "[a-z_0-9]+\.log:(FAIL|SCRIPT)" "$O" | cut -d. -f1 | sort -u); do
    PLAN=$b bash "$Q" light timeout 300 "$G" --headless --fixed-fps 60 --path . -s tests/play.gd </dev/null > "$S/again_$b.txt" 2>&1; e=$?
    [ $e = 0 ] && grep -q PASS "$S/again_$b.txt" && ! grep -qE "FAIL|SCRIPT ERROR" "$S/again_$b.txt" || { echo "NOT PUSHED: $b fails again"; exit 1; }
    echo "AGAIN $b clean, $(grep -c PASS "$S/again_$b.txt") checks" | tee -a "$O"
  done
fi
extra island_stress --resolution 640x360   # It counts stutters, so nothing runs beside it.
r=0; for t in roads map street_line leave island_stress; do f="$S/extra_$t.txt"
  grep -q "^EXIT 0" "$f" && grep -q PASS "$f" && ! grep -qE "FAIL|SCRIPT ERROR|Failed to create|not enough room" "$f" || { r=1; echo "$t: $(grep -E 'FAIL|SCRIPT ERROR|EXIT' "$f" | head -3 | cut -c1-200)"; }; done
[ $r = 0 ] || { echo "NOT PUSHED: extra tests"; exit 1; }
# Smooth play: the worst cases, one by one and alone on the computer. A bot without a window does not notice lag.
alone() { t=$1; n=$2; res=$3; shift 3; env "$@" bash "$Q" alone timeout 150 "$G" --path "$S/snap/godot_project" --resolution $res --disable-vsync -s tests/$t.gd </dev/null > "$S/extra_$n.txt" 2>&1; echo "EXIT $?" >> "$S/extra_$n.txt"
  grep -q "RESULT $t: PASS" "$S/extra_$n.txt" && ! grep -qE "SCRIPT ERROR|SHADER ERROR" "$S/extra_$n.txt" || { echo "$n: $(grep -E 'FAIL|SCRIPT|EXIT' "$S/extra_$n.txt" | head -3 | cut -c1-200)"; r=1; }; }
for w in stalls shop cars crowd; do alone lag lag_$w 1920x1080 ONLY=$w; done; alone approach approach 1280x720 A=1
[ $r = 0 ] || { echo "NOT PUSHED: lag or sudden change"; exit 1; }
bash "$Q" light timeout 200 "$G" --path "$S/snap/godot_project" --resolution 1920x1080 --disable-vsync -s tests/soak.gd </dev/null > "$S/extra_soak.txt" 2>&1 && ! grep -qE "SCRIPT ERROR|Parse Error" "$S/extra_soak.txt" || { echo "NOT PUSHED: long drive"; exit 1; }
echo "bots and extra tests clean after $((SECONDS-t0)) s"
if [ "$2" = nospeed ]; then echo "speed not compared this time"
else echo "=== SPEED old new old new" >> "$O"; bash "$Q" alone bash "$R/ab.sh" "$MAIN" "$W" >> "$O" 2>&1; grep "mean fps" "$O"; fi
[ "$2" = nopush ] || bash "$R/autopush.sh" "$1" "$W" "$O"; echo "$((SECONDS-t0)) s in all"
