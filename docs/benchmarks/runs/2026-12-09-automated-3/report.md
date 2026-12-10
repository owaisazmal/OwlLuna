# Benchmark run 2026-12-09-automated-3

- Date: 2026-12-09
- OwlLuna version: 1.0
- Build: 10
- Commit: 33a35c9 (with uncommitted changes)
- Configuration: Debug
- Suite runs: 3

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
| Backup file size | 20 MB | 20 to 20 MB | 15 | librarySizeMB: 26.82, notebooks: 3, pages: 164, pdfPages: 40, pictures: 2, recordings: 1 (60 s, with transcript) |
| Library on disk, thumbnails left out | 27 MB |  | 3 | librarySizeMB: 26.82, notebooks: 3, pages: 164, pdfPages: 40, pictures: 2, recordings: 1 (60 s, with transcript) |
| Back up the library (save open notebooks, archive, read back) | 34 ms | 30 to 42 ms | 15 | librarySizeMB: 26.82, notebooks: 3, pages: 164, pdfPages: 40, pictures: 2, recordings: 1 (60 s, with transcript) |
| Restore into an empty library (unpack, move in, index) | 84 ms | 78 to 116 ms | 15 | librarySizeMB: 26.82, notebooks: 3, pages: 164, pdfPages: 40, pictures: 2, recordings: 1 (60 s, with transcript) |
| Memory added while backing up | 0.34 MB | 0.17 to 14 MB | 15 | footprintAtStartMB: 46 to 49, librarySizeMB: 26.82, measure: phys_footprint of the test process, sampled every 20 ms, highest above where the call started, notebooks: 3, pages: 164, pdfPages: 40, pictures: 2, recordings: 1 (60 s, with transcript) |
| Memory added while restoring | 0.53 MB | 0.34 to 7.2 MB | 15 | footprintAtStartMB: 46 to 49, librarySizeMB: 26.82, measure: phys_footprint of the test process, sampled every 20 ms, highest above where the call started, notebooks: 3, pages: 164, pdfPages: 40, pictures: 2, recordings: 1 (60 s, with transcript) |
| Backup file size, semester library | 1,071 MB | 1,071 to 1,071 MB | 9 | folders: 6, one a course, handwritingPages: 480 (60 to 100 a notebook, 120 to 250 strokes a page), librarySizeMB: 1095, notebooks: 10: 6 lecture notebooks and 4 PDF textbooks with notes, pages: 1380, pdfPages: 900 (4 PDFs of 150 to 300 pages, a figure on each page, ink on 13 pages of each), pictures: 24, about 3 MB each, recordings: 11, 10.7 h in all, each with a transcript |
| Library on disk, thumbnails left out, semester library | 1,095 MB | 1,095 to 1,095 MB | 3 | folders: 6, one a course, handwritingPages: 480 (60 to 100 a notebook, 120 to 250 strokes a page), librarySizeMB: 1095, notebooks: 10: 6 lecture notebooks and 4 PDF textbooks with notes, pages: 1380, pdfPages: 900 (4 PDFs of 150 to 300 pages, a figure on each page, ink on 13 pages of each), pictures: 24, about 3 MB each, recordings: 11, 10.7 h in all, each with a transcript |
| Back up the library (save open notebooks, archive, read back), semester library | 476 ms | 465 to 1,215 ms | 9 | folders: 6, one a course, handwritingPages: 480 (60 to 100 a notebook, 120 to 250 strokes a page), librarySizeMB: 1095, notebooks: 10: 6 lecture notebooks and 4 PDF textbooks with notes, pages: 1380, pdfPages: 900 (4 PDFs of 150 to 300 pages, a figure on each page, ink on 13 pages of each), pictures: 24, about 3 MB each, recordings: 11, 10.7 h in all, each with a transcript |
| Restore into an empty library (unpack, move in, index), semester library | 1,476 ms | 1,456 to 1,782 ms | 9 | folders: 6, one a course, handwritingPages: 480 (60 to 100 a notebook, 120 to 250 strokes a page), librarySizeMB: 1095, notebooks: 10: 6 lecture notebooks and 4 PDF textbooks with notes, pages: 1380, pdfPages: 900 (4 PDFs of 150 to 300 pages, a figure on each page, ink on 13 pages of each), pictures: 24, about 3 MB each, recordings: 11, 10.7 h in all, each with a transcript |
| Memory added while backing up, semester library | 0.33 MB | 0.09 to 0.33 MB | 9 | folders: 6, one a course, footprintAtStartMB: 54 to 60, handwritingPages: 480 (60 to 100 a notebook, 120 to 250 strokes a page), librarySizeMB: 1095, measure: phys_footprint of the test process, sampled every 20 ms, highest above where the call started, notebooks: 10: 6 lecture notebooks and 4 PDF textbooks with notes, pages: 1380, pdfPages: 900 (4 PDFs of 150 to 300 pages, a figure on each page, ink on 13 pages of each), pictures: 24, about 3 MB each, recordings: 11, 10.7 h in all, each with a transcript |
| Memory added while restoring, semester library | 3.0 MB | 3.0 to 17 MB | 9 | folders: 6, one a course, footprintAtStartMB: 54 to 60, handwritingPages: 480 (60 to 100 a notebook, 120 to 250 strokes a page), librarySizeMB: 1095, measure: phys_footprint of the test process, sampled every 20 ms, highest above where the call started, notebooks: 10: 6 lecture notebooks and 4 PDF textbooks with notes, pages: 1380, pdfPages: 900 (4 PDFs of 150 to 300 pages, a figure on each page, ink on 13 pages of each), pictures: 24, about 3 MB each, recordings: 11, 10.7 h in all, each with a transcript |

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
