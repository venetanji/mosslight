#!/bin/sh
set -eu
cd "$(dirname "$0")"
if [ ! -d godot/.godot/imported ]; then godot --headless --path godot --import; fi
exec godot --path godot -- "$@"
