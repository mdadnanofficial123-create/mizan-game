# quick.sh <commit> <bots that fit the change>...: for small changes only. Script check, five core bots and the named ones, then push.
# Refuses what is not small, or what stands on something that is not on GitHub yet. The next batch gets the full test over it.
S=C:/Users/minis/AppData/Local/Temp/claude/s/037170259108/scratchpad; W=/c/MyVibeGame/.claude/worktrees/mechanics-fixes; H=$1; shift; t0=$SECONDS
cd $W/godot_project; git fetch -q
[ "$(git rev-parse --short HEAD)" = "$H" ] && [ -z "$(git status --porcelain)" ] || { echo "NOT PUSHED: folder is not clean at $H"; exit 1; }
git merge-base --is-ancestor origin/main $H || { echo "NOT PUSHED: main has moved"; exit 1; }
n=$(git diff --numstat origin/main $H -- . | awk '{a+=$1+$2; if($1=="-")a+=999} END{print a+0}')
[ $n -le 120 ] || { echo "NOT PUSHED: $n lines changed, that needs the full test"; exit 1; }
L=$(echo start travel drive save settings "$@" | tr ' ' '\n' | awk '!s[$0]++'); bash $S/few.sh $L > $S/quick.txt 2>&1
c=$(grep -c " 0 failures" $S/quick.txt); [ $c = $(echo "$L" | wc -l) ] && ! grep -qE "FAIL|SCRIPT|CANNOT" $S/quick.txt || { echo "NOT PUSHED: $c of $(echo "$L" | wc -l) clean"; grep -E "==|FAIL|SCRIPT|CANNOT|EXIT [1-9]" $S/quick.txt | head -14 | cut -c1-220; exit 1; }
echo "$c of $c quick bots clean, $((SECONDS-t0)) s"
sed "s/H=5db949b/H=$H/; s#W=/c/MyVibeGame/.claude/worktrees/final-set#W=$W#; s#PUSHED \$H, \$c#PUSHED \$H#" $S/autopush.sh | sed '/^for i in/d; /^grep -q "^bots exit 0"/d; /^c=\$(grep/d; /^sed -n/d' > $S/autopush_$H.sh
bash $S/autopush_$H.sh; echo "$((SECONDS-t0)) s in all"
