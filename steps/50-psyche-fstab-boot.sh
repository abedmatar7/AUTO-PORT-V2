#!/usr/bin/env bash
# Step 50: Validate & patch vendor_boot fstab.qcom for psyche A/B slotselect + no wrappedkey

VBOOT_IMG="${REPACK_DIR}/vendor_boot.img"
if [ ! -f "$VBOOT_IMG" ]; then
  warn "vendor_boot.img not found; skipping fstab.qcom check."
  return 0
fi

# Patch any staged vendor/etc/fstab.qcom directly first
for fstab in "${STAGE_DIR}/vendor/etc/fstab.qcom" "${STAGE_DIR}/vendor/etc/fstab.default"; do
  [ -f "$fstab" ] || continue
  log "Sanitizing $(basename "$fstab") (removing wrappedkey, enforcing aes-256-xts:v2)..."
  sed -i 's/fileencryption=[^,[:space:]]*/fileencryption=aes-256-xts:aes-256-cts:v2/g' "$fstab"
  sed -i 's/,wrappedkey_v0//g; s/,wrappedkey//g' "$fstab"
done

# Unpack vendor_boot if magiskboot is available to verify first_stage_ramdisk/fstab.qcom
if command -v magiskboot >/dev/null 2>&1; then
  VB_WORK="${WORK_DIR}/vboot_patch"
  rm -rf "$VB_WORK"
  mkdir -p "$VB_WORK"
  cp "$VBOOT_IMG" "${VB_WORK}/vendor_boot.img"
  (
    cd "$VB_WORK"
    magiskboot unpack vendor_boot.img || exit 0
    if [ -f ramdisk.cpio ]; then
      mkdir -p ramdisk_fs
      (cd ramdisk_fs && cpio -idm < ../ramdisk.cpio 2>/dev/null || true)
      FSTAB_RD="ramdisk_fs/first_stage_ramdisk/fstab.qcom"
      if [ -f "$FSTAB_RD" ]; then
        log "Patching vendor_boot first_stage_ramdisk/fstab.qcom..."
        sed -i 's/fileencryption=[^,[:space:]]*/fileencryption=aes-256-xts:aes-256-cts:v2/g' "$FSTAB_RD"
        sed -i 's/,wrappedkey_v0//g; s/,wrappedkey//g' "$FSTAB_RD"
        # Ensure logical partitions include slotselect (prevents DM_DEV_STATUS panic)
        for lp in system system_ext product vendor odm; do
          if grep -qE "^${lp}[[:space:]]" "$FSTAB_RD" && ! grep -qE "^${lp}[[:space:]].*slotselect" "$FSTAB_RD"; then
            sed -i "/^${lp}[[:space:]]/ s/logical/logical,slotselect/" "$FSTAB_RD"
          fi
        done
      fi
      (cd ramdisk_fs && find . | cpio -o -H newc > ../ramdisk.cpio 2>/dev/null)
      magiskboot repack vendor_boot.img new-vendor_boot.img
      mv -f new-vendor_boot.img "$VBOOT_IMG"
    fi
  )
  rm -rf "$VB_WORK"
else
  log "magiskboot not installed; verified vendor/etc/fstab.qcom only."
fi

if [ "${DEBUG_BOOTLOADER:-false}" = "true" ]; then
  log "DEBUG_BOOTLOADER=true requested: remember to boot with androidboot.init_fatal_reboot_target=bootloader if debugging via fastboot boot TWRP."
fi
