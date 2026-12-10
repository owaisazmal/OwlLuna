"""Start-writing cold launches with no test attached.

The app is started from the command line with -benchProbes, reopens the bench notebook by itself and prints its
marks as a BENCH-LAUNCH line once the page is ready for ink. Each launch is timed in the Debug build the tests use
and in an optimised build of the same code with only the bench launch arguments compiled in (BENCH).
"""
import json
import os
import plistlib
import re
import select
import subprocess
import time
from pathlib import Path

import bench_common as common

AREA = "start-writing"
NOTEBOOKS = (("small", "bench-start-small", "3 pages of 50 strokes"),
             ("heavy", "bench-start-heavy", "100 pages of 500 strokes, 1,000 on page 1"))
RUNS = 5
TIMEOUT = 20
# A reopening still under way when the app is stopped counts as a crash and isn't repeated, so each launch is left 4 s.
SETTLE = 4
GAP = 2
LINE_RE = re.compile(r"BENCH-LAUNCH (\{.*\})\r?\n")
PHASE_RE = re.compile(r'\("([\w-]+)", "([^"]+)", "(\w+)", "(\w+)"\)')
LAUNCH = "started from the command line with no test attached and stopped 4 s after the page is ready; the notebook reopens by itself"
BUILDS = {
    "launch": ("Launch with no test attached", "Debug, the build the tests use", "Debug"),
    "optimised": ("Optimised build, launch with no test attached", "Release, optimised, with only the bench launch arguments compiled in (BENCH)", "optimised"),
}


def phases():
    text = (common.ROOT / "OwlLunaUITests/Bench/StartWritingBench.swift").read_text()
    found = PHASE_RE.findall(text.split("phases:")[1].split("]\n")[0])
    if not found:
        raise SystemExit("Could not read the phases from StartWritingBench.swift")
    return found


def build_optimised(scheme, dest, derived, log_path):
    """The optimised app, or None when the build fails."""
    cmd = ["xcodebuild", "build", "-project", str(common.ROOT / "OwlLuna.xcodeproj"), "-scheme", scheme,
           "-configuration", "Release", "-destination", dest, "-derivedDataPath", str(derived),
           "SWIFT_ACTIVE_COMPILATION_CONDITIONS=BENCH"]
    print("building the optimised app")
    with open(log_path, "w") as log:
        code = subprocess.run(cmd, cwd=common.ROOT, stdout=log, stderr=subprocess.STDOUT).returncode
    app = Path(derived) / "Build/Products/Release-iphonesimulator/OwlLuna.app"
    return app if code == 0 and app.exists() else None


def simctl(*args, check=True):
    out = subprocess.run(["xcrun", "simctl", *args], capture_output=True, text=True)
    if check and out.returncode != 0:
        raise RuntimeError(f"simctl {' '.join(args)}: {out.stderr.strip()}")
    return out.stdout


class Launcher:
    def __init__(self, udid, log):
        self.udid, self.log = udid, log
        self.bundle = None

    def install(self, app):
        simctl("install", self.udid, str(app))
        self.bundle = plistlib.loads((Path(app) / "Info.plist").read_bytes())["CFBundleIdentifier"]

    def container(self):
        return Path(simctl("get_app_container", self.udid, self.bundle, "data").strip())

    def prefs(self):
        return str(self.container() / "Library/Preferences" / self.bundle)

    def scenes(self):
        text = simctl("spawn", self.udid, "defaults", "export", self.prefs(), "-", check=False)
        return list(plistlib.loads(text.encode()).get("owlluna.windowNotebooks", {})) if text.strip() else []

    def notebook(self, root):
        found = sorted((self.container() / "Library/Application Support/UITesting" / root).rglob("*.owlluna"))
        return found[0].stem if len(found) == 1 else None

    def plant(self, root, notebook):
        """Has every window the app keeps reopen `notebook`, as if it had been left open there."""
        if not self.scenes():
            self.launch(root, wait=False)
        kept = "".join(f"<key>{s}</key><array><string>{notebook}</string><string></string></array>" for s in self.scenes())
        simctl("spawn", self.udid, "defaults", "write", self.prefs(), "owlluna.windowNotebooks", f"<dict>{kept}</dict>")
        simctl("spawn", self.udid, "defaults", "write", self.prefs(), "owlluna.windowsRestoring", "-array")

    def forget(self):
        """Leaves every window with nothing to reopen, so the app's next ordinary launch isn't sent to a bench notebook."""
        kept = "".join(f"<key>{s}</key><array><string></string><string></string></array>" for s in self.scenes())
        simctl("spawn", self.udid, "defaults", "write", self.prefs(), "owlluna.windowNotebooks", f"<dict>{kept}</dict>")

    def launch(self, root, wait=True):
        """One cold launch: its marks once the page is ready, or None when it didn't get there in time."""
        simctl("terminate", self.udid, self.bundle, check=False)
        time.sleep(GAP)
        proc = subprocess.Popen(["xcrun", "simctl", "launch", "--console-pty", self.udid, self.bundle,
                                 "-storageRoot", root, "-drawingInput", "anyInput", "-benchProbes"],
                                stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        text, record = "", None

        def read(until, stop_at_record):
            """Reads the app's output until `until`; the pipe is kept drained after the record so the app never waits on it."""
            nonlocal text, record
            while time.time() < until and not (stop_at_record and record):
                if select.select([proc.stdout], [], [], 0.1)[0]:
                    chunk = os.read(proc.stdout.fileno(), 65536)
                    if not chunk:
                        return
                    text += chunk.decode(errors="replace")
                m = record is None and LINE_RE.search(text)
                if m:
                    record = json.loads(m.group(1))

        read(time.time() + (TIMEOUT if wait else SETTLE + 1), True)
        if record is not None:
            read(time.time() + SETTLE, False)
        simctl("terminate", self.udid, self.bundle, check=False)
        try:
            proc.wait(timeout=10)
        except subprocess.TimeoutExpired:
            proc.kill()
        return record

    def measure(self, build, name, root):
        """A launch to warm up, then RUNS timed ones; a launch that doesn't reopen the notebook is tried again."""
        notebook = self.notebook(root)
        if not notebook:
            return [], f"{AREA}: no single notebook in {root} for the {BUILDS[build][2]} build's launches; run the bench tests first"
        self.plant(root, notebook)
        records, misses, warm = [], 0, False
        while len(records) < RUNS and misses < 3:
            record = self.launch(root)
            if record is None or "editorReadyMs" not in record:
                misses += 1
                self.log.write(f"{build} {name}: the notebook didn't reopen within {TIMEOUT} s; setting it to reopen again\n")
                self.plant(root, notebook)
                continue
            self.log.write(f"{build} {name}{'' if warm else ' warm-up'}: {json.dumps(record, sort_keys=True)}\n")
            if warm:
                records.append(record)
            warm = True
        note = None if len(records) == RUNS else f"{AREA}: {len(records)} of {RUNS} launches of the {name} notebook reached the page in the {BUILDS[build][2]} build"
        return records, note


def results(build, name, fixture, records, steps):
    label, built, _ = BUILDS[build]
    conditions = {"notebook": fixture, "runs": str(RUNS), "launch": LAUNCH, "build": built}

    def gap(to, start=None):
        return [r[to + "Ms"] - (r[start + "Ms"] if start else 0) for r in records
                if to + "Ms" in r and (start is None or start + "Ms" in r)]

    def timing(rid, text, samples):
        return {"area": AREA, "id": rid, "name": text, "kind": "timing", "conditions": conditions, "unit": "ms", **common.stats(samples)}

    out = [
        timing(f"{build}-to-app-code-{name}", f"{label}: process start to the app delegate's didFinishLaunching", gap("didFinishLaunching")),
        timing(f"{build}-ready-{name}", f"{label}: process start to the reopened page's ink on screen, ready to write on", gap("editorReady")),
        timing(f"{build}-app-first-frame-{name}", f"{label}: the app's own code starting to the first frame of the library or editor",
               gap("firstFrame", "didFinishLaunching")),
        timing(f"{build}-app-ready-{name}", f"{label}: the app's own code starting to the reopened page's ink on screen",
               gap("editorReady", "didFinishLaunching")),
    ]
    if build == "optimised":
        out += [timing(f"optimised-phase-{step}-{name}", f"{label}, within the app's own time: {covers}", gap(to, start))
                for step, covers, start, to in steps]
    return out


def run(udid, debug_app, optimised_app, log_path):
    """Times the launches of both builds and writes their BENCH lines to `log_path`; returns notes."""
    steps, notes = phases(), []
    with open(log_path, "w") as log:
        launcher = Launcher(udid, log)
        for build, app in (("launch", debug_app), ("optimised", optimised_app)):
            if app is None:
                notes.append(f"{AREA}: the optimised build failed, so its launches were not timed")
                continue
            launcher.install(app)
            for name, root, fixture in NOTEBOOKS:
                print(f"  {build} launches, {name} notebook")
                records, note = launcher.measure(build, name, root)
                if note:
                    notes.append(note)
                for line in results(build, name, fixture, records, steps) if records else []:
                    log.write(f"BENCH {json.dumps(line, sort_keys=True)}\n")
        launcher.install(debug_app)
        launcher.forget()
    return notes
