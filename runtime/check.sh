#!/usr/bin/env bash
# Verify the C runtime against Lean's: every check, on every build.
# NOTE: four steps, each catching what the others cannot. The probe fails when Garo's compiled
# code needs a runtime function src/ does not define. ../lean/check.sh against the native build
# runs every example, law and sweep on our runtime, plus `garo runtime-check`, which diffs
# thousands of big-number and string results with Lean's own build. The same against the wasi
# build runs them on 32-bit WebAssembly, where numbers past 2^30 are already big. The browser
# module's test covers what only it has: the loader, the entry points, and every example
# expression printing as Lean's build prints it.
set -euo pipefail
cd "$(dirname "$0")"
./lean-dep-probe.py
status=0
./build.py native
GARO=build/native/garo ../lean/check.sh || status=1
./build.py wasi
GARO=build/wasi/garo ../lean/check.sh || status=1
# WASI starts no processes, so the REPL must fall back to answering piped lines.
if [ "$(printf '닫 [1, 2, 3]\n' | build/wasi/garo)" = 6 ]; then
  echo "PASS the wasi build's REPL answers a piped line"
else
  echo "FAIL the wasi build's REPL does not answer a piped line"
  status=1
fi
./build.py wasm
bun test src/web || status=1
exit $status
