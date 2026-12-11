import Cli.Repl

/-
Checks of the REPL's core, run by `garo repl-check` (check.sh): scripted keys
and clicks go through `step`, and the claims are about the state and the
screen's text. No terminal is involved, which is why the core is pure.
-/
namespace Cli

open Garo

/-- Feed keys, rendering between them as the terminal loop does, so clicks
land on the hits of the screen they were made on. -/
def feed (keys : List Key) (s : State := {}) (w : Nat := 100) (h : Nat := 30) : State :=
  keys.foldl (fun s k => step s (render s w h).hits k) s

def typed (text : String) : List Key := text.toList.map Key.char

/-- Click the bar item for a jamo on the current screen. -/
def clickJamo (s : State) (j : Char) (w : Nat := 100) (h : Nat := 30) : State :=
  let scr := render s w h
  match scr.hits.find? (·.target == .jamo { jamo := j, role := (barItems (contextOf s.line.before)).find? (·.jamo == j) |>.map (·.role) |>.getD .initial }) with
  | some hit => step s scr.hits (.click (hit.start + 1) (hit.row + 1))
  | none => s

def screenText (s : State) (w : Nat := 100) (h : Nat := 30) : String := "\n".intercalate (render s w h).text

def bytes (s : String) : List UInt8 := s.toUTF8.toList

/-- The runs of letters and digits in a text. -/
def wordsOf (s : String) : List String :=
  let (done, cur) := s.toList.foldl (fun (acc : List String × List Char) ch =>
    if ch.isAlphanum then (acc.1, acc.2 ++ [ch])
    else if acc.2.isEmpty then acc else (acc.1 ++ [String.ofList acc.2], [])) ([], [])
  if cur.isEmpty then done else done ++ [String.ofList cur]

def checks : List (String × Bool) :=
  let ran := feed (typed "닫 [1, 2, 3]" ++ [.enter])
  let bound := feed (typed "x := [[1, 2], [3, 4]]" ++ [.enter] ++ typed "닫 x" ++ [.enter])
  let declared := feed (typed "enum Tier = `small | `large" ++ [.enter] ++ typed "Tier 1" ++ [.enter])
  let failed := feed (typed "닫 `a" ++ [.enter])
  let s0 : State := {}
  let s1 := clickJamo s0 'ㄷ'
  let s2 := clickJamo s1 'ㅏ'
  let s3 := clickJamo s2 'ㄷ'
  let jamoTyped := feed (typed "ㄷㅏㄷ")
  let back := feed [.backspace] s3
  let back2 := feed [.backspace, .backspace] s3
  let recalled := feed [.up] bound
  let recalledTwice := feed [.up, .up] bound
  let restored := feed (typed "draft" ++ [.up, .down]) bound
  let explained := screenText (feed (typed "닫"))
  let openExplained := screenText (feed (typed "다"))
  let lone := screenText (feed (typed "ㄷ"))
  let scr := render (feed (typed "닫 [1]")) 100 30
  let pasted := feed ((typed "1 + 1") ++ [.enter, .ctrl 'u']) {}
  let clickHistory := let s := ran; let scr := render s 100 30
    match scr.hits.find? (·.target == .history "닫 [1, 2, 3]") with
    | some h => step s scr.hits (.click 1 (h.row + 1))
    | none => s
  [ ("Enter runs the line and keeps input and result", ran.history.toList.map (·.output) == ["6"] && ran.line.chars.isEmpty),
    ("a binding lasts for later lines", bound.history.toList.map (·.output) == ["x = [[1, 2], [3, 4]]", "[3, 7]"]),
    ("an enum declaration lasts for later lines", declared.history.toList.map (·.output) == ["Tier declared", "`large"]),
    ("an error is kept as an error", failed.history.toList.map (·.ok) == [false]),
    ("at the start, the bar offers the 12 family initials",
      (barItems (contextOf s0.line.before)).map (·.jamo) == "ㄱㄴㄷㄹㅁㅂㅅㅇㅈㅊㅌㅎ".toList),
    ("clicking ㄷ inserts the lone initial", s1.line.text == "ㄷ"),
    ("after ㄷ the bar offers reduce's vowels", (barItems (contextOf s1.line.before)).map (·.jamo) == "ㅏㅐㅓㅔㅜㅡ".toList),
    ("clicking ㅏ joins it: 다", s2.line.text == "다"),
    ("after 다 the bar offers reduce's finals", (barItems (contextOf s2.line.before)).map (·.jamo) == "ㄱㄴㄷㄹㅁㅇ".toList),
    ("clicking the final ㄷ completes it: 닫", s3.line.text == "닫"),
    -- The word rules (D112): a glued syllable after a complete one is the
    -- word's next step, so the bar offers the initials again.
    ("after 닫 the bar offers the family initials, the word's next step",
      (barItems (contextOf s3.line.before)).map (·.jamo) == "ㄱㄴㄷㄹㅁㅂㅅㅇㅈㅊㅌㅎ".toList
      && (screenText s3).contains "then     ㄱ"),
    ("clicking an initial after 닫 starts the next step, glued", (clickJamo s3 'ㄷ').line.text == "닫ㄷ"),
    ("the explainer says a glued syllable runs after 닫",
      (screenText s3).contains "next: glue a syllable and the word runs 닫 first, then it"),
    ("typed lone jamo compose as clicks do", jamoTyped.line.text == "닫"),
    ("backspace takes the final off", back.line.text == "다"),
    ("then the vowel", back2.line.text == "ㄷ"),
    ("↑ recalls the newest input", recalled.line.text == "닫 x"),
    ("↑↑ the one before", recalledTwice.line.text == "x := [[1, 2], [3, 4]]"),
    ("↓ past the newest brings back the draft", restored.line.text == "draft"),
    ("the explainer glosses 닫 and names its parts", explained.contains "닫  sum of each row"
      && explained.contains "ㄷ reduce · ㅏ the last axis (each row) · ㄷ additive (sum)"),
    ("the explainer shows 닫's form, type and core term", explained.contains "use      `닫 x`"
      && explained.contains "core     " && explained.contains "arrays   " && explained.contains "table    "),
    ("while its arguments are typed, the syllable stays explained",
      (screenText (feed (typed "닏 5 [1, 2, 3, 4]"))).contains "닏  keep leading items while the running sum stays below p"),
    ("and the bar's family initials are named then", (screenText (feed (typed "닏 5 ["))).contains "families: ㄱ map"),
    ("after a syllable with a parameter, the bar asks for the parameter, glued in a word",
      (barItems (contextOf (feed (typed "닏")).line.before)).isEmpty
      && (screenText (feed (typed "닏"))).contains "닏 takes a parameter: glued (닏p) inside a word"),
    ("inside a word, the parameter hint never offers a spaced parameter",
      (screenText (feed (typed "깃님"))).contains "님 takes a parameter: glued (님p) inside a word; standing alone"
      && (screenText (feed (typed "깃님"))).contains "spaced (님 p) only when 님 stands alone, not inside a word"),
    ("a combine's hint names its parameter and two tables, not words",
      (screenText (feed (typed "잼"))).contains "잼 takes a parameter, then two inputs: 잼 p x y"
      && !(screenText (feed (typed "잼"))).contains "inside a word"),
    ("a generate's hint names its parameter, not words",
      (screenText (feed (typed "튿"))).contains "튿 takes a parameter: 튿 p"
      && !(screenText (feed (typed "튿"))).contains "inside a word"),
    ("after a two-input syllable, the bar offers an open syllable to take it as F",
      (barItems (contextOf (feed (typed "곧")).line.before)).length == 12
      && (screenText (feed (typed "곧"))).contains "glue an open syllable to make 곧 its F"
      && (evalLine {} "곧다 [1, 2]").2.output == "3"),
    ("after a lift syllable, the bar offers the same", (barItems (contextOf (feed (typed "+박")).line.before)).length == 12
      && (screenText (feed (typed "+박"))).contains "glue an open syllable to make 박 its F"),
    ("after a glued parameter, the bar offers the next step", (barItems (contextOf (feed (typed "긱0")).line.before)).length == 12),
    ("an open syllable tells a symbol operand from a whole word",
      -- Read the explainer's lines directly: the long line wraps on screen.
      (explainChar '다' none).any fun l => (l.splitOn "a symbol, block or group glued directly before 다 is F alone (+다)").length > 1
        && (l.splitOn "otherwise F is the whole word before 다").length > 1),
    ("the start screen teaches words and the pipe",
      (screenText {}).contains "glued syllables make a word that runs left to right"),
    ("an open syllable lists the finals that complete it", openExplained.contains "ㄷ sum" && openExplained.contains "ㅇ mean"),
    ("a lone initial lists its vowels", lone.contains "ㄷ  reduce" && lone.contains "ㅏ the last axis (each row)"),
    ("the cursor counts a syllable as two columns", scr.cursorCol == strWidth promptText + 2 + 4),
    ("Ctrl-U clears the line", pasted.line.chars.isEmpty && pasted.history.size == 1),
    ("clicking a history input copies it to the line", clickHistory.line.text == "닫 [1, 2, 3]"),
    ("the screen is exactly its height", (render bound 100 30).rows.length == 30),
    ("on a narrow screen, where the initials' bar wraps, the input line still stays put",
      (render s0 60 30).rows.length == 30 && (barRows 60 0 .start).1.length == 2 &&
      [s1, s2, s3, bound].all fun s => (render s 60 30).cursorRow == (render s0 60 30).cursorRow),
    ("a binding whose Text holds `:=` binds", (evalLine {} "t := \"a:=b\"").2.output == "t = \"a:=b\""),
    ("a supplementary CJK character is two columns", strWidth "𠀀" == 2),
    ("every gloss names F exactly when the syllable takes a function operand, and p exactly when it takes a parameter",
      Cells.minted.all fun c => match cellOf c with
        | .minted form =>
          let words := wordsOf (gloss c)
          words.contains "F" == form.operand && words.contains "p" == (form.params > 0)
        | .refused _ _ => true),
    ("the input line stays on one row whatever the explainer says",
      [s0, s1, s2, s3, bound].all fun s => (render s 100 30).cursorRow == (render s0 100 30).cursorRow),
    ("no row is wider than the screen", (render (feed (typed (String.ofList (List.replicate 300 '닫')))) 60 20).text.all
      fun r => strWidth r ≤ 60),
    -- The key decoder.
    ("a Hangul syllable's three bytes decode to it", decode (bytes "닫") == .key (.char '닫') []),
    ("a syllable's first two bytes are incomplete", decode ((bytes "닫").take 2) == .incomplete),
    ("arrows decode", decode (bytes "\x1b[A") == .key .up [] && decode (bytes "\x1b[D") == .key .left []),
    ("a half-arrived escape is incomplete", decode (bytes "\x1b[") == .incomplete && decode (bytes "\x1b") == .incomplete),
    ("an SGR left press decodes to a click", decode (bytes "\x1b[<0;12;30M") == .key (.click 12 30) []),
    ("an SGR release is ignored", decode (bytes "\x1b[<0;12;30m") == .key .ignored []),
    ("Delete decodes", decode (bytes "\x1b[3~") == .key .delete []),
    ("Enter and backspace decode", decode [13] == .key .enter [] && decode [127] == .key .backspace []),
    ("a key leaves the bytes after it", decode (bytes "ab") == .key (.char 'a') (bytes "b")),
    -- Running a line.
    ("a session line evaluates in the session's env",
      (evalLine (evalLine {} "y := 5").1 "y + 1").2.output == "6"),
    ("`:=` with no value name on its left is an expression, not a binding",
      !(evalLine {} "Tier := 3").2.ok),
    -- Defining functions (D129, D130).
    ("a function definition lasts for later lines",
      let (env, def_) := evalLine {} "Size = {듣 x}'1"
      def_.output == "Size defined" && (evalLine env "Size [[30, 20, 10], [50, 40, 25]]").2.output == "[60, 115]"),
    ("a signature declares the item, and a later definition follows it",
      let env := (evalLine (evalLine {} "Size : [1] Float → Float").1 "Size = {듣 x}").1
      (evalLine env "Size [[30, 20, 10], [50, 40, 25]]").2.output == "[60, 115]"),
    ("a signature that disagrees with the rank mark is refused, and leaves the session as it was",
      let env := (evalLine {} "Size = {듣 x}'1").1
      let (env', sig) := evalLine env "Size : [2] Float → Float"
      !sig.ok && (evalLine env' "Size [1, 2]").2.output == "3"),
    ("a comparison is an expression, not a definition", (evalLine {} "1 = 1").2.output == "true"),
    -- The run-order hint (D112): a glued word runs left to right.
    ("a glued word shows the order its steps run in",
      (screenText (feed (typed "긎닫가 m"))).contains "this word runs left to right: 긎 → 닫 → 가"),
    ("a parameter stays with its step, and a symbol operand starts one",
      (screenText (feed (typed "긱0+다 m"))).contains "긱0 → +다"),
    ("a bracketed parameter is one step", runSteps "망[2, 2]닫".toList == ["망[2, 2]", "닫"]),
    ("a decimal parameter is one step", runSteps "긷0.5깃".toList == ["긷0.5", "깃"]),
    ("a pipe shows its data first", (screenText (feed (typed "xs.산.님3"))).contains "xs → 산 → 님3"),
    ("spaced syllables are not a word, so there is no run order",
      !(screenText (feed (typed "닫 닥 m"))).contains "runs left to right"),
    ("a glued word evaluates left to right in a session",
      (evalLine {} "닫닥 [[1, -2], [-3, 4]]").2.output == "1"
      && (evalLine {} "닫 닥 [[1, -2], [-3, 4]]").2.output == "5") ]

def runChecks : IO UInt32 := do
  let mut failed := 0
  for (name, ok) in checks do
    unless ok do
      failed := failed + 1
      IO.println s!"FAIL repl: {name}"
  IO.println s!"repl: {checks.length} checks, {checks.length - failed} pass, {failed} fail"
  pure (if failed == 0 then 0 else 1)

end Cli
