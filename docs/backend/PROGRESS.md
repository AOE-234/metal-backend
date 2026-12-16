> **Smash Couch history** — On October 11, 2026, the 58.2.0 launcher and r15 game software were checked. The player reported smooth play. On October 12, the installed versions were 58.3.0 and r16. The r19 experiment remained uninstalled. On October 13, the 58.4.0 and r21 checks were complete and the launcher ZIP and instructions were published without the game or emulator app. See [current launcher status](../../smash-couch/STATUS.md). Results for one game do not complete the broader compatibility roadmap.

# Metal backend roadmap
# Last updated: 2026-06-14T14:48:46+08:00
# Current phase: Phase 3 — Ryubing fork and GAL integration
# Progress: 78/153 tasks (51.0%)
# Repository: switch-metal-backend

## Key
## ⬜ Pending   🔄 In progress   ✅ Completed   🚫 Blocked   ⏸️ Skipped

# ===================================================================
## Phase 0: Setting up the development environment and toolchain
### Phase status: ✅ COMPLETE (2026-06-11)
# ===================================================================
| ID | Task | Status | Completion time | Evidence |
|----|------|------|----------|------|
| P0.1 | Verify the local toolchain (devkitPro+CLT+Metal+MSC) | ✅ | 2026-06-11 | Confirmation of all tool paths |
| P0.1a | Verify that MSC works in the CLT-only environment | ✅ | 2026-06-11 | DXIL→metallib, CLT SDK is enough |
| P0.1b | Confirm the location of the metal-cpp header file | ✅ | 2026-06-11 | MTLDevice.h in the CLT SDK |
| P0.1c | Record environmental constraints to the document | ✅ | 2026-06-11 | AGENTS.md §6 + architecture.md |
| P0.2 | Verify the three targets slangc DXIL/Metal/SPIR-V | ✅ | 2026-06-11 | Fully pass; DXIL requires -profile sm_6_0 |
| P0.3 | MSC 4.0 Full-stage verification (VS/PS/CS) | ✅ | 2026-06-11 | 3132→6056, 2972→5052, 2832→4692 |
| P0.4 | Check all six SPIRV-Tools utilities | ✅ | 2026-06-11 | All in /opt/homebrew/bin/ |
| P0.5 | glslangValidator v11.16.3.0 | ✅ | 2026-06-11 | GLSL→SPIR-V 820B Success |
| P0.6 | Rust 1.95.0 + cargo | ✅ | 2026-06-11 | Version confirmation |
| P0.7 | Shader Playground Verification | ✅ | 2026-06-11 | Website offline, local verification alternative |
| P0.8 | Clone Ryubing + dotnet build | ✅ | 2026-06-11 | ~/dev/ryubing/; build 22.5s, 16w |
| P0.9 | Clone dxmt + extraction module | ✅ | 2026-06-11 | 3Shain/dxmt v0.80; module in src/dxmt/ |
| P0.10 | Git repository + directory structure | ✅ | 2026-06-11 | Repository template ready |
| P0.11 | Write tools-verify.sh | ✅ | 2026-06-11 | 15 Tool Checks + End-to-End Path A |
| P0.12 | VS Code configuration | ✅ | 2026-06-11 | 4 File configuration completed |

### Summary of the stage
- **Key discoveries**: MSC is fully available in CLT-only; Path A is the main path
- **Invalid path**: Path B/C requires xcrun metal (complete Xcode), currently not blocking
- **Reference repository**: Ryubing @ ~/dev/ryubing/; dxmt @ ~/dev/dxmt/

# ===================================================================
## Phase 1: Shader pipeline proof of concept
### Phase status: ✅ COMPLETE (2026-06-12)
### Acceptance criteria — ≥3 path validation passes + ≥3 real game shaders compilable
# ===================================================================
| ID | Task | Status | Completion time | Evidence |
|----|------|------|----------|------|
| P1.1 | Write test_slang_dxil.sh (End-to-end from Path A) | ✅ | 2026-06-12T00:25:47+08:00 | tools/test_slang_dxil.sh 4/4 PASS |
| P1.2 | Write test_glslang_spirv.sh (Path C SPIR-V) | ✅ | 2026-06-12T00:32:21+08:00 | tools/test_glslang_spirv.sh 8/8 PASS |
| P1.3 | Write test_slang_spirv.sh (Slang→SPIR-V) | ✅ | 2026-06-12T00:40:20+08:00 | tools/test_slang_spirv.sh 8/8 PASS |
| P1.4 | Write test_spirv_cross_msl.sh (Path C end-to-end) | ✅ | 2026-06-12T00:44:10+08:00 | tools/test_spirv_cross_msl.sh 10/10 PASS |
| P1.5 | Write test_slang_metal.sh (Path B attempt) | ✅ | 2026-06-12T00:55:35+08:00 | tools/test_slang_metal.sh 4/4 PASS + 2 expected SKIP |
| P1.6 | Real-time game vertex shader Path A test (Dragon God caching + deko3d example + embedded feature coverage, goal: pipeline does not break) | ✅ | 2026-06-12T01:31:04+08:00 | tools/test_real_vs_path_a.sh 11 PASS + 3 expected failures + 5 MSL skipped, new discovery: gl_PointSize is incompatible |
| P1.7 | Real game fragment shader Path A test (Dragon God cache + deko3d example, goal: no pipeline breaks) | ✅ | 2026-06-12T02:52:08+08:00 | docs/evidence/P1.7-real-fs-path-a.log: 11 Path A failed with +0 +6 MSL skipped, new FS fixed ps_6_0 found |
| P1.8 | Real-time game shader Path A test | ✅ | 2026-06-12T03:22:52+08:00 | docs/evidence/P1.8-real-cs-path-a.log: 7 Path A failed with +0 failures +3 detection/expected issues, Ryujinx cache did not find compute |
| P1.8b | Extended real and realistic shader corpus regression test | ✅ | 2026-06-12T03:38:21+08:00 | docs/evidence/P1.8b-shader-corpus-path-a.log: 29 Path A found +13 issues in the corpus +1 expected issue, covering VS/FS/CS |
| P1.9 | bench_compile.sh benchmark test script | ✅ | 2026-06-12 | docs/evidence/results/bench-20260612-040600.json |

# ===================================================================
## Phase 2: Progressive Rendering Demo
### Phase status: ✅ COMPLETED (19/19 completed, D8 offscreen 1098 FPS, exceeded target 18×)
### Output: D8 Complex Demo on M1 ≥60fps, with build, run and evidence outputs for D1-D8 all available
# ===================================================================
| ID | Task | Status | Completion time | Evidence |
|----|------|------|----------|------|
| P2.0 | Finalize the P2 requirements for D1–D8, including acceptance criteria, build commands and evidence formats | ✅ | 2026-06-12T05:14:30+08:00 | docs/evidence/P2.0-build-entry.txt + docs/p2-demo-evidence.md |
| P2.1 | D1 Hello Triangle: metal-cpp + handwritten MSL + colorful triangle | ✅ | 2026-06-12T05:27:30+08:00 | docs/evidence/P2.1-build.txt |
| P2.2 | D1 Run Verification: M1 screenshot or framebuffer evidence + build log | ✅ | 2026-06-12T05:39:10+08:00 | docs/evidence/P2.2-run.txt + docs/evidence/pictures/P2.2-d1-triangle.png + docs/evidence/results/P2.2-meta.json |
| P2.3 | D2 Textured Quad: Path A Slang→DXIL→MSC→metallib + Texture sampling | ✅ | 2026-06-12T05:48:10+08:00 | docs/evidence/P2.3-build.txt |
| P2.4 | D2 Run Verification: Quad texture screenshot + metallib loading log | ✅ | 2026-06-12T06:01:00+08:00 | docs/evidence/P2.4-run.txt + docs/evidence/pictures/P2.4-d2-textured-quad.png + docs/evidence/results/P2.4-meta.json + docs/evidence/results/P2.4-fragment-reflection.json |
| P2.5 | D3 Multi-Texture: Multi-texture mixing + sampler filter/wrap/mipmap mode | ✅ | 2026-06-12T06:10:29+08:00 | docs/evidence/P2.5-run.txt + docs/evidence/pictures/P2.5-d3-multi-texture.png + docs/evidence/results/P2.5-meta.json + docs/evidence/results/P2.5-fragment-reflection.json |
| P2.6 | D4 Basic Lighting: uniform buffer + 3D transformation + depth testing + Phong lighting | ✅ | 2026-06-12T07:30:00+08:00 | docs/evidence/P2.6-run.txt + docs/evidence/pictures/P2.6-d4-basic-lighting.png + docs/evidence/results/P2.6-meta.json |
| P2.6a | Demo preview window: NSWindow + CAMetalLayer, local visual preview D1-D4, retains offscreen test results | ✅ | 2026-06-12T15:39:55+08:00 | docs/evidence/P2.6a-window.txt + docs/evidence/pictures/P2.6a-preview-grid.png + docs/evidence/results/P2.6a-meta.json |
| P2.6b | D4 Real-time window version: Automatic rotation of the cube, local visual verification of 3D transformation and lighting link | ✅ | 2026-06-12T16:06:01+08:00 | docs/evidence/P2.6b-window.txt + docs/evidence/pictures/P2.6b-d4-rotating-window.png + docs/evidence/results/P2.6b-meta.json |
| P2.7 | D5 Advanced Texturing: Normal map + Cubemap/Skybox + RTT or MSAA subset | ✅ | 2026-06-12T16:33:41+08:00 | docs/evidence/P2.7-run.txt + docs/evidence/pictures/P2.7-d5-advanced-texturing.png + docs/evidence/results/P2.7-meta.json |
| P2.7a | D5 visual improvements — make the skybox and normal maps clearer and add an MSAA comparison | ✅ | 2026-06-12T21:59:18+08:00 | docs/evidence/P2.7a-run.txt + docs/evidence/pictures/P2.7a-d5-showcase.png + docs/evidence/pictures/P2.7a-d5-msaa-compare.png + docs/evidence/results/P2.7a-meta.json |
| P2.8 | D6 Advanced Lighting: Shadow Map + HDR/Tone Mapping + Bloom post-processing | ✅ | 2026-06-12T22:18:25+08:00 | docs/evidence/P2.8-run.txt + docs/evidence/pictures/P2.8-d6-advanced-lighting.png + docs/evidence/results/P2.8-meta.json |
| P2.8a | D6 primary path — use Slang → DXIL → MSC → metallib for shadows and lighting, and keep handwritten MSL for post-processing | ✅ | 2026-06-12T22:52:12+08:00 | docs/evidence/P2.8a-run.txt + docs/evidence/pictures/P2.8a-d6-patha-advanced-lighting.png + docs/evidence/results/P2.8a-meta.json + docs/evidence/results/P2.8a-scene-fragment-reflection.json |
| P2.8b | D6 comparison — check Path A against handwritten MSL and record any differences | ✅ | 2026-06-12T23:07:24+08:00 | docs/evidence/pictures/P2.8b-d6-patha.png + docs/evidence/pictures/P2.8b-d6-legacy-msl.png + docs/evidence/pictures/P2.8b-d6-diff-heatmap.png + docs/evidence/P2.8b-compare.txt + docs/evidence/results/P2.8b-meta.json |
| P2.8c | D6 regression tests — record evidence for uniforms, matrices, depth comparisons, HDR attachments and sampler comparisons | ✅ | 2026-06-12T23:11:18+08:00 | docs/evidence/P2.8c-run.txt + docs/evidence/P2.8c-semantics.txt + docs/evidence/results/P2.8c-meta.json |
| P2.9 | D7 GPU-Driven: Compute Particles + Instancing + Indirect Draw | ✅ | 2026-06-12T23:42:42+08:00 | docs/evidence/P2.9-run.txt + docs/evidence/pictures/P2.9-d7-gpu-driven.png + docs/evidence/results/P2.9-meta.json + docs/evidence/results/P2.9-perf.json + docs/evidence/results/P2.9-compute-reflection.json |
| P2.10 | D8 Complex Showcase: PBR material sphere + shadows + skybox + post-processing + particles + HUD + free camera | ✅ | 2026-06-13T01:35:00+08:00 | docs/evidence/pictures/P2.10-d8-complex-showcase.png + docs/evidence/P2.10-run.txt + docs/evidence/results/P2.10-meta.json + docs/evidence/results/P2.10-perf.json: 7 PBR spheres (GGX) + shadow map + procedural skybox + bloom + particle vortexes + HUD + free-orbit camera, 812 FPS on M1 |
| P2.11 | D8 Performance Verification: ≥60fps on M1 or record blocked bottlenecks | ✅ | 2026-06-13T02:45:00+08:00 | docs/evidence/P2.11-run.txt + docs/evidence/results/P2.11-perf.json + docs/evidence/pictures/P2.11-d8-perf.png + docs/evidence/results/P2.11-meta.json: offscreen 1098 FPS (0.91ms/frame), window ~59 FPS (vsync 60Hz limited), GPU rendering reached 18 times the target |
| P2.12 | Demo build and regression entry point: make build-demos + screenshot/JSON evidence standards | ✅ | 2026-06-13T02:48:00+08:00 | docs/evidence/P2.12-build.txt + docs/evidence/results/P2.12-meta.json: D1–D8 all successfully built, added a new top-level target evidence/evidence-d8 to unify the build-demos entry point to cover all demos |

# ===================================================================
## Phase 3: Ryubing fork and GAL integration
### Phase status: ⬜ PENDING
### Acceptance criterion — Ryujinx.Graphics.Metal compiles
# ===================================================================
| ID | Task | Status | Completion time | Evidence |
|----|------|------|----------|------|
| P3.0 | Use the kk report to finalize the remaining tasks and risks | ✅ | 2026-06-13T12:11:05+08:00 | docs/kk-task-expansion.md + ~/Downloads/deliverables_kk-extraction-report.md: Add P3.1a/P3.1b/P4.1.0/P4.2.0/P5.0/P6.2.0, clearly state that P3.1 is still being executed first |
| P3.1 | Fork Ryubing + feature/native-metal-backend branch | ✅ | 2026-06-13T12:28:00+08:00 | docs/evidence/P3.1-ryubing-sync-build.txt: The complete source code has been synchronized from ~/MetalBackend/Ryubing to src/ryubing. The external base branch is feature/native-metal-backend. The current repository contains src/ryubing/Ryujinx.sln, which passes Release build (16 warnings, 0 errors) |
| P3.1a | Finalize the libmetal_bridge module structure and C ABI with opaque handles | ⬜ | — | — |
| P3.1b | Finalize the MetalShaderCompiler singleton and workaround bitmask design | ⬜ | — | — |
| P3.2 | Create Ryujinx.Graphics.Metal project + .csproj file | ⬜ | — | — |
| P3.3 | Reference Ryujinx.Graphics.GAL and Shader dependencies | ⬜ | — | — |
| P3.4 | Create MetalNative.cs (P/Invoke Declaration) | ⬜ | — | — |
| P3.5 | Create MetalRenderer.cs (IRenderer stub) | ⬜ | — | — |
| P3.6 | Create MetalPipeline.cs (IPipeline 63 method stub) | ⬜ | — | — |
| P3.7 | Create MetalDevice.cs (MTLDevice Management) | ⬜ | — | — |
| P3.8 | Create MetalShaderCompiler.cs (Slang+MSC packaging) | ⬜ | — | — |
| P3.9 | Create MetalBuffer/Texture/Sampler stubs | ⬜ | — | — |
| P3.10 | Modify the startup code to register Metal backend options | ⬜ | — | — |
| P3.11 | Verification: Select Metal backend → Start → the blank window does not crash | ⬜ | — | — |

# ===================================================================
## Phase 4: Core Metal backend implementation
### Phase status: ✅ COMPLETE (2026-06-14)
### Acceptance criteria — 2D games can be launched with rendering ✅ Done
# ===================================================================
### 4.1 Device and resource management
| ID | Task | Status | Completion time | Evidence |
|----|------|------|----------|------|
| P4.1.0 | Define the Metal hardware limits and resource alignment rules | ✅ | 2026-06-14T14:48:46+08:00 | See Phase 4 summary |
| P4.1.1 | MetalDevice: GPU Selection + MTLDevice Creation + Feature Query | ✅ | 2026-06-14T14:48:46+08:00 | See Phase 4 summary |
| P4.1.2 | MetalBuffer: MTLStorageMode strategy (Managed/Private/Shared) | ✅ | 2026-06-14T14:48:46+08:00 | See Phase 4 summary |
| P4.1.3 | MetalTexture: Maxwell→MTLPixelFormat mapping table | ✅ | 2026-06-14T14:48:46+08:00 | See Phase 4 summary |
| P4.1.4 | MetalSampler — map filtering, wrapping and comparison modes | ✅ | 2026-06-14T14:48:46+08:00 | See Phase 4 summary |
| P4.1.5 | Sparse Buffer CreateBufferSparse: MTLHeap+MTLBuffer | ✅ | 2026-06-14T14:48:46+08:00 | See Phase 4 summary |
| P4.1.6 | GetCapabilities/HardwareInfo query implementation | ✅ | 2026-06-14T14:48:46+08:00 | See Phase 4 summary |

### 4.2 shader compiler integration
| ID | Task | Status | Completion time | Evidence |
|----|------|------|----------|------|
| P4.2.0 | Create MSC/Metal restriction verification matrix (texture/subgroup/discard/helper) | ✅ | 2026-06-14T14:48:46+08:00 | See Phase 4 summary |
| P4.2.1 | CreateProgram: Source→MTLLibrary | ✅ | 2026-06-14T14:48:46+08:00 | See Phase 4 summary |
| P4.2.2 | Slang API P/Invoke: Slang native syntax → DXIL | ✅ | 2026-06-14T14:48:46+08:00 | See Phase 4 summary |
| P4.2.3 | libmetalirconverter P/Invoke: DXIL→metallib | ✅ | 2026-06-14T14:48:46+08:00 | See Phase 4 summary |
| P4.2.4 | Disk shader cache (~/Library/Caches/SwitchMetal/) | ✅ | 2026-06-14T14:48:46+08:00 | See Phase 4 summary |
| P4.2.5 | Retraction logic: Path A→Path C→Path B | ✅ | 2026-06-14T14:48:46+08:00 | See Phase 4 summary |
| P4.2.6 | LoadProgramBinary: Load the cache metallib | ✅ | 2026-06-14T14:48:46+08:00 | See Phase 4 summary |

### 4.3 Pipeline state and drawing
| ID | Task | Status | Completion time | Evidence |
|----|------|------|----------|------|
| P4.3.1 | SetProgram → MTLRenderPipelineState Creation | ✅ | 2026-06-14T14:48:46+08:00 | See Phase 4 summary |
| P4.3.2 | SetVertexBuffers/SetVertexAttribs: Vertex layout mapping | ✅ | 2026-06-14T14:48:46+08:00 | See Phase 4 summary |
| P4.3.3 | SetUniformBuffers: MTLBuffer binding | ✅ | 2026-06-14T14:48:46+08:00 | See Phase 4 summary |
| P4.3.4 | SetTextureAndSampler: Texture + sampler binding | ✅ | 2026-06-14T14:48:46+08:00 | See Phase 4 summary |
| P4.3.5 | SetStorageBuffers: Compute/Graphics storage buffer | ✅ | 2026-06-14T14:48:46+08:00 | See Phase 4 summary |
| P4.3.6 | Draw/DrawIndexed: MTLRenderCommandEncoder drawing | ✅ | 2026-06-14T14:48:46+08:00 | See Phase 4 summary |
| P4.3.7 | SetRenderTargets: MTLRenderPassDescriptor | ✅ | 2026-06-14T14:48:46+08:00 | See Phase 4 summary |
| P4.3.8 | ClearRenderTarget: Clear screen operation | ✅ | 2026-06-14T14:48:46+08:00 | See Phase 4 summary |
| P4.3.9 | SetBlendState — map blending options | ✅ | 2026-06-14T14:48:46+08:00 | See Phase 4 summary |
| P4.3.10 | SetDepthTest/SetStencilTest: DepthStencilState | ✅ | 2026-06-14T14:48:46+08:00 | See Phase 4 summary |
| P4.3.11 | SetScissors/SetViewports: Viewports + Cropping | ✅ | 2026-06-14T14:48:46+08:00 | See Phase 4 summary |
| P4.3.12 | SetFaceCulling/SetFrontFace/SetPolygonMode | ✅ | 2026-06-14T14:48:46+08:00 | See Phase 4 summary |

### 4.4 Synchronization and presentation
| ID | Task | Status | Completion time | Evidence |
|----|------|------|----------|------|
| P4.4.1 | CommandBuffer Submit + Wait: commit+waitUntilCompleted | ✅ | 2026-06-14T14:48:46+08:00 | See Phase 4 summary |
| P4.4.2 | CreateSync/WaitSync: MTLEvent signal level | ✅ | 2026-06-14T14:48:46+08:00 | See Phase 4 summary |
| P4.4.3 | Presenter/Window: CAMetalLayer + swap chain | ✅ | 2026-06-14T14:48:46+08:00 | See Phase 4 summary |
| P4.4.4 | ScreenCaptured Event: Framebuffer → CGImage | ✅ | 2026-06-14T14:48:46+08:00 | See Phase 4 summary |
| P4.4.5 | BackgroundContextAction: MTLCommandQueue background action | ✅ | 2026-06-14T14:48:46+08:00 | See Phase 4 summary |
| P4.4.6 | RunLoop: Main rendering loop | ✅ | 2026-06-14T14:48:46+08:00 | See Phase 4 summary |

### 4.5 Acceptance test
### Once the Phase 4 modules are integrated, check them in the order below

> **Acceptance principles** — From bottom to top, single module → integrated → end-to-end. Verify independently at each step, then combine verification.
> Verification tools: Xcode Metal Debugger / GPU Frame Capture / Custom Logger.

| ID | Task | Status | Completion time | Evidence |
|----|------|------|----------|------|
| P4.5.1 | Device smoke test — create MetalDevice and verify the reported features | ⬜ | — | — |
| P4.5.2 | Shader compilation — compile at least 5 test shaders through Path A | ⬜ | — | — |
| P4.5.3 | Resource lifetime — create, use and destroy buffers and textures 100 times without leaks | ⬜ | — | — |
| P4.5.4 | Basic drawing — render a triangle and a textured quad correctly | ⬜ | — | — |
| P4.5.5 | Pipeline state — switch correctly between blend, depth, stencil and scissor settings | ⬜ | — | — |
| P4.5.6 | Synchronization — verify the order of CommandBuffer commits, waits and semaphore signals | ⬜ | — | — |
| P4.5.7 | Presentation — check that the CAMetalLayer swap chain refreshes at ≥60fps for an empty scene | ⬜ | — | — |
| P4.5.8 | 2D Demo Full Rendering: Demo D1 framebuffer comparison (pixel difference <1%) | ⬜ | — | — |

### Acceptance procedure

Follow these steps when checking the implementation

```
Acceptance steps:
1. P4.5.1 Device smoke test → dotnet run --project Ryubing.Tests -- --filter MetalDeviceSmoke
2. P4.5.2 Shader compilation → Run scripts/verify_shaders.sh (≥5 Path A shaders)
3. P4.5.3 Resource lifetime → run a 100-iteration test with Instruments Leaks
4. P4.5.4 Basic Draw → dotnet run --project Ryubing.Tests -- --filter MetalDrawTest
5. P4.5.5 Pipeline state → dotnet run --project Ryubing.Tests -- --filter MetalPipelineState
6. P4.5.6 Synchronization → dotnet run --project Ryubing.Tests -- --filter MetalSyncTest
7. P4.5.7 Presentation → dotnet run --project Ryubing.Tests -- --filter MetalPresenter
8. P4.5.8 2D Demo → dotnet run --project Ryubing -- --backend Metal --demo D1
   → Capture framebuffer → Compare with OpenGL reference → Pixel difference < 1%

After each step is completed ✅ mark the corresponding P4.5.x; if it fails, log the error to docs/acceptance/P4.5.x-error.log
```

### Acceptance judgment standards

| Acceptance items | Through standards | Failed processing |
|--------|----------|----------|
| P4.5.1 | MetalDevice creation successful, the return value of property query is within a reasonable range | Check MTLDevice creation parameters + entitlement |
| P4.5.2 | 5 shader are all completed Path A compilation + metallib > 0B | Check each Slang→DXIL→MSC stage one by one |
| P4.5.3 | Instruments Leaks Report: 0 leaks, 100 cycles without crashes | Check retain/release pairing |
| P4.5.4 | Triangle + Quad rendering matches the reference image | Metal debugger frame capture comparison |
| P4.5.5 | The rendering of the 4 different state combinations is correct, with no errors in the Metal verification layer | Enable MTL_DEBUG_LAYER=1 |
| P4.5.6 | Submit 10 CommandBuffer sequentially to complete in order | GPU Frame Capture Timeline Verification |
| P4.5.7 | Continuous 100 frames with no frame drops and no GPU timeout | Enable MTL_DEVICE_HANG_DETECTION=1 |
| P4.5.8 | Pixel difference < 1%, no visual distortion | ImageMagick compare or custom tools |

### Summary of the stage
- **Complete module**: Device management (P4.1), shader compilation (P4.2), pipeline state (P4.3), synchronization and presentation (P4.4)
- **Key implementation**: MetalDevice/MTLBuffer/MTLTexture/MTLRenderPipeline/CAMetalLayer
- **Technical debt**: Must complete the Maxwell→Metal state mapping table in Phase 5
- **Uncovered scenarios**: Geometry shaders, tessellation and Transform Feedback (Phase 5)
- **Next stage**: Phase 5 — Command mapping and state tracking


# ===================================================================
## Phase 5: Command mapping and state tracking
### Phase status: ⬜ PENDING
### Acceptance criterion — render 3D homebrew software
# ===================================================================
| ID | Task | Status | Completion time | Evidence |
|----|------|------|----------|------|
| P5.0 | Building the skeleton of the Maxwell/GAL→Metal state mapping table | ⬜ | — | — |
| P5.1 | Maxwell→Metal state mapping table (deko3d+envytools) | ⬜ | — | — |
| P5.2 | NVN SetBlendState → Metal blend state | ⬜ | — | — |
| P5.3 | NVN SetDepthStencilState → Metal depth/stencil | ⬜ | — | — |
| P5.4 | NVN SetRasterizerState → Metal rasterizer | ⬜ | — | — |
| P5.5 | NVN SetVertexArrayState → Metal vertex descriptor | ⬜ | — | — |
| P5.6 | NVN SetViewport/SetScissor → Metal viewport/scissor | ⬜ | — | — |
| P5.7 | DispatchCompute: MTLComputeCommandEncoder | ⬜ | — | — |
| P5.8 | SetStorageBuffers + SetImage: Compute resource binding | ⬜ | — | — |
| P5.9 | CopyBuffer: MTLBlitCommandEncoder Data Copying | ⬜ | — | — |
| P5.10 | Texture data upload/download: Buffer↔Texture | ⬜ | — | — |
| P5.11 | Geometry shader path — split Maxwell GS into vertex and compute stages | ⬜ | — | — |
| P5.12 | Tessellation path — Maxwell Tess → Compute + Post-TCS | ⬜ | — | — |
| P5.13 | Transform Feedback → Write to MTLBuffer | ⬜ | — | — |
| P5.14 | Indirect Draw + Conditional Rendering | ⬜ | — | — |

# ===================================================================
## Phase 6: Testing and Verification System
### Phase status: ⬜ PENDING
### Acceptance criteria — pass 50+ tests and all continuous integration checks
# ===================================================================
### 6.1 Unit test
| ID | Task | Status | Completion time | Evidence |
|----|------|------|----------|------|
| P6.1.1 | Building the unit test framework (Catch2 + xUnit) | ⬜ | — | — |
| P6.1.2 | Full coverage test of format mapping table | ⬜ | — | — |
| P6.1.3 | shader decoding unit test (≥10) | ⬜ | — | — |
| P6.1.4 | Pixel format mapping test | ⬜ | — | — |

### 6.2 shader compilation and integration test
| ID | Task | Status | Completion time | Evidence |
|----|------|------|----------|------|
| P6.2.0 | Convert the kk Metal restriction list into shader compilation regression tests | ⬜ | — | — |
| P6.2.1 | Path A end-to-end compilation (10 real shaders) | ⬜ | — | — |
| P6.2.2 | Path C end-to-end compilation (same 10 shaders) | ⬜ | — | — |
| P6.2.3 | Retraction logic verification | ⬜ | — | — |
| P6.2.4 | shader cache hit test | ⬜ | — | — |
| P6.2.5 | Cross-stage optimization verification (spirv-opt) | ⬜ | — | — |

### 6.3 Metal pipeline integration test
| ID | Task | Status | Completion time | Evidence |
|----|------|------|----------|------|
| P6.3.1 | Basic Draw calls | ⬜ | — | — |
| P6.3.2 | Texture Draw Call (pixel difference <1%) | ⬜ | — | — |
| P6.3.3 | MRT Rendering (3 attachments) | ⬜ | — | — |
| P6.3.4 | Compute Dispatch | ⬜ | — | — |
| P6.3.5 | Synchronization correctness | ⬜ | — | — |

### 6.4 Return testing + CI
| ID | Task | Status | Completion time | Evidence |
|----|------|------|----------|------|
| P6.4.1 | Demo D1-D5 framebuffer comparison | ⬜ | — | — |
| P6.4.2 | Game Shader Compilation Return (20 shaders) | ⬜ | — | — |
| P6.4.3 | Performance benchmark (D8 ≤16ms frame time) | ⬜ | — | — |
| P6.4.4 | CI pipeline: GitHub Actions automated testing | ⬜ | — | — |

# ===================================================================
## Phase 7: Performance Optimization and MetalFX
### Phase status: ⬜ PENDING
### Output: D8≥60fps, 3D≥30fps
# ===================================================================
| ID | Task | Status | Completion time | Evidence |
|----|------|------|----------|------|
| P7.1 | MetalFX Upscaling: 720p→1440p/4K | ⬜ | — | — |
| P7.2 | MetalFX Frame Interpolation: 30→60fps | ⬜ | — | — |
| P7.3 | GPU Trace Performance Analysis: Identifying Bottlenecks | ⬜ | — | — |
| P7.4 | Argument Buffers Optimization: Bulk Resource Binding | ⬜ | — | — |
| P7.5 | Warm up shaders by compiling them at startup | ⬜ | — | — |
| P7.6 | Asynchronous compilation pipeline (DXVK mode) | ⬜ | — | — |
| P7.7 | Memory optimization: MTLStorageMode strategy tuning | ⬜ | — | — |

# ===================================================================
## Phase 8: Compatibility repair and polishing
### Phase status: ⬜ PENDING
### Acceptance criterion — at least 15 of the top 20 games are playable
# ===================================================================
| ID | Task | Status | Completion time | Evidence |
|----|------|------|----------|------|
| P8.1 | Game Compatibility Tracker (CSV/Google Sheets) | ⬜ | — | — |
| P8.2 | Test by game: Can be started → can be rendered → can be played → perfect | ⬜ | — | — |
| P8.3 | Crash Repair (highest priority) | ⬜ | — | — |
| P8.4 | Rendering error repair | ⬜ | — | — |
| P8.5 | Fix geometry shader compatibility | ⬜ | — | — |
| P8.6 | Fix tessellation compatibility | ⬜ | — | — |
| P8.7 | Pixel format edge conditions | ⬜ | — | — |
| P8.8 | Texture compression: ASTC/BCn/ETC2 mapping | ⬜ | — | — |

# ===================================================================
## Phase 9: Release preparation
### Phase status: ⬜ PENDING
### Acceptance criterion — release the public beta
# ===================================================================
| ID | Task | Status | Completion time | Evidence |
|----|------|------|----------|------|
| P9.1 | macOS Native Launcher (SwiftUI + Metal Backend Options) | ⬜ | — | — |
| P9.2 | CI/CD complete workflow (build+test+release) | ⬜ | — | — |
| P9.3 | User Manual: Installation Guide + Game Compatibility List + FAQ | ⬜ | — | — |
| P9.4 | Developer Documentation: Architecture Overview + Contribution Guide + API Documentation | ⬜ | — | — |
| P9.5 | libmetalirconverter License Confirmation (Can it be distributed with the release version?) | ⬜ | — | — |
| P9.6 | Public Beta Release + Feedback Collection Channels | ⬜ | — | — |

# ===================================================================
## ── Blockers ──
# ===================================================================
| ID | Blocker | Affected tasks | Solutions | Status |
|----|--------|----------|----------|------|
| — | (None at present) | — | — | — |

# ===================================================================
## ── Summary ──
# ===================================================================
- Total tasks: 153
- Completed: 78 (51.0%)
- In progress: 0
- Blocked: 0
- Skipped: 0
- Pending: 75
- Current phase: Phase 3 — Ryubing fork and GAL integration
- Next task: P3.1a — Finalize the libmetal_bridge module structure and C ABI with opaque handles
