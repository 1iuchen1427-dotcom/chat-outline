#!/bin/bash
set -eu
swiftc -swift-version 5 -target arm64-apple-macosx14.0 Outline.swift AXReader.swift Jump.swift Reading.swift Test.swift -o test-suite
./test-suite
swiftc -swift-version 5 -target arm64-apple-macosx14.0 Outline.swift AXReader.swift Jump.swift Reading.swift ScreenReader.swift Model.swift Views.swift Hover.swift Preview.swift -o preview
./preview
