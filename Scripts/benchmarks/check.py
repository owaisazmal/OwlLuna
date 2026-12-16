#!/usr/bin/env python3
"""Check results.json files against the format in docs/benchmarks/README.md. Exits 1 on the first problem.

  check.py              every run under docs/benchmarks/runs
  check.py path ...     given files or run folders
"""
import datetime
import json
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bench_common as common
import render


class Bad(Exception):
    pass


def need(cond, msg):
    if not cond:
        raise Bad(msg)


def is_num(x):
    return isinstance(x, (int, float)) and not isinstance(x, bool)


def is_str(x):
    return isinstance(x, str) and x != ""


def close(a, b):
    return is_num(a) and abs(a - b) < 0.0006


def check_result(r, area_id, kind, where):
    for key in ("area", "id", "name", "kind", "conditions"):
        need(key in r, f"{where}: missing '{key}'")
    need(r["area"] == area_id, f"{where}: area '{r['area']}' sits under '{area_id}'")
    need(is_str(r["id"]) and is_str(r["name"]), f"{where}: id and name must be text")
    need(r["kind"] in common.RESULT_KINDS, f"{where}: kind '{r['kind']}' is not one of {common.RESULT_KINDS}")
    need(isinstance(r["conditions"], dict) and all(is_str(k) and isinstance(v, str) for k, v in r["conditions"].items()),
         f"{where}: conditions must map text to text")
    if kind == "automated":
        named = {"model", "os", "device"} & set(r["conditions"])
        need(not named, f"{where}: an automated result keeps {', '.join(sorted(named))} in the run's 'device', not its conditions")
    need(all(isinstance(n, str) for n in r.get("notes", [])) and isinstance(r.get("notes", []), list), f"{where}: notes must be a list of text")
    if kind == "manual":
        need(is_str(r.get("method")), f"{where}: a manual result needs 'method'")
    if kind == "historical":
        need(is_str(r.get("source")), f"{where}: a historical result needs 'source'")
    if r["kind"] == "check":
        s, a, f = r.get("successes"), r.get("attempts"), r.get("failures")
        need(isinstance(s, int) and isinstance(a, int) and 0 <= s <= a, f"{where}: successes must be a whole number from 0 to attempts")
        need(isinstance(f, list) and all(isinstance(x, str) for x in f), f"{where}: failures must be a list of sentences")
        need(len(f) <= a - s, f"{where}: {len(f)} failures listed but only {a - s} attempts failed")
        return
    need(is_str(r.get("unit")), f"{where}: needs a 'unit'")
    samples = r.get("samples")
    need(isinstance(samples, list) and all(is_num(x) for x in samples), f"{where}: samples must be a list of numbers")
    if kind == "historical" and not samples:
        need(r.get("n") is None, f"{where}: n must be null with no samples")
        need(is_num(r.get("median")), f"{where}: needs a median")
        return
    need(samples, f"{where}: has no samples")
    want = common.stats(samples)
    need(r.get("n") == len(samples), f"{where}: n is {r.get('n')} but there are {len(samples)} samples")
    for key in ("median", "min", "max"):
        need(close(r.get(key), want[key]), f"{where}: {key} is {r.get(key)} but the samples give {want[key]}")
    if "p95" in want:
        need(close(r.get("p95"), want["p95"]), f"{where}: p95 is {r.get('p95')} but the samples give {want['p95']}")
    else:
        need("p95" not in r, f"{where}: p95 needs 20 samples or more")


BANNED = re.compile(r"simulator|physical|real device", re.I)


def texts(data):
    yield "run note", data.get("notes", [])
    for e in data.get("areas", []):
        yield f"{e.get('id')} reason", [e.get("reason", "")]
        for r in e.get("results", []):
            where = f"{e.get('id')}/{r.get('id')}"
            yield f"{where} name", [r.get("name", "")]
            yield f"{where} conditions", [str(x) for kv in r.get("conditions", {}).items() for x in kv]
            yield f"{where} note", [r.get("note", ""), *r.get("notes", []), r.get("method", ""), *r.get("failures", [])]


def check_words(path, data):
    for where, items in texts(data):
        for item in items:
            if isinstance(item, str) and BANNED.search(item):
                raise Bad(f"{where} says '{BANNED.search(item).group(0)}': {item}")
    report = path.parent / "report.md"
    if report.exists():
        m = BANNED.search(report.read_text())
        need(not m, f"report.md says '{m.group(0) if m else ''}'")


def check_report(path, data, areas):
    report = path.parent / "report.md"
    need(report.exists(), "report.md is missing; run render.py --all")
    need(report.read_text() == render.render(data, areas), "report.md is out of date; run render.py --all")


def procedure_ids(area):
    text = (common.BENCH_DIR / area["procedure"]).read_text()
    return set(re.findall(r"^\| `([a-z0-9-]+)` \|", text, re.M))


def check_run(path, areas):
    data = json.loads(path.read_text())
    check_words(path, data)
    check_report(path, data, areas)
    need(data.get("schema") == 1, "schema must be 1")
    need(data.get("id") == path.parent.name, f"id '{data.get('id')}' does not match the folder '{path.parent.name}'")
    try:
        datetime.date.fromisoformat(data.get("date", ""))
    except ValueError:
        raise Bad("date must be YYYY-MM-DD")
    kind = data.get("kind")
    need(kind in common.KINDS, f"kind '{kind}' is not one of {common.KINDS}")
    need(re.fullmatch(r"\d{4}-\d\d-\d\d-" + kind + r"(-\d+)?", data["id"]) and data["id"].startswith(data["date"]),
         f"id '{data['id']}' should be <date>-{kind}, with -2, -3 and so on when that exists")
    hist = kind == "historical"
    app = data.get("app")
    need(isinstance(app, dict), "missing 'app'")
    for key in ("version", "build", "commit", "configuration"):
        need(key in app, f"app: missing '{key}'")
        need(is_str(app[key]) or (hist and app[key] is None), f"app.{key} must be text")
    dev = data.get("device")
    need(isinstance(dev, dict) and is_str(dev.get("model")) and is_str(dev.get("os")), "device needs 'model' and 'os'")
    host = data.get("host")
    if kind == "automated":
        need(isinstance(host, dict), "an automated run needs 'host'")
        for key in ("model", "os", "xcode"):
            need(is_str(host.get(key)), f"host.{key} must be text")
        need(is_num(host.get("loadAverage")), "host.loadAverage must be a number")
    else:
        need(host is None or isinstance(host, dict), "host must be an object")
    need(is_num(data.get("suiteRuns")) or (hist and data.get("suiteRuns") is None), "suiteRuns must be a number")
    need(isinstance(data.get("notes"), list) and all(isinstance(n, str) for n in data["notes"]), "notes must be a list of text")
    entries = data.get("areas")
    need(isinstance(entries, list), "missing 'areas'")
    wanted = [a["id"] for a in areas["areas"]]
    seen = [e.get("id") for e in entries]
    for aid in seen:
        need(aid in wanted, f"unknown area '{aid}'")
    need(len(seen) == len(set(seen)), "an area is listed twice")
    need(set(seen) == set(wanted), f"missing areas: {', '.join(sorted(set(wanted) - set(seen)))}")
    for e in entries:
        aid, status = e["id"], e.get("status")
        need(status in common.STATUSES, f"{aid}: status '{status}' is not one of {common.STATUSES}")
        results = e.get("results", [])
        if status == "pending":
            need(is_str(e.get("reason")), f"{aid}: a pending area needs a reason")
            need(not results, f"{aid}: a pending area has results")
        else:
            need(results, f"{aid}: {status} but no results")
            if status == "partial":
                need(is_str(e.get("reason")), f"{aid}: a partial area needs a reason")
        ids = [r.get("id") for r in results]
        need(len(ids) == len(set(ids)), f"{aid}: a result id is used twice")
        known = procedure_ids(next(a for a in areas["areas"] if a["id"] == aid)) if kind == "manual" else None
        for r in results:
            check_result(r, aid, kind, f"{aid}/{r.get('id')}")
            need(not known or r["id"] in known, f"{aid}/{r['id']}: the procedure does not define this id")


def main():
    areas = common.load_areas()
    paths = []
    for arg in sys.argv[1:]:
        p = Path(arg)
        paths.append(p / "results.json" if p.is_dir() else p)
    paths = paths or sorted(common.RUNS_DIR.glob("*/results.json"))
    if not paths:
        print("No results.json files found")
        return
    for path in paths:
        try:
            check_run(path, areas)
        except (Bad, json.JSONDecodeError) as e:
            print(f"{path}: {e}")
            sys.exit(1)
        print(f"ok {path}")


if __name__ == "__main__":
    main()
