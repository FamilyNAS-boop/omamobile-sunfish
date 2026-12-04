<!-- SPDX-License-Identifier: MIT -->
# Sunfish build progress

- GitHub Actions run [47334378582](https://github.com/FamilyNAS-boop/omamobile-sunfish/actions/runs/47334378582) built the sunfish kernel and U-Boot, then failed while packaging U-Boot because Ubuntu's `mkbootimg` could not import `gki.generate_gki_certificate`. No complete rootfs or image from that run is verified.
- Packaging now invokes AOSP `system/tools/mkbootimg` pinned to `d2bb0af5ba6d3198a3e99529c97eda1be0b5a093`. `sunfish/build check` runs an actual v0 boot image probe before compilation. The probe passed twice locally, including payload and image ID checks. Bash syntax, Python compilation, workflow YAML parsing and `git diff --check` passed locally.
- The ARM64 workflow now saves validated kernel artifacts and the completed U-Boot image immediately after those stages, allowing later failures to reuse them. Existing source and package caching remains enabled. Build logs, release artifacts and SHA-256 files remain workflow outputs.
- Next: run the updated workflow. If it fails, inspect its first failing build step and fix that failure. If it succeeds, inspect the uploaded rootfs manifest, off-device image validation logs, and SHA-256 checksums. Physical boot and hardware features remain unverified.

The Linux charger node remains disabled pending validated pack limits and charging behavior. The generic installer remains disabled. Public CI artifacts omit proprietary firmware and do not establish Wi-Fi, Bluetooth, graphics, charging, or other physical hardware operation.
