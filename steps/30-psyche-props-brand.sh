#!/usr/bin/env bash
# Step 30: Apply Xiaomi 12X (psyche) props, optional MAXOS branding, and GMS priv-app perms

SYS_PROP="${STAGE_DIR}/system/system/build.prop"
[ -f "$SYS_PROP" ] || SYS_PROP="${STAGE_DIR}/system/build.prop"

MY_PROD_PROP="${STAGE_DIR}/my_product/build.prop"

# Apply base psyche props from device/psyche/props/system.prop
if [ -f "${REPO_ROOT}/device/psyche/props/system.prop" ]; then
  log "Applying device/psyche/props/system.prop..."
  while IFS='=' read -r k v; do
    [[ -z "$k" || "$k" == \#* ]] && continue
    set_prop "$SYS_PROP" "$k" "$v"
  done < "${REPO_ROOT}/device/psyche/props/system.prop"
fi

# Apply optional MAXOS branding (user-facing display props only; keep hardware/GMS props intact)
if [ "${BRANDING:-maxos}" = "maxos" ]; then
  log "Applying MAXOS branding (${MAXOS_DISPLAY_VERSION})..."
  set_prop "$SYS_PROP" "ro.build.display.id" "$MAXOS_DISPLAY_VERSION"
  if [ -f "$MY_PROD_PROP" ]; then
    set_prop "$MY_PROD_PROP" "ro.vendor.oplus.market.name" "$DEVICE_MARKET_NAME"
    set_prop "$MY_PROD_PROP" "ro.oplus.display.rom.name" "$MAXOS_ROM_NAME"
    set_prop "$MY_PROD_PROP" "ro.oplus.display.maintainer" "$MAXOS_MAINTAINER"
  fi
fi

# Bake in GMS priv-app permissions (fixes INTERACT_ACROSS_USERS SecurityException on ColorOS 17)
GMS_PERM_SRC="${REPO_ROOT}/device/psyche/privapp-permissions-gms.xml"
GMS_PERM_DST="${STAGE_DIR}/system/system/etc/permissions/privapp-permissions-gms.xml"
[ -d "${STAGE_DIR}/system/system/etc/permissions" ] || GMS_PERM_DST="${STAGE_DIR}/system/etc/permissions/privapp-permissions-gms.xml"

if [ -f "$GMS_PERM_SRC" ]; then
  log "Installing privapp-permissions-gms.xml..."
  mkdir -p "$(dirname "$GMS_PERM_DST")"
  cp -f "$GMS_PERM_SRC" "$GMS_PERM_DST"
  chmod 0644 "$GMS_PERM_DST"
fi
