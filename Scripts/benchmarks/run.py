#!/usr/bin/env python3
"""Run the OwlLuna benchmark classes and write docs/benchmarks/runs/<id>/results.json.

  run.py "iPad Pro 11-inch (M5)" --derived-data ~/bench-dd
  run.py <udid> --only start-writing --only pdf --repeat 3
  run.py <device udid>            (a connected device)
  run.py "iPad Pro 11-inch (M5)" --logs a.log b.log   (read finished logs, one per repeat)

start-writing also times launches with no test attached, in the Debug build and an optimised one (launches.py).
"""
import argparse
import datetime
import json
import os
import platform
import re
import subprocess
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bench_common as common
import launches

CLASS_RE = re.compile(r"final class (\w+Bench)\b")
BENCH_RE = re.compile(r"BENCH (\{.*\})\s*$")
SUITES = (("OwlLunaTests", "OwlLunaTests/Bench"), ("OwlLunaUITests", "OwlLunaUITests/Bench"))


def area_cases():
    text = (common.ROOT / "OwlLunaTests/Bench/BenchReport.swift").read_text()
    body = text.split("enum Area")[1].split("static var")[0]
    return {name: raw or name for name, raw in re.findall(r'^\s*case (\w+)(?: = "([\w-]+)")?\s*$', body, re.M)}


def find_classes(only):
    cases = area_cases()
    found = []
    for target, folder in SUITES:
        for path in sorted((common.ROOT / folder).glob("*.swift")):
            text = path.read_text()
            names = CLASS_RE.findall(text)
            if not names:
                continue
            used = set(re.findall(r"\bArea\.(\w+)", text))
            used |= set(re.findall(r"\b(?:timing|value|check)\(\s*\.(\w+)", text))
            areas = {cases[c] for c in used if c in cases}
            for name in names:
                found.append((f"{target}/{name}", areas))
    if only:
        picked = []
        for test, areas in found:
            if not areas:
                print(f"warning: no area found for {test}; running it", file=sys.stderr)
            if not areas or areas & set(only):
                picked.append((test, areas))
        found = picked
    return found


def run_json(cmd):
    out = subprocess.run(cmd, capture_output=True, text=True)
    if out.returncode != 0:
        raise SystemExit(f"{' '.join(cmd)} failed: {out.stderr.strip()}")
    return json.loads(out.stdout)


def os_name(model, version):
    return f"{'iPadOS' if model.startswith('iPad') else 'iOS'} {version}"


def find_simulator(query):
    best = None
    for runtime, devices in run_json(["xcrun", "simctl", "list", "-j", "devices"])["devices"].items():
        m = re.search(r"iOS-(\d+)-(\d+)", runtime)
        if not m:
            continue
        for d in devices:
            if not d.get("isAvailable", True) or query not in (d["name"], d["udid"]):
                continue
            rank = (d["state"] == "Booted", int(m.group(1)), int(m.group(2)))
            if best is None or rank > best[0]:
                best = (rank, d, f"{m.group(1)}.{m.group(2)}")
    if not best:
        return None
    d, version = best[1], best[2]
    ident = d["deviceTypeIdentifier"].split(".")[-1]
    model = run_json(["xcrun", "simctl", "list", "-j", "devicetypes"])
    name = next((t["name"] for t in model["devicetypes"] if t["identifier"] == d["deviceTypeIdentifier"]), ident)
    return {"udid": d["udid"], "model": name, "os": os_name(name, version), "simulator": True}


def find_device(query):
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp) / "devices.json"
        subprocess.run(["xcrun", "devicectl", "list", "devices", "--json-output", str(path)],
                       capture_output=True, text=True)
        if not path.exists():
            return None
        for d in json.loads(path.read_text()).get("result", {}).get("devices", []):
            hw, props = d.get("hardwareProperties", {}), d.get("deviceProperties", {})
            if query in (props.get("name"), hw.get("udid"), d.get("identifier")):
                model = hw.get("marketingName") or hw.get("productType", "Unknown")
                return {"udid": hw.get("udid", query), "model": model,
                        "os": os_name(model, props.get("osVersionNumber", "unknown")), "simulator": False}
    return None


def host_info():
    model = chip = None
    hw = subprocess.run(["system_profiler", "SPHardwareDataType"], capture_output=True, text=True).stdout
    for line in hw.splitlines():
        if "Model Name:" in line:
            model = line.split(":", 1)[1].strip()
        if "Chip:" in line:
            chip = line.split(":", 1)[1].strip().replace("Apple ", "")
    xcode = subprocess.run(["xcodebuild", "-version"], capture_output=True, text=True).stdout.split("\n")[0]
    return {
        "model": f"{model} ({chip})" if model and chip else model or platform.machine(),
        "os": f"macOS {platform.mac_ver()[0]}",
        "xcode": xcode.replace("Xcode ", "").strip(),
    }


def read_bench(path):
    lines = []
    for raw in Path(path).read_text(errors="replace").splitlines():
        m = BENCH_RE.search(raw)
        if m:
            lines.append(json.loads(m.group(1)))
    return lines


def xcodebuild(args, dest, classes, derived, log_path):
    cmd = ["xcodebuild", "test", "-project", str(common.ROOT / "OwlLuna.xcodeproj"), "-scheme", args.scheme,
           "-configuration", "Debug", "-destination", dest, "-derivedDataPath", str(derived),
           "-parallel-testing-enabled", "NO"]
    cmd += [f"-only-testing:{c}" for c in classes]
    env = dict(os.environ, TEST_RUNNER_OWLLUNA_BENCH="1", NSUnbufferedIO="YES")
    count = 0
    with open(log_path, "w") as log:
        proc = subprocess.Popen(cmd, cwd=common.ROOT, env=env, stdout=subprocess.PIPE,
                                stderr=subprocess.STDOUT, text=True, errors="replace")
        for line in proc.stdout:
            log.write(line)
            if BENCH_RE.search(line):
                count += 1
                print(f"\r  {count} results", end="", flush=True)
        code = proc.wait()
    print()
    return code


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("destination", help="simulator name or UDID, or a connected device name or UDID")
    p.add_argument("--derived-data", default=str(common.ROOT / "build" / "benchmarks-dd"))
    p.add_argument("--only", action="append", default=[], metavar="AREA", help="area id; repeat or use commas")
    p.add_argument("--repeat", type=int, default=1, help="whole-suite repeats")
    p.add_argument("--scheme", default="OwlLuna")
    p.add_argument("--id", help="run id instead of <date>-automated (-2, -3 when that exists)")
    p.add_argument("--log-dir", help="where the full logs go (default build/benchmarks/<id>)")
    p.add_argument("--logs", nargs="+", help="read these logs instead of running xcodebuild")
    p.add_argument("--force", action="store_true", help="overwrite the run named by --id")
    p.add_argument("--out", help="write results.json and the logs to this folder instead, to try a change")
    p.add_argument("--skip-launches", action="store_true", help="leave out start-writing's launches with no test attached")
    args = p.parse_args()

    only = [a for chunk in args.only for a in chunk.split(",") if a]
    areas = common.load_areas()
    known = {a["id"] for a in areas["areas"]}
    for a in only:
        if a not in known:
            sys.exit(f"Unknown area '{a}'. Areas: {', '.join(sorted(known))}")
    if args.repeat < 1:
        sys.exit("--repeat must be 1 or more")

    target = find_simulator(args.destination) or find_device(args.destination)
    if not target:
        sys.exit(f"No simulator or connected device matches '{args.destination}'")
    simulator = target["simulator"]
    date = datetime.date.today().isoformat()
    run_id = args.id or common.next_run_id(date, "automated")
    existing = common.RUNS_DIR / run_id / "results.json"
    if existing.exists() and not args.force and not args.out:
        sys.exit(f"{existing.relative_to(common.ROOT)} already exists; use --force to overwrite")

    classes = find_classes(only)
    if not classes and not args.logs:
        sys.exit("No bench classes found" + (f" for {', '.join(only)}" if only else ""))
    log_dir = Path(args.log_dir or args.out or common.ROOT / "build" / "benchmarks" / run_id)
    log_dir.mkdir(parents=True, exist_ok=True)

    load_start = os.getloadavg()[0]
    notes, bench, logs = [], [], []
    launching = not args.logs and not args.skip_launches and (not only or launches.AREA in only)
    if launching and not simulator:
        notes.append(f"{launches.AREA}: launches with no test attached were not timed on this destination")
        launching = False
    if args.logs:
        logs = [Path(l) for l in args.logs]
    else:
        prefix = "platform=iOS Simulator" if simulator else "platform=iOS"
        dest = f"{prefix},id={target['udid']}"
        print(f"{run_id}: {len(classes)} classes, {args.repeat} repeat(s), destination {dest}")
        if launching:
            optimised = launches.build_optimised(args.scheme, dest, args.derived_data, log_dir / "optimised-build.log")
            debug_app = Path(args.derived_data) / "Build/Products/Debug-iphonesimulator/OwlLuna.app"
        for i in range(1, args.repeat + 1):
            log = log_dir / f"repeat-{i}.log"
            print(f"repeat {i} of {args.repeat}, log {log}")
            code = xcodebuild(args, dest, [c for c, _ in classes], args.derived_data, log)
            if code != 0:
                notes.append(f"xcodebuild exited with {code} in repeat {i}; see the log for failed tests")
            logs.append(log)
            if launching:
                launch_log = log_dir / f"launches-{i}.log"
                try:
                    notes += [n for n in launches.run(target["udid"], debug_app, optimised, launch_log) if n not in notes]
                except RuntimeError as error:
                    notes.append(f"{launches.AREA}: the launches in repeat {i} stopped: {error}")
                logs.append(launch_log)
    for log in logs:
        bench.extend(read_bench(log))
    load_end = os.getloadavg()[0]
    if only:
        bench = [b for b in bench if b["area"] in only]
    if not bench:
        sys.exit("No BENCH lines in the log; nothing written. Check the log for build or test errors.")

    results, merge_notes = common.merge_results(bench)
    notes += merge_notes
    version, build = common.app_versions()
    commit, dirty = common.git_info()
    data = {
        "schema": 1, "id": run_id, "date": date, "kind": "automated",
        "app": {"version": version, "build": build, "commit": commit, "dirty": dirty, "configuration": "Debug"},
        "device": {"model": target["model"], "os": target["os"]},
    }
    host = host_info()
    host["loadAverage"] = round(max(load_start, load_end), 1)
    host["loadAverageStart"] = round(load_start, 1)
    host["loadAverageEnd"] = round(load_end, 1)
    data["host"] = host
    data["suiteRuns"] = len([l for l in logs if not l.name.startswith("launches-")])
    data["notes"] = notes
    data["areas"] = common.area_entries(results, areas)
    if args.out:
        path = Path(args.out) / "results.json"
        path.write_text(common.dumps(data))
    else:
        path = common.write_run(data, args.force)
    print(common.summary(data))
    print(f"Wrote {path}; full logs in {log_dir}")


if __name__ == "__main__":
    main()
