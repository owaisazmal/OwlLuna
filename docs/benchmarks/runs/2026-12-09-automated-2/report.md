# Benchmark run 2026-12-09-automated-2

- Date: 2026-12-09
- OwlLuna version: 1.0
- Build: 9
- Commit: cd91044 (with uncommitted changes)
- Configuration: Debug
- Suite runs: 3

## Handwriting and everyday use

### Apple Pencil responsiveness

How quickly does ink appear under the Pencil?

Pending. This will be measured in a later run.

Procedure: [procedures/pencil-latency.md](../../procedures/pencil-latency.md)

### Time to start writing

How long from opening OwlLuna to the first stroke?

Conditions for every row: runs: 5

| Measure | Median | Range | n | Conditions |
|---|---|---|---|---|
| Cold launch: process start to the app delegate's didFinishLaunching, the part before the app's own code runs | 2,478 ms | 2,435 to 2,546 ms | 15 | cold launch: terminated from the background, launched again; the notebook reopens by itself, input: finger, -drawingInput anyInput, notebook: 100 pages of 500 strokes, 1,000 on page 1, return: Home Screen for 2 s, then back to the app, stroke: one XCUITest drag on page 1 |
| Cold launch: process start to the first frame of the library or editor | 3,623 ms | 3,199 to 3,751 ms | 15 | cold launch: terminated from the background, launched again; the notebook reopens by itself, input: finger, -drawingInput anyInput, notebook: 100 pages of 500 strokes, 1,000 on page 1, return: Home Screen for 2 s, then back to the app, stroke: one XCUITest drag on page 1 |
| Cold launch: process start to the reopened page's ink on screen, ready to write on | 4,649 ms | 4,502 to 4,774 ms | 15 | cold launch: terminated from the background, launched again; the notebook reopens by itself, input: finger, -drawingInput anyInput, notebook: 100 pages of 500 strokes, 1,000 on page 1, return: Home Screen for 2 s, then back to the app, stroke: one XCUITest drag on page 1 |
| Cold launch: the app's own code starting to the first frame of the library or editor, leaving out the time before it | 1,094 ms | 732 to 1,208 ms | 15 | cold launch: terminated from the background, launched again; the notebook reopens by itself, input: finger, -drawingInput anyInput, notebook: 100 pages of 500 strokes, 1,000 on page 1, return: Home Screen for 2 s, then back to the app, stroke: one XCUITest drag on page 1 |
| Cold launch: the app's own code starting to the reopened page's ink on screen, leaving out the time before it | 2,171 ms | 2,067 to 2,251 ms | 15 | cold launch: terminated from the background, launched again; the notebook reopens by itself, input: finger, -drawingInput anyInput, notebook: 100 pages of 500 strokes, 1,000 on page 1, return: Home Screen for 2 s, then back to the app, stroke: one XCUITest drag on page 1 |
| Cold launch, within the app's own time: the window and root view are built and the app's models are made | 291 ms | 282 to 304 ms | 15 | cold launch: terminated from the background, launched again; the notebook reopens by itself, input: finger, -drawingInput anyInput, notebook: 100 pages of 500 strokes, 1,000 on page 1, return: Home Screen for 2 s, then back to the app, stroke: one XCUITest drag on page 1 |
| Cold launch, within the app's own time: the library index is brought up to date with the notebooks on disk | 292 ms | 274 to 305 ms | 15 | cold launch: terminated from the background, launched again; the notebook reopens by itself, input: finger, -drawingInput anyInput, notebook: 100 pages of 500 strokes, 1,000 on page 1, return: Home Screen for 2 s, then back to the app, stroke: one XCUITest drag on page 1 |
| Cold launch, within the app's own time: the journal, smart shelves, writing activity and flashcards are loaded | 143 ms | 128 to 168 ms | 15 | cold launch: terminated from the background, launched again; the notebook reopens by itself, input: finger, -drawingInput anyInput, notebook: 100 pages of 500 strokes, 1,000 on page 1, return: Home Screen for 2 s, then back to the app, stroke: one XCUITest drag on page 1 |
| Cold launch, within the app's own time: the last open notebook is found and its editor is asked for | 146 ms | 66 to 204 ms | 15 | cold launch: terminated from the background, launched again; the notebook reopens by itself, input: finger, -drawingInput anyInput, notebook: 100 pages of 500 strokes, 1,000 on page 1, return: Home Screen for 2 s, then back to the app, stroke: one XCUITest drag on page 1 |
| Cold launch, within the app's own time: the editor is put on screen | 119 ms | 92 to 222 ms | 15 | cold launch: terminated from the background, launched again; the notebook reopens by itself, input: finger, -drawingInput anyInput, notebook: 100 pages of 500 strokes, 1,000 on page 1, return: Home Screen for 2 s, then back to the app, stroke: one XCUITest drag on page 1 |
| Cold launch, within the app's own time: the notebook's manifest is read | 178 ms | 81 to 321 ms | 15 | cold launch: terminated from the background, launched again; the notebook reopens by itself, input: finger, -drawingInput anyInput, notebook: 100 pages of 500 strokes, 1,000 on page 1, return: Home Screen for 2 s, then back to the app, stroke: one XCUITest drag on page 1 |
| Cold launch, within the app's own time: the editor and page stack are built and page 1's ink file is read | 755 ms | 642 to 836 ms | 15 | cold launch: terminated from the background, launched again; the notebook reopens by itself, input: finger, -drawingInput anyInput, notebook: 100 pages of 500 strokes, 1,000 on page 1, return: Home Screen for 2 s, then back to the app, stroke: one XCUITest drag on page 1 |
| Cold launch, within the app's own time: page 1's ink is drawn on screen | 250 ms | 102 to 316 ms | 15 | cold launch: terminated from the background, launched again; the notebook reopens by itself, input: finger, -drawingInput anyInput, notebook: 100 pages of 500 strokes, 1,000 on page 1, return: Home Screen for 2 s, then back to the app, stroke: one XCUITest drag on page 1 |
| Cold launch: the first stroke's end to the stroke in the page's ink file on disk | 1,077 ms | 941 to 1,233 ms | 15 | cold launch: terminated from the background, launched again; the notebook reopens by itself, input: finger, -drawingInput anyInput, notebook: 100 pages of 500 strokes, 1,000 on page 1, return: Home Screen for 2 s, then back to the app, stroke: one XCUITest drag on page 1 |
| Cold launch: ready to write plus stroke end to saved, leaving out the wait for the touch and the drag | 5,733 ms | 5,550 to 5,888 ms | 15 | cold launch: terminated from the background, launched again; the notebook reopens by itself, input: finger, -drawingInput anyInput, notebook: 100 pages of 500 strokes, 1,000 on page 1, return: Home Screen for 2 s, then back to the app, stroke: one XCUITest drag on page 1 |
| Return to the app: the move to the foreground to the first frame, already able to take ink | 105 ms | 100 to 118 ms | 15 | cold launch: terminated from the background, launched again; the notebook reopens by itself, input: finger, -drawingInput anyInput, notebook: 100 pages of 500 strokes, 1,000 on page 1, return: Home Screen for 2 s, then back to the app, stroke: one XCUITest drag on page 1 |
| Return to the app: the first stroke's end to the stroke in the page's ink file on disk | 1,230 ms | 1,224 to 1,270 ms | 15 | cold launch: terminated from the background, launched again; the notebook reopens by itself, input: finger, -drawingInput anyInput, notebook: 100 pages of 500 strokes, 1,000 on page 1, return: Home Screen for 2 s, then back to the app, stroke: one XCUITest drag on page 1 |
| Return to the app: first frame plus stroke end to saved | 1,335 ms | 1,325 to 1,373 ms | 15 | cold launch: terminated from the background, launched again; the notebook reopens by itself, input: finger, -drawingInput anyInput, notebook: 100 pages of 500 strokes, 1,000 on page 1, return: Home Screen for 2 s, then back to the app, stroke: one XCUITest drag on page 1 |
| Cold launch: process start to the app delegate's didFinishLaunching, the part before the app's own code runs | 2,460 ms | 2,428 to 2,732 ms | 15 | cold launch: terminated from the background, launched again; the notebook reopens by itself, input: finger, -drawingInput anyInput, notebook: 3 pages of 50 strokes, return: Home Screen for 2 s, then back to the app, stroke: one XCUITest drag on page 1 |
| Cold launch: process start to the first frame of the library or editor | 3,373 ms | 3,085 to 4,013 ms | 15 | cold launch: terminated from the background, launched again; the notebook reopens by itself, input: finger, -drawingInput anyInput, notebook: 3 pages of 50 strokes, return: Home Screen for 2 s, then back to the app, stroke: one XCUITest drag on page 1 |
| Cold launch: process start to the reopened page's ink on screen, ready to write on | 4,605 ms | 4,370 to 4,927 ms | 15 | cold launch: terminated from the background, launched again; the notebook reopens by itself, input: finger, -drawingInput anyInput, notebook: 3 pages of 50 strokes, return: Home Screen for 2 s, then back to the app, stroke: one XCUITest drag on page 1 |
| Cold launch: the app's own code starting to the first frame of the library or editor, leaving out the time before it | 921 ms | 657 to 1,281 ms | 15 | cold launch: terminated from the background, launched again; the notebook reopens by itself, input: finger, -drawingInput anyInput, notebook: 3 pages of 50 strokes, return: Home Screen for 2 s, then back to the app, stroke: one XCUITest drag on page 1 |
| Cold launch: the app's own code starting to the reopened page's ink on screen, leaving out the time before it | 2,156 ms | 1,852 to 2,266 ms | 15 | cold launch: terminated from the background, launched again; the notebook reopens by itself, input: finger, -drawingInput anyInput, notebook: 3 pages of 50 strokes, return: Home Screen for 2 s, then back to the app, stroke: one XCUITest drag on page 1 |
| Cold launch, within the app's own time: the window and root view are built and the app's models are made | 283 ms | 279 to 303 ms | 15 | cold launch: terminated from the background, launched again; the notebook reopens by itself, input: finger, -drawingInput anyInput, notebook: 3 pages of 50 strokes, return: Home Screen for 2 s, then back to the app, stroke: one XCUITest drag on page 1 |
| Cold launch, within the app's own time: the library index is brought up to date with the notebooks on disk | 116 ms | 106 to 316 ms | 15 | cold launch: terminated from the background, launched again; the notebook reopens by itself, input: finger, -drawingInput anyInput, notebook: 3 pages of 50 strokes, return: Home Screen for 2 s, then back to the app, stroke: one XCUITest drag on page 1 |
| Cold launch, within the app's own time: the journal, smart shelves, writing activity and flashcards are loaded | 158 ms | 129 to 173 ms | 15 | cold launch: terminated from the background, launched again; the notebook reopens by itself, input: finger, -drawingInput anyInput, notebook: 3 pages of 50 strokes, return: Home Screen for 2 s, then back to the app, stroke: one XCUITest drag on page 1 |
| Cold launch, within the app's own time: the last open notebook is found and its editor is asked for | 228 ms | 171 to 238 ms | 15 | cold launch: terminated from the background, launched again; the notebook reopens by itself, input: finger, -drawingInput anyInput, notebook: 3 pages of 50 strokes, return: Home Screen for 2 s, then back to the app, stroke: one XCUITest drag on page 1 |
| Cold launch, within the app's own time: the editor is put on screen | 115 ms | 92 to 140 ms | 15 | cold launch: terminated from the background, launched again; the notebook reopens by itself, input: finger, -drawingInput anyInput, notebook: 3 pages of 50 strokes, return: Home Screen for 2 s, then back to the app, stroke: one XCUITest drag on page 1 |
| Cold launch, within the app's own time: the notebook's manifest is read | 243 ms | 61 to 306 ms | 15 | cold launch: terminated from the background, launched again; the notebook reopens by itself, input: finger, -drawingInput anyInput, notebook: 3 pages of 50 strokes, return: Home Screen for 2 s, then back to the app, stroke: one XCUITest drag on page 1 |
| Cold launch, within the app's own time: the editor and page stack are built and page 1's ink file is read | 737 ms | 702 to 860 ms | 15 | cold launch: terminated from the background, launched again; the notebook reopens by itself, input: finger, -drawingInput anyInput, notebook: 3 pages of 50 strokes, return: Home Screen for 2 s, then back to the app, stroke: one XCUITest drag on page 1 |
| Cold launch, within the app's own time: page 1's ink is drawn on screen | 260 ms | 46 to 318 ms | 15 | cold launch: terminated from the background, launched again; the notebook reopens by itself, input: finger, -drawingInput anyInput, notebook: 3 pages of 50 strokes, return: Home Screen for 2 s, then back to the app, stroke: one XCUITest drag on page 1 |
| Cold launch: the first stroke's end to the stroke in the page's ink file on disk | 959 ms | 885 to 1,098 ms | 15 | cold launch: terminated from the background, launched again; the notebook reopens by itself, input: finger, -drawingInput anyInput, notebook: 3 pages of 50 strokes, return: Home Screen for 2 s, then back to the app, stroke: one XCUITest drag on page 1 |
| Cold launch: ready to write plus stroke end to saved, leaving out the wait for the touch and the drag | 5,596 ms | 5,383 to 6,025 ms | 15 | cold launch: terminated from the background, launched again; the notebook reopens by itself, input: finger, -drawingInput anyInput, notebook: 3 pages of 50 strokes, return: Home Screen for 2 s, then back to the app, stroke: one XCUITest drag on page 1 |
| Return to the app: the move to the foreground to the first frame, already able to take ink | 99 ms | 96 to 115 ms | 15 | cold launch: terminated from the background, launched again; the notebook reopens by itself, input: finger, -drawingInput anyInput, notebook: 3 pages of 50 strokes, return: Home Screen for 2 s, then back to the app, stroke: one XCUITest drag on page 1 |
| Return to the app: the first stroke's end to the stroke in the page's ink file on disk | 1,239 ms | 1,226 to 1,290 ms | 15 | cold launch: terminated from the background, launched again; the notebook reopens by itself, input: finger, -drawingInput anyInput, notebook: 3 pages of 50 strokes, return: Home Screen for 2 s, then back to the app, stroke: one XCUITest drag on page 1 |
| Return to the app: first frame plus stroke end to saved | 1,342 ms | 1,322 to 1,388 ms | 15 | cold launch: terminated from the background, launched again; the notebook reopens by itself, input: finger, -drawingInput anyInput, notebook: 3 pages of 50 strokes, return: Home Screen for 2 s, then back to the app, stroke: one XCUITest drag on page 1 |
| Launch with no test attached: process start to the app delegate's didFinishLaunching | 1,741 ms | 1,722 to 1,942 ms | 15 | build: Debug, the build the tests use, launch: started from the command line with no test attached and stopped 4 s after the page is ready; the notebook reopens by itself, notebook: 3 pages of 50 strokes |
| Launch with no test attached: process start to the reopened page's ink on screen, ready to write on | 2,641 ms | 2,609 to 2,887 ms | 15 | build: Debug, the build the tests use, launch: started from the command line with no test attached and stopped 4 s after the page is ready; the notebook reopens by itself, notebook: 3 pages of 50 strokes |
| Launch with no test attached: the app's own code starting to the first frame of the library or editor | 392 ms | 293 to 423 ms | 15 | build: Debug, the build the tests use, launch: started from the command line with no test attached and stopped 4 s after the page is ready; the notebook reopens by itself, notebook: 3 pages of 50 strokes |
| Launch with no test attached: the app's own code starting to the reopened page's ink on screen | 896 ms | 865 to 981 ms | 15 | build: Debug, the build the tests use, launch: started from the command line with no test attached and stopped 4 s after the page is ready; the notebook reopens by itself, notebook: 3 pages of 50 strokes |
| Launch with no test attached: process start to the app delegate's didFinishLaunching | 1,737 ms | 1,702 to 1,975 ms | 15 | build: Debug, the build the tests use, launch: started from the command line with no test attached and stopped 4 s after the page is ready; the notebook reopens by itself, notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Launch with no test attached: process start to the reopened page's ink on screen, ready to write on | 2,707 ms | 2,653 to 3,058 ms | 15 | build: Debug, the build the tests use, launch: started from the command line with no test attached and stopped 4 s after the page is ready; the notebook reopens by itself, notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Launch with no test attached: the app's own code starting to the first frame of the library or editor | 391 ms | 292 to 431 ms | 15 | build: Debug, the build the tests use, launch: started from the command line with no test attached and stopped 4 s after the page is ready; the notebook reopens by itself, notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Launch with no test attached: the app's own code starting to the reopened page's ink on screen | 964 ms | 947 to 1,083 ms | 15 | build: Debug, the build the tests use, launch: started from the command line with no test attached and stopped 4 s after the page is ready; the notebook reopens by itself, notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Optimised build, launch with no test attached: process start to the app delegate's didFinishLaunching | 1,722 ms | 1,700 to 1,897 ms | 15 | build: Release, optimised, with only the bench launch arguments compiled in (BENCH), launch: started from the command line with no test attached and stopped 4 s after the page is ready; the notebook reopens by itself, notebook: 3 pages of 50 strokes |
| Optimised build, launch with no test attached: process start to the reopened page's ink on screen, ready to write on | 2,585 ms | 2,555 to 2,805 ms | 15 | build: Release, optimised, with only the bench launch arguments compiled in (BENCH), launch: started from the command line with no test attached and stopped 4 s after the page is ready; the notebook reopens by itself, notebook: 3 pages of 50 strokes |
| Optimised build, launch with no test attached: the app's own code starting to the first frame of the library or editor | 381 ms | 285 to 415 ms | 15 | build: Release, optimised, with only the bench launch arguments compiled in (BENCH), launch: started from the command line with no test attached and stopped 4 s after the page is ready; the notebook reopens by itself, notebook: 3 pages of 50 strokes |
| Optimised build, launch with no test attached: the app's own code starting to the reopened page's ink on screen | 864 ms | 842 to 908 ms | 15 | build: Release, optimised, with only the bench launch arguments compiled in (BENCH), launch: started from the command line with no test attached and stopped 4 s after the page is ready; the notebook reopens by itself, notebook: 3 pages of 50 strokes |
| Optimised build, launch with no test attached, within the app's own time: the window and root view are built and the app's models are made | 192 ms | 189 to 206 ms | 15 | build: Release, optimised, with only the bench launch arguments compiled in (BENCH), launch: started from the command line with no test attached and stopped 4 s after the page is ready; the notebook reopens by itself, notebook: 3 pages of 50 strokes |
| Optimised build, launch with no test attached, within the app's own time: the library index is brought up to date with the notebooks on disk | 22 ms | 19 to 24 ms | 15 | build: Release, optimised, with only the bench launch arguments compiled in (BENCH), launch: started from the command line with no test attached and stopped 4 s after the page is ready; the notebook reopens by itself, notebook: 3 pages of 50 strokes |
| Optimised build, launch with no test attached, within the app's own time: the journal, smart shelves, writing activity and flashcards are loaded | 28 ms | 26 to 31 ms | 15 | build: Release, optimised, with only the bench launch arguments compiled in (BENCH), launch: started from the command line with no test attached and stopped 4 s after the page is ready; the notebook reopens by itself, notebook: 3 pages of 50 strokes |
| Optimised build, launch with no test attached, within the app's own time: the last open notebook is found and its editor is asked for | 73 ms | 70 to 88 ms | 15 | build: Release, optimised, with only the bench launch arguments compiled in (BENCH), launch: started from the command line with no test attached and stopped 4 s after the page is ready; the notebook reopens by itself, notebook: 3 pages of 50 strokes |
| Optimised build, launch with no test attached, within the app's own time: the editor is put on screen | 48 ms | 45 to 51 ms | 15 | build: Release, optimised, with only the bench launch arguments compiled in (BENCH), launch: started from the command line with no test attached and stopped 4 s after the page is ready; the notebook reopens by itself, notebook: 3 pages of 50 strokes |
| Optimised build, launch with no test attached, within the app's own time: the notebook's manifest is read | 22 ms | 8.2 to 27 ms | 15 | build: Release, optimised, with only the bench launch arguments compiled in (BENCH), launch: started from the command line with no test attached and stopped 4 s after the page is ready; the notebook reopens by itself, notebook: 3 pages of 50 strokes |
| Optimised build, launch with no test attached, within the app's own time: the editor and page stack are built and page 1's ink file is read | 442 ms | 423 to 461 ms | 15 | build: Release, optimised, with only the bench launch arguments compiled in (BENCH), launch: started from the command line with no test attached and stopped 4 s after the page is ready; the notebook reopens by itself, notebook: 3 pages of 50 strokes |
| Optimised build, launch with no test attached, within the app's own time: page 1's ink is drawn on screen | 38 ms | 32 to 46 ms | 15 | build: Release, optimised, with only the bench launch arguments compiled in (BENCH), launch: started from the command line with no test attached and stopped 4 s after the page is ready; the notebook reopens by itself, notebook: 3 pages of 50 strokes |
| Optimised build, launch with no test attached: process start to the app delegate's didFinishLaunching | 1,710 ms | 1,694 to 1,746 ms | 15 | build: Release, optimised, with only the bench launch arguments compiled in (BENCH), launch: started from the command line with no test attached and stopped 4 s after the page is ready; the notebook reopens by itself, notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Optimised build, launch with no test attached: process start to the reopened page's ink on screen, ready to write on | 2,650 ms | 2,637 to 2,700 ms | 15 | build: Release, optimised, with only the bench launch arguments compiled in (BENCH), launch: started from the command line with no test attached and stopped 4 s after the page is ready; the notebook reopens by itself, notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Optimised build, launch with no test attached: the app's own code starting to the first frame of the library or editor | 380 ms | 282 to 390 ms | 15 | build: Release, optimised, with only the bench launch arguments compiled in (BENCH), launch: started from the command line with no test attached and stopped 4 s after the page is ready; the notebook reopens by itself, notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Optimised build, launch with no test attached: the app's own code starting to the reopened page's ink on screen | 942 ms | 920 to 964 ms | 15 | build: Release, optimised, with only the bench launch arguments compiled in (BENCH), launch: started from the command line with no test attached and stopped 4 s after the page is ready; the notebook reopens by itself, notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Optimised build, launch with no test attached, within the app's own time: the window and root view are built and the app's models are made | 191 ms | 190 to 195 ms | 15 | build: Release, optimised, with only the bench launch arguments compiled in (BENCH), launch: started from the command line with no test attached and stopped 4 s after the page is ready; the notebook reopens by itself, notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Optimised build, launch with no test attached, within the app's own time: the library index is brought up to date with the notebooks on disk | 22 ms | 22 to 24 ms | 15 | build: Release, optimised, with only the bench launch arguments compiled in (BENCH), launch: started from the command line with no test attached and stopped 4 s after the page is ready; the notebook reopens by itself, notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Optimised build, launch with no test attached, within the app's own time: the journal, smart shelves, writing activity and flashcards are loaded | 27 ms | 26 to 30 ms | 15 | build: Release, optimised, with only the bench launch arguments compiled in (BENCH), launch: started from the command line with no test attached and stopped 4 s after the page is ready; the notebook reopens by itself, notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Optimised build, launch with no test attached, within the app's own time: the last open notebook is found and its editor is asked for | 71 ms | 69 to 84 ms | 15 | build: Release, optimised, with only the bench launch arguments compiled in (BENCH), launch: started from the command line with no test attached and stopped 4 s after the page is ready; the notebook reopens by itself, notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Optimised build, launch with no test attached, within the app's own time: the editor is put on screen | 47 ms | 46 to 50 ms | 15 | build: Release, optimised, with only the bench launch arguments compiled in (BENCH), launch: started from the command line with no test attached and stopped 4 s after the page is ready; the notebook reopens by itself, notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Optimised build, launch with no test attached, within the app's own time: the notebook's manifest is read | 20 ms | 9.6 to 25 ms | 15 | build: Release, optimised, with only the bench launch arguments compiled in (BENCH), launch: started from the command line with no test attached and stopped 4 s after the page is ready; the notebook reopens by itself, notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Optimised build, launch with no test attached, within the app's own time: the editor and page stack are built and page 1's ink file is read | 474 ms | 447 to 478 ms | 15 | build: Release, optimised, with only the bench launch arguments compiled in (BENCH), launch: started from the command line with no test attached and stopped 4 s after the page is ready; the notebook reopens by itself, notebook: 100 pages of 500 strokes, 1,000 on page 1 |
| Optimised build, launch with no test attached, within the app's own time: page 1's ink is drawn on screen | 90 ms | 80 to 105 ms | 15 | build: Release, optimised, with only the bench launch arguments compiled in (BENCH), launch: started from the command line with no test attached and stopped 4 s after the page is ready; the notebook reopens by itself, notebook: 100 pages of 500 strokes, 1,000 on page 1 |

| Check | Passed | Conditions |
|---|---|---|
| The first stroke after a cold launch is in the page's saved ink | 15 of 15 | cold launch: terminated from the background, launched again; the notebook reopens by itself, input: finger, -drawingInput anyInput, notebook: 100 pages of 500 strokes, 1,000 on page 1, return: Home Screen for 2 s, then back to the app, stroke: one XCUITest drag on page 1 |
| The first stroke after a return is in the page's saved ink | 15 of 15 | cold launch: terminated from the background, launched again; the notebook reopens by itself, input: finger, -drawingInput anyInput, notebook: 100 pages of 500 strokes, 1,000 on page 1, return: Home Screen for 2 s, then back to the app, stroke: one XCUITest drag on page 1 |
| The first stroke after a cold launch is in the page's saved ink | 15 of 15 | cold launch: terminated from the background, launched again; the notebook reopens by itself, input: finger, -drawingInput anyInput, notebook: 3 pages of 50 strokes, return: Home Screen for 2 s, then back to the app, stroke: one XCUITest drag on page 1 |
| The first stroke after a return is in the page's saved ink | 15 of 15 | cold launch: terminated from the background, launched again; the notebook reopens by itself, input: finger, -drawingInput anyInput, notebook: 3 pages of 50 strokes, return: Home Screen for 2 s, then back to the app, stroke: one XCUITest drag on page 1 |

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
