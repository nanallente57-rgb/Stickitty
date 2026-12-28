#!/bin/zsh
# zsh make.sh → AppIcon.icns（Mac）、Stickitty.ico（Windows），還有 README 用的小圖
set -euo pipefail
cd "${0:A:h}"; T=$(mktemp -d); trap 'rm -rf "$T"' EXIT; I=$T/AppIcon.iconset; mkdir $I
swiftc -swift-version 5 -sdk /Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk -o $T/draw draw.swift; $T/draw .
for n in 16 32 128 256 512; do sips -z $n $n icon.png --out $I/icon_${n}x${n}.png >/dev/null; sips -z $((n*2)) $((n*2)) icon.png --out $I/icon_${n}x${n}@2x.png >/dev/null; done
iconutil -c icns $I -o AppIcon.icns
sips -z 512 512 icon.png --out ../docs/images/icon.png >/dev/null
