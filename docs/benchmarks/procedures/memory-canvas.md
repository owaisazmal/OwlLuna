# Memory and canvas recycling

Does a long notebook full of handwriting stay light on memory as you scroll it, and do ink and undo still work on a page whose canvas was handed to another page? Bench class: `OwlLunaTests/Bench/MemoryCanvasBench.swift`.

## What it does

1. Writes the heavy fixture (`V2StressFixture.write`): 100 narrow ruled Letter pages, 1,000 strokes on page 1 and 500 on each other page, 50,500 in all, generated from a fixed seed so every run has the same ink.
2. Opens it in an editor in an 834 × 1194 pt window, with the app's own page stack and canvas recycling.
3. At 1×: writes a stroke on page 2 as one undo step and saves, then scrolls from the first page to the last and back three times, 0.6 of the viewport every 30 ms.
4. Goes back to page 2, compares its ink with the ink file on disk, and undoes. The undo must take away that stroke and nothing else.
5. The same at 5× with two passes, then once more at 1× after a memory warning sent to the page stack, so page 2's ink has to come back from disk.

Memory is `phys_footprint` from `task_info`, the figure iPadOS uses to decide when an app takes too much. It is read after every scroll step for the peak, and 1 s after each pass.

## Results

| id | what |
| --- | --- |
| `footprint-before-open`, `footprint-after-open` | memory with the fixture written, and with it open at page 1 |
| `peak-footprint-1x`, `-5x` | highest reading in each pass |
| `footprint-after-pass-1x`, `-5x` | 1 s after each pass, in pass order, so growth from pass to pass shows |
| `live-canvases-max-1x`, `-5x` | most page canvases attached at once in each pass |
| `ink-pages-held-1x`, `-5x` | pages whose ink is in memory after each pass |
| `canvas-recycled` | page 2 lost its canvas before it was revisited |
| `revisited-ink-matches-saved` | page 2's new canvas, the document and the file on disk hold the same strokes |
| `undo-after-recycle` | undo removes the stroke written before the canvas was recycled, and only that, on the canvas and in the document |

Strokes are compared by point count, first and last point, creation date and ink type. Up to three spare canvases wait in a pool and are not counted in `live-canvases-max`; each page canvas also has one under it for the highlighter.

## Run it

```bash
python3 Scripts/benchmarks/run.py <destination> --only memory-canvas
```

Or with xcodebuild:

```bash
TEST_RUNNER_OWLLUNA_BENCH=1 NSUnbufferedIO=YES xcodebuild test -project OwlLuna.xcodeproj -scheme OwlLuna -destination 'id=<UDID>' -parallel-testing-enabled NO -only-testing:OwlLunaTests/MemoryCanvasBench
```

`<destination>` is any iPad that Xcode lists, by name or UDID; xcodebuild wants it written as `id=<UDID>`. It takes about 2 min 30 s.

## By hand

`phys_footprint` leaves out most GPU memory, which is where PencilKit keeps its tiles, so GPU memory isn't counted. To see it, profile the run with Instruments (Allocations with VM Tracker) and note the IOSurface and IOAccelerator totals at the peak.

## Limits

- The bench runs a Debug build. Compare runs only on the same iPad model and build.
- The scroll is driven from code, step by step, not by a finger with momentum. A fast fling may make more canvases at once.
- iPadOS sends real memory warnings only under pressure; this one is called directly.
