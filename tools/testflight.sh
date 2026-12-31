#!/usr/bin/env bash
# Run from the tag-only job. Adapted from Tetrilaunch's manual distribution
# signing flow. No development devices or profile files in the repository.
set -euo pipefail
[[ ${GITHUB_REF:-} == refs/tags/ios-testflight-* && ${GITHUB_EVENT_NAME:-} == push ]]
for name in IOS_DIST_CERT_P12 IOS_DIST_CERT_PASSWORD ASC_API_KEY_P8 ASC_API_KEY_ID ASC_API_ISSUER_ID APPLE_TEAM_ID; do
    if [[ -z ${!name:-} ]]; then echo "::error::Missing $name in ios-build"; exit 1; fi
done
cd work/ios
umask 077
tmp=$(mktemp -d "$RUNNER_TEMP/mosslight.XXXXXX")
keychain="$tmp/build.keychain-db"
cleanup() {
    security delete-keychain "$keychain" || true
    rm -r "$tmp"
}
trap cleanup EXIT
password=$(uuidgen)
security create-keychain -p "$password" "$keychain"
security set-keychain-settings -lut 3600 "$keychain"
security unlock-keychain -p "$password" "$keychain"
printf %s "$IOS_DIST_CERT_P12" | base64 -D > "$tmp/dist.p12"
security import "$tmp/dist.p12" -k "$keychain" -P "$IOS_DIST_CERT_PASSWORD" -T /usr/bin/codesign
security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k "$password" "$keychain" >/dev/null
security list-keychains -d user -s "$keychain" "$HOME/Library/Keychains/login.keychain-db"
key="$tmp/AuthKey_$ASC_API_KEY_ID.p8"
printf %s "$ASC_API_KEY_P8" | base64 -D > "$key"
unset IOS_DIST_CERT_P12 IOS_DIST_CERT_PASSWORD ASC_API_KEY_P8
auth=(-allowProvisioningUpdates -authenticationKeyPath "$key"
      -authenticationKeyID "$ASC_API_KEY_ID" -authenticationKeyIssuerID "$ASC_API_ISSUER_ID")
archive="$tmp/Mosslight.xcarchive"
profile="Mosslight App Store"
bundle="io.github.venetanji.mosslight"
xcodebuild -version
# The exported Godot project contains just one native target.
xcodebuild -quiet archive -project Mosslight.xcodeproj -scheme Mosslight \
    -configuration Release -destination 'generic/platform=iOS' -archivePath "$archive" \
    "${auth[@]}" DEVELOPMENT_TEAM="$APPLE_TEAM_ID" CODE_SIGN_STYLE=Manual \
    CODE_SIGN_IDENTITY="Apple Distribution" PROVISIONING_PROFILE_SPECIFIER="$profile" \
    CURRENT_PROJECT_VERSION="$GITHUB_RUN_NUMBER"
app="$archive/Products/Applications/Mosslight.app"
for file in Mosslight.pck PrivacyInfo.xcprivacy THIRD_PARTY_NOTICES.md godot-copyright.txt embedded.mobileprovision; do
    test -s "$app/$file"
done
test "$(plutil -extract CFBundleIdentifier raw "$app/Info.plist")" = "$bundle"
test "$(plutil -extract CFBundleVersion raw "$app/Info.plist")" = "$GITHUB_RUN_NUMBER"
codesign --verify --deep --strict "$app"
cat > "$tmp/export.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
    <key>method</key><string>app-store-connect</string>
    <key>destination</key><string>upload</string>
    <key>teamID</key><string>$APPLE_TEAM_ID</string>
    <key>signingStyle</key><string>manual</string>
    <key>provisioningProfiles</key><dict><key>$bundle</key><string>$profile</string></dict>
    <key>manageAppVersionAndBuildNumber</key><false/>
    <key>uploadSymbols</key><true/>
</dict></plist>
EOF
xcodebuild -exportArchive -archivePath "$archive" -exportOptionsPlist "$tmp/export.plist" "${auth[@]}"
