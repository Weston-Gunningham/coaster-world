#!/bin/sh
# Runs one test script with a time limit: ./t.sh track [seconds] [-- options].
n=$1; s=${2:-60}; shift; [ $# -gt 0 ] && shift; ./run.sh $s --headless --path project -s res://tests/$n.gd "$@" 2>&1 | grep -vE "^$|^Godot|leaked|in use at exit|allocator|Pages in use|at: cleanup|at: clear" | awk '{ print } /^SCRIPT ERROR/ { n++ } END { if (n) print "BAD, " n " mistakes in scripts, and what comes after one is not done" }'
