# SlackFontPatch

> **Read the [Disclaimer](#disclaimer) before use.** This tool modifies
> the Slack desktop application's binaries. Such modification is unsupported
> by Slack Technologies and may breach the terms of service of your
> organization. Use at your own risk.

![status](https://img.shields.io/badge/status-experimental-orange)
![platform](https://img.shields.io/badge/platform-Windows%20%7C%20macOS%20%7C%20Linux-blue)
![license](https://img.shields.io/badge/license-MIT-green)

[日本語版はこちら / Japanese version](README.ja.md)

SlackFontPatch is a self-contained tool that injects CSS into the Slack
desktop client so that Latin script and Japanese script (and their bold
variants) can be rendered in independently chosen typefaces. The official
Slack font preference applies only to Latin-based scripts; this tool
extends that capability to Japanese.

Internally the tool

1. flips the Electron `EnableEmbeddedAsarIntegrityValidation` fuse on the
   Slack executable;
2. modifies the embedded `app.asar` archive in place to append a CSS
   injection snippet to the renderer preload bundle;
3. preserves all originally-unpacked native modules so that Slack continues
   to start correctly.

Both operations are implemented in pure PowerShell using built-in .NET
binary I/O. The tool has no runtime dependency on Node.js or any external
library.

## Disclaimer

By using this software, the user acknowledges and agrees to the following.

1. **Unsupported modification.** This tool alters files belonging to the
   Slack desktop application. Such modification is not endorsed or
   supported by Slack Technologies, LLC.
2. **Potential breach of policy.** Modification of installed software may
   violate the acceptable-use policy of the user's employer, university,
   or other organization. The user is solely responsible for ensuring
   compliance with all applicable policies before installing this tool on
   any device they do not personally own.
3. **No warranty.** The software is provided "as is", without warranty
   of any kind, express or implied, including but not limited to the
   warranties of merchantability, fitness for a particular purpose, and
   non-infringement.
4. **Limitation of liability.** In no event shall the authors or
   copyright holders be liable for any claim, damages, or other
   liability arising from, out of, or in connection with the software
   or the use or other dealings in the software.
5. **Reversibility.** Backups of the original files are written
   automatically to `.bak`. Running `Restore-SlackFonts` restores the
   original state. The user is advised to verify that restoration
   succeeds before relying on the tool in production.

The above provisions are in addition to, and not in substitution for,
the terms of the MIT License under which this software is distributed.

## Features

- Independent font selection for Latin and Japanese scripts.
- Separate fonts for regular and bold weights, on both scripts.
- Dedicated monospace font for code blocks.
- Configurable through a graphical picker (Windows), a JSON file
  (`slackfonts.config.json`), or command-line arguments.
- Idempotent: re-running the tool on an already-patched installation is a
  no-op unless `-Force` is supplied.
- Automatic backup and one-command restore.
- Pure PowerShell. No Node.js, npm, or other runtime dependency.

## Supported environments

| Operating system | Slack distribution         | Status         |
|------------------|----------------------------|----------------|
| Windows 10 / 11  | Standalone installer       | Supported      |
| Windows 10 / 11  | Microsoft Store package    | Not supported  |
| macOS 12+        | `.dmg` from slack.com      | Supported      |
| Debian / Ubuntu  | `.deb` from slack.com      | Experimental   |
| Other Linux      | `/opt/slack`, snap         | Experimental   |

The Windows path has been verified on Slack 4.50.x. The macOS path has
been verified on Apple Silicon with current Slack, which splits the
renderer bundle into an architecture-specific asar; see the macOS notes
below. Linux support is based on the same asar and fuse mechanics but has
had limited real-world testing. Contributions and bug reports are welcome.

### macOS notes

On macOS the patcher does a little more than on Windows, because the app
bundle is code-signed:

- It patches the architecture-specific asar (`app-arm64.asar` or
  `app-x64.asar`); the top-level `app.asar` is only a bootstrap.
- It updates the asar header hash recorded in `Info.plist`
  (`ElectronAsarIntegrity`) so Slack's integrity check passes.
- It re-signs the bundle ad-hoc (`codesign --force --deep --sign -`) so
  the hardened runtime and library validation accept the modified files.

Both `codesign` and `PlistBuddy` ship with macOS, so no extra tools are
required. The first modification of an app in `/Applications` may prompt
for "App Management" permission for the terminal; grant it once. `Restore`
reverts the asar, the Electron Framework fuse, and `Info.plist` from the
automatically created `.bak` copies and re-signs.

## Downloads

Releases are published at
[github.com/maedayoshiaki/SlackFontPatch/releases/latest](https://github.com/maedayoshiaki/SlackFontPatch/releases/latest).
Choose the file that matches the host operating system.

| Platform | File | Notes |
|---|---|---|
| **Windows** | `SlackFontPatch-<ver>-Windows-Setup.exe` | Inno Setup installer. Creates Start Menu shortcuts and an uninstaller. No administrator rights required. |
| **macOS**   | `SlackFontPatch-<ver>-macOS.dmg`         | Disk image. Open and double-click `Apply.command`. The launcher fetches a portable PowerShell 7 on first run. |
| **Linux**   | `SlackFontPatch-<ver>-Linux.AppImage`    | Single-file executable. `chmod +x` and run. Fetches PowerShell 7 on first run. |

Source archives generated by GitHub are also available from the
Releases page.

## Installation

### Windows

1. Download `SlackFontPatch-<ver>-Windows-Setup.exe`.
2. Run the installer. Files are placed in
   `%LOCALAPPDATA%\Programs\SlackFontPatch\` and Start Menu shortcuts
   are created.
3. Quit Slack completely (system tray icon → Quit).
4. Launch **Apply SlackFontPatch** from the Start Menu.
5. Pick fonts and click **Apply**.
6. Start Slack and verify the result.

### macOS

1. Download `SlackFontPatch-<ver>-macOS.dmg` and open it.
2. Drag the **SlackFontPatch** folder out of the disk image to any
   location (e.g. `~/Applications/`).
3. Quit Slack completely.
4. Double-click **Apply.command** inside the folder. A Terminal window
   opens; on first run the launcher downloads a portable PowerShell 7
   (~80 MB) into `.runtime/` next to itself.
5. Start Slack and verify the result.

The graphical font picker is currently Windows-only. On macOS and Linux,
settings are supplied through `slackfonts.config.json` or command-line
arguments (see [Configuration](#configuration)).

### Linux

1. Download `SlackFontPatch-<ver>-Linux.AppImage`.
2. Make it executable: `chmod +x SlackFontPatch-<ver>-Linux.AppImage`.
3. Quit Slack completely.
4. Run `./SlackFontPatch-<ver>-Linux.AppImage`. On first run the
   launcher downloads a portable PowerShell 7 to
   `~/.cache/slackfontpatch/runtime/`.
5. For restore mode, run
   `./SlackFontPatch-<ver>-Linux.AppImage --restore`.

### From source (any platform)

```sh
git clone https://github.com/maedayoshiaki/SlackFontPatch.git
cd SlackFontPatch
# Windows:        powershell -ExecutionPolicy Bypass -File .\Apply-SlackFonts.ps1
# macOS / Linux:  pwsh -File ./Apply-SlackFonts.ps1
```

## Configuration

Configuration is resolved in the following order of precedence (highest
takes priority):

1. Command-line arguments to `Apply-SlackFonts`.
2. `slackfonts.config.json` located in the same directory as the
   executable.
3. Built-in defaults.

### Command-line arguments

| Argument | Type | Description |
|----------|------|-------------|
| `-LatinFont` | string | Latin font family at regular weight. |
| `-LatinBoldFont` | string | Latin font family at bold weight. |
| `-JapaneseFont` | string | Japanese font family at regular weight. |
| `-JapaneseBoldFont` | string | Japanese font family at bold weight. |
| `-MonoFont` | string | Monospace font family for code blocks. |
| `-Force` | switch | Reapply the patch even if already applied. |
| `-NoUi` | switch | Suppress the graphical picker. |
| `-ConfigPath` | string | Use the specified configuration file path. |

### Configuration file format

```json
{
  "LatinFont": "Times New Roman",
  "LatinBoldFont": "Times New Roman",
  "JapaneseFont": "BIZ UDPMincho",
  "JapaneseBoldFont": "BIZ UDPGothic",
  "MonoFont": "Consolas"
}
```

The defaults pair Times New Roman with the *BIZ UDP Mincho / Gothic*
families bundled with Windows 10 and 11. The Mincho serif face is used
for body text and the Gothic sans-serif face is used for emphasis, which
yields a calm reading rhythm in mixed Latin-Japanese running text. Other
pairings can be configured freely.

Distributing a preconfigured `slackfonts.config.json` alongside the
executable allows administrators to define a default font set for their
users.

## Restoring the original state

Run `Restore-SlackFonts.exe` (Windows) or `./Restore.sh` (macOS / Linux).
The original `app.asar` and `app.asar.unpacked` directory are restored
from the automatically-created `.bak` copies.

## Behaviour across Slack updates

When Slack auto-updates, a new `app-<version>` directory is created (on
Windows) or the application bundle is replaced (on macOS). The patch is
not carried forward, and Slack reverts to its default fonts. Running the
Apply step again — typically `Apply-SlackFonts.exe -NoUi` — reinstates
the patch using the stored configuration. The operation can be
scheduled via Task Scheduler on Windows or `launchd` on macOS for fully
automatic reapplication.

## Repository layout

```
SlackFontPatch/
├── Apply-SlackFonts.ps1        Main script (Apply)
├── Restore-SlackFonts.ps1      Main script (Restore)
├── Apply.bat / Restore.bat     Windows double-click launchers
├── Apply.sh  / Restore.sh      macOS and Linux launchers
├── build/Build-Exe.ps1         Local build: PS2EXE + Inno Setup
├── installer/SlackFontPatch.iss Inno Setup script
├── docs/                       Technical documentation
│   ├── how-it-works.md
│   └── font-recipes.md
├── .github/workflows/          CI: lint and release
├── README.md                   This file (English)
├── README.ja.md                Japanese version
├── CHANGELOG.md
├── CONTRIBUTING.md
└── LICENSE
```

## Build

To produce the executables and installer locally:

```powershell
PowerShell -ExecutionPolicy Bypass -File .\build\Build-Exe.ps1
```

The script will install PS2EXE on first run. If Inno Setup is installed,
a setup executable is produced in `build/output/` in addition to the
standalone `.exe` files and source ZIPs.

To cut a new release, push a tag matching `v*`:

```powershell
git tag v0.6.0
git push --tags
```

The release workflow runs on `windows-latest`, builds all artifacts, and
attaches them to the matching GitHub Release.

## Documentation

- [docs/how-it-works.md](docs/how-it-works.md) — implementation details
  of the asar parser, fuse flipping, and CSS generation strategy.
- [docs/font-recipes.md](docs/font-recipes.md) — curated combinations
  of fonts for various use cases.

## Acknowledgements

This work builds on prior research and discussion in the community:

- [Mkassabov, *Injecting CSS into the Slack App*](https://mkassabov.com/projects/slack_css_patcher/writeup/)
- [openark/custom-slack-css](https://github.com/openark/custom-slack-css)
- [hinaloe, *Slack for Windowsのフォントを変更するパッチ*](https://blog.hinaloe.net/2015/03/24/change-font-of-slack-for-windows/)
- [@electron/asar](https://github.com/electron/asar) and
  [@electron/fuses](https://github.com/electron/fuses), whose binary
  formats are reimplemented here.

## License

Released under the [MIT License](LICENSE).

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). Reports of macOS and Linux
behaviour, additional font recipes, and improvements to the cross-script
matching CSS are particularly welcome.
