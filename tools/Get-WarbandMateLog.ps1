<#
.SYNOPSIS
    Reads the WarbandMate runtime error log from World of Warcraft SavedVariables.

.DESCRIPTION
    The addon stores the last 50 runtime errors in WarbandMateDB.errors. WoW flushes
    that table to disk when you /reload or log out. This script locates the newest
    WarbandMate.lua / WarbandMate.lua.bak, parses the Lua table (strings may contain
    braces, quotes and \n escapes) and prints the entries newest-first.

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File tools\Get-WarbandMateLog.ps1

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File tools\Get-WarbandMateLog.ps1 -Last 5 -Full

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File tools\Get-WarbandMateLog.ps1 -Json
#>
[CmdletBinding()]
param(
    [int]$Last = 20,
    [switch]$Json,
    [switch]$Full,
    [int]$Since,
    [string]$SavedVariables,
    [string]$GamePath
)

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }

function Find-GamePath {
    $candidates = @(
        $env:WOW_RETAIL_DIR,
        'D:\Program\World of Warcraft\_retail_',
        'C:\Program Files (x86)\World of Warcraft\_retail_',
        'C:\Program Files\World of Warcraft\_retail_',
        'D:\World of Warcraft\_retail_'
    ) | Where-Object { $_ }

    foreach ($path in $candidates) {
        if (Test-Path (Join-Path $path 'WTF')) { return $path }
    }

    foreach ($drive in (Get-PSDrive -PSProvider FileSystem | Where-Object { $_.Root -match '^[A-Z]:\\$' })) {
        $roots = @((Join-Path $drive.Root 'Program'), (Join-Path $drive.Root 'Games'), (Join-Path $drive.Root 'World of Warcraft'))
        foreach ($root in $roots) {
            if (-not (Test-Path $root)) { continue }
            $found = Get-ChildItem $root -Directory -Filter '_retail_' -Recurse -Depth 3 -ErrorAction SilentlyContinue | Select-Object -First 1
            if ($found) { return $found.FullName }
        }
    }
    return $null
}

function Find-SavedVariablesFile {
    param([string]$Root)

    if ($SavedVariables) {
        if (Test-Path $SavedVariables) { return (Resolve-Path $SavedVariables).Path }
        throw "SavedVariables file not found: $SavedVariables"
    }

    $game = $GamePath
    if (-not $game) { $game = Find-GamePath }
    if (-not $game) { throw 'Could not find the World of Warcraft _retail_ folder. Pass -GamePath or -SavedVariables.' }

    $accountDir = Join-Path $game 'WTF\Account'
    if (-not (Test-Path $accountDir)) { throw "WTF\Account not found under $game" }

    $files = Get-ChildItem $accountDir -Directory -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -ne 'SavedVariables' } |
        ForEach-Object { Join-Path $_.FullName 'SavedVariables\WarbandMate.lua' } |
        Where-Object { Test-Path $_ } |
        ForEach-Object { Get-Item $_ }

    # Fall back to a recursive search (character-specific folders or unusual layouts).
    if (-not $files) {
        $files = Get-ChildItem $accountDir -Recurse -Filter 'WarbandMate.lua' -ErrorAction SilentlyContinue
    }
    if (-not $files) { throw "No WarbandMate.lua found under $accountDir. Has the addon been loaded?" }

    $newest = $files | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    return $newest.FullName
}

function ConvertFrom-LuaString {
    param([string]$Literal)

    $text = $Literal.Substring(1, $Literal.Length - 2)
    $sb = New-Object System.Text.StringBuilder
    for ($i = 0; $i -lt $text.Length; $i++) {
        $ch = $text[$i]
        if ($ch -ne [char]'\') { [void]$sb.Append($ch); continue }
        $i++
        if ($i -ge $text.Length) { break }
        $next = $text[$i]
        switch -CaseSensitive ($next) {
            'n' { [void]$sb.Append("`n") }
            'r' { [void]$sb.Append("`r") }
            't' { [void]$sb.Append("`t") }
            '\' { [void]$sb.Append('\') }
            '"' { [void]$sb.Append('"') }
            "'" { [void]$sb.Append("'") }
            default {
                if ($next -match '[0-9]') {
                    # Lua decimal escape: up to 3 digits (WoW uses UTF-8 directly, but be safe).
                    $digits = "$next"
                    while ($i + 1 -lt $text.Length -and $digits.Length -lt 3 -and $text[$i + 1] -match '[0-9]') {
                        $i++
                        $digits += $text[$i]
                    }
                    [void]$sb.Append([char][int]$digits)
                } else {
                    [void]$sb.Append($next)
                }
            }
        }
    }
    return $sb.ToString()
}

function ConvertFrom-LuaValue {
    param([string]$Raw)

    if ($Raw -eq 'true') { return $true }
    if ($Raw -eq 'false') { return $false }
    if ($Raw.StartsWith('"')) { return (ConvertFrom-LuaString $Raw) }
    if ($Raw -match '^-?\d+$') { return [int64]$Raw }
    if ($Raw -match '^-?\d+\.\d+$') { return [double]$Raw }
    return $Raw
}

function Get-ErrorRecords {
    param([string]$Text, [string]$Key = 'errors')

    $marker = '["' + $Key + '"]'
    $start = $Text.IndexOf($marker, [System.StringComparison]::Ordinal)
    if ($start -lt 0) { return @() }

    $open = $Text.IndexOf('{', $start)
    if ($open -lt 0) { return @() }

    $records = New-Object System.Collections.Generic.List[string]
    $depth = 0
    $inString = $false
    $escaped = $false
    $recordStart = -1

    for ($i = $open; $i -lt $Text.Length; $i++) {
        $ch = $Text[$i]
        if ($inString) {
            if ($escaped) { $escaped = $false }
            elseif ($ch -eq [char]'\') { $escaped = $true }
            elseif ($ch -eq [char]'"') { $inString = $false }
            continue
        }
        switch ($ch) {
            '"' { $inString = $true }
            '{' {
                $depth++
                if ($depth -eq 2) { $recordStart = $i }
            }
            '}' {
                if ($depth -eq 2 -and $recordStart -ge 0) {
                    $records.Add($Text.Substring($recordStart, $i - $recordStart + 1))
                    $recordStart = -1
                }
                $depth--
                if ($depth -eq 0) { return $records }
            }
        }
    }
    return $records
}

function ConvertTo-ErrorRecord {
    param([string]$Block)

    $pattern = '\["(?<key>label|message|stack|zone|version|interface|time|inCombat)"\]\s*=\s*(?<value>"(?:[^"\\]|\\.)*"|true|false|-?\d+(?:\.\d+)?)'
    $record = [ordered]@{}
    foreach ($match in [regex]::Matches($Block, $pattern)) {
        $record[$match.Groups['key'].Value] = ConvertFrom-LuaValue $match.Groups['value'].Value
    }
    return [pscustomobject]$record
}

function Format-Time {
    param($Unix)
    if (-not $Unix) { return '?' }
    $utc = [DateTimeOffset]::FromUnixTimeSeconds([int64]$Unix).ToLocalTime()
    return $utc.ToString('yyyy-MM-dd HH:mm:ss')
}

function Format-FirstFrame {
    param([string]$Stack)
    if ([string]::IsNullOrWhiteSpace($Stack)) { return '' }
    $lines = $Stack -split "`r?`n" | Where-Object { $_.Trim() }
    return ($lines | Select-Object -First 2) -join ' <- '
}

# --- main -------------------------------------------------------------------

$file = Find-SavedVariablesFile -Root $GamePath
$info = Get-Item $file
$text = [System.IO.File]::ReadAllText($file, [System.Text.Encoding]::UTF8)
$errorRecords = @(Get-ErrorRecords -Text $text -Key 'errors')
$perfRecords = @(Get-ErrorRecords -Text $text -Key 'perfLog')
$rawRecords = @($perfRecords + $errorRecords)
$records = @($rawRecords | ForEach-Object { ConvertTo-ErrorRecord $_ })
$records = @($records | Sort-Object -Descending -Property @{ Expression = { if ($_.time) { [int64]$_.time } else { 0 } } })

$age = (Get-Date) - $info.LastWriteTime
$stale = $age.TotalMinutes -gt 10
$staleNote = if ($stale) { " (file is $([int]$age.TotalMinutes) min old - /reload in game to flush newer entries)" } else { '' }

if ($Since -gt 0) {
    $cutoff = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds() - ($Since * 60)
    $records = @($records | Where-Object { $_.time -and [int64]$_.time -ge $cutoff })
}

if ($Last -gt 0) { $records = @($records | Select-Object -First $Last) }

if ($Json) {
    ConvertTo-Json -InputObject @($records) -Depth 4
    exit 0
}

$entryCount = $records.Count
$headerVersion = ($records | Where-Object { $_.version } | Select-Object -First 1).version
$headerInterface = ($records | Where-Object { $_.interface } | Select-Object -First 1).interface

$installedVersion = $null
if ($file -match '(?i)^(.*\\_retail_)\\') {
    $toc = Join-Path $Matches[1] 'Interface\AddOns\WarbandMate\WarbandMate.toc'
    if (Test-Path $toc) {
        $tocLine = Select-String -Path $toc -Pattern '^##\s*Version:\s*(.+)$' | Select-Object -First 1
        if ($tocLine) { $installedVersion = $tocLine.Matches[0].Groups[1].Value.Trim() }
    }
}

Write-Output "WarbandMate runtime log - $entryCount entr$(if ($entryCount -eq 1) { 'y' } else { 'ies' })"
Write-Output "Source : $file"
Write-Output "Saved  : $($info.LastWriteTime.ToString('yyyy-MM-dd HH:mm:ss'))$staleNote"
if ($installedVersion) {
    Write-Output "Install: v$installedVersion"
}
if ($headerVersion -or $headerInterface) {
    Write-Output "Logged : v$headerVersion  Interface $headerInterface"
}
Write-Output ''

if ($entryCount -eq 0) {
    Write-Output 'No runtime errors recorded.'
    exit 0
}

$rank = 0
foreach ($record in $records) {
    $rank++
    $zone = if ($record.zone) { $record.zone } else { '?' }
    $combat = if ($record.inCombat) { 'combat' } else { 'out-of-combat' }
    Write-Output ("#{0}  {1}  [{2}]  zone={3}  {4}" -f $rank, (Format-Time $record.time), $record.label, $zone, $combat)
    Write-Output ("    {0}" -f $record.message)
    if ($Full) {
        if ($record.stack) {
            foreach ($line in ($record.stack -split "`r?`n")) {
                if ($line.Trim()) { Write-Output "      $line" }
            }
        }
    } else {
        $frame = Format-FirstFrame $record.stack
        if ($frame) { Write-Output "    at $frame" }
    }
    Write-Output ''
}

$groups = $records | Group-Object { "$($_.label) | $($_.message)" } | Where-Object { $_.Count -gt 1 } | Sort-Object Count -Descending
if ($groups) {
    Write-Output 'Repeated:'
    foreach ($group in $groups) {
        Write-Output ("  x{0}  {1}" -f $group.Count, $group.Name)
    }
}
