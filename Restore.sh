#!/usr/bin/env bash
# Restore.sh -- macOS / Linux launcher for SlackFontPatch restore.
#
# This script does NOT require PowerShell to be pre-installed.
# Reuses the portable PowerShell 7 cached by Apply.sh under ".runtime/",
# downloading it if absent.

set -euo pipefail

PWSH_VERSION="7.4.5"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
RUNTIME_DIR="$SCRIPT_DIR/.runtime"

resolve_pwsh() {
    if command -v pwsh >/dev/null 2>&1; then
        command -v pwsh
        return 0
    fi
    if [ -x "$RUNTIME_DIR/pwsh" ]; then
        echo "$RUNTIME_DIR/pwsh"
        return 0
    fi
    return 1
}

download_portable_pwsh() {
    local os arch pkg url
    os="$(uname -s | tr '[:upper:]' '[:lower:]')"
    arch="$(uname -m)"

    case "$os-$arch" in
        darwin-arm64)        pkg="powershell-${PWSH_VERSION}-osx-arm64.tar.gz"   ;;
        darwin-x86_64)       pkg="powershell-${PWSH_VERSION}-osx-x64.tar.gz"     ;;
        linux-x86_64)        pkg="powershell-${PWSH_VERSION}-linux-x64.tar.gz"   ;;
        linux-aarch64|linux-arm64)
                             pkg="powershell-${PWSH_VERSION}-linux-arm64.tar.gz" ;;
        *) echo "Unsupported platform: $os-$arch" >&2 ; exit 1 ;;
    esac
    url="https://github.com/PowerShell/PowerShell/releases/download/v${PWSH_VERSION}/${pkg}"

    mkdir -p "$RUNTIME_DIR"
    if command -v curl >/dev/null 2>&1; then
        curl -fSL "$url" | tar -xz -C "$RUNTIME_DIR"
    elif command -v wget >/dev/null 2>&1; then
        wget -qO- "$url" | tar -xz -C "$RUNTIME_DIR"
    else
        echo "Neither curl nor wget is available; cannot download PowerShell." >&2
        exit 1
    fi
    chmod +x "$RUNTIME_DIR/pwsh"
    echo "$RUNTIME_DIR/pwsh"
}

if ! PWSH="$(resolve_pwsh)"; then
    PWSH="$(download_portable_pwsh)"
fi

exec "$PWSH" -NoProfile -ExecutionPolicy Bypass -File \
    "$SCRIPT_DIR/Restore-SlackFonts.ps1" "$@"
