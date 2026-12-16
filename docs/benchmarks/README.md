# Benchmarks

How OwlLuna is measured, and every run's results. The website's [Benchmarks page](https://owaisazmal.github.io/OwlLuna/benchmarks/) shows the newest figures from here.

Every run is listed in [runs/README.md](runs/README.md), newest first.

## Areas

| Area | Question | How |
|---|---|---|
| [Apple Pencil responsiveness](procedures/pencil-latency.md) | How quickly does ink appear under the Pencil? | By hand |
| [Time to start writing](procedures/start-writing.md) | How long from opening OwlLuna to the first stroke? | Automated |
| [Battery use during a lecture](procedures/battery.md) | How much battery does an hour of note-taking use? | By hand |
| [Handwriting recognition and search](procedures/handwriting-search.md) | Can I find a handwritten phrase later? | Automated |
| [Memory and canvas recycling](procedures/memory-canvas.md) | Does a long, ink-heavy notebook stay light on memory? | Automated |
| [Whiteboard navigation](procedures/whiteboard.md) | Does a large whiteboard keep up when I pan and zoom? | Automated |
| [PDF handling and document management](procedures/pdf.md) | How quickly can I bring in, mark up and export a PDF, and does the export come out right? | Automated |
| [Saving and recovery](procedures/persistence.md) | Do my notes survive a save that is cut short? | Automated |
| [iCloud sync](procedures/icloud-sync.md) | How long until notes written on one iPad show on another? | By hand |
| [Backup and restore](procedures/backup-restore.md) | Does a backup bring everything back on a new install? | Automated |
| [Write Together](procedures/write-together.md) | How quickly does ink reach someone writing with me? | By hand, once it is built |

Each procedure gives the fixtures, the steps, what every result id means and the limits.

## Run the automated benchmarks

You need a Mac with Xcode 27.2 and Python 3, and a clone of this repository. If Xcode asks for signing, set it up as in the main README's [Build from source](../../README.md#build-from-source).

```bash
python3 Scripts/benchmarks/run.py "<destination>"
```

`<destination>` is any iPad that Xcode lists, by name or UDID; `xcrun xctrace list devices` prints both. To compare with a published run, use the iPad model and iPadOS version in that run's `results.json`, under `device`; the reports don't show them.

The script builds the tests, runs every `*Bench` class in `OwlLunaTests/Bench` and `OwlLunaUITests/Bench` one at a time, and writes `docs/benchmarks/runs/<date>-automated/results.json` (`-2`, `-3` and so on for later runs that day). The full logs go to `build/benchmarks/<run id>/`. Without `--only` the whole set takes about an hour. `--only <area>` runs one area (the area ids are in `areas.json`), `--repeat <n>` runs the set n times.

The bench tests are skipped unless `TEST_RUNNER_OWLLUNA_BENCH=1` is set, so the normal test runs don't include them; `run.py` sets it. They run in a Debug build, since the tests can't be built in Release, so compare a run with another Debug run. The start-writing launch times are also taken with no test attached, in the Debug build and in an optimised one. Other work on the Mac slows them down; the run records the load average at its start and end.

`run.py` writes only `results.json`. Make its `report.md`, list it in `runs/README.md`, and check every run:

```bash
python3 Scripts/benchmarks/render.py --all
python3 Scripts/benchmarks/check.py
```

To publish a run, open a pull request with its folder and the new `runs/README.md`.

`--out <folder>` writes `results.json` and the logs to another folder, to try a change without adding a run. `--logs <log> …` reads finished `xcodebuild` logs instead of running the tests, so a run made with a procedure's xcodebuild command can be turned into `results.json` too.

## Add a manual run

Areas measured by hand are written into a CSV and turned into a run with `Scripts/benchmarks/manual_run.py`. [procedures/manual-run.md](procedures/manual-run.md) has what to write down and how.

## Versioning

A published run is never edited. A new build, a fixed benchmark or a run on another iPad gets a new folder. `render.py --all` makes every `report.md` and `runs/README.md` again from the `results.json` files, and `check.py` checks them before they are published.

To add a benchmark, write a `final class <Name>Bench` in one of the two Bench folders, start each test with `try BenchReport.skipUnlessOn()` and report through `BenchReport`. `run.py` finds it by name, and a new id appears in the next run.

## Layout

- `areas.json`: the eleven areas, their questions and procedures. `method` is `automated` (the bench tests measure it) or `manual` (measured by hand), with a `pendingReason` for the manual ones. `featured` picks the results the website shows for an area, each with a short `label`, the first one large, and `setup` says in a sentence what the bench tests did.
- `procedures/<area>.md`: how to run each area.
- `runs/<run id>/results.json`: one run's figures, with `report.md` beside it made by `Scripts/benchmarks/render.py`.

## Results format

Each bench test prints one line per result, `BENCH {json}`, through `BenchReport` (`OwlLunaTests/Bench/BenchReport.swift`, with a copy in `OwlLunaUITests/Bench/`).

A result has `area`, `id` (stable within the area), `name`, `kind` and `conditions` (strings: fixture, zoom, counts and so on), and may have a `note`.

- `timing` and `value`: `unit`, `samples`, `n`, `median`, `min`, `max`, and `p95` once there are 20 samples or more.
- `check`: `successes`, `attempts` and `failures`, a sentence for each failed attempt. There may be fewer failure sentences than failed attempts, never more.

`results.json`:

```json
{
  "schema": 1,
  "id": "2026-12-04-automated",
  "date": "2026-12-04",
  "kind": "automated",
  "app": { "version": "1.0", "build": "9", "commit": "ba27ba2", "dirty": false, "configuration": "Debug" },
  "device": { "model": "…", "os": "…" },
  "host": { "model": "…", "os": "…", "xcode": "27.2", "loadAverage": 3.2, "loadAverageStart": 3.0, "loadAverageEnd": 3.2 },
  "suiteRuns": 1,
  "notes": [],
  "areas": [
    { "id": "memory-canvas", "status": "measured", "results": [] },
    { "id": "battery", "status": "pending", "reason": "Pending. This will be measured in a later run." }
  ]
}
```

`kind` is `automated` (made by `run.py` from the bench tests), `manual` (made by `manual_run.py` from figures taken by hand) or `historical` (figures copied from older documents). `device` and `host` record where a run was made so later runs can be compared; reports and the website don't show them. `host.loadAverage` is the higher of the start and end figures. `app.dirty` is true when the tree had changes outside `docs/benchmarks/runs`.

`status` is `measured`, `partial` (with a `reason` for what is missing) or `pending` (with a `reason`).

A manual result has `method`, saying how it was taken, and may have `notes` from passing attempts; a manual run's `device` may add `pencil` and `refreshRateHz`. A historical result has `source`, the document and table it came from, and may give only `median`, with `samples` empty and `n` null. A historical run may have `null` for the app version, build, commit and `suiteRuns`.
