#!/usr/bin/env python3
"""Make a manual run from figures measured by hand.

The CSV has one row per sample or attempt:
  area,id,name,kind,unit,value,ok,conditions,note
kind is timing, value or check. A timing or value row gives one sample in 'value'. A check row gives
'ok' (yes or no) and, for a no, what failed in 'note'. conditions is "key=value; key=value".

  manual_run.py example.csv --device "iPad Pro 11-inch (M5)" --os "iPadOS 27.2" --pencil "Apple Pencil Pro" \\
      --refresh-rate 120 --app-version 1.0 --build 9 --method "Phone camera at 240 fps, 10 strokes per speed"
"""
import argparse
import csv
import datetime
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bench_common as common
import render

COLUMNS = ["area", "id", "name", "kind", "unit", "value", "ok", "conditions", "note"]


def parse_conditions(text, where):
    out = {}
    for part in filter(None, (p.strip() for p in text.split(";"))):
        if "=" not in part:
            sys.exit(f"{where}: condition '{part}' is not key=value")
        key, value = part.split("=", 1)
        out[key.strip()] = value.strip()
    return out


def read_csv(path, method):
    with open(path, newline="") as f:
        reader = csv.DictReader(f)
        if reader.fieldnames != COLUMNS:
            sys.exit(f"{path}: columns must be {','.join(COLUMNS)}")
        rows = list(reader)
    grouped = {}
    for number, row in enumerate(rows, start=2):
        where = f"{path}:{number}"
        row = {k: (v or "").strip() for k, v in row.items()}
        key = (row["area"], row["id"])
        if not all(key) or not row["name"]:
            sys.exit(f"{where}: area, id and name are needed")
        if row["kind"] not in common.RESULT_KINDS:
            sys.exit(f"{where}: kind must be timing, value or check")
        entry = grouped.setdefault(key, {"head": row, "rows": []})
        head = entry["head"]
        if (row["name"], row["kind"], row["unit"]) != (head["name"], head["kind"], head["unit"]):
            sys.exit(f"{where}: name, kind and unit must match the first row of {key[0]}/{key[1]}")
        cond = parse_conditions(row["conditions"], where)
        first = parse_conditions(head["conditions"], where)
        for k in sorted(set(cond) | set(first)):
            if k != "run" and cond.get(k) != first.get(k):
                sys.exit(f"{where}: condition '{k}' differs between rows of {key[0]}/{key[1]}; "
                         f"use a separate id for each value of '{k}'")
        entry["rows"].append((where, row, cond.get("run")))
    results = []
    for (area, rid), entry in grouped.items():
        head = entry["head"]
        conditions = {k: v for k, v in parse_conditions(head["conditions"], path).items() if k != "run"}
        runs = {run for _, _, run in entry["rows"] if run is not None}
        if runs:
            conditions["runs"] = str(len(runs))
        result = {"area": area, "id": rid, "name": head["name"], "kind": head["kind"],
                  "conditions": conditions, "method": method}
        notes = [row["note"] for _, row, _ in entry["rows"] if row["note"] and row["ok"].lower() != "no"]
        if head["kind"] == "check":
            failures, ok = [], 0
            for where, row, _ in entry["rows"]:
                if row["ok"].lower() not in ("yes", "no"):
                    sys.exit(f"{where}: ok must be yes or no for a check")
                if row["ok"].lower() == "yes":
                    ok += 1
                else:
                    failures.append(row["note"] or f"Attempt {len(failures) + ok + 1} failed")
            result.update({"successes": ok, "attempts": len(entry["rows"]), "failures": failures})
        else:
            if not head["unit"]:
                sys.exit(f"{path}: {area}/{rid} needs a unit")
            samples = []
            for where, row, _ in entry["rows"]:
                try:
                    samples.append(float(row["value"]))
                except ValueError:
                    sys.exit(f"{where}: value '{row['value']}' is not a number")
            result["unit"] = head["unit"]
            result.update(common.stats(samples))
        if notes:
            result["notes"] = notes
        results.append(result)
    return results


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("csv")
    p.add_argument("--device", required=True, help="model, e.g. 'iPad Pro 11-inch (M5)'")
    p.add_argument("--os", required=True, help="e.g. 'iPadOS 27.2'")
    p.add_argument("--pencil", help="e.g. 'Apple Pencil Pro'")
    p.add_argument("--refresh-rate", type=int, help="display refresh rate in Hz")
    p.add_argument("--app-version", required=True)
    p.add_argument("--build", required=True)
    p.add_argument("--commit", help="short commit of the build (default: this checkout's)")
    p.add_argument("--configuration", default="Release")
    p.add_argument("--method", required=True, help="how it was measured")
    p.add_argument("--date", default=datetime.date.today().isoformat())
    p.add_argument("--note", action="append", default=[], help="a note for the run; repeat for more")
    p.add_argument("--partial", action="append", default=[], metavar="AREA=REASON",
                   help="mark a measured area as partial and say what is missing")
    p.add_argument("--id")
    p.add_argument("--force", action="store_true")
    p.add_argument("--out", help="write the run folder here instead of docs/benchmarks/runs, to try a run")
    args = p.parse_args()

    partial = {}
    for item in args.partial:
        area, _, reason = item.partition("=")
        if not reason:
            sys.exit(f"--partial wants AREA=REASON, got '{item}'")
        partial[area] = reason
    areas = common.load_areas()
    results = read_csv(args.csv, args.method)
    device = {"model": args.device, "os": args.os}
    facts = {"iPad": args.device}
    if args.pencil:
        device["pencil"] = args.pencil
        facts["Apple Pencil"] = args.pencil
    if args.refresh_rate:
        device["refreshRateHz"] = args.refresh_rate
        facts["refresh rate"] = f"{args.refresh_rate} Hz"
    for r in results:
        r["conditions"].update({k: v for k, v in facts.items() if k not in r["conditions"]})
    entries = common.area_entries(results, areas, partial=partial)
    for area in partial:
        if area not in {r["area"] for r in results}:
            sys.exit(f"--partial names '{area}', which has no results")
    data = {
        "schema": 1,
        "id": args.id or common.next_run_id(args.date, "manual"),
        "date": args.date, "kind": "manual",
        "app": {"version": args.app_version, "build": args.build,
                "commit": args.commit or common.git_info()[0], "configuration": args.configuration},
        "device": device, "suiteRuns": 1, "notes": args.note, "areas": entries,
    }
    path = common.write_run(data, args.force, args.out)
    render.render_file(path, areas)
    print(common.summary(data))
    print(f"Wrote {path.resolve().relative_to(common.ROOT) if path.resolve().is_relative_to(common.ROOT) else path} and report.md")


if __name__ == "__main__":
    main()
