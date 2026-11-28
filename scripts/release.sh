#!/usr/bin/env bash
#
# Build verified MindTheGapps flashable zips and publish a GitHub release
# on BlissOS/vendor_gapps. Assets: signed .zip + matching .sha256sum only.
#
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

DEFAULT_REMOTE="origin"
DEFAULT_ARCHES=(x86_64)

TAG=""
REMOTE="$DEFAULT_REMOTE"
ARCHES=("${DEFAULT_ARCHES[@]}")
DRY_RUN=0
SKIP_VERIFY=0
SKIP_PUSH=0
UPDATE_CHANGELOG=0
NOTES_FILE=""

usage() {
    cat <<'EOF'
Usage: scripts/release.sh <tag> [options]

Build priv-app verified flashable GApps zips and create a GitHub release
containing only the signed zip files and matching sha256sum files.

Default architecture is x86_64 (Bliss OS). Pass --arch to include arm/arm64.

Arguments:
  <tag>                 Release tag (for example: 17.0.0)

Options:
  --remote <name>       Git remote to push the tag to (default: origin)
  --arch <arch>         Build one architecture (repeatable)
  --notes-file <path>   Use an existing release notes file
  --update-changelog    Append generated notes to CHANGELOG.md
  --skip-verify         Skip priv-app permission verification
  --skip-push           Build and prepare notes only; do not tag or release
  --dry-run             Show actions without tagging or uploading
  -h, --help            Show this help message

Examples:
  scripts/release.sh 17.0.0
  scripts/release.sh 17.0.0 --arch arm64 --arch x86_64
  scripts/release.sh 17.0.0 --dry-run
  make release RELEASE_ARGS="17.0.0 --dry-run"

Requirements:
  git, make, java, zip, sha256sum, python3, gh
  python3 packages: parse, requests

Setup:
  gh auth login --hostname gitlab.com
EOF
}

log() {
    printf '==> %s\n' "$*"
}

die() {
    printf 'error: %s\n' "$*" >&2
    exit 1
}

require_cmd() {
    command -v "$1" >/dev/null 2>&1 || die "missing required command: $1"
}

_gapps_version_tuple() {
    python3 - <<'PY'
import ast
from pathlib import Path

tree = ast.parse(Path("build/gapps.py").read_text())
for node in tree.body:
    if not isinstance(node, ast.Assign):
        continue
    target = node.targets[0]
    if (
        isinstance(target, ast.Tuple)
        and len(target.elts) >= 2
        and getattr(target.elts[0], "id", None) == "ANDROIDV"
        and getattr(target.elts[1], "id", None) == "SDKV"
    ):
        print(node.value.elts[0].value)
        print(node.value.elts[1].value)
        break
else:
    raise SystemExit("ANDROIDV/SDKV not found in build/gapps.py")
PY
}

android_version() {
    if [[ -f build/gapps.py ]]; then
        _gapps_version_tuple | sed -n '1p'
    else
        sed -n 's/^ANDROIDV=//p' build/gapps.sh
    fi
}

sdk_version() {
    if [[ -f build/gapps.py ]]; then
        _gapps_version_tuple | sed -n '2p'
    else
        sed -n 's/^SDKV=//p' build/gapps.sh
    fi
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        -h|--help)
            usage
            exit 0
            ;;
        --remote)
            REMOTE="${2:-}"
            shift 2
            ;;
        --arch)
            if [[ ${#ARCHES[@]} -eq ${#DEFAULT_ARCHES[@]} ]]; then
                ARCHES=()
            fi
            ARCHES+=("${2:-}")
            shift 2
            ;;
        --notes-file)
            NOTES_FILE="${2:-}"
            shift 2
            ;;
        --update-changelog)
            UPDATE_CHANGELOG=1
            shift
            ;;
        --skip-verify)
            SKIP_VERIFY=1
            shift
            ;;
        --skip-push)
            SKIP_PUSH=1
            shift
            ;;
        --dry-run)
            DRY_RUN=1
            shift
            ;;
        --*)
            die "unknown option: $1"
            ;;
        *)
            if [[ -n "$TAG" ]]; then
                die "unexpected argument: $1"
            fi
            TAG="$1"
            shift
            ;;
    esac
done

[[ -n "$TAG" ]] || {
    usage
    die "release tag is required"
}

[[ ${#ARCHES[@]} -gt 0 ]] || die "at least one architecture is required"

require_cmd git
require_cmd make
require_cmd java
require_cmd zip
require_cmd sha256sum
require_cmd python3

if [[ "$SKIP_PUSH" -eq 0 && "$DRY_RUN" -eq 0 ]]; then
    require_cmd gh
fi

if ! python3 -c 'import parse, requests' >/dev/null 2>&1; then
    die 'missing python modules parse/requests. On Debian/Ubuntu: sudo apt install python3-parse python3-requests
Or: pip3 install -r requirements.txt (prefer apt on build servers).'
fi

git remote get-url "$REMOTE" >/dev/null 2>&1 || die "unknown git remote: $REMOTE"

if [[ -n "$(git status --porcelain)" ]]; then
    if [[ "${GAPPS_RELEASE_ALLOW_DIRTY:-0}" == "1" ]]; then
        log "working tree dirty (GAPPS_RELEASE_ALLOW_DIRTY=1); continuing"
    else
        die "working tree is not clean; commit or stash changes before releasing"
    fi
fi

if git rev-parse -q --verify "refs/tags/${TAG}" >/dev/null; then
    die "tag ${TAG} already exists locally"
fi

WORK_DIR="$(mktemp -d)"
cleanup() {
    rm -rf "$WORK_DIR"
}
trap cleanup EXIT

generate_release_notes() {
    local notes_path="$1"
    local prev_tag androidv sdkv

    androidv="$(android_version)"
    sdkv="$(sdk_version)"
    prev_tag="$(git describe --tags --abbrev=0 2>/dev/null || true)"

    {
        printf '## MindTheGapps %s\n\n' "$TAG"
        printf 'Android %s (API %s)\n\n' "$androidv" "$sdkv"
        printf '### Flashable packages\n\n'
        printf 'This release contains signed recovery-flashable zip files and matching sha256 checksums only.\n\n'
        printf '| Architecture | Package |\n'
        printf '| --- | --- |\n'
        for arch in "${ARCHES[@]}"; do
            printf '| %s | `MindTheGapps-%s-%s-*.zip` |\n' "$arch" "$androidv" "$arch"
        done
        printf '\n'
        if [[ -n "$prev_tag" ]]; then
            printf '### Changes since %s\n\n' "$prev_tag"
            git log --pretty=format:'- %s (%h)' "${prev_tag}..HEAD"
        else
            printf '### Changes\n\n'
            git log --pretty=format:'- %s (%h)' HEAD
        fi
        printf '\n'
    } >"$notes_path"
}

if [[ -n "$NOTES_FILE" ]]; then
    [[ -f "$NOTES_FILE" ]] || die "notes file not found: $NOTES_FILE"
    RELEASE_NOTES="$NOTES_FILE"
else
    RELEASE_NOTES="${WORK_DIR}/release-notes.md"
    generate_release_notes "$RELEASE_NOTES"
fi

if [[ "$SKIP_VERIFY" -eq 0 ]]; then
    log "verifying priv-app permissions"
    if command -v aapt2 >/dev/null 2>&1; then
        export AAPT2="$(command -v aapt2)"
    else
        export AAPT2="$(bash cicd/bootstrap-aapt2.sh)"
    fi
    python3 cicd/verify-permissions.py
else
    log "skipping priv-app permission verification"
fi

log "building flashable packages for: ${ARCHES[*]}"
make distclean
for arch in "${ARCHES[@]}"; do
    case "$arch" in
        arm|arm64|x86_64)
            make "gapps_${arch}"
            ;;
        *)
            die "unsupported architecture: $arch"
            ;;
    esac
done

mapfile -t ASSETS < <(
    find out -maxdepth 1 -type f \( -name 'MindTheGapps-*.zip' -o -name 'MindTheGapps-*.zip.sha256sum' \) | sort
)

[[ ${#ASSETS[@]} -gt 0 ]] || die "no release artifacts found in out/"

for asset in "${ASSETS[@]}"; do
    if [[ "$asset" == *.zip ]]; then
        [[ -f "${asset}.sha256sum" ]] || die "missing checksum for ${asset}"
    fi
done

log "release artifacts:"
for asset in "${ASSETS[@]}"; do
    printf '  - %s\n' "$asset"
done

log "release notes:"
cat "$RELEASE_NOTES"
printf '\n'

if [[ "$UPDATE_CHANGELOG" -eq 1 ]]; then
    if [[ -f CHANGELOG.md ]]; then
        {
            cat "$RELEASE_NOTES"
            printf '\n'
            cat CHANGELOG.md
        } >"${WORK_DIR}/changelog.new"
        mv "${WORK_DIR}/changelog.new" CHANGELOG.md
    else
        cp "$RELEASE_NOTES" CHANGELOG.md
    fi
    log "updated CHANGELOG.md"
fi

if [[ "$SKIP_PUSH" -eq 1 ]]; then
    log "skip-push set; artifacts are in out/"
    exit 0
fi

if [[ "$DRY_RUN" -eq 1 ]]; then
    log "dry-run set; would tag ${TAG}, push to ${REMOTE}, and upload ${#ASSETS[@]} files"
    exit 0
fi

log "creating annotated tag ${TAG}"
git tag -a "$TAG" -m "MindTheGapps ${TAG}"

log "pushing tag ${TAG} to ${REMOTE}"
git push "$REMOTE" "$TAG"

log "creating GitHub release"
# gh release create takes notes via --notes-file; assets are trailing args.
gh release create "$TAG" \
    --repo BlissOS/vendor_gapps \
    --title "MindTheGapps ${TAG}" \
    --notes-file "$RELEASE_NOTES" \
    "${ASSETS[@]}"

log "release ${TAG} published to ${REMOTE} (BlissOS/vendor_gapps)"
