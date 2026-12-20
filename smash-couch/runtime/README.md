# Recreate the Mac player source

If you want to play, [download the app](../HOW-TO-USE.md). These instructions are for people building the player.

Smash Couch uses a specific version of [Ryubing](https://github.com/skybuleli/Ryubing/tree/eb6b0e9adca0c2f010fa6ac093c806c4db199283). Four sets of changes build on that version. Each folder has a patch and a complete list of the files expected at that step. [The original license](LICENSE.txt) applies to the runtime source.

| Stop after | Source files | Used by |
| --- | ---: | --- |
| [53](53/) | 5,175 | [53.2.0](../releases/53.2.0/) |
| [r15](r15/) | 5,185 | [58.2.0](../releases/58.2.0/) |
| [r16](r16/) | 5,197 | [58.3.0](../releases/58.3.0/) |
| [r21](r21/) | 5,198 | [58.4.0](../releases/58.4.0/) and the starting point for 59.0.0 |
| [59.0.0](../releases/59.0.0/) | 5,201 | The self-contained Mac preview |

Starting with r16, one offline test script reads the .NET SDK location from `DOTNET_ROOT`. The player's code is unchanged. You can skip the test script when building the app. Running that historical test also requires the original offline packages.

The original `SOURCE-MANIFEST.json` files still describe the exact release sources. For r16, r21 and 59.0.0, use `PUBLIC-SOURCE.json` to check the copy you can build here. The checker verifies the original record, substitutes only the recorded test script checksum and checks every file and the entire public tree. The commands below choose the correct record for each step.

## Prepare r21

Use Bash, Python 3.9 or newer and Git on an Apple Silicon Mac. Start at the top of this repository. Pick an empty working folder for the build. The commands below create one.

```bash
set -eu
RUNTIME="$PWD/smash-couch/runtime"
D="$PWD/smash-couch/releases/59.0.0"
WORK=$(mktemp -d)
cd "$WORK"
curl -fL -o upstream.tar.gz https://codeload.github.com/skybuleli/Ryubing/tar.gz/eb6b0e9adca0c2f010fa6ac093c806c4db199283
mkdir base
tar -xzf upstream.tar.gz --strip-components 1 -C base
for stage in 53 r15 r16 r21
do
    folder="$RUNTIME/$stage"
    (cd base && git apply --check "$folder"/*.patch && git apply "$folder"/*.patch)
    case "$stage" in
        53|r15) record=SOURCE-MANIFEST.json ;;
        r16|r21) record=PUBLIC-SOURCE.json ;;
    esac
    python3 "$RUNTIME/verify-source.py" "$folder/$record" base
done
printf 'Build folder: %s\n' "$WORK"
```

For an earlier version, end the list after its stage. The 53 patch preserves some original trailing spaces. Git can report these as warnings. Keep the files unchanged so the checksums match.

After each step, look for `"source_match": true` and the file count in the table. The checker compares paths and SHA-256 checksums, skipping Git metadata and build output directories. If you see missing, extra or changed files, stop and start again with a fresh copy of the original source.

To make the current app, continue in the same shell and working folder with the [59.0.0 build instructions](../releases/59.0.0/). The [final check](../releases/59.0.0/PUBLIC-SOURCE.json) covers the r21 source, the [13 release changes](../releases/59.0.0/SOURCE-MANIFEST.json) and the portable test script. The [native bridge](native/) is built separately.

Matching source files establishes which code you have. The SDK, libraries, signing and packaging steps also affect the finished app.
