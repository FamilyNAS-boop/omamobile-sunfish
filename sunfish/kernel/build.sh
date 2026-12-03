#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Build userspace-independent kernel artifacts from the documented sunfish tree.
set -euo pipefail
umask 022
[[ $# == 1 ]] || { echo "usage: $0 OUTPUT_DIRECTORY" >&2; exit 2; }
out=$(realpath -m "$1")
commit=01b1e25c05720f2b44d7bc81b7a5bb716ab4d601
port=789679f25f859bd741d690fe221d1cc68a23444e
cache=$(realpath -m "${SUNFISH_KERNEL_CACHE:-${CACHE_DIR:-${XDG_CACHE_HOME:-$HOME/.cache}/omamobile}/kernel-$commit}")
mkdir -p "$cache" "$out"
exec 9>"$cache/build.lock"
flock 9
fetch() {
    local file=$1 digest=$2 url=$3
    if ! echo "$digest  $file" | sha256sum --status -c 2>/dev/null; then
        curl -fL --retry 3 --output "$file.part" "$url"
        echo "$digest  $file.part" | sha256sum -c
        mv "$file.part" "$file"
    fi
}
fetch "$cache/kernel.tar.gz" bac0f5f269ccc88b88119b9413a75354ce2e33fada045795a70becb0f58d80fe \
    "https://codeload.github.com/miromraz/linux/tar.gz/$commit"
fetch "$cache/config" f368f5c1c94ad8fdea43131a1f3475af8a268d3b0211ff51828c73ff24b45fdb \
    "https://raw.githubusercontent.com/miromraz/mobian-pixel4a-port/$port/kernel-config-7.1.0-rc3-sm7150.txt"
src=$cache/linux-$commit
obj=$cache/obj
if [[ ! -d $src ]]; then
    scratch=$(mktemp -d "$cache/extract.XXXXXX")
    tar -xf "$cache/kernel.tar.gz" -C "$scratch"
    mv "$scratch/linux-$commit" "$src"
    rmdir "$scratch"
fi
# The reference profile programs the original maximum float voltage for
# every pack. Keep the charger driver out until the affected packs have
# a validated protection policy. Pin the post-patch content on cache hits.
dts=$src/arch/arm64/boot/dts/qcom/sm7150-google-sunfish.dts
dts_sum=85b9f07773c1369666aad9135dd7f8ef26f9761f900ce16a1b6079db0f7f32ed
if ! echo "$dts_sum  $dts" | sha256sum --status -c; then
    patch --batch --forward --fuzz=0 -p1 -d "$src" < "$(dirname "$0")/sunfish-charger.patch"
    echo "$dts_sum  $dts" | sha256sum -c
fi
cross=${CROSS_COMPILE:-}
if [[ -z $cross && $(uname -m) != aarch64 ]]; then cross=aarch64-linux-gnu-; fi
export SOURCE_DATE_EPOCH=${SOURCE_DATE_EPOCH:-1791811198}
export KBUILD_BUILD_TIMESTAMP="@$SOURCE_DATE_EPOCH"
export KBUILD_BUILD_USER=omamobile KBUILD_BUILD_HOST=sunfish KBUILD_BUILD_VERSION=1
m=(make -C "$src" O="$obj" ARCH=arm64 CROSS_COMPILE="$cross" LOCALVERSION=+)
mkdir -p "$obj"
cp "$cache/config" "$obj/.config"
"$src/scripts/config" --file "$obj/.config" --enable DEBUG_INFO_NONE --disable DEBUG_INFO_DWARF_TOOLCHAIN_DEFAULT
"${m[@]}" olddefconfig
for setting in EFI_ZBOOT EFI_STUB MODULES DRM_MSM SCSI_UFS_QCOM EXT4_FS BLK_DEV_INITRD; do
    grep -qx "CONFIG_$setting=y" "$obj/.config"
done
jobs=${JOBS:-$(nproc)}
dtb=sm7150-google-sunfish.dtb
"${m[@]}" -j"$jobs" "qcom/$dtb"
blob=$obj/arch/arm64/boot/dts/qcom/$dtb
[[ $(fdtget -t s "$blob" / compatible) == 'google,sunfish qcom,sm7150' ]]
charger=/soc@0/spmi@c440000/pmic@0/charger@1000
[[ $(fdtget -t s "$blob" "$charger" status) == disabled ]]
install -m644 "$blob" "$out/$dtb"
"${m[@]}" -j"$jobs" vmlinuz.efi modules
release=$(cat "$obj/include/config/kernel.release")
[[ $release == 7.1.0-sm7150+ ]] || { echo "Unexpected kernel release $release" >&2; exit 1; }
stage=$(mktemp -d "$out/.kernel.XXXXXX")
trap 'rm -rf -- "$stage"' EXIT
root=$stage/root
mod=$root/usr/lib/modules/$release
# Standard Kbuild module path is lib/modules. ALARM uses /lib -> usr/lib.
mkdir -p "$root/usr/lib"
ln -s usr/lib "$root/lib"
"${m[@]}" modules_install INSTALL_MOD_PATH="$root" INSTALL_MOD_STRIP=1
rm -f "$root/lib" "$mod/build" "$mod/source"
depmod -b "$root" -m /usr/lib/modules "$release"
install -m644 "$obj/arch/arm64/boot/vmlinuz.efi" "$mod/vmlinuz.efi"
install -m644 "$blob" "$mod/$dtb"
printf '%s\n' linux-sunfish > "$mod/pkgbase"
install -Dm644 "$src/COPYING" "$root/usr/share/licenses/linux-sunfish/COPYING"
cp -R "$src/LICENSES" "$root/usr/share/licenses/linux-sunfish/"
pkgver=7.1.0.01b1e25-1
cat > "$root/.PKGINFO" <<META
pkgname = linux-sunfish
pkgbase = linux-sunfish
pkgver = $pkgver
pkgdesc = Linux for the Google Pixel 4a (sunfish)
url = https://github.com/miromraz/linux
builddate = $SOURCE_DATE_EPOCH
packager = OmaMobile sunfish builder
size = $(du -sb "$root/usr" | cut -f1)
arch = aarch64
license = GPL-2.0-only
depend = kmod
META
pkg=linux-sunfish-$pkgver-aarch64.pkg.tar.zst
tar --sort=name --owner=0 --group=0 --numeric-owner --mtime="@$SOURCE_DATE_EPOCH" \
    -C "$root" -cf - .PKGINFO usr | zstd -q -T1 -10 > "$stage/$pkg"
rm "$root/.PKGINFO"
install -m644 "$mod/vmlinuz.efi" "$out/vmlinuz.efi"
# Replace just this release within the requested staging directory.
mkdir -p "$out/root/usr/lib/modules" "$out/root/usr/share/licenses"
rm -rf -- "$out/root/usr/lib/modules/$release" "$out/root/usr/share/licenses/linux-sunfish"
mv "$mod" "$out/root/usr/lib/modules/"
mv "$root/usr/share/licenses/linux-sunfish" "$out/root/usr/share/licenses/"
printf '%s\n' "$release" > "$out/kernel.release"
mv "$stage/$pkg" "$out/$pkg"

(cd "$out" && sha256sum vmlinuz.efi "$dtb" "$pkg" > SHA256SUMS && sha256sum -c SHA256SUMS)
