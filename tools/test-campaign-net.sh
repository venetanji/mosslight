#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p work
private=$(mktemp -d)
trap 'rm -rf -- "$private"' EXIT
export XDG_DATA_HOME="$private/profile"
export MOSS_KEY="$private/key.key" MOSS_CERT="$private/leaf.crt" MOSS_CA="$private/leaf.crt"
export MOSS_BIND=127.0.0.1 MOSS_PORT=$((24000 + RANDOM % 15000))
MOSS_CODE=$(openssl rand -hex 5)
export MOSS_CODE
openssl req -x509 -newkey rsa:2048 -nodes -subj /CN=localhost \
    -addext 'subjectAltName=IP:127.0.0.1,DNS:localhost' -days 1 \
    -keyout "$MOSS_KEY" -out "$MOSS_CERT" 2>work/party-cert.log
options=()
floor=5
if [[ "${1:-}" == --first ]]; then options+=(--first); floor=2; fi
run() {
    timeout 1200 godot --headless --fixed-fps 60 --path godot --script "res://tests/$1.gd" \
        -- --seed=4826 "${options[@]}" >"work/$2.log" 2>&1
}
solo="$XDG_DATA_HOME/godot/app_userdata/Mosslight"
mkdir -p "$solo"
for name in run journal; do printf 'solo fixture %s' "$name" >"$solo/mosslight-$name"; done
if [[ -n "${MOSS_REPLAY_DIR:-}" ]]; then
    cp "$MOSS_REPLAY_DIR"/seat{0,1}.txt "$solo/"
else
    options+=(--record)
    run test_party_campaign campaign-record
    if grep -Eq 'SCRIPT ERROR|ERROR:|FAIL ' work/campaign-record.log; then exit 1; fi
    grep -q 'PASS party expedition' work/campaign-record.log
    cat work/campaign-record.log
fi
run campaign_host campaign-host &
server=$!
for i in {1..400}; do
    if grep -q 'READY campaign relay' work/campaign-host.log; then break; fi
    sleep .05
done
run campaign_client campaign-left &
left=$!
run campaign_client campaign-right &
right=$!
result=0
for pid in "$server" "$left" "$right"; do wait "$pid" || result=1; done
cat work/campaign-{host,left,right}.log
if grep -Eq 'SCRIPT ERROR|ERROR:|FAIL ' work/campaign-{host,left,right}.log; then exit 1; fi
grep -q 'PASS recovered live encounter' work/campaign-host.log
grep -q 'PASS campaign host' work/campaign-host.log
for seat in 0 1; do grep -q "PASS campaign seat $seat floor $floor" work/campaign-{left,right}.log; done
slot=$(awk '/^Shared checkpoint / {print $3}' work/campaign-host.log)
[[ "$slot" =~ ^[a-f0-9]{16}$ ]]
timeout 20 godot --headless --path godot --quit-after 5 --script res://net/server.gd \
    -- "--resume-party=$slot" >work/campaign-resume.log 2>&1
cat work/campaign-resume.log
if grep -Eq 'SCRIPT ERROR|ERROR:|FAIL ' work/campaign-resume.log; then exit 1; fi
grep -q "Party floor $floor recipe groves-1" work/campaign-resume.log
for name in run journal; do printf 'solo fixture %s' "$name" | cmp - "$solo/mosslight-$name"; done
echo 'PASS restarted host and preserved solo files'
exit "$result"
