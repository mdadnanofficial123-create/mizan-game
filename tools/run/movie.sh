# movie.sh <script in tools/run/pictures> <name>: a film with every single picture (60 a second), then a search for twitches and flicker of one picture.
# Writes .run/movies/<name>.avi and prints the moments that differ from their neighbours far more than those do. SECONDS_MAX=20 is the length.
. "$(dirname "${BASH_SOURCE[0]}")/env.sh"; mkdir -p "$S/movies"; M="$(cygpath -am "$S/movies/$2.avi")"; cd "$ROOT/godot_project"
OUT="$(cygpath -am "$S/movies/$2_")" bash "$Q" light timeout ${LIMIT:-110} "$G" --write-movie "$M" --fixed-fps 60 --quit-after $(( ${SECONDS_MAX:-20} * 60 )) --path . --resolution 640x360 -s "../tools/run/pictures/$1.gd" </dev/null > "$S/movie_$2.txt" 2>&1
python "$R/movie_jumps.py" "$M"
