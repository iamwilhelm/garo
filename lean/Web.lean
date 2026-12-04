import Garo.Eval

/-
The C entry point for embedding the interpreter: the WebAssembly build in
../runtime calls `garo_eval` with a program's source text. Like Cli, this
library is built around Garo, and Garo never imports it.

NOTE: it imports Garo.Eval rather than Garo, so a build rooted here carries
the evaluator and none of the checks (examples, laws, cells, signatures).
The result keeps an error apart from a value as `Except`, so a host never has
to tell them apart by reading the text.
-/
open Garo

/-- Evaluate one program, as `garo eval` does: the rendered value, or the
rendered error. -/
@[export garo_eval]
def evalToText (src : String) : Except String String :=
  match run src with
  | .ok d => .ok d.render
  | .error e => .error e.render
