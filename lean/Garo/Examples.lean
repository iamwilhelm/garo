import Garo.Schema

/-
The example runner. It reads the example table (examples/*.md) and checks
every row against the interpreter.

A row with status FIXTURE binds a name for the rows after it: its expression
is `name := expr`. Expected values that have no literal syntax (partitions,
value groups, records) are written as they print, and compared as text.

NOTE: the table, not this file, is the source of truth: a human reads it as
spec, the runner reads the same rows as tests, so the two cannot drift. The
runner also checks the table against itself: a DECIDED row must cite the
decision that settles it (a D-number in its source column), and a SCOPE row
must expect `!unimplemented`, so implementing a cell shows up as rows
changing status.
-/
namespace Garo

def trimStr (s : String) : String :=
  String.ofList ((s.toList.dropWhile Char.isWhitespace).reverse.dropWhile Char.isWhitespace).reverse

/-- Strip a markdown code span: `x` or `` x `` (the double form lets a cell hold a backtick). -/
def stripCode (s : String) : String :=
  let cs := (trimStr s).toList
  let n := cs.length
  if n ≥ 4 && cs.take 2 == ['`', '`'] && cs.drop (n - 2) == ['`', '`'] then
    trimStr (String.ofList ((cs.drop 2).take (n - 4)))
  else if n ≥ 2 && cs.head? == some '`' && cs.getLast? == some '`' then
    String.ofList ((cs.drop 1).take (n - 2))
  else String.ofList cs

structure Example where
  id : String
  expr : String
  expected : String
  status : String
  source : String
  lineNo : Nat

def isExampleId (s : String) : Bool :=
  match s.toList with
  | c :: rest => c.isUpper && !rest.isEmpty && rest.all Char.isDigit
  | [] => false

/-- A table row's cells. `\|` is a bar inside a cell, as markdown writes it,
so an enum declaration fits in one. -/
def splitCells (line : String) : List String := Id.run do
  let mut cells : List String := []
  let mut cur : List Char := []
  let mut cs := line.toList
  while !cs.isEmpty do
    match cs with
    | '\\' :: '|' :: rest => cur := cur ++ ['|']; cs := rest
    | '|' :: rest => cells := cells ++ [String.ofList cur]; cur := []; cs := rest
    | c :: rest => cur := cur ++ [c]; cs := rest
    | [] => cs := []
  pure (cells ++ [String.ofList cur])

/-- Rows of the form `| id | expr | expected | status | source | note |`. -/
def parseExamples (text : String) : List Example :=
  let lines := text.splitOn "\n"
  ((List.range lines.length).zip lines).filterMap fun (n, line) =>
    match (splitCells line).map trimStr with
    | _ :: id :: expr :: expected :: status :: source :: _ =>
      if isExampleId id then
        some { id, expr := stripCode expr, expected := stripCode expected, status, source, lineNo := n + 1 }
      else none
    | _ => none

inductive Expect where
  | value (v : Datum)
  | err (k : ErrKind)

  /-- A datum written as it prints (no literal syntax exists for it). -/
  | printed (s : String)

def printedKinds : List String := ["Partition {", "Groups {", "Record {"]

def parseExpect (env : Env) (s : String) : Except String Expect :=
  match s.toList with
  | '!' :: rest =>
    match ErrKind.ofName? (trimStr (String.ofList rest)) with
    | some kind => .ok (.err kind)
    | none => .error s!"unknown error kind {String.ofList rest}"
  | _ =>
    -- A Result has no literal either; one, or an array of them, is compared
    -- as it prints.
    if printedKinds.any (s.startsWith ·) || (s.splitOn "`ok ").length > 1 || (s.splitOn "`err ").length > 1 then .ok (.printed s)
    else match runIn env s with
      | .ok v => .ok (.value v)
      | .error e => .error s!"the expected value does not evaluate: {e.render}"

def Expect.render : Expect → String
  | .value v => v.render
  | .printed s => s
  | .err k => s!"!{k.name}"

def outcomeMatches (actual : R Datum) (e : Expect) : Bool :=
  match actual, e with
  | .ok v, .value w => v.same w
  | .ok v, .printed s => v.render == s
  | .error err, .err k => err.kind == k
  | _, _ => false

def renderOutcome : R Datum → String
  | .ok v => v.render
  | .error e => e.render

def citesDecision (source : String) : Bool :=
  let cs := source.toList
  (List.range cs.length).any fun i => cs[i]! == 'D' && (cs.getD (i + 1) ' ').isDigit

/-- Does the row's status agree with what it expects? -/
def statusProblem (ex : Example) (e : Expect) : Option String :=
  let unimplemented := match e with
    | .err .unimplemented => true
    | _ => false
  match ex.status with
  | "SCOPE" => if unimplemented then none else some "a SCOPE row must expect !unimplemented"
  | "DECIDED" =>
    if !citesDecision ex.source then some "a DECIDED row must cite its decision (a D-number) in the source column"
    else if unimplemented then some "a DECIDED row cannot expect !unimplemented"
    else none
  | "FIXTURE" => none
  | "SPEC" | "DERIVED" =>
    if unimplemented then some s!"a {ex.status} row cannot expect !unimplemented; mark it SCOPE" else none
  | s => some s!"unknown status {s} (use SPEC, DERIVED, DECIDED, SCOPE or FIXTURE)"

def bump (tally : List (String × Nat)) (key : String) : List (String × Nat) :=
  if tally.any (·.1 == key) then tally.map fun (k, n) => if k == key then (k, n + 1) else (k, n)
  else tally ++ [(key, 1)]

def renderTally (tally : List (String × Nat)) : String :=
  ", ".intercalate (tally.map fun (k, n) => s!"{k} {n}")

def runExamples (path : String) : IO UInt32 := do
  let text ← IO.FS.readFile path
  let exs := parseExamples text
  let mut failures := 0
  let mut statuses : List (String × Nat) := []
  let mut env : Env := {}
  let mut schemaChecked := 0
  -- Each fixture's schema, inferred from its source when it is bound: the
  -- checker never reads a bound table's data (D64).
  let mut schemas : List (String × Schema.S) := []
  for ex in exs do
    if ex.status == "FIXTURE" && isEnumDecl ex.expr then
      match env.declareEnum ex.expr with
      | .ok e => env := e
      | .error e =>
        failures := failures + 1
        IO.println s!"FAIL {ex.id} (line {ex.lineNo}): the declaration fails: {e.render}"
      continue
    -- A function's definition or signature (D129, D130).
    if ex.status == "FIXTURE" && isFnStatement ex.expr then
      match env.fnStatement ex.expr with
      | .ok e => env := e
      | .error e =>
        failures := failures + 1
        IO.println s!"FAIL {ex.id} (line {ex.lineNo}): the definition fails: {e.render}"
      continue
    if ex.status == "FIXTURE" then
      match ex.expr.splitOn ":=" with
      | [name, src] =>
        -- A rebinding replaces the schema too, or forgets it when it is unknown.
        schemas := schemas.filter (·.1 != trimStr name)
        if let .ok e := parse (trimStr src) then
          if let some s := Schema.infer env schemas e then schemas := (trimStr name, s) :: schemas
        match runIn env (trimStr src) with
        | .ok d => env := env.bind (trimStr name) d
        | .error e =>
          failures := failures + 1
          IO.println s!"FAIL {ex.id} (line {ex.lineNo}): the fixture does not evaluate: {e.render}"
      | _ =>
        failures := failures + 1
        IO.println s!"FAIL {ex.id} (line {ex.lineNo}): a FIXTURE row's expression is `name := expr`"
      continue
    statuses := bump statuses ex.status
    -- A declaration row checks the declaration alone: true when it declares,
    -- else its error (an expression after it would hide which part failed).
    let actual := if isEnumDecl ex.expr
      then (env.declareEnum ex.expr).map fun _ => Datum.arr (Value.scalar (.bool true))
      else if isFnStatement ex.expr
      then (env.fnStatement ex.expr).map fun _ => Datum.arr (Value.scalar (.bool true))
      else runIn env ex.expr
    match parseExpect env ex.expected with
    | .error msg =>
      failures := failures + 1
      IO.println s!"FAIL {ex.id} (line {ex.lineNo}): {msg}"
    | .ok exp =>
      -- A table or record result must also conform to the schema the rule
      -- gives it without the data (D64): a second path to every schema.
      let schema := match actual with
        | .ok d => if d matches .table _ || d matches .record _ then Schema.checkExpr env schemas ex.expr d else none
        | .error _ => none
      if schema.isSome then schemaChecked := schemaChecked + 1
      let schemaProblem := match schema with
        | some (.error msg) => some msg
        | _ => none
      let problem := (statusProblem ex exp).orElse fun _ => schemaProblem.map (s!"schema: " ++ ·)
      if !outcomeMatches actual exp || problem.isSome then
        failures := failures + 1
        IO.println s!"FAIL {ex.id} (line {ex.lineNo})  {ex.expr}"
        IO.println s!"     expected: {exp.render}"
        IO.println s!"     actual:   {renderOutcome actual}"
        if let some p := problem then IO.println s!"     table:    {p}"
  let total := exs.length
  let schemaNote := if schemaChecked > 0 then s!"; {schemaChecked} results checked against the schema rule (D64)" else ""
  IO.println s!"{path}: {total} examples ({renderTally statuses}): {total - failures} pass, {failures} fail{schemaNote}"
  pure (if failures == 0 then 0 else 1)

end Garo
