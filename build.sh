#!/bin/sh
set -eu
cd "$(dirname "$0")"
build_dir=$(mktemp -d "${TMPDIR:-/tmp}/dragfront.XXXXXXXX")
trap 'rm -rf "$build_dir"' EXIT
app="$build_dir/DragFront.app"
binary="$app/Contents/MacOS/DragFront"
modules="${TMPDIR:-/tmp}/dragfront-build/modules"
mkdir -p "$modules" "$app/Contents/MacOS"

# Run logic tests on the host before building both slices of the app.
xcrun swiftc -module-cache-path "$modules" Source/DragLogic.swift Source/LogicTests.swift -o "$build_dir/logic-tests"
"$build_dir/logic-tests"
for arch in arm64 x86_64; do
    xcrun swiftc -target "$arch-apple-macosx13.0" -module-cache-path "$modules" -O \
        Source/DragLogic.swift Source/main.swift \
        -framework AppKit -framework ApplicationServices -framework ServiceManagement \
        -o "$build_dir/DragFront-$arch"
done
xcrun lipo -create "$build_dir/DragFront-arm64" "$build_dir/DragFront-x86_64" -output "$binary"
for arch in arm64 x86_64; do
    xcrun lipo -archs "$binary" | tr " " "\n" | grep -qx "$arch"
done
cat > "$app"/Contents/Info.plist <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>DragFront</string>
<key>CFBundleIdentifier</key><string>local.dragfront.prototype</string>
<key>CFBundleName</key><string>DragFront</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>0.2</string>
<key>CFBundleVersion</key><string>2</string>
<key>LSMinimumSystemVersion</key><string>13.0</string>
<key>LSUIElement</key><true/>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
plutil -lint "$app/Contents/Info.plist"
codesign --force --sign - "$app"
codesign --verify --strict --all-architectures "$app"
mkdir -p build
if [ -e build/DragFront.app ]; then
    mv build/DragFront.app "$build_dir/previous.app"
fi
mv "$app" build/DragFront.app
printf 'Built build/DragFront.app (universal, ad hoc signature)\n'
