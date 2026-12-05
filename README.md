<h1 align="center">ErenOS</h1>

<p align="center">
  <b>A minimal x86_64 Linux distribution built from source with Buildroot, with its own identity, init setup and system tools</b>
</p>

<p align="center">
  <img alt="Linux 6.18.7" src="https://img.shields.io/badge/Linux-6.18.7-FCC624?logo=linux&logoColor=black">
  <img alt="Buildroot 2026.02" src="https://img.shields.io/badge/Buildroot-2026.02-2E6DB4">
  <img alt="x86_64" src="https://img.shields.io/badge/target-x86__64-555">
  <img alt="QEMU" src="https://img.shields.io/badge/tested%20on-QEMU-FF6600?logo=qemu&logoColor=white">
  <img alt="BusyBox" src="https://img.shields.io/badge/userland-BusyBox-4B8BBE">
</p>

---

ErenOS is a small Linux distribution I built from scratch for my Operating Systems course (May 2026). It boots a Linux 6.18.7 kernel with a BusyBox userland, shows its own welcome screen, asks for a login on the serial console, and ships five custom administration commands. On the kernel side it adds a new system call, a custom loadable module with a debug parameter, its own kernel release name and a working network driver. The whole system was cross-compiled for **x86_64 on an ARM64 machine** (Apple M2), tested in QEMU and written to a USB drive that the UEFI boot manager recognizes as a boot device.

## Highlights

| | |
|---|---|
| **Kernel** | Linux 6.18.7, compressed `bzImage` of 6.3 MB |
| **Root filesystem** | `rootfs.ext2`, 60 MB, BusyBox + custom files |
| **Disk image** | `disk.img`, 300 MB (bootloader + kernel + rootfs) |
| **Build** | about 35 minutes with `make -j$(nproc)` |
| **Cross-architecture** | ARM64 host (Ubuntu 24.04 in VirtualBox on Apple M2) → x86_64 target |
| **Kernel changes** | new system call `hello_kernel()` (no. 548), module `eren_module.ko` with `eren_debug`, release `6.18.7-ErenOS`, Intel e1000 network driver |
| **Customization** | rootfs overlay: `inittab`, boot welcome script, `/bin/sh` fix, 5 commands |
| **Hardware test** | `disk.img` flashed with `dd` to a Kingston DataTraveler 3.0, listed by the UEFI Boot Manager |
| **Problems solved** | 7 build and deployment errors, documented below |
| **Report** | 11-section engineering report that lets another engineer rebuild the system from scratch |

## Build environment

```
macOS (Apple M2, ARM64)
└── VirtualBox 7.2.6
    └── Ubuntu 24.04 LTS (aarch64)         compilers, Buildroot source
        └── Buildroot 2026.02              cross-compiles the x86_64 kernel and rootfs
            └── QEMU (qemu-system-x86_64)  boots and tests ErenOS
```

Packages installed on the Ubuntu build machine:

```bash
sudo apt update && sudo apt install -y \
  git build-essential bison flex libncurses5-dev libssl-dev \
  bc unzip wget cpio rsync python3 gawk qemu-system-x86
```

## Quick start

```bash
git clone https://github.com/Mohamed-Yehia-ismail/ErenOS.git
cd ErenOS
./build.sh        # clones Buildroot 2026.02 to ~/buildroot if needed, applies ErenOS, builds
./run-qemu.sh     # boots ErenOS in the terminal
```

Login: **root** / **eren** (demo image). Leave QEMU with `poweroff`, or `Ctrl+A` then `X`.

## Repository layout

```
ErenOS/
├── build.sh                        full build: defconfig + ErenOS settings + overlay
├── run-qemu.sh                     boots the result in QEMU
├── configs/erenos.fragment         ErenOS Buildroot settings
├── configs/linux-erenos.fragment   ErenOS kernel options (release name, modules, e1000, PCI)
└── board/eren/myos/rootfs-overlay/ copied into the target filesystem at build time
    ├── etc/inittab                 boot sequence and consoles
    ├── etc/init.d/S99welcome       welcome banner at boot
    ├── bin/sh -> ash               shell symlink fix
    └── usr/bin/                    whoami-plus, netcheck, bootlog, sysinfo, safe-reboot
```

## How it is built

### 1. Base configuration

Buildroot starts from its QEMU x86_64 board configuration:

```bash
git clone https://gitlab.com/buildroot.org/buildroot.git
cd buildroot
make qemu_x86_64_defconfig
```

### 2. ErenOS settings (`make menuconfig` → System configuration)

| Option | Value | Effect |
|--------|-------|--------|
| System hostname | `ErenOS` | name shown at login and on the network |
| Enable root login with password | enabled | root must log in with a password |
| Root password | `eren` | stored hashed in `/etc/shadow` |
| `/bin/sh` | BusyBox default shell | `ash` is the system shell |
| Run a getty | `ttyS0`, 115200, vt100 | login prompt on the serial console (QEMU terminal) |
| Root filesystem overlay | `board/eren/myos/rootfs-overlay` | merges the custom files at build time |

The same settings are in [`configs/erenos.fragment`](configs/erenos.fragment), which `build.sh` applies automatically.

### 3. Rootfs overlay

Instead of editing the system after it boots (and losing the changes at the next build), every custom file lives in an overlay folder. Buildroot copies it into the target filesystem at the same paths.

- **`/etc/inittab`** runs the startup scripts, opens login prompts on `tty1` and the serial port `ttyS0`, reboots on Ctrl+Alt+Del and unmounts filesystems read-only on shutdown.
- **`/etc/init.d/S99welcome`** prints the ErenOS banner. BusyBox runs `S*` scripts in order, so `99` makes it the last message before the login prompt.
- **`/bin/sh -> ash`** fixes `login: can't execute '/bin/sh'` after a correct password.

### 4. Custom commands

Five shell tools in `/usr/bin`, callable from anywhere:

| Command | What it shows | How |
|---------|---------------|-----|
| `whoami-plus` | user, hostname, uptime, IP | reads `/proc/uptime`, converts seconds to minutes with `awk`, parses `ip addr` |
| `netcheck` | interface, IP, default gateway, ping result | `ip route` for the gateway, one ICMP packet to `127.0.0.1` → `OK` / `FAIL` |
| `bootlog` | last 20 kernel boot messages | `dmesg \| tail -20` from the kernel ring buffer |
| `sysinfo` | OS, kernel, architecture, CPU model, RAM | `uname -r`, `uname -m`, `/proc/cpuinfo`, `free` |
| `safe-reboot` | reboots after 5 seconds | gives time to cancel with `Ctrl+C` |

### 5. Kernel-level work (`make linux-menuconfig`)

| Task | What I did | How it is checked |
|------|------------|-------------------|
| New system call | added `hello_kernel()` as system call **548**; it returns `Hello from kernel` | called from user space by its number |
| Boot banner | `General setup → Local version` = `-ErenOS` (`CONFIG_LOCALVERSION`) | `uname -r` prints `6.18.7-ErenOS` |
| Kernel module | `eren_module.ko` prints a message when it is loaded | `insmod`, then `dmesg` |
| Kernel parameter | `eren_debug`, a debug parameter of the module | `insmod eren_module.ko eren_debug=1` |
| Network driver | Intel e1000 / e1000e, PHY and MII support and PCI, built in (`*`), not as modules | `ip a` shows `eth0`, `ping -c 3 8.8.8.8` succeeds |

The first boot printed `Starting network: timeout!`: QEMU emulated a network card, but the kernel had no driver for it. Enabling the e1000 driver alone was not enough; the interface only appeared after PHY and MII support were enabled too. The kernel options are in [`configs/linux-erenos.fragment`](configs/linux-erenos.fragment). The source of the system call patch and of the module is documented in the project report and is not part of this repository.

### 6. Build and run

```bash
make -j$(nproc) 2>&1 | tee ~/build.log
```

Output in `output/images/`: `bzImage` (kernel), `rootfs.ext2` (root filesystem), `disk.img` (full disk image) and `start-qemu.sh`.

```bash
qemu-system-x86_64 \
  -kernel output/images/bzImage \
  -drive file=output/images/rootfs.ext2,format=raw \
  -append "root=/dev/sda console=ttyS0" \
  -netdev user,id=net0 -device e1000,netdev=net0 \
  -nographic -m 256
```

Inside ErenOS:

```sh
uname -r            # 6.18.7-ErenOS
ip a                # eth0 is listed
ping -c 3 8.8.8.8   # network works
ps                  # PID 1 is BusyBox init
ls /etc/init.d      # S01syslogd, S02klogd, S40network, ..., S99welcome
```

### 7. Writing to a USB drive

```bash
sudo dd if=output/images/disk.img of=/dev/sdb bs=1M status=progress && sync
```

The USB drive (GPT, passed from macOS to the Ubuntu VM through VirtualBox) then appeared in the UEFI Boot Manager as `UEFI Kingston DataTraveler 3.0`, which confirms a valid boot sector.

## Troubleshooting log

| # | Problem | Root cause | Fix |
|--:|---------|------------|-----|
| 1 | `edk2` build fails (error 7000) | the EFI firmware package does not cross-build from ARM64 to x86_64 | switched from `qemu_x86_64_efi_defconfig` to `qemu_x86_64_defconfig` |
| 2 | glibc configure cannot read the `bison` version | detection fails on the ARM64 host | `make BISON=/usr/bin/bison YACC=/usr/bin/yacc` |
| 3 | endless loop in `host-dtc` | parallel `make -j` jobs collide in the device-tree-compiler build | `rm -rf output/build/host-dtc-1.7.2 && make` (single job for that package) |
| 4 | root password rejected at login | editing `/etc/shadow` with `sed` did not produce a valid hash | set the password in `make menuconfig` and rebuild |
| 5 | cannot flash the USB drive from macOS | `disk.img` lives inside the Ubuntu VM | passed the USB drive through to the VM and flashed it there with `dd` |
| 6 | drag and drop from the VM does not work | VirtualBox Guest Additions limits on Apple Silicon | moved the files through cloud storage |
| 7 | build stops with `No space left on device` | the VM disk (24 GB) is too small for a Buildroot build | grew the disk to 60 GB (below) |

**Growing the VM disk (problem 7)** in two steps:

```bash
# on macOS: grow the virtual disk file
VBoxManage modifyhd "Ubuntu.vdi" --resize 61440

# inside Ubuntu: grow the partition, the LVM volume and the filesystem (online)
sudo growpart /dev/sda 3
sudo lvextend -l +100%FREE /dev/ubuntu-vg/ubuntu-lv
sudo resize2fs /dev/mapper/ubuntu--vg-ubuntu--lv
```

## What I learned

- How a Linux system is assembled: toolchain, kernel, init, userland and root filesystem
- How user space reaches the kernel (system calls) and how the kernel is extended at run time (modules and their parameters)
- Why hardware needs the right driver and subsystems in the kernel, even when the emulator provides the device
- Cross-compiling for a different CPU architecture and debugging host-specific build failures
- BusyBox init (`inittab`, `rcS`, ordered `S*` scripts) and serial-console logins
- Reproducible customization with a rootfs overlay instead of manual changes
- Disk images, partitions, LVM and writing bootable media

## Author

**Mohamed Yehia Ismail Abdelrahman** · Software Engineering, Beykoz University
[LinkedIn](https://www.linkedin.com/in/mohamed-yehia-ismail) · [GitHub](https://github.com/Mohamed-Yehia-ismail)
