#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
if [ ! -d godot/.godot/imported ]; then godot --headless --path godot --import; fi
: "${MOSS_CERT:?Set MOSS_CERT to the absolute certificate path}"
: "${MOSS_KEY:?Set MOSS_KEY to the absolute private key path}"
MOSS_CODE=$(openssl rand -hex 5)
export MOSS_CODE
printf 'Private invite (five minutes) %s\n' "$MOSS_CODE"
exec godot --headless --path godot --script res://net/server.gd -- "$@"
