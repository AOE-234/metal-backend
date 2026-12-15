# CI/CD workflow configuration

## Flow line documents

| File | Uses |
|------|------|
| `ci.yml` | Main CI: Build + Verify + Test |
| (More to be added in Phase 6) | |

## Trigger conditions

- `push` To `main` or `develop`
- `pull_request` To `main`

## Homework

1. **Environmental verification** — Running `tools-verify.sh`
2. **Build libmetal_bridge** — CMake compiles the C++ bridge layer
3. **Build Demo** — Compile D1–D8 rendering Demo
4. **Code check** — Python compilation check + PROGRESS.md verification + ShellCheck

## Runtime requirements

- macOS (Apple Silicon or Intel + Metal support)
- Xcode Command Line Tools (including the Metal framework)
- Homebrew (install dependencies such as SPIRV-Tools)
