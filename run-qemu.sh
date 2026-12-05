#!/usr/bin/env bash
# Boots ErenOS in QEMU (text mode, serial console) with an emulated Intel e1000 network card.
# Exit with: poweroff, or Ctrl+A then X.
set -euo pipefail
IMAGES="${BR_DIR:-$HOME/buildroot}/output/images"

qemu-system-x86_64 \
  -kernel "$IMAGES/bzImage" \
  -drive file="$IMAGES/rootfs.ext2",format=raw \
  -append "root=/dev/sda console=ttyS0" \
  -netdev user,id=net0 \
  -device e1000,netdev=net0 \
  -nographic \
  -m 256
