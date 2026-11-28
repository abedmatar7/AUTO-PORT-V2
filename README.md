# ColorOS 17 Automated Port Builder for Xiaomi 12X (`psyche`)

A GitHub Actions-automated ColorOS 17 porting repository for the **Xiaomi 12X (`psyche`, Snapdragon 870 / SM8250-AC)**, combining the modular SM8250 Xiaomi architecture of [`Stefan-Atanasov/pipa-cos17-port`](https://github.com/Stefan-Atanasov/pipa-cos17-port) with the `BASEROM` + `PORTROM` patching toolkit of [`ozyern/BrinaOS`](https://github.com/ozyern/BrinaOS).

## How It Combines Both Reference Repos

| Component | Source | Adapted for `psyche` |
| --- | --- | --- |
| Modular numbered build pipeline (`steps/00..90`) | [`Stefan-Atanasov/pipa-cos17-port`](https://github.com/Stefan-Atanasov/pipa-cos17-port) | Drops tablet-only pen/keyboard/docking steps (`04-2b`, `08-2f`, `48-3u`); keeps SM8250 Xiaomi shims (`xmtouch`, `displayfeature`, `chargershim`, `misound`, `uifirst-policy`). |
| `BASEROM` + `PORTROM` patchers & SM8250 fixes | [`ozyern/BrinaOS`](https://github.com/ozyern/BrinaOS) | Pulls `fspatch.py`, `contextpatch.py`, `lpunpack.py`, `patch_qspm_waitforservice.py`, `patch_inspiration_aod_gate.py`, `ril_fix_sm8250.zip`, `android17_compat`, and empty `my_company`/`my_preload` images at build time. |
| Xiaomi 12X (`psyche`) boot & hardware fixes | Device-specific (`steps/30..90`) | Enforces `ext4` headroom (+160 MB) or `erofs`, fixes `/system/bin` `+rx`, sets `/` to `u:object_r:rootfs:s0`, enforces `slotselect` + `aes-256-xts:aes-256-cts:v2` (no `wrappedkey`) in `fstab.qcom`, disables FOD dimlayer conflict, cleans `/my_product/etc/vibrator/` XML overrides for `aw8697_haptic`, and bakes in `privapp-permissions-gms.xml`. |
| Cloud automation | `.github/workflows/build-port.yml` | Runs on free `ubuntu-24.04` GitHub Actions runners with automatic disk cleanup (~35 GB freed) and automatic 1.9 GB release splitting to stay within GitHub's 2 GB per-asset limit. |

## Quick Start: Push to Your GitHub Account

### From PC or Termux
```bash
unzip psyche-cos17-port-repo.zip
cd psyche-cos17-port
git init -b main
git add .
git commit -m "Initial ColorOS 17 automated port builder for psyche"
git remote add origin https://github.com/abedmatar7/psyche-cos17-port.git
git push -u origin main
```

## Running an Automated Build

1. Open your repository on GitHub and go to **Actions → Build ColorOS 17 Port (Xiaomi 12X / psyche)**.
2. Click **Run workflow** and provide:
   - **`base_rom_url`**: Direct download link to your Xiaomi 12X (`psyche`) HyperOS / MIUI fastboot `.tgz` or LineageOS A17 `.zip`.
   - **`port_rom_url`**: Direct download link to your ColorOS 17 OPPO/OnePlus/Realme donor OTA `.zip`.
   - **`fs_type`**: Choose `ext4` (default — mountable rw in TWRP for live debugging) or `erofs` (smaller `super.img`).
   - **`branding`**: Choose `maxos` (`MAXOS 17 by Abed Rida`) or `stock`.
3. Wait for the workflow to finish. Your flashable ROM (split into `.zip.001`, `.zip.002`, etc. if > 1.95 GB) and `SHA256SUMS.txt` will appear under **Releases**, and `build.log` + `partition_report.txt` will be uploaded as workflow artifacts.

## Adding Your Custom Overlays (FOD, O-Haptics, NFC)

Drop your prebuilt `psyche` binaries or modules into `overlays/` before running the workflow—see [`overlays/README.md`](overlays/README.md) for exact paths.

## Reassembling & Flashing

If the release was split into parts:
```bash
cat *.zip.* > psyche-cos17-flashable.zip
sha256sum -c SHA256SUMS.txt
```
Flash in TWRP/OrangeFox (format data on clean flash). If debugging a new base via `fastboot boot twrp.img`, keep a backup of your stock `boot`/`vendor_boot`/`dtbo`.
