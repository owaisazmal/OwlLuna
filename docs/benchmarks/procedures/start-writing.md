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

## Launches with no test attached

An app that XCUITest drives takes more than twice as long to be ready for ink. So after the tests, `run.py` starts the app itself from the command line (`Scripts/benchmarks/launches.py`) with `-benchProbes` and reads the marks the app prints once the page is ready (`BENCH-LAUNCH {…}`). It sets the window to reopen the bench notebook, launches once to warm up, then five times per notebook, stopping the app 4 s after each is ready. No stroke is written.

It does this with the Debug build the tests use (`launch-` results) and with an optimised build of the same code (`optimised-` results): the Release configuration built with `SWIFT_ACTIVE_COMPILATION_CONDITIONS=BENCH`, which keeps only the bench launch arguments, `BenchProbes` and the rule that skips the splash under them. It loads no Debug libraries and is the closest here to an App Store build. On 2026-12-09 it was only 2 to 4% quicker than Debug: the time goes to SwiftUI, UIKit and PencilKit, which are optimised in both builds.

## Timers

The app keeps the times itself (`OwlLuna/App/BenchProbes.swift`, Debug and BENCH builds only) and shows them as JSON in a label for the test to read, so XCUITest's own driving is not counted. A cold launch starts at the process's start time from the kernel (`sysctl` `kinfo_proc`); a return starts when the app is told it is coming to the foreground.

- App code: the app delegate's `didFinishLaunching`. Before it the system starts the process and loads the app and its frameworks, and, in a UI test, XCUITest sets up.
- First frame: the display time of the first frame after the library has its notebooks or the editor has appeared, whichever is first.
- Ready for ink: the reopened page's ink is on screen, where the "Open to first ink" signpost ends. On a return the editor is already there, so the first frame is when it can take ink.
- Touch-down and stroke end: PencilKit's calls as the stroke begins and when it is added to the page. The time between them is XCUITest's drag and is not published.
- Retained: the page's ink file on disk decodes with a stroke of the new stroke's creation date. The file is read again each time it changes, checked every 10 ms. This includes the app's 1.2 s autosave delay. After a cold launch it is usually shorter: opening a notebook makes sure a save starts within 5 s, and the bench's stroke ends about 4 s after the open, so `cold-save` is mostly 5 s minus the time to the stroke. A faster open makes it longer, though the stroke reaches disk at the same moment.

The results from process start include that loading. The `cold-app-` results start at `didFinishLaunching` instead, so they are the app's own time, and `cold-phase-` splits it with marks in the app's startup, each a call that does nothing in an App Store build:

| step | from mark | to mark |
| --- | --- | --- |
| `scene` | `didFinishLaunching` | the root view's task starts |
| `library-scan` | the root view's task starts | the library index is up to date |
| `library-load` | the library index is up to date | journal, smart shelves, activity and flashcards loaded |
| `reopen` | journal, shelves, activity and flashcards loaded | the editor for the last open notebook is asked for |
| `editor-present` | the editor is asked for | the editor's task starts |
| `document-open` | the editor's task starts | the notebook's manifest is read |
| `page-ink` | the manifest is read | page 1's ink file is read |
| `ink-drawn` | page 1's ink file is read | the ink is on screen (ready for ink) |

The steps follow one another, so per run they add up to `cold-app-ready`. The test prints every mark of each run (`start-writing cold: {…}`), among them a few that split a step further: `modelInit` (the app's models are made), `rootBody`, `indexStamps`, `indexFetched`, `indexScanned`, `journalSettled`, `shelvesLoaded`, `activityLoaded` and `sessionMade`. Since 2026-12-08 the stamps and the scan are read in one trip, so `indexStamps` and `indexScanned` are the same moment, and the shelves, activity and flashcards are read during the scan and only taken in at `shelvesLoaded` and `activityLoaded`.

Results, each id ending in `-small` or `-heavy`:

| id | from | to |
| --- | --- | --- |
| `cold-to-app-code` | process start | app code |
| `cold-first-frame` | process start | first frame |
| `cold-ready` | process start | ready for ink |
| `cold-app-first-frame` | app code | first frame |
| `cold-app-ready` | app code | ready for ink |
| `cold-phase-scene`, `-library-scan`, `-library-load`, `-reopen`, `-editor-present`, `-document-open`, `-page-ink`, `-ink-drawn` | the steps above | |
| `cold-save` | stroke end | retained |
| `cold-total` | `cold-ready` plus `cold-save` | |
| `return-first-frame` | foreground | first frame |
| `return-save` | stroke end | retained |
| `return-total` | `return-first-frame` plus `return-save` | |
| `cold-retained`, `return-retained` | check: the stroke reached the disk within 20 s | |
| `launch-to-app-code`, `optimised-to-app-code` | process start | app code |
| `launch-ready`, `optimised-ready` | process start | ready for ink |
| `launch-app-first-frame`, `optimised-app-first-frame` | app code | first frame |
| `launch-app-ready`, `optimised-app-ready` | app code | ready for ink |
| `optimised-phase-scene` and the other steps | the steps above, in the optimised build | |

## Run it

```bash
python3 Scripts/benchmarks/run.py <destination> --only start-writing
```

Or with xcodebuild:

```bash
TEST_RUNNER_OWLLUNA_BENCH=1 NSUnbufferedIO=YES xcodebuild test -project OwlLuna.xcodeproj -scheme OwlLuna -destination 'id=<UDID>' -parallel-testing-enabled NO -only-testing:OwlLunaUITests/StartWritingBench
```

`<destination>` is any iPad that Xcode lists, by name or UDID; xcodebuild wants it written as `id=<UDID>`. The tests take about 5 min, 2 min 20 s per notebook, and the launches about 4 min more after building the optimised app once. `--skip-launches` leaves the launches out; the xcodebuild command runs only the tests.

## Limits

- About 1.7 s of a cold launch passes before the app's code runs, 2.4 s under XCUITest, and the optimised build takes as long as Debug: the system's log shows the process's first line about 1.7 s after it is made, before any of the app's code. That part is the bench's, not the app's. Compare `optimised-app-ready` between builds, and time an App Store build with Instruments' App Launch template.
- In the app's own time the main thread is almost never idle: SwiftUI builds the first screens, and each startup step that waits on a file read or another task only goes on when the main thread has a turn. A step shows when the user would see it done, not how much work it does.
- On 2026-12-08 the library was built while the notebook reopened, so `reopen` and `document-open` took about 0.2 s more each while `library-scan`, `library-load` and `page-ink` took less. Since 2026-12-09 a launch that reopens a notebook builds the library only once the notebook closes, so every step takes less. Compare `cold-app-ready` across those dates, not the steps.
- A cold launch here is not one after a restart: the app's code and the system's caches stay in memory. Restart the iPad first for a true first launch.
- The time before the process starts, while the Home Screen opens the app, is not counted.
- The stroke is a finger's; the Pencil's own latency is the Apple Pencil benchmark.
