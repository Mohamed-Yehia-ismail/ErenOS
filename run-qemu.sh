#!/usr/bin/env bash
# Boots ErenOS in QEMU (text mode, serial console). Exit with: poweroff, or Ctrl+A then X.
set -euo pipefail
IMAGES="${BR_DIR:-$HOME/buildroot}/output/images"

qemu-system-x86_64 \
  -kernel "$IMAGES/bzImage" \
  -drive file="$IMAGES/rootfs.ext2",format=raw \
  -append "root=/dev/sda console=ttyS0" \
  -nographic \
  -m 256
