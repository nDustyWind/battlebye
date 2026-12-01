# Changelog

## 1.0.0 - 2026-12-01

First public release.

- `install.ps1`: one-time setup. Detects Steam, DayZ, and DayZ Server across all
  Steam library folders, disables BattlEye in the server config, writes the
  client's Steam Launch Options, builds the mod list from the server's `@mod`
  folders, and installs the launcher and a desktop shortcut. Backs up every file
  it edits.
- `Start-BattleBye.ps1`: per-session launcher. Starts the local server, waits for
  the mission to load, then launches the client through Steam without the
  BattlEye wrapper and connects.
- `lib/SteamTools.ps1`: Steam/library/app detection and a brace-aware
  `localconfig.vdf` Launch Options editor.
- `templates/serverDZ.cfg`: fallback server config with BattlEye disabled.
- Docs: README, how-it-works, troubleshooting.
