# Drop-In Overlays for Xiaomi 12X (`psyche`)

Any files placed under these directories are automatically merged into the corresponding partition during `steps/40-psyche-fod-haptics.sh` (preserving directory structure and permissions):

- `overlays/vendor/` — Goodix FOD tunnel library (`lib64/vendor.xiaomi.hardware.fx.tunnel@1.0.so`), `bin/psyche_extcmd`, O-Haptics vibrator HAL & VINTF XMLs (`etc/vintf/manifest/`), or `aw8697_haptic` firmware (`firmware/*_RTP.bin`).
- `overlays/system/` & `overlays/system_ext/` — NFC AIDL service modules, SELinux `.cil` policy overrides, or custom system apps.
- `overlays/product/` & `overlays/my_product/` — RRO overlays, custom wallpapers, or ColorOS feature XMLs.
