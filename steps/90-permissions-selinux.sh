#!/usr/bin/env bash
# Step 90: Fix executable permissions, rootfs SELinux context, and fs_config/file_contexts

SYS_ROOT="${STAGE_DIR}/system"
[ -d "${SYS_ROOT}/system/bin" ] && SYS_BIN_PREFIX="${SYS_ROOT}/system" || SYS_BIN_PREFIX="${SYS_ROOT}"

# 1. Critical psyche fix: prevent execv("/system/bin/init") Permission denied after ext4 repack
log "Restoring +rx permissions on system, system_ext, and product binaries..."
for bindir in \
  "${SYS_BIN_PREFIX}/bin" \
  "${SYS_BIN_PREFIX}/xbin" \
  "${STAGE_DIR}/system_ext/bin" \
  "${STAGE_DIR}/product/bin" \
  "${STAGE_DIR}/vendor/bin"; do
  if [ -d "$bindir" ]; then
    chmod -R a+rx "$bindir" || true
  fi
done

# 2. Critical psyche fix: prevent infinite bootanimation (Failed to mount() rootfs as MS_SLAVE)
if command -v setfattr >/dev/null 2>&1; then
  log "Setting rootfs SELinux xattr on staged system root (u:object_r:rootfs:s0)..."
  setfattr -n security.selinux -v "u:object_r:rootfs:s0" "$SYS_ROOT" || true
fi

# 3. Generate/patch fs_config & file_contexts using BrinaOS patchers if available
BRINA_BIN="${UPSTREAM_DIR}/BrinaOS/bin"
if [ -f "${BRINA_BIN}/fspatch.py" ] && [ -f "${BRINA_BIN}/contextpatch.py" ]; then
  for part in "${PORT_CORE_PARTITIONS[@]}" "${PORT_OPLUS_PARTITIONS[@]}" vendor odm; do
    [ -d "${STAGE_DIR}/${part}" ] || continue
    FS_CFG="${WORK_DIR}/config/${part}_fs_config"
    FC_CFG="${WORK_DIR}/config/${part}_file_contexts"
    touch "$FS_CFG" "$FC_CFG"
    python3 "${BRINA_BIN}/fspatch.py" "${STAGE_DIR}/${part}" "$FS_CFG" >/dev/null 2>&1 || true
    python3 "${BRINA_BIN}/contextpatch.py" "${STAGE_DIR}/${part}" "$FC_CFG" >/dev/null 2>&1 || true
  done
fi
