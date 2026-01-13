#!/bin/bash

# Build script for DockManager.app

set -e

echo "🔨 Building DockManager..."

# Create app bundle structure
mkdir -p DockManager.app/Contents/MacOS
mkdir -p DockManager.app/Contents/Resources

# Compile Swift code (optimized)
swiftc -O -o DockManager.app/Contents/MacOS/DockManager DockManager.swift -framework Cocoa

# Create Info.plist
cat > DockManager.app/Contents/Info.plist << 'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleExecutable</key>
    <string>DockManager</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>com.baptiste.dockmanager</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>DockManager</string>
    <key>CFBundleDisplayName</key>
    <string>DockManager</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>10.15</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSHumanReadableCopyright</key>
    <string>Copyright © 2025 Baptiste. All rights reserved.</string>
</dict>
</plist>
PLIST

# Make executable
chmod +x DockManager.app/Contents/MacOS/DockManager

echo "✅ DockManager.app created successfully!"
echo ""
echo "To install:"
echo "  mv DockManager.app /Applications/"
echo ""
echo "To create a release zip:"
echo "  zip -r DockManager-macOS.zip DockManager.app"
