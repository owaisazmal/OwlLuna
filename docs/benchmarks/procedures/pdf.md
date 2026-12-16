# PDF handling and document management

How quickly OwlLuna imports, opens, marks up and exports a PDF, and whether the export comes out right. Test class: `OwlLunaTests/Bench/PDFBench.swift`, fixtures in `PDFBenchFixture.swift`.

## What a run does

Each fixture goes through three runs. A run imports the PDF with `LibraryStore.importPDF`, waits until every page can be searched and then until every page has its careful reading (up to 600 s in all), opens the notebook with `NotebookDocument.open` in a `PageStackController`, jumps to a distant page, draws two strokes on six pages through the live canvases, moves four pages with `movePage`, and exports with `NotebookExporter.export` (default options). The export is then read back with CGPDFDocument and with PDFKit.

## Timers

- `import`: from `importPDF` called to it returning, with the notebook written and indexed. The text reading it starts runs after.
- `search-ready`: from `importPDF` returning until every page has a text file. A scan's pages get a quick reading first, so this is when the whole scan can be searched.
- `read-in-full`: same start, until every page's text is stamped as its careful reading. For the text PDF this is the same moment.
- `open-ink-ready`: from `NotebookDocument.open` called to the first page's canvas being loaded (`onFirstInk`).
- `open-page-drawn`: same start, to the paper of the pages in view being drawn. Polled every 2 ms.
- `open-usable`: the later of the two. This is "time until the first page is usable".
- `jump-distant`: from `scrollToPage` to page 151 (200 pages) or 46 (60 pages) having its canvas loaded and its paper drawn. `jump-other` is the same for the other five annotated pages.
- `export`: from making `NotebookExporter.Input` from the open document to the PDF's URL coming back.
- Memory is `phys_footprint` of the test process sampled every 20 ms, with peaks for import, reading (`memory-peak-reading`, until every page is read in full), open, jump and annotate, and export. The runs share one process, so later runs start with what earlier ones left, and the baseline depends on which test ran before. `memory-growth` is the peak above the start of the run; run one test alone for a clean start.

## Fixtures

Made in test code with fixed seeds, so nothing is downloaded or stored.

- Text heavy: 200 pages of body text in system fonts, 1.4 MB. Made with `UIGraphicsPDFRenderer`; PDFKit then sets `/Rotate`.
- Image heavy scan: 60 pages, each one 150 ppi JPEG with paper tone, blotches and grain multiplied over the print so the text stays readable, written as a scanner would with raw PDF objects. About 41 MB.
- Both: a few landscape pages and pages with `/Rotate` 90, 180 and 270. Each page has its number as text ("PAGE 007", burnt into the picture on the scan) and a mark of 14 black or white cells at the top left that holds its number in binary.

## Checks

Every check is `successes out of attempts`; a failure is described in a sentence.

- `check-source`: the fixture reads back as made, so a bad fixture is not blamed on the app.
- `check-reorder`, `check-ink-kept`: the document's order matches the moves, and each annotated page still holds both strokes at export.
- `check-page-count`, `check-order-*`, `check-orientation-*`: the export's page count, the number each exported page shows, and its shown size with the mark upright.
- `check-annotations-*`: a magenta bar and a blue bar are found in the rendered page within 6 pt of where they were drawn, and no ink is on the other pages.
- `check-text-pdfkit` (text fixture): PDFKit finds each page's text.
- `selftest-planted-faults`: seven hand-made pages with a wrong number, mirrored ink, missing ink, an upside-down page, a landscape page and stray ink. The checkers must catch all of them.

## Commands

`<destination>` is any iPad that Xcode lists: a name or a UDID. xcodebuild wants it written as `id=<UDID>`.

    python3 Scripts/benchmarks/run.py <destination> --only pdf

The same through xcodebuild:

    TEST_RUNNER_OWLLUNA_BENCH=1 NSUnbufferedIO=YES xcodebuild test -project OwlLuna.xcodeproj -scheme OwlLuna -destination 'id=<UDID>' -parallel-testing-enabled NO -only-testing:OwlLunaTests/PDFBench

Each `BENCH` line is printed in the log. Set `TEST_RUNNER_OWLLUNA_BENCH_KEEP=<folder>` to keep each run's exported PDF there.

## By hand

Open a kept export in Preview. Pages should follow the moves in `PDFBench.swift`, landscape pages should be upright, and the six annotated pages should have a pink bar at the top right and a blue one down the left.

## Limits

- Timings and memory are those of the test process, which also holds the fixtures and the runs before it. Timings taken while other work is running are not comparable.
- The reading after import (Vision for the scan) takes a different time on each destination, and the 600 s wait for it can run out.
- Runs before 2026-12-08 drew the scan's grain over the print, so Vision found no text and `scan-search-ready` timed reading blank pages, and the scan's file was about 55 MB. Those scan reading times, sizes and memory figures aren't comparable with later ones.
- PDFKit sits on the same CoreGraphics PDF code as CGPDFDocument, so the two are not fully independent. Preview is the check that doesn't share the code.
- The mark and bars are read from rendered pixels at 1 pixel to the point. Ink more than 6 pt out, missing, or on the wrong page is caught; a shift under that is not.
- The export keeps each scan page's JPEG, so its size is close to the source. It does not show how the app compresses a different scan.
- Ink is put on the canvas the way the performance tests do, not drawn with a Pencil.
