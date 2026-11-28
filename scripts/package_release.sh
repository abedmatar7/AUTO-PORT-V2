#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
source "${SCRIPT_DIR}/lib.sh"

ensure_root
export PATH="${WORK_DIR}/tools_bin:${UPSTREAM_DIR}/BrinaOS/bin/Linux:${PATH}"

RELEASE_DIR="${OUT_DIR}/release"
ZIP_STAGE="${WORK_DIR}/zip_stage"
rm -rf "$RELEASE_DIR" "$ZIP_STAGE"
mkdir -p "$RELEASE_DIR" "$ZIP_STAGE/images"

log "Assembling super.img for ${DEVICE_CODENAME} (size=${SUPER_SIZE})..."

LPMAKE_ARGS=(
  --metadata-size "$SUPER_METADATA_SIZE"
  --super-name super
  --metadata-slots "$SUPER_METADATA_SLOTS"
  --device "super:${SUPER_SIZE}"
  --group "${SUPER_GROUP_NAME}_a:${SUPER_GROUP_SIZE}"
  --group "${SUPER_GROUP_NAME}_b:${SUPER_GROUP_SIZE}"
  --virtual-ab
)

TOTAL_LOGICAL_BYTES=0
for img in "${REPACK_DIR}"/*.img; do
  [ -e "$img" ] || continue
  part="$(basename "$img" .img)"
  case "$part" in
    boot|vendor_boot|dtbo) continue ;;
  esac
  sz="$(stat -c%s "$img")"
  TOTAL_LOGICAL_BYTES=$((TOTAL_LOGICAL_BYTES + sz))
  LPMAKE_ARGS+=(
    --partition "${part}_a:none:${sz}:${SUPER_GROUP_NAME}_a"
    --image "${part}_a=${img}"
    --partition "${part}_b:none:0:${SUPER_GROUP_NAME}_b"
  )
done

log "Total logical partition payload: $((TOTAL_LOGICAL_BYTES / 1024 / 1024)) MiB / $((SUPER_GROUP_SIZE / 1024 / 1024)) MiB"
if [ "$TOTAL_LOGICAL_BYTES" -ge "$SUPER_GROUP_SIZE" ]; then
  die "Logical partitions exceed psyche super group size! Try FS_TYPE=erofs or trim bloat."
fi

if command -v lpmake >/dev/null 2>&1; then
  lpmake "${LPMAKE_ARGS[@]}" --sparse --output "${ZIP_STAGE}/images/super.img"
else
  die "lpmake binary not found in PATH or BrinaOS/bin/Linux."
fi

# Copy psyche boot/vendor_boot/dtbo images
for bimg in boot vendor_boot dtbo; do
  if [ -f "${REPACK_DIR}/${bimg}.img" ]; then
    cp -f "${REPACK_DIR}/${bimg}.img" "${ZIP_STAGE}/images/${bimg}.img"
  elif [ -f "${BASE_IMG_DIR}/${bimg}.img" ]; then
    cp -f "${BASE_IMG_DIR}/${bimg}.img" "${ZIP_STAGE}/images/${bimg}.img"
  fi
done

# Copy recovery flasher META-INF
cp -a "${REPO_ROOT}/device/psyche/META-INF" "${ZIP_STAGE}/"

TAG="${RELEASE_TAG:-cos17-psyche-local}"
ZIP_NAME="${BRANDING:-maxos}-cos17-${DEVICE_CODENAME}-${FS_TYPE:-ext4}-${TAG}.zip"
FULL_ZIP="${OUT_DIR}/${ZIP_NAME}"

log "Creating flashable zip: ${ZIP_NAME}..."
(cd "$ZIP_STAGE" && zip -r -1 "$FULL_ZIP" META-INF images >/dev/null)

# Split into 1.9 GiB parts if larger than 1.95 GiB (GitHub Release 2 GB per-file limit)
MAX_BYTES=$((1950 * 1024 * 1024))
ZIP_BYTES="$(stat -c%s "$FULL_ZIP")"

if [ "$ZIP_BYTES" -gt "$MAX_BYTES" ]; then
  log "Archive is $((ZIP_BYTES / 1024 / 1024)) MiB (> 1950 MiB); splitting into 1900 MiB chunks..."
  split -b 1900M -d -a 3 "$FULL_ZIP" "${RELEASE_DIR}/${ZIP_NAME}."
else
  mv "$FULL_ZIP" "${RELEASE_DIR}/${ZIP_NAME}"
fi

(cd "$RELEASE_DIR" && sha256sum ./* > SHA256SUMS.txt)
log "Release files ready in ${RELEASE_DIR}:"
ls -lh "$RELEASE_DIR"
