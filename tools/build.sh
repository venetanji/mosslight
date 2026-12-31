#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build work
python3 tools/export_template.py web
godot --headless --path godot --import >work/import.log 2>&1
godot --headless --path godot --export-release Web ../build/index.html >work/export.log 2>&1
if grep -E 'SCRIPT ERROR|ERROR:' work/{import,export}.log; then exit 1; fi
cp web/touch.js web/touch.css web/mosslight.ttf web/moss-board.png godot/phone/{thumbstick,emblems,moss-key}.png build/
for sprite in thumbstick.png moss-board.png emblems.png moss-key.png; do
    version=$(sha256sum "build/$sprite" | cut -c1-16)
    sed -i "s/$sprite/$sprite?v=$version/g" build/touch.css
done
cp THIRD_PARTY_NOTICES.md docs/godot-copyright.txt build/
test -s build/index.wasm && test -s build/index.pck && grep -q 'Loading Mosslight' build/index.html

# Pages caches HTML and the game independently. Give each pack its own cache key.
pack_hash=$(sha256sum build/index.pck | cut -c1-16)
sed -i "s/index[.]pck/index.pck?v=$pack_hash/g" build/index.html
for asset in touch.css touch.js mosslight.ttf; do
    version=$(sha256sum "build/$asset" | cut -c1-16)
    sed -i "s/$asset/$asset?v=$version/g" build/index.html
done
