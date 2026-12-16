# Checks you can run today

From the top of the project, run **make test**. This checks all four download checksums, tests the ZIP contents and checks the progress record. It works offline without a game, a controller or a GPU session. See [the Mac results](../../smash-couch/STATUS.md) for the limits of those checks.

## Phase 6 graphics test plan

The plan calls for many small unit tests and a few full system tests. Each level checks a different part of the graphics backend.

| Level | Planned tests | Language | Framework | Coverage |
|---|---|---|---|---|
| Unit | 30–50 | C++ / C# | Catch2 / xUnit | Utility functions, format mappings and isolated logic |
| Functional | 20–30 | C++ / C# | Catch2 / xUnit | The API of each Metal module |
| Integration | 10–15 | C++ / Python | Custom harness | End-to-end shader compilation and the C# to C++ bridge through P/Invoke |
| System | 3–5 | C# / Shell | Ryubing launch script | Starting a game and rendering complete frames |

## Run

```bash
make test              # All tests
make test-unit         # Only unit tests
make test-integration  # Integrated test only
```

## CI integration

The plan calls for GitHub Actions to run these tests automatically. Check the configured jobs in `.github/workflows/ci.yml`.
