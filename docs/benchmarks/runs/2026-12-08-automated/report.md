# Benchmark run 2026-12-08-automated

- Date: 2026-12-08
- OwlLuna version: 1.0
- Build: 9
- Commit: 037eff2 (with uncommitted changes)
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
| Cold launch: process start to the app delegate's didFinishLaunching, the part before the app's own code runs | 2,437 ms | 2,424 to 3,786 ms | 15 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch: process start to the first frame of the library or editor | 4,571 ms | 4,149 to 5,867 ms | 15 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch: process start to the reopened page's ink on screen, ready to write on | 5,491 ms | 5,408 to 6,802 ms | 15 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch: the app's own code starting to the first frame of the library or editor, leaving out the time before it | 2,085 ms | 1,725 to 2,458 ms | 15 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch: the app's own code starting to the reopened page's ink on screen, leaving out the time before it | 3,041 ms | 2,976 to 3,154 ms | 15 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch, within the app's own time: the window and root view are built and the app's models are made | 676 ms | 671 to 800 ms | 15 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch, within the app's own time: the library index is brought up to date with the notebooks on disk | 676 ms | 655 to 701 ms | 15 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch, within the app's own time: the journal, smart shelves, writing activity and flashcards are loaded | 313 ms | 242 to 347 ms | 15 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch, within the app's own time: the last open notebook is found and its editor is asked for | 244 ms | 216 to 315 ms | 15 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch, within the app's own time: the editor is put on screen | 163 ms | 141 to 342 ms | 15 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch, within the app's own time: the notebook's manifest is read | 323 ms | 83 to 384 ms | 15 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch, within the app's own time: the editor and page stack are built and page 1's ink file is read | 534 ms | 486 to 596 ms | 15 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch, within the app's own time: page 1's ink is drawn on screen | 104 ms | 80 to 160 ms | 15 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch: the first stroke's end to the stroke in the page's ink file on disk | 1,182 ms | 806 to 1,325 ms | 15 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch: ready to write plus stroke end to saved, leaving out the wait for the touch and the drag | 6,693 ms | 6,278 to 7,644 ms | 15 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Return to the app: the move to the foreground to the first frame, already able to take ink | 184 ms | 179 to 188 ms | 15 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Return to the app: the first stroke's end to the stroke in the page's ink file on disk | 1,306 ms | 1,227 to 1,321 ms | 15 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Return to the app: first frame plus stroke end to saved | 1,489 ms | 1,413 to 1,503 ms | 15 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch: process start to the app delegate's didFinishLaunching, the part before the app's own code runs | 2,437 ms | 2,420 to 2,468 ms | 15 | notebook: 3 pages of 50 strokes |
| Cold launch: process start to the first frame of the library or editor | 4,518 ms | 4,115 to 4,899 ms | 15 | notebook: 3 pages of 50 strokes |
| Cold launch: process start to the reopened page's ink on screen, ready to write on | 5,375 ms | 5,293 to 5,479 ms | 15 | notebook: 3 pages of 50 strokes |
| Cold launch: the app's own code starting to the first frame of the library or editor, leaving out the time before it | 2,085 ms | 1,677 to 2,431 ms | 15 | notebook: 3 pages of 50 strokes |
| Cold launch: the app's own code starting to the reopened page's ink on screen, leaving out the time before it | 2,940 ms | 2,839 to 3,050 ms | 15 | notebook: 3 pages of 50 strokes |
| Cold launch, within the app's own time: the window and root view are built and the app's models are made | 671 ms | 664 to 677 ms | 15 | notebook: 3 pages of 50 strokes |
| Cold launch, within the app's own time: the library index is brought up to date with the notebooks on disk | 671 ms | 655 to 684 ms | 15 | notebook: 3 pages of 50 strokes |
| Cold launch, within the app's own time: the journal, smart shelves, writing activity and flashcards are loaded | 308 ms | 209 to 338 ms | 15 | notebook: 3 pages of 50 strokes |
| Cold launch, within the app's own time: the last open notebook is found and its editor is asked for | 251 ms | 202 to 307 ms | 15 | notebook: 3 pages of 50 strokes |
| Cold launch, within the app's own time: the editor is put on screen | 162 ms | 138 to 310 ms | 15 | notebook: 3 pages of 50 strokes |
| Cold launch, within the app's own time: the notebook's manifest is read | 344 ms | 73 to 394 ms | 15 | notebook: 3 pages of 50 strokes |
| Cold launch, within the app's own time: the editor and page stack are built and page 1's ink file is read | 513 ms | 462 to 573 ms | 15 | notebook: 3 pages of 50 strokes |
| Cold launch, within the app's own time: page 1's ink is drawn on screen | 38 ms | 30 to 100 ms | 15 | notebook: 3 pages of 50 strokes |
| Cold launch: the first stroke's end to the stroke in the page's ink file on disk | 1,195 ms | 875 to 1,367 ms | 15 | notebook: 3 pages of 50 strokes |
| Cold launch: ready to write plus stroke end to saved, leaving out the wait for the touch and the drag | 6,579 ms | 6,327 to 6,720 ms | 15 | notebook: 3 pages of 50 strokes |
| Return to the app: the move to the foreground to the first frame, already able to take ink | 180 ms | 176 to 185 ms | 15 | notebook: 3 pages of 50 strokes |
| Return to the app: the first stroke's end to the stroke in the page's ink file on disk | 1,322 ms | 1,234 to 1,328 ms | 15 | notebook: 3 pages of 50 strokes |
| Return to the app: first frame plus stroke end to saved | 1,502 ms | 1,418 to 1,512 ms | 15 | notebook: 3 pages of 50 strokes |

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

| Measure | Median | Range | p95 | n | Conditions |
|---|---|---|---|---|---|
| First Vision read in the test process, one printed line | 465 ms | 397 to 513 ms |  | 3 | recognition: Vision accurate, language correction on, language detected |
| Time from saving a closed notebook's new page to a search returning it | 670 ms | 651 to 817 ms |  | 18 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: en, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, stalls over 30 s: 0, style: cursive, words: 138 |
| Transcript words read exactly, per page | 90 % | 67 to 100 % |  | 18 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: en, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: cursive, words: 138 |
| Character edits per transcript character, per page | 1.7 % | 0.00 to 9.0 % |  | 18 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: en, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: cursive, words: 138 |
| Time from saving a closed notebook's new page to a search returning it | 672 ms | 645 to 712 ms |  | 18 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: de, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, stalls over 30 s: 0, style: cursive, words: 136 |
| Transcript words read exactly, per page | 75 % | 48 to 95 % |  | 18 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: de, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: cursive, words: 136 |
| Character edits per transcript character, per page | 7.5 % | 0.67 to 20 % |  | 18 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: de, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: cursive, words: 136 |
| Time from saving a closed notebook's new page to a search returning it | 687 ms | 662 to 707 ms |  | 15 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: fr, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, stalls over 30 s: 0, style: cursive, words: 158 |
| Transcript words read exactly, per page | 81 % | 38 to 100 % |  | 18 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: fr, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: cursive, words: 158 |
| Character edits per transcript character, per page | 4.0 % | 0.00 to 17 % |  | 18 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: fr, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: cursive, words: 158 |
| Time from saving a closed notebook's new page to a search returning it | 684 ms | 651 to 697 ms |  | 18 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: es, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, stalls over 30 s: 0, style: cursive, words: 150 |
| Transcript words read exactly, per page | 88 % | 79 to 96 % |  | 18 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: es, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: cursive, words: 150 |
| Character edits per transcript character, per page | 2.3 % | 0.67 to 7.0 % |  | 18 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: es, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: cursive, words: 150 |
| Transcript words read exactly, per page, in one font | 93 % | 84 to 100 % | 100 % | 36 | font: Snell Roundhand, handwriting: synthetic, languages: en, de, fr, es, style: cursive |
| Transcript words read exactly, per page, in one font | 74 % | 38 to 88 % | 88 % | 36 | font: Zapfino, handwriting: synthetic, languages: en, de, fr, es, style: cursive |
| Time for one library search, notebooks then pages | 1.2 ms | 0.34 to 2.5 ms | 2.2 ms | 216 | handwriting: synthetic, library: 4 notebooks, 12 handwritten pages, style: cursive |
| Time from saving a closed notebook's new page to a search returning it | 679 ms | 657 to 694 ms |  | 18 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: en, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, stalls over 30 s: 0, style: print, words: 138 |
| Transcript words read exactly, per page | 100 % | 92 to 100 % |  | 18 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: en, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: print, words: 138 |
| Character edits per transcript character, per page | 0.00 % | 0.00 to 1.4 % |  | 18 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: en, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: print, words: 138 |
| Time from saving a closed notebook's new page to a search returning it | 678 ms | 664 to 723 ms |  | 18 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: de, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, stalls over 30 s: 0, style: print, words: 136 |
| Transcript words read exactly, per page | 95 % | 92 to 96 % |  | 18 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: de, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: print, words: 136 |
| Character edits per transcript character, per page | 0.71 % | 0.67 to 1.4 % |  | 18 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: de, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: print, words: 136 |
| Time from saving a closed notebook's new page to a search returning it | 683 ms | 663 to 713 ms |  | 18 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: fr, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, stalls over 30 s: 0, style: print, words: 158 |
| Transcript words read exactly, per page | 100 % | 92 to 100 % |  | 18 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: fr, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: print, words: 158 |
| Character edits per transcript character, per page | 0.00 % | 0.00 to 1.2 % |  | 18 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: fr, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: print, words: 158 |
| Time from saving a closed notebook's new page to a search returning it | 678 ms | 666 to 695 ms |  | 18 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: es, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, stalls over 30 s: 0, style: print, words: 150 |
| Transcript words read exactly, per page | 96 % | 92 to 100 % |  | 18 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: es, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: print, words: 150 |
| Character edits per transcript character, per page | 0.66 % | 0.00 to 1.4 % |  | 18 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: es, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: print, words: 150 |
| Transcript words read exactly, per page, in one font | 98 % | 92 to 100 % | 100 % | 36 | font: Bradley Hand, handwriting: synthetic, languages: en, de, fr, es, style: print |
| Transcript words read exactly, per page, in one font | 96 % | 92 to 100 % | 100 % | 36 | font: Noteworthy, handwriting: synthetic, languages: en, de, fr, es, style: print |
| Time for one library search, notebooks then pages | 1.2 ms | 1.2 to 2.4 ms | 1.4 ms | 216 | handwriting: synthetic, library: 4 notebooks, 12 handwritten pages, style: print |

| Check | Passed | Conditions |
|---|---|---|
| New pages a search for one of their own words returned | 18 of 18 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: en, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: cursive, words: 138 |
| Searches that list the expected page | 51 of 54 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: en, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: cursive, words: 138 |
| Searches that list the expected page first | 51 of 54 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: en, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: cursive, words: 138 |
| New pages a search for one of their own words returned | 18 of 18 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: de, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: cursive, words: 136 |
| Searches that list the expected page | 42 of 54 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: de, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: cursive, words: 136 |
| Searches that list the expected page first | 42 of 54 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: de, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: cursive, words: 136 |
| New pages a search for one of their own words returned | 15 of 18 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: fr, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: cursive, words: 158 |
| Searches that list the expected page | 45 of 54 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: fr, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: cursive, words: 158 |
| Searches that list the expected page first | 45 of 54 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: fr, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: cursive, words: 158 |
| New pages a search for one of their own words returned | 18 of 18 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: es, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: cursive, words: 150 |
| Searches that list the expected page | 54 of 54 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: es, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: cursive, words: 150 |
| Searches that list the expected page first | 54 of 54 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: es, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: cursive, words: 150 |
| New pages a search for one of their own words returned | 18 of 18 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: en, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: print, words: 138 |
| Searches that list the expected page | 54 of 54 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: en, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: print, words: 138 |
| Searches that list the expected page first | 54 of 54 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: en, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: print, words: 138 |
| New pages a search for one of their own words returned | 18 of 18 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: de, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: print, words: 136 |
| Searches that list the expected page | 54 of 54 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: de, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: print, words: 136 |
| Searches that list the expected page first | 54 of 54 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: de, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: print, words: 136 |
| New pages a search for one of their own words returned | 18 of 18 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: fr, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: print, words: 158 |
| Searches that list the expected page | 54 of 54 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: fr, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: print, words: 158 |
| Searches that list the expected page first | 54 of 54 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: fr, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: print, words: 158 |
| New pages a search for one of their own words returned | 18 of 18 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: es, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: print, words: 150 |
| Searches that list the expected page | 54 of 54 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: es, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: print, words: 150 |
| Searches that list the expected page first | 54 of 54 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: es, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: print, words: 150 |
- Searches that list the expected page: Snell Roundhand, en page 2: coal
- Searches that list the expected page: Snell Roundhand, en page 2: coal
- Searches that list the expected page: Snell Roundhand, en page 2: coal
- Searches that list the expected page first: Snell Roundhand, en page 2: coal didn't list it
- Searches that list the expected page first: Snell Roundhand, en page 2: coal didn't list it
- Searches that list the expected page first: Snell Roundhand, en page 2: coal didn't list it
- Searches that list the expected page: Snell Roundhand, de page 2: Aufsatz
- Searches that list the expected page: Zapfino, de page 2: Aufsatz
- Searches that list the expected page: Zapfino, de page 3: Brücke
- Searches that list the expected page: Zapfino, de page 3: "zwölf Meter"
- Searches that list the expected page: Snell Roundhand, de page 2: Aufsatz
- Searches that list the expected page: Zapfino, de page 2: Aufsatz
- Searches that list the expected page: Zapfino, de page 3: Brücke
- Searches that list the expected page: Zapfino, de page 3: "zwölf Meter"
- Searches that list the expected page: Snell Roundhand, de page 2: Aufsatz
- Searches that list the expected page: Zapfino, de page 2: Aufsatz
- Searches that list the expected page: Zapfino, de page 3: Brücke
- Searches that list the expected page: Zapfino, de page 3: "zwölf Meter"
- Searches that list the expected page first: Snell Roundhand, de page 2: Aufsatz didn't list it
- Searches that list the expected page first: Zapfino, de page 2: Aufsatz didn't list it
- Searches that list the expected page first: Zapfino, de page 3: Brücke didn't list it
- Searches that list the expected page first: Zapfino, de page 3: "zwölf Meter" didn't list it
- Searches that list the expected page first: Snell Roundhand, de page 2: Aufsatz didn't list it
- Searches that list the expected page first: Zapfino, de page 2: Aufsatz didn't list it
- Searches that list the expected page first: Zapfino, de page 3: Brücke didn't list it
- Searches that list the expected page first: Zapfino, de page 3: "zwölf Meter" didn't list it
- Searches that list the expected page first: Snell Roundhand, de page 2: Aufsatz didn't list it
- Searches that list the expected page first: Zapfino, de page 2: Aufsatz didn't list it
- Searches that list the expected page first: Zapfino, de page 3: Brücke didn't list it
- Searches that list the expected page first: Zapfino, de page 3: "zwölf Meter" didn't list it
- New pages a search for one of their own words returned: Zapfino, fr page 3: none of its search words found it; read as "Te réaction chinique lidere de la chaler. Lumagnésien brilo aves une flanno blanches 'lfact porter des lenates de protecion Noter la températuve chaque mirate"
- New pages a search for one of their own words returned: Zapfino, fr page 3: none of its search words found it; read as "Te réaction chinique lidere de la chaler. Lumagnésien brilo aves une flanno blanches 'lfact porter des lenates de protecion Noter la températuve chaque mirate"
- New pages a search for one of their own words returned: Zapfino, fr page 3: none of its search words found it; read as "Te réaction chinique lidere de la chaler. Lumagnésien brilo aves une flanno blanches 'lfact porter des lenates de protecion Noter la températuve chaque mirate"
- Searches that list the expected page: Zapfino, fr page 3: magnésium
- Searches that list the expected page: Zapfino, fr page 3: lunettes
- Searches that list the expected page: Zapfino, fr page 3: "flamme blanche"
- Searches that list the expected page: Zapfino, fr page 3: magnésium
- Searches that list the expected page: Zapfino, fr page 3: lunettes
- Searches that list the expected page: Zapfino, fr page 3: "flamme blanche"
- Searches that list the expected page: Zapfino, fr page 3: magnésium
- Searches that list the expected page: Zapfino, fr page 3: lunettes
- Searches that list the expected page: Zapfino, fr page 3: "flamme blanche"
- Searches that list the expected page first: Zapfino, fr page 3: magnésium didn't list it
- Searches that list the expected page first: Zapfino, fr page 3: lunettes didn't list it
- Searches that list the expected page first: Zapfino, fr page 3: "flamme blanche" didn't list it
- Searches that list the expected page first: Zapfino, fr page 3: magnésium didn't list it
- Searches that list the expected page first: Zapfino, fr page 3: lunettes didn't list it
- Searches that list the expected page first: Zapfino, fr page 3: "flamme blanche" didn't list it
- Searches that list the expected page first: Zapfino, fr page 3: magnésium didn't list it
- Searches that list the expected page first: Zapfino, fr page 3: lunettes didn't list it
- Searches that list the expected page first: Zapfino, fr page 3: "flamme blanche" didn't list it

Procedure: [procedures/handwriting-search.md](../../procedures/handwriting-search.md)

## Canvas, PDFs and documents

### Memory and canvas recycling

Does a long, ink-heavy notebook stay light on memory?

Conditions for every row: fixture: V2StressFixture, narrow ruled Letter pages, pages: 100, scroll: 0.6 of the viewport every 30 ms, top to bottom and back, strokes: 1,000 on page 1, 500 on each other page, 50,500 in all, window: 834x1194 pt

| Measure | Median | Range | n | Conditions |
|---|---|---|---|---|
| Memory before the notebook opens | 219 MB | 219 to 219 MB | 3 |  |
| Memory with the notebook open at page 1 | 255 MB | 254 to 255 MB | 3 |  |
| Peak memory during each pass at 1x | 311 MB | 309 to 311 MB | 9 | passes: 3, zoom: 1x |
| Memory 1 s after each pass at 1x, in pass order | 301 MB | 300 to 301 MB | 9 | passes: 3, zoom: 1x |
| Most page canvases attached at once in each pass at 1x | 5 canvases |  | 9 | passes: 3, zoom: 1x |
| Pages whose ink is held in memory after each pass at 1x | 24 pages |  | 9 | passes: 3, zoom: 1x |
| Peak memory during each pass at 5x | 309 MB | 309 to 309 MB | 6 | passes: 2, zoom: 5x |
| Memory 1 s after each pass at 5x, in pass order | 301 MB | 300 to 301 MB | 6 | passes: 2, zoom: 5x |
| Most page canvases attached at once in each pass at 5x | 4 canvases |  | 6 | passes: 2, zoom: 5x |
| Pages whose ink is held in memory after each pass at 5x | 24 pages |  | 6 | passes: 2, zoom: 5x |

| Check | Passed | Conditions |
|---|---|---|
| Page 2's canvas was recycled before it was revisited | 9 of 9 | attempts: 1x after 3 passes, 5x after 2 passes, 1x after a memory warning |
| Page 2's ink on its new canvas matches the ink saved on disk | 9 of 9 | attempts: 1x after 3 passes, 5x after 2 passes, 1x after a memory warning |
| Undo on the revisited page removes the stroke written before it was recycled, and only that | 9 of 9 | attempts: 1x after 3 passes, 5x after 2 passes, 1x after a memory warning |

Procedure: [procedures/memory-canvas.md](../../procedures/memory-canvas.md)

### Whiteboard navigation

Does a large whiteboard keep up when I pan and zoom?

Conditions for every row: board: 40,000 pt square whiteboard, dotted, driving: contentOffset and zoomScale set every 1/60 s; pan 3000 pt/s on screen; pinch 0.6 s, objects: 1800 strokes in 6 groups of 300, 4 pictures (1600x1200 JPEG shown 480x360 pt), rounds: 3, route: pan 6,000 pt at 1x, out to 0.15x, pan 17,000 pt, in to 5x, out to 1x and 0.15x, pan back 17,000 pt, in to 1x, window: 834x1194 pt, zoom levels: first 1x to 2.5x and back four times at the start; then 1x, 0.15x, 5x, 1x, 0.15x, 1x each round

| Measure | Median | Range | p95 | n |
|---|---|---|---|---|
| Longest main-thread block in each pan | 3.7 ms | 3.1 to 5.0 ms | 4.6 ms | 27 |
| Longest main-thread block in each pinch, its end included | 5.2 ms | 3.6 to 22 ms | 14 ms | 69 |
| Time the end of a pinch holds the main thread while the board is laid out at the new scale | 2.8 ms | 2.0 to 4.4 ms | 4.1 ms | 69 |
| From the end of a pinch in until the board's canvas has drawn what it shows at the new scale | 26 ms | 23 to 60 ms | 60 ms | 30 |
| From the end of a pinch out until the board's canvas has drawn what it shows at the new scale | 54 ms | 29 to 84 ms | 71 ms | 39 |

| Check | Passed |
|---|---|
| The ink in the middle of the screen settled within 3 s of each pinch ending, so it could be timed | 69 of 69 |
| After each pinch, and back at the start, the canvas shows at least 90% of the ink PencilKit draws for that part of the board | 78 of 78 |
| The board comes back to the starting point at 1x | 9 of 9 |
| Every stroke is still there with the same points, in the document and on the canvas | 9 of 9 |
| Every picture is shown, drawn, and at its saved centre and size | 9 of 9 |
| The screen at the start point looks as it did before the round (under 0.5% of pixels differ) | 9 of 9 |

Procedure: [procedures/whiteboard.md](../../procedures/whiteboard.md)

### PDF handling and document management

How quickly can I bring in, mark up and export a PDF, and does the export come out right?

| Measure | Median | Range | p95 | n | Conditions |
|---|---|---|---|---|---|
| Bench Image Heavy Scan: file size | 41 MB |  |  | 3 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, pages: 60, runs: 3 |
| Bench Image Heavy Scan: page count | 60 pages |  |  | 3 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, pages: 60, runs: 3 |
| Bench Image Heavy Scan: import | 22 ms | 20 to 29 ms |  | 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, pages: 60, runs: 3, start: importPDF called, stop: notebook written and indexed; background text reading not included |
| Bench Image Heavy Scan: time after import until every page has been read for search | 15,212 ms | 15,050 to 15,625 ms |  | 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, limit: 600 s, then the run moves on, pages: 60, polling: 10 ms, runs: 3, runs unfinished: 0, start: importPDF returned, stop: a text file exists for every page |
| Bench Image Heavy Scan: time after import until every page has its careful reading | 170,216 ms | 169,022 to 184,431 ms |  | 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, limit: 600 s, then the run moves on, pages: 60, runs: 3, runs unfinished: 0, start: importPDF returned, stop: every page's text is stamped as read in full, not quickly |
| Bench Image Heavy Scan: open to first page ready for ink | 30 ms | 26 to 41 ms |  | 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, pages: 60, reading: finished before opening, runs: 3, start: NotebookDocument.open called, stop: first page's canvas loaded (onFirstInk) |
| Bench Image Heavy Scan: open to first page drawn | 110 ms | 105 to 116 ms |  | 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, pages: 60, polling: 2 ms, runs: 3, start: NotebookDocument.open called, stop: paper tiles of the pages in view drawn |
| Bench Image Heavy Scan: open to first page usable | 110 ms | 105 to 116 ms |  | 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, pages: 60, reading: finished before opening, runs: 3, start: NotebookDocument.open called, stop: later of ink-ready and page-drawn |
| Bench Image Heavy Scan: jump to a distant page | 137 ms | 134 to 138 ms |  | 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, from: page 1, layout: 2 landscape pages, 5 pages with /Rotate, pages: 60, runs: 3, start: scrollToPage called, stop: page's canvas loaded and paper drawn, to: page 46 |
| Bench Image Heavy Scan: jump to the other annotated pages | 131 ms | 126 to 143 ms | 142 ms | 36 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, pages: 60, runs: 3, start: scrollToPage called, stop: page's canvas loaded and paper drawn |
| Bench Image Heavy Scan: export | 2,811 ms | 2,755 to 2,870 ms |  | 9 | annotated pages: 6, export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, pages: 60, runs: 3, start: NotebookExporter.Input made from the open document, stop: export returned the PDF's URL |
| Bench Image Heavy Scan: exported file size | 41 MB |  |  | 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, pages: 60, runs: 3 |
| Bench Image Heavy Scan: memory before the run | 376 MB | 272 to 445 MB |  | 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, measure: phys_footprint of the test process, after the fixture was made, pages: 60, runs: 3 |
| Bench Image Heavy Scan: peak memory during import | 376 MB | 272 to 445 MB |  | 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, measure: phys_footprint, sampled every 20 ms, pages: 60, runs: 3 |
| Bench Image Heavy Scan: peak memory from import until every page was read in full | 589 MB | 527 to 759 MB |  | 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, measure: phys_footprint, sampled every 20 ms, pages: 60, runs: 3 |
| Bench Image Heavy Scan: peak memory during open | 416 MB | 355 to 575 MB |  | 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, measure: phys_footprint, sampled every 20 ms, pages: 60, runs: 3 |
| Bench Image Heavy Scan: peak memory while jumping and annotating | 432 MB | 355 to 539 MB |  | 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, measure: phys_footprint, sampled every 20 ms, pages: 60, runs: 3 |
| Bench Image Heavy Scan: peak memory during export | 472 MB | 417 to 592 MB |  | 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, measure: phys_footprint, sampled every 20 ms, pages: 60, runs: 3 |
| Bench Image Heavy Scan: peak memory over the whole run | 589 MB | 527 to 759 MB |  | 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, measure: highest of the phase peaks, pages: 60, runs: 3 |
| Bench Image Heavy Scan: peak memory above the start of the run | 255 MB | 181 to 319 MB |  | 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, measure: overall peak minus the memory before the run; run 1 starts clean, later runs start with what earlier ones left, pages: 60, runs: 3 |
| Bench Text Heavy: file size | 1.4 MB |  |  | 3 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, pages: 200, runs: 3 |
| Bench Text Heavy: page count | 200 pages |  |  | 3 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, pages: 200, runs: 3 |
| Bench Text Heavy: import | 16 ms | 14 to 25 ms |  | 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, pages: 200, runs: 3, start: importPDF called, stop: notebook written and indexed; background text reading not included |
| Bench Text Heavy: time after import until every page has been read for search | 973 ms | 966 to 1,001 ms |  | 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, limit: 600 s, then the run moves on, pages: 200, polling: 10 ms, runs: 3, runs unfinished: 0, start: importPDF returned, stop: a text file exists for every page |
| Bench Text Heavy: time after import until every page has its careful reading | 998 ms | 989 to 1,025 ms |  | 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, limit: 600 s, then the run moves on, pages: 200, runs: 3, runs unfinished: 0, start: importPDF returned, stop: every page's text is stamped as read in full, not quickly |
| Bench Text Heavy: open to first page ready for ink | 38 ms | 38 to 47 ms |  | 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, pages: 200, reading: finished before opening, runs: 3, start: NotebookDocument.open called, stop: first page's canvas loaded (onFirstInk) |
| Bench Text Heavy: open to first page drawn | 38 ms | 38 to 47 ms |  | 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, pages: 200, polling: 2 ms, runs: 3, start: NotebookDocument.open called, stop: paper tiles of the pages in view drawn |
| Bench Text Heavy: open to first page usable | 38 ms | 38 to 47 ms |  | 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, pages: 200, reading: finished before opening, runs: 3, start: NotebookDocument.open called, stop: later of ink-ready and page-drawn |
| Bench Text Heavy: jump to a distant page | 24 ms | 22 to 30 ms |  | 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, from: page 1, layout: 7 landscape pages, 16 pages with /Rotate, pages: 200, runs: 3, start: scrollToPage called, stop: page's canvas loaded and paper drawn, to: page 151 |
| Bench Text Heavy: jump to the other annotated pages | 25 ms | 22 to 29 ms | 29 ms | 36 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, pages: 200, runs: 3, start: scrollToPage called, stop: page's canvas loaded and paper drawn |
| Bench Text Heavy: export | 2,129 ms | 2,114 to 2,164 ms |  | 9 | annotated pages: 6, export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, pages: 200, runs: 3, start: NotebookExporter.Input made from the open document, stop: export returned the PDF's URL |
| Bench Text Heavy: exported file size | 1.4 MB |  |  | 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, pages: 200, runs: 3 |
| Bench Text Heavy: memory before the run | 520 MB | 450 to 568 MB |  | 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, measure: phys_footprint of the test process, after the fixture was made, pages: 200, runs: 3 |
| Bench Text Heavy: peak memory during import | 520 MB | 450 to 569 MB |  | 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, measure: phys_footprint, sampled every 20 ms, pages: 200, runs: 3 |
| Bench Text Heavy: peak memory from import until every page was read in full | 544 MB | 475 to 568 MB |  | 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, measure: phys_footprint, sampled every 20 ms, pages: 200, runs: 3 |
| Bench Text Heavy: peak memory during open | 555 MB | 485 to 583 MB |  | 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, measure: phys_footprint, sampled every 20 ms, pages: 200, runs: 3 |
| Bench Text Heavy: peak memory while jumping and annotating | 601 MB | 531 to 629 MB |  | 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, measure: phys_footprint, sampled every 20 ms, pages: 200, runs: 3 |
| Bench Text Heavy: peak memory during export | 582 MB | 516 to 596 MB |  | 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, measure: phys_footprint, sampled every 20 ms, pages: 200, runs: 3 |
| Bench Text Heavy: peak memory over the whole run | 601 MB | 531 to 629 MB |  | 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, measure: highest of the phase peaks, pages: 200, runs: 3 |
| Bench Text Heavy: peak memory above the start of the run | 59 MB | 57 to 102 MB |  | 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, measure: overall peak minus the memory before the run; run 1 starts clean, later runs start with what earlier ones left, pages: 200, runs: 3 |

| Check | Passed | Conditions |
|---|---|---|
| Checkers: planted faults caught and good pages passed | 42 of 42 | pages: 7 made by hand: a good page, a wrong number, mirrored ink, missing ink, an upside-down page, a landscape page, ink on an unannotated page, readers: CGPDFDocument, PDFKit |
| Bench Image Heavy Scan: the fixture reads back as made | 6 of 6 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, pages: 60, readers: CGPDFDocument, PDFKit, runs: 3 |
| Bench Image Heavy Scan: pages moved as asked | 9 of 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, moves: 4 single-page moves, pages: 60, runs: 3 |
| Bench Image Heavy Scan: annotated pages kept both strokes until export | 54 of 54 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, pages: 60, runs: 3 |
| Bench Image Heavy Scan: exported page count | 18 of 18 | attempt: one reader, one run, export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, pages: 60, readers: CGPDFDocument, PDFKit, runs: 3 |
| Bench Image Heavy Scan: page order after the moves, read with CGPDFDocument | 540 of 540 | attempt: one exported page, one run, export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, method: coded mark read from rendered pixels, pages: 60, reader: CGPDFDocument, runs: 3 |
| Bench Image Heavy Scan: page orientation, read with CGPDFDocument | 540 of 540 | attempt: one exported page, one run, export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, method: shown size and an upright mark at the top left, pages: 60, reader: CGPDFDocument, runs: 3 |
| Bench Image Heavy Scan: annotation placement, read with CGPDFDocument | 540 of 540 | attempt: one exported page, one run, export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, method: colour bars found in rendered pixels, within 6 pt of where drawn; no ink on other pages, pages: 60, reader: CGPDFDocument, runs: 3 |
| Bench Image Heavy Scan: page order after the moves, read with PDFKit | 540 of 540 | attempt: one exported page, one run, export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, method: coded mark read from rendered pixels, pages: 60, reader: PDFKit, runs: 3 |
| Bench Image Heavy Scan: page orientation, read with PDFKit | 540 of 540 | attempt: one exported page, one run, export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, method: shown size and an upright mark at the top left, pages: 60, reader: PDFKit, runs: 3 |
| Bench Image Heavy Scan: annotation placement, read with PDFKit | 540 of 540 | attempt: one exported page, one run, export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, method: colour bars found in rendered pixels, within 6 pt of where drawn; no ink on other pages, pages: 60, reader: PDFKit, runs: 3 |
| Bench Text Heavy: the fixture reads back as made | 6 of 6 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, pages: 200, readers: CGPDFDocument, PDFKit, runs: 3 |
| Bench Text Heavy: pages moved as asked | 9 of 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, moves: 4 single-page moves, pages: 200, runs: 3 |
| Bench Text Heavy: annotated pages kept both strokes until export | 54 of 54 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, pages: 200, runs: 3 |
| Bench Text Heavy: exported page count | 18 of 18 | attempt: one reader, one run, export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, pages: 200, readers: CGPDFDocument, PDFKit, runs: 3 |
| Bench Text Heavy: page order after the moves, read with CGPDFDocument | 1800 of 1800 | attempt: one exported page, one run, export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, method: coded mark read from rendered pixels, pages: 200, reader: CGPDFDocument, runs: 3 |
| Bench Text Heavy: page orientation, read with CGPDFDocument | 1800 of 1800 | attempt: one exported page, one run, export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, method: shown size and an upright mark at the top left, pages: 200, reader: CGPDFDocument, runs: 3 |
| Bench Text Heavy: annotation placement, read with CGPDFDocument | 1800 of 1800 | attempt: one exported page, one run, export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, method: colour bars found in rendered pixels, within 6 pt of where drawn; no ink on other pages, pages: 200, reader: CGPDFDocument, runs: 3 |
| Bench Text Heavy: page order after the moves, read with PDFKit | 1800 of 1800 | attempt: one exported page, one run, export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, method: coded mark read from rendered pixels, pages: 200, reader: PDFKit, runs: 3 |
| Bench Text Heavy: page orientation, read with PDFKit | 1800 of 1800 | attempt: one exported page, one run, export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, method: shown size and an upright mark at the top left, pages: 200, reader: PDFKit, runs: 3 |
| Bench Text Heavy: annotation placement, read with PDFKit | 1800 of 1800 | attempt: one exported page, one run, export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, method: colour bars found in rendered pixels, within 6 pt of where drawn; no ink on other pages, pages: 200, reader: PDFKit, runs: 3 |
| Bench Text Heavy: page text survives export, read with PDFKit | 1800 of 1800 | attempt: one exported page, one run, export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, pages: 200, runs: 3 |

Procedure: [procedures/pdf.md](../../procedures/pdf.md)

## Saving, recovery and sync

### Saving and recovery

Do my notes survive a save that is cut short?

| Measure | Median | Range | p95 | n | Conditions |
|---|---|---|---|---|---|
| Recovered recording length against what was written | 53 ms | 51 to 54 ms | 54 ms | 24 | adopted: 8/8, level: unit (sound file copied while still open, opened in the same process), notices: Recording stopped at 0:01 when OwlLuna quit. What came before is kept. / Recording stopped at 0:02 when OwlLuna quit. What came before is kept. / Recording stopped at 0:03 when OwlLuna quit. What came before is kept., seconds: 2 to 4 |
| Save of 5 edited pages, small notebook | 25 ms | 18 to 34 ms | 33 ms | 30 | editedPages: 5, fileCache: warm, same process, inkBytesPerPage: 165367, pages: 10, strokesAddedPerPage: 20, strokesPerPage: 150+ |
| Reopen until the first page's ink is loaded, small notebook | 2.6 ms | 2.2 to 3.3 ms | 3.0 ms | 30 | editedPages: 5, fileCache: warm, same process, inkBytesPerPage: 165367, pages: 10, strokesAddedPerPage: 20, strokesPerPage: 150+ |
| Reopen until every page's ink is loaded, small notebook | 11 ms | 9.3 to 14 ms | 13 ms | 30 | editedPages: 5, fileCache: warm, same process, inkBytesPerPage: 165367, pages: 10, strokesAddedPerPage: 20, strokesPerPage: 150+ |
| Save of 5 edited pages, heavy notebook | 62 ms | 54 to 73 ms | 71 ms | 30 | editedPages: 5, fileCache: warm, same process, inkBytesPerPage: 328523, pages: 100, strokesAddedPerPage: 20, strokesPerPage: 500+ |
| Reopen until the first page's ink is loaded, heavy notebook | 12 ms | 12 to 13 ms | 13 ms | 30 | editedPages: 5, fileCache: warm, same process, inkBytesPerPage: 328523, pages: 100, strokesAddedPerPage: 20, strokesPerPage: 500+ |
| Reopen until every page's ink is loaded, heavy notebook | 212 ms | 210 to 219 ms | 218 ms | 30 | editedPages: 5, fileCache: warm, same process, inkBytesPerPage: 328523, pages: 100, strokesAddedPerPage: 20, strokesPerPage: 500+ |
| Process start after the kill until the notebook's pages are loaded | 5,441 ms | 5,401 to 5,802 ms |  | 6 | counted: launches where the app opened the notebook it had open itself, level: ui, openedByApp: 2/2, point: after-first-ink, start: the kernel's start time of the launched process, stop: every page of the notebook is loaded, timer: in the app |
| Process start after the kill until the notebook's pages are loaded | 5,484 ms | 5,442 to 5,512 ms |  | 6 | counted: launches where the app opened the notebook it had open itself, level: ui, openedByApp: 2/2, point: before-ink, start: the kernel's start time of the launched process, stop: every page of the notebook is loaded, timer: in the app |
| Process start after the kill until the notebook's pages are loaded | 5,572 ms | 5,461 to 5,973 ms |  | 6 | counted: launches where the app opened the notebook it had open itself, level: ui, openedByApp: 2/2, point: before-manifest, start: the kernel's start time of the launched process, stop: every page of the notebook is loaded, timer: in the app |
| Process start after the kill until the notebook's pages are loaded | 5,440 ms | 5,428 to 5,598 ms |  | 6 | counted: launches where the app opened the notebook it had open itself, level: ui, openedByApp: 2/2, point: after-manifest, start: the kernel's start time of the launched process, stop: every page of the notebook is loaded, timer: in the app |
| Process start after the kill until the notebook's pages are loaded | 5,451 ms | 5,385 to 5,485 ms |  | 6 | counted: launches where the app opened the notebook it had open itself, level: ui, openedByApp: 2/2, point: after-manifest-backup, start: the kernel's start time of the launched process, stop: every page of the notebook is loaded, timer: in the app |
| Back tapped until the editor has gone, saving 3 edited pages | 1,014 ms | 1,012 to 1,079 ms |  | 9 | level: ui, notebook: 3 ruled Letter pages, one stroke on each, start: Back tapped, stop: the editor's view has left the screen, once the cover has been dismissed, timer: in the app |
| The close's save | 4.6 ms | 4.5 to 4.9 ms |  | 9 | level: ui, notebook: 3 ruled Letter pages, one stroke on each, start: the save starts, stop: the save has written everything, timer: in the app |
| Notebook tapped until its first page's ink is on screen, same launch | 191 ms | 191 to 209 ms |  | 9 | level: ui, notebook: 3 ruled Letter pages, one stroke on each, start: the notebook tapped in the library, stop: the first page's ink is on screen, timer: in the app |
| Notebook tapped until its first page's ink is on screen, after a relaunch | 544 ms | 540 to 555 ms |  | 9 | level: ui, notebook: 3 ruled Letter pages, one stroke on each, start: the notebook tapped in the library, stop: the first page's ink is on screen, timer: in the app |

| Check | Passed | Conditions |
|---|---|---|
| Recording cut off before Stop, then reopened | 24 of 24 | adopted: 8/8, level: unit (sound file copied while still open, opened in the same process), notices: Recording stopped at 0:01 when OwlLuna quit. What came before is kept. / Recording stopped at 0:02 when OwlLuna quit. What came before is kept. / Recording stopped at 0:03 when OwlLuna quit. What came before is kept., seconds: 2 to 4 |
| Saved edits found on reopening, small notebook | 30 of 30 | editedPages: 5, fileCache: warm, same process, inkBytesPerPage: 165367, pages: 10, strokesAddedPerPage: 20, strokesPerPage: 150+ |
| Saved edits found on reopening, heavy notebook | 30 of 30 | editedPages: 5, fileCache: warm, same process, inkBytesPerPage: 328523, pages: 100, strokesAddedPerPage: 20, strokesPerPage: 500+ |
| Save cut short at before-ink, unit level | 60 of 60 | inkAddedKept: 0/60, level: unit (files copied at the point, opened in the same process), newPageKept: 0/20, newPageRecoveredAtEnd: 0/20, notices: , pageClearedKept: 0/20, pending: ink added on 3 pages, 1 page cleared, a new page with ink, a picture, a new title, pictureKept: 0/20, recoveredPaperDiffers: 0/20, titleKept: 0/20 |
| Save cut short at after-first-ink, unit level | 60 of 60 | inkAddedKept: 10/60, level: unit (files copied at the point, opened in the same process), newPageKept: 9/20, newPageRecoveredAtEnd: 9/20, notices: Recovered 1 page written just before the app last quit. It's at the end., pageClearedKept: 1/20, pending: ink added on 3 pages, 1 page cleared, a new page with ink, a picture, a new title, pictureKept: 0/20, recoveredPaperDiffers: 0/20, titleKept: 0/20 |
| Save cut short at before-manifest, unit level | 60 of 60 | inkAddedKept: 60/60, level: unit (files copied at the point, opened in the same process), newPageKept: 20/20, newPageRecoveredAtEnd: 20/20, notices: Recovered 1 page written just before the app last quit. It's at the end., pageClearedKept: 20/20, pending: ink added on 3 pages, 1 page cleared, a new page with ink, a picture, a new title, pictureKept: 0/20, recoveredPaperDiffers: 0/20, titleKept: 0/20 |
| Save cut short at after-manifest-backup, unit level | 60 of 60 | inkAddedKept: 60/60, level: unit (files copied at the point, opened in the same process), newPageKept: 20/20, newPageRecoveredAtEnd: 20/20, notices: Recovered 1 page written just before the app last quit. It's at the end., pageClearedKept: 20/20, pending: ink added on 3 pages, 1 page cleared, a new page with ink, a picture, a new title, pictureKept: 0/20, recoveredPaperDiffers: 0/20, titleKept: 0/20 |
| Save cut short at after-manifest, unit level | 60 of 60 | inkAddedKept: 60/60, level: unit (files copied at the point, opened in the same process), newPageKept: 20/20, newPageRecoveredAtEnd: 0/20, notices: , pageClearedKept: 20/20, pending: ink added on 3 pages, 1 page cleared, a new page with ink, a picture, a new title, pictureKept: 20/20, recoveredPaperDiffers: 0/20, titleKept: 20/20 |
| Save killed at after-first-ink, then launched again | 6 of 6 | confirmed: one stroke on pages 1 and 2 of 3, saved on going to the background, level: ui (SIGKILL in the background save, app launched again), newPageKept: 1/2, pending: a second stroke on pages 1 and 2, a new page 4 with a stroke, pendingInkKept: 1/4, recoveryMessageShown: 1/2, userSaw: Recovered 1 page written just before the app last quit. It's at the end. |
| Save killed at before-ink, then launched again | 6 of 6 | confirmed: one stroke on pages 1 and 2 of 3, saved on going to the background, level: ui (SIGKILL in the background save, app launched again), newPageKept: 0/2, pending: a second stroke on pages 1 and 2, a new page 4 with a stroke, pendingInkKept: 0/4, recoveryMessageShown: 0/2, userSaw: no message |
| Save killed at before-manifest, then launched again | 6 of 6 | confirmed: one stroke on pages 1 and 2 of 3, saved on going to the background, level: ui (SIGKILL in the background save, app launched again), newPageKept: 2/2, pending: a second stroke on pages 1 and 2, a new page 4 with a stroke, pendingInkKept: 4/4, recoveryMessageShown: 2/2, userSaw: Recovered 1 page written just before the app last quit. It's at the end. |
| Save killed at after-manifest, then launched again | 6 of 6 | confirmed: one stroke on pages 1 and 2 of 3, saved on going to the background, level: ui (SIGKILL in the background save, app launched again), newPageKept: 2/2, pending: a second stroke on pages 1 and 2, a new page 4 with a stroke, pendingInkKept: 4/4, recoveryMessageShown: 0/2, userSaw: no message |
| Save killed at after-manifest-backup, then launched again | 6 of 6 | confirmed: one stroke on pages 1 and 2 of 3, saved on going to the background, level: ui (SIGKILL in the background save, app launched again), newPageKept: 2/2, pending: a second stroke on pages 1 and 2, a new page 4 with a stroke, pendingInkKept: 4/4, recoveryMessageShown: 2/2, userSaw: Recovered 1 page written just before the app last quit. It's at the end. |
| Ink saved on closing is there on reopening, in the same launch and after a relaunch | 9 of 9 | level: ui, notebook: 3 ruled Letter pages, one stroke on each |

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
| Backup file size | 14 MB | 14 to 14 MB | 15 | librarySizeMB: 26.82, notebooks: 3, pages: 164, pdfPages: 40, pictures: 2, recordings: 1 (60 s, with transcript) |
| Library on disk, thumbnails left out | 27 MB |  | 3 | librarySizeMB: 26.82, notebooks: 3, pages: 164, pdfPages: 40, pictures: 2, recordings: 1 (60 s, with transcript) |
| Back up the library (save open notebooks, archive, read back) | 58 ms | 53 to 178 ms | 15 | librarySizeMB: 26.82, notebooks: 3, pages: 164, pdfPages: 40, pictures: 2, recordings: 1 (60 s, with transcript) |
| Restore into an empty library (unpack, move in, index) | 87 ms | 81 to 298 ms | 15 | librarySizeMB: 26.82, notebooks: 3, pages: 164, pdfPages: 40, pictures: 2, recordings: 1 (60 s, with transcript) |
| Memory added while backing up | 0.34 MB | 0.17 to 22 MB | 15 | footprintAtStartMB: 45 to 47, librarySizeMB: 26.82, measure: phys_footprint of the test process, sampled every 20 ms, highest above where the call started, notebooks: 3, pages: 164, pdfPages: 40, pictures: 2, recordings: 1 (60 s, with transcript) |
| Memory added while restoring | 0.38 MB | 0.27 to 1.6 MB | 15 | footprintAtStartMB: 45 to 47, librarySizeMB: 26.82, measure: phys_footprint of the test process, sampled every 20 ms, highest above where the call started, notebooks: 3, pages: 164, pdfPages: 40, pictures: 2, recordings: 1 (60 s, with transcript) |
| Backup file size, semester library | 1,062 MB | 1,061 to 1,062 MB | 9 | folders: 6, one a course, handwritingPages: 480 (60 to 100 a notebook, 120 to 250 strokes a page), librarySizeMB: 1095, notebooks: 10: 6 lecture notebooks and 4 PDF textbooks with notes, pages: 1380, pdfPages: 900 (4 PDFs of 150 to 300 pages, a figure on each page, ink on 13 pages of each), pictures: 24, about 3 MB each, recordings: 11, 10.7 h in all, each with a transcript |
| Library on disk, thumbnails left out, semester library | 1,095 MB | 1,095 to 1,095 MB | 3 | folders: 6, one a course, handwritingPages: 480 (60 to 100 a notebook, 120 to 250 strokes a page), librarySizeMB: 1095, notebooks: 10: 6 lecture notebooks and 4 PDF textbooks with notes, pages: 1380, pdfPages: 900 (4 PDFs of 150 to 300 pages, a figure on each page, ink on 13 pages of each), pictures: 24, about 3 MB each, recordings: 11, 10.7 h in all, each with a transcript |
| Back up the library (save open notebooks, archive, read back), semester library | 978 ms | 968 to 1,058 ms | 9 | folders: 6, one a course, handwritingPages: 480 (60 to 100 a notebook, 120 to 250 strokes a page), librarySizeMB: 1095, notebooks: 10: 6 lecture notebooks and 4 PDF textbooks with notes, pages: 1380, pdfPages: 900 (4 PDFs of 150 to 300 pages, a figure on each page, ink on 13 pages of each), pictures: 24, about 3 MB each, recordings: 11, 10.7 h in all, each with a transcript |
| Restore into an empty library (unpack, move in, index), semester library | 1,369 ms | 1,348 to 1,472 ms | 9 | folders: 6, one a course, handwritingPages: 480 (60 to 100 a notebook, 120 to 250 strokes a page), librarySizeMB: 1095, notebooks: 10: 6 lecture notebooks and 4 PDF textbooks with notes, pages: 1380, pdfPages: 900 (4 PDFs of 150 to 300 pages, a figure on each page, ink on 13 pages of each), pictures: 24, about 3 MB each, recordings: 11, 10.7 h in all, each with a transcript |
| Memory added while backing up, semester library | 0.33 MB | 0.20 to 0.33 MB | 9 | folders: 6, one a course, footprintAtStartMB: 53 to 59, handwritingPages: 480 (60 to 100 a notebook, 120 to 250 strokes a page), librarySizeMB: 1095, measure: phys_footprint of the test process, sampled every 20 ms, highest above where the call started, notebooks: 10: 6 lecture notebooks and 4 PDF textbooks with notes, pages: 1380, pdfPages: 900 (4 PDFs of 150 to 300 pages, a figure on each page, ink on 13 pages of each), pictures: 24, about 3 MB each, recordings: 11, 10.7 h in all, each with a transcript |
| Memory added while restoring, semester library | 3.0 MB | 3.0 to 17 MB | 9 | folders: 6, one a course, footprintAtStartMB: 53 to 59, handwritingPages: 480 (60 to 100 a notebook, 120 to 250 strokes a page), librarySizeMB: 1095, measure: phys_footprint of the test process, sampled every 20 ms, highest above where the call started, notebooks: 10: 6 lecture notebooks and 4 PDF textbooks with notes, pages: 1380, pdfPages: 900 (4 PDFs of 150 to 300 pages, a figure on each page, ink on 13 pages of each), pictures: 24, about 3 MB each, recordings: 11, 10.7 h in all, each with a transcript |

| Check | Passed | Conditions |
|---|---|---|
| Notebook, page and folder counts match | 15 of 15 | librarySizeMB: 26.82, notebooks: 3, pages: 164, pdfPages: 40, pictures: 2, recordings: 1 (60 s, with transcript) |
| Page order matches | 15 of 15 | librarySizeMB: 26.82, notebooks: 3, pages: 164, pdfPages: 40, pictures: 2, recordings: 1 (60 s, with transcript) |
| Ink files byte for byte and stroke data equal | 15 of 15 | librarySizeMB: 26.82, notebooks: 3, pages: 164, pdfPages: 40, pictures: 2, recordings: 1 (60 s, with transcript) |
| Pictures byte for byte, still decode at their size | 15 of 15 | librarySizeMB: 26.82, notebooks: 3, pages: 164, pdfPages: 40, pictures: 2, recordings: 1 (60 s, with transcript) |
| PDF byte for byte, same page count and text | 15 of 15 | librarySizeMB: 26.82, notebooks: 3, pages: 164, pdfPages: 40, pictures: 2, recordings: 1 (60 s, with transcript) |
| Audio byte for byte, same duration, still plays | 15 of 15 | librarySizeMB: 26.82, notebooks: 3, pages: 164, pdfPages: 40, pictures: 2, recordings: 1 (60 s, with transcript) |
| Transcripts equal and searchable | 15 of 15 | librarySizeMB: 26.82, notebooks: 3, pages: 164, pdfPages: 40, pictures: 2, recordings: 1 (60 s, with transcript) |
| Recognised text kept | 15 of 15 | librarySizeMB: 26.82, notebooks: 3, pages: 164, pdfPages: 40, pictures: 2, recordings: 1 (60 s, with transcript) |
| Every restored notebook opens with no notice and every page reads | 15 of 15 | librarySizeMB: 26.82, notebooks: 3, pages: 164, pdfPages: 40, pictures: 2, recordings: 1 (60 s, with transcript) |
| Notebook, page and folder counts match, semester library | 9 of 9 | folders: 6, one a course, handwritingPages: 480 (60 to 100 a notebook, 120 to 250 strokes a page), librarySizeMB: 1095, notebooks: 10: 6 lecture notebooks and 4 PDF textbooks with notes, pages: 1380, pdfPages: 900 (4 PDFs of 150 to 300 pages, a figure on each page, ink on 13 pages of each), pictures: 24, about 3 MB each, recordings: 11, 10.7 h in all, each with a transcript |
| Page order matches, semester library | 9 of 9 | folders: 6, one a course, handwritingPages: 480 (60 to 100 a notebook, 120 to 250 strokes a page), librarySizeMB: 1095, notebooks: 10: 6 lecture notebooks and 4 PDF textbooks with notes, pages: 1380, pdfPages: 900 (4 PDFs of 150 to 300 pages, a figure on each page, ink on 13 pages of each), pictures: 24, about 3 MB each, recordings: 11, 10.7 h in all, each with a transcript |
| Ink files byte for byte and stroke data equal, semester library | 9 of 9 | folders: 6, one a course, handwritingPages: 480 (60 to 100 a notebook, 120 to 250 strokes a page), librarySizeMB: 1095, notebooks: 10: 6 lecture notebooks and 4 PDF textbooks with notes, pages: 1380, pdfPages: 900 (4 PDFs of 150 to 300 pages, a figure on each page, ink on 13 pages of each), pictures: 24, about 3 MB each, recordings: 11, 10.7 h in all, each with a transcript |
| Pictures byte for byte, still decode at their size, semester library | 9 of 9 | folders: 6, one a course, handwritingPages: 480 (60 to 100 a notebook, 120 to 250 strokes a page), librarySizeMB: 1095, notebooks: 10: 6 lecture notebooks and 4 PDF textbooks with notes, pages: 1380, pdfPages: 900 (4 PDFs of 150 to 300 pages, a figure on each page, ink on 13 pages of each), pictures: 24, about 3 MB each, recordings: 11, 10.7 h in all, each with a transcript |
| PDF byte for byte, same page count and text, semester library | 9 of 9 | folders: 6, one a course, handwritingPages: 480 (60 to 100 a notebook, 120 to 250 strokes a page), librarySizeMB: 1095, notebooks: 10: 6 lecture notebooks and 4 PDF textbooks with notes, pages: 1380, pdfPages: 900 (4 PDFs of 150 to 300 pages, a figure on each page, ink on 13 pages of each), pictures: 24, about 3 MB each, recordings: 11, 10.7 h in all, each with a transcript |
| Audio byte for byte, same duration, still plays, semester library | 9 of 9 | folders: 6, one a course, handwritingPages: 480 (60 to 100 a notebook, 120 to 250 strokes a page), librarySizeMB: 1095, notebooks: 10: 6 lecture notebooks and 4 PDF textbooks with notes, pages: 1380, pdfPages: 900 (4 PDFs of 150 to 300 pages, a figure on each page, ink on 13 pages of each), pictures: 24, about 3 MB each, recordings: 11, 10.7 h in all, each with a transcript |
| Transcripts equal and searchable, semester library | 9 of 9 | folders: 6, one a course, handwritingPages: 480 (60 to 100 a notebook, 120 to 250 strokes a page), librarySizeMB: 1095, notebooks: 10: 6 lecture notebooks and 4 PDF textbooks with notes, pages: 1380, pdfPages: 900 (4 PDFs of 150 to 300 pages, a figure on each page, ink on 13 pages of each), pictures: 24, about 3 MB each, recordings: 11, 10.7 h in all, each with a transcript |
| Recognised text kept, semester library | 9 of 9 | folders: 6, one a course, handwritingPages: 480 (60 to 100 a notebook, 120 to 250 strokes a page), librarySizeMB: 1095, notebooks: 10: 6 lecture notebooks and 4 PDF textbooks with notes, pages: 1380, pdfPages: 900 (4 PDFs of 150 to 300 pages, a figure on each page, ink on 13 pages of each), pictures: 24, about 3 MB each, recordings: 11, 10.7 h in all, each with a transcript |
| Every restored notebook opens with no notice and every page reads, semester library | 9 of 9 | folders: 6, one a course, handwritingPages: 480 (60 to 100 a notebook, 120 to 250 strokes a page), librarySizeMB: 1095, notebooks: 10: 6 lecture notebooks and 4 PDF textbooks with notes, pages: 1380, pdfPages: 900 (4 PDFs of 150 to 300 pages, a figure on each page, ink on 13 pages of each), pictures: 24, about 3 MB each, recordings: 11, 10.7 h in all, each with a transcript |

Procedure: [procedures/backup-restore.md](../../procedures/backup-restore.md)

### Write Together

How quickly does ink reach someone writing with me?

Pending. Write Together isn't built yet, so it will be measured once it is.

Procedure: [procedures/write-together.md](../../procedures/write-together.md)

## Notes

- backup-restore/backup-memory: conditions differed between repeats; the first are kept
- backup-restore/restore-memory: conditions differed between repeats; the first are kept
- persistence/cut-unit-after-first-ink: conditions differed between repeats; the first are kept
- persistence/kill-after-first-ink: conditions differed between repeats; the first are kept
