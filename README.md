# Mosslight

[**Play in your browser**](https://venetanji.github.io/mosslight/) · [Field guide](docs/guide.md) · [Development plan](docs/development-plan.md) · [Builds and tests](https://github.com/venetanji/mosslight/actions/workflows/pages.yml)

You wake up as a slime with a whip and six hearts. Defeat a monster to absorb a wing, horn or spore. Fuse them into a blade, then face the guardian that can teach you to fly.

![Mosslight in platform and overhead views, with the same cave seed](preview/views.png)

## The playable prototype

Explore five floors of nine rooms each. A run begins in Dewfall and deals the other 19 biomes without replacement. Three regions lie on the main path of each floor. Look down the side branches for a fourth. The first three guardians appear in a shuffled order and give you forms. Rimeheart and Kilnhorn guard the final two floors.

[![The twenty regions and their resident monsters](preview/biomes.png)](preview/biomes.png)

The seed shapes [seven platform chambers](preview/platform-growth.jpg) on each floor. Jump between banks, look for a second approach to the upper ledges and drop through the summit to return. In [overhead view](preview/overhead-growth.jpg), winding paths widen into clearings and sometimes loop back around rock islands. The same seed brings back the same bends, crossings and shrine landings. Each room combines plants and broken stone around its landmarks. Regular encounters grow from three enemies on the first floor to five on the last. A small amber arrow points toward the nearest offscreen foe. Contact costs one heart and knocks you back.

Watch a beetle lower its horn, a crab raise its claws or a mushroom unfurl its gills before a strike. Fullscreen at 1080p shows the entire 640 × 360 view with each pixel scaled to a 3 × 3 block.

Vesper, cave bats and your Duskwing form share a 96-pose wingbeat. The game samples flight at up to 144 poses per second and draws movement between physics ticks.

Shift at violet shrines. Try the crystal beside your starting point, cross to the right crystal overhead, then shift back to the foot of the shaft. Enemies keep their combat state. A shrine dims while an attack is in flight. Runs last for the current session. Refreshing the page starts over.

Wall-jump between vine-covered walls, sprint across gaps and watch for briars hanging from the ceiling. A Wing awaits on the far bank. After beating Vesper, switch to Duskwing and double-jump to the high cache. Overhead, time your hops across pits, poison, lava and spike beds.

Look for **gold stars** on unexplored exits and **blue checks** on doors you have used. Pause to see the larger map and symbol key. Moving gold dots guide you back toward an open branch.

Two routes on each floor require a particular view. Climb to a summit door in platform view. At a different summit, shift into the isolated overhead passage and weave through hazards. An amber crystal points to the shift. Reaching the far room opens a shortcut for the return trip.

Clear the third room along the main route to meet the merchant. Trade spare parts for healing, vault keys, a Nova blast or four fast Flurry strikes. Look for the gold key on the map when you want to return.

Tap **RT**, **R2** or **Shift** to dodge. Hold it to keep dash speed through turns and jumps. Only the initial burst gives you protection.

**Use a keyboard or gamepad.** Click the game for focus and audio. Press **M** to mute or unmute. Press **P** for help. On a controller, press **△** or **Y** to use a door or shrine. Press **F2** to cycle Auto, PlayStation and Xbox symbols.

| Action | Keyboard | PlayStation | Xbox |
| --- | --- | --- | --- |
| Move | WASD or arrows | Left stick or D-pad | Left stick or D-pad |
| Jump | Space | ✕ | A |
| Dash | Shift | R2 | RT |
| Parry | L | ○ | B |
| Shift at a shrine | Enter | △ | Y |
| Strike | Hold J | Hold □ | Hold X |
| Duskwing dive | Shift + J or K | R2 + □ | RT + X |
| Change weapon / form | Q / E | L1 / R1 | LB / RB |
| Fuse parts | X | L2 | LT |
| Use a door or trade | Enter | △ | Y |
| Cast spell / cycle in menus | F | Create or touchpad | View |

The first room teaches movement and combat one action at a time. Pause in the starting area to skip or replay the basics. After that, watch for a single button above nearby doors and guardians.

Starting at level 3, a gold lightning bolt marks faster enemies. Watch for two coral bolts from level 9. [Compare weapons in the forge](docs/guide.md#compare-weapons) to find the right reach, attack speed and damage type for the next fight.

Melee hits briefly freeze the action and push fighters apart. A purple spark means the guardian blocked your hit. Listen for a monster’s call as it prepares to attack. Each attack has its own sound. The Wingblade alternates sweeping and rising cuts. Defeated enemies shed pieces of their shells, wings or caps as you absorb them. If you dissolve, you can retry immediately.

The five floors share three exploration themes and three guardian themes. Listen for the switch when you enter a guardian’s chamber, even if the order has changed since your last run.

[See the controls, recipes and boss counters](docs/guide.md) · [Compare the controller layouts](preview/controller-prompts.png)

## Run locally

Use Godot 4.8 stable. Open `godot/project.godot` in the editor or launch from the repository root on Linux. Source art, animation atlases and sound are included.

```sh
./play.sh
./play.sh --seed=4826 --top
```

## Test and publish

The GitHub Actions workflow tests pull requests and pushes to `main`. Only a passing main build can deploy its tested web artifact through the workflow. The browser version uses the single-threaded WebGL 2 template.

| Command | What it checks or builds |
| --- | --- |
| `tools/check.sh` | Both routes, 320 paired layouts, markets, spells, intro prompts, jump heights, 12 obstacle crossings, bosses, combat, fusion and controller events. Requires Godot, Xvfb, xauth and Mesa. |
| `tools/render.sh --seed=5` | Plays both views in a virtual display and writes screenshots under `work/render/`. |
| `tools/build.sh` | Imports assets and exports into `build/`. Downloads the checksum-pinned web template with curl and Python 3. The fallback needs unzip and 1.4 GB of free space. |
| `python3 -m http.server 8614 --bind 127.0.0.1 --directory build` | Serves the local export for a browser test. |
| `python tools/test_web.py` | Uses Playwright to verify the first visit, pause, tutorial dismissal, view switching, fusion and reload. Accepts an optional deployed URL. |

For the browser check, install `pip install -r requirements-web.txt` in a virtual environment and run `playwright install chromium`, or set `CHROMIUM` to an installed Chrome binary. For optional asset regeneration, use `requirements.txt` and the [generator instructions](docs/guide.md#source-and-limits).

## Project map

- [Game](godot/game/) contains the seeded world, rules, combat, input, art and shaders.
- [Tests](godot/tests/) run the game directly. [Tools](tools/) also include the sprite, cave and sound generators.
- [Web shell](web/index.html) provides loading, focus, fullscreen and the guide.
- [Third-party notices](THIRD_PARTY_NOTICES.md) cover the engine and example code.

The [roadmap](docs/development-plan.md) covers regional movement skills, environmental hazards and persistent unlocks.
