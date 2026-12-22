# fix-go-librespot

Automates upgrading `go-librespot` to `v0.10.7` and switching Volumio's Spotify Connect plugin (`spop`) from `zeroconf` to persistent `device_auth` authentication.

## Problem Solved

On Volumio 3.x (`armv7l`), the default `spop` plugin ships with `go-librespot` `0.7.1`, which does not support `device_auth` (`fatal: unknown credentials: device_auth`). Even after manually editing `/data/go-librespot/config.yml`, the plugin's `index.js` and `config.yml.tmpl` overwrite the configuration back to `zeroconf` and `log_level: trace`.

## What the Script Does

1. Stops `go-librespot-daemon.service`.
2. Locates all `go-librespot` binary targets (including `/usr/bin/go-librespot` and any path referenced by `/bin/start-go-librespot.sh`).
3. Downloads `go-librespot` `v0.10.7` (`armv6_rpi` with fallback to `armv6`).
4. Backs up existing binaries as `*.bak.071` and installs the `v0.10.7` binary owned by `volumio:volumio`.
5. Patches `/data/plugins/music_service/spop/index.js` (with a `.bak` backup) to replace `zeroconf` defaults with `device_auth`, and sets `log_level: info` in `config.yml.tmpl` and `/data/go-librespot/config.yml` to reduce SD card writes.
6. Removes `/data/go-librespot/state.json` to clear old credentials, restarts the daemon, and prints the startup journal with the `spotify.com/pair` link/code.

## Requirements

- Volumio 3.x (32-bit ARM / Raspberry Pi)
- `sudo` access
- `curl`, `tar`, and `systemd`

## Usage

Download and run on your Volumio device:

```bash
chmod +x spop_fix.sh
./spop_fix.sh
