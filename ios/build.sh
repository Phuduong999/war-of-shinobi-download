#!/usr/bin/env bash
# ios/build.sh <iphoneos|iphonesimulator> <out dir>  -> <out>/WarOfShinobi.app (+ WarOfShinobi.ipa for iphoneos)
set -euo pipefail
cd "$(dirname "$0")"; SDK=$1; OUT=$2; MIN=14.0; APP="$OUT/WarOfShinobi.app"
rm -rf "$OUT"; mkdir -p "$APP" "$OUT/a.xcassets/AppIcon.appiconset" "$OUT/a.xcassets/LaunchBlack.colorset"
cp AppIcon-1024.png "$OUT/a.xcassets/AppIcon.appiconset/"
echo '{"images":[{"filename":"AppIcon-1024.png","idiom":"universal","platform":"ios","size":"1024x1024"}],"info":{"author":"xcode","version":1}}' > "$OUT/a.xcassets/AppIcon.appiconset/Contents.json"
echo '{"colors":[{"idiom":"universal","color":{"color-space":"srgb","components":{"red":"0","green":"0","blue":"0","alpha":"1"}}}],"info":{"author":"xcode","version":1}}' > "$OUT/a.xcassets/LaunchBlack.colorset/Contents.json"
[ "$SDK" = iphoneos ] && T=arm64-apple-ios$MIN || T=arm64-apple-ios$MIN-simulator
xcrun -sdk "$SDK" clang -target "$T" -fobjc-arc -O2 -Wall -Werror=objc-method-access -framework UIKit -framework Foundation -framework CoreGraphics -framework WebKit -framework AVFoundation main.m -o "$APP/WarOfShinobi"
cp Info.plist "$APP/Info.plist"
xcrun actool "$OUT/a.xcassets" --compile "$APP" --platform "$SDK" --minimum-deployment-target $MIN --app-icon AppIcon --target-device iphone --target-device ipad --output-partial-info-plist "$OUT/icon.plist" >/dev/null
/usr/libexec/PlistBuddy -c "Merge $OUT/icon.plist" "$APP/Info.plist"
[ -n "${BUILD_NO:-}" ] && /usr/libexec/PlistBuddy -c "Set :CFBundleVersion $BUILD_NO" "$APP/Info.plist"
plutil -convert binary1 "$APP/Info.plist"; printf 'APPL????' > "$APP/PkgInfo"
codesign -f -s - "$APP"
if [ "$SDK" = iphoneos ]; then ( cd "$OUT"; mkdir Payload; cp -R WarOfShinobi.app Payload/; zip -qry WarOfShinobi.ipa Payload; rm -rf Payload ); fi
ls -la "$OUT" "$APP"; lipo -info "$APP/WarOfShinobi"; plutil -p "$APP/Info.plist"
