# Progressive rendering demos (D1–D8)

Phase 2 starts with a triangle and builds up to a complete 3D scene. Each demo adds one group of features. Save the build log, screenshots or framebuffer output and any required JSON performance data so phases P4, P6 and P7 can repeat the checks.

From `P2.6a` onward, use both of these views.

1. **Offscreen output** — Keep the PPM, PNG and run log for automated checks and comparisons.
2. **Local preview** — Use `NSWindow + CAMetalLayer` for visual debugging. Keep the offscreen records as the test evidence.

## Demo roadmap

| Level | Name | Added content | Acceptance criteria |
|------|------|----------|----------|
| D1 | Hello Triangle | metal-cpp, MTLDevice, MTLCommandQueue, handwritten MSL, RenderPipelineState | Colored triangles can be rendered, with screenshots or framebuffer evidence |
| D2 | Textured Quad | Path A: Slang→DXIL→MSC→metallib, MTLTexture, MTLSampler, UV coordinates | The quad texture is renderable, with metallib loading logs available |
| D3 | Multi-Texture | Multiple texture blending, filter/wrap/mipmap sampling modes | Multiple textures and sampler modes can be distinguished on the same screen |
| D4 | Basic Lighting | Uniform Buffer, matrix transformation, depth testing, backface culling, Phong lighting | Rotating 3D objects have stable depth and lighting |
| D5 | Advanced Texturing | Normal map, Cubemap/Skybox, RTT or MSAA subset | At least one item must pass for the Sky Box and advanced texture path |
| D6 | Advanced Lighting | Post-processing of Shadow Map, HDR, Tone Mapping, and Bloom | Shadows and Bloom are visible, and the offscreen rendering pipeline is reusable |
| D7 | GPU-Driven | Compute particles, Instancing, Indirect Draw | Particle or instance rendering is driven by GPU data, and the amount submitted by the CPU per frame can be recorded |
| D8 | Complex Showcase | PBR material spheres, shadows, skybox, post-processing, particles, HUD, free camera | M1 ≥60fps; if not met, a bottleneck report must be produced |

## P2 Task mapping

| Task | Corresponding Demo | Deliverable |
|------|-----------|--------|
| P2.0 | All | D1-D8 Acceptance standards, build command, evidence directory specifications |
| P2.1-P2.2 | D1 | Can build demos, run screenshots or framebuffers, and build logs |
| P2.3-P2.4 | D2 | Path A metallib, texture rendering evidence, loading logs |
| P2.5 | D3 | Multi-texture sampling Demo and screenshots |
| P2.6 | D4 | Light and depth Demo and screenshots |
| P2.6a | D1-D4 Preview window | Lightweight window preview, does not replace offscreen evidence |
| P2.6b | D4 Real-time window version | Automatic rotating cube, local visual verification 3D lighting chain |
| P2.7 | D5 | Normal map + Skybox/Cubemap + MSAA subset Demo and screenshots |
| P2.7a | D5 Enhanced Display | More intuitive skybox with centerline sticker main image + 1x/4x MSAA comparison evidence |
| P2.8 | D6 | Composite evidence of Shadow depth + HDR scene + bloom blur + tone map |
| P2.8a | D6 | Shadow/HDR scene pass switch to Path A, retain handwritten MSL for post-processing |
| P2.8b | D6 | Path A two-path comparison chart, heat map and difference statistics with handwritten MSL |
| P2.8c | D6 | semantic regression list for uniform/matrix/depth compare/HDR attachment/sampler compare |
| P2.9 | D7 | GPU drivers Demo and performance records |
| P2.10-P2.11 | D8 | Comprehensive scenarios, FPS/frame time JSON, bottleneck reports or through evidence |
| P2.12 | All | `make build-demos`, regression tests and evidence format |

## Technology stack

- **Language**: C++17 + metal-cpp
- **Shaders** — D1 allows handwritten MSL. D2 tests Path A libraries. D6 uses Path A for the scene and handwritten MSL for post-processing. D7 uses Path A for compute and handwritten MSL for rendering.
- **Build** — The top-level Makefile calls `src/demos/Makefile`. Each demo can also have a separate build target.
- **Evidence** — Save build logs, screenshot notes, framebuffer summaries and performance JSON in `docs/evidence/`. See `docs/p2-demo-evidence.md` for the format.

## Build

```bash
make build-demos  # Compile all demos
make -C src/demos d1
make -C src/demos run-d1
```

> `P2.0` only requires valid paths, stable target names and clear messages. Compilation is added incrementally starting in `P2.1`.

## Dependencies

- Xcode Command Line Tools (including the Metal framework)
- metal-cpp header file
- metal-shaderconverter 4.0 (Path A Demo starting from D2)

## Constraints

- D1-D8: Each level must be independently runnable and cannot rely on the code of the subsequent level.
- Limit each demo to its own new features. Keep the interface stable when moving shared tools to `src/demos/common/`.
- Starting with D2, it must record the source of the shader, the successful path, and the size of the metallib file to avoid misinterpreting a failure in Path A as a rendering error.
- Window preview is an enhancement of the P2 development experience and is not equivalent to the complete Presenter/swap chain implementation in P4; the P2 phase only requires that the local preview can display, close, and switch between demos.
- `P2.6b` The D4 real-time window version still falls under Demo-level capability verification and should not be abstracted into a generic Presenter at this stage.
- When D8 does not reach 60fps, it cannot be simply marked as completed; at least one clear bottleneck in CPU/GPU/compilation/resource binding must be identified.

## Reference

- [Metal Sample Code](https://developer.apple.com/metal/sample-code/)
- `docs/metal-api.md` — Quick check of the core mode of metal-cpp
