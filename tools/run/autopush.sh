# Waits for the full test of 5db949b; pushes only when all is clean, then updates the local main folder.
S=C:/Users/minis/AppData/Local/Temp/claude/s/037170259108/scratchpad; O=C:/Users/minis/AppData/Local/Temp/claude/fe5b60d94982b085/7e2a59f1-ba5e-4ab4-8a72-16d9b2a06868/tasks/beg612vgu.output
G=/c/Users/minis/Downloads/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe; H=5db949b; W=/c/MyVibeGame/.claude/worktrees/final-set
for i in $(seq 1400); do [ "$(sed -n '/=== SPEED/,$p' $O | grep -c 'mean fps')" -ge 4 ] && break; sleep 3; done
grep -q "^bots exit 0" $O || { echo "NOT PUSHED: bots not clean"; tail -20 $O; exit 1; }
c=$(grep -oE "clean: [0-9]+ of [0-9]+" $O | tail -1); set -- $c; [ -n "$2" ] && [ "$2" = "$4" ] && [ "$2" -ge 43 ] || { echo "NOT PUSHED: $c"; exit 1; }
sed -n '/=== SPEED/,$p' $O | awk '/mean fps/{for(i=1;i<=NF;i++) if($i=="fps") v=$(i+1); if($1=="final-set"){n+=v} else {o+=v}} END{printf "speed old %.0f new %.0f\n",o/2,n/2; exit !(o>0 && n>=0.8*o)}' || { echo "NOT PUSHED: more than 20% slower, or not measured"; sed -n '/=== SPEED/,$p' $O; exit 1; }
cd $W; [ "$(git rev-parse --short HEAD)" = $H ] && [ -z "$(git status --porcelain -- . | grep -v '\.uid$')" ] || { echo "NOT PUSHED: folder changed after the test"; exit 1; }
git fetch -q; git merge-base --is-ancestor origin/main $H || { echo "NOT PUSHED: main has moved"; exit 1; }
git push origin $H:main 2>&1 | tail -1; git fetch -q; [ "$(git rev-parse --short origin/main)" = $H ] || { echo "push failed"; exit 1; }; echo "PUSHED $H, $c"
cd /c/MyVibeGame; [ -z "$(git status --porcelain)" ] && [ "$(git branch --show-current)" = main ] || { echo "LOCAL NOT UPDATED: folder has changes"; exit 1; }
powershell.exe -NoProfile -Command "if (Get-CimInstance Win32_Process | ? { \$_.Name -match 'godot' -and \$_.CommandLine -match 'MyVibeGame[/\\\\]godot_project' }) { exit 1 }" || { echo "LOCAL NOT UPDATED: the game is open"; exit 1; }
git merge --ff-only origin/main 2>&1 | tail -1; timeout 400 "$G" --headless --path godot_project --import </dev/null 2>&1 | grep -A2 ERROR | head -5; timeout 90 "$G" --headless --path godot_project -s tests/check.gd </dev/null 2>&1 | grep CHECK; echo "LOCAL $(git rev-parse --short HEAD)"
