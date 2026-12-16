# Automatic checks

The [GitHub workflow](../../.github/workflows/ci.yml) checks changes to the Metal graphics project. It runs on updates to `main` and `develop` and on pull requests into `main` when GitHub Actions is enabled.

The jobs check the build tools, compile the C++ bridge and graphics demos, and check the shell scripts and [backend task records](../../docs/backend/). A successful build tells you the code compiled. See the [Mac preview results](../../smash-couch/STATUS.md) for what was checked in the app.

For local development, see the [toolchain guide](../../docs/toolchain.md). To use Smash Couch, start with [the Mac download](../../README.md).
