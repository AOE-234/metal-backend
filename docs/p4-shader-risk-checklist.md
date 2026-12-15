# Shader risks to address before Phase 4

For maintainers and agents preparing for P4 and P5. Use this checklist when implementing `MetalShaderCompiler`, `CreateProgram`, fallback logic and `CommandMapper`. It separates immediate requirements from work that can wait until later phases.

## What the tests revealed

P1.6–P1.8b showed that the main route works (`Path A = Slang → DXIL → MSC → metallib`). Real and realistic shaders also exposed several repeatable failures.

The main risk is now the quality of the source code passed to the compiler. If `MetalShaderCompiler` only calls the compiler, P4–P6 will repeatedly face the same problems. It needs to identify the shader stage, normalize the input, classify failures and decide when to try another path.

## Evidence from P1.8b

The expanded sample set produced these results.

- `29` shaders passed on Path A.
- `0` control samples failed.
- `13` real or realistic samples exposed problems.
- The passes covered `VS=12 / FS=12 / CS=5` (vertex, fragment and compute shaders).

The problems fall into three groups.

- Temporary variables used before initialization.
- Conflicting values passed between stages, such as `TEXCOORD overlap`.
- Features from other shader stages, such as `SV_DomainLocation`, appearing in vertex, fragment or compute input.

These results point to preparing shader inputs and handling predictable failures as the next priorities. They give little reason to keep questioning whether MSC or slangc works at all.

## Resolve these issues first

The following issues could block `CreateProgram` in P4 or fallback handling in P4.2.5. They could also make P6 results hard to interpret.

### 1. Match each stage to a compiler profile

Assign the profile in one place. Callers should supply the stage and let the compiler select the matching profile.

- Vertex uses `sm_6_0`.
- Fragment uses `ps_6_0`.
- Compute uses `cs_6_0`.

P1.7 showed that slangc can return success without producing DXIL when a fragment shader uses the generic `sm_6_0` profile. P1.8 showed that compute shaders need native Slang resource declarations. Assuming GLSL std430 layout can break them.

For P4, require an explicit stage value in the `MetalShaderCompiler` interface. Avoid guessing from a filename or source fragment. Include the stage, profile and path in every compiler log so failures can be traced.

### 2. Classify inputs and failures

Keep at least three groups.

- `must-pass` covers control samples and standard inputs. Any failure is a regression.
- `known-good corpus` contains real or realistic samples that currently pass.
- `known-failure corpus` contains known failures worth tracking.

P1.8b showed why the distinction matters. The main path works even though some real samples fail. Mixing expected failures with new regressions would make P6 logs misleading.

In P4, include a failure category alongside the success flag. Make failure details available to the cache index or the P6 test report.

### 3. Have `CommandMapper` generate native Slang

Use native Slang for Path A. Reserve GLSL for Path C and cross-checks.

Path A has repeatable compatibility problems with `std140`, `push_constant` and `std430`. For compute resources, native Slang declarations such as `RWStructuredBuffer`, `RWByteAddressBuffer` and `RWTexture2D` have been more reliable.

Define the output of `CommandMapper` in terms of Slang's rules. Generating GLSL-like text and patching it later risks reintroducing these errors.

### 4. Define when to try another path

In P4.2.5, an exception on Path A should trigger a diagnosis before another attempt.

1. Record whether the failure occurred in `slangc`, DXIL validation or MSC.
2. Decide whether Path C could help. A problem specific to Path A may justify switching. An error in the shader itself may affect both paths.
3. Save the successful path in the cache index so future runs can skip the search.

The compiler result should include the failed stage, a short explanation and a recommended fallback. Store the successful path alongside the source hash in the cache key where possible.

## Work that can wait until late P4 or P5

Record these issues now and address them in stages.

### 1. Uninitialized variables

Many `real_*`, `kirby_*` and `large_*` samples exhibit this problem. It may come from sample quality or code generation. P4 can begin by including these cases in the `known-failure corpus`. In P5, decide whether `CommandMapper` should insert initial values or the decoder should enforce stricter output rules.

### 2. TEXCOORD overlap and packing data between stages

The risk concerns how attributes are assigned. In P4, recognize and classify the error. In P5, address it together with `SetVertexAttribs`, resource binding and the rules for passing values between stages.

### 3. Reduce real failures to small test cases

P1.8b identifies large samples that fail. P4 should make the failure types reliably identifiable. In P6, reduce them to the smallest examples that reproduce each problem for unit and integration tests.

## Compatibility work reserved for P8

Account for these limits in P4 and P5 while keeping full compatibility work separate.

### 1. `gl_PointSize` and point sprites

P1 confirmed that DXIL Shader Model 6.0 has no direct `SV_PointSize` equivalent for vertex shaders. Connecting the main compiler in P4 can proceed without solving this compatibility issue.

### 2. Full geometry shader support

The blueprint schedules geometry shader work for `P5.11`. P1.8b showed the value of identifying inputs outside the usual vertex, fragment and compute stages before supporting them fully.

### 3. Full tessellation support

`SV_DomainLocation` exposed this risk early. Breaking Maxwell tessellation into operations that Metal can perform needs a separate design. Keep it outside the initial P4 implementation of `CreateProgram`.

## Recommended implementation order

1. Build a compiler interface that reports the stage, profile, log and fallback decision clearly.
2. Enforce native Slang as the default input. Allow GLSL only for Path C or tests.
3. Add a cache index that records the binary, successful path and failure summary.
4. Turn real failures from P1.8b into small, repeatable P6 tests.

Adding the cache before diagnostics and classification risks preserving bad results that are difficult to interpret.

## Minimum capabilities for P4

P4 can support further development once these conditions hold.

- Path A control samples pass consistently.
- The `known-good corpus` passes repeatedly.
- Failures in the `known-failure corpus` receive consistent classifications.
- A defined rule determines whether to try Path C after Path A fails.
- The cache records which path succeeded.

Full coverage of every real shader can come later.

## Recommended P6 test groups

| Group | Samples | How to judge the result |
|---|---|---|
| `must-pass` | Built-in controls | Block the commit on any failure. |
| `known-good` | Passing samples from P1.6–P1.8b | Treat a failure as a regression. |
| `known-failure` | Problems identified in P1.8b | Allow expected failures and flag changes in error type. |

See `docs/p1-bench-compile-spec.md` for the P1.9 sample groups and calculations.

## Why this order matters

P1 established that Path A works. The open question is whether the project can control the shader input and handle real failures. Design `MetalShaderCompiler`, `CommandMapper`, fallback logic and caching together. That lets P5 expand coverage without forcing P5 and P6 to diagnose the same failures repeatedly.
