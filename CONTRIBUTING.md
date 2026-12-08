# Contributing

Thanks for helping. LidAwake is deliberately small: one menu bar app and a short shell helper.
Changes that keep it that way are the easiest to accept.

Build it as described in the [README](README.md#build-from-source); `./build.sh --no-install`
builds into `build.noindex/` without installing.

## Where things live

| Path | What it does |
|---|---|
| `Sources/LidAwakeApp.swift` | Menu bar panel and the controller (state, Touch ID, timers) |
| `Sources/Helper.swift` | Installs and runs the root helper |
| `Sources/PowerState.swift` | Reads the sleep flag and power source; the saved session |
| `Sources/TimersCard.swift` | Parses `pmset -g custom` for the sleep-settings card |
| `Sources/Style.swift` | Colors, badge and buttons |
| `Resources/lidawake-helper` | The root helper: `pmset` calls and the timer job |

## Pull requests

- Keep changes focused, and say how you tested them on a real Mac.
- Changes to `Resources/lidawake-helper` get extra review. It runs as root, so it must only ever
  change sleep settings.
- CI builds the app and runs ShellCheck on every pull request.

## Releasing

1. Bump `CFBundleShortVersionString` in `Resources/App-Info.plist` and add a `## <version> (<date>)`
   section to `CHANGELOG.md`.
2. Tag and push: `git tag v<version> && git push origin v<version>`. The Release workflow checks
   both, builds `LidAwake.zip`, attests it and creates a draft release.
3. Download the draft's zip on a Mac: Open Anyway, the helper install, a short timer, Launch at login.
4. Publish the draft.
