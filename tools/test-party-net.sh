#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p work
private=$(mktemp -d)
trap 'rm -f "$private/key.key" "$private/leaf.crt"; rmdir "$private"' EXIT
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
grep -q 'PASS independent WSS guardian' work/net-host.log
for seat in 0 1; do grep -q "PASS independent seat $seat" work/net-{left,right}.log; done
exit "$result"
