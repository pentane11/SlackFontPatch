#!/usr/bin/env bash
# build/build-linux.sh
# Produces SlackFontPatch-<ver>-Linux.AppImage.
# Must run on Linux (uses appimagetool).
# Install appimagetool first:
#   wget https://github.com/AppImage/appimagetool/releases/download/continuous/appimagetool-x86_64.AppImage
#   chmod +x appimagetool-x86_64.AppImage
#   sudo mv appimagetool-x86_64.AppImage /usr/local/bin/appimagetool
set -euo pipefail

VERSION="${1:-0.6.0}"
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT_DIR="$REPO_ROOT/build/output"
APP_DIR="$OUT_DIR/SlackFontPatch.AppDir"

mkdir -p "$OUT_DIR"
rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/usr/share/slackfontpatch"

cp    "$REPO_ROOT/Apply-SlackFonts.ps1"   "$APP_DIR/usr/share/slackfontpatch/"
cp    "$REPO_ROOT/Restore-SlackFonts.ps1" "$APP_DIR/usr/share/slackfontpatch/"
cp    "$REPO_ROOT/README.md"              "$APP_DIR/usr/share/slackfontpatch/"
cp    "$REPO_ROOT/README.ja.md"           "$APP_DIR/usr/share/slackfontpatch/"
cp    "$REPO_ROOT/LICENSE"                "$APP_DIR/usr/share/slackfontpatch/"
cp    "$REPO_ROOT/CHANGELOG.md"           "$APP_DIR/usr/share/slackfontpatch/"
cp -R "$REPO_ROOT/docs"                   "$APP_DIR/usr/share/slackfontpatch/"

# AppRun is the entry point that runs when the AppImage is launched.
cat > "$APP_DIR/AppRun" << 'APPRUN'
#!/usr/bin/env bash
set -euo pipefail
APPDIR="$(dirname "$(readlink -f "$0")")"
SHARE="$APPDIR/usr/share/slackfontpatch"
PWSH_VERSION="7.4.5"

# Resolve pwsh: system install, then per-user cache, then download.
resolve_pwsh() {
    if command -v pwsh >/dev/null 2>&1; then command -v pwsh; return 0; fi
    if [ -x "$HOME/.cache/slackfontpatch/runtime/pwsh" ]; then
        echo "$HOME/.cache/slackfontpatch/runtime/pwsh"; return 0
    fi
    return 1
}

download_pwsh() {
    local arch pkg url cache="$HOME/.cache/slackfontpatch/runtime"
    mkdir -p "$cache"
    arch="$(uname -m)"
    case "$arch" in
        x86_64)         pkg="powershell-${PWSH_VERSION}-linux-x64.tar.gz" ;;
        aarch64|arm64)  pkg="powershell-${PWSH_VERSION}-linux-arm64.tar.gz" ;;
        *)              echo "Unsupported arch: $arch" >&2; exit 1 ;;
    esac
    url="https://github.com/PowerShell/PowerShell/releases/download/v${PWSH_VERSION}/${pkg}"
    echo "Fetching PowerShell 7 portable from $url" >&2
    if command -v curl >/dev/null 2>&1; then
        curl -fSL "$url" | tar -xz -C "$cache"
    else
        wget -qO- "$url" | tar -xz -C "$cache"
    fi
    chmod +x "$cache/pwsh"
    echo "$cache/pwsh"
}

if ! PWSH="$(resolve_pwsh)"; then PWSH="$(download_pwsh)"; fi

# Default action is Apply. Pass --restore as the first argument for restore.
if [ "${1:-}" = "--restore" ]; then
    shift
    exec "$PWSH" -NoProfile -ExecutionPolicy Bypass -File "$SHARE/Restore-SlackFonts.ps1" "$@"
fi
exec "$PWSH" -NoProfile -ExecutionPolicy Bypass -File "$SHARE/Apply-SlackFonts.ps1" "$@"
APPRUN
chmod +x "$APP_DIR/AppRun"

# .desktop entry (required by appimagetool)
cat > "$APP_DIR/slackfontpatch.desktop" << EOF
[Desktop Entry]
Type=Application
Name=SlackFontPatch
Comment=Customize Slack desktop fonts
Exec=AppRun
Icon=slackfontpatch
Categories=Utility;
Terminal=true
EOF

# Minimal valid PNG icon (256x256 transparent square).
# appimagetool only checks that a PNG exists with the matching name.
python3 - "$APP_DIR/slackfontpatch.png" << 'PYEOF'
import sys, struct, zlib
def png(path, w=256, h=256):
    sig = b'\x89PNG\r\n\x1a\n'
    def chunk(tag, data):
        return struct.pack('>I', len(data)) + tag + data + struct.pack('>I', zlib.crc32(tag+data) & 0xffffffff)
    ihdr = struct.pack('>IIBBBBB', w, h, 8, 6, 0, 0, 0)  # 8-bit, RGBA
    raw = b''.join(b'\x00' + b'\x10\x90\xc0\x40' * w for _ in range(h))
    idat = zlib.compress(raw, 9)
    with open(path, 'wb') as f:
        f.write(sig + chunk(b'IHDR', ihdr) + chunk(b'IDAT', idat) + chunk(b'IEND', b''))
png(sys.argv[1])
PYEOF

OUT="$OUT_DIR/SlackFontPatch-$VERSION-Linux.AppImage"
rm -f "$OUT"
ARCH=$(uname -m)
ARCH="$ARCH" appimagetool "$APP_DIR" "$OUT"

rm -rf "$APP_DIR"
echo "Built: $OUT"
