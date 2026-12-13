#!/usr/bin/env bash
# NPC pass 3 loop: build the given models (g3 / g4 / g2 builders, headless), render them (multi_shot) and compose
# original | before | <tag> rows. Usage: tools/age_npc_compare/p3.sh <tag> <M,M,..> [level] [span]
#   env P3 = work dir (default $NPC_WORK or tools/age_npc_compare/work/p3); before shots are <M>_b_<yaw>.png there.
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
cd "$ROOT" || exit 1
TAG="$1"; MODELS="$2"; LEVEL="${3:-M1_00}"; SPAN="${4:-1.76}"
W="${P3:-$HERE/work/p3}"; mkdir -p "$W"
G3=""; G4=""; G2=""
for m in ${MODELS//,/ }; do
	if grep -q "\"$m\":" scripts/art/age/models_age_g3_beings.gd; then G3="$G3,$m";
	elif grep -q "\"$m\":" scripts/art/age/models_age_g4_beings.gd; then G4="$G4,$m";
	else G2="$G2,$m"; fi
done
[ -n "$G3" ] && timeout 300 ./godot_bg.sh --headless --path . --quit-after 6000 res://scripts/art/age/age_g3_build.tscn -- --game=age --models=${G3#,} 2>&1 | grep -iE "error|built" | head -5
[ -n "$G4" ] && timeout 300 ./godot_bg.sh --headless --path . res://scenes/age_art_g4_build.tscn --quit-after 6000 -- --game=age --models=${G4#,} 2>&1 | grep -iE "error|built" | head -5
[ -n "$G2" ] && timeout 300 ./godot_bg.sh --headless --path . --quit-after 6000 res://scripts/art/age/age_g2_build.tscn -- --game=age --models=${G2#,} 2>&1 | grep -iE "error|built" | head -5
WM="$(cygpath -m "$W")"
timeout 400 ./godot_bg.sh --path . res://tools/age_npc_compare/multi_shot.tscn -- --game=age --sandbox --level=$LEVEL --models=$MODELS "--out=$WM" --tag=$TAG --views=0,35,90 --orig=1 --strip=1 --span=$SPAN 2>&1 | grep -E "^tris|SCRIPT ERROR|ERROR" | head -20
HM="$(cygpath -m "$HERE")"; W="$WM"
for m in ${MODELS//,/ }; do
	if [ -f "$HERE/work/ref_$m.png" ]; then
		python -I "$HM/compose3.py" "$W/${m}_cmp_$TAG.png" "$m" "original=ref:$HM/work/ref_$m.png" "before=$W/${m}_b_0.png" "$TAG=$W/${m}_${TAG}_0.png" "$TAG 35=$W/${m}_${TAG}_35.png" "$TAG 90=$W/${m}_${TAG}_90.png"
	else
		PPM=200 PW=2.0 PH=1.9 python -I "$HM/compose3.py" "$W/${m}_cmp_$TAG.png" "$m" "orig 0=$W/${m}_orig_0.png@$SPAN" "orig 35=$W/${m}_orig_35.png@$SPAN" "orig 90=$W/${m}_orig_90.png@$SPAN" "before 35=$W/${m}_b_35.png@$SPAN" "$TAG 0=$W/${m}_${TAG}_0.png@$SPAN" "$TAG 35=$W/${m}_${TAG}_35.png@$SPAN" "$TAG 90=$W/${m}_${TAG}_90.png@$SPAN"
	fi
done
