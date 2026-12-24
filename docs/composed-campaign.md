# ML-04 · Composed campaigns

Choose **New Run** to play the composed campaign with [Western Spring](western-spring.md). For a reproducible practice run from the project root, use Godot 4.8 and either command.

```sh
./play.sh --seed=4826 --routes
./play.sh --seed=4826 --routes --top
```

The `--routes` flag opts seeded practice into the campaign recipe. Omitting it keeps the original seed previews. Normal title launches now add the optional region on Vesper’s floor. Existing checkpoints keep the generator they started with, including classic floors that migrate to the original expanded recipe at the next gate. The journal and Continue now recognize `routes-1`. Older builds cannot load this new recipe.

## What changes

In each ordinary room, the [route graph](../godot/game/route_graph.gd) connects the entrance to a mixture of branches, loops and pockets. The floor map, door IDs and form requirements are unchanged. Re-entering a composed room places you at the corresponding door. The two crystals occupy matching graph nodes. Foes retain their live state and move to their paired homes on a shift. The recovery floor has varying banks, with clear takeoffs onto low shelves. Look for an air-jump cache above a local crest. A short jump can take a descending edge past a higher shelf.

The generator retains the previous layout as a bounded fallback, reuses its enemy roster and redistributes its hazard types across the new channels. It prefers crossings away from waiting foes. Ground hunters keep separate floor homes. Entrance tutorials, the market, mandatory ascent, amber gallery and guardian arenas keep their existing layouts. The original form seals, loot rules, trials and boss phases remain active.

## Validation

With Godot 4.8 on Linux, seeds at indices 0 through 15 in the [lab sequence](route-lab.md) produced 908 eligible rooms over 80 floors. Each case used matching original and new seed, depth and room IDs. The new paths yielded 889 direction strings, with the six most common covering 14 rooms. The original ascent paths yielded 649, with 216 in the six most common. This measures direction sequences, including principal paths in optional rooms with only one exit. It does not measure player familiarity.

- 667 paths climbed and descended. 870 accepted the first candidate, 32 needed one retry and 6 needed two. None needed fallback.
- 85,244 directed edge replays used the actual base-form simulation with hazards enabled. The test parks enemies, verifies low-shelf returns and uses Duskwing to collect each air-jump cache.
- A four-way room on seed 4097, floor four, previously placed a door on a shrine. Both generators reject this placement. The regression test now uses Enter at all four exits in both views.
- Separate game-scene campaigns on seed 4826 fought live encounters from both starting views, including the vault trip, required shifts, merchant, guardian phases, ending and carry-over.
- The checkpoint suite starts a new run through the title controller and exercises both shrine directions, enemy state, restored loot and a floor reset. Legacy geometry and journal tests still run.

```sh
godot --headless --path godot --import
godot --fixed-fps 60 --headless --path godot --script res://tests/test_campaign_geometry.gd -- 0 16
godot --fixed-fps 60 --headless --path godot --script res://tests/test_composed.gd -- --seed=4826 --routes
```

The campaign checks geometry in tests. It avoids running thousands of simulated jumps on a player's device at load time. Unlike the lab, it also keeps hazards and the Duskwing cache. The test driver uses tile navigation to pursue enemies overhead. Human pacing, timing and readability on a small screen need a playtest.
