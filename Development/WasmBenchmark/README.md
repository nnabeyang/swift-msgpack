# Browser benchmark: swift-msgpack (wasm), @msgpack/msgpack and msgpackr

A page that reads and writes the same msgpack in the browser with swift-msgpack's `SwiftSerialization` trait, built
with the Embedded Swift SDK as an app would be shipped, and with
[@msgpack/msgpack](https://github.com/msgpack/msgpack-javascript) and [msgpackr](https://github.com/kriszyp/msgpackr).
It answers whether an app gains anything by reading msgpack in Swift rather than in JavaScript.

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
`runBench(["twitter"])`) in the console. It takes about a minute. The results are in a table, in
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
