#!/usr/bin/env python3
# Usage: first-failures.py <folder>. For a nightly part that passed: gathers in <folder>/first-failures the raw logs and the
# failed tries' recordings and other attachments of the tests that needed a second try. Makes no folder if none did.

import json
import re
import shutil
import subprocess
import sys
from pathlib import Path

TEST_CASE = re.compile(r"Test Case '-\[(?:\w+\.)?(\w+) (\w+)\]' (started|passed|failed|skipped|exceeded)")
# What xcresulttool adds to an attachment's name, and the characters upload-artifact refuses.
ADDED = re.compile(r"_\d+_[0-9A-F]{8}(?:-[0-9A-F]{4}){3}-[0-9A-F]{12}")
REFUSED = re.compile(r'["*/:<>?\\|]')
# Past this many bytes the logs have to do for the rest.
MOST = 200_000_000


def failed_tries(log, passed):
    # A line can get lost in the app's output, so a result without a "started" is a try of its own, and a try without a result
    # has failed unless it's the last in a run that passed. One that "exceeded execution time allowance" has failed, whatever follows.
    tries = {}
    with open(log, errors="replace") as lines:
        for line in lines:
            if match := TEST_CASE.search(line):
                suite, test, state = match.groups()
                states = tries.setdefault(f"{suite}/{test}()", [])
                if state == "started" or not states or states[-1] in ("passed", "failed", "skipped"):
                    states.append(state)
                elif states[-1] != "exceeded":
                    states[-1] = state
    failed = {}
    for test, states in tries.items():
        if passed and states[-1] == "started":
            states[-1] = "passed"
        if numbers := [number for number, state in enumerate(states, 1) if state not in ("passed", "skipped")]:
            failed[test] = numbers
    return failed


def export(bundle, test, numbers, out):
    subprocess.run(["xcrun", "xcresulttool", "export", "attachments", "--path", str(bundle), "--test-id", test, "--output-path", str(out)],
                   stdout=subprocess.DEVNULL, timeout=120, check=True)
    manifest = out / "manifest.json"
    attachments = [item for entry in json.loads(manifest.read_text()) for item in entry["attachments"]]
    for index, item in enumerate(sorted(attachments, key=lambda item: item.get("timestamp", 0)), 1):
        file, number = out / item["exportedFileName"], item.get("repetitionNumber", 1)
        if number not in numbers:
            file.unlink()
            continue
        name = REFUSED.sub("_", ADDED.sub("", item["suggestedHumanReadableName"]).removesuffix(file.suffix))
        file.rename(out / f"try {number} {index:03} {' '.join(name.split())[:100]}{file.suffix}")
    manifest.unlink()


def main():
    folder = Path(sys.argv[1])
    kept, size, left_out = folder / "first-failures", 0, []
    for log in sorted(folder.glob("*.log")):
        # <name>-2 is run-tests.py running what failed in <name>-1 again.
        second = log.with_name(f"{log.stem[:-1]}2.log")
        failed = failed_tries(log, passed=log == second or not second.exists())
        if not failed and not second.exists():
            continue
        kept.mkdir(exist_ok=True)
        shutil.copy(log, kept)
        for test, numbers in failed.items():
            if size > MOST:
                left_out.append(test)
                continue
            out = kept / log.stem / test.replace("/", ".").removesuffix("()")
            try:
                export(log.with_suffix(".xcresult"), test, numbers, out)
            except (subprocess.SubprocessError, OSError, ValueError, KeyError) as error:
                print(f"::warning title=First failure not kept::Only {log.name} shows {test}.\n{error}", flush=True)
            taken = [file.stat().st_size for file in out.glob("*")]
            size += sum(taken)
            print(f"{log.stem}: {test} failed on try {' and '.join(map(str, numbers))}: {len(taken)} files, {sum(taken) / 1e6:.1f} MB", flush=True)
    if left_out:
        print(f"::warning title=First failures left out::{len(left_out)} are only in the logs%3A {', '.join(left_out)}", flush=True)


if __name__ == "__main__":
    main()
