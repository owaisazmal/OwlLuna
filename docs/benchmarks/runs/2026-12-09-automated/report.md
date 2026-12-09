# Benchmark run 2026-12-09-automated

- Date: 2026-12-09
- OwlLuna version: 1.0
- Build: 9
- Commit: fc7159a (with uncommitted changes)
- Configuration: Debug
- Suite runs: 3

## Handwriting and everyday use

### Apple Pencil responsiveness

How quickly does ink appear under the Pencil?

Pending. This will be measured in a later run.

Procedure: [procedures/pencil-latency.md](../../procedures/pencil-latency.md)

### Time to start writing

How long from opening OwlLuna to the first stroke?

Conditions for every row: cold launch: terminated from the background, launched again; the notebook reopens by itself, input: finger, -drawingInput anyInput, return: Home Screen for 2 s, then back to the app, runs: 5, stroke: one XCUITest drag on page 1

| Measure | Median | Range | n | Conditions |
|---|---|---|---|---|
| Cold launch: process start to the app delegate's didFinishLaunching, the part before the app's own code runs | 2,440 ms | 2,420 to 2,457 ms | 15 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch: process start to the first frame of the library or editor | 3,591 ms | 2,951 to 3,704 ms | 15 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch: process start to the reopened page's ink on screen, ready to write on | 4,605 ms | 4,553 to 4,672 ms | 15 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch: the app's own code starting to the first frame of the library or editor, leaving out the time before it | 1,156 ms | 510 to 1,273 ms | 15 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch: the app's own code starting to the reopened page's ink on screen, leaving out the time before it | 2,175 ms | 2,112 to 2,219 ms | 15 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch, within the app's own time: the window and root view are built and the app's models are made | 284 ms | 275 to 287 ms | 15 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch, within the app's own time: the library index is brought up to date with the notebooks on disk | 282 ms | 267 to 299 ms | 15 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch, within the app's own time: the journal, smart shelves, writing activity and flashcards are loaded | 142 ms | 123 to 165 ms | 15 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch, within the app's own time: the last open notebook is found and its editor is asked for | 165 ms | 65 to 184 ms | 15 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch, within the app's own time: the editor is put on screen | 122 ms | 85 to 186 ms | 15 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch, within the app's own time: the notebook's manifest is read | 181 ms | 72 to 268 ms | 15 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch, within the app's own time: the editor and page stack are built and page 1's ink file is read | 750 ms | 670 to 827 ms | 15 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch, within the app's own time: page 1's ink is drawn on screen | 254 ms | 222 to 318 ms | 15 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch: the first stroke's end to the stroke in the page's ink file on disk | 1,051 ms | 982 to 1,271 ms | 15 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch: ready to write plus stroke end to saved, leaving out the wait for the touch and the drag | 5,666 ms | 5,586 to 5,847 ms | 15 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Return to the app: the move to the foreground to the first frame, already able to take ink | 101 ms | 99 to 114 ms | 15 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Return to the app: the first stroke's end to the stroke in the page's ink file on disk | 1,230 ms | 1,224 to 1,271 ms | 15 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Return to the app: first frame plus stroke end to saved | 1,335 ms | 1,323 to 1,373 ms | 15 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch: process start to the app delegate's didFinishLaunching, the part before the app's own code runs | 2,434 ms | 2,412 to 2,471 ms | 15 | notebook: 3 pages of 50 strokes |
| Cold launch: process start to the first frame of the library or editor | 3,346 ms | 3,105 to 3,458 ms | 15 | notebook: 3 pages of 50 strokes |
| Cold launch: process start to the reopened page's ink on screen, ready to write on | 4,579 ms | 4,465 to 4,611 ms | 15 | notebook: 3 pages of 50 strokes |
| Cold launch: the app's own code starting to the first frame of the library or editor, leaving out the time before it | 907 ms | 671 to 1,024 ms | 15 | notebook: 3 pages of 50 strokes |
| Cold launch: the app's own code starting to the reopened page's ink on screen, leaving out the time before it | 2,140 ms | 2,053 to 2,176 ms | 15 | notebook: 3 pages of 50 strokes |
| Cold launch, within the app's own time: the window and root view are built and the app's models are made | 281 ms | 279 to 295 ms | 15 | notebook: 3 pages of 50 strokes |
| Cold launch, within the app's own time: the library index is brought up to date with the notebooks on disk | 114 ms | 103 to 121 ms | 15 | notebook: 3 pages of 50 strokes |
| Cold launch, within the app's own time: the journal, smart shelves, writing activity and flashcards are loaded | 160 ms | 144 to 175 ms | 15 | notebook: 3 pages of 50 strokes |
| Cold launch, within the app's own time: the last open notebook is found and its editor is asked for | 222 ms | 201 to 241 ms | 15 | notebook: 3 pages of 50 strokes |
| Cold launch, within the app's own time: the editor is put on screen | 108 ms | 85 to 134 ms | 15 | notebook: 3 pages of 50 strokes |
| Cold launch, within the app's own time: the notebook's manifest is read | 218 ms | 146 to 298 ms | 15 | notebook: 3 pages of 50 strokes |
| Cold launch, within the app's own time: the editor and page stack are built and page 1's ink file is read | 760 ms | 726 to 844 ms | 15 | notebook: 3 pages of 50 strokes |
| Cold launch, within the app's own time: page 1's ink is drawn on screen | 259 ms | 231 to 290 ms | 15 | notebook: 3 pages of 50 strokes |
| Cold launch: the first stroke's end to the stroke in the page's ink file on disk | 969 ms | 878 to 1,054 ms | 15 | notebook: 3 pages of 50 strokes |
| Cold launch: ready to write plus stroke end to saved, leaving out the wait for the touch and the drag | 5,545 ms | 5,441 to 5,664 ms | 15 | notebook: 3 pages of 50 strokes |
| Return to the app: the move to the foreground to the first frame, already able to take ink | 98 ms | 97 to 108 ms | 15 | notebook: 3 pages of 50 strokes |
| Return to the app: the first stroke's end to the stroke in the page's ink file on disk | 1,241 ms | 1,211 to 1,282 ms | 15 | notebook: 3 pages of 50 strokes |
| Return to the app: first frame plus stroke end to saved | 1,339 ms | 1,317 to 1,381 ms | 15 | notebook: 3 pages of 50 strokes |

| Check | Passed | Conditions |
|---|---|---|
| The first stroke after a cold launch is in the page's saved ink | 15 of 15 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| The first stroke after a return is in the page's saved ink | 15 of 15 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| The first stroke after a cold launch is in the page's saved ink | 15 of 15 | notebook: 3 pages of 50 strokes |
| The first stroke after a return is in the page's saved ink | 15 of 15 | notebook: 3 pages of 50 strokes |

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

Not run this time.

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
