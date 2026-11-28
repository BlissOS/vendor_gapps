#!/usr/bin/env bash
# Write BlissOS GApps zip signing keys from GitHub Actions secrets (or env)
# into build/sign/gapps_zip.{pk8,x509.pem} for build/gapps.py.
#
# Secrets (BlissOS/vendor_gapps):
#   GAPPS_ZIP_SIGN_PK8_BASE64  - base64 of the PKCS#8 private key
#   GAPPS_ZIP_SIGN_X509_PEM    - PEM certificate text
#
# Local fallback: copy keys into build/sign/ yourself, or set the same env vars.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SIGN_DIR="$ROOT/build/sign"
mkdir -p "$SIGN_DIR"

if [[ -z "${GAPPS_ZIP_SIGN_PK8_BASE64:-}" || -z "${GAPPS_ZIP_SIGN_X509_PEM:-}" ]]; then
    if [[ -f "$SIGN_DIR/gapps_zip.pk8" && -f "$SIGN_DIR/gapps_zip.x509.pem" ]]; then
        echo "Using existing $SIGN_DIR/gapps_zip.{pk8,x509.pem}"
        exit 0
    fi
    echo "GAPPS_ZIP_SIGN_* secrets/env unset; leaving AOSP testkey as default signer." >&2
    exit 0
fi

umask 077
printf '%s' "$GAPPS_ZIP_SIGN_PK8_BASE64" | base64 -d >"$SIGN_DIR/gapps_zip.pk8"
printf '%s\n' "$GAPPS_ZIP_SIGN_X509_PEM" >"$SIGN_DIR/gapps_zip.x509.pem"
chmod 600 "$SIGN_DIR/gapps_zip.pk8"
echo "Materialized BlissOS GApps signing key -> $SIGN_DIR/gapps_zip.*"
