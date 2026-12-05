#!/usr/bin/env python3
"""Make report.md beside a results.json; --all re-renders every run and writes runs/README.md.

Number rule: below 1 two decimals, 1 to below 10 one decimal, 10 and above whole with a comma for thousands, but whole figures print whole when every sample is a whole number; unit after a space; range "60 to 82 ms".
"""
import argparse
import json
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bench_common as common


def number(x, whole=False):
    if x is None:
        return ""
    if whole and x == int(x):
        return f"{int(x):,}"
    a = abs(x)
    if a < 1 and f"{a:.2f}" != "1.00":
        return f"{x:.2f}"
    if a < 10 and f"{a:.1f}" != "10.0":
        return f"{x:.1f}"
    return f"{math.copysign(math.floor(a + 0.5), x):,.0f}"


def with_unit(x, unit, whole=False):
    text = number(x, whole)
    return f"{text} {unit}" if text and unit else text


def conditions(result, shared=()):
    text = ", ".join(f"{k}: {v}" for k, v in result.get("conditions", {}).items() if (k, v) not in shared)
    return text.replace("|", "/")


def shared_conditions(results):
    if len(results) < 2:
        return ()
    first = set(results[0].get("conditions", {}).items())
    for r in results[1:]:
        first &= set(r.get("conditions", {}).items())
    return tuple(k for k in results[0].get("conditions", {}).items() if k in first)


def table(rows, header):
    keep = [i for i in range(len(header)) if any(r[i] for r in rows)] or [0]
    lines = ["| " + " | ".join(header[i] for i in keep) + " |", "|" + "---|" * len(keep)]
    for r in rows:
        lines.append("| " + " | ".join(str(r[i]) for i in keep) + " |")
    return lines


def measure_rows(results, shared):
    rows = []
    for r in results:
        unit = r.get("unit", "")
        whole = bool(r.get("samples")) and all(float(v).is_integer() for v in r["samples"])
        rng = ""
        if r.get("min") is not None and r.get("max") is not None and r["min"] != r["max"]:
            rng = f"{number(r['min'], whole)} to {with_unit(r['max'], unit, whole)}"
        n = r.get("n")
        rows.append([r["name"], with_unit(r.get("median"), unit, whole), rng, with_unit(r.get("p95"), unit, whole),
                     "median only" if n is None else n, conditions(r, shared), r.get("method", ""), r.get("source", ""),
                     "; ".join(filter(None, [r.get("note", ""), *r.get("notes", [])]))])
    return rows


def render(data, areas):
    out = [f"# Benchmark run {data['id']}", ""]
    app = data["app"]
    commit = app.get("commit")
    if commit and app.get("dirty"):
        commit += " (with uncommitted changes)"
    facts = [("Date", data["date"]), ("OwlLuna version", app.get("version")), ("Build", app.get("build")),
             ("Commit", commit), ("Configuration", app.get("configuration")), ("Suite runs", data.get("suiteRuns"))]
    out += [f"- {k}: {v}" for k, v in facts if v not in (None, "")]
    by_id = {e["id"]: e for e in data["areas"]}
    for group in areas["groups"]:
        out += ["", f"## {group['title']}"]
        for area in areas["areas"]:
            if area["group"] != group["id"] or area["id"] not in by_id:
                continue
            entry = by_id[area["id"]]
            out += ["", f"### {area['title']}", "", area["question"], ""]
            if entry["status"] == "pending":
                out.append(entry["reason"])
            else:
                if entry["status"] == "partial":
                    out += [f"Partly measured. {entry['reason']}", ""]
                shared = shared_conditions(entry["results"])
                if shared:
                    text = ", ".join(f"{k}: {v}" for k, v in shared).replace("|", "/")
                    out += [f"Conditions for every row: {text}", ""]
                timed = [r for r in entry["results"] if r["kind"] != "check"]
                checks = [r for r in entry["results"] if r["kind"] == "check"]
                if timed:
                    out += table(measure_rows(timed, shared),
                                 ["Measure", "Median", "Range", "p95", "n", "Conditions", "Method", "Source", "Note"])
                if checks:
                    out += [""] if timed else []
                    rows = [[r["name"], f"{r['successes']} of {r['attempts']}", conditions(r, shared), r.get("method", ""),
                             r.get("source", ""), "; ".join(r.get("notes", []))] for r in checks]
                    out += table(rows, ["Check", "Passed", "Conditions", "Method", "Source", "Note"])
                    for r in checks:
                        for failure in r.get("failures", []):
                            out.append(f"- {r['name']}: {failure}")
            out += ["", f"Procedure: [{area['procedure']}](../../{area['procedure']})"]
    if data.get("notes"):
        out += ["", "## Notes", ""] + [f"- {n}" for n in data["notes"]]
    return "\n".join(out) + "\n"


def render_file(path, areas):
    data = json.loads(path.read_text())
    (path.parent / "report.md").write_text(render(data, areas))
    return data


def index(runs):
    lines = ["# Benchmark runs", "",
             "Every published run, newest first. A run is never edited; a later build gets a new folder.", "",
             "| Date | Kind | Build | Report |", "|---|---|---|---|"]
    for d in sorted(runs, key=lambda r: (r["date"], r["id"]), reverse=True):
        build = d["app"].get("build")
        version = d["app"].get("version")
        label = f"{version} ({build})" if version and build else "unknown"
        lines.append(f"| {d['date']} | {d['kind']} | {label} | [{d['id']}]({d['id']}/report.md) |")
    return "\n".join(lines) + "\n"


def main():
    p = argparse.ArgumentParser(description="Make report.md for a run")
    p.add_argument("run", nargs="?", help="a results.json or its folder")
    p.add_argument("--all", action="store_true")
    args = p.parse_args()
    areas = common.load_areas()
    if args.all:
        runs = [render_file(f, areas) for f in sorted(common.RUNS_DIR.glob("*/results.json"))]
        (common.RUNS_DIR / "README.md").write_text(index(runs))
        print(f"Rendered {len(runs)} runs and runs/README.md")
    elif args.run:
        path = Path(args.run)
        path = path / "results.json" if path.is_dir() else path
        render_file(path, areas)
        print(f"Wrote {path.parent / 'report.md'}")
    else:
        p.error("give a run or --all")


if __name__ == "__main__":
    main()
