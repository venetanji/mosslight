#!/usr/bin/env bash
# This small, stable entry point keeps Steam attached across version changes.
set -eu
cd -- "$(dirname -- "$0")"
# Integration package only. Never fetch a regular release into this picker.
export MOSSLIGHT_OFFLINE=1
export MOSSLIGHT_LIBRARY="$PWD"
export LC_NUMERIC=C
root=./Mosslight.x86_64
flags=(--fullscreen)
if [[ -n ${SteamGameId:-} && -n ${DISPLAY:-} ]]; then
    flags+=(--display-driver x11 --resolution 1920x1080)
fi
if [[ ${1:-} == --offline ]]; then
    export MOSSLIGHT_OFFLINE=1
    shift
fi

# Only start a complete installation in our own library. The selection files
# hold an exact release tag, never a command line or a path.
selected() {
    local tag directory installed digest revision actual
    [[ -f "$1" ]] && read -r tag < "$1" || return 1
    [[ $tag =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]] || return 1
    directory="./versions/$tag"
    [[ -f "$directory/release.txt" ]] || directory=.
    read -r installed digest revision < "$directory/release.txt" || return 1
    [[ $installed == "$tag" && $revision =~ ^[a-f0-9]{40}$ && -x "$directory/Mosslight.x86_64" ]] || return 1
    actual=$(sha256sum "$directory/Mosslight.x86_64") || return 1
    [[ ${actual%% *} == "$digest" ]] || return 1
    printf '%s\n' "$directory/Mosslight.x86_64"
}

while true; do
    picker=$(selected versions/picker) || picker=$root
    status=0
    "$picker" "${flags[@]}" "$@" -- --launcher || status=$?
    if (( status != 10 && status != 0 )) && [[ $picker != "$root" ]]; then
        status=0
        "$root" "${flags[@]}" "$@" -- --launcher || status=$?
    fi
    (( status == 10 )) || exit "$status"
    game=$(selected versions/selected) || exit 1
    status=0
    "$game" "${flags[@]}" "$@" -- --play || status=$?
    (( status == 11 )) || exit "$status"
done
