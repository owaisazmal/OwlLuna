#!/usr/bin/env python3
# Usage: run-tests.py <name> [--beautify] [--shard <part>/<parts>] --select "<-only-testing and -skip-testing flags>" [-- <more xcodebuild flags>]
# Runs the selection on $SIMULATOR_UDID from $XCTESTRUN. A run that fails has its failed tests run once more in a fresh
# test runner on a rebooted simulator, and fails the step only if they fail again. Leaves <name>-1 and <name>-2 in $RUNNER_TEMP.
# --shard runs one part of the selected target, whose classes are dealt out by length to even out the time.
# In --select, -phone-only:<target> stands for the target's tests that skip themselves on an iPad.

import os
import re
import shlex
import subprocess
import sys
from collections import Counter
from pathlib import Path

from simctl import simctl

TEST_CASE = re.compile(r"Test Case '-\[(\w+)\.(\w+) (\w+)\]' (started|passed|failed|skipped|exceeded)")
TEST_CLASS = re.compile(r"(?:@\w+ |final |public |open )*class (\w+): *XCTestCase")
FUNCTION = re.compile(r"\s*(?:@\w+ |private |override )*func (\w+)")
PHONE_ONLY = re.compile(r"XCTSkip(?:Unless\(UIDevice\.current\.userInterfaceIdiom == \.phone|If\(UIDevice\.current\.userInterfaceIdiom == \.pad)\b")
# Past this many, something other than a slow runner is wrong, and the whole selection is run again.
MOST = 40


def class_lines(target):
    for file in sorted((Path(__file__).resolve().parents[2] / target).rglob("*.swift")):
        current = None
        for line in file.read_text(encoding="utf-8").splitlines():
            if match := TEST_CLASS.match(line):
                current = match.group(1)
            if current:
                yield current, line


def phone_only(target):
    found, function = [], ""
    for name, line in class_lines(target):
        if match := FUNCTION.match(line):
            function = match.group(1)
        elif PHONE_ONLY.search(line):
            # A skip in setUp is the whole class's.
            found.append(f"-only-testing:{target}/{name}" + (f"/{function}" if function.startswith("test") else ""))
    if not found:
        sys.exit(f"::error::No test in {target} skips itself on an iPad.")
    return found


def shard(selection, part):
    index, count = (int(number) for number in part.split("/"))
    target = next(flag for flag in selection if flag.startswith("-only-testing:")).split(":", 1)[1]
    skips = [flag for flag in selection if flag.startswith("-skip-testing:")]
    lengths = {name: length for name, length in Counter(name for name, _ in class_lines(target)).items()
               if f"-skip-testing:{target}/{name}" not in skips}
    if not 1 <= index <= count <= len(lengths):
        sys.exit(f"::error::Can't take part {part} of the {len(lengths)} test classes in {target}.")
    parts = [[] for _ in range(count)]
    totals = [0] * count
    for name in sorted(lengths, key=lambda name: (-lengths[name], name)):
        least = totals.index(min(totals))
        parts[least].append(name)
        totals[least] += lengths[name]
    if index < count:
        return [f"-only-testing:{target}/{name}" for name in parts[index - 1]] + skips
    # The last part is all that the others leave, so a class the search above misses still runs.
    return [f"-only-testing:{target}", *skips] + [f"-skip-testing:{target}/{name}" for other in parts[:-1] for name in other]


def run(name, attempt, selection, options, beautify):
    temp = Path(os.environ["RUNNER_TEMP"])
    log = temp / f"{name}-{attempt}.log"
    command = ["xcodebuild", "test-without-building",
               "-xctestrun", os.environ["XCTESTRUN"],
               "-destination", f"platform=iOS Simulator,id={os.environ['SIMULATOR_UDID']}",
               *selection, "-parallel-testing-enabled", "NO", *options,
               "-resultBundlePath", str(temp / f"{name}-{attempt}.xcresult")]
    pipeline = f"{shlex.join(command)} 2>&1 | tee {shlex.quote(str(log))}"
    if beautify:
        pipeline += " | xcbeautify --renderer github-actions"
    done = subprocess.run(["bash", "-o", "pipefail", "-c", pipeline], stdin=subprocess.DEVNULL)
    return done.returncode == 0, log


def failed_tests(log):
    # The last word on each test: one that passed on xcodebuild's own retry has passed, one cut short has not.
    # One that "exceeded execution time allowance" has failed, even if it passes a moment later.
    last = {}
    with open(log, errors="replace") as lines:
        for line in lines:
            if match := TEST_CASE.search(line):
                target, suite, test, state = match.groups()
                name = f"{target}/{suite}/{test}"
                if state == "started" or last.get(name) != "exceeded":
                    last[name] = state
    return [test for test, state in last.items() if state in ("started", "failed", "exceeded")]


def reboot():
    udid = os.environ["SIMULATOR_UDID"]
    simctl("shutdown", udid, check=False)
    simctl("bootstatus", udid, "-b")
    if appearance := os.environ.get("APPEARANCE"):
        simctl("ui", udid, "appearance", appearance)


def main():
    arguments, options = sys.argv[1:], []
    if "--" in arguments:
        cut = arguments.index("--")
        arguments, options = arguments[:cut], arguments[cut + 1:]
    name, beautify = arguments[0], "--beautify" in arguments
    selection = []
    for flag in shlex.split(arguments[arguments.index("--select") + 1]):
        selection += phone_only(flag.split(":", 1)[1]) if flag.startswith("-phone-only:") else [flag]
    if "--shard" in arguments:
        selection = shard(selection, arguments[arguments.index("--shard") + 1])

    passed, log = run(name, 1, selection, options, beautify)
    if passed:
        return 0
    failed = failed_tests(log)
    some = 0 < len(failed) <= MOST
    again = [f"-only-testing:{test}" for test in failed] if some else selection
    what = ", ".join(test.split("/", 1)[1] for test in failed) if some else "the whole selection"
    print(f"::warning title={name} run again::The first run failed, so these run once more in a fresh test runner "
          f"on a rebooted simulator%3A {what}", flush=True)
    reboot()
    passed, _ = run(name, 2, again, options, beautify)
    return 0 if passed else 1


if __name__ == "__main__":
    sys.exit(main())
