#!/usr/bin/env bash
# Step 40: Apply Xiaomi 12X Goodix FOD props, aw8697_haptic vibrator cleanup, and user overlays

VENDOR_PROP="${STAGE_DIR}/vendor/build.prop"

# 1. Goodix optical FOD: disable dimlayer conflict and apply vendor overrides
if [ -f "${REPO_ROOT}/device/psyche/props/vendor_override.prop" ] && [ -f "$VENDOR_PROP" ]; then
  log "Applying psyche vendor_override.prop (FOD / display)..."
  while IFS='=' read -r k v; do
    [[ -z "$k" || "$k" == \#* ]] && continue
    set_prop "$VENDOR_PROP" "$k" "$v"
  done < "${REPO_ROOT}/device/psyche/props/vendor_override.prop"
fi

# 2. Vibrator / O-Haptics cleanup for psyche aw8697_haptic
# Remove conflicting override .xml files in /my_product/etc/vibrator/ while preserving core tables
VIB_DIR="${STAGE_DIR}/my_product/etc/vibrator"
if [ -d "$VIB_DIR" ]; then
  log "Cleaning conflicting vibrator XML overrides in /my_product/etc/vibrator/..."
  find "$VIB_DIR" -maxdepth 1 -type f -name '*.xml' \
    ! -name 'effect2waveform.xml' \
    ! -name 'effect_waveform.xml' \
    -delete
fi

# 3. Merge user drop-in overlays (FOD tunnel .so, psyche_extcmd, O-Haptics HAL, NFC AIDL, etc.)
for part in system system_ext product my_product vendor; do
  OVL="${REPO_ROOT}/overlays/${part}"
  if [ -d "$OVL" ] && [ -d "${STAGE_DIR}/${part}" ]; then
    if [ "$(find "$OVL" -mindepth 1 ! -name '.gitkeep' | wc -l)" -gt 0 ]; then
      log "Merging custom overlays/${part} into ${part}..."
      rsync -a --exclude='.gitkeep' "${OVL}/" "${STAGE_DIR}/${part}/"
    fi
  fi
done
