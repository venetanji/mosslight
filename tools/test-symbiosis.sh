#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
umask 077
mkdir -p work
private=$(mktemp -d "$PWD/work/symbiosis.XXXXXXXX")
trap 'rm -rf -- "$private"' EXIT
export XDG_DATA_HOME="$private/profile"
export MOSS_KEY="$private/key.key" MOSS_CERT="$private/leaf.crt" MOSS_CA="$private/leaf.crt"
export MOSS_BIND=127.0.0.1 MOSS_PORT=$((24000 + RANDOM % 15000))
MOSS_CODE=$(openssl rand -hex 5)
export MOSS_CODE
openssl req -x509 -newkey rsa:2048 -nodes -subj /CN=localhost \
    -addext 'subjectAltName=IP:127.0.0.1,DNS:localhost' -days 1 \
    -keyout "$MOSS_KEY" -out "$MOSS_CERT" 2>"$private/cert.log"
extra=()
phases=(live cold arena)
if [[ ${1:-} == --kin ]]; then extra=(--kin); phases=(pack live cold arena); fi
if [[ ${1:-} == --kin-pack ]]; then extra=(--kin); phases=(pack); fi
run() {
    local script="$1" log="$2"
    shift 2
    timeout 105 godot --headless --path godot --script "res://tests/test_symbiosis${script}.gd" -- --symbiosis --seed=4826 "${extra[@]}" "$@" >"$log" 2>&1
    if grep -Eq 'SCRIPT ERROR|ERROR:|FAIL ' "$log"; then cat "$log"; return 1; fi
}
for phase in "${phases[@]}"; do
    if [[ ${1:-} == --arena && $phase != arena ]]; then continue; fi
    script=_host
    out="work/sym-$phase"
    flags=()
    if [[ $phase == pack ]]; then flags=(--kin-pack --top); fi
    if [[ $phase == cold ]]; then
        slot=$(awk '/^Shared checkpoint / {print $3}' work/sym-live-host.log)
        flags=(--cold "--resume-party=$slot")
    fi
    if [[ $phase == arena ]]; then
        script=_arena
        flags=(--arena)
    fi
    run "$script" "$out-host.log" --lan "${flags[@]}" &
    server=$!
    for i in {1..150}; do
        if grep -q '^READY expedition' "$out-host.log"; then break; fi
        sleep .05
    done
    grep -q '^READY expedition' "$out-host.log" || { cat "$out-host.log"; exit 1; }
    children=()
    for seat in 3 2 1 0; do
        MOSS_SEAT=$seat run _client "$out-$seat.log" "${flags[@]}" &
        children+=("$!")
        if [[ $phase == cold ]]; then sleep .25; fi
    done
    for pid in "$server" "${children[@]}"; do wait "$pid"; done
    cat "$out"*.log
    grep -Eq 'PASS four WSS seats|PASS clocked guardian' "$out-host.log"
    for seat in 0 1 2 3; do grep -q "PASS owned seat $seat" "$out"-[0-3].log; done
done

if [[ ${1:-} == --floor ]]; then
    replay() {
        timeout 360 godot --fixed-fps 60 --headless --path godot --script "res://tests/test_symbiosis_$1.gd" -- --symbiosis --seed=4826 --record >"work/replay-$2.log" 2>&1
    }
    replay floor record
    grep -q '^PASS four Slimes' work/replay-record.log
    replay relay host &
    server=$!
    for i in {1..200}; do
        if grep -q '^READY expedition' work/replay-host.log; then break; fi
        sleep .05
    done
    children=()
    for seat in 0 1 2 3; do
        replay replay "$seat" &
        children+=("$!")
    done
    for pid in "$server" "${children[@]}"; do wait "$pid"; done
    cat work/replay-*.log
    if grep -Eq 'SCRIPT ERROR|ERROR:|FAIL ' work/replay-*.log; then exit 1; fi
    grep -q 'PASS network floor' work/replay-host.log
    for i in 0 1 2 3; do grep -q "PASS replay seat $i" work/replay-[0-3].log; done
fi
