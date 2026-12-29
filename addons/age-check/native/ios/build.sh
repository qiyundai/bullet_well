#!/bin/bash
# Builds ios/AgeCheck.xcframework. Run on a Mac with Xcode 26.2 or later, before exporting for iOS:
#   GODOT=/path/to/Godot addons/age-check/native/ios/build.sh
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
out="$here/../../ios/AgeCheck.xcframework"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
sdk="$(xcrun --sdk iphoneos --show-sdk-path)"
target=arm64-apple-ios17.0
# The header comes from the same Godot that exports the game.
(cd "$work" && "${GODOT:-godot}" --headless --dump-gdextension-interface --quit)
xcrun --sdk iphoneos clang -c -O2 -Wall -Werror -target "$target" -isysroot "$sdk" -I "$work" "$here/age_check.c" -o "$work/bridge.o"
xcrun --sdk iphoneos swiftc -emit-object -parse-as-library -whole-module-optimization -O -swift-version 5 -module-name AgeCheck \
  -target "$target" -sdk "$sdk" "$here/AgeCheck.swift" -o "$work/check.o"
xcrun libtool -static -o "$work/libAgeCheck.a" "$work/bridge.o" "$work/check.o"
rm -rf "$out"
xcodebuild -create-xcframework -library "$work/libAgeCheck.a" -output "$out"
