# Backup and restore

Does a backup bring everything back on a new install? `BackupRestoreBench` backs up a known library with the app's own backup, restores it into an empty storage root standing in for a new install, and compares the two file by file. It does this for two libraries: a small one, and one the size of a semester's work. The small one's ids have no suffix and keep comparing with earlier runs; the semester library's end in `-semester`.

## The small library

Made in code by `BackupRestoreBench.makeLibrary`, the same every run:

- "Biology Lecture", in the folder "Biology": 24 ruled Letter pages of 120 to 250 handwritten strokes, its last 4 pages moved to the front so the order isn't the order they were made. Two 1600 by 1200 PNG pictures placed on pages, a 60-second AAC recording with a transcript, recognised text on 3 pages and one thumbnail.
- "Cell Biology Textbook", in the same folder: a 40-page text PDF made with `UIGraphicsPDFRenderer`, brought in with `LibraryStore.importPDF`, with ink on pages 1, 20 and 40.
- "Stress": the 100-page, 500-stroke fixture from `PerformanceBaselineTests`.

All of it is generated, so it can be shared and made again.

## The semester library

Made by `BackupRestoreBench.makeSemesterLibrary`, also the same every run. Six courses, each its own folder and a lecture notebook of ink, pictures and recorded lectures, and four of them a PDF textbook with notes on it:

| Course | Lecture notebook | Pictures | Recorded lectures | PDF textbook |
|---|---|---|---|---|
| Biology | 100 pages | 4 | 50, 50 and 75 min | Cell Biology Textbook, 300 pages |
| Chemistry | 92 pages | 4 | 50 and 50 min | Organic Chemistry Textbook, 250 pages |
| History | 84 pages | 4 | 90 min | Modern History Reader, 200 pages |
| Mathematics | 76 pages | 4 | 50 and 50 min | none |
| Literature | 68 pages | 4 | 75 min | none |
| Physics | 60 pages | 4 | 50 and 50 min | Physics Problem Sets, 150 pages |

That is 10 notebooks and 1,380 pages (480 of handwriting, 900 of PDF), 24 pictures, and 11 recordings of 10.7 hours in all.

Each lecture notebook has its last four pages moved to the front, recognised text on every page, and a transcript for each recording (2.3 words a second from a list of 24 words, so "membrane" is searchable). Textbooks come in with `LibraryStore.importPDF`, are read for search, and get ink on 13 pages spread through them.

What it is made of, so it costs what a student's library does:

- Handwriting is the small library's generator, 120 to 250 strokes a page.
- Pictures are 2000 by 1500 PNGs of noise under bands of colour, about 3 MB each.
- A textbook page is 28 lines of text and its own 1200 by 900 JPEG of noise, about 0.7 MB. The same picture on every page would be stored once by the PDF writer and the PDF would be 2 MB.
- A recording is a tone under random noise, encoded as AAC with the app's own settings, joined from three one-minute masters and put in an m4a with `RecordingFile.remux`, as the app does when a recording stops. About 8 KB a second. A bare tone was squeezed by a quarter by the backup's compression (LZFSE at the time); this isn't, as with speech.
- 1,095 MB on disk, thumbnails left out: PDFs 653 MB, recordings 313 MB, pictures 77 MB, ink 43 MB, text and manifests 6 MB. That is a semester of notebooks with a few recorded lectures; a year of recorded lectures would be several times it.

## What is timed

- `backup`: `LibraryStore.makeBackup()`, which saves open notebooks, writes the Apple Archive and reads it back to check it lists every notebook. Starts at the call, stops when it returns the file.
- `restore`: `LibraryStore.restoreBackup(from:)` into a new store on an empty folder: unpack, move each notebook in, add folders, index. Starts at the call, stops when it returns.
- `backup-size`: the backup file. `library-size`: the library on disk without thumbnails.
- `backup-memory`, `restore-memory`: how far the test process's `phys_footprint` rose above where it stood when the call started, at its highest, sampled every 20 ms (`SavingBench.MemoryMeter`). A backup or restore that held the library in memory would show as a rise as big as the library. The footprint at the start is in the conditions.

Each of these also exists for the semester library with `-semester` on the id, for example `backup-semester` and `restore-memory-semester`.

Five rounds for the small library and three for the semester library. Each restores into a new empty library, which is deleted once it has been compared.

## What is checked

Each check passes or fails once per round, for both libraries (`opens-semester` and so on for the semester library).

- `counts`: every notebook added, none unreadable or copied, the folder back, each notebook in it with its page count in the library index, and each manifest equal to the original.
- `page-order`: page IDs in the same order.
- `ink`: every page's ink file byte for byte, and its strokes' control points equal once decoded.
- `pictures`, `pdfs`, `audio`: each file byte for byte. Pictures still decode at their size; the PDF has the same page count and its text reads; the audio has the same duration.
- `transcripts`: the transcript decodes to the original, and its words are kept for search.
- `search-text`: recognised text kept.
- `opens`: every restored notebook opens with no notice, and every page's ink reads.

Thumbnails are left out of a backup on purpose and made again when needed, so they aren't checked.

## Commands

`<destination>` is any iPad that Xcode lists, by name or UDID. xcodebuild wants it written as `id=<UDID>`.

```bash
python3 Scripts/benchmarks/run.py <destination> --only backup-restore
```

Or with xcodebuild, which runs both libraries in about 2 to 3 minutes and needs about 4 GB free for the semester library, its backup and the unpacked copy:

```bash
TEST_RUNNER_OWLLUNA_BENCH=1 NSUnbufferedIO=YES xcodebuild test -project OwlLuna.xcodeproj -scheme OwlLuna -destination 'id=<UDID>' -parallel-testing-enabled NO -only-testing:OwlLunaTests/BackupRestoreBench
```

To run only the semester library, add `/testBackupAndRestoreOfASemesterLibrary` to the `-only-testing` value.

## On a second iPad, by hand

The test restores into an empty library in the same app. To check a new install:

1. On one iPad, make a library like the one above by hand: a notebook with ink, two pictures and a recording you have transcribed, a PDF you may share with notes on it, and pages moved out of order. Write down the notebook and page counts.
2. Settings › Backup › Back Up Library…, and save the file to Files. Write down its size and how long it took.
3. On a second iPad, delete OwlLuna, install the same build, open it once, then Settings › Backup › Restore from a Backup… and pick the file. Time it.
4. Compare notebook and page counts, page order, the pictures, the PDF, and play the recording and its transcript. Write down anything missing or different, as in [manual-run.md](manual-run.md).

## Limits

- Restore runs in the same process as the backup, into a new folder and an in-memory index, not a reinstalled app.
- A backup holds what was saved; open notebooks are saved first, and a backup is refused if one can't be.
- iCloud is off in tests, so nothing syncs while the restore runs.
- The semester library's audio, pictures and figures are noise and its text a repeated sentence. They cost what the real thing does on disk. The checks decode the pictures and read the audio's length, but nothing judges how they look or sound.
- Rounds restore the same files, so after the first round they come from the system's file cache; the first round of a run can be slower, as it can after a restart.
- Memory is the test process's footprint, which also holds the fixtures. Most rounds add under 4 MB; a few add 15 to 22 MB (the first backup in a process, and some restores). None grows with the library, which is 40 times the small one. Read the median, and the samples for the odd round.
