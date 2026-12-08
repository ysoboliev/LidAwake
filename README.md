<p align="center">
  <img src="docs/banner.png" alt="LidAwake: keep your Mac awake with the lid closed" width="100%">
</p>

<p align="center">
  <a href="https://github.com/ysoboliev/LidAwake/actions/workflows/ci.yml"><img alt="CI" src="https://github.com/ysoboliev/LidAwake/actions/workflows/ci.yml/badge.svg"></a>
  <img alt="macOS 14+" src="https://img.shields.io/badge/macOS-14%2B-2b6cb0">
  <img alt="Apple Silicon" src="https://img.shields.io/badge/Apple%20Silicon-arm64-5a67d8">
  <img alt="No Xcode needed" src="https://img.shields.io/badge/Xcode-not%20needed-0d9488">
  <img alt="License: MIT" src="https://img.shields.io/badge/license-MIT-2ea44f">
</p>

<p align="center">
  <a href="https://ysoboliev.github.io/LidAwake/"><b>Website</b></a> ·
  <a href="https://github.com/ysoboliev/LidAwake/releases/latest/download/LidAwake.zip"><b>Download</b></a> ·
  <a href="#build-from-source"><b>Build from source</b></a>
</p>

**Close the lid. Your AI agent keeps working.** LidAwake is a tiny menu bar app that stops your
MacBook from sleeping when you close the lid, for 30 minutes, a few hours, or until you turn it off.
When the time is up it puts normal sleep back by itself.

Start a long task in Claude Code, Codex or another coding agent, or a local model run, then close
the lid and walk away: the agent keeps going and the Mac goes back to normal sleep when the time is
up. It works just as well for builds, downloads and backups.

<p align="center">
  <a href="https://ysoboliev.github.io/LidAwake/#demo"><img src="docs/demo.gif" alt="Demo: pick 1 hour, confirm with Touch ID, close the lid while an AI agent keeps working, then sleep comes back by itself" width="100%"></a>
  <br><sub>Animated demo built from the app's UI · <a href="https://ysoboliev.github.io/LidAwake/#demo">watch it in full quality</a></sub>
</p>

<p align="center">
  <img src="docs/panel-awake.png" alt="LidAwake keeping the Mac awake, 30-minute timer running" width="346">
  &nbsp;
  <img src="docs/panel-normal.png" alt="LidAwake in normal sleep, showing battery and charger sleep settings" width="346">
</p>

## Features

- **Lid-closed keep-awake.** The Mac keeps running with the lid shut, on battery or on the
  charger, with no external display needed.
- **Timers.** 30m, 1h, 2h, 3h, 4h, 6h, 8h, or ∞. A countdown shows in the menu bar:
  <img src="docs/menubar.png" alt="Menu bar countdown" height="26" align="absmiddle">
- **Comes back by itself.** At the deadline, normal sleep is restored automatically, even with the
  lid closed or the app quit, so you can't forget it on.
- **Touch ID.** Every switch is confirmed with Touch ID, or your password.
- **Turn Off Screen.** Darkens the display while everything keeps running.
- **Your sleep settings at a glance.** Shows what happens when idle on battery and on the charger.

## Why LidAwake

Most keep-awake tools, including macOS's own `caffeinate`, use power assertions. Those stop *idle*
sleep, but closing the lid still puts a MacBook to sleep unless an external display is attached.
Only `pmset disablesleep` keeps it running with the lid shut, and doing that by hand means
remembering to undo it.

|  | LidAwake | `caffeinate` and most keep-awake apps | `sudo pmset disablesleep 1` by hand |
|---|:---:|:---:|:---:|
| Keeps running with the lid closed | ✅ | ❌ without an external display | ✅ |
| Timer that restores sleep by itself | ✅ | ✅ | ❌ you must remember |
| One click from the menu bar | ✅ | ✅ (apps) | ❌ Terminal and password |
| Confirmed with Touch ID | ✅ | n/a | ❌ password |
| Shows your normal sleep settings | ✅ | ❌ | ❌ |

<sub>Based on each tool's public documentation as of December 2026; corrections welcome. Some apps
offer lid-closed mode through a separate helper download.</sub>

**Small, readable, no Xcode.** The whole app is about 480 lines of Swift plus a 37-line shell
helper, the only part that runs as root. It builds in about two seconds with just the Command Line
Tools: no Xcode, no package managers, nothing downloaded at build time. So it's easy to read
everything you're about to run, then build it yourself.

**Light on your Mac.** On the author's MacBook it idles at about 16 MB of memory and 1.6 ms of CPU
every 15 seconds, and the app is 1.3 MB. No launch daemons, no network access, no analytics.

## Install

### Download

Download [`LidAwake.zip`](https://github.com/ysoboliev/LidAwake/releases/latest/download/LidAwake.zip)
from the [latest release](https://github.com/ysoboliev/LidAwake/releases/latest), unzip it, move
`LidAwake.app` to `Applications` and open it. LidAwake isn't notarized by Apple, so macOS blocks the
first launch: open **System Settings → Privacy & Security**, scroll down and click **Open Anyway**.
On first use it installs a small root helper; read the [security note](#security) first.

Each release zip is attested by GitHub, so you can check it was built from this repo:
`gh attestation verify LidAwake.zip -R ysoboliev/LidAwake`.

### Build from source

Requires macOS 14 or later on Apple Silicon, and the Xcode Command Line Tools
(`xcode-select --install`). Full Xcode isn't needed.

```sh
git clone https://github.com/ysoboliev/LidAwake.git
cd LidAwake
./build.sh
```

`build.sh` compiles the app, signs it for your Mac, installs it to `~/Applications` and launches it.
Look for the sun or moon in the menu bar. Tick **Launch at login** to keep it there.

## How it works

Only `pmset disablesleep 1` keeps a Mac running with the lid closed, and it needs root. LidAwake
keeps that part in a small, readable helper script:

```mermaid
flowchart LR
    A["Pick a duration"] --> B{"Touch ID"}
    B -- "approved" --> C["sudo -n lidawake-helper"]
    C --> D["pmset disablesleep 1"]
    C --> E["Timer job"]
    E -- "at the deadline" --> F["pmset disablesleep 0"]
```

<p align="center">
  <img src="docs/touch-id-awake.png" alt="Touch ID prompt: LidAwake is trying to keep your Mac awake for 1 hour" width="320">
  &nbsp;
  <img src="docs/touch-id-sleep.png" alt="Touch ID prompt: LidAwake is trying to restore normal sleep" width="320">
</p>

- **One-time setup.** The first time you switch, LidAwake asks for your admin password once. It
  installs [`Resources/lidawake-helper`](Resources/lidawake-helper) root-owned at
  `/Library/PrivilegedHelperTools/lidawake-helper`, plus `/etc/sudoers.d/lidawake`, which lets your
  user run exactly that script with `sudo -n`.
- **Every switch after that** asks for Touch ID in the app, then runs the helper.
- **Keep awake** runs `pmset -b disablesleep 1` and `pmset -b sleep 0 displaysleep 5`.
  **Allow sleep** runs `pmset -b disablesleep 0` and `pmset -b sleep 10 displaysleep 5`. Edit the
  helper to change these values.
- **Timed sessions** start a background job in the helper that restores sleep at the deadline.

## Security

Because of the sudoers rule, any program running as your user can call the helper without Touch
ID. The helper can only switch sleep settings, so the worst case is someone changing whether your
Mac sleeps. Touch ID is a confirmation step in the app, not a boundary enforced by macOS. Read the
helper before installing; it's 37 lines. To report a problem privately, see [SECURITY.md](SECURITY.md).

## FAQ

**Does my screen still lock?** Yes. Your Mac's lock settings apply as usual when the screen turns
off. LidAwake only stops the Mac from sleeping, so everything keeps running behind the lock screen.

**What if I quit LidAwake or restart the Mac?** Quitting is fine: the helper's timer job still
restores sleep at the deadline. A restart ends that job. If LidAwake is running afterwards (Launch
at login), it restores sleep once the session's time is up.

**Why isn't it on the Mac App Store?** App Store apps must be sandboxed, and a sandboxed app can't
keep a Mac awake with the lid closed.

**Will my MacBook get hot?** It runs as if the lid were open. Don't leave it in a closed bag.

## Uninstall

Untick **Launch at login** first (or remove LidAwake in System Settings → General → Login Items),
quit LidAwake, then:

```sh
sudo rm /etc/sudoers.d/lidawake /Library/PrivilegedHelperTools/lidawake-helper
rm -rf ~/Applications/LidAwake.app /Applications/LidAwake.app
defaults delete io.github.ysoboliev.LidAwake
```

## Contributing

Issues and pull requests are welcome; see [CONTRIBUTING.md](CONTRIBUTING.md) and the
[changelog](CHANGELOG.md).

## License

MIT, see [LICENSE](LICENSE).
