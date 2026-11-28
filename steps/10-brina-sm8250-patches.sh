#!/usr/bin/env bash
# Step 10: Apply SM8250 & Android 17 compatibility patches from ozyern/BrinaOS

if [ "${APPLY_BRINA_FIXES:-true}" != "true" ] || [ ! -d "${UPSTREAM_DIR}/BrinaOS" ]; then
  log "Skipping BrinaOS patches."
  return 0
fi

BRINA_DIR="${UPSTREAM_DIR}/BrinaOS"
COMMON_DIR="${BRINA_DIR}/devices/common"

# 1. Supply empty my_company / my_preload placeholders if donor omitted them
for empty_part in my_company my_preload; do
  if [ ! -d "${STAGE_DIR}/${empty_part}" ] && [ -f "${COMMON_DIR}/${empty_part}_empty.img" ]; then
    log "Adding empty placeholder from BrinaOS: ${empty_part}"
    cp -f "${COMMON_DIR}/${empty_part}_empty.img" "${REPACK_DIR}/${empty_part}.img"
  fi
done

# 2. Apply BrinaOS SM8250 RIL fix if present
if [ -f "${COMMON_DIR}/ril_fix_sm8250.zip" ]; then
  log "Applying BrinaOS ril_fix_sm8250.zip..."
  unzip -q -o "${COMMON_DIR}/ril_fix_sm8250.zip" -d "${STAGE_DIR}/system_ext" || true
fi

# 3. Copy Android 17 compatibility libraries / SELinux mappings if present
if [ -d "${COMMON_DIR}/android17_compat" ]; then
  log "Merging BrinaOS android17_compat files..."
  cp -a "${COMMON_DIR}/android17_compat/." "${STAGE_DIR}/system_ext/" 2>/dev/null || true
fi

if [ -d "${COMMON_DIR}/selinux_mapping/android11_vendor" ] && [ -d "${STAGE_DIR}/system/system/etc/selinux/mapping" ]; then
  log "Syncing BrinaOS SELinux vendor mapping..."
  cp -a "${COMMON_DIR}/selinux_mapping/android11_vendor/." "${STAGE_DIR}/system/system/etc/selinux/mapping/" 2>/dev/null || true
fi

# 4. Run BrinaOS qspm waitForService patcher on matching .so binaries (expects a file, not a directory)
if [ -f "${BRINA_DIR}/bin/patch_qspm_waitforservice.py" ]; then
  log "Searching for qspm libraries to patch with patch_qspm_waitforservice.py..."
  while IFS= read -r qspm_so; do
    [ -f "$qspm_so" ] || continue
    log "Patching $(basename "$qspm_so")..."
    python3 "${BRINA_DIR}/bin/patch_qspm_waitforservice.py" "$qspm_so" || warn "patch_qspm_waitforservice.py skipped for $(basename "$qspm_so")"
  done < <(find "${STAGE_DIR}" -type f -name '*qspm*.so' 2>/dev/null)
fi

# 5. Run BrinaOS Inspiration AOD gate patcher if applicable
if [ -f "${BRINA_DIR}/bin/patch_inspiration_aod_gate.py" ]; then
  log "Running BrinaOS patch_inspiration_aod_gate.py (best-effort)..."
  python3 "${BRINA_DIR}/bin/patch_inspiration_aod_gate.py" "${STAGE_DIR}" || warn "patch_inspiration_aod_gate.py skipped"
fi
