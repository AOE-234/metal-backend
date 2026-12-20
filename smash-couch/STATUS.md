# What’s been tested

[Get started](HOW-TO-USE.md) · [Controller details by model](CONTROLLERS.md)

## 59.0.0 preview

The Mac app now includes a separate copy of the player software. A new setup screen remembers your game and imports your keys and firmware. It starts with its own settings, controller preferences and saves. Older profiles stay separate.

Setup accepts one full game. It has no option to import a separate update, extra fighter packs or saves from an older app. Keep your old app if you rely on those.

- The setup window opened under a clean home folder on an Apple Silicon Mac running macOS 27.2.1.
- Sixteen offline checks with synthetic files covered imports, bad files, a moved game, reopening the profile, settings checks, backup exclusions and preparing one, four and eight player slots.
- The app and its bundled player passed their local signature checks. The player rejected a direct start without the required launch settings.
- **Still unverified** — Starting a real game, physical controllers in this build, play on a second Mac and opening through macOS download security on a new machine. The app has no Apple notarization.

## Earlier controller work

Version 58.8.0 added Switch 2 Bluetooth support. Version 58.9.0 added sideways controls for the original right Joy-Con and per-player button hints. Version 58.9.2 improved pairing help, added GameCube Home as Leave and kept ten automatic save backups.

The hands-on reports in the [controller guide](CONTROLLERS.md) come from earlier builds. A single original left Joy-Con still lacks a complete sideways layout.
