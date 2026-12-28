# ML-09 · Optional puzzle groves

Select **New Run**, or start `./play.sh --seed=1002 --groves` and optionally add `--top`. Go west. Clear the fork or either spell cache, then look for a mossy arch with three lights. Use it to visit a grove. The left arch always returns you to the same landing. Use the room’s regular shrine to change views and revisit the grove.

For a quick practice run, start `./play.sh --grove=stone`, `./play.sh --grove=seeds` or `./play.sh --grove=ore`. Add `--top` for overhead view. The web equivalents are `?demo=stone`, `?demo=seeds` and `?demo=ore`, with `&top=1` for overhead. These start inside the puzzle on seed 1002 and leave Continue alone.

| Site | What opens the vines |
| --- | --- |
| Fork · Weight Garden | Stand against the chain. Press Use as the needle crosses the green notch. Each catch moves the weight closer to the plate and makes the next window narrower. You keep successful catches on a miss. |
| Northern cache · Root Choir | Light all four pods together. Use flips the nearest pod and its neighbors. The gold brackets preview the affected lights. Try flipping an end pod to change a pair. Every move is reversible until the gate opens. |
| Southern cache · Glowmoth Vein | Hit the vein once. Stand beneath gold, hold Jump, then dash toward mint in midair. Overhead, line up with the marks beneath the hoops. If you land early, try again from gold. In co-op a second airborne player can finish the dash. |

Once the vines open, jump onto the new shelf in platform view. Overhead, follow the current until it stops at the flower. Use the bloom to heal and collect one of each part. A second visit cannot award it again.

## Persistence and collision

The `groves-1`, `groves-2` and `lanterns-1` recipes all include puzzle groves. Earlier recipes, including `regions-2`, omit the sites. Every grove has one state machine keyed by a stable room coordinate and logical role, such as `r3.1/grove/stone`, scoped by generator, world seed and floor. Open is 3 and harvested is 4. The weight and vein keep their progress in 0–2. Root Choir uses 0 for its opening board and reads old steps 1 and 2 as boards with two and one moves remaining. Values 5–19 store the four lights as a bit mask plus five. Only the pod grove accepts these values. Continue validates the IDs and ranges before applying a snapshot. The floor seed sets the notch order, opening lights, flight direction and overhead lane. Presentation, animation and prop array indices do not enter the save.

Successful pushes, pod changes, the broken vein, opening the gate and harvesting all save progress. The airborne moth travels in live party snapshots so the game can keep accepting movement inputs between hoops. Continue restores the cleared parent room, so a player never resumes inside moving geometry. Easy retains progress at the last shrine. A Normal floor restart rolls back the state and its reward together. Hard retires the run as usual. Direct practice has no slot.

Each grove temporarily swaps in an isolated collision map. The gate occupies the entire vertical or overhead corridor. Opening it restores walkable cells and adds a one-way landing in profile. On exit the original cells and bounds return. There is no link to another room or to a sealed crossing. A room that falls back to legacy terrain has no graph landing, so its optional arch stays inactive.

## Reproduction

```sh
godot --headless --path godot --import
godot --fixed-fps 60 --headless --path godot --script res://tests/test_groves.gd -- --seed=1002 --groves
godot --fixed-fps 60 --headless --path godot --script res://tests/test_groves.gd -- --seed=1002 --groves --shuffle-start
godot --fixed-fps 60 --headless --path godot --script res://tests/test_districts.gd -- --seed=4826 --groves
```

The scene test fights to all three entrances in both views, checks early pushes, all pod layouts and a missed flight, solves each puzzle, tries a double harvest and revisits the paired projection. The isolated checkpoint phase covers partial progress, invalid IDs and values, Continue after harvesting, Easy shrine return, Normal rollback and the previous recipe.
