#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
if [ "$(uname -s)" != Darwin ]; then
  echo "Ce programme doit être construit sur un Mac."
  exit 1
fi
if ! xcode-select -p >/dev/null 2>&1; then
  echo "Les outils de compilation Apple sont nécessaires (gratuits)."
  xcode-select --install
  echo "Après leur installation, relance Installer.command."
  exit 1
fi
APP="$PWD/Mac Chat Companion.app"
mkdir -p "$APP/Contents/MacOS"
xcrun swiftc -O -framework AppKit -framework WebKit -framework Vision Companion.swift main.swift -o "$APP/Contents/MacOS/Companion"
cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleName</key><string>Mac Chat Companion</string>
<key>CFBundleDisplayName</key><string>Mac Chat Companion</string>
<key>CFBundleExecutable</key><string>Companion</string>
<key>CFBundleIdentifier</key><string>local.macchatcompanion</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>0.1.0</string>
<key>LSMinimumSystemVersion</key><string>10.15</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
echo "Application créée : $APP"
open "$APP"
