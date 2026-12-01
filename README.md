# BattleBye

Run a local, BattlEye-free DayZ server and client on Windows with one command.
Meant for mod development, offline testing, and debugging on DayZ servers you
host yourself.

BattleBye sets up a local DayZ dedicated server with BattlEye turned off, then
launches your DayZ client without the BattlEye wrapper and connects the two. The
result is a plain `DayZ_x64.exe` running your own world, which is handy for
iterating on mods, testing missions, or attaching ordinary debugging tools.

It finds your Steam, DayZ, and DayZ Server installs automatically (across every
Steam library folder), so there's nothing to edit by hand on a new machine.

## Scope

BattleBye only wraps mechanisms Bohemia already provides: the server's
`BattleEye = 0;` config switch and DayZ's `-noLauncher` launch flag. Nothing is
patched, hooked, or injected.

It only affects servers you run. A server with BattlEye disabled just doesn't run
BattlEye. It is not a way around BattlEye on servers that require it: a client
started without BattlEye cannot connect to one, and that check lives on the
server, not here. Use it on your own servers for development and testing.

## Requirements

- Windows 10/11 with Steam installed and logged in
- DayZ (Steam app 221100)
- DayZ Server (Steam app 223350, a free Tool in your Steam library)
- PowerShell 5.1 (built into Windows) or PowerShell 7

## Usage

```powershell
# one-time setup
powershell -ExecutionPolicy Bypass -File install.ps1

# start a session (server + client)
powershell -ExecutionPolicy Bypass -File Start-BattleBye.ps1
```

`install.ps1` also drops a BattleBye desktop shortcut that runs the second step.

## What the scripts do

`install.ps1`:

- Locates Steam and the DayZ + DayZ Server installs by reading
  `libraryfolders.vdf` and each app manifest, so installs on any drive are found.
- Sets `BattleEye = 0;` in the server's `serverDZ.cfg`.
- Sets the DayZ client's Steam Launch Options to
  `-noLauncher -nobattleye -connect=127.0.0.1 -port=<port> "-mod=..."`.
- Builds the mod list from the server's `@mod` folders so client and server stay
  in sync.
- Backs up every file it touches to `backups/` first.

`Start-BattleBye.ps1`:

- Starts the local server, or reuses one that's already running.
- Waits until the mission has loaded (`Module: Mission;` in the server log),
  which is when the server starts accepting logins.
- Launches the client through Steam (`steam://run/221100`) so the Steam session
  is valid, with `-noLauncher` skipping the BattlEye wrapper.

The reason the client has to go through Steam, rather than running the exe
directly, is covered in [docs/how-it-works.md](docs/how-it-works.md).

## Options

install.ps1:

| Switch | Effect |
|---|---|
| `-Port <n>` | Server/connect port (default 2302). |
| `-ServerDir <path>` / `-ClientDir <path>` | Override auto-detection. |
| `-Force` | Close Steam automatically when writing Launch Options. |
| `-SkipLaunchOptions` | Configure everything else and set Launch Options yourself. |

Start-BattleBye.ps1:

| Switch | Effect |
|---|---|
| `-NoClient` | Start the server and wait until it's live, then stop. |
| `-NoServer` | Don't manage the server, just launch the client. |
| `-TimeoutSec <n>` | How long to wait for the server (default 600). |

## Checking it worked

Task Manager should show `DayZ_x64.exe` with no `DayZ_BE.exe` and no
`BEService.exe`. If `BEService`/BEDaisy isn't running, BattlEye is off.

## Reverting

Restore the timestamped copies from `backups/` over `serverDZ.cfg` and (with
Steam closed) `localconfig.vdf`, or just clear the DayZ Launch Options in Steam
and set `BattleEye = 1;` again.

## Docs

- [How it works](docs/how-it-works.md)
- [Troubleshooting](docs/troubleshooting.md)

## License

[MIT](LICENSE).

## Disclaimer

Independent project, not affiliated with Bohemia Interactive or BattlEye. "DayZ"
and "BattlEye" are trademarks of their respective owners. Use it only on servers
you own or are authorized to modify.
