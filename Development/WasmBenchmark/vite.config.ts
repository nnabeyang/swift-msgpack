import { defineConfig } from "vite";
import swiftWasm from "@elementary-swift/vite-plugin-swift-wasm";

// `pnpm build` builds with the Embedded Swift SDK, as an app would be shipped. WASM_OPT_ARGS replaces the plugin's
// wasm-opt arguments (`-Os --strip-debug`), to compare with others such as `-O3 --strip-debug`.
const wasmOptArgs = process.env.WASM_OPT_ARGS?.split(" ");

// Cross-origin isolation gives `performance.now()` a finer resolution (5 µs rather than 100 µs or 1 ms).
const headers = {
  "Cross-Origin-Opener-Policy": "same-origin",
  "Cross-Origin-Embedder-Policy": "require-corp",
};

export default defineConfig({
  plugins: [
    swiftWasm({
      useEmbeddedSDK: true,
      js: { wasiRuntime: "uwasi" },
      ...(wasmOptArgs ? { wasmOptArgs } : {}),
    }),
  ],
  server: { headers },
  preview: { headers },
});
