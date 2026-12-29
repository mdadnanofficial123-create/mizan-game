# autopush.sh <commit> <folder> [log of the full test]: pushes a tested commit to GitHub, then updates the user's own copy if the game is closed there.
. "$(dirname "${BASH_SOURCE[0]}")/env.sh"; H=$1; W=$2; O=$3; c="small change"
if [ -n "$O" ]; then
  again=$(grep -c "^AGAIN .* clean" "$O")  # Failed only by a fault in the test, and clean when run again: written by ship2.sh rest.
  grep -q "^bots exit 0" "$O" || [ "$again" -gt 0 ] || { echo "NOT PUSHED: bots not clean"; exit 1; }
  c=$(grep -oE "clean: [0-9]+ of [0-9]+" "$O" | tail -1); set -- $c; [ -n "$2" ] && [ $(($2 + again)) = "$4" ] && [ "$2" -ge 43 ] || { echo "NOT PUSHED: $c"; exit 1; }
  if grep -q "=== SPEED" "$O"; then sed -n '/=== SPEED/,$p' "$O" | awk '/mean fps/{for(i=1;i<=NF;i++) if($i=="fps") v=$(i+1); if($1=="final-set"){n+=v} else {o+=v}} END{printf "speed old %.0f new %.0f\n",o/2,n/2; exit !(o>0 && n>=0.8*o)}' || { echo "NOT PUSHED: more than 20% slower, or not measured"; exit 1; }; fi
fi
cd "$W"; [ "$(git rev-parse --short HEAD)" = "$H" ] && [ -z "$(git status --porcelain -- . | grep -v '\.uid$')" ] || { echo "NOT PUSHED: folder changed after the test"; exit 1; }
git fetch -q; git merge-base --is-ancestor origin/main "$H" || { echo "NOT PUSHED: main has moved"; exit 1; }
git push origin "$H":main 2>&1 | tail -1; git fetch -q; [ "$(git rev-parse --short origin/main)" = "$H" ] || { echo "push failed"; exit 1; }; echo "PUSHED $H, $c"
cd "$MAIN"
# Godot writes .uid files by itself. Those that are the same as in the commit go, so that they do not stand in the way of it.
git ls-files --others --exclude-standard | grep '\.uid$' | while read -r f; do git show "$H:$f" 2>/dev/null | cmp -s - "$f" && rm -- "$f"; done
[ -z "$(git status --porcelain)" ] && [ "$(git branch --show-current)" = main ] || { echo "LOCAL NOT UPDATED: folder has changes"; exit 1; }
powershell.exe -NoProfile -Command "if (Get-CimInstance Win32_Process | ? { \$_.Name -match 'godot' -and \$_.CommandLine -match 'MyVibeGame[/\\\\]godot_project' }) { exit 1 }" || { echo "LOCAL NOT UPDATED: the game is open"; exit 1; }
git merge --ff-only origin/main 2>&1 | tail -1; timeout 400 "$G" --headless --path godot_project --import </dev/null 2>&1 | grep -A2 ERROR | head -5; timeout 90 "$G" --headless --path godot_project -s tests/check.gd </dev/null 2>&1 | grep CHECK; echo "LOCAL $(git rev-parse --short HEAD)"
