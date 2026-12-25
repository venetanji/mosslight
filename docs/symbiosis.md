# Symbiosis — two to four players, one expedition

**Proposal for review** · Based on [main at a3ed807](https://github.com/venetanji/mosslight/tree/a3ed807ea17a41677ba33814ee43fc90b31fac39). The two-player playtests remain available. The baseline below describes current behavior. All Symbiosis rules are proposals.

**One player earns the crossing. Everyone can take it.** At the west fork, P2 double-jumps as Duskwing and pulls a root. A ladder drops to the bank. P2 can switch back to Slime, fall or disconnect. P1, P3 and P4 can still climb. Once the party gathers and confirms, the host moves everyone in one step. Nobody borrows wings, waits on a pressure plate or loads the next room alone.

- Start as Slimes. Each player can bond with one monster per expedition. Reserve that exact body for its owner. Two different bodies can share a family.
- Keep one room, one perspective and one simulation. Try four independent screens over private WSS on a LAN first. Test the same build over a private Internet connection next. A shared couch camera is practical when the group fits. Preserve split views for long climbs.
- Prove the crossing above with two scripted players first. Protect seat ownership before saving bonds. Ship the first playtest as one floor, with checkpoint recovery and no public service.

[Body choice](#choosing-a-body) · [Gate and travel rules](#opening-a-route-and-moving-the-party) · [Rescue](#rescue-absence-and-defeat) · [Cameras and networking](#transport-cameras-and-controls) · [First PR](#delivery-order) · [Tests](#verification-matrix)

## What main actually does

| Area | Behavior and constraint |
| --- | --- |
| Simulation | [Party._init / step](../godot/game/party.gd) builds two Runs with [room_partner](../godot/game/run.gd) sharing one World. [World.tick](../godot/game/world.gd) asserts one or two actors, updates foes and hazards once, and stores target indices. Party pairs rewards, rescue, ready and pause via two-element arrays and partner arithmetic. [Market.keys](../godot/game/market.gd) already forwards to a shared stall. |
| Doors | `Party.destination` excludes downed actors. `gather` needs equal destinations and picks an unblocked leader for one `use_door`, then places the other actor there. One eligible player already suffices **if both reach the door**. [Run.sealed / required_form / blocked](../godot/game/run.gd) combine first visits, perspective, family and a vault key exception. `prime_crossing` lives on the actor. [Cavern.compose_routes](../godot/game/cavern.gd) can put the Wing entrance on a high roost. Checking one inventory cannot get the others up there. |
| Forms | [New solo runs](../godot/game/mosslight.gd) call `roll_forms`. `Run.FORMS` has **seven entries including Slime**. Three variant bits choose one body from each of three pairs. Solo can earn three families in one run. Party construction skips the roll, so the pair gets Duskwing, Ironhorn and Morel. `Party.share` and `Run.grant_credit` give both the first three guardians’ unlocks and change their form. [Wire.ACTOR / SKILLS](../godot/net/wire.gd) carry family and skill state but omit `variants`. |
| Campaign | [Floor IDs](../godot/game/floor_ids.gd) distinguish the shuffled solo start (`groves-2`) from the default party start (`groves-1`). Party also accepts `expedition-1`. `Cavern.plan_progression` puts earlier guardian families on the main path. [District.attach](../godot/game/district.gd) can lock several shortcut rooms. [Groves.update / transfer](../godot/game/groves.gd) already model shared puzzle steps and one geometry change with individual arrivals. |
| Recovery | `Party.step / after_damage` use 120 ticks within 38 px, restore two hearts with 1.4 s protection and auto-revive on clear. All down ends the party first. [Local R](../godot/game/local_party.gd) starts the seed again. [Host.advance / rewind](../godot/net/host.gd) retries the last shared boundary healed. Neither offers [solo difficulty and journal handling](../godot/game/checkpoints.gd). |
| Clients | [Local play](local-party.md) uses two 640×360 viewports, two keyboard maps and reversed pad enumeration. [PartyView](../godot/game/party_view.gd) tracks one partner and mutes the score. [Join](../godot/net/join.gd) takes an endpoint and invite, then handles reconnect and browser interruption. [Linux --party](../linux/launch.sh) launches a loopback host and two clients. |
| Authority | [Server](../godot/net/server.gd) drives one party at 60 Hz. Host sends state every three ticks and on transitions, checks layout acknowledgments, queues up to 12 frames per seat and consumes at most one per tick. [Client.apply_state / predict](../godot/net/client.gd) corrects and replays local movement and interpolates one partner. [Boundary](../godot/net/boundary.gd) saves shared progress. Live reconnect rotates a private token. Cold restart has empty token slots, so the first join gets seat zero regardless of previous ownership. See [private playtest](private-party.md). |

## Choosing a body

Exclusivity per player alone permits four Duskwings. Exclusivity per family leaves the fourth player without a choice. Use **one bond per seat and one owner per body**. Slime is always available. Toggling to Slime keeps the reservation. Store `body_id` separately and derive the family for damage, movement and locks. Keep the solo variant roll unchanged.

1. **Unbound → preview.** After the first entrance fight, a guaranteed safe crystal offers all six bodies before the first branch. Show what teammates are considering, the traversal move and the combat trait. Allow a local rehearsal like the [spring lesson](../godot/game/form_skills.gd). An echo cannot operate a seal. Players may decline and choose at a later cleared crystal. No kill race, random drop or required draft order.
2. **Preview → requested → bonded.** Confirm the expedition commitment explicitly. The host checks the active seat, crystal, body catalog, unbound status and offer revision. Resolve requests received on the same tick against one offer snapshot, breaking ties for each body by stable seat index. Commit winners together, increment revision once and return the result for each request ID. Losers keep their turn with the remaining choices. A resend returns the same answer. Stale offers refresh. Never auto-assign.
3. **Bonded ↔ equipped.** Cycle only Slime and the bond. Persist the grant before acknowledging it. Keep the bond through retries, including a rewind to a boundary before selection, and reserve it while absent. End it on victory, abandonment or terminal defeat. In Symbiosis, replace automatic boss absorption with a shared floor milestone. Retain XP, parts and guardian benefits separately from form selection.

Guardian milestones can still gate later routes. A player who chooses a body early can demonstrate its traversal at the first device. The deep shortcut opens only after the floor’s guardian, so the return trip still matters.

Use the current [movement skills](../godot/game/form_skills.gd), [combat traits](../godot/game/run.gd) and [shot patterns](../godot/game/abilities.gd) as the starting kit. The devices and changes to terrain below are new.

| Family and current differences | Platform action and shared result | Overhead equivalent |
| --- | --- | --- |
| Wing · Duskwing recovers dash on qualifying dive hits, Moonveil snares ordinary foes | Air-jump and glide to a lever. Drop a ladder with a safe lower landing. | Extend a hop to an island and unfold stepping stones across the channel. |
| Horn · Both brace and repel nearby ordinary idle foes. Reefclaw adds a wider reflection radius | Brace against a moving press to trip a catch. The press stays raised. | Brace at a sluice to divert a current. Mark a walkable lane both ways. |
| Spore · Morel pierces up to three targets, Thornbud fires a spread with a basic weapon | Launch from a sprout to fire at a seed pod. Grow permanent shelves. | Use the longer sprout hop to reach a firing angle. Grow a causeway over the pool. |

Keep a sprout personal and temporary. The causeway belongs to the room. Distinct abilities within a family can later earn different bonuses, with the same safe exit.

## Opening a route and moving the party

### Gate state

Give each gate mechanism a stable ID within recipe, seed and floor. Associate it with a sorted door ID or a named group of edges, both sets of collision changes, safe gathering points, a required action and any alternate solution. One west shortcut operation must cover its **entire chain**, including the return. Keep location, discovery, gate state and reward claim separate.

```text
SEALED ── valid action ──> PARTIAL (only for combinations)
   │                         │ last distinct step
   └── single action ────────┴──> OPEN ── first reward ──> OPEN + CLAIMED
```

- Validate the triggering actor’s real equipped body, live state, position, projection, cleared room, action window and device on the host. A borrowed weapon, echo or client claim alone cannot count. Record each step once. Resolve committed hits before testing whether the opener went down. An interrupted action before contact earns nothing.
- Stage the shared collision change and claim together. If a Spore shot is still flying, show “Opening” and wait for bolts to drain. The existing boundary rejects ordinary rooms with live bolts. Commit at the next safe tick, then expose the path. Rebuild the other projection from the same flags on shift. A change of form, expired skill, departure, KO or disconnect cannot close a committed gate. A deliberate checkpoint rewind restores the matching terrain and flags together.
- Check **open route + reachable gathering point** for every traveler. Remove the per-follower form test on these edges. Still enforce encounter, projection and progression locks. For a vault, prefer a valid specialist. Otherwise show the pooled key cost to everyone, reserve it for this proposal and spend exactly once on commit. Cancel frees the reservation. A repeat entry is free.
- Make the route visible with a camera cue, map symbol and prompt such as “P2 lowered the ladder · Gather below”. Use a reachable base pad linked to the exit if the doorway itself has no safe space for four. It activates only after the actual climb and switch. There is no global teleport to a scout.

### Party transition

Use a typed target containing room, projection, enclosing grove if any, kind, site or edge, destination and epoch. Separate player consent from network layout acknowledgment. Resolve Use against the displayed target, prioritizing rescue, then a nearby mechanism or shop, then travel. A held rescue never becomes an exit press.

| State | Host rule |
| --- | --- |
| Exploring → Gathering | First eligible Use proposes one door, shrine index, grove portal or floor gate. Show destination, cost, ready count and missing seat markers. Other exits cannot collect votes for this proposal. |
| Gathering → Ready | Every connected, living participant presses Use in the same zone. Start with current distances under 27 px for a door, 19 for a grounded shrine, 24 for a grounded portal and 34 for a floor gate. Validate authored pads separately. A second press withdraws. Leaving range, opening a menu or taking damage clears that seat. Cancel on roster, target, gate revision or epoch change, or after 15 seconds. No majority pull. |
| Ready → Commit | Recheck after damage and before spending. Require at least one living player. Doors need room clear and cooldown expiry. For a shrine require the same index and `shift_ready` on all living actors, including no bolts or unsafe foe attack. Preserve the clear check on amber index 2. Carry only under the rules below. A failed check gives a reason and consumes nothing. |
| Commit → Sync | Fence old inputs. Apply one world mutation and one debit or reward ledger entry per transaction ID. Place all travelers at verified safe offsets, update bank and safe ground, clear transient movement, rescue and votes. Persist the new boundary before publishing. On write failure freeze, retain the previous durable state and retry the same transaction or restore it in full. |
| Sync → Exploring | Send a new epoch, layout digest and snapshot. Resume only after all active clients verify and acknowledge. Local seats acknowledge in process. A disconnect enters recovery. A delayed or duplicate confirmation cannot repeat a transfer. |

Separate shared setup from actor placement in `Run.enter_room` and `load_floor` so spawning, trial resets and enemy ranks happen once. For a shrine call `shift_at` once, then finish the other arrivals. Preserve foe health, phase, stun and recovery with the existing projection-specific jump handling. For a grove call `toggle_space` once and `arrive` per actor. Save the parent room, projection, portal and puzzle step. Disable shrine and ordinary door targets while inside. Returning restores the same parent space. Treat the final victory as a terminal party event, including carried seats.

## Keeping a seed playable

**The critical path must work for one remaining Slime with no keys.** Give every mandatory family lock a slower, visible Slime solution available from the outset. For example, a Horn can stop the press directly, while any Slime can take the lower route and trip two ratchets in sequence. Both set the same open flag. Never reward disconnecting by spawning a shorter bypass. Keep the required platform ascent and the ridge → amber shrine → isolated overhead gallery → far gate. Neither a bond nor the fallback overrides `Run.sealed`. Keep base-kit guardian counters such as close strikes during Cairn’s Fault and Slime guarding Bloom available to an unqualified party.

Optional shortcuts can stay closed. Mark the missing family and show the longer bank route. For a bonus grove, a Wing can release a pod above the fork, then a Spore can shoot it from the opposite bank for a shared bloom. Store the two steps independently, with no simultaneous holds. Offer a matching combination when the party has it, otherwise use an ordinary stone, seeds or ore puzzle for the featured reward. Freeze that choice at floor creation and serialize it. Every partial state needs an unconditional way back, even if a specialist never returns. Pay once using the existing OPEN → CLAIMED pattern. Never put a required key behind it.

Build a new party recipe on the [composed routes](../godot/game/route_graph.gd) and [floor ID contract](checkpoint-compatibility.md). Keep existing recipes reproducible. Validate in two passes.

1. Search from each entrance with state `(room, entry, projection, grove/parent, progress, open devices, party capabilities, keys)`. Include shrine pairs, one-way drops, return links, removed specialists and guardian milestones. Prove finale reachability without optional rewards, a safe exit from every reachable nonterminal state and a legal path to each advertised reward with its listed abilities. Withhold each specialist in turn to test both the lock and the fallback.
2. Replay real movement against both collision maps. Test takeoff, waiting, landing, return and gathering capacity with Slime after activation. Check hazard phases, the high west fork, and no early bypass through the other view. Bound generation attempts, substitute a known traversable piece on failure and record recipe, seed, floor, entry, device, party and failed step. Never patch a live layout independently on clients.

## Rescue, absence and defeat

Use the same party rules for couch, LAN and Internet. Pick difficulty in the lobby and persist it. These rules apply to new Symbiosis slots only.

- **Alive → Down.** At zero hearts cancel actions and consent, place the body on safe ground, clear targeting and show a rescue marker. Finish resolving the tick, then check all down **before** automatic healing, transport, level-up healing or a pending crossing. Keep a downed actor at zero through ordinary reward payouts.
- **Down → Rescuing → Alive.** Hold Use within 38 px for 120 consecutive simulation ticks. Lock the nearest target, breaking ties by seat. One rescuer progresses per target. Other helpers cannot stack speed. Release, hurt, separation or changed target resets progress. Restore two hearts and 1.4 seconds of protection. Prevent an unreachable body by placing it on the last shared safe landing if the personal bank is cut off.
- **Down → Carried → Down.** After clear, a living player can explicitly include all downed seats from this space in a crossing. List them beside the ready count. They owe no vote and cannot trigger the move. Arrive together at safe ground, still down and reachable for manual rescue. A cleared shrine can always take them. During combat allow a normal safe shift only with everyone up. Never use carry to flee a fight or skip a mandatory puzzle.
- **All active seats down → resolve once.** Cancel travel, stop input and write one result per attempt before retry. Freeze wipe evaluation during grace. After parking, a missing player cannot count as a living savior. If nobody is connected, suspend until recovery. Re-evaluate the remaining roster before resuming after a departure.

| Difficulty | One or more survivors | Full wipe |
| --- | --- | --- |
| Easy | Manual rescue or automatic revival after clear or safe checkpoint arrival | Restore the last safe shared boundary healed |
| Normal | Manual rescue, including after carry | First wipe against this floor’s guardian retries the pre-fight checkpoint healed. Otherwise restart the floor healed. Reset the retry allowance on floor restart |
| Hard | Manual rescue, same carry rule | Close the run and invalidate Continue before showing results |

Capture a floor-start and pre-guardian anchor as well as current progress. Roll back world flags, loot, equipment, keys and enemies together. Keep the run’s seat mapping, bonds and attempt ledger outside rewindable state. Append or update a separate party journal by run ID with seed, recipe, difficulty, deepest floor, guardians, bodies tried and outcome. Terminal saves carry a closed marker so a crash cannot revive a failed Hard run. Retain history only, with no power, keys or bond rights in the next run. Do not write solo slots, camp or journal.

### Seat ownership and disconnects

1. **Lobby → claimed → active.** The host sets 2–4 seats, recipe, seed and difficulty. Show the roster and require everyone to confirm before launch. New invites claim vacant seats only. Freeze seat IDs for the run, independent of socket, controller index and join order. Deny new players mid-run. A returning owner is a reconnect.
2. **Active → missing.** Keep the current three-second silence detection and 60-second grace. Freeze everyone on the first loss. Clear held inputs, queued frames, rescue, travel and pause votes. Increment epoch. Further losses share the deadline. Same-session proof rotates the live token and resumes the frozen snapshot after all layout acknowledgments, preserving projectiles and boss timers.
3. **Expired → suspended.** Rewind to the last durable boundary. Offer wait, save and quit, or unanimous continuation by the remaining living players with missing seats parked. If only downed players remain, resolve the wipe before allowing continued play. Parked seats keep their bonds and inventory, receive no new payouts and never block travel. Preserve stable indices and exclude parked actors from ticks, target selection and votes. A returning parked owner waits until the next cleared safe boundary, then re-enters there with saved health and equipment. Reconcile downed status under the same difficulty rules.
4. **Cold restart → reclaim.** On original claim issue a separate private per-seat recovery code. Persist a verifier scoped to run and seat in host-only storage, independent of the live token and rollback anchors. Deliver the code privately once, confirm receipt before play and allow manual entry after a browser reload. Send it only to the original verified host. Match proof before attaching inventory, rotate session credentials, and reject reused active seats or invalid proofs. Without proof, leave the seat reserved. Never put codes in snapshots, logs, journal or shared invites. Couch players explicitly reclaim named local profiles on the seat screen. A host failure requires restarting from disk. No live host migration.

## Transport, cameras and controls

The first four-player test needs one native host process and a client per person. A player can run the host beside their client. WSS supplies transport. It does not supply an address, certificate, discovery or NAT traversal.

| Option | Recommendation and cost |
| --- | --- |
| Direct LAN | First multi-device test. Reuse [party-host](../tools/party-host.sh) with a reachable LAN bind, permitted firewall port, matching certificate and trusted clients. Enter URL and short-lived invite manually. The default loopback certificate covers only the host machine. Defer LAN discovery. |
| Private WAN | Same protocol and simulation. Use a reachable private host with trusted TLS and a suitable route through NAT or an existing private network. Some hosts will be unreachable. Show actionable connection errors. No public game service is required. Measure input delay, jitter and TCP stalls before promising responsive parries. |
| Browser | Join as a client via the matching web build and trusted WSS, with browser certificate trust and local-network permissions where applicable. Test backgrounding and touch holds. No browser listener or raw UDP discovery. See [Godot web networking](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_web.html#networking) and [WebSockets](https://docs.godotengine.org/en/stable/tutorials/networking/websocket.html). |
| Shared couch camera | First couch trial in compact rooms. Frame all players and imminent threats with margins, limited zoom and vertical look-ahead. Same room and perspective are necessary but a tall shaft can still put a landing offscreen. Restrict the trial to layouts that fit until a fallback is ready. Never clamp movement to hide a camera failure. |
| Fixed split | Keep existing two-player split. For full four-player couch coverage add an explicit 2×2 fallback before releasing long routes. It preserves independent movement but costs four renders and reduces HUD and warning size. Keep it selectable for the whole run. |
| Dynamic split | Later, if playtests justify it. Split before required hazards leave frame, group nearby players and merge only after sustained overlap. Use different thresholds for split and merge, stable seat ordering and no camera swap during a jump or attack tell. Profile before adding this complexity. |

For local four-player play use one Party in process. Press Join on a pad to claim a free named seat. Support four pads or one keyboard and three pads. Preserve legacy duo keyboard maps. Sample one frame per seat through the same command path as network play. Route shop, forge, pause and rescue to the owner. Pause requires unanimous active votes, anyone can resume. On unplug or focus loss clear held and edge inputs, freeze for rebind and require release. Never renumber other pads. Defer mixed couch/network parties.

Show seat numbers plus shapes and color, hearts, body, down/ready status, target tells and offscreen arrows for up to three teammates. Keep the local action prompt and rescue ring clear of boss warnings. Use one music bus and one mix per device. Deduplicate world cues by event ID across views, preserving critical warnings. Check the smallest supported view and portrait web separately.

## Authority and compatibility contract

- **Roster.** Replace `1-seat`, fixed pairs and two-player checks across Party, World, PartyView, Host, Client and Wire. Keep a stable ordered seat table with active mask, one Run per participant, independent inputs and one world tick. Choose a living simulation lead when seat zero is parked. Split shared trial resolution from personal payouts. Credit each eligible seat once per foe, trial or bloom. Preserve collector-only food and personal purchases. Keep one key pool. Validate target indices on every restore.
- **Protocol.** Introduce a distinct build such as `ml-symbiosis-1`. Negotiate build, recipe, capacity, roster and rules before creating replicas. Keep bounded ASCII input, per-seat sequence and epoch checks, rate limits, neutral missing frames and host-only decisions. Add bounded request IDs for selection, carry and lobby commands. Derive sender from the socket. Audit the current 128-byte command ceiling, eight join attempts per address per minute and four pending connections against four clients sharing an address and reconnecting together.
- **Replication.** Snapshot public seat IDs, presence, body, family, skills, actor and market state, consent target, rescue pairs, difficulty, encounter roster, gates, claims and transition revision. Send pooled keys once. Include canonical device manifest and collision state in the layout digest. Rebind all actors to rebuilt groves. Keep simulation acknowledgment distinct from player readiness. Predict local motion only, interpolate each remote independently, clear histories at epoch changes and deduplicate one-shot effects. Check the client’s 128 KiB packet limit and bandwidth at 20 Hz before optimizing.
- **Persistence.** Version party files separately from network messages. Extend the checksummed temporary-write-and-rename boundary with the public state, host-only ownership, run status, anchors, room and foe IDs, food, RNG and gate ledger. Persist only durable facts across cold restore. Clear inputs, votes, live tokens, rescue progress and transient attacks. Validate lengths, unique owners, body-family pairs, IDs and layout before replacing a live party. Test the current 4 MiB limit with three anchors.
- **Migration.** Keep the existing duo path reading `ml-duo-2` as `expedition-1` and `ml-duo-3/4` with their saved recipes and skill defaults where missing. Continue those slots as legacy duo. They lack durable identity and may already own every family. Never infer ownership from reconnect order or silently convert them. Start Symbiosis in a fresh slot. Reject unsupported builds, corrupt files and unknown recipes without rewriting them. Leave solo [checkpoint compatibility](checkpoint-compatibility.md) intact.

### Encounter scaling

Lock the participating roster and computed stats at encounter activation. Persist them through a live reconnect and any checkpoint that restores that encounter. A KO, carry or disconnect never changes current HP, phase thresholds or stun timers. A new encounter after a roster change may rescale. Rebuild a fresh attempt from base stats exactly once.

Try boss HP multipliers of **1.0 / 1.7 / 2.4 / 3.1** for one through four participants as an experiment. Keep incoming damage and tell durations fixed. Compare against unscaled runs on the same seeds and kits. Record median and slow clear times, staggers per phase, damage during openings, uninterrupted two-second rescue opportunities and wipes. Check Fault and Bloom with no corresponding bond. Tune health or shared stagger buildup if four players skip phases or chain stuns. Retest each guardian before adopting numbers.

## Delivery order

Each row is a proposed reviewable change. Keep new rules behind a separate test entry until the one-floor milestone passes.

| PR | Scope | Exit check |
| --- | --- | --- |
| 1 · One crossing | In a two-actor fixture using seed 4833, use the existing west Wing roost, one shared switch and one reachable lower gathering pad. Add a party-only gate query to `Party.destination / gather`. Use existing actors and a scripted Wing grant. No save, network, roster or generator changes yet. | A real air jump reaches the switch. Activate it. Switch back to Slime, walk away, return, confirm twice and observe exactly one transfer. Prove a non-Wing cannot activate it. Add the regression beside [test_party.gd](../godot/tests/test_party.gd). Keep the legacy fixture green. |
| 2 · Simulation | Generalize actor construction, active mask, targeting, shared credit and pause. | Four independent traces, one enemy clock, no duplicate rewards even with seat zero inactive. |
| 3 · Safe travel | Implement typed transitions, shared placement, carry, rescues and wipe decisions in process. | All target kinds, simultaneous KO and cancelled key spend pass for 2–4. |
| 4 · Ownership | Add versioned party slots, recovery proofs, anchors, journal and legacy loading tests. | Restart with reversed claims and failed writes before storing any bonds. |
| 5 · Specialization | Add the six-body offer, atomic allocation, persistence and party-specific guardian rewards. | Four distinct choices, tie and retry tests pass. No solo unlock changes. |
| 6 · One generated floor | Add one versioned party recipe, mandatory fallback and one optional combination. Rebuild collision and digest in both views. | Reach the guardian and return from every entered branch with any remaining seat. |
| 7 · Replication | Version the codec, update layout digests, interpolate all remote seats and validate payload bounds. | Four-seat snapshots round-trip in both views. Reject stale builds and mismatched layouts. |
| 8 · Network | Update the host and lobby for joins, synchronization, freeze and reclaim. | Four independent clients complete a loopback floor with a live interruption and cold resume. |
| 9 · Private MVP | Land multi-seat HUD and diagnostics, then validate LAN and private WAN separately. | Four people finish a floor, rescue, shift, use a specialist gate and restore their own seats. Publish measured limits before expanding. |
| Later | Extend to five floors and tune bosses. Add couch device claiming, shared camera and fixed fallback in separate changes. | Full campaign and couch checks below pass before advertising support. |

The largest correctness risks are inaccessible terrain, ownership swaps and repeated shared mutations. The largest presentation risks are lagged combat cues and small split views. Expand toward playable non-boss creatures one tested kit at a time. Rare guardian forms remain experimental. Competitive **Conquest** is a separate future mode. Matchmaking, managed hosting and host migration are outside this plan.

## Verification matrix

These are future checks. Fix the Godot build, seed, recipe, input trace and fault tick. Compare authoritative state by stable ID at each boundary. Start with seed 4826 and [lesson fixtures](form-skills.md) 4833, 4826 and 4832. Enumerate seeds 1000–1399 to retain one per guardian order. Exercise both initial views.

| Coverage | Deterministic case and pass condition |
| --- | --- |
| Existing 1P and 2P | Keep [World](../godot/tests/test_world.gd), [forms](../godot/tests/test_forms.gd), [checkpoints](../godot/tests/test_checkpoints.gd), [duo](../godot/tests/test_party.gd), [codec](../godot/tests/test_party_codec.gd) and [expedition](../godot/tests/test_expedition.gd) traces unchanged. Recheck old slots, both starts, duo keyboard and split views. |
| 2P, 3P, 4P and one remaining | Permute scorer, rescuer, target and leader. Same trace advances foe clocks and hazards once per tick. One key debit, one trial decision, one payout per eligible actor. Park seat zero. Complete the next room. |
| Bond race | All seats request the same body in one tick. Reverse packet order, resend and reconnect. Same single winner, no duplicate ownership. Decline all offers and still finish. |
| Gates | Test opener down or disconnected one tick before and after activation. Before, take the base route. After durable confirmation, cross as Slimes and backtrack after a cold restore. Try stale Use, split votes, a menu, walk-away and simultaneous key requests. No unintended move or debit. |
| Rescue and wipe | For each difficulty and transport, test ticks 119/120 and 38/39 px, two helpers, hurt, carry to shrine, all down on last kill, wipe during ready and restart after Hard loss. Exactly one consequence, no phantom revive or blocked shrine. |
| Nested travel | Use [campaign movement](../godot/tests/test_party_campaign.gd) to climb, shift at amber, cross the gallery, return, enter a grove, advance each puzzle, save inside, exit, shift and revisit. No illegal shift inside, duplicate bloom, reset boss or invalid landing. |
| Generation | For each order and floor, enumerate all legal subsets of up to four bodies, including none, plus each single dropout. Search both projections. Replay critical movement for each distinct geometry and ability requirement. Fail on any unreachable main exit, unescapable optional state or early bypass. |
| Recovery | Give each seat distinct gear and a bond. Rejoin 4→1 after restart. Try wrong proofs, duplicate owners, stale epochs, corrupt IDs, interrupted writes, grace timeout and parked return. Verify identical owners, legitimate ledger and no solo file changes. |
| Transport | Extend [network tests](../godot/tests/test_net.gd), [party loopback](../tools/test-party-net.sh) and [campaign replay](../tools/test-campaign-net.sh). Inject fixed 100 ms RTT plus seeded jitter, duplicate and missing commands. Verify actual parry outcomes, corrections, payload size, idle timeouts and synchronized epochs. Separately record real LAN and WAN sessions, untrusted certificate rejection, unreachable host and web blur. Loopback alone proves neither network. |
| Couch | Replay four simultaneous inputs, unplug the second pad mid-Use, rebind in reverse order and lose focus. No stolen seat or stuck input. Traverse opposite ends of a tall room, read all tells and hear one cue per event in each supported layout. |
