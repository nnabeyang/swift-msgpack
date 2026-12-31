#!/bin/bash
# Builds the demo, and with it swift-msgpack's SwiftSerialization trait, for Embedded Swift, and runs it.
#
#     Development/EmbeddedDemo/build.sh <wasm|macos> [--no-run]
#
# - wasm: the Swift SDK `swift-<version>-RELEASE_wasm-embedded`, run with wasmkit.
# - macos: Embedded Swift for macOS. Fast, but `Darwin` can still be imported there, so it doesn't replace wasm.
#   Only on the branch experimental/embedded, as `main` has the trait on Linux and WASI only.
# - --no-run: build only.
#
# `swift` must be a swift.org toolchain, as Xcode's can't build for WebAssembly: with swiftly, the one `.swift-version`
# names. For wasm, the Swift SDK of the same version must be installed (`swift sdk list`). The run fails if the demo finds a value that doesn't round-trip
# ("equal: false").

set -euo pipefail

usage() {
  echo "usage: $0 <wasm|macos> [--no-run]" >&2
  exit 64
}

[ $# -ge 1 ] || usage
platform=$1
shift
run=1
for arg in "$@"; do
  case "$arg" in
    --no-run) run=0 ;;
    *) usage ;;
  esac
done

cd "$(dirname "$0")"
# The release of the toolchain, such as swift-6.4.2-RELEASE, which names the Swift SDK.
tag=$(swift --version 2>&1 | sed -n 's/.*(\(swift-[0-9.]*-RELEASE\)).*/\1/p' | head -n 1)
if [ -z "$tag" ]; then
  echo "error: swift on PATH isn't a release of the swift.org toolchain" >&2
  exit 1
fi

# Embedded Swift keeps the Unicode data that String needs (normalization, used to compare struct field names) in a
# separate library. The toolset passes it to the linker only, so it doesn't reach the host build of swift-syntax.
unicode_toolset=(--toolset Toolsets/UnicodeDataTables.json)

# Prints the demo's output, and fails if a value didn't round-trip.
check() {
  local output
  output=$("$@")
  printf '%s\n' "$output"
  if printf '%s\n' "$output" | grep -qF "equal: false"; then
    echo "error: a value didn't round-trip" >&2
    exit 1
  fi
}

case "$platform" in
  wasm)
    # The Swift SDK sets the Embedded flags itself.
    args=(-c release --scratch-path .build-embedded-wasm --swift-sdk "${tag}_wasm-embedded" "${unicode_toolset[@]}")
    swift build "${args[@]}" --product msgpack-embedded-demo
    [ "$run" -eq 1 ] && check wasmkit run "$(swift build "${args[@]}" --show-bin-path)/msgpack-embedded-demo.wasm"
    ;;
  macos)
    # swift-serialization needs macOS 27. The Embedded flags are in a toolset, and the build system is native: with
    # -Xswiftc, or with the default build system, they also reach swift-syntax, which is built for the host for
    # swift-serialization's macros, and it fails to build for Embedded Swift.
    # Unlike the wasm Swift SDK, the linker isn't told where the Embedded libraries for macOS are. A search path is
    # harmless where it also reaches the host build, unlike the library itself.
    triple=arm64-apple-macosx27.0
    resources=$(swift -print-target-info -target "$triple" | sed -n 's/.*"runtimeResourcePath": "\(.*\)".*/\1/p')
    args=(-c release --build-system native --scratch-path .build-embedded-macos
      --triple "$triple" --toolset Toolsets/Embedded.json "${unicode_toolset[@]}"
      -Xlinker -L -Xlinker "$resources/embedded/arm64-apple-macos")
    swift build "${args[@]}" --product msgpack-embedded-demo
    [ "$run" -eq 1 ] && check "$(swift build "${args[@]}" --show-bin-path)/msgpack-embedded-demo"
    ;;
  *)
    usage
    ;;
esac
exit 0
