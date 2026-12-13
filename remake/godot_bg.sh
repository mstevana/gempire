#!/usr/bin/env bash
# Runs Godot for tools and agents without disturbing the person at the computer (user directive, README "Run"):
# - uses the GUI build (Godot_v4.7.2-stable_win64.exe), not the _console one: the console build pops up its own
#   console window in the foreground when started from a shell without a console (stdout/stderr still reach a pipe);
# - the window opens ON SCREEN at its normal size (user decision 2026-10-03, after the PC hard-froze four times while
#   agent windows rendered off-screen at -20000), and tools/send_to_back.ps1 keeps pushing it behind every other
#   window for its first seconds; the project keeps it unfocused, windowed and the mouse free
#   (UserPaths.is_background, Display). Headless runs (--headless) have no window and skip that step.
# Usage (from remake/): ./godot_bg.sh [godot args...]   e.g.  ./godot_bg.sh --path . --quit-after 120 -- --game=age --world=M1_00 --sandbox
# Env: GODOT_GUI overrides the binary.
GODOT_GUI="${GODOT_GUI:-$LOCALAPPDATA/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.7.2-stable_win64.exe}"
HERE="$(cd "$(dirname "$0")" && pwd)"
case " $* " in
	*" --headless "*) exec "$GODOT_GUI" "$@" ;;
esac
"$GODOT_GUI" "$@" &
pid=$!
winpid="$(cat /proc/$pid/winpid 2>/dev/null || echo "$pid")"
powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -WindowStyle Hidden \
	-File "$(cygpath -w "$HERE/tools/send_to_back.ps1")" -ProcessId "$winpid" -Seconds 20 >/dev/null 2>&1 &
wait $pid
