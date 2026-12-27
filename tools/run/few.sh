# bots.sh <plan>... : check scripts, then the named bots at once, short report
. "$(dirname "${BASH_SOURCE[0]}")/env.sh"
"$G" --headless --path . -s tests/check.gd </dev/null 2>&1 | grep -E "CANNOT|CHECK|Parse" | head -8 > $S/chk.txt; cat $S/chk.txt; grep -q "CHECK 0" $S/chk.txt || exit 1
for p in "$@"; do (PLAN=$p LEAN_MESHES=1 bash $Q light timeout 170 "$G" --headless --fixed-fps 60 --path . -s tests/play.gd </dev/null > $S/b_$p.txt 2>&1; echo "EXIT $?" >> $S/b_$p.txt) & done; wait
for p in "$@"; do echo "== $p"; grep -E "FAIL|SCRIPT|EXIT|RESULT" $S/b_$p.txt | sort | uniq -c | cut -c1-260 | head -12; done
