#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build
out="$(mktemp -d "$PWD/build/controller-check.XXXXXX")"
cp Tests/JoyCon2SelfTest.swift "$out/main.swift"
xcrun swiftc -O -swift-version 5 -target arm64-apple-macos14.0 \
  Sources/SlotBook.swift Sources/JoyCon2.swift "$out/main.swift" \
  -framework CoreBluetooth -o "$out/check"
"$out/check"
