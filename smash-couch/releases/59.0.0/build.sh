#!/bin/bash
# From a prepared staging directory. Output must be a new directory name.
set -euo pipefail
d="$(cd "$(dirname "$0")" && pwd)"
out="$PWD/$1"
mkdir "$out"
app="$out/Smash Couch.app"
c="$app/Contents"
mkdir -p "$c"/{Helpers,Resources,MacOS} "$out/src"
cp "$d/../58.9.2/Sources/"* "$out/src/"
cp "$d/Sources/"* "$out/src/"
cp -R Ryujinx.app "$c/Helpers/"
cp Runtime.json "$d/Defaults.json" "$c/Resources/"
cp -R notices "$c/Resources/Licenses"
cp AppIcon.icns "$c/Resources/"
cat > "$out/src/BuildPins.swift" <<PINS
enum BuildPins {
    static let defaults = "$(shasum -a 256 "$d/Defaults.json"|cut -d' ' -f1)"
    static let runtime = "$(shasum -a 256 Runtime.json|cut -d' ' -f1)"
}
PINS
for file in SocketSender Firmware; do
 xcrun clang -Wall -Werror -target arm64-apple-macos14.0 -c "$out/src/$file.c" -o "$out/$file.o"
done
xcrun swiftc -sdk /Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk -O -swift-version 5 -target arm64-apple-macos14.0 -module-cache-path "$PWD/ModuleCache" "$out"/src/*.swift "$out"/*.o -larchive -framework AppKit -framework SwiftUI -framework CoreHaptics -framework AVFoundation -framework Security -framework GameController -framework CoreBluetooth -o "$c/MacOS/SmashCouch"
cp "$d/Info.plist" "$c/Info.plist"
codesign --force --sign - "$app"
codesign --verify --deep --strict "$app"
