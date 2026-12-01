# Changelog

All notable changes to this project are documented here. The format is based on
[Keep a Changelog](https://keepachangelog.com/en/1.0.0/), and this project
adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.0.0] - 2026-12-01

First public release.

### Added
- `install.ps1` — one-time setup: auto-detects Steam, DayZ, and DayZ Server
  across all Steam library folders; disables BattlEye in the server config;
  writes the client's Steam Launch Options; keeps client/server mod lists in
  sync; installs the launcher and a desktop shortcut. Backs up every edited
  file first.
- `Start-BattleBye.ps1` — per-session launcher: starts the local server, waits
  for the mission to load, then launches the client through Steam without the
  BattlEye wrapper and auto-connects.
- `lib/SteamTools.ps1` — Steam/library/app detection and a safe, brace-aware
  `localconfig.vdf` Launch Options editor.
- `templates/serverDZ.cfg` — fallback server config with BattlEye disabled.
- Documentation: README, how-it-works, troubleshooting.
