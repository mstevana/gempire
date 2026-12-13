#!/usr/bin/env bash
# Runs the headless test suites (GE / core ones and AGE ones; test_age_* run with -- --game=age), one line per
# suite; exits non-zero if any suite does not print
# "RESULT: PASS", prints "SCRIPT ERROR", or hangs (per-suite timeout).
#   ./run_tests.sh                 all suites, one after another
#   ./run_tests.sh -j              all suites in parallel
#   ./run_tests.sh ge              shared (core) suites + GE suites   (after a GE-only change)
#   ./run_tests.sh age             shared (core) suites + AGE suites  (after an AGE-only change)
#   ./run_tests.sh core            shared suites only; a change to shared code (scripts/, shaders/, scenes/) needs all
#   ./run_tests.sh test_ai test_save   only these (groups and names can be mixed)
# Groups: CORE_SUITES (shared code, both games), GE_SUITES, and AGE = every tests/test_age_*.tscn (found
# automatically, so a new AGE suite needs no edit here). A new GE suite goes in GE_SUITES, a shared one in CORE_SUITES.
# Env: GODOT (the Godot console binary; default: godot on PATH, else the WinGet install), TIMEOUT (seconds per
# suite, default 300), LOGDIR (where the full logs go; default a temp folder).
# Test runs keep their user files in user://test_runs/<suite>_<pid>/ (scripts/user_paths.gd), never the player's.
set -u
cd "$(dirname "$0")"

# The GUI build by default: the _console build pops up a console window when started from a shell without one
# (user directive: agent runs must not disturb; README "Run"). Its output still reaches the log pipes.
GODOT="${GODOT:-$LOCALAPPDATA/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.7.2-stable_win64.exe}"
[ -x "$GODOT" ] || GODOT="$(command -v godot || command -v Godot_v4.7.2-stable_win64.exe || command -v Godot_v4.7.2-stable_win64_console.exe)"
TIMEOUT="${TIMEOUT:-300}"
LOGDIR="${LOGDIR:-$(mktemp -d)}"
mkdir -p "$LOGDIR"

CORE_SUITES=(test_game test_controls test_menu)
GE_SUITES=(test_logic test_ai test_save test_walkthrough test_dialogue test_i18n test_music test_rules)
AGE_SUITES=()
for f in tests/test_age_*.tscn; do [ -e "$f" ] && AGE_SUITES+=("$(basename "$f" .tscn)"); done

PARALLEL=0
SUITES=()
for a in "$@"; do
	case "$a" in
		-j|--parallel) PARALLEL=1 ;;
		all) SUITES+=("${CORE_SUITES[@]}" "${GE_SUITES[@]}" ${AGE_SUITES[@]+"${AGE_SUITES[@]}"}) ;;
		core) SUITES+=("${CORE_SUITES[@]}") ;;
		ge) SUITES+=("${CORE_SUITES[@]}" "${GE_SUITES[@]}") ;;
		age) SUITES+=("${CORE_SUITES[@]}" ${AGE_SUITES[@]+"${AGE_SUITES[@]}"}) ;;
		*) SUITES+=("$a") ;;
	esac
done
if [ ${#SUITES[@]} -eq 0 ]; then
	SUITES=("${CORE_SUITES[@]}" "${GE_SUITES[@]}" ${AGE_SUITES[@]+"${AGE_SUITES[@]}"})
fi
# drop duplicates (e.g. "ge age"), keep order
declare -A seen=(); uniq=()
for s in "${SUITES[@]}"; do [ -n "${seen[$s]:-}" ] || { seen[$s]=1; uniq+=("$s"); }; done
SUITES=("${uniq[@]}")

"$GODOT" --headless --path . --import > "$LOGDIR/import.log" 2>&1

run_one() {
	local args=()
	case "$1" in test_age_*) args=(-- --game=age) ;; esac   # AGE suites run with AGE as the current game
	timeout "$TIMEOUT" "$GODOT" --headless --path . "res://tests/$1.tscn" ${args[@]+"${args[@]}"} > "$LOGDIR/$1.log" 2>&1
	echo $? > "$LOGDIR/$1.code"
}

report() {
	local s=$1 log="$LOGDIR/$1.log" code
	code=$(cat "$LOGDIR/$s.code" 2>/dev/null || echo "?")
	local checks fails
	checks=$(grep -cE '^  (ok|FAIL) ' "$log")
	fails=$(grep -E '^  FAIL ' "$log" | head -3)
	if [ "$code" = "124" ]; then
		printf '%-18s HANG (timeout %ss)  %s\n' "$s" "$TIMEOUT" "$(grep -m1 '^STALL' "$log")"
	elif grep -q 'SCRIPT ERROR' "$log"; then
		printf '%-18s SCRIPT ERROR  %s\n' "$s" "$(grep -m1 -A1 'SCRIPT ERROR' "$log" | tr '\n' ' ')"
	elif grep -q '^RESULT: PASS' "$log"; then
		printf '%-18s PASS  (%s checks)\n' "$s" "$checks"
		return 0
	else
		printf '%-18s FAIL  %s %s\n' "$s" "$(grep -m1 '^RESULT' "$log" || echo "no RESULT line (exit $code)")" "$fails"
	fi
	return 1
}

start=$SECONDS
if [ $PARALLEL -eq 1 ]; then
	for s in "${SUITES[@]}"; do run_one "$s" & done
	wait
fi
bad=0
for s in "${SUITES[@]}"; do
	[ $PARALLEL -eq 1 ] || run_one "$s"
	report "$s" || bad=$((bad + 1))
done
echo "---- ${#SUITES[@]} suites, $bad failed, $((SECONDS - start)) s; logs in $LOGDIR"
[ $bad -eq 0 ]
