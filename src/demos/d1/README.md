# D1 — Hello Triangle

> `P2.1` uses `metal-cpp` and handwritten MSL to draw a colored triangle into an offscreen image.

## How it works

- Create a device and a command queue.
- Embed handwritten vertex and fragment shaders in MSL.
- Create `RenderPipelineState`.
- Render to a 256x256 offscreen texture.
- Write the image to `out/triangle.ppm`.

## Build

```bash
make -C src/demos/d1 build
```

If you keep `metal-cpp` elsewhere, supply its location when building.

```bash
make -C src/demos/d1 build METAL_CPP_DIR=/path/to/metal-cpp
```

## Run

```bash
make -C src/demos/d1 run
```

## Save the test results

```bash
make -C src/demos/d1 evidence
```

The command performs these steps.

- Render the scene offscreen again
- Copy `out/triangle.ppm` to `docs/evidence/`
- Convert the image to `docs/evidence/P2.2-d1-triangle.png`
- Write the run notes to `docs/evidence/P2.2-run.txt`
- Generate metadata `docs/evidence/P2.2-meta.json`

## Expected files

- Executable — `src/demos/d1/build/d1_triangle`
- Offscreen image — `src/demos/d1/out/triangle.ppm`
- Image to inspect — `docs/evidence/P2.2-d1-triangle.png`

## Notes

- `P2.1` checks the minimal Metal pipeline and `drawPrimitives` offscreen first.
- `P2.2` adds run evidence, screenshot notes and M1 verification records.
