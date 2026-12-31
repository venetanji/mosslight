#!/usr/bin/env bash
# Native ARM64 playtest. Use a separate, persistent local test identity
# so re-installing with adb install -r keeps existing playtest saves.
set -euo pipefail
cd "$(dirname "$0")/.."
export JAVA_HOME="${JAVA_HOME:-/usr/lib/jvm/java-17-openjdk}"
sdk="${ANDROID_SDK_ROOT:-${ANDROID_HOME:-$PWD/work/android-sdk}}"
tools="${ANDROID_BUILD_TOOLS:-$sdk/build-tools/36.1.0}"
export PATH="$JAVA_HOME/bin:$tools:$sdk/platform-tools:$PATH"
for exe in java keytool apksigner zipalign aapt godot; do
    command -v "$exe" >/dev/null || { echo "Missing $exe. Set JAVA_HOME and ANDROID_HOME to JDK 17 and the Android SDK." >&2; exit 1; }
done
python3 tools/export_template.py android
out="$PWD/work/android"
keys="${XDG_DATA_HOME:-$HOME/.local/share}/mosslight/android-playtest"
mkdir -p "$out" "$out/config/godot"
install -d -m 700 "$keys"
if [[ ! -f "$keys/playtest.p12" ]]; then
    (
        umask 077
        python3 -c 'import secrets; print(secrets.token_urlsafe(32))' > "$keys/password"
        keytool -genkeypair -keystore "$keys/playtest.p12" -storetype PKCS12 -alias playtest \
            -keyalg RSA -keysize 3072 -validity 10000 -dname 'CN=Mosslight Local Playtest' \
            -storepass:file "$keys/password" -noprompt
    )
fi
export XDG_CONFIG_HOME="$out/config" XDG_DATA_HOME="$out/data"
cat > "$XDG_CONFIG_HOME/godot/editor_settings-4.8.tres" <<SETTINGS
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/java_sdk_path = "$JAVA_HOME"
export/android/android_sdk_path = "$sdk"
export/android/shutdown_adb_on_exit = false
SETTINGS
godot --headless --path godot --import >"$out/import.log" 2>&1
godot --headless --path godot --export-release Android "$out/unsigned.apk" >"$out/export.log" 2>&1 || {
    tail -22 "$out/export.log"; exit 1;
}
if grep -E 'SCRIPT ERROR|ERROR:' "$out"/{import,export}.log; then exit 1; fi
# Include notices in the APK before aligning and signing it.
zip -q -j "$out/unsigned.apk" THIRD_PARTY_NOTICES.md docs/godot-copyright.txt
zipalign -P 16 -f 4 "$out/unsigned.apk" "$out/aligned.apk"
apksigner sign --ks "$keys/playtest.p12" --ks-pass "file:$keys/password" --v4-signing-enabled false \
    --out "$out/signed.apk" "$out/aligned.apk"
apksigner verify --verbose "$out/signed.apk"
zipalign -P 16 -c 4 "$out/signed.apk"
aapt dump badging "$out/signed.apk" >"$out/badging.txt"
grep -E "^package:|^native-code:|^launchable-activity:" "$out/badging.txt"
mv "$out/signed.apk" "$out/Mosslight.apk"
rm "$out/unsigned.apk" "$out/aligned.apk"
echo "Built work/android/Mosslight.apk"
