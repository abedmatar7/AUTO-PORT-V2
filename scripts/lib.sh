#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK_DIR="${REPO_ROOT}/work"
DOWNLOAD_DIR="${REPO_ROOT}/downloads"
UPSTREAM_DIR="${REPO_ROOT}/upstream"
OUT_DIR="${REPO_ROOT}/out"

BASE_IMG_DIR="${WORK_DIR}/base_imgs"
PORT_IMG_DIR="${WORK_DIR}/port_imgs"
STAGE_DIR="${WORK_DIR}/stage"
MNT_DIR="${WORK_DIR}/mnt"
REPACK_DIR="${WORK_DIR}/repacked_imgs"

# shellcheck source=../config/psyche.conf
source "${REPO_ROOT}/config/psyche.conf"

log()  { printf '[%s] [INFO] %s\n' "$(date -u +%H:%M:%S)" "$*"; }
warn() { printf '[%s] [WARN] %s\n' "$(date -u +%H:%M:%S)" "$*" >&2; }
die()  { printf '[%s] [ERR ] %s\n' "$(date -u +%H:%M:%S)" "$*" >&2; exit 1; }

ensure_root() {
  if [ "${EUID:-$(id -u)}" -ne 0 ]; then
    die "This script must be run as root (use sudo -E)."
  fi
}

# Detect filesystem type of a raw partition image
detect_img_fs() {
  local img="$1"
  local magic
  magic="$(file -b "$img" 2>/dev/null || true)"
  if echo "$magic" | grep -qi "Android sparse"; then
    echo "sparse"
  elif echo "$magic" | grep -qi "EROFS"; then
    echo "erofs"
  elif echo "$magic" | grep -qiE "ext[234]"; then
    echo "ext4"
  elif echo "$magic" | grep -qi "F2FS"; then
    echo "f2fs"
  else
    echo "unknown"
  fi
}

# Convert sparse image to raw in-place if needed
unsparse_if_needed() {
  local img="$1"
  if [ "$(detect_img_fs "$img")" = "sparse" ]; then
    log "Unsparsing $(basename "$img")..."
    simg2img "$img" "${img}.raw"
    mv -f "${img}.raw" "$img"
  fi
}

# Extract an ext4/erofs/f2fs partition image into a writable staging directory
extract_partition_img() {
  local img="$1"
  local dest="$2"
  local name
  name="$(basename "$img" .img)"

  unsparse_if_needed "$img"
  rm -rf "$dest"
  mkdir -p "$dest"

  local fs
  fs="$(detect_img_fs "$img")"
  log "Extracting ${name}.img (fs=${fs}) -> ${dest}"

  case "$fs" in
    erofs)
      if command -v extract.erofs >/dev/null 2>&1; then
        extract.erofs -i "$img" -x -o "$dest" >/dev/null
        # extract.erofs may nest under <dest>/<name> or <dest>/config
        if [ -d "${dest}/${name}" ]; then
          shopt -s dotglob
          mv "${dest}/${name}"/* "$dest/" || true
          rmdir "${dest}/${name}" || true
          shopt -u dotglob
        fi
      else
        local mnt="${MNT_DIR}/${name}"
        mkdir -p "$mnt"
        mount -t erofs -o ro,loop "$img" "$mnt"
        cp -a "$mnt/." "$dest/"
        umount "$mnt"
      fi
      ;;
    ext4|f2fs)
      local mnt="${MNT_DIR}/${name}"
      mkdir -p "$mnt"
      mount -o ro,loop "$img" "$mnt"
      cp -a "$mnt/." "$dest/"
      umount "$mnt"
      ;;
    *)
      warn "Unknown filesystem for ${img}; attempting 7z extraction fallback..."
      7z x -y -o"$dest" "$img" >/dev/null || die "Failed to extract ${img}"
      ;;
  esac
}

# Repack a staged directory into an ext4 or erofs image
repack_partition_dir() {
  local name="$1"
  local src_dir="$2"
  local out_img="$3"
  local fs_type="${4:-ext4}"
  local fs_config="${WORK_DIR}/config/${name}_fs_config"
  local file_contexts="${WORK_DIR}/config/${name}_file_contexts"

  rm -f "$out_img"
  mkdir -p "$(dirname "$out_img")"

  if [ "$fs_type" = "erofs" ]; then
    log "Repacking ${name} as EROFS..."
    local args=(-zlz4hc,9 -T 1230768000 --mount-point "/${name}")
    if [ -s "$fs_config" ] && mkfs.erofs --help 2>&1 | grep -q -- '--fs-config-file'; then
      args+=(--fs-config-file "$fs_config")
    fi
    if [ -s "$file_contexts" ] && mkfs.erofs --help 2>&1 | grep -q -- '--file-contexts'; then
      args+=(--file-contexts "$file_contexts")
    fi
    mkfs.erofs "${args[@]}" "$out_img" "$src_dir" >/dev/null
  else
    local used_kb extra_mb size_bytes
    used_kb="$(du -sk "$src_dir" | awk '{print $1}')"
    if [ "$used_kb" -lt 65536 ]; then
      # Small partitions (<64 MB): avoid wasting 160 MB each
      extra_mb=12
    else
      # Proportional 15% ext4 metadata/inode overhead + 64 MB rw headroom
      extra_mb=$(( (used_kb / 1024) * 15 / 100 + 64 ))
    fi
    log "Repacking ${name} as ext4 (used=$((used_kb / 1024))MB, +${extra_mb}MB headroom)..."
    size_bytes=$(( (used_kb * 1024) + (extra_mb * 1024 * 1024) ))
    # Align to 4096 bytes
    size_bytes=$(( ((size_bytes + 4095) / 4096) * 4096 ))
    if command -v make_ext4fs >/dev/null 2>&1 && [ -f "$fs_config" ] && [ -f "$file_contexts" ]; then
      make_ext4fs -J -T 1230768000 -S "$file_contexts" -C "$fs_config" -l "$size_bytes" -a "/${name}" "$out_img" "$src_dir"
    else
      truncate -s "$size_bytes" "$out_img"
      mke2fs -t ext4 -m 0 -b 4096 -L "$name" -d "$src_dir" -F "$out_img" >/dev/null
      e2fsck -fy "$out_img" >/dev/null || true
    fi
  fi
}

# Set or replace a key=value property in a build.prop file
set_prop() {
  local file="$1"
  local key="$2"
  local val="$3"
  mkdir -p "$(dirname "$file")"
  touch "$file"
  if grep -qE "^${key}=" "$file"; then
    sed -i "s|^${key}=.*|${key}=${val}|g" "$file"
  else
    printf '%s=%s\n' "$key" "$val" >> "$file"
  fi
}
