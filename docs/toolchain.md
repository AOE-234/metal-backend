# Toolchain Quick Check Table (Phase 0 verification passed)

> **Source** — Tools, paths, versions, and core commands verified one by one in Phase 0.

## Tool list

| Tools | Path | Version | Uses | Verification task |
|------|------|------|------|----------|
| **devkitPro** | `/opt/devkitpro/` | Latest | Switch development toolchain (including deko3d) | P0.1 |
| **slangc** | `slangc` (PATH) | Latest | Slang/HLSL/GLSL→DXIL/SPIR-V/Metal compiler | P0.2 |
| **metal-shaderconverter** | `/usr/local/bin/metal-shaderconverter` | 4.0 | DXIL→metallib conversion (Path A core) | P0.3 |
| **libmetalirconverter** | `/usr/local/lib/libmetalirconverter.dylib` | 4.0 | MSC Runtime Library (P/Invoke Calls) | P0.3 |
| **spirv-as** | `/opt/homebrew/bin/spirv-as` | Latest | SPIR-V Assembler | P0.4 |
| **spirv-dis** | `/opt/homebrew/bin/spirv-dis` | Latest | SPIR-V Reverse Assembler | P0.4 |
| **spirv-val** | `/opt/homebrew/bin/spirv-val` | Latest | SPIR-V Verifier | P0.4 |
| **spirv-opt** | `/opt/homebrew/bin/spirv-opt` | Latest | SPIR-V Optimizer | P0.4 |
| **spirv-cross** | `/opt/homebrew/bin/spirv-cross` | Latest | SPIR-V→MSL conversion | P0.4 |
| **spirv-link** | `/opt/homebrew/bin/spirv-link` | Latest | SPIR-V linker | P0.4 |
| **glslangValidator** | `/opt/homebrew/bin/glslangValidator` | 11.16.3.0 | GLSL→SPIR-V compiler | P0.5 |
| **rustc** | `rustc` (PATH) | 1.95.0 | Rust compiler | P0.6 |
| **cargo** | `cargo` (PATH) | 1.95.0 | Rust Package Management | P0.6 |
| **dotnet** | `dotnet` (PATH) | 10.0.101 | .NET SDK (Ryubing Build) | P0.8 |
| **xcodebuild** | `xcodebuild` (PATH) | CLT only | Apple Build Tools (CLT only) | P0.1a |

## Shader compilation commands

### Path A — Main path (Slang→DXIL→MSC→metallib) ✅

```bash
slangc input.glsl -target dxil -entry main -stage vertex -profile sm_6_0 -o output.dxil
slangc input.glsl -target dxil -entry main -stage fragment -profile ps_6_0 -o output.dxil
slangc input.slang -target dxil -entry main -stage compute -profile cs_6_0 -o output.dxil
metal-shaderconverter output.dxil -o output.metallib
```

> Specify a profile for each stage. Use `sm_6_0` for vertex shaders, `ps_6_0` for fragment shaders (P1.7) and `cs_6_0` for compute shaders (P1.8). With `sm_6_0` on some simple fragment shaders, slangc returned 0 without producing DXIL.

### Path C — SPIR-V Bridge ✅

```bash
glslangValidator -V input.glsl -o output.spv
spirv-val output.spv
spirv-opt -O output.spv -o opt.spv
spirv-cross output.spv --msl --msl-version 30000 --output output.msl
```

### Path B — Slang→MSL→metallib ❌ Not available at the moment

Required `xcrun metal`(Includes only the complete Xcode).

### Slang General Tips

```bash
slangc -targets                                    # List all targets
slangc input.glsl -target dxil -target spirv \     # Multi-objective output
       -entry main -stage vertex -profile sm_6_0
```

## Known traps

| Trap | Performance | Solutions |
|------|------|----------|
| slangc DXIL does not generate output | No documents | Add `-profile sm_6_0` |
| DXIL does not generate output during the fragment stage | slangc returns 0 but no DXIL | Use `-stage fragment -profile ps_6_0` |
| GLSL std430 compute stage | E36107 unavailable features | Path A uses native Slang `RWStructuredBuffer` / `RWByteAddressBuffer` |
| MSC CLT Environment | Apple says Xcode 15+ is required | ✅ CLT SDK is enough |
| Path B/C is unavailable | xcrun error | Use only Path A |
| Ryubing Build Directory | No RID subdirectories | Don't bring `-r` Correct behavior |
| dxmt repository confusion | Multiple warehouses with the same name | use `3Shain/dxmt` |
| GLSL UBO/push_constant | slangc DXIL reports E36107 | P4 has made a decision: CommandMapper outputs the native Slang syntax directly, see shader-debug.md for details |
| glslangValidator suffix | `.glsl` Identification phase cannot be recognized | use `.vert.glsl` / `.frag.glsl` |
| gl_PointSize in DXIL SM 6.0 VS | SV_PointSize semantic invalid | Use other mechanisms to pass the point size, see shader-debug.md for details |
| mktemp sandbox restrictions | Operation not permitted | Fall back to `$SCRIPT_DIR/.tmp_test` |

## Environmental constraints (verified)

- MSC is fully available under CLT-only (DXIL→metallib 2840→5804)
- MTLDevice.h exists in the CLT SDK
- Path A is available end-to-end: slangc→DXIL→MSC→metallib, 6056 bytes
- Path B/C requires complete Xcode, non-blocking
- Ryubing: dotnet 10.0.101, `dotnet build -c Release` 22.5s

## Test data source (local cache)

> **Uses** — P1.6~P1.9 Real shader testing + P4~P8 references from the game debugging stage.

### Ryujinx shader cache (game data)

| Table of contents | Path | Quantity | Format | Uses |
|------|------|------|------|------|
| msl_dump | `~/Library/Application Support/Ryujinx/msl_dump/` | 100 pieces (50 pairs VS/FS) | MSL text | SPIR-V→MSL roundtrip product, containing helper such as spvFMul |
| metallib_cache | `~/Library/Application Support/Ryujinx/metallib_cache/` | 345 pieces | metallib binary | SHA256 naming, compiled Metal shaders |
| shader_dump | `~/Library/Application Support/Ryujinx/shader_dump/` | 4 pieces | metal + spv | Original shader source (.metal/.spv/.spv.dis) |

**msl_dump file naming rules**: `shader_{ID}_{Stage}.msl`, ID 1~100, Stage is Vertex or Fragment.

### deko3d example shader (known structure)

| Table of contents | Path | Content |
|------|------|------|
| deko3d_metal_runtime | `~/autommes/deko3d_metal_runtime/` | ObjC Metal Triangle Example (triangle.m, build_shaders.sh) |
| deko3d_slang_poc/shaders | `~/autommes/deko3d_slang_poc/shaders/` | 7 GLSL/Slang shaders (triangle, complex_v1~v4, test.slang) |
| deko3d_slang_poc/output | `~/autommes/deko3d_slang_poc/output/` | roundtrip product (roundtrip_vert.glsl, .msl, triangle_vert_maxwell.bin) |
| deko3d_slang_poc/test_output | `~/autommes/deko3d_slang_poc/test_output/` | 1333 pieces `.slang` Near-realistic corpus + 1298 pieces `.msl` Product; P1.8b scan `real_*`, `kirby_*`, `large_*`, `final_*`, `smp_*`, `v3_*`, `v4_*`, `batch*`, `deko3d*` |

### Data format description

- **MSL of msl_dump** — It is the SPIR-V→MSL reverse compilation result, including `spvFMul`, `spvFMulVectorMatrix` Wait for SPIR-V helper function template, non-handwritten MSL
- **deko3d GLSL** — Standard GLSL 4.50 + `GL_ARB_separate_shader_objects`, can be used as Path C input; Path A is recommended to use the native Slang syntax (see shader-debug.md for details)
- **metallib_cache** — It is already compiled binary, used for reference comparison rather than recompilation
- **Slang of test_output** — Quality varies, suitable for corpus detection and regression input. P1.8b Found 29 Path A issues that can be resolved through sample analysis, as well as 13 pending issues such as uninitialized variables, TEXCOORD overlap, tessellation/domain semantic misinterpretation, etc. See the official strategy `docs/shader-corpus.md`.

## Reference repository

| repository | Local path | Uses |
|------|----------|------|
| Ryubing | `~/dev/ryubing/` | Switch emulator C# source code |
| dxmt | `~/dev/dxmt/` | 3Shain/dxmt v0.80 DirectX→Metal translation layer |
