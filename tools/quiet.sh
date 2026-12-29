#!/usr/bin/env bash
# Runs a probe that needs a window without it getting in anyone's way
# (2026-12-29, asked for): no sound, no focus, nothing over what else is open,
# and the mouse left alone (main.gd `hold_mouse` sees to that for any --script).
#   tools/quiet.sh [--resolution 1280x720] --script res://tools/probes/pview.gd ...
# with the probe's own env vars before it. It starts Godot from probes/quiet,
# where quiet.cfg is (project.godot names it as its override, by a path from
# where the game was started, so it is found from here and nowhere else): the
# window is made two pixels across and without focus, and quiet.gd moves it off
# every screen and gives it the size asked for.
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
godot="${GODOT:-$HOME/Downloads/Godot_v4.4.1-stable_win64.exe/Godot_v4.4.1-stable_win64_console.exe}"
size=1280x720
args=()
while [ $# -gt 0 ]; do
	case "$1" in
		--resolution) size="$2"; shift 2 ;;
		--path) shift 2 ;;
		*) args+=("$1"); shift ;;
	esac
done
cd "$here/probes/quiet" || exit 1
QUIET_SIZE="$size" exec "$godot" --upwards --audio-driver Dummy "${args[@]}"
