<!-- SPDX-License-Identifier: MIT -->
# OmaMobile for Pixel 4a (sunfish)

Experimental source port for Qualcomm SM7150. This tree pins a sunfish kernel and U-Boot and provides a RAM diagnostic initramfs, local firmware staging and image assembly components. See [PORTING_PLAN.md](PORTING_PLAN.md), [BUILD.md](BUILD.md), [TESTING.md](TESTING.md) and [KNOWN_ISSUES.md](KNOWN_ISSUES.md) for status.

The regular OmaMobile installer does not handle this boot chain. The descriptor rejects that path. No image here has been verified on a physical phone.
