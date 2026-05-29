# Contributing to SlackFontPatch

Contributions, bug reports, and font recipe additions are welcome. The
guidance below is intended to keep collaboration efficient.

## Scope and tone

The project documentation, code comments, and commit messages should
maintain a neutral, written register. Casual language, emoji, and
exclamatory phrasing are avoided in distributed artefacts. Internal
discussion (issues, PR conversations) may be informal.

## Issue reports

When opening an issue, please include the following information:

- Operating system and version (e.g., Windows 11 24H2, macOS 14.5,
  Ubuntu 24.04).
- Slack version, as reported by the `app-<version>` folder name on
  Windows, or `Slack.app` Info.plist on macOS.
- PowerShell version (`$PSVersionTable.PSVersion`).
- The complete output of the failing run, including the command used to
  invoke the script.
- Whether `Restore-SlackFonts` restored the installation to a working
  state.

## Pull requests

- Keep changes focused. One feature or bug fix per pull request is
  considerably easier to review.
- Test on Windows with the standalone Slack installer before submitting.
- macOS and Linux contributions are appreciated; please indicate the
  distribution and Slack package format used during testing.
- Update `CHANGELOG.md` under the `[Unreleased]` section.
- For changes that affect user-facing behaviour, update both
  `README.md` and `README.ja.md`.

## Local development environment

Required tools:

- Windows 10 or 11 (or macOS 12+ / Linux for cross-platform work).
- PowerShell 5.1 (Windows default) or PowerShell 7 (recommended for
  cross-platform).
- Slack desktop client, standalone installer build.
- Inno Setup 6 (optional, required only when building the installer
  locally).
- PS2EXE PowerShell module (installed automatically by
  `build/Build-Exe.ps1`).

### Iterating on changes

1. Restore any previous patch to obtain a clean Slack installation:

   ```powershell
   .\Restore.bat
   ```

2. Apply the modified script and launch Slack:

   ```powershell
   .\Apply-SlackFonts.ps1
   Start-Process "$env:LOCALAPPDATA\slack\slack.exe"
   ```

3. Use Slack's developer tools to inspect computed styles. The
   developer menu can be enabled via the `SLACK_DEVELOPER_MENU`
   environment variable:

   ```powershell
   $env:SLACK_DEVELOPER_MENU = 'true'
   Start-Process "$env:LOCALAPPDATA\slack\slack.exe"
   ```

   Then use *View → Developer → Toggle Developer Tools*, or
   `Ctrl+Shift+I`.

### Verification checklist

- The patched Slack launches without error.
- Mixed Latin and Japanese text in messages and in the composer renders
  in the chosen fonts.
- Bold formatting selects the bold variant for both Latin and Japanese.
- Code blocks (triple backticks) render in the configured monospace
  font.
- `Restore-SlackFonts` returns the installation to its original state.

## Coding conventions

- PowerShell source files: keep code bodies ASCII-only. Japanese text in
  comments is permissible but must be encoded as UTF-8 with BOM if
  the file must be readable by Windows PowerShell 5.1. The Apply and
  Restore scripts are written to be ASCII-clean to avoid encoding
  pitfalls on Japanese locale systems.
- Function names: PowerShell `Verb-Noun` convention.
- Avoid introducing runtime dependencies. The project's value
  proposition is "pure PowerShell, no external runtime".

## Adding font recipes

`docs/font-recipes.md` collects curated font combinations. To add a new
recipe:

1. Append a new section to `docs/font-recipes.md` following the
   established format.
2. Confirm that the fonts named in the recipe are installed by default
   on a supported platform, or note the additional installation step.
3. Open a pull request with the addition only; recipes are merged
   independently of code changes.

## License

By submitting a contribution, the contributor agrees that the
contribution will be licensed under the MIT License that covers this
project.
