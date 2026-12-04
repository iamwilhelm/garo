#!/usr/bin/env python3
"""Build the Garo interpreter against this package's C runtime instead of Lean's.

  ./build.py wasm             build/wasm/garo.wasm and garo.mjs: the evaluator, for a browser
  ./build.py native           build/native/garo: the whole command line
  ./build.py wasi             build/wasi/garo: the whole command line as 32-bit WebAssembly,
                              run by Node, so ../lean/check.sh can test the browser's arithmetic
  ./build.py <target> --checked   keep lean.h's assertions on, to catch the runtime misusing an object

Lean compiles Garo to C, and that C calls a runtime: reference counting, closures, strings,
arrays, big numbers. Lean's own runtime is native-only C++, so this package supplies those
functions in plain C (src/), and Zig compiles everything to either target. Run
./lean-dep-probe.py to list the runtime functions a new version of Garo needs that src/ does
not define yet.

NOTE: the C for Lean's standard library (Init) is not shipped with the toolchain, only native
archives built against Lean's runtime. The build regenerates it once per Lean version from
the toolchain's own sources (about 20 seconds); every module's imports are already compiled
there, so the modules are independent and compile in parallel.
"""
import argparse
import concurrent.futures
import hashlib
import os
import re
import shutil
import subprocess
import sys
from dataclasses import dataclass
from pathlib import Path

# Zig is pre-1.0 and its flags change between releases: the build checks this exact version.
ZIG_VERSION = "0.17.1"

HERE = Path(__file__).resolve().parent
LEAN_DIR = HERE.parent / "lean"
BUILD = HERE / "build"
INCLUDE = HERE / "include"
SRC = HERE / "src"

# The libraries whose C the build regenerates from the toolchain's sources, on first use.
TOOLCHAIN_LIBS = { "Init", "Std" }

# Words in a generated file's `// Imports:` line that are not module names.
IMPORT_KEYWORDS = { "public", "private", "meta", "import", "all" }


@dataclass(frozen = True)
class Target:
    """One way to build: which module roots the program, and how Zig compiles and links it."""
    name: str
    root_module: str
    zig_target: list[str]
    optimize: str
    runtime_dirs: list[str]
    output: str
    link_flags: list[str]


# NOTE: the browser build is a reactor (a library the page calls into, with no main) and exports
# only the entry points in src/web/entry.c. Native Lean runs deep recursions on an 8 MB stack,
# so both WebAssembly builds get the same; wasm-ld's default is 64 KB.
WASM_EXPORTS = [ "garo_init", "garo_eval_utf8", "garo_result_is_ok", "garo_result_text",
                 "garo_result_size", "garo_result_free", "garo_alloc", "garo_free" ]
WASM_STACK = "-Wl,-z,stack-size=8388608"

# Runtime folders: src/ is every target's; src/posix/ has files and processes, which WASI
# provides in part; src/web/ is the browser's entry.
TARGETS = {
    "wasm": Target(
        name = "wasm",
        root_module = "Web",
        zig_target = [ "-target", "wasm32-wasi" ],
        optimize = "-O2",
        runtime_dirs = [ "", "web" ],
        output = "wasm/garo.wasm",
        link_flags = [ "-mexec-model=reactor", WASM_STACK ] + [ f"-Wl,--export={name}" for name in WASM_EXPORTS ],
    ),
    "native": Target(
        name = "native",
        root_module = "Main",
        zig_target = [],
        optimize = "-O3",
        runtime_dirs = [ "", "posix" ],
        output = "native/garo",
        link_flags = [ "-Wl,-dead_strip" if sys.platform == "darwin" else "-Wl,--gc-sections" ],
    ),
    "wasi": Target(
        name = "wasi",
        root_module = "Main",
        zig_target = [ "-target", "wasm32-wasi" ],
        optimize = "-O2",
        runtime_dirs = [ "", "posix" ],
        output = "wasi/garo.wasm",
        link_flags = [ WASM_STACK ],
    ),
}

# The wasi build's command: Node runs the module with the working directory open to it.
WASI_LAUNCHER = """#!/bin/sh
exec node --no-warnings "{runner}" "$(dirname "$0")/garo.wasm" "$@"
"""


class BuildError(Exception):
    pass


def run(cmd: list[str], cwd: Path | None = None) -> str:
    res = subprocess.run(cmd, cwd = cwd, capture_output = True, text = True)
    if res.returncode != 0:
        raise BuildError(f"{' '.join(cmd[:3])} … failed:\n{res.stdout}{res.stderr}")
    return res.stdout


def check_zig() -> None:
    if shutil.which("zig") is None:
        raise BuildError(f"zig is not on PATH; install {ZIG_VERSION} (zvm install {ZIG_VERSION})")
    version = run([ "zig", "version" ]).strip()
    if version != ZIG_VERSION:
        raise BuildError(f"zig {version} found; this build is pinned to {ZIG_VERSION} "
                         f"(zvm install {ZIG_VERSION}, or change ZIG_VERSION after checking both targets)")


def toolchain() -> tuple[Path, str]:
    """The toolchain directory and Lean version that ../lean builds with."""
    prefix = Path(run([ "lean", "--print-prefix" ], cwd = LEAN_DIR).strip())
    version = (LEAN_DIR / "lean-toolchain").read_text().strip().split(":")[-1]
    return prefix, version


def lake_build() -> None:
    """Lake writes Garo's C into .lake/build/ir: Main's closure for garo, Web's for Web:static."""
    run([ "lake", "build", "garo", "Web:static" ], cwd = LEAN_DIR)


def toolchain_lib_c(prefix: Path, version: str, lib: str) -> Path:
    """The directory holding C for one of the toolchain's libraries, generated once per Lean
    version: `<lib>.c` and `<lib>/…`, laid out like the sources."""
    out = BUILD / "lean-c" / version
    done = out / f".{lib}-complete"
    if done.exists():
        return out
    shutil.rmtree(out / lib, ignore_errors = True)
    src_root = prefix / "src" / "lean"
    sources = [ src_root / f"{lib}.lean" ] + sorted((src_root / lib).rglob("*.lean"))
    print(f"generating C for {lib} ({len(sources)} modules, once per Lean version)…", flush = True)
    env = { **os.environ, "LEAN_PATH": str(prefix / "lib" / "lean") }

    def gen(src: Path) -> str | None:
        dest = out / src.relative_to(src_root).with_suffix(".c")
        dest.parent.mkdir(parents = True, exist_ok = True)
        res = subprocess.run([ str(prefix / "bin" / "lean"), f"--root={src_root}", "-c", str(dest), str(src) ],
                             env = env, capture_output = True, text = True)
        return None if res.returncode == 0 else f"{src}:\n{res.stdout}{res.stderr}"

    with concurrent.futures.ThreadPoolExecutor(max_workers = os.cpu_count()) as pool:
        failures = [ f for f in pool.map(gen, sources) if f is not None ]
    if failures:
        raise BuildError(f"lean -c failed for {len(failures)} {lib} modules; first:\n{failures[0]}")
    done.write_text(f"{version}\n")
    return out


def module_imports(c_file: Path) -> list[str]:
    for line in c_file.open(encoding = "utf-8"):
        if line.startswith("// Imports:"):
            return [ w for w in line.split()[2:] if w not in IMPORT_KEYWORDS ]
    raise BuildError(f"{c_file} has no `// Imports:` line")


def c_closure(root: str, prefix: Path, version: str) -> dict[str, Path]:
    """Every module the root imports, directly or not, mapped to its C file."""
    lib_dirs: dict[str, Path] = {}

    def c_file(module: str) -> Path:
        lib = module.split(".")[0]
        rel = Path(*module.split(".")).with_suffix(".c")
        if lib in TOOLCHAIN_LIBS:
            if lib not in lib_dirs:
                lib_dirs[lib] = toolchain_lib_c(prefix, version, lib)
            return lib_dirs[lib] / rel
        if lib == "Lean" or lib == "Lake":
            raise BuildError(f"{module} is imported: the Lean compiler is out of scope for this runtime")
        path = LEAN_DIR / ".lake" / "build" / "ir" / rel
        if not path.exists():
            raise BuildError(f"no C for {module} at {path}; did lake build fail?")
        return path

    found: dict[str, Path] = {}
    todo = [ root ]
    while todo:
        module = todo.pop()
        if module in found:
            continue
        found[module] = c_file(module)
        todo.extend(m for m in module_imports(found[module]) if m not in found)
    return found


def runtime_sources(target: Target) -> list[Path]:
    return [ f for d in target.runtime_dirs for f in sorted((SRC / d).glob("*.c")) ]


def compile_flags(target: Target, prefix: Path, checked: bool) -> list[str]:
    # NOTE: -ffp-contract=off is what leanc passes: Lean's Float semantics forbid fusing a
    # multiply and an add into one rounding. NDEBUG matches Lake's release build; --checked
    # drops it so lean.h's own assertions check every object our runtime hands back. Zig emits
    # debug information unless told not to, and it was 45 of the browser module's 48 MB.
    opt = [ "-O1", "-g" ] if checked else [ target.optimize, "-g0", "-DNDEBUG" ]
    return target.zig_target + opt + [
        "-ffp-contract=off", "-fdata-sections", "-ffunction-sections", "-fvisibility=hidden",
        "-fno-sanitize=all", "-I", str(INCLUDE), "-I", str(prefix / "include"),
    ]


def object_dir(target: Target, checked: bool, flags: list[str]) -> Path:
    """Objects are kept between builds; a change of flags or of our config.h starts over."""
    d = BUILD / "obj" / (target.name + ("-checked" if checked else ""))
    stamp = hashlib.sha256(("\n".join(flags) + (INCLUDE / "lean" / "config.h").read_text()).encode()).hexdigest()
    stamp_file = d / ".flags"
    if d.exists() and (not stamp_file.exists() or stamp_file.read_text() != stamp):
        shutil.rmtree(d)
    d.mkdir(parents = True, exist_ok = True)
    stamp_file.write_text(stamp)
    return d


def compile_all(units: list[tuple[Path, Path, list[str]]], deps: list[Path]) -> None:
    """Compile each (source, object, extra flags) whose object is missing or older than its inputs."""
    newest_dep = max((p.stat().st_mtime for p in deps), default = 0)

    def stale(src: Path, obj: Path) -> bool:
        return not obj.exists() or obj.stat().st_mtime < max(src.stat().st_mtime, newest_dep)

    todo = [ u for u in units if stale(u[0], u[1]) ]
    if not todo:
        return
    print(f"compiling {len(todo)} of {len(units)} C files…", flush = True)

    def cc(unit: tuple[Path, Path, list[str]]) -> str | None:
        src, obj, flags = unit
        obj.parent.mkdir(parents = True, exist_ok = True)
        res = subprocess.run([ "zig", "cc", "-c", str(src), "-o", str(obj) ] + flags,
                             capture_output = True, text = True)
        return None if res.returncode == 0 else f"{src}:\n{res.stderr}"

    with concurrent.futures.ThreadPoolExecutor(max_workers = os.cpu_count()) as pool:
        failures = [ f for f in pool.map(cc, todo) if f is not None ]
    if failures:
        raise BuildError(f"{len(failures)} C files failed to compile; first:\n{failures[0]}")


def objects(target: Target, checked: bool) -> tuple[list[Path], list[str]]:
    """Run Lake, collect the root's C closure and our runtime, and compile what changed."""
    check_zig()
    prefix, version = toolchain()
    lake_build()
    modules = c_closure(target.root_module, prefix, version)
    flags = compile_flags(target, prefix, checked)
    odir = object_dir(target, checked, flags)
    # Generated C is Lean's, so its warnings are not ours to fix; the runtime's are.
    generated = [ (c, odir / "lean" / f"{m}.o", flags + [ "-w" ]) for m, c in sorted(modules.items()) ]
    githash = run([ "lean", "--githash" ], cwd = LEAN_DIR).strip()
    runtime_flags = flags + [ "-Wall", "-Wextra", "-Wno-unused-parameter", f'-DGARORT_LEAN_GITHASH="{githash}"' ]
    ours = [ (c, odir / "runtime" / c.relative_to(SRC).with_suffix(".o"), runtime_flags) for c in runtime_sources(target) ]
    headers = list(SRC.rglob("*.h")) + [ INCLUDE / "lean" / "config.h" ]
    compile_all(generated + ours, headers)
    return [ u[1] for u in generated + ours ], flags


def link(target: Target, objs: list[Path], flags: list[str], out: Path, extra: tuple[str, ...] = ()) -> subprocess.CompletedProcess[str]:
    out.parent.mkdir(parents = True, exist_ok = True)
    rsp = out.parent / (out.name + ".rsp")
    rsp.write_text("\n".join(f'"{o}"' for o in objs))
    link_opt = [ f for f in flags if f.startswith("-O") or f == "-g" ]
    # Zig's own C library carries debug sections; a release build drops them and keeps the
    # function names, so a WebAssembly stack trace still reads.
    if "-g0" in flags and "wasm32-wasi" in target.zig_target:
        link_opt.append("-Wl,--strip-debug")
    return subprocess.run([ "zig", "cc", f"@{rsp}", "-o", str(out) ] + target.zig_target + link_opt + target.link_flags + list(extra),
                          capture_output = True, text = True)


def build(target: Target, checked: bool) -> Path:
    objs, flags = objects(target, checked)
    out = BUILD / (target.output if not checked else target.output.replace("/", "-checked/", 1))
    res = link(target, objs, flags, out)
    if res.returncode != 0:
        missing = sorted(set(re.findall(r"undefined symbol: _?(\w+)", res.stderr)))
        hint = f"\n{len(missing)} undefined; run ./lean-dep-probe.py {target.name} for the list" if missing else ""
        raise BuildError(f"link failed:\n{res.stderr[-3000:]}{hint}")
    if target.name == "wasm":
        shutil.copy(SRC / "web" / "garo.mjs", out.parent / "garo.mjs")
    if target.name == "wasi":
        launcher = out.parent / "garo"
        launcher.write_text(WASI_LAUNCHER.format(runner = HERE / "tools" / "wasi-run.mjs"))
        launcher.chmod(0o755)
    return out


def main() -> int:
    parser = argparse.ArgumentParser(description = __doc__.split("\n\n")[0])
    parser.add_argument("target", choices = sorted(TARGETS))
    parser.add_argument("--checked", action = "store_true", help = "keep lean.h's assertions (no -DNDEBUG)")
    args = parser.parse_args()
    try:
        out = build(TARGETS[args.target], args.checked)
    except BuildError as e:
        print(f"error: {e}", file = sys.stderr)
        return 1
    print(f"built {out.relative_to(HERE)} ({out.stat().st_size:,} bytes)")
    if args.target == "wasi":
        print(f"run it with {(out.parent / 'garo').relative_to(HERE)} <args>")
    return 0


if __name__ == "__main__":
    sys.exit(main())
