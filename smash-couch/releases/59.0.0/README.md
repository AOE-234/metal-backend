# Smash Couch 59.0.0 preview

[Download the Mac app](https://raw.githubusercontent.com/AOE-234/metal-backend/main/smash-couch/downloads/Smash-Couch-59.0.0-Mac.zip) · [Setup guide](../../HOW-TO-USE.md) · [Test results and limits](../../STATUS.md)

Use an Apple Silicon Mac with macOS 14 or later. You don’t need any coding tools to play. The download includes the controller screen and the player. Choose your full game, keys and firmware the first time you open it. Hold **Option** while opening the app to change your choices.

Keep your old app if you use game updates, extra fighters or an earlier save. This preview starts a separate save. Its setup screen has no option to import those extras or your progress.

## For developers

Players can skip this section. The launcher uses the unchanged files in [58.9.2](../58.9.2/Sources/) with the [59.0.0 sources](Sources/) overlaid. The runtime starts with the [verified r21 tree](../../runtime/) and applies [13 source changes](runtime-from-r21.patch) from the later Metal work. The public build has its own identity. Its build defaults are derived from the public 58.4.0 sample with game and update folders cleared.

The new profile is under `~/Library/Application Support/Smash Couch/Lab/Portable59`. This folder contains live saves. Setup checks file structure and the contents of the bundled Ryubing player. File headers alone cannot confirm game identity or whether the keys and firmware work together.

**To build from source**, use an Apple Silicon Mac with Apple Command Line Tools, .NET SDK 9.0.305, Python 3.9 or later and Ruby with REXML. The [build script](build.sh) uses Apple's macOS 26.5 SDK to target macOS 14. Other SDK versions have not been checked.

Use a fresh working directory with a neutral path, outside personal folders. The .NET linker can embed the working path in debugging metadata. Set `D` to the absolute path of this folder. The [public record](PUBLIC-SOURCE.json) includes the [portable test script](../../runtime/) and preserves the separate [original release record](SOURCE-MANIFEST.json).

1. Follow [Prepare r21](../../runtime/#prepare-r21) to create `base` in a new build folder. Leave the same shell open. The first three commands below copy the tree, apply the 59.0.0 changes and check all 5,201 files.
2. Place the SDK in `sdk`. Run the commands below from the working directory. NuGet restores the runtime dependencies.
3. Prepare the public launcher icon and notices from the published ZIP as shown below. Use the checked versions of the dependencies. Update any changed notices if you change dependencies.
4. The packaging script signs the helper and writes a fresh inventory. The launcher build binds that inventory and the default settings to the new executable. Preserve the original release and its [published inventory](Runtime.json) separately. Signing and build paths can change binary hashes.

```sh
cp -R base public-source
git -C public-source apply "$D/runtime-from-r21.patch"
python3 "$D/../../runtime/verify-source.py" "$D/PUBLIC-SOURCE.json" public-source
bash "$D/build-runtime.sh"
cp -R published clean-publish
cp -R "$D/../../runtime/native" native
bash native/build-native.sh
bash "$D/package-runtime.sh"
unzip -q "$D/../../downloads/Smash-Couch-59.0.0-Mac.zip" -d reference
cp "reference/Smash Couch.app/Contents/Resources/AppIcon.icns" .
cp -R "reference/Smash Couch.app/Contents/Resources/Licenses" notices
ruby "$D/collect-notices.rb"
bash "$D/build.sh" candidate
bash "$D/test.sh" candidate
codesign --verify --deep --strict "candidate/Smash Couch.app"
```

The test creates a temporary directory with synthetic files, including a sparse mock game file. It does not start a game. The build uses local signatures. It does not notarize or install the app.

## Licenses and source

See the [MIT license](LICENSE.txt), the bundled Licenses directory and the helper’s THIRDPARTY.md. The download includes dynamically linked FFmpeg libraries via Ryujinx.Graphics.Nvdec.Dependencies 5.0.3-build14. The libraries identify revision 0e15444. The corresponding [FFmpeg 5.0.3 source archive](https://raw.githubusercontent.com/AOE-234/metal-backend/main/smash-couch/downloads/ffmpeg-5.0.3-source.tar.gz) comes from [commit 0e15444](https://github.com/FFmpeg/FFmpeg/commit/0e15444aceca0e78f99f3d67758eb79d11b86599). The macOS packaging step adjusts dynamic library paths and signs the helper. For a local replacement, put the compatible shared libraries in clean-publish before packaging, then rebuild the helper and launcher in a new directory.

The FFmpeg libraries report the following configuration.

```text
--arch=arm64 --disable-everything --disable-static --disable-doc --disable-programs --disable-swscale --disable-avformat --disable-swresample --disable-avdevice --disable-avfilter --disable-debug --enable-avcodec --enable-shared --enable-decoder='h264,vp8' --enable-lto --enable-stripping --install-name-dir='@rpath' --enable-cross-compile --disable-xlib --enable-neon --prefix=install_output
```
