# How it works

BattleBye automates a setup that's otherwise easy to get wrong: a local DayZ
server with BattlEye disabled, and a client that connects to it without the
BattlEye wrapper.

## The two sides of BattlEye

BattlEye has a server component and a client component, controlled separately.

The dedicated server runs BattlEye only when `BattleEye = 1;` in `serverDZ.cfg`.
Set it to 0 and the server never loads it. (The config key really is spelled
`BattleEye`.)

The retail client normally starts through `DayZ_BE.exe`, the BattlEye wrapper,
which starts the BattlEye service and loads the client component into
`DayZ_x64.exe`. DayZ's `-noLauncher` flag starts `DayZ_x64.exe` directly, without
that wrapper.

For a BattlEye-free session both sides have to agree: server config set to 0, and
the client started without the wrapper. BattleBye sets both.

## Why not just run DayZ_x64.exe directly

This is the part that trips people up.

If you run `DayZ_x64.exe` directly (outside Steam's launch context) and point it
at a server, the connection fails like this:

```
Server log:  Player ... (dpnid 15162091 uid ) Entering WaitAuthPlayerLoginState
             Player ... kicked from server: 49 (Login timed out. (WaitAuthPlayerLoginState))
Client log:  [ErrorModuleHandler] :: Error thrown: 0x00040031 (WaitAuthPlayerLoginState)
```

Note the empty `uid`. That isn't BattlEye, it's Steam authentication. DayZ
multiplayer login needs a Steam session (an auth ticket) that the backend
validates. A process started outside Steam's launch context never gets a valid
ticket, so the server waits, times out after about 10 seconds, and kicks you. The
client reports it as a login timeout.

## The fix

BattleBye launches the client with `steam://run/221100`, so Steam starts the game
and the session is valid. The no-BattlEye and connection arguments live in the
game's Steam Launch Options, which Steam applies to that launch:

```
-noLauncher -nobattleye -connect=127.0.0.1 -port=2302 "-mod=<absolute mod paths>"
```

`-noLauncher` starts `DayZ_x64.exe` directly and skips the `DayZ_BE.exe` wrapper.
`steam://run` gives it a valid Steam auth ticket, so the server's
`WaitAuthPlayerLoginState` completes and the `uid` is filled in.

That is why BattleBye writes Launch Options into Steam instead of just running the
exe.

## Readiness detection

The server doesn't accept logins the moment the process starts; the mission has
to load first. BattleBye watches the newest server `.RPT` log for:

```
SCRIPT       : Module: Mission; loaded ...
```

That line is the point where the mission is up and the server accepts
connections. The launcher waits for it (on a fresh log, not a stale one) before
starting the client.

## Mod synchronization

With `verifySignatures = 2`, the client has to present the same signed mods the
server loads. BattleBye reads the `@mod` folders in the server directory and uses
them for both the server launch (relative `@names`) and the client's `-mod`
(absolute paths into the server folder), so they can't drift apart.

## What it writes, and backups

| File | Change | Backup |
|---|---|---|
| `serverDZ.cfg` | `BattleEye = 0;` | `backups/serverDZ.cfg.<timestamp>.bak` |
| Steam `localconfig.vdf` | DayZ `LaunchOptions` | `backups/localconfig.vdf.<timestamp>.bak` |

Steam has to be closed when its config is written, because it rewrites
`localconfig.vdf` on exit. `install.ps1` handles that (it prompts, or closes Steam
with `-Force`).
