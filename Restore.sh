#!/usr/bin/env bash
# Restore.sh — macOS / Linux launcher for SlackFontPatch restore.
# Requires PowerShell 7 (pwsh).
set -euo pipefail
DIR="$(cd "$(dirname "$0")" && pwd)"
exec pwsh -ExecutionPolicy Bypass -File "$DIR/Restore-SlackFonts.ps1" "$@"
