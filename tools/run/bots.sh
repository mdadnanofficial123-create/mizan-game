# all bots, up to seven at a time, about 1 GB each (longest first; one starts at a time, and only while 2.5 GB is free); prints only failures, script errors and a count
S="C:/Users/minis/AppData/Local/Temp/claude/s/037170259108/scratchpad"; mkdir -p "$S/run"; rm -f "$S"/run/*.log
export S G="/c/Users/minis/Downloads/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe"
mkdir -p "$S/snap"; robocopy "${SRC:-C:\\MyVibeGame\\godot_project}" "$(cygpath -w $S/snap/godot_project)" //MIR //NFL //NDL //NJH //NJS //NP > /dev/null; cd "$S/snap"
OUT=$(bash C:/Users/minis/AppData/Local/Temp/claude/mizan_run.sh light timeout 100 "$G" --headless --path godot_project --import 2>&1 | grep -E -A2 'ERROR' | head -30); [ -n "$OUT" ] && { echo "$OUT"; echo BROKEN; exit 1; }
side() { bash C:/Users/minis/AppData/Local/Temp/claude/mizan_run.sh light timeout 100 "$G" --headless --path godot_project -s tests/$1.gd > "$S/run/_$1.txt" 2>&1; echo "EXIT $?" >> "$S/run/_$1.txt"; }
rm -f "$S"/run/_*.txt; rmdir "$S/run/_gate" 2>/dev/null; side check & side speech & side twice &
free_mb() { awk '/^MemFree/{print int($2/1024)}' /proc/meminfo; }
one() { LEAN_MESHES=1 PLAN=$1 bash C:/Users/minis/AppData/Local/Temp/claude/mizan_run.sh light bash -c 'a=$SECONDS; timeout 200 "$G" --headless --fixed-fps 60 --path godot_project -s tests/play.gd </dev/null > "$S/run/$1.log" 2>&1; r=$?; echo "$1:$((SECONDS-a))s$([ $r = 0 ] || echo " EXIT $r")"' _ "$1"; }
export -f one free_mb
LIST=$(grep -oE '^		"[a-z0-9_]+": await' godot_project/tests/play.gd | grep -oE '[a-z0-9_]+' | grep -v await); LIST="${ONLY:-$LIST good bad start}"
FIRST=""; for b in peril blocks popping people bridges walk city objects paths travel fight living street motor brawl events physique guide pilot; do case " $(echo $LIST) " in *" $b "*) FIRST="$FIRST $b";; esac; done
REST=$(for b in $LIST; do case " $FIRST " in *" $b "*) ;; *) echo $b;; esac; done)
( low=99999; while :; do m=$(free_mb); [ $m -lt $low ] && { low=$m; echo $low > "$S/run/_low.mem"; }; sleep 2; done ) & WATCH=$!
echo $FIRST $REST | tr ' ' '\n' | xargs -P 4 -I{} bash -c 'one {}' | tr '\n' ' '; echo
kill $WATCH; wait 2>/dev/null; echo "least free memory: $(cat $S/run/_low.mem) MB, ${SECONDS}s in all"
SIDE=$(grep -HE -A3 'CANNOT|SCRIPT ERROR|FAIL|EXIT [1-9]' "$S"/run/_*.txt); echo "$SIDE"; ls "$S"/run/_check.txt "$S"/run/_speech.txt "$S"/run/_twice.txt > /dev/null || SIDE=missing
grep -HE -A3 'FAIL|STUCK|SCRIPT ERROR|ERROR: [A-Z].*(null|Invalid|Condition)' "$S"/run/*.log | sed "s#$S/run/##" | sort | uniq -c | sort -rn | head -${LINES_MAX:-40}
echo "clean: $(grep -l ' 0 failures' "$S"/run/*.log | wc -l) of $(echo $LIST | wc -w)   checks passed: $(cat "$S"/run/*.log | grep -c PASS)"
[ -z "$SIDE" ] && [ "$(grep -l " 0 failures" "$S"/run/*.log | wc -l)" = "$(echo $LIST | wc -w)" ]  # Exit code for the caller.
