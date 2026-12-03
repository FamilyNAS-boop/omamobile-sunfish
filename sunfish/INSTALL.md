<!-- SPDX-License-Identifier: MIT -->
# Installation status

A physical installation procedure is not available yet. The current image assembly is incomplete and the generic OmaMobile installer rejects this device. The reference boot path modifies boot images, DTBO and userdata and therefore is unsuitable as a non-destructive first test. No command in this repository performs those device writes for sunfish.

Before an installation runbook can be issued, build a complete image, inspect the exact Pixel 4a partition map, verify the stock firmware and rollback images, establish bootloader slot behavior, and test the recovery path on an attended device. Do not use a Pixel 4 or Pixel 7 Pro image on sunfish.
