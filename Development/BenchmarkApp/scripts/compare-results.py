#!/usr/bin/env python3
"""Compares two runs of the benchmarks, of the version before a change and of the version after it.

    Development/BenchmarkApp/scripts/compare-results.py <before.xcresult> <after.xcresult>

Prints the medians of the CPU instructions and of the clock times of each benchmark in the two result bundles, over all
the iterations of all the processes that the test plan ran. Run both versions on the same machine or device.
"""

from __future__ import annotations

import argparse
import json
import statistics
import subprocess
import sys

INSTRUCTIONS = "com.apple.dt.XCTMetric_CPU.instructions_retired"
CLOCK = "com.apple.dt.XCTMetric_Clock.time.monotonic"


def read(bundle: str, kind: str):
    command = ["xcrun", "xcresulttool", "get", "test-results", kind, "--path", bundle]
    return json.loads(subprocess.run(command, check=True, stdout=subprocess.PIPE).stdout)


def medians(bundle: str, metric: str) -> dict[str, float]:
    """The median of a metric for each benchmark, by the benchmark's name."""
    result = {}
    for test in read(bundle, "metrics"):
        values = [value for run in test.get("testRuns", []) for measured in run.get("metrics", [])
                  if measured.get("identifier") == metric for value in measured.get("measurements", [])]
        if values:
            result[test["testIdentifier"].replace("/test_", "/").removesuffix("()")] = statistics.median(values)
    return result


def machine(bundle: str) -> str:
    device = (read(bundle, "summary").get("devicesAndConfigurations") or [{}])[0].get("device", {})
    return " ".join(str(device[key]) for key in ("modelName", "platform", "osVersion", "osBuildNumber") if device.get(key))


def compare(title: str, before: dict[str, float], after: dict[str, float], scale: float) -> None:
    names = sorted(before.keys() & after.keys())
    if not names or not all(before[name] and after[name] for name in names):
        print(f"\n{title}: not measured in both runs. Virtual machines count no CPU instructions.")
        return
    width = max(map(len, names))
    print(f"\n{title:<{width}}  {'before':>10}  {'after':>10}  {'change':>7}")
    for name in names:
        change = after[name] / before[name] - 1
        print(f"{name:<{width}}  {before[name] * scale:>10.2f}  {after[name] * scale:>10.2f}  {change:>+7.1%}")


def main() -> int:
    parser = argparse.ArgumentParser(description="Compare two runs of the benchmarks.")
    parser.add_argument("before", help="the result bundle of the version before the change")
    parser.add_argument("after", help="the result bundle of the version after the change")
    bundles = parser.parse_args()
    try:
        machines = machine(bundles.before), machine(bundles.after)
        measured = [(medians(bundles.before, metric), medians(bundles.after, metric)) for metric in (INSTRUCTIONS, CLOCK)]
    except (OSError, ValueError, subprocess.CalledProcessError) as error:
        print(error, file=sys.stderr)
        return 1
    if machines[0] != machines[1]:
        print(f"The runs can't be compared: {machines[0]} ran before, and {machines[1]} after.", file=sys.stderr)
        return 1
    before, after = measured[1]
    if not before.keys() & after.keys():
        print("The runs have no benchmark in common.", file=sys.stderr)
        return 1

    print(machines[0])
    # XCTest reports the instructions in thousands and the times in seconds.
    compare("CPU instructions (millions)", *measured[0], 1e-3)
    compare("Clock time (ms)", *measured[1], 1e3)
    only = sorted(before.keys() ^ after.keys())
    if only:
        print(f"\nOnly in one run: {', '.join(only)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
