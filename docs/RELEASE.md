# Releasing Bliss OS GApps (MindTheGapps packages)

This BlissOS/vendor_gapps tree publishes **signed flashable zip files** for Bliss OS.
Default `scripts/release.sh` architecture is **x86_64** (arm/arm64 via `--arch`).

This project publishes **signed flashable zip files** and matching **sha256 checksums** only. Proprietary blobs and source trees are not attached to releases.

## Prerequisites

Install the build and verification tools used by the repo:

- `git`, `make`, `java`, `zip`, `sha256sum`, `python3`
- Python packages: `parse`, `requests`
- [GitHub CLI (`gh`)](https://cli.github.com/)

The release script bootstraps a known-good `aapt2` automatically for permission verification.

Authenticate `gh` against GitHub:

```bash
gh auth login
```

## Quick release (GitHub Actions — preferred on build servers)

No local pip/Java required. On [BlissOS/vendor_gapps → Actions → Release](https://github.com/BlissOS/vendor_gapps/actions/workflows/release.yml):

1. **Run workflow**
2. Set **tag** (e.g. `17.0.0`)
3. Set **arches** (default `x86_64`)
4. Optionally enable **dry_run**

Uses repo secrets `GAPPS_ZIP_SIGN_*` for the BlissOS zip key.

## Quick release (local)

Needs `python3-parse`, `python3-requests` (or `pip3 install -r requirements.txt`), Java, and `gh`.

From a clean working tree on the branch you want to release:

```bash
sudo apt install python3-parse python3-requests openjdk-17-jre-headless
./cicd/materialize-sign-keys.sh   # if using BlissOS secrets/env
./scripts/release.sh 17.0.0
```

Or via make:

```bash
make release RELEASE_ARGS="17.0.0"
```

The script will:

1. Verify priv-app permissions with `cicd/verify-permissions.py`
2. Build the requested architectures (`arm`, `arm64`, `x86_64` by default)
3. Generate release notes from commits since the previous tag
4. Create an annotated git tag
5. Push the tag to `origin`
6. Create a GitHub release on BlissOS/vendor_gapps and upload only:
   - `out/MindTheGapps-<version>-<arch>-<timestamp>.zip`
   - `out/MindTheGapps-<version>-<arch>-<timestamp>.zip.sha256sum`

## Common options

Build only selected architectures:

```bash
./scripts/release.sh 17.0.0 --arch arm64 --arch x86_64
```

Preview the build and generated notes without publishing:

```bash
./scripts/release.sh 17.0.0 --dry-run
```

Build locally and keep artifacts without tagging or uploading:

```bash
./scripts/release.sh 17.0.0 --skip-push
```

Append generated notes to `CHANGELOG.md`:

```bash
./scripts/release.sh 17.0.0 --update-changelog
```

Use custom release notes:

```bash
./scripts/release.sh 17.0.0 --notes-file docs/my-release-notes.md
```

## Tag naming

Use a tag that matches the Android release you are shipping. The build version is taken from `build/gapps.sh`:

- `ANDROIDV` — human-readable version (for example `17.0.0`)
- `SDKV` — Android API level (for example `36`)

A typical first Android 16 release tag is `17.0.0`. Use suffixes such as `17.0.0-r1` for rebuilds of the same platform version.

## Changelog behavior

If you do not pass `--notes-file`, the release script generates notes automatically:

- Release title and Android version
- A table of architectures included in the release
- A bullet list of commits since the previous git tag

If there is no previous tag, the script lists the current branch history instead.

Pass `--update-changelog` to prepend the generated notes to `CHANGELOG.md` in the repository.

## Verification

Permission verification runs before every release unless `--skip-verify` is passed. The checker validates priv-app APKs against the XML allowlists in `common/proprietary/`.

Large APKs stored as split blobs (`.apk.00`, `.apk.01`, ...) are reconstructed temporarily during verification.

## Optional fingerprint override

End-user flashing and `mtg-config.txt` instructions live in [FLASHING.md](FLASHING.md). Point release notes / testers at that file.

## CI later

The same release flow can be moved into GitLab CI later with a self-hosted runner. The local `scripts/release.sh` script is the reference workflow: verify, build zips, publish release assets only.

## Signing keys

Official BlissOS zip signatures use the `gapps_zip` key stored as GitHub Actions
secrets on this repo (`GAPPS_ZIP_SIGN_PK8_BASE64`, `GAPPS_ZIP_SIGN_X509_PEM`).
CI runs `cicd/materialize-sign-keys.sh` before packaging. The public certificate
is committed at `build/sign/gapps_zip.x509.pem`. Without secrets, builds fall
back to the AOSP `testkey` in-tree.

Local release with the BlissOS key:

```bash
export GAPPS_ZIP_SIGN_PK8_BASE64="$(base64 -w0 /path/to/gapps_zip.pk8)"
export GAPPS_ZIP_SIGN_X509_PEM="$(cat /path/to/gapps_zip.x509.pem)"
./cicd/materialize-sign-keys.sh
./scripts/release.sh 17.0.0 --arch x86_64
```

