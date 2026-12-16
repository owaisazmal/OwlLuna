"""Shared helpers for the benchmark scripts."""
import json
import math
import re
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
BENCH_DIR = ROOT / "docs" / "benchmarks"
RUNS_DIR = BENCH_DIR / "runs"
KINDS = ("automated", "manual", "historical")
STATUSES = ("measured", "partial", "pending")
RESULT_KINDS = ("timing", "value", "check")


def load_areas():
    return json.loads((BENCH_DIR / "areas.json").read_text())


def half_up(value, places=3):
    scale = 10 ** places
    return math.copysign(math.floor(abs(value) * scale + 0.5) / scale, value)


def stats(samples):
    """Same as BenchReport.stats in the Swift bench code."""
    ordered = sorted(samples)
    if not ordered:
        return {"n": 0, "samples": []}
    n = len(ordered)
    mid = n // 2
    median = (ordered[mid - 1] + ordered[mid]) / 2 if n % 2 == 0 else ordered[mid]
    out = {
        "n": n,
        "samples": [half_up(s) for s in samples],
        "median": half_up(median),
        "min": half_up(ordered[0]),
        "max": half_up(ordered[-1]),
    }
    if n >= 20:
        out["p95"] = half_up(ordered[math.ceil(0.95 * n) - 1])
    return out


def merge_results(lines):
    """Merge BENCH results with the same area and id; samples are joined and stats worked out again."""
    merged = {}
    notes = []
    for line in lines:
        key = (line["area"], line["id"])
        if key not in merged:
            first = {k: v for k, v in line.items() if k not in ("n", "samples", "median", "min", "max", "p95")}
            first["_samples"] = []
            first["_failures"] = []
            first["_successes"] = 0
            first["_attempts"] = 0
            merged[key] = first
        cur = merged[key]
        if line.get("kind") != cur["kind"]:
            raise SystemExit(f"{key[0]}/{key[1]} reported as both {cur['kind']} and {line.get('kind')}")
        if line.get("conditions") != cur["conditions"]:
            note = f"{key[0]}/{key[1]}: conditions differed between repeats; the first are kept"
            if note not in notes:
                notes.append(note)
        if cur["kind"] == "check":
            cur["_successes"] += line.get("successes", 0)
            cur["_attempts"] += line.get("attempts", 0)
            cur["_failures"].extend(line.get("failures", []))
        else:
            cur["_samples"].extend(line.get("samples", []))
    results = []
    for cur in merged.values():
        samples, failures = cur.pop("_samples"), cur.pop("_failures")
        successes, attempts = cur.pop("_successes"), cur.pop("_attempts")
        if cur["kind"] == "check":
            cur.update({"successes": successes, "attempts": attempts, "failures": failures})
        else:
            cur.update(stats(samples))
        results.append(cur)
    return results, notes


def area_entries(results, areas, partial=None):
    by_area = {}
    for r in results:
        by_area.setdefault(r["area"], []).append(r)
    known = {a["id"] for a in areas["areas"]}
    for a in by_area:
        if a not in known:
            raise SystemExit(f"Result for unknown area '{a}'")
    entries = []
    for area in areas["areas"]:
        aid = area["id"]
        if aid in by_area:
            entry = {"id": aid, "status": "measured", "results": by_area[aid]}
            if partial and aid in partial:
                entry["status"] = "partial"
                entry["reason"] = partial[aid]
        elif area["method"] == "manual":
            entry = {"id": aid, "status": "pending", "reason": area["pendingReason"]}
        else:
            entry = {"id": aid, "status": "pending", "reason": "Not run this time."}
        entries.append(entry)
    return entries


def next_run_id(date, kind):
    base = f"{date}-{kind}"
    run_id, n = base, 1
    while (RUNS_DIR / run_id).exists():
        n += 1
        run_id = f"{base}-{n}"
    return run_id


def slugify(text):
    text = text.lower().replace("-inch", "")
    text = re.sub(r"[^a-z0-9]+", "-", text)
    return text.strip("-")


def git(*args):
    return subprocess.run(["git", *args], cwd=ROOT, capture_output=True, text=True).stdout.strip()


def git_info():
    commit = git("rev-parse", "--short", "HEAD") or "unknown"
    lines = [l for l in git("status", "--porcelain").splitlines() if "docs/benchmarks/runs" not in l]
    return commit, bool(lines)


def app_versions(configuration="Debug"):
    text = (ROOT / "OwlLuna.xcodeproj" / "project.pbxproj").read_text()
    for block in re.findall(r"buildSettings = \{(.*?)\n\t\t\t\};", text, re.S):
        if re.search(r'PRODUCT_BUNDLE_IDENTIFIER = "\$\(BUNDLE_ID_PREFIX\)\.OwlLuna";', block):
            version = re.search(r"MARKETING_VERSION = ([^;]+);", block)
            build = re.search(r"CURRENT_PROJECT_VERSION = ([^;]+);", block)
            if version and build:
                return version.group(1).strip('"'), build.group(1).strip('"')
    raise SystemExit("Could not read MARKETING_VERSION and CURRENT_PROJECT_VERSION for the app target")


def dumps(data):
    text = json.dumps(data, indent=2, ensure_ascii=False)
    return re.sub(r"\[\s+([-\d.,eE\s]+?)\s+\]", lambda m: "[" + ", ".join(x.strip() for x in m.group(1).split(",")) + "]", text) + "\n"


def write_run(data, force, out=None):
    folder = (Path(out) if out else RUNS_DIR) / data["id"]
    target = folder / "results.json"
    if target.exists() and not force:
        raise SystemExit(f"{target.relative_to(ROOT)} already exists; use --force to overwrite")
    folder.mkdir(parents=True, exist_ok=True)
    target.write_text(dumps(data))
    return target


def summary(data):
    lines = [f"Run {data['id']}"]
    for entry in data["areas"]:
        if entry["status"] == "pending":
            lines.append(f"  {entry['id']}: pending ({entry['reason']})")
        else:
            results = entry["results"]
            checks = [r for r in results if r["kind"] == "check"]
            bad = sum(1 for r in checks if r["successes"] < r["attempts"])
            tail = f", {bad} checks with failures" if bad else ""
            lines.append(f"  {entry['id']}: {entry['status']}, {len(results)} results{tail}")
    return "\n".join(lines)
