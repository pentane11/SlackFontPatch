# Contributing to SlackFontPatch

Thanks for taking the time to look at this! / 興味を持っていただきありがとうございます。

## Quick rules / 簡単なルール

- **Issues** are the right place to start. Even for small features, open an
  issue first so we don't duplicate work.
- **PRs** should be focused — one feature or one bug per PR is much easier to
  review.
- **Tested on Windows 10/11 + standalone Slack** before submitting.

## Local development / 開発環境

You need:
- Windows 10 or 11
- PowerShell 5.1 (default) or PowerShell 7
- Node.js LTS
- Slack desktop (standalone installer; **not** Microsoft Store)

The whole tool is two `.ps1` files plus `.bat` wrappers. There's no build step.

### Trying a change

1. Edit `Apply-SlackFonts.ps1`.
2. Apply, then check Slack:

   ```powershell
   .\Restore.bat   # if you have an old patch installed
   .\Apply.bat
   Start-Process "$env:LOCALAPPDATA\slack\slack.exe"
   ```

3. Use `/slackdevtools` inside Slack to inspect the live DOM and computed
   styles when iterating on CSS.

### What to test

- Hover the message input field, type both ASCII and 日本語, and check that
  both glyph runs are using the fonts you expect.
- Use bold text (`*bold*` in Slack syntax) and confirm the bold fallback
  font is used.
- Confirm code blocks (triple backtick) render in the monospace font.
- Restart Slack after a fresh `Apply` to confirm persistence.

## What I'd love help with

- More font preset recipes (open a PR adding to `docs/font-recipes.md`).
- macOS / Linux ports (the asar + fuse mechanics are identical, only the
  paths differ).
- A small GUI launcher.
- Task Scheduler integration for automatic re-apply after Slack updates.

## Code style

- PowerShell scripts: **ASCII only** in source bodies. Japanese is fine in
  comments but be aware Windows PowerShell 5.1 reads scripts as ANSI by
  default, so non-ASCII tokens in code break parsing. Keep code paths ASCII;
  documentation files (`.md`) are free-form UTF-8.
- Keep functions small and named with `Verb-Noun`.

## Reporting issues

Please include:
- Slack version (`app-x.y.z` folder name under `%LOCALAPPDATA%\slack`)
- Windows version
- Node.js version (`node -v`)
- Exact PowerShell output of the failing run
- Whether `Restore.bat` got you back to a working state

## License

By contributing you agree your contribution will be licensed under the MIT
License that covers this project.
