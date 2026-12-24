# ML-04 · Paired room experiment

Open this isolated practice scene from the repository root with Godot 4.8. Start on the green endpoint shown below. Jump and hold sprint to follow rising links. On descents, release jump early to pass below the higher shelf. Enter at a violet crystal to change view. Clear the pack to use a door.

```sh
godot --headless --path godot --import
godot --path godot --script res://tests/route_lab.gd -- --seed=4826
godot --path godot --script res://tests/route_lab.gd -- --seed=2664 --top
```

This uses the game's scene, controls, combat, camera and renderer in direct practice mode. It starts inside the first ordinary main-path room on floor one, skipping the market and both required crossings when selecting the room. Run the command again for another attempt. The standard practice restart shortcuts return to an ordinary run. The scripts live under the export-excluded tests directory. They leave the title, Continue, both saved generators and release builds alone.

![Six seeds with paired collision cells, shelves, portals, crystals and tested routes](../preview/route-lab.svg)

The contact sheet plots the actual collision cells and shelf widths. Thin links show tested connections. The gold path runs between the predecessor and successor doors. Each two-letter jump records left or right followed by up or down. For example, seed 4826 begins with two descending jumps to the right, while 3745 begins with a rising jump to the right and then rises left twice.

## Generation

1. Grow a connected set of sites from seeded choices of frontier, direction and persistence. Join touching neighbors to close loops. Pick endpoints by two breadth-first sweeps, then place branch exits, paired shrines, loot and encounter slots on distinct sites.
2. Embed each edge as a diagonal jump, varying both column spacing and height between levels. Carve enough roof clearance above each jump. Keep the floor open so a fall has a way back. Project the same adjacency into a jittered overhead grid and carve channels along its edges. No central crossing is required.
3. Before installing a candidate, replay every connection forward and backward in both views using the base actor and the shipped 60 Hz simulation. Also travel continuously between the main doors and back, and test recovery from the floor. Try at most eight candidates and retain the original untouched floor on failure.
4. Keep foe slots, ranks, health and attack state across shifts. The lab moves foes to their paired homes because arbitrary overhead channels cannot support the old horizontal offset rule. Ground hunters stay on the recovery floor. Crystal, door and fruit positions correspond by graph node.

## Reproduce the sample

```sh
mkdir -p work
godot --fixed-fps 60 --headless --path godot --script res://tests/test_route_lab.gd -- 0 980 >work/route-lab.log 2>&1
python3 tools/route_report.py work/route-lab.log
godot --headless --path godot --script res://tests/route_sheet.gd
```

The two arguments are the starting sample index and count. The first 980 unique seeds use `1000 + (3826 + index × 7919) mod 9000`. Each comparison uses the same seed and room on merged main 16d11a9. Main measures consecutive shelf centers along its ascent, including flat steps. The experiment measures consecutive landing centers along the chosen door-to-door path. Both ignore distances and art. The earlier five-floor audit sampled different rooms. These numbers measure repetition in the recorded paths. They cannot establish perceived novelty or balance.

| Observation | Result |
| --- | --- |
| Distinct direction signatures | 583 original, 948 experimental |
| Rooms covered by the six most frequent signatures | 254 original, 16 experimental |
| Candidate retries | 942 first try, 37 one retry, 1 two retries, 0 fallbacks |
| Graphs with branches / cycles | 963 / 942 |
| Independent cycles per room | 0–14 |
| Landings / edges / jumps between doors | 13–26 / 13–38 / 7–25 |
| Routes with both ascent and descent | 731 |
| First jump | 353 right down, 257 right up, 194 left up, 176 left down |
| Side width / height in pixels | 576–2256 / 416–1216 |
| Overhead width / height in pixels | 528–2688 / 576–3104 |
| Directed edge replays on accepted graphs | 93,188 |

When all sites lie on the principal route, a branch exit can compete with a crystal. Reject any such candidate before carving. Seed 2591 exercises this case.

The default test runs twelve seeds, checks deterministic regeneration and forced fallback, shifts living foes at both crystals and checks a door return. The scene smoke test uses real game commands to reach the first crystal and shift in each direction. The campaign suite still covers seals and both full runs on the shipped generator.

## Limits

This is a one-room movement experiment. Traversal validation parks enemies. It removes the replacement room's thorn and pools, leaves a flat recovery floor and permits extra jumps outside the recorded graph. The original mandatory ascent and amber gallery are unchanged. Path costs, visibility, encounter pacing, near-miss timing, device performance and player preference still need playtesting. A production generator would need versioned saves, full-floor validation with hazards and a decision about enemy placement before rollout.
