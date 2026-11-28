#!/usr/bin/env bash
# Step 20: Adapt SM8250 Xiaomi shims from Stefan-Atanasov/pipa-cos17-port (excluding tablet steps)

if [ "${APPLY_PIPA_SHIMS:-true}" != "true" ] || [ ! -d "${UPSTREAM_DIR}/pipa-cos17-port" ]; then
  log "Skipping pipa-cos17-port Xiaomi shims."
  return 0
fi

PIPA_DIR="${UPSTREAM_DIR}/pipa-cos17-port"
log "Inspecting pipa-cos17-port SM8250 Xiaomi subsystem directories..."
log "Explicitly excluding tablet-only steps: ${PIPA_SKIP_STEPS[*]}"

# Copy UIFirst SEPolicy rules if present
if [ -d "${PIPA_DIR}/maintainer/uifirst-policy" ]; then
  mkdir -p "${STAGE_DIR}/system_ext/etc/selinux"
  find "${PIPA_DIR}/maintainer/uifirst-policy" -name '*.cil' -exec cp -f {} "${STAGE_DIR}/system_ext/etc/selinux/" \; || true
fi

# Merge Xiaomi touch / displayfeature / chargershim configs when compatible
for subsys in xmtouch displayfeature chargershim misound; do
  if [ -d "${PIPA_DIR}/maintainer/${subsys}" ]; then
    log "Found pipa-cos17-port subsystem reference: maintainer/${subsys} (copying .rc/.xml overlays if present)"
    find "${PIPA_DIR}/maintainer/${subsys}" -maxdepth 2 -name '*.rc' \
      -exec cp -f {} "${STAGE_DIR}/system_ext/etc/init/" \; 2>/dev/null || true
  fi
done
