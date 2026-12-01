<#
    SteamTools.ps1 - shared helpers for BattleBye.

    Pure functions for locating Steam, its libraries and installed apps, and for
    safely reading/writing Steam's per-user localconfig.vdf LaunchOptions.
    Dot-sourced by install.ps1 and Start-BattleBye.ps1. PowerShell 5.1 compatible.
#>

Set-StrictMode -Version Latest

# DayZ Steam AppIDs
$Global:BB_APPID_CLIENT = '221100'  # DayZ
$Global:BB_APPID_SERVER = '223350'  # DayZ Server

function Get-SteamRoot {
    <# Returns the Steam install directory, or $null if not found. #>
    foreach ($key in @('HKCU:\Software\Valve\Steam', 'HKLM:\SOFTWARE\WOW6432Node\Valve\Steam')) {
        try {
            $p = (Get-ItemProperty -Path $key -ErrorAction Stop)
            if ($p.PSObject.Properties.Name -contains 'SteamPath' -and $p.SteamPath) {
                $cand = $p.SteamPath -replace '/', '\'
                if (Test-Path $cand) { return (Resolve-Path $cand).Path }
            }
            if ($p.PSObject.Properties.Name -contains 'InstallPath' -and $p.InstallPath) {
                if (Test-Path $p.InstallPath) { return (Resolve-Path $p.InstallPath).Path }
            }
        } catch { }
    }
    foreach ($d in @("${env:ProgramFiles(x86)}\Steam", "$env:ProgramFiles\Steam")) {
        if ($d -and (Test-Path $d)) { return (Resolve-Path $d).Path }
    }
    return $null
}

function Get-SteamLibraries {
    <# Returns all Steam library root paths (each contains a steamapps folder). #>
    param([Parameter(Mandatory)][string]$SteamRoot)
    $libs = New-Object System.Collections.Generic.List[string]
    $libs.Add($SteamRoot)
    $vdf = Join-Path $SteamRoot 'steamapps\libraryfolders.vdf'
    if (Test-Path $vdf) {
        foreach ($line in Get-Content -LiteralPath $vdf) {
            $m = [regex]::Match($line, '"path"\s*"([^"]+)"')
            if ($m.Success) {
                $path = $m.Groups[1].Value -replace '\\\\', '\'
                if ((Test-Path $path) -and -not ($libs -contains $path)) { $libs.Add($path) }
            }
        }
    }
    return $libs
}

function Find-SteamApp {
    <# Locates an installed app by AppID. Returns its full install path or $null. #>
    param(
        [Parameter(Mandatory)][string]$SteamRoot,
        [Parameter(Mandatory)][string]$AppId
    )
    foreach ($lib in (Get-SteamLibraries -SteamRoot $SteamRoot)) {
        $manifest = Join-Path $lib "steamapps\appmanifest_$AppId.acf"
        if (Test-Path $manifest) {
            $installDir = $null
            foreach ($line in Get-Content -LiteralPath $manifest) {
                $m = [regex]::Match($line, '"installdir"\s*"([^"]+)"')
                if ($m.Success) { $installDir = $m.Groups[1].Value; break }
            }
            if ($installDir) {
                $full = Join-Path $lib "steamapps\common\$installDir"
                if (Test-Path $full) { return (Resolve-Path $full).Path }
            }
        }
    }
    return $null
}

function Get-ActiveSteamUserConfig {
    <# Returns the path to the most-recently-used account's localconfig.vdf. #>
    param([Parameter(Mandatory)][string]$SteamRoot)
    $userdata = Join-Path $SteamRoot 'userdata'
    if (-not (Test-Path $userdata)) { return $null }
    $best = $null
    foreach ($dir in (Get-ChildItem -LiteralPath $userdata -Directory -ErrorAction SilentlyContinue)) {
        if ($dir.Name -eq '0' -or $dir.Name -eq 'ac') { continue }
        $cfg = Join-Path $dir.FullName 'config\localconfig.vdf'
        if (Test-Path $cfg) {
            $item = Get-Item -LiteralPath $cfg
            if ($null -eq $best -or $item.LastWriteTime -gt $best.LastWriteTime) { $best = $item }
        }
    }
    if ($best) { return $best.FullName }
    return $null
}

function ConvertTo-VdfValue {
    <# Escapes a raw string for use as a quoted VDF value ( \ -> \\ , " -> \" ). #>
    param([Parameter(Mandatory)][AllowEmptyString()][string]$Value)
    return ($Value -replace '\\', '\\' -replace '"', '\"')
}

function Backup-File {
    <# Copies a file to <name>.<timestamp>.bak next to it (or into -BackupDir). Returns backup path. #>
    param(
        [Parameter(Mandatory)][string]$Path,
        [string]$BackupDir
    )
    if (-not (Test-Path $Path)) { return $null }
    $stamp = (Get-Date -Format 'yyyyMMdd-HHmmss')
    if ($BackupDir) {
        if (-not (Test-Path $BackupDir)) { New-Item -ItemType Directory -Path $BackupDir -Force | Out-Null }
        $dest = Join-Path $BackupDir ((Split-Path $Path -Leaf) + ".$stamp.bak")
    } else {
        $dest = "$Path.$stamp.bak"
    }
    Copy-Item -LiteralPath $Path -Destination $dest -Force
    return $dest
}

function Set-VdfLaunchOption {
    <#
        Sets LaunchOptions for an app inside a Steam localconfig.vdf, using a
        brace-depth line parser (safe: only touches the target app's block).
        Steam MUST be closed, or it overwrites the file on exit.
        Returns $true on success.
    #>
    param(
        [Parameter(Mandatory)][string]$VdfPath,
        [Parameter(Mandatory)][string]$AppId,
        [Parameter(Mandatory)][AllowEmptyString()][string]$LaunchOptions
    )
    if (-not (Test-Path $VdfPath)) { throw "localconfig.vdf not found: $VdfPath" }
    $lines = [System.Collections.Generic.List[string]](Get-Content -LiteralPath $VdfPath)

    # Find the app's config block: a line that is exactly "<AppId>" (a key with no
    # inline value) whose following line opens a brace. This skips the licenses
    # section where the same id appears as "<AppId>"  "<hexvalue>".
    $blockStart = -1
    for ($i = 0; $i -lt $lines.Count - 1; $i++) {
        if ($lines[$i] -match ('^\s*"' + [regex]::Escape($AppId) + '"\s*$') -and
            $lines[$i + 1] -match '^\s*\{\s*$') {
            $blockStart = $i + 1  # index of the opening brace
            break
        }
    }
    if ($blockStart -lt 0) { return $false }

    # Match the indentation style of an existing child line for a tidy insert.
    $childIndent = "`t`t`t`t`t`t"
    if ($blockStart + 1 -lt $lines.Count) {
        $m = [regex]::Match($lines[$blockStart + 1], '^(\s*)"')
        if ($m.Success) { $childIndent = $m.Groups[1].Value }
    }

    $escaped = ConvertTo-VdfValue -Value $LaunchOptions
    $newLine = $childIndent + '"LaunchOptions"' + "`t`t" + '"' + $escaped + '"'

    # Walk the block tracking brace depth; replace an existing LaunchOptions at
    # depth 1, else insert right after the opening brace.
    $depth = 0
    for ($i = $blockStart; $i -lt $lines.Count; $i++) {
        $depth += ([regex]::Matches($lines[$i], '\{')).Count
        $depth -= ([regex]::Matches($lines[$i], '\}')).Count
        if ($i -gt $blockStart -and $depth -eq 1 -and $lines[$i] -match '^\s*"LaunchOptions"\s*"') {
            $lines[$i] = $newLine
            Set-Content -LiteralPath $VdfPath -Value $lines -Encoding UTF8
            return $true
        }
        if ($depth -eq 0 -and $i -gt $blockStart) {
            # reached end of block without finding LaunchOptions -> insert
            $lines.Insert($blockStart + 1, $newLine)
            Set-Content -LiteralPath $VdfPath -Value $lines -Encoding UTF8
            return $true
        }
    }
    return $false
}

function Set-ServerBattlEyeOff {
    <# Ensures serverDZ.cfg has "BattleEye = 0;". Returns $true if it changed the file. #>
    param([Parameter(Mandatory)][string]$CfgPath)
    if (-not (Test-Path $CfgPath)) { throw "serverDZ.cfg not found: $CfgPath" }
    $text = Get-Content -LiteralPath $CfgPath -Raw
    if ($text -match '(?im)^\s*BattlEye\s*=\s*0\s*;') { return $false }
    if ($text -match '(?im)^\s*BattlEye\s*=\s*\d+\s*;') {
        $new = [regex]::Replace($text, '(?im)^\s*BattlEye\s*=\s*\d+\s*;.*$', 'BattleEye = 0;')
    } else {
        $new = "BattleEye = 0;`r`n" + $text
    }
    Set-Content -LiteralPath $CfgPath -Value $new -Encoding UTF8
    return $true
}

function Get-ServerMods {
    <# Returns the @mod folders in a server dir as objects with Name and FullName. #>
    param([Parameter(Mandatory)][string]$ServerDir)
    return @(Get-ChildItem -LiteralPath $ServerDir -Directory -Filter '@*' -ErrorAction SilentlyContinue)
}
