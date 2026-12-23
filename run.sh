#!/bin/sh
# Runs Godot with a time limit and stops at once when a script does not load: ./run.sh <seconds> <arguments>. Prints what it said.
s=$1; shift; log=$(mktemp); timeout "$s" ./g.sh "$@" > "$log" 2>&1 & p=$!
while kill -0 $p 2>/dev/null; do
  if grep -qE "Failed to load script|Compilation failed" "$log"; then sleep 0.3; kill $p 2>/dev/null; echo "STOPPED: a script did not load" >> "$log"; break; fi
  sleep 0.25
done
wait $p 2>/dev/null; [ $? = 124 ] && echo "TIMED OUT after $s s" >> "$log"
cat "$log"; rm -f "$log"
