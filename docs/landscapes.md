# Field guide to regional scenery

Start with `./play.sh --seed=5100`. Use the opening shrine to compare both views. The seed shuffles which four biomes you find on each floor. Try **G** to hold the new prop animation on its middle frame and reduce light and particle effects. Movement, combat warnings and the steady player light stay visible.

## Twenty regions at Art C scale

Each pair shows a side view on the left and an overhead view on the right. The test pans the camera to a supported prop in the same generated room, then takes a 136 × 116 crop of the game frame without scaling. For a silhouette check, try the [grayscale sheet](landscapes-grey.png) before reading the key.

![Twenty side and overhead pairs in five rows](landscapes.png)

| Row | First pair | Second pair | Third pair | Fourth pair |
| --- | --- | --- | --- | --- |
| 1 | Dewfall · lily | Cinderwood · ember boughs | Opal Reef · pearl coral | Frostpine · snow tiers |
| 2 | Amber Fen · cattails | Velvet Spires · hanging bells | Saffron Sea · fringed pennant | Roseglass · prisms |
| 3 | Saltwind · lateen sail | Sunroot · sun disc | Cloudforge · chimneys | Sporeheart · paired caps |
| 4 | Moonwell · crescent | Blackbriar · thorn berries | Honeystep · wax cells | Verdigris · waterwheel |
| 5 | Starfall · orrery | Bone Dunes · ribs | Jade Delta · bamboo | Ash Crown · basalt vents |

[Dewfall](dewfall.md) keeps its three route motifs. Other regions have a signature silhouette and matching stone. The outlines feed the same mask that reveals actors behind foliage.

## Native scenery sizes

For a repeatable tour, run `./play.sh --seed=4826` with the original opening. On this seed, compare the lilies in Dewfall on floor one with the cattails in Amber Fen on floor two. Try walking behind them in overhead view. The roots stay still as the tips move, and the gaps between leaves show the actor's normal colours.

The [plant sheet](../godot/game/fen_lilies.png) uses four sizes of each plant and view drawn in BFL Studio. The game uses 11 prepared widths from 16 to 104 pixels. Each placement takes the largest width that fits and draws one sprite pixel per game pixel. The four pairs of rows show side and overhead cattails followed by side and overhead lilies. Each pair contains two variants. Within each row, groups of three frames show left, rest and right sway. All cells align to the bottom of their 104-pixel row.

The [regional sheet](../godot/game/regional.png) holds the other 20 motifs. BFL Studio drew separate silhouettes for small, medium, large and overhead props. The packed sheet uses the same size groups and three frame slots as the plant sheet, with an extra 72-pixel group for overhead view. The [small prop sheet](../godot/game/fragments.png) includes simpler miniature drawings and widths from 8 to 64 pixels. Hanging objects align at the top of each cell. The [large prop sheet](../godot/game/relics.png) holds six widths from 60 to 112 pixels. All four sheets use the same source and destination dimensions for rendering and cover.

The last four rows of the regional sheet hold side elevations for the Ash Crown crags, Dewfall spillway, Cloudforge chimneys and Bone Dunes ribs. The original rounded footprints remain visible from overhead.

## Six entrances in Ash Crown

Run `./play.sh --seed=1284 --groves --shuffle-start` for a practice session that leaves your checkpoint alone. Substitute any seed below to compare the routes in one biome. Add `--top` to start overhead.

![Six Ash Crown entrances at the moment the slime arrives](entrances.png)

| Row | Left | Right |
| --- | --- | --- |
| 1 | 1284 · Drop down from a high ledge. | 1569 · Jump onto the central mesa. |
| 2 | 1139 · Reverse direction on the shelves above the basin. | 1174 · Cross the bridge or take the lower route. |
| 3 | 1019 · Drop off either side of the island. | 1036 · Climb the solid steps. |

## Optional routes

The base draft needs only the Dewfall renderer. With districts, the same biome lookup selects a different set of silhouettes along each shore. A site's role helps choose the variant. The art adds no doors, rewards, collision or persistent state.

| District | Upper bank | Lower bank | Central path |
| --- | --- | --- | --- |
| Western Spring | Frostpine | Amber Fen | Moonwell |
| Stonecutters | Bone Dunes | Sunroot | Verdigris |
| Spore gardens | Blackbriar | Amber Fen | Sporeheart |
| Icebound port | Frostpine | Saltwind | Cloudforge |
| Kiln road | Ash Crown | Saffron Sea | Cinderwood |

With puzzle groves, the renderer reserves the arch landing before the encounter ends. Only the regional rock and rim treatment carries into the puzzle. Check that the green arch lights, numbered bulbs and breakable vein remain distinct from the surrounding scenery.

## Reproduce the captures

Run Godot 4.8 from the project root with a graphical display. The gallery uses seed 4826 and seed 5100 across all five floors. It writes native and grayscale frames, the paired sheets and separate full and reduced crowd captures to `work/environment/`. The console identifies each selected site. The benchmark runs without screen readback or file saves.

```sh
godot --headless --path godot --import
godot --path godot --audio-driver Dummy --disable-vsync --script res://tests/verify_landscapes.gd -- --gallery
godot --path godot --audio-driver Dummy --disable-vsync --script res://tests/verify_landscapes.gd -- --benchmark
```

On a combined district or grove build, append `--districts` or `--groves` to the gallery command. This selects the optional-site checks on seed 1002, including the fork and both spell caches on each floor.

## Measuring effects

The top row shows full FX, the bottom row reduced FX. From left to right, compare Frostpine in side view, Sporeheart overhead and Ash Crown in side view. These are staged stress tests. The extra lamps and repeated enemies are temporary fixtures.

![Same three crowds with full and reduced effects](regional-fx.png)

Each test reuses the same frozen scene with five foes, five impacts and four added lamps. The light budget stays at four local sources, with up to 48 weather particles. Visual time advances in steps of 1/60 s. The order is full, reduced, reduced, full. Each block discards 12 warmup frames and measures 60 wall-clock intervals ending at the renderer's frame-post-draw signal. This measures frame delivery on the test display. It excludes first-use texture creation, simulation cost and level loading. The renderer shares the imported scenery atlases between all biomes. Both views share the 19 additional terrain textures.

Compare the six pairs of median and p95 times in the console with the software display results recorded in the draft PR. Repeat on a named GPU and phone before setting a frame budget. Check first visits separately for texture upload stalls. Try reading doors, short shelves and enemy warnings while moving at full speed in both views.
