# ============================================================
# Apply-SlackFonts.ps1   v0.6.0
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

# ---------- Hashing ----------
function Get-Sha256Hex([byte[]]$data) {
    return [System.Convert]::ToHexString([System.Security.Cryptography.SHA256]::HashData($data)).ToLowerInvariant()
}

# ---------- Resolve where we live (works both as .ps1 and .exe) ----------
function Get-AppDir {
    # When run as a .ps1 (incl. via the portable pwsh in .runtime/), prefer the
    # script's own directory. GetEntryAssembly().Location would otherwise point
    # at the pwsh host (.runtime/), causing slackfonts.config.json to be missed.
    if ($PSScriptRoot) { return $PSScriptRoot }
    if ([System.Reflection.Assembly]::GetEntryAssembly()) {
        $loc = [System.Reflection.Assembly]::GetEntryAssembly().Location
        if ($loc) { return [System.IO.Path]::GetDirectoryName($loc) }
    }
    return (Get-Location).Path
}

$AppDir = Get-AppDir
if (-not $ConfigPath) {
    $ConfigPath = Join-Path $AppDir 'slackfonts.config.json'
}

# ---------- OS detection (PowerShell 5.1 lacks $IsWindows; default to Windows) ----------
# Resolved early so the default font set below can be platform-appropriate.
$Script:RunningOnWindows = $true
$Script:RunningOnMacOS   = $false
$Script:RunningOnLinux   = $false
if ($PSVersionTable.PSVersion.Major -ge 6) {
    $Script:RunningOnWindows = [bool]$IsWindows
    $Script:RunningOnMacOS   = [bool]$IsMacOS
    $Script:RunningOnLinux   = [bool]$IsLinux
}

# ---------- Default font set (per-OS) ----------
# Latin defaults to Times New Roman, which ships on both Windows and macOS.
# The Japanese and monospace defaults name fonts preinstalled on each platform,
# so a first run with no slackfonts.config.json still resolves to real fonts:
#   * Windows -> BIZ UDP Mincho / Gothic + Consolas (bundled with Windows 10/11).
#   * macOS   -> Hiragino Mincho / Kaku Gothic + Menlo (bundled with macOS). On
#     current macOS these families register under their Japanese names, so they
#     are spelled that way here to match exactly.
# The pairing keeps a mincho body with a gothic bold for an even reading rhythm
# in mixed text. Override any field via slackfonts.config.json.
if ($Script:RunningOnMacOS) {
    $Defaults = @{
        LatinFont        = 'Times New Roman'
        LatinBoldFont    = 'Times New Roman'
        JapaneseFont     = 'ヒラギノ明朝 ProN'   # Hiragino Mincho ProN
        JapaneseBoldFont = 'ヒラギノ角ゴシック'    # Hiragino Kaku Gothic
        MonoFont         = 'Menlo'
    }
} else {
    $Defaults = @{
        LatinFont        = 'Times New Roman'
        LatinBoldFont    = 'Times New Roman'
        JapaneseFont     = 'BIZ UDPMincho'
        JapaneseBoldFont = 'BIZ UDPGothic'
        MonoFont         = 'Consolas'
    }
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

# ---------- WPF font picker GUI ----------
# WPF (XAML) is used instead of WinForms because its vector-based layout
# and DirectWrite text rendering remain crisp at any DPI scale, and its
# device-independent units (DIPs) keep the layout proportional.
function Show-FontPickerGui {
    param([hashtable]$Initial, [bool]$ForceCheckedInitial)

    Add-Type -AssemblyName PresentationFramework | Out-Null
    Add-Type -AssemblyName PresentationCore      | Out-Null
    Add-Type -AssemblyName WindowsBase           | Out-Null
    Add-Type -AssemblyName System.Xaml           | Out-Null

    # Opt the process in to per-monitor DPI awareness so WPF can use its
    # native DIP system without Windows bitmap-stretching the output.
    if (-not ('Native.DpiAware2' -as [type])) {
        Add-Type -Namespace Native -Name DpiAware2 -MemberDefinition @'
[System.Runtime.InteropServices.DllImport("shcore.dll")]
public static extern int SetProcessDpiAwareness(int value);
[System.Runtime.InteropServices.DllImport("user32.dll")]
public static extern bool SetProcessDPIAware();
'@
    }
    try   { [void][Native.DpiAware2]::SetProcessDpiAwareness(2) }  # PerMonitor
    catch { try { [void][Native.DpiAware2]::SetProcessDPIAware() } catch {} }

    $xamlText = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="SlackFontPatch v0.6.0"
        Width="660" Height="640"
        WindowStartupLocation="CenterScreen"
        ResizeMode="NoResize"
        Background="#F7F7F8"
        FontFamily="Segoe UI" FontSize="13"
        SnapsToDevicePixels="True"
        UseLayoutRounding="True"
        TextOptions.TextFormattingMode="Display"
        TextOptions.TextRenderingMode="ClearType">
    <Window.Resources>
        <Style TargetType="TextBlock">
            <Setter Property="VerticalAlignment" Value="Center"/>
        </Style>
        <Style TargetType="ComboBox">
            <Setter Property="Height" Value="30"/>
            <Setter Property="Padding" Value="6,2"/>
            <Setter Property="VerticalContentAlignment" Value="Center"/>
            <Setter Property="IsEditable" Value="True"/>
            <Setter Property="IsTextSearchEnabled" Value="True"/>
            <Setter Property="StaysOpenOnEdit" Value="True"/>
        </Style>
        <Style TargetType="Button">
            <Setter Property="MinWidth" Value="110"/>
            <Setter Property="Height" Value="34"/>
            <Setter Property="Padding" Value="10,2"/>
            <Setter Property="FontSize" Value="13"/>
        </Style>
    </Window.Resources>

    <Grid Margin="26,22,26,18">
        <Grid.RowDefinitions>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="*"/>
            <RowDefinition Height="Auto"/>
        </Grid.RowDefinitions>

        <TextBlock Grid.Row="0" Text="Pick fonts for Slack"
                   FontSize="22" FontWeight="SemiBold" Margin="0,0,0,4"/>
        <TextBlock Grid.Row="1"
                   Text="Latin, Japanese, and code blocks can each use a different typeface. Bold variants are independent."
                   Foreground="#666" TextWrapping="Wrap" Margin="0,0,0,18"/>

        <Grid Grid.Row="2" Margin="0,0,0,16">
            <Grid.RowDefinitions>
                <RowDefinition Height="Auto"/>
                <RowDefinition Height="Auto"/>
                <RowDefinition Height="Auto"/>
                <RowDefinition Height="Auto"/>
                <RowDefinition Height="Auto"/>
            </Grid.RowDefinitions>
            <Grid.ColumnDefinitions>
                <ColumnDefinition Width="195"/>
                <ColumnDefinition Width="*"/>
            </Grid.ColumnDefinitions>

            <TextBlock Grid.Row="0" Grid.Column="0" Text="English (regular):"  Margin="0,6,12,6"/>
            <ComboBox  Grid.Row="0" Grid.Column="1" x:Name="CbLatin"           Margin="0,6,0,6"/>
            <TextBlock Grid.Row="1" Grid.Column="0" Text="English (bold):"     Margin="0,6,12,6"/>
            <ComboBox  Grid.Row="1" Grid.Column="1" x:Name="CbLatinBold"       Margin="0,6,0,6"/>
            <TextBlock Grid.Row="2" Grid.Column="0" Text="Japanese (regular):" Margin="0,6,12,6"/>
            <ComboBox  Grid.Row="2" Grid.Column="1" x:Name="CbJp"              Margin="0,6,0,6"/>
            <TextBlock Grid.Row="3" Grid.Column="0" Text="Japanese (bold):"    Margin="0,6,12,6"/>
            <ComboBox  Grid.Row="3" Grid.Column="1" x:Name="CbJpBold"          Margin="0,6,0,6"/>
            <TextBlock Grid.Row="4" Grid.Column="0" Text="Code / monospace:"   Margin="0,6,12,6"/>
            <ComboBox  Grid.Row="4" Grid.Column="1" x:Name="CbMono"            Margin="0,6,0,6"/>
        </Grid>

        <TextBlock Grid.Row="3" Text="Preview" Foreground="#666" FontSize="12" Margin="0,0,0,6"/>

        <Border Grid.Row="4" BorderBrush="#DDD" BorderThickness="1"
                Background="White" CornerRadius="4" Padding="16,12">
            <StackPanel>
                <TextBlock x:Name="PvLatin"     Text="The quick brown fox jumps over the lazy dog 0123" FontSize="15" Margin="0,2"/>
                <TextBlock x:Name="PvLatinBold" Text="BOLD: The quick brown fox jumps 0123"             FontSize="15" FontWeight="Bold" Margin="0,2"/>
                <TextBlock x:Name="PvJp"        Text="いろはにほへと ちりぬるを わかよたれそ 漢字混じり 0123" FontSize="15" Margin="0,2"/>
                <TextBlock x:Name="PvJpBold"    Text="太字: いろはにほへと 漢字混じり"                  FontSize="15" FontWeight="Bold" Margin="0,2"/>
                <TextBlock x:Name="PvMono"      Text="code: const x = 42;  // monospace"                FontSize="13" Margin="0,4,0,0"/>
            </StackPanel>
        </Border>

        <Grid Grid.Row="5" Margin="0,18,0,0">
            <Grid.ColumnDefinitions>
                <ColumnDefinition Width="*"/>
                <ColumnDefinition Width="Auto"/>
                <ColumnDefinition Width="Auto"/>
            </Grid.ColumnDefinitions>
            <CheckBox Grid.Column="0" x:Name="ChkForce"
                      Content="Re-apply even if already patched (Force)"
                      VerticalAlignment="Center"/>
            <Button   Grid.Column="1" x:Name="BtnApply" Content="Apply"
                      Margin="8,0,0,0" IsDefault="True"
                      Background="#1264A3" Foreground="White" BorderBrush="#0B5A93"/>
            <Button   Grid.Column="2" x:Name="BtnCancel" Content="Cancel"
                      Margin="8,0,0,0" IsCancel="True"/>
        </Grid>
    </Grid>
</Window>
'@

    $reader = New-Object System.Xml.XmlNodeReader ([xml]$xamlText)
    $window = [Windows.Markup.XamlReader]::Load($reader)

    # Resolve named controls
    $cbLatin     = $window.FindName('CbLatin')
    $cbLatinBold = $window.FindName('CbLatinBold')
    $cbJp        = $window.FindName('CbJp')
    $cbJpBold    = $window.FindName('CbJpBold')
    $cbMono      = $window.FindName('CbMono')
    $pvLatin     = $window.FindName('PvLatin')
    $pvLatinBold = $window.FindName('PvLatinBold')
    $pvJp        = $window.FindName('PvJp')
    $pvJpBold    = $window.FindName('PvJpBold')
    $pvMono      = $window.FindName('PvMono')
    $chkForce    = $window.FindName('ChkForce')
    $btnApply    = $window.FindName('BtnApply')
    $btnCancel   = $window.FindName('BtnCancel')

    # Populate font lists (WPF SystemFontFamilies — vector-aware, no GDI weirdness)
    $allFontNames = [System.Windows.Media.Fonts]::SystemFontFamilies |
                    ForEach-Object { $_.Source } | Sort-Object
    foreach ($cb in @($cbLatin, $cbLatinBold, $cbJp, $cbJpBold, $cbMono)) {
        $cb.ItemsSource = $allFontNames
    }

    $cbLatin.Text       = $Initial.LatinFont
    $cbLatinBold.Text   = $Initial.LatinBoldFont
    $cbJp.Text          = $Initial.JapaneseFont
    $cbJpBold.Text      = $Initial.JapaneseBoldFont
    $cbMono.Text        = $Initial.MonoFont
    $chkForce.IsChecked = $ForceCheckedInitial

    $previewMap = @{
        $cbLatin     = $pvLatin
        $cbLatinBold = $pvLatinBold
        $cbJp        = $pvJp
        $cbJpBold    = $pvJpBold
        $cbMono      = $pvMono
    }

    $updatePreview = {
        foreach ($entry in $previewMap.GetEnumerator()) {
            try {
                $name = $entry.Key.Text
                if ([string]::IsNullOrWhiteSpace($name)) { continue }
                $entry.Value.FontFamily = New-Object System.Windows.Media.FontFamily $name
            } catch {}
        }
    }.GetNewClosure()
    & $updatePreview

    foreach ($cb in @($cbLatin, $cbLatinBold, $cbJp, $cbJpBold, $cbMono)) {
        $cb.add_SelectionChanged($updatePreview)
        # Live update while typing in the editable text box
        $cb.add_Loaded({
            param($sender, $eventArgs)
            $tb = $sender.Template.FindName('PART_EditableTextBox', $sender)
            if ($tb) { $tb.add_TextChanged($updatePreview) }
        })
    }

    $btnApply.add_Click({  $window.DialogResult = $true;  $window.Close() })
    $btnCancel.add_Click({ $window.DialogResult = $false; $window.Close() })

    $result = $window.ShowDialog()
    if ($result -ne $true) { return $null }
    return @{
        Config = @{
            LatinFont        = $cbLatin.Text
            LatinBoldFont    = $cbLatinBold.Text
            JapaneseFont     = $cbJp.Text
            JapaneseBoldFont = $cbJpBold.Text
            MonoFont         = $cbMono.Text
        }
        Force = [bool]$chkForce.IsChecked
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
    # Locate the sentinel via a native string search. The macOS Electron
    # Framework binary is ~380 MB, so a byte-by-byte PowerShell loop would be
    # unacceptably slow. Latin1 maps each byte 1:1 onto a char, so the char
    # index returned by String.IndexOf equals the byte offset.
    $haystack    = [System.Text.Encoding]::Latin1.GetString($bytes)
    $sentinelStr = [System.Text.Encoding]::Latin1.GetString($sentinel)
    $found       = $haystack.IndexOf($sentinelStr, [System.StringComparison]::Ordinal)
    $haystack    = $null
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

    # Recompute the patched file's content integrity. Electron validates each
    # file's SHA256 (and per-4 MB-block hashes) against the header, and the
    # header in turn against Info.plist's ElectronAsarIntegrity entry. Leaving a
    # stale hash here makes Slack die with "Integrity check failed".
    if ($node.PSObject.Properties['integrity'] -and $node.integrity) {
        $blockSize = [int]$node.integrity.blockSize
        if ($blockSize -le 0) { $blockSize = 4194304 }
        $newContent = New-Object byte[] ($targetSize + $appendSize)
        [Array]::Copy($orig, [int]($dataStart + $targetOffset), $newContent, 0, [int]$targetSize)
        [Array]::Copy($BytesToAppend, 0, $newContent, [int]$targetSize, [int]$appendSize)
        $node.integrity.hash = Get-Sha256Hex $newContent
        $blocks = New-Object System.Collections.Generic.List[string]
        for ($p = 0; $p -lt $newContent.Length; $p += $blockSize) {
            $len = [Math]::Min($blockSize, $newContent.Length - $p)
            $chunk = New-Object byte[] $len
            [Array]::Copy($newContent, $p, $chunk, 0, $len)
            [void]$blocks.Add((Get-Sha256Hex $chunk))
        }
        $node.integrity.blocks = $blocks.ToArray()
    }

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

    # Return the SHA256 of the header JSON string — exactly the range Electron
    # hashes for its macOS Info.plist (ElectronAsarIntegrity) check.
    return (Get-Sha256Hex $newJsonBytes)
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
        $resDir = "$app/Contents/Resources"
        # Modern Slack ships a tiny bootstrap app.asar that only redirects to an
        # architecture-specific bundle (app-arm64.asar / app-x64.asar) holding
        # the real renderer code. Pick the asar matching this Mac, and fall back
        # to the legacy single app.asar for older builds.
        $arch = (& uname -m).Trim()
        $archAsar = if ($arch -eq 'arm64') { "$resDir/app-arm64.asar" } else { "$resDir/app-x64.asar" }
        if     (Test-Path $archAsar)        { $asarPath = $archAsar }
        elseif (Test-Path "$resDir/app.asar") { $asarPath = "$resDir/app.asar" }
        else   { throw "No app.asar found under $resDir." }
        # On macOS the EnableEmbeddedAsarIntegrityValidation fuse lives in the
        # Electron Framework binary, NOT in the Contents/MacOS/Slack launcher stub.
        $fw = "$app/Contents/Frameworks/Electron Framework.framework/Versions/A/Electron Framework"
        $fuseBin = if (Test-Path $fw) { $fw } else { "$app/Contents/MacOS/Slack" }
        return @{
            Label       = "Slack.app ($([System.IO.Path]::GetFileName($asarPath)))"
            AsarPath    = $asarPath
            FuseExePath = $fuseBin
            PatchedFlag = "$app/Contents/.slack-font-patched"
            StartCmd    = "open `"$app`""
            Bundle      = $app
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
        # macOS registers the Hiragino families under their Japanese names, so
        # map the common English spellings to let either form match via local().
        'Hiragino Sans'             = 'ヒラギノ角ゴシック'
        'Hiragino Kaku Gothic ProN' = 'ヒラギノ角ゴシック'
        'Hiragino Kaku Gothic Pro'  = 'ヒラギノ角ゴ Pro'
        'Hiragino Maru Gothic ProN' = 'ヒラギノ丸ゴ ProN'
        'Hiragino Mincho ProN'      = 'ヒラギノ明朝 ProN'
        'Hiragino Mincho Pro'       = 'ヒラギノ明朝 Pro'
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

# Show GUI unless suppressed (Windows only — other platforms use CLI/config).
# In interactive mode the user opens the picker to apply now, so the Force
# checkbox is pre-checked by default; it can still be unchecked manually.
if (-not $NoUi -and $Script:RunningOnWindows) {
    $gui = Show-FontPickerGui -Initial $cfg -ForceCheckedInitial $true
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
$unp     = "$asar.unpacked"   # e.g. app-arm64.asar.unpacked
$unpBak  = "$unp.bak"
$flag    = $slack.PatchedFlag
$exe     = $slack.FuseExePath

if ((Test-Path $flag) -and -not $force) {
    Write-Ok "Already patched: $($slack.Label). Re-run with Force to re-apply."
    return
}

Assert-NotRunning

# 1) Flip Electron asar-integrity fuse
#    On macOS the fuse lives inside the (signed) Electron Framework binary, so
#    back it up first to keep the fuse flip reversible via Restore.
if ($Script:RunningOnMacOS -and -not (Test-Path "$exe.bak")) {
    Write-Step "Backing up Electron Framework binary"
    Copy-Item $exe "$exe.bak" -Force
    Write-Ok "Saved: $exe.bak"
}
if ($Script:RunningOnMacOS -and $slack.Bundle) {
    $plistBak = "$($slack.Bundle)/Contents/Info.plist.bak"
    if (-not (Test-Path $plistBak)) {
        Write-Step "Backing up Info.plist"
        Copy-Item "$($slack.Bundle)/Contents/Info.plist" $plistBak -Force
        Write-Ok "Saved: $plistBak"
    }
}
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
$newHeaderHash = Add-BytesToAsarFile -AsarPath $asar -FilePathInAsar $target -BytesToAppend $appendBytes
Write-Ok ("Injected. Fonts: Latin={0}/{1}, JP={2}/{3}, Mono={4}" -f $cfg.LatinFont, $cfg.LatinBoldFont, $cfg.JapaneseFont, $cfg.JapaneseBoldFont, $cfg.MonoFont)

# macOS: Slack validates the asar header against the hash recorded in
# Info.plist (ElectronAsarIntegrity). Disabling the embedded fuse is not enough
# on current builds, so point the Info.plist entry at the patched header hash.
if ($Script:RunningOnMacOS -and $slack.Bundle -and $newHeaderHash) {
    $plist    = "$($slack.Bundle)/Contents/Info.plist"
    $asarName = [System.IO.Path]::GetFileName($asar)
    $key      = "ElectronAsarIntegrity:Resources/" + $asarName + ":hash"
    Write-Step "Updating Info.plist asar-integrity hash ($asarName)"
    & /usr/libexec/PlistBuddy -c "Set :$key $newHeaderHash" $plist 2>&1 | Out-Null
    if ($LASTEXITCODE -ne 0) {
        Write-Warn2 "Could not update Info.plist ($key); Slack may fail its integrity check."
    } else {
        Write-Ok "Info.plist integrity hash updated."
    }
}

# Write the patched-flag BEFORE re-signing so the file is sealed into the new
# signature; adding it afterwards would invalidate the bundle's resource seal.
New-Item $flag -ItemType File -Force | Out-Null

# 6) macOS: editing the asar and flipping the framework fuse invalidates the
#    Developer ID signature. Slack runs with the hardened runtime + library
#    validation, which refuse to launch a bundle whose signature no longer
#    seals its contents. Re-establish a valid (ad-hoc) signature so the whole
#    bundle — main binary, framework, and helpers — validates as one identity.
if ($Script:RunningOnMacOS -and $slack.Bundle) {
    Write-Step "Re-signing Slack.app (ad-hoc)"
    & codesign --force --deep --sign - $slack.Bundle 2>&1 | Out-Null
    if ($LASTEXITCODE -ne 0) {
        Write-Warn2 "codesign exited with code $LASTEXITCODE. Slack may refuse to launch; run Restore.command to revert."
    } else {
        Write-Ok "Re-signed (ad-hoc)."
    }
}
Write-Host ""
Write-Host "==========================================" -ForegroundColor Green
Write-Host " Done. Patched $($slack.Label)."            -ForegroundColor Green
Write-Host " Launch Slack and verify."                   -ForegroundColor Green
Write-Host "==========================================" -ForegroundColor Green
