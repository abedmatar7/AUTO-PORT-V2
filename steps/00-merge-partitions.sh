#!/usr/bin/env bash
# Step 00: Extract psyche BASE vendor/odm and ColorOS 17 PORT system/my_* partitions

for bpart in boot vendor_boot dtbo; do
  if [ -f "${BASE_IMG_DIR}/${bpart}.img" ]; then
    cp -f "${BASE_IMG_DIR}/${bpart}.img" "${REPACK_DIR}/${bpart}.img"
  else
    warn "Base image missing: ${bpart}.img"
  fi
done

for vpart in vendor odm; do
  if [ -f "${BASE_IMG_DIR}/${vpart}.img" ]; then
    extract_partition_img "${BASE_IMG_DIR}/${vpart}.img" "${STAGE_DIR}/${vpart}"
  else
    warn "Base partition missing: ${vpart}.img"
  fi
done

for ppart in "${PORT_CORE_PARTITIONS[@]}"; do
  [ -f "${PORT_IMG_DIR}/${ppart}.img" ] || die "Required PORT partition missing: ${ppart}.img"
  extract_partition_img "${PORT_IMG_DIR}/${ppart}.img" "${STAGE_DIR}/${ppart}"
done

for opart in "${PORT_OPLUS_PARTITIONS[@]}"; do
  if [ -f "${PORT_IMG_DIR}/${opart}.img" ]; then
    extract_partition_img "${PORT_IMG_DIR}/${opart}.img" "${STAGE_DIR}/${opart}"
  else
    log "Optional Oplus partition not in donor ROM: ${opart}"
  fi
done
