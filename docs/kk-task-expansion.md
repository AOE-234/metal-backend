# How the kk report affects the project plan

The report `deliverables_kk-extraction-report.md` describes Metal backend work in the kk fork of Mesa. This note turns those findings into tasks and a testing order for this repository.

## 1. Main recommendations

Keep the original phase order. At the time of the report, `P3.1` was next, starting with the Ryubing fork and GAL integration. Add smaller tasks for the interface decisions after `P3.1`, early design and testing in `P4.1/P4.2`, and the mapping tables and regression samples in `P5/P6`.

The most useful ideas to reuse are how kk divides the modules, shares a compiler, manages workarounds, lists Metal limits and organizes its state mapping tables.

## 2. Useful findings

### Define the boundaries of libmetal_bridge

The kk `bridge/` separates the runtime into `device / compiler / buffer / texture / sampler / queue / command_buffer / encoder / heap / render_state / sync`.

Use that breakdown to refine the larger `MetalDevice / MetalQueue / MetalBuffer / MetalTexture / ShaderCompiler / Presenter` groups in `blueprint/architecture.md`. Define the directory layout and C calling interface early to limit repeated changes between `MetalNative.cs` and `libmetal_bridge`.

### Share one MTL4Compiler instance

The report recommends a global instance with reference counting and reuse by device (`device → compiler`). Define its lifetime in `P3.8` and `P4.2.x` from the beginning. This reduces the risk of intermittent crashes from several concurrent compilers and the need to redesign later.

### Keep workarounds in one place

The report covers the compiler singleton, language version 3.2, the discard guard, helper invocation lowering and the sample mask. Keeping these options together makes it easier to tell whether a missing feature or a workaround setting caused a problem in a test or user report.

### Turn Metal limits into tests

Check 1D textures, texelFetch offsets, cube map LOD, LOD bias, helper invocation, discard and subgroup ballot, vote, reduce and shuffle operations. Run small experiments before `P4.2` so these problems surface before games reach `P5/P8`. Reuse the examples in `P6.2` regression tests.

### Define limits and mappings early

The report lists resource alignment rules, limits on viewports, render targets and sample counts, and values for storage, comparison, blending and culling. Settle these rules early in the `P4.1` device and resource layer. Build the `P5` mapping table first, then fill in the Maxwell and GAL details.

## 3. Why smaller tasks help

The existing `P3.4/P3.7/P3.8/P4.1/P4.2/P5.1/P6.2` entries in [the backend roadmap](backend/PROGRESS.md) leave two risks.

- Designing the compiler singleton, opaque handles and enumeration mappings late could force changes to `MetalNative.cs`, `MetalShaderCompiler.cs` and resource management.
- Checking Metal limits only after connecting the emulator would delay failures and make them harder to diagnose.

Add focused design and test tasks while keeping the original phases.

## 4. Tasks to add

### Phase 3

- `P3.1a` — Finalize the `libmetal_bridge` module structure, C ABI and opaque handles.
- `P3.1b` — Decide how to share `MetalShaderCompiler` and use a bitmask to control workarounds.

These decisions give `P3.4 MetalNative.cs`, `P3.7 MetalDevice.cs` and `P3.8 MetalShaderCompiler.cs` a stable interface.

### Phase 4

- `P4.1.0` — Define hardware limits and resource alignment.
- `P4.2.0` — List the MSC and Metal restrictions and how to test each one.

Set the constants, limits and test coverage before implementing `P4.1.x` and `P4.2.x`.

### Phase 5

Use `P5.0` to create one Maxwell/GAL → Metal state mapping table for `P5.1-P5.10`. This keeps the mapping rules consistent as each operation is added.

### Phase 6

Use `P6.2.0` to turn the kk list of known Metal limits into automated shader compilation regression tests.

## 5. Priorities at the time of the report

Start with `P3.1` to prepare the Ryubing fork and working branch. Follow with `P3.1a` because it sets the interface between `MetalNative.cs` and `libmetal_bridge`. Complete `P3.1b` next so the compiler and workaround design is ready for `P3.8/P4.2`.

Keep `P4.1.0`, `P4.2.0`, `P5.0` and `P6.2.0` at the beginning of their respective phases. They can wait until those phases start.

## 6. Recommended order

1. `P3.1` — Fork Ryubing and create the feature/native-metal-backend branch.
2. `P3.1a` — Finalize the bridge structure and C ABI.
3. `P3.1b` — Finalize the compiler singleton and workaround design.
4. `P3.2-P3.10` — Implement the C# interfaces, P/Invoke calls and placeholder methods.
5. `P4.1.0` — Define hardware constants and resource alignment.
6. `P4.2.0` — Test the MSC and Metal restrictions.
7. `P4.2.1+` — Implement the compiler and fallback logic.

## 7. Changes recorded

The update added `P3.0`, `P3.1a`, `P3.1b`, `P4.1.0`, `P4.2.0`, `P5.0` and `P6.2.0` to [the backend roadmap](backend/PROGRESS.md). The planning work described here belongs to `P3.0`. Implementation begins at `P3.1`.
