<!-- SPDX-License-Identifier: MIT -->
# Known issues

- Kernel, modules, DTB, U-Boot boot image and diagnostic initramfs built. No complete OmaMobile rootfs or full disk artifact has been produced yet. The build orchestrator still lacks its userspace builder.
- The upstream OmaMobile Mesa recipe currently builds Panfrost drivers only. Adreno acceleration is unverified until a Freedreno package is built.
- No physical Pixel 4a tests have been run. Boot, display, input, radio, audio, sensors, power and charging remain unverified for this port.
- The Mobian reference reports cellular and GPS failure, and shallow suspend. The older postmarketOS reference reports additional audio and sensor gaps.
- The charging patch intentionally disables the Linux charger driver. Actual power behavior needs measurement and pack-specific limits before enabling charging.
- Stock DTBO interferes with the reference U-Boot chain. Temporary `fastboot boot` of this assembled image is unproven. Do not infer a reversible test from the existence of an Android boot image.
- Firmware staging needs locally supplied, checksum-matched blobs. Public images cannot include those files.

- The full-image GitHub Actions job is pending the userspace builder. Current CI checks source and the RAM diagnostic only.
