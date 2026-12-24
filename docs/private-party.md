# Private two-player playtest

Depends on the [local party](local-party.md). Nothing is hosted by the project. Use a private test machine with Godot 4.8, OpenSSL and a matching certificate and key kept outside the repository. Keep the test on loopback unless setting up a supervised private LAN. Only connect to a trusted host.

```sh
MOSS_CERT=/absolute/path/server.crt MOSS_KEY=/absolute/path/server.key ./tools/party-host.sh --seed=4826
./play.sh --join
```

Run the join command in two separate processes. Enter the host's WSS address and the five-minute code shown privately in its terminal. The default address is `wss://127.0.0.1:8443`. Use a certificate valid for the address. Native clients can set `MOSS_CA` to the absolute path of the test CA certificate. Browsers use the device trust store. Host settings `MOSS_BIND` and `MOSS_PORT` select the private interface and port. Keep the key and code out of URLs and screenshots.

The desktop join scene accepts the usual single-player controls on each device. A matching local web export can select this scene with `?party=1`. The touch Use button sends a hold for rescue. No public endpoint, discovery, tunneling, browser deployment or solo slot changes are required. The invite allocates two seats in connection order. This first test ends on disconnect. Per-seat credentials are issued privately in memory for the recovery milestone.

## What crosses the wire

The host runs one 60 Hz party and sends display snapshots every three ticks and at transitions. Clients generate terrain locally, verify a digest of the room, then acknowledge before play continues. Protocol version and layout must match. Change the build string with incompatible rules or schema changes.

Only the host sends serialized state. It accepts bounded ASCII commands, limits connection attempts per address, caps queued inputs at 12 per seat and advances at most one frame per seat per tick. Sequences and the room epoch reject duplicates and stale actions. Missing inputs become neutral. Local movement is predicted, corrected and replayed after acknowledgment. The partner position interpolates over three ticks. Damage, inventory, rewards, doors, revives and enemy timers remain authoritative. Cosmetic particles and sound events are incomplete on replicas.

## Verification

Run `godot --headless --path godot --import` then `tools/test-party-net.sh`. The test creates a temporary loopback certificate and removes it afterward.

- The in-process pair enters through the join form over real WSS. It checks bad invites, movement, a paired shrine and rescue. A deterministic simulated 100 ms round trip with jitter, duplicates and loss measures guard activations and position corrections. Guard activations do not measure successful parries.
- Three independent Godot processes start at the first guardian's crystal with a weakness weapon and ten hearts each. Both clients shift, fight the guardian through both phases, confirm at the exit and receive floor two. The server reports elapsed time, static engine allocations and outgoing application payload, excluding TLS framing.
- The local checks do not cover physical phone controls, WAN behavior, or a continuous online campaign. Test these separately before treating the feature as ready for public use.
