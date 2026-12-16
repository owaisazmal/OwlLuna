# Recording a manual run

How to write down a run measured by hand and send it in. It applies to [Pencil latency](pencil-latency.md), [battery](battery.md), [iCloud sync](icloud-sync.md) and [Write Together](write-together.md).

## What to write down

For every run:

- The date.
- OwlLuna's version and build, and whether it is Release (TestFlight or App Store) or Debug (run from Xcode). The app shows only the version, in Settings › About. The TestFlight app shows the build in brackets after it. For a build from Xcode, write down the commit (`git rev-parse --short HEAD`).
- The iPad model (Settings › General › About › Model Name) and iPadOS version.
- The Pencil model, and the display's refresh rate.
- How you measured: camera and frame rate, clock, tools.
- How many runs you did, including ones you threw away and why.

For timings, the procedure gives you one value per sample. The script works out the median, range, sample count and, from 20 samples, the 95th percentile. Don't round before it does.

If you can, run the same area on an older supported iPad as well as a newer one, on the same build. A result is for the iPad it was measured on, not for every iPad.

Keep your videos and screenshots until the run is published. Don't film anything you wouldn't want in a public repository.

## Fill in the CSV

One row per sample or attempt, with these columns:

```csv
area,id,name,kind,unit,value,ok,conditions,note
```

- `area`: the area's id, as in the file name (`pencil-latency`, `battery`, `icloud-sync`, `write-together`).
- `id` and `name`: from the table in the area's procedure. Keep the id exactly as written.
- `kind`: `timing`, `value` or `check`.
- `unit` and `value`: for timings and values. Leave both empty for a check.
- `ok`: `yes` or `no` for a check, empty otherwise.
- `conditions`: `key=value` pairs split by `; `, such as `camera=240 fps; brightness=50%`. Rows with the same area and id make one result, so they must have the same conditions. The one exception is `run=1`, `run=2` and so on, which the script counts. Anything else you compare gets its own id, as the procedures set out.
- `note`: what failed, what you saw when the procedure asks for it, or a detail that changes from row to row. It is kept on every row.

Quote any field with a comma in it. Save the file as UTF-8.

## Make the run

From the repository, on a Mac with Python 3:

```bash
python3 Scripts/benchmarks/manual_run.py --help
```

It lists the flags for the device, iPadOS, Pencil, refresh rate, app version, build and method. Pass them with your CSV, for example:

```bash
python3 Scripts/benchmarks/manual_run.py pencil.csv --device "iPad Pro 11-inch (M5)" --os "iPadOS 27.2" \
    --pencil "Apple Pencil Pro" --refresh-rate 120 --app-version 1.0 --build 11 \
    --method "iPhone camera at 240 fps, frames stepped in QuickTime Player"
```

The configuration is Release unless you pass `--configuration Debug`. The commit is your checkout's unless you pass `--commit` with the build's own.

Add `--out <folder>` to try it without writing under `docs/`; the run's folder goes inside it.

The script writes a new folder under `docs/benchmarks/runs/` with `results.json` and its `report.md`. Read the report before you send it: the figures should match your notes. Then list the run in `runs/README.md` and check it:

```bash
python3 Scripts/benchmarks/render.py --all
python3 Scripts/benchmarks/check.py
```

A published run is never edited. If you find a mistake later, make a new run.

## Hand it in

Either way, say which areas you ran and anything that went wrong.

- Pull request: fork [OwlLuna](https://github.com/owaisazmal/OwlLuna), add the new run folder with your CSV in it, and the new `runs/README.md`, and open a pull request. Change nothing else.
- Discussion: if you'd rather not make a pull request, post in [OwlLuna Discussions](https://github.com/owaisazmal/OwlLuna/discussions) with the CSV attached and the details from "What to write down". It will be turned into a run for you.
