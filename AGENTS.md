# Working on Smash Couch

Read [Contributing](CONTRIBUTING.md), [current Mac build instructions](smash-couch/releases/59.0.0/) and [preview results](smash-couch/STATUS.md). Use English in comments, documentation, commit messages and reports. Keep the original technical names used in code.

- Preserve the player and controller version pairings in the [release list](smash-couch/). Keep published archives, license notices, source manifests and rollback instructions together.
- Keep games, keys, firmware, settings, logs with personal paths, caches and saves private. Use synthetic samples and separate profiles for checks.
- Obtain authorization before installation or release. Report compilation, offline checks, actual startup, controller use and game play separately.
- Use the [backend record index](docs/backend/) for assigned Metal work. The original graphics task queue is separate from the Mac releases. Follow the [architecture decisions](blueprint/architecture.md) and [backend workflow](blueprint/agent-ops.md) when changing that code.
