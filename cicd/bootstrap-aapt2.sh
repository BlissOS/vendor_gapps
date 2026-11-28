#!/usr/bin/env bash
# Ensure aapt2 is on PATH (or download a known-good build-tools binary).
# Prints the aapt2 path on success.
set -euo pipefail

if command -v aapt2 >/dev/null 2>&1; then
    command -v aapt2
    exit 0
fi

TMP="$(mktemp -d)"
cleanup() { rm -rf "$TMP"; }
trap cleanup EXIT

JAR="$TMP/aapt2.jar"
curl -fsSL --output "$JAR" \
    https://dl.google.com/android/maven2/com/android/tools/build/aapt2/8.12.0-alpha05-12782657/aapt2-8.12.0-alpha05-12782657-linux.jar

BIN_DIR="${AAPT2_INSTALL_DIR:-$TMP/bin}"
mkdir -p "$BIN_DIR"
unzip -qo -d "$BIN_DIR" "$JAR" aapt2
chmod +x "$BIN_DIR/aapt2"
echo "$BIN_DIR/aapt2"
