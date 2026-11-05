#!/bin/bash
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

echo "🔨 Building DevCleaner in release mode..."
swift build -c release

BIN_PATH="$(swift build -c release --show-bin-path)/DevCleaner"
APP_BUNDLE="DevCleaner.app"
CONTENTS="$APP_BUNDLE/Contents"
MACOS="$CONTENTS/MacOS"
RESOURCES="$CONTENTS/Resources"

echo "📦 Packaging $APP_BUNDLE..."
rm -rf "$APP_BUNDLE"
mkdir -p "$MACOS" "$RESOURCES"

cp "$BIN_PATH" "$MACOS/DevCleaner"
chmod +x "$MACOS/DevCleaner"

# Copy AppIcon.icns
if [ -f "Resources/AppIcon.icns" ]; then
    cp "Resources/AppIcon.icns" "$RESOURCES/AppIcon.icns"
fi

# Create Info.plist
cat << 'EOF' > "$CONTENTS/Info.plist"
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleExecutable</key>
    <string>DevCleaner</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIconName</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>com.developer.DevCleaner</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>DevCleaner</string>
    <key>CFBundleDisplayName</key>
    <string>Dev Cleaner</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSSupportsAutomaticGraphicsSwitching</key>
    <true/>
</dict>
</plist>
EOF

# PkgInfo
echo -n "APPL????" > "$CONTENTS/PkgInfo"

# Set custom Finder icon on the bundle
if [ -f "$RESOURCES/AppIcon.icns" ]; then
    swift - << 'SWIFTEOF'
    import AppKit
    let appPath = "DevCleaner.app"
    let iconPath = "DevCleaner.app/Contents/Resources/AppIcon.icns"
    if let img = NSImage(contentsOfFile: iconPath) {
        NSWorkspace.shared.setIcon(img, forFile: appPath, options: [])
    }
SWIFTEOF
fi

echo "✅ Successfully built $APP_BUNDLE at $SCRIPT_DIR/$APP_BUNDLE"
