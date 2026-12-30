#!/bin/bash
# Compiles the launcher program only, without the player or the app around it. compile.sh OUTPUT
set -euo pipefail
src="$(cd "$(dirname "$0")" && pwd)/Sources"; mkdir -p "$(dirname "$1")"; out="$(cd "$(dirname "$1")" && pwd)/$(basename "$1")"
sdk="$(xcrun --sdk macosx --show-sdk-path)"
for file in SocketSender Firmware; do
  xcrun clang -Wall -Werror -O2 -target arm64-apple-macos14.0 -c "$src/$file.c" -o "$out.$file.o"
done
xcrun swiftc -sdk "$sdk" -swift-version 5 -target arm64-apple-macos14.0 -O -wmo -parse-as-library -module-cache-path "$out.modules" "$src"/*.swift "$out".*.o -larchive -framework AppKit -framework SwiftUI -framework CoreHaptics -framework AVFoundation -framework Security -framework GameController -framework CoreBluetooth -Xlinker -dead_strip -o "$out"
