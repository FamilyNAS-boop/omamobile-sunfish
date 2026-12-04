<!-- SPDX-License-Identifier: MIT -->
# Sunfish build progress

- [ARM64 run 47400015959](https://github.com/FamilyNAS-boop/omamobile-sunfish/actions/runs/47400015959): all 337 `omamobile-shell` checks passed; dependency installation then failed. Verbose pacman diagnostics identified custom `mesa` versus `mesa-aurora`: Aquamarine required `libgbm.so=1-64`, which Mesa shipped but did not declare.
- Mesa 1:26.2.4-1.6 declares its real GBM SONAME. The compositor preflight checks package metadata and the library ELF SONAME. Failed dependency transactions now retain full pacman and `--debug` logs in CI artifacts. Local dependency, cache and rootfs resolver regressions passed.
- [ARM64 diagnostic 47407524900](https://github.com/FamilyNAS-boop/omamobile-sunfish/actions/runs/47407524900) rebuilt Mesa and passed the complete shell dependency installation transaction. It checked `libgbm.so=1-64`, custom Mesa installed, and `mesa-aurora` absent; package archives and transaction logs were retained.
- Next: run the full ARM64 workflow with cached kernel, U-Boot and unchanged package archives; inspect shell packaging, remaining packages, rootfs, image assembly and off-device checksums. Image and physical hardware function remain unverified.

Physical installation and the generic installer remain disabled. The Linux charger node remains disabled pending validated charging limits and behavior. Public CI images omit proprietary firmware; no physical hardware function has been verified.
