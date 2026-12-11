// The browser module, through its loader: run with `bun test src/web` after ./build.py wasm.
//
// NOTE: correctness of the arithmetic is ../lean/check.sh's job (GARO=build/wasi/garo runs it
// on the same 32-bit WebAssembly runtime). This file checks what only the browser module has:
// the loader, the entry points, UTF-8 crossing the boundary, ok kept apart from error, and
// memory over many calls. Its broadest test is differential: every expression in the example
// tables must print here exactly as Lean's own build of `garo` prints it.
import { beforeAll, describe, expect, test } from "bun:test";
import { existsSync, readdirSync, readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

import { GaroTrap, loadGaro } from "./garo.mjs";

const RUNTIME = join(dirname(fileURLToPath(import.meta.url)), "..", "..");
const LEAN = join(RUNTIME, "..", "lean");
const WASM = join(RUNTIME, "build", "wasm", "garo.wasm");
const LEAN_GARO = join(LEAN, ".lake", "build", "bin", "garo");

let garo;
const stderr = [];

beforeAll(async () => {
  if (!existsSync(WASM)) throw new Error(`${WASM} is missing: run ./build.py wasm first`);
  garo = await loadGaro(readFileSync(WASM), { stderr: (line) => stderr.push(line) });
});

describe("evaluating", () => {
  test("a value comes back as its rendering", () => {
    expect(garo.eval("닫 [1, 2, 3]")).toEqual({ ok: true, text: "6" });
    expect(garo.eval("[3, 1, 4, 1, 5].{x > 1}니산님3")).toEqual({ ok: true, text: "[3, 4, 5]" });
  });

  test("an error comes back marked as one, with its message", () => {
    const r = garo.eval("닫 `a");
    expect(r.ok).toBe(false);
    expect(r.text).toBe("!type: reduce needs an array of rank ≥ 1; a scalar has no axis (§5.2)");
  });

  test("an unparsable program is an error, not a crash", () => {
    expect(garo.eval("(").ok).toBe(false);
    expect(garo.eval("").ok).toBe(false);
  });

  test("numbers past 32 bits stay exact (big numbers on 32-bit WebAssembly)", () => {
    expect(garo.eval("닫 [2147483647, 2147483647, 1073741824]").text).toBe("5368709118");
    expect(garo.eval("닫 [9223372036854775807, 9223372036854775807]").text).toBe("18446744073709551614");
  });

  test("calls do not carry state over", () => {
    expect(garo.eval("enum Color = `red | `green\n`red").ok).toBe(true);
    expect(garo.eval("Color").ok).toBe(false);
  });

  // The example tables' function statements are left out of the differential test below, since
  // the REPL keeps them between lines; this pins them in a program, where the browser runs them.
  test("a program defines a function with its signature, and calls it (D129, D130)", () => {
    expect(garo.eval("Size = {듣 x}'1\nSize [[3, 4], [5, 6]]")).toEqual({ ok: true, text: "[7, 11]" });
    const declared = "Size : [1] Float → Float\nSize = {듣 x}'1\nSize [[3.0, 4.0], [5.0, 6.0]]";
    expect(garo.eval(declared)).toEqual({ ok: true, text: "[7.0, 11.0]" });
    expect(garo.eval("Size [[3, 4], [5, 6]]").ok).toBe(false);
  });

  test("thousands of calls run without growing memory without bound", () => {
    const program = "닫 {x × x}기 [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]";
    for (let i = 0; i < 5000; i++) expect(garo.eval(program).text).toBe("385");
  });

  test("nothing was written to standard error (no panics)", () => {
    expect(stderr).toEqual([]);
  });
});

describe("a program that stops the interpreter", () => {
  test("throws a GaroTrap, and the next program runs once a fresh one is ready", async () => {
    // Its own instance, so the trap cannot disturb the other tests.
    const own = await loadGaro(readFileSync(WASM), { stderr: () => {} });
    // Nesting this deep overflows any engine's stack; the command line allows about 30,000.
    const deep = "(".repeat(300000) + "1" + ")".repeat(300000);
    expect(() => own.eval(deep)).toThrow(GaroTrap);
    expect(() => own.eval("1")).toThrow(/await garo.ready/);
    await own.ready;
    expect(own.eval("닫 [1, 2, 3]")).toEqual({ ok: true, text: "6" });
  });
});

// The example tables' expressions, parsed as Garo/Examples.lean parses them.
const trim = (s) => s.replace(/^[ \t\r\n]+|[ \t\r\n]+$/g, "");

function splitCells(line) {
  const cells = [];
  let cur = "";
  for (let i = 0; i < line.length; i++) {
    if (line[i] === "\\" && line[i + 1] === "|") {
      cur += "|";
      i++;
    } else if (line[i] === "|") {
      cells.push(cur);
      cur = "";
    } else {
      cur += line[i];
    }
  }
  cells.push(cur);
  return cells;
}

function stripCode(s) {
  const t = trim(s);
  if (t.length >= 4 && t.startsWith("``") && t.endsWith("``")) return trim(t.slice(2, -2));
  if (t.length >= 2 && t.startsWith("`") && t.endsWith("`")) return t.slice(1, -1);
  return t;
}

function exampleExpressions() {
  const dir = join(LEAN, "examples");
  const out = [];
  for (const file of readdirSync(dir).filter((f) => f.endsWith(".md")).sort()) {
    for (const line of readFileSync(join(dir, file), "utf8").split("\n")) {
      const cells = splitCells(line).map(trim);
      if (cells.length < 6 || !/^[A-Z][0-9]+$/.test(cells[1])) continue;
      const expr = trim(stripCode(cells[2]));
      // The REPL keeps bindings, enum declarations, and function definitions and
      // signatures (`Size = {듣 x}'1`, `Size : [1] Float → Float`, D129, D130) for the rest
      // of a session, and the browser module keeps nothing, so only plain expressions
      // compare like for like. A capitalized name before `=` or `:` (not `:=`) starts a
      // definition or a signature, as in Garo.Eval's fnDefParts and sigParts.
      const fnStatement = /^[A-Z][A-Za-z0-9_]*\s*(=(?!=)|:(?!=))/.test(expr);
      if (expr === "" || expr.startsWith("enum ") || expr.includes(":=") || fnStatement || expr.includes("\n")) continue;
      out.push(expr);
    }
  }
  return out;
}

describe("against Lean's own build", () => {
  test("every example expression prints as `garo` prints it", () => {
    if (!existsSync(LEAN_GARO)) throw new Error(`${LEAN_GARO} is missing: run lake build in ../lean first`);
    const exprs = exampleExpressions();
    expect(exprs.length).toBeGreaterThan(900);
    // Without a terminal, `garo` answers one line per line of input (the REPL's line mode).
    const native = Bun.spawnSync([LEAN_GARO], { stdin: Buffer.from(exprs.join("\n") + "\n"), stderr: "ignore" });
    const expected = native.stdout.toString();
    const outputs = exprs.map((e) => garo.eval(e).text);
    const actual = outputs.join("\n") + "\n";
    if (actual !== expected) {
      // Name the first expression whose output differs.
      const lines = expected.split("\n");
      let at = 0;
      for (const [i, out] of outputs.entries()) {
        const n = out.split("\n").length;
        if (lines.slice(at, at + n).join("\n") !== out) {
          throw new Error(`${exprs[i]}\n  garo:    ${lines.slice(at, at + n).join("\n")}\n  browser: ${out}`);
        }
        at += n;
      }
    }
    expect(actual).toBe(expected);
  });
});
