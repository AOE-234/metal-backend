# Demo Preview Window

> `P2.6a` shows `D1-D4` together in a local `NSWindow + CAMetalLayer` preview.

## How it works

- A 1024×1024 `NSWindow` contains a two-by-two grid drawn with `CAMetalLayer`.
- The Objective-C++ preview calls Cocoa and Metal directly. It leaves the full Presenter and swap chain for P4.
- The textures come from each demo’s offscreen `PPM` file. The original rendering paths and evidence stay intact.
- The window can close automatically after exporting a combined image.

## Build

```bash
make -C src/demos/preview build
```

## Run

```bash
make -C src/demos/preview run
```

## Generate verification evidence

```bash
make -C src/demos/preview evidence
```

The command checks that the offscreen images for `D1-D4` exist, opens the preview, closes it automatically, exports `docs/evidence/P2.6a-preview-grid.ppm` and a `png` copy, and writes `docs/evidence/P2.6a-window.txt`.

## How to interpret the result

Use the preview for visual checks and everyday debugging. The individual offscreen images remain the test evidence. The lightweight preview does not validate the P4 Presenter.
