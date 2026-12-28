# extra.sh: the tests outside the bots that belong to the bigger world, on the snapshot the bots use
. "$(dirname "${BASH_SOURCE[0]}")/env.sh"
export LEAN_MESHES=1; cd $S; r=0
for t in roads map street_line; do bash $Q light timeout 200 "$G" --headless --path snap/godot_project -s tests/$t.gd </dev/null > extra_$t.txt 2>&1; e=$?; [ $e = 0 ] || r=1; grep -qE "FAIL|SCRIPT ERROR" extra_$t.txt && r=1; echo "$t exit $e: $(grep -c PASS extra_$t.txt) passed"; grep -E "FAIL|SCRIPT ERROR" extra_$t.txt | head -5; done
bash $Q light timeout 110 "$G" --headless --fixed-fps 60 --path snap/godot_project -s tests/gait.gd </dev/null > extra_gait.txt 2>&1; e=$?; { [ $e = 0 ] && ! grep -q "SCRIPT ERROR" extra_gait.txt; } || r=1; echo "gait exit $e: $(grep -a "wrong" extra_gait.txt | tail -1)"
for t in leave island_stress; do bash $Q light timeout 110 "$G" --path snap/godot_project --resolution 640x360 -s tests/$t.gd </dev/null > extra_$t.txt 2>&1; e=$?; { [ $e = 0 ] && grep -q PASS extra_$t.txt && ! grep -qE "SCRIPT ERROR|Failed to create|not enough room" extra_$t.txt; } || r=1; echo "$t exit $e: $(grep PASS extra_$t.txt | tail -1)"; grep -E "SCRIPT ERROR|Failed to create|not enough room" extra_$t.txt | head -3; done
echo "extra exit $r"; exit $r
