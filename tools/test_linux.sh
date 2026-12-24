#!/usr/bin/env bash
# Exercise the exact archive that will go to GitHub Releases in a fresh home.
set -euo pipefail
cd "$(dirname "$0")/.."
scratch=$(mktemp -d "$PWD/work/linux-test.XXXXXX")
trap 'rm -rf -- "$scratch"' EXIT
archive="$PWD/work/linux/Mosslight-linux-x86_64.zip"
(cd work/linux && sha256sum -c SHA256SUMS)
unzip -q "$archive" -d "$scratch/Steam Games"
export XDG_DATA_HOME="$scratch/data" XDG_CONFIG_HOME="$scratch/config" XDG_CACHE_HOME="$scratch/cache"
export GAME="$scratch/Steam Games/Mosslight"
read -r tag digest revision < "$GAME/release.txt"
test "$revision" = "$(git rev-parse HEAD)"
test "$digest" = "$(sha256sum "$GAME/Mosslight.x86_64" | cut -d' ' -f1)"
test -x "$GAME/launch.sh" && test -x "$GAME/Mosslight.x86_64"
for name in portrait landscape hero logo icon; do cmp "steam/$name.png" "$GAME/steam/$name.png"; done
# Probe the packaged script without making the test depend on GitHub.
# Release pickers can refresh, while local builds and explicit offline runs cannot.
probe="$scratch/picker"
mkdir "$probe"
cp "$GAME/launch.sh" "$probe/"
printf '%s\n' '#!/bin/bash' 'echo "${MOSSLIGHT_OFFLINE:-0}"' > "$probe/Mosslight.x86_64"
chmod +x "$probe/Mosslight.x86_64"
echo "v0.0.0 $digest $revision" > "$probe/release.txt"
test "$(env -u MOSSLIGHT_OFFLINE "$probe/launch.sh")" = 1
echo "v0.3.0 $digest $revision" > "$probe/release.txt"
test "$(env -u MOSSLIGHT_OFFLINE "$probe/launch.sh")" = 0
test "$(env -u MOSSLIGHT_OFFLINE "$probe/launch.sh" --offline)" = 1
echo "PASS release refresh and offline opt-out"

mkdir "$scratch/versions-test"
timeout 45 godot --headless --path godot --script res://tests/test_releases.gd \
    -- "$scratch/versions-test" "$archive" "$tag" |& tee work/linux-versions.log
grep -q 'PASS version picker controller selection and cancel' work/linux-versions.log

# Use real X events on an isolated display. Each handoff must create a new
# native window while Steam's launch target stays alive.
timeout 60 xvfb-run -a -s '-screen 0 1920x1080x24' env -u WAYLAND_DISPLAY \
    LIBGL_ALWAYS_SOFTWARE=1 bash -eu <<'DISPLAY_TEST' |& tee work/linux-window.log
"$GAME/launch.sh" --offline --display-driver x11 --audio-driver Dummy --resolution 1920x1080 &
session=$!
trap 'kill "$session" 2>/dev/null || true' EXIT
previous=0
focus_game() {
    while kill -0 "$session" 2>/dev/null; do
        win=$(xdotool search --onlyvisible --name '^Mosslight$' | head -1 || true)
        if [[ -n "$win" ]]; then
            owner=$(xdotool getwindowpid "$win" 2>/dev/null || true)
            if [[ -n "$owner" && $owner != "$previous" ]]; then
                previous=$owner
                xdotool windowfocus --sync "$win"
                sleep 1
                return
            fi
        fi
        sleep .15
    done
    return 1
}
focus_game
xdotool key Return
focus_game
# The first Back can skip the opening. A second one leaves the home screen.
xdotool key Escape
sleep .6
if kill -0 "$previous" 2>/dev/null; then xdotool key Escape; fi
focus_game
xdotool key Escape
wait "$session"
trap - EXIT
DISPLAY_TEST
if grep -E 'SCRIPT ERROR|ERROR:|FAIL ' work/linux-{versions,window}.log; then exit 1; fi
test "$(grep -c 'Mosslight launcher |' work/linux-window.log)" = 2
grep -Fq "Mosslight game | $tag" work/linux-window.log
test "$(cat "$GAME/versions/selected")" = "$tag"
echo "PASS Linux $tag offline launcher, game, return to versions and exit"

# Use the binary and launcher from the archive, including the real TLS path.
timeout 80 "$GAME/launch.sh" --party --check |& tee work/linux-party.log
grep -q '^Both party seats ready / groves-1' work/linux-party.log
if grep -Eq 'SCRIPT ERROR|ERROR:|FAIL ' work/linux-party.log; then exit 1; fi
echo "PASS Linux packaged WSS host and two clients"
