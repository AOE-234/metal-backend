# Smash Couch 58.4.0 with r21

Historical release. This version enabled revised frame timing. The shorter queue and memory experiments were kept separate. The [original launcher](../../downloads/#only-for-older-installations) only works with an existing r21 installation. The [archive record](../../downloads/Smash-Couch-58.4.0-ARCHIVE.json) lists the exact contents and checksums.

## Recreate the source

Follow the [runtime instructions](../../runtime/) through **r21**. Check all 5,198 files with the [public source record](../../runtime/r21/PUBLIC-SOURCE.json). Only the offline test script's SDK location differs from the [original release](../../runtime/r21/SOURCE-MANIFEST.json).

## Build the emulator

Follow the [58.2.0 build instructions](../58.2.0/README.md) with version `1.3.3-metal.58-correctness-r21` and the source directory used above.

## Check and build the launcher

```sh
cd smash-couch/releases/58.4.0/source
bash ./run-cpu-checks.sh
bash ./build-launcher.sh
```

See [launcher limitations](source/README.md) before testing. For recovery, use your own matching app and runtime backup. The original restore tools and private backups are machine-specific. Keep newer saves.

[Build record](records/BUILD-IDENTITY.json) · [Checks](records/PUBLICATION-CHECKS.json) · [Original engineering notes](https://github.com/AOE-234/metal-backend/blob/2d8f46d5ac3bc1a1df5b7741edb0996fddb4da22/smash-couch/releases/58.4.0/README.md)
