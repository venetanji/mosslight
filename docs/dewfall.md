# Dewfall field test

Run `./play.sh --seed=4826`. In the first three rooms along the main path, look for flowering lily pads, a broken spillway and curled fern heads. Each shape also appears in small clusters when the generator leaves no safe space for a landmark. The six crops below come from the game at its native Art C pixel scale. The columns follow the route, with the side view above its overhead counterpart.

![Flowering lily, spillway and fiddlehead in side and overhead views](dewfall.png)

## What to try

* Press Enter at the starting shrine. Move away immediately. The violet light should fade at the crystal you arrived at. Check that the **other** crystal stays dim while shifting is locked.
* Compare the same rooms on seeds 5100 and 3556. Check the edges of the shortest shelves, shrine prompts, doors, thorns and where the slime appears behind a plant. Try identifying the landmarks in the grey captures before looking at the color versions.
* Cast Nova, move away and then try Flurry. Look for mint light at the original cast and pink light following each new cut. Confirm that enemy warnings and safe zones remain easy to see.
* Press **G** or use **Reduce FX** in the touch pause menu. The setting lasts for this session. Start reduced with `./play.sh --seed=4826 --reduced-fx` or `?fx=reduced` on the web. The browser also honors reduced motion at startup. Basic player light, combat cues and some existing animations remain.

## Renderer checks

With Godot 4.8 and an active display, run these from the repository root.

```sh
godot --headless --path godot --import
godot --path godot --audio-driver Dummy --disable-vsync --script res://tests/verify_environment.gd -- --gallery --benchmark
```

The optional gallery writes color and grey frames to `work/environment/`. Run the benchmark alone without `--gallery` for device measurements. It stages five opponents in a late overhead room on seed 4826 with four additional lamps and five impacts. It holds the simulation still and advances visual time, alternating full, reduced, reduced and full. Each block skips 12 warmup frames and records 60 rendered frame intervals. Record the adapter, driver, CPU, median and p95. Software display results can vary with host load and display transport.

## Integration limits

The kit reads the regional route index and existing reserved placements. No new solid surfaces or persistent flags are involved. Local lighting uses four slots in the existing screen shader, prioritizing spell, shrine and impact over lamps. Four short cell walks approximate each source's wall limits. Diagonal corners and one-way shelves do not cast exact shadows. Weather draws behind actors and warnings, capped at 48 emitters including up to six ceiling drops. Embers and impact sprays have separate caps of four sources each.

The [regional field guide](landscapes.md) extends the pilot to all 20 biomes and includes six software-rendered crowd comparisons. Player recognition and target GPU and phone checks remain open. After changes to room generation, recheck landmark support and route indices. If spells move out of Market, update the read-only cast fields in `scene_lights.gd`. Future interactive props can use the same local light budget once their persistent state is available.
