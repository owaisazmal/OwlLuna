# Benchmark run 2026-10-21-historical

- Date: 2026-10-21
- Configuration: Debug

## Handwriting and everyday use

### Apple Pencil responsiveness

How quickly does ink appear under the Pencil?

Pending. This will be measured in a later run.

Procedure: [procedures/pencil-latency.md](../../procedures/pencil-latency.md)

### Time to start writing

How long from opening OwlLuna to the first stroke?

Conditions for every row: configuration: Debug

| Measure | Median | n | Conditions | Source | Note |
|---|---|---|---|---|---|
| Open heavy: longest synchronous block | 15 ms | median only | statistic: XCTest in-process median, design: A: per-page canvases, fixture: 100 Letter pages × 500 strokes with a 1,000-stroke first page | docs/ARCHITECTURE.md, Measurements table, design A column |  |
| Open heavy: to first ink | 49 ms | median only | statistic: XCTest in-process median, design: A: per-page canvases, fixture: 100 Letter pages × 500 strokes with a 1,000-stroke first page | docs/ARCHITECTURE.md, Measurements table, design A column |  |
| Open heavy: longest main-thread block | 5.8 ms | median only | harness: OwlLunaTests/PerformanceBaselineTests (OWLLUNA_PERF=1), statistic: median, design: v2, fixture: heavy | docs/ARCHITECTURE.md, v1 and v2, before and after table, v2 column | Target: 30 ms or less. |
| Open heavy: to first ink | 71 ms | median only | harness: OwlLunaTests/PerformanceBaselineTests (OWLLUNA_PERF=1), statistic: median, design: v2, fixture: heavy | docs/ARCHITECTURE.md, v1 and v2, before and after table, v2 column | Target: 100 ms or less. |

Procedure: [procedures/start-writing.md](../../procedures/start-writing.md)

### Battery use during a lecture

How much battery does an hour of note-taking use?

Pending. This will be measured in a later run.

Procedure: [procedures/battery.md](../../procedures/battery.md)

### Handwriting recognition and search

Can I find a handwritten phrase later?

Not run this time.

Procedure: [procedures/handwriting-search.md](../../procedures/handwriting-search.md)

## Canvas, PDFs and documents

### Memory and canvas recycling

Does a long, ink-heavy notebook stay light on memory?

Conditions for every row: configuration: Debug

| Measure | Median | n | Conditions | Source | Note |
|---|---|---|---|---|---|
| Insert page at start (heavy) | 3.1 ms | median only | statistic: XCTest in-process median, design: A: per-page canvases, fixture: 100 Letter pages × 500 strokes with a 1,000-stroke first page | docs/ARCHITECTURE.md, Measurements table, design A column |  |
| Move page 0→50 (heavy) | 4.0 ms | median only | statistic: XCTest in-process median, design: A: per-page canvases, fixture: 100 Letter pages × 500 strokes with a 1,000-stroke first page | docs/ARCHITECTURE.md, Measurements table, design A column |  |
| Delete page (heavy) | 0.60 ms | median only | statistic: XCTest in-process median, design: A: per-page canvases, fixture: 100 Letter pages × 500 strokes with a 1,000-stroke first page | docs/ARCHITECTURE.md, Measurements table, design A column |  |
| Peak footprint scrolling heavy | 356 MB | median only | statistic: XCTest in-process median, design: A: per-page canvases, fixture: 100 Letter pages × 500 strokes with a 1,000-stroke first page, zoom: 1× | docs/ARCHITECTURE.md, Measurements table, design A column | phys_footprint leaves out GPU memory |
| Peak footprint at 5× (heavy) | 411 MB | median only | statistic: XCTest in-process median, design: A: per-page canvases, fixture: 100 Letter pages × 500 strokes with a 1,000-stroke first page, zoom: 5× | docs/ARCHITECTURE.md, Measurements table, design A column | phys_footprint leaves out GPU memory |
| Insert a page at the start (heavy) | 1.2 ms | median only | harness: OwlLunaTests/PerformanceBaselineTests (OWLLUNA_PERF=1), statistic: median, design: v2, fixture: heavy | docs/ARCHITECTURE.md, v1 and v2, before and after table, v2 column | Including relayout. Target: 5 ms or less. |
| Library of 500 / 300-page PDF, in-app scroll: long frames of 360 | 0.00 frames | median only | harness: OwlLunaTests/PerformanceBaselineTests (OWLLUNA_PERF=1), statistic: median, design: v2, library: 500 notebooks, 300-page PDF, scroll: 2,400 pt/s for 6 s, frames: 360, long frame: over 1.5× the display interval, counted by the frame-pacing probe | docs/ARCHITECTURE.md, v1 and v2, before and after table, v2 column | Target: no hitches. Counted by the frame-pacing probe. |
| Peak footprint, scrolling heavy (test process, excludes GPU) | 516 MB | median only | harness: OwlLunaTests/PerformanceBaselineTests (OWLLUNA_PERF=1), statistic: median, design: v2, fixture: heavy, zoom: 1× | docs/ARCHITECTURE.md, v1 and v2, before and after table, v2 column | Baseline 365 MB. Target: bounded. |
| Peak footprint at 5× (test process, excludes GPU) | 520 MB | median only | harness: OwlLunaTests/PerformanceBaselineTests (OWLLUNA_PERF=1), statistic: median, design: v2, fixture: heavy, zoom: 5× | docs/ARCHITECTURE.md, v1 and v2, before and after table, v2 column | Target: bounded. |

Procedure: [procedures/memory-canvas.md](../../procedures/memory-canvas.md)

### Whiteboard navigation

Does a large whiteboard keep up when I pan and zoom?

Not run this time.

Procedure: [procedures/whiteboard.md](../../procedures/whiteboard.md)

### PDF handling and document management

How quickly can I bring in, mark up and export a PDF, and does the export come out right?

Conditions for every row: configuration: Debug, harness: OwlLunaTests/PerformanceBaselineTests (OWLLUNA_PERF=1), statistic: median, design: v2, pages: 20

| Measure | Median | n | Conditions | Source | Note |
|---|---|---|---|---|---|
| Export 20 pages | 1.1 s | median only | thread: off the main thread | docs/ARCHITECTURE.md, v1 and v2, before and after table, v2 column | Target: never blocks the main thread. |
| Export 20 pages: longest main-thread gap | 2.5 ms | median only |  | docs/ARCHITECTURE.md, v1 and v2, before and after table, v2 column |  |

Procedure: [procedures/pdf.md](../../procedures/pdf.md)

## Saving, recovery and sync

### Saving and recovery

Do my notes survive a save that is cut short?

Conditions for every row: configuration: Debug

| Measure | Median | n | Conditions | Source | Note |
|---|---|---|---|---|---|
| Main thread at stroke end, 1,000-stroke page, 100-page notebook | 0.12 ms | median only | statistic: XCTest in-process median, design: A: per-page canvases, fixture: 100 Letter pages × 500 strokes with a 1,000-stroke first page | docs/ARCHITECTURE.md, Measurements table, design A column |  |
| Autosave, main-thread part (heavy) | 0.13 ms | median only | statistic: XCTest in-process median, design: A: per-page canvases, fixture: 100 Letter pages × 500 strokes with a 1,000-stroke first page | docs/ARCHITECTURE.md, Measurements table, design A column |  |
| Main thread at stroke end (heavy) | 0.12 ms | median only | harness: OwlLunaTests/PerformanceBaselineTests (OWLLUNA_PERF=1), statistic: median, design: v2, fixture: heavy | docs/ARCHITECTURE.md, v1 and v2, before and after table, v2 column | The same in a 10-page notebook. Target: 0.5 ms or less, flat. |
| Autosave, main thread (heavy) | 0.48 ms | median only | harness: OwlLunaTests/PerformanceBaselineTests (OWLLUNA_PERF=1), statistic: median, design: v2, fixture: heavy | docs/ARCHITECTURE.md, v1 and v2, before and after table, v2 column | 2.8 ms max when the index updates too. Target: 2 ms or less. |

Procedure: [procedures/persistence.md](../../procedures/persistence.md)

### iCloud sync

How long until notes written on one iPad show on another?

Pending. This will be measured in a later run.

Procedure: [procedures/icloud-sync.md](../../procedures/icloud-sync.md)

### Backup and restore

Does a backup bring everything back on a new install?

Not run this time.

Procedure: [procedures/backup-restore.md](../../procedures/backup-restore.md)

### Write Together

How quickly does ink reach someone writing with me?

Pending. Write Together isn't built yet, so it will be measured once it is.

Procedure: [procedures/write-together.md](../../procedures/write-together.md)

## Notes

- Copied by hand from two tables in docs/ARCHITECTURE.md, as they stood at commit 95b29f7 (2026-10-21). The design A figures date from 2026-09-29 (a1f0fa5); some were revised on 2026-10-21.
- Only medians were kept, so there are no samples. App version, build and the measured commit were not recorded.
- The two tables come from different runs, and the figures for the same measure differ (insert page at start 3.1 ms and 1.2 ms). Ids ending -spike are from the first table and -v2 from the second.
- Stroke end and autosave are filed under persistence, page operations and footprint under memory-canvas, opening a heavy notebook under start-writing, export under pdf, and the library and 300-page PDF scroll under memory-canvas, since it is about scrolling.
- Not copied: the table row on ink sharpness at each zoom (no number), the v1 column, the C and B designs, and the Target column except as a note.
- Frame hitches are counted by an in-app frame-pacing probe, because XCTHitchMetric recorded nothing.
