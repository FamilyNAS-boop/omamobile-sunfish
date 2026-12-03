<!-- SPDX-License-Identifier: MIT -->
# Testing and compatibility

| Component | Evidence for this port | Status |
| --- | --- | --- |
| Kernel config and sunfish DTB | Cross-configured and DTB compiled with `google,sunfish` | Build-tested |
| RAM diagnostic initramfs | Deterministic archives compared, AArch64 ELF inspected and run under qemu-user outside PID 1 | Build-tested |
| EFI kernel and modules | GCC cross-build completed, PE32+ ARM64 image and 7.1.0-sm7150+ module tree produced | Build-tested |
| U-Boot boot image | Qualcomm U-Boot cross-built and header-v0 package validation passed | Build-tested |
| OmaMobile rootfs and full image | Userspace builder missing | Unsupported in current source |
| OLED, touch, GPU, Wi-Fi, Bluetooth, USB-C, buttons | Supported in cited Mobian image; no test of this build | Expected, untested |
| Audio, microphones, sensors, cameras, fingerprint | Vary by reference version and userspace stack | Partially supported in references, untested here |
| Battery gauge and charging | DTS adapted; charging driver disabled | Partial, untested |
| Suspend and resume | Shallow suspend reported by Mobian | Expected, untested |
| Cellular calls, SMS, data and GPS | Mobian reports blocked radio registration and GPS RF | Unsupported |

No physical device or its partitions were accessed. For hardware testing, collect a current partition map and factory recovery files from the owner, validate exact model and boot chain, and confirm a recovery procedure with the owner before any attended write. Obtain boot logs and feature measurements for this build before changing any row to verified on hardware.
