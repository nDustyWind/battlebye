# Troubleshooting

## "Login timed out (WaitAuthPlayerLoginState)" / kicked right after connecting

The client didn't get a valid Steam auth ticket. Check:

- Steam is running and logged in before you start a session.
- You launched via `Start-BattleBye.ps1` or the shortcut (which use
  `steam://run`), not by running `DayZ_x64.exe` directly. A raw-exe launch can't
  authenticate; see [how-it-works](how-it-works.md).
- The Launch Options are set. In Steam, DayZ > Properties > Launch Options should
  show `-noLauncher -nobattleye -connect=... "-mod=..."`. If it's empty, re-run
  `install.ps1` (with Steam closed, or with `-Force`).

## Launch Options didn't save

Steam overwrites `localconfig.vdf` when it exits, so it has to be closed while
they're written. Run `install.ps1 -Force` to let it close Steam, or close Steam
yourself first. As a fallback, `install.ps1 -SkipLaunchOptions` prints the exact
string to paste into Steam by hand.

## "DayZ Server (appid 223350) not found"

The dedicated server isn't installed. It's a free Tool in your Steam library
(turn on the Tools filter), or install it with SteamCMD:

```
steamcmd +login <you> +app_update 223350 validate +quit
```

Then re-run `install.ps1`.

## Server starts but the client never launches / times out waiting

`Start-BattleBye.ps1` waits for `Module: Mission;` in the newest server `.RPT`.
If it times out:

- Open the latest `.RPT` in the server's `profiles/` folder and look for load
  errors (bad mod, missing mission, and so on).
- A mod that fails to load is the usual cause of a stalled startup.
- Raise the wait with `-TimeoutSec 900` if your server is just slow to load.

## Can't connect, mod mismatch

With `verifySignatures = 2` the client and server mods have to match. BattleBye
builds both from the server's `@mod` folders, so if you add or remove a server
mod, re-run `install.ps1` to refresh the client's `-mod` list and Launch Options.

## BattlEye still seems to be running

In Task Manager a BattlEye-free session has `DayZ_x64.exe` but no `DayZ_BE.exe`
and no `BEService.exe`. If you still see those:

- You probably launched from the normal Steam Play button or the launcher UI
  instead of BattleBye. Use the shortcut or `Start-BattleBye.ps1`.
- Confirm `-noLauncher` is in the Launch Options.

## Execution policy blocks the scripts

Run them with an explicit bypass, which doesn't change machine policy:

```powershell
powershell -ExecutionPolicy Bypass -File install.ps1
```
