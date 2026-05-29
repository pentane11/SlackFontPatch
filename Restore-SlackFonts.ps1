# ============================================================
# Restore-SlackFonts.ps1   v0.5.0
#   Reverts the modifications made by Apply-SlackFonts.ps1.
#   Cross-platform: Windows, macOS, and Linux.
#   The Electron fuse flip is not reversed: once the asar
#   contents match the embedded hash again, the fuse has no
#   observable effect.
# ============================================================

param()

$ErrorActionPreference = 'Stop'

function Write-Step([string]$msg) { Write-Host "==> $msg" -ForegroundColor Cyan }
function Write-Ok([string]$msg)   { Write-Host "  OK $msg" -ForegroundColor Green }

# OS detection
$onWindows = $true; $onMacOS = $false; $onLinux = $false
if ($PSVersionTable.PSVersion.Major -ge 6) {
    $onWindows = [bool]$IsWindows; $onMacOS = [bool]$IsMacOS; $onLinux = [bool]$IsLinux
}

function Find-SlackInstall {
    if ($onWindows) {
        $root = Join-Path $env:LOCALAPPDATA 'slack'
        if (-not (Test-Path $root)) { throw "Slack not installed under $root." }
        $latest = Get-ChildItem $root -Directory -Filter 'app-*' |
                  Sort-Object { [version]($_.Name -replace '^app-','') } -Descending |
                  Select-Object -First 1
        if (-not $latest) { throw "No app-<version> folder under $root." }
        return @{
            Label       = $latest.Name
            Resources   = Join-Path $latest.FullName 'resources'
            PatchedFlag = Join-Path $latest.FullName '.slack-font-patched'
        }
    }
    if ($onMacOS) {
        $app = '/Applications/Slack.app'
        if (-not (Test-Path $app)) { throw "Slack.app not found in /Applications." }
        return @{
            Label       = 'Slack.app'
            Resources   = "$app/Contents/Resources"
            PatchedFlag = "$app/Contents/.slack-font-patched"
        }
    }
    if ($onLinux) {
        foreach ($c in '/usr/lib/slack','/opt/slack','/snap/slack/current/usr/lib/slack') {
            if (Test-Path (Join-Path $c 'resources/app.asar')) {
                return @{
                    Label       = "slack ($c)"
                    Resources   = Join-Path $c 'resources'
                    PatchedFlag = Join-Path $c '.slack-font-patched'
                }
            }
        }
        throw "Slack not found on this Linux system."
    }
    throw "Unsupported operating system."
}

$slack = Find-SlackInstall
Write-Step "Target: $($slack.Label)"

if (Get-Process slack -ErrorAction SilentlyContinue) {
    Write-Step "Stopping Slack..."
    Get-Process slack -ErrorAction SilentlyContinue | Stop-Process -Force
    Start-Sleep -Seconds 2
}

$asar    = Join-Path $slack.Resources 'app.asar'
$asarBak = "$asar.bak"
$unp     = Join-Path $slack.Resources 'app.asar.unpacked'
$unpBak  = "$unp.bak"

if (-not (Test-Path $asarBak)) { throw "Backup not found: $asarBak. Nothing to restore." }

Write-Step "Restoring app.asar"
Copy-Item $asarBak $asar -Force
Write-Ok "Restored."

if (Test-Path $unpBak) {
    Write-Step "Restoring app.asar.unpacked"
    if (Test-Path $unp) { Remove-Item $unp -Recurse -Force }
    Copy-Item $unpBak $unp -Recurse -Force
    Write-Ok "Restored."
}

Remove-Item $slack.PatchedFlag -Force -ErrorAction SilentlyContinue

Write-Host ""
Write-Host "==========================================" -ForegroundColor Green
Write-Host " Restored. $($slack.Label) is back to its original state." -ForegroundColor Green
Write-Host "==========================================" -ForegroundColor Green
