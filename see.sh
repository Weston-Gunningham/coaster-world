#!/bin/sh
# Photographs menus and tools and shows only real errors: [RES=1280x720 POS=x,y] ./see.sh name "steps/steps" [key=value ...]. Steps are in dev_see.gd.
n=$1; s=$2; shift 2; ./shot.sh "$n" "see=$s" "$@" 2>&1 | grep -E "ERROR|at:|SCRIPT|TIMED|STOP|\[|^see" | grep -vE "cleanup|clear \(|leaked|never freed|still in use|ShaderGLES3" | head -${ERR:-16}
