#!/usr/bin/env bash
# This small, stable entry point keeps Steam attached across version changes.
set -eu
cd -- "$(dirname -- "$0")"
export MOSSLIGHT_LIBRARY="$PWD"
export LC_NUMERIC=C
root=./Mosslight.x86_64
# Co-op uses the binary bundled with this script.
case ${1:-} in
    --duo|--join) exec "$root" -- "$@" ;;
    --party|--symbiosis)
        mode=$1
        shift
        count=2
        expected='Both party seats ready'
        rules=()
        local_access=(--local-invite)
        if [[ $mode == --symbiosis ]]; then
            count=4
            expected='Symbiosis seats ready'
            rules=(--symbiosis)
            for arg in "$@"; do
                case $arg in
                    --resume-party=*) local_access=() ;;
                    --seats=[234]) count=${arg#--seats=} ;;
                esac
            done
        fi
        client_flags=()
        if [[ ${1:-} == --check ]]; then
            shift
            client_flags=(--headless --quit-after 720)
            if [[ $mode == --symbiosis ]]; then export MOSS_LOCAL_CHECK=1; fi
        fi
        umask 077
        private=$(mktemp -d)
        children=()
        cleanup_party() {
            for pid in "${children[@]}"; do kill "$pid" 2>/dev/null || true; done
            rm -rf -- "$private"
        }
        trap cleanup_party EXIT
        trap 'exit 130' INT TERM
        export MOSS_CA="$private/leaf.crt"
        openssl req -x509 -newkey rsa:2048 -nodes -subj /CN=localhost \
            -addext 'subjectAltName=IP:127.0.0.1,DNS:localhost' -days 1 \
            -keyout "$private/key.key" -out "$MOSS_CA" 2>"$private/cert.log" || {
            cat "$private/cert.log" >&2
            exit 1
        }
        invite=$(openssl rand -hex 5)
        MOSS_BIND=127.0.0.1 MOSS_PORT=8443 MOSS_CODE="$invite" MOSS_KEY="$private/key.key" \
            MOSS_CERT="$MOSS_CA" stdbuf -oL "$root" --headless -- --party-host "${rules[@]}" "$@" >"$private/host.log" 2>&1 &
        children+=("$!")
        for i in {1..300}; do
            if grep -q '^Private party listening' "$private/host.log"; then break; fi
            kill -0 "${children[0]}" 2>/dev/null || break
            sleep .1
        done
        cat "$private/host.log"
        grep -q '^Private party listening' "$private/host.log" || exit 1
        for ((seat=0; seat<count; seat++)); do
            MOSS_LOCAL_INVITE="$invite" "$root" "${client_flags[@]}" -- --join "${local_access[@]}" "${rules[@]}" &
            children+=("$!")
        done
        if [[ $mode == --symbiosis && -z ${MOSS_LOCAL_CHECK:-} ]]; then
            # Give everyone time to copy a code and confirm the seat.
            for pid in "${children[@]:1}"; do wait "$pid" || true; done
            exit 0
        fi
        for i in {1..300}; do
            if grep -q "^$expected" "$private/host.log"; then break; fi
            sleep .1
        done
        grep "^$expected" "$private/host.log" || {
            cat "$private/host.log" >&2
            exit 1
        }
        wait -n
        exit 0 ;;
esac
flags=(--fullscreen)
if [[ -n ${SteamGameId:-} && -n ${DISPLAY:-} ]]; then
    flags+=(--display-driver x11 --resolution 1920x1080)
fi
# Keep local v0.0.0 playtests separate from the release library.
if read -r bundle _ < release.txt && [[ $bundle == v0.0.0 ]]; then
    export MOSSLIGHT_OFFLINE=1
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
