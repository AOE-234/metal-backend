# Architecture specifications

> See the [archived Metal backend blueprint](archive/switch-macos-metal-backend-blueprint.html) for the original design.

## Five shader compilation paths

```
Maxwell SASS → Ryujinx Decoder → Structured IR
    │
    ├── CommandMapper → Native Slang Syntax (HLSL style)
    │       ├── Path A (Main ⭐): → Slang -target dxil → DXIL → MSC → metallib
    │       ├── Path B (alternative): → Slang -target metal → MSL → xcrun metal → metallib
    │       └── Path D (Optimization): → Slang -target spirv → SPIR-V → spirv-opt → Slang -target dxil → MSC
    │
    ├── CodeGen/Glsl → GLSL
    │       └── Path C (SPIR-V bridge): → glslangValidator → SPIR-V → spirv-opt → SPIRV-Cross → MSL
    │
    └── Path E (Cross-validation): → shader-compiler-rs → GLSL' → Any path
```

> **P1 Experimental conclusion**: CommandMapper outputs Slang native syntax instead of GLSL, because slangc DXIL is incompatible with GLSL's std140/push_constant, while Slang native syntax is completely compatible with DXIL SM 6.0. See docs/shader-debug.md for details.

Retraction strategy: Path A → Path C → Path B

## Maxwell Hardware Reference: Three-Layer Architecture

- **First layer (register level)**: deko3d engine_3d.def + envytools rnndb
- **Second layer (instruction level)** — NVK Maxwell backend + MaxAs + nvdisasm
- **Third layer (shader level)** — Ryujinx decoder + shader-compiler-rs

## Runtime architecture

```
libmetal_bridge/ (C++)
├── MetalDevice     — MTLDevice Creation, GPU Selection
├── MetalQueue      — MTLCommandQueue Management
├── MetalBuffer     — MTLBuffer (Managed/Private/Shared mode)
├── MetalTexture    — MTLTexture + Pixel format mapping table
├── ShaderCompiler  — Slang + libmetalirconverter + Cache
├── CommandMapper   — Maxwell state → Metal API
└── Presenter       — CAMetalLayer, swap chain
```

## Ryubing integration method

Implement `IRenderer` and `IPipeline` in the `Ryujinx.Graphics.GAL` namespace. The C# layer calls the C++ library libmetal_bridge through P/Invoke in `MetalNative.cs`.

## Key architectural decisions (ADR)

- **ADR-001** — Slang+MSC is the main shader path (no need for airconv — there is no Maxwell→DXBC compiler)
- **ADR-002** — Ryubing is an emulator base (no need for Astris — no source code)
- **ADR-003** — C++/C# Hybrid Architecture
- **ADR-004** — Five-path redundancy, automatic fallback

## Environmental constraints (Phase 0 has been verified)

- **Development equipment**: M1 Mac, 8GB RAM / 256GB SSD, install only Xcode Command Line Tools (no Xcode.app)
- **Path availability**:
  - ✅ Path A: Slang → DXIL → MSC → metallib — Completely available, end-to-end verified
  - ✅ Path D: Slang→SPIR-V→opt→DXIL→MSC — Completely available
  - ❌ Path B/C: Required `xcrun metal`(Included only in the complete Xcode), temporarily unavailable, non-blocking
- **MSC status**: ✅ Confirmed to be fully available only in the CLT SDK environment (P0.1a verification passed). The Apple documentation states that Xcode 15+ is required, but it actually does not depend on it
- **metal-cpp**: MTLDevice.h exists in the CLT SDK (P0.1b verification passed), can be compiled directly
- **Debugging restrictions**: No Instruments / GPU Frame Capture (requires a complete Xcode), can be replaced with the RenderDoc Metal plugin

## Reference implementation

- **Ryubing** (`~/dev/ryubing/`): Nintendo Switch emulator, C#, GAL abstraction layer (IRenderer/IPipeline)
- **dxmt** (`~/dev/dxmt/`): 3Shain/dxmt v0.80, C++, DirectX→Metal translation layer, Device/Queue/Buffer/Presenter reference
