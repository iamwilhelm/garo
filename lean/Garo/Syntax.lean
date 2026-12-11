import Garo.Families

/-
Lexer and parser for the expression layer.

NOTE: §12 (lexing) and §13 (parsing) are still TODO in the spec, so every
rule here comes from a sentence elsewhere, cited inline:
  - §14.2: right-to-left, no precedence; a syllable operator consumes
    everything to its right; `A + B × C = A + (B × C)`.
  - §3.3 / D14: a function operand is glued to the left of an open syllable:
    `+다`, `{x × y}다`, `(-~)다`. Spaced, it does not form.
  - §3.3 arity patterns: value parameters follow the syllable, then the data
    (`깊 0 data`, `곧 A B`); value-binding binds tightest.
  - §2.1: `[1, 2]` and `[[1, 2], [3, 4]]` are array literals.
  - §7.8: `{…}` is an anonymous function with arguments x and y.
  - §4.3, D131: `f~` is f with its two arguments swapped, and `f|` is f with its one
    argument on both sides.
Two literals are interpreter syntax, not spec (D45): a negative number is `-`
glued to a digit where a value is expected (the spec writes `-∞` in §3.3's
merge example), and `` `none `` writes an absent element, which programs
cannot write (absence arises from lookups and guarded declarations) but the
examples need.

The grammar, in the order the parser tries it:

    expr  := [fn] SYLLABLE param* data+   a syllable; fn glued on when it is open
           | fn expr                      a function applied to everything on its right
           | term [fn expr]               a value, then a dyadic function and its right side
    fn    := (PRIM | block | '(' fn ')') ('~' | '|' | rank)*
    term  := number | true | false | `sym | `none | name | '[' items ']' | '(' expr ')'

Math symbols, blocks and parenthesized functions are functions by their form,
and everything else is a value (D20: a token's role is visible in its form).
-/
namespace Garo

inductive TokK where
  | int (v : Int)
  | float (v : Float)
  | inf (neg : Bool)
  | bool (b : Bool)
  | none_
  | sym (s : String)
  | text (s : String)
  | lbrack | rbrack | comma | lparen | rparen | lbrace | rbrace | tilde | colon | dot | atSign
  /-- `|`, self (§4.3, D131): `F|` gives F's one argument to both sides. -/
  | bar
  /-- `<<`, math-order composition (§4.7). -/
  | mathOf
  /-- `⇒`, between a pattern or parameters and a body (§7.8, D24). -/
  | arrow
  /-- `?`, Try (§17.6, D42). -/
  | question
  /-- `'`, a function's rank mark (D129): `F'1`, `F'(1, 0)`. -/
  | rankMark
  | prim (p : Prim)
  | syl (ch : Char)
  | ident (s : String)
  deriving Repr, Inhabited

structure Tok where
  k : TokK
  start : Nat
  stop : Nat
  deriving Repr, Inhabited

def digitsToNat (ds : List Char) : Nat :=
  ds.foldl (fun n d => n * 10 + (d.toNat - '0'.toNat)) 0

/-- Read a number at the head of `cs`: (token, chars consumed). A `.` is a
decimal point only between digits (§4.2's lexer note: `.` before Hangul or
`(` is the dot operator). -/
def readNumber (neg : Bool) (cs : List Char) : TokK × Nat :=
  let ip := cs.takeWhile Char.isDigit
  let rest := cs.drop ip.length
  match rest with
  | '.' :: d :: _ =>
    if d.isDigit then
      let fp := (rest.drop 1).takeWhile Char.isDigit
      let m := digitsToNat (ip ++ fp)
      let f := Float.ofScientific m true fp.length
      (.float (if neg then -f else f), ip.length + 1 + fp.length)
    else
      let n : Int := digitsToNat ip
      (.int (if neg then -n else n), ip.length)
  | _ =>
    let n : Int := digitsToNat ip
    (.int (if neg then -n else n), ip.length)

def isIdentChar (c : Char) : Bool := c.isAlphanum || c == '_'

partial def lexAux (cs : List Char) (pos : Nat) (acc : Array Tok) : R (Array Tok) :=
  let push (k : TokK) (n : Nat) (rest : List Char) :=
    lexAux rest (pos + n) (acc.push { k, start := pos, stop := pos + n })
  match cs with
  | [] => pure acc
  | c :: rest =>
    if c == ' ' || c == '\t' || c == '\n' || c == '\r' then lexAux rest (pos + 1) acc
    else if c.isDigit then
      let (k, n) := readNumber false cs
      push k n (cs.drop n)
    else if c == '∞' then push (.inf false) 1 rest
    else if c == '"' then
      -- A text literal, up to the next quote (§5.1); no escapes yet.
      let body := rest.takeWhile (· != '"')
      if body.length == rest.length then fail .syntaxErr "a text literal needs its closing \""
      else push (.text (String.ofList body)) (body.length + 2) (rest.drop (body.length + 1))
    else if c == '`' then
      let word := rest.takeWhile isIdentChar
      if word.isEmpty then fail .syntaxErr "a backtick must start a symbol: `north"
      else if String.ofList word == "none" then push .none_ (1 + word.length) (rest.drop word.length)
      else push (.sym (String.ofList word)) (1 + word.length) (rest.drop word.length)
    else if c.isAlpha || c == '_' then
      let word := cs.takeWhile isIdentChar
      let s := String.ofList word
      let k : TokK :=
        if s == "true" then .bool true else if s == "false" then .bool false else .ident s
      push k word.length (cs.drop word.length)
    else if isHangulSyllable c then push (.syl c) 1 rest
    else
      match c with
      | '[' => push .lbrack 1 rest
      | ']' => push .rbrack 1 rest
      | ',' => push .comma 1 rest
      | '(' => push .lparen 1 rest
      | ')' => push .rparen 1 rest
      | '{' => push .lbrace 1 rest
      | '}' => push .rbrace 1 rest
      | '~' => push .tilde 1 rest
      | '|' => push .bar 1 rest
      | ':' => push .colon 1 rest
      | '<' =>
        if rest.head? == some '<' then push .mathOf 2 (rest.drop 1)
        else push (.prim .lt) 1 rest
      | '@' => push .atSign 1 rest
      | '⇒' => push .arrow 1 rest
      | '?' => push .question 1 rest
      | '\'' => push .rankMark 1 rest
      | '.' => push .dot 1 rest
      | _ =>
        match Prim.ofChar c with
        | some p => push (.prim p) 1 rest
        | none => fail .syntaxErr s!"unexpected character '{c}'"

def lex (s : String) : R (Array Tok) := lexAux s.toList 0 #[]

/-! ### Syntax tree -/

inductive Expr where
  | lit (s : Scalar)
  | arr (items : List Expr)
  | var (name : String)
  /-- A primitive math symbol used as a function. -/
  | prim (p : Prim)
  /-- `{…}`, with arguments x and y (§7.8). -/
  | block (body : Expr)
  /-- `f~` (§4.3, D131): x f~ y is y f x. It takes two arguments. -/
  | swap (f : Expr)
  /-- `f|` (§4.3, D131): f| x is x f x. It takes one argument. -/
  | self (f : Expr)
  /-- `F @ G` (§4.4, over): G on each argument, then F. -/
  | over (f g : Expr)
  /-- `F.G` (§4.2, D19, "then"): F, then G. -/
  | compose (f g : Expr)
  /-- `(F G)` atop and `(F G H)` fork (§4.3, BQN's trains). -/
  | train (fs : List Expr)
  /-- A syllable with its operand and parameters but not its data, used as a
  function: `(깊 0)`, `(+고)` (D58). -/
  | partialSyl (c : Coord) (operand : Option Expr) (params : List Expr)
  | monadic (f : Expr) (x : Expr)
  | dyadic (f : Expr) (l r : Expr)
  /-- A syllable: its glued operand (open syllables only), value parameters, data. -/
  | app (c : Coord) (operand : Option Expr) (params : List Expr) (data : List Expr)
  /-- `Table {a: [1, 2], b: [3, 4]}` (§2.2). -/
  | table (cols : List (String × Expr))
  /-- A capitalized name, which is function-class (D20): `Date`, `Days`, an
  enum's decoder. -/
  | named (name : String)
  /-- `Record {a: 1, b: [2, 3]}`: one row (§2.2, D69). -/
  | record (fields : List (String × Expr))
  /-- `{price ⇒ price × 1.1}`, `{a, b ⇒ a + b}`: named parameters (§7.8). -/
  | lambda (params : List String) (body : Expr)
  /-- A keyed-arm literal (§4.8, D23, D24): arms `` `k ⇒ body `` (with a name
  after the key, `` `ok v ⇒ body ``, binding the value the key carries), and at
  most one else arm, `name ⇒ body`, which binds the unmatched key. -/
  | keyed (arms : List (String × Option String × Expr)) (other : Option (String × Expr))
  /-- `?F`, Try (§17.6): F's value as `` `ok v ``, or its error as `` `err kind ``. -/
  | tryF (f : Expr)
  /-- `F'k`, F taking pieces of rank k (D129): one rank for every argument, or
  one per argument, `F'(1, 0)`. -/
  | ranked (f : Expr) (ranks : List Nat)
  /-- `t.a`: a table's column, or a record's field (§4.2). -/
  | field (e : Expr) (name : String)
  /-- `x[i]`: positions pick items; a partition makes value groups (§6.7). -/
  | index (e : Expr) (i : Expr)
  deriving Inhabited

def TokK.isCloser : TokK → Bool
  | .rbrack | .rparen | .rbrace | .comma | .colon | .arrow => true
  | _ => false

/-- Is this expression a function by its form (D20)? An arm whose body is one
is a function arm; any other body is a value arm (§7.8). -/
def Expr.isFunctionForm : Expr → Bool
  | .prim _ | .block _ | .lambda .. | .keyed .. | .named _ | .swap _ | .self _ | .over .. | .compose ..
  | .train _ | .partialSyl .. | .tryF _ | .ranked .. => true
  | _ => false

/-- Does the expression use x, y or z outside any braces of its own? An arm
body that does is rejected (§7.8): it would read as a value arm and a
constant-function arm at once. Braces own their implicit arguments, so the
search stops at them. -/
partial def Expr.usesImplicit (bound : List String) : Expr → Bool
  | .var n => (n == "x" || n == "y" || n == "z") && !bound.contains n
  | .block _ | .lambda .. | .keyed .. | .lit _ | .prim _ | .named _ => false
  | .arr items => items.any (·.usesImplicit bound)
  | .monadic f x => f.usesImplicit bound || x.usesImplicit bound
  | .dyadic f l r => f.usesImplicit bound || l.usesImplicit bound || r.usesImplicit bound
  | .app _ op ps data =>
    (op.map (·.usesImplicit bound)).getD false || (ps ++ data).any (·.usesImplicit bound)
  | .swap f | .self f | .tryF f | .ranked f _ => f.usesImplicit bound
  | .over f g | .compose f g => f.usesImplicit bound || g.usesImplicit bound
  | .train fs => fs.any (·.usesImplicit bound)
  | .partialSyl _ op ps => (op.map (·.usesImplicit bound)).getD false || ps.any (·.usesImplicit bound)
  | .table cs | .record cs => cs.any (·.2.usesImplicit bound)
  | .field e _ => e.usesImplicit bound
  | .index e i => e.usesImplicit bound || i.usesImplicit bound

/-- Is there a `⇒` at the top level of the braces opened before i? -/
def arrowInBraces (ts : Array Tok) (i : Nat) : Bool := Id.run do
  let mut depth := 0
  let mut j := i
  while j < ts.size do
    match ts[j]!.k with
    | .lbrace | .lparen | .lbrack => depth := depth + 1
    | .rbrace | .rparen | .rbrack =>
      if depth == 0 then return false
      depth := depth - 1
    | .arrow => if depth == 0 then return true
    | _ => pure ()
    j := j + 1
  return false

def adjacent (a b : Tok) : Bool := a.stop == b.start

/-- A capitalized identifier other than the literal keywords (D20). -/
def isFunctionName (s : String) : Bool :=
  (s.toList.head?.map Char.isUpper).getD false && s != "Table" && s != "Record"

/-- `-` glued to a number, read where a value is expected, is a negative
literal (D45.10). After a value the same tokens are a subtraction (`5 -1` is
4), so the parser decides by position, not the lexer. -/
def negativeLiteral (ts : Array Tok) (i : Nat) : Option (Scalar × Nat) :=
  match ts[i]?, ts[i + 1]? with
  | some m, some n =>
    if m.k matches .prim .sub && adjacent m n then
      match n.k with
      | .int v => some (.int (-v), i + 2)
      | .float v => some (.float (-v), i + 2)
      | .inf _ => some (.float (-floatInf), i + 2)
      | _ => none
    else none
  | _, _ => none

def tokAt (ts : Array Tok) (i : Nat) : Option TokK := ts[i]?.map (·.k)

/-- Is token j a syllable glued to the token before it? -/
def gluedSyllable (ts : Array Tok) (j : Nat) : Option Char :=
  match ts[j]?, ts[j - 1]? with
  | some u, some t =>
    match u.k with
    | .syl ch => if j > 0 && adjacent t u then some ch else none
    | _ => none
  | _, _ => none

def expect (ts : Array Tok) (j : Nat) (want : TokK → Bool) (what : String) : R Unit :=
  match tokAt ts j with
  | some k => if want k then pure () else fail .syntaxErr s!"expected {what}"
  | none => fail .syntaxErr s!"expected {what}, found the end of the input"

mutual

partial def parseExpr (ts : Array Tok) (i : Nat) : R (Expr × Nat) := do
  let some t := tokAt ts i | fail .syntaxErr "expected an expression, found the end of the input"
  if t.isCloser then fail .syntaxErr "expected an expression"
  -- Glued steps at the start make one function, a word, applied to everything
  -- on its right (D112): `닫닥 m` is 닥 (닫 m), `긱0.깃.닫 m` and `닫거 m` too.
  if let some (f, j) ← wordAt ts i then
    let (f, j) ← combinators ts f j
    return ← match tokAt ts j with
      | none => pure (f, j)
      | some k =>
        if k.isCloser then pure (f, j)
        else do
          let (x, k) ← parseExpr ts j
          pure (.monadic f x, k)
  if let .syl ch := t then
    return ← parseSyllable ts i ch none
  if (negativeLiteral ts i).isSome then
    let (lhs, j) ← parseTerm ts i
    return ← parseRest ts lhs j
  match ← parseFn ts i with
  | some (f, j) =>
    if let some ch := gluedSyllable ts j then return ← parseSyllable ts j ch (some f)
    match tokAt ts j with
    | none => pure (f, j)
    | some k =>
      if k.isCloser then pure (f, j)
      else
        let (x, k) ← parseExpr ts j
        pure (.monadic f x, k)
  | none =>
    let (lhs, j) ← parseTerm ts i
    parseRest ts lhs j

/-- After a value: the end, or a dyadic function and its right side (§14.2). -/
partial def parseRest (ts : Array Tok) (lhs : Expr) (j : Nat) : R (Expr × Nat) := do
  let some t := tokAt ts j | pure (lhs, j)
  if t.isCloser then return (lhs, j)
  match ← parseFn ts j with
  | some (f, k) =>
    let (r, m) ← parseExpr ts k
    pure (.dyadic f lhs r, m)
  | none =>
    -- `'` marks a function's rank, so a value takes none, and a name never ends
    -- in a prime (D129.6).
    if t matches .rankMark then
      fail .syntaxErr "' marks a function's rank (F'1): a value takes no rank mark, and a name has no prime, so write x2, not x' (D129)"
    fail .syntaxErr "two values side by side: Garo has no stranding, so write arrays as [a, b]"

/-- A function term, if one starts at i; `none` means a value starts here.
At the start of an expression a syllable is an application, not a function
term; inside parentheses, or after `@` and `.`, it can be one (parseAtom). -/
partial def parseFn (ts : Array Tok) (i : Nat) : R (Option (Expr × Nat)) := do
  match ← parseAtom ts i false with
  | none => pure none
  | some (f, j) => some <$> combinators ts f j

/-- A function atom: a primitive, a block, a parenthesized group of functions,
or (when `syllables`) a syllable with its operand and parameters, its data
left for the call (D58). Any `~`, `|` or rank mark glued after it modifies it. -/
partial def parseAtom (ts : Array Tok) (i : Nat) (syllables : Bool) : R (Option (Expr × Nat)) := do
  let base ← match tokAt ts i with
    | some (.prim p) => pure (some (Expr.prim p, i + 1))
    | some .lbrace =>
      if arrowInBraces ts (i + 1) then some <$> parseArrowBraces ts (i + 1)
      else
        let (body, j) ← parseExpr ts (i + 1)
        expect ts j (· matches .rbrace) "} to close the block"
        pure (some (Expr.block body, j + 1))
    | some .question =>
      -- `?` modifies the function atom after it, as `~` and `|` do the one before.
      match ← parseAtom ts (i + 1) true with
      | some (f, j) => pure (some (Expr.tryF f, j))
      | none => fail .syntaxErr "? needs a function after it: ?F (§17.6)"
    | some .lparen => parseGroup ts (i + 1)
    | some (.syl ch) => if syllables then parsePartial ts i ch none else pure none
    | some (.ident s) =>
      -- A capitalized name is a function (D20); Table and Record open literals.
      if isFunctionName s then pure (some (Expr.named s, i + 1)) else pure none
    | _ => pure none
  match base with
  | none => pure none
  | some (f, j) =>
    let (f, j) ← marks ts f j
    -- A syllable whose parameter is spaced is no word, here as at the start of
    -- a line (D112): `(님 2산)` is the atop of 님 2 and 산, as `님 2산 x` is
    -- 님 2 (산 x).
    if syllables && !paramSpaced ts i then
      let (g, k, _) ← wordRest ts f j 0
      return some (g, k)
    pure (some (f, j))

/-- A syllable's step at the start of a word: a complete syllable that takes
data, with its parameter glued to it. `none` when the syllable is open, takes
no data (a generate syllable is a value), or has its parameter spaced: then it
is no word step and the ordinary parse reads it. -/
partial def firstSyllableStep (ts : Array Tok) (i : Nat) (ch : Char) : R (Option (Expr × Nat)) := do
  let some c := decode ch | return none
  let .minted form := cellOf c | return none
  if form.operand || form.data == 0 then return none
  if form.params == 0 then return some (.partialSyl c none [], i + 1)
  let glued := match ts[i]?, ts[i + 1]? with
    | some a, some b => adjacent a b
    | _, _ => false
  if !glued then return none
  let (p, k) ← parseTerm ts (i + 1) false
  return some (.partialSyl c none [p], k)

/-- A step glued inside a word, after the first: a complete syllable, its
parameter glued to it. A spaced parameter inside a word is an error, not a
quiet reading either way: `깃님 3` could mean either order (D112). -/
partial def innerSyllableStep (ts : Array Tok) (i : Nat) (ch : Char) : R (Option (Expr × Nat)) := do
  let some c := decode ch | return none
  let .minted form := cellOf c | return none
  if form.operand || form.data == 0 then return none
  if form.params == 0 then return some (.partialSyl c none [], i + 1)
  let glued := match ts[i]?, ts[i + 1]? with
    | some a, some b => adjacent a b
    | _, _ => false
  if !glued then
    fail .syntaxErr s!"{ch} is inside a word, so its parameter is glued to it: {ch}p, or put a space before {ch} to apply it instead (D112)"
  let (p, k) ← parseTerm ts (i + 1) false
  return some (.partialSyl c none [p], k)

/-- Is the token at i a syllable that takes a parameter, with the parameter
spaced from it? Such a syllable is no word step (D112). -/
partial def paramSpaced (ts : Array Tok) (i : Nat) : Bool :=
  match tokAt ts i with
  | some (.syl ch) =>
    match decode ch with
    | some c => match cellOf c with
      | .minted form =>
        form.params > 0 && !(match ts[i]?, ts[i + 1]? with
          | some a, some b => adjacent a b
          | _, _ => false)
      | .refused _ _ => false
    | none => false
  | _ => false

/-- Is the syllable at j open (it takes a function operand)? -/
partial def openAt (ts : Array Tok) (j : Nat) : Bool :=
  match tokAt ts j with
  | some (.syl ch) =>
    match decode ch with
    | some c => match cellOf c with
      | .minted form => form.operand
      | .refused _ _ => false
    | none => false
  | _ => false

/-- The rest of a word after its steps so far, f (D112). Glue continues it,
and its steps run left to right, each acting on everything before it:

- a glued complete syllable runs after the word: `닫닥` is sum, then max;
- a glued open syllable takes the whole word as its operand: `닫닥가` is
  (sum, then max) for each row, and `맛.닫가` is (맛.닫)가;
- a glued dot brings in the next function (D19's "then"): `긱0.깃.닫`;
- a symbol, block, group or name glued to an open syllable is that
  syllable's whole operand, a step of its own: `긱0+다` is clamp, then
  reduce by +. A bare math symbol is no step (it takes two arguments), so
  a complete syllable glued after one ends the word: `(닫÷담)` is a fork.

Returns how many steps the glue added, so the start of an expression can
tell a word from a single syllable. -/
partial def wordRest (ts : Array Tok) (f : Expr) (j : Nat) (added : Nat) : R (Expr × Nat × Nat) := do
  let glued := match ts[j]?, ts[j - 1]? with
    | some u, some t => j > 0 && adjacent t u
    | _, _ => false
  if !glued then return (f, j, added)
  let bareSymbol := f matches .prim _
  match tokAt ts j with
  | some (.syl ch) =>
    if openAt ts j then
      match ← parsePartial ts j ch (some f) with
      | some (g, k) =>
        let (g, k) ← marks ts g k
        wordRest ts g k (added + 1)
      | none => return (f, j, added)
    else
      if bareSymbol then return (f, j, added)
      match ← innerSyllableStep ts j ch with
      | some (g, k) =>
        let (g, k) ← marks ts g k
        wordRest ts (.compose f g) k (added + 1)
      | none => return (f, j, added)
  | some .dot =>
    -- After a dot, a syllable is the next step, and so is any function; one
    -- glued to an open syllable is that syllable's whole operand (`깃.+다` is
    -- negate, then reduce by +), and a bare symbol alone is no step.
    let next : Option (Expr × Nat) ← match tokAt ts (j + 1) with
      | some (.syl ch) =>
        if openAt ts (j + 1) then pure none
        else do
          match ← innerSyllableStep ts (j + 1) ch with
          | some (g, k) => pure (some (← marks ts g k))
          | none => pure none
      | some (.ident n) => if isFunctionName n then operandStep ts (j + 1) true else pure none
      | some _ => operandStep ts (j + 1) true
      | none => pure none
    match next with
    | some (g, k) => wordRest ts (.compose f g) k (added + 1)
    | none => return (f, j, added)
  | some .lbrace | some .lparen | some (.prim _) | some .question | some (.ident _) =>
    -- Glued with no dot, a function joins the word only as an open syllable's
    -- operand: `긱0+다`. Anything else ends the word (`닫(…)` is data).
    match ← operandStep ts j false with
    | some (g, k) => wordRest ts (.compose f g) k (added + 1)
    | none => return (f, j, added)
  | _ => return (f, j, added)

/-- A function atom at j as a word step: glued to an open syllable it is that
syllable's whole operand, and the formed function is the step. Without one,
the atom alone is the step when `alone` (after a dot), unless it is a bare
math symbol, which takes two arguments and so is never a step. -/
partial def operandStep (ts : Array Tok) (j : Nat) (alone : Bool) : R (Option (Expr × Nat)) := do
  match ← parseAtom ts j false with
  | some (g, k) =>
    match gluedSyllable ts k with
    | some ch =>
      if openAt ts k then
        match ← parsePartial ts k ch (some g) with
        | some (h, m) => return some (← marks ts h m)
        | none => return none
      else return if alone && !(g matches .prim _) then some (g, k) else none
    | none => return if alone && !(g matches .prim _) then some (g, k) else none
  | none => return none

/-- A word at the start of an expression: two or more glued steps, or a
formation chain (D112). `none` for a single step, which the ordinary parse
reads unchanged: `긱0 data`, `+다 data`, `{x}가 data`. -/
partial def wordAt (ts : Array Tok) (i : Nat) : R (Option (Expr × Nat)) := do
  let first : Option (Expr × Nat) ← match tokAt ts i with
    | some (.syl ch) => firstSyllableStep ts i ch
    | some .lbrace | some .lparen | some (.prim _) | some .question | some (.ident _) =>
      match ← parseAtom ts i false with
      | some (g, k) =>
        match gluedSyllable ts k with
        | some ch => if openAt ts k then parsePartial ts k ch (some g) else pure none
        | none => pure none
      | none => pure none
    | _ => pure none
  let some (f, j) := first | return none
  -- A `~` or `|` after the first step modifies it (§4.3), and makes it a function
  -- here as inside parentheses: `굳|깃 x`, and `굳| x` as `(굳|) x`.
  let (f, j') ← marks ts f j
  let (g, k, added) ← wordRest ts f j' 0
  if added == 0 && j' == j then return none
  return some (g, k)

/-- Braces with a `⇒` (§7.8, D24): a Sym before any ⇒ makes a keyed-arm
literal; identifiers alone, a parameter list. Arms are unordered, a key
appears once, and there is at most one else arm (D23.5). -/
partial def parseArrowBraces (ts : Array Tok) (i : Nat) : R (Expr × Nat) := do
  let mut params : List String := []
  let mut arms : List (String × Option String × Expr) := []
  let mut other : Option (String × Expr) := none
  let mut j := i
  let body (bound : List String) (k : Nat) : R (Expr × Nat) := do
    let (e, k) ← parseExpr ts k
    if e.usesImplicit bound then
      fail .syntaxErr "an arm's body uses x outside braces: write {…} for a function arm, or name the value with ⇒ (§7.8)"
    pure (e, k)
  repeat
    let key : Option String := match tokAt ts j with
      | some (.sym s) => some s
      | some .none_ => some "none"
      | _ => none
    match key, tokAt ts j with
    | some k, _ =>
      if (arms.lookup k).isSome then fail .syntaxErr s!"the key `{k} has two arms (D23.5: nonredundancy)"
      let (binder, afterKey) := match tokAt ts (j + 1) with
        | some (.ident b) => (some b, j + 2)
        | _ => (none, j + 1)
      if k == "none" && binder.isSome then fail .syntaxErr "`none carries no value to name"
      expect ts afterKey (· matches .arrow) s!"⇒ after `{k}"
      let (e, k') ← body (binder.toList) (afterKey + 1)
      arms := arms ++ [(k, binder, e)]
      j := k'
    | none, some (.ident n) =>
      if isFunctionName n then fail .syntaxErr s!"{n} is a function, not a pattern or a parameter"
      if tokAt ts (j + 1) matches some .comma then
        params := params ++ [n]
        j := j + 2
        continue
      expect ts (j + 1) (· matches .arrow) s!"⇒ after {n}"
      if other.isSome then fail .syntaxErr "two else arms: an identifier pattern matches every key, so one is enough (D23.5)"
      -- Every parameter named so far is bound in the body, not only the last.
      let (e, k') ← body (params ++ [n]) (j + 2)
      other := some (n, e)
      j := k'
    | _, _ => fail .syntaxErr "expected a pattern (`key, or a name) or a parameter before ⇒"
    match tokAt ts j with
    | some .comma =>
      j := j + 1
      -- A trailing comma before } is legal (§7.8).
      if tokAt ts j matches some .rbrace then break
    | some .rbrace => break
    | _ => fail .syntaxErr "expected , or } after an arm"
  if arms.isEmpty then
    -- Named parameters: the degenerate one-arm literal (§7.8).
    let some (last, e) := other | fail .syntaxErr "expected ⇒"
    let ps := params ++ [last]
    if ps.length > 2 then fail .syntaxErr "a function takes at most two values; pack more into a table (D24.4)"
    if ps.eraseDups.length != ps.length && !ps.all (· == "_") then fail .syntaxErr "a parameter is named twice"
    if e.usesImplicit ps then
      fail .syntaxErr "a named-parameter function's body uses x: name it as a parameter (§7.8)"
    return (.lambda ps e, j + 1)
  unless params.isEmpty do
    fail .syntaxErr "a keyed-arm literal's patterns are `keys and one else name, not a parameter list"
  pure (.keyed arms other, j + 1)

/-- `@` and `.` binding two function atoms (§4.2, §4.4). -/
partial def combinators (ts : Array Tok) (f : Expr) (j : Nat) : R (Expr × Nat) := do
  let glued := match ts[j]?, ts[j - 1]? with
    | some u, some t => j > 0 && adjacent t u
    | _, _ => false
  match tokAt ts j with
  | some .atSign =>
    match ← parseAtom ts (j + 1) true with
    | some (g, k) => combinators ts (.over f g) k
    | none => fail .syntaxErr "expected a function after @"
  | some .dot =>
    -- A dot continues the word, whatever function heads it: `(맛).닫가` is
    -- ((맛).닫)가, as `맛.닫가` is (D112).
    if !glued then return (f, j)
    let (g, k, added) ← wordRest ts f j 0
    if added == 0 then fail .typeErr "a dot after a function needs a function after it: F.G (D19)"
    combinators ts g k
  -- `F << G` is G.F, read result first (§4.7, D26); everything to the right
  -- is G's chain, so `A << B << C` is A << (B << C).
  | some .mathOf =>
    match ← parseAtom ts (j + 1) true with
    | some (g, k) =>
      let (g, k) ← combinators ts g k
      pure (.compose g f, k)
    | none => fail .syntaxErr "expected a function after <<"
  | _ => pure (f, j)

/-- `( … )` holding only functions: one is itself, two an atop, three a fork
(§4.3). `none` if anything inside is a value, so the parentheses hold an
expression instead. -/
partial def parseGroup (ts : Array Tok) (i : Nat) : R (Option (Expr × Nat)) := do
  let mut fs : List Expr := []
  let mut j := i
  repeat
    match ← parseAtom ts j true with
    | none => return none
    | some (f, k) =>
      let (f, k) ← combinators ts f k
      fs := fs ++ [f]
      j := k
    if tokAt ts j matches some .rparen then
      return some (if fs.length == 1 then fs.headD (.train []) else .train fs, j + 1)
  return none

/-- A syllable and its parameters, as a function of its data (D58). A syllable
that takes no data (generate) is a value once it has its parameter, so it is
not a function atom: `(튿 3)` is [0, 1, 2]. -/
partial def parsePartial (ts : Array Tok) (i : Nat) (ch : Char) (operand : Option Expr) :
    R (Option (Expr × Nat)) := do
  let some c := decode ch
    | fail .illegal s!"{ch} is not on the operator lattice: one of its parts has no meaning (§3, D39)"
  let form ← match cellOf c with
    | .minted form => pure form
    | .refused k why => fail k s!"{ch}: {why}"
  if form.data == 0 then return none
  if form.operand && operand.isNone then
    fail .typeErr s!"{ch} is open: it needs a function operand glued on its left (§3.4, D14)"
  if !form.operand && operand.isSome then
    fail .typeErr s!"{ch} is complete: it takes no function operand (§3.3)"
  let mut j := i + 1
  let mut ps : List Expr := []
  for _ in [0:form.params] do
    let (p, j') ← parseTerm ts j false
    ps := ps ++ [p]
    j := j'
  pure (some (.partialSyl c operand ps, j))

/-- Any `~`, `|` or rank mark glued after a function, in any order. -/
partial def marks (ts : Array Tok) (f : Expr) (j : Nat) : R (Expr × Nat) := do
  match ts[j]?, ts[j - 1]? with
  | some u, some t =>
    if !adjacent t u then return (f, j)
    match u.k with
    | .tilde => marks ts (.swap f) (j + 1)
    | .bar => marks ts (.self f) (j + 1)
    | .rankMark =>
      let (ranks, k) ← rankMark ts (j + 1)
      marks ts (.ranked f ranks) k
    | _ => return (f, j)
  | _, _ => return (f, j)

/-- The ranks after a `'` (D129): a whole number glued to it, `F'1`, which every
argument takes, or one per argument in parentheses, `F'(1, 0)`. A rank mark binds
to the function on its left before that function becomes an operand, so `F'2더`
is `(F'2)더`. -/
partial def rankMark (ts : Array Tok) (i : Nat) : R (List Nat × Nat) := do
  let bad := "a rank mark is a whole number glued after a function: F'1, or F'(1, 0) for one rank per argument (D129)"
  let glued := match ts[i]?, ts[i - 1]? with
    | some a, some b => adjacent b a
    | _, _ => false
  unless glued do fail .syntaxErr bad
  let rank (j : Nat) : R Nat := match tokAt ts j with
    | some (.int n) => if n < 0 then fail .syntaxErr bad else pure n.toNat
    | _ => fail .syntaxErr bad
  match tokAt ts i with
  | some (.int _) => pure ([← rank i], i + 1)
  | some .lparen =>
    let a ← rank (i + 1)
    unless tokAt ts (i + 2) matches some .comma do fail .syntaxErr bad
    let b ← rank (i + 3)
    unless tokAt ts (i + 4) matches some .rparen do
      fail .syntaxErr "a rank mark gives one rank per argument, and a function takes one or two: F'(1, 0) (D129)"
    pure ([a, b], i + 5)
  | _ => fail .syntaxErr bad

partial def parseSyllable (ts : Array Tok) (i : Nat) (ch : Char) (operand : Option Expr) :
    R (Expr × Nat) := do
  let some c := decode ch
    | fail .illegal s!"{ch} is not on the operator lattice: one of its parts has no meaning (§3, D39)"
  let form ← match cellOf c with
    | .minted form => pure form
    | .refused k why => fail k s!"{ch}: {why}"
  if form.operand && operand.isNone then
    fail .typeErr s!"{ch} is open: it needs a function operand glued on its left (§3.4, D14)"
  if !form.operand && operand.isSome then
    fail .typeErr s!"{ch} is complete: it takes no function operand (§3.3)"
  let mut j := i + 1
  let mut terms : List Expr := []
  for k in [0:form.params + form.data - 1] do
    let (p, j') ← parseTerm ts j (k >= form.params)
    terms := terms ++ [p]
    j := j'
  let (last, k) ← parseExpr ts j
  let all := terms ++ [last]
  pure (.app c operand (all.take form.params) (all.drop form.params), k)

/-- A value term, then any `.field`, `[index]` or `.F` glued after it. A
parameter takes no `.F` (`긱0.깃` is a word, not 깃 of 0), so `pipes` is off
for parameters. -/
partial def parseTerm (ts : Array Tok) (i : Nat) (pipes : Bool := true) : R (Expr × Nat) := do
  let (e, j) ← parseBaseTerm ts i
  parsePostfix ts e j pipes

/-- After a value: `.name` is a field, `[i]` an index, and `.F`, a function
glued after the dot, is a pipe (D113): `amounts.{x > 1}니산님3` is the word
applied to amounts, the data first. Every dot reads "then" (D19). -/
partial def parsePostfix (ts : Array Tok) (e : Expr) (j : Nat) (pipes : Bool := true) : R (Expr × Nat) := do
  let glued (k : Nat) : Bool := match ts[k]?, ts[k - 1]? with
    | some u, some t => k > 0 && adjacent t u
    | _, _ => false
  let startsFunction : Option TokK → Bool
    | some (.syl _) | some .lbrace | some .lparen | some .question | some (.prim _) => true
    | some (.ident n) => isFunctionName n
    | _ => false
  if pipes && (tokAt ts j matches some .dot) && glued j && glued (j + 1) && startsFunction (tokAt ts (j + 1)) then
    if let some (f, k) ← parseAtom ts (j + 1) true then
      return ← parsePostfix ts (.monadic f e) k pipes
  match tokAt ts j, tokAt ts (j + 1) with
  | some .dot, some (.ident name) =>
    if glued j && glued (j + 1) then parsePostfix ts (.field e name) (j + 2) pipes else pure (e, j)
  | some .lbrack, _ =>
    if glued j then
      let (ix, k) ← parseExpr ts (j + 1)
      expect ts k (· matches .rbrack) "] to close the index"
      parsePostfix ts (.index e ix) (k + 1) pipes
    else pure (e, j)
  | _, _ => pure (e, j)

partial def parseBaseTerm (ts : Array Tok) (i : Nat) : R (Expr × Nat) := do
  if let some (s, j) := negativeLiteral ts i then return (.lit s, j)
  let some t := tokAt ts i | fail .syntaxErr "expected a value, found the end of the input"
  match t with
  | .int v => pure (.lit (.int v), i + 1)
  | .float v => pure (.lit (.float v), i + 1)
  | .inf neg => pure (.lit (.float (if neg then -floatInf else floatInf)), i + 1)
  | .bool b => pure (.lit (.bool b), i + 1)
  | .none_ => pure (.lit .absent, i + 1)
  | .sym name => pure (.lit (.sym name), i + 1)
  | .text s => pure (.lit (.text s), i + 1)
  | .lbrack => parseItems ts (i + 1) [] .rbrack
  | .lparen =>
    let (e, j) ← parseExpr ts (i + 1)
    if tokAt ts j matches some .comma then
      fail .syntaxErr "parentheses only group; an array is written in brackets, [4, 8] (D111)"
    expect ts j (· matches .rparen) ")"
    pure (e, j + 1)
  | .ident "Table" =>
    expect ts (i + 1) (· matches .lbrace) "{ after Table"
    parseColumns ts (i + 2) [] false
  | .ident "Record" =>
    expect ts (i + 1) (· matches .lbrace) "{ after Record"
    parseColumns ts (i + 2) [] true
  | .ident s =>
    if isFunctionName s then fail .typeErr s!"{s} is a function (D20: a capitalized name is function-class); apply it to a value"
    else pure (.var s, i + 1)
  -- A mark reaches here only when nothing is glued on its left: `× | 4`.
  | .tilde => fail .syntaxErr "~ is glued after the function it swaps, with no space: 3 -~ 10 (§4.3)"
  | .bar => fail .syntaxErr "| is glued after the function it gives one argument to both sides of, with no space: ×| 4 (§4.3)"
  | _ => fail .syntaxErr "expected a value"

/-- `name: expr, …}` inside a table or record literal. -/
partial def parseColumns (ts : Array Tok) (i : Nat) (acc : List (String × Expr)) (record : Bool) :
    R (Expr × Nat) := do
  let done (fs : List (String × Expr)) : Expr := if record then .record fs else .table fs
  if tokAt ts i matches some .rbrace then return (done acc, i + 1)
  let some (.ident name) := tokAt ts i | fail .syntaxErr "expected a name before :"
  if (acc.lookup name).isSome then fail .syntaxErr s!"the name {name} appears twice"
  expect ts (i + 1) (· matches .colon) ": after the name"
  let (e, j) ← parseExpr ts (i + 2)
  match tokAt ts j with
  | some .comma => parseColumns ts (j + 1) (acc ++ [(name, e)]) record
  | some .rbrace => pure (done (acc ++ [(name, e)]), j + 1)
  | _ => fail .syntaxErr "expected , or }"

partial def parseItems (ts : Array Tok) (i : Nat) (acc : List Expr) (close : TokK) :
    R (Expr × Nat) := do
  let isClose (k : Option TokK) : Bool := match k, close with
    | some .rbrack, .rbrack | some .rparen, .rparen => true
    | _, _ => false
  if isClose (tokAt ts i) then
    if acc.isEmpty then return (.arr [], i + 1) else fail .syntaxErr "expected a value after ,"
  let (e, j) ← parseExpr ts i
  if tokAt ts j matches some .comma then return ← parseItems ts (j + 1) (acc ++ [e]) close
  if isClose (tokAt ts j) then return (.arr (acc ++ [e]), j + 1)
  fail .syntaxErr "expected , or the end of the list"

end

def parse (s : String) : R Expr := do
  let ts ← lex s
  let (e, j) ← parseExpr ts 0
  if j < ts.size then fail .syntaxErr "unexpected token after the expression"
  pure e

end Garo
