#!/usr/bin/env bash
# Extracts the version of swift-msgpack that the benchmarks compare with into Packages/Baseline.
#
#   scripts/prepare-baseline.sh [<ref>]
#
# <ref> defaults to the merge base of HEAD and origin/main, so that a pull request is compared with the commit it
# branched from. Any commit or tag can be given instead, such as the latest release. The script writes a package whose
# only target, SwiftMsgpackBaseline, is the baseline's Sources/SwiftMsgpack, so that Packages/BenchmarkSupport links it
# next to the working tree's SwiftMsgpack, and the benchmarks measure both in the same run. It refuses a baseline whose
# Package.swift has settings other than those of the SwiftSerialization trait, as the package it writes builds the target
# with none but the default trait, Codable. Run this script again whenever the baseline should change; Xcode Cloud runs it from
# ci_scripts/ci_post_clone.sh.
set -euo pipefail

app_dir="$(cd -- "$(dirname -- "$0")/.." && pwd)"
repo_dir="$(git -C "$app_dir" rev-parse --show-toplevel)"
out_dir="$app_dir/Packages/Baseline"

has_commit() { git -C "$repo_dir" cat-file -e "$1^{commit}" 2>/dev/null; }

if [ $# -gt 0 ]; then
    ref="$1"
    if ! has_commit "$ref"; then
        git -C "$repo_dir" fetch --quiet origin "$ref" || git -C "$repo_dir" fetch --quiet --tags origin
    fi
    commit="$(git -C "$repo_dir" rev-parse --verify "$ref^{commit}")"
else
    ref="the merge base of HEAD and origin/main"
    git -C "$repo_dir" fetch --quiet origin main:refs/remotes/origin/main 2>/dev/null || true
    # A shallow clone, as Xcode Cloud makes, may lack the merge base. The repository is small, so fetch its history.
    if ! git -C "$repo_dir" merge-base HEAD origin/main >/dev/null 2>&1 &&
        [ "$(git -C "$repo_dir" rev-parse --is-shallow-repository)" = true ]; then
        git -C "$repo_dir" fetch --quiet --unshallow origin
    fi
    commit="$(git -C "$repo_dir" merge-base HEAD origin/main)"
fi

manifest="$(git -C "$repo_dir" show "$commit:Package.swift")"
# Build the baseline for the same platforms as the working tree's version.
platforms="$(printf '%s\n' "$manifest" | grep -E '^[[:space:]]*platforms:' || true)"
if [ -z "$platforms" ]; then
    echo "error: the baseline's Package.swift has no line of platforms" >&2
    exit 1
fi
# Settings that apply only with the SwiftSerialization trait don't matter, as the package builds the Codable code only.
settings_check="$(printf '%s\n' "$manifest" |
    perl -0pe 's/swiftSettings:\s*\[\s*(?:\.\w+\("[^"]*",\s*\.when\(traits:\s*\["SwiftSerialization"\]\)\),?\s*)+\],?//g')"
if printf '%s\n' "$settings_check" | grep -qE 'swiftSettings|cSettings|linkerSettings|unsafeFlags'; then
    echo "error: the baseline's Package.swift has settings, which the package of the baseline doesn't build with" >&2
    exit 1
fi

rm -rf "$out_dir"
mkdir -p "$out_dir"
git -C "$repo_dir" archive "$commit" -- Sources/SwiftMsgpack | tar -x -C "$out_dir"
# The module gets another name, as the working tree's SwiftMsgpack is linked into the same tests. The package gets
# another name too, as Xcode takes a dependency named as one of the project's local packages for that package.
cat > "$out_dir/Package.swift" <<SWIFT
// swift-tools-version: 6.0
// Written by scripts/prepare-baseline.sh from the Package.swift of $commit.
import PackageDescription

let package = Package(
    name: "swift-msgpack-baseline",
$platforms
    products: [
        .library(name: "SwiftMsgpackBaseline", targets: ["SwiftMsgpackBaseline"])
    ],
    targets: [
        // The code that the default trait, Codable, builds.
        .target(name: "SwiftMsgpackBaseline", path: "Sources/SwiftMsgpack", swiftSettings: [.define("Codable")])
    ]
)
SWIFT
echo "$commit" > "$out_dir/BASELINE_REF"
echo "Prepared the baseline $commit ($ref) in $out_dir"
