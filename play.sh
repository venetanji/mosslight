#!/bin/sh
set -eu
cd "$(dirname "$0")"
if [ ! -d godot/.godot/imported ]; then godot --headless --path godot --import; fi
for arg in "$@"; do
    if [ "$arg" = "--join" ]; then exec godot --path godot res://net/join.tscn -- "$@"; fi
    if [ "$arg" = "--duo" ]; then exec godot --path godot res://game/local_party.tscn -- "$@"; fi
done
exec godot --path godot -- "$@"
