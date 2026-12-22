#!/usr/bin/env python3
"""Writes the comment of a pull request that compares the two versions that a build of the benchmarks measured.

    Development/BenchmarkApp/scripts/benchmark-report.py --metrics <metrics.json> --summary <summary.json> \\
        --build <number> --commit <commit> --baseline <commit> --details-url <URL> [--runner github-actions]

The metrics and the summary are what `xcrun xcresulttool get test-results metrics` and `... summary` print for the
result bundle of the build. Each benchmark is a pair of tests, `<class>/test_<name>_1_baseline()` and
`<class>/test_<name>_2_current()`, measured one after the other in the same run, so the comment compares the median
of their clock times. The test plan runs the tests a few times, each in a new process, and the medians are of the
iterations of all the processes: a process can favor one version for all its tests, for how the memory is laid out
in it. Virtual machines, such as Xcode Cloud's, count no CPU instructions, so the clock time is the value.

The working tree's SwiftSerialization trait, which the baseline doesn't have, is measured by
`SerializationDecodeBenchmarks/test_<name>_<n>_<variant>()`, such as `test_map_1000_3_serialization()`, where `<n>` orders
the variants of a benchmark. A second table compares each variant with `LazyDecodeBenchmarks/test_<name>_2_current()` of
the same run, which repeats the decode as many times, in a column of its own.

The comment starts with a marker of its runner (MARKERS), so that a later build on the same runner can find it and
update it, while the builds of Xcode Cloud and of GitHub Actions keep a comment each. The script prints the comment.
"""

from __future__ import annotations

import argparse
import json
import re
import statistics
import sys
from dataclasses import dataclass

# The runners that build the benchmarks: their names in the comment, and the markers that their comments start with.
RUNNERS = {"xcode-cloud": "Xcode Cloud", "github-actions": "GitHub Actions"}
MARKERS = {"xcode-cloud": "<!-- benchmark-report -->", "github-actions": "<!-- benchmark-report github-actions -->"}
THRESHOLD = 0.05
CLOCK = "com.apple.dt.XCTMetric_Clock.time.monotonic"
TEST = re.compile(r"^(?P<suite>\w+)/test_(?P<name>\w+)_(?:1_(?P<baseline>baseline)|2_current)\(\)$")
LAZY_SUITE = "LazyDecodeBenchmarks"
SERIALIZATION_SUITE = "SerializationDecodeBenchmarks"
SERIALIZATION_TEST = re.compile(rf"^{SERIALIZATION_SUITE}/test_(?P<name>\w+)_(?P<order>\d+)_(?P<variant>[A-Za-z]+)\(\)$")


@dataclass
class Measurement:
    median: float
    rsd: float
    iterations: int
    processes: int

    @staticmethod
    def of(values: list[float], processes: int) -> Measurement:
        mean = statistics.fmean(values)
        return Measurement(statistics.median(values), statistics.pstdev(values) / mean if mean else 0.0, len(values),
                           processes)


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


@dataclass
class SerializationComparison:
    name: str
    lazy: Measurement
    # The measurement of each variant, by its name; a benchmark need not have every variant.
    variants: dict[str, Measurement]


def clock_times(test: dict) -> tuple[list[float], int]:
    """The clock times of all the iterations of a test, and the number of processes that ran it."""
    # A test has a run for each process that ran it.
    runs = test.get("testRuns", [])
    values = [value
              for run in runs
              for metric in run.get("metrics", []) if metric.get("identifier") == CLOCK
              for value in metric.get("measurements", [])]
    return values, len(runs)


def compare(metrics: list[dict]) -> tuple[list[Comparison], list[str]]:
    """The benchmarks whose two versions both have a clock time, and the tests that have no pair."""
    versions: dict[tuple[str, str], dict[str, Measurement]] = {}
    for test in metrics:
        match = TEST.match(test.get("testIdentifier", ""))
        if not match:
            continue
        values, processes = clock_times(test)
        if values:
            version = "baseline" if match["baseline"] else "current"
            versions.setdefault((match["suite"], match["name"]), {})[version] = Measurement.of(values, processes)

    comparisons, unpaired = [], []
    for (suite, name), measured in sorted(versions.items()):
        if len(measured) == 2:
            comparisons.append(Comparison(suite, name, measured["baseline"], measured["current"]))
        else:
            unpaired.append(f"{suite}/{name}")
    return comparisons, unpaired


def compare_serialization(metrics: list[dict],
                          comparisons: list[Comparison]) -> tuple[list[str], list[SerializationComparison]]:
    """The variants of the SwiftSerialization trait's benchmarks in the order of their numbers, and the benchmarks,
    each with the working tree's `.lazyScan` of the same name."""
    lazy = {comparison.name: comparison.current for comparison in comparisons if comparison.suite == LAZY_SUITE}
    measured: dict[str, dict[str, Measurement]] = {}
    orders: dict[str, int] = {}
    for test in metrics:
        match = SERIALIZATION_TEST.match(test.get("testIdentifier", ""))
        if not match or match["name"] not in lazy:
            continue
        values, processes = clock_times(test)
        if values:
            measured.setdefault(match["name"], {})[match["variant"]] = Measurement.of(values, processes)
            orders.setdefault(match["variant"], int(match["order"]))
    variants = sorted(orders, key=lambda variant: (orders[variant], variant))
    return variants, [SerializationComparison(name, lazy[name], measured[name]) for name in sorted(measured)]


def counts(comparisons: list[Comparison], attribute: str) -> str:
    """The number of iterations or processes of the measurements, or its range if the benchmarks differ."""
    numbers = sorted({getattr(measurement, attribute)
                      for comparison in comparisons for measurement in (comparison.baseline, comparison.current)})
    return str(numbers[0]) if len(numbers) == 1 else f"{numbers[0]} to {numbers[-1]}"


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


def ratio_text(measurement: Measurement | None, lazy: Measurement) -> tuple[str, str]:
    """The median in milliseconds and its ratio to `lazy`'s, bold when it is faster."""
    if measurement is None:
        return "—", "—"
    if not lazy.median:
        return f"{measurement.median * 1000:.2f}", "—"
    ratio = measurement.median / lazy.median
    text = f"{ratio:.2f}"
    return f"{measurement.median * 1000:.2f}", f"**{text}**" if ratio < 1 else text


def serialization_table(variants: list[str], comparisons: list[SerializationComparison]) -> list[str]:
    lines = ["| Benchmark | `.lazyScan` (ms) | " + " | ".join(f"`{variant}` (ms) | ÷ lazy" for variant in variants) + " |",
             "|---|---:|" + "---:|---:|" * len(variants)]
    for comparison in comparisons:
        cells = [f"`{comparison.name}`", f"{comparison.lazy.median * 1000:.2f}"]
        for variant in variants:
            cells += ratio_text(comparison.variants.get(variant), comparison.lazy)
        lines.append("| " + " | ".join(cells) + " |")
    return lines


def report(
    metrics: list[dict], summary: dict, build: str, commit: str, baseline: str, details_url: str,
    runner: str = "xcode-cloud",
) -> str:
    comparisons, unpaired = compare(metrics)
    notable = [comparison for comparison in comparisons if comparison.notable]
    lines = [
        MARKERS[runner],
        "## Benchmarks",
        "",
        f"[Build {build}]({details_url}) of {RUNNERS[runner]} measured {commit[:8]} (this pull request) and"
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
    variants, serialization = compare_serialization(metrics, comparisons)
    if serialization:
        lines += [
            "",
            "<details><summary>The SwiftSerialization trait</summary>",
            "",
            "This pull request's SwiftSerialization trait and `MsgPackDecoder` with `.lazyScan`, in the same run: a column"
            " for each variant of `SerializationDecodeBenchmarks`, which says what the variants read. Below 1, the"
            " trait is faster.",
            "",
        ] + serialization_table(variants, serialization) + ["", "</details>"]
    if unpaired:
        lines += ["", "These tests have no other version to compare with: "
                  + ", ".join(f"`{name}`" for name in unpaired) + "."]
    if comparisons:
        processes = counts(comparisons, "processes")
        lines += [
            "",
            f"The values are medians of the clock times of {counts(comparisons, 'iterations')} iterations of each"
            f" version, in {processes} {'process' if processes == '1' else 'processes'}, and compare only with the"
            " other version's of"
            " the same run. When the two versions were the same code, they differed by up to about 7%, so a difference"
            f" a little over {THRESHOLD:.0%} may be noise.",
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
    parser.add_argument("--runner", choices=sorted(RUNNERS), default="xcode-cloud", help="what built the benchmarks")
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
                            arguments.details_url, arguments.runner))
    return 0


if __name__ == "__main__":
    sys.exit(main())
