#!/bin/zsh
set -e; cd "${0:A:h}"; T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
swiftc -swift-version 5 -parse-as-library -sdk /Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk ../mac/Sources/Cat.swift ../mac/Sources/Pins.swift ExportCats.swift -o $T/x; $T/x cats.json
