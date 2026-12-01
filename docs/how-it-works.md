# How it works

BattleBye automates a setup that's otherwise fiddly to get right: a local DayZ
server with BattlEye disabled, plus a client that connects to it without the
BattlEye wrapper. Here's what's actually going on.

## The two sides of BattlEye in DayZ

BattlEye has a **server** component and a **client** component, and they're
controlled independently:

- **Server:** the dedicated server runs BattlEye only when `BattleEye = 1;` in
  `serverDZ.cfg`. Set it to `0` and the server never loads BattlEye. (Yes, the
  config key is spelled `BattleEye`.)
- **Client:** the retail client normally launches through `DayZ_BE.exe`, the
  BattlEye wrapper, which starts the BattlEye service and injects the client
  component into `DayZ_x64.exe`. DayZ's own `-noLauncher` path starts
  `DayZ_x64.exe` directly, without that wrapper.

For a clean BattlEye-free session **both** sides must agree: server config set to
`0`, and the client started without the wrapper. BattleBye sets both.

## Why not just run `DayZ_x64.exe` directly?

This is the subtle part, and the reason BattleBye exists.

If you launch `DayZ_x64.exe` directly (outside Steam's process context) and point
it at a server, the connection dies like this:

```
Server log:  Player … (dpnid 15162091 uid ) Entering WaitAuthPlayerLoginState
             Player … kicked from server: 49 (Login timed out. (WaitAuthPlayerLoginState))
Client log:  [ErrorModuleHandler] :: Error thrown: 0x00040031 (WaitAuthPlayerLoginState)
```

Note the **empty `uid`**. That's not BattlEye — it's **Steam authentication**.
DayZ multiplayer login requires a Steam session (auth ticket) that the backend
validates. A process started outside Steam's launch context never gets a
backend-valid ticket, so the server waits, times out after ~10 seconds, and
kicks you. The client surfaces this as "login timed out" / "logged out."

## The fix: launch through Steam, skip BattlEye with `-noLauncher`

BattleBye launches the client with `steam://run/221100`, so **Steam** starts the
game and the Steam session is valid. The no-BattlEye and connection details live
in the game's **Steam Launch Options**, which Steam applies to that launch:

```
-noLauncher -nobattleye -connect=127.0.0.1 -port=2302 "-mod=<absolute mod paths>"
```

- `-noLauncher` → start `DayZ_x64.exe` directly, bypassing the `DayZ_BE.exe`
  BattlEye wrapper.
- `steam://run` → valid Steam auth ticket, so the server's
  `WaitAuthPlayerLoginState` completes and your `uid` is populated.

That combination is why BattleBye writes Launch Options into Steam rather than
just running the exe.

## Readiness detection

The server isn't ready to accept logins the instant the process starts — the
mission has to load first. BattleBye watches the newest server `.RPT` log for:

```
SCRIPT       : Module: Mission; loaded …
```

That line marks the point where the mission is up and the server accepts
connections, so the launcher waits for it (watching a *fresh* log, not a stale
one) before starting the client.

## Mod synchronization

With `verifySignatures = 2`, the client must present the same signed mods the
server loads. BattleBye reads the `@mod` folders in the server directory and uses
them for **both** the server launch (relative `@names`) and the client's `-mod`
(absolute paths into the server folder), so the two can't drift out of sync.

## What BattleBye writes (and backs up)

| File | Change | Backup |
|---|---|---|
| `serverDZ.cfg` | `BattleEye = 0;` | `backups/serverDZ.cfg.<timestamp>.bak` |
| Steam `localconfig.vdf` | DayZ `LaunchOptions` | `backups/localconfig.vdf.<timestamp>.bak` |

Steam must be closed when its config is written, because Steam rewrites
`localconfig.vdf` on exit; `install.ps1` handles this (prompt, or `-Force`).
