# Smash Couch 58.4.0 with r21

Historical release. This version enabled revised frame timing. The shorter queue and memory experiments were kept separate. The original launcher ZIP is still available in [downloads](../../downloads/).

## Recreate the source

Start at the repository root and use a fresh destination.

```sh
git clone https://github.com/skybuleli/Ryubing.git /path/to/ryubing-r21
git -C /path/to/ryubing-r21 checkout --detach eb6b0e9adca0c2f010fa6ac093c806c4db199283
git -C /path/to/ryubing-r21 apply "$PWD/smash-couch/emulator/native-metal53.patch"
python3 smash-couch/emulator/verify-source.py /path/to/ryubing-r21
git -C /path/to/ryubing-r21 apply "$PWD/smash-couch/releases/58.2.0/emulator/native-metal58-from53.patch"
python3 smash-couch/releases/58.2.0/emulator/verify-source.py /path/to/ryubing-r21
git -C /path/to/ryubing-r21 apply "$PWD/smash-couch/releases/58.3.0/emulator/native-metal58-r16-from-r15.patch"
python3 smash-couch/releases/58.3.0/emulator/verify-source.py /path/to/ryubing-r21
git -C /path/to/ryubing-r21 apply --check "$PWD/smash-couch/releases/58.4.0/emulator/native-metal-r21-from-r16.patch"
git -C /path/to/ryubing-r21 apply "$PWD/smash-couch/releases/58.4.0/emulator/native-metal-r21-from-r16.patch"
python3 smash-couch/releases/58.4.0/emulator/verify-source.py /path/to/ryubing-r21
```

The [manifest](emulator/SOURCE-MANIFEST.json) covers 5,198 files. The overlay contains only the 17 changed or added files. Matching source does not guarantee an identical executable.

## Build the emulator

Follow the [58.2.0 build instructions](../58.2.0/README.md) with version `1.3.3-metal.58-correctness-r21` and the source directory used above.

## Check and build the launcher

```sh
cd smash-couch/releases/58.4.0/launcher
bash ./run-cpu-checks.sh
bash ./build-launcher.sh
```

See [launcher limitations](launcher/README.md) before testing. For recovery, use your own matching app and runtime backup. The original restore tools and private backups are machine-specific. Keep newer saves.

[Build record](BUILD-IDENTITY.json) · [Original engineering notes](https://github.com/AOE-234/metal-backend/blob/2d8f46d5ac3bc1a1df5b7741edb0996fddb4da22/smash-couch/releases/58.4.0/README.md)
