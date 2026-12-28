# pic.sh <script in tools/run/pictures> <picture.png>: one picture run through the shared queue; prints the script's own lines and errors only.
. "$(dirname "${BASH_SOURCE[0]}")/env.sh"; O="$(cygpath -am "$2")"; cd "$ROOT/godot_project"
OUT="$O${TAIL:-}" bash "$Q" light timeout ${LIMIT:-170} "$G" --fixed-fps 60 --path . --resolution 1280x720 -s "../tools/run/pictures/$1.gd" </dev/null > "$S/pic_$1${TAG:-}.txt" 2>&1; echo "EXIT $?"
grep -vE "^$|too many arguments|StringName|static string|core/|leaked|Pages in use|^Godot|^Vulkan|^OpenGL|PagedAlloc|servers/|WARNING|D3D12" "$S/pic_$1${TAG:-}.txt" | head -${LINES_MAX:-40} | cut -c1-300
