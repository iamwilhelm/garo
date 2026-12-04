// Runs a WASI command module (the wasi build of the command line) under Node.
//
//   node wasi-run.mjs garo.wasm <args…>
//
// The working directory is opened to the module as ".", so relative paths such as
// examples/map.md resolve as they would natively. Standard streams pass straight through, and
// the module's exit code becomes this process's.
//
// NOTE: this exists to run ../lean/check.sh against 32-bit WebAssembly (GARO=build/wasi/garo):
// the browser module shares this arithmetic, but a browser page cannot read files or run the
// checks. It is not how the website loads Garo; src/web/garo.mjs is.
import { readFile } from "node:fs/promises";
import { WASI } from "node:wasi";

const [wasmPath, ...args] = process.argv.slice(2);
const wasi = new WASI({
  version: "preview1",
  args: ["garo", ...args],
  env: {},
  preopens: { ".": process.cwd() },
  returnOnExit: true,
});
const module = await WebAssembly.compile(await readFile(wasmPath));
const instance = await WebAssembly.instantiate(module, wasi.getImportObject());
process.exitCode = wasi.start(instance);
