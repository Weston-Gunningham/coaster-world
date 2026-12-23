#!/bin/sh
# Takes a picture of the running game without getting in the way: ./shot.sh name [key=value ...]
n=$1; shift; exec ./run.sh ${LIMIT:-45} --audio-driver Dummy --path project --position ${POS:-4000,4000} --resolution ${RES:-1280x720} -- shot=$n "$@"
