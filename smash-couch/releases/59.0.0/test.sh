#!/bin/bash
set -euo pipefail
d="$(cd "$(dirname "$0")" && pwd)"
build="$PWD/$1"
t="$(mktemp -d "$PWD/SetupTest.XXXXXX")"
(
cd "$t"
for n in 1 2; do dd if=/dev/zero of="$(printf '%032d.nca' "$n")" bs=4096 count=1 2>/dev/null; done
zip -q firmware.zip *.nca
echo "Not firmware" > Readme.txt
zip -q other.zip Readme.txt
)
xcrun swiftc -swift-version 5 "$build/src/"{BuildPins,SetupStore,LobbyGate,SlotBook,NativeLobbyConfiguration,SaveBackup}.swift "$d/Tests/main.swift" "$build/Firmware.o" -larchive -o "$t/test"
"$t/test" "$t" "$build/Smash Couch.app/Contents/Resources"
