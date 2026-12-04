<!-- SPDX-License-Identifier: MIT -->
# Native build on an Apple Silicon M4 Mac

Run an **ARM64 Linux VM** on the M4 Mac. Ubuntu Server 24.04 ARM64 in UTM or VMware Fusion is suitable. Allocate at least 4 CPU cores, 16 GiB RAM and 100 GiB of VM disk. Install Docker inside the VM. Run the build as your normal Linux user. The macOS host does not run the build commands directly.

In the VM, install the tools used by the [native ARM64 workflow](../.github/workflows/sunfish-arm64-build.yml):

```sh
sudo apt-get update
sudo apt-get install -y --no-install-recommends \
  bc bison bsdextrautils build-essential cpio curl device-tree-compiler dosfstools \
  e2fsprogs fdisk flex gawk git gnupg kmod libarchive-tools libelf-dev \
  libssl-dev libgnutls28-dev mtools mkbootimg openssl pkg-config python3 python3-setuptools \
  rsync swig util-linux xxd zstd docker.io
sudo usermod -aG docker "$USER"
```

Sign out of the VM session and sign back in for Docker group access. Check `uname -m` prints `aarch64` and `docker info` succeeds. Obtain this source checkout in the VM. If the existing `out/sunfish` artifacts are available, copy that directory into the checkout and run the SHA-256 checks below. The build command reuses the kernel and boot images when they are present. A fresh checkout builds them once.

```sh
cd omamobile
(cd out/sunfish/kernel && sha256sum -c SHA256SUMS)
(cd out/sunfish && sha256sum -c SHA256SUMS)
sunfish/build check
sunfish/build all
```

For a fresh checkout, omit the first two checksum commands until the build produces those files. The package cache is in `out/sunfish/cache`. The completed experimental image set is in `out/sunfish/releases/<checksum>/` and contains a compressed Arch Linux ARM rootfs, nested disk image, kernel package, U-Boot image, diagnostic image, manifests, and `SHA256SUMS`.

Proprietary firmware stays local. To include firmware from an authorized source, set `SUNFISH_FIRMWARE_TREE` to the extracted sunfish firmware tree and `SUNFISH_WIFI_BOARD` to its matching WCN3990 board database before `sunfish/build all`. The staging script checks pinned SHA-256 digests. Keep firmware-containing images and logs private. The GitHub Actions workflow supplies no proprietary firmware and publishes firmware-free experimental artifacts.

The build validates the compressed rootfs, ext4 filesystem, boot payloads, nested GPT and checksums off-device. These checks do not establish that the image boots on a phone. The generic installer remains disabled, and the Linux charger node remains disabled while pack-specific and bootloader charging behavior are unresolved.
