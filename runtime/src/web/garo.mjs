// Loads the Garo interpreter (garo.wasm, from ./build.py wasm) and evaluates programs.
//
//   import { loadGaro } from "./garo.mjs";
//   const garo = await loadGaro(new URL("./garo.wasm", import.meta.url));
//   garo.eval("닫 [1, 2, 3]");   // → { ok: true, text: "6" }
//   garo.eval("닫 `a");          // → { ok: false, text: "!type: reduce needs …" }
//
// A program is what `garo eval` takes: enum declarations, one per line, then one expression.
// Each call starts fresh; nothing carries over between calls.
//
// A program can also stop the interpreter itself: one that recurses past the browser's stack
// (about a thousand levels of nesting, an eighth of what the command line allows), or an
// internal error in the runtime. Then `eval` throws a GaroTrap, and the loader starts a fresh
// instance; `await garo.ready` before the next call. Since calls keep no state, nothing is lost.
//
// NOTE: the module is a WASI "reactor" (a library with no main), and the only WASI calls it
// makes are the five below. ./lean-dep-probe.py wasm lists them, so a new one shows up there
// before it shows up as a failed instantiation. Output on standard error is the runtime's
// panic messages; it goes to `options.stderr`, the console by default.

const WASI_ESUCCESS = 0;
const WASI_EBADF = 8;
const WASI_ESPIPE = 70;

/** Thrown by the module's exit call, which only an unrecoverable runtime error makes. */
export class GaroExit extends Error {
  constructor(code) {
    super(`garo exited with status ${code}`);
    this.code = code;
  }
}

/** Thrown by `eval` when the program stopped the interpreter; `cause` says how. */
export class GaroTrap extends Error {
  constructor(cause) {
    super(`garo: the program stopped the interpreter (${cause?.message ?? cause}); a fresh one is starting`);
    this.cause = cause;
  }
}

/**
 * @param {string | URL | Response | BufferSource | WebAssembly.Module} source garo.wasm: its URL,
 *   a fetch Response, its bytes, or an already compiled module.
 * @param {{ stdout?: (line: string) => void, stderr?: (line: string) => void }} [options]
 */
export async function loadGaro(source, options = {}) {
  const stdout = options.stdout ?? ((line) => console.log(line));
  const stderr = options.stderr ?? ((line) => console.error(line));
  const module = await compile(source);
  // The live instance's exports, or null while a fresh one starts.
  let current = null;
  let memory = null;

  // Bytes written to fd 1 or 2, decoded and passed on a line at a time.
  const decoders = { 1: new TextDecoder(), 2: new TextDecoder() };
  const pending = { 1: "", 2: "" };
  const sinks = { 1: stdout, 2: stderr };
  const write = (fd, bytes) => {
    pending[fd] += decoders[fd].decode(bytes, { stream: true });
    const lines = pending[fd].split("\n");
    pending[fd] = lines.pop();
    for (const line of lines) sinks[fd](line);
  };

  // NOTE: these read `memory`, which is always the instance being run or started.
  const wasi = {
    fd_write(fd, iovs, iovsLen, nwrittenPtr) {
      if (fd !== 1 && fd !== 2) return WASI_EBADF;
      const view = new DataView(memory.buffer);
      let written = 0;
      for (let i = 0; i < iovsLen; i++) {
        const ptr = view.getUint32(iovs + i * 8, true);
        const len = view.getUint32(iovs + i * 8 + 4, true);
        write(fd, new Uint8Array(memory.buffer, ptr, len));
        written += len;
      }
      view.setUint32(nwrittenPtr, written, true);
      return WASI_ESUCCESS;
    },
    fd_close: () => WASI_ESUCCESS,
    fd_seek: () => WASI_ESPIPE,
    proc_exit(code) {
      throw new GaroExit(code);
    },
    random_get(ptr, len) {
      // getRandomValues fills at most 65536 bytes per call.
      for (let done = 0; done < len; done += 65536) {
        crypto.getRandomValues(new Uint8Array(memory.buffer, ptr + done, Math.min(65536, len - done)));
      }
      return WASI_ESUCCESS;
    },
  };

  // NOTE: instantiating is asynchronous because browsers refuse to instantiate a large module
  // synchronously on the main thread; so a restart is a promise, `ready`.
  const start = async () => {
    current = null;
    const instance = await WebAssembly.instantiate(module, { wasi_snapshot_preview1: wasi });
    memory = instance.exports.memory;
    instance.exports._initialize();
    if (instance.exports.garo_init() !== 0) throw new Error("garo: initializing the interpreter failed");
    current = instance.exports;
  };
  let ready = start();
  await ready;

  const encoder = new TextEncoder();
  const decoder = new TextDecoder();
  // NOTE: WebAssembly returns i32, which JavaScript reads as signed; `>>> 0` makes a pointer
  // above 2 GB positive. Views are made after each call, since growing memory replaces the
  // buffer.
  return {
    /** Resolves when the interpreter can take a program: at once, unless one trapped. */
    get ready() {
      return ready;
    },

    /** @param {string} src @returns {{ ok: boolean, text: string }} */
    eval(src) {
      const ex = current;
      if (ex === null) throw new Error("garo: a fresh interpreter is starting after a trap; await garo.ready first");
      try {
        const bytes = encoder.encode(src);
        const ptr = ex.garo_alloc(Math.max(bytes.length, 1)) >>> 0;
        new Uint8Array(memory.buffer, ptr, bytes.length).set(bytes);
        const result = ex.garo_eval_utf8(ptr, bytes.length) >>> 0;
        ex.garo_free(ptr);
        const ok = ex.garo_result_is_ok(result) === 1;
        const text = ex.garo_result_text(result) >>> 0;
        const size = ex.garo_result_size(result) >>> 0;
        const out = decoder.decode(new Uint8Array(memory.buffer, text, size));
        ex.garo_result_free(result);
        return { ok, text: out };
      } catch (e) {
        // A trap or an exit can leave the instance half-way through a change to its memory, so
        // it is never used again. A failed restart still rejects `ready` for whoever awaits it.
        ready = start();
        ready.catch(() => {});
        throw new GaroTrap(e);
      }
    },
  };
}

async function compile(source) {
  if (source instanceof WebAssembly.Module) return source;
  if (typeof source === "string" || source instanceof URL) source = await fetch(source);
  if (typeof Response !== "undefined" && source instanceof Response) {
    if (WebAssembly.compileStreaming && source.headers.get("content-type") === "application/wasm") {
      return WebAssembly.compileStreaming(source);
    }
    source = await source.arrayBuffer();
  }
  return WebAssembly.compile(source);
}
