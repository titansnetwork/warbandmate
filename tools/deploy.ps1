<#
.SYNOPSIS
    Deploys the WarbandMate v2 addons from this repository's addons\ folder into the WoW AddOns folder.

.DESCRIPTION
    Mirrors every WarbandMate* folder from <repo>\addons into
    <_retail_>\Interface\AddOns. Existing installed WarbandMate* folders (including
    stale or legacy-named ones) are removed before the new folders are copied, so old
    files cannot linger. A zip backup of the installed folders is written to
    backups\ before anything is changed.

    WoW can stay open: Lua files are re-read on /reload or at the next login.

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File tools\deploy.ps1

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File tools\deploy.ps1 -NoBackup -GamePath 'D:\Program\World of Warcraft\_retail_'
#>
[CmdletBinding()]
param(
    [string]$GamePath,
    [string]$SourcePath,
    [string]$AddOnsPath,
    [switch]$NoBackup,
    [switch]$KeepStale
)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$RepoRoot = Split-Path -Parent $PSScriptRoot
if (-not $SourcePath) {
    $SourcePath = Join-Path $RepoRoot 'addons'
}
else {
    $candidate = Join-Path $SourcePath 'addons'
    if (Test-Path (Join-Path $candidate 'WarbandMate')) {
        $SourcePath = $candidate
    }
}

function Resolve-GamePath {
    param([string]$Path)

    if ($Path) {
        if (Test-Path (Join-Path $Path 'Interface\AddOns')) { return $Path }
        if (Test-Path (Join-Path $Path 'AddOns')) { return (Split-Path -Parent (Split-Path -Parent $Path)) }
        throw "Not a _retail_ folder: $Path"
    }

    $candidates = @(
        $env:WOW_RETAIL_DIR,
        'D:\Program\World of Warcraft\_retail_',
        'C:\Program Files (x86)\World of Warcraft\_retail_',
        'C:\Program Files\World of Warcraft\_retail_',
        'D:\World of Warcraft\_retail_'
    ) | Where-Object { $_ }

    foreach ($candidate in $candidates) {
        if (Test-Path (Join-Path $candidate 'Interface\AddOns')) { return $candidate }
    }
    throw 'Could not find the WoW _retail_ folder. Pass -GamePath.'
}

function Get-AddonVersion {
    param([string]$Directory)

    $name = Split-Path -Leaf $Directory
    $toc = Join-Path $Directory "$name.toc"
    if (-not (Test-Path $toc)) { return '?' }
    $line = Select-String -Path $toc -Pattern '^##\s*Version:\s*(.+)$' | Select-Object -First 1
    if ($line) { return $line.Matches[0].Groups[1].Value.Trim() }
    return '?'
}

function Invoke-Mirror {
    param([string]$Source, [string]$Destination)

    # /MIR also removes files that no longer exist upstream. Robocopy exit codes 0-7 are success.
    $roboArgs = @($Source, $Destination, '/MIR', '/NFL', '/NDL', '/NJH', '/NJS', '/NP', '/R:2', '/W:1')
    & robocopy @roboArgs | Out-Null
    if ($LASTEXITCODE -ge 8) {
        throw "robocopy failed for $Source -> $Destination (exit $LASTEXITCODE)"
    }
}

# --- validate ---------------------------------------------------------------

$game = Resolve-GamePath -Path $GamePath
$addons = if ($AddOnsPath) { $AddOnsPath } else { Join-Path $game 'Interface\AddOns' }
if (-not (Test-Path $addons)) { throw "AddOns folder not found: $addons" }
if (-not (Test-Path $SourcePath)) { throw "Source folder not found: $SourcePath" }

$sourceDirs = Get-ChildItem $SourcePath -Directory -Filter 'WarbandMate*' |
    Where-Object { Test-Path (Join-Path $_.FullName ($_.Name + '.toc')) } |
    Sort-Object Name

if (-not $sourceDirs) { throw "No WarbandMate* addon folders found in $SourcePath" }

$running = Get-Process Wow -ErrorAction SilentlyContinue
if ($running) {
    Write-Output 'Note: World of Warcraft is running. Files are copied now; use /reload in game to apply them.'
    Write-Output ''
}

$backupRoot = Join-Path $RepoRoot 'backups'

# --- backup -----------------------------------------------------------------

$installed = @(Get-ChildItem $addons -Directory -Filter 'WarbandMate*' -ErrorAction SilentlyContinue)
if (-not $NoBackup) {
    if ($installed.Count -gt 0) {
        $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
        $backupFile = Join-Path $backupRoot "AddOns-$stamp.zip"
        New-Item -ItemType Directory -Force -Path $backupRoot | Out-Null
        Compress-Archive -Path ($installed | ForEach-Object { $_.FullName }) -DestinationPath $backupFile -Force
        Write-Output "Backup : $backupFile"
    }
}

# --- remove old / stale installed WarbandMate* folders ----------------------

$sourceNames = @($sourceDirs.Name)
$beforeByName = @{}
foreach ($dir in $sourceDirs) {
    $target = Join-Path $addons $dir.Name
    $beforeByName[$dir.Name] = if (Test-Path $target) { Get-AddonVersion $target } else { '-' }
}

$removed = @($installed | Where-Object { $sourceNames -contains $_.Name })
if (-not $KeepStale) {
    $stale = @($installed | Where-Object { $sourceNames -notcontains $_.Name })
    if ($stale.Count -gt 0) {
        $staleDir = Join-Path $backupRoot ("stale-" + (Get-Date -Format 'yyyyMMdd-HHmmss'))
        New-Item -ItemType Directory -Force -Path $staleDir | Out-Null
        foreach ($dir in $stale) {
            Move-Item $dir.FullName (Join-Path $staleDir $dir.Name)
            Write-Output "Stale  : moved $($dir.Name) -> $staleDir"
        }
    }
}

foreach ($dir in $removed) {
    if (Test-Path $dir.FullName) {
        Remove-Item -Recurse -Force -Path $dir.FullName
    }
}

# --- copy -------------------------------------------------------------------

Write-Output "Source : $SourcePath"
Write-Output "Target : $addons"
Write-Output ''

$rows = foreach ($dir in $sourceDirs) {
    $target = Join-Path $addons $dir.Name
    $before = $beforeByName[$dir.Name]
    Invoke-Mirror -Source $dir.FullName -Destination $target
    $after = Get-AddonVersion $target
    [pscustomobject]@{ Addon = $dir.Name; Before = $before; After = $after }
}

$rows | Format-Table -AutoSize | Out-String | Write-Output

Write-Output 'Deployed. In game: /reload (or restart WoW) to load the new build.'
Write-Output 'Check runtime errors: powershell -NoProfile -ExecutionPolicy Bypass -File tools\Get-WarbandMateLog.ps1'
