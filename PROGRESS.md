<!-- SPDX-License-Identifier: MIT -->
# Sunfish build progress

## Implemented

- `.github/workflows/sunfish-arm64-build.yml` runs the existing `sunfish/build all` pipeline on a native `ubuntu-24.04-arm` GitHub runner. It installs build tools, caches source and package downloads, builds the local package repository including Mesa Freedreno, Hyprland and libcamera, assembles the Arch Linux ARM rootfs and experimental nested image, verifies hashes and layout, and uploads logs and artifacts. The workflow is manually triggered and contains no device commands.
- `sunfish/build all` reuses valid local kernel, U-Boot and diagnostic outputs. Its release now includes the compressed rootfs and SHA-256 file alongside the nested image. `tools/lib/alarm.sh` permits native AArch64 hosts to run the Arch container without an emulator registration.
- `sunfish/boot/validate-disk` checks GPT header and table CRCs, 4096-byte sector layout, the ESP and root partition offsets, the FAT32 boot sector, and the ext4 superblock from a compressed image. The [Apple Silicon VM procedure](sunfish/BUILD-APPLE-SILICON.md) covers a native ARM64 Linux VM on an M4 Mac.

## Validation completed here

- Both workflow YAML files parsed. Bash syntax checks passed. The disk validator passed against an off-device synthetic 4096-byte-sector image. Existing kernel, DTB, U-Boot and diagnostic output checksums passed in the prior build. No physical hardware was accessed.
- The full native ARM64 workflow has **not** run, and Mesa, the rootfs and nested disk have **not** compiled successfully in this workspace. This workspace is x86_64, lacks its required AArch64 container handler, and has roughly 2 GiB of free disk. GitHub Actions artifact availability and package compilation are unverified.

## Exact next steps

1. Trigger **Sunfish native ARM64 image build** with `workflow_dispatch` on a repository with native `ubuntu-24.04-arm` runners, or follow `sunfish/BUILD-APPLE-SILICON.md` in an ARM64 Linux VM with at least 100 GiB disk.
2. Inspect the uploaded build log for Mesa, Hyprland, libcamera and rootfs package results. If the build succeeds, verify the rootfs manifest lists `mesa`, `vulkan-freedreno`, `hyprland` and `omamobile-shell` from the local package repository.
3. Read the checksum and image-check logs, inspect the compressed ext4 rootfs and nested disk off-device, and retain the matching `SHA256SUMS` files. Resolve any build or validation failure before using an artifact.
4. For a private local build needing hardware firmware, supply `SUNFISH_FIRMWARE_TREE` and `SUNFISH_WIFI_BOARD` from an authorized source. The staging script checks pinned digests. The public CI artifacts contain no proprietary firmware and therefore cannot establish hardware operation.

The Linux charger remains disabled by `sunfish/kernel/sunfish-charger.patch`. Battery pack limits and bootloader or PMIC charging behavior remain unresolved. The generic installer remains disabled for sunfish. No physical boot, charging or other hardware functionality has been verified.

## Publication and workflow access

The `port/sunfish` branch was published to `FamilyNAS-boop/omamobile-sunfish`. GitHub reports it as the default branch and serves `.github/workflows/sunfish-arm64-build.yml` from that branch. GitHub currently lists **zero registered workflows** in the repository. `gh workflow run sunfish-arm64-build.yml --ref port/sunfish` returned HTTP 404, and the connected integration received HTTP 403 when reading repository Actions settings. The native ARM64 workflow has **not** started, and no CI compilation or image result exists.

To unblock dispatch, check **Repository → Settings → Actions → General** on GitHub and enable Actions and the allowed actions for this repository. In the GitHub connection settings, grant this repository **Actions read/write** access if that permission is offered, then reconnect the account. After GitHub lists the workflow under **Actions**, dispatch it on `port/sunfish` and inspect its run, build logs, and artifact checksums. No physical installation is enabled.

Existing local kernel and boot artifacts and their SHA-256 files remain in `out/sunfish/`. Local build and validation logs remain in ignored `out/sunfish/logs/` with a separate `SHA256SUMS`. No proprietary firmware was published.
