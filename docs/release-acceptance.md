# Mosslight release acceptance

Use one commit per review. A passing automation run qualifies a build for device testing. It cannot certify playability, accessibility, frame pacing on hardware or distribution readiness.

## Run locally

Use a fresh Linux checkout at the candidate SHA, Godot 4.8 stable, Python 3.10+, curl, zip/unzip, Mesa, xauth, Xvfb and xdotool. Allow space for the 1.4 GB template fallback plus exported archives. Work from the repository root and run one command at a time. Never use a player save directory as the test workspace.

```sh
python3 -m venv work/web-test
work/web-test/bin/pip install -r requirements-web.txt
work/web-test/bin/playwright install chromium  # or export CHROMIUM=/path/to/chrome
work/web-test/bin/python tools/check_motion.py
tools/check.sh
python3 tools/accept.py routes
python3 tools/accept.py linux
work/web-test/bin/python tools/accept.py web
python3 tools/accept.py desktop
```

The existing checks cover scripted campaigns, guardian phases, combat, saves, input events and rendering. The acceptance commands require a clean Git tree, use temporary XDG directories and write a fresh folder under `work/acceptance/<full SHA>/` per invocation. A successful check ends with `PASS` and writes `report.json`. Treat a missing report as incomplete. On failure check the step log and the original scripts’ logs under `work/`. Never combine different SHA folders into a single result.

| Check | Evidence and limits |
| --- | --- |
| `routes` | Tests all five floors of 14 fixed seeds. Pass `--seeds 1 17 93 4826` for a smaller replay. Both projections must agree on graph, path, grid and shrine counts. Checks connectedness, reciprocal doors and each main edge. Reuses the chamber suite’s slime climbs and overhead jumps in both directions with combat and traps removed. This is a movement sample, not a seal or combat proof. |
| `linux` | Rebuilds the ZIP with local placeholder version v0.0.0, checks its receipt and runs the extracted offline picker and game headlessly. Then runs `tools/test_linux.sh` including the window handoff, update failure and version rollback tests. For diagnostics without X11, `linux-headless` stops before the window and update tests and records `window_test=false`. |
| `web` | Rebuilds and serves only `build/` on an ephemeral loopback port. Exercises the exported game with the existing keyboard and touch suites, saves representative PNGs, records the pack SHA-256, then measures practice rooms. Browser touch events are emulated. |
| `desktop` | Cross-exports Windows x86-64 and universal macOS ZIPs from checksum-pinned templates, checks CRCs, PE and Mach-O headers, macOS executable permissions and loads the normal title scene from both archived game packs in headless Linux Godot. Includes notices, commit receipt and SHA256SUMS. The apps open the game directly. Linux’s version picker is Linux-only. |

### Interpret the evidence

* Compare `floors.json` byte for byte for identical seeds, engine and revision. Each row gives the ordered main path, graph node/edge counts, leaves, independent cycles (edges − nodes + 1), platform fallbacks, overhead repair operations and room indices. Direction strings store horizontal (L, R or .) and vertical (U, D or .) signs per step along successive shelf centers, overhead bank points or main-path grid cells. A dot means no movement on that axis. In each frequency histogram, a key of 2 counts signatures seen twice. The fallback denominator excludes starts and guardian rooms. These coarse signatures discard distance and omit tributaries. Compare equal seed sets and inspect repeated rooms before judging variety.
* In `timings.json`, cold time spans navigation to shell removal and a saved practice checkpoint in a fresh browser context. Shift time spans pressing Enter through observation of a changed checkpoint at the starting shrine in `?demo=room`. Both include automation overhead. Neither measures the first visible frame. The fixed `?demo=jump` room uses seed 4826, Art C, 1280×720 and software WebGL. After a one-second warmup, record 180 requestAnimationFrame intervals, median and nearest-rank p95. These are browser callbacks. They do not measure GPU presentation. Keep the browser version, host details, workload and resolution with comparisons.
* For additional scripted screenshots in both projections, run `tools/render.sh --seed=5` and archive `work/render/*.png` with that SHA. These editor captures supplement the export PNGs.

## Candidate handoff

The PR-only acceptance workflow checks out the **PR head**. Its seven-day `mosslight-acceptance-<SHA>` artifact contains the reports, Linux ZIP, web directory and unsigned desktop ZIPs. The regular PR workflow also tests GitHub’s proposed merge. Record both SHAs when they differ. Rerun after integration. These workflows have different evidence scopes.

1. Match the candidate to its exact commit and Actions run. Verify each archive with `sha256sum -c SHA256SUMS` from its own directory. Keep the Windows EXE beside its PCK. On macOS keep the app bundle intact. Try on clean target systems under normal OS policy. Record any signing or quarantine block. Do not disable protections. These packages have no distribution signing or notarization.
2. For a released Linux candidate, verify the release checksum and the SHA in `Mosslight/release.txt`, extract into a fresh folder and start `Mosslight/launch.sh --offline`. Select the version, enter a game, return to the picker and exit. Repeat via Steam with the controller. Check update failure and recovery with a disposable profile only.
3. For an already deployed web candidate, record its deployment run and SHA, exact URL and served pack hash. Verify the served pack against the corresponding deployment artifact. Run `work/web-test/bin/python tools/test_web.py "$URL"` and `work/web-test/bin/python tools/test_touch.py "$URL"` on the normal game root. The pack’s cache key alone cannot identify the commit. If only a loopback export exists, leave deployed web pending.

## Physical playtest matrix

Record **pass**, **fail**, **blocked** or **untested** for every row. Log absent controls as gaps. Preserve the seed, room, inputs, logs and images for failures. Stop on save loss or a progression blocker.

| Required setup | Human checks |
| --- | --- |
| Linux desktop, keyboard, native and deployed web | Fresh start through tutorial, market and guardian. Shift both ways. Test remapping and persistence, focus loss, held-key release, pause, death, Continue after restart and corrupted or unavailable storage with disposable saves. |
| Steam Deck on SteamOS, native with Steam Input | Check installation, launcher, glyphs, D-pad and analog movement, pause, suspend/resume and return to picker. Test text at handheld scale. |
| Windows desktop and ROG Ally, gamepad | Record each separately. Try clean extraction/start, simultaneous buttons, remapping, disconnect during movement, reconnect, prompt swap, resume and save recovery. Include an external pad. |
| macOS Intel and Apple silicon | Record each architecture and OS version. Check first launch policy, keyboard, gamepad, fullscreen, restart, save and Continue. |
| Physical phone, Android Chrome and iOS Safari | Test the deployed URL on each. Check rotation, safe areas, simultaneous touch, cancelled presses, browser backgrounding, audio unlock, persistent storage, reload and Continue. |
| Accessibility on each target | Check warning shape independent of color, legibility in grayscale, contrast, scalable UI and font clipping. Compare reduced flash, shake and FX settings, separate music/effects levels and mute. Confirm warnings remain readable and audible during boss attacks. |
| Progression and performance | Play a fresh complete run plus late fights in both views. Log difficulty, build, deaths, duration, final victory, journal and Continue behavior. Compare crowded and quiet rooms with FX on/off where supported. |

For a ~60 fps target, collect three runs on **each named device** with fixed power mode, refresh rate, render resolution, seed, view and settings. Record cold launch to interactive title and shrine/door input to first playable frame separately. After warmup, capture at least 60 seconds of presented frame intervals per scene with a platform frame profiler. Report median and p95 (sorted sample at ceil(0.95 × N), one-based), spikes and counts over 16.67 ms per run. Keep raw traces. Averages alone can hide stalls.

| SHA / run / artifact hash | Tester / date | Device / OS / browser / input | Resolution / Hz / power | Seed / room / mode / FX | Cold / transition ms | Median / p95 ms / trace | Result / repro / issue |
| --- | --- | --- | --- | --- | --- | --- | --- |
| | | | | | | | Untested |
