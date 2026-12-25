# Mosslight development plan

[Play the prototype](https://venetanji.github.io/mosslight/) · [Current mechanics](guide.md) · [Symbiosis co-op plan](symbiosis.md) · [Automated checks](../.github/workflows/pages.yml)

## Design goal

A good run leaves a question in the player's mind. *What was beyond that wall of spikes?* An early room shows the far ledge and a visible reward. A guardian later teaches a movement skill. On the return trip, the player recognizes where to use it. The next seed puts the same lesson in a different landscape.

Combine the dungeon puzzles of a Zelda-style adventure, the interconnected traversal of a metroidvania and the changing routes and builds of a roguelite. Keep the slime's transformations at the center of exploration, combat and discovery.

**Today** the game has two views, five floors, twenty biomes, five guardians, three unlockable forms, seven weapons, four two-rank upgrades, six original enemies and twenty regional monsters. Each floor has 10–18 procedurally carved chambers between the entrance and guardian arena. Each deals four styles of terrain, three optional challenges and a rotating upgrade discount. Crowned enemies guard vaults and late routes. The seed determines the banks, climbing routes, overhead loops, scenery and room connections. Violet shrines link matching landmarks without restarting encounters.

Metal takes a rebound strike. Crystals and briars on floors and ceilings deal contact damage. Overhead approaches pair pits, poison or lava with beds of spikes, crystals or briars. An amber shrine links a ridge to an isolated overhead passage on each floor. A second required ascent puts the exit at the top of a platform route. Both crossings unlock on return. A travelling merchant exchanges parts for healing, keys and spells. Mandatory lethal terrain is still planned.

The title menu offers [three difficulties, Continue and a Run Journal](guide.md#runs-and-checkpoints). Easy returns the player to a shrine or floor entrance and allows unlimited guardian retries. Normal resets the floor after a death, with one retry at a guardian. Hard ends the run on death. The checkpoint and journal are saved separately on the device.

The twenty regional monsters and five guardians each use six video-guided actions. Ground hunters jump across steps, burrowers give a warning at their exit and flyers dip to attack. The slime can cut upward on the ground or in the air. Release checks cover crossings in both directions, hit counts, every texture cell and the movement clock at 144 Hz.

**Long-term goal** — make each expedition feel different while keeping seeds reproducible. Expand the 20 regions with local settlements, shops and sidequests, starting with a return trip through Dewfall. Give each region its own movement challenge and vary the weapons, upgrades and enemy combinations that reward exploration. Measure late elite fights against a target of 10–15 normal whip hits. Check that every mandatory encounter and crossing works with the abilities available on that seed.

**Next playtest** — check whether players can read the 720 ms burrow warning in a crowd, catch a flyer with an upward strike and dodge a landing. Compare shopping rates, spell usage and survival on the last two floors. Check whether players recognize a room on return, follow the map from a dead end, connect the amber seal with the high shrine and find the shortcut back. Compare where players fall on routes with three, four and five obstacles and how often they recover from a missed jump.

**Target** a 25–40 minute expedition from the dark nursery to daylight. Give the outdoor regions their own movement puzzles, then open the summit. Make each region a small looping dungeon with a landmark, two branches, a dedicated arena, a shortcut home and an optional challenge. Everything below is planned work.

## First playable milestone — one complete return trip

1. Keep the cave start. Build a three-screen bramble hall with a locked upper route, a low safe path and a view of a spring across a spike bed. Record the barrier on the map only when seen.
2. On a Vesper-first teaching seed, lead the player along the low path. Ask them to jump over Pulse in the arena. Victory grants Duskwing. Put a safe air-jump practice shelf beside the exit.
3. Open a one-way shortcut back to the hall. Air-jump between moving lantern pods, ride an updraft over the spikes and land at the spring. In overhead view, chain a long dash between shelter islands against the same wind.
4. Let the player spend the spring on healing or a fusion ingredient, then reach the first outdoor clearing. Later seeds can substitute the matching guardian and barrier pair.

**Done when** a fresh slime can reach the boss, cannot reach the spring early in either view, can reach it after the lesson, and can get back to the entrance without taking damage. A retry or a view change must preserve the correct state. Record the route as an automated regression test before building a second region.

## Regions and boss rewards

The [field guide](../preview/biomes.png) shows the current regions. The following table proposes future guardian pairings and abilities. Each guardian must be beatable with the base kit when drawn first. A room in the guardian's region previews the obstacle. Only the reward route and later regions may require the new form.

| Region | Guardian lesson | Form and permanent skill for that run | Barrier and overhead equivalent |
| --- | --- | --- | --- |
| Dewfall nursery | Vesper teaches jumping or dashing on Pulse | Duskwing adds air jump, dive and updraft lift | Spike ravine with high landing / exposed wind lane between islands |
| Sunroot canopy | Cairn teaches facing a charge and striking during Fault | Ironhorn braces and breaks cracked bark | Moving thorn press and heavy roots / push blocks into a windbreak |
| Glassfen wetlands | Morella teaches a timed brace against Bloom | Morel sprouts temporary pads on marked acid vents | Rising acid with sinking pads / chained safe tiles through a toxic channel |
| Saltwind cliffs | The Tidewright teaches sheltering behind rocks on the tide cue | New Tidefin form swims against currents and dives | Flooded shaft with valves / submerged sluice maze |
| Cinder orchard | The Ash Weaver teaches alternating shelter and attack during heat waves | New Cinder form stores heat and lights dormant braziers | Steam lifts and timed vents / crossing a cooling basalt path |
| Observatory summit | A final guardian remixes two learned cues with a recovery gap | Complete the expedition and unlock an optional challenge rule | Choose two tests only from forms earned on this seed |

Each biome needs its own silhouette, lighting palette, foreground occlusion rules, ambient loop and map symbol. Keep the existing pixel scale. Use wind-blown leaves, drifting pollen, wave foam and rising sparks to communicate motion and danger. Test the warning pattern in grayscale.

## Room and hazard rules

- Start with a mix of short connectors, combat rooms and 800–1200 × 480–720 pixel traversal rooms at the current 640 × 360 camera scale. Give tall rooms look-ahead, intermediate landings, a camera preview of the next obstacle and a return path. Avoid blind jumps and bottomless pits.
- Author reusable room pieces with entrances, safe footing, hazard bounds, a movement requirement and a matching overhead route. Combine elevators, crumbling ledges, pendulums, conveyors, timed shutters and wall switches. Introduce one new timing rule at a time.
- **Deadly spikes** have a bright serrated silhouette and an audible warning before retractable rows extend. Contact kills the current attempt. Restore at the last safe shrine under the default rules. Show a harmless demonstration before the first lethal crossing.
- **Acid** bubbles before rising, breaks ordinary platforms and deals repeated damage after a short escape window. A marked vent accepts a Morel seed and grows a safe pad for a visible interval. Prevent damage boosting through a required seal by placing a growth switch on the far bank.
- Snapshot safe ground only after a stable landing outside the swept area of moving hazards. A shrine restores hazard phase and player position together. Never spawn a foe or loot on a required landing. Never put an unavoidable attack at the end of a successful traversal.
- Mark discovered barriers with shape and color. Revisiting with the right form highlights the interaction. Once a shortcut is open it stays usable from both ends. Keep undiscovered rooms hidden.

## Enemy roster and build variety

Give variants different silhouettes and anticipation frames. Palette and size changes are secondary. Speed up later fights by combining readable decisions and recovery windows.

| Family | First encounter | Later variant and counter | Material / fusion idea |
| --- | --- | --- | --- |
| Cave bat | Straight dive | Echo bat feints once, then dives along a second line. Wait for the wing fold. | Wing / returning blade |
| Shell beetle | Telegraphs a rush | Bastion reflects frontal shots. Bait a wall impact and flank it. | Horn / counter lance |
| Spore cap | Slow fan of shots | Lantern cap marks a delayed bloom under the player's previous position. Keep moving. | Spore / seed wand |
| Canopy mantis | Leaps between branches | Scythe mantis cuts one hanging vine after a warning. Use the spare perch. | Hook / vine lash |
| Fen skater | Slides between pools | Brine skater leaves a short acid wake. Jump it or plant a pad. | Membrane / splash guard |
| Cliff ray | Fires a narrow gust | Storm ray reverses marked currents after inhaling. Shelter behind stone. | Fin / gust bow |
| Ash moth | Drops a single coal | Kiln moth lights two connected vents in sequence. Attack during cooldown. | Ember / delayed burst |

Maintain a data table for attack family, resistance, weakness, movement limits, telegraph timing, part drop and spawn cost. Apply the same resistance rules to friendly fire and absorbed forms. Every encounter needs a viable starter-whip solution. Limit simultaneous attacks with a shared room budget and prohibit pairs that cover every safe tile. A random drop can improve a crossing but never be its only key.

## Keep every seed winnable

Extend [the current generator](../godot/game/cavern.gd) in stages. Keep separate seeded streams for region order, room pieces, combat and cosmetics so an art edit cannot change a route.

1. Pick three guardian/region pairs without replacement. Start with only Slime. Reserve one unsealed route from the entrance to the first arena.
2. Place each later required barrier using a form already awarded on every path to it. Place the current reward's practice room and optional locked branch after choosing the arena. Add loops after laying out this guaranteed route.
3. Give each connection an explicit ability requirement and each room a set of reachable exits per entrance. Use the same requirements and persistent switch IDs for both perspectives. A camera change cannot teleport the player across a seal.
4. Search states of room, entry side, owned forms and persistent switches. Simulate defeating reachable guardians and opening shortcuts. Require a path to the finale, every intended reward and a safe exit from every reachable nonterminal state. Repeat with each required reward withheld to prove it matters.
5. Validate the actual platform collisions and overhead corridors. Use the game's jump, dash, acceleration, cooldown and platform motion rules. Check multiple arrival phases. Reject any mandatory crossing with no safe waiting point or no reliable timing window. The graph alone cannot prove a jump.
6. Retry a failed room a bounded number of times, then substitute a known-good piece. Record seed, generator version, room, entering direction, forms, phase and failed condition. Turn the smallest failures into permanent fixtures.

## Roguelite progression

**During the run** keep forms, fusion recipes, XP, map discovery, opened shortcuts and shrine state through boss retries. Offer a choice between mutually exclusive weapon modifiers at optional shrines. A new expedition rerolls the route and resets traversal abilities. Preserve the current victory carry-over as a separate, clearly marked mode.

**Between runs** extend the journal with a bestiary, seen recipes, cosmetics and unlocked challenge modifiers. Use a small surface camp to choose a starting sidegrade and replay a known seed. No permanent key or stat purchase should be needed to finish the next seed.

Keep the versioned save format shared across browser and desktop. Add a checkpoint on return to camp. Extend the [checkpoint tests](../godot/tests/test_checkpoints.gd) to cover migrations, interrupted writes and unavailable browser storage. Warn when progress is session-only.

## Delivery order

| Milestone | Work | Exit criterion |
| --- | --- | --- |
| 0 · Release baseline | Current cave, source, guide, native tests, web export and Pages | A clean checkout can play both views and a deployed browser run can pause, switch views and fuse. |
| 1 · Bramble hall | Larger room pieces, safe anchors, moving platforms, spikes, Duskwing return trip | The first milestone above passes in both views and on keyboard and controller. |
| 2 · Canopy and wetlands | Outdoor art, roots, acid pads, two new enemy families and variants, map markers | All six orders of the first three guardians work. Each gate has a pre-unlock failure and a post-unlock success test. |
| 3 · Expedition | Cliffs, orchard, two new forms, biome selection, shortcuts, summit and fusion sidegrades | All 60 ordered three-guardian draws from five guardians pass the route solver. Playtest a full run of each region. |
| 4 · Camp and persistence | Bestiary, challenge rules, seed replay and checkpoint migration | A suspended browser run resumes with the same map, gear, boss state and hazards. A new run cannot inherit a required key. |
| 5 · Balance and release | Tune difficulty, accessibility, controller behavior, performance, recovery and tutorial prompts | Complete fresh runs on both physical controller families and keyboard. Record target devices, frame times, deaths by room and completion times. |

## Automated test strategy

**Running today** — [movement and spike tests](../godot/tests/test_movement.gd), [route suite](../godot/tests/test_mosslight.gd), [merchant and spells](../godot/tests/test_market.gd), [input suite](../godot/tests/verify_mosslight.gd), [browser checks](../tools/test_web.py) and [Pages workflow](../.github/workflows/pages.yml). The route tests cover 64 seeds across five floors in both views, all six orderings in geometry checks and a full scripted expedition per view. The browser test inspects the rendered canvas after real key presses. Simulated input does not verify physical controller pairing.

**Add as each feature lands**

| Frequency | Coverage | Failure evidence |
| --- | --- | --- |
| Every pull request | Damage and resistance matrix, chip damage, hazard contact and immunity, timer boundaries, moving platform carry, safe respawn and form loss | Expected vs actual health, pose, frame and active effect |
| Every pull request | Fixed seeds covering every order, loops, unreachable rewards, missing forms, early exits, view changes, forced death and backtracking | Seed, reduced room graph and failed state |
| Every pull request | Replay authored obstacles from both sides in both views, before and after unlocking the matching ability. Try dash, knockback, damage boosting and switching views at the seal. | Input trace and final frame |
| Nightly | At least 10,000 generated expeditions, all orderings and both projections. Fail on an impossible goal, trapped state or unbounded generation. Sample physics replays from each region. | Reproducible seed list, rejected piece counts, timing distribution |
| Before deployment | Browser smoke test plus title, loader failure, fullscreen, focus recovery, controller reconnect and saved-run resume as features land | Browser logs and screenshots |
| Release candidates | Manual DualSense and Xbox checks over USB and Bluetooth, keyboard-only runs, low-contrast and reduced-motion checks | Device and browser matrix with dated results |

Compare 720p and 1080p on the same seed and room, then try 4K on suitable hardware. Check the first frame after loading a different species. Keep release benchmarks separate from software-rendered CI. Target 60 fps on named test hardware. Budget at most 16.7 ms per frame at the 95th percentile in the busiest room. Measure first load, room transitions and worst-case effects before increasing enemy density.
