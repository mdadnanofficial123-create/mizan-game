# ship2.sh <commit> [nospeed]: like ship.sh, but the light extra tests run beside the bots, a fault stops it before the slow rest,
# and "nospeed" leaves out the speed comparison (for small changes; the user wants it after a few tasks, not after each).
S=C:/Users/minis/AppData/Local/Temp/claude/s/037170259108/scratchpad; W=/c/MyVibeGame/.claude/worktrees/final-set; O=$S/ship_$1.txt; Q=C:/Users/minis/AppData/Local/Temp/claude/mizan_run.sh
G=/c/Users/minis/Downloads/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe
[ "$(git -C $W rev-parse --short HEAD)" = "$1" ] || { echo "NOT PUSHED: final-set is not at $1"; exit 1; }
rm -f $S/extra_*.txt $S/bots.out; t0=$SECONDS
NOSOAK=1 bash $S/gate.sh $W > $O 2>&1 & GATE=$!
extra() { t=$1; shift; LEAN_MESHES=1 bash $Q light timeout 200 "$G" "$@" --path $S/snap/godot_project -s tests/$t.gd </dev/null > $S/extra_$t.txt 2>&1; echo "EXIT $?" >> $S/extra_$t.txt; }
# The copy of the project is ready once the first bot has written its log.
while kill -0 $GATE 2>/dev/null && { [ ! -e $S/bots.out ] || ! ls $S/run/*.log >/dev/null 2>&1; }; do sleep 2; done
extra roads --headless & extra map --headless & extra street_line --headless & extra leave --resolution 640x360 &
wait
grep -q "^bots exit 0" $O || { echo "NOT PUSHED: bots not clean, $((SECONDS-t0)) s"; grep -E "FAIL|SCRIPT|clean:" $O | head -8 | cut -c1-220; exit 1; }
extra island_stress --resolution 640x360   # It counts stutters, so nothing runs beside it.
r=0; for t in roads map street_line leave island_stress; do f=$S/extra_$t.txt
  grep -q "^EXIT 0" $f && grep -q PASS $f && ! grep -qE "FAIL|SCRIPT ERROR|Failed to create|not enough room" $f || { r=1; echo "$t: $(grep -E 'FAIL|SCRIPT ERROR|EXIT' $f | head -3 | cut -c1-200)"; }; done
[ $r = 0 ] || { echo "NOT PUSHED: extra tests"; exit 1; }
echo "bots and extra tests clean after $((SECONDS-t0)) s"
sed "s#; O=C:/Users.*output#; O=$O#; s/H=5db949b/H=$1/" $S/autopush.sh > $S/autopush_$1.sh
if [ "$2" = nospeed ]; then sed -i '/^for i in .*=== SPEED/d; /^sed -n .*=== SPEED.*awk/d' $S/autopush_$1.sh; echo "speed not compared this time"
else echo "=== SPEED old new old new" >> $O; bash $Q alone bash $S/ab.sh /c/MyVibeGame $W >> $O 2>&1; grep "mean fps" $O; fi
bash $S/autopush_$1.sh; echo "$((SECONDS-t0)) s in all"
