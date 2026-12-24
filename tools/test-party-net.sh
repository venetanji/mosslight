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
run() {
    timeout 45 godot --headless --path godot --script "res://tests/$1.gd" -- --seed=4826 >"work/$2.log" 2>&1
}
solo="$XDG_DATA_HOME/godot/app_userdata/Mosslight"
mkdir -p "$solo"
for name in run journal; do printf 'solo fixture %s' "$name" >"$solo/mosslight-$name"; done
run test_net net
run test_net_host net-host &
server=$!
for i in {1..200}; do
    if grep -q 'READY private test' work/net-host.log; then break; fi
    sleep .05
done
run test_net_client net-left &
left=$!
run test_net_client net-right &
right=$!
result=0
for pid in "$server" "$left" "$right"; do wait "$pid" || result=1; done
cat work/net{,-host,-left,-right}.log
if grep -Eq 'SCRIPT ERROR|ERROR:|FAIL ' work/net{,-host,-left,-right}.log; then exit 1; fi
grep -q 'PASS private party' work/net.log
grep -q 'PASS live reconnect during guardian stagger' work/net-host.log
grep -q 'PASS independent WSS guardian' work/net-host.log
for seat in 0 1; do grep -q "PASS independent seat $seat" work/net-{left,right}.log; done
slot=$(awk '/^Shared checkpoint / {print $3}' work/net-host.log)
[[ "$slot" =~ ^[a-f0-9]{16}$ ]]
timeout 20 godot --headless --path godot --quit-after 5 --script res://net/server.gd \
    -- "--resume-party=$slot" >work/net-resume.log 2>&1
cat work/net-resume.log
if grep -Eq 'SCRIPT ERROR|ERROR:|FAIL ' work/net-resume.log; then exit 1; fi
grep -q 'Party floor 2' work/net-resume.log
for name in run journal; do printf 'solo fixture %s' "$name" | cmp - "$solo/mosslight-$name"; done
echo 'PASS restarted host on floor two and preserved solo files'
exit "$result"
