# ML-05 · District routes
Try the [form lessons](form-skills.md) at a cleared rest stop before returning with the guardian form.

On **New Run**, each guardian has a district west of the entrance. The original route to the guardian stays open. No district reward is required for a seal or recipe. Clear the entrance and head west to explore. Take either trail to the rest stop and come back on the other for the second spell cache. Look for a merchant on the longer bank.

![Four seeded district maps](../preview/districts.svg)

| Guardian | District | First crossing | Hidden chamber reward |
| --- | --- | --- | --- |
| Vesper | [Western Spring](western-spring.md) | Duskwing air jump to the high arch, or change form overhead | Original spring and air-jump cache |
| Cairn | Stonecutters | Parry beside the arch as Ironhorn | Haste |
| Queen Morella | Spore gardens | Fire beside the arch as Morel | Flight |
| Rimeheart | Icebound port | Fire beside the arch as Morel | Bloom |
| Kilnhorn | Kiln road | Parry beside the arch as Ironhorn | Echo |

For the first three guardians, return **before leaving the floor** with your new form. On the last two floors use a form already earned. When the arch opens, press Use. An opened room remains accessible. The hidden spur connects only to the central passage. Clearing it adds an upgrade rank or two of each part if already capped. The usual clean, rush or parry trial awards extra parts independently. A vault key never substitutes for the crossing.

## Map interface for ML-06

- Read `cave.grid`, `dimensions` and `links`. Coordinates are normalized for the whole floor. Only follow explicit edges. Adjacent cells may have a solid wall between them.
- Draw `g.visited` and frontier stubs from those rooms. Ask `g.exit_state(room,to)` for the current marker. A matching form opens the opportunity to prime a new crossing. See `g.crossing_ready` for the current arch interaction. Leaving or shifting disarms an unused crossing.
- `cave.site_info(room)` returns a fresh dictionary with `role`, `label`, `biome` and `form`. Roles are room, guardian, market, fork, heal, nova, flurry, shortcut and trial. Reveal named sites only after discovery. `cave.west` can be null on earlier recipes.
- `regions-2` adds these districts. Continue retains the original graph on older recipes including `regions-1`. Regional claims follow defeated packs. The Normal floor reset rolls back their rewards.

The generation stream chooses a width and two independent banks. It protects the inner bend for the challenge, closes local loops at adjacent turns and attaches at a single entrance. Main encounters and seals are dealt separately. Individual rooms use the paired route generator. The named districts choose biome relationships and rewards.

## Evidence

Godot 4.8, eight seeds, forty floors. The 46–49 rooms on each expedition’s main paths were preserved. The optional regions added 62–90 rooms per seed. Of 40 district graphs, 21 contained two independent cycles and 19 contained three. The geometry sweep covered 617 paired rooms and 58,932 directed movement replays. Two batches of 20 floors had 14 and 17 distinct regional layouts and 287 and 324 distinct room path signatures respectively.

On seed 4826 the controller used real scene inputs, fought each guardian, visited the vault, passed the ending and verified carry-over. The exploration run also visited 79 optional rooms, opened the merchant menu, shifted at both rest-stop crystals and returned with the new forms. The Western Spring shortcut has its own test on seed 1002.

| Starting view | Direct ticks | Exploring ticks | Simulated minutes at 60 Hz |
| --- | ---: | ---: | --- |
| Platform | 101,944 | 209,309 | 28.3 → 58.1 |
| Overhead | 103,164 | 219,693 | 28.7 → 61.0 |

Timing includes scripted waits, combat and travel. These numbers compare controllers on one seed. Human expedition length and balance remain unmeasured.

```sh
./play.sh --seed=4826 --districts
./play.sh --seed=4826 --districts --top
godot --fixed-fps 60 --headless --path godot --script res://tests/test_districts.gd -- --seed=4826 --districts
godot --fixed-fps 60 --headless --path godot --script res://tests/test_districts.gd -- --seed=4826 --districts --direct
godot --fixed-fps 60 --headless --path godot --script res://tests/test_regional_geometry.gd -- 4 --districts 0
godot --fixed-fps 60 --headless --path godot --script res://tests/test_regional_geometry.gd -- 4 --districts 4
godot --headless --path godot --script res://tests/spring_sheet.gd -- --districts
```
