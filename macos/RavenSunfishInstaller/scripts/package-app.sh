#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
set -euo pipefail
[[ $# == 1 ]] || { echo "usage: $0 OUTPUT_DIRECTORY" >&2; exit 2; }
source_dir=$(cd "$(dirname "$0")/.." && pwd)
output_dir=$1
binary=$source_dir/.build/release/RavenSunfishInstaller
resources=$source_dir/.build/release/RavenSunfishInstaller_RavenSunfishInstaller.bundle
[[ -x $binary && -d $resources ]] || { echo "Build the release target first" >&2; exit 1; }
mkdir -p "$output_dir"
app=$output_dir/Raven\ Sunfish\ Installer.app
rm -rf -- "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$binary" "$app/Contents/MacOS/RavenSunfishInstaller"
cp -R "$resources" "$app/Contents/Resources/"
cp "$source_dir/assets/AppIcon.icns" "$app/Contents/Resources/AppIcon.icns"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>org.omamobile.RavenSunfishInstaller</string>
<key>CFBundleName</key><string>Raven Sunfish Installer</string>
<key>CFBundleDisplayName</key><string>Raven Sunfish Installer</string>
<key>CFBundleExecutable</key><string>RavenSunfishInstaller</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleIconFile</key><string>AppIcon.icns</string>
<key>CFBundleShortVersionString</key><string>0.1.0</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSMinimumSystemVersion</key><string>13.0</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
codesign --force --deep --sign - "$app"
echo "$app"
