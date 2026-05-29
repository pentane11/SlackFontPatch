#!/usr/bin/env bash
# build/build-macos.sh
# Produces SlackFontPatch-<ver>-macOS.dmg.
# Must run on macOS (uses hdiutil).
set -euo pipefail

VERSION="${1:-0.6.0}"
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT_DIR="$REPO_ROOT/build/output"
STAGE="$OUT_DIR/_stage_mac"

mkdir -p "$OUT_DIR"
rm -rf "$STAGE"
mkdir -p "$STAGE"

# Layout shown to the user when the .dmg is mounted
PAYLOAD="$STAGE/SlackFontPatch"
mkdir -p "$PAYLOAD"

cp    "$REPO_ROOT/Apply-SlackFonts.ps1"   "$PAYLOAD/"
cp    "$REPO_ROOT/Restore-SlackFonts.ps1" "$PAYLOAD/"
cp    "$REPO_ROOT/README.md"              "$PAYLOAD/"
cp    "$REPO_ROOT/README.ja.md"           "$PAYLOAD/"
cp    "$REPO_ROOT/LICENSE"                "$PAYLOAD/"
cp    "$REPO_ROOT/CHANGELOG.md"           "$PAYLOAD/"
cp -R "$REPO_ROOT/docs"                   "$PAYLOAD/"

# .command files double-click in Finder to open a Terminal session and run.
# They are simply bash scripts; we reuse Apply.sh / Restore.sh verbatim.
cp "$REPO_ROOT/Apply.sh"   "$PAYLOAD/Apply.command"
cp "$REPO_ROOT/Restore.sh" "$PAYLOAD/Restore.command"
chmod +x "$PAYLOAD/Apply.command" "$PAYLOAD/Restore.command"

DMG="$OUT_DIR/SlackFontPatch-$VERSION-macOS.dmg"
rm -f "$DMG"

hdiutil create \
    -volname "SlackFontPatch $VERSION" \
    -srcfolder "$PAYLOAD" \
    -ov \
    -format UDZO \
    "$DMG"

rm -rf "$STAGE"
echo "Built: $DMG"
