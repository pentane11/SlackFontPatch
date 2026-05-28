# Changelog

All notable changes to SlackFontPatch will be documented here.
Format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).
Versioning follows [SemVer](https://semver.org/).

## [Unreleased]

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
