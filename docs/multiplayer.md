# Mosslight co-op proposal

For the two-to-four-player design, see [Symbiosis](symbiosis.md). This earlier proposal describes the original two-player direction. See the [local](local-party.md) and [private](private-party.md) playtests for current behavior.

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

## Delivery and checks

| Milestone | Move on when |
| --- | --- |
| Two players offline | Script two independent input streams in one process. Confirm identical solo outcomes on fixed seeds, normal enemy speed, one reward per player and one key spent per vault. |
| One online floor | A portrait phone and desktop can join by invite, change views, clear a trial, revive, beat one guardian and advance together. Test at 100 ms round-trip latency with jitter. Record missed parries and visible corrections. |
| Recovery | Background the phone during a stagger, reconnect and verify the same boss health and remaining recovery time. Test timeout, simultaneous knockouts, duplicate inputs and mismatched builds. Check both solo saves afterward. |
| Five-floor playtest | Complete all five guardians, both mandatory crossings and a checkpoint resume. Compare clear times, stagger frequency and deaths with solo runs before tuning enemy health or numbers. |

The first decision after the online floor is whether gathering both players at every exit feels cooperative or slows the run. If it drags, test remote confirmation for previously visited doors while keeping first-time climbs and shrine crossings physical. Leave public matchmaking, competitive modes and larger parties for later.
