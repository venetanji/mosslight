# ML-09 · Optional puzzle groves

Select **New Run**, or start `./play.sh --seed=1002 --groves` and optionally add `--top`. Go west. Clear the fork or either spell cache, then look for a green arch with three lights. Use it to visit a grove. The left arch always returns you to the same landing. Use the room’s regular shrine to change views and revisit the grove.

| Site | What opens the vines |
| --- | --- |
| Fork | Approach the weight from the left and press Use to push it. Keep moving forward until the weight rests on the plate. |
| Northern cache | Press Use beside the numbered bulbs in order. A wrong step resets the sequence. The order depends on seed and floor. |
| Southern cache | Face the vein and hit it twice with separate swings. Follow the freed glowmoth and use the sprout. |

In platform view, jump onto the new shelf. Overhead, follow the open current. Use the bloom to heal and collect one of each part. A second visit cannot award it again.

## Persistence and collision

The original `groves-1` and shuffled `groves-2` recipes both include puzzle groves. Earlier recipes, including `regions-2`, omit the sites. Every grove has one state machine keyed by a stable room coordinate and logical role, such as `r3.1/grove/stone`, scoped by generator, world seed and floor. Progress is 0–2, open is 3 and harvested is 4. Continue validates the full set of IDs and legal ranges before applying a snapshot. The floor seed rebuilds the paired geometry and bulb order. Presentation, animation and prop array indices do not enter the save.

Use and harvest write through the existing checkpoint boundary. Continue restores the cleared parent room, so a player never resumes inside moving geometry. Easy retains progress at the last shrine. A Normal floor restart rolls back the state and its reward together. Hard retires the run as usual. Direct practice has no slot.

Each grove temporarily swaps in an isolated collision map. The gate occupies the entire vertical or overhead corridor. Opening it restores walkable cells and adds a one-way landing in profile. On exit the original cells and bounds return. There is no link to another room or to a sealed crossing. A room that falls back to legacy terrain has no graph landing, so its optional arch stays inactive.

## Reproduction

```sh
godot --headless --path godot --import
godot --fixed-fps 60 --headless --path godot --script res://tests/test_groves.gd -- --seed=1002 --groves
godot --fixed-fps 60 --headless --path godot --script res://tests/test_districts.gd -- --seed=4826 --groves
```

The scene test fights to all three entrances from both views, presses against closed barriers, solves each puzzle, uses the new landing or channel, tries a double harvest and revisits the paired projection. The isolated checkpoint phase covers partial progress, invalid IDs and values, Continue after harvesting, Easy shrine return, Normal rollback and the previous recipe.
