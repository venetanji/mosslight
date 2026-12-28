# Linux and SteamOS

[Download the latest Linux build](https://github.com/venetanji/mosslight/releases/latest/download/Mosslight-linux-x86_64.zip) · [All releases](https://github.com/venetanji/mosslight/releases)

![Mosslight in Dewfall](../steam/hero.png)

## First install

Extract `Mosslight-linux-x86_64.zip` to a writable folder such as `~/Games`. Keep the extracted folder together. It contains the native Godot game, a launcher, Steam artwork and the engine notices. No Godot editor or GitHub login is needed.

Run `Mosslight/launch.sh` to choose a version. On SteamOS, add that file as a non-Steam game named **Mosslight**. Set **Start In** to the extracted Mosslight folder, leave compatibility tools off and use Steam Input's **Gamepad** layout. For a direct start without the selector, run `Mosslight.x86_64`.

If your archive utility drops executable permissions, run `chmod +x launch.sh Mosslight.x86_64` in the extracted folder. The filesystem must allow executables.

## Switching builds

The launcher shows local versions immediately and checks [published GitHub releases](https://github.com/venetanji/mosslight/releases) in the background. A check mark means the game is on disk. A download arrow shows the size of a version you can install. You choose when to upgrade.

| Action | Xbox / Ally | PlayStation | Keyboard |
| --- | --- | --- | --- |
| Choose a version | Left stick or D-pad | Left stick or D-pad | Up / Down |
| Play or download and play | A | ✕ | Enter |
| Open LAN co-op | Y | △ | N |
| Refresh releases | X | □ | R |
| Cancel download or exit picker | B | ○ | Esc |
| Return from the title menu to versions | B | ○ | Esc |

From a run, pause and use **RB / R1** to return to the title menu. Downloading preserves the bundled game and all earlier installations. The picker remembers your choice. For travel, start normally without a network or use `./launch.sh --offline` to skip the check.

The title screen shows the active version in the bottom left starting with v0.1.1. The picker shows the first line of each release's notes when online. Downloaded builds live in `versions/` next to the launcher.

The game stores its checkpoint and journal under `~/.local/share/godot/app_userdata/Mosslight/` by default, shared across Linux builds. Browser saves live in the browser. When you switch versions, the picker saves the previous checkpoint and journal under `backups/<version>/` in that folder. The current picker also backs up camp notes and settings when present. To restore a backup, close the game, keep a copy of your current files, then copy the saved `mosslight-*` files back into the save folder.

You can continue a v0.2.1 game. After you save with this version, older builds cannot read the new format. Use the same picker when switching versions so it can back up your progress.

## LAN co-op

**Symbiosis Beta** is a five-floor expedition for 2–4 people on the same trusted network. Use matching co-op builds on all devices. The Windows test build opens directly to the LAN browser. Extract the entire ZIP and run `Mosslight.exe`. Select a nearby lobby and press Enter to join, or press N for solo play. If you updated from v0.3.2, install v0.4.0 and return to the picker to load the new menu. Steam is optional.

1. Press **Y**, **Triangle** or **N** at the version picker. Choose **Host game** on one device. Set the player count to the exact size of your group. Choose the difficulty and home network with Left and Right, then **Open lobby**.
2. On the other devices open **LAN co-op** and select the host. Compare the LAN ID with the host screen and select **Request**. If it never appears, choose **Find by IP** and enter the address shown under the host's roster. Left and Right select a number. Up and Down change it.
3. Compare the request number and LAN ID on both screens. The host should accept only matching requests from people in the group. Repeat for each guest, then everyone presses **A** or **Enter** to ready up. Open a new lobby if the five-minute joining window expires.
4. Press **RB** at a cleared crystal to browse forms and **A** to bond. Gather at doors and press **Y** together. Hold **Y** beside a fallen teammate for two seconds to revive them. At a clear exit, D-pad Up or **C** proposes carrying a fallen player. [More controls and tactics](symbiosis-playtest.md#first-expedition)

The host must stay in the game. Everyone can vote to pause with Menu or **P**. While paused, **B** or **X** on the keyboard offers to leave. A disconnected guest can select the same lobby and **Rejoin** from their device. Leaving before launch releases the seat. Closing the host ends this temporary party. Solo saves stay separate.

Discovery uses UDP 38443. The host listens on the selected private address on TCP 8443 for gameplay and UDP 8443 for direct lookup. Local firewalls or guest Wi-Fi can block connections. Use a trusted network that permits traffic between players. Keep these ports off the public internet.

### Paired dedicated servers

With a configured hosting provider, open **Host game** and use **Location** to choose this device or your paired server. Set players and difficulty, then select **Open lobby**. The launcher starts the server and joins automatically. Approve matching guest requests in the game. Leaving as host ends the lobby.

The optional Linux provider is a local executable set by the launcher through `MOSS_LAN_PROVIDER`. It receives seat count, difficulty and protocol build as separate arguments. It writes `OPEN <invite>`, `GUEST <number>` and `CLEAR <number>` to a private pipe and accepts `YES <number>`, `NO <number>` or `STOP`. Close the lobby on EOF too. Keep machine credentials outside the game. Discovery packets cannot choose the executable.

A provider can publish `_mosslight._tcp` and the link-local alias `mosslight-host.local` during a lobby. Alongside LAN broadcasts, the browser tries this alias when its list is empty. It waits for a valid game response before listing a server.

A preconfigured server can appear as a named host. Choose **Join when ready** to wait for your invite. B or Esc cancels automatic joining.

The launcher remembers a paired seat for the current session. Choose **Rejoin** to reclaim it after leaving. For a different address or a manual invite or recovery code, choose **Advanced**. B or Esc returns to the browser before joining. The launcher runs the multiplayer client from the picker build. Choosing an older solo release leaves LAN co-op unchanged.

Symbiosis servers using `--lan` on a private IPv4 address advertise the game port, protocol and available seats once per second on UDP 38443. No invitation or recovery code is broadcast. The browser discards stale announcements after about four seconds. The existing encrypted join still verifies the host certificate.

To save a host on a network that blocks broadcasts, put a line like `192.168.1.20:8443 Hollow` in `lan/server` next to the launcher. Install its verified public certificate as `lan/host.crt`. A private launcher can set `MOSS_LAN_DIR` to use a separate folder. A trusted local helper may deliver a short-lived, owner-only `invite` file there containing the same address and a ten-character hex invite separated by a space. An invite only applies to that exact saved address. A local wrapper that supports starting its configured host can set `MOSS_LAN_HOST=1`, handle exit code 12 and pass a status message back via `MOSS_LAN_RESULT`.

For paired play, the optional third word of `server` names the computer that starts the lobby (for example, `Home`). The trusted helper writes a private `session` file with the address and a fresh 32-character hex session ID before installing the invite. Keep it for the life of the server, even after removing the invite. The Linux client stores its private recovery proof in an owner-only `seat` file bound to that address and session. The helper removes both files when the host stops. Never distribute a seat file or include it in a release.

## Two players

Run `./launch.sh --duo` for split screen or `./launch.sh --party` for two local windows. These options use the binary shipped with the script. If you upgraded from v0.2.1 through the picker, extract the latest ZIP into a fresh folder to get the new script. [Two-player controls and requirements](../PLAYTEST.md#two-players-on-linux)

The launcher only accepts stable `vMAJOR.MINOR.PATCH` releases of this repository. It checks the ZIP size and SHA-256 from GitHub, unpacks the game and notices into a staging folder, verifies the binary against the packaged receipt, then renames the folder into place. The original launcher script stays in place. A newer installation can supply the picker even when an older game is selected. A missing or corrupt picker falls back to the bundled one.

## Steam artwork

The [steam folder](../steam/) contains five PNGs. Use the portrait for a vertical library tile, landscape for recent games, hero for the detail page background, the transparent logo at bottom left and icon for the shortcut.

| Artwork | Pixels |
| --- | --- |
| [Portrait](../steam/portrait.png) | 600 × 900 |
| [Landscape](../steam/landscape.png) | 920 × 430 |
| [Hero](../steam/hero.png) | 1920 × 620 |
| [Logo](../steam/logo.png) | 1176 × 336 |
| [Icon](../steam/icon.png) | 256 × 256 |

## Shipping a version

Choose the next unused version on the tested main commit. Set `version` to the unused tag in `vMAJOR.MINOR.PATCH` format before running these commands.

```sh
git tag -a "$version" -m "Describe the changes players will see."
git push origin "$version"
```

The [workflow](../.github/workflows/pages.yml) runs the game tests, exports the official Godot 4.8 Linux x86-64 template with the pack embedded, checks the actual ZIP and opens the game through the launcher under Xvfb. The web export also has to pass. Only the release job gets permission to publish the tagged ZIP and `SHA256SUMS`. An annotated tag supplies the release notes. An ordinary push to main updates the web game and runs the same tests. Choose a fresh tag for every build to preserve installed versions.

To reproduce the build, install Godot 4.8 stable, Python 3, curl, zip, unzip, Xvfb, xauth, xdotool and Mesa. From the repository root run the following.

```sh
tools/build_linux.sh v0.0.0
tools/test_linux.sh
```

The result is `work/linux/Mosslight-linux-x86_64.zip`. Test builds default to `v0.0.0`. Keep them in a separate folder from the Steam installation.
