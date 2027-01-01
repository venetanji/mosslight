#!/usr/bin/env bash
# Cross-export the native iOS project with our pinned Linux editor.
set -euo pipefail
cd "$(dirname "$0")/.."
python3 tools/export_template.py ios
export XDG_DATA_HOME="$PWD/work/ios-data"
templates="$XDG_DATA_HOME/godot/export_templates/4.8.stable"
mkdir -p "$templates" work/ios
ln -sfn "$PWD/work/ios.zip" "$templates/ios.zip"
godot --headless --path godot --import >work/ios-import.log 2>&1
godot --headless --path godot --export-release iOS ../work/ios/Mosslight.xcodeproj >work/ios-export.log 2>&1 || {
    tail -25 work/ios-export.log
    exit 1
}
if grep -E 'SCRIPT ERROR|ERROR:' work/ios-{import,export}.log; then exit 1; fi
test -s work/ios/Mosslight.pck
python3 tools/prepare_ios.py
cp THIRD_PARTY_NOTICES.md docs/godot-copyright.txt work/ios/
cd work/ios
# Drop stale assets from earlier exports, including the default launch logo.
zip -q -r -1 -FS ../Mosslight-Xcode.zip Mosslight Mosslight.pck Mosslight.xcodeproj Mosslight.xcframework \
    AccessKit.xcframework MoltenVK.xcframework PrivacyInfo.xcprivacy THIRD_PARTY_NOTICES.md godot-copyright.txt
echo "Exported work/Mosslight-Xcode.zip"
