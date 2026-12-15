# Smash Couch 58.2.0 with r15

Historical release. This version improved input handling, graphics memory use and shutdown. The recorded read test for missing memory pages passed. The corresponding write test did not run.

## Recreate the source

Start at the repository root and use a fresh destination.

```sh
git clone https://github.com/skybuleli/Ryubing.git /path/to/ryubing58
git -C /path/to/ryubing58 checkout --detach eb6b0e9adca0c2f010fa6ac093c806c4db199283
git -C /path/to/ryubing58 apply --check "$PWD/smash-couch/emulator/native-metal53.patch"
git -C /path/to/ryubing58 apply "$PWD/smash-couch/emulator/native-metal53.patch"
python3 smash-couch/emulator/verify-source.py /path/to/ryubing58
git -C /path/to/ryubing58 apply --check "$PWD/smash-couch/releases/58.2.0/emulator/native-metal58-from53.patch"
git -C /path/to/ryubing58 apply "$PWD/smash-couch/releases/58.2.0/emulator/native-metal58-from53.patch"
python3 smash-couch/releases/58.2.0/emulator/verify-source.py /path/to/ryubing58
```

The [manifest](emulator/SOURCE-MANIFEST.json) covers 5,185 files. The overlay contains only the 31 changed or added files. Matching source does not guarantee an identical executable.

## Build the emulator

The original build used .NET SDK 9.0.305 and a private set of 165 dependency packages. After restoring dependencies, publish with

```sh
dotnet publish /path/to/ryubing58/src/Ryujinx/Ryujinx.csproj \
  -c Release -r osx-arm64 --self-contained true --disable-build-servers \
  -maxcpucount:1 -p:RuntimeIdentifiers=osx-arm64 -p:UseSharedCompilation=false \
  -p:NodeReuse=false -p:Version=1.3.3-metal.58-correctness-r15 \
  -o /path/to/new-publish
```

Packaging also requires the native libraries, the macOS bundle fix-up script and signing with the original entitlements.

## Check and build the launcher

```sh
cd smash-couch/releases/58.2.0/launcher
bash ./run-cpu-checks.sh
bash ./build-launcher.sh
```

See [launcher limitations](launcher/README.md) before testing. For recovery, use your own matching app and runtime backup. The original restore tools and private backups are machine-specific. Keep newer saves.

[Build record](BUILD-IDENTITY.json) · [Original engineering notes](https://github.com/AOE-234/metal-backend/blob/2d8f46d5ac3bc1a1df5b7741edb0996fddb4da22/smash-couch/releases/58.2.0/README.md)
