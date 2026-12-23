#!/bin/sh
# Compiles every script and prints only real mistakes. ./chk.sh import also picks up new pictures and class names.
[ "$1" = import ] && timeout 90 ./g.sh --headless --path project --import >/dev/null 2>&1
timeout 45 ./g.sh --headless --path project -s res://tests/load_all.gd 2>&1 | grep -E "Parse Error|Compile Error|at: GDScript::reload|SHADER|loaded" | grep -v "Failed to compile depended" | awk '!s[$0]++' | head -40
