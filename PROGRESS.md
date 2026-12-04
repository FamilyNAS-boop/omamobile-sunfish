<!-- SPDX-License-Identifier: MIT -->
# Sunfish build progress

- ARM64 run [47393637904](https://github.com/FamilyNAS-boop/omamobile-sunfish/actions/runs/47393637904) restored completed kernel, U-Boot and package archives and resolved the Freedreno Mesa/Hyprland/Omarchy dependency plan. The shell package stopped at its permission portal test; the rootfs and image are not yet built.
- The portal service crashed on the installed PyGObject API: `GLibUnix.signal_add` is absent even though `GLibUnix` imports. This was reproduced locally before the fix. Portal, Bluetooth and fingerprint helpers now use `GLib.unix_signal_add`. The portal test reports a service exit directly and covers two concurrent requests. The complete portal suite passed three local runs, 48 checks each, including allow, deny, cancellation, timeout, locked state and concurrent responses. Bluetooth and fingerprint helper tests passed.
- The shell package is now 0.2.149-1, so CI rebuilds it while reusing valid earlier packages. The full shell suite after the portal test, libcamera, rootfs, first boot and image validation remain pending ARM64 CI; this host lacks the Qt runner needed for the complete shell suite. Package caches still exclude private signing keys and signatures.
- Next: run ARM64 CI, inspect the first new failure or validate the produced rootfs, nested image and SHA-256 files off-device.

Physical installation and the generic installer remain disabled. The Linux charger node remains disabled pending validated charging limits and behavior. Public CI images omit proprietary firmware; no physical hardware function has been verified.
