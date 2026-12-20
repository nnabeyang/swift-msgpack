#!/usr/bin/env python3
"""Writes the comment of a pull request that compares the two versions that a build of the benchmarks measured.

    Development/BenchmarkApp/scripts/benchmark-report.py --metrics <metrics.json> --summary <summary.json> \\
        --build <number> --commit <commit> --baseline <commit> --details-url <URL>

The metrics and the summary are what `xcrun xcresulttool get test-results metrics` and `... summary` print for the
result bundle of the build. Each benchmark is a pair of tests, `<class>/test_<name>_1_baseline()` and
`<class>/test_<name>_2_current()`, measured one after the other in the same run, so the comment compares the median
of their clock times. Xcode Cloud's virtual machines count no CPU instructions, so the clock time is the value.

The comment starts with MARKER, so that a later build can find it and update it. The script prints the comment.
"""

from __future__ import annotations

import argparse
import json
import re
import statistics
import sys
from dataclasses import dataclass

MARKER = "<!-- benchmark-report -->"
THRESHOLD = 0.05
CLOCK = "com.apple.dt.XCTMetric_Clock.time.monotonic"
TEST = re.compile(r"^(?P<suite>\w+)/test_(?P<name>\w+)_(?:1_(?P<baseline>baseline)|2_current)\(\)$")


@dataclass
class Measurement:
    median: float
    rsd: float

    @staticmethod
    def of(values: list[float]) -> Measurement:
        mean = statistics.fmean(values)
        return Measurement(statistics.median(values), statistics.pstdev(values) / mean if mean else 0.0)


@dataclass
class Comparison:
    suite: str
    name: str
    baseline: Measurement
    current: Measurement

    @property
    def change(self) -> float:
        return self.current.median / self.baseline.median - 1 if self.baseline.median else 0.0

    @property
    def notable(self) -> bool:
        return abs(self.change) > THRESHOLD


def compare(metrics: list[dict]) -> tuple[list[Comparison], list[str]]:
    """The benchmarks whose two versions both have a clock time, and the tests that have no pair."""
    versions: dict[tuple[str, str], dict[str, Measurement]] = {}
    for test in metrics:
        match = TEST.match(test.get("testIdentifier", ""))
        if not match:
            continue
        values = [value
                  for run in test.get("testRuns", [])
                  for metric in run.get("metrics", []) if metric.get("identifier") == CLOCK
                  for value in metric.get("measurements", [])]
        if values:
            version = "baseline" if match["baseline"] else "current"
            versions.setdefault((match["suite"], match["name"]), {})[version] = Measurement.of(values)

    comparisons, unpaired = [], []
    for (suite, name), measured in sorted(versions.items()):
        if len(measured) == 2:
            comparisons.append(Comparison(suite, name, measured["baseline"], measured["current"]))
        else:
            unpaired.append(f"{suite}/{name}")
    return comparisons, unpaired


def environment(summary: dict) -> str:
    devices = summary.get("devicesAndConfigurations") or [{}]
    device = devices[0].get("device", {})
    system = " ".join(part for part in (device.get("platform"), device.get("osVersion")) if part) or "unknown"
    if device.get("osBuildNumber"):
        system += f" ({device['osBuildNumber']})"
    return ", ".join(part for part in (system, device.get("modelName")) if part)


def change_text(comparison: Comparison) -> str:
    text = f"{comparison.change * 100:+.1f}%"
    if not comparison.notable:
        return text
    return f"**{text}** {'slower' if comparison.change > 0 else 'faster'}"


def table(comparisons: list[Comparison]) -> list[str]:
    lines = ["| Benchmark | Baseline (ms) | PR (ms) | Diff | rsd |", "|---|---:|---:|---:|---:|"]
    for comparison in comparisons:
        rsd = max(comparison.baseline.rsd, comparison.current.rsd)
        lines.append(f"| `{comparison.suite}/{comparison.name}` | {comparison.baseline.median * 1000:.2f}"
                     f" | {comparison.current.median * 1000:.2f} | {change_text(comparison)} | {rsd * 100:.1f}% |")
    return lines


def report(metrics: list[dict], summary: dict, build: str, commit: str, baseline: str, details_url: str) -> str:
    comparisons, unpaired = compare(metrics)
    notable = [comparison for comparison in comparisons if comparison.notable]
    lines = [
        MARKER,
        "## Benchmarks",
        "",
        f"[Build {build}]({details_url}) of Xcode Cloud measured {commit[:8]} (this pull request) and"
        f" {baseline[:8]} (the baseline) in the same run, on {environment(summary)}.",
        "",
    ]
    if not comparisons:
        lines.append("The result bundle has no measurement of the benchmarks.")
    elif notable:
        lines += [f"{len(notable)} of {len(comparisons)} benchmarks changed by more than {THRESHOLD:.0%}.", ""]
        lines += table(notable)
    else:
        lines.append(f"No benchmark of {len(comparisons)} changed by more than {THRESHOLD:.0%}.")
    if comparisons:
        lines += ["", "<details><summary>All benchmarks</summary>", ""] + table(comparisons) + ["", "</details>"]
    if unpaired:
        lines += ["", "These tests have no other version to compare with: "
                  + ", ".join(f"`{name}`" for name in unpaired) + "."]
    lines += [
        "",
        "The values are medians of the clock time of 10 iterations, and compare only with the other version's of the"
        " same run. When the two versions are the same code, they differ by up to 6 to 8%, so a difference a little"
        f" over {THRESHOLD:.0%} may be noise.",
    ]
    return "\n".join(lines) + "\n"


def main() -> int:
    parser = argparse.ArgumentParser(description="Write the comment that compares the versions a build measured.")
    parser.add_argument("--metrics", required=True, help="the output of xcresulttool get test-results metrics")
    parser.add_argument("--summary", required=True, help="the output of xcresulttool get test-results summary")
    parser.add_argument("--build", required=True, help="the number of the build")
    parser.add_argument("--commit", required=True, help="the commit of the pull request that the build measured")
    parser.add_argument("--baseline", required=True, help="the commit of the baseline that the build measured")
    parser.add_argument("--details-url", required=True, help="the link of the build")
    arguments = parser.parse_args()

    try:
        with open(arguments.metrics) as file:
            metrics = json.load(file)
        with open(arguments.summary) as file:
            summary = json.load(file)
    except (OSError, ValueError) as error:
        print(error, file=sys.stderr)
        return 1
    sys.stdout.write(report(metrics, summary, arguments.build, arguments.commit, arguments.baseline,
                            arguments.details_url))
    return 0


if __name__ == "__main__":
    sys.exit(main())
