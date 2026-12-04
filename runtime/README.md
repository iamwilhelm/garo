# Garo's C runtime

This package builds the Garo interpreter (`../lean`) without Lean's own runtime, so it runs in
a browser as WebAssembly, or natively.

```sh
./build.py wasm      # build/wasm/garo.wasm and garo.mjs: the evaluator, for a webpage
./build.py native    # build/native/garo: the whole command line
```

Each needs Zig 0.17.1 (`zvm install 0.17.1`) and the Lean toolchain that `../lean` uses.

## Why it exists

Lean compiles Garo to C. That C calls a runtime for reference counting, closures, strings,
arrays and big numbers. Lean's runtime is C++, ships only as native libraries, and carries
threads, tasks, libuv and GMP. None of that reaches a browser.

The browser build needs 97 of the runtime's 1,360 functions, and the command line about 120.
`src/` defines those in plain C, with the behavior of Lean v4.36.0's runtime (Apache 2.0, see
`LICENSE-LEAN`). Every file names the Lean source it follows. Zig compiles the generated C and this runtime for either
target.

## How a build works

1. Lake compiles Garo to C in `../lean/.lake/build/ir`.
2. The C for Lean's standard library (`Init`) is regenerated once per Lean version from the
   toolchain's own sources, into `build/lean-c/`. It takes about 20 seconds. The toolchain ships
   only native archives built against Lean's runtime.
3. The build follows `// Imports:` lines from a root module to collect exactly the C it needs:
   `Web` for the browser, `Main` for the command line.
4. Zig compiles each file (kept between builds) and links them with `src/`.

## When Garo needs something new

```sh
./lean-dep-probe.py          # every target; exit 1 if anything is missing
```

The probe links each target and lists every runtime function that live code calls and `src/`
does not define, with the modules that call it:

```
native (rooted at Main): 1 Lean runtime functions missing
  runtime (implement in src/):
    lean_string_utf8_set  ← Init.System.IOError
```

To add one, find it in Lean's runtime at the pinned version
(`src/runtime/*.cpp` in the Lean repository, tag `v4.36.0`), port its behavior into the
matching file here, and run `./check.sh`. Its declaration is in the toolchain's `lean.h`, or in
the generated C when `lean.h` lacks it, and the definition must match it exactly.
WebAssembly traps on a call whose signature differs.

The probe also lists the WASI calls each WebAssembly build imports. A new one for the browser
build needs a line in `src/web/garo.mjs`.

## Verifying

```sh
./check.sh
```

1. The probe: nothing missing on any target.
2. `../lean/check.sh` against the native build: every example, law check and sweep, plus
   `garo runtime-check`, which diffs about 11,000 big-number and string results with Lean's own
   build.
3. The same against the `wasi` build, the command line as 32-bit WebAssembly run by Node. There,
   an integer beyond ±2^30 is already a big number, so the big-number code runs constantly.
4. `bun test src/web`: the browser module through its loader. Every expression in the example
   tables must print exactly as Lean's build of `garo` prints it.

`./build.py <target> --checked` keeps `lean.h`'s own assertions on, which check every object the
runtime hands back. `../lean/check.sh` passes against both checked builds too.

## Using the browser module

```js
import { loadGaro } from "./garo.mjs";
const garo = await loadGaro(new URL("./garo.wasm", import.meta.url));
garo.eval("닫 [1, 2, 3]");  // { ok: true, text: "6" }
garo.eval("닫 `a");         // { ok: false, text: "!type: reduce needs …" }
```

A program is what `garo eval` takes: enum declarations, one per line, then one expression. Each
call starts fresh. The module is 2.4 MB (340 KB gzipped). It initializes in 15 ms in Bun and
50 ms in Node.

A program can also stop the interpreter. Then `eval` throws a `GaroTrap`, the loader starts a
fresh instance, and `await garo.ready` waits for it. The common cause is recursion: in a browser,
WebAssembly runs on the engine's own stack, about 1 MB in V8, so the browser module allows about
an eighth of the command line's depth. Measured in Node: 1,000 levels of nested parentheses work
and 3,000 trap (the command line handles 30,000), and sorting 100,000 elements traps (the command
line sorts it). The recursion is in the compiled Lean code (Garo's or its library's), not in this
runtime, so making those paths iterative is where a fix would go.

## Files

| Path | What it holds |
| --- | --- |
| `build.py` | the build: `wasm`, `native`, `wasi`, each optionally `--checked` |
| `lean-dep-probe.py` | lists runtime functions a target needs and `src/` lacks |
| `check.sh` | the verification above |
| `include/lean/config.h` | replaces the toolchain's: no mimalloc, and 32-bit literal layout |
| `src/object.c` | allocation, freeing, persistent objects, once-cells, panics |
| `src/apply.c` | applying closures |
| `src/bignum.c` | arbitrary-precision Nat and Int |
| `src/string.c` | strings, UTF-8 and byte arrays |
| `src/array.c` | arrays |
| `src/platform.c` | startup, platform constants, floats, random bytes |
| `src/posix/` | files, streams and processes, for the command line |
| `src/web/` | the browser entry points, the loader `garo.mjs`, and its test |
| `tools/wasi-run.mjs` | runs the `wasi` build under Node |

## Design notes

- **Single-threaded.** No object is ever shared between threads, so counts are plain integers
  and once-cells need no lock. Tasks and promises are absent; freeing one is an internal panic.
- **Two allocation layouts, as in Lean.** Constructors, thunks, refs and big numbers carry a
  size word before the object (`lean.h` without mimalloc). Arrays, strings and closures do not.
  `lean_free_object` chooses by tag.
- **Normalized numbers.** A Nat or Int that fits a boxed scalar is always boxed. `lean.h`
  compares two scalars by pointer and assumes a scalar never equals a big number.
- **32-bit WebAssembly.** `config.h` defines `LEAN_EMSCRIPTEN` for 4-byte pointers, because
  `lean.h` splits 8-byte static literals under that name. It has no other effect.
- **Zig is pinned.** It is pre-1.0 and its flags change, so `build.py` refuses another version.
  To move, change `ZIG_VERSION` and run `./check.sh`.
- **Differences from Lean's runtime.** I/O error details use `strerror`'s wording rather than
  libuv's; the error's kind and errno match. The `wasi` build cannot spawn processes, which only
  the REPL's raw terminal mode uses. Debugging aids (`LEAN_ABORT_ON_PANIC`, backtraces,
  linearity checks) are absent.
