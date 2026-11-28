# Flashing GApps on Bliss OS (x86_64)

Bliss OS **release ISOs are vanilla** (no built-in GApps). Install GApps by
flashing a MindTheGapps zip from recovery after install, or via recovery
ADB sideload / Apply update.

1. Boot Bliss OS recovery (or reboot to recovery from the OS).
2. Enable ADB if needed (Advanced → Enable ADB); connect with the printed `adb connect` address.
3. Sideload or apply the `MindTheGapps-*-x86_64-*.zip` from a [BlissOS/vendor_gapps Release](https://github.com/BlissOS/vendor_gapps/releases).
4. Reboot system.

---

# Flashing MindTheGapps

End-user guide for installing a MindTheGapps recovery zip.

## Requirements

- A custom recovery that can flash zip packages (for example TWRP / OrangeFox), or another install path that runs the zip’s `update-binary`
- Enough free space on `system` / `product` / `system_ext`
- The zip matching your Android version and CPU architecture (`arm`, `arm64`, or `x86_64`)

## Optional: fingerprint config (before flashing)

To optionally set a Play-style build fingerprint, create a config file on the device **before** you flash.

### File name

Use either:

- `mtg-config.txt`
- `MindTheGapps.prop`

### Where to put it

The installer checks these locations in order (first match wins):

1. Internal storage root (`/sdcard/`)
2. Documents (`/sdcard/Documents/`)
3. Download / Downloads (`/sdcard/Download/` or `/sdcard/Downloads/`)
4. The same folder as the zip you are flashing

On many devices, saving from a text editor into **Documents** or **Downloads** is easiest.

### Example config

```text
# fingerprint: none | fugu | hatch | cheets | tangorpro
fingerprint=tangorpro

# props_mode: fingerprint | full
props_mode=fingerprint
```

| `fingerprint` | Value |
| --- | --- |
| `fugu` | `google/fugu/fugu:8.0.0/OPR2.170623.027/4397545:user/release-keys` |
| `cheets` | `google/kevin/kevin_cheets:7.1.1/R61-9765.85.0/4391409:user/release-keys` |
| `hatch` (or `hatch_cheets`) | `google/hatch/hatch_cheets:11/R107-15117.112.0/9196637:user/release-keys` |
| `tangorpro` | `google/tangorpro/tangorpro:16/BP4A.260205.001/14624666:user/release-keys` |
| `none` | Leave the device fingerprint unchanged |

| `props_mode` | Effect |
| --- | --- |
| `fingerprint` | Sets `ro.build.fingerprint` (and updates `ro.build.description` only if that key already exists) |
| `full` | Above, plus matching `ro.product.brand` / `manufacturer` / `name` / `device` / `model` and `ro.build.product` |

If no config file is found, flashing continues normally and the fingerprint is left unchanged.

## Flashing steps

1. Copy the MindTheGapps zip to the device (for example Downloads).
2. *(Optional)* Create `mtg-config.txt` as described above and save it to Documents, Downloads, or storage root.
3. Boot into recovery.
4. Flash the MindTheGapps zip for your architecture.
5. Reboot to system.

Recommended for a clean install: factory reset / wipe data after flashing GApps if you have not already set up the device with Google services.

## After flashing

- Check the recovery log / on-screen installer messages. If a config was used, you should see something like `Using config: ...` and `Fingerprint override: ...`.
- A later ROM dirty flash or OTA may overwrite `build.prop`. Re-flash MindTheGapps with the same config to restore the fingerprint override.
- Keep the `.sha256sum` file that came with the release if you want to verify the zip before flashing:

```bash
sha256sum -c MindTheGapps-*.zip.sha256sum
```
