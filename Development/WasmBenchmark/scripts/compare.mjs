// Times two builds of the page, such as a pull request's and its base's, in the same run of headless Chromium, and
// writes a Markdown table of the results:
//
//     node scripts/compare.mjs --baseline <dist> --current <dist> [--rounds 5] [--out report.md] [--json results.json]
//
// Each round opens a new page of each version in turn, starting with the other version each round, and times every
// input there with `runBench(undefined, columns)`; each version's value is the median of its `--rounds` rounds. A new
// page per round leaves no state, such as the code the JIT has tiered up or the heap, of one version's earlier
// inputs to the next round. The machines that run the benchmark differ, so compare a value only with the other
// version's of the same run. BASELINE_LABEL and CURRENT_LABEL, such as the
// commits, name the versions in the table.

import { createServer } from "node:http";
import { readFile, writeFile } from "node:fs/promises";
import { extname, join, normalize, resolve } from "node:path";
import { parseArgs } from "node:util";
import { chromium } from "playwright";

const { values: options } = parseArgs({
  options: {
    baseline: { type: "string" },
    current: { type: "string" },
    rounds: { type: "string", default: "5" },
    out: { type: "string" },
    json: { type: "string" },
  },
});
if (!options.baseline || !options.current) {
  console.error("usage: node scripts/compare.mjs --baseline <dist> --current <dist> [--rounds 5] [--out report.md] [--json results.json]");
  process.exit(64);
}
const rounds = Number(options.rounds);

/** The columns the table compares, timed in Swift, without the calls from JavaScript. */
const columns = ["decode wasm (inside)", "encode wasm (inside)"];
/** A difference that the table marks. */
const threshold = 0.05;

const types = {
  ".html": "text/html",
  ".js": "text/javascript",
  ".css": "text/css",
  ".wasm": "application/wasm",
  ".msgpack": "application/octet-stream",
};

/** Serves a dist folder on a free port, cross-origin isolated as `vite preview` serves it. */
function serve(folder) {
  const root = resolve(folder);
  const server = createServer(async (request, response) => {
    const path = decodeURIComponent(new URL(request.url, "http://localhost").pathname);
    const file = normalize(join(root, path.endsWith("/") ? `${path}index.html` : path));
    if (!file.startsWith(root)) {
      response.writeHead(403).end();
      return;
    }
    try {
      const body = await readFile(file);
      response.writeHead(200, {
        "Content-Type": types[extname(file)] ?? "application/octet-stream",
        "Cross-Origin-Opener-Policy": "same-origin",
        "Cross-Origin-Embedder-Policy": "require-corp",
      });
      response.end(body);
    } catch {
      response.writeHead(404).end();
    }
  });
  return new Promise((done) => server.listen(0, "127.0.0.1", () => done(server)));
}

/** Opens a new page of a version, in a context of its own, and returns it when the page can run. */
async function open(browser, version) {
  const context = await browser.newContext();
  const page = await context.newPage();
  page.on("pageerror", (error) => console.error(`${version.folder}: ${error}`));
  await page.goto(`http://127.0.0.1:${version.server.address().port}/`);
  await page.waitForFunction(() => typeof window.runBench === "function", null, { timeout: 120_000 });
  return { context, page };
}

const median = (values) => {
  const sorted = [...values].sort((a, b) => a - b);
  const middle = Math.floor(sorted.length / 2);
  return sorted.length % 2 ? sorted[middle] : (sorted[middle - 1] + sorted[middle]) / 2;
};

const browser = await chromium.launch();
const versions = {
  baseline: { folder: options.baseline, server: await serve(options.baseline) },
  current: { folder: options.current, server: await serve(options.current) },
};
let inputs;
let userAgent;
const results = {};
for (let round = 0; round < rounds; round++) {
  const order = round % 2 === 0 ? ["baseline", "current"] : ["current", "baseline"];
  for (const version of order) {
    const { context, page } = await open(browser, versions[version]);
    const rows = await page.evaluate((columns) => window.runBench(undefined, columns), columns);
    inputs ??= rows.map((row) => row.input);
    userAgent ??= await page.evaluate(() => navigator.userAgent);
    for (const row of rows) {
      results[row.input] ??= { baseline: [], current: [] };
      results[row.input][version].push(row);
    }
    await context.close();
    console.log(`round ${round + 1}, ${version}: done`);
  }
}
await browser.close();
for (const { server } of Object.values(versions)) {
  server.close();
}

const format = (microseconds) => (microseconds < 10 ? microseconds.toFixed(2) : microseconds.toFixed(1));
const rows = [];
let changed = 0;
for (const input of inputs) {
  for (const column of columns) {
    const key = `${column} warm`;
    // An input that is only read, such as partial-map, has no encode columns.
    if (results[input].current.some((row) => row[key] === undefined)) {
      continue;
    }
    const baseline = median(results[input].baseline.map((row) => row[key]));
    const current = median(results[input].current.map((row) => row[key]));
    const diff = current / baseline - 1;
    const marked = Math.abs(diff) > threshold;
    changed += marked ? 1 : 0;
    const sign = diff > 0 ? "+" : "";
    const text = `${sign}${(diff * 100).toFixed(1)}%`;
    const operation = column.replace(" wasm (inside)", "");
    rows.push(
      `| \`${input}\` | ${operation} | ${format(baseline)} | ${format(current)} | ${marked ? `**${text}** ${diff > 0 ? "slower" : "faster"}` : text} |`,
    );
  }
}

const label = (name, value) => (value ? `${name} (${value})` : name);
const baselineLabel = label("the baseline", process.env.BASELINE_LABEL);
const currentLabel = label("the PR", process.env.CURRENT_LABEL);
const report = [
  "<!-- wasm-benchmark-report -->",
  "## Browser benchmark (WebAssembly)",
  "",
  `Headless Chromium timed ${currentLabel} and ${baselineLabel} in the same run, both built with the Embedded Swift SDK.`,
  "",
  `${changed} of ${rows.length} values changed by more than ${threshold * 100}%.`,
  "",
  "| Input | | Baseline (µs) | PR (µs) | Diff |",
  "|---|---|---:|---:|---:|",
  ...rows,
  "",
  `The values are the medians of ${rounds} rounds of each version, taken in turn, of the time per operation inside Swift (\`decode wasm (inside)\`, \`encode wasm (inside)\` of the page), and compare only with the other version's of the same run. ${userAgent}`,
  "",
].join("\n");

console.log(report);
if (options.out) {
  await writeFile(options.out, report);
}
if (options.json) {
  await writeFile(options.json, JSON.stringify({ userAgent, rounds, columns, results }, null, 2));
}
