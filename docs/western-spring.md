# ML-05 · Western Spring

Choose **New Run**. When Vesper is the floor guardian, clear the entrance and go west. For a reproducible trip with Vesper on floor one, run either command from the project root.

```sh
./play.sh --seed=1002 --regions
./play.sh --seed=1002 --regions --top
```

The west fork splits at Moonwell. The Frostpine ridge to the north has two Nova charges. The Amber Fen wetland to the south has two Flurry charges. Clear the marked chamber to claim each cache. Both paths lead to a spring that restores health on first clear. Return along the other route to collect both rewards.

After defeating Vesper, go back to the fork before leaving the floor. Change to Duskwing. In platform view, jump again in midair to reach the raised arch. Overhead, find the purple door. The passage saves two rooms each way. A vault key cannot open it. Each chamber stays open once discovered.

![Four generated floor maps showing the western fork, spell caches and return passage](../preview/western-spring.svg)

The diagram reveals the full graph for review. In the game the map shows discovered rooms, spell caches, the spring and adjacent exits. The existing lock marks distinguish an unavailable form from one you can select.

## Scope and compatibility

[Western Spring](../godot/game/western_spring.gd) attaches after the main path, trials and seals are chosen. The three lanes are authored regional geography. Their lengths, prize positions, encounters and paired room graphs use the seed. A separate encounter stream keeps the original roster intact. The entrance is the only link to the main dungeon. The detour cannot skip a guardian, trial or required shift. It does grant experience and parts alongside the caches, so its effect on difficulty needs playtesting.

The pilot uses `regions-1`. New runs now include [districts on all floors](districts.md). Continue rebuilds the saved recipe, including `routes-1` from the preceding draft. The map uses the same room and foe ID codec as the rest of the floor. Loot claims follow defeated packs, including on shrine shifts and Easy respawns. A Normal floor reset also resets the rewards. The seeded `--routes` preview still omits this region. Older builds cannot read the regional recipe.

This is one region on one guardian’s floor. Further settlements, hidden areas and tuning expedition length require more work. Scripted completion times do not establish human pacing.

## Reproduce the checks

Use Godot 4.8 after importing the project. The scripts use the existing room, input and combat code.

```sh
godot --headless --path godot --import
godot --fixed-fps 60 --headless --path godot --script res://tests/test_regional_geometry.gd -- 16
godot --fixed-fps 60 --headless --path godot --script res://tests/test_western_spring.gd -- --seed=1002 --regions
godot --fixed-fps 60 --headless --path godot --script res://tests/test_composed.gd -- --seed=4826 --regions
godot --headless --path godot --script res://tests/spring_sheet.gd
```

- Across 16 seeds, Vesper appeared on floors one, two and three. Six regions had nine rooms and ten had twelve. All 174 rooms had paired graphs. The test replayed 16,804 directed edges in the movement simulation, checked door clearance and verified main-path encounters and locks.
- The two scene runs took the outer loop in opposite directions, claimed both prizes, defeated Vesper, used the shortcut, returned to the arena and reached floor two. The platform run collected the air-jump cache. The overhead run first tried the locked door.
- Two full campaigns on seed 4826 skipped the region and reached victory and carry-over. The checkpoint suite also exercises regional shrine saves, cache claims, death, reload with Duskwing and loading an earlier composed slot.
