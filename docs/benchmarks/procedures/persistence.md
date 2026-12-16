# Saving and recovery

Do notes survive a save that is cut short? This times saving and reopening, then kills saves at five points and compares what comes back with the last confirmed save and with the edits still waiting.

## What is timed

- `save-small`, `save-heavy` (`PersistenceBench`): `NotebookDocument.save()` with 20 strokes added to each of 5 pages, from the call until it returns with everything written. Small is 10 pages of 150 strokes; heavy is the 100-page, 500-stroke fixture from `PerformanceBaselineTests`.
- `reopen-first-page-…`, `reopen-all-pages-…`: from `NotebookDocument.open` until the first page's ink is loaded, and until every page's is. Same process, so the file cache is warm.
- `ui-close` (`SaveReopenBench`): from Back until the editor's view has left the screen, with 3 edited pages saved on the way. The save and close come first; the rest is the editor cover being dismissed. `ui-save` is the save alone.
- `ui-reopen-warm`, `ui-reopen-cold`: from the notebook tapped in the library until its first page's ink is on screen, in the same launch and after quitting and launching again.
- `kill-<point>-relaunch`: from the launched process's start (the kernel's start time) until every page of the notebook is loaded, after a kill.

The app times all of these itself and shows the times in its report (`-benchSaveReport`: `backToGoneMs`, `openToInkMs`, `launchToLoadedMs`). The tests only read them, so XCUITest's polling, about once a second, is not in them. The relaunch time counts only launches where the app opened the notebook it had open itself; `openedByApp` in the conditions says how many that was.

## Where saves are cut short

A save takes a snapshot of the dirty pages, writes each page's ink atomically, copies `manifest.json` to `manifest.prev.json`, then writes the new manifest.

| Point | Files on disk at the kill | Why |
| --- | --- | --- |
| `before-ink` | nothing new | Edits made since the last save are only in memory. |
| `after-first-ink` | one page's ink | Pages are written one at a time; the rest are old. |
| `before-manifest` | every page's ink | No manifest lists a page added since the last save. |
| `after-manifest-backup` | ink, and the old manifest copied aside | The two manifests are briefly the same old one. |
| `after-manifest` | everything | The app never learned the save finished. |

`OwlLuna/Storage/SaveInterruption.swift` holds the points (Debug builds only). With `-benchKillSave <point>` the app sends itself SIGKILL there, as iPadOS ends an app, on the save numbered `-benchKillOnSave` (default 2) that has ink in it.

## How a run goes

`SaveInterruptionBench` (the first three points) and `SaveInterruptionLateBench` (the last two), one test per point, two attempts each (`TEST_RUNNER_OWLLUNA_BENCH_SAVE_ATTEMPTS` changes it):

1. A fresh library from `-seedLibrary 3`, opened on "Physics II 3" (3 pages). `-benchHoldSaves` keeps edits until a flush, so the test knows which save holds them.
2. One stroke on pages 1 and 2. Home, back: that save is the last confirmed one.
3. A second stroke on pages 1 and 2, Page at End, a stroke on page 4. Home: the save is killed.
4. Launch again, open the notebook, take a screenshot, and read `-benchSaveReport`, a small report the app shows XCUITest (stroke counts, ink signatures, notices, set-aside files, and the times above).

An attempt passes when the notebook opens, every page holds either its last saved ink or its pending ink, no saved page is missing, nothing is listed or drawn twice, and nothing is unreadable or set aside. Losing edits that hadn't been saved is not a failure; how many survived is in the conditions, with every message the user saw.

`PersistenceBench.testSavesCutShortAtEachPoint` repeats this 20 times per point in process: the package is copied, dates kept, at each point, then opened, saved, closed and opened again. Its pending edits are wider: ink added to 3 pages, a page cleared, a new page with ink, a picture and a new title. `testRecordingCutShort` copies a recording's sound file while it is still being written and checks the recording comes back, plays, and runs as long as what was written.

## Commands

`<destination>` is any iPad that Xcode lists, by name or UDID. xcodebuild wants it written as `id=<UDID>`.

```bash
python3 Scripts/benchmarks/run.py <destination> --only persistence
```

Or with xcodebuild:

```bash
TEST_RUNNER_OWLLUNA_BENCH=1 NSUnbufferedIO=YES xcodebuild test -project OwlLuna.xcodeproj -scheme OwlLuna -destination 'id=<UDID>' -parallel-testing-enabled NO -only-testing:OwlLunaTests/PersistenceBench -only-testing:OwlLunaUITests/SaveReopenBench -only-testing:OwlLunaUITests/SaveInterruptionBench -only-testing:OwlLunaUITests/SaveInterruptionLateBench
```

Nothing needs doing by hand. Screenshots are in the result bundle; `TEST_RUNNER_OWLLUNA_BENCH_SHOTS=<folder>` also writes them to a folder the test runner can reach.

## Limits

- SIGKILL keeps whatever the app had handed to the file system. A power cut or a full disk is not tested.
- Kills land between whole file writes. Each write is atomic, so a kill half way through one isn't tested.
- In normal use a save starts 1.2 s after the last edit, or on going to the background. Holding saves only fixes which edits are pending.
- The unit points open copies in the same process; they show what the files allow, not the relaunch the UI test makes.
- A recording is only cut short at unit level: XCUITest can't drive the microphone.
- The report reads every page's ink when a notebook opens, so the first page's load shares the disk with it.
- Timings are from a Debug build, as tests can't build in Release.
