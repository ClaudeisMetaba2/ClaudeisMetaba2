#!/bin/bash
# Builds the app for Apple silicon and Intel Macs, and the disk image people download.
set -euo pipefail
cd "$(dirname "$0")/.."
name=ClaudeisMetaba2
version=$(sed -n 's/.*version = "\(.*\)".*/\1/p' Sources/Shared/AppInfo.swift)
id=$(sed -n 's/.*static let id = "\(.*\)".*/\1/p' Sources/Shared/AppInfo.swift)
app="build/$name.app"
rm -rf "$app" build/parts; mkdir -p "$app/Contents/"{MacOS,Helpers,Resources} build/parts
jobs=()
for cpu in arm64 x86_64; do
  swiftc -O -swift-version 5 -target $cpu-apple-macos13.0 -o build/parts/app-$cpu Sources/Shared/*.swift Sources/App/*.swift & jobs+=($!)
  swiftc -O -swift-version 5 -target $cpu-apple-macos13.0 -o build/parts/hook-$cpu Sources/Shared/*.swift Sources/Hook/main.swift & jobs+=($!)
done
for job in "${jobs[@]}"; do wait "$job"; done
lipo -create build/parts/app-* -output "$app/Contents/MacOS/$name"
lipo -create build/parts/hook-* -output "$app/Contents/Helpers/claude-hook"
if [ ! -f build/AppIcon.icns ]; then
  swiftc -swift-version 5 -o build/make_icon scripts/make_icon.swift
  build/make_icon build/AppIcon.iconset && iconutil -c icns -o build/AppIcon.icns build/AppIcon.iconset
fi
cp build/AppIcon.icns "$app/Contents/Resources/"
cat > "$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleIdentifier</key><string>$id</string>
  <key>CFBundleName</key><string>$name</string>
  <key>CFBundleExecutable</key><string>$name</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$version</string>
  <key>CFBundleVersion</key><string>$version</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>LSUIElement</key><true/>
</dict></plist>
PLIST
plutil -lint -s "$app/Contents/Info.plist"
codesign --force --sign - "$app/Contents/Helpers/claude-hook"
codesign --force --sign - "$app" && codesign --verify --deep --strict "$app"

rm -rf build/disk "build/$name.dmg"; mkdir build/disk
ditto "$app" "build/disk/$name.app"; ln -s /Applications build/disk/Applications; cp "scripts/Read me first.txt" build/disk/
hdiutil create -quiet -volname "$name" -srcfolder build/disk -format UDZO "build/$name.dmg"
echo "Built $app and build/$name.dmg (version $version, $(lipo -archs "$app/Contents/MacOS/$name"))"
