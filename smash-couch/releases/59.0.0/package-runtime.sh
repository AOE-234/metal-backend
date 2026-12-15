#!/bin/bash
# Run from a clean staging directory, with verified sources and an arm64 publish folder.
set -euo pipefail
app=Ryujinx.app
[ ! -e "$app" ] || exit 1
c=$app/Contents
mkdir -p "$c"/{Resources,Frameworks,MacOS}
cp clean-publish/Ryujinx native/build/libSmashFramePhase.dylib "$c/MacOS/"
cp clean-publish/{libAvaloniaNative,libHarfBuzzSharp,libMoltenVK,libSDL2,libSkiaSharp,libarmeilleure-jitsupport,libavcodec.59,libavutil.57,libglfw.3}.dylib "$c/Frameworks/"
cp clean-publish/{THIRDPARTY.md,LICENSE.txt} base/distribution/macos/Ryujinx.icns "$c/Resources/"
cat > "$c/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>org.aoe234.smashcouch.runtime59</string>
<key>CFBundleExecutable</key><string>Ryujinx</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleIconFile</key><string>Ryujinx.icns</string>
<key>CFBundleName</key><string>Ryujinx</string>
<key>CFBundleVersion</key><string>59.0.0</string>
<key>CFBundleShortVersionString</key><string>59.0.0</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
python3 -B base/distribution/macos/bundle_fix_up.py "$app" MacOS/Ryujinx
for lib in "$c/Frameworks/"*.dylib "$c/MacOS/"*.dylib; do codesign --force -s - "$lib"; done
codesign --force --sign - --entitlements base/distribution/macos/entitlements.xml "$app"
codesign --verify --deep --strict "$app"
ruby -rjson -rdigest -e 'Dir.chdir("Ryujinx.app"){puts JSON.pretty_generate(Dir["Contents/**/*"].select{|f|File.file?(f)}.sort.map{|f|[f,Digest::SHA256.file(f).hexdigest]}.to_h)}' > Runtime.json
