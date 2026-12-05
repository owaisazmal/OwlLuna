# Benchmark run 2026-12-04-automated

- Date: 2026-12-04
- OwlLuna version: 1.0
- Build: 9
- Commit: ba27ba2 (with uncommitted changes)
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
| Cold launch: process start to the app delegate's didFinishLaunching, the part before the app's own code runs | 2,507 ms | 2,479 to 2,566 ms | 5 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch: process start to the first frame of the library or editor | 5,081 ms | 4,759 to 5,122 ms | 5 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch: process start to the reopened page's ink on screen, ready to write on | 5,947 ms | 5,846 to 5,979 ms | 5 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch: the first stroke's end to the stroke in the page's ink file on disk | 981 ms | 612 to 1,045 ms | 5 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch: ready to write plus stroke end to saved, leaving out the wait for the touch and the drag | 6,918 ms | 6,569 to 6,939 ms | 5 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Return to the app: the move to the foreground to the first frame, already able to take ink | 188 ms | 186 to 190 ms | 5 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Return to the app: the first stroke's end to the stroke in the page's ink file on disk | 1,232 ms | 1,228 to 1,318 ms | 5 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Return to the app: first frame plus stroke end to saved | 1,419 ms | 1,415 to 1,509 ms | 5 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch: process start to the app delegate's didFinishLaunching, the part before the app's own code runs | 2,461 ms | 2,452 to 2,468 ms | 5 | notebook: 3 pages of 50 strokes |
| Cold launch: process start to the first frame of the library or editor | 4,736 ms | 4,643 to 4,806 ms | 5 | notebook: 3 pages of 50 strokes |
| Cold launch: process start to the reopened page's ink on screen, ready to write on | 5,810 ms | 5,757 to 5,849 ms | 5 | notebook: 3 pages of 50 strokes |
| Cold launch: the first stroke's end to the stroke in the page's ink file on disk | 948 ms | 901 to 990 ms | 5 | notebook: 3 pages of 50 strokes |
| Cold launch: ready to write plus stroke end to saved, leaving out the wait for the touch and the drag | 6,750 ms | 6,698 to 6,800 ms | 5 | notebook: 3 pages of 50 strokes |
| Return to the app: the move to the foreground to the first frame, already able to take ink | 181 ms | 175 to 188 ms | 5 | notebook: 3 pages of 50 strokes |
| Return to the app: the first stroke's end to the stroke in the page's ink file on disk | 1,326 ms | 1,226 to 1,333 ms | 5 | notebook: 3 pages of 50 strokes |
| Return to the app: first frame plus stroke end to saved | 1,507 ms | 1,401 to 1,518 ms | 5 | notebook: 3 pages of 50 strokes |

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

| Measure | Median | Range | p95 | n | Conditions |
|---|---|---|---|---|---|
| First Vision read in the test process, one printed line | 925 ms |  |  | 1 | recognition: Vision accurate, language correction on, language detected |
| Time from saving a closed notebook's new page to a search returning it | 716 ms | 675 to 845 ms |  | 6 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: en, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, stalls over 30 s: 0, style: cursive, words: 138 |
| Transcript words read exactly, per page | 90 % | 67 to 100 % |  | 6 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: en, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: cursive, words: 138 |
| Character edits per transcript character, per page | 1.7 % | 0.00 to 9.0 % |  | 6 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: en, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: cursive, words: 138 |
| Time from saving a closed notebook's new page to a search returning it | 721 ms | 717 to 748 ms |  | 6 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: de, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, stalls over 30 s: 0, style: cursive, words: 136 |
| Transcript words read exactly, per page | 75 % | 48 to 95 % |  | 6 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: de, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: cursive, words: 136 |
| Character edits per transcript character, per page | 7.5 % | 0.67 to 20 % |  | 6 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: de, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: cursive, words: 136 |
| Time from saving a closed notebook's new page to a search returning it | 740 ms | 719 to 836 ms |  | 5 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: fr, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, stalls over 30 s: 0, style: cursive, words: 158 |
| Transcript words read exactly, per page | 81 % | 38 to 100 % |  | 6 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: fr, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: cursive, words: 158 |
| Character edits per transcript character, per page | 4.0 % | 0.00 to 17 % |  | 6 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: fr, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: cursive, words: 158 |
| Time from saving a closed notebook's new page to a search returning it | 735 ms | 714 to 770 ms |  | 6 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: es, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, stalls over 30 s: 0, style: cursive, words: 150 |
| Transcript words read exactly, per page | 88 % | 79 to 96 % |  | 6 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: es, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: cursive, words: 150 |
| Character edits per transcript character, per page | 2.3 % | 0.67 to 7.0 % |  | 6 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: es, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: cursive, words: 150 |
| Transcript words read exactly, per page, in one font | 93 % | 84 to 100 % |  | 12 | font: Snell Roundhand, handwriting: synthetic, languages: en, de, fr, es, style: cursive |
| Transcript words read exactly, per page, in one font | 74 % | 38 to 88 % |  | 12 | font: Zapfino, handwriting: synthetic, languages: en, de, fr, es, style: cursive |
| Time for one library search, notebooks then pages | 1.3 ms | 0.38 to 5.0 ms | 3.7 ms | 72 | handwriting: synthetic, library: 4 notebooks, 12 handwritten pages, style: cursive |
| Time from saving a closed notebook's new page to a search returning it | 719 ms | 706 to 790 ms |  | 6 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: en, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, stalls over 30 s: 0, style: print, words: 138 |
| Transcript words read exactly, per page | 100 % | 92 to 100 % |  | 6 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: en, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: print, words: 138 |
| Character edits per transcript character, per page | 0.00 % | 0.00 to 1.4 % |  | 6 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: en, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: print, words: 138 |
| Time from saving a closed notebook's new page to a search returning it | 725 ms | 707 to 778 ms |  | 6 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: de, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, stalls over 30 s: 0, style: print, words: 136 |
| Transcript words read exactly, per page | 95 % | 92 to 96 % |  | 6 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: de, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: print, words: 136 |
| Character edits per transcript character, per page | 0.71 % | 0.67 to 1.4 % |  | 6 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: de, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: print, words: 136 |
| Time from saving a closed notebook's new page to a search returning it | 720 ms | 696 to 734 ms |  | 6 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: fr, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, stalls over 30 s: 0, style: print, words: 158 |
| Transcript words read exactly, per page | 100 % | 92 to 100 % |  | 6 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: fr, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: print, words: 158 |
| Character edits per transcript character, per page | 0.00 % | 0.00 to 1.2 % |  | 6 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: fr, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: print, words: 158 |
| Time from saving a closed notebook's new page to a search returning it | 721 ms | 684 to 751 ms |  | 6 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: es, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, stalls over 30 s: 0, style: print, words: 150 |
| Transcript words read exactly, per page | 96 % | 92 to 100 % |  | 6 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: es, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: print, words: 150 |
| Character edits per transcript character, per page | 0.66 % | 0.00 to 1.4 % |  | 6 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: es, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: print, words: 150 |
| Transcript words read exactly, per page, in one font | 98 % | 92 to 100 % |  | 12 | font: Bradley Hand, handwriting: synthetic, languages: en, de, fr, es, style: print |
| Transcript words read exactly, per page, in one font | 96 % | 92 to 100 % |  | 12 | font: Noteworthy, handwriting: synthetic, languages: en, de, fr, es, style: print |
| Time for one library search, notebooks then pages | 1.3 ms | 0.40 to 1.9 ms | 1.7 ms | 72 | handwriting: synthetic, library: 4 notebooks, 12 handwritten pages, style: print |

| Check | Passed | Conditions |
|---|---|---|
| New pages a search for one of their own words returned | 6 of 6 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: en, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: cursive, words: 138 |
| Searches that list the expected page | 16 of 18 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: en, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: cursive, words: 138 |
| Searches that list the expected page first | 16 of 18 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: en, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: cursive, words: 138 |
| New pages a search for one of their own words returned | 6 of 6 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: de, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: cursive, words: 136 |
| Searches that list the expected page | 10 of 18 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: de, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: cursive, words: 136 |
| Searches that list the expected page first | 10 of 18 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: de, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: cursive, words: 136 |
| New pages a search for one of their own words returned | 5 of 6 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: fr, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: cursive, words: 158 |
| Searches that list the expected page | 12 of 18 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: fr, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: cursive, words: 158 |
| Searches that list the expected page first | 12 of 18 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: fr, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: cursive, words: 158 |
| New pages a search for one of their own words returned | 6 of 6 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: es, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: cursive, words: 150 |
| Searches that list the expected page | 17 of 18 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: es, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: cursive, words: 150 |
| Searches that list the expected page first | 17 of 18 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: es, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: cursive, words: 150 |
| New pages a search for one of their own words returned | 6 of 6 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: en, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: print, words: 138 |
| Searches that list the expected page | 18 of 18 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: en, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: print, words: 138 |
| Searches that list the expected page first | 18 of 18 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: en, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: print, words: 138 |
| New pages a search for one of their own words returned | 6 of 6 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: de, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: print, words: 136 |
| Searches that list the expected page | 17 of 18 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: de, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: print, words: 136 |
| Searches that list the expected page first | 17 of 18 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: de, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: print, words: 136 |
| New pages a search for one of their own words returned | 6 of 6 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: fr, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: print, words: 158 |
| Searches that list the expected page | 18 of 18 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: fr, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: print, words: 158 |
| Searches that list the expected page first | 18 of 18 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: fr, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: print, words: 158 |
| New pages a search for one of their own words returned | 6 of 6 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: es, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: print, words: 150 |
| Searches that list the expected page | 18 of 18 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: es, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: print, words: 150 |
| Searches that list the expected page first | 18 of 18 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: es, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: print, words: 150 |
- Searches that list the expected page: Snell Roundhand, en page 2: coal
- Searches that list the expected page: Zapfino, en page 3: calculator
- Searches that list the expected page first: Snell Roundhand, en page 2: coal didn't list it
- Searches that list the expected page first: Zapfino, en page 3: calculator didn't list it
- Searches that list the expected page: Snell Roundhand, de page 1: Zellkern
- Searches that list the expected page: Snell Roundhand, de page 2: Aufsatz
- Searches that list the expected page: Zapfino, de page 1: Zellkern
- Searches that list the expected page: Zapfino, de page 1: "kleinste Einheit"
- Searches that list the expected page: Zapfino, de page 2: Aufsatz
- Searches that list the expected page: Zapfino, de page 2: "zwei Teilen"
- Searches that list the expected page: Zapfino, de page 3: Brücke
- Searches that list the expected page: Zapfino, de page 3: "zwölf Meter"
- Searches that list the expected page first: Snell Roundhand, de page 1: Zellkern didn't list it
- Searches that list the expected page first: Snell Roundhand, de page 2: Aufsatz didn't list it
- Searches that list the expected page first: Zapfino, de page 1: Zellkern didn't list it
- Searches that list the expected page first: Zapfino, de page 1: "kleinste Einheit" didn't list it
- Searches that list the expected page first: Zapfino, de page 2: Aufsatz didn't list it
- Searches that list the expected page first: Zapfino, de page 2: "zwei Teilen" didn't list it
- Searches that list the expected page first: Zapfino, de page 3: Brücke didn't list it
- Searches that list the expected page first: Zapfino, de page 3: "zwölf Meter" didn't list it
- New pages a search for one of their own words returned: Zapfino, fr page 3: none of its search words found it; read as "Te réaction chinique lidere de la chaler. Lumagnésien brilo aves une flanno blanches 'lfact porter des lenates de protecion Noter la températuve chaque mirate"
- Searches that list the expected page: Snell Roundhand, fr page 2: Valjean
- Searches that list the expected page: Zapfino, fr page 2: Valjean
- Searches that list the expected page: Zapfino, fr page 2: "morceau de pain"
- Searches that list the expected page: Zapfino, fr page 3: magnésium
- Searches that list the expected page: Zapfino, fr page 3: lunettes
- Searches that list the expected page: Zapfino, fr page 3: "flamme blanche"
- Searches that list the expected page first: Snell Roundhand, fr page 2: Valjean didn't list it
- Searches that list the expected page first: Zapfino, fr page 2: Valjean didn't list it
- Searches that list the expected page first: Zapfino, fr page 2: "morceau de pain" didn't list it
- Searches that list the expected page first: Zapfino, fr page 3: magnésium didn't list it
- Searches that list the expected page first: Zapfino, fr page 3: lunettes didn't list it
- Searches that list the expected page first: Zapfino, fr page 3: "flamme blanche" didn't list it
- Searches that list the expected page: Zapfino, es page 1: Amazonas
- Searches that list the expected page first: Zapfino, es page 1: Amazonas didn't list it
- Searches that list the expected page: Noteworthy, de page 2: "zwei Teilen"
- Searches that list the expected page first: Noteworthy, de page 2: "zwei Teilen" didn't list it

Procedure: [procedures/handwriting-search.md](../../procedures/handwriting-search.md)

## Canvas, PDFs and documents

### Memory and canvas recycling

Does a long, ink-heavy notebook stay light on memory?

Conditions for every row: fixture: V2StressFixture, narrow ruled Letter pages, pages: 100, scroll: 0.6 of the viewport every 30 ms, top to bottom and back, strokes: 1,000 on page 1, 500 on each other page, 50,500 in all, window: 834x1194 pt

| Measure | Median | Range | n | Conditions |
|---|---|---|---|---|
| Memory before the notebook opens | 225 MB |  | 1 |  |
| Memory with the notebook open at page 1 | 271 MB |  | 1 |  |
| Peak memory during each pass at 1x | 350 MB | 347 to 350 MB | 3 | passes: 3, zoom: 1x |
| Memory 1 s after each pass at 1x, in pass order | 337 MB | 337 to 341 MB | 3 | passes: 3, zoom: 1x |
| Most page canvases attached at once in each pass at 1x | 5 canvases |  | 3 | passes: 3, zoom: 1x |
| Pages whose ink is held in memory after each pass at 1x | 24 pages |  | 3 | passes: 3, zoom: 1x |
| Peak memory during each pass at 5x | 350 MB | 350 to 350 MB | 2 | passes: 2, zoom: 5x |
| Memory 1 s after each pass at 5x, in pass order | 342 MB | 342 to 343 MB | 2 | passes: 2, zoom: 5x |
| Most page canvases attached at once in each pass at 5x | 4 canvases |  | 2 | passes: 2, zoom: 5x |
| Pages whose ink is held in memory after each pass at 5x | 24 pages |  | 2 | passes: 2, zoom: 5x |

| Check | Passed | Conditions |
|---|---|---|
| Page 2's canvas was recycled before it was revisited | 3 of 3 | attempts: 1x after 3 passes, 5x after 2 passes, 1x after a memory warning |
| Page 2's ink on its new canvas matches the ink saved on disk | 3 of 3 | attempts: 1x after 3 passes, 5x after 2 passes, 1x after a memory warning |
| Undo on the revisited page removes the stroke written before it was recycled, and only that | 3 of 3 | attempts: 1x after 3 passes, 5x after 2 passes, 1x after a memory warning |

Procedure: [procedures/memory-canvas.md](../../procedures/memory-canvas.md)

### Whiteboard navigation

Does a large whiteboard keep up when I pan and zoom?

Conditions for every row: board: 40,000 pt square whiteboard, dotted, driving: contentOffset and zoomScale set every 1/60 s; pan 3000 pt/s on screen; pinch 0.6 s, objects: 1800 strokes in 6 groups of 300, 4 pictures (1600x1200 JPEG shown 480x360 pt), rounds: 3, route: pan 6,000 pt at 1x, out to 0.15x, pan 17,000 pt, in to 5x, out to 1x and 0.15x, pan back 17,000 pt, in to 1x, window: 834x1194 pt, zoom levels: first 1x to 2.5x and back four times at the start; then 1x, 0.15x, 5x, 1x, 0.15x, 1x each round

| Measure | Median | Range | p95 | n |
|---|---|---|---|---|
| Longest main-thread block in each pan | 49 ms | 5.1 to 359 ms |  | 9 |
| Longest main-thread block in each pinch, its end included | 1,201 ms | 203 to 2,841 ms | 2,831 ms | 23 |
| Time the end of a pinch holds the main thread while the board is laid out at the new scale | 13 ms | 1.3 to 890 ms | 823 ms | 23 |
| From the end of a pinch in until the board's canvas has drawn what it shows at the new scale | 29 ms | 1.4 to 64 ms |  | 5 |
| From the end of a pinch out until the board's canvas has drawn what it shows at the new scale | 547 ms | 333 to 1,229 ms |  | 6 |

| Check | Passed |
|---|---|
| The ink in the middle of the screen settled within 3 s of each pinch ending, so it could be timed | 11 of 23 |
| After each pinch, and back at the start, the canvas shows at least 90% of the ink PencilKit draws for that part of the board | 11 of 26 |
| The board comes back to the starting point at 1x | 3 of 3 |
| Every stroke is still there with the same points, in the document and on the canvas | 3 of 3 |
| Every picture is shown, drawn, and at its saved centre and size | 3 of 3 |
| The screen at the start point looks as it did before the round (under 0.5% of pixels differ) | 1 of 3 |
- The ink in the middle of the screen settled within 3 s of each pinch ending, so it could be timed: At 32024, 32004 after 0.15x to 5.00x: no ink drawn in the middle of the screen to time (0 pixels).
- The ink in the middle of the screen settled within 3 s of each pinch ending, so it could be timed: At 32024, 32004 after 5.00x to 1.00x: no ink drawn in the middle of the screen to time (0 pixels).
- The ink in the middle of the screen settled within 3 s of each pinch ending, so it could be timed: At 32025, 32004 after 1.00x to 0.15x: no ink drawn in the middle of the screen to time (0 pixels).
- The ink in the middle of the screen settled within 3 s of each pinch ending, so it could be timed: At 32024, 32004 after 0.15x to 5.00x: no ink drawn in the middle of the screen to time (0 pixels).
- The ink in the middle of the screen settled within 3 s of each pinch ending, so it could be timed: At 32024, 32004 after 5.00x to 1.00x: no ink drawn in the middle of the screen to time (0 pixels).
- The ink in the middle of the screen settled within 3 s of each pinch ending, so it could be timed: At 32025, 32004 after 1.00x to 0.15x: no ink drawn in the middle of the screen to time (0 pixels).
- The ink in the middle of the screen settled within 3 s of each pinch ending, so it could be timed: At 19953, 19932 after 0.15x to 1.00x: no ink drawn in the middle of the screen to time (0 pixels).
- The ink in the middle of the screen settled within 3 s of each pinch ending, so it could be timed: At 26022, 19999 after 1.00x to 0.15x: no ink drawn in the middle of the screen to time (0 pixels).
- The ink in the middle of the screen settled within 3 s of each pinch ending, so it could be timed: At 32024, 32004 after 0.15x to 5.00x: no ink drawn in the middle of the screen to time (0 pixels).
- The ink in the middle of the screen settled within 3 s of each pinch ending, so it could be timed: At 32024, 32004 after 5.00x to 1.00x: no ink drawn in the middle of the screen to time (0 pixels).
- The ink in the middle of the screen settled within 3 s of each pinch ending, so it could be timed: At 32025, 32004 after 1.00x to 0.15x: no ink drawn in the middle of the screen to time (0 pixels).
- The ink in the middle of the screen settled within 3 s of each pinch ending, so it could be timed: At 19953, 19932 after 0.15x to 1.00x: no ink drawn in the middle of the screen to time (0 pixels).
- After each pinch, and back at the start, the canvas shows at least 90% of the ink PencilKit draws for that part of the board: At 19999, 19999 after 1.00x to 2.50x: 11% of the ink in view is not drawn, and PencilKit has a blank tile over strokes.
- After each pinch, and back at the start, the canvas shows at least 90% of the ink PencilKit draws for that part of the board: At 32024, 32004 after 0.15x to 5.00x: 100% of the ink in view is not drawn, and PencilKit has a blank tile over strokes.
- After each pinch, and back at the start, the canvas shows at least 90% of the ink PencilKit draws for that part of the board: At 32024, 32004 after 5.00x to 1.00x: 100% of the ink in view is not drawn, and PencilKit has a blank tile over strokes.
- After each pinch, and back at the start, the canvas shows at least 90% of the ink PencilKit draws for that part of the board: At 32025, 32004 after 1.00x to 0.15x: 100% of the ink in view is not drawn, and PencilKit has a blank tile over strokes.
- After each pinch, and back at the start, the canvas shows at least 90% of the ink PencilKit draws for that part of the board: At 32024, 32004 after 0.15x to 5.00x: 100% of the ink in view is not drawn, and PencilKit has a blank tile over strokes.
- After each pinch, and back at the start, the canvas shows at least 90% of the ink PencilKit draws for that part of the board: At 32024, 32004 after 5.00x to 1.00x: 100% of the ink in view is not drawn, and PencilKit has a blank tile over strokes.
- After each pinch, and back at the start, the canvas shows at least 90% of the ink PencilKit draws for that part of the board: At 32025, 32004 after 1.00x to 0.15x: 100% of the ink in view is not drawn, and PencilKit has a blank tile over strokes.
- After each pinch, and back at the start, the canvas shows at least 90% of the ink PencilKit draws for that part of the board: At 19953, 19932 after 0.15x to 1.00x: 100% of the ink in view is not drawn, and PencilKit has a blank tile over strokes.
- After each pinch, and back at the start, the canvas shows at least 90% of the ink PencilKit draws for that part of the board: Round 2, back at the start at 1x: 100% of the ink in view is not drawn, and PencilKit has a blank tile over strokes.
- After each pinch, and back at the start, the canvas shows at least 90% of the ink PencilKit draws for that part of the board: At 26022, 19999 after 1.00x to 0.15x: 100% of the ink in view is not drawn, and PencilKit has a blank tile over strokes.
- After each pinch, and back at the start, the canvas shows at least 90% of the ink PencilKit draws for that part of the board: At 32024, 32004 after 0.15x to 5.00x: 100% of the ink in view is not drawn, and PencilKit has a blank tile over strokes.
- After each pinch, and back at the start, the canvas shows at least 90% of the ink PencilKit draws for that part of the board: At 32024, 32004 after 5.00x to 1.00x: 100% of the ink in view is not drawn, and PencilKit has a blank tile over strokes.
- After each pinch, and back at the start, the canvas shows at least 90% of the ink PencilKit draws for that part of the board: At 32025, 32004 after 1.00x to 0.15x: 100% of the ink in view is not drawn, and PencilKit has a blank tile over strokes.
- After each pinch, and back at the start, the canvas shows at least 90% of the ink PencilKit draws for that part of the board: At 19953, 19932 after 0.15x to 1.00x: 100% of the ink in view is not drawn, and PencilKit has a blank tile over strokes.
- After each pinch, and back at the start, the canvas shows at least 90% of the ink PencilKit draws for that part of the board: Round 3, back at the start at 1x: 100% of the ink in view is not drawn, and PencilKit has a blank tile over strokes.
- The screen at the start point looks as it did before the round (under 0.5% of pixels differ): Round 2: 1.67% of the screen differs from the start.
- The screen at the start point looks as it did before the round (under 0.5% of pixels differ): Round 3: 1.67% of the screen differs from the start.

Procedure: [procedures/whiteboard.md](../../procedures/whiteboard.md)

### PDF handling and document management

How quickly can I bring in, mark up and export a PDF, and does the export come out right?

| Measure | Median | Range | n | Conditions |
|---|---|---|---|---|
| Bench Image Heavy Scan: file size | 55 MB |  | 1 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, pages: 60, runs: 3 |
| Bench Image Heavy Scan: page count | 60 pages |  | 1 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, pages: 60, runs: 3 |
| Bench Image Heavy Scan: import | 25 ms | 23 to 28 ms | 3 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, pages: 60, runs: 3, start: importPDF called, stop: notebook written and indexed; background text reading not included |
| Bench Image Heavy Scan: time after import until every page has been read for search | 19,799 ms | 19,287 to 20,885 ms | 3 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, limit: 60 s, then the run moves on, pages: 60, runs: 3, runs unfinished: 0, start: importPDF returned, stop: a text file exists for every page |
| Bench Image Heavy Scan: open to first page ready for ink | 39 ms | 31 to 41 ms | 3 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, pages: 60, reading: finished before opening, runs: 3, start: NotebookDocument.open called, stop: first page's canvas loaded (onFirstInk) |
| Bench Image Heavy Scan: open to first page drawn | 130 ms | 129 to 136 ms | 3 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, pages: 60, polling: 2 ms, runs: 3, start: NotebookDocument.open called, stop: paper tiles of the pages in view drawn |
| Bench Image Heavy Scan: open to first page usable | 130 ms | 129 to 136 ms | 3 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, pages: 60, reading: finished before opening, runs: 3, start: NotebookDocument.open called, stop: later of ink-ready and page-drawn |
| Bench Image Heavy Scan: jump to a distant page | 154 ms | 152 to 155 ms | 3 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, from: page 1, layout: 2 landscape pages, 5 pages with /Rotate, pages: 60, runs: 3, start: scrollToPage called, stop: page's canvas loaded and paper drawn, to: page 46 |
| Bench Image Heavy Scan: jump to the other annotated pages | 148 ms | 137 to 157 ms | 12 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, pages: 60, runs: 3, start: scrollToPage called, stop: page's canvas loaded and paper drawn |
| Bench Image Heavy Scan: export | 3,186 ms | 3,183 to 3,215 ms | 3 | annotated pages: 6, export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, pages: 60, runs: 3, start: NotebookExporter.Input made from the open document, stop: export returned the PDF's URL |
| Bench Image Heavy Scan: exported file size | 55 MB |  | 3 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, pages: 60, runs: 3 |
| Bench Image Heavy Scan: memory before the run | 399 MB | 294 to 467 MB | 3 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, measure: phys_footprint of the test process, after the fixture was made, pages: 60, runs: 3 |
| Bench Image Heavy Scan: peak memory during import | 399 MB | 294 to 467 MB | 3 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, measure: phys_footprint, sampled every 20 ms, pages: 60, runs: 3 |
| Bench Image Heavy Scan: peak memory during open | 442 MB | 375 to 539 MB | 3 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, measure: phys_footprint, sampled every 20 ms, pages: 60, runs: 3 |
| Bench Image Heavy Scan: peak memory while jumping and annotating | 427 MB | 359 to 523 MB | 3 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, measure: phys_footprint, sampled every 20 ms, pages: 60, runs: 3 |
| Bench Image Heavy Scan: peak memory during export | 494 MB | 443 to 581 MB | 3 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, measure: phys_footprint, sampled every 20 ms, pages: 60, runs: 3 |
| Bench Image Heavy Scan: peak memory over the whole run | 494 MB | 443 to 581 MB | 3 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, measure: highest of the phase peaks, pages: 60, runs: 3 |
| Bench Image Heavy Scan: peak memory above the start of the run | 113 MB | 96 to 149 MB | 3 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, measure: overall peak minus the memory before the run; run 1 starts clean, later runs start with what earlier ones left, pages: 60, runs: 3 |
| Bench Text Heavy: file size | 1.4 MB |  | 1 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, pages: 200, runs: 3 |
| Bench Text Heavy: page count | 200 pages |  | 1 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, pages: 200, runs: 3 |
| Bench Text Heavy: import | 24 ms | 17 to 31 ms | 3 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, pages: 200, runs: 3, start: importPDF called, stop: notebook written and indexed; background text reading not included |
| Bench Text Heavy: time after import until every page has been read for search | 1,320 ms | 1,170 to 1,577 ms | 3 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, limit: 60 s, then the run moves on, pages: 200, runs: 3, runs unfinished: 0, start: importPDF returned, stop: a text file exists for every page |
| Bench Text Heavy: open to first page ready for ink | 43 ms | 41 to 47 ms | 3 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, pages: 200, reading: finished before opening, runs: 3, start: NotebookDocument.open called, stop: first page's canvas loaded (onFirstInk) |
| Bench Text Heavy: open to first page drawn | 42 ms | 41 to 45 ms | 3 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, pages: 200, polling: 2 ms, runs: 3, start: NotebookDocument.open called, stop: paper tiles of the pages in view drawn |
| Bench Text Heavy: open to first page usable | 43 ms | 41 to 47 ms | 3 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, pages: 200, reading: finished before opening, runs: 3, start: NotebookDocument.open called, stop: later of ink-ready and page-drawn |
| Bench Text Heavy: jump to a distant page | 28 ms | 28 to 33 ms | 3 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, from: page 1, layout: 7 landscape pages, 16 pages with /Rotate, pages: 200, runs: 3, start: scrollToPage called, stop: page's canvas loaded and paper drawn, to: page 151 |
| Bench Text Heavy: jump to the other annotated pages | 28 ms | 24 to 35 ms | 12 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, pages: 200, runs: 3, start: scrollToPage called, stop: page's canvas loaded and paper drawn |
| Bench Text Heavy: export | 2,296 ms | 2,272 to 2,359 ms | 3 | annotated pages: 6, export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, pages: 200, runs: 3, start: NotebookExporter.Input made from the open document, stop: export returned the PDF's URL |
| Bench Text Heavy: exported file size | 1.4 MB |  | 3 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, pages: 200, runs: 3 |
| Bench Text Heavy: memory before the run | 572 MB | 538 to 582 MB | 3 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, measure: phys_footprint of the test process, after the fixture was made, pages: 200, runs: 3 |
| Bench Text Heavy: peak memory during import | 572 MB | 538 to 582 MB | 3 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, measure: phys_footprint, sampled every 20 ms, pages: 200, runs: 3 |
| Bench Text Heavy: peak memory during open | 599 MB | 597 to 611 MB | 3 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, measure: phys_footprint, sampled every 20 ms, pages: 200, runs: 3 |
| Bench Text Heavy: peak memory while jumping and annotating | 660 MB | 648 to 677 MB | 3 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, measure: phys_footprint, sampled every 20 ms, pages: 200, runs: 3 |
| Bench Text Heavy: peak memory during export | 624 MB | 614 to 625 MB | 3 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, measure: phys_footprint, sampled every 20 ms, pages: 200, runs: 3 |
| Bench Text Heavy: peak memory over the whole run | 660 MB | 648 to 677 MB | 3 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, measure: highest of the phase peaks, pages: 200, runs: 3 |
| Bench Text Heavy: peak memory above the start of the run | 105 MB | 78 to 110 MB | 3 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, measure: overall peak minus the memory before the run; run 1 starts clean, later runs start with what earlier ones left, pages: 200, runs: 3 |

| Check | Passed | Conditions |
|---|---|---|
| Checkers: planted faults caught and good pages passed | 14 of 14 | pages: 7 made by hand: a good page, a wrong number, mirrored ink, missing ink, an upside-down page, a landscape page, ink on an unannotated page, readers: CGPDFDocument, PDFKit |
| Bench Image Heavy Scan: the fixture reads back as made | 2 of 2 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, pages: 60, readers: CGPDFDocument, PDFKit, runs: 3 |
| Bench Image Heavy Scan: pages moved as asked | 3 of 3 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, moves: 4 single-page moves, pages: 60, runs: 3 |
| Bench Image Heavy Scan: annotated pages kept both strokes until export | 18 of 18 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, pages: 60, runs: 3 |
| Bench Image Heavy Scan: exported page count | 6 of 6 | attempt: one reader, one run, export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, pages: 60, readers: CGPDFDocument, PDFKit, runs: 3 |
| Bench Image Heavy Scan: page order after the moves, read with CGPDFDocument | 180 of 180 | attempt: one exported page, one run, export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, method: coded mark read from rendered pixels, pages: 60, reader: CGPDFDocument, runs: 3 |
| Bench Image Heavy Scan: page orientation, read with CGPDFDocument | 180 of 180 | attempt: one exported page, one run, export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, method: shown size and an upright mark at the top left, pages: 60, reader: CGPDFDocument, runs: 3 |
| Bench Image Heavy Scan: annotation placement, read with CGPDFDocument | 180 of 180 | attempt: one exported page, one run, export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, method: colour bars found in rendered pixels, within 6 pt of where drawn; no ink on other pages, pages: 60, reader: CGPDFDocument, runs: 3 |
| Bench Image Heavy Scan: page order after the moves, read with PDFKit | 180 of 180 | attempt: one exported page, one run, export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, method: coded mark read from rendered pixels, pages: 60, reader: PDFKit, runs: 3 |
| Bench Image Heavy Scan: page orientation, read with PDFKit | 180 of 180 | attempt: one exported page, one run, export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, method: shown size and an upright mark at the top left, pages: 60, reader: PDFKit, runs: 3 |
| Bench Image Heavy Scan: annotation placement, read with PDFKit | 180 of 180 | attempt: one exported page, one run, export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, method: colour bars found in rendered pixels, within 6 pt of where drawn; no ink on other pages, pages: 60, reader: PDFKit, runs: 3 |
| Bench Text Heavy: the fixture reads back as made | 2 of 2 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, pages: 200, readers: CGPDFDocument, PDFKit, runs: 3 |
| Bench Text Heavy: pages moved as asked | 3 of 3 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, moves: 4 single-page moves, pages: 200, runs: 3 |
| Bench Text Heavy: annotated pages kept both strokes until export | 18 of 18 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, pages: 200, runs: 3 |
| Bench Text Heavy: exported page count | 6 of 6 | attempt: one reader, one run, export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, pages: 200, readers: CGPDFDocument, PDFKit, runs: 3 |
| Bench Text Heavy: page order after the moves, read with CGPDFDocument | 600 of 600 | attempt: one exported page, one run, export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, method: coded mark read from rendered pixels, pages: 200, reader: CGPDFDocument, runs: 3 |
| Bench Text Heavy: page orientation, read with CGPDFDocument | 600 of 600 | attempt: one exported page, one run, export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, method: shown size and an upright mark at the top left, pages: 200, reader: CGPDFDocument, runs: 3 |
| Bench Text Heavy: annotation placement, read with CGPDFDocument | 600 of 600 | attempt: one exported page, one run, export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, method: colour bars found in rendered pixels, within 6 pt of where drawn; no ink on other pages, pages: 200, reader: CGPDFDocument, runs: 3 |
| Bench Text Heavy: page order after the moves, read with PDFKit | 600 of 600 | attempt: one exported page, one run, export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, method: coded mark read from rendered pixels, pages: 200, reader: PDFKit, runs: 3 |
| Bench Text Heavy: page orientation, read with PDFKit | 600 of 600 | attempt: one exported page, one run, export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, method: shown size and an upright mark at the top left, pages: 200, reader: PDFKit, runs: 3 |
| Bench Text Heavy: annotation placement, read with PDFKit | 600 of 600 | attempt: one exported page, one run, export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, method: colour bars found in rendered pixels, within 6 pt of where drawn; no ink on other pages, pages: 200, reader: PDFKit, runs: 3 |
| Bench Text Heavy: page text survives export, read with PDFKit | 600 of 600 | attempt: one exported page, one run, export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, pages: 200, runs: 3 |

Procedure: [procedures/pdf.md](../../procedures/pdf.md)

## Saving, recovery and sync

### Saving and recovery

Do my notes survive a save that is cut short?

| Measure | Median | Range | n | Conditions |
|---|---|---|---|---|
| Recovered recording length against what was written | 53 ms | 51 to 54 ms | 8 | adopted: 8/8, level: unit (sound file copied while still open, opened in the same process), notices: Recording stopped at 0:01 when OwlLuna quit. What came before is kept. / Recording stopped at 0:02 when OwlLuna quit. What came before is kept. / Recording stopped at 0:03 when OwlLuna quit. What came before is kept., seconds: 2 to 4 |
| Save of 5 edited pages, small notebook | 29 ms | 22 to 38 ms | 10 | editedPages: 5, fileCache: warm, same process, inkBytesPerPage: 165367, pages: 10, strokesAddedPerPage: 20, strokesPerPage: 150+ |
| Reopen until the first page's ink is loaded, small notebook | 3.2 ms | 2.7 to 8.3 ms | 10 | editedPages: 5, fileCache: warm, same process, inkBytesPerPage: 165367, pages: 10, strokesAddedPerPage: 20, strokesPerPage: 150+ |
| Reopen until every page's ink is loaded, small notebook | 12 ms | 11 to 17 ms | 10 | editedPages: 5, fileCache: warm, same process, inkBytesPerPage: 165367, pages: 10, strokesAddedPerPage: 20, strokesPerPage: 150+ |
| Save of 5 edited pages, heavy notebook | 68 ms | 60 to 79 ms | 10 | editedPages: 5, fileCache: warm, same process, inkBytesPerPage: 328523, pages: 100, strokesAddedPerPage: 20, strokesPerPage: 500+ |
| Reopen until the first page's ink is loaded, heavy notebook | 14 ms | 14 to 18 ms | 10 | editedPages: 5, fileCache: warm, same process, inkBytesPerPage: 328523, pages: 100, strokesAddedPerPage: 20, strokesPerPage: 500+ |
| Reopen until every page's ink is loaded, heavy notebook | 246 ms | 240 to 256 ms | 10 | editedPages: 5, fileCache: warm, same process, inkBytesPerPage: 328523, pages: 100, strokesAddedPerPage: 20, strokesPerPage: 500+ |
| Launch after the kill until the notebook's pages are loaded | 8,457 ms | 8,355 to 8,560 ms | 2 | level: ui, XCUITest polling, point: after-first-ink |
| Launch after the kill until the notebook's pages are loaded | 9,541 ms | 9,501 to 9,581 ms | 2 | level: ui, XCUITest polling, point: before-ink |
| Launch after the kill until the notebook's pages are loaded | 9,829 ms | 8,647 to 11,010 ms | 2 | level: ui, XCUITest polling, point: before-manifest |
| Launch after the kill until the notebook's pages are loaded | 8,651 ms | 8,299 to 9,004 ms | 2 | level: ui, XCUITest polling, point: after-manifest |
| Launch after the kill until the notebook's pages are loaded | 8,235 ms | 8,005 to 8,465 ms | 2 | level: ui, XCUITest polling, point: after-manifest-backup |
| Back tapped until the editor has gone, saving 3 edited pages | 1,764 ms | 1,728 to 2,532 ms | 3 | level: ui, XCUITest polling, notebook: 3 ruled Letter pages, one stroke on each |
| The close's save, timed in the app | 4.8 ms | 4.7 to 4.9 ms | 3 | level: ui, XCUITest polling, notebook: 3 ruled Letter pages, one stroke on each |
| Notebook tapped until its first page shows, same launch | 2,497 ms | 2,495 to 2,516 ms | 3 | level: ui, XCUITest polling, notebook: 3 ruled Letter pages, one stroke on each |
| Notebook tapped until its first page shows, after a relaunch | 2,642 ms | 2,604 to 2,653 ms | 3 | level: ui, XCUITest polling, notebook: 3 ruled Letter pages, one stroke on each |

| Check | Passed | Conditions |
|---|---|---|
| Recording cut off before Stop, then reopened | 8 of 8 | adopted: 8/8, level: unit (sound file copied while still open, opened in the same process), notices: Recording stopped at 0:01 when OwlLuna quit. What came before is kept. / Recording stopped at 0:02 when OwlLuna quit. What came before is kept. / Recording stopped at 0:03 when OwlLuna quit. What came before is kept., seconds: 2 to 4 |
| Saved edits found on reopening, small notebook | 10 of 10 | editedPages: 5, fileCache: warm, same process, inkBytesPerPage: 165367, pages: 10, strokesAddedPerPage: 20, strokesPerPage: 150+ |
| Saved edits found on reopening, heavy notebook | 10 of 10 | editedPages: 5, fileCache: warm, same process, inkBytesPerPage: 328523, pages: 100, strokesAddedPerPage: 20, strokesPerPage: 500+ |
| Save cut short at before-ink, unit level | 20 of 20 | inkAddedKept: 0/60, level: unit (files copied at the point, opened in the same process), newPageKept: 0/20, newPageRecoveredAtEnd: 0/20, notices: , pageClearedKept: 0/20, pending: ink added on 3 pages, 1 page cleared, a new page with ink, a picture, a new title, pictureKept: 0/20, recoveredPaperDiffers: 0/20, titleKept: 0/20 |
| Save cut short at after-first-ink, unit level | 20 of 20 | inkAddedKept: 16/60, level: unit (files copied at the point, opened in the same process), newPageKept: 2/20, newPageRecoveredAtEnd: 2/20, notices: Recovered 1 page written just before the app last quit. It's at the end., pageClearedKept: 2/20, pending: ink added on 3 pages, 1 page cleared, a new page with ink, a picture, a new title, pictureKept: 0/20, recoveredPaperDiffers: 0/20, titleKept: 0/20 |
| Save cut short at before-manifest, unit level | 20 of 20 | inkAddedKept: 60/60, level: unit (files copied at the point, opened in the same process), newPageKept: 20/20, newPageRecoveredAtEnd: 20/20, notices: Recovered 1 page written just before the app last quit. It's at the end., pageClearedKept: 20/20, pending: ink added on 3 pages, 1 page cleared, a new page with ink, a picture, a new title, pictureKept: 0/20, recoveredPaperDiffers: 0/20, titleKept: 0/20 |
| Save cut short at after-manifest-backup, unit level | 20 of 20 | inkAddedKept: 60/60, level: unit (files copied at the point, opened in the same process), newPageKept: 20/20, newPageRecoveredAtEnd: 20/20, notices: Recovered 1 page written just before the app last quit. It's at the end., pageClearedKept: 20/20, pending: ink added on 3 pages, 1 page cleared, a new page with ink, a picture, a new title, pictureKept: 0/20, recoveredPaperDiffers: 0/20, titleKept: 0/20 |
| Save cut short at after-manifest, unit level | 20 of 20 | inkAddedKept: 60/60, level: unit (files copied at the point, opened in the same process), newPageKept: 20/20, newPageRecoveredAtEnd: 0/20, notices: , pageClearedKept: 20/20, pending: ink added on 3 pages, 1 page cleared, a new page with ink, a picture, a new title, pictureKept: 20/20, recoveredPaperDiffers: 0/20, titleKept: 20/20 |
| Save killed at after-first-ink, then launched again | 2 of 2 | confirmed: one stroke on pages 1 and 2 of 3, saved on going to the background, level: ui (SIGKILL in the background save, app launched again), newPageKept: 1/2, pending: a second stroke on pages 1 and 2, a new page 4 with a stroke, pendingInkKept: 1/4, recoveryMessageShown: 0/2, userSaw: no message |
| Save killed at before-ink, then launched again | 2 of 2 | confirmed: one stroke on pages 1 and 2 of 3, saved on going to the background, level: ui (SIGKILL in the background save, app launched again), newPageKept: 0/2, pending: a second stroke on pages 1 and 2, a new page 4 with a stroke, pendingInkKept: 0/4, recoveryMessageShown: 0/2, userSaw: no message |
| Save killed at before-manifest, then launched again | 2 of 2 | confirmed: one stroke on pages 1 and 2 of 3, saved on going to the background, level: ui (SIGKILL in the background save, app launched again), newPageKept: 2/2, pending: a second stroke on pages 1 and 2, a new page 4 with a stroke, pendingInkKept: 4/4, recoveryMessageShown: 0/2, userSaw: no message |
| Save killed at after-manifest, then launched again | 2 of 2 | confirmed: one stroke on pages 1 and 2 of 3, saved on going to the background, level: ui (SIGKILL in the background save, app launched again), newPageKept: 2/2, pending: a second stroke on pages 1 and 2, a new page 4 with a stroke, pendingInkKept: 4/4, recoveryMessageShown: 0/2, userSaw: no message |
| Save killed at after-manifest-backup, then launched again | 2 of 2 | confirmed: one stroke on pages 1 and 2 of 3, saved on going to the background, level: ui (SIGKILL in the background save, app launched again), newPageKept: 2/2, pending: a second stroke on pages 1 and 2, a new page 4 with a stroke, pendingInkKept: 4/4, recoveryMessageShown: 0/2, userSaw: no message |
| Ink saved on closing is there on reopening, in the same launch and after a relaunch | 3 of 3 | level: ui, XCUITest polling, notebook: 3 ruled Letter pages, one stroke on each |

Procedure: [procedures/persistence.md](../../procedures/persistence.md)

### iCloud sync

How long until notes written on one iPad show on another?

Pending. This will be measured in a later run.

Procedure: [procedures/icloud-sync.md](../../procedures/icloud-sync.md)

### Backup and restore

Does a backup bring everything back on a new install?

Conditions for every row: librarySizeMB: 26.82, notebooks: 3, pages: 164, pdfPages: 40, pictures: 2, recordings: 1 (60 s, with transcript), restoreInto: empty storage root, same process, thumbnails: left out by design, made again when needed

| Measure | Median | Range | n |
|---|---|---|---|
| Backup file size | 15 MB |  | 5 |
| Library on disk, thumbnails left out | 27 MB |  | 1 |
| Back up the library (save open notebooks, archive, read back) | 59 ms | 54 to 73 ms | 5 |
| Restore into an empty library (unpack, move in, index) | 95 ms | 89 to 115 ms | 5 |

| Check | Passed |
|---|---|
| Notebook, page and folder counts match | 5 of 5 |
| Page order matches | 5 of 5 |
| Ink files byte for byte and stroke data equal | 5 of 5 |
| Pictures byte for byte, still decode at their size | 5 of 5 |
| PDF byte for byte, same page count and text | 5 of 5 |
| Audio byte for byte, same duration, still plays | 5 of 5 |
| Transcripts equal and searchable | 5 of 5 |
| Recognised text kept | 5 of 5 |
| Every restored notebook opens with no notice and every page reads | 5 of 5 |

Procedure: [procedures/backup-restore.md](../../procedures/backup-restore.md)

### Write Together

How quickly does ink reach someone writing with me?

Pending. Write Together isn't built yet, so it will be measured once it is.

Procedure: [procedures/write-together.md](../../procedures/write-together.md)
