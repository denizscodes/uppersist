#!/bin/sh
set -e
cd "$(dirname "$0")"
mkdir -p Uppersist.app/Contents/MacOS
swiftc -O main.swift themes.swift extras.swift claude.swift voice.swift -o Uppersist.app/Contents/MacOS/Uppersist
cat > Uppersist.app/Contents/Info.plist <<P
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>Uppersist</string>
<key>CFBundleIdentifier</key><string>local.uppersist</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>CFBundleName</key><string>Uppersist</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>LSUIElement</key><true/>
<key>NSMicrophoneUsageDescription</key><string>Claude'a sesle soru sorabilmen için.</string>
<key>NSSpeechRecognitionUsageDescription</key><string>Söylediklerini yazıya çevirmek için.</string>
</dict></plist>
P
mkdir -p Uppersist.app/Contents/Resources
cp nowplaying.js claude-hook.sh AppIcon.icns Uppersist.app/Contents/Resources/
codesign --force -s - Uppersist.app
