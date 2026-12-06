# Benchmark run 2026-12-05-automated-4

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
| Save of 5 edited pages, small notebook | 33 ms | 27 to 55 ms | 10 | editedPages: 5, fileCache: warm, same process, inkBytesPerPage: 165367, pages: 10, strokesAddedPerPage: 20, strokesPerPage: 150+ |
| Reopen until the first page's ink is loaded, small notebook | 3.7 ms | 3.2 to 4.5 ms | 10 | editedPages: 5, fileCache: warm, same process, inkBytesPerPage: 165367, pages: 10, strokesAddedPerPage: 20, strokesPerPage: 150+ |
| Reopen until every page's ink is loaded, small notebook | 15 ms | 13 to 21 ms | 10 | editedPages: 5, fileCache: warm, same process, inkBytesPerPage: 165367, pages: 10, strokesAddedPerPage: 20, strokesPerPage: 150+ |
| Save of 5 edited pages, heavy notebook | 67 ms | 60 to 73 ms | 10 | editedPages: 5, fileCache: warm, same process, inkBytesPerPage: 328523, pages: 100, strokesAddedPerPage: 20, strokesPerPage: 500+ |
| Reopen until the first page's ink is loaded, heavy notebook | 13 ms | 13 to 14 ms | 10 | editedPages: 5, fileCache: warm, same process, inkBytesPerPage: 328523, pages: 100, strokesAddedPerPage: 20, strokesPerPage: 500+ |
| Reopen until every page's ink is loaded, heavy notebook | 237 ms | 226 to 259 ms | 10 | editedPages: 5, fileCache: warm, same process, inkBytesPerPage: 328523, pages: 100, strokesAddedPerPage: 20, strokesPerPage: 500+ |
| Process start after the kill until the notebook's pages are loaded | 6,376 ms | 5,976 to 6,777 ms | 2 | counted: launches where the app opened the notebook it had open itself, level: ui, openedByApp: 2/2, point: after-first-ink, start: the kernel's start time of the launched process, stop: every page of the notebook is loaded, timer: in the app |
| Process start after the kill until the notebook's pages are loaded | 5,920 ms | 5,907 to 5,932 ms | 2 | counted: launches where the app opened the notebook it had open itself, level: ui, openedByApp: 2/2, point: before-ink, start: the kernel's start time of the launched process, stop: every page of the notebook is loaded, timer: in the app |
| Process start after the kill until the notebook's pages are loaded | 6,130 ms | 5,935 to 6,324 ms | 2 | counted: launches where the app opened the notebook it had open itself, level: ui, openedByApp: 2/2, point: before-manifest, start: the kernel's start time of the launched process, stop: every page of the notebook is loaded, timer: in the app |
| Process start after the kill until the notebook's pages are loaded | 5,956 ms | 5,922 to 5,989 ms | 2 | counted: launches where the app opened the notebook it had open itself, level: ui, openedByApp: 2/2, point: after-manifest, start: the kernel's start time of the launched process, stop: every page of the notebook is loaded, timer: in the app |
| Process start after the kill until the notebook's pages are loaded | 6,374 ms | 6,367 to 6,380 ms | 2 | counted: launches where the app opened the notebook it had open itself, level: ui, openedByApp: 2/2, point: after-manifest-backup, start: the kernel's start time of the launched process, stop: every page of the notebook is loaded, timer: in the app |
| Back tapped until the editor has gone, saving 3 edited pages | 1,030 ms | 1,028 to 1,030 ms | 3 | level: ui, notebook: 3 ruled Letter pages, one stroke on each, start: Back tapped, stop: the editor's view has left the screen, once the cover has been dismissed, timer: in the app |
| The close's save | 4.7 ms | 4.4 to 4.8 ms | 3 | level: ui, notebook: 3 ruled Letter pages, one stroke on each, start: the save starts, stop: the save has written everything, timer: in the app |
| Notebook tapped until its first page's ink is on screen, same launch | 238 ms | 228 to 239 ms | 3 | level: ui, notebook: 3 ruled Letter pages, one stroke on each, start: the notebook tapped in the library, stop: the first page's ink is on screen, timer: in the app |
| Notebook tapped until its first page's ink is on screen, after a relaunch | 758 ms | 744 to 766 ms | 3 | level: ui, notebook: 3 ruled Letter pages, one stroke on each, start: the notebook tapped in the library, stop: the first page's ink is on screen, timer: in the app |

| Check | Passed | Conditions |
|---|---|---|
| Recording cut off before Stop, then reopened | 8 of 8 | adopted: 8/8, level: unit (sound file copied while still open, opened in the same process), notices: Recording stopped at 0:01 when OwlLuna quit. What came before is kept. / Recording stopped at 0:02 when OwlLuna quit. What came before is kept. / Recording stopped at 0:03 when OwlLuna quit. What came before is kept., seconds: 2 to 4 |
| Saved edits found on reopening, small notebook | 10 of 10 | editedPages: 5, fileCache: warm, same process, inkBytesPerPage: 165367, pages: 10, strokesAddedPerPage: 20, strokesPerPage: 150+ |
| Saved edits found on reopening, heavy notebook | 10 of 10 | editedPages: 5, fileCache: warm, same process, inkBytesPerPage: 328523, pages: 100, strokesAddedPerPage: 20, strokesPerPage: 500+ |
| Save cut short at before-ink, unit level | 20 of 20 | inkAddedKept: 0/60, level: unit (files copied at the point, opened in the same process), newPageKept: 0/20, newPageRecoveredAtEnd: 0/20, notices: , pageClearedKept: 0/20, pending: ink added on 3 pages, 1 page cleared, a new page with ink, a picture, a new title, pictureKept: 0/20, recoveredPaperDiffers: 0/20, titleKept: 0/20 |
| Save cut short at after-first-ink, unit level | 20 of 20 | inkAddedKept: 12/60, level: unit (files copied at the point, opened in the same process), newPageKept: 2/20, newPageRecoveredAtEnd: 2/20, notices: Recovered 1 page written just before the app last quit. It's at the end., pageClearedKept: 6/20, pending: ink added on 3 pages, 1 page cleared, a new page with ink, a picture, a new title, pictureKept: 0/20, recoveredPaperDiffers: 0/20, titleKept: 0/20 |
| Save cut short at before-manifest, unit level | 20 of 20 | inkAddedKept: 60/60, level: unit (files copied at the point, opened in the same process), newPageKept: 20/20, newPageRecoveredAtEnd: 20/20, notices: Recovered 1 page written just before the app last quit. It's at the end., pageClearedKept: 20/20, pending: ink added on 3 pages, 1 page cleared, a new page with ink, a picture, a new title, pictureKept: 0/20, recoveredPaperDiffers: 0/20, titleKept: 0/20 |
| Save cut short at after-manifest-backup, unit level | 20 of 20 | inkAddedKept: 60/60, level: unit (files copied at the point, opened in the same process), newPageKept: 20/20, newPageRecoveredAtEnd: 20/20, notices: Recovered 1 page written just before the app last quit. It's at the end., pageClearedKept: 20/20, pending: ink added on 3 pages, 1 page cleared, a new page with ink, a picture, a new title, pictureKept: 0/20, recoveredPaperDiffers: 0/20, titleKept: 0/20 |
| Save cut short at after-manifest, unit level | 20 of 20 | inkAddedKept: 60/60, level: unit (files copied at the point, opened in the same process), newPageKept: 20/20, newPageRecoveredAtEnd: 0/20, notices: , pageClearedKept: 20/20, pending: ink added on 3 pages, 1 page cleared, a new page with ink, a picture, a new title, pictureKept: 20/20, recoveredPaperDiffers: 0/20, titleKept: 20/20 |
| Save killed at after-first-ink, then launched again | 2 of 2 | confirmed: one stroke on pages 1 and 2 of 3, saved on going to the background, level: ui (SIGKILL in the background save, app launched again), newPageKept: 1/2, pending: a second stroke on pages 1 and 2, a new page 4 with a stroke, pendingInkKept: 1/4, recoveryMessageShown: 1/2, userSaw: Recovered 1 page written just before the app last quit. It's at the end. |
| Save killed at before-ink, then launched again | 2 of 2 | confirmed: one stroke on pages 1 and 2 of 3, saved on going to the background, level: ui (SIGKILL in the background save, app launched again), newPageKept: 0/2, pending: a second stroke on pages 1 and 2, a new page 4 with a stroke, pendingInkKept: 0/4, recoveryMessageShown: 0/2, userSaw: no message |
| Save killed at before-manifest, then launched again | 2 of 2 | confirmed: one stroke on pages 1 and 2 of 3, saved on going to the background, level: ui (SIGKILL in the background save, app launched again), newPageKept: 2/2, pending: a second stroke on pages 1 and 2, a new page 4 with a stroke, pendingInkKept: 4/4, recoveryMessageShown: 2/2, userSaw: Recovered 1 page written just before the app last quit. It's at the end. |
| Save killed at after-manifest, then launched again | 2 of 2 | confirmed: one stroke on pages 1 and 2 of 3, saved on going to the background, level: ui (SIGKILL in the background save, app launched again), newPageKept: 2/2, pending: a second stroke on pages 1 and 2, a new page 4 with a stroke, pendingInkKept: 4/4, recoveryMessageShown: 0/2, userSaw: no message |
| Save killed at after-manifest-backup, then launched again | 2 of 2 | confirmed: one stroke on pages 1 and 2 of 3, saved on going to the background, level: ui (SIGKILL in the background save, app launched again), newPageKept: 2/2, pending: a second stroke on pages 1 and 2, a new page 4 with a stroke, pendingInkKept: 4/4, recoveryMessageShown: 2/2, userSaw: Recovered 1 page written just before the app last quit. It's at the end. |
| Ink saved on closing is there on reopening, in the same launch and after a relaunch | 3 of 3 | level: ui, notebook: 3 ruled Letter pages, one stroke on each |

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
