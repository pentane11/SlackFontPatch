# ============================================================
# build/Build-Exe.ps1
#   Compile Apply-SlackFonts.ps1 and Restore-SlackFonts.ps1
#   to standalone .exe files using PS2EXE.
#
#   Usage (locally):
#     PowerShell -ExecutionPolicy Bypass -File .\build\Build-Exe.ps1
#
#   The CI workflow (.github/workflows/release.yml) calls this
#   on tag push and attaches the output to a GitHub Release.
# ============================================================

[CmdletBinding()]
param(
    [string]$Version = '0.3.0'
)

$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path $PSScriptRoot -Parent
$outDir   = Join-Path $PSScriptRoot 'output'
New-Item -ItemType Directory -Force -Path $outDir | Out-Null

# --- Install PS2EXE if missing ---
if (-not (Get-Module -ListAvailable -Name ps2exe)) {
    Write-Host "Installing PS2EXE from PSGallery..."
    Set-PSRepository -Name PSGallery -InstallationPolicy Trusted -ErrorAction SilentlyContinue
    Install-Module -Name ps2exe -Scope CurrentUser -Force -AllowClobber
}
Import-Module ps2exe -Force

# --- Build helper ---
function Build-One {
    param(
        [string]$InputPs1,
        [string]$OutputExe,
        [string]$Title,
        [string]$Description,
        [switch]$NeedsGui
    )
    Write-Host "==> $OutputExe"
    $args = @{
        InputFile   = $InputPs1
        OutputFile  = $OutputExe
        Title       = $Title
        Description = $Description
        Company     = 'SlackFontPatch contributors'
        Product     = 'SlackFontPatch'
        Version     = $Version
        Copyright   = "MIT License"
    }
    # GUI scripts need STA threading for WinForms
    if ($NeedsGui) { $args.STA = $true }
    Invoke-PS2EXE @args
}

Build-One `
    -InputPs1     (Join-Path $repoRoot 'Apply-SlackFonts.ps1') `
    -OutputExe    (Join-Path $outDir   'Apply-SlackFonts.exe') `
    -Title        'SlackFontPatch - Apply' `
    -Description  'Patch Slack desktop with custom Latin/Japanese fonts' `
    -NeedsGui

Build-One `
    -InputPs1     (Join-Path $repoRoot 'Restore-SlackFonts.ps1') `
    -OutputExe    (Join-Path $outDir   'Restore-SlackFonts.exe') `
    -Title        'SlackFontPatch - Restore' `
    -Description  'Restore Slack desktop to original fonts'

# --- Also bundle an exe-only ZIP for Releases ---
$exeZip = Join-Path $outDir 'SlackFontPatch-exe.zip'
if (Test-Path $exeZip) { Remove-Item $exeZip -Force }

$stage = Join-Path $outDir '_stage_exe'
if (Test-Path $stage) { Remove-Item $stage -Recurse -Force }
New-Item -ItemType Directory -Path $stage | Out-Null

Copy-Item (Join-Path $outDir   'Apply-SlackFonts.exe')   $stage
Copy-Item (Join-Path $outDir   'Restore-SlackFonts.exe') $stage
Copy-Item (Join-Path $repoRoot 'README.md')              $stage
Copy-Item (Join-Path $repoRoot 'LICENSE')                $stage
Copy-Item (Join-Path $repoRoot 'CHANGELOG.md')           $stage

Compress-Archive -Path (Join-Path $stage '*') -DestinationPath $exeZip -Force
Remove-Item $stage -Recurse -Force

# --- And a source ZIP (for users who prefer the .ps1 files) ---
$srcZip = Join-Path $outDir 'SlackFontPatch-source.zip'
if (Test-Path $srcZip) { Remove-Item $srcZip -Force }

$stage = Join-Path $outDir '_stage_src'
if (Test-Path $stage) { Remove-Item $stage -Recurse -Force }
$stageRoot = Join-Path $stage 'SlackFontPatch'
New-Item -ItemType Directory -Path $stageRoot | Out-Null

Get-ChildItem $repoRoot -Force | Where-Object {
    $_.Name -notin @('build', '.git', '.gitignore') -and -not $_.Name.StartsWith('.')
} | ForEach-Object { Copy-Item $_.FullName $stageRoot -Recurse -Force }
Copy-Item (Join-Path $repoRoot '.gitignore') $stageRoot -Force
# Include .github too:
$gh = Join-Path $repoRoot '.github'
if (Test-Path $gh) { Copy-Item $gh $stageRoot -Recurse -Force }

Compress-Archive -Path $stageRoot -DestinationPath $srcZip -Force
Remove-Item $stage -Recurse -Force

# --- Optionally build the Inno Setup installer ---
$iss = Join-Path $repoRoot 'installer\SlackFontPatch.iss'
$isccCandidates = @(
    "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe",
    "$env:ProgramFiles\Inno Setup 6\ISCC.exe"
)
$iscc = $isccCandidates | Where-Object { Test-Path $_ } | Select-Object -First 1
if ($iscc -and (Test-Path $iss)) {
    Write-Host "==> Building installer with Inno Setup"
    & $iscc "/Q" "/DAppVersion=$Version" "/DSourceDir=$outDir" $iss
} else {
    Write-Host "(Inno Setup not found — skipping installer build. Install from https://jrsoftware.org/isinfo.php to enable.)" -ForegroundColor Yellow
}

Write-Host ""
Write-Host "==========================================" -ForegroundColor Green
Write-Host " Build complete."                            -ForegroundColor Green
Write-Host "==========================================" -ForegroundColor Green
Get-ChildItem $outDir -File |
  Select-Object Name, @{n='Size (KB)';e={[math]::Round($_.Length/1KB,1)}} |
  Format-Table -AutoSize
