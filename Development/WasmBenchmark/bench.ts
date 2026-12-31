// Times swift-msgpack's SwiftSerialization trait (Swift, Embedded wasm) against @msgpack/msgpack and msgpackr, reading and writing the same inputs.
// See README.md for what each column measures.

// @ts-ignore: the Swift plugin's virtual module has no types.
import { init } from "virtual:swift-wasm?js";
import { Decoder, Encoder } from "@msgpack/msgpack";
import { Packr } from "msgpackr";

/** `swiftBench` of main.swift. The other functions take the number `id` gives a name, not to pass a string per call. */
interface SwiftBench {
  id(name: string): number;
  decodeLoop(id: number, bytes: Uint8Array, n: number): number;
  decodeOnce(id: number, bytes: Uint8Array): void;
  copyOnce(bytes: Uint8Array): void;
  noop(bytes: Uint8Array): void;
  prepare(id: number, bytes: Uint8Array): void;
  encodeLoop(id: number, n: number): number;
  encodeOnce(id: number): Uint8Array;
  /** Whether the input is written too; an input that isn't is only read. */
  encodes(id: number): boolean;
  check(id: number, bytes: Uint8Array): string | null;
}

const inputs = [
  "message",
  "item-array-10",
  "item-array-100",
  "item-array-1000",
  "map-10",
  "map-1000",
  "nested-map-100x5",
  "mixed-payload",
  "any-map-100",
  "twitter",
  "twitter-any",
  "canada",
  "partial-map-3-of-1000",
  "partial-map-30-of-1000",
  "partial-map-100-of-1000",
  "partial-map-fields-3-of-1000",
  "partial-map-fields-30-of-1000",
  "partial-map-fields-100-of-1000",
  "partial-map-stop-3-of-1000",
  "partial-map-stop-30-of-1000",
  "partial-map-stop-100-of-1000",
  "partial-map-fields-stop-3-of-1000",
  "partial-map-fields-stop-30-of-1000",
  "partial-map-fields-stop-100-of-1000",
];

/**
 * Inputs whose file has another name than the input. The partial-map inputs are part of map-1000, which Swift reads
 * only some keys of; JavaScript, which has no way to read part of a map, reads all of it.
 */
const files: Record<string, string> = {
  "twitter-any": "twitter",
  ...Object.fromEntries(inputs.filter((name) => name.startsWith("partial-map-")).map((name) => [name, "map-1000"])),
};

/**
 * Inputs read as a model that may leave out what it doesn't know: the macros skip unknown keys, so a misspelled field
 * would be dropped silently, and `check`, which compares Swift values, wouldn't notice. For these, what Swift writes is
 * also compared with the input as @msgpack/msgpack reads both.
 */
const comparedInJS = ["twitter", "canada"];

/**
 * Inputs whose numbers lose their msgpack type in JavaScript, so that what msgpackr writes of them isn't Swift's type
 * any more (@msgpack/msgpack writes them the same way). Swift reads an integer as an integer type and a float as a
 * floating-point type only, as swift-msgpack does.
 */
const notReadBackBySwift: Record<string, string> = {
  // An integer beyond 2^53 is read as an inexact number and written as a float.
  "mixed-payload": "Int64.min, UInt64.max",
  "twitter": "ids beyond 2^53",
  // A double with an integral value is read as an integer and written as one.
  "canada": "coordinates such as 45.0",
};

/** Milliseconds a round should take at least, after warming up. */
const roundMilliseconds = 50;
const rounds = 10;
const coldRuns = 10;

interface Timing {
  /** Mean of the first runs, before the JIT has warmed up (µs). */
  cold: number;
  /** Median per operation over the rounds (µs). */
  warm: number;
}

/**
 * Times `run(n)`, which does an operation n times and returns the milliseconds it took: first `coldRuns` single runs,
 * then rounds of as many runs as take `roundMilliseconds`.
 */
async function time(run: (n: number) => number): Promise<Timing> {
  let cold = 0;
  for (let i = 0; i < coldRuns; i++) {
    cold += run(1);
  }
  let n = 1;
  while (run(n) < roundMilliseconds && n < 1 << 24) {
    n *= 2;
  }
  const perOperation: number[] = [];
  for (let i = 0; i < rounds; i++) {
    perOperation.push(run(n) / n);
    // Lets the page draw and the browser breathe between rounds.
    await new Promise((resolve) => setTimeout(resolve, 0));
  }
  perOperation.sort((a, b) => a - b);
  return { cold: (cold / coldRuns) * 1000, warm: perOperation[Math.floor(rounds / 2)] * 1000 };
}

/** `run(n)` for an operation timed in JavaScript. */
function loop(operation: () => unknown): (n: number) => number {
  return (n) => {
    const start = performance.now();
    for (let i = 0; i < n; i++) {
      operation();
    }
    return performance.now() - start;
  };
}

async function loadInputs(): Promise<Map<string, Uint8Array>> {
  const bytes = new Map<string, Uint8Array>();
  // A message that an app's server could send, written by @msgpack/msgpack. The date is fixed, so that every page
  // reads the same bytes.
  bytes.set("message", new Encoder().encode({ id: 42, text: "tick", sentAt: new Date(1_766_000_000_123), tags: ["swift", "wasm", "msgpack"] }));
  for (const name of inputs.filter((name) => name !== "message")) {
    const file = `fixtures/${files[name] ?? name}.msgpack`;
    const response = await fetch(file);
    if (!response.ok) {
      throw new Error(`${file}: ${response.status}; run scripts/fetch-inputs.sh (README.md)`);
    }
    bytes.set(name, new Uint8Array(await response.arrayBuffer()));
  }
  return bytes;
}

/** Whether two values @msgpack/msgpack read are the same, taking a key whose value is null as missing. */
function sameValue(a: unknown, b: unknown): boolean {
  if (a === b) {
    return true;
  }
  if (Array.isArray(a) && Array.isArray(b)) {
    return a.length === b.length && a.every((element, i) => sameValue(element, b[i]));
  }
  if (a instanceof Uint8Array && b instanceof Uint8Array) {
    return a.length === b.length && a.every((byte, i) => byte === b[i]);
  }
  if (a instanceof Date && b instanceof Date) {
    return a.getTime() === b.getTime();
  }
  if (typeof a === "object" && typeof b === "object" && a !== null && b !== null && !Array.isArray(a) && !Array.isArray(b)) {
    const keys = (value: object) => Object.entries(value).filter(([, v]) => v !== null).map(([k]) => k).sort();
    const [keysA, keysB] = [keys(a), keys(b)];
    return (
      keysA.length === keysB.length &&
      keysA.every((key, i) => key === keysB[i] && sameValue((a as any)[key], (b as any)[key]))
    );
  }
  return false;
}

type Row = Record<string, number | string>;

function render(rows: Row[]) {
  // The columns of the row that has the most, in its order: an input that is only read has no encode columns.
  const columns = Object.keys(rows.reduce((most, row) => (Object.keys(row).length > Object.keys(most).length ? row : most), {}));
  const format = (value: number | string | undefined) =>
    value === undefined ? "—" : typeof value === "number" ? (Number.isInteger(value) ? String(value) : value.toFixed(value < 10 ? 2 : 1)) : value;
  document.querySelector("#results")!.innerHTML =
    `<table><tr>${columns.map((c) => `<th>${c}</th>`).join("")}</tr>` +
    rows.map((row) => `<tr>${columns.map((c) => `<td>${format(row[c])}</td>`).join("")}</tr>`).join("") +
    "</table>";
}

async function run(swift: SwiftBench, inputBytes: Map<string, Uint8Array>, only?: string[], columns?: string[]) {
  const status = document.querySelector("#status")!;
  const decoder = new Decoder();
  const encoder = new Encoder();
  // Plain msgpack, as the others write: records, msgpackr's default, are an extension other libraries can't read. And
  // 64-bit integers as numbers, as @msgpack/msgpack reads them, rather than as BigInts.
  const packr = new Packr({ useRecords: false, int64AsType: "number" });
  const rows: Row[] = [];
  for (const name of only ?? inputs) {
    const bytes = inputBytes.get(name)!;
    const id = swift.id(name);
    const problem = swift.check(id, bytes);
    if (problem !== null) {
      throw new Error(`${name}: ${problem}`);
    }
    const encodes = swift.encodes(id);
    const object = decoder.decode(bytes);
    swift.prepare(id, bytes);
    if (encodes && comparedInJS.includes(name) && !sameValue(decoder.decode(swift.encodeOnce(id)), object)) {
      throw new Error(`${name}: what Swift writes is another value than the input in JavaScript`);
    }
    // msgpackr reads the input as @msgpack/msgpack does, and writes what both @msgpack/msgpack and Swift read.
    const packrObject = packr.unpack(bytes);
    if (!sameValue(packrObject, object)) {
      throw new Error(`${name}: msgpackr reads another value than @msgpack/msgpack`);
    }
    const packed = packr.pack(packrObject);
    if (!sameValue(decoder.decode(packed), object)) {
      throw new Error(`${name}: what msgpackr writes is another value than the input`);
    }
    const packedProblem = name in notReadBackBySwift ? null : swift.check(id, packed);
    if (packedProblem !== null) {
      throw new Error(`${name}: what msgpackr writes: ${packedProblem}`);
    }

    const timings: [string, (n: number) => number][] = ([
      ["decode js", loop(() => decoder.decode(bytes))],
      ["decode msgpackr", loop(() => packr.unpack(bytes))],
      ["decode wasm", loop(() => swift.decodeOnce(id, bytes))],
      ["decode wasm (inside)", (n) => swift.decodeLoop(id, bytes, n)],
      ["copy in", loop(() => swift.copyOnce(bytes))],
      ["call", loop(() => swift.noop(bytes))],
      ["encode js", loop(() => encoder.encode(object))],
      ["encode msgpackr", loop(() => packr.pack(packrObject))],
      ["encode wasm", loop(() => swift.encodeOnce(id))],
      ["encode wasm (inside)", (n) => swift.encodeLoop(id, n)],
    ] as [string, (n: number) => number][]).filter(([label]) => encodes || !label.startsWith("encode"));
    const row: Row = { input: name, bytes: bytes.length };
    for (const [label, timed] of timings.filter(([label]) => columns?.includes(label) ?? true)) {
      status.textContent = `${name}: ${label}`;
      const timing = await time(timed);
      row[`${label} warm`] = timing.warm;
      row[`${label} cold`] = timing.cold;
    }
    if (columns === undefined) {
      row["decode js/wasm"] = (row["decode js warm"] as number) / (row["decode wasm warm"] as number);
      if (encodes) {
        row["encode js/wasm"] = (row["encode js warm"] as number) / (row["encode wasm warm"] as number);
      }
      row["decode msgpackr/wasm"] = (row["decode msgpackr warm"] as number) / (row["decode wasm warm"] as number);
      if (encodes) {
        row["encode msgpackr/wasm"] = (row["encode msgpackr warm"] as number) / (row["encode wasm warm"] as number);
      }
    }
    rows.push(row);
    render(rows);
  }
  status.textContent = `done (${navigator.userAgent})`;
  (window as any).benchResults = { userAgent: navigator.userAgent, rows };
  console.log(JSON.stringify((window as any).benchResults));
  return rows;
}

await init();
const swift = (globalThis as any).swiftBench as SwiftBench;
const inputBytes = await loadInputs();
const button = document.querySelector<HTMLButtonElement>("#run")!;
const runAll = async (only?: string[], columns?: string[]) => {
  button.disabled = true;
  try {
    return await run(swift, inputBytes, only, columns);
  } catch (error) {
    document.querySelector("#status")!.textContent = String(error);
    throw error;
  } finally {
    button.disabled = false;
  }
};
// `runBench()` or `runBench(["twitter"])` from the console does the same as the button. A second argument times only
// those columns, such as `runBench(["twitter"], ["decode wasm (inside)"])`, as scripts/compare.mjs does.
(window as any).runBench = runAll;
button.onclick = () => runAll();
button.disabled = false;
document.querySelector("#status")!.textContent = `ready (cross-origin isolated: ${crossOriginIsolated})`;
