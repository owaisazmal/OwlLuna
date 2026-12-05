# Benchmark run 2026-12-05-automated-2

- Date: 2026-12-05
- OwlLuna version: 1.0
- Build: 9
- Commit: d803372 (with uncommitted changes)
- Configuration: Debug
- Suite runs: 1

## Handwriting and everyday use

### Apple Pencil responsiveness

How quickly does ink appear under the Pencil?

Pending. This will be measured in a later run.

Procedure: [procedures/pencil-latency.md](../../procedures/pencil-latency.md)

### Time to start writing

How long from opening OwlLuna to the first stroke?

Not run this time.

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

Not run this time.

Procedure: [procedures/memory-canvas.md](../../procedures/memory-canvas.md)

### Whiteboard navigation

Does a large whiteboard keep up when I pan and zoom?

Conditions for every row: board: 40,000 pt square whiteboard, dotted, driving: contentOffset and zoomScale set every 1/60 s; pan 3000 pt/s on screen; pinch 0.6 s, objects: 1800 strokes in 6 groups of 300, 4 pictures (1600x1200 JPEG shown 480x360 pt), rounds: 3, route: pan 6,000 pt at 1x, out to 0.15x, pan 17,000 pt, in to 5x, out to 1x and 0.15x, pan back 17,000 pt, in to 1x, window: 834x1194 pt, zoom levels: first 1x to 2.5x and back four times at the start; then 1x, 0.15x, 5x, 1x, 0.15x, 1x each round

| Measure | Median | Range | p95 | n |
|---|---|---|---|---|
| Longest main-thread block in each pan | 3.8 ms | 3.1 to 4.4 ms |  | 9 |
| Longest main-thread block in each pinch, its end included | 2,289 ms | 687 to 2,640 ms | 2,575 ms | 23 |
| Time the end of a pinch holds the main thread while the board is laid out at the new scale | 5.0 ms | 2.1 to 20 ms | 20 ms | 23 |
| From the end of a pinch in until the board's canvas has drawn what it shows at the new scale | 25 ms | 24 to 52 ms |  | 10 |
| From the end of a pinch out until the board's canvas has drawn what it shows at the new scale | 1,354 ms | 249 to 2,316 ms |  | 13 |

| Check | Passed |
|---|---|
| The ink in the middle of the screen settled within 3 s of each pinch ending, so it could be timed | 23 of 23 |
| After each pinch, and back at the start, the canvas shows at least 90% of the ink PencilKit draws for that part of the board | 26 of 26 |
| The board comes back to the starting point at 1x | 3 of 3 |
| Every stroke is still there with the same points, in the document and on the canvas | 3 of 3 |
| Every picture is shown, drawn, and at its saved centre and size | 3 of 3 |
| The screen at the start point looks as it did before the round (under 0.5% of pixels differ) | 3 of 3 |

Procedure: [procedures/whiteboard.md](../../procedures/whiteboard.md)

### PDF handling and document management

How quickly can I bring in, mark up and export a PDF, and does the export come out right?

Not run this time.

Procedure: [procedures/pdf.md](../../procedures/pdf.md)

## Saving, recovery and sync

### Saving and recovery

Do my notes survive a save that is cut short?

Not run this time.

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
