#!/usr/bin/env bash
# Builds ErenOS with Buildroot: kernel (bzImage), root filesystem and disk image.
# Usage: ./build.sh            (Buildroot is cloned to ~/buildroot if it is missing)
#        BR_DIR=/path ./build.sh
set -euo pipefail

BR_VERSION="${BR_VERSION:-2026.02}"
BR_DIR="${BR_DIR:-$HOME/buildroot}"
ROOT="$(cd "$(dirname "$0")" && pwd)"

if [ ! -d "$BR_DIR" ]; then
  git clone --branch "$BR_VERSION" --depth 1 https://gitlab.com/buildroot.org/buildroot.git "$BR_DIR"
fi

# Copy the ErenOS overlay into the Buildroot tree
mkdir -p "$BR_DIR/board/eren/myos"
rm -rf "$BR_DIR/board/eren/myos/rootfs-overlay"
cp -a "$ROOT/board/eren/myos/rootfs-overlay" "$BR_DIR/board/eren/myos/"
cp "$ROOT/configs/linux-erenos.fragment" "$BR_DIR/board/eren/myos/linux.fragment"

cd "$BR_DIR"
make qemu_x86_64_defconfig
cat "$ROOT/configs/erenos.fragment" >> .config
make olddefconfig

# BISON/YACC are passed explicitly: on ARM64 build hosts glibc's configure
# could not read the bison version (see Troubleshooting in README.md).
make -j"$(nproc)" BISON=/usr/bin/bison YACC=/usr/bin/yacc 2>&1 | tee "$ROOT/build.log"

echo
echo "Done. Images are in $BR_DIR/output/images/"
ls -lh output/images/
