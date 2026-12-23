# Browser benchmark: swift-msgpack (wasm), @msgpack/msgpack and msgpackr

A page that reads and writes the same msgpack in the browser with swift-msgpack's `SwiftSerialization` trait, built
with the Embedded Swift SDK as an app would be shipped, and with
[@msgpack/msgpack](https://github.com/msgpack/msgpack-javascript) and [msgpackr](https://github.com/kriszyp/msgpackr).
It answers whether an app gains anything by reading msgpack in Swift rather than in JavaScript. On a pull request, the
workflow `wasm-benchmark.yml` times it against the base (see [On pull requests](#on-pull-requests)).

msgpackr is used as `new Packr({ useRecords: false, int64AsType: "number" })`, one instance reused:

- `useRecords: false` writes plain maps. Records, msgpackr's default, are an extension of its own that other libraries
  can't read; the page compares standard msgpack.
- `int64AsType: "number"` reads 64-bit integers as numbers, as @msgpack/msgpack does (msgpackr's default is `BigInt`).

It is a separate package, so its dependencies and platforms don't reach the library. It needs the Swift SDK
`swift-<version>-RELEASE_wasm` of the toolchain (`swift --version`), wasm-opt (binaryen) and pnpm.

## Running

```sh
cd Development/WasmBenchmark
# The inputs, into public/fixtures: the corpora of the benchmark app (with gh signed in to an account that can read
# them), and the synthetic inputs, written by MsgPackEncoder.
scripts/fetch-inputs.sh
pnpm install
pnpm build && pnpm preview
```

Open the page, keep its tab in front (a background tab is throttled) and press **Run**, or call `runBench()` (or
`runBench(["twitter"])`, or `runBench(["twitter"], ["decode wasm (inside)"])` for some columns) in the console. It takes about a minute. The results are in a table, in
`window.benchResults`, and on the console as JSON.

`WASM_OPT_ARGS="-O3 --strip-debug" pnpm build` replaces the plugin's wasm-opt arguments (`-Os --strip-debug`). The
Swift code is compiled with `-O` either way.

## The inputs

| Input | Read as | |
|---|---|---|
| `message` | `ServerMessage` | a message an app's server could send, written on the page by @msgpack/msgpack |
| `item-array-*`, `map-*`, `nested-map-100x5`, `mixed-payload` | the benchmarks' types | the benchmark app's synthetic inputs, written by `ExportFixtures` (`Development/BenchmarkFixtures`) |
| `any-map-100`, `twitter-any` | `MsgPackValue` | untyped, as @msgpack/msgpack reads; `twitter-any` reads `twitter.msgpack` |
| `twitter` | `Twitter` | swift-serialization's model without Codable and JSON, with the macros (`Sources/Bench/Twitter.swift`) |
| `canada` | `CoordinateFormat` | swift-serialization's model without Codable and JSON, with the macros |
| `partial-map-{3,30,100}-of-1000` | `PartialPick` | only the values of `key_0` to `key_<n - 1>` of `map-1000`, the other pairs skipped, the keys compared as `String`s |
| `partial-map-fields-{3,30,100}-of-1000` | `PartialPickFields` | the same, the keys matched as bytes, as the fields of a `@CommonDeserializable` struct are |
| `partial-map-stop-*`, `partial-map-fields-stop-*` | `PartialPickStop`, `PartialPickFieldsStop` | the same two, but they stop reading keys once they have all they want and let `finish()` skip the rest |

The partial-map inputs are only read: they have no encode columns, and Swift's check is that the values read are
those of `map-1000`. @msgpack/msgpack and msgpackr, which can't read part of a map, read all of `map-1000` for them.

Before timing an input, the page checks that what Swift reads, writes and reads back is the same value. For `twitter`
and `canada`, it also reads what Swift writes and the input with @msgpack/msgpack and compares them (a key whose value
is null counts as missing): the macros skip keys they don't know, so a misspelled field would otherwise be dropped
without notice.

msgpackr is checked too: it must read each input as the same value as @msgpack/msgpack, and what it writes must read
back as that value with @msgpack/msgpack and pass Swift's check. Swift's check is left out for `mixed-payload`,
`twitter` and `canada`, whose numbers lose their type in JavaScript: an integer beyond 2^53 becomes an inexact number,
written back as a float, and a double such as 45.0 becomes an integer, written back as one. Swift, as swift-msgpack,
reads an integer only as an integer type and a float only as a floating-point type.

## The columns

Microseconds per operation. `warm` is the median of 10 rounds after warming up (each round at least 50 ms); `cold` is
the mean of the first 10 runs, before the JIT has warmed up. The page is cross-origin isolated, so `performance.now()`
is precise to 5 µs rather than 100 µs.

| Column | What it does |
|---|---|
| `decode js` | `Decoder.decode` (one `Decoder`, reused) |
| `decode msgpackr` | `Packr.unpack` |
| `decode wasm` | from JavaScript: copy the `Uint8Array` into wasm's memory and read it as the Swift type |
| `decode wasm (inside)` | the read alone: a loop in Swift over bytes copied once |
| `copy in` | the copy alone |
| `call` | a call into Swift that does nothing |
| `encode js` | `Encoder.encode` of the object `Decoder` read |
| `encode msgpackr` | `Packr.pack` of the object `Packr` read |
| `encode wasm` | from JavaScript: write the Swift value and return it as a new `Uint8Array` |
| `encode wasm (inside)` | the write alone, in a loop in Swift, without copying the bytes out |
| `decode js/wasm`, `encode js/wasm` | @msgpack/msgpack ÷ wasm: above 1, wasm is faster |
| `decode msgpackr/wasm`, `encode msgpackr/wasm` | msgpackr ÷ wasm |

## On pull requests

`.github/workflows/wasm-benchmark.yml` runs on a pull request that changes the library (`Sources`, `Package.swift`,
`Package.resolved`) or the benchmark, in the `swift` image with the Swift SDK for WebAssembly:

1. It fetches the inputs with `scripts/fetch-inputs.sh`, with a token of a GitHub App that reads the corpora (the
   secrets `MSGPACK_ASSETS_APP_CLIENT_ID` and `MSGPACK_ASSETS_APP_PRIVATE_KEY`).
2. It builds the page twice: from the pull request, and from the merge base with the base branch, checked out in a
   worktree, with `SWIFT_MSGPACK_PATH` pointing `Package.swift` at it. The page's own files are the pull request's in
   both, so only the library differs.
3. `scripts/compare.mjs` times `decode wasm (inside)` and `encode wasm (inside)` of every input in headless Chromium,
   in 5 rounds. Each round opens a new page of each version in turn, starting with the other version each round, so
   that no state of a page carries over. It writes a table of the medians, marking a difference of more than 5%.
4. The table is commented on the pull request, and a later run updates the comment.

The runners are shared machines, so the values move from run to run; the two versions are timed in the same run so
that only their difference counts. A difference that a rerun doesn't repeat is noise. If the merge base has no
`SwiftSerialization` trait, the comment says so instead. Pull requests from forks don't get the secrets and are skipped.

To compare locally, build each version's `dist` (`SWIFT_MSGPACK_PATH=<checkout> pnpm build`, then move `dist`) and run:

```sh
pnpm exec playwright install chromium
node scripts/compare.mjs --baseline <dist> --current <dist>
```
