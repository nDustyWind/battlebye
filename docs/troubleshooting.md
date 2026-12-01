# Troubleshooting

## "Login timed out (WaitAuthPlayerLoginState)" / kicked right after connecting

The client didn't get a valid Steam auth ticket. Check:

- **Steam is running and logged in** before you start a session.
- You launched via `Start-BattleBye.ps1` / the shortcut (which uses
  `steam://run`), **not** by running `DayZ_x64.exe` directly. A raw-exe launch
  can't authenticate — see [how-it-works](how-it-works.md).
- The Launch Options are actually set: Steam → DayZ → Properties → Launch
  Options should show `-noLauncher -nobattleye -connect=… "-mod=…"`. If empty,
  re-run `install.ps1` (with Steam closed, or `-Force`).

## Launch Options didn't save

Steam overwrites `localconfig.vdf` when it exits, so it must be **closed** while
they're written. Run `install.ps1 -Force` to let it close Steam automatically,
or close Steam yourself first. As a fallback, `install.ps1 -SkipLaunchOptions`
prints the exact string to paste into Steam by hand.

## "DayZ Server (appid 223350) not found"

The dedicated server isn't installed. It's a free Tool in your Steam library
(enable **Tools** in the library filter), or install it with SteamCMD:

```
steamcmd +login <you> +app_update 223350 validate +quit
```

Then re-run `install.ps1`.

## Server starts but the client never launches / times out waiting

`Start-BattleBye.ps1` waits for `Module: Mission;` in the newest server `.RPT`.
If it times out:

- Open the latest `.RPT` in the server's `profiles/` folder and look for load
  errors (bad mod, missing mission, etc.).
- Mod problems are the usual cause — a mod that fails to load can stall startup.
- Increase the wait with `-TimeoutSec 900` if your server is just slow to load.

## Can't connect — mod mismatch

With `verifySignatures = 2` the client and server mods must match. BattleBye
syncs them from the server's `@mod` folders automatically, so if you add or
remove a server mod, **re-run `install.ps1`** to refresh the client's `-mod`
list and Launch Options.

## BattlEye still seems to be running

In Task Manager, a BattlEye-free session has `DayZ_x64.exe` but **no**
`DayZ_BE.exe` and no `BEService.exe`. If you still see those:

- You may have launched from the normal Steam "Play" button or the launcher UI
  instead of BattleBye. Use the shortcut / `Start-BattleBye.ps1`.
- Confirm `-noLauncher` is present in the Launch Options.

## Execution policy blocks the scripts

Run them with an explicit bypass (doesn't change machine policy):

```powershell
powershell -ExecutionPolicy Bypass -File install.ps1
```
