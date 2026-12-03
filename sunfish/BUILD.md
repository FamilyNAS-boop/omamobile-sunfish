<!-- SPDX-License-Identifier: MIT -->
# Building

Use an x86_64 Linux host with an AArch64 cross compiler, or an AArch64 Linux host, including a Linux VM on Apple Silicon. `sunfish/build all` is the intended command from the repository root. It currently stops before a full image because `sunfish/userspace/build` is absent. `sunfish/build kernel`, `sunfish/build bootloader` and `sunfish/build diagnostic` are independent stages. They cache downloaded sources and place outputs under `out/sunfish-port`. `sunfish/build check` reports missing tools.

The kernel build needs GCC AArch64, binutils, bison, flex, m4, hexdump, bc, dtc, libelf development headers and compression tools. U-Boot needs its own host tools. No proprietary firmware is downloaded by these stages. The kernel stage produces `vmlinuz.efi`, DTB, modules and a local package and has completed on an x86_64 cross-build host. The U-Boot stage also completed and its Android header was validated. Artifact SHA-256 files are written by the scripts. Verify each checksum before interpreting any output.

The root filesystem must use Arch Linux ARM with OmaMobile's shell, Hyprland and package repository. The current common Mesa PKGBUILD enables Panfrost, so a sunfish build must supply a Freedreno-capable Mesa package before GPU claims or a release. The release builder's rootfs and image steps are unfinished.
