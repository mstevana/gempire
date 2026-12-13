#!/usr/bin/env bash
# AGE NPC model pass: front render of one sprite Being's remake at a fixed scale (camera at (0, 0.85, -5), fov 20).
# Usage (Git Bash): tools/age_npc_compare/shot.sh <MODEL> <tag> [level]
#   -> $NPC_WORK/r_<MODEL>_<tag>.png ; NPC_WORK defaults to tools/age_npc_compare/work (has a .gdignore).
#   SUN=<yaw> overrides the sun yaw (default 155: lit from the front).
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
WORK="${NPC_WORK:-$HERE/work}"
mkdir -p "$WORK"
touch "$WORK/.gdignore"
cd "$ROOT" || exit 1
L="${3:-M1_00}"
OUT="$(cygpath -m "$WORK")/r_$1_$2.png"
timeout 150 ./godot_bg.sh --path . --quit-after 400 res://scripts/art/age/age_g1_preview.tscn -- --game=age --sandbox \
	--models=$1 --level=$L --mode=art --cam=0,0.85,-5 --look=0,0.85,0 --fov=20 --sun=${SUN:-155} \
	"--screenshot=$OUT" >/dev/null 2>&1
