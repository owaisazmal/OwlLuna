#!/usr/bin/env python3
# Usage: simctl.py <simctl arguments>. Runs xcrun simctl, and runs it again if it crashes.
# On a busy runner simctl can abort while it connects to CoreSimulator ("Invalid parameter not satisfying: devicePair"),
# before it has done anything, so a crashed run is safe to repeat.

import subprocess
import sys
import time

TRIES = 3


def simctl(*arguments, check=True, capture=False):
    for attempt in range(1, TRIES + 1):
        done = subprocess.run(["xcrun", "simctl", *arguments], stdout=subprocess.PIPE if capture else None, text=True)
        if done.returncode >= 0 or attempt == TRIES:
            break
        print(f"::warning title=simctl crashed::simctl {arguments[0]} died of signal {-done.returncode}, "
              f"so it runs again ({attempt + 1} of {TRIES}).", flush=True)
        time.sleep(10)
    if check and done.returncode != 0:
        raise subprocess.CalledProcessError(done.returncode, done.args, done.stdout)
    return done


if __name__ == "__main__":
    code = simctl(*sys.argv[1:], check=False).returncode
    sys.exit(128 - code if code < 0 else code)
