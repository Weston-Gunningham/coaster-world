#!/bin/sh
# Compiles every script and prints only real mistakes. The last line is "loaded" and how many when all is well, otherwise "BAD".
# ./chk.sh import also picks up new pictures and class names. ./chk.sh paints has the graphics chip compile every shader, in a small window.
if [ "$1" = paints ]; then
	o=$(./run.sh 170 --audio-driver Dummy --path project --position ${POS:-20,20} --resolution 200x200 -s res://tests/paints.gd 2>&1 | grep -E "SHADER ERROR|SCRIPT ERROR|painted|^ +at:.*(gdshader|\.gd)|TIMED|STOP" | awk '!s[$0]++' | head -40)
	echo "$o"; if echo "$o" | grep -qE "ERROR" || ! echo "$o" | grep -q "^painted"; then echo "BAD"; exit 1; fi; exit 0
fi
[ "$1" = import ] && timeout 90 ./g.sh --headless --path project --import >/dev/null 2>&1
o=$(./run.sh 170 --headless --path project -s res://tests/load_all.gd 2>&1 | grep -E "Parse Error|Compile Error|at: GDScript::reload|SHADER|loaded|TIMED" | grep -v "Failed to compile depended" | awk '!s[$0]++' | head -40)
echo "$o" | grep -v "^loaded"
if echo "$o" | grep -qE "Error|SHADER" || ! echo "$o" | grep -q "^loaded"; then echo "BAD"; exit 1; fi
echo "$o" | grep "^loaded"
