#!/usr/bin/env bash
# Runs the full headless GUT suite. Usage: GODOT=/path/to/godot tools/run_tests.sh [extra gut args]
# Exit code is 0 only when every test passes.
set -euo pipefail
GODOT="${GODOT:-godot}"
cd "$(dirname "$0")/.."
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true   # builds the class_name cache
"$GODOT" --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit "$@"
