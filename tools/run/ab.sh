# ab.sh <folder A> <folder B>: the same trip, A B A B, 20 s each; other work in the queue is kept out
G=/c/Users/minis/Downloads/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe
for k in 1 2; do for d in "$1" "$2"; do cd "$d/godot_project"; c=$(tasklist | grep -c -i "godot.*console"); SOAK_SECONDS=20 timeout 100 "$G" --path . --resolution 1920x1080 -s tests/soak.gd </dev/null 2>&1 | grep -E "fps|HITCH" > /tmp/ab.txt
echo "$(basename $d) others:$c $(grep fps /tmp/ab.txt | awk '{f+=$3; n++; print $3 > "/dev/stderr"; for(i=1;i<=NF;i++){if($i=="slowest1%")s+=$(i+1); if($i=="script")c+=$(i+1); if($i=="physics")p+=$(i+1)}} END{printf "mean fps %.0f slowest %.1f script %.1f physics %.1f", f/n,s/n,c/n,p/n}' 2>/dev/null) hitches $(grep -c HITCH /tmp/ab.txt)"; done; done
