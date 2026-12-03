<#
.SYNOPSIS
  Copies personal client data (map, ore veins, NEI, settings, server list) from an
  old GTNH Prism instance to a new one. Windows only.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File gtnh_migrate.ps1 -DryRun
  powershell -ExecutionPolicy Bypass -File gtnh_migrate.ps1
#>
param(
    [string]$Old = "$env:APPDATA\PrismLauncher\instances\GT_New_Horizons_2.8.4_Java_17-25",
    [string]$New = "$env:APPDATA\PrismLauncher\instances\GT_New_Horizons_2.9.2_Java_17-26",
    [switch]$DryRun
)
$ErrorActionPreference = 'Stop'

function Get-McDir([string]$inst) {
    foreach ($m in '.minecraft', 'minecraft') {
        $p = Join-Path $inst $m
        if (Test-Path $p) { return (Resolve-Path $p).Path }
    }
    if (Test-Path (Join-Path $inst 'mods')) { return (Resolve-Path $inst).Path }
    throw "No .minecraft folder found in '$inst'"
}

$src = Get-McDir $Old
$dst = Get-McDir $New
if ($src -eq $dst) { throw "Old and new are the same folder." }

# Refuse to run while Minecraft is running from either instance.
$running = Get-CimInstance Win32_Process -Filter "Name='java.exe' OR Name='javaw.exe'" |
    Where-Object { $_.CommandLine -and ($_.CommandLine -like "*$(Split-Path $Old -Leaf)*" -or $_.CommandLine -like "*$(Split-Path $New -Leaf)*") }
if ($running) {
    if ($DryRun) { Write-Warning "Minecraft is running. Close it before the real run." }
    else { throw "Minecraft is running from one of these instances. Close the game first." }
}

$stamp  = Get-Date -Format 'yyyyMMdd-HHmmss'
$backup = Join-Path $dst "migrate-backup-$stamp"
$mode   = if ($DryRun) { '[dry run] ' } else { '' }

Write-Host "${mode}From: $src"
Write-Host "${mode}To:   $dst"
Write-Host ""

# Back up whatever is at $dstPath (relative to .minecraft) before it gets touched.
function Backup-Path([string]$rel) {
    $p = Join-Path $dst $rel
    if (-not (Test-Path $p)) { return }
    $b = Join-Path $backup $rel
    Write-Host "  backup  $rel"
    if (-not $DryRun) {
        New-Item -ItemType Directory -Force (Split-Path $b) | Out-Null
        Copy-Item $p $b -Recurse -Force
    }
}

# Merge a folder: old files are copied in, overwriting same-named files. Files only in new are kept.
function Merge-Folder([string]$fromRel, [string]$toRel) {
    $from = Join-Path $src $fromRel
    if (-not (Test-Path $from)) { Write-Host "  skip    $fromRel (not in old instance)"; return }
    $n = (Get-ChildItem $from -Recurse -File | Measure-Object).Count
    Backup-Path $toRel
    Write-Host "  merge   $fromRel -> $toRel  ($n files)"
    if (-not $DryRun) {
        $to = Join-Path $dst $toRel
        New-Item -ItemType Directory -Force $to | Out-Null
        Get-ChildItem $from -Force | Copy-Item -Destination $to -Recurse -Force
    }
}

function Copy-File([string]$rel) {
    if (-not (Test-Path (Join-Path $src $rel))) { Write-Host "  skip    $rel (not in old instance)"; return }
    Backup-Path $rel
    Write-Host "  copy    $rel"
    if (-not $DryRun) { Copy-Item (Join-Path $src $rel) (Join-Path $dst $rel) -Force }
}

# --- JourneyMap: match server folders across the rename ------------------------
# JourneyMap's folder naming changed between versions (e.g. "ryetech~_~_<id>" -> "ryetech_<id>").
# Strip the "~_~" marker and match on what's left; otherwise keep the old name.
Write-Host "JourneyMap (map tiles + waypoints):"
$oldMp = Join-Path $src 'journeymap\data\mp'
$newMp = Join-Path $dst 'journeymap\data\mp'
if (Test-Path $oldMp) {
    $newNames = @()
    if (Test-Path $newMp) { $newNames = Get-ChildItem $newMp -Directory | ForEach-Object Name }
    foreach ($d in Get-ChildItem $oldMp -Directory) {
        $key    = $d.Name -replace '~_~', ''
        $target = $newNames | Where-Object { ($_ -replace '~_~', '') -eq $key } | Select-Object -First 1
        if (-not $target) { $target = $d.Name }
        Merge-Folder "journeymap\data\mp\$($d.Name)" "journeymap\data\mp\$target"
    }
} else { Write-Host "  skip    journeymap\data\mp (not in old instance)" }
if (Test-Path (Join-Path $src 'journeymap\data\sp')) { Merge-Folder 'journeymap\data\sp' 'journeymap\data\sp' }

Write-Host ""
Write-Host "VisualProspecting (ore veins):"
Merge-Folder 'visualprospecting' 'visualprospecting'

Write-Host ""
Write-Host "NEI, settings, server list, screenshots:"
Merge-Folder 'saves\NEI' 'saves\NEI'
Copy-File 'options.txt'
Copy-File 'servers.dat'
Merge-Folder 'screenshots' 'screenshots'

Write-Host ""
if ($DryRun) {
    Write-Host "Dry run only. Nothing was changed. Run again without -DryRun to copy."
} else {
    Write-Host "Done. Anything replaced was backed up to:"
    Write-Host "  $backup"
}
