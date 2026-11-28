#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
source "${SCRIPT_DIR}/lib.sh"

TOOLS_BIN="${WORK_DIR}/tools_bin"
mkdir -p "$TOOLS_BIN"

log "Installing system packages for Android ROM porting..."
sudo apt-get update -qq
sudo apt-get install -y -qq \
  aria2 attr brotli cpio curl e2fsprogs erofs-utils file git \
  jq lz4 p7zip-full python3 python3-pip rsync unzip wget xz-utils \
  zstd openjdk-17-jre-headless

# Optional sparse image tools (installed separately so a missing package never aborts core deps)
sudo apt-get install -y -qq android-sdk-libsparse-utils || true

# Install payload-dumper-go without hitting unauthenticated api.github.com 403 rate limits
if ! command -v payload-dumper-go >/dev/null 2>&1 && [ ! -x "${TOOLS_BIN}/payload-dumper-go" ]; then
  log "Downloading payload-dumper-go..."
  PD_URL=""
  if [ -n "${GITHUB_TOKEN:-}" ]; then
    PD_URL="$(curl -fsSL -H "Accept: application/vnd.github+json" \
      -H "Authorization: Bearer ${GITHUB_TOKEN}" \
      https://api.github.com/repos/ssut/payload-dumper-go/releases/latest \
      | jq -r '.assets[] | select(.name | test("linux_amd64\\.tar\\.gz$")) | .browser_download_url' | head -n1 || true)"
  fi
  if [ -z "$PD_URL" ]; then
    # Fallback: resolve latest tag via web redirect (not subject to API rate limit)
    LATEST_TAG="$(curl -fsSLI -o /dev/null -w '%{url_effective}' \
      https://github.com/ssut/payload-dumper-go/releases/latest | awk -F/ '{print $NF}')"
    if [ -n "$LATEST_TAG" ] && [ "$LATEST_TAG" != "latest" ]; then
      PD_URL="https://github.com/ssut/payload-dumper-go/releases/download/${LATEST_TAG}/payload-dumper-go_${LATEST_TAG#v}_linux_amd64.tar.gz"
    fi
  fi
  if [ -n "$PD_URL" ]; then
    log "Fetching ${PD_URL}..."
    curl -fsSL "$PD_URL" -o "${TOOLS_BIN}/pd.tar.gz"
    tar -xzf "${TOOLS_BIN}/pd.tar.gz" -C "$TOOLS_BIN"
    rm -f "${TOOLS_BIN}/pd.tar.gz"
    chmod +x "${TOOLS_BIN}/payload-dumper-go" || true
  else
    warn "Could not resolve payload-dumper-go URL; will rely on BrinaOS tools if available."
  fi
fi

# Add tools_bin to GITHUB_PATH if running inside GitHub Actions
if [ -n "${GITHUB_PATH:-}" ]; then
  echo "$TOOLS_BIN" >> "$GITHUB_PATH"
fi

log "Environment setup complete."
