<#
.SYNOPSIS
    BattleBye launcher - starts the local DayZ server (BattlEye off), waits until the
    mission is loaded, then launches the DayZ client via Steam WITHOUT BattlEye
    and auto-connects, giving you a plain DayZ_x64.exe (no BattlEye wrapper) to work with.

.DESCRIPTION
    Reads battlebye.config.json written by install.ps1 (falls back to live Steam
    auto-detection if the config is missing). The client is launched through
    steam://run so it gets a valid Steam auth ticket; -noLauncher (set in the
    game's Steam Launch Options by the installer) skips the BattlEye wrapper.

.PARAMETER NoServer   Don't start/own the server; just launch the client.
.PARAMETER NoClient   Only start the server and wait until it's live.
.PARAMETER TimeoutSec How long to wait for the server to become ready (default 600).
#>
[CmdletBinding()]
param(
    [switch]$NoServer,
    [switch]$NoClient,
    [int]$TimeoutSec = 600
)

$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
. (Join-Path $here 'lib\SteamTools.ps1')

function Log($m) { Write-Host ("[{0:HH:mm:ss}] {1}" -f (Get-Date), $m) }

# --- Load config (or auto-detect) -------------------------------------------
$configPath = Join-Path $here 'battlebye.config.json'
if (Test-Path $configPath) {
    $cfg = Get-Content -LiteralPath $configPath -Raw | ConvertFrom-Json
} else {
    Log 'No battlebye.config.json - auto-detecting from Steam.'
    $steamRoot = Get-SteamRoot
    if (-not $steamRoot) { throw 'Steam not found. Run install.ps1 first.' }
    $serverDir = Find-SteamApp -SteamRoot $steamRoot -AppId $BB_APPID_SERVER
    if (-not $serverDir) { throw 'DayZ server not found. Run install.ps1 first.' }
    $mods = Get-ServerMods -ServerDir $serverDir
    $cfg = [pscustomobject]@{
        serverDir    = $serverDir
        port         = 2302
        serverModArg = if ($mods.Count) { '-mod=' + (($mods | ForEach-Object Name) -join ';') } else { '' }
    }
}

$serverDir = $cfg.serverDir
$port = $cfg.port
$profileDir = Join-Path $serverDir 'profiles'
$serverExe = Join-Path $serverDir 'DayZServer_x64.exe'
$readyMarker = 'Module: Mission;'

# --- 1. Start the server (reuse if already running) -------------------------
$newestBefore = $null
if (-not $NoServer) {
    $running = @(Get-Process -Name 'DayZServer_x64' -ErrorAction SilentlyContinue)
    if ($running.Count -gt 0) {
        Log 'DayZServer_x64.exe already running - reusing it.'
    } else {
        if (-not (Test-Path $profileDir)) { New-Item -ItemType Directory -Path $profileDir | Out-Null }
        $before = @(Get-ChildItem -LiteralPath $profileDir -Filter '*.RPT' -ErrorAction SilentlyContinue |
                    Sort-Object LastWriteTime -Descending)
        if ($before.Count) { $newestBefore = $before[0].Name }

        $args = @("-config=serverDZ.cfg", "-port=$port", "-profiles=profiles", "-cpuCount=4",
                  "-dologs", "-adminlog", "-netlog", "-freezecheck")
        if ($cfg.serverModArg) { $args += $cfg.serverModArg }
        Log 'Starting DayZ server (BattlEye disabled via cfg)...'
        Start-Process -FilePath $serverExe -ArgumentList $args -WorkingDirectory $serverDir -WindowStyle Minimized
    }
}

# --- 2. Find this run's RPT and wait for the mission to load ----------------
$deadline = (Get-Date).AddSeconds($TimeoutSec)
Log 'Waiting for the server to become live...'
$rpt = $null
while ((Get-Date) -lt $deadline) {
    $newest = Get-ChildItem -LiteralPath $profileDir -Filter '*.RPT' -ErrorAction SilentlyContinue |
              Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if ($newest -and ($null -eq $newestBefore -or $newest.Name -ne $newestBefore -or $NoServer -or
        @(Get-Process -Name 'DayZServer_x64' -ErrorAction SilentlyContinue).Count -gt 0)) {
        $rpt = $newest.FullName
        try {
            if (Select-String -LiteralPath $rpt -SimpleMatch $readyMarker -Quiet -ErrorAction SilentlyContinue) {
                break
            }
        } catch { }
    }
    Start-Sleep -Seconds 3
}
if (-not $rpt -or -not (Select-String -LiteralPath $rpt -SimpleMatch $readyMarker -Quiet -ErrorAction SilentlyContinue)) {
    Log "TIMED OUT after ${TimeoutSec}s waiting for '$readyMarker'. Check the latest RPT in $profileDir."
    if (-not $NoClient) { Log 'Client NOT launched.' }
    return
}
Log "Server is live (log: $(Split-Path $rpt -Leaf)). Giving the socket a few seconds..."
Start-Sleep -Seconds 6

if ($NoClient) { Log 'Server ready. (-NoClient set, not launching the game.)'; return }

# --- 3. Launch the client via Steam (valid auth ticket), no BattlEye --------
if (-not (Get-Process -Name steam -ErrorAction SilentlyContinue)) {
    Log 'WARNING: Steam is not running. Start + log into Steam, then re-run.'
    return
}
Log 'Clearing any stale DayZ client processes...'
foreach ($p in @('DayZLauncher', 'DayZ_BE', 'DayZ_x64')) {
    Get-Process -Name $p -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
}
Start-Sleep -Seconds 2

Log 'Launching DayZ via Steam (uses the game Launch Options set by install.ps1)...'
Start-Process "steam://run/$BB_APPID_CLIENT"

Log 'Done. In-game you now have a plain DayZ_x64.exe with no DayZ_BE.exe wrapper.'
Log 'Verify in Task Manager: DayZ_x64.exe present, DayZ_BE.exe / BEService absent.'
