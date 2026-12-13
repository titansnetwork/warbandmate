<#
.SYNOPSIS
    Downloads the latest WarbandMate source from GitHub and syncs it into this folder.

.DESCRIPTION
    Git is not installed on this machine, so the script downloads the main branch
    zip from codeload.github.com and mirrors the files into the repository folder.
    Local-only folders (tools\, .opencode\, backups\) are left untouched, then
    tools\deploy.ps1 installs the addon into the WoW AddOns folder.

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File tools\update.ps1

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File tools\update.ps1 -NoDeploy
#>
[CmdletBinding()]
param(
    [string]$Branch = 'main',
    [string]$SourcePath,
    [switch]$NoDeploy,
    [switch]$NoBackup,
    [string]$GamePath
)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

if (-not $SourcePath) { $SourcePath = Split-Path -Parent $PSScriptRoot }

$repo = 'titansnetwork/warbandmate'
$zipUrl = "https://codeload.github.com/$repo/zip/refs/heads/$Branch"
$tempRoot = Join-Path $env:TEMP ("warbandmate-update-" + [guid]::NewGuid().ToString('N'))

function Invoke-Mirror {
    param([string]$Source, [string]$Destination)

    if (-not (Test-Path $Source)) { return }
    $roboArgs = @($Source, $Destination, '/MIR', '/NFL', '/NDL', '/NJH', '/NJS', '/NP', '/R:2', '/W:1')
    & robocopy @roboArgs | Out-Null
    if ($LASTEXITCODE -ge 8) {
        throw "robocopy failed for $Source -> $Destination (exit $LASTEXITCODE)"
    }
}

try {
    Write-Output "Fetching $repo ($Branch) ..."
    $zip = Join-Path $tempRoot 'source.zip'
    New-Item -ItemType Directory -Force -Path $tempRoot | Out-Null
    Invoke-WebRequest -Uri $zipUrl -OutFile $zip -UseBasicParsing

    Expand-Archive -Path $zip -DestinationPath $tempRoot -Force
    $extracted = Get-ChildItem $tempRoot -Directory | Where-Object { $_.Name -like 'warbandmate-*' } | Select-Object -First 1
    if (-not $extracted) { throw 'Unexpected archive layout: source folder not found.' }

    $commit = $null
    try {
        $headers = @{ 'User-Agent' = 'WarbandMate-updater' }
        $commit = Invoke-RestMethod -Uri "https://api.github.com/repos/$repo/commits/$Branch" -Headers $headers
    } catch { }

    if ($commit) {
        Write-Output ("Latest : {0}  {1}" -f $commit.sha.Substring(0, 7), $commit.commit.author.date)
        Write-Output ("         {0}" -f ($commit.commit.message -split "`n")[0])
    }

    if (-not $NoBackup) {
        $localAddons = Get-ChildItem $SourcePath -Directory -Filter 'WarbandMate*'
        if ($localAddons) {
            $backupRoot = Join-Path $SourcePath 'backups'
            New-Item -ItemType Directory -Force -Path $backupRoot | Out-Null
            $backupFile = Join-Path $backupRoot ("Source-" + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.zip')
            Compress-Archive -Path ($localAddons | ForEach-Object { $_.FullName }) -DestinationPath $backupFile -Force
            Write-Output "Backup : $backupFile"
        }
    }

    # Mirror repository-managed folders. tools\, .opencode\ and backups\ are added
    # locally and deliberately excluded so updates never delete them.
    $managedDirs = @()
    $managedDirs += Get-ChildItem $extracted.FullName -Directory | Where-Object { $_.Name -like 'WarbandMate*' }
    $managedDirs += Get-ChildItem $extracted.FullName -Directory | Where-Object { $_.Name -in @('assets', 'docs', 'scripts', 'tests') }

    $changed = @()
    foreach ($dir in $managedDirs) {
        $localDir = Join-Path $SourcePath $dir.Name
        if (-not (Test-Path $localDir)) { continue }
        Get-ChildItem $dir.FullName -Recurse -File | ForEach-Object {
            $relative = $_.FullName.Substring($dir.FullName.Length + 1)
            $localFile = Join-Path $localDir $relative
            if (-not (Test-Path $localFile) -or (Get-FileHash $_.FullName).Hash -ne (Get-FileHash $localFile).Hash) {
                $changed += "$($dir.Name)/$($relative)"
            }
        }
    }
    if ($changed.Count -gt 0) {
        Write-Output "Local changes replaced by upstream ($($changed.Count) file(s), backup was written):"
        $changed | Select-Object -First 25 | ForEach-Object { Write-Output "  $_" }
        if ($changed.Count -gt 25) { Write-Output "  ... and $($changed.Count - 25) more" }
    }

    foreach ($dir in $managedDirs) {
        Invoke-Mirror -Source $dir.FullName -Destination (Join-Path $SourcePath $dir.Name)
    }

    foreach ($file in @('README.md', '.gitignore', 'deploy-remote.sh')) {
        $source = Join-Path $extracted.FullName $file
        if (Test-Path $source) { Copy-Item $source (Join-Path $SourcePath $file) -Force }
    }

    Write-Output "Synced  : $SourcePath"
} finally {
    if (Test-Path $tempRoot) { Remove-Item $tempRoot -Recurse -Force -ErrorAction SilentlyContinue }
}

if (-not $NoDeploy) {
    & (Join-Path $PSScriptRoot 'deploy.ps1') -SourcePath $SourcePath -GamePath $GamePath
    if ($LASTEXITCODE -and $LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}
