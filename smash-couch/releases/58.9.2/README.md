# Launcher 58.9.2 for Apple Silicon

[58.9.2 launcher and instructions for r24-named](../../downloads/#only-for-older-installations) · [Controller guide](../../CONTROLLERS.md) · [59.0.0 preview setup](../../HOW-TO-USE.md)

This folder contains the launcher source used with r24-named. It does not supply the matching emulator, private configuration, or installation tools. The earlier r21 source is for 58.4.0.

## Check controller input without a game

From this folder on an Apple Silicon Mac with Apple's command line developer tools, run

```sh
bash check-controllers.sh
```

The 45 checks use sample Switch 2 reports and simulated button presses. They run without connecting a controller. The full local suite also depends on private configuration files excluded from this release.

## Build the launcher

The original build script expects the macOS 26.5 SDK in the Command Line Tools folder. Run it from a fresh copy with no earlier launcher build.

```sh
bash build-launcher.sh
```

The script creates `build/launcher-output/Smash Couch Smooth.app` and signs it locally. The download uses the installed copy named Smash Couch.app. Rebuilding does not install the game software or change which setup the launcher accepts.

[Controller layouts](Sources/LobbyScene.swift) · [Switch 2 input](Sources/JoyCon2.swift) · [Setup requirements](Sources/LobbyGate.swift) · [License](LICENSE.txt)
