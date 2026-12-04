# Garo 가로

Garo is an array language whose operators are built, not memorized. Each operator is a single
Hangul syllable put together from three parts: what it does, what it runs over, and how it
finishes. Learn the thirty parts and you can read most of its 258 operators on sight.

Try it in your browser at [garo-lang.interjectedfuture.com](https://garo-lang.interjectedfuture.com).

```
닫 [[1, 2], [3, 4]]
⇒ [3, 7]
```

닫 is three letters stacked into one block:

| part | letter | meaning |
|---|---|---|
| family (top consonant) | ㄷ | reduce: collapse a dimension |
| flow (the vowel) | ㅏ | along rows: the last axis |
| final (bottom consonant) | ㄷ | sum: how it finishes |

Change one part and you get its neighbor. 닥 is the largest of each row, and 랃 is the running
sum. There are twelve families, nine flows and nine finals, and that table is the whole
vocabulary.

Glue syllables together and they run left to right: `삭님3` sorts, then keeps the first three.
A dot sends data in: `xs.삭님3`. The same operators work on numbers, matrices and keyed tables,
so Garo covers what you would write in NumPy or SQL: statistics, the math inside a neural
network, GROUP BY, rolling windows.

## What is here

- `lean/` is the reference interpreter, written in Lean 4. Lean compiles it to C. The same code
  builds the command line and the WebAssembly that the website runs, so there is one
  interpreter, not a separate web copy. Its fusion laws and its laws for folds and sorting are
  proved in Lean, with no step left unproved.
- `runtime/` replaces Lean's C++ runtime with a small one in plain C, so the interpreter builds
  for WebAssembly as well as natively. Zig compiles it.
- `documentation/` holds the spec (`spec.md`) and the record of its design decisions
  (`spec.decisions.md`).
- `tools/` holds the scripts that check the spec's tables against the interpreter.

## Build and run

You need the Lean toolchain ([elan](https://github.com/leanprover/elan)). `lean/lean-toolchain`
pins the version. The interpreter has no other dependencies. `check.sh` also runs a few Python
scripts, so the checks need Python 3.11 or later.

```sh
cd lean
lake build
.lake/build/bin/garo                               # the REPL
.lake/build/bin/garo eval '닫 [[1, 2], [3, 4]]'
./check.sh                                         # build, then every check
```

For the WebAssembly build, see `runtime/README.md` (needs Zig 0.17.1).

## Status

Garo is alpha. What works today is the expression layer: values, arrays, tables, all 258
operators, words and pipes. A sentence layer for longer programs and live views that update as
their data changes are still to come. Names and syllables may still change.

This repository is published from a larger private repository, one snapshot at a time, so its
history is a series of snapshots rather than individual commits.
