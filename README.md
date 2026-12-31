# Mosslight

[**Play in your browser**](https://venetanji.github.io/mosslight/) · [**Download for Linux**](https://github.com/venetanji/mosslight/releases/latest/download/Mosslight-linux-x86_64.zip) · [SteamOS setup](docs/linux.md) · [Field guide](docs/guide.md) · [Development plan](docs/development-plan.md) · [Two-player setup](docs/linux.md#two-players) · [Builds and tests](https://github.com/venetanji/mosslight/actions/workflows/pages.yml)

You wake up as a slime with a whip and six hearts. Defeat a monster to absorb a wing, horn or spore. Fuse them into a blade, then face the guardian that can teach you to fly.

![Mosslight in platform and overhead views, with the same cave seed](preview/views.png)

**The Long Night** · Meet five keepers, recover the voices in the well and face the Nightheart. [Start a lantern quest](docs/guide.md#voices-in-the-well) or [host a LAN expedition for 2–4 players](docs/linux.md#lan-co-op) in the Linux and SteamOS co-op beta.

## Kinship in solo play

Choose **New Run** or **Continue**. The first three guardians each give you a new form. Press **RB / R1 / E** to switch. Match the family at the next stone record and look for a mint heart before you put away your weapon. The practice commands below let you try these abilities immediately.

Run `./play.sh --kin --seed=4826` for solo practice or add `--duo` for split screen. These sessions start with one body per family and leave campaign saves alone. Add `--top` to begin overhead. The first creature wears a violet crown and attacks even its own kin. Switch to its counter with **E** or a shoulder button. At the first stone record, match the residents to hear their story without fighting. The guards at the first forge will fight any shape.

Try `./play.sh --kin --seed=4856` for Reefclaw and Thornbud. Train each body separately. Six XP earns level 2 and another nine unlocks the level 3 special. Each level adds 5% of base movement speed. At level 3, **LT / F** pulls Reefclaw to a nearby anchor and **B / L** throws a Thornbud bomb. Reefclaw cannot cast spells. Thornbud trades its parry for bombs at level 3.

- Each body keeps its wounds and has its own maximum hearts and walking speed. Zero hearts in the active body ends your life, even if another body is healthy. In co-op a teammate can revive you. Fruit heals the current body. A full heal restores them all.
- A mint heart means friendly, amber eyes mean hostile, and a red exclamation mark means you have drawn extra attention or broken the pack’s trust. In family settlements one matching player can lead teammates in Slime form. Only the player who hits a resident loses the pack’s trust. They remember even if you change back. Outside settlements each player needs their own disguise.
- A violet crown marks someone bound to Nightshade. Some packs have all fallen. In others, you can fight the bound without turning their free kin against you. Watch where your blows land. Defeat the realm’s ruler to free the surviving bound. Try the north bank beyond the western fork on seed 4826.
- Ordinary creatures sometimes leave no parts. Elite and quest rewards are unchanged. Look for the gold anvil at a market or votive kiln. Stand beside it in a safe room and press **X** on the keyboard, **View** on Xbox or **Create** on PlayStation to forge. **Q** or the left shoulder still cycles weapons anywhere.
- Pause to compare health, movement speed, power, reach and attack rate. Longer bars mean more. The green and coral arrows show which families take more or less damage from your melee attacks. The Forge shows which enemies your weapon draws. Horn counters Wing, Wing counters Spore and Spore counters Horn. Those enemies notice you from farther away unless you blend in.
- Everyone alive must be safe to leave together. Passing peacefully keeps creatures alive and gives no kill XP or parts. Guardians and crowned enemies still fight.

For the LAN beta, pass `--kin` alongside `--symbiosis` to both the server and every source client. Keep the normal crystal bonding rules and use a fresh test expedition. Kinship uses separate server checkpoints. Run `tools/test-symbiosis.sh --kin-pack` to check a four-player disguise break on loopback or `tools/test-symbiosis.sh --kin` to include reconnects, cold restore and the guardian.

## The playable prototype

Choose **New Run** and a difficulty, **Continue** from a local checkpoint, or open the **Camp Journal** to see your past seeds and guardian victories. Use Up and Down to navigate, then Enter, ✕ or A to confirm.

In a new solo run, watch the title light fall into the spawning pool. Press **Enter**, **△** or **Y** to enter the portal when it lights up. Back returns to the title without replacing a save.

Explore 80 rooms across five floors, plus western districts and 20 new optional rooms in solo runs. The first has 12 rooms and each new floor adds two. New Run avoids seeds already in your journal until you’ve played all 9,000. New solo runs shuffle all 20 biomes and choose one of six first-room layouts. The portal avoids repeating the previous opening biome and layout while unused seeds allow it. Three regions lie on the main path of each floor. Look down the side branches for a fourth. The first three guardians appear in a shuffled order. New runs draw one of three forms per family for 27 possible lineups. Vesper grants Duskwing, Moonveil or Storm Gull. Cairn grants Ironhorn, Reefclaw or Briar Boar. Queen Morella grants Morel, Thornbud or Spore Toad. Crowned side doors lead to two roaming minibosses per floor. The forms you have earned gather at the title camp. Rimeheart and Kilnhorn guard the final two floors.

[![The twenty regions and their resident monsters](preview/biomes.png)](preview/biomes.png)

Look for long viaducts, steep ravines, broken cascades and twisting thickets. [Compare four rooms in both views](preview/chambers.png). Jump between banks, look for a second approach to the upper ledges and drop through the summit to return. In [overhead view](preview/overhead-growth.jpg), winding paths widen into clearings and sometimes loop back around rock islands. The same seed brings back the same bends, crossings and shrine landings. Each room combines plants and broken stone around its landmarks. Regular encounters grow from three enemies on the first floor to five on the last. A small amber arrow points toward the nearest offscreen foe. Contact costs one heart and knocks you back.

Rime hares leap over banks. When a mole dives, watch for glowing eyes and flying dirt underfoot. Hold **Up + Strike** to catch a swooping owl or a fanged Pearlfin. [Watch seven encounters](preview/hunting.webp) · [Learn how enemies move](docs/guide.md#hunting-on-uneven-ground).

Watch the fox pull back before a lunge or the cobra tighten its coils before it strikes. Each regional creature and all five guardians have separate animations for rest, travel, windup, attack, recoil and defeat. [Compare the old and new designs for seven monsters and three guardians](preview/bestiary.png).

[![Cinder fox, dune asp, Rimeheart and Kilnhorn in combat](preview/creatures.webp)](docs/guide.md#creature-animation)

**Art C** puts characters, scenery, lighting and effects on the same pixel grid. It also gives monsters and guardians chunkier outlines and fewer colors. Try [the axolotl](https://venetanji.github.io/mosslight/?demo=room), [Cairn](https://venetanji.github.io/mosslight/?demo=boss), [an overhead jump](https://venetanji.github.io/mosslight/?demo=jump) or [the market](https://venetanji.github.io/mosslight/?demo=market). These practice links leave your campaign checkpoint and journal alone.

The resolution selector changes the size of the browser's drawing buffer. Art C keeps the same pixel grid from **360p** through **4K**. Your position, camera and attack timing stay the same.

Cave bats and your Duskwing form share a 96-pose wingbeat. The 20 regional monsters and all five guardians have 120 travel poses each. The renderer samples movement at up to 144 poses per second between 60 Hz physics ticks.

Shift at violet shrines. Try the crystal beside your starting point, cross to the right crystal overhead, then shift back to the foot of the shaft. Enemies keep their combat state. A shrine dims while an attack is in flight. Choose Continue to load your latest local checkpoint. [See how difficulty affects death and recovery](docs/guide.md#runs-and-checkpoints).

Wall-jump between vine-covered walls, sprint across gaps and watch for briars hanging from the ceiling. On [solo climbs](docs/guide.md#wall-climbs-and-crossings), cracked amber platforms break after one second. Aim for the wall without spikes and time your first jump as the moving ball crosses toward it. A Wing awaits on the far bank. After beating Vesper, switch to your Wing form and double-jump to the high cache. Overhead, time your hops across pits, poison, lava and spike beds.

Look for **gold stars** on unexplored exits and **blue checks** on doors you have used. Pause to see the larger map and symbol key. Moving gold dots guide you back toward an open branch.

Two routes on each floor require a particular view. Climb to a summit door in platform view. At a different summit, shift into the isolated overhead passage and weave through hazards. An amber crystal points to the shift. Reaching the far room opens a shortcut for the return trip.

Each biome has three familiar enemies. One species lives only there, and two others share the habitat. Three rooms per floor offer a bonus for clearing quickly, blocking a hit or taking no damage. Earn a Wing, Horn and Spore together if you succeed.

Each floor adds another crowned miniboss, from one on the first floor to five on the last. Guardians regain their shields at each mark on the health bar and mix stronger attacks into their next phase. Breaking Kilnhorn’s last shield reveals Nightheart. Survive three final trials to bring daylight back to the spawning pool. Practice against the [Crowned Cinder Fox](https://venetanji.github.io/mosslight/?demo=crown) or [Kilnhorn](https://venetanji.github.io/mosslight/?demo=final) with a late-game loadout.

Run `./play.sh --finale` to practice Nightheart or `./play.sh --ending` to watch the closing scene. Add `--top` for overhead combat. These shortcuts leave campaign progress alone.

Clear the third room along the main route to meet the merchant. Trade spare parts for healing, vault keys, a Nova blast or four fast Flurry strikes. Look for the gold key on the map when you want to return. Press **E** or either shoulder button in the Market to see four upgrades. Use the same button in the Forge to make Gale twins, a Sun maul or a Thorn fan from two matching parts.

Tap **RT**, **R2** or **Shift** to dodge. Hold it to keep dash speed through turns and jumps. Only the initial burst gives you protection.

**Two-thumb playtest** · Steer with the left stick. In side view, push to the upper rim to jump or the sides to dash. Flick diagonally past the upper rim to dash jump. At a vine wall, roll across the top to kick when you choose. Overhead, dash in any direction. [Touch controls](docs/guide.md#touch-controls)

Build the phone preview with `tools/build.sh`. Run `python3 play_web.py --wifi <interface-address/prefix> <port>` and open the printed address on the same Wi-Fi network. Append `?mobile=1` to force touch controls. Use `?mobile=1&demo=walls` for wall practice or `?mobile=1&demo=spikes` to add moving hazards. The server shares only the exported game. Stop it with Ctrl+C.

For an ARM64 Android phone, run `tools/build_android.sh` with Godot 4.8, JDK 17 and the Android SDK. Set `JAVA_HOME` and `ANDROID_HOME` if needed. Install Platform 36, Build Tools 36.1.0, Platform Tools and the latest Command-line Tools. The script uses the release template and signs `work/android/Mosslight.apk` with a local playtest key. Use `adb install -r work/android/Mosslight.apk` to keep the playtest save on updates. Keep the key in `$XDG_DATA_HOME/mosslight/android-playtest` (normally under `~/.local/share`) private. Browser saves stay separate.

The [iOS playtest workflow](.github/workflows/ios.yml) exports the native game on Linux, then builds the device app using Xcode 27. The Intel simulator job uses Xcode 26 for the x86_64 Godot template. On Linux with Godot 4.8 installed, `tools/build_ios.sh` creates `work/Mosslight-Xcode.zip`. Open the extracted project in Xcode 27 to select a signing team and a unique bundle ID for your device. The unsigned device build needs signing before installation.

**With a keyboard or gamepad**, click the game for focus and audio. Press **M** to mute or unmute. Press **P** for help. On a controller, press **△** or **Y** to use a door or shrine. Press **F2** to cycle Auto, PlayStation and Xbox symbols.

| Action | Keyboard | PlayStation | Xbox |
| --- | --- | --- | --- |
| Move | WASD or arrows | Left stick or D-pad | Left stick or D-pad |
| Jump | Space | ✕ | A |
| Dash | Shift | R2 | RT |
| Parry | L | ○ | B |
| Shift at a shrine | Enter | △ | Y |
| Strike | Hold J | Hold □ | Hold X |
| Upward cut in side view | W or ↑ + J | ↑ + □ | ↑ + X |
| Toggle minimap during play | H | L3 | Click left stick |
| Wing dive | Shift + J or K | R2 + □ | RT + X |
| Change weapon / form | Q / E | L1 / R1 | LB / RB |
| Open Forge | X | Create / touchpad | View |
| Use a door or trade | Enter | △ | Y |
| Cast spell | F | L2 | LT |
| Switch spells in combat or menus | V | R3 | Click right stick |
| Switch Forge or Market page | E | L1 or R1 | LB or RB |

The first room teaches movement and combat one action at a time. Pause in the starting area to skip or replay the basics. After that, watch for a single button above nearby doors and guardians.

A gold lightning bolt marks faster enemies. Watch for two coral bolts as you train your shapes and descend deeper. [Compare weapons in the forge](docs/guide.md#compare-weapons) to find the right reach, attack speed and damage type for the next fight.

Melee hits briefly freeze the action and push fighters apart. A purple spark means the guardian blocked your hit. Listen for a monster’s call as it prepares to attack. Each attack has its own sound. The Wingblade alternates sweeping and rising cuts. Defeated enemies shed pieces of their shells, wings or caps as you absorb them. If you dissolve, press Enter, ✕ or A to retry on Easy or Normal. Hard ends the run.

The five floors share three exploration themes and three guardian themes. Listen for the switch when you enter a guardian’s chamber, even if the order has changed since your last run.

[See the controls, recipes and boss counters](docs/guide.md) · [Compare the controller layouts](preview/controller-prompts.png)

Practice the [puzzle groves](docs/groves.md) with `./play.sh --grove=stone`, `./play.sh --grove=seeds` or `./play.sh --grove=ore`. Add `--top` for the overhead route. Change the seed to vary the timing, pod layout and glowmoth flight.

## Play on Linux or SteamOS

Extract the [Linux x86-64 release](https://github.com/venetanji/mosslight/releases) and add `Mosslight/launch.sh` to Steam. Choose a version with the stick and press **A** to play it or download it first. The launcher remembers your choice and keeps installed versions available offline. Press **B** at the title menu to choose again. The current picker also backs up the checkpoint, journal, camp notes and settings before switching builds. [Setup, controls and Steam artwork](docs/linux.md)

## Run from source

Use Godot 4.8 stable. Open `godot/project.godot` in the editor or launch from the repository root on Linux. Source art, animation atlases and sound are included.

```sh
./play.sh
./play.sh --seed=4826 --top
```

## Test and publish

Use the [release acceptance matrix](docs/release-acceptance.md) for seed statistics, export checks, unsigned desktop test builds and physical playtests.

The GitHub Actions workflow tests pull requests, pushes to `main` and release tags. Passing main builds deploy the single-threaded WebGL 2 version. [Version tags publish native Linux builds](docs/linux.md#shipping-a-version).

| Command | What it checks or builds |
| --- | --- |
| `python tools/check_motion.py` | Checks all 12,000 poses in each art style for empty cells, clipping, transparency and repeated travel frames. Requires Pillow. |
| `tools/check.sh` | 144 Hz playback, mirrored sprites, 534 terrain crossings, 280 climbs, 1,744 directional hops, both routes, 320 paired layouts, markets, spells, intro prompts, movement, combat, controller events and checkpoint recovery on all three difficulties. Requires Godot, Xvfb, xauth and Mesa. |
| `tools/render.sh --seed=5` | Plays both views in a virtual display and writes screenshots under `work/render/`. |
| `tools/build.sh` | Imports assets and exports into `build/`. Both build scripts fetch checksum-pinned templates with curl and Python 3. The fallback needs 1.4 GB of free space. |
| `tools/build_linux.sh` | Exports the native game, version picker, notices and artwork into a portable ZIP under `work/linux/`. |
| `tools/test_linux.sh` | Checks the archive, controller selection, corrupt and interrupted downloads, offline play, rollback and the round trip through the native game. |
| `python3 -m http.server 8614 --bind 127.0.0.1 --directory build` | Serves the local export for a browser test. |
| `python tools/test_web.py` | Checks the game file, title, journal, difficulty selection, 360p through 4K, fullscreen, audio, pause, tutorial, view switching, fusion and Continue after reload in a compact window. Accepts an optional deployed URL. |
| `python tools/test_touch.py` | Checks touch menus, held inputs, orientation changes, audio and checkpoint recovery in mobile Chromium emulation. Accepts an optional deployed URL. |

For the browser checks, install `pip install -r requirements-web.txt` in a virtual environment and run `playwright install chromium`, or set `CHROMIUM` to an installed Chrome binary. For optional asset regeneration, use `requirements.txt` and the [generator instructions](docs/guide.md#source-and-limits).

## Project map

- [Game](godot/game/) contains the seeded world, rules, combat, input, art and shaders.
- [Tests](godot/tests/) run the game directly. [Tools](tools/) also include the sprite, cave and sound generators.
- [Web shell](web/index.html) provides loading, focus, fullscreen and the guide.
- [Third-party notices](THIRD_PARTY_NOTICES.md) cover the engine and example code.

The [roadmap](docs/development-plan.md) covers regional movement skills, environmental hazards and persistent unlocks.
