# D7 — GPU-Driven

> `P2.9` uses `Path A compute + instancing + indirect draw` to render particles on the GPU and record screenshots, logs and timing.

## How it works

- A compute shader built through `Slang -> DXIL -> MSC -> metallib` updates particle state every frame.
- It also writes the draw parameters in the `MTLDrawPrimitivesIndirectArguments` layout.
- The renderer draws one instance of a quad per particle.
- The CPU submits a fixed amount of work per frame, `1 compute dispatch + 1 indirect draw`.
- The run reports average FPS, average frame time and the range of indirect `instanceCount` values.

## Build

```bash
make -C src/demos/d7 build
```

## Run

```bash
make -C src/demos/d7 run
```

## Save the test results

```bash
make -C src/demos/d7 evidence
```

## Test results

| File | Explanation |
|------|------|
| `docs/evidence/P2.9-run.txt` | Run log, including compute / indirect draw / performance summary |
| `docs/evidence/P2.9-d7-gpu-driven.png` | Final particle screen screenshot |
| `docs/evidence/P2.9-perf.json` | Average FPS, average frame time, instanceCount range |
| `docs/evidence/P2.9-compute-reflection.json` | Path A compute reflection file |
| `docs/evidence/P2.9-meta.json` | D7 metadata |
