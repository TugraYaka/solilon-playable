#!/bin/zsh
set -e
cd "${0:A:h}"
export SDKROOT=/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk

APP="../Solilon Playable.app"
BUILD=.build
mkdir -p $BUILD

if [[ ! -f $BUILD/AppIcon.icns ]]; then
  swiftc -O icon.swift -o $BUILD/icon
  $BUILD/icon $BUILD/icon.png
  rm -rf $BUILD/AppIcon.iconset && mkdir $BUILD/AppIcon.iconset
  for s in 16 32 128 256 512; do
    sips -z $s $s $BUILD/icon.png --out $BUILD/AppIcon.iconset/icon_${s}x${s}.png >/dev/null
    sips -z $((s*2)) $((s*2)) $BUILD/icon.png --out $BUILD/AppIcon.iconset/icon_${s}x${s}@2x.png >/dev/null
  done
  iconutil -c icns $BUILD/AppIcon.iconset -o $BUILD/AppIcon.icns
fi

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
swiftc -O -parse-as-library -target arm64-apple-macos14 Sources/*.swift -o "$APP/Contents/MacOS/Playable"
cp Info.plist "$APP/Contents/Info.plist"
cp $BUILD/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
codesign --force --deep -s - "$APP"
echo "Built $APP"
