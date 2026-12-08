# Benchmark run 2026-12-06-automated

- Date: 2026-12-06
- OwlLuna version: 1.0
- Build: 9
- Commit: b69660b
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
| Cold launch: process start to the app delegate's didFinishLaunching, the part before the app's own code runs | 2,438 ms | 2,427 to 2,456 ms | 15 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch: process start to the first frame of the library or editor | 5,000 ms | 4,657 to 5,105 ms | 15 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch: process start to the reopened page's ink on screen, ready to write on | 5,884 ms | 5,808 to 5,973 ms | 15 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch: the app's own code starting to the first frame of the library or editor, leaving out the time before it | 2,567 ms | 2,216 to 2,663 ms | 15 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch: the app's own code starting to the reopened page's ink on screen, leaving out the time before it | 3,457 ms | 3,367 to 3,533 ms | 15 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch, within the app's own time: the window and root view are built and the app's models are made | 671 ms | 666 to 675 ms | 15 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch, within the app's own time: the library index is brought up to date with the notebooks on disk | 1,143 ms | 1,107 to 1,227 ms | 15 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch, within the app's own time: the journal, smart shelves, writing activity and flashcards are loaded | 511 ms | 341 to 614 ms | 15 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch, within the app's own time: the last open notebook is found and its editor is asked for | 63 ms | 49 to 110 ms | 15 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch, within the app's own time: the editor is put on screen | 132 ms | 118 to 176 ms | 15 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch, within the app's own time: the notebook's manifest is read | 81 ms | 63 to 128 ms | 15 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch, within the app's own time: the editor and page stack are built and page 1's ink file is read | 759 ms | 661 to 799 ms | 15 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch, within the app's own time: page 1's ink is drawn on screen | 106 ms | 77 to 122 ms | 15 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch: the first stroke's end to the stroke in the page's ink file on disk | 918 ms | 746 to 1,319 ms | 15 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch: ready to write plus stroke end to saved, leaving out the wait for the touch and the drag | 6,821 ms | 6,562 to 7,273 ms | 15 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Return to the app: the move to the foreground to the first frame, already able to take ink | 185 ms | 179 to 196 ms | 15 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Return to the app: the first stroke's end to the stroke in the page's ink file on disk | 1,230 ms | 1,226 to 1,317 ms | 15 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Return to the app: first frame plus stroke end to saved | 1,416 ms | 1,408 to 1,505 ms | 15 | notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Cold launch: process start to the app delegate's didFinishLaunching, the part before the app's own code runs | 2,441 ms | 2,430 to 2,453 ms | 15 | notebook: 3 pages of 50 strokes |
| Cold launch: process start to the first frame of the library or editor | 4,819 ms | 4,657 to 5,576 ms | 15 | notebook: 3 pages of 50 strokes |
| Cold launch: process start to the reopened page's ink on screen, ready to write on | 5,804 ms | 5,726 to 5,884 ms | 15 | notebook: 3 pages of 50 strokes |
| Cold launch: the app's own code starting to the first frame of the library or editor, leaving out the time before it | 2,372 ms | 2,215 to 3,136 ms | 15 | notebook: 3 pages of 50 strokes |
| Cold launch: the app's own code starting to the reopened page's ink on screen, leaving out the time before it | 3,365 ms | 3,293 to 3,446 ms | 15 | notebook: 3 pages of 50 strokes |
| Cold launch, within the app's own time: the window and root view are built and the app's models are made | 667 ms | 662 to 671 ms | 15 | notebook: 3 pages of 50 strokes |
| Cold launch, within the app's own time: the library index is brought up to date with the notebooks on disk | 1,134 ms | 1,094 to 1,209 ms | 15 | notebook: 3 pages of 50 strokes |
| Cold launch, within the app's own time: the journal, smart shelves, writing activity and flashcards are loaded | 497 ms | 397 to 574 ms | 15 | notebook: 3 pages of 50 strokes |
| Cold launch, within the app's own time: the last open notebook is found and its editor is asked for | 62 ms | 46 to 104 ms | 15 | notebook: 3 pages of 50 strokes |
| Cold launch, within the app's own time: the editor is put on screen | 133 ms | 121 to 146 ms | 15 | notebook: 3 pages of 50 strokes |
| Cold launch, within the app's own time: the notebook's manifest is read | 85 ms | 61 to 98 ms | 15 | notebook: 3 pages of 50 strokes |
| Cold launch, within the app's own time: the editor and page stack are built and page 1's ink file is read | 741 ms | 662 to 792 ms | 15 | notebook: 3 pages of 50 strokes |
| Cold launch, within the app's own time: page 1's ink is drawn on screen | 40 ms | 28 to 63 ms | 15 | notebook: 3 pages of 50 strokes |
| Cold launch: the first stroke's end to the stroke in the page's ink file on disk | 953 ms | 691 to 1,043 ms | 15 | notebook: 3 pages of 50 strokes |
| Cold launch: ready to write plus stroke end to saved, leaving out the wait for the touch and the drag | 6,768 ms | 6,510 to 6,837 ms | 15 | notebook: 3 pages of 50 strokes |
| Return to the app: the move to the foreground to the first frame, already able to take ink | 180 ms | 173 to 193 ms | 15 | notebook: 3 pages of 50 strokes |
| Return to the app: the first stroke's end to the stroke in the page's ink file on disk | 1,320 ms | 1,219 to 1,330 ms | 15 | notebook: 3 pages of 50 strokes |
| Return to the app: first frame plus stroke end to saved | 1,497 ms | 1,411 to 1,512 ms | 15 | notebook: 3 pages of 50 strokes |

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
| First Vision read in the test process, one printed line | 489 ms | 487 to 680 ms |  | 3 | recognition: Vision accurate, language correction on, language detected |
| Time from saving a closed notebook's new page to a search returning it | 671 ms | 647 to 836 ms |  | 18 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: en, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, stalls over 30 s: 0, style: cursive, words: 138 |
| Transcript words read exactly, per page | 90 % | 67 to 100 % |  | 18 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: en, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: cursive, words: 138 |
| Character edits per transcript character, per page | 1.7 % | 0.00 to 9.0 % |  | 18 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: en, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: cursive, words: 138 |
| Time from saving a closed notebook's new page to a search returning it | 675 ms | 649 to 713 ms |  | 18 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: de, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, stalls over 30 s: 0, style: cursive, words: 136 |
| Transcript words read exactly, per page | 75 % | 48 to 95 % |  | 18 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: de, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: cursive, words: 136 |
| Character edits per transcript character, per page | 7.5 % | 0.67 to 20 % |  | 18 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: de, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: cursive, words: 136 |
| Time from saving a closed notebook's new page to a search returning it | 685 ms | 658 to 704 ms |  | 15 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: fr, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, stalls over 30 s: 0, style: cursive, words: 158 |
| Transcript words read exactly, per page | 81 % | 38 to 100 % |  | 18 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: fr, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: cursive, words: 158 |
| Character edits per transcript character, per page | 4.0 % | 0.00 to 17 % |  | 18 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: fr, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: cursive, words: 158 |
| Time from saving a closed notebook's new page to a search returning it | 686 ms | 652 to 696 ms |  | 18 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: es, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, stalls over 30 s: 0, style: cursive, words: 150 |
| Transcript words read exactly, per page | 88 % | 79 to 96 % |  | 18 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: es, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: cursive, words: 150 |
| Character edits per transcript character, per page | 2.3 % | 0.67 to 7.0 % |  | 18 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: es, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: cursive, words: 150 |
| Transcript words read exactly, per page, in one font | 93 % | 84 to 100 % | 100 % | 36 | font: Snell Roundhand, handwriting: synthetic, languages: en, de, fr, es, style: cursive |
| Transcript words read exactly, per page, in one font | 74 % | 38 to 88 % | 88 % | 36 | font: Zapfino, handwriting: synthetic, languages: en, de, fr, es, style: cursive |
| Time for one library search, notebooks then pages | 1.2 ms | 0.31 to 1.5 ms | 1.4 ms | 216 | handwriting: synthetic, library: 4 notebooks, 12 handwritten pages, style: cursive |
| Time from saving a closed notebook's new page to a search returning it | 679 ms | 662 to 694 ms |  | 18 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: en, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, stalls over 30 s: 0, style: print, words: 138 |
| Transcript words read exactly, per page | 100 % | 92 to 100 % |  | 18 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: en, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: print, words: 138 |
| Character edits per transcript character, per page | 0.00 % | 0.00 to 1.4 % |  | 18 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: en, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: print, words: 138 |
| Time from saving a closed notebook's new page to a search returning it | 681 ms | 662 to 697 ms |  | 18 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: de, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, stalls over 30 s: 0, style: print, words: 136 |
| Transcript words read exactly, per page | 95 % | 92 to 96 % |  | 18 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: de, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: print, words: 136 |
| Character edits per transcript character, per page | 0.71 % | 0.67 to 1.4 % |  | 18 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: de, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: print, words: 136 |
| Time from saving a closed notebook's new page to a search returning it | 684 ms | 669 to 701 ms |  | 18 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: fr, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, stalls over 30 s: 0, style: print, words: 158 |
| Transcript words read exactly, per page | 100 % | 92 to 100 % |  | 18 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: fr, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: print, words: 158 |
| Character edits per transcript character, per page | 0.00 % | 0.00 to 1.2 % |  | 18 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: fr, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: print, words: 158 |
| Time from saving a closed notebook's new page to a search returning it | 680 ms | 666 to 704 ms |  | 18 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: es, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, stalls over 30 s: 0, style: print, words: 150 |
| Transcript words read exactly, per page | 96 % | 92 to 100 % |  | 18 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: es, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: print, words: 150 |
| Character edits per transcript character, per page | 0.66 % | 0.00 to 1.4 % |  | 18 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: es, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: print, words: 150 |
| Transcript words read exactly, per page, in one font | 98 % | 92 to 100 % | 100 % | 36 | font: Bradley Hand, handwriting: synthetic, languages: en, de, fr, es, style: print |
| Transcript words read exactly, per page, in one font | 96 % | 92 to 100 % | 100 % | 36 | font: Noteworthy, handwriting: synthetic, languages: en, de, fr, es, style: print |
| Time for one library search, notebooks then pages | 1.2 ms | 0.36 to 1.4 ms | 1.3 ms | 216 | handwriting: synthetic, library: 4 notebooks, 12 handwritten pages, style: print |

| Check | Passed | Conditions |
|---|---|---|
| New pages a search for one of their own words returned | 18 of 18 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: en, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: cursive, words: 138 |
| Searches that list the expected page | 48 of 54 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: en, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: cursive, words: 138 |
| Searches that list the expected page first | 48 of 54 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: en, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: cursive, words: 138 |
| New pages a search for one of their own words returned | 18 of 18 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: de, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: cursive, words: 136 |
| Searches that list the expected page | 30 of 54 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: de, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: cursive, words: 136 |
| Searches that list the expected page first | 30 of 54 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: de, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: cursive, words: 136 |
| New pages a search for one of their own words returned | 15 of 18 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: fr, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: cursive, words: 158 |
| Searches that list the expected page | 36 of 54 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: fr, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: cursive, words: 158 |
| Searches that list the expected page first | 36 of 54 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: fr, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: cursive, words: 158 |
| New pages a search for one of their own words returned | 18 of 18 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: es, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: cursive, words: 150 |
| Searches that list the expected page | 51 of 54 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: es, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: cursive, words: 150 |
| Searches that list the expected page first | 51 of 54 | fonts: Snell Roundhand, Zapfino, handwriting: synthetic, language: es, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: cursive, words: 150 |
| New pages a search for one of their own words returned | 18 of 18 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: en, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: print, words: 138 |
| Searches that list the expected page | 54 of 54 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: en, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: print, words: 138 |
| Searches that list the expected page first | 54 of 54 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: en, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: print, words: 138 |
| New pages a search for one of their own words returned | 18 of 18 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: de, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: print, words: 136 |
| Searches that list the expected page | 51 of 54 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: de, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: print, words: 136 |
| Searches that list the expected page first | 51 of 54 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: de, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: print, words: 136 |
| New pages a search for one of their own words returned | 18 of 18 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: fr, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: print, words: 158 |
| Searches that list the expected page | 54 of 54 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: fr, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: print, words: 158 |
| Searches that list the expected page first | 54 of 54 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: fr, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: print, words: 158 |
| New pages a search for one of their own words returned | 18 of 18 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: es, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: print, words: 150 |
| Searches that list the expected page | 54 of 54 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: es, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: print, words: 150 |
| Searches that list the expected page first | 54 of 54 | fonts: Bradley Hand, Noteworthy, handwriting: synthetic, language: es, pages: 6, paper: Letter, blank, recognition: Vision accurate, language correction on, language detected, style: print, words: 150 |
- Searches that list the expected page: Snell Roundhand, en page 2: coal
- Searches that list the expected page: Zapfino, en page 3: calculator
- Searches that list the expected page: Snell Roundhand, en page 2: coal
- Searches that list the expected page: Zapfino, en page 3: calculator
- Searches that list the expected page: Snell Roundhand, en page 2: coal
- Searches that list the expected page: Zapfino, en page 3: calculator
- Searches that list the expected page first: Snell Roundhand, en page 2: coal didn't list it
- Searches that list the expected page first: Zapfino, en page 3: calculator didn't list it
- Searches that list the expected page first: Snell Roundhand, en page 2: coal didn't list it
- Searches that list the expected page first: Zapfino, en page 3: calculator didn't list it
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
- Searches that list the expected page: Snell Roundhand, de page 1: Zellkern
- Searches that list the expected page: Snell Roundhand, de page 2: Aufsatz
- Searches that list the expected page: Zapfino, de page 1: Zellkern
- Searches that list the expected page: Zapfino, de page 1: "kleinste Einheit"
- Searches that list the expected page: Zapfino, de page 2: Aufsatz
- Searches that list the expected page: Zapfino, de page 2: "zwei Teilen"
- Searches that list the expected page: Zapfino, de page 3: Brücke
- Searches that list the expected page: Zapfino, de page 3: "zwölf Meter"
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
- Searches that list the expected page first: Snell Roundhand, de page 1: Zellkern didn't list it
- Searches that list the expected page first: Snell Roundhand, de page 2: Aufsatz didn't list it
- Searches that list the expected page first: Zapfino, de page 1: Zellkern didn't list it
- Searches that list the expected page first: Zapfino, de page 1: "kleinste Einheit" didn't list it
- Searches that list the expected page first: Zapfino, de page 2: Aufsatz didn't list it
- Searches that list the expected page first: Zapfino, de page 2: "zwei Teilen" didn't list it
- Searches that list the expected page first: Zapfino, de page 3: Brücke didn't list it
- Searches that list the expected page first: Zapfino, de page 3: "zwölf Meter" didn't list it
- Searches that list the expected page first: Snell Roundhand, de page 1: Zellkern didn't list it
- Searches that list the expected page first: Snell Roundhand, de page 2: Aufsatz didn't list it
- Searches that list the expected page first: Zapfino, de page 1: Zellkern didn't list it
- Searches that list the expected page first: Zapfino, de page 1: "kleinste Einheit" didn't list it
- Searches that list the expected page first: Zapfino, de page 2: Aufsatz didn't list it
- Searches that list the expected page first: Zapfino, de page 2: "zwei Teilen" didn't list it
- Searches that list the expected page first: Zapfino, de page 3: Brücke didn't list it
- Searches that list the expected page first: Zapfino, de page 3: "zwölf Meter" didn't list it
- New pages a search for one of their own words returned: Zapfino, fr page 3: none of its search words found it; read as "Te réaction chinique lidere de la chaler. Lumagnésien brilo aves une flanno blanches 'lfact porter des lenates de protecion Noter la températuve chaque mirate"
- New pages a search for one of their own words returned: Zapfino, fr page 3: none of its search words found it; read as "Te réaction chinique lidere de la chaler. Lumagnésien brilo aves une flanno blanches 'lfact porter des lenates de protecion Noter la températuve chaque mirate"
- New pages a search for one of their own words returned: Zapfino, fr page 3: none of its search words found it; read as "Te réaction chinique lidere de la chaler. Lumagnésien brilo aves une flanno blanches 'lfact porter des lenates de protecion Noter la températuve chaque mirate"
- Searches that list the expected page: Snell Roundhand, fr page 2: Valjean
- Searches that list the expected page: Zapfino, fr page 2: Valjean
- Searches that list the expected page: Zapfino, fr page 2: "morceau de pain"
- Searches that list the expected page: Zapfino, fr page 3: magnésium
- Searches that list the expected page: Zapfino, fr page 3: lunettes
- Searches that list the expected page: Zapfino, fr page 3: "flamme blanche"
- Searches that list the expected page: Snell Roundhand, fr page 2: Valjean
- Searches that list the expected page: Zapfino, fr page 2: Valjean
- Searches that list the expected page: Zapfino, fr page 2: "morceau de pain"
- Searches that list the expected page: Zapfino, fr page 3: magnésium
- Searches that list the expected page: Zapfino, fr page 3: lunettes
- Searches that list the expected page: Zapfino, fr page 3: "flamme blanche"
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
- Searches that list the expected page first: Snell Roundhand, fr page 2: Valjean didn't list it
- Searches that list the expected page first: Zapfino, fr page 2: Valjean didn't list it
- Searches that list the expected page first: Zapfino, fr page 2: "morceau de pain" didn't list it
- Searches that list the expected page first: Zapfino, fr page 3: magnésium didn't list it
- Searches that list the expected page first: Zapfino, fr page 3: lunettes didn't list it
- Searches that list the expected page first: Zapfino, fr page 3: "flamme blanche" didn't list it
- Searches that list the expected page first: Snell Roundhand, fr page 2: Valjean didn't list it
- Searches that list the expected page first: Zapfino, fr page 2: Valjean didn't list it
- Searches that list the expected page first: Zapfino, fr page 2: "morceau de pain" didn't list it
- Searches that list the expected page first: Zapfino, fr page 3: magnésium didn't list it
- Searches that list the expected page first: Zapfino, fr page 3: lunettes didn't list it
- Searches that list the expected page first: Zapfino, fr page 3: "flamme blanche" didn't list it
- Searches that list the expected page: Zapfino, es page 1: Amazonas
- Searches that list the expected page: Zapfino, es page 1: Amazonas
- Searches that list the expected page: Zapfino, es page 1: Amazonas
- Searches that list the expected page first: Zapfino, es page 1: Amazonas didn't list it
- Searches that list the expected page first: Zapfino, es page 1: Amazonas didn't list it
- Searches that list the expected page first: Zapfino, es page 1: Amazonas didn't list it
- Searches that list the expected page: Noteworthy, de page 2: "zwei Teilen"
- Searches that list the expected page: Noteworthy, de page 2: "zwei Teilen"
- Searches that list the expected page: Noteworthy, de page 2: "zwei Teilen"
- Searches that list the expected page first: Noteworthy, de page 2: "zwei Teilen" didn't list it
- Searches that list the expected page first: Noteworthy, de page 2: "zwei Teilen" didn't list it
- Searches that list the expected page first: Noteworthy, de page 2: "zwei Teilen" didn't list it

Procedure: [procedures/handwriting-search.md](../../procedures/handwriting-search.md)

## Canvas, PDFs and documents

### Memory and canvas recycling

Does a long, ink-heavy notebook stay light on memory?

Conditions for every row: fixture: V2StressFixture, narrow ruled Letter pages, pages: 100, scroll: 0.6 of the viewport every 30 ms, top to bottom and back, strokes: 1,000 on page 1, 500 on each other page, 50,500 in all, window: 834x1194 pt

| Measure | Median | Range | n | Conditions |
|---|---|---|---|---|
| Memory before the notebook opens | 220 MB | 219 to 226 MB | 3 |  |
| Memory with the notebook open at page 1 | 256 MB | 256 to 263 MB | 3 |  |
| Peak memory during each pass at 1x | 312 MB | 311 to 319 MB | 9 | passes: 3, zoom: 1x |
| Memory 1 s after each pass at 1x, in pass order | 302 MB | 301 to 308 MB | 9 | passes: 3, zoom: 1x |
| Most page canvases attached at once in each pass at 1x | 5 canvases |  | 9 | passes: 3, zoom: 1x |
| Pages whose ink is held in memory after each pass at 1x | 24 pages |  | 9 | passes: 3, zoom: 1x |
| Peak memory during each pass at 5x | 310 MB | 309 to 316 MB | 6 | passes: 2, zoom: 5x |
| Memory 1 s after each pass at 5x, in pass order | 302 MB | 300 to 308 MB | 6 | passes: 2, zoom: 5x |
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
| Longest main-thread block in each pan | 3.9 ms | 3.0 to 5.3 ms | 4.8 ms | 27 |
| Longest main-thread block in each pinch, its end included | 5.9 ms | 4.3 to 13 ms | 11 ms | 69 |
| Time the end of a pinch holds the main thread while the board is laid out at the new scale | 2.5 ms | 2.0 to 3.7 ms | 3.4 ms | 69 |
| From the end of a pinch in until the board's canvas has drawn what it shows at the new scale | 25 ms | 23 to 59 ms | 58 ms | 30 |
| From the end of a pinch out until the board's canvas has drawn what it shows at the new scale | 34 ms | 28 to 399 ms | 399 ms | 39 |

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
| Bench Image Heavy Scan: file size | 55 MB |  |  | 3 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, pages: 60, runs: 3 |
| Bench Image Heavy Scan: page count | 60 pages |  |  | 3 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, pages: 60, runs: 3 |
| Bench Image Heavy Scan: import | 22 ms | 21 to 24 ms |  | 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, pages: 60, runs: 3, start: importPDF called, stop: notebook written and indexed; background text reading not included |
| Bench Image Heavy Scan: time after import until every page has been read for search | 17,171 ms | 17,059 to 17,537 ms |  | 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, limit: 60 s, then the run moves on, pages: 60, runs: 3, runs unfinished: 0, start: importPDF returned, stop: a text file exists for every page |
| Bench Image Heavy Scan: open to first page ready for ink | 33 ms | 29 to 37 ms |  | 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, pages: 60, reading: finished before opening, runs: 3, start: NotebookDocument.open called, stop: first page's canvas loaded (onFirstInk) |
| Bench Image Heavy Scan: open to first page drawn | 122 ms | 120 to 126 ms |  | 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, pages: 60, polling: 2 ms, runs: 3, start: NotebookDocument.open called, stop: paper tiles of the pages in view drawn |
| Bench Image Heavy Scan: open to first page usable | 122 ms | 120 to 126 ms |  | 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, pages: 60, reading: finished before opening, runs: 3, start: NotebookDocument.open called, stop: later of ink-ready and page-drawn |
| Bench Image Heavy Scan: jump to a distant page | 149 ms | 148 to 154 ms |  | 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, from: page 1, layout: 2 landscape pages, 5 pages with /Rotate, pages: 60, runs: 3, start: scrollToPage called, stop: page's canvas loaded and paper drawn, to: page 46 |
| Bench Image Heavy Scan: jump to the other annotated pages | 144 ms | 138 to 157 ms | 152 ms | 36 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, pages: 60, runs: 3, start: scrollToPage called, stop: page's canvas loaded and paper drawn |
| Bench Image Heavy Scan: export | 2,994 ms | 2,956 to 3,019 ms |  | 9 | annotated pages: 6, export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, pages: 60, runs: 3, start: NotebookExporter.Input made from the open document, stop: export returned the PDF's URL |
| Bench Image Heavy Scan: exported file size | 55 MB |  |  | 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, pages: 60, runs: 3 |
| Bench Image Heavy Scan: memory before the run | 367 MB | 273 to 463 MB |  | 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, measure: phys_footprint of the test process, after the fixture was made, pages: 60, runs: 3 |
| Bench Image Heavy Scan: peak memory during import | 367 MB | 273 to 463 MB |  | 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, measure: phys_footprint, sampled every 20 ms, pages: 60, runs: 3 |
| Bench Image Heavy Scan: peak memory during open | 412 MB | 343 to 532 MB |  | 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, measure: phys_footprint, sampled every 20 ms, pages: 60, runs: 3 |
| Bench Image Heavy Scan: peak memory while jumping and annotating | 392 MB | 320 to 520 MB |  | 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, measure: phys_footprint, sampled every 20 ms, pages: 60, runs: 3 |
| Bench Image Heavy Scan: peak memory during export | 461 MB | 410 to 578 MB |  | 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, measure: phys_footprint, sampled every 20 ms, pages: 60, runs: 3 |
| Bench Image Heavy Scan: peak memory over the whole run | 461 MB | 410 to 578 MB |  | 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, measure: highest of the phase peaks, pages: 60, runs: 3 |
| Bench Image Heavy Scan: peak memory above the start of the run | 115 MB | 88 to 140 MB |  | 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: image-heavy scan, layout: 2 landscape pages, 5 pages with /Rotate, measure: overall peak minus the memory before the run; run 1 starts clean, later runs start with what earlier ones left, pages: 60, runs: 3 |
| Bench Text Heavy: file size | 1.4 MB |  |  | 3 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, pages: 200, runs: 3 |
| Bench Text Heavy: page count | 200 pages |  |  | 3 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, pages: 200, runs: 3 |
| Bench Text Heavy: import | 20 ms | 15 to 24 ms |  | 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, pages: 200, runs: 3, start: importPDF called, stop: notebook written and indexed; background text reading not included |
| Bench Text Heavy: time after import until every page has been read for search | 994 ms | 984 to 1,055 ms |  | 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, limit: 60 s, then the run moves on, pages: 200, runs: 3, runs unfinished: 0, start: importPDF returned, stop: a text file exists for every page |
| Bench Text Heavy: open to first page ready for ink | 40 ms | 39 to 46 ms |  | 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, pages: 200, reading: finished before opening, runs: 3, start: NotebookDocument.open called, stop: first page's canvas loaded (onFirstInk) |
| Bench Text Heavy: open to first page drawn | 40 ms | 39 to 43 ms |  | 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, pages: 200, polling: 2 ms, runs: 3, start: NotebookDocument.open called, stop: paper tiles of the pages in view drawn |
| Bench Text Heavy: open to first page usable | 40 ms | 39 to 46 ms |  | 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, pages: 200, reading: finished before opening, runs: 3, start: NotebookDocument.open called, stop: later of ink-ready and page-drawn |
| Bench Text Heavy: jump to a distant page | 27 ms | 21 to 28 ms |  | 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, from: page 1, layout: 7 landscape pages, 16 pages with /Rotate, pages: 200, runs: 3, start: scrollToPage called, stop: page's canvas loaded and paper drawn, to: page 151 |
| Bench Text Heavy: jump to the other annotated pages | 25 ms | 21 to 32 ms | 28 ms | 36 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, pages: 200, runs: 3, start: scrollToPage called, stop: page's canvas loaded and paper drawn |
| Bench Text Heavy: export | 2,156 ms | 2,131 to 2,184 ms |  | 9 | annotated pages: 6, export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, pages: 200, runs: 3, start: NotebookExporter.Input made from the open document, stop: export returned the PDF's URL |
| Bench Text Heavy: exported file size | 1.4 MB |  |  | 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, pages: 200, runs: 3 |
| Bench Text Heavy: memory before the run | 534 MB | 484 to 563 MB |  | 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, measure: phys_footprint of the test process, after the fixture was made, pages: 200, runs: 3 |
| Bench Text Heavy: peak memory during import | 534 MB | 484 to 563 MB |  | 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, measure: phys_footprint, sampled every 20 ms, pages: 200, runs: 3 |
| Bench Text Heavy: peak memory during open | 558 MB | 521 to 594 MB |  | 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, measure: phys_footprint, sampled every 20 ms, pages: 200, runs: 3 |
| Bench Text Heavy: peak memory while jumping and annotating | 609 MB | 570 to 642 MB |  | 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, measure: phys_footprint, sampled every 20 ms, pages: 200, runs: 3 |
| Bench Text Heavy: peak memory during export | 579 MB | 551 to 605 MB |  | 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, measure: phys_footprint, sampled every 20 ms, pages: 200, runs: 3 |
| Bench Text Heavy: peak memory over the whole run | 609 MB | 570 to 642 MB |  | 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, measure: highest of the phase peaks, pages: 200, runs: 3 |
| Bench Text Heavy: peak memory above the start of the run | 63 MB | 59 to 107 MB |  | 9 | export: NotebookExporter defaults (paper, sharper, searchable), fixture: text-heavy PDF, layout: 7 landscape pages, 16 pages with /Rotate, measure: overall peak minus the memory before the run; run 1 starts clean, later runs start with what earlier ones left, pages: 200, runs: 3 |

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
| Save of 5 edited pages, small notebook | 25 ms | 18 to 33 ms | 32 ms | 30 | editedPages: 5, fileCache: warm, same process, inkBytesPerPage: 165367, pages: 10, strokesAddedPerPage: 20, strokesPerPage: 150+ |
| Reopen until the first page's ink is loaded, small notebook | 2.6 ms | 2.3 to 3.0 ms | 3.0 ms | 30 | editedPages: 5, fileCache: warm, same process, inkBytesPerPage: 165367, pages: 10, strokesAddedPerPage: 20, strokesPerPage: 150+ |
| Reopen until every page's ink is loaded, small notebook | 11 ms | 9.3 to 13 ms | 13 ms | 30 | editedPages: 5, fileCache: warm, same process, inkBytesPerPage: 165367, pages: 10, strokesAddedPerPage: 20, strokesPerPage: 150+ |
| Save of 5 edited pages, heavy notebook | 61 ms | 54 to 70 ms | 68 ms | 30 | editedPages: 5, fileCache: warm, same process, inkBytesPerPage: 328523, pages: 100, strokesAddedPerPage: 20, strokesPerPage: 500+ |
| Reopen until the first page's ink is loaded, heavy notebook | 12 ms | 12 to 13 ms | 13 ms | 30 | editedPages: 5, fileCache: warm, same process, inkBytesPerPage: 328523, pages: 100, strokesAddedPerPage: 20, strokesPerPage: 500+ |
| Reopen until every page's ink is loaded, heavy notebook | 211 ms | 209 to 218 ms | 217 ms | 30 | editedPages: 5, fileCache: warm, same process, inkBytesPerPage: 328523, pages: 100, strokesAddedPerPage: 20, strokesPerPage: 500+ |
| Process start after the kill until the notebook's pages are loaded | 5,873 ms | 5,832 to 5,916 ms |  | 6 | counted: launches where the app opened the notebook it had open itself, level: ui, openedByApp: 2/2, point: after-first-ink, start: the kernel's start time of the launched process, stop: every page of the notebook is loaded, timer: in the app |
| Process start after the kill until the notebook's pages are loaded | 5,897 ms | 5,868 to 5,912 ms |  | 6 | counted: launches where the app opened the notebook it had open itself, level: ui, openedByApp: 2/2, point: before-ink, start: the kernel's start time of the launched process, stop: every page of the notebook is loaded, timer: in the app |
| Process start after the kill until the notebook's pages are loaded | 5,890 ms | 5,833 to 5,968 ms |  | 6 | counted: launches where the app opened the notebook it had open itself, level: ui, openedByApp: 2/2, point: before-manifest, start: the kernel's start time of the launched process, stop: every page of the notebook is loaded, timer: in the app |
| Process start after the kill until the notebook's pages are loaded | 5,850 ms | 5,821 to 5,945 ms |  | 6 | counted: launches where the app opened the notebook it had open itself, level: ui, openedByApp: 2/2, point: after-manifest, start: the kernel's start time of the launched process, stop: every page of the notebook is loaded, timer: in the app |
| Process start after the kill until the notebook's pages are loaded | 5,879 ms | 5,858 to 5,946 ms |  | 6 | counted: launches where the app opened the notebook it had open itself, level: ui, openedByApp: 2/2, point: after-manifest-backup, start: the kernel's start time of the launched process, stop: every page of the notebook is loaded, timer: in the app |
| Back tapped until the editor has gone, saving 3 edited pages | 1,051 ms | 1,029 to 1,067 ms |  | 9 | level: ui, notebook: 3 ruled Letter pages, one stroke on each, start: Back tapped, stop: the editor's view has left the screen, once the cover has been dismissed, timer: in the app |
| The close's save | 4.7 ms | 3.6 to 5.4 ms |  | 9 | level: ui, notebook: 3 ruled Letter pages, one stroke on each, start: the save starts, stop: the save has written everything, timer: in the app |
| Notebook tapped until its first page's ink is on screen, same launch | 229 ms | 226 to 245 ms |  | 9 | level: ui, notebook: 3 ruled Letter pages, one stroke on each, start: the notebook tapped in the library, stop: the first page's ink is on screen, timer: in the app |
| Notebook tapped until its first page's ink is on screen, after a relaunch | 755 ms | 741 to 772 ms |  | 9 | level: ui, notebook: 3 ruled Letter pages, one stroke on each, start: the notebook tapped in the library, stop: the first page's ink is on screen, timer: in the app |

| Check | Passed | Conditions |
|---|---|---|
| Recording cut off before Stop, then reopened | 24 of 24 | adopted: 8/8, level: unit (sound file copied while still open, opened in the same process), notices: Recording stopped at 0:01 when OwlLuna quit. What came before is kept. / Recording stopped at 0:02 when OwlLuna quit. What came before is kept. / Recording stopped at 0:03 when OwlLuna quit. What came before is kept., seconds: 2 to 4 |
| Saved edits found on reopening, small notebook | 30 of 30 | editedPages: 5, fileCache: warm, same process, inkBytesPerPage: 165367, pages: 10, strokesAddedPerPage: 20, strokesPerPage: 150+ |
| Saved edits found on reopening, heavy notebook | 30 of 30 | editedPages: 5, fileCache: warm, same process, inkBytesPerPage: 328523, pages: 100, strokesAddedPerPage: 20, strokesPerPage: 500+ |
| Save cut short at before-ink, unit level | 60 of 60 | inkAddedKept: 0/60, level: unit (files copied at the point, opened in the same process), newPageKept: 0/20, newPageRecoveredAtEnd: 0/20, notices: , pageClearedKept: 0/20, pending: ink added on 3 pages, 1 page cleared, a new page with ink, a picture, a new title, pictureKept: 0/20, recoveredPaperDiffers: 0/20, titleKept: 0/20 |
| Save cut short at after-first-ink, unit level | 60 of 60 | inkAddedKept: 13/60, level: unit (files copied at the point, opened in the same process), newPageKept: 3/20, newPageRecoveredAtEnd: 3/20, notices: Recovered 1 page written just before the app last quit. It's at the end., pageClearedKept: 4/20, pending: ink added on 3 pages, 1 page cleared, a new page with ink, a picture, a new title, pictureKept: 0/20, recoveredPaperDiffers: 0/20, titleKept: 0/20 |
| Save cut short at before-manifest, unit level | 60 of 60 | inkAddedKept: 60/60, level: unit (files copied at the point, opened in the same process), newPageKept: 20/20, newPageRecoveredAtEnd: 20/20, notices: Recovered 1 page written just before the app last quit. It's at the end., pageClearedKept: 20/20, pending: ink added on 3 pages, 1 page cleared, a new page with ink, a picture, a new title, pictureKept: 0/20, recoveredPaperDiffers: 0/20, titleKept: 0/20 |
| Save cut short at after-manifest-backup, unit level | 60 of 60 | inkAddedKept: 60/60, level: unit (files copied at the point, opened in the same process), newPageKept: 20/20, newPageRecoveredAtEnd: 20/20, notices: Recovered 1 page written just before the app last quit. It's at the end., pageClearedKept: 20/20, pending: ink added on 3 pages, 1 page cleared, a new page with ink, a picture, a new title, pictureKept: 0/20, recoveredPaperDiffers: 0/20, titleKept: 0/20 |
| Save cut short at after-manifest, unit level | 60 of 60 | inkAddedKept: 60/60, level: unit (files copied at the point, opened in the same process), newPageKept: 20/20, newPageRecoveredAtEnd: 0/20, notices: , pageClearedKept: 20/20, pending: ink added on 3 pages, 1 page cleared, a new page with ink, a picture, a new title, pictureKept: 20/20, recoveredPaperDiffers: 0/20, titleKept: 20/20 |
| Save killed at after-first-ink, then launched again | 6 of 6 | confirmed: one stroke on pages 1 and 2 of 3, saved on going to the background, level: ui (SIGKILL in the background save, app launched again), newPageKept: 0/2, pending: a second stroke on pages 1 and 2, a new page 4 with a stroke, pendingInkKept: 2/4, recoveryMessageShown: 0/2, userSaw: no message |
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
| Backup file size | 15 MB | 14 to 15 MB | 15 | librarySizeMB: 26.82, notebooks: 3, pages: 164, pdfPages: 40, pictures: 2, recordings: 1 (60 s, with transcript) |
| Library on disk, thumbnails left out | 27 MB |  | 3 | librarySizeMB: 26.82, notebooks: 3, pages: 164, pdfPages: 40, pictures: 2, recordings: 1 (60 s, with transcript) |
| Back up the library (save open notebooks, archive, read back) | 75 ms | 59 to 305 ms | 15 | librarySizeMB: 26.82, notebooks: 3, pages: 164, pdfPages: 40, pictures: 2, recordings: 1 (60 s, with transcript) |
| Restore into an empty library (unpack, move in, index) | 104 ms | 92 to 221 ms | 15 | librarySizeMB: 26.82, notebooks: 3, pages: 164, pdfPages: 40, pictures: 2, recordings: 1 (60 s, with transcript) |
| Memory added while backing up | 0.34 MB | 0.17 to 22 MB | 15 | footprintAtStartMB: 46 to 48, librarySizeMB: 26.82, measure: phys_footprint of the test process, sampled every 20 ms, highest above where the call started, notebooks: 3, pages: 164, pdfPages: 40, pictures: 2, recordings: 1 (60 s, with transcript) |
| Memory added while restoring | 0.41 MB | 0.30 to 1.7 MB | 15 | footprintAtStartMB: 46 to 48, librarySizeMB: 26.82, measure: phys_footprint of the test process, sampled every 20 ms, highest above where the call started, notebooks: 3, pages: 164, pdfPages: 40, pictures: 2, recordings: 1 (60 s, with transcript) |
| Backup file size, semester library | 1,062 MB | 1,061 to 1,062 MB | 9 | folders: 6, one a course, handwritingPages: 480 (60 to 100 a notebook, 120 to 250 strokes a page), librarySizeMB: 1095, notebooks: 10: 6 lecture notebooks and 4 PDF textbooks with notes, pages: 1380, pdfPages: 900 (4 PDFs of 150 to 300 pages, a figure on each page, ink on 13 pages of each), pictures: 24, about 3 MB each, recordings: 11, 10.7 h in all, each with a transcript |
| Library on disk, thumbnails left out, semester library | 1,095 MB | 1,095 to 1,095 MB | 3 | folders: 6, one a course, handwritingPages: 480 (60 to 100 a notebook, 120 to 250 strokes a page), librarySizeMB: 1095, notebooks: 10: 6 lecture notebooks and 4 PDF textbooks with notes, pages: 1380, pdfPages: 900 (4 PDFs of 150 to 300 pages, a figure on each page, ink on 13 pages of each), pictures: 24, about 3 MB each, recordings: 11, 10.7 h in all, each with a transcript |
| Back up the library (save open notebooks, archive, read back), semester library | 1,005 ms | 959 to 1,464 ms | 9 | folders: 6, one a course, handwritingPages: 480 (60 to 100 a notebook, 120 to 250 strokes a page), librarySizeMB: 1095, notebooks: 10: 6 lecture notebooks and 4 PDF textbooks with notes, pages: 1380, pdfPages: 900 (4 PDFs of 150 to 300 pages, a figure on each page, ink on 13 pages of each), pictures: 24, about 3 MB each, recordings: 11, 10.7 h in all, each with a transcript |
| Restore into an empty library (unpack, move in, index), semester library | 1,524 ms | 1,371 to 1,751 ms | 9 | folders: 6, one a course, handwritingPages: 480 (60 to 100 a notebook, 120 to 250 strokes a page), librarySizeMB: 1095, notebooks: 10: 6 lecture notebooks and 4 PDF textbooks with notes, pages: 1380, pdfPages: 900 (4 PDFs of 150 to 300 pages, a figure on each page, ink on 13 pages of each), pictures: 24, about 3 MB each, recordings: 11, 10.7 h in all, each with a transcript |
| Memory added while backing up, semester library | 0.33 MB | 0.19 to 0.33 MB | 9 | folders: 6, one a course, footprintAtStartMB: 60 to 66, handwritingPages: 480 (60 to 100 a notebook, 120 to 250 strokes a page), librarySizeMB: 1095, measure: phys_footprint of the test process, sampled every 20 ms, highest above where the call started, notebooks: 10: 6 lecture notebooks and 4 PDF textbooks with notes, pages: 1380, pdfPages: 900 (4 PDFs of 150 to 300 pages, a figure on each page, ink on 13 pages of each), pictures: 24, about 3 MB each, recordings: 11, 10.7 h in all, each with a transcript |
| Memory added while restoring, semester library | 3.0 MB | 3.0 to 17 MB | 9 | folders: 6, one a course, footprintAtStartMB: 60 to 66, handwritingPages: 480 (60 to 100 a notebook, 120 to 250 strokes a page), librarySizeMB: 1095, measure: phys_footprint of the test process, sampled every 20 ms, highest above where the call started, notebooks: 10: 6 lecture notebooks and 4 PDF textbooks with notes, pages: 1380, pdfPages: 900 (4 PDFs of 150 to 300 pages, a figure on each page, ink on 13 pages of each), pictures: 24, about 3 MB each, recordings: 11, 10.7 h in all, each with a transcript |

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
- backup-restore/backup-memory-semester: conditions differed between repeats; the first are kept
- backup-restore/restore-memory-semester: conditions differed between repeats; the first are kept
- persistence/kill-after-first-ink: conditions differed between repeats; the first are kept
- persistence/cut-unit-after-first-ink: conditions differed between repeats; the first are kept
