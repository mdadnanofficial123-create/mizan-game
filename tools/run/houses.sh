# houses.sh: models the whole houses in Blender, in the background, and says what came out.
cd "$(dirname "${BASH_SOURCE[0]}")/../.."; W=$(cygpath -m "$PWD"); L=.run/houses.log; rm -f $L
"$LOCALAPPDATA/Microsoft/WindowsApps/blender-launcher.exe" -b --factory-startup -P "$W/tools/blender/houses.py" -- "$W/godot_project/assets/ready/houses" "$W/.run/houses.blend" "$W/.run/st/houses.png" >/dev/null 2>&1
for i in $(seq 150); do grep -q "DONE\|FAILED" $L 2>/dev/null && break; sleep 1; done; tail -c 1500 $L; [ -f .run/houses.blend ] && cp .run/houses.blend tools/blender/houses.blend
