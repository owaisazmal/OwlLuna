# Time to start writing

How long from opening OwlLuna to a first stroke that is kept? Measured after a cold launch and after coming back to the app, with a small notebook and the 100-page heavy one. Bench class: `OwlLunaUITests/Bench/StartWritingBench.swift`.

## Fixtures

The app makes them at its first launch from Debug launch arguments, with the same generated handwriting as the unit tests' heavy fixture:

- `-seedSmall`: "Small", 3 pages of 50 strokes;
- `-seedHeavy`: "Heavy", 100 pages of 500 strokes, 1,000 on page 1.

The bench opens the notebook once, goes to the Home Screen and stops the app. From then on the app reopens that notebook at page 1 by itself, as it does for anyone who leaves a notebook open.

## Each run

1. Cold launch: the app is started again with `-benchProbes`. It reopens the notebook and XCUITest draws one stroke on page 1 with a finger.
2. Return: XCUITest goes to the Home Screen, waits 2 s, brings the app back and draws another stroke.
3. Home Screen, then the app is stopped. Five runs per notebook.

## Timers

The app keeps the times itself (`OwlLuna/App/BenchProbes.swift`, Debug only) and shows them as JSON in a label for the test to read, so XCUITest's own driving is not counted. A cold launch starts at the process's start time from the kernel (`sysctl` `kinfo_proc`); a return starts when the app is told it is coming to the foreground.

- App code: the app delegate's `didFinishLaunching`. Before it is dyld loading the app and, in a UI test, XCUITest setting up.
- First frame: the display time of the first frame after the library has its notebooks or the editor has appeared, whichever is first.
- Ready for ink: the reopened page's ink is on screen, where the "Open to first ink" signpost ends. On a return the editor is already there, so the first frame is when it can take ink.
- Touch-down and stroke end: PencilKit's calls as the stroke begins and when it is added to the page. The time between them is XCUITest's drag and is not published.
- Retained: the page's ink file on disk decodes with a stroke of the new stroke's creation date. The file is read again each time it changes, checked every 10 ms. This includes the app's 1.2 s autosave delay. After a cold launch it can be shorter, when a save is already due.

Results, each id ending in `-small` or `-heavy`:

| id | from | to |
| --- | --- | --- |
| `cold-to-app-code` | process start | app code |
| `cold-first-frame` | process start | first frame |
| `cold-ready` | process start | ready for ink |
| `cold-save` | stroke end | retained |
| `cold-total` | `cold-ready` plus `cold-save` | |
| `return-first-frame` | foreground | first frame |
| `return-save` | stroke end | retained |
| `return-total` | `return-first-frame` plus `return-save` | |
| `cold-retained`, `return-retained` | check: the stroke reached the disk within 20 s | |

## Run it

```bash
python3 Scripts/benchmarks/run.py <destination> --only start-writing
```

Or with xcodebuild:

```bash
TEST_RUNNER_OWLLUNA_BENCH=1 NSUnbufferedIO=YES xcodebuild test -project OwlLuna.xcodeproj -scheme OwlLuna -destination '<destination>' -parallel-testing-enabled NO -only-testing:OwlLunaUITests/StartWritingBench
```

`<destination>` is any iPad that Xcode lists. It takes about 5 min, 2 min 20 s per notebook.

## Limits

- About 3 s of a cold launch passes before the app's code runs, much of it a Debug build loading under XCUITest. Compare `cold-ready` minus `cold-to-app-code` between builds, and time an App Store build with Instruments' App Launch template.
- A cold launch here is not one after a restart: the app's code and the system's caches stay in memory. Restart the iPad first for a true first launch.
- The time before the process starts, while the Home Screen opens the app, is not counted.
- The stroke is a finger's; the Pencil's own latency is the Apple Pencil benchmark.
