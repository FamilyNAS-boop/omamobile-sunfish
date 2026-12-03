<!-- SPDX-License-Identifier: MIT -->
# Pixel 4a porting plan

## Source audit

Pinned OmaMobile base is `release-2026.11.24` (`4051b82268115eb9bf24d80c7478b2d35374e1d6`). The [Mobian sunfish port](https://github.com/miromraz/mobian-pixel4a-port) at `789679f25f859bd741d690fe221d1cc68a23444e` provides the most detailed recent hardware validation and a matching [Linux tree](https://github.com/miromraz/linux), `sunfish-venus-v7.2` at `01b1e25c05720f2b44d7bc81b7a5bb716ab4d601`. The [mainline bring-up](https://github.com/Abrikosi4/pixel4a-sunfish-mainline) at `a1e5c3f9df07a4a955a7639379371bd2e6b1dc8e` contains useful early patches, but its standalone touch driver is superseded by stmfts5. The [postmarketOS port](https://github.com/miromraz/pmaports-sunfish) at `51ce2db655fceeaa60b4c864265b5d18d7170928` supplies an older, useful package and boot reference. These four repositories were cloned and inspected. Its README and deviceinfo do not establish physical success for this new image.

## Architecture

Use the Mobian-matched mainline source and DTB, the documented Qualcomm U-Boot chain, and OmaMobile's Arch Linux ARM and Hyprland packages. The stock bootloader starts an Android header-v0 image containing sunfish U-Boot. U-Boot reads a nested EFI partition inside userdata. systemd-boot loads an ARM64 EFI zboot image, sunfish DTB and initramfs. The root filesystem uses the documented 4096-byte logical-sector layout and 537919488-byte root offset. U-Boot is pinned to `sm7150-mainline/u-boot` commit `f8c04469e8284aa2f1691a30aa3b7dc59fa0b8cd`.

The current generic OmaMobile installer has a different boot layout, so the descriptor uses an experimental method that its install and flash paths reject. No slot flag, DTBO, or userdata write is automated. The Mobian reference reports needing to erase stock DTBO, which is not appropriate for a temporary, non-destructive test. A safe temporary boot path has yet to be demonstrated on a physical sunfish.

## Hardware decisions

The selected tree includes the sunfish OLED, STM touch, Adreno DRM, UFS, WCN3990, Type-C, buttons, battery gauge, audio and sensor nodes. Mesa must be rebuilt with Freedreno and Turnip for Adreno. The current OmaMobile Mesa package enables Panfrost only, so GPU acceleration in this image is unresolved. The Mobian report documents working display, touch, Wi-Fi, Bluetooth, audio, cameras and shallow suspend on its own image. Cellular registration, calls, SMS, mobile data and GPS remain blocked in that reference. Its sensors need patched HexagonRPC userspace. Device firmware is proprietary and is staged locally with checksums, outside public images.

The Mobian kernel DTS describes a 4.45 V battery. Its README warns that Google's mitigation limits charging to 3.95 V on affected devices. The port patch disables the Linux charger node and restricts Type-C sink advertisement to 5 V and 500 mA until pack detection and charge limits are validated. Autonomous PMIC or bootloader charging remains unknown. The patched DTB has been built and checked with fdtget. No physical charging claim follows from that check.

## Milestones

1. Build pinned kernel, modules, DTB and U-Boot reproducibly.
2. Produce a complete Arch Linux ARM OmaMobile root with a sunfish package, firmware supplied by its owner, working Freedreno Mesa and safe first-boot setup.
3. Assemble and inspect EFI and nested GPT artifacts without a device.
4. Establish a recoverable, attended first boot procedure and obtain physical logs.
5. Gate each hardware feature through device measurements before enabling persistent installation or upstream submission.

## Licenses

OmaMobile integration follows its MIT license. The Linux tree and modified DTS are GPL-2.0. Firmware redistribution requires separate rights and is omitted from committed source. Reference files are linked and attributed. Any copied postmarketOS recipe must retain its GPL terms.
