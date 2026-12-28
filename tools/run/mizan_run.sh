#!/bin/bash
# The shared queue of all Mizan sessions.   bash mizan_run.sh light|alone <command> [arguments]
#   light: one bot, one picture run, one import or one Blender build. Up to SLOTS side by side, in order of arrival, only while memory allows.
#   alone: speed measurements. Waits until nothing else runs, and keeps others out.
# A job whose process has gone frees its place by itself; nothing has to be removed by hand.
D="$(cygpath -m "$LOCALAPPDATA")/Temp/claude/mizan_queue"; OLD="${D%queue}heavy.lock"
SLOTS=${MIZAN_SLOTS:-6}; EACH=1300; KEEP=1500; BUSY=70   # Most places; MB a job grows to; MB that always stay free; no new job above this load of the processor in %.
WINDOWS=1   # Of these with a window: more of them do not fit into the graphics memory. (User, 28 December 2026: the number follows the free memory and the processor.)
KIND=$1; shift
case $KIND in light) ;; alone) KIND=solo;; *) echo "first word must be light or alone"; exit 2;; esac
case "$KIND $*" in light*[Gg]odot*) case "$*" in *--headless*) ;; *) KIND=window;; esac;; esac
[ -n "$MIZAN_SLOT" ] && { "$@"; exit $?; }   # Already inside a job.
mkdir -p $D/wait $D/run
T=$D/wait/${MIZAN_FIRST:+0}$(date +%s%N)-$KIND-$$; R=$D/run/$KIND-$$;
clean() { rm -f "$T" "$R"; }
trap clean EXIT; trap 'exit 143' TERM; trap 'exit 130' INT; trap 'exit 129' HUP
: > $T; was=""
while :; do
  read -r _ u _ s i _ < /proc/stat; load=100   # Since the last look, a second ago.
  [ -n "$was" ] && { set_=($was); d=$((u+s+i-set_[0]-set_[1])); [ $d -gt 0 ] && load=$((100*(u+s-set_[0])/d)); }; was="$((u+s)) $i"
  first=""; w=0; for r in $D/run/window-*; do [ -e "$r" ] && [ -d /proc/${r##*-} ] && w=$((w+1)); done
  # "alone" tickets come from the first version of this script, which also needed the old lock; "solo" ones do not.
  for t in $D/wait/*; do [ -e "$t" ] || continue; case $t in *-alone-*) [ -d $OLD ] && continue;; *-window-*) [ $w -ge $WINDOWS ] && [ "$t" != "$T" ] && continue;; esac; if [ -d /proc/${t##*-} ]; then first=$t; break; else rm -f "$t"; fi; done
  if [ "$first" = "$T" ]; then
    n=0; young=0; closed=""; now=$(date +%s)
    for r in $D/run/*; do [ -e "$r" ] || continue; if [ ! -d /proc/${r##*-} ]; then rm -f "$r"; continue; fi
      n=$((n+1)); case $r in */alone-*|*/solo-*) closed=1;; esac; [ $((now-$(stat -c %Y "$r" 2>/dev/null || echo 0))) -lt 15 ] && young=$((young+1)); done
    if [ $KIND = solo ]; then [ $n = 0 ] && break
    elif [ -z "$closed" ] && [ $n -lt $SLOTS ] && { [ $KIND != window ] || [ $w -lt $WINDOWS ]; }; then
      free=$(awk '/^MemFree/{print int($2/1024)}' /proc/meminfo); [ $((free-young*EACH-EACH)) -gt $KEEP ] && [ $load -lt $BUSY ] && break
      [ $n = 0 ] && [ "$free" -gt 1200 ] && break   # One job at a time always goes on, so that the queue never stands still.
    fi
  fi
  sleep 1
done
: > $R; rm -f "$T"
MIZAN_SLOT=1 "$@"
