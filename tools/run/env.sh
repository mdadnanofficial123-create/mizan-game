# Shared by all scripts here: where things are. Every working copy keeps its own logs in <copy>/.run (left out of git), so copies can test side by side.
R="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; ROOT="$(git -C "$R" rev-parse --show-toplevel)"; ROOT="$(cygpath -u "$ROOT")"
MAIN="$(dirname "$(cygpath -u "$(git -C "$R" rev-parse --path-format=absolute --git-common-dir)")")"  # The user's own copy.
SHIP="$MAIN/.claude/worktrees/final-set"  # What is tested as a whole and pushed.
S="${MIZAN_LOGS:-$(cygpath -m "$ROOT")/.run}"; Q="$R/mizan_run.sh"; mkdir -p "$S/run"
G="${GODOT:-$(cygpath -u "$USERPROFILE")/Downloads/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe}"
export R ROOT MAIN SHIP S Q G
