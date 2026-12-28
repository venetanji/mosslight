# Symbiosis LAN co-op Beta

Use the same version on all devices. [Host or join from the Linux and SteamOS launcher](linux.md#lan-co-op). Normal launch, solo saves, couch duo and existing private duo slots stay separate. Symbiosis uses five generated floors, a shared perspective and an independent camera per client. The commands below are for local testing and dedicated hosts.

## Four windows on Linux

Extract the Linux x86-64 zip and run from its Mosslight directory with OpenSSL installed.

```sh
./launch.sh --symbiosis --seed=4833 --difficulty=easy
```

This starts a private host on 127.0.0.1 port 8443 and four clients with a temporary local certificate. Arrange the windows, save each window's private recovery code and press Enter in each to launch. The window title shows the seat number. Use this to test the lobby and change focus between seats. Four people should use separate machines. Closing all four windows ends the launcher. Add `--check` immediately after `--symbiosis` for the unattended headless startup check.

## Private LAN with Godot 4.8

On the host, use a private interface, a certificate matching the address and a trusted route. Keep the key and host data private. Never forward the port to a public service. The helper prints a fresh five-minute invite and a slot ID. Share only the invite, the exact WSS address and the public certificate with the players.

```sh
export MOSS_BIND=192.168.1.20 MOSS_PORT=8443
export MOSS_KEY=/absolute/path/host.key MOSS_CERT=/absolute/path/host.crt
tools/party-host.sh --symbiosis --lan --seats=4 --difficulty=normal --seed=4826
```

Replace the example address and paths. Omit `--seed` to roll a new cave each session. On a fast private LAN, `--lan` sends a snapshot on every simulation tick (60 Hz). Omit it for 20 Hz and lower bandwidth. Both clients interpolate monster movement between updates. Use 2–4 seats, easy, normal or hard, and optionally `--top`. On each client, launch the matching Linux build or the project source.

```sh
MOSS_CA=/absolute/path/host.crt ./launch.sh --join --symbiosis
# From the repository root with Godot
godot --headless --path godot --import
MOSS_CA=/absolute/path/host.crt godot --path godot res://net/join.tscn -- --symbiosis
```

Enter the verified address such as `wss://192.168.1.20:8443` and the invite. Copy your own recovery code before confirming. Keep it private. After a live interruption, click Reconnect. A missing player freezes the match for up to 60 seconds. After grace the host restores the last shared checkpoint. Wait for the others or have every remaining player press Enter to park missing seats. A returning parked owner waits for a cleared crossing or mechanism checkpoint.

To restart after a host failure, rerun the host command with `--resume-party=YOUR_SLOT_ID`. For the local launcher use `./launch.sh --symbiosis --resume-party=YOUR_SLOT_ID` and the original seat count. Enter each private recovery code in the invite field at the original trusted host. A fresh invite cannot reclaim a launched seat. The slot includes run history and private verifiers, with no solo progress. An interrupted write stops the host. Resume the last complete file. A lost code has no ownership override.

## First expedition

- Clear the entrance and stand at a crystal. Press RB to browse, LB or RB to cycle, A to bond and B to cancel. After bonding, RB cycles through Slime and your collected shapes. On keyboard, preview with 1–9, cancel with 0, commit with B and switch with E. Keys 7, 8 and 9 preview Storm Gull, Briar Boar and Spore Toad. Each player gets one starter bond. Different bodies in one family can coexist. Simultaneous claims of one body go to the lowest seat. Try another choice if yours was taken.
- At the first floor’s main exit, brace as a Horn with L or hold Enter for 90 ticks as Slime. Release and press Enter again to vote. Gather at the same exit, crystal, grove or final gate and press Enter individually. Press again to withdraw. Votes expire after 15 seconds. The amber gallery still requires the climb and shared shift.
- Look for two gold-crowned side doors on the first floor. [Rival minibosses](guide.md#crowned-enemies) can hit anyone standing inside the warning, even if another player is targeted. Parrying Brambletusk stops the charge for the entire group.
- A fallen teammate stays under a pulsing cross with their player number. Follow the edge arrow when they are offscreen. Tap Y or Enter while down to call for help. Stand beside them and hold Y or Enter for two seconds to revive. Both screens show progress. Midair deaths and dangerous terrain use nearby stable footing. At a cleared exit, press D-pad Up or C to include downed seats. Living players can confirm with Enter or C. Normal keeps carried players down until revival or the next floor. Easy revives after clear. A wipe heals at the last checkpoint on Easy. Normal retries the first guardian wipe once and otherwise restarts the floor. Hard closes the slot. P votes for pause.
- At the optional west fork use the matching family or follow a longer bank. Seed 4833 has the Wing roost. Jump twice onto it and press Enter. Drop through shelves with Down and Jump, then gather at the lower door. Overhead, extend a hop at the arch before using it. Seed 4826 uses Horn brace and 4832 uses Spore fire. Let all shots finish. Open steps and drained approaches survive a form change or disconnect.
- For an alternate solution to the fork grove, air-jump near shrine 1 as Wing, then fire at shrine 2 as Spore. The same bloom can be reached with the ordinary stone puzzle. Only its first collection pays. Each floor has its own quest and record.
- After a guardian falls, one player presses Y or Enter at the gold crystal to bind and transform. Bring that exact shape to the right gate and have everyone gather there. Use RB or E to change back if needed. The violet crystal still shifts perspective. If the bearer disconnects and the party continues without them, another player can reclaim the shape at the gold crystal.
- Defeat Kilnhorn on floor five to reveal Nightheart. During the final Kiln windup land two hits between you. Watch the two marks on the shield, then attack while it reads Open.
- Nightheart charges through the entire marked lane. Every player in its path can get hit. Watch for a second charge in the last phase.
- During Eclipse every player needs cover. Share a beam or split between them. One player in the light breaks the shield for everyone. Players outside can still take damage. After Nightheart falls, gather at the final gate to watch dawn together. Each device can skip the scene independently. Use matching `ml-symbiosis-10` clients and host. Each living player earns XP for their active body. Switching bonds keeps the previous body's progress.

## Reproduce the checks

After a Godot import, run `tools/check.sh` for the regular suite and deterministic fixtures. The rescue check renders both sides of a knockdown from serialized snapshots and checks wing animation, fallen bodies, offscreen markers and revival. To inspect frames, set `RESCUE_OUT` to an existing output directory before running `godot --path godot --script res://tests/verify_rescue.gd`. Run `tools/test-symbiosis.sh` for clocked four-process WSS clients, live interruption, reverse cold recovery and the isolated guardian. Add `--floor` for a recorded four-Slime run through the first gate replayed by four WSS clients. That replay gates each tick on receiving all four recorded inputs. The clocked fixtures use the production missing-frame rule. For up to three missing ticks (50 ms), the host holds the last movement direction and jump and dash buttons. A received release takes effect immediately. An active rescue can continue across the same short gap while the helper stays beside the same teammate. No new interaction, attack or press is triggered. Run `tools/build_linux.sh` for the portable zip.

These are loopback checks. They do not measure physical LAN or WAN latency. The WSS fixtures use local test certificates. This build still needs live controller, focus, cue, readability and encounter-balance checks. Each device plays its own soundtrack. It uses shared non-solid landings on narrow shelves, a timed Slime ratchet, a common stepped roost and drained banks instead of bespoke moving presses or animated causeways. The map uses the composed terrain generator and bounded route fallback. The fixtures sample all six guardian orders, not every seed and dropout combination.
