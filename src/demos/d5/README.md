# D5 — Advanced Texturing

> `P2.7` combines normal mapping, a cubemap skybox and multisample anti-aliasing (MSAA). `P2.7a` makes the effects easier to see and compare.

## How it works

- Six generated cubemap faces form a continuous sky, horizon, distant silhouettes and sunlight.
- The left panel has no normal perturbation. The right panel uses strong normal mapping. Both appear in the same view.
- Reflections from the cubemap blend into the panels to demonstrate texture sampling.
- The main image uses 4x MSAA. A separate image compares 1x and 4x side by side.
- The runtime compiles embedded, handwritten MSL to keep this test focused on textures independently of Path A compatibility.

## Build

```bash
make -C src/demos/d5 build
```

## Run

```bash
make -C src/demos/d5 run
```

## Save the test results

```bash
make -C src/demos/d5 evidence
```

## Current selection

- `P2.7a` focuses on comparison images and MSAA evidence. It defers render-to-texture (`RTT`).
- `D6` can address `RTT` alongside post-processing without complicating this test.

## Test results

| File | Explanation |
|------|------|
| `docs/evidence/P2.7a-run.txt` | Running logs, including 1x/4x MSAA difference statistics |
| `docs/evidence/P2.7a-d5-showcase.png` | The main screenshot of D5 after strengthening |
| `docs/evidence/P2.7a-d5-msaa-compare.png` | Left 1x, Right 4x MSAA comparison after zooming in the diagonal area |
| `docs/evidence/P2.7a-meta.json` | Metadata |
