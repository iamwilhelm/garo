import Cli.Repl

/-
The REPL's terminal loop: raw mode, keys in, screens out.

NOTE: everything here is plumbing around the pure core in Cli/Repl.lean.
`stty` sets raw mode and reports the size (no library, and the size is read
again before each paint, so resizing just works). The screen is drawn with
ANSI escapes on the alternate screen, and clicks come from the terminal's SGR
mouse reporting, which iTerm2, Terminal.app, Ghostty and kitty all send. The
terminal is restored on every exit path, and the session's history is printed
to the normal screen afterward so it is not lost with the alternate screen.

When stdin is not a terminal, the REPL reads lines and prints each result, so
`garo repl < session.ky` runs a session as a script.
-/
namespace Cli

open Garo

/-- Run stty on the terminal; its output, or none when stdin is no terminal.
NOTE: a system that cannot run stty at all (no stty installed, or WebAssembly
under WASI, which starts no processes) has no terminal to drive either, so a
failure to spawn it is also none: the REPL then answers one line at a time. -/
def stty (args : Array String) : IO (Option String) := do
  try
    let child ← IO.Process.spawn { cmd := "stty", args, stdin := .inherit, stdout := .piped, stderr := .null }
    let out ← child.stdout.readToEnd
    let code ← child.wait
    pure (if code == 0 then some (trimSpace out) else none)
  catch _ => pure none

def termSize : IO (Nat × Nat) := do
  match (← stty #["size"]).map (·.splitOn " ") with
  -- A terminal with no size set (a bare pty) reports 0 0.
  | some [r, c] => pure (((c.toNat?.filter (· > 0)).getD 80), ((r.toNat?.filter (· > 0)).getD 24))
  | _ => pure (80, 24)

def esc (s : String) : String := "\x1b[" ++ s

def styleCode : Style → String
  | .plain => "" | .dim => esc "2m" | .bold => esc "1m" | .error => esc "31m" | .item => esc "7m"

def paint (scr : Screen) : String :=
  let rows := (List.range scr.rows.length).zip scr.rows |>.map fun (i, row) =>
    esc s!"{i + 1};1H" ++ String.join (row.map fun seg => styleCode seg.style ++ seg.text ++ esc "0m") ++ esc "K"
  esc "?25l" ++ String.join rows ++ esc s!"{scr.cursorRow + 1};{scr.cursorCol + 1}H" ++ esc "?25h"

/-- Read until the bytes make a key; none at the end of input. -/
partial def readKey (stdin : IO.FS.Stream) (buf : List UInt8) : IO (Option (Key × List UInt8)) := do
  match decode buf with
  | .key k rest => pure (some (k, rest))
  | .incomplete =>
    let bytes ← stdin.read 1
    if bytes.isEmpty then pure none else readKey stdin (buf ++ bytes.toList)

/-- The example tables' expressions, for the explainer's examples. They live
beside the binary's package: lean/.lake/build/bin/garo → lean/examples. -/
def loadExprs : IO (List String) := do
  try
    let app ← IO.appPath
    let some dir := app.parent >>= (·.parent) >>= (·.parent) >>= (·.parent) | return []
    let files ← (dir / "examples").readDir
    let mut exprs : List String := []
    for f in files do
      if f.path.extension == some "md" then
        let rows := parseExamples (← IO.FS.readFile f.path)
        exprs := exprs ++ (rows.filter fun r => r.status != "FIXTURE" && !isEnumDecl r.expr && !isFnStatement r.expr).map (·.expr)
    return exprs
  catch _ => return []

partial def loop (stdin : IO.FS.Stream) (stdout : IO.FS.Stream) (s : State) (pending : List UInt8)
    (hits : List Hit) : IO State := do
  -- A paste arrives as many keys at once: paint once they are all in.
  let hits ← if pending.isEmpty then do
      let (w, h) ← termSize
      let scr := render s w h
      stdout.putStr (paint scr)
      stdout.flush
      pure scr.hits
    else pure hits
  match ← readKey stdin pending with
  | none => pure s
  | some (k, rest) =>
    let s := step s hits k
    if s.quit then pure s else loop stdin stdout s rest hits

def transcript (s : State) : String :=
  String.join (s.history.toList.map fun e => s!"{promptText}{e.input}\n{e.output}\n")

/-- Without a terminal: one line in, one result out. -/
partial def lineLoop (stdin : IO.FS.Stream) (stdout : IO.FS.Stream) (env : Env) : IO UInt32 := do
  let line ← stdin.getLine
  if line.isEmpty then return 0
  let src := trimSpace line
  if src.isEmpty then return ← lineLoop stdin stdout env
  let (env, entry) := evalLine env src
  stdout.putStrLn entry.output
  lineLoop stdin stdout env

def runRepl : IO UInt32 := do
  let stdin ← IO.getStdin
  let stdout ← IO.getStdout
  let some saved ← stty #["-g"] | lineLoop stdin stdout {}
  let exprs ← loadExprs
  -- The terminal settings come back first and on their own: a failed write
  -- (a full or closed stdout) must not leave the terminal raw.
  let restore : IO Unit := do
    discard <| stty #[saved]
    try
      stdout.putStr (esc "?1000l" ++ esc "?1006l" ++ esc "?1049l")
      stdout.flush
    catch _ => pure ()
  let s ← try
      -- -isig: Ctrl-C arrives as a key, so it can clear the line instead of killing the session.
      discard <| stty #["-icanon", "-echo", "-isig", "-ixon", "min", "1", "time", "0"]
      stdout.putStr (esc "?1049h" ++ esc "?1000h" ++ esc "?1006h" ++ esc "2J")
      loop stdin stdout { exprs } [] []
    finally restore
  stdout.putStr (transcript s)
  pure 0

end Cli
