# Mosslight co-op proposal

Start with **two friends on separate devices**. One chooses **Play together**, picks a difficulty and shares an invite link or short code. The other joins from a portrait phone, desktop browser or native build. Both see the seed and difficulty before they ready up. A private session needs no account.

Imagine one player drawing Kilnhorn's charge while the other moves behind him. When his shield breaks, both see him collapse and have the same window to strike. If one player falls, their partner can spend that opening reviving them. Neither player has to give up their preferred weapon or controls.

## Rules for the first playtest

| Situation | Proposed behavior |
| --- | --- |
| Exploring | Share the seed, room, map and current side or overhead view. Each camera follows its own slime. Show the partner's hearts and a distinct offscreen arrow. Use a tap on the map to ping a destination. |
| Doors and gates | Both reach the same exit and press Use. Show who is ready and cancel if either walks away. Check the existing route and room-clear rules. One player wearing the required form can open the way for both. Spend a vault key only once. |
| Shrines | Both gather at the same crystal and confirm with Use. Check that both can shift and no attack is in flight. Move together to safe positions at the matching crystal. Preserve enemy health, phase and recovery. |
| Combat | Enemies choose a living target at windup and keep that aim through the attack. Show a target marker to both players. Share boss shields and stagger timers. Disable friendly fire and player blocking. |
| Rewards | Unlock forms and shortcuts for both. Give each player the full part and XP reward regardless of the last hit. Keep hearts, equipped form, weapons, spell charges and upgrades personal. Pool vault keys. |
| Trials | Use one timer. Either player can earn the parry bonus. A hit on either fails the clean trial. Give each player the bonus once. |
| Rescue | At zero hearts, leave a downed slime on nearby safe ground. Hold Use beside them for two seconds to restore two hearts. Taking damage interrupts the rescue. Clear the room to revive a fallen partner automatically. If both fall, apply the [difficulty rules](guide.md#runs-and-checkpoints) once to the party. |
| Menus | Keep the game running while someone checks their map. Allow shopping and forging in cleared rooms. Require both players to agree to pause. Show prompts using each device's own controls. |

Reuse **Use** for rescue, travel and confirmation so the phone needs no extra action button. Show the action before a tap and a progress ring during a rescue. Give rescue priority when a partner falls beside a shrine.

## How it would run

1. **Separate players from the world.** Extract movement, health, combat timers and inventory from [run.gd](../godot/game/run.gd) into per-player state. Split shared shop locations from purchases in [market.gd](../godot/game/market.gd). Process both players' inputs, then advance enemies, projectiles, hazards and trials once per 60 Hz tick. Keep solo on the same simulation with one player.
2. **Run the simulation on a headless Godot server.** Keep input, cameras, audio and rendering in [mosslight.gd](../godot/game/mosslight.gd) on each device. Send sequenced actions over secure WebSockets. The server validates movement, hits, spending, transitions and revives. Use short-lived invites, limit join attempts and issue a separate private reconnect token per seat.
3. **Keep local movement responsive.** Generate terrain from the same seed, floor and build using [cavern.gd](../godot/game/cavern.gd). Check room layout hashes at entry. Start with 20 state updates per second. Predict local movement, replay unacknowledged inputs after corrections and interpolate remote actors. Send the boss state and its ending tick so delayed packets never restart a stagger. Tag events by room and sequence to avoid duplicate loot or effects.
4. **Handle phone interruptions.** On disconnect, clear held inputs and freeze the party for up to 60 seconds. Restore the returning player from a live snapshot including both players, foes, projectiles and timers. After timeout, suspend the session at its last shared checkpoint. Extend [checkpoints.gd](../godot/game/checkpoints.gd) with a separate server-side co-op save for both seats. Keep solo saves and journals untouched. A checkpoint alone would reset living foes mid-fight.

Cloudflare Pages can host the browser build. Route a secure WebSocket endpoint to a small always-on machine running the headless server. A temporary Cloudflare Tunnel works for a supervised test and lasts only while its origin and tunnel are running. Measure server memory, bandwidth per pair and connection latency before choosing production capacity.

## Browser invites via WebRTC (investigation)

For a casual game, try **Host online → Share link → Join**. One player runs the existing 60 Hz [Symbiosis host](../godot/net/symbiosis_host.gd). Each guest connects only to that player. Keep the existing [dedicated LAN host](symbiosis-playtest.md) for long sessions. [A browser can pause a hidden game](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_web.html#background-processing), and the party loses its simulation if the host leaves.

A small signaling service would exchange short-lived room invites, offers, answers and network candidates. STUN helps peers discover a direct route. [ICE generally prefers direct routes](https://www.rfc-editor.org/rfc/rfc8445.html#section-5.1.2.2), with [TURN](https://webrtc.org/getting-started/turn-server) available to relay traffic for individual guests who need it. The relay can reserve resources during setup even when gameplay goes direct. Use expiring relay credentials. Start with browsers since [Godot requires a separate WebRTC extension for native builds](https://docs.godotengine.org/en/stable/tutorials/networking/webrtc.html).

### Local evidence at `38b720c`

* Two Chromium peers on one computer using the Godot 4.8 web template exchanged a reliable launch message and received 30 of 30 sends of a 9,000-byte four-player state at 20 Hz on an unordered channel with retries disabled. This isolated test used local signaling.
* Sampling the [four-player floor replay](../godot/tests/test_symbiosis_floor.gd) every third tick gave 7,245 packets for one guest, averaging 8,895 bytes and peaking at 11,176. At 20 Hz, three similar guests would need about 4.27 Mbps of host upload for snapshots alone. Offline zlib level 1 averaged 1,749 bytes, or about 0.84 Mbps across three guests. These estimates exclude transport overhead and do not measure compression time on a handheld.

### First playable test

1. Separate the transport from [client state handling](../godot/net/client.gd). Keep joins, ordered inputs, transitions, acknowledgments and resyncs reliable. Give lobby changes their own sequence because the simulation tick can stay fixed during pause.
2. Send compressed, size-limited [snapshots](../godot/net/symbiosis_wire.gd) on the unordered channel. Reject stale epochs and ticks before updating local state. Send oversized resyncs in bounded chunks over the reliable channel.
3. Play a floor on two separate networks, first directly and then forcing TURN. Verify the selected path, input latency, lost packets, backgrounding, reconnect, revival and a guardian gate. Measure upload and relay traffic again at four seats before deciding on hosting costs.

## Delivery and checks

| Milestone | Move on when |
| --- | --- |
| Two players offline | Script two independent input streams in one process. Confirm identical solo outcomes on fixed seeds, normal enemy speed, one reward per player and one key spent per vault. |
| One online floor | A portrait phone and desktop can join by invite, change views, clear a trial, revive, beat one guardian and advance together. Test at 100 ms round-trip latency with jitter. Record missed parries and visible corrections. |
| Recovery | Background the phone during a stagger, reconnect and verify the same boss health and remaining recovery time. Test timeout, simultaneous knockouts, duplicate inputs and mismatched builds. Check both solo saves afterward. |
| Five-floor playtest | Complete all five guardians, both mandatory crossings and a checkpoint resume. Compare clear times, stagger frequency and deaths with solo runs before tuning enemy health or numbers. |

The first decision after the online floor is whether gathering both players at every exit feels cooperative or slows the run. If it drags, test remote confirmation for previously visited doors while keeping first-time climbs and shrine crossings physical. Leave public matchmaking, competitive modes and larger parties for later.
