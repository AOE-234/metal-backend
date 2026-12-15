# Shader troubleshooting guide (Phase 1 onward)

## GLSL Feature Compatibility Matrix (P1 Verification Conclusion)

> If the shader compilation fails at any stage, please check this table first.
>
> **Important**: Input for Path A is not limited to GLSL. slangc simultaneously accepts GLSL, HLSL and native Slang syntax.
> **P4 Decision**: CommandMapper should output **native Slang syntax**(HLSL style), bypass the compatibility issues with GLSL UBO/push_constant.

| GLSL Features | Path A (slangc→DXIL→MSC) | Path C (glslang→SPIR-V) | Avoid the plan |
|-----------|:---:|:---:|----------|
| Simple VS (vec/mat operations) | ✅ | ✅ | — |
| Simple FS (color output) | ✅ | ✅ | — |
| texture() sampling (VS) | ✅ | ✅ | — |
| texture() sampling (FS) | ✅ (Path A) | ✅ | Path B's slang -target metal ❌ |
| FS usage `ps_6_0` profile | ✅ | — | P1.7 Fixed fragment stage profile |
| CS usage `cs_6_0` profile | ✅ | — | P1.8 Fixed compute stage profile |
| RWStructuredBuffer / RWByteAddressBuffer | ✅ (Native Slang) | — | Path A compute main syntax |
| groupshared + barrier | ✅ (Native Slang) | — | P1.8 Coverage |
| atomic add | ✅ (Native Slang) | — | P1.8 Coverage |
| RWTexture2D store | ✅ (Native Slang) | — | P1.8 Coverage |
| GLSL compute std430 | ❌ E36107 | ✅ | As a Path C contrastive corpus |
| layout(std140) UBO | ❌ E36107 | ✅ | Use Slang instead `ConstantBuffer<T>` Grammar |
| push_constant | ❌ E36107 | ✅ | Use Slang instead `[[vk::push_constant]]` or constant buffer |
| gl_PointSize (VS) | ❌ SV_PointSize Invalid | ✅ | DXIL SM 6.0 VS without this semantics, requires other mechanisms |
| #version 450/460 | ✅ | ✅ | — |
| GL_ARB_separate_shader_objects | ✅ | ✅ | — |
| layout(binding=N) uniform | ✅ | ✅ | Only `std140` The block of grammar is incompatible |
| mat4 * mat4 / mat4 * vec4 | ✅ | ✅ | — |
| if/else + ternary | ✅ | ✅ | — |
| for / while loop | ✅ | ✅ | — |
| sin/cos/pow/sqrt/abs | ✅ | ✅ | — |
| clamp/mix/min/max | ✅ | ✅ | — |
| Multiple varying outputs | ✅ | ✅ | — |
| Integer bit operations (&/\|/<</>>) | ✅ | ✅ | — |
| Local arrays + swizzle | ✅ | ✅ | — |
| normalize() | ✅ | ✅ | — |
| spvFMul and other SPIR-V helpers | — | ✅ (MSL output) | Only SPIR-V roundtrip products |
| mul() function (HLSL) | ✅ (Native Slang) | ❌ | GLSL used `*`, Slang used `mul()` |
| SPV→GLSL roundtrip | ✅ | — | spirv-cross --version 460 → Path A |

### Known failure modes and bypass options

| Error | Stage | Root cause | Go around | Future impact |
|------|------|------|------|----------|
| `E36107: unavailable features` | slangc DXIL | GLSL std140/push_constant does not have a corresponding semantics in DXIL SM 6.0 | CommandMapper directly outputs the native syntax of Slang (ConstantBuffer<T>,[shader("vertex")])| P4 has decided: Do not use GLSL as Path A input |
| `SV_PointSize is invalid` | slangc DXIL (dxc) | DXIL SM 6.0 VS No gl_PointSize semantics | Remove gl_PointSize or pass the point size in another way | Switch game commonly used point sprites, P4/P8 need to be processed |
| `E36107` (fragment texture) | slangc -target metal | Slang metal target FS does not support texture() | Path A is unaffected | Only Path B is unavailable, non-blocking |
| slangc returns 0 but no DXIL | slangc DXIL (FS) | Partial use of simple fragment sample `sm_6_0` Unproduced at the time | Fixed in the fragment stage `-profile ps_6_0` | P1.7 has been hardcoded in the script |
| `E36107` (GLSL compute std430) | slangc DXIL (CS) | GLSL storage buffer/std430 is not aligned with Path A main line | CommandMapper outputs native Slang `RWStructuredBuffer` | P1.8 has been used as a Path C contrast corpus |
| entry point parameter treated as uniform | slangc DXIL (CS) | deko3d raw samples contain parameters without system-value semantics | In the future, CommandMapper will need to explicitly annotate system semantics or switch to constant buffering | P1.8 raw sinewave can still be accessed through Path A |
| `unrecognized source file` | glslangValidator | `.glsl` The suffix does not identify the shader stage | use `.vert.glsl` / `.frag.glsl` Compound suffix | All scripts use a composite suffix |
| MSL is effective but cannot compile metallib | xcrun metal | Requires a complete Xcode.app; CLT-only does not have this tool | Replace with Path A (MSC) | P4+ requires installation of Xcode or use of MSC |
| mktemp Operation not permitted | Sandbox environment | macOS sandbox write restriction on /tmp | Fall back to `$SCRIPT_DIR/.tmp_test` | All scripts have built-in fallback logic |

## Path A Input Language Decision (P1 Experimental Conclusion)

```
❌ Original assumption:  Maxwell → Ryujinx decode → GLSL → slangc → DXIL → MSC → metallib
✅ Actual plan: Maxwell → Ryujinx decoding → Slang native syntax → slangc → DXIL → MSC → metallib
```

**Cause**: slangc cannot map the std140 UBO and push_constant for GLSL to the DXIL SM 6.0 semantics when processing, while the native Slang syntax (`ConstantBuffer<T>`, `[shader("vertex")]`, `SV_Position`) Fully aligned with DXIL, no compatibility issues exist.

**native Slang syntax examples**(CommandMapper reference template):
```slang
struct SceneData {
    float4x4 mvp;
    float4 lightDir;
};

ConstantBuffer<SceneData> scene;   // Alternative GLSL layout (std140) uniform

struct VSInput {
    float3 pos : POSITION;
    float3 normal : NORMAL;
};

struct VSOutput {
    float4 sv_pos : SV_Position;   // Replace gl_Position + gl_PointSize
    float3 worldNormal : NORMAL;
};

[shader("vertex")]                 // Alternative layout (location=N)
VSOutput main(VSInput input) {
    VSOutput output;
    output.sv_pos = mul(scene.mvp, float4(input.pos, 1.0));
    output.worldNormal = input.normal;
    return output;
}
```

**No IR intermediate layer is needed** — slangc is itself a complete compiler that includes built-in constant folding/dead code elimination/loop unrolling, and adding the IR layer only increases conversion overhead. The Ryujinx decoder provides a structured Maxwell instruction representation, allowing CommandMapper to directly generate Slang.

## SPIR-V Verification (mandatory execution after each compilation)

```bash
spirv-val output.spv
```

Common failures:
- `"ID xxx does not dominate its use"` → GLSL variable declaration order
- `"Capability xxx is not allowed"` → Slang: Target parameters are incorrect
- `"OpEntryPoint interfaces incompletely"` → Incomplete shader interface bindings

## Quick check of common compilation errors

| Error | Cause | Repair |
|------|------|------|
| slangc no output | Missing `-profile sm_6_0` | Add `-profile sm_6_0` |
| slangc "unknown target" | Target name is incorrect | `slangc -targets` View |
| MSC "unsupported DXIL" | DXIL version is too high | Try different shader models |
| spirv-cross MSL error | Missing BufferBlock | Add `--msl-decoration-binding` |
| glslangValidator syntax error | GLSL is incompatible | GLSL 460 + Maxwell compatible subset |

## Check shader sizes

- metallib ≈ 2× DXIL size (normal)
- metallib < DXIL → MSC conversion failed
- Typical: 2840B DXIL → 5804B metallib
- deko3d Simple VS: 3176B DXIL → 6216B metallib (≈1.96×)
- deko3d Simple FS: 2816B DXIL → 4884B metallib (≈1.73×, P1.7)
- deko3d raw CS: 4156B DXIL → 5360B metallib (≈1.29×, P1.8)
- compute minimum RWBuffer: 2956B DXIL → 4612B metallib (≈1.56×, P1.8)
- Ryujinx Real VS (msl_dump): 23~42KB MSL text (600~1000 lines)

## Quick check of debugging commands

```bash
spirv-dis input.spv -o output.spvasm     # Reverse assembly language
spirv-opt -O input.spv -o output.spv     # Optimization
spirv-cross input.spv --msl --msl-version 30000 --output output.msl
```

## Sources of real shader data

| Data | Path | Format | Uses |
|------|------|------|------|
| Ryujinx msl_dump | `~/Library/Application Support/Ryujinx/msl_dump/` | MSL text (100) | Real game shaders, can directly verify MSL syntax |
| Ryujinx metallib_cache | `~/Library/Application Support/Ryujinx/metallib_cache/` | metallib binary (345) | Compiled Metal shader, reference comparison |
| deko3d GLSL example | `~/autommes/deko3d_slang_poc/shaders/` | GLSL 4.50 (7) | Can directly run the known shader of Path A |

> See details `docs/toolchain.md` Test data source chapter.
