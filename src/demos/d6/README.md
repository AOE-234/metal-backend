# D6 — Advanced Lighting

> `P2.8 / P2.8a` adds shadows, HDR rendering, tone mapping and bloom to D5 and moves the main scene passes to Path A.

## How it works

- A separate depth pass creates a 1024x1024 shadow map.
- The HDR scene goes into an `RGBA16Float` texture before post-processing.
- Tone mapping applies exposure and gamma adjustments during final composition.
- Bloom extracts bright areas, blurs them horizontally and vertically and blends them with the scene.
- A ground plane, several cubes and a glowing cube show shadows and light spilling into nearby areas.
- The shadow and HDR scene passes use `Slang -> DXIL -> MSC -> metallib` by default. Bloom and tone mapping use handwritten MSL.
- Use `--legacy-msl` to compare with the original handwritten MSL scene passes.

## Build

```bash
make -C src/demos/d6 build
```

## Run

```bash
make -C src/demos/d6 run
make -C src/demos/d6 run ARGS=--legacy-msl
```

## Save the test results

```bash
make -C src/demos/d6 evidence
make -C src/demos/d6 evidence-compare
make -C src/demos/d6 evidence-semantics
```

## Current selection

- This version prioritizes connecting the multiple pass rendering links, so it chose `Directional light and shadow + single layer bloom blur` a stable combination.
- `PBR`, more complex bloom pyramid, soft shadow jittering and real-time window version will be left for subsequent D8 or performance stages to handle.

## Test results

| File | Explanation |
|------|------|
| `docs/evidence/P2.8-run.txt` | Handwritten MSL baseline version running log |
| `docs/evidence/P2.8-d6-advanced-lighting.png` | Handwritten MSL baseline screenshot |
| `docs/evidence/P2.8-meta.json` | Handwritten MSL baseline metadata |
| `docs/evidence/P2.8a-run.txt` | Path A scenario pass execution log |
| `docs/evidence/P2.8a-d6-patha-advanced-lighting.png` | Path A scenario pass screenshot |
| `docs/evidence/P2.8a-meta.json` | Path A Metadata and Reflection File Index |
| `docs/evidence/P2.8b-d6-diff-heatmap.png` | Path A pixel difference heat map with legacy MSL |
| `docs/evidence/P2.8b-compare.txt` | Two-path control statistical summary |
| `docs/evidence/P2.8c-semantics.txt` | High-risk semantic regression checklist |
| `docs/evidence/P2.8c-meta.json` | Automatic summary of semantic regression check |
