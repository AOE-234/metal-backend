# D3 — Multi-Texture

> `P2.5` extends `Path A` to two textures and two samplers. It checks how `repeat/clamp`, `linear/nearest` and `mipLinear/notMipmapped` work together after MSC compiles the shaders to `metallib`.

## How it works

- `shaders/multi_texture.slang` defines the vertex and fragment entry points.
- `make build` runs `slangc` and `metal-shaderconverter`.
- The build produces `build/multi_texture_vertex.metallib` and `build/multi_texture_fragment.metallib`.
- The C++ runtime creates a main texture with mipmaps and an overlay texture.
- The main sampler uses `repeat + linear + mipLinear`.
- The overlay sampler uses `clamp + nearest + notMipmapped`.

## Build

```bash
make -C src/demos/d3 build
```

## Run

```bash
make -C src/demos/d3 run
```

## Save the test results

```bash
make -C src/demos/d3 evidence
```

The command performs these steps.

- Rebuild and run `D3`
- Copy `out/multi_texture.ppm` to `docs/evidence/`
- Convert the image to `docs/evidence/P2.5-d3-multi-texture.png`
- Generate running log `docs/evidence/P2.5-run.txt`
- Generate metadata `docs/evidence/P2.5-meta.json`
- Copy vertex/fragment reflection files to `docs/evidence/`

## Expected files

- Executable — `src/demos/d3/build/d3_multi_texture`
- DXIL: `src/demos/d3/build/multi_texture_vertex.dxil`, `src/demos/d3/build/multi_texture_fragment.dxil`
- metallib: `src/demos/d3/build/multi_texture_vertex.metallib`, `src/demos/d3/build/multi_texture_fragment.metallib`
- Reflection: `src/demos/d3/build/multi_texture_vertex.reflect.json`, `src/demos/d3/build/multi_texture_fragment.reflect.json`
- Offscreen image — `src/demos/d3/out/multi_texture.ppm`
- Image to inspect — `docs/evidence/P2.5-d3-multi-texture.png`

## Notes

- The current focus of the phase is on multi-texture mixing and sampler state, without introducing additional 3D cameras or depth testing logic.
- D3 continues the MSC top-level parameter buffering binding mechanism from D2, laying the foundation for the subsequent D4 uniform buffer and more complex resource binding.
