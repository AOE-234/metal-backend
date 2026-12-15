# D2 — Textured Quad

> `P2.3` uses `Path A` to compile shaders through `Slang → DXIL → MSC → metallib` and render a textured rectangle offscreen.

## How it works

- `shaders/quad.slang` defines vertex and fragment entry points.
- `make build` runs `slangc` and `metal-shaderconverter`.
- The build produces `build/quad_vertex.metallib` and `build/quad_fragment.metallib`.
- The C++ runtime loads the shaders from `metallib`.
- It creates a 2x2 test texture and binds the texture and sampler using the argument buffer layout required by `metal_irconverter_runtime`.

## Build

```bash
make -C src/demos/d2 build
```

## Run

```bash
make -C src/demos/d2 run
```

## Save the test results

```bash
make -C src/demos/d2 evidence
```

The command performs these steps.

- Rebuild and run `D2`
- Copy `out/textured_quad.ppm` to `docs/evidence/`
- Convert the image to `docs/evidence/P2.4-d2-textured-quad.png`
- Generate running log `docs/evidence/P2.4-run.txt`
- Generate metadata `docs/evidence/P2.4-meta.json`
- Copy vertex/fragment reflection files to `docs/evidence/`

## Expected files

- Executable — `src/demos/d2/build/d2_textured_quad`
- DXIL: `src/demos/d2/build/quad_vertex.dxil`, `src/demos/d2/build/quad_fragment.dxil`
- metallib: `src/demos/d2/build/quad_vertex.metallib`, `src/demos/d2/build/quad_fragment.metallib`
- Reflection: `src/demos/d2/build/quad_vertex.reflect.json`, `src/demos/d2/build/quad_fragment.reflect.json`
- Offscreen image — `src/demos/d2/out/textured_quad.ppm`
- Image to inspect — `docs/evidence/P2.4-d2-textured-quad.png`

## Notes

- This offscreen test connects `Path A` to texture sampling.
- `P2.4` saves a PNG, run log and MSC reflection files for later multi-texture and sampler tests.
