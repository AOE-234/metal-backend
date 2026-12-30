# Smash Couch 59.0.4 (source only)

[59.0.0 preview](../59.0.0/) · [Setup guide](../../HOW-TO-USE.md) · [Player patch](player-from-59.0.0.patch) · [Checksums](SHA256SUMS.txt) · [MIT license](LICENSE.txt)

There is no app download for 59.0.4. Players should use the [59.0.0 preview](../59.0.0/). No game, keys, firmware or saves are included.

This was the maintainer's own build. It opens a progress library in `~/Library/Application Support/Smash Couch/Lab/KeepProgress59` instead of the public preview's `Portable59`, so it is not a replacement for the 59.0.0 app. The player inside 59.0.4 differs from the public 59.0.0 player by one patch ([player-from-59.0.0.patch](player-from-59.0.0.patch), four C# files, one of them new). That change came in with 59.0.3 and uses the same MIT license.

## Changes

Compared with 59.0.3, 59.0.4 includes:

- Correct button names on screen for GameCube controllers and single Joy-Con.
- Clicking Start with the mouse no longer passes a held button into the game.
- The start sound no longer plays when a start is refused by the first checks. A later check can still stop the launch after the sound.
- Shared prompts read "a main button" where controllers may not have an A button.
- Plain messages when a settings or session check fails.
- An old retry timer no longer cancels a newer Switch 2 controller connection attempt.
- Faster check for a running game: the launcher asks the kernel instead of starting `pgrep` three times when opening.
- Whole-module optimization enabled and unused diagnostic code removed.

Between 59.0.0 and 59.0.3, the launcher also gained the progress library, import and window (`Progress*.swift`), save protection (`SaveProtection.swift`) and reuse of prepared graphics (`ShaderReuse.swift`).

The [player patch](player-from-59.0.0.patch) saves the Mac (Metal) shader code the player translated and reuses it at later starts instead of translating the same programs again. It runs only when the launcher sets `SMASH_COUCH_REUSE_MSL=1`. It does not remove first-time pauses, Metal still prepares its pipelines at every start, and no speed gain was measured in a match.

## For developers

The complete launcher source is in [Sources](Sources/). On an Apple Silicon Mac with Apple Command Line Tools, [compile.sh](compile.sh) compiles the launcher program alone for macOS 14, not the player or a finished app:

```sh
bash compile.sh build/launcher
```

To include the player change, follow the [59.0.0 build guide](../59.0.0/) until `public-source` is made and checked, then run `git -C public-source apply` with [player-from-59.0.0.patch](player-from-59.0.0.patch) before `build-runtime.sh`. The 59.0.0 source check must run before the patch, because the patch changes the tree. The patch was checked: it applies to the published 59.0.0 source and produces the same four source files that the installed player was built from. The full player was not rebuilt for this release.

Tested with software checks only; no match was played with 59.0.4. Tests are not included because their fixtures hold private folder paths. See [LICENSE.txt](LICENSE.txt) for license terms.
