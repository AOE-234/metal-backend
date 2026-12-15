# Set up Smash Couch 58.9.2

## Will this work on my Mac?

You need **both** of the following.

- An Apple Silicon Mac (M-series chip). The launcher requires macOS 14 or later. The full setup has only been checked on the development Mac.
- An existing Smash Couch setup with the **r24-named** game software and its matching approved settings. In Finder, press **Command–Shift–G**, paste the folder below and press Return.

```text
~/Library/Application Support/Smash Couch/Runtime/native-metal-58-couch-r24-named/
```

Look for **Super Smash Bros. Ultimate.app** inside. Its presence is a first check. The launcher also checks the files and settings before starting a game.

**Folder missing? Stop here.** This is a controller lobby for an existing setup. It cannot set up a new Mac from scratch. A regular emulator or a game file alone won't work. If you use 58.4.0 with r21, keep that pair together.

## Download and open

1. Close the game and lobby normally. Keep your working app in its own folder so you can switch back.
2. [Download Smash Couch 58.9.2 for Apple Silicon](https://raw.githubusercontent.com/AOE-234/metal-backend/main/smash-couch/downloads/Smash-Couch-58.9.2-macOS-arm64.zip). Double-click the ZIP in Finder if it hasn't opened automatically.
3. Open **Smash Couch.app** from the extracted folder. Run one copy at a time. The app is locally signed and has not been notarized by Apple. If macOS blocks it, review [Apple's guidance](https://support.apple.com/guide/mac-help/open-a-mac-app-from-an-unknown-developer-mh40616/mac) before deciding whether to continue.
4. [Connect your controller](CONTROLLERS.md). Press a face button on each controller, check everyone's player cards, then press the Start button shown on yours.
5. Hold the Start and Leave buttons together for two seconds to return to the lobby. To quit normally from the game window, press **Command–Q**.

## If the game won't start

Check the folder above and the message in the lobby. If the app reports a mismatch, close it and reopen your previous working launcher with its matching setup. Keep your saves and settings in place. Changing the file checks or renaming an older app will not install the missing software.

## Optional download check

In Terminal, run the command below and compare the long string it prints with the 58.9.2 line in [SHA256SUMS](downloads/SHA256SUMS). If they differ, discard that copy.

```sh
shasum -a 256 "$HOME/Downloads/Smash-Couch-58.9.2-macOS-arm64.zip"
```
