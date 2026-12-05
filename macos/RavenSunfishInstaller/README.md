<!-- SPDX-License-Identifier: MIT -->
# Raven Sunfish Installer

Native Apple Silicon macOS 13+ SwiftUI companion for the experimental Pixel 4a (`sunfish`) port. The five sections cover preparation, read-only diagnostics, installation status, recovery readiness, and build updates. Installation, recovery writes, device updates, reboot, and charging controls are deliberately unavailable. The sunfish descriptor has no writable boot images, and physical boot-chain, partition, rollback, and hardware safety validation are incomplete.

The app detects one connected phone through ADB or Fastboot. It reads the model/codename, Android battery percentage, and Fastboot bootloader unlock and slot values where available. ADB USB debugging authorization is required for Android mode. Install Google's Android platform tools separately (`adb` and `fastboot` in `/opt/homebrew/bin`, `/usr/local/bin`, or `/usr/bin`). The app never invokes a device-write command.

Preparation checks the successful `sunfish-arm64-build.yml` workflow on `port/sunfish`, downloads its unexpired `sunfish-experimental-<run_id>` artifact, and verifies all files listed in `SHA256SUMS`. The verified cache is under `~/Library/Caches/RavenSunfishInstaller/artifacts/<artifact_id>`. GitHub may require an Actions-read token for artifact downloads; enter it in the app for the current session. The token is not saved or exported. This artifact is firmware-free and experimental, even when checksums pass. The app also checks owner-supplied firmware against the pinned `sunfish/firmware/device.sha256` and the WCN3990 board database hash. It never uploads firmware.

Build on an Apple Silicon Mac with Swift and the macOS SDK:

```sh
swift build --package-path macos/RavenSunfishInstaller -c release
macos/RavenSunfishInstaller/scripts/package-app.sh /path/to/output
```

Open `Raven Sunfish Installer.app` from the output directory. The bundle is ad-hoc signed for local use; it is not notarized for distribution. The build uses only Apple frameworks and Swift Package Manager, with no external Swift packages. The app does not build or change OmaMobile images or VM configurations.
