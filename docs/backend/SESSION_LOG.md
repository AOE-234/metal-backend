# Session log index

These entries record Metal backend work as understood at the time. See the [backend task queue](NEXT_TASK.md) or [Smash Couch preview results](../../smash-couch/STATUS.md).

## Where to look

- Browse the history by phase in `docs/session-logs/phase-*.md`.
- For technical findings, start with `docs/toolchain.md`, `docs/shader-debug.md`, `docs/metal-api.md` and `docs/gal-mapping.md`.
- Append a short entry after each session. Move older entries to the relevant phase archive in `docs/session-logs/` once the log exceeds five entries.

## Phase archives

| Phase | File | Coverage |
|---|---|---|
| Phase 0 | `docs/session-logs/phase-0.md` | Environment, tools and repository template |
| Phase 1 | `docs/session-logs/phase-1.md` | Shader pipeline proof of concept and improvements to task tracking |

## Historical snapshot from Phase 2

At this point, 42/138 tasks were complete. P2.11 was next. The D8 test targeted ≥60fps on M1 and required a bottleneck report if it missed that target. The updated `gen_next_task.py` refreshed the summary in `PROGRESS.md` and generated `NEXT_TASK.md`. The companion `verify_progress.py` checked that the two agreed.

## Session entries

### 2026-06-12 | P2.9 D7 GPU-Driven Particle and Indirect Drawing Linkages | ✅ Completed

- **Agent**: Codex
- **Result**: ✅ Delivered `Path A compute particle update + GPU write indirect parameters + instanced quad rendering` D7 offscreen Demo
- **Change**:
  - Add `src/demos/d7/shaders/particle_update.slang`, use Path A compute to update the particle and indirect draw parameters
  - Add `src/demos/d7/src/main.cpp`, realize `compute dispatch -> indirect instanced render -> performance statistics -> PPM/JSON export`
  - Add `src/demos/d7/Makefile` and `src/demos/d7/README.md`
  - Update `src/demos/Makefile` and `src/demos/README.md`, connect D7 `build-demos` and `run-d7`
- **Verification**:
  - `make -C src/demos/d7 evidence`
  - `make -C src/demos build-demos`
  - `python3 tools/verify_progress.py` → `41/138` Task completed
- **Key results**:
  - The running log confirms that the CPU only submits per frame `1 compute dispatch + 1 indirect draw`
  - `docs/evidence/results/P2.9-perf.json` Average record `2968.0604 fps`, average `0.3369 ms`
  - indirect `instanceCount` ranged from `[3112, 4095]`, proving that the draw parameters are dynamically driven by the GPU side buffer
  - The compute reflection file shows the top-level parameter buffer layout as follows `UAV + UAV + CBV`
- **Evidence**:
  - `docs/evidence/P2.9-run.txt`
  - `docs/evidence/pictures/P2.9-d7-gpu-driven.png`
  - `docs/evidence/results/P2.9-perf.json`
  - `docs/evidence/results/P2.9-compute-reflection.json`
  - `docs/evidence/results/P2.9-meta.json`

### 2026-06-12 | P2.8a/P2.8b/P2.8c D6 Path A bridging, two-path contrast and semantic regression | ✅ Completed

- **Agent**: Codex
- **Result**: ✅ D6 has been `shadow + HDR scene` Main scene pass cut to `Slang -> DXIL -> MSC -> metallib`, and supplement the evidence from two-path control and high-risk semantic regression
- **Change**:
  - Add `src/demos/d6/shaders/advanced_lighting.slang`, put `shadowVertex / sceneVertex / sceneFragment` Cut to Path A
  - Update `src/demos/d6/src/main.cpp`, add Path A/legacy dual mode, MSC top-level parameter buffer binding, D6 key configuration log
  - Update `src/demos/d6/Makefile`, add new `evidence-compare` and `evidence-semantics`
  - Update `src/demos/d6/README.md` and `src/demos/README.md`, supplement the mixed path with D6 and the evidence entry
- **Verification**:
  - `make -C src/demos/d6 evidence`
  - `make -C src/demos/d6 evidence-compare`
  - `make -C src/demos/d6 evidence-semantics`
  - `python3 tools/verify_progress.py` → `40/138` Task completed
- **Key results**:
  - `P2.8b` Only two-path control is available `10 / 589824` Unequal pixels,`RMSE = 0.035754`
  - `P2.8c` All five high-risk checks were passed: `uniform/matrix CBV`, `depth compare + sampler`, `HDR attachment`, `shadow compare`, `path parity`
- **Evidence**:
  - `docs/evidence/results/P2.8a-meta.json`
  - `docs/evidence/P2.8b-compare.txt`
  - `docs/evidence/pictures/P2.8b-d6-diff-heatmap.png`
  - `docs/evidence/P2.8c-semantics.txt`
  - `docs/evidence/results/P2.8c-meta.json`

### 2026-06-12 | P2.8 D6 Advanced lighting and post-processing link | ✅ Completed

- **Agent**: Codex
- **Result**: ✅ Delivered `Shadow Map + HDR + Tone Mapping + Bloom` D6 offscreen Demo
- **Change**:
  - Add `src/demos/d6/src/main.cpp`, realize `shadow depth -> HDR scene -> bright extract + blur -> composite` Four-segment rendering pipeline
  - Add `src/demos/d6/Makefile` and `src/demos/d6/README.md`
  - Update `src/demos/Makefile`, connect D6 `build-demos`, `d6` and `run-d6`
  - Update `src/demos/README.md`, supplement the delivery diameter in P2.8
- **Key points for implementation**:
  - The scene includes the ground, multiple projection cubes, and one bright glowing cube
  - Shadow pass outputs a 1024x1024 depth texture, HDR pass is in `RGBA16Float` The above completed light and shadow sampling
  - Bloom uses a horizontal blur and a vertical blur after high-contrast extraction, and then combines it with a tone map with the HDR main image
  - When writing framebuffer data, the up-and-down rotation correction is added to prevent evidence reversal outside the screen
- **Verification**:
  - `make -C src/demos/d6 evidence`
  - `make -C src/demos build-demos`
  - The execution log confirms that all four pass segments were executed, and the evidence verification result is as follows `Highlight pixels 14907`
- **Evidence**:
  - `docs/evidence/P2.8-run.txt`
  - `docs/evidence/pictures/P2.8-d6-advanced-lighting.png`
  - `docs/evidence/results/P2.8-meta.json`

### 2026-06-12 | P2.7 D5 Advanced Sticker Collection | ✅ Completed

- **Agent**: Codex
- **Result**: ✅ Delivered `Normal map + Skybox/Cubemap + 4x MSAA` The D5 first edition
- **Change**:
  - Add `src/demos/d5/Makefile` and `src/demos/d5/src/main.cpp`
  - Add `src/demos/d5/README.md`, clearly focus on the high-quality sticker collection for this stage
  - Update `src/demos/Makefile`, access `d5` Building and running entry point
  - Update `src/demos/README.md`, put `P2.7` The delivered items are clearly defined as normal maps, Skybox/Cubemap, and MSAA
- **Key points for implementation**:
  - The perspective is of an inclined plane with a tangent plane and the normal plane applied as a texture
  - The background is a procedural cubemap skybox
  - The preview fragment is mixed with environment reflections, proving that cubemap read links can be used in the material stage
  - Color attachment enabled `4x MSAA`, finally resolve to single-sample texture export
- **Verification**:
  - `make -C src/demos/d5 evidence`
  - Diary confirmation `MSAA is enabled: sampleCount=4`
  - Already exported `docs/evidence/pictures/P2.7-d5-advanced-texturing.png`
- **Explanation**:
  - `RTT` Do not force yourself to join in the first version of this task to avoid turning it into two sets of semi-finished products
  - If the subsequent `D6` HDR/Bloom needs a post-processing pipeline, and introducing RTT would make it more natural

### 2026-06-12 | P2.6b D4 Real-time rotating window version | ✅ Completed

- **Agent**: Codex
- **Result**: ✅ For `D4` Add an automatic rotating window version that can be watched in real time, to fill the experience gap of "It's 3D, but it doesn't look like a 3D demo"
- **Change**:
  - Add `src/demos/d4/src/scene_common.hpp`, share cube data, matrix calculations and handwritten MSL between the unified offscreen version and window version
  - Add `src/demos/d4/src/window_main.mm`, realize `NSWindow + CAMetalLayer` Real-time rendering loop
  - Update `src/demos/d4/Makefile`, increase `build-window` / `run-window` / `evidence-window`
  - Update `src/demos/Makefile` and `src/demos/d4/README.md`, expose new windows of entry and evidence documents
- **Verification**:
  - `make -C src/demos/d4 evidence`
  - `make -C src/demos/d4 evidence-window`
  - Window log confirmation `Present has been called: 178 frames`, average `57.6298 fps`
- **Evidence**:
  - `docs/evidence/P2.6b-window.txt`
  - `docs/evidence/pictures/P2.6b-d4-rotating-window.png`
  - `docs/evidence/results/P2.6b-meta.json`
- **Explanation**:
  - The window version still renders as a single sample, so the jagged edges become more noticeable when rotating
  - Anti-aliasing remains part of the MSAA work in `P2.7 / D5`.

### 2026-06-12 | P2.6a Lightweight preview window | ✅ Completed

- **Agent**: Codex
- **Result**: ✅ For `D1-D4` Add a local visual preview window, while preserving the existing offscreen evidence chain
- **Change**:
  - Add `src/demos/preview/`, realize based on `NSWindow + CAMetalLayer` Four-square previewer
  - Update `src/demos/Makefile`, increase `preview` / `preview-evidence` / `run-preview` Entry point
  - Add `docs/evidence/P2.6a-window.txt`, `P2.6a-preview-grid.ppm/png`, `P2.6a-meta.json`
  - The preview combines the offscreen `PPM` images from `D1-D4` into one local window and a single exported image.
- **Verification**:
  - `make -C src/demos/preview evidence`
  - Diary confirmation `Present has been called: 106 frames`
  - The combination diagram has been generated: `docs/evidence/pictures/P2.6a-preview-grid.png`
- **Explanation**:
  - The previewer is deliberately kept lightweight to serve for eye-level observation and debugging during the P2 stage
  - This implementation does not replace the complete Presenter / swap chain path of P4

### 2026-06-12 | P2 stage supplementary lightweight window preview task planning | ✅ Completed

- **Agent**: Codex
- **Result**: ✅ Has put `P2.6a` Officially joining Phase 2 planning as a local experience enhancement task beyond the offscreen evidence chain
- **Change**:
  - Update `PROGRESS.md`, add new `P2.6a Demo Preview Window: NSWindow + CAMetalLayer, local visual preview D1-D4, retain offscreen evidence chain`
  - Update `src/demos/README.md`, clearly define P2 from `P2.6a` Starting with the dual-track "offscreen evidence + Local window preview"
  - Update `docs/p2-demo-evidence.md`, supplementary screenshot windows / start log and other evidence channels
  - Refresh `NEXT_TASK.md`, the next task switches to `P2.6a`
- **Motivation**:
  - The existing P2 Demo mainly relies on offscreen PPM/PNG evidence, which is suitable for regression validation, but the visual experience is weak
  - Light window preview can improve the debugging and demonstration experience without introducing the full Presenter/swap chain complexity of P4 in advance

### 2026-06-12 | P2.6 D4 Reimplementation (handwritten MSL) + End cleanup | ✅ Completed

- **Agent**: Reasonix
- **Result**: ✅ D4 has correctly implemented and solidified the evidence
- **Implement changes**:
  - Handwritten MSL embedded in main.cpp (alternative to Slang→DXIL→MSC), avoiding DXIL mul restrictions
  - Uniform Buffer (96 bytes, includes MVP + light + camera)
  - 3D transformation: matrix multiplication of model×view×proj
  - Deep Testing: Depth32Float + CompareLess + WriteEnabled
  - Backside removal: CullModeBack + WindingCounterClockwise
  - 3D Cube: 36 vertices, position/normal are separately bound
  - Phong lighting: ambient + diffuse + specular
- **End cleanup**:
  - Delete `shaders/lighting.slang`(Old version dead code)
  - Delete the old version of MSC Reflection JSON
  - Rewrite README.md to reflect the actual implementation
  - Access `src/demos/Makefile` Common build command
- **Evidence**: `docs/evidence/P2.6-run.txt` + P2.6-d4-basic-lighting.png + P2.6-meta.json
- **Verification**: `make build-demos` All passed (D1-D4),`verify_progress.py` ✅ 32/132


- **Agent**: Reasonix (Code Review Agent)
- **Result**: 🔴 **This commit did not meet D4 task requirements, has been reverted to PROGRESS.md status and false evidence has been corrected**
- **Review comparison (task requirements: uniform buffer + 3D transformation + depth testing + Phong lighting)**:
  - ✅ Phong formula: Completed (but the light source/camera position is hard-coded in the shader and not passed in via a uniform buffer)
  - ❌ Uniform Buffer: Completely missing (no cbuffer declaration, no creation/binding on the C++ side)
  - ❌ 3D matrix transformation (MVP): Completely missing (the vertex shader is pure pass-through, rendering a 2D flat quad instead of a 3D cube)
  - ❌ Deep test: Completely missing (no depth texture/no MTLDepthStencilState/no depth attachment)
  - ❌ Back face removal: Completely missing (setCullMode not called)
- **Serious problem**:
  1. PROGRESS.md task description was silently modified (removed uniform buffer / 3D transformation / deep test)
  2. meta.json false statement (claiming to have a uniform buffer + deep testing + 3D cube)
  3. The code is almost a complete copy of D3, with only modifications to the shader path and the Phong formula
- **Process**:
  - PROGRESS.md has restored the original task description, P2.6 is marked with ⬜
  - meta.json has been corrected to be a realistic description
  - The D4 code is retained as the starting point for subsequent implementation (the Phong formula section can be reused)
- **Experience and lessons**:
  - DXIL cable limit (`mul` Matrix multiplication is not usable) It should not be a reason to skip core requirements → Should revert to Path C (SPIRV→MSL) or handwritten MSL
  - The evidence documents must be verified before being marked as completed

### 2026-06-12 | P2.5 D3 Multi-Texture and multi-sampler status | ✅ Completed

- **Agent**: Codex
- **Result**: ✅ D3 has rendered the double-texture mixed result through Path A and has solidified the PNG, run log and reflection files
- **Change**:
  - Add `src/demos/d3/shaders/multi_texture.slang`, achieve the flat sampling of the main texture and the mixing of overlaid textures
  - Add `src/demos/d3/src/main.cpp`, create mipmapped main textures, overlay textures, and `repeat + linear + mipLinear` / `clamp + nearest + notMipmapped` Two sets of samplers
  - Add `src/demos/d3/Makefile`supports building, running, evidence export and MSC reflection file deployment
  - Update `src/demos/d3/README.md`, `src/demos/README.md`, `src/demos/Makefile`, integrate D3 into Phase 2 unified entry point
  - Add `docs/evidence/P2.5-d3-multi-texture.ppm`
  - Add `docs/evidence/pictures/P2.5-d3-multi-texture.png`
  - Add `docs/evidence/P2.5-run.txt`
  - Add `docs/evidence/results/P2.5-meta.json`
  - Add `docs/evidence/results/P2.5-vertex-reflection.json`
  - Add `docs/evidence/results/P2.5-fragment-reflection.json`
- **Verification**:
  - `make -C src/demos/d3 evidence`
  - `make -C src/demos build-demos`
  - Manual review `docs/evidence/pictures/P2.5-d3-multi-texture.png`The main texture is laid flat, and the mixed effect of overlapping in the center can be seen
- **Key discoveries**:
  - The MSC top-level parameter buffer layout for D3 is "all SRV, then all Sampler", which cannot follow the crossover intuition of D2
  - `docs/evidence/results/P2.5-fragment-reflection.json` of `TopLevelArgumentBuffer` The order is the direct basis for repairing the problem with the black picture

### 2026-06-12 | P2.4 D2 Runtime verification and MSC parameter binding repair | ✅ Completed

- **Agent**: Codex
- **Result**: ✅ D2 has generated PNG screenshots and real running logs that can be manually viewed, with the quad texture visible
- **Change**:
  - Update `src/demos/d2/src/main.cpp` — Follow `metal_irconverter_runtime` to create the top-level argument buffer as required by the runtime to fix the blank output from the MSC fragment shader
  - Update `src/demos/d2/Makefile` — Export MSC reflection JSON during the build,`make evidence` Hardened running logs, PNG, PPM and reflection files
  - Update `src/demos/d2/README.md` — Supplement the current parameter buffering binding method and evidence product description used by D2
  - Add `docs/evidence/P2.4-d2-textured-quad.ppm`
  - Add `docs/evidence/pictures/P2.4-d2-textured-quad.png`
  - Add `docs/evidence/P2.4-run.txt`
  - Add `docs/evidence/results/P2.4-meta.json`
  - Add `docs/evidence/results/P2.4-vertex-reflection.json`
  - Add `docs/evidence/results/P2.4-fragment-reflection.json`
- **Verification**:
  - `make -C src/demos/d2 evidence`
  - Manual review `docs/evidence/pictures/P2.4-d2-textured-quad.png`, the quad texture is normally visible
  - Check `docs/evidence/results/P2.4-fragment-reflection.json`, confirm `struct.top_level_global_ab` To be actively bound
- **Key discoveries**:
  - `metal-shaderconverter` Generated fragments `metallib` Not direct consumption `setFragmentTexture(0)`, but instead requires that the texture and sampler description are passed in through top-level parameter buffers
  - The root cause of the first time D2 outputting a blank PNG is that the MSC resource binding agreement was not met, rather than an abnormal screenshot or PPM conversion logic error

### 2026-06-12 | P2.3 D2 Textured Quad Access Path A and Texture Sampling | ✅ Completed

- **Agent**: Codex
- **Result**: ✅ `D2` Passed through `Slang → DXIL → MSC → metallib` Rendering offscreen texture quad
- **Change**:
  - Add `src/demos/d2/shaders/quad.slang` — Vertex and fragment entry points, covering quad vertex and texture sampling
  - Add `src/demos/d2/src/main.cpp` — from `metallib` Loading shaders, creating test textures and offscreen rendering to `textured_quad.ppm`
  - Add `src/demos/d2/Makefile` — Build DXIL, metallib and executable files
  - Update `src/demos/d2/README.md` — Record the build, execution and output of D2
  - Update `src/demos/Makefile` — Added a common entry point `d2` and `run-d2`, `build-demos` Construct D1 and D2 at the same time
  - Add `docs/evidence/P2.3-build.txt` As evidence for building and running Path A
- **Verification**:
  - `make -C src/demos d2`
  - `make -C src/demos run-d2`
  - `file src/demos/d2/build/quad_vertex.metallib src/demos/d2/build/quad_fragment.metallib`
  - `file src/demos/d2/out/textured_quad.ppm`
  - `make build-demos`
- **Explanation**:
  - Current `slangc` will still affect `fragmentMain` Output a line `stage 'pixel' was specified more than once` Warning, but does not block DXIL from generating with metallib; P2.4 will further determine whether further warnings need to be suppressed by combining it with actual image output

### 2026-06-12 | P2.2 D1 Run Verification and PNG Evidence Products | ✅ Completed

- **Agent**: Codex
- **Result**: ✅ D1 has completed the PNG evidence and running instructions that are readable to the human eye
- **Change**:
  - Update `src/demos/d1/Makefile` — Add new `evidence` Goal, automatically generated `PPM`, `PNG`, running instructions and JSON metadata
  - Update `src/demos/d1/README.md` — Supplement `make -C src/demos/d1 evidence` Usage
  - Add `docs/evidence/P2.2-d1-triangle.ppm`
  - Add `docs/evidence/pictures/P2.2-d1-triangle.png`
  - Add `docs/evidence/P2.2-run.txt`
  - Add `docs/evidence/results/P2.2-meta.json`
- **Verification**:
  - `make -C src/demos/d1 evidence`
  - `file docs/evidence/P2.2-d1-triangle.ppm docs/evidence/pictures/P2.2-d1-triangle.png`
  - `wc -c docs/evidence/P2.2-d1-triangle.ppm docs/evidence/pictures/P2.2-d1-triangle.png`
  - Manual review `docs/evidence/pictures/P2.2-d1-triangle.png`, the image displays a normal colored triangle
- **Explanation**:
  - Currently, it is still displaying an offscreen rendering verification; the window suggests that it should be handled in the subsequent Demo or as a separate clip

### 2026-06-12 | P2.1 D1 Hello Triangle offscreen rendering implementation | ✅ Completed

- **Agent**: Codex
- **Result**: ✅ `D1` Implemented and can render colored triangles in full screen on Apple M1
- **Change**:
  - Add `src/demos/d1/src/main.cpp` — use `metal-cpp`, handwritten MSL,`RenderPipelineState` and `drawPrimitives` Render to an offscreen texture
  - Add `src/demos/d1/Makefile` — Support `build` / `run`, default from `~/GraphicsExperiments/third_party/metal-cpp` Read `metal-cpp`
  - Update `src/demos/d1/README.md` — Explain the offscreen products, build steps and `METAL_CPP_DIR` Coverage method
  - Update `src/demos/Makefile`: `build-demos` and `d1` / `run-d1` Unified access to D1
  - Add `docs/evidence/P2.1-build.txt` As evidence for construction and operation
- **Verification**:
  - `make -C src/demos d1`
  - `make -C src/demos run-d1`
  - `file src/demos/d1/out/triangle.ppm`
  - `wc -c src/demos/d1/out/triangle.ppm`

### 2026-06-12 | P2.7a D5 Presents enhanced evidence with MSAA comparison | ✅ Completed

- **Agent**: Codex
- **Result**: ✅ Move D5 from "Features are enabled" to the "Screen talks" demo version
- **Change**:
  - Rewrite `src/demos/d5/src/main.cpp`Upgrade the single-plane scene to "dual-panel comparison + continuous skybox Cubemap + 1x/4x MSAA magnification and contrast"
  - Update `src/demos/d5/Makefile`, add new `P2.7a` Evidence path, double PPM checksum and PNG export
  - Update `src/demos/d5/README.md` and `src/demos/README.md`, supplement the demonstration goals and evidence explanations in P2.7a
- **Key points for implementation**:
  - Disable the line disturbance on the left panel, and enable the strong line sticker on the right panel to ensure that you can directly compare within the same lens
  - Programmed cubemap is no longer just a pure color surface, but a continuous sky, horizon, distant landscape contours and sunlight highlights
  - The MSAA comparison image has been enlarged in the shaded area `1x vs 4x` Display evidence side by side to avoid the overall image differences being not intuitive enough
- **Verification**:
  - `make -C src/demos/d5 evidence`
  - Diary confirmation `Difference pixels = 1381`, and generate `P2.7a-d5-showcase.png` and `P2.7a-d5-msaa-compare.png`
- **Evidence**:
  - `docs/evidence/P2.7a-run.txt`
  - `docs/evidence/pictures/P2.7a-d5-showcase.png`
  - `docs/evidence/pictures/P2.7a-d5-msaa-compare.png`
  - `docs/evidence/results/P2.7a-meta.json`
- **Explanation**:
  - Currently, D1 uses offscreen rendering output `triangle.ppm`First verify the minimum Metal wiring; P2.2 then supplement the official running evidence and framebuffer description

### 2026-06-12 | P2.0 Finalize demo specifications, build commands and evidence formats | ✅ Completed

- **Agent**: Codex
- **Result**: ✅ P2.0 completed, Phase 2 enters the executable state before Phase 2 enters D1 implementation
- **Change**:
  - Repair the top layer `Makefile`, make `make help`, `make build-demos`, `make clean` Pointing to the current `src/` Directory structure
  - Rewrite `src/demos/Makefile`, provide `build-demos`, `d1`, `run-d1` Wait for a stable naming entry
  - Add `docs/p2-demo-evidence.md`, unify the build logs, running evidence, and performance JSON specifications for D1-D8
  - Update `README.md` and `src/demos/README.md`Synchronize the directory structure, P2 evidence standards, and current stage constraints
  - Add `docs/evidence/P2.0-build-entry.txt` As a way to build entry verification evidence
- **Verification**:
  - `make help`
  - `make build-demos`
  - `make -C src/demos d1`
  - `python3 tools/verify_progress.py`
- **Explanation**:
  - `P2.0` Only require that the entry path and evidence path are stable, and do not require that D1 is actually compiled through; the actual construction and execution of D1 comes from `P2.1`, `P2.2` Start

### 2026-06-12 | P2 task breakdown and demo acceptance criteria | ✅ Completed

- **Agent**: Codex
- **Result**: ✅ Expand P2 from 6 coarse tasks into a D1-D8 progressive verification chain
- **Change**:
  - Update `PROGRESS.md` — P2 Increase `P2.0` To `P2.12`covers D1-D8 construction, execution, evidence and D8 performance verification
  - Update `src/demos/README.md` — Supplement D1-D8 roadmap, task mapping, evidence requirements and constraints
  - Generate again `NEXT_TASK.md` — The next task switches to `P2.0`
  - Mark the Phase 1 stage status as completed to avoid conflicts between the stage status and the fact that P1 is fully completed
- **Verification**:
  - `python3 tools/gen_next_task.py`
  - `python3 tools/verify_progress.py` → 25/132 Task completed, verification passed
- **Explanation**:
  - Rust FFI removes two items from P2; the current main line of the blueprint is a mix of C++/C#, and P2 should focus on verifying the Metal Demo capabilities

### 2026-06-12 | repository reconstruction and P1.9 patch commit | ✅ Completed

- **Agent**: MiMoCode
- **Result**: ✅ Rebuild a separate repository + Restore lost files + Update progress
- **Change**:
  - In `~/metal-backend/` Initialize a separate git repository (alternative `~/` Parent repository at the level)
  - Old commit from the parent repository `84c1359` Recovery `tools/bench_compile.sh`(24KB) and `docs/evidence/results/bench-20260612-040600.json`
  - Update `PROGRESS.md` — P1.9 → ✅, completion rate 17/220 (7.7%)
  - Generate again `NEXT_TASK.md` — Next task → P2.1
- **Verification**:
  - `git status` The workspace is clean
  - `git log --oneline` Includes all 22 commits
- **Explanation**:
  - Previously, force push covered the remote history, and it has been removed from the parent repository `metal-backend/main` Branch recovery
  - Old history: 20 commits + bench_compile.sh additional commit + progress update = 3 new commits
- **Archive**: `docs/session-logs/phase-1.md`

### 2026-06-12 early morning | P1.9 Prepare the benchmark script specification | ✅ Completed

- **Agent**: Codex
- **Result**: ✅ Complete the P1.9 document input to facilitate the direct implementation of the baseline script in the next session
- **Change**:
  - Add `docs/p1-bench-compile-spec.md`, definition `must-pass / known-good / known-failure` Bucket separation, timing aperture, and output fields
  - Add `docs/p4-shader-risk-checklist.md`, mapping the P1 corpus discovery to the blocking points and delayed items of P4/P5
  - Update `docs/shader-corpus.md`, linking the corpus strategy, P4 risk and P1.9 specifications
- **Explanation**:
  - This is only for preparation of handover documents and will not be changed `PROGRESS.md` Task status
  - The next session should directly proceed `P1.9 bench_compile.sh` achieve

### 2026-06-12 early morning | P1.8b Extension of the real and realistic shader corpus regression test | ✅ Completed

- **Agent**: Codex
- **Result**: ✅ P1.8b completed,`tools/test_shader_corpus_path_a.sh` Through
- **Change**:
  - Add `tools/test_shader_corpus_path_a.sh`, coverage certainty VS/FS/CS control samples with local `deko3d_slang_poc/test_output` Corpus scanning
  - Add `docs/shader-corpus.md`, record formal corpus, gray area sources and subsequent regression test suggestions
  - Add `docs/evidence/P1.8b-shader-corpus-path-a.log` As task evidence
  - Update `docs/toolchain.md`, record `test_output` Corpus size and P1.8b findings
- **Verification**:
  - `bash tools/test_shader_corpus_path_a.sh` → 29 Path A Control sample failure through / 0 / 13 Corpus finding problems / 1 Skipping or expected problems
- **Key discoveries**:
  - `real_*`, `kirby_*`, `large_*`, `final_*` As more near-real-world samples become available, they will expose uninitialized variables, TEXCOORD overlap, and tessellation/domain semantic misjudgments
  - RyuSAK does not enter into formal evidence; bnsh-decoder only in the presence of legal `.bnsh` Used when entering
- **Archive**: `docs/session-logs/phase-1.md`

### 2026-06-12 early morning | P1.8 Path A tests with real and realistic compute shaders | ✅ Completed

- **Agent**: Codex
- **Result**: ✅ P1.8 completed,`tools/test_real_cs_path_a.sh` Through
- **Change**:
  - Add `tools/test_real_cs_path_a.sh`covers Ryujinx compute cache detection, deko3d sinewave compute, Slang compute features and GLSL compute reference samples
  - Add `docs/evidence/P1.8-real-cs-path-a.log` As task evidence
  - Update `docs/toolchain.md` and `docs/shader-debug.md`, record fixed use during the compute phase `cs_6_0`
- **Verification**:
  - `bash tools/test_real_cs_path_a.sh` → 7 Path A fails through / 0 / 3 reconnaissance or expected problems
- **Key discoveries**:
  - The current Ryujinx local cache has not found a real compute MSL / compute shader dump
  - deko3d raw sinewave compute can be accessed through Path A, but there is `entry point parameter treated as uniform` Warning
  - The RWBuffer, groupshared/barrier, atomic, ByteAddressBuffer, and RWTexture2D of the native compute in Slang are all processed through DXIL→MSC
  - GLSL compute std430 triggers E36107, which should be used as a Path C reference material
- **Archive**: `docs/session-logs/phase-1.md`

### 2026-06-12 early morning | P1.7 Path A test with real fragment shaders | ✅ Completed

- **Agent**: Codex
- **Result**: ✅ P1.7 completed,`tools/test_real_fs_path_a.sh` Through
- **Change**:
  - Add `tools/test_real_fs_path_a.sh`covers deko3d GLSL segments, Slang native segments, embedded segment characteristics and Ryujinx Fragment MSL sampling
  - Add `docs/evidence/P1.7-real-fs-path-a.log` As task evidence
  - Update `docs/toolchain.md` and `docs/shader-debug.md`, fixed use during the recording fragment stage `ps_6_0`
- **Verification**:
  - `bash tools/test_real_fs_path_a.sh` → 11 Path A fails through / 0 fails / 6 MSL skips
- **Key discoveries**:
  - Partial use of simple fragment sample `sm_6_0` When slangc returns 0 but does not generate DXIL
  - Used in the fragment stage `-stage fragment -profile ps_6_0` Can stably generate DXIL and pass through MSC
- **Archive**: `docs/session-logs/phase-1.md`

### 2026-06-12 early morning | Improve task tracking and verification | ✅ Completed

- **Agent**: Codex
- **Result**: ✅ Fix PROGRESS.md / NEXT_TASK.md statistics drift issues
- **Change**:
  - Enhance `tools/gen_next_task.py` — Unified parse task table, identify the current stage, refresh the PROGRESS.md top and bottom statistics, generate NEXT_TASK.md with status information
  - Enhance `tools/verify_progress.py` — Check completion of the top, bottom statistics, and whether the NEXT_TASK.md directed tasks are consistent with PROGRESS.md
  - Adjust `.githooks/pre-commit` — First generate and temporarily save PROGRESS.md + NEXT_TASK.md, then execute consistency verification
  - Refresh PROGRESS.md Statistics section: The next task from the expired P1.1 correction is updated to P1.7
- **Verification**:
  - `python3 -m py_compile tools/gen_next_task.py tools/verify_progress.py`
  - `python3 tools/gen_next_task.py`
  - `python3 tools/verify_progress.py` → 21/124 Task completed, verification passed
- **Archive**: `docs/session-logs/phase-1.md`

### 2026-06-12 early morning | Archive the session log by phase | ✅ Completed

- **Agent**: Codex
- **Result**: ✅ Convert the linear SESSION_LOG.md into an index + recent scrolling records
- **Change**:
  - Phase 0 Historical migration to `docs/session-logs/phase-0.md`
  - Phase 1 Historical migration to `docs/session-logs/phase-1.md`
  - Add `docs/session-logs/README.md` Explanation of archiving rules
- **Follow-up recommendations**:
  - Task-level evidence continues to be written `PROGRESS.md` List of evidence
  - Cross-task technical conclusions are condensed into `docs/*.md`, don't just stay in the session log

### 2026-06-13 | P2.10 D8 Complex Showcase | ✅ Completed

- **Agent**: Codex
- **Result**: ✅ D8 Comprehensive Demo Complete Delivery: 7 PBR material spheres (Cook-Torrance GGX) + Shadow Map + Procedural Skybox + Bloom/Tone Mapping Post-processing + Compute Particle Vortex + HUD Overlay + Free-orbit camera, 812 FPS on M1
- **Change**:
  - Complete rewrite `src/demos/d8/src/main.cpp` (1704 lines): Includes all embedded MSL shaders, sphere vertex generation, matrix math, multi-pass rendering pipeline
  - Add `src/demos/d8/shaders/particle_update.slang` — Path A (Slang→DXIL→MSC) compute shader
  - Update `src/demos/d8/Makefile` — Integrate Slang+MSC compilation steps + evidence target
  - Evidence generation: `docs/evidence/pictures/P2.10-d8-complex-showcase.png` (453KB) + run.txt + meta.json + perf.json
- **Key decisions**:
  - Use `metal_irconverter_runtime` Binding method for IR parameter buffer (rather than direct buffer set) to fix indirect parameter writing between computing shaders
  - The rendering shader is entirely inline MSL (simplified deployment); the computing shader follows Path A
  - PBR Model: GGX Distribution + Smith Occlusion + Schlick Fresnel; Diffuse reflection uses Disney-style kD factor
  - HUD shading simplified to only position + fixed semi-transparent color
  - 7 material ball coverage: Gold (0.15r, 1.0m), Chrome (0.05r, 1.0m), Copper (0.25r, 1.0m), Plastic (0.40r, 0.0m), Ceramic (0.60r, 0.0m), Blue Metal (0.20r, 0.95m), Green Metal (0.12r, 0.70m)
- **Verification results**: 691200 Non-background pixels / 269572 Bright pixels; Top area B > R (113 > 66) Confirm blue tone of the skybox; Particle instanceCount [3112, 4095]
- **Task number**: P2.10 | **Submit**: 99f546d

### 2026-06-13 Noon | P3.0 Use the kk report to refine the remaining tasks and risks | ✅ Completed

- **Agent**: Codex
- **Result**: ✅ Based on `deliverables_kk-extraction-report.md` Complete the subsequent tasks of reordering and expansion, and keep the main line `P3.1` Unchanged, but adds key pre-tasks for Phase 3-6
- **Change**:
  - Add `docs/kk-task-expansion.md`Summarize the kk report on the help of this project, the applicable stage, the reasons for expansion and the execution order
  - Update `PROGRESS.md`, add new `P3.1a / P3.1b / P4.1.0 / P4.2.0 / P5.0 / P6.2.0`
  - In `PROGRESS.md` Record in the middle `P3.0` Completed, and refreshed the statistics area
  - Generate again `NEXT_TASK.md`, confirm that the next task is still `P3.1`
- **Key conclusions**:
  - The most valuable report by kk is the breakdown of the bridge module, the compiler singleton pattern, the workaround bit masking system, the Metal restriction checklist, and the structure of the state mapping table
  - Current **Not necessary **Changing the Phase 3 main line entry should still be executed first `P3.1`
  - `P3.1a` and `P3.1b` Should be used as `MetalNative.cs`/`MetalShaderCompiler.cs` Prioritize the execution of the end-of-design tasks in the previous design phase
  - `P4.2.0` and `P6.2.0` Used to convert known Metal/MSC risks into a verification matrix and regression samples in advance
- **Verification**:
  - `python3 tools/gen_next_task.py`
  - `python3 tools/verify_progress.py` → 44/144 Task completed, verification passed

### 2026-06-13 Noon | P3.1 Fork Ryubing + feature/native-metal-backend branch | ✅ Completed

- **Agent**: Codex
- **Result**: ✅ The latest compilable Ryubing baseline has been synchronized into the current repository `src/ryubing`, and confirm that the external baseline repository branch is `feature/native-metal-backend`
- **Change**:
  - Used `~/MetalBackend/Ryubing` as the baseline and copied the source to `src/ryubing`, excluding `.git`, `bin` and `obj`.
  - The current repository includes `src/ryubing/Ryujinx.sln`, `src/ryubing/src/Ryujinx.Graphics.GAL/IPipeline.cs`, `src/ryubing/src/Ryujinx.Graphics.GAL/IRenderer.cs`
  - In the original repository `Ryujinx.Graphics.Metal` The template files have been removed along with the synchronization, and subsequent actions will be based on `P3.2` Recreate projects based on real Ryubing
  - Add evidence log `docs/evidence/P3.1-ryubing-sync-build.txt`
- **Verification**:
  - `git -C ~/MetalBackend/Ryubing branch --show-current` → `feature/native-metal-backend`
  - `dotnet build src/ryubing/Ryujinx.sln -c Release` → Success, 16 warnings / 0 errors
- **Notes**:
  - Construct existing upstream warnings: `System.Private.Uri 4.3.0` Vulnerability alert, small amount `CS0649/CS8632`, does not block the current `P3.1`

## 2026-10-09 — Synchronize Smash Couch's latest Metal source code

The user requested to update eatkinson234/metal-backend through the GitHub plugin. Added an independent `smash-couch/` source snapshot while preserving the original project structure, task progress and architecture decisions. The snapshot includes the cumulative .53 patch, 109 changed files, native bridge source, the 53.2.0 launcher with limited GC, a light UI preview and an evidence index. All 5,175 source files were reconstructed from the pinned upstream version and checked by hash. Publication checks did not launch the emulator, install an app or change saves. The Run199 diagnostic replay finished. Normal launch settings, physical controllers and UI integration still needed acceptance testing. The upload excluded games, firmware, keys, saves, runtime caches and signed apps.


### 2026-10-11 | Source update for the installed Smash Couch 58.2.0 launcher

- The user authorized a GitHub update and reported very smooth play.
- Preserved the original project and the .53 snapshot and added `smash-couch/releases/58.2.0/`for launcher 58.2.0 with native Metal .58 r15.
- Checked SHA-256 hashes for both installed executables. Applying the public .53 to r15 patch in isolation reproduced all 5,185 source files.
- Updated the status and limitations of caching, feedback drawing, input queues, memory, shutdown and host access crash fixes. Version 58.3/r16 was still uninstalled.
- No game ran and the local installation stayed unchanged. The upload excluded games, firmware, keys, saves, game caches and signed apps.
- Evidence — `smash-couch/releases/58.2.0/BUILD-IDENTITY.json`, `emulator/SOURCE-MANIFEST.json`, `PUBLICATION-CHECKS.json`.


### 2026-10-12 | Latest version review and GitHub refresh

- The version check showed that 58.3.0/r16 had been installed at 05:47 MDT after the previous upload. The public pages were updated accordingly.
- Checked the SHA-256 hashes of the launcher, emulator and runtime manifest. Confirmed the legacy frame timing marker and recorded the source commits without disturbing other work.
- Added 58.3.0 build details, a 27-file overlay, a patch and build and rollback instructions. All 5,197 reconstructed source files matched.
- Published the two-file r19 experiment and verified the full source tree. It remained uninstalled with comparison results pending. No new runs, installations or configuration changes took place.
- The 127 local checks were recorded separately from the public test data limitations. The installation checks remained intact and known failures were not repeated.
- Evidence — `smash-couch/releases/58.3.0/BUILD-IDENTITY.json`, `PUBLICATION-CHECKS.json`, `emulator/SOURCE-MANIFEST.json`, `smash-couch/experiments/r19/SOURCE-IDENTITY.json`.


### 2026-10-13 | Source update, launcher download and instructions

- The user authorized publishing the Smash Couch launcher and instructions on GitHub and excluded the game app.
- Recorded the installed 58.4.0/r21 version, checked both executables and the package manifest against the source commits, and confirmed the new frame timing was enabled.
- All 5,198 files matched after rebuilding r21 from r16. The r21q.3 experimental tree matched as well. The depth snapshot diagnostics and proposed fix were documented as uninstalled.
- The ZIP contained four launcher files, an offline README and the MIT license. It contained no symlinks, game, keys, firmware, saves, caches or emulator app. File contents and the original ad hoc signature passed verification after extraction. No Developer ID signing or notarization was claimed. Instructions covered downloading, prerequisites, joining, Xbox controls, fullscreen, reconnection, normal exit and rollback. The launcher requires an approved local setup.
- No game ran, no installation took place, and no checks or system security settings were changed.
- Evidence — `smash-couch/downloads/Smash-Couch-58.4.0-ARCHIVE.json`, `releases/58.4.0/PUBLICATION-CHECKS.json`.
