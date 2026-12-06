# Benchmark run 2026-12-05-automated-3

- Date: 2026-12-05
- OwlLuna version: 1.0
- Build: 9
- Commit: 293562e (with uncommitted changes)
- Configuration: Debug
- Suite runs: 1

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
| Cold launch: process start to the app delegate's didFinishLaunching, the part before the app's own code runs | 2,437 ms | 2,430 to 2,448 ms | 5 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch: process start to the first frame of the library or editor | 4,940 ms | 4,827 to 5,072 ms | 5 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch: process start to the reopened page's ink on screen, ready to write on | 5,882 ms | 5,718 to 5,957 ms | 5 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch: the app's own code starting to the first frame of the library or editor, leaving out the time before it | 2,510 ms | 2,381 to 2,635 ms | 5 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch: the app's own code starting to the reopened page's ink on screen, leaving out the time before it | 3,445 ms | 3,288 to 3,520 ms | 5 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch, within the app's own time: the window and root view are built and the app's models are made | 672 ms | 669 to 674 ms | 5 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch, within the app's own time: the library index is brought up to date with the notebooks on disk | 1,117 ms | 1,111 to 1,141 ms | 5 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch, within the app's own time: the journal, smart shelves, writing activity and flashcards are loaded | 553 ms | 506 to 583 ms | 5 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch, within the app's own time: the last open notebook is found and its editor is asked for | 65 ms | 51 to 77 ms | 5 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch, within the app's own time: the editor is put on screen | 132 ms | 123 to 134 ms | 5 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch, within the app's own time: the notebook's manifest is read | 73 ms | 63 to 80 ms | 5 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch, within the app's own time: the editor and page stack are built and page 1's ink file is read | 743 ms | 659 to 762 ms | 5 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch, within the app's own time: page 1's ink is drawn on screen | 85 ms | 77 to 127 ms | 5 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch: the first stroke's end to the stroke in the page's ink file on disk | 1,232 ms | 1,105 to 1,237 ms | 5 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch: ready to write plus stroke end to saved, leaving out the wait for the touch and the drag | 7,111 ms | 6,823 to 7,189 ms | 5 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Return to the app: the move to the foreground to the first frame, already able to take ink | 180 ms | 178 to 190 ms | 5 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Return to the app: the first stroke's end to the stroke in the page's ink file on disk | 1,237 ms | 1,230 to 1,305 ms | 5 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Return to the app: first frame plus stroke end to saved | 1,420 ms | 1,411 to 1,483 ms | 5 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch: process start to the app delegate's didFinishLaunching, the part before the app's own code runs | 2,445 ms | 2,438 to 2,466 ms | 5 | notebook: 3 pages of 50 strokes |
| Cold launch: process start to the first frame of the library or editor | 5,041 ms | 4,725 to 5,065 ms | 5 | notebook: 3 pages of 50 strokes |
| Cold launch: process start to the reopened page's ink on screen, ready to write on | 5,804 ms | 5,770 to 5,836 ms | 5 | notebook: 3 pages of 50 strokes |
| Cold launch: the app's own code starting to the first frame of the library or editor, leaving out the time before it | 2,578 ms | 2,283 to 2,609 ms | 5 | notebook: 3 pages of 50 strokes |
| Cold launch: the app's own code starting to the reopened page's ink on screen, leaving out the time before it | 3,359 ms | 3,333 to 3,380 ms | 5 | notebook: 3 pages of 50 strokes |
| Cold launch, within the app's own time: the window and root view are built and the app's models are made | 668 ms | 653 to 671 ms | 5 | notebook: 3 pages of 50 strokes |
| Cold launch, within the app's own time: the library index is brought up to date with the notebooks on disk | 1,141 ms | 1,114 to 1,181 ms | 5 | notebook: 3 pages of 50 strokes |
| Cold launch, within the app's own time: the journal, smart shelves, writing activity and flashcards are loaded | 526 ms | 418 to 534 ms | 5 | notebook: 3 pages of 50 strokes |
| Cold launch, within the app's own time: the last open notebook is found and its editor is asked for | 64 ms | 49 to 85 ms | 5 | notebook: 3 pages of 50 strokes |
| Cold launch, within the app's own time: the editor is put on screen | 133 ms | 125 to 136 ms | 5 | notebook: 3 pages of 50 strokes |
| Cold launch, within the app's own time: the notebook's manifest is read | 69 ms | 62 to 87 ms | 5 | notebook: 3 pages of 50 strokes |
| Cold launch, within the app's own time: the editor and page stack are built and page 1's ink file is read | 747 ms | 733 to 769 ms | 5 | notebook: 3 pages of 50 strokes |
| Cold launch, within the app's own time: page 1's ink is drawn on screen | 32 ms | 25 to 36 ms | 5 | notebook: 3 pages of 50 strokes |
| Cold launch: the first stroke's end to the stroke in the page's ink file on disk | 976 ms | 933 to 1,005 ms | 5 | notebook: 3 pages of 50 strokes |
| Cold launch: ready to write plus stroke end to saved, leaving out the wait for the touch and the drag | 6,777 ms | 6,737 to 6,833 ms | 5 | notebook: 3 pages of 50 strokes |
| Return to the app: the move to the foreground to the first frame, already able to take ink | 181 ms | 174 to 184 ms | 5 | notebook: 3 pages of 50 strokes |
| Return to the app: the first stroke's end to the stroke in the page's ink file on disk | 1,329 ms | 1,237 to 1,336 ms | 5 | notebook: 3 pages of 50 strokes |
| Return to the app: first frame plus stroke end to saved | 1,504 ms | 1,421 to 1,515 ms | 5 | notebook: 3 pages of 50 strokes |

| Check | Passed | Conditions |
|---|---|---|
| The first stroke after a cold launch is in the page's saved ink | 5 of 5 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| The first stroke after a return is in the page's saved ink | 5 of 5 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| The first stroke after a cold launch is in the page's saved ink | 5 of 5 | notebook: 3 pages of 50 strokes |
| The first stroke after a return is in the page's saved ink | 5 of 5 | notebook: 3 pages of 50 strokes |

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
| Longest main-thread block in each pan | 3.7 ms | 3.4 to 5.0 ms |  | 9 |
| Longest main-thread block in each pinch, its end included | 5.4 ms | 4.3 to 14 ms | 14 ms | 23 |
| Time the end of a pinch holds the main thread while the board is laid out at the new scale | 2.5 ms | 2.1 to 3.6 ms | 3.5 ms | 23 |
| From the end of a pinch in until the board's canvas has drawn what it shows at the new scale | 25 ms | 23 to 58 ms |  | 10 |
| From the end of a pinch out until the board's canvas has drawn what it shows at the new scale | 34 ms | 31 to 362 ms |  | 13 |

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

Conditions for every row: restoreInto: empty storage root, same process, thumbnails: left out by design, made again when needed

| Measure | Median | Range | n | Conditions |
|---|---|---|---|---|
| Backup file size | 14 MB |  | 5 | librarySizeMB: 26.82, notebooks: 3, pages: 164, pdfPages: 40, pictures: 2, recordings: 1 (60 s, with transcript) |
| Library on disk, thumbnails left out | 27 MB |  | 1 | librarySizeMB: 26.82, notebooks: 3, pages: 164, pdfPages: 40, pictures: 2, recordings: 1 (60 s, with transcript) |
| Back up the library (save open notebooks, archive, read back) | 55 ms | 52 to 61 ms | 5 | librarySizeMB: 26.82, notebooks: 3, pages: 164, pdfPages: 40, pictures: 2, recordings: 1 (60 s, with transcript) |
| Restore into an empty library (unpack, move in, index) | 87 ms | 87 to 105 ms | 5 | librarySizeMB: 26.82, notebooks: 3, pages: 164, pdfPages: 40, pictures: 2, recordings: 1 (60 s, with transcript) |
| Memory added while backing up | 0.34 MB | 0.34 to 22 MB | 5 | footprintAtStartMB: 45 to 47, librarySizeMB: 26.82, measure: phys_footprint of the test process, sampled every 20 ms, highest above where the call started, notebooks: 3, pages: 164, pdfPages: 40, pictures: 2, recordings: 1 (60 s, with transcript) |
| Memory added while restoring | 0.45 MB | 0.38 to 0.95 MB | 5 | footprintAtStartMB: 45 to 47, librarySizeMB: 26.82, measure: phys_footprint of the test process, sampled every 20 ms, highest above where the call started, notebooks: 3, pages: 164, pdfPages: 40, pictures: 2, recordings: 1 (60 s, with transcript) |
| Backup file size, semester library | 1,062 MB |  | 3 | folders: 6, one a course, handwritingPages: 480 (60 to 100 a notebook, 120 to 250 strokes a page), librarySizeMB: 1095, notebooks: 10: 6 lecture notebooks and 4 PDF textbooks with notes, pages: 1380, pdfPages: 900 (4 PDFs of 150 to 300 pages, a figure on each page, ink on 13 pages of each), pictures: 24, about 3 MB each, recordings: 11, 10.7 h in all, each with a transcript |
| Library on disk, thumbnails left out, semester library | 1,095 MB |  | 1 | folders: 6, one a course, handwritingPages: 480 (60 to 100 a notebook, 120 to 250 strokes a page), librarySizeMB: 1095, notebooks: 10: 6 lecture notebooks and 4 PDF textbooks with notes, pages: 1380, pdfPages: 900 (4 PDFs of 150 to 300 pages, a figure on each page, ink on 13 pages of each), pictures: 24, about 3 MB each, recordings: 11, 10.7 h in all, each with a transcript |
| Back up the library (save open notebooks, archive, read back), semester library | 1,066 ms | 1,037 to 1,307 ms | 3 | folders: 6, one a course, handwritingPages: 480 (60 to 100 a notebook, 120 to 250 strokes a page), librarySizeMB: 1095, notebooks: 10: 6 lecture notebooks and 4 PDF textbooks with notes, pages: 1380, pdfPages: 900 (4 PDFs of 150 to 300 pages, a figure on each page, ink on 13 pages of each), pictures: 24, about 3 MB each, recordings: 11, 10.7 h in all, each with a transcript |
| Restore into an empty library (unpack, move in, index), semester library | 1,584 ms | 1,362 to 1,854 ms | 3 | folders: 6, one a course, handwritingPages: 480 (60 to 100 a notebook, 120 to 250 strokes a page), librarySizeMB: 1095, notebooks: 10: 6 lecture notebooks and 4 PDF textbooks with notes, pages: 1380, pdfPages: 900 (4 PDFs of 150 to 300 pages, a figure on each page, ink on 13 pages of each), pictures: 24, about 3 MB each, recordings: 11, 10.7 h in all, each with a transcript |
| Memory added while backing up, semester library | 0.33 MB | 0.23 to 0.33 MB | 3 | folders: 6, one a course, footprintAtStartMB: 53 to 59, handwritingPages: 480 (60 to 100 a notebook, 120 to 250 strokes a page), librarySizeMB: 1095, measure: phys_footprint of the test process, sampled every 20 ms, highest above where the call started, notebooks: 10: 6 lecture notebooks and 4 PDF textbooks with notes, pages: 1380, pdfPages: 900 (4 PDFs of 150 to 300 pages, a figure on each page, ink on 13 pages of each), pictures: 24, about 3 MB each, recordings: 11, 10.7 h in all, each with a transcript |
| Memory added while restoring, semester library | 3.0 MB | 3.0 to 16 MB | 3 | folders: 6, one a course, footprintAtStartMB: 53 to 59, handwritingPages: 480 (60 to 100 a notebook, 120 to 250 strokes a page), librarySizeMB: 1095, measure: phys_footprint of the test process, sampled every 20 ms, highest above where the call started, notebooks: 10: 6 lecture notebooks and 4 PDF textbooks with notes, pages: 1380, pdfPages: 900 (4 PDFs of 150 to 300 pages, a figure on each page, ink on 13 pages of each), pictures: 24, about 3 MB each, recordings: 11, 10.7 h in all, each with a transcript |

| Check | Passed | Conditions |
|---|---|---|
| Notebook, page and folder counts match | 5 of 5 | librarySizeMB: 26.82, notebooks: 3, pages: 164, pdfPages: 40, pictures: 2, recordings: 1 (60 s, with transcript) |
| Page order matches | 5 of 5 | librarySizeMB: 26.82, notebooks: 3, pages: 164, pdfPages: 40, pictures: 2, recordings: 1 (60 s, with transcript) |
| Ink files byte for byte and stroke data equal | 5 of 5 | librarySizeMB: 26.82, notebooks: 3, pages: 164, pdfPages: 40, pictures: 2, recordings: 1 (60 s, with transcript) |
| Pictures byte for byte, still decode at their size | 5 of 5 | librarySizeMB: 26.82, notebooks: 3, pages: 164, pdfPages: 40, pictures: 2, recordings: 1 (60 s, with transcript) |
| PDF byte for byte, same page count and text | 5 of 5 | librarySizeMB: 26.82, notebooks: 3, pages: 164, pdfPages: 40, pictures: 2, recordings: 1 (60 s, with transcript) |
| Audio byte for byte, same duration, still plays | 5 of 5 | librarySizeMB: 26.82, notebooks: 3, pages: 164, pdfPages: 40, pictures: 2, recordings: 1 (60 s, with transcript) |
| Transcripts equal and searchable | 5 of 5 | librarySizeMB: 26.82, notebooks: 3, pages: 164, pdfPages: 40, pictures: 2, recordings: 1 (60 s, with transcript) |
| Recognised text kept | 5 of 5 | librarySizeMB: 26.82, notebooks: 3, pages: 164, pdfPages: 40, pictures: 2, recordings: 1 (60 s, with transcript) |
| Every restored notebook opens with no notice and every page reads | 5 of 5 | librarySizeMB: 26.82, notebooks: 3, pages: 164, pdfPages: 40, pictures: 2, recordings: 1 (60 s, with transcript) |
| Notebook, page and folder counts match, semester library | 3 of 3 | folders: 6, one a course, handwritingPages: 480 (60 to 100 a notebook, 120 to 250 strokes a page), librarySizeMB: 1095, notebooks: 10: 6 lecture notebooks and 4 PDF textbooks with notes, pages: 1380, pdfPages: 900 (4 PDFs of 150 to 300 pages, a figure on each page, ink on 13 pages of each), pictures: 24, about 3 MB each, recordings: 11, 10.7 h in all, each with a transcript |
| Page order matches, semester library | 3 of 3 | folders: 6, one a course, handwritingPages: 480 (60 to 100 a notebook, 120 to 250 strokes a page), librarySizeMB: 1095, notebooks: 10: 6 lecture notebooks and 4 PDF textbooks with notes, pages: 1380, pdfPages: 900 (4 PDFs of 150 to 300 pages, a figure on each page, ink on 13 pages of each), pictures: 24, about 3 MB each, recordings: 11, 10.7 h in all, each with a transcript |
| Ink files byte for byte and stroke data equal, semester library | 3 of 3 | folders: 6, one a course, handwritingPages: 480 (60 to 100 a notebook, 120 to 250 strokes a page), librarySizeMB: 1095, notebooks: 10: 6 lecture notebooks and 4 PDF textbooks with notes, pages: 1380, pdfPages: 900 (4 PDFs of 150 to 300 pages, a figure on each page, ink on 13 pages of each), pictures: 24, about 3 MB each, recordings: 11, 10.7 h in all, each with a transcript |
| Pictures byte for byte, still decode at their size, semester library | 3 of 3 | folders: 6, one a course, handwritingPages: 480 (60 to 100 a notebook, 120 to 250 strokes a page), librarySizeMB: 1095, notebooks: 10: 6 lecture notebooks and 4 PDF textbooks with notes, pages: 1380, pdfPages: 900 (4 PDFs of 150 to 300 pages, a figure on each page, ink on 13 pages of each), pictures: 24, about 3 MB each, recordings: 11, 10.7 h in all, each with a transcript |
| PDF byte for byte, same page count and text, semester library | 3 of 3 | folders: 6, one a course, handwritingPages: 480 (60 to 100 a notebook, 120 to 250 strokes a page), librarySizeMB: 1095, notebooks: 10: 6 lecture notebooks and 4 PDF textbooks with notes, pages: 1380, pdfPages: 900 (4 PDFs of 150 to 300 pages, a figure on each page, ink on 13 pages of each), pictures: 24, about 3 MB each, recordings: 11, 10.7 h in all, each with a transcript |
| Audio byte for byte, same duration, still plays, semester library | 3 of 3 | folders: 6, one a course, handwritingPages: 480 (60 to 100 a notebook, 120 to 250 strokes a page), librarySizeMB: 1095, notebooks: 10: 6 lecture notebooks and 4 PDF textbooks with notes, pages: 1380, pdfPages: 900 (4 PDFs of 150 to 300 pages, a figure on each page, ink on 13 pages of each), pictures: 24, about 3 MB each, recordings: 11, 10.7 h in all, each with a transcript |
| Transcripts equal and searchable, semester library | 3 of 3 | folders: 6, one a course, handwritingPages: 480 (60 to 100 a notebook, 120 to 250 strokes a page), librarySizeMB: 1095, notebooks: 10: 6 lecture notebooks and 4 PDF textbooks with notes, pages: 1380, pdfPages: 900 (4 PDFs of 150 to 300 pages, a figure on each page, ink on 13 pages of each), pictures: 24, about 3 MB each, recordings: 11, 10.7 h in all, each with a transcript |
| Recognised text kept, semester library | 3 of 3 | folders: 6, one a course, handwritingPages: 480 (60 to 100 a notebook, 120 to 250 strokes a page), librarySizeMB: 1095, notebooks: 10: 6 lecture notebooks and 4 PDF textbooks with notes, pages: 1380, pdfPages: 900 (4 PDFs of 150 to 300 pages, a figure on each page, ink on 13 pages of each), pictures: 24, about 3 MB each, recordings: 11, 10.7 h in all, each with a transcript |
| Every restored notebook opens with no notice and every page reads, semester library | 3 of 3 | folders: 6, one a course, handwritingPages: 480 (60 to 100 a notebook, 120 to 250 strokes a page), librarySizeMB: 1095, notebooks: 10: 6 lecture notebooks and 4 PDF textbooks with notes, pages: 1380, pdfPages: 900 (4 PDFs of 150 to 300 pages, a figure on each page, ink on 13 pages of each), pictures: 24, about 3 MB each, recordings: 11, 10.7 h in all, each with a transcript |

Procedure: [procedures/backup-restore.md](../../procedures/backup-restore.md)

### Write Together

How quickly does ink reach someone writing with me?

Pending. Write Together isn't built yet, so it will be measured once it is.

Procedure: [procedures/write-together.md](../../procedures/write-together.md)
