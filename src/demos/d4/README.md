# D4 — Basic Lighting

> `P2.6` combines a uniform buffer, 3D transformations (MVP), depth testing, backface culling and Phong lighting.

## How it works

- The runtime compiles handwritten MSL embedded in `src/main.cpp` to avoid Path A limitations with `mul` and `dot` in Slang → DXIL → MSC.
- The vertex shader reads positions and normals and transforms the vertices with the MVP matrix.
- The fragment shader calculates ambient, diffuse and specular lighting from the light and camera positions in the uniform buffer.
- The vertex stage uses `modelMatrix` to calculate world positions and normals so the fragment stage can apply lighting in the same space.
- The cube has 36 vertices (6 faces × 2 triangles × 3 vertices). Positions use buffer(0) and normals use buffer(1).
- `UniformData` holds `mvpMatrix + modelMatrix + lightPos + cameraPos` in 160 bytes. It uses buffer(2) in the vertex stage and buffer(0) in the fragment stage.
- Depth testing uses Depth32Float, CompareLess and WriteEnabled.
- Backface culling uses CullModeBack and WindingCounterClockwise.
- The offscreen image is `out/basic_lighting.ppm` (512 × 512).
- The P2.6b preview uses `NSWindow + CAMetalLayer` to show the cube rotating so you can see the lighting change.

## Build

```bash
make -C src/demos/d4 build
make -C src/demos/d4 build-window
```

## Run

```bash
make -C src/demos/d4 run
make -C src/demos/d4 run-window
```

## Save the test results

```bash
make -C src/demos/d4 evidence
make -C src/demos/d4 evidence-window
```

## Technical description

D4 uses a handwritten MSL pipeline instead of Path A (Slang→DXIL→MSC) because:
- the backend of slangc DXIL `mul(float4, float4x4)` Causes rendering failure when the vertex count is greater than 3
- Handwritten MSL passes `device->newLibrary(source, ...)` Compiled at runtime, with no such restrictions
- Path selection complies with ADR-004 retreat strategy

## Current restrictions

- The current output is still single-sample offscreen rendering, so there will be visible jagged edges on the cube's edges.
- The real-time window version is currently also single-sample rendering, so the edge jaggedness will be more noticeable when rotating.
- The RTT/MSAA work in `P2.7 / D5` covers anti-aliasing such as MSAA.

## Test results

| File | Explanation |
|------|------|
| `docs/evidence/P2.6-run.txt` | Running log |
| `docs/evidence/P2.6-d4-basic-lighting.png` | Rendering screenshot |
| `docs/evidence/P2.6-meta.json` | Metadata |
| `docs/evidence/P2.6b-window.txt` | Real-time window running log |
| `docs/evidence/P2.6b-d4-rotating-window.png` | Export image of the final frame of the real-time window |
| `docs/evidence/P2.6b-meta.json` | Real-time window metadata |
