# Private two-player playtest

Use one checkout of the same build for the host and both clients. Nothing is hosted by the project. This example uses Godot 4.8, Bash and OpenSSL on Linux. Run it from the repository root. It creates a temporary profile and a one-day certificate for loopback only.

```bash
umask 077
playtest=$(mktemp -d)
export XDG_DATA_HOME="$playtest/profile"
export MOSS_KEY="$playtest/server.key" MOSS_CERT="$playtest/server.crt"
export MOSS_CA="$MOSS_CERT" MOSS_BIND=127.0.0.1 MOSS_PORT=8443
openssl req -x509 -newkey rsa:2048 -nodes -subj /CN=localhost \
    -addext 'subjectAltName=IP:127.0.0.1,DNS:localhost' -days 1 \
    -keyout "$MOSS_KEY" -out "$MOSS_CERT"
godot --headless --path godot --import
./play.sh --join &
./play.sh --join &
./tools/party-host.sh --seed=4826
```

In each window use `wss://127.0.0.1:8443` and the five-minute invite printed by the host. Choose **Join party** in the first window, then the second. Both start at the same crystal. Press Enter in each window there to switch views. Keep the profile directory for as long as you want to resume. Stop the host with Ctrl+C. Keep certificates, keys, codes and slots private. Never disable certificate checks. Browser clients need the CA in a trusted test profile.

The desktop join scene accepts the usual single-player controls on each device. A matching local web export can select this scene with `?party=1`. The touch Use button sends a hold for rescue. No public endpoint, discovery, tunneling, browser deployment or solo slot changes are required. The invite allocates two seats in connection order. A per-seat credential stays in memory and rotates on a successful reconnect. Never share a reconnect credential.

## Returning to a session

- A disconnect, mobile app pause or loss of web focus clears queued inputs and readiness. The host holds the encounter for 60 seconds after detecting a disconnect. A silent connection is detected after three seconds. Choose **Reconnect** in the same open client. It uses the original address and its private credential. Release held controls before moving again.
- During the grace period both seats resume the same encounter. Enemy recovery, projectiles, health and rewards stay in memory. After timeout the host suspends the party at the last shared checkpoint and waits for the missing seat. A simultaneous defeat retries that checkpoint with both players healed. Everyone loses progress made since the boundary.
- Only the host writes `user://party-<slot>.bin`. A shared checkpoint records both players at run start, successful room crossings, shrine shifts, grove entry and exit, and each mechanism change. A cold restore in a grove rebuilds the geometry at the stored puzzle step and clears transient strikes and projectiles. It includes the floor's encounters, food, generator seed, shared state and combat RNG. Its build tag, checksum and room digest are checked on load.
- Closing the app or reloading the tab discards the credential. To recover after this or a host restart, stop the old session and launch `tools/party-host.sh --resume-party=<slot>` using the printed 16-character slot ID and the same host profile. The host reopens the checkpoint and issues a fresh invite. Join in the original order to retain personal equipment. Live encounter recovery only works while the original host and both client sessions still exist.

## Campaign rules

Local and network play default to `groves-1`. Follow the west branch from the starting room. Clear the fork, gather on the portal on the reward landing and both press Use. Take turns pushing from the left as the needle crosses the green band. One player can pick up the bloom for both. Gather at the left portal to return. The same site stays solved when you switch views. Either player can prepare a regional shortcut.

Both clients advertise supported recipes on join and reconnect. The host selects its saved recipe and rejects incompatible clients before allocating seats. Use `--recipe=expedition-1` on the host for the earlier terrain. Protocol `ml-duo-11` synchronizes each player's shape XP, individual conversations and shared quest progress as well as the host’s charge paths and Eclipse beams. The host upgrades existing `ml-duo-4` checkpoints with empty quest marks. The host reads `ml-duo-3` party checkpoints with their original recipe and `ml-duo-2` as `expedition-1`. Only use disposable copies of earlier party slots with this candidate. Older client binaries need updating. The host uses the existing floor IDs for rooms, edges and foes and the grove manifest for site IDs. A changed map or unknown site fails restoration.

## What crosses the wire

The host runs one 60 Hz party and sends display snapshots every three ticks and at transitions. Clients generate terrain locally, verify a digest of the room, then acknowledge before play continues. Protocol version and layout must match. Change the build string with incompatible rules or schema changes.

Only the host sends serialized state. It accepts bounded ASCII commands, limits connection attempts per address, caps queued inputs at 12 per seat and advances at most one frame per seat per tick. Sequences and the room epoch reject duplicates and stale actions. Missing inputs become neutral. Local movement is predicted, corrected and replayed after acknowledgment. The partner position interpolates over three ticks. Damage, inventory, rewards, doors, revives and enemy timers remain authoritative. Cosmetic particles and sound events are incomplete on replicas.

## Verification

Run `godot --headless --path godot --import` then `tools/test-party-net.sh`. The test creates a temporary loopback certificate and removes it afterward.

- The in-process pair enters through the join form over real WSS. It checks bad invites, movement, a paired shrine and rescue. A deterministic simulated 100 ms round trip with jitter, duplicates and loss measures guard activations and position corrections. Guard activations do not measure successful parries.
- Three independent Godot processes start at the first guardian's crystal with a weakness weapon and ten hearts each. Both clients shift, one suspends during the first guardian opening and reconnects, then both finish the fight, confirm at the exit and receive floor two. The script restarts the host from its disk slot and checks isolated solo file fixtures. The server reports elapsed time, static engine allocations and outgoing application payload, excluding TLS framing.
- `godot --headless --fixed-fps 60 --path godot --script res://tests/test_expedition.gd -- --seed=4826` drives both seats through five floors via the authoritative input decoder, with duplicate packets and a floor-three restore. This is the earlier expedition recipe.
- `godot --headless --fixed-fps 60 --path godot --script res://tests/test_party_codec.gd` covers the previous party schema, all three mechanisms, both projections, simultaneous input, and mismatched manifests.
- `tools/test-campaign-net.sh` first records both players' inputs through all five floors with a west loop on each. It replays them through two independent Join scenes and a headless WSS server, checks a live guardian interruption, then restarts the server from disk. Add `--first` to end on entry to floor two. The test clock waits for both inputs and accelerates simulation. Use the regular guardian check above for real-time socket scheduling.
- These checks cover loopback. Physical phones and WAN conditions still need separate testing.
