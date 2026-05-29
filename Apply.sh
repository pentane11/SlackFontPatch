#!/usr/bin/env bash
# Apply.sh — macOS / Linux launcher for SlackFontPatch.
# Requires PowerShell 7 (pwsh) to be installed.
#   macOS:  brew install --cask powershell
#   Linux:  see https://learn.microsoft.com/powershell/scripting/install
set -euo pipefail
DIR="$(cd "$(dirname "$0")" && pwd)"
exec pwsh -ExecutionPolicy Bypass -File "$DIR/Apply-SlackFonts.ps1" "$@"
