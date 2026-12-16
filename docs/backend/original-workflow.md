> **Historical reference.** For current instructions, see [Working on Smash Couch](../../AGENTS.md). The original backend task files now live in [docs/backend](./). The directory map and examples below describe the older layout.

# Working on the Switch Metal backend

This file describes the original project's workflow for coding assistants such as Cursor, Claude Code, Copilot, Windsurf and Devin. Start here when working on the graphics backend. For the launcher, see [Smash Couch](../../smash-couch/README.md).

## 1. Project scope

The project adds a native Apple Metal graphics backend to Ryubing, a Nintendo Switch emulator. On macOS it sends graphics work directly to Metal, avoiding the extra translation through Vulkan and MoltenVK. Ryubing remains the emulator. Other platforms are outside the scope of this backend.

**Success criteria** — On an Apple Silicon Mac, at least 15 of the top 20 Switch games should be playable at 30 frames per second or more. The target for 2D games is at least 60 frames per second.

### Language

The original maintainer required Simplified Chinese for comments, Git commits, documentation, session logs, and task descriptions and evidence in PROGRESS.md. The original AGENTS.md allowed both languages. Identifiers, technical names such as DXIL, SPIR-V and metallib, and command-line arguments could stay in English.

**This fork uses English for all of those materials.** Keep technical identifiers and commands intact. Correct contributions that do not follow the language rule before accepting them.

---

## 2. How the four project files work together

| File | Purpose | Updated by | When |
|---|---|---|---|
| `AGENTS.md` | Working rules | Maintainer | Rarely |
| `PROGRESS.md` | Task list and status. The original plan specified 220 tasks. | Agent | After each task |
| `NEXT_TASK.md` | Next assignment from PROGRESS.md | Script | After each commit |
| `SESSION_LOG.md` | Record of the work | Agent | At the end of each session |
| `blueprint/` | Architecture, design decisions and shader paths | Maintainer | When the design changes |

Read `NEXT_TASK.md` to find the assignment. The script reads `PROGRESS.md`, which follows the plan in `blueprint/`.

---

## 3. Required steps for each session

1. Read `NEXT_TASK.md` to identify the task, such as P0.1.
2. Read the relevant section of `blueprint/`.
3. Mark the task 🔄 in `PROGRESS.md`.
4. Carry out the task.
5. Check the acceptance criteria.
6. Mark the task ✅ and add the completion time and evidence path to `PROGRESS.md`.
7. Stage and commit the work with `git add` and `git commit` using Conventional Commits.
8. Run `python3 tools/gen_next_task.py`.
9. Append a summary to `SESSION_LOG.md`.

### Task status in PROGRESS.md

- ⬜ Pending. Work has yet to begin.
- 🔄 In progress. Only one task can be active at a time.
- ✅ Complete. Include a timestamp and evidence.
- 🚫 Blocked. Record the reason in the blockers table.
- ⏸️ Skipped. Explain why the task was deliberately left out.

---
## 4. Architecture Quick Check (Simplified Version)

### Four architectural decisions (ADR) – Prohibited from overturning without human approval

| ADR | Decision | Reason |
|-----|------|------|
| ADR-001 | Use Slang → DXIL → MSC as the primary shader path | Apple supplies MSC. Slang has a mature DXIL backend. No Maxwell → DXBC compiler is available for airconv. |
| ADR-002 | Use Ryubing as the emulator | It provides GAL and the IRenderer and IPipeline interfaces. Astris source code is unavailable. |
| ADR-003 | C++/C# Hybrid Architecture | metal-cpp (C++) implements zero-overhead Metal calls; C# implements the Ryubing GAL interface through P/Invoke bridging |
| ADR-004 | Provide five shader paths | At runtime, try A, then C, then B. Report an error if all three fail. |

### Five shader paths

```
Maxwell SASS → Ryujinx Decoder → Structured IR
    ├── CommandMapper → Native Slang Syntax (HLSL style)
    │     ├── Path A (Main ⭐): → Slang -target dxil → DXIL → MSC → metallib
    │     ├── Path B (alternative): → Slang -target metal → MSL → xcrun metal → metallib
    │     └── Path D (Optimization): → Slang -target spirv → SPIR-V → spirv-opt → Slang -target dxil → MSC
    ├── CodeGen/Glsl → GLSL
    │     └── Path C (SPIR-V bridge): → glslangValidator → SPIR-V → spirv-opt → SPIRV-Cross → MSL
    └── Path E (Cross-validation): → shader-compiler-rs → GLSL' → Any path
```

> **P1 Experimental conclusion**: The input for Path A/B/D was changed to the native Slang syntax (not GLSL) because GLSL's std140/push_constant is incompatible with DXIL SM 6.0. See details `docs/shader-debug.md`.

### Three-layer Maxwell reference system

- First layer (register level): deko3d `engine_3d.def` + envytools `rnndb`
- Second layer (instruction level): NVK Maxwell backend + MaxAs + nvdisasm
- Third layer (shader level): Ryujinx decoder + shader-compiler-rs

### Runtime: libmetal_bridge (C++)

```
libmetal_bridge/
├── MetalDevice     — MTLDevice Creation, GPU Selection
├── MetalQueue      — MTLCommandQueue Management
├── MetalBuffer     — MTLBuffer (StorageMode: Managed/Private/Shared)
├── MetalTexture    — MTLTexture + Maxwell→MTLPixelFormat mapping table
├── ShaderCompiler  — Slang API + libmetalirconverter + caching
├── CommandMapper   — Maxwell status → Metal API (refer to deko3d)
└── Presenter       — CAMetalLayer, swap chain
```

### Ryubing integration method

Implement `Ryujinx.Graphics.GAL.IRenderer` and `IPipeline` in C#. Use P/Invoke in `MetalNative.cs` to call libmetal_bridge.

### Ten stages

| Stage | Name | Number of weeks | Acceptance criteria |
|------|------|------|----------|
| P0 | Setting up the development environment and toolchain | 1-2 | tools-verify.sh Everything is OK |
| P1 | Shader pipeline proof of concept | 2-3 | ≥3 path validations passed, ≥3 real game shaders can be compiled |
| P2 | 8-level progressive rendering Demo | 5-6 | D8 Complex Demo ≥60fps |
| P3 | Ryubing fork and GAL integration | 2-3 | Ryujinx.Graphics.Metal compilation passed |
| P4 | Core Metal backend implementation | 5-6 | 2D games can start rendering |
| P5 | Command mapping and state tracking | 3-4 | 3D homebrew can be rendered |
| P6 | Testing and verification system | 3-4 | 50+ test cases passed, CI green |
| P7 | Performance optimization with MetalFX | 3-4 | D8≥60fps, 3D≥30fps |
| P8 | Compatibility repair | 3-4 | Top 20 games ≥15 playable |
| P9 | Release preparation | 1-2 | Public Beta Release |

---

## 5. Directory map

```
switch-metal-backend/
├── AGENTS.md              ← This document — Agent Entry
├── PROGRESS.md            ← 220 Task status machine
├── NEXT_TASK.md           ← Automatically generated current tasks
├── SESSION_LOG.md         ← session audit records
├── README.md              ← Overview of the projects aimed at human reading
├── CONTRIBUTING.md        ← Guide to Human Contribution
├── Makefile               ← Top-level build commands
├── blueprint/            ← Complete technical specifications
│   ├── architecture.md    ← ADR, shader path, libmetal_bridge design
│   └── agent-ops.md       ← Agent operating system detailed design
├── .githooks/pre-commit   ← Automatic verification progress before commit + regenerate NEXT_TASK
├── .github/               ← Issue/PR template
├── libmetal_bridge/       ← C++ Metal runtime (metal-cpp)
├── ryubing/               ← Replica Ryubing (including the Metal GAL backend)
├── demos/                 ← D1–D8 Progressive Rendering Demo
├── tests/                 ← 50+ Test cases (4-layer pyramid)
├── tools/                 ← gen_next_task.py, verify_progress.py, etc
├── smash-couch/           ← The native Metal .53, launcher, and UI source code snapshots requested by users for synchronization
├── docs/                  ← Human documents
└── ci/                    ← CI/CD workflow
```

---

## 6. Environmental constraints

- **Development equipment**: M1 Mac (8GB RAM / 256GB SSD), **Only Xcode Command Line Tools, no Xcode.app**
- **Available shader paths**: Path A (Slang→DXIL→MSC) ✅ Completely available; Path B/C (requires xcrun metal) ❌ Currently unavailable
- **MSC compatibility**: Apple documentation claims that Xcode 15+ is required, but in practice it may only need the CLT SDK. P0.1a Task responsible for verification
- **C++ compilation**: The metal-cpp header file can be compiled using the macOS SDK included with CLT, and it will not be affected
- **Debugging tools**: No Instruments / GPU Frame Capture, available with the RenderDoc Metal plugin or Xcode GPU Capture (requires additional installation)

## 7. Programming specifications (strictly required)

### Language standards

| Language | Standard | Scope of use | Key rules |
|------|------|----------|----------|
| C++ | C++17 | libmetal_bridge/ | Using metal-cpp, you don't need the ObjC header file from Metal.framework |
| C# | C# 12 / .NET 8 | ryubing/ | Follow Ryubing code style; use P/Invoke bridging C++ |
| MSL | Metal 3.0 | ShaderCompiler output | Target Apple GPU Family 7+ |
| GLSL | 4.60 | ShaderCompiler Input | Only compatible subset of Maxwell |
| Python | 3.11+ | tools/, ci/ | Includes type annotations; does not rely on third-party packages beyond the standard library |
| Shell | bash 3.2+ | tools/*.sh, ci/ | Strict mode: `set -euo pipefail` |

### Global rules

1. Implement only the current task. Keep unrelated changes separate.
2. Check the blueprint and the Ryubing source for each API before using it.
3. If you create files outside the directory map, update the map here at the same time.
4. Make one commit per task.
5. Provide a file path or shell output for every ✅.
6. Write comments, commit messages and session logs in English for this fork.

---

## 7. Check claims against sources before each session

### Required checks

1. Verify Metal APIs against Apple's documentation or the metal-cpp headers. Trace them to the Metal Shading Language Specification, the SDK's metal-cpp headers or the approved list in `blueprint/architecture.md`.
2. Check the signatures of IRenderer and IPipeline directly in Ryubing's `src/Ryujinx.Graphics.GAL/`.
3. Test every acceptance criterion. If three paths must compile, provide actual compiler output for at least three paths.
4. Mark a task complete in PROGRESS.md only with a timestamp and a path to evidence such as a log, screenshot description or test output.
5. Keep at most one 🔄 in PROGRESS.md.
6. Keep ADR-001 through ADR-004 unchanged. If one needs revision, mark the task 🚫 and explain why in the blockers table.
7. Use the five shader paths in ADR-004. Adding a sixth requires evidence that paths A through E all fail in a specific case and approval from a person.
8. Read `NEXT_TASK.md` and `blueprint/architecture.md` before coding. Read the relevant Ryubing source before changing it.

### Evidence for factual claims

Support each claim in code or comments with one of the following sources.

- A specific line in `blueprint/architecture.md`
- A page in a named Apple Metal document
- A file and line number in the Ryubing source
- Verified experimental output in `workfiles/`

If you cannot verify a claim, write `// TODO: Pending verification`.

---

## 8. Commit conventions

```
<type>(<scope>): P{X}.{Y} <Task description> [done]

type:  feat | fix | docs | test | refactor | perf | build | ci | chore
scope: tools | demo | gal | metal | shader | cmd | test | docs

Example:
feat(shader): P4.2.1 implements the Slang→DXIL compilation pipeline [done]
```

Each commit must include:
1. Reference the exact task number (P{X}.{Y})
2. End completed tasks with `[done]` and work in progress with `[wip]`.
3. Use the correct scope:

| Stage | Scope |
|------|-------|
| P0 | tools |
| P1 | tools |
| P2 | demo |
| P3 | gal |
| P4 | metal |
| P5 | cmd |
| P6 | test |
| P7 | perf |
| P8 | fix |
| P9 | docs |

**Use English for commit descriptions in this fork.** Keep identifiers such as P4.2.1, Slang and DXIL unchanged.

---

## 9. Reference for tool scripts

| Script | Uses | When to run |
|------|------|----------|
| `tools/gen_next_task.py` | Parse PROGRESS.md → Generate NEXT_TASK.md | After each task commit |
| `tools/verify_progress.py` | Verify PROGRESS.md format consistency | Before every commit (automatically called by the pre-commit hook) |
| `.githooks/pre-commit` | Run verification + generate before commit | `git commit` Automatically triggered at the time |
| `Makefile` | Build commands | `make build`, `make test`, `make verify` |

### Pre-commit hook workflow

```
git commit
  → Trigger .githooks/pre-commit
    → python3 tools/verify_progress.py   (commit will be blocked if verification fails)
    → python3 tools/gen_next_task.py     (Update NEXT_TASK.md)
    → git add NEXT_TASK.md
  → Continue the commit
```

---

## 10. Emergency handling

### Task is blocked (🚫)

1. Mark tasks with 🚫 in PROGRESS.md
2. Add a row to the blocked list: Block ID, description, affected task ID, proposed solution
3. If other tasks can release the block → switch to execute that task
4. If human intervention is required → stop, report the blockage in SESSION_LOG.md, and do not continue

### If the build fails

1. Stop before starting another task.
2. Fix the build first.
3. Record the repair process in SESSION_LOG.md

### Conflict with the blueprint

1. The blueprint is prioritized over your memory
2. If the blueprint looks incorrect, mark the task with 🚫 and attach an explanation
3. Prohibit "fixing" the blueprint — that's a human decision

---

## 11. Quick reference: Start a new Agent session

```
# Step 1: Read the current task
cat NEXT_TASK.md

# Step 2: Read the relevant technical specifications
cat blueprint/architecture.md | grep -A 50 "Your task number"

# Step 3: Check the completed status
cat PROGRESS.md | head -20

# Step 4: Mark the task as in progress
# (Edit PROGRESS.md: Change your task's ⬜ to 🔄)

# Step 5: Execute
# (Doing work)

# Step 6: Verify and submit
python3 tools/verify_progress.py
git add -A
git commit -m "feat(scope): P{X}.{Y} Task description [done]"
python3 tools/gen_next_task.py

# Step 7: Record
# Append to SESSION_LOG.md
```

---

## 12. Reference index

| Document | Location | When to read |
|------|------|----------|
| Complete blueprint (V8) | `deliverables/switch-macos-metal-backend-blueprint.html` | Deeply understand any architecture decisions |
| Agent operation manual | `blueprint/agent-ops.md` | Agent system design details |
| Architecture specifications | `blueprint/architecture.md` | Technical specifications (ADR, shader path, module design) |
| Ryubing IPipeline | `src/Ryujinx.Graphics.GAL/IPipeline.cs`(In Ryubing fork) | When implementing the GAL interface |
| Apple Metal Documentation | https://developer.apple.com/metal/ | Metal API Reference |
| Metal Shader Converter | https://developer.apple.com/metal/shader-converter/ | MSC Usage and CLI Parameters |
| Slang Document | https://shader-slang.org/ | Slang compiler parameters and targets |
| deko3d | https://github.com/devkitPro/deko3d | Maxwell register reference (engine_3d.def) |
| envytools | https://github.com/envytools/envytools | Maxwell Hardware Register Database (rnndb) |

---

## 13. Technical references

> This guide covers working rules. Read the relevant technical notes in `docs/` for each task.

| Task stage | Read when needed | Content |
|----------|-----------|------|
| P0~P1 Toolchain usage | `docs/toolchain.md` | Tool path, version, quick command lookup, known traps, environment constraints |
| P1 shader Verification | `docs/shader-debug.md` | SPIR-V verification process, common compilation errors, health check |
| P3 GAL integration | `docs/gal-mapping.md` | IPipeline→Metal API mapping table, 63 method grouping |
| P4 Metal implementation | `docs/metal-api.md` | metal-cpp core mode: Device/Buffer/Texture/RenderPipeline |

---

*Original update on 2026-10-09 added the Smash Couch snapshot.*

## Smash Couch source code snapshot

2026-10-09 The locally synchronized Smash Couch work requested by the user is located at `smash-couch/`; the entrance is its `README.md`, `STATUS.md` and `BUILD.md`. This is an independent snapshot that preserves the original source code language and exact hashes, without marking the old blueprint tasks as completed or changing the original ADR. The source code identity, diagnostic evidence, operational acceptance, and installation status of this snapshot are recorded separately; subsequent operations still require current user authorization and approval checks from the original project.
