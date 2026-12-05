# Backup and restore

Does a backup bring everything back on a new install? `BackupRestoreBench` backs up a known library with the app's own backup, restores it into an empty storage root standing in for a new install, and compares the two file by file.

## The library

Made in code by `BackupRestoreBench.makeLibrary`, the same every run:

- "Biology Lecture", in the folder "Biology": 24 ruled Letter pages of 120 to 250 handwritten strokes, its last 4 pages moved to the front so the order isn't the order they were made. Two 1600 by 1200 PNG pictures placed on pages, a 60-second AAC recording with a transcript, recognised text on 3 pages and one thumbnail.
- "Cell Biology Textbook", in the same folder: a 40-page text PDF made with `UIGraphicsPDFRenderer`, brought in with `LibraryStore.importPDF`, with ink on pages 1, 20 and 40.
- "Stress": the 100-page, 500-stroke fixture from `PerformanceBaselineTests`.

All of it is generated, so it can be shared and made again.

## What is timed

- `backup`: `LibraryStore.makeBackup()`, which saves open notebooks, writes the Apple Archive and reads it back to check it lists every notebook. Starts at the call, stops when it returns the file.
- `restore`: `LibraryStore.restoreBackup(from:)` into a new store on an empty folder: unpack, move each notebook in, add folders, index. Starts at the call, stops when it returns.
- `backup-size`: the backup file. `library-size`: the library on disk without thumbnails.

Five rounds; each restores into a new empty library.

## What is checked

Each check passes or fails once per round.

- `counts`: every notebook added, none unreadable or copied, the folder back, each notebook in it with its page count in the library index, and each manifest equal to the original.
- `page-order`: page IDs in the same order.
- `ink`: every page's ink file byte for byte, and its strokes' control points equal once decoded.
- `pictures`, `pdfs`, `audio`: each file byte for byte. Pictures still decode at their size; the PDF has the same page count and its text reads; the audio has the same duration.
- `transcripts`: the transcript decodes to the original, and its words are kept for search.
- `search-text`: recognised text kept.
- `opens`: every restored notebook opens with no notice, and every page's ink reads.

Thumbnails are left out of a backup on purpose and made again when needed, so they aren't checked.

## Commands

`<destination>` is any iPad that Xcode lists, by name or UDID.

```bash
python3 Scripts/benchmarks/run.py <destination> --only backup-restore
```

Or with xcodebuild:

```bash
TEST_RUNNER_OWLLUNA_BENCH=1 NSUnbufferedIO=YES xcodebuild test -project OwlLuna.xcodeproj -scheme OwlLuna -destination '<destination>' -parallel-testing-enabled NO -only-testing:OwlLunaTests/BackupRestoreBench
```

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
