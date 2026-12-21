#!/usr/bin/env bash
# Build a portable, versioned copy with a single native Godot binary.
set -euo pipefail
cd "$(dirname "$0")/.."
version=${1:-v0.0.0}
if ! [[ "$version" =~ ^v(0|[1-9][0-9]{0,5})\.(0|[1-9][0-9]{0,5})\.(0|[1-9][0-9]{0,5})$ ]]; then
    echo "Expected a tag such as v0.1.0" >&2
    exit 2
fi
out=work/linux/Mosslight
archive=Mosslight-linux-x86_64.zip
mkdir -p "$out/steam"
python3 tools/export_template.py linux
godot --headless --path godot --import >work/linux-import.log 2>&1
godot --headless --path godot --export-release Linux "../$out/Mosslight.x86_64" >work/linux-export.log 2>&1
if grep -E 'SCRIPT ERROR|ERROR:' work/linux-{import,export}.log; then exit 1; fi
install -m 755 linux/launch.sh "$out"
cp THIRD_PARTY_NOTICES.md docs/godot-copyright.txt "$out/"
cp steam/{portrait,landscape,hero,logo,icon}.png "$out/steam/"
chmod 755 "$out/Mosslight.x86_64"
digest=$(sha256sum "$out/Mosslight.x86_64" | cut -d' ' -f1)
echo "$version $digest $(git rev-parse HEAD)" > "$out/release.txt"
cd work/linux
# An explicit list keeps local versions, saves and build debris out of releases.
rm -f "$archive"
zip -q -6 "$archive" Mosslight/{Mosslight.x86_64,release.txt,launch.sh,THIRD_PARTY_NOTICES.md,godot-copyright.txt} \
    Mosslight/steam/{portrait,landscape,hero,logo,icon}.png
sha256sum "$archive" > SHA256SUMS
echo "Built Mosslight $version in work/linux/$archive"
