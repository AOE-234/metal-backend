# How to document Phase 2 demos

For maintainers and agents working on D1–D8. Keep the build log, evidence of what ran and any performance measurements alongside the code.

## Scope

- `P2.0` defines the evidence rules. It does not require running a demo or collecting every historical result.
- `P2.1` through `P2.11` cover implementing and running each demo.
- `P2.12` covers the common build and regression commands.

## Minimum evidence

The first three rows are required for every demo. Add performance data whenever a task has a performance target. For a window preview, include the last row when practical.

| Record | What to include | Suggested location |
|---|---|---|
| Build log | Command, result and key output paths | `docs/evidence/P2.X-build.log` |
| Run record | Screenshot notes, framebuffer summary or successful window startup | `docs/evidence/P2.X-run.log` |
| Metadata | Demo, phase, shader path and important options | `docs/evidence/P2.X-meta.json` |
| Performance | Frames per second, frame time, sample duration and computer details | `docs/evidence/P2.X-perf.json` |
| Window preview | Startup log, screenshot and instructions for closing or switching demos | `docs/evidence/P2.X-window.txt` / `docs/evidence/P2.X-window.png` |

## File names

Start each filename with the task ID, such as `P2.1` or `P2.8`. For repeated checks, add a timestamp as in `P2.1-build-20260612-153000.log`. Give each demo its own log. A shared `demo.log` makes results difficult to trace.

## Build log

Record the command, the computer environment (for example, `uname -a` or key tool versions), the target demo, whether the build succeeded and where to find the executable, `metallib` and texture resources. Keep the log even if the build fails.

## Evidence from a run

Provide at least one of the following.

- A screenshot path and a description of when it was taken.
- A framebuffer export path and the pixel format.
- For a command-line or headless stage, a log showing the steps reached, such as window creation, RenderPass execution or a Present call.

For D1–D5, prefer a screenshot or framebuffer summary.

For local previews, also keep a screenshot of the window, a successful `CAMetalLayer` / `Present` log and an explanation of how the preview and offscreen output use the same scene.

For D6–D8, supplement the screenshot with the shader source, whether the `metallib` loaded and which rendering passes ran. Check the shadow, HDR and Bloom passes where applicable.

## JSON metadata

| Field | Meaning |
|---|---|
| `task` | Task number, such as `P2.3` |
| `demo` | Demo name, such as `D2` |
| `scene` | Short description of the scene |
| `shader_path` | `handwritten-msl` / `path-a-metallib` |
| `artifacts` | Array of paths to key outputs |
| `notes` | Known limits and temporary notes |

For performance work, add these fields.

| Field | Meaning |
|---|---|
| `avg_fps` | Average frames per second |
| `avg_frame_ms` | Average time per frame in milliseconds |
| `sample_seconds` | Sample duration in seconds |
| `device` | Device details, such as `Apple M1` |

## Recording progress

When marking a P2 task `✅` in [the backend roadmap](backend/PROGRESS.md), cite at least one existing evidence file. Examples include `docs/evidence/P2.1-build.log + P2.1-run.log` and `docs/evidence/P2.8-perf.json — Bloom pass worked, averaging 58fps`. A bare “passed” gives the reader nothing to check.

## When the rules apply

Apply these rules to new work starting at `P2.1`. From `P2.6a`, a lightweight preview window can supplement the offscreen records. Keep those records. At `P2.12`, consider automated screenshots, framebuffer exports and regression comparisons together.
