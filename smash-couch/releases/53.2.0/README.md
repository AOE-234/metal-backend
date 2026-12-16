# Smash Couch 53.2.0

This early version needed a specific local installation. Use the [complete Mac preview](../../HOW-TO-USE.md) for a first installation.

[Launcher source and tests](source/) · [Original build checks](records/) · [Runtime source](../../runtime/53/)

## Recreate the historical build

Follow the [runtime instructions](../../runtime/) and stop after 53. The matching source contains 5,175 files. The original build used .NET SDK 9.0.305, an Apple Silicon Mac, a single build worker and 165 saved dependency packages. Its native support files are in the [bridge folder](../../runtime/native/).

In the launcher source folder, run `bash run-cpu-checks.sh` for the software checks and `bash build-launcher.sh` to build a separate copy. The checks use example files. The original settings check required the actual player and its private configuration.

The [old installation script](https://github.com/AOE-234/metal-backend/blob/4e30a188c0e64b8de402137f09e0113e6dd55f2e/smash-couch/launcher/install-preview53.py) is preserved for reference. Its signed package and installation approval were specific to the original machine. Keep any working app, saves and caches in place.
