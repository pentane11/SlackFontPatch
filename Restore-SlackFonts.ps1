# ============================================================
# Restore-SlackFonts.ps1   v0.3.0
#   Rolls back any modification by Apply-SlackFonts.ps1
#   for the latest installed app-<version>.
#   Note: the Electron fuse flip is NOT restored (cosmetic only,
#   has no effect once asar is restored to original).
# ============================================================

param()

$ErrorActionPreference = 'Stop'

function Write-Step([string]$msg) { Write-Host "==> $msg" -ForegroundColor Cyan }
function Write-Ok([string]$msg)   { Write-Host "  OK $msg"  -ForegroundColor Green }

$root = Join-Path $env:LOCALAPPDATA 'slack'
if (-not (Test-Path $root)) { throw "Slack not installed under $root" }

$latest = Get-ChildItem $root -Directory -Filter 'app-*' |
          Sort-Object { [version]($_.Name -replace '^app-','') } -Descending |
          Select-Object -First 1
if (-not $latest) { throw "No app-<version> folder under $root" }

Write-Step "Target: $($latest.Name)"

if (Get-Process slack -ErrorAction SilentlyContinue) {
    Write-Step "Stopping running Slack..."
    Get-Process slack -ErrorAction SilentlyContinue | Stop-Process -Force
    Start-Sleep -Seconds 2
}

$res     = Join-Path $latest.FullName 'resources'
$asar    = Join-Path $res 'app.asar'
$asarBak = "$asar.bak"
$unp     = Join-Path $res 'app.asar.unpacked'
$unpBak  = "$unp.bak"
$work    = Join-Path $res 'app_work'
$flag    = Join-Path $latest.FullName '.slack-font-patched'

if (-not (Test-Path $asarBak)) {
    throw "Backup not found: $asarBak  (Nothing to restore.)"
}

Write-Step "Restoring app.asar"
Copy-Item $asarBak $asar -Force
Write-Ok "Restored."

if (Test-Path $unpBak) {
    Write-Step "Restoring app.asar.unpacked"
    if (Test-Path $unp) { Remove-Item $unp -Recurse -Force }
    Copy-Item $unpBak $unp -Recurse -Force
    Write-Ok "Restored."
}

Remove-Item $flag -Force -ErrorAction SilentlyContinue
if (Test-Path $work) { Remove-Item $work -Recurse -Force }

Write-Host ""
Write-Host "==========================================" -ForegroundColor Green
Write-Host " Restored. Original $($latest.Name) intact." -ForegroundColor Green
Write-Host "==========================================" -ForegroundColor Green
