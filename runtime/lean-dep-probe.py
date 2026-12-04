#!/usr/bin/env python3
"""List the Lean runtime functions that Garo's compiled code needs and src/ does not define.

  ./lean-dep-probe.py            probe every target
  ./lean-dep-probe.py wasm       the evaluator the browser runs (rooted at Web)
  ./lean-dep-probe.py native     the whole command line (rooted at Main)
  ./lean-dep-probe.py wasi       the whole command line as WebAssembly (rooted at Main)

It runs the build up to linking, then links and asks the linker what is still undefined.
Each missing function is listed with the modules whose code calls it, so a new Garo feature
that reaches a new part of Lean's library shows up here before it shows up as a failed build.
Exit status: 0 when nothing is missing, 1 when something is, 2 when the probe itself fails.

NOTE: both answers count only code that survives dead-code stripping, which is what a build
needs defined. Native reads the linker's undefined-symbol errors, which name live callers; the
finished binary's symbol table would not do, since Zig's macOS linker keeps references from
stripped code there (242 symbols, against the linker's 116). WebAssembly links with
--import-symbols, which turns each live undefined function into an import of the module, and
reads those; its callers come from the object files, so they may include stripped code.
"""
import argparse
import re
import subprocess
import sys
from collections import defaultdict
from pathlib import Path

import build

NATIVE_UNDEFINED = re.compile(r"error: undefined symbol: _?(\S+)")
NATIVE_REFERENCE = re.compile(r"note: referenced by (\S+?\.o):")
NATIVE_MORE = re.compile(r"note: referenced (\d+) more times")
MISSING_EXPORT = re.compile(r"symbol exported via --export not found: (\S+)")


def caller(obj: str) -> str:
    """The module (or runtime file) an object file was compiled from."""
    path = Path(obj)
    if path.parent.name == "lean":
        return path.stem
    if "runtime" in path.parts:
        return "runtime/" + "/".join(path.parts[path.parts.index("runtime") + 1:]).removesuffix(".o") + ".c"
    return path.name


def native_missing(stderr: str) -> tuple[dict[str, set[str]], dict[str, int]]:
    """Missing symbols with their live callers, and the reference counts the linker elided."""
    callers: dict[str, set[str]] = defaultdict(set)
    more: dict[str, int] = defaultdict(int)
    current = None
    for line in stderr.splitlines():
        if m := NATIVE_UNDEFINED.search(line):
            current = m.group(1)
            callers[current]
        elif current and (m := NATIVE_REFERENCE.search(line)):
            callers[current].add(caller(m.group(1)))
        elif current and (m := NATIVE_MORE.search(line)):
            more[current] += int(m.group(1))
    return callers, more


def leb128(data: bytes, pos: int) -> tuple[int, int]:
    result = shift = 0
    while True:
        byte = data[pos]
        pos += 1
        result |= (byte & 0x7f) << shift
        shift += 7
        if byte < 0x80:
            return result, pos


def wasm_imports(wasm: Path) -> list[tuple[str, str]]:
    """The (module, name) of every function a WebAssembly module imports."""
    data = wasm.read_bytes()
    pos = 8  # magic and version
    imports = []
    while pos < len(data):
        section, pos = data[pos], pos + 1
        size, pos = leb128(data, pos)
        end = pos + size
        if section == 2:
            count, pos = leb128(data, pos)
            for _ in range(count):
                names = []
                for _ in range(2):
                    n, pos = leb128(data, pos)
                    names.append(data[pos:pos + n].decode())
                    pos += n
                kind, pos = data[pos], pos + 1
                if kind == 0:  # a function, followed by its type index
                    _, pos = leb128(data, pos)
                    imports.append((names[0], names[1]))
                elif kind == 1:  # a table: element type, then limits
                    pos += 1
                    flag, pos = data[pos], pos + 1
                    _, pos = leb128(data, pos)
                    if flag & 1:
                        _, pos = leb128(data, pos)
                elif kind == 2:  # a memory: limits
                    flag, pos = data[pos], pos + 1
                    _, pos = leb128(data, pos)
                    if flag & 1:
                        _, pos = leb128(data, pos)
                else:  # a global: value type and mutability
                    pos += 2
        pos = end
    return imports


def object_callers(objs: list[Path], names: set[str]) -> dict[str, set[str]]:
    """For each name, the objects whose symbol tables reference it."""
    callers: dict[str, set[str]] = defaultdict(set)
    for obj in objs:
        out = subprocess.run([ "nm", "-u", str(obj) ], capture_output = True, text = True).stdout
        for sym in out.split():
            if sym in names:
                callers[sym].add(caller(str(obj)))
    return { n: callers.get(n, set()) for n in names }


def probe(target: build.Target) -> int:
    objs, flags = build.objects(target, checked = False)
    is_wasm = "wasm32-wasi" in target.zig_target
    out = build.BUILD / "probe" / target.name / ("garo.wasm" if is_wasm else "garo")
    more: dict[str, int] = {}
    if is_wasm:
        res = build.link(target, objs, flags, out, [ "-Wl,--import-symbols" ])
        exports = MISSING_EXPORT.findall(res.stderr)
        if res.returncode != 0 and not exports:
            print(f"{target.name}: the link failed for another reason:\n{res.stderr[-3000:]}", file = sys.stderr)
            return 2
        imports = wasm_imports(out) if res.returncode == 0 else []
        missing = { name for module, name in imports if module == "env" }
        callers = object_callers(objs, missing)
        wasi = sorted(name for module, name in imports if module.startswith("wasi"))
        if wasi:
            host = "the page's loader (src/web/garo.mjs)" if target.name == "wasm" else "Node's WASI"
            print(f"{target.name}: WASI calls {host} provides: {', '.join(wasi)}")
    else:
        res = build.link(target, objs, flags, out)
        callers, more = native_missing(res.stderr)
        exports = []
        if res.returncode != 0 and not callers:
            print(f"{target.name}: the link failed for another reason:\n{res.stderr[-3000:]}", file = sys.stderr)
            return 2

    header = f"{target.name} (rooted at {target.root_module})"
    if not callers and not exports:
        print(f"{header}: nothing missing")
        return 0
    runtime = sorted(s for s in callers if s.startswith("lean_"))
    other = sorted(s for s in callers if not s.startswith("lean_"))
    print(f"{header}: {len(runtime)} Lean runtime functions missing" + (f", {len(other)} other" if other else ""))
    width = max((len(s) for s in callers), default = 0)
    for group, names in [ ("runtime (implement in src/)", runtime), ("other (C library or entry glue)", other) ]:
        if not names:
            continue
        print(f"  {group}:")
        for sym in names:
            mods = sorted(callers[sym])
            shown = ", ".join(mods[:3])
            rest = len(mods) - 3 + more.get(sym, 0)
            print(f"    {sym:<{width}}  ← {shown}" + (f" (+{rest} more references)" if rest > 0 else ""))
    for name in exports:
        print(f"  entry point {name} is exported but not defined (src/wasm/entry.c)")
    return 1


def main() -> int:
    parser = argparse.ArgumentParser(description = __doc__.split("\n\n")[0])
    parser.add_argument("targets", nargs = "*", choices = [ *sorted(build.TARGETS), [] ], default = [])
    args = parser.parse_args()
    names = args.targets or sorted(build.TARGETS, reverse = True)
    status = 0
    try:
        for name in names:
            status = max(status, probe(build.TARGETS[name]))
    except build.BuildError as e:
        print(f"error: {e}", file = sys.stderr)
        return 2
    return status


if __name__ == "__main__":
    sys.exit(main())
