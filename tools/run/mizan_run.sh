#!/bin/bash
# The shared queue of all Mizan sessions.   bash mizan_run.sh light|alone <command> [arguments]
#   light: one bot, one picture run, one import or one Blender build. Up to SLOTS side by side, in order of arrival, only while memory allows.
#   alone: speed measurements. Waits until nothing else runs, and keeps others out.
# A job whose process has gone frees its place by itself; nothing has to be removed by hand.
D="$(cygpath -m "$LOCALAPPDATA")/Temp/claude/mizan_queue"; OLD="${D%queue}heavy.lock"
SLOTS=${MIZAN_SLOTS:-2}; EACH=1300; KEEP=1200   # Places; MB a job grows to; MB that always stay free.
WINDOWS=1   # Of these with a window: more of them do not fit into the graphics memory. (User, 28 December 2026: one or two tests at a time, the next when they are done.)
KIND=$1; shift
case $KIND in light) ;; alone) KIND=solo;; *) echo "first word must be light or alone"; exit 2;; esac
case "$KIND $*" in light*[Gg]odot*) case "$*" in *--headless*) ;; *) KIND=window;; esac;; esac
[ -n "$MIZAN_SLOT" ] && { "$@"; exit $?; }   # Already inside a job.
mkdir -p $D/wait $D/run
T=$D/wait/${MIZAN_FIRST:+0}$(date +%s%N)-$KIND-$$; R=$D/run/$KIND-$$;
clean() { rm -f "$T" "$R"; }
trap clean EXIT; trap 'exit 143' TERM; trap 'exit 130' INT; trap 'exit 129' HUP
: > $T
while :; do
  first=""; w=0; for r in $D/run/window-*; do [ -d /proc/${r##*-} ] && w=$((w+1)); done
  # "alone" tickets come from the first version of this script, which also needed the old lock; "solo" ones do not.
  for t in $D/wait/*; do [ -e "$t" ] || continue; case $t in *-alone-*) [ -d $OLD ] && continue;; *-window-*) [ $w -ge $WINDOWS ] && [ "$t" != "$T" ] && continue;; esac; if [ -d /proc/${t##*-} ]; then first=$t; break; else rm -f "$t"; fi; done
  if [ "$first" = "$T" ]; then
    n=0; young=0; closed=""; now=$(date +%s)
    for r in $D/run/*; do [ -e "$r" ] || continue; if [ ! -d /proc/${r##*-} ]; then rm -f "$r"; continue; fi
      n=$((n+1)); case $r in */alone-*|*/solo-*) closed=1;; esac; [ $((now-$(stat -c %Y "$r" 2>/dev/null || echo 0))) -lt 15 ] && young=$((young+1)); done
    if [ $KIND = solo ]; then [ $n = 0 ] && break
    elif [ -z "$closed" ] && [ $n -lt $SLOTS ] && { [ $KIND != window ] || [ $w -lt $WINDOWS ]; }; then
      free=$(awk '/^MemFree/{print int($2/1024)}' /proc/meminfo); [ $((free-young*EACH-EACH)) -gt $KEEP ] && break
      [ $n = 0 ] && [ "$free" -gt 1200 ] && break   # One job at a time always goes on, so that the queue never stands still.
    fi
  fi
  sleep 1
done
: > $R; rm -f "$T"
MIZAN_SLOT=1 "$@"
