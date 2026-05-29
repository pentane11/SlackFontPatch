# Changelog

All notable changes to SlackFontPatch will be documented here.
Format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).
Versioning follows [SemVer](https://semver.org/).

## [Unreleased]

### Fixed
- **macOS support for current Slack builds.** The patch previously failed
  on recent Slack releases (including Apple Silicon). Several macOS-specific
  assumptions were corrected:
  - **Architecture-split asar.** Current Slack ships a tiny bootstrap
    `app.asar` that only redirects to an architecture-specific
    `app-arm64.asar` / `app-x64.asar` containing the real renderer bundle.
    `Find-SlackInstall` now selects the asar matching the host
    architecture and falls back to a single `app.asar` for older builds.
  - **Fuse location.** On macOS the
    `EnableEmbeddedAsarIntegrityValidation` fuse lives in the Electron
    Framework binary (`Contents/Frameworks/Electron Framework.framework`),
    not in the `Contents/MacOS/Slack` launcher stub.
  - **asar header integrity.** Slack validates the asar header against the
    hash recorded in `Info.plist` (`ElectronAsarIntegrity`); disabling the
    embedded fuse is not sufficient on current builds. The patcher now
    recomputes the modified file's per-file SHA-256 / block hashes and
    writes the new header hash into `Info.plist`.
  - **Code signing.** Editing the asar and framework invalidates the
    Developer ID signature, which the hardened runtime + library
    validation reject at launch. The bundle is now re-signed ad-hoc
    (`codesign --force --deep --sign -`) after patching. Restore reverses
    the framework fuse and `Info.plist` from backups and re-signs.
  - The macOS fuse search now uses a native string scan instead of a
    byte-by-byte loop, so it does not stall on the ~380 MB framework.
- **Config discovery under the portable PowerShell.** `Get-AppDir` now
  prefers `$PSScriptRoot`, so `slackfonts.config.json` is found when the
  script is launched via the bundled `pwsh` in `.runtime/`. Previously the
  config was looked up next to the `pwsh` host and silently ignored.

### Changed
- Default font set is now selected per operating system. Windows keeps
  *BIZ UDP Mincho* / *Gothic* + *Consolas*; macOS defaults to
  *Hiragino Mincho ProN* / *Hiragino Kaku Gothic* + *Menlo*, all of which
  ship with macOS. Existing `slackfonts.config.json` files are unaffected.
- Added Japanese-name aliases for the Hiragino families so that either the
  English or Japanese family name resolves via `local()` on macOS.

## [0.6.0] - 2026-05-29

### Added
- **Cross-platform support.** The Apply and Restore scripts now detect
  the host operating system at startup and locate Slack accordingly.
  Windows is the primary supported platform; macOS and Linux support is
  experimental and based on the same asar / fuse mechanics.
- `Apply.sh` and `Restore.sh` wrappers for macOS and Linux.
- **Inno Setup installer.** `installer/SlackFontPatch.iss` produces a
  signed-ready `.exe` installer. `Build-Exe.ps1` invokes Inno Setup
  automatically when present.
- English-language `README.md` as the primary documentation, with the
  Japanese version retained at `README.ja.md`.
- Prominent disclaimer section emphasising the unsupported, non-public
  nature of the modifications performed.
- Japanese name aliases for Microsoft *UD Digital Kyokasho NP* / *N* /
  *NK* families, enabling reliable `local()` matching on
  Japanese-locale Windows installations.

### Changed
- Default font configuration: Latin remains Times New Roman; Japanese
  defaults change from *Yu Mincho* / *Yu Gothic* to *BIZ UDP Mincho* /
  *BIZ UDP Gothic*. Existing `slackfonts.config.json` files are not
  affected.
- GUI font picker (Windows) is now built on WPF instead of WinForms,
  yielding crisp rendering at any DPI scale and a more modern visual
  style.
- "Re-apply even if already patched" checkbox defaults to *checked* in
  the interactive picker. Users who open the GUI intend to apply
  immediately; the checkbox can still be unchecked manually.
- Release artefacts are now native executable formats per platform:
  - Windows: `SlackFontPatch-<ver>-Windows-Setup.exe` (Inno Setup)
  - macOS: `SlackFontPatch-<ver>-macOS.dmg`
  - Linux: `SlackFontPatch-<ver>-Linux.AppImage`
- `Apply.sh` / `Restore.sh` self-bootstrap PowerShell 7. If `pwsh` is
  not already on PATH, the launcher downloads the official portable
  build from the PowerShell GitHub release on first run and caches it
  under `.runtime/` (macOS, bundled inside the .dmg) or
  `~/.cache/slackfontpatch/runtime/` (Linux AppImage). End users no
  longer need to install PowerShell manually.
- CI release workflow now builds on three runners in parallel
  (`windows-latest`, `macos-latest`, `ubuntu-latest`) and assembles the
  native artefacts in a final release job.
- Documentation rewritten in formal register for both English and
  Japanese editions.
- `CONTRIBUTING.md` revised with explicit tone guidance and
  cross-platform contribution checklist.
- CI release workflow now installs Inno Setup and attaches the setup
  executable to each Release.

## [0.4.0] - 2026-05-28

### Added
- **No more Node.js dependency.** Both the asar in-place append patcher and
  the Electron fuse flipper are now implemented in pure PowerShell using
  built-in .NET binary I/O. The .exe is genuinely standalone — just download
  and double-click.
- **Built-in WinForms GUI**: double-click `Apply-SlackFonts.exe` and a small
  font picker dialog appears with live preview (English / English bold /
  Japanese / Japanese bold / monospace). Settings are saved to
  `slackfonts.config.json` next to the exe and reused on subsequent runs.
- **Config file support**: `slackfonts.config.json` is auto-loaded on every
  run. Order of precedence: defaults < config file < CLI arguments.
- New `-NoUi` / `-ConfigPath` parameters for unattended use.

### Changed
- `Build-Exe.ps1` passes `-STA` to PS2EXE for the Apply binary so WinForms
  works.

### Removed
- `@electron/asar` and `@electron/fuses` dependencies. `npx` / `node` no
  longer required at runtime.

## [0.3.0] - 2026-05-28

### Added
- **Standalone `.exe` builds** via PS2EXE — `Apply-SlackFonts.exe` and
  `Restore-SlackFonts.exe`. Node.js still required at runtime.
- Command-line parameters on both scripts/exes:
  `-LatinFont`, `-LatinBoldFont`, `-JapaneseFont`, `-JapaneseBoldFont`,
  `-MonoFont`, `-Force`. Defaults baked into the script are used when no
  argument is supplied.
- `build/Build-Exe.ps1` — local build script that also produces
  `SlackFontPatch-exe.zip` and `SlackFontPatch-source.zip`.
- `.github/workflows/release.yml` — tag push (`v*`) automatically builds and
  attaches binaries to a GitHub Release.
- `.github/workflows/lint.yml` — PSScriptAnalyzer on PRs.

### Changed
- README: download section now points users to the Releases page first.

## [0.2.0] - 2026-05-28

### Added
- Independent **regular / bold** font selection for both Latin and Japanese.
  New config keys: `LatinBoldFont`, `JapaneseBoldFont`. Bold falls back to the
  regular font if you leave them identical.
- `docs/font-recipes.md` — curated font combinations.
- `docs/how-it-works.md` — technical deep-dive.
- GitHub issue/PR templates under `.github/`.

### Changed
- Generated CSS now uses `font-weight: 100 500` / `600 900` ranges per
  `@font-face` so `<strong>` and bolded text pick up the bold variants.

## [0.1.0] - 2026-05-28

### Added
- First public release.
- `Apply-SlackFonts.ps1` / `Restore-SlackFonts.ps1` with `.bat` wrappers.
- Automatic Electron `EnableEmbeddedAsarIntegrityValidation` fuse flip.
- Asar extract/inject/repack flow that preserves originally-unpacked files
  (native `.node` modules etc).
- Idempotent re-apply via `.slack-font-patched` marker.
- Auto-rollback on `asar pack` failure.
