<!-- SPDX-License-Identifier: MIT -->
# Sunfish build progress

- ARM64 run [47338291393](https://github.com/FamilyNAS-boop/omamobile-sunfish/actions/runs/47338291393) compiled the kernel and U-Boot, packaged the boot image, and saved those artifacts. It failed in the Pixel 7 Pro AoC sensor proxy test because the installed PyGObject lacks `register_object_with_closures2`. No complete sunfish image is verified.
- The proxy now uses `Gio.DBusConnection.register_object`; both proxy and autorotate use `GLib.unix_signal_add`. The full sensor test passed locally with GLib 2.84/PyGObject 3.50, including private D-Bus autorotation and gyroscope streaming.
- Sunfish now builds an explicit package set for the full OmaMobile shell, Omarchy patches, widgets, native default apps, Mesa Freedreno, Hyprland, and device settings. It excludes Pixel 7 Pro AoC services, other device packages, modem and Waydroid packages. Sunfish rootfs requests `iio-sensor-proxy` and its ADSP listener for the compatible IIO path. Physical sensor operation and automatic rotation remain unverified.
- The workflow saves completed signed userspace packages and its CI-only local signing key after the package stage, including when a later package fails. Existing kernel and U-Boot caches remain. Next: run the updated ARM64 workflow; resolve the first actual failure, or inspect image validation logs, rootfs manifest and SHA-256 files if it succeeds.

Physical installation and the generic installer remain disabled. The Linux charger node remains disabled pending validated pack limits and charging behavior. Public CI images omit proprietary firmware; no hardware functionality is claimed.
