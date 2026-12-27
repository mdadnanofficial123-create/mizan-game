# bl.sh <name>: runs tools/blender/<name>.py and waits
W=$(cygpath -m "$PWD"); L="$TEMP/things.log"; rm -f "$L"
"$LOCALAPPDATA/Microsoft/WindowsApps/blender-launcher.exe" -b --factory-startup -P "$(cygpath -w tools/blender/$1.py)" -- $W/godot_project/assets/ready/gear/$1.glb $W/godot_project/assets/ready/gear/$1.json $W/tools/blender/$1.blend
for i in $(seq 200); do grep -q DONE "$L" 2>/dev/null && break; sleep 1; done; tail -c 1500 "$L"; rm -f tools/blender/*.blend1
