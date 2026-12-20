#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build work
if [[ ! -f work/web_nothreads_release.zip ]] && ! python3 tools/web_template.py; then
    # Only extract the web release binary from the official 4.8 archive.
    url=https://github.com/godotengine/godot/releases/download/4.8-stable
    curl --fail -L --retry 3 -o work/templates.tpz "$url/Godot_v4.8-stable_export_templates.tpz"
    echo "b8469c093e25fab3b78c8e3e12474cd962550116ba363eac7bb83adc9c730c78  work/templates.tpz" | sha256sum -c -
    unzip -jo work/templates.tpz templates/web_nothreads_release.zip -d work
    rm work/templates.tpz
fi
echo "db4f4b1b66353f7e33e0f190dc2e608e50970a1995e8ad9628e8d2852e57105a  work/web_nothreads_release.zip" | sha256sum -c -
godot --headless --path godot --import >work/import.log 2>&1
godot --headless --path godot --export-release Web ../build/index.html >work/export.log 2>&1
if grep -E 'SCRIPT ERROR|ERROR:' work/{import,export}.log; then exit 1; fi
cp THIRD_PARTY_NOTICES.md docs/godot-copyright.txt build/
test -s build/index.wasm && test -s build/index.pck && grep -q 'Loading Mosslight' build/index.html

# Pages caches HTML and the game independently. Give each pack its own cache key.
pack_hash=$(sha256sum build/index.pck | cut -c1-16)
sed -i "s/index[.]pck/index.pck?v=$pack_hash/g" build/index.html
