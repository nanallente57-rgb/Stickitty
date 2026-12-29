#!/bin/zsh
# zsh build.sh            → build.noindex/Stickitty.app
# zsh build.sh --install  → 再裝到 /Applications（要先結束 Stickitty）
# SELFTEST=1 zsh build.sh → 測試版（build.test.noindex），便簽另外放，會自己操作自己；正式版不含這段
# App 開了沙盒，沒有網路；只讀得到自己拖進來、挑給它的圖片，便簽只在它自己的資料夾裡
set -euo pipefail
HERE=${0:A:h}; cd "$HERE"
SDK=/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk; [[ -d $SDK ]] || SDK=$(xcrun --sdk macosx --show-sdk-path)
OUT=$PWD/build${SELFTEST:+.test}.noindex; APP=$OUT/Stickitty.app; TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT; mkdir -p "$OUT"
SRC=($PWD/Sources/*.swift); [[ -n ${SELFTEST:-} ]] && SRC+=($PWD/../tests/SelfTest.swift $PWD/../tests/Pictures.swift)
cd "$TMP"; swiftc -O ${SELFTEST:+-g} -wmo -swift-version 5 -sdk "$SDK" -target arm64-apple-macos26.0 -parse-as-library ${SELFTEST:+-D} ${SELFTEST:+SELFTEST} $SRC -o "$TMP/Stickitty"; cd "$HERE"
rm -rf "$APP"; mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$TMP/Stickitty" "$APP/Contents/MacOS/"; cp Resources/Info.plist "$APP/Contents/"; cp ../shared/words.json "$APP/Contents/Resources/"; [[ -f ../icon/AppIcon.icns ]] && cp ../icon/AppIcon.icns "$APP/Contents/Resources/"
[[ -n ${SELFTEST:-} ]] && plutil -replace CFBundleIdentifier -string app.stickitty.Stickitty.test "$APP/Contents/Info.plist" || strip -x "$APP/Contents/MacOS/Stickitty"
xattr -cr "$APP"
codesign --force --sign "$(cat ../.signing 2>/dev/null || echo -)" --options runtime --timestamp=none --entitlements Resources/Stickitty.entitlements "$APP" 2>/dev/null || codesign --force --sign - --entitlements Resources/Stickitty.entitlements "$APP"
codesign --verify --strict "$APP"; echo "好了：$APP（$(du -sh "$APP" | cut -f1 | tr -d ' ')）"
if [[ ${1:-} == --install && -z ${SELFTEST:-} ]]; then
  pgrep -xq Stickitty && { echo "Stickitty 還開著，先結束它"; exit 1; }
  [[ -e /Applications/Stickitty.app ]] && mv /Applications/Stickitty.app "$TMP/old.app"
  ditto "$APP" /Applications/Stickitty.app; echo "裝好了：/Applications/Stickitty.app"
fi
