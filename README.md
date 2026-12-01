<div align="center">

# BattleBye

**One command to run a local, BattlEye-free DayZ server + client on Windows.**

For mod development, offline testing, and debugging on DayZ servers *you* host.

</div>

---

BattleBye configures a **local** DayZ dedicated server with BattlEye disabled and
launches your DayZ client without the BattlEye wrapper, then auto-connects the
two. You get a clean, standard `DayZ_x64.exe` running your own world — ideal for
iterating on mods, testing missions, or debugging with ordinary developer tools.

It auto-detects your Steam, DayZ, and DayZ Server installs across every Steam
library folder, so it works on a fresh PC with zero manual path editing.

## What this is — and isn't

- ✅ A convenience wrapper around **Bohemia's own supported mechanisms**: the
  server's `BattleEye = 0;` config switch and DayZ's stock `-noLauncher` launch
  flag.
- ✅ Scoped to **servers you run**. A BattlEye-disabled server simply doesn't run
  BattlEye; nothing is patched, hooked, or injected.
- ❌ **Not** a way to bypass BattlEye on official or community online servers. A
  client launched without BattlEye cannot connect to a server that requires it —
  that's enforced server-side, and BattleBye doesn't change that.

Use it for local development and testing. Don't use it to gain an advantage on
servers you don't control.

## Requirements

- Windows 10/11 with **Steam** (installed and logged in)
- **DayZ** (Steam app 221100)
- **DayZ Server** (Steam app 223350 — a free Tool in your Steam library)
- PowerShell 5.1+ (ships with Windows) or PowerShell 7

## Quick start

```powershell
# 1. Configure this machine (one time)
powershell -ExecutionPolicy Bypass -File install.ps1

# 2. Start a session (server + BattlEye-free client)
powershell -ExecutionPolicy Bypass -File Start-BattleBye.ps1
```

After install you also get a **BattleBye** desktop shortcut that runs step 2.

## How it works

1. **`install.ps1`**
   - Finds Steam and your DayZ + DayZ Server installs (reads
     `libraryfolders.vdf` and each app's manifest — handles installs on any
     drive).
   - Sets `BattleEye = 0;` in the server's `serverDZ.cfg`.
   - Sets the DayZ client's **Steam Launch Options** to
     `-noLauncher -nobattleye -connect=127.0.0.1 -port=<port> "-mod=…"`.
   - Keeps client and server mod lists in sync automatically from the server's
     `@mod` folders.
   - **Backs up every file it edits** to `backups/` before changing it.

2. **`Start-BattleBye.ps1`**
   - Starts the local server (or reuses a running one).
   - Waits until the mission is actually loaded (`Module: Mission;` appears in
     the server log) — the moment the server accepts logins.
   - Launches the client **through Steam** (`steam://run/221100`) so it receives
     a valid Steam session, with `-noLauncher` skipping the BattlEye wrapper.

See [`docs/how-it-works.md`](docs/how-it-works.md) for the full technical story,
including **why launching the game through Steam matters** (launching the raw
`.exe` fails Steam authentication and the server kicks you with
`WaitAuthPlayerLoginState`).

## Options

`install.ps1`:

| Switch | Effect |
|---|---|
| `-Port <n>` | Server/connect port (default `2302`). |
| `-ServerDir <path>` / `-ClientDir <path>` | Override auto-detection. |
| `-Force` | Close Steam automatically when writing Launch Options. |
| `-SkipLaunchOptions` | Configure everything else; set Launch Options yourself. |

`Start-BattleBye.ps1`:

| Switch | Effect |
|---|---|
| `-NoClient` | Start the server and wait until live, then stop. |
| `-NoServer` | Don't manage the server; just launch the client. |
| `-TimeoutSec <n>` | How long to wait for the server (default `600`). |

## Verify it worked

In Task Manager you should see **`DayZ_x64.exe`** running, and **no**
`DayZ_BE.exe` or `BEService.exe`. If `BEService`/BEDaisy isn't running, BattlEye
is off.

## Uninstall / revert

Restore the timestamped copies from `backups/` over `serverDZ.cfg` and (with
Steam closed) `localconfig.vdf`, or simply clear the DayZ Launch Options in Steam
and set `BattleEye = 1;` again.

## Docs

- [How it works](docs/how-it-works.md)
- [Troubleshooting](docs/troubleshooting.md)

## License

[MIT](LICENSE)

## Disclaimer

BattleBye is an independent project and is not affiliated with Bohemia
Interactive or BattlEye. "DayZ" and "BattlEye" are trademarks of their
respective owners. Use it only on servers you own or are authorized to modify.
