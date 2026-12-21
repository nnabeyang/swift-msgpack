#!/bin/bash
# Puts the inputs of the browser benchmark into <folder> (public/fixtures by default), as `<name>.msgpack`:
#
#     scripts/fetch-inputs.sh [<folder>]
#
# - twitter and canada: the real-world corpora that the benchmark app reads, from the zip that
#   Development/BenchmarkApp/Packages/BenchmarkAssets/Package.swift names, checked against its checksum. Reading it
#   needs access: the script downloads with `gh` where it is installed and signed in, and else with curl and the
#   token in GH_TOKEN. ASSETS_ZIP=<file> takes the zip from a file instead.
# - the synthetic inputs: written by ExportFixtures (Development/BenchmarkFixtures) with swift-msgpack's
#   MsgPackEncoder.
#
# `swift` must be a toolchain that builds for the host; the benchmark itself is built by `pnpm build`.

set -euo pipefail

page_dir="$(cd -- "$(dirname -- "$0")/.." && pwd)"
repo_dir="$(cd -- "$page_dir/../.." && pwd)"
folder="${1:-$page_dir/public/fixtures}"
mkdir -p "$folder"
folder="$(cd -- "$folder" && pwd)"

manifest="$repo_dir/Development/BenchmarkApp/Packages/BenchmarkAssets/Package.swift"
url=$(sed -n 's/.*url: "\(https:[^"]*\)".*/\1/p' "$manifest")
checksum=$(sed -n 's/.*checksum: "\([0-9a-f]*\)".*/\1/p' "$manifest")
if [ -z "$url" ] || [ -z "$checksum" ]; then
    echo "error: no url and checksum in $manifest" >&2
    exit 1
fi

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
zip="$work/corpora.zip"
if [ -n "${ASSETS_ZIP:-}" ]; then
    cp "$ASSETS_ZIP" "$zip"
elif command -v gh >/dev/null && gh auth status >/dev/null 2>&1; then
    gh api -H "Accept: application/octet-stream" "${url#https://api.github.com/}" >"$zip"
elif [ -n "${GH_TOKEN:-}" ] && command -v curl >/dev/null; then
    curl --fail --silent --show-error --location -H "Accept: application/octet-stream" \
        -H "Authorization: Bearer $GH_TOKEN" -o "$zip" "$url"
else
    echo "error: can't download $url: sign in with gh, or set GH_TOKEN and install curl, or set ASSETS_ZIP" >&2
    exit 1
fi
actual=$(shasum -a 256 "$zip" | cut -d " " -f 1)
if [ "$actual" != "$checksum" ]; then
    echo "error: the checksum of $url is $actual, not $checksum" >&2
    exit 1
fi

unzip -q "$zip" -d "$work/corpora"
for name in twitter canada; do
    # The xcframework has the same files for each platform.
    file=$(find "$work/corpora" -path "*/Resources.bundle/$name.msgpack" | head -n 1)
    if [ -z "$file" ]; then
        echo "error: no $name.msgpack in $url" >&2
        exit 1
    fi
    cp "$file" "$folder/$name.msgpack"
done

swift run --package-path "$repo_dir/Development/BenchmarkFixtures" -c release ExportFixtures "$folder"
