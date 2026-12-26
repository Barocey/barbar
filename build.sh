#!/bin/zsh
# Barbar'ı derler: build/Barbar.app   Kullanım: ./build.sh && open build/Barbar.app
set -e
cd "${0:A:h}"
APP=build/Barbar.app
mkdir -p $APP/Contents/MacOS
clang -O2 -Wall -c smc.c -o build/smc.o
swiftc -O -swift-version 5 -import-objc-header smc.h main.swift System.swift Bar.swift Keys.swift Settings.swift build/smc.o -framework IOKit -o $APP/Contents/MacOS/Barbar
cat > $APP/Contents/Info.plist <<'P'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>local.barbar</string>
<key>CFBundleName</key><string>Barbar</string>
<key>CFBundleExecutable</key><string>Barbar</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>0.1</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>LSUIElement</key><true/>
</dict></plist>
P
# .signing dosyasında bir sertifika adı varsa onunla imzalar; böylece Erişilebilirlik izni her derlemede sıfırlanmaz.
SIGN=$(cat .signing 2>/dev/null || true)
{ [[ -n $SIGN ]] && codesign --force --sign "$SIGN" $APP 2>/dev/null } || codesign --force --sign - $APP
codesign -dvv $APP 2>&1 | grep -E "Authority|Signature"
