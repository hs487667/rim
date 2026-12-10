#!/bin/sh
# Builds Rim.app into ./build. Pass --install to copy it to ~/Applications.
set -eu
cd "$(dirname "$0")"

swift build -c release
APP=build/Rim.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp .build/release/Rim "$APP/Contents/MacOS/Rim"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleIdentifier</key><string>dev.rim.Rim</string>
    <key>CFBundleName</key><string>Rim</string>
    <key>CFBundleDisplayName</key><string>Rim</string>
    <key>CFBundleExecutable</key><string>Rim</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>0.1.0</string>
    <key>CFBundleVersion</key><string>1</string>
    <key>LSMinimumSystemVersion</key><string>13.0</string>
    <key>LSUIElement</key><true/>
    <key>NSHumanReadableCopyright</key><string></string>
</dict>
</plist>
PLIST

codesign --force --sign - "$APP"
echo "Built $APP"

if [ "${1:-}" = "--install" ]; then
    mkdir -p "$HOME/Applications"
    rm -rf "$HOME/Applications/Rim.app"
    cp -R "$APP" "$HOME/Applications/Rim.app"
    echo "Installed to ~/Applications/Rim.app"
fi
