# ============================================================
# Restore-SlackFonts.ps1   v0.6.0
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
            Bundle      = $app
            Framework   = "$app/Contents/Frameworks/Electron Framework.framework/Versions/A/Electron Framework"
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

# Restore every backed-up asar. Modern Slack splits the bundle per architecture
# (app-arm64.asar / app-x64.asar), so match on the *.asar.bak pattern rather
# than a single hard-coded app.asar.
$asarBaks = Get-ChildItem -Path $slack.Resources -Filter '*.asar.bak' -File -ErrorAction SilentlyContinue
if (-not $asarBaks) { throw "No *.asar.bak backups found under $($slack.Resources). Nothing to restore." }

foreach ($bak in $asarBaks) {
    $asar = $bak.FullName -replace '\.bak$',''
    Write-Step "Restoring $([System.IO.Path]::GetFileName($asar))"
    Copy-Item $bak.FullName $asar -Force
    Write-Ok "Restored."

    $unp    = "$asar.unpacked"
    $unpBak = "$unp.bak"
    if (Test-Path $unpBak) {
        Write-Step "Restoring $([System.IO.Path]::GetFileName($unp))"
        if (Test-Path $unp) { Remove-Item $unp -Recurse -Force }
        Copy-Item $unpBak $unp -Recurse -Force
        Write-Ok "Restored."
    }
}

# macOS: restore the Electron Framework binary (fuse flip) and re-sign ad-hoc so
# the bundle's signature seals the restored contents again.
if ($onMacOS) {
    $fwBak = "$($slack.Framework).bak"
    if (Test-Path $fwBak) {
        Write-Step "Restoring Electron Framework binary"
        Copy-Item $fwBak $slack.Framework -Force
        Write-Ok "Restored."
    }
    if ($slack.Bundle) {
        $plistBak = "$($slack.Bundle)/Contents/Info.plist.bak"
        if (Test-Path $plistBak) {
            Write-Step "Restoring Info.plist (asar-integrity hash)"
            Copy-Item $plistBak "$($slack.Bundle)/Contents/Info.plist" -Force
            Write-Ok "Restored."
        }
    }
    if ($slack.Bundle) {
        Write-Step "Re-signing Slack.app (ad-hoc)"
        & codesign --force --deep --sign - $slack.Bundle 2>&1 | Out-Null
        if ($LASTEXITCODE -ne 0) { Write-Host "  !! codesign exited with $LASTEXITCODE" -ForegroundColor Yellow }
        else { Write-Ok "Re-signed (ad-hoc)." }
    }
}

Remove-Item $slack.PatchedFlag -Force -ErrorAction SilentlyContinue

Write-Host ""
Write-Host "==========================================" -ForegroundColor Green
Write-Host " Restored. $($slack.Label) is back to its original state." -ForegroundColor Green
Write-Host "==========================================" -ForegroundColor Green
