import Garo.Eval
import Garo.Examples
import Cli.Keys
import Cli.Explain

/-
The REPL's core: a session's state, one step per key, and the screen a state
draws. All three are pure, so the checks (Cli/Checks.lean) drive them with
keys and read the screen as text, with no terminal; Cli/Terminal.lean is the
thin loop that reads keys and paints screens.

The screen, top to bottom: the history of inputs and results, the input line,
the grapheme bar, and the explainer.
-/
namespace Cli

open Garo

structure Entry where
  input : String
  output : String
  ok : Bool
  deriving Repr, BEq, Inhabited

structure State where
  env : Env := {}
  history : Array Entry := #[]
  line : Line := {}
  /-- While ↑↓ browse the history: the entry shown, and the line that was
  being typed before browsing began. -/
  browsing : Option (Nat × Line) := none
  /-- The example tables' expressions, which the explainer draws examples from. -/
  exprs : List String := []
  /-- The example found for each syllable explained so far, or none. -/
  examples : List (Char × Option (String × String)) := []
  quit : Bool := false

/-! ### Running a line -/

def isValueName (s : String) : Bool :=
  match s.toList with
  | c :: rest => c.isLower && rest.all isIdentChar
  | [] => false

def resultOf (r : R Datum) : String × Bool :=
  match r with
  | .ok d => (d.render, true)
  | .error e => (e.render, false)

/-- One line in a session: an enum declaration, a function's definition
`Name = F` or signature `Name : type` (D129, D130), a binding `name := expr`
(as the example tables' FIXTURE rows write it), or an expression.
Declarations, definitions and bindings last for the rest of the session. -/
def evalLine (env : Env) (src : String) : Env × Entry :=
  let s := trimSpace src
  if isEnumDecl s then
    match env.declareEnum s with
    | .ok e =>
      let name := (e.enums.getLast?.map (·.name)).getD "the enum"
      (e, { input := s, output := s!"{name} declared", ok := true })
    | .error err => (env, { input := s, output := err.render, ok := false })
  else if isFnStatement s then
    match env.fnStatement s with
    | .ok e =>
      let what := match fnDefParts s with
        | some (n, _) => s!"{n} defined"
        | none => match sigParts s with
          | some (n, t) => s!"{n} : {t}"
          | none => "declared"
      (e, { input := s, output := what, ok := true })
    | .error err => (env, { input := s, output := err.render, ok := false })
  else
    -- Split at the first `:=` only: the expression may hold one, in a Text.
    let binding := match s.splitOn ":=" with
      | name :: rest@(_ :: _) =>
        if isValueName (trimSpace name) then some (trimSpace name, trimSpace (":=".intercalate rest)) else none
      | _ => none
    match binding with
    | some (name, rhs) =>
      match runIn env rhs with
      | .ok d => (env.bind name d, { input := s, output := s!"{name} = {d.render}", ok := true })
      | .error err => (env, { input := s, output := err.render, ok := false })
    | none =>
      let (out, ok) := resultOf (runIn env s)
      (env, { input := s, output := out, ok })

/-! ### Keys -/

def State.edit (s : State) (f : Line → Line) : State := { s with line := f s.line, browsing := none }
def State.move (s : State) (f : Line → Line) : State := { s with line := f s.line }

def State.submit (s : State) : State :=
  if trimSpace s.line.text == "" then s
  else
    let (env, entry) := evalLine s.env s.line.text
    { s with env, history := s.history.push entry, line := {}, browsing := none }

/-- ↑: the entry before the one shown, starting from the newest. -/
def State.older (s : State) : State :=
  let n := s.history.size
  if n == 0 then s else
  let (i, draft) := match s.browsing with
    | some (i, draft) => (i - 1, draft)
    | none => (n - 1, s.line)
  { s with line := Line.ofString (s.history[i]!.input), browsing := some (i, draft) }

/-- ↓: the entry after the one shown; past the newest, the line that was
being typed. -/
def State.newer (s : State) : State :=
  match s.browsing with
  | none => s
  | some (i, draft) =>
    if i + 1 < s.history.size then
      { s with line := Line.ofString (s.history[i + 1]!.input), browsing := some (i + 1, draft) }
    else { s with line := draft, browsing := none }

/-- Find the example for the syllable the explainer is about, once. -/
def State.withExample (s : State) : State :=
  match focusOf s.line with
  | some ch =>
    if !isHangulSyllable ch || s.examples.any (·.1 == ch) then s
    else { s with examples := (ch, exampleFor s.exprs ch.toString) :: s.examples }
  | none => s

/-- What a click can land on. -/
inductive Target where
  | jamo (item : BarItem)
  /-- An input in the history, which a click copies to the input line. -/
  | history (input : String)
  deriving Repr, BEq, Inhabited

/-- A clickable span of the screen: a row, and columns `start` to `stop`
(exclusive), 0-based. -/
structure Hit where
  row : Nat
  start : Nat
  stop : Nat
  target : Target
  deriving Repr, BEq, Inhabited

def State.click (s : State) (hits : List Hit) (col row : Nat) : State :=
  -- The terminal counts from 1.
  match hits.find? fun h => h.row + 1 == row && h.start < col && col ≤ h.stop with
  | some { target := .jamo item, .. } => s.edit (·.insertJamo item.role item.jamo)
  | some { target := .history input, .. } => s.edit fun _ => Line.ofString input
  | none => s

def step (s : State) (hits : List Hit) (k : Key) : State :=
  let s' := match k with
    | .char c => s.edit (·.typeChar c)
    | .enter => s.submit
    | .backspace => s.edit Line.backspace
    | .delete => s.edit Line.deleteAfter
    | .left | .ctrl 'b' => s.move Line.left
    | .right | .ctrl 'f' => s.move Line.right
    | .home | .ctrl 'a' => s.move Line.home
    | .end_ | .ctrl 'e' => s.move Line.end_
    | .up | .ctrl 'p' => s.older
    | .down | .ctrl 'n' => s.newer
    | .ctrl 'u' => s.edit Line.killBefore
    | .ctrl 'k' => s.edit Line.killAfter
    | .ctrl 'w' => s.edit Line.deleteWord
    | .ctrl 'c' => if s.line.chars.isEmpty then { s with quit := true } else s.edit fun _ => {}
    | .ctrl 'd' => if s.line.chars.isEmpty then { s with quit := true } else s.edit Line.deleteAfter
    | .click col row => s.click hits col row
    | _ => s
  s'.withExample

/-! ### The screen -/

inductive Style where
  | plain | dim | bold | error | item
  deriving Repr, BEq, Inhabited

structure Seg where
  style : Style
  text : String
  deriving Repr, BEq, Inhabited

abbrev Row := List Seg

structure Screen where
  rows : List Row
  cursorRow : Nat
  cursorCol : Nat
  hits : List Hit
  deriving Inhabited

def Row.text (r : Row) : String := String.join (r.map (·.text))
def Screen.text (s : Screen) : List String := s.rows.map Row.text

/-- The longest prefix of `cs` that fits in `w` columns. -/
def fitChars (w : Nat) (cs : List Char) : List Char := Id.run do
  let mut out : List Char := []
  let mut used := 0
  for c in cs do
    if used + charWidth c > w then break
    out := out ++ [c]
    used := used + charWidth c
  return out

/-- Cut a row to `w` columns. -/
def Row.fit (w : Nat) (r : Row) : Row := Id.run do
  let mut out : Row := []
  let mut left := w
  for seg in r do
    let cs := fitChars left seg.text.toList
    out := out ++ [{ seg with text := String.ofList cs }]
    left := left - widthOf cs
  return out

/-- Break text into lines of at most `w` columns, at spaces where it can. -/
def wrap (w : Nat) (text : String) : List String := Id.run do
  let w := max w 1
  let mut lines : List String := []
  for para in text.splitOn "\n" do
    let mut cur : List Char := []
    for word in para.splitOn " " do
      let mut word := word.toList
      let sep := if cur.isEmpty then 0 else 1
      if widthOf cur + sep + widthOf word ≤ w then
        cur := if cur.isEmpty then word else cur ++ [' '] ++ word
      else
        if !cur.isEmpty then lines := lines ++ [String.ofList cur]
        -- A word wider than a line is cut.
        while widthOf word > w do
          let piece := fitChars w word
          lines := lines ++ [String.ofList piece]
          word := word.drop (max piece.length 1)
        cur := word
    lines := lines ++ [String.ofList cur]
  return lines

def promptText : String := "› "

/-- The input line's visible characters and the cursor's column: when the
line is wider than the screen, it scrolls to keep the cursor in view. -/
def inputView (w : Nat) (l : Line) : List Char × Nat :=
  let avail := w - strWidth promptText - 1
  let before := l.chars.take l.cursor
  let start := (List.range (before.length + 1)).find? (fun i => widthOf (before.drop i) ≤ avail) |>.getD before.length
  let shown := fitChars avail (l.chars.drop start)
  (shown, strWidth promptText + widthOf (before.drop start))

def barLabel : Context → String
  | .start => "initial "
  | .initial _ => "vowel   "
  | .open_ _ => "final   "
  -- After a complete syllable, the initials start the word's next step.
  | .closed _ => "then    "
  | _ => ""

/-- The bar's rows and hits, starting at `row`. Items wrap onto a second row
on a narrow screen. -/
def barRows (w : Nat) (row : Nat) (ctx : Context) : List Row × List Hit := Id.run do
  let items := barItems ctx
  if items.isEmpty then return ([[{ style := .dim, text := barHint ctx }]], [])
  let label := barLabel ctx
  let mut rows : List Row := []
  let mut cur : Row := [{ style := .dim, text := label }]
  let mut col := strWidth label
  let mut hits : List Hit := []
  for item in items do
    let text := s!" {item.jamo} "
    let iw := strWidth text
    if col + iw > w && col > strWidth label then
      rows := rows ++ [cur]
      cur := [{ style := .dim, text := "".pushn ' ' (strWidth label) }]
      col := strWidth label
    hits := hits ++ [{ row := row + rows.length, start := col, stop := col + iw, target := .jamo item }]
    cur := cur ++ [{ style := .item, text }, { style := .plain, text := " " }]
    col := col + iw + 1
  return (rows ++ [cur], hits)

/-- The explainer: the Hangul in focus, and, when the bar offers the family
initials but the explainer is about an earlier syllable, the families' names. -/
def explainerLines (s : State) : List String :=
  match focusOf s.line with
  | some ch =>
    -- The run order goes second, under the syllable's gloss, so it stays in
    -- the explainer's fixed height.
    let lines := explainChar ch ((s.examples.lookup ch).join)
    (lines.take 1 ++ (runOrderLine s.line).toList ++ lines.drop 1) ++
      (if contextOf s.line.before == .start then [familiesLine] else [])
  | none => startLines

/-- The screen for a state, `w` columns by `h` rows. -/
def render (s : State) (w h : Nat) : Screen := Id.run do
  let w := max w 20
  let h := max h 8
  let rule : Row := [{ style := .dim, text := "".pushn '─' w }]
  -- The bottom block: rule, input, rule, bar, explainer.
  let ctx := contextOf s.line.before
  -- The explainer keeps one height, so the input line and the bar stay on
  -- the same rows as it changes: a click target never moves under the mouse.
  let explainHeight := min (h / 2) 10
  let explain := (explainerLines s).flatMap (wrap w) |>.take explainHeight
  let explain := explain ++ List.replicate (explainHeight - explain.length) ""
  let (shown, cursorCol) := inputView w s.line
  -- History fills the rows the bottom block leaves.
  -- The bar keeps one height too: the family initials' bar is the widest, and
  -- on a narrow screen it wraps, so its height is reserved for every bar.
  let barHeight := (barRows w 0 .start).1.length
  let bottom := 3 + barHeight + explain.length
  let historyRows := h - min h bottom
  -- History, newest at the bottom; each input row is clickable.
  let mut hist : List (Row × Option Target) := []
  for e in s.history.toList do
    hist := hist ++ [([{ style := .dim, text := promptText }, { style := .bold, text := e.input }], some (.history e.input))]
    for line in wrap w e.output do
      hist := hist ++ [([{ style := if e.ok then .plain else .error, text := line }], none)]
  let visible := hist.drop (hist.length - historyRows)
  let pad := historyRows - visible.length
  let mut rows : List Row := (List.replicate pad []) ++ visible.map (·.1)
  let mut hits : List Hit := []
  for (i, (r, t)) in (List.range visible.length).zip visible do
    if let some t := t then hits := hits ++ [{ row := pad + i, start := 0, stop := widthOf r.text.toList, target := t }]
  let inputRow := rows.length + 1
  rows := rows ++ [rule, [{ style := .dim, text := promptText }, { style := .plain, text := String.ofList shown }], rule]
  let (bar, barHits) := barRows w rows.length ctx
  let explainRows : List Row := ((List.range explain.length).zip explain).map fun (i, l) =>
    [{ style := if i == 0 then .bold else .plain, text := l }]
  rows := rows ++ bar ++ List.replicate (barHeight - bar.length) [] ++ explainRows
  return { rows := (rows.take h).map (Row.fit w), cursorRow := inputRow, cursorCol, hits := hits ++ barHits }

end Cli
