# Choosing shader samples

Use these rules to decide which real and realistic shaders from Phase 1 belong in unit, integration and regression tests.

## Current sources

| Source | Use | Status | Details |
|---|---|---|---|
| `~/autommes/deko3d_slang_poc/test_output/` | P1.8b extended scan | ✅ In use | Local Slang and MSL outputs include `real_*`, `kirby_*`, `large_*`, `final_*`, `smp_*`, `batch*` and `deko3d*`. The script reads them locally and leaves the large collection outside the repository. |
| `~/Library/Application Support/Ryujinx/msl_dump/` | P1.6/P1.7 vertex and fragment shader investigation | ✅ In use | Only vertex and fragment MSL were found. No compute samples appeared. Compiling MSL to metallib requires full Xcode, so checks here covered structure only. |
| `~/Library/Application Support/Ryujinx/shader_dump/` | P1.6–P1.8 exploratory checks | ✅ In use | A few `.metal`, `.spv` and `.spv.dis` files can help check Path C or compare paths. |
| Built-in Slang controls | P1.8b regression tests | ✅ In use | Test VS, FS, CS, RWStructuredBuffer, groupshared, atomic, RWByteAddressBuffer and RWTexture2D to verify core behavior on every run. |
| Built-in GLSL comparisons | P1.8b expected problems | ✅ In use | Path A has trouble with GLSL std430 storage buffers. Keep these samples to compare with Path C. |

## Sources excluded from formal evidence for now

| Source | Assessment | Next step |
|---|---|---|
| `maierfelix/bnsh-decoder` | The tool can be used with a lawfully obtained `.bnsh` input supplied by the maintainer. Keep ROM extracts out of the repository. | When a sample is available, add local instructions in `workfiles/` or a small index of hashes. |
| RyuSAK shared cache | Its origin and rights are unclear. Exclude it from evidence, automated checks and repository archives. | Limit use to private investigation of failure patterns. It cannot establish task completion. |
| Khronos GLSL specification examples | Reduce and rewrite them as small built-in controls. | Create P6 unit and integration tests. |
| Mesa shader-db and nouveau tests | Use individual examples without copying the whole collection. | Reduce failing samples and record the upstream path, license and trigger. |

## How P1.8b handles failures

`tools/test_shader_corpus_path_a.sh` runs two kinds of checks.

1. **Repeatable controls** must pass. Any failure indicates a Path A regression and stops the script.
2. **Local real and realistic samples** expose more failure modes. Record each problem and continue the scan.

This distinction keeps malformed inputs, uninitialized variables and mismatched shader values from obscuring a working main path. P4 and P6 can turn these findings into small reproductions, regression tests and fixes.

## Suggested tests

| Level | Samples | Goal |
|---|---|---|
| Unit | Built-in Slang controls and minimal failing examples | Check resource declarations, stage profiles and semantic mapping. |
| Integration | P1.6/P1.7/P1.8/P1.8b scripts | Exercise Slang → DXIL → MSC → metallib end to end. |
| Compatibility | Small examples from lawfully obtained game shaders | Detect regressions in real game features. |
| Performance | P1.9 benchmark using the same sample directory | Measure compile time, cache benefits and the distribution of failures. |

## Related guides

- `docs/p4-shader-risk-checklist.md` maps P1 findings to P4 and P5 priorities, blockers and deferred work.
- `docs/p1-bench-compile-spec.md` defines the P1.9 input groups, calculations and output fields.
