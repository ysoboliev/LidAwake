
### Install

1. Download `LidAwake.zip` below, unzip it and move `LidAwake.app` to `Applications`.
2. Open it. LidAwake isn't notarized by Apple, so macOS blocks the first launch: open
   **System Settings → Privacy & Security** and click **Open Anyway**.
3. The first time you switch, LidAwake installs a small root helper and asks for your admin
   password once. Read the [security note](https://github.com/ysoboliev/LidAwake#security) first.

Check that the zip was built from this repo by its release workflow:
`gh attestation verify LidAwake.zip -R ysoboliev/LidAwake`

Requires macOS 14 or later on Apple Silicon. Prefer to build it yourself? See
[Build from source](https://github.com/ysoboliev/LidAwake#build-from-source).
