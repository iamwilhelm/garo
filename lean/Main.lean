import Garo
import Cli

/-
Command line for the Garo reference interpreter. The core is the Garo
library; the command line (this file and the Cli library) is built around it,
and Garo never imports Cli.

  garo                      start the REPL (the same as garo repl)
  garo repl                 start the REPL: history, input, a clickable bar of
                            the jamo that can come next, and an explainer for
                            the syllable at the cursor; with stdin not a
                            terminal, it runs one line at a time
  garo eval '<expr>'        evaluate one expression
  garo examples <file.md>   check an example table
  garo laws                 run the randomized law checks
  garo decode-all           print the decoder's verdict on every Hangul syllable
  garo sums                 print generated Float sums, for tools/check-sums.py
  garo cells                print every minted cell's core term, the duplicates,
                            and the finals whose term changes with the vowel;
                            exit 1 on a duplicate
  garo types                run every minted cell against the static type rule
  garo signatures           print the §18 index: each minted cell's form,
                            parameter and type, probed from the rule
  garo repl-check           run the REPL core's checks (keys, clicks, screen)
  garo runtime-check        print big-number and string results, which check.sh
                            compares between builds that link different runtimes
-/
open Garo

def usage : String :=
  "usage: garo [repl] | garo eval '<expr>' | garo examples <file.md>... | garo laws | garo decode-all | garo sums"

def main (args : List String) : IO UInt32 := do
  match args with
  | [] | ["repl"] => Cli.runRepl
  | ["repl-check"] => Cli.runChecks
  | ["runtime-check"] => Cli.runRuntimeCheck
  | ["eval", src] =>
    match run src with
    | .ok v => IO.println v.render; pure 0
    | .error e => IO.println e.render; pure 1
  | "examples" :: paths@(_ :: _) => do
    let mut status := 0
    for path in paths do
      if (← runExamples path) != 0 then status := 1
    pure status
  | ["laws"] => runLaws
  | ["decode-all"] =>
    for line in decodeAllLines do IO.println line
    pure 0
  | ["sums"] =>
    for line in sumCheckLines do IO.println line
    pure 0
  | ["types"] =>
    let r := Types.sweep
    for line in r.bad do IO.println s!"FAIL type: {line}"
    IO.println s!"{if r.bad.isEmpty then "PASS" else "FAIL"} every minted cell's result has the type its rule gives ({r.checked} cases, {r.bad.length} disagree; {r.unknown} depend on a function operand's type; {r.staticOnly} static errors no evaluation sees; {r.dataFirst} rejected programs stop on a data failure first)"
    pure (if r.bad.isEmpty then 0 else 1)
  | ["signatures"] =>
    for line in Signatures.lines do IO.println line
    pure 0
  | ["schemas"] =>
    let (checked, bad) := Schema.sweep
    for line in bad do IO.println s!"FAIL schema: {line}"
    if bad.isEmpty then IO.println s!"PASS D64 every minted cell's table result conforms to the schema its rule gives without the data ({checked} cases)"
    pure (if bad.isEmpty then 0 else 1)
  | ["cells"] =>
    for line in Cells.report do IO.println line
    pure (if Cells.duplicates.isEmpty then 0 else 1)
  | ["quotients"] =>
    for line in quotientCheckLines do IO.println line
    pure 0
  | _ => IO.eprintln usage; pure 2
