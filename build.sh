#!/bin/bash
set -eu
cd "$(dirname "$0")"
APP="${1:-$PWD/build}/对话导航.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp Info.plist "$APP/Contents/"
cp Nav.icns "$APP/Contents/Resources/"
swiftc -swift-version 5 -target arm64-apple-macosx14.0 Outline.swift AXReader.swift Jump.swift Reading.swift Test.swift -o test-suite
./test-suite
swiftc -swift-version 5 -target arm64-apple-macosx14.0 -O Outline.swift AXReader.swift Jump.swift Reading.swift ScreenReader.swift Model.swift Views.swift Hover.swift App.swift -o "$APP/Contents/MacOS/ChatOutline"
plutil -lint "$APP/Contents/Info.plist"
codesign --force --sign - --timestamp=none "$APP"
codesign --verify --strict --verbose=2 "$APP"
