#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
source "${SCRIPT_DIR}/lib.sh"

mkdir -p "$DOWNLOAD_DIR" "$UPSTREAM_DIR"

clone_or_update() {
  local name="$1"
  local url="$2"
  local target="${UPSTREAM_DIR}/${name}"
  if [ -d "${target}/.git" ]; then
    log "Updating ${name}..."
    git -C "$target" pull --ff-only || true
  else
    log "Cloning ${name} from ${url}..."
    git clone --depth 1 "$url" "$target"
  fi
}

if [ "${APPLY_BRINA_FIXES:-true}" = "true" ]; then
  clone_or_update "BrinaOS" "$BRINA_REPO_URL"
fi

if [ "${APPLY_PIPA_SHIMS:-true}" = "true" ]; then
  clone_or_update "pipa-cos17-port" "$PIPA_REPO_URL"
fi

download_rom() {
  local label="$1"
  local url="$2"
  local out_file="$3"
  [ -n "$url" ] || die "${label} URL is empty."
  if [ -f "$out_file" ] && [ -s "$out_file" ]; then
    log "${label} already downloaded: ${out_file}"
    return 0
  fi
  log "Downloading ${label}..."
  aria2c -x 16 -s 16 -k 1M --file-allocation=none --continue=true \
    -d "$(dirname "$out_file")" -o "$(basename "$out_file")" "$url"
}

BASE_EXT="zip"
[[ "${BASE_ROM_URL:-}" == *.tgz* || "${BASE_ROM_URL:-}" == *.tar.gz* ]] && BASE_EXT="tgz"

download_rom "BASE ROM (psyche)" "${BASE_ROM_URL:-}" "${DOWNLOAD_DIR}/base_rom.${BASE_EXT}"
download_rom "PORT ROM (ColorOS 17)" "${PORT_ROM_URL:-}" "${DOWNLOAD_DIR}/port_rom.zip"

log "All sources fetched successfully."
