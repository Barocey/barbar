#!/bin/zsh
# Barbar'ı derler.
#   ./build.sh           kendi Mac'in için: build/Barbar.app
#   ./build.sh release   paylaşmak için: dist/Barbar.zip (Apple silicon + Intel)
set -e
cd "${0:A:h}"
VERSION=1.2.1
OUT=build; ARCHS=($(uname -m))
[[ $1 == release ]] && { OUT=dist; ARCHS=(arm64 x86_64) }
APP=$OUT/Barbar.app
mkdir -p $APP/Contents/MacOS $APP/Contents/Resources $OUT/obj/icon.iconset
for a in $ARCHS; do
  {
    clang -O2 -Wall -target $a-apple-macos14.0 -c smc.c -o $OUT/obj/smc-$a.o
    swiftc -O -swift-version 5 -target $a-apple-macos14.0 -import-objc-header smc.h main.swift System.swift Bar.swift Keys.swift Settings.swift \
      $OUT/obj/smc-$a.o -framework IOKit -o $OUT/obj/Barbar-$a
  } &
  pids+=($!)
done
for p in $pids; do wait $p; done
lipo -create ${ARCHS/#/$OUT/obj/Barbar-} -output $APP/Contents/MacOS/Barbar
if [[ ! -e $APP/Contents/Resources/AppIcon.icns || icon.swift -nt $APP/Contents/Resources/AppIcon.icns ]]; then
  swiftc icon.swift -o $OUT/obj/icon && $OUT/obj/icon $OUT/obj/icon.iconset
  iconutil -c icns $OUT/obj/icon.iconset -o $APP/Contents/Resources/AppIcon.icns
fi
cat > $APP/Contents/Info.plist <<P
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>local.barbar</string>
<key>CFBundleName</key><string>Barbar</string>
<key>CFBundleExecutable</key><string>Barbar</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>$VERSION</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>LSUIElement</key><true/>
</dict></plist>
P
# .signing dosyasında bir sertifika adı varsa onunla imzalar; böylece Erişilebilirlik izni her derlemede sıfırlanmaz.
# Paylaşılan sürüm kişisel sertifikayla imzalanmaz.
SIGN=$(cat .signing 2>/dev/null || true)
{ [[ $1 != release && -n $SIGN ]] && codesign --force --sign "$SIGN" $APP 2>/dev/null } || codesign --force --sign - $APP
codesign -dvv $APP 2>&1 | grep -E "Authority|Signature"
if [[ $1 == release ]]; then
  rm -f dist/Barbar.zip; ditto -c -k --keepParent $APP dist/Barbar.zip
  echo "Hazır: dist/Barbar.zip"
fi
