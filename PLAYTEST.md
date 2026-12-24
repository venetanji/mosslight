# Mosslight • Combined solo and co-op playtest

Keep playtest saves isolated from any normal installation. A separate extraction folder alone does not isolate native saves. Use a disposable data directory as described below. Version 2 saves are incompatible with earlier builds.

## Play on Linux

1. Open `work/linux` and run `sha256sum -c SHA256SUMS`. Extract `Mosslight-linux-x86_64.zip` into a fresh folder.
2. From the extracted folder, run `export XDG_DATA_HOME="$PWD/.playtest-data"` in the terminal, then `./Mosslight/launch.sh`. Select the bundled v0.0.0 and press Enter or A. The picker stays offline.
3. With that variable set, progress goes under `.playtest-data/godot/app_userdata/Mosslight/`. Normal launches without the override use the standard `~/.local/share/godot/app_userdata/Mosslight/` path. Earlier isolated builds stored their data under `~/.local/share/Mosslight-Combined-Test`; these files are not moved automatically.

## Play in a desktop browser

From the extracted folder, run `python3 play_web.py --combined`. Open the printed local URL in a browser with WebGL 2. Keep the terminal open while playing. Press Ctrl+C there to stop the server. Use the same browser profile and URL to resume. This build uses its own loopback port, separate from Pages and the usual local test port. Use a fresh browser profile if you already use port 48262 for other projects. Do not copy the files over a deployed site.

## New campaign routes

Choose **New Run** on the title screen. This build uses the groves-1 generator for new campaigns. The starting room, market, required ascent, amber gallery and guardian arenas keep their familiar layouts. Follow a branch into an ordinary room and look for loops, pockets, different jump heights and two matching shrines. Try a short jump to a lower shelf. Go back through a door, shift, then save at a shrine and reopen the same run.

An earlier playtest save continues with its original generator. Choose New Run to see the new routes. Use a fresh browser profile if you want to keep a previous test run. Earlier candidates cannot read groves-1 saves. Keep separate profiles to switch back.

## Districts and map

Clear the entrance, then take the west door on any floor. Follow either trail to the rest stop. Pin it, shift at both crystals, then return on the opposite trail. Visit the outpost when you find one. The district is optional. The original path still reaches the guardian. Before leaving a floor, return with the matching form to try its crossing. The source guide is in `docs/districts.md`.

Pause and press Enter, Triangle or Y, or tap **Map**. Follow discovered connections with the arrows. Q zooms, Enter toggles a pin, E cycles pin directions, J changes guidance and X returns to pause. Pins last for the current floor in this session. The mixer and reduced effects remain on the pause screen.

## Groves, camp and local play

* In a new run, clear the west fork and the two spell caches. Enter a green arch to push a weight, wake numbered bulbs in order or strike a vein twice and water the sprout. Claim the bloom, leave to the left and use a shrine outside to revisit the puzzle from the other view.
* Reopen **Camp Journal** on the title screen. Browse with Q/E or the controller shoulders. Check discoveries and recipes after a defeat and make sure Continue still loads the expected run.
* Linux and web start in solo by default. Co-op uses its own party state, with the same regional routes, shared groves and two independent inventories. The two-player views are muted. The solo settings, journal, map and audio remain available in solo.

## Two players on Linux

Open a terminal in the folder containing `Mosslight` after extracting the inner Linux zip. Run `export XDG_DATA_HOME="$PWD/.playtest-data"` as above, and use a free loopback port 8443.

* For split screen, run `./Mosslight/launch.sh --duo --seed=4826`. Left uses WASD, Space, J, L and Enter. Right uses arrows, keypad 0, 1, 2 and keypad Enter. Enable Num Lock. The first attached controller plays on the right.
* For two private windows, run `./Mosslight/launch.sh --party --seed=4826`. This needs Bash, OpenSSL and coreutils. It starts a headless host restricted to 127.0.0.1, makes a one-day certificate and connects two clients automatically. Move the windows apart. Use WASD, Space, J, L and Enter in each. The host and both windows stop together when one closes. The terminal prints a shared checkpoint slot. To restart use `./Mosslight/launch.sh --party --resume-party=SLOT` with that ID. Seats follow connection order. To check the package without windows run `./Mosslight/launch.sh --party --check`.
* Clear the west fork and gather at the green arch. Press Use on both sides to enter and leave. Take turns pushing the stone from the left. The bloom rewards both players once. Gather and confirm together at doors and crystals. Hold Use beside a fallen ally to revive.
* The optional browser client uses `?party=1` with a separately started private WSS host and a trusted test certificate. The Linux two-window helper fills both seats. See `docs/private-party.md` in the matching source for manual setup. Keep trust checks enabled. Losing browser focus pauses the connection. Reconnect in the same tab within 60 seconds.

## Forms and hidden trials

At a cleared rest stop, parry beside a crystal to practice the district form. Return after the guardian to unlock the real crossing. Glide with Duskwing, brace with Ironhorn or grow a temporary Morel spring. Look for a side door in the non-wing crossings. Dodge the warden’s orange ring and strike while its crown is mint. Nearby intact fruit can also draw a blast.

## What to try

* Start a fresh run. Compare the plants, stonework and footing in both views. Each of the five floors has four regional looks. Check that you can see the landing before jumping. In a green arch, follow the instruction below the chamber and use Enter at the left doorway to return. Use Enter at a shrine, then step away and watch the light fade. Toggle reduced effects with G or in the touch pause menu.
* Pause with P and adjust Music, Ambience, Effects and Warnings with the arrows or D-pad. On touch, tap Mix. Compare Reduced audio with the visual effects toggle. M mutes the full mix. Recheck warning cues at a guardian. Master mute, the four channel levels and Reduced audio persist locally. Reopen the game to check them. In the pause menu use O, L3 or Settings to change icons, shake and Basics. Open Settings from the title to export or import a trusted .moss save. Use a spare profile for imports. A confirmed import can replace Continue. It leaves device settings alone.
* Try both directions at a shrine, pause and close the game. Check Continue after reopening. On Easy and Normal, check recovery after defeat. Hard ends the run.
* In the browser, append `?demo=climb` for the seed 4826 shrine, `?demo=coast` for 5100, or `?demo=final` for Kilnhorn. These practice links keep the old geometry and separate saves. Choose New Run to test campaign routes.
* For a separate guardian drill in your browser, append `?build=duelist`, `?build=ranger` or `?build=warden`. Add `&top=1` for overhead. Press K just before Bloom, then J and F while the shield is down. Pause and press R to reset. These drills bypass saves.

Please record the build SHA from `commit.txt`, device, controls, seed, floor, room, difficulty, deaths and any missed cues or blocked paths. A screenshot helps reproduce visual issues.
