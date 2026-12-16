# Smash Couch 58.2.0 with r15

Historical release. This version improved input handling, graphics memory use and shutdown. The recorded read test for missing memory pages passed. The corresponding write test did not run.

## Recreate the source

Follow the [runtime instructions](../../runtime/) through **r15**. Check that the [file list](../../runtime/r15/SOURCE-MANIFEST.json) matches all 5,185 files before you build.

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
cd smash-couch/releases/58.2.0/source
bash ./run-cpu-checks.sh
bash ./build-launcher.sh
```

See [launcher limitations](source/README.md) before testing. For recovery, use your own matching app and runtime backup. The original restore tools and private backups are machine-specific. Keep newer saves.

[Build record](records/BUILD-IDENTITY.json) · [Checks](records/PUBLICATION-CHECKS.json) · [Original engineering notes](https://github.com/AOE-234/metal-backend/blob/2d8f46d5ac3bc1a1df5b7741edb0996fddb4da22/smash-couch/releases/58.2.0/README.md)
