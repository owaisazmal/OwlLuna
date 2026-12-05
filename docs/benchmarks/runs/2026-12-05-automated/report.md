# Benchmark run 2026-12-05-automated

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

Not run this time.

Procedure: [procedures/whiteboard.md](../../procedures/whiteboard.md)

### PDF handling and document management

How quickly can I bring in, mark up and export a PDF, and does the export come out right?

Not run this time.

Procedure: [procedures/pdf.md](../../procedures/pdf.md)

## Saving, recovery and sync

### Saving and recovery

Do my notes survive a save that is cut short?

| Measure | Median | Range | n | Conditions |
|---|---|---|---|---|
| Recovered recording length against what was written | 53 ms | 51 to 54 ms | 8 | adopted: 8/8, level: unit (sound file copied while still open, opened in the same process), notices: Recording stopped at 0:01 when OwlLuna quit. What came before is kept. / Recording stopped at 0:02 when OwlLuna quit. What came before is kept. / Recording stopped at 0:03 when OwlLuna quit. What came before is kept., seconds: 2 to 4 |
| Save of 5 edited pages, small notebook | 29 ms | 22 to 40 ms | 10 | editedPages: 5, fileCache: warm, same process, inkBytesPerPage: 165367, pages: 10, strokesAddedPerPage: 20, strokesPerPage: 150+ |
| Reopen until the first page's ink is loaded, small notebook | 3.4 ms | 3.2 to 4.1 ms | 10 | editedPages: 5, fileCache: warm, same process, inkBytesPerPage: 165367, pages: 10, strokesAddedPerPage: 20, strokesPerPage: 150+ |
| Reopen until every page's ink is loaded, small notebook | 15 ms | 13 to 16 ms | 10 | editedPages: 5, fileCache: warm, same process, inkBytesPerPage: 165367, pages: 10, strokesAddedPerPage: 20, strokesPerPage: 150+ |
| Save of 5 edited pages, heavy notebook | 63 ms | 56 to 71 ms | 10 | editedPages: 5, fileCache: warm, same process, inkBytesPerPage: 328523, pages: 100, strokesAddedPerPage: 20, strokesPerPage: 500+ |
| Reopen until the first page's ink is loaded, heavy notebook | 12 ms | 12 to 13 ms | 10 | editedPages: 5, fileCache: warm, same process, inkBytesPerPage: 328523, pages: 100, strokesAddedPerPage: 20, strokesPerPage: 500+ |
| Reopen until every page's ink is loaded, heavy notebook | 218 ms | 213 to 230 ms | 10 | editedPages: 5, fileCache: warm, same process, inkBytesPerPage: 328523, pages: 100, strokesAddedPerPage: 20, strokesPerPage: 500+ |
| Launch after the kill until the notebook's pages are loaded | 8,356 ms | 8,292 to 8,419 ms | 2 | level: ui, XCUITest polling, point: after-first-ink |
| Launch after the kill until the notebook's pages are loaded | 8,225 ms | 8,149 to 8,301 ms | 2 | level: ui, XCUITest polling, point: before-ink |
| Launch after the kill until the notebook's pages are loaded | 8,130 ms | 7,976 to 8,285 ms | 2 | level: ui, XCUITest polling, point: before-manifest |
| Launch after the kill until the notebook's pages are loaded | 8,716 ms | 8,415 to 9,017 ms | 2 | level: ui, XCUITest polling, point: after-manifest |
| Launch after the kill until the notebook's pages are loaded | 8,209 ms | 8,057 to 8,362 ms | 2 | level: ui, XCUITest polling, point: after-manifest-backup |
| Back tapped until the editor has gone, saving 3 edited pages | 2,558 ms | 1,779 to 2,588 ms | 3 | level: ui, XCUITest polling, notebook: 3 ruled Letter pages, one stroke on each |
| The close's save, timed in the app | 4.7 ms | 4.3 to 5.2 ms | 3 | level: ui, XCUITest polling, notebook: 3 ruled Letter pages, one stroke on each |
| Notebook tapped until its first page shows, same launch | 2,498 ms | 2,488 to 2,530 ms | 3 | level: ui, XCUITest polling, notebook: 3 ruled Letter pages, one stroke on each |
| Notebook tapped until its first page shows, after a relaunch | 2,625 ms | 2,573 to 2,707 ms | 3 | level: ui, XCUITest polling, notebook: 3 ruled Letter pages, one stroke on each |

| Check | Passed | Conditions |
|---|---|---|
| Recording cut off before Stop, then reopened | 8 of 8 | adopted: 8/8, level: unit (sound file copied while still open, opened in the same process), notices: Recording stopped at 0:01 when OwlLuna quit. What came before is kept. / Recording stopped at 0:02 when OwlLuna quit. What came before is kept. / Recording stopped at 0:03 when OwlLuna quit. What came before is kept., seconds: 2 to 4 |
| Saved edits found on reopening, small notebook | 10 of 10 | editedPages: 5, fileCache: warm, same process, inkBytesPerPage: 165367, pages: 10, strokesAddedPerPage: 20, strokesPerPage: 150+ |
| Saved edits found on reopening, heavy notebook | 10 of 10 | editedPages: 5, fileCache: warm, same process, inkBytesPerPage: 328523, pages: 100, strokesAddedPerPage: 20, strokesPerPage: 500+ |
| Save cut short at before-ink, unit level | 20 of 20 | inkAddedKept: 0/60, level: unit (files copied at the point, opened in the same process), newPageKept: 0/20, newPageRecoveredAtEnd: 0/20, notices: , pageClearedKept: 0/20, pending: ink added on 3 pages, 1 page cleared, a new page with ink, a picture, a new title, pictureKept: 0/20, recoveredPaperDiffers: 0/20, titleKept: 0/20 |
| Save cut short at after-first-ink, unit level | 20 of 20 | inkAddedKept: 14/60, level: unit (files copied at the point, opened in the same process), newPageKept: 2/20, newPageRecoveredAtEnd: 2/20, notices: Recovered 1 page written just before the app last quit. It's at the end., pageClearedKept: 4/20, pending: ink added on 3 pages, 1 page cleared, a new page with ink, a picture, a new title, pictureKept: 0/20, recoveredPaperDiffers: 0/20, titleKept: 0/20 |
| Save cut short at before-manifest, unit level | 20 of 20 | inkAddedKept: 60/60, level: unit (files copied at the point, opened in the same process), newPageKept: 20/20, newPageRecoveredAtEnd: 20/20, notices: Recovered 1 page written just before the app last quit. It's at the end., pageClearedKept: 20/20, pending: ink added on 3 pages, 1 page cleared, a new page with ink, a picture, a new title, pictureKept: 0/20, recoveredPaperDiffers: 0/20, titleKept: 0/20 |
| Save cut short at after-manifest-backup, unit level | 20 of 20 | inkAddedKept: 60/60, level: unit (files copied at the point, opened in the same process), newPageKept: 20/20, newPageRecoveredAtEnd: 20/20, notices: Recovered 1 page written just before the app last quit. It's at the end., pageClearedKept: 20/20, pending: ink added on 3 pages, 1 page cleared, a new page with ink, a picture, a new title, pictureKept: 0/20, recoveredPaperDiffers: 0/20, titleKept: 0/20 |
| Save cut short at after-manifest, unit level | 20 of 20 | inkAddedKept: 60/60, level: unit (files copied at the point, opened in the same process), newPageKept: 20/20, newPageRecoveredAtEnd: 0/20, notices: , pageClearedKept: 20/20, pending: ink added on 3 pages, 1 page cleared, a new page with ink, a picture, a new title, pictureKept: 20/20, recoveredPaperDiffers: 0/20, titleKept: 20/20 |
| Save killed at after-first-ink, then launched again | 2 of 2 | confirmed: one stroke on pages 1 and 2 of 3, saved on going to the background, level: ui (SIGKILL in the background save, app launched again), newPageKept: 0/2, pending: a second stroke on pages 1 and 2, a new page 4 with a stroke, pendingInkKept: 2/4, recoveryMessageShown: 0/2, userSaw: no message |
| Save killed at before-ink, then launched again | 2 of 2 | confirmed: one stroke on pages 1 and 2 of 3, saved on going to the background, level: ui (SIGKILL in the background save, app launched again), newPageKept: 0/2, pending: a second stroke on pages 1 and 2, a new page 4 with a stroke, pendingInkKept: 0/4, recoveryMessageShown: 0/2, userSaw: no message |
| Save killed at before-manifest, then launched again | 2 of 2 | confirmed: one stroke on pages 1 and 2 of 3, saved on going to the background, level: ui (SIGKILL in the background save, app launched again), newPageKept: 2/2, pending: a second stroke on pages 1 and 2, a new page 4 with a stroke, pendingInkKept: 4/4, recoveryMessageShown: 2/2, userSaw: Recovered 1 page written just before the app last quit. It's at the end. |
| Save killed at after-manifest, then launched again | 2 of 2 | confirmed: one stroke on pages 1 and 2 of 3, saved on going to the background, level: ui (SIGKILL in the background save, app launched again), newPageKept: 2/2, pending: a second stroke on pages 1 and 2, a new page 4 with a stroke, pendingInkKept: 4/4, recoveryMessageShown: 0/2, userSaw: no message |
| Save killed at after-manifest-backup, then launched again | 2 of 2 | confirmed: one stroke on pages 1 and 2 of 3, saved on going to the background, level: ui (SIGKILL in the background save, app launched again), newPageKept: 2/2, pending: a second stroke on pages 1 and 2, a new page 4 with a stroke, pendingInkKept: 4/4, recoveryMessageShown: 2/2, userSaw: Recovered 1 page written just before the app last quit. It's at the end. |
| Ink saved on closing is there on reopening, in the same launch and after a relaunch | 3 of 3 | level: ui, XCUITest polling, notebook: 3 ruled Letter pages, one stroke on each |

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
