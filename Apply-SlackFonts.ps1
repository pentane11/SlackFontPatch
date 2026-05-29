# ============================================================
# Apply-SlackFonts.ps1   v0.5.0
#
#   Cross-platform font customizer for the Slack desktop client.
#   Supports Windows (standalone installer), macOS, and Linux.
#
#   * Pure PowerShell — no Node.js / npm / npx required.
#   * Splits Latin / Japanese / monospace fonts via @font-face +
#     unicode-range, with independent weights for bold.
#   * Reads/writes settings from slackfonts.config.json next to
#     this script (or .exe). On first run a small GUI lets you
#     pick fonts (Windows only); subsequent runs reuse settings.
#
#   Usage:
#     # Windows: double-click Apply.bat or Apply-SlackFonts.exe.
#     # macOS / Linux: run Apply.sh (requires PowerShell 7 / pwsh).
#     # From a shell:
#     pwsh -ExecutionPolicy Bypass -File ./Apply-SlackFonts.ps1
#     pwsh -File ./Apply-SlackFonts.ps1 -NoUi
#     pwsh -File ./Apply-SlackFonts.ps1 -LatinFont 'Inter'
#
#   Project: https://github.com/maedayoshiaki/SlackFontPatch
#   License: MIT
# ============================================================

param(
    [string]$LatinFont,
    [string]$LatinBoldFont,
    [string]$JapaneseFont,
    [string]$JapaneseBoldFont,
    [string]$MonoFont,
    [switch]$Force,
    [switch]$NoUi,
    [string]$ConfigPath
)

$ErrorActionPreference = 'Stop'

# ---------- Console output helpers ----------
function Write-Step([string]$msg)  { Write-Host "==> $msg" -ForegroundColor Cyan }
function Write-Ok([string]$msg)    { Write-Host "  OK $msg" -ForegroundColor Green }
function Write-Warn2([string]$msg) { Write-Host "  !! $msg" -ForegroundColor Yellow }

# ---------- Resolve where we live (works both as .ps1 and .exe) ----------
function Get-AppDir {
    if ([System.Reflection.Assembly]::GetEntryAssembly()) {
        $loc = [System.Reflection.Assembly]::GetEntryAssembly().Location
        if ($loc) { return [System.IO.Path]::GetDirectoryName($loc) }
    }
    if ($PSScriptRoot) { return $PSScriptRoot }
    return (Get-Location).Path
}

$AppDir = Get-AppDir
if (-not $ConfigPath) {
    $ConfigPath = Join-Path $AppDir 'slackfonts.config.json'
}

# ---------- Default font set ----------
# Latin: Times New Roman (regular + bold).
# Japanese: UD Digi Kyokasho NP (textbook-style typeface bundled with
# Windows 10/11). The -R suffix denotes the regular weight; -B denotes bold.
$Defaults = @{
    LatinFont        = 'Times New Roman'
    LatinBoldFont    = 'Times New Roman'
    JapaneseFont     = 'UD Digi Kyokasho NP-R'
    JapaneseBoldFont = 'UD Digi Kyokasho NP-B'
    MonoFont         = 'Consolas'
}

# ---------- Config load/save ----------
function Load-Config([string]$path) {
    if (-not (Test-Path $path)) { return $null }
    try {
        $raw = Get-Content $path -Raw -Encoding UTF8
        $obj = $raw | ConvertFrom-Json
        $h = @{}
        foreach ($k in $Defaults.Keys) {
            if ($obj.PSObject.Properties[$k] -and $obj.$k) { $h[$k] = [string]$obj.$k }
        }
        return $h
    } catch {
        Write-Warn2 "Could not read config at $path : $($_.Exception.Message)"
        return $null
    }
}

function Save-Config([string]$path, [hashtable]$cfg) {
    $cfg | ConvertTo-Json | Set-Content -Path $path -Encoding UTF8
}

# ---------- WinForms font picker GUI ----------
function Show-FontPickerGui {
    param([hashtable]$Initial, [bool]$ForceCheckedInitial)
    Add-Type -AssemblyName System.Windows.Forms | Out-Null
    Add-Type -AssemblyName System.Drawing       | Out-Null
    [System.Windows.Forms.Application]::EnableVisualStyles()

    $form = New-Object System.Windows.Forms.Form
    $form.Text = 'SlackFontPatch v0.4.0'
    $form.ClientSize = New-Object System.Drawing.Size(540, 520)
    $form.StartPosition = 'CenterScreen'
    $form.FormBorderStyle = 'FixedDialog'
    $form.MaximizeBox = $false
    $form.MinimizeBox = $false
    $form.Font = New-Object System.Drawing.Font('Segoe UI', 9)

    $y = 18

    $title = New-Object System.Windows.Forms.Label
    $title.Text = 'Pick fonts for Slack'
    $title.Location = New-Object System.Drawing.Point(20, $y)
    $title.Size     = New-Object System.Drawing.Size(500, 24)
    $title.Font     = New-Object System.Drawing.Font('Segoe UI', 13, [System.Drawing.FontStyle]::Bold)
    $form.Controls.Add($title)
    $y += 30

    $subtitle = New-Object System.Windows.Forms.Label
    $subtitle.Text = 'Latin / Japanese / Code blocks can each use a different family. Bold variants are independent.'
    $subtitle.Location = New-Object System.Drawing.Point(20, $y)
    $subtitle.Size     = New-Object System.Drawing.Size(500, 32)
    $subtitle.ForeColor = [System.Drawing.Color]::DimGray
    $form.Controls.Add($subtitle)
    $y += 40

    $allFontNames = [System.Drawing.FontFamily]::Families | ForEach-Object { $_.Name }
    $combos = @{}

    $fieldDefs = @(
        @{ Key='LatinFont';        Caption='English (regular):';  Default=$Initial.LatinFont }
        @{ Key='LatinBoldFont';    Caption='English (bold):';     Default=$Initial.LatinBoldFont }
        @{ Key='JapaneseFont';     Caption='Japanese (regular):'; Default=$Initial.JapaneseFont }
        @{ Key='JapaneseBoldFont'; Caption='Japanese (bold):';    Default=$Initial.JapaneseBoldFont }
        @{ Key='MonoFont';         Caption='Code / monospace:';   Default=$Initial.MonoFont }
    )

    foreach ($f in $fieldDefs) {
        $lbl = New-Object System.Windows.Forms.Label
        $lbl.Text = $f.Caption
        $lbl.Location = New-Object System.Drawing.Point(20, $y)
        $lbl.Size     = New-Object System.Drawing.Size(170, 22)
        $lbl.TextAlign = 'MiddleLeft'
        $form.Controls.Add($lbl)

        $cb = New-Object System.Windows.Forms.ComboBox
        $cb.Location = New-Object System.Drawing.Point(195, $y)
        $cb.Size     = New-Object System.Drawing.Size(325, 22)
        $cb.DropDownStyle = 'DropDown'
        $cb.AutoCompleteMode = 'SuggestAppend'
        $cb.AutoCompleteSource = 'ListItems'
        $cb.Items.AddRange($allFontNames)
        $cb.Text = $f.Default
        $form.Controls.Add($cb)
        $combos[$f.Key] = $cb
        $y += 32
    }

    $y += 8
    $previewLabel = New-Object System.Windows.Forms.Label
    $previewLabel.Text = 'Preview:'
    $previewLabel.Location = New-Object System.Drawing.Point(20, $y)
    $previewLabel.Size     = New-Object System.Drawing.Size(120, 20)
    $form.Controls.Add($previewLabel)
    $y += 22

    $previewPanel = New-Object System.Windows.Forms.Panel
    $previewPanel.Location = New-Object System.Drawing.Point(20, $y)
    $previewPanel.Size     = New-Object System.Drawing.Size(500, 130)
    $previewPanel.BorderStyle = 'FixedSingle'
    $previewPanel.BackColor = [System.Drawing.Color]::White
    $form.Controls.Add($previewPanel)

    $previewLines = @(
        @{ Top=  4; Text='The quick brown fox jumps over the lazy dog 0123';  ComboKey='LatinFont';        Bold=$false }
        @{ Top= 28; Text='BOLD: The quick brown fox jumps 0123';              ComboKey='LatinBoldFont';    Bold=$true  }
        @{ Top= 52; Text='いろはにほへと ちりぬるを わかよたれそ 漢字混じり 0123'; ComboKey='JapaneseFont';     Bold=$false }
        @{ Top= 76; Text='太字: いろはにほへと 漢字混じり';                    ComboKey='JapaneseBoldFont'; Bold=$true  }
        @{ Top=100; Text='code: const x = 42;  // モノスペース';              ComboKey='MonoFont';         Bold=$false }
    )

    $previewLabels = @{}
    foreach ($pl in $previewLines) {
        $l = New-Object System.Windows.Forms.Label
        $l.Text = $pl.Text
        $l.Location = New-Object System.Drawing.Point(8, $pl.Top)
        $l.Size     = New-Object System.Drawing.Size(484, 24)
        $l.AutoEllipsis = $true
        $previewPanel.Controls.Add($l)
        $previewLabels[$pl.ComboKey] = @{ Label=$l; Bold=$pl.Bold }
    }

    $updatePreview = {
        foreach ($k in $previewLabels.Keys) {
            try {
                $entry = $previewLabels[$k]
                $name  = $combos[$k].Text
                if (-not $name) { continue }
                $style = if ($entry.Bold) { [System.Drawing.FontStyle]::Bold } else { [System.Drawing.FontStyle]::Regular }
                $size  = if ($k -eq 'MonoFont') { 10 } else { 11 }
                $entry.Label.Font = New-Object System.Drawing.Font($name, $size, $style)
            } catch {}
        }
    }
    & $updatePreview
    foreach ($cb in $combos.Values) {
        $cb.Add_TextChanged($updatePreview)
        $cb.Add_SelectedIndexChanged($updatePreview)
    }

    $y += 140
    $chkForce = New-Object System.Windows.Forms.CheckBox
    $chkForce.Text = 'Re-apply even if already patched (Force)'
    $chkForce.Location = New-Object System.Drawing.Point(20, $y)
    $chkForce.Size     = New-Object System.Drawing.Size(320, 22)
    $chkForce.Checked = $ForceCheckedInitial
    $form.Controls.Add($chkForce)

    $btnApply = New-Object System.Windows.Forms.Button
    $btnApply.Text = 'Apply'
    $btnApply.Size = New-Object System.Drawing.Size(95, 32)
    $btnApply.Location = New-Object System.Drawing.Point(330, ($y - 5))
    $btnApply.DialogResult = 'OK'
    $form.Controls.Add($btnApply)
    $form.AcceptButton = $btnApply

    $btnCancel = New-Object System.Windows.Forms.Button
    $btnCancel.Text = 'Cancel'
    $btnCancel.Size = New-Object System.Drawing.Size(95, 32)
    $btnCancel.Location = New-Object System.Drawing.Point(430, ($y - 5))
    $btnCancel.DialogResult = 'Cancel'
    $form.Controls.Add($btnCancel)
    $form.CancelButton = $btnCancel

    $result = $form.ShowDialog()
    if ($result -ne [System.Windows.Forms.DialogResult]::OK) { return $null }
    return @{
        Config = @{
            LatinFont        = $combos.LatinFont.Text
            LatinBoldFont    = $combos.LatinBoldFont.Text
            JapaneseFont     = $combos.JapaneseFont.Text
            JapaneseBoldFont = $combos.JapaneseBoldFont.Text
            MonoFont         = $combos.MonoFont.Text
        }
        Force = [bool]$chkForce.Checked
    }
}

# ---------- Pure-PS fuse flipper (Electron @electron/fuses replacement) ----------
function Disable-AsarIntegrityFuse {
    param([string]$ExePath)
    # Wire format: 32-byte sentinel + 1 version + 1 fuse count + N fuse bytes.
    # Fuse states: '0'(0x30)=disabled '1'(0x31)=enabled 'r'(0x72)=removed 'i'(0x69)=inherit
    # Target: index 4 = EnableEmbeddedAsarIntegrityValidation.
    $sentinel = [System.Text.Encoding]::ASCII.GetBytes('dL7pKGdnNz796PbbjQWNKmHXBZaB9tsX')
    $bytes = [System.IO.File]::ReadAllBytes($ExePath)
    $found = -1
    $max = $bytes.Length - $sentinel.Length
    for ($i = 0; $i -le $max; $i++) {
        $match = $true
        for ($j = 0; $j -lt $sentinel.Length; $j++) {
            if ($bytes[$i+$j] -ne $sentinel[$j]) { $match = $false; break }
        }
        if ($match) { $found = $i; break }
    }
    if ($found -lt 0) { throw "Could not locate Electron fuse sentinel in $ExePath" }
    $fuseIndex = 4
    $offset = $found + $sentinel.Length + 2 + $fuseIndex
    $cur = $bytes[$offset]
    if ($cur -eq 0x30) { Write-Ok 'Fuse already disabled.'; return }
    if ($cur -ne 0x31 -and $cur -ne 0x69) {
        Write-Warn2 ("Unexpected fuse state byte 0x{0:X2} — proceeding anyway." -f $cur)
    }
    $bytes[$offset] = 0x30
    [System.IO.File]::WriteAllBytes($ExePath, $bytes)
    Write-Ok 'EnableEmbeddedAsarIntegrityValidation disabled.'
}

# ---------- Pure-PS asar in-place append patcher ----------
function Add-BytesToAsarFile {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [string]$AsarPath,
        [Parameter(Mandatory)] [string]$FilePathInAsar,  # forward slashes
        [Parameter(Mandatory)] [byte[]]$BytesToAppend
    )
    $orig = [System.IO.File]::ReadAllBytes($AsarPath)
    $ms = New-Object System.IO.MemoryStream(,$orig)
    $br = New-Object System.IO.BinaryReader($ms)

    # Asar header is two nested Chromium pickles:
    #   [u32:4] [u32:innerPickleTotalSize]
    #   [u32:innerPayloadSize] [u32:jsonStringLen] [json bytes] [padding to 4]
    $outerMarker = $br.ReadUInt32()
    if ($outerMarker -ne 4) { throw "Asar outer marker is $outerMarker (expected 4)" }
    $innerTotalSize  = $br.ReadUInt32()
    $innerPayloadLen = $br.ReadUInt32()
    $stringLen       = $br.ReadUInt32()
    $jsonBytes = $br.ReadBytes($stringLen)
    $headerJson = [System.Text.Encoding]::UTF8.GetString($jsonBytes)
    $header = $headerJson | ConvertFrom-Json
    $dataStart = 8 + $innerTotalSize
    $br.Dispose(); $ms.Dispose()

    # Walk to target node
    $node = $header
    foreach ($seg in $FilePathInAsar.Split('/')) {
        if (-not $node.files) { throw "Path traversal stopped at '$seg' (not a directory)" }
        if (-not $node.files.PSObject.Properties[$seg]) { throw "File '$FilePathInAsar' not in asar" }
        $node = $node.files.$seg
    }
    if ($node.unpacked) { throw "Refusing to patch an unpacked file: $FilePathInAsar" }
    if (-not $node.offset) { throw "Target is not a regular file: $FilePathInAsar" }

    $targetOffset = [int64]$node.offset
    $targetSize   = [int64]$node.size
    $appendSize   = [int64]$BytesToAppend.Length

    # Shift offsets of files that live AFTER the target's data block
    $threshold = $targetOffset + $targetSize
    function _ShiftOffsets {
        param($n, [int64]$threshold, [int64]$shift)
        if ($n.files) {
            foreach ($name in $n.files.PSObject.Properties.Name) {
                _ShiftOffsets $n.files.$name $threshold $shift
            }
        }
        if ($n.offset -and -not $n.unpacked) {
            $o = [int64]$n.offset
            if ($o -ge $threshold) { $n.offset = ($o + $shift).ToString() }
        }
    }
    _ShiftOffsets $header $threshold $appendSize
    $node.size = $targetSize + $appendSize

    # Re-serialize JSON header
    $newJson = $header | ConvertTo-Json -Depth 100 -Compress
    $newJsonBytes = [System.Text.Encoding]::UTF8.GetBytes($newJson)
    $newStringLen = $newJsonBytes.Length
    $payloadUnaligned = 4 + $newStringLen
    $padding = ((4 - ($payloadUnaligned % 4)) % 4)
    $newPayloadSize  = $payloadUnaligned + $padding
    $newInnerTotalSize = 4 + $newPayloadSize  # inner pickle on disk

    # Build new header bytes
    $headerBytes = New-Object byte[] (8 + $newInnerTotalSize)
    [BitConverter]::GetBytes([uint32]4).CopyTo($headerBytes, 0)
    [BitConverter]::GetBytes([uint32]$newInnerTotalSize).CopyTo($headerBytes, 4)
    [BitConverter]::GetBytes([uint32]$newPayloadSize).CopyTo($headerBytes, 8)
    [BitConverter]::GetBytes([uint32]$newStringLen).CopyTo($headerBytes, 12)
    [Array]::Copy($newJsonBytes, 0, $headerBytes, 16, $newStringLen)
    # padding bytes are already 0

    # Splice data
    $oldDataLen = $orig.Length - $dataStart
    $insertionAt = $targetOffset + $targetSize  # within data block
    $newDataLen = $oldDataLen + $appendSize
    $newDataBytes = New-Object byte[] $newDataLen
    [Array]::Copy($orig, $dataStart, $newDataBytes, 0, $insertionAt)
    [Array]::Copy($BytesToAppend, 0, $newDataBytes, $insertionAt, $appendSize)
    [Array]::Copy($orig, $dataStart + $insertionAt, $newDataBytes, $insertionAt + $appendSize, $oldDataLen - $insertionAt)

    $final = New-Object byte[] ($headerBytes.Length + $newDataLen)
    [Array]::Copy($headerBytes, 0, $final, 0, $headerBytes.Length)
    [Array]::Copy($newDataBytes, 0, $final, $headerBytes.Length, $newDataLen)
    [System.IO.File]::WriteAllBytes($AsarPath, $final)
}

# ---------- OS detection (PowerShell 5.1 lacks $IsWindows; default to Windows) ----------
$Script:RunningOnWindows = $true
$Script:RunningOnMacOS   = $false
$Script:RunningOnLinux   = $false
if ($PSVersionTable.PSVersion.Major -ge 6) {
    $Script:RunningOnWindows = [bool]$IsWindows
    $Script:RunningOnMacOS   = [bool]$IsMacOS
    $Script:RunningOnLinux   = [bool]$IsLinux
}

# ---------- Slack lookup (per-OS) ----------
function Find-SlackInstall {
    # Returns hashtable: @{ Label; AsarPath; FuseExePath; Root; PatchedFlag }
    if ($Script:RunningOnWindows) {
        $root = Join-Path $env:LOCALAPPDATA 'slack'
        if (-not (Test-Path $root)) {
            throw "Slack install directory not found at $root. Install Slack from https://slack.com/downloads/windows (standalone installer, not the Microsoft Store package)."
        }
        $latest = Get-ChildItem $root -Directory -Filter 'app-*' |
                  Sort-Object { [version]($_.Name -replace '^app-','') } -Descending |
                  Select-Object -First 1
        if (-not $latest) { throw "No app-<version> folder found under $root." }
        return @{
            Label       = $latest.Name
            AsarPath    = Join-Path $latest.FullName 'resources\app.asar'
            FuseExePath = Join-Path $latest.FullName 'slack.exe'
            PatchedFlag = Join-Path $latest.FullName '.slack-font-patched'
            StartCmd    = (Join-Path $env:LOCALAPPDATA 'slack\slack.exe')
        }
    }
    if ($Script:RunningOnMacOS) {
        $app = '/Applications/Slack.app'
        if (-not (Test-Path $app)) { throw "Slack.app not found in /Applications. Install Slack from https://slack.com/downloads/mac." }
        return @{
            Label       = 'Slack.app'
            AsarPath    = "$app/Contents/Resources/app.asar"
            FuseExePath = "$app/Contents/MacOS/Slack"
            PatchedFlag = "$app/Contents/.slack-font-patched"
            StartCmd    = "open `"$app`""
        }
    }
    if ($Script:RunningOnLinux) {
        $candidates = @(
            '/usr/lib/slack',
            '/opt/slack',
            '/snap/slack/current/usr/lib/slack'
        )
        foreach ($c in $candidates) {
            $asar = Join-Path $c 'resources/app.asar'
            if (Test-Path $asar) {
                return @{
                    Label       = "slack ($c)"
                    AsarPath    = $asar
                    FuseExePath = Join-Path $c 'slack'
                    PatchedFlag = Join-Path $c '.slack-font-patched'
                    StartCmd    = (Join-Path $c 'slack')
                }
            }
        }
        throw "Slack not found in any standard Linux location ($($candidates -join ', '))."
    }
    throw "Unsupported operating system."
}

function Assert-NotRunning {
    if (Get-Process slack -ErrorAction SilentlyContinue) {
        Write-Step "Stopping running Slack..."
        Get-Process slack -ErrorAction SilentlyContinue | Stop-Process -Force
        Start-Sleep -Seconds 2
    }
}

# ---------- CSS inject snippet generator ----------
function ConvertTo-CssLocal([string]$name) {
    $b = New-Object System.Text.StringBuilder
    foreach ($ch in $name.ToCharArray()) {
        $c = [int][char]$ch
        if ($c -ge 0x80) { [void]$b.AppendFormat('\\{0:X4}', $c) } else { [void]$b.Append($ch) }
    }
    $b.ToString()
}

function Build-InjectJs([hashtable]$Cfg) {
    # Many Japanese fonts are registered on Japanese Windows with their Japanese
    # name rather than their English name. local() lookups must match exactly,
    # so we try both the English family name and its Japanese equivalent.
    $JpNameMap = @{
        'Yu Gothic'              = '游ゴシック'
        'Yu Gothic UI'           = '游ゴシック'
        'Yu Mincho'              = '游明朝'
        'Meiryo'                 = 'メイリオ'
        'Meiryo UI'              = 'メイリオ'
        'BIZ UDPGothic'          = 'BIZ UDPゴシック'
        'BIZ UDGothic'           = 'BIZ UDゴシック'
        'BIZ UDPMincho'          = 'BIZ UDP明朝'
        'BIZ UDMincho'           = 'BIZ UD明朝'
        'MS Gothic'              = 'ＭＳ ゴシック'
        'MS PGothic'             = 'ＭＳ Ｐゴシック'
        'MS Mincho'              = 'ＭＳ 明朝'
        'MS PMincho'             = 'ＭＳ Ｐ明朝'
        'UD Digi Kyokasho NP-R'  = 'UD デジタル 教科書体 NP-R'
        'UD Digi Kyokasho NP-B'  = 'UD デジタル 教科書体 NP-B'
        'UD Digi Kyokasho N-R'   = 'UD デジタル 教科書体 N-R'
        'UD Digi Kyokasho N-B'   = 'UD デジタル 教科書体 N-B'
        'UD Digi Kyokasho NK-R'  = 'UD デジタル 教科書体 NK-R'
        'UD Digi Kyokasho NK-B'  = 'UD デジタル 教科書体 NK-B'
    }

    function _LocalChain {
        param([string]$Name, [string]$Suffix)   # Suffix = 'Regular' or 'Bold'
        $names = New-Object System.Collections.Generic.List[string]
        # English variants
        $nospace = ($Name -replace ' ', '')
        [void]$names.Add("$Name $Suffix")          # Yu Gothic Bold
        [void]$names.Add("$nospace-$Suffix")       # YuGothic-Bold (PostScript)
        [void]$names.Add($Name)                    # Yu Gothic
        # Japanese variants (if known)
        $jpName = $script:JpNameMap[$Name]
        if ($jpName) {
            [void]$names.Add("$jpName $Suffix")    # 游ゴシック Bold
            [void]$names.Add($jpName)              # 游ゴシック
        }
        # De-dup, preserve order
        $seen = @{}
        $deduped = $names | Where-Object { $_ -and -not $seen.ContainsKey($_) -and ($seen[$_] = $true) }
        return ($deduped | ForEach-Object { "local('$(ConvertTo-CssLocal $_)')" }) -join ', '
    }

    $script:JpNameMap = $JpNameMap

    $latinRange = "U+0000-007F, U+0080-00FF, U+0100-017F, U+0180-024F, U+2000-206F, U+2070-209F, U+20A0-20CF, U+2100-214F"
    $jpRange    = "U+3000-303F, U+3040-309F, U+30A0-30FF, U+31F0-31FF, U+FF00-FFEF, U+4E00-9FFF, U+3400-4DBF, U+20000-2A6DF"

    $latinReg  = _LocalChain $Cfg.LatinFont        'Regular'
    $latinBold = _LocalChain $Cfg.LatinBoldFont    'Bold'
    $jpReg     = _LocalChain $Cfg.JapaneseFont     'Regular'
    $jpBold    = _LocalChain $Cfg.JapaneseBoldFont 'Bold'

    $monoBare = ConvertTo-CssLocal $Cfg.MonoFont
    $LBare    = ConvertTo-CssLocal $Cfg.LatinFont
    $JBare    = ConvertTo-CssLocal $Cfg.JapaneseFont
    $JBBare   = ConvertTo-CssLocal $Cfg.JapaneseBoldFont
@"
/* generated by SlackFontPatch */
document.addEventListener('DOMContentLoaded', function () {
  var css = [
    "@font-face { font-family: 'SlackMixed'; src: $latinReg;  font-weight: normal; unicode-range: $latinRange; }",
    "@font-face { font-family: 'SlackMixed'; src: $latinBold; font-weight: bold;   unicode-range: $latinRange; }",
    "@font-face { font-family: 'SlackMixed'; src: $jpReg;     font-weight: normal; unicode-range: $jpRange; }",
    "@font-face { font-family: 'SlackMixed'; src: $jpBold;    font-weight: bold;   unicode-range: $jpRange; }",
    "body, html, * { font-family: 'SlackMixed', '$LBare', '$JBare', sans-serif !important; }",
    /* Belt-and-suspenders: explicitly target Slack's bold elements with the bold JP family. */
    "strong, b, .c-mrkdwn__bold, [data-stringify-type=\"bold\"] { font-family: 'SlackMixed', '$LBare', '$JBBare', sans-serif !important; font-weight: bold !important; }",
    "code, pre, .c-mrkdwn__pre, .c-mrkdwn__code, [data-qa=\"mrkdwn-text\"] code { font-family: '$monoBare', '$JBare', monospace !important; }"
  ].join('\n');
  var s = document.createElement('style'); s.id = 'slack-font-patch'; s.textContent = css;
  document.head.appendChild(s);
  if (typeof console !== 'undefined' && console.log) console.log('SlackFontPatch: CSS injected.');
});
"@
}

# ============================================================
# Main
# ============================================================

# Resolve configuration: defaults < config file < CLI args
$cfg = @{}
foreach ($k in $Defaults.Keys) { $cfg[$k] = $Defaults[$k] }
$loaded = Load-Config $ConfigPath
if ($loaded) {
    foreach ($k in $loaded.Keys) { $cfg[$k] = $loaded[$k] }
    Write-Ok "Loaded config: $ConfigPath"
}
foreach ($key in @('LatinFont','LatinBoldFont','JapaneseFont','JapaneseBoldFont','MonoFont')) {
    $v = Get-Variable -Name $key -ValueOnly -ErrorAction SilentlyContinue
    if ($v) { $cfg[$key] = $v }
}
$force = [bool]$Force

# Show GUI unless suppressed (Windows only — other platforms use CLI/config)
if (-not $NoUi -and $Script:RunningOnWindows) {
    $gui = Show-FontPickerGui -Initial $cfg -ForceCheckedInitial $force
    if (-not $gui) { Write-Host 'Cancelled.' -ForegroundColor Yellow; return }
    $cfg   = $gui.Config
    $force = $gui.Force
    Save-Config $ConfigPath $cfg
    Write-Ok "Saved config: $ConfigPath"
} elseif (-not $NoUi -and -not $Script:RunningOnWindows) {
    Write-Warn2 "GUI is Windows-only on this build; using config/CLI values."
}

# Sanity: target Slack
$slack = Find-SlackInstall
Write-Step "Target: $($slack.Label)"

$asar    = $slack.AsarPath
$asarBak = "$asar.bak"
$res     = Split-Path $asar -Parent
$unp     = Join-Path $res 'app.asar.unpacked'
$unpBak  = "$unp.bak"
$flag    = $slack.PatchedFlag
$exe     = $slack.FuseExePath

if ((Test-Path $flag) -and -not $force) {
    Write-Ok "Already patched: $($slack.Label). Re-run with Force to re-apply."
    return
}

Assert-NotRunning

# 1) Flip Electron asar-integrity fuse
Write-Step 'Disabling Electron asar-integrity fuse'
Disable-AsarIntegrityFuse $exe

# 2) Backup originals (idempotent: keep oldest .bak as the pristine copy)
if (-not (Test-Path $asarBak)) {
    Write-Step "Backing up app.asar"
    Copy-Item $asar $asarBak -Force
    Write-Ok "Saved: $asarBak"
}
if ((Test-Path $unp) -and -not (Test-Path $unpBak)) {
    Write-Step "Backing up app.asar.unpacked"
    Copy-Item $unp $unpBak -Recurse -Force
    Write-Ok "Saved: $unpBak"
}

# 3) Start from pristine .bak so re-runs don't compound earlier injections
Copy-Item $asarBak $asar -Force

# 4) Decide which bundle file to patch
#    Older Slack: dist/ssb-interop.bundle.js, newer: dist/preload.bundle.js
function _FileExistsInAsar([string]$asarPath, [string]$inner) {
    $bytes = [System.IO.File]::ReadAllBytes($asarPath)
    $ms = New-Object System.IO.MemoryStream(,$bytes); $br = New-Object System.IO.BinaryReader($ms)
    $null = $br.ReadUInt32(); $null = $br.ReadUInt32(); $null = $br.ReadUInt32()
    $sl = $br.ReadUInt32()
    $j  = [System.Text.Encoding]::UTF8.GetString($br.ReadBytes($sl))
    $br.Dispose(); $ms.Dispose()
    $h = $j | ConvertFrom-Json
    $n = $h
    foreach ($s in $inner.Split('/')) {
        if (-not $n.files -or -not $n.files.PSObject.Properties[$s]) { return $false }
        $n = $n.files.$s
    }
    return $true
}

$candidates = @('dist/preload.bundle.js','dist/ssb-interop.bundle.js')
$target = $null
foreach ($c in $candidates) { if (_FileExistsInAsar $asar $c) { $target = $c; break } }
if (-not $target) { throw "Neither preload.bundle.js nor ssb-interop.bundle.js found in app.asar" }
Write-Ok "Inject target: $target"

# 5) Build CSS-inject JS and append to that file inside the asar (pure-PS)
$snippet = Build-InjectJs $cfg
$banner  = "`n/* ===== injected by SlackFontPatch ===== */`n"
$appendBytes = [System.Text.Encoding]::UTF8.GetBytes($banner + $snippet)

Write-Step "Patching app.asar (pure PowerShell, no Node.js)"
Add-BytesToAsarFile -AsarPath $asar -FilePathInAsar $target -BytesToAppend $appendBytes
Write-Ok ("Injected. Fonts: Latin={0}/{1}, JP={2}/{3}, Mono={4}" -f $cfg.LatinFont, $cfg.LatinBoldFont, $cfg.JapaneseFont, $cfg.JapaneseBoldFont, $cfg.MonoFont)

New-Item $flag -ItemType File -Force | Out-Null
Write-Host ""
Write-Host "==========================================" -ForegroundColor Green
Write-Host " Done. Patched $($slack.Label)."            -ForegroundColor Green
Write-Host " Launch Slack and verify."                   -ForegroundColor Green
Write-Host "==========================================" -ForegroundColor Green
