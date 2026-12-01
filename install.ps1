<#
.SYNOPSIS
    BattleBye installer - configures a local DayZ server + client to run WITHOUT
    BattlEye, for local mod development and testing on servers you own, and installs the launcher.

.DESCRIPTION
    On any Windows PC with Steam + DayZ + DayZ Server installed, this:
      1. Auto-detects Steam, the DayZ client and the DayZ dedicated server.
      2. Sets "BattleEye = 0;" in the server's serverDZ.cfg (backed up first).
      3. Sets the DayZ client's Steam Launch Options so it starts via Steam
         (valid auth ticket) with -noLauncher (skips the BattlEye wrapper) and
         auto-connects to your local server (backed up first).
      4. Installs Start-BattleBye.ps1 + a config file and an optional shortcut.

    It never touches any remote/online server and never injects anything - it
    only flips a local server's own BattlEye switch and uses DayZ's stock
    -noLauncher flag. For local development, testing and modding on servers you own.

.PARAMETER Port
    Local server game port to connect to. Default 2302.

.PARAMETER ServerDir / ClientDir
    Override auto-detection if your installs are in a non-standard place.

.PARAMETER Force
    Don't prompt; stop Steam automatically when it must be closed to write
    Launch Options.

.PARAMETER SkipLaunchOptions
    Configure the server + install the launcher but don't edit Steam's config.

.EXAMPLE
    pwsh -File install.ps1
.EXAMPLE
    powershell -ExecutionPolicy Bypass -File install.ps1 -Port 2302 -Force
#>
[CmdletBinding()]
param(
    [int]$Port = 2302,
    [string]$ServerDir,
    [string]$ClientDir,
    [switch]$Force,
    [switch]$SkipLaunchOptions
)

$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
. (Join-Path $here 'lib\SteamTools.ps1')

function Write-Step($m) { Write-Host "`n==> $m" -ForegroundColor Cyan }
function Write-Ok($m)   { Write-Host "    [ok] $m" -ForegroundColor Green }
function Write-Warn2($m){ Write-Host "    [!]  $m" -ForegroundColor Yellow }

Write-Host "BattleBye installer - BattlEye-less DayZ research environment" -ForegroundColor White

# --- 1. Detect Steam + apps -------------------------------------------------
Write-Step 'Detecting Steam and DayZ installs'
$steamRoot = Get-SteamRoot
if (-not $steamRoot) { throw 'Could not find Steam. Install Steam first, or pass paths explicitly.' }
Write-Ok "Steam: $steamRoot"

if (-not $ClientDir) { $ClientDir = Find-SteamApp -SteamRoot $steamRoot -AppId $BB_APPID_CLIENT }
if (-not $ServerDir) { $ServerDir = Find-SteamApp -SteamRoot $steamRoot -AppId $BB_APPID_SERVER }

if (-not $ClientDir) { throw "DayZ client (appid $BB_APPID_CLIENT) not found. Install DayZ in Steam." }
Write-Ok "DayZ client: $ClientDir"

if (-not $ServerDir) {
    Write-Warn2 "DayZ Server (appid $BB_APPID_SERVER) not found."
    Write-Warn2 "Install it in Steam (Tools), or via steamcmd:"
    Write-Warn2 "  steamcmd +login <you> +app_update $BB_APPID_SERVER validate +quit"
    throw 'A local DayZ server is required. Install it, then re-run.'
}
Write-Ok "DayZ server: $ServerDir"

$serverExe = Join-Path $ServerDir 'DayZServer_x64.exe'
$clientExe = Join-Path $ClientDir 'DayZ_x64.exe'
if (-not (Test-Path $serverExe)) { throw "Missing $serverExe" }
if (-not (Test-Path $clientExe)) { throw "Missing $clientExe" }

# --- 2. Server config: BattlEye off -----------------------------------------
Write-Step 'Configuring server (BattlEye off)'
$cfgPath = Join-Path $ServerDir 'serverDZ.cfg'
$backupDir = Join-Path $here 'backups'
if (-not (Test-Path $cfgPath)) {
    Write-Warn2 'serverDZ.cfg not found - creating a minimal research config.'
    Copy-Item (Join-Path $here 'templates\serverDZ.cfg') $cfgPath
    Write-Ok "created $cfgPath"
} else {
    $bk = Backup-File -Path $cfgPath -BackupDir $backupDir
    if ($bk) { Write-Ok "backed up serverDZ.cfg -> $bk" }
    if (Set-ServerBattlEyeOff -CfgPath $cfgPath) { Write-Ok 'set BattleEye = 0;' }
    else { Write-Ok 'BattleEye already 0' }
}

# --- 3. Mods: keep client + server in sync ----------------------------------
Write-Step 'Resolving mods'
$mods = Get-ServerMods -ServerDir $ServerDir
if ($mods.Count -gt 0) {
    $serverModArg = '-mod=' + (($mods | ForEach-Object { $_.Name }) -join ';')
    $clientModArg = (($mods | ForEach-Object { $_.FullName }) -join ';')
    Write-Ok ("mods: " + (($mods | ForEach-Object { $_.Name }) -join ', '))
} else {
    $serverModArg = ''
    $clientModArg = ''
    Write-Ok 'no @mods found - vanilla'
}

# --- 4. Client Steam Launch Options -----------------------------------------
$launchOptions = "-noLauncher -nobattleye -connect=127.0.0.1 -port=$Port"
if ($clientModArg) { $launchOptions += " `"-mod=$clientModArg`"" }

if ($SkipLaunchOptions) {
    Write-Step 'Skipping Steam Launch Options (per -SkipLaunchOptions)'
    Write-Warn2 'Set these manually in Steam > DayZ > Properties > Launch Options:'
    Write-Host "    $launchOptions" -ForegroundColor Gray
} else {
    Write-Step 'Setting DayZ client Steam Launch Options'
    $vdf = Get-ActiveSteamUserConfig -SteamRoot $steamRoot
    if (-not $vdf) {
        Write-Warn2 'No Steam user config found. Set Launch Options manually:'
        Write-Host "    $launchOptions" -ForegroundColor Gray
    } else {
        $steamProcs = @(Get-Process -Name steam -ErrorAction SilentlyContinue)
        if ($steamProcs.Count -gt 0) {
            Write-Warn2 'Steam must be closed to write Launch Options (it rewrites config on exit).'
            $doClose = $Force
            if (-not $Force) {
                $ans = Read-Host '    Close Steam now? [y/N]'
                $doClose = ($ans -match '^(y|yes)$')
            }
            if ($doClose) {
                Write-Ok 'closing Steam...'
                Start-Process -FilePath (Join-Path $steamRoot 'steam.exe') -ArgumentList '-shutdown' -ErrorAction SilentlyContinue
                $deadline = (Get-Date).AddSeconds(30)
                while ((Get-Process -Name steam -ErrorAction SilentlyContinue) -and (Get-Date) -lt $deadline) {
                    Start-Sleep -Milliseconds 500
                }
                if (Get-Process -Name steam -ErrorAction SilentlyContinue) {
                    Write-Warn2 'Steam did not close; Launch Options not written. Set them manually:'
                    Write-Host "    $launchOptions" -ForegroundColor Gray
                    $vdf = $null
                }
            } else {
                Write-Warn2 'Leaving Steam running; set Launch Options manually:'
                Write-Host "    $launchOptions" -ForegroundColor Gray
                $vdf = $null
            }
        }
        if ($vdf) {
            $bk = Backup-File -Path $vdf -BackupDir $backupDir
            if ($bk) { Write-Ok "backed up localconfig.vdf -> $bk" }
            if (Set-VdfLaunchOption -VdfPath $vdf -AppId $BB_APPID_CLIENT -LaunchOptions $launchOptions) {
                Write-Ok 'Launch Options written'
            } else {
                Write-Warn2 'Could not locate the DayZ block automatically. Set manually:'
                Write-Host "    $launchOptions" -ForegroundColor Gray
            }
        }
    }
}

# --- 5. Write machine config + install launcher -----------------------------
Write-Step 'Writing config + launcher'
$config = [ordered]@{
    steamRoot     = $steamRoot
    clientDir     = $ClientDir
    serverDir     = $ServerDir
    port          = $Port
    serverModArg  = $serverModArg
    clientModArg  = $clientModArg
    launchOptions = $launchOptions
    generated     = (Get-Date -Format 'o')
}
$configPath = Join-Path $here 'battlebye.config.json'
$config | ConvertTo-Json | Set-Content -LiteralPath $configPath -Encoding UTF8
Write-Ok "config -> $configPath"

# Desktop shortcut to the launcher
try {
    $launcher = Join-Path $here 'Start-BattleBye.ps1'
    $desktop = [Environment]::GetFolderPath('Desktop')
    $lnk = Join-Path $desktop 'BattleBye - DayZ (no BattlEye).lnk'
    $sh = New-Object -ComObject WScript.Shell
    $s = $sh.CreateShortcut($lnk)
    $s.TargetPath = 'powershell.exe'
    $s.Arguments = "-ExecutionPolicy Bypass -File `"$launcher`""
    $s.WorkingDirectory = $here
    $s.IconLocation = "$clientExe,0"
    $s.Description = 'Start local DayZ server + BattlEye-less client (BattleBye)'
    $s.Save()
    Write-Ok "shortcut -> $lnk"
} catch {
    Write-Warn2 "Could not create desktop shortcut: $($_.Exception.Message)"
}

Write-Host "`nDone." -ForegroundColor Green
Write-Host "Start a session with:  " -NoNewline
Write-Host "powershell -ExecutionPolicy Bypass -File `"$(Join-Path $here 'Start-BattleBye.ps1')`"" -ForegroundColor White
Write-Host "(or double-click the desktop shortcut). Make sure Steam is running + logged in."
