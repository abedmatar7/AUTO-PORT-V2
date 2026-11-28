#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
source "${SCRIPT_DIR}/lib.sh"

ensure_root

export PATH="${WORK_DIR}/tools_bin:${UPSTREAM_DIR}/BrinaOS/bin/Linux:${PATH}"

mkdir -p "$STAGE_DIR" "$MNT_DIR" "$REPACK_DIR" "${WORK_DIR}/config" "$OUT_DIR"

log "============================================================"
log " Starting ColorOS 17 Port Pipeline for ${DEVICE_MARKET_NAME} (${DEVICE_CODENAME})"
log " Filesystem: ${FS_TYPE:-ext4} | Branding: ${BRANDING:-maxos}"
log "============================================================"

for step in "${REPO_ROOT}"/steps/[0-9][0-9]-*.sh; do
  [ -e "$step" ] || continue
  log ">>> Running step: $(basename "$step")"
  # shellcheck disable=SC1090
  source "$step"
done

log "Porting steps completed. Repacking logical partitions (${FS_TYPE:-ext4})..."

REPORT="${OUT_DIR}/partition_report.txt"
: > "$REPORT"

for part in "${PORT_CORE_PARTITIONS[@]}" "${PORT_OPLUS_PARTITIONS[@]}" vendor odm; do
  if [ -d "${STAGE_DIR}/${part}" ]; then
    part_fs="${FS_TYPE:-erofs}"
    if [ "$part_fs" = "hybrid" ]; then
      case "$part" in
        my_*) part_fs="erofs" ;;
        *)    part_fs="ext4" ;;
      esac
    fi
    repack_partition_dir "$part" "${STAGE_DIR}/${part}" "${REPACK_DIR}/${part}.img" "$part_fs"
    printf '%-18s %-8s (%s)\n' "${part}.img" "$(du -h "${REPACK_DIR}/${part}.img" | awk '{print $1}')" "$part_fs" >> "$REPORT"
  elif [ -f "${REPACK_DIR}/${part}.img" ]; then
    printf '%-18s %s (passthrough)\n' "${part}.img" "$(du -h "${REPACK_DIR}/${part}.img" | awk '{print $1}')" >> "$REPORT"
  fi
done

log "Partition report:"
cat "$REPORT"
