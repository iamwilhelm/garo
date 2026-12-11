import Garo.Eval

/-
The schema checker (D64, D62.4): a second path to every table-producing
operation's output schema, computed from the input schemas and the values of
the parameters only, never from the data, and compared with what evaluation
actually returns.

A schema is the ordered (name, element type, cell shape) list, and whether
each column may be absent: `t` or `Absent t` (§2.2). The runtime can only see
whether a column HAS absent cells, so the comparison for absence is one-way:
a column the rule says is present must hold no absent cell (the rule is
sound), and one it says may be absent may hold any.

NOTE: this is deliberately not the evaluator. It reads parameters (they are
program text, and D64.1 lets a schema depend on their values) and the
literal tables a program writes, but no other data, so a rule that secretly
needed the data (the row count, a value present or not) shows up as a
mismatch on some table. An operation whose schema depends on a function
operand's result type is skipped: this interpreter has no type inference
for blocks, so that check waits for a static pass.
-/
namespace Garo.Schema

open Core

structure Col where
  name : String
  ty : ElemTy
  cell : List Nat
  /-- `Absent t` (D62.4): the column may hold absent cells. -/
  absent : Bool
  deriving BEq, Repr, Inhabited

/-- What the checker knows about an expression's result. -/
inductive S where
  | table (cols : List Col)
  | record (fields : List Col)
  /-- One column of a known table, as a key or a value. -/
  | column (c : Col)

def colOf (name : String) (v : Value) (cell : List Nat) : Col :=
  { name, ty := v.ty, cell, absent := v.elems.any Scalar.isAbsent }

/-- A written table's schema: its columns' types and shapes, and a column with
an absent cell is `Absent t` (a literal's declaration is its contents). -/
def ofDatum : Datum → Option S
  | .table t => some (.table (t.cols.map fun (n, c) => colOf n c (c.shape.drop 1)))
  | .record fs => some (.record (fs.map fun (n, v) => colOf n v v.shape))
  | _ => none

def allAbsent (cs : List Col) : List Col := cs.map fun c => { c with absent := true }

/-- One element type for every column, as ㅏ and ㅡ need (D63.1). -/
def sharedTy (cs : List Col) : Option ElemTy :=
  match cs with
  | [] => none
  | c :: rest => rest.foldlM (fun ty d => (unifyTy ty d.ty).toOption) c.ty

/-- What an aggregation gives a column of type ty (§5.5, D45.5). -/
def aggTy (q : Quality) (ty : ElemTy) : ElemTy :=
  match Agg.ofQuality q with
  | some agg => agg.outTy ty
  | none => ty

/-- Max, min and mean of nothing are absent (D45.3), and the row count is
data, so a reduction to them may always be absent. -/
def emptyIsAbsent (q : Quality) : Bool :=
  q == .greater || q == .lesser || q == .balanced

def firstN (cs : List Col) (p : Value) : Option (List Col) :=
  match p.first with
  | .int n => if n ≥ 0 then some (cs.take n.toNat) else none
  | _ => none

def namesOf (p : Value) : List String :=
  p.elems.filterMap fun | .sym s => some s | _ => none

/-- 암's columns, by position or by name (§2.2.1). -/
def pickCols (cs : List Col) (p : Value) : Option (List Col) :=
  p.elems.mapM fun
    -- A negative position names no column (Int.toNat would read it as 0).
    | .int i => if i < 0 then none else cs[i.toNat]?
    | .sym n => cs.find? (·.name == n)
    | _ => none

/-- A join's output (§5.7, D57.2, D66): the key once, under A's name; A's
other columns; B's other columns. The side that may lack a partner is
`Absent` (D64.3). -/
def joined (q : Quality) (p : Value) (a b : List Col) : Option S := do
  let (ka, kb) ← match namesOf p with
    | [k] => some (k, k)
    | [k, j] => some (k, j)
    | _ => none
  let keyA ← a.find? (·.name == ka)
  let keyB ← b.find? (·.name == kb)
  let ty ← (unifyTy keyA.ty keyB.ty).toOption
  let restA := a.filter (·.name != ka)
  let restB := b.filter (·.name != kb)
  let (aMissing, bMissing) := match q with
    | .cardinality => (false, false)
    | .lesser => (false, true)
    | .greater => (true, false)
    | .balanced => (true, true)
    | _ => (false, false)
  if q == .flip then return .table a
  if q == .index then
    return .table [{ name := "left", ty := .int, cell := [], absent := false }, { name := "right", ty := .int, cell := [], absent := false }]
  pure (.table ({ keyA with ty, absent := false } :: restA.map (fun c => { c with absent := c.absent || aMissing })
    ++ restB.map (fun c => { c with absent := c.absent || bMissing })))

/-- The rule: a syllable's output schema from its inputs' and its
parameters' values (§5.7). `none` where no rule is stated, or where the
schema depends on a function operand's result type. -/
def rule (c : Coord) (hasOperand : Bool) (ps : List Value) (ins : List S) : Option S := do
  let p := ps.head?
  match c.family, c.vowel, c.quality, ins with
  -- Select keeps rows, so it keeps the schema; 낲 keeps the complete ones.
  | .select, .trailing, some .absence, [.table cs] => pure (.table (cs.map fun c => { c with absent := false }))
  | .select, .trailing, _, [.table cs] => pure (.table cs)
  | .select, .leading, some .cardinality, [.table cs] => pure (.table (← firstN cs (← p)))
  | .select, .keyed, _, [.column _, .table cs] => pure (.table cs)
  -- A gather by position may read past the rows, which gives absent cells
  -- (D50.3), and the row count is data: every column may be absent (D74).
  | .ref, .leading, some .cardinality, [.table cs] =>
    if (← p).isScalar then pure (.record (allAbsent cs)) else pure (.table (allAbsent cs))
  | .ref, .trailing, some .cardinality, [.table cs] =>
    if (← p).isScalar then pure (.column (← (pickCols cs (← p)).bind (·.head?)))
    else pure (.table (← pickCols cs (← p)))
  -- One query gives a row, a vector of them a table (D50.4).
  | .ref, .keyed, some .cardinality, [.column _, .table cs] =>
    if ((← p).rank) == 0 then pure (.record (allAbsent cs)) else pure (.table (allAbsent cs))
  -- Shape on rows: padding adds absent rows; trimming and tiling keep the schema.
  | .shape, .leading, some .greater, [.table cs] => pure (.table (allAbsent cs))
  | .shape, .leading, some .lesser, [.table cs] | .shape, .leading, some .cardinality, [.table cs] => pure (.table cs)
  | .shape, .trailing, some .lesser, [.table cs] => pure (.table (← firstN cs (← p)))
  -- Pivot (D65.1): the row key, then a column per declared value, which may be absent.
  | .shape, .keyed, some .flip, [.table cs] =>
    let (r, k, v) ← match namesOf (← p) with
      | [r, k, v] => some (r, k, v)
      | _ => none
    let row ← cs.find? (·.name == r)
    let others := cs.filter (·.name != r)
    let ty ← sharedTy others
    pure (.table [row, { name := k, ty := .sym, cell := [], absent := false },
      { name := v, ty, cell := [], absent := others.any (·.absent) }])
  | .shape, .keyed, _, [.table cs] =>
    let (r, k, v) ← match namesOf (← p) with
      | [r, k, v] => some (r, k, v)
      | _ => none
    let row ← cs.find? (·.name == r)
    let key ← cs.find? (·.name == k)
    let val ← cs.find? (·.name == v)
    let names ← match key.ty with
      | .enm e => some e.values
      | .bool => some ["false", "true"]
      | _ => none
    pure (.table (row :: names.map fun n => { val with name := n, absent := true }))
  -- Order moves rows, or cells within a row; ㅈ gives positions.
  | .order, .keyed, _, [.column _, .table cs] => pure (.table cs)
  | .order, .leading, q, [.table cs] =>
    pure (.table (cs.map fun c => if q == some .index then { c with ty := .int } else c))
  | .order, .trailing, q, [.table cs] | .order, .whole, q, [.table cs] =>
    let ty ← sharedTy cs
    let absent := cs.any (·.absent)
    pure (.table (cs.map fun c => { c with ty := if q == some .index then .int else ty, absent := absent && q != some .index }))
  -- Reduce down the columns gives a record; a keyed reduce, the key and then each column's.
  | .reduce, .leading, some q, [.table cs] =>
    pure (.record (cs.map fun c => { c with ty := aggTy q c.ty, absent := c.absent || emptyIsAbsent q }))
  | .reduce, .keyed, some .cardinality, [.column k, .table _] =>
    pure (.table [{ k with name := "key", absent := false }, { name := "value", ty := .int, cell := [], absent := false }])
  -- An enum key's empty groups (D67) make max, min and mean absent there.
  | .reduce, .keyed, some q, [.column k, .table cs] =>
    let emptyGroups := k.ty matches .enm _
    pure (.table ({ k with name := "key", absent := false } :: cs.map fun c =>
      { c with ty := aggTy q c.ty, absent := c.absent || (emptyGroups && emptyIsAbsent q) }))
  -- Scans and windows run down each column, or across each row.
  | .scan, .leading, some q, [.table cs] => pure (.table (cs.map fun c => { c with ty := aggTy q c.ty }))
  | .scan, .trailing, some q, [.table cs] | .scan, .whole, some q, [.table cs] =>
    let ty ← sharedTy cs
    pure (.table (cs.map fun c => { c with ty := aggTy q ty, absent := cs.any (·.absent) }))
  | .local_, .leading, some q, [.table cs] => pure (.table (cs.map fun c => { c with ty := aggTy q c.ty, absent := true }))
  | .local_, .trailing, some q, [.table cs] | .local_, .whole, some q, [.table cs] =>
    let ty ← sharedTy cs
    pure (.table (cs.map fun c => { c with ty := aggTy q ty, absent := true }))
  -- A map final keeps each cell's place.
  | .map, v, some q, [.table cs] =>
    if hasOperand || q == .cardinality then none
    let base ← if v == .trailing || v == .whole then
        (sharedTy cs).map fun ty => cs.map fun c => { c with ty, absent := cs.any (·.absent) }
      else some cs
    let pTy := (p.map (·.ty)).getD .int
    -- On ㅣ each cell meets the whole parameter: a shaped parameter shapes a
    -- scalar cell, and a shaped cell meets a parameter of its own shape (a
    -- scalar extends, §5.2); on a lane the shapes already agree.
    let pShape := (p.map (·.shape)).getD []
    let cellWith (cell : List Nat) : List Nat :=
      if v != .elem || pShape.isEmpty then cell else if cell.isEmpty then pShape else cell
    -- An absent parameter cell makes the result absent there (§17.5).
    let pAbsent := (p.map fun v => v.elems.any Scalar.isAbsent).getD false
    let pointwise (prim : Prim) (c : Col) : Col :=
      { c with ty := resultTy prim c.ty pTy, cell := cellWith c.cell, absent := c.absent || pAbsent }
    -- 깊 p fills with p, so the column takes the type an Int and a Float
    -- share (§5.3), or p's when the column had no type of its own.
    let filled (c : Col) : ElemTy := match unifyTy c.ty pTy with
      | .ok u => u
      | .error _ => pTy
    pure (.table (base.map fun c => match q with
      | .greater => pointwise .max c
      | .lesser => pointwise .min c
      | .additive => pointwise .add c
      | .multiplicative => pointwise .mul c
      | .balanced => { c with ty := .float }
      | .index => { c with ty := .int, absent := false }
      | .absence => { c with absent := false, ty := filled c }
      | _ => c))
  -- Joins (D57, D66).
  | .combine, .keyed, some q, [.table a, .table b] => joined q (← p) a b
  | _, _, _, _ => none

/-- Does an expression read one of these bound names? -/
partial def _root_.Garo.Expr.mentions (names : List String) : Expr → Bool
  | .var n => names.contains n
  | .lit _ | .prim _ | .named _ => false
  | .arr items | .train items => items.any (·.mentions names)
  | .block b | .swap b | .self b | .tryF b | .lambda _ b | .ranked b _ => b.mentions names
  | .over f g | .compose f g | .monadic f g | .index f g => f.mentions names || g.mentions names
  | .dyadic f l r => f.mentions names || l.mentions names || r.mentions names
  | .partialSyl _ op ps => (op.map (·.mentions names)).getD false || ps.any (·.mentions names)
  | .app _ op ps data => (op.map (·.mentions names)).getD false || (ps ++ data).any (·.mentions names)
  | .table cs | .record cs => cs.any (·.2.mentions names)
  | .keyed arms other => arms.any (·.2.2.mentions names) || (other.map (·.2.mentions names)).getD false
  | .field x _ => x.mentions names

/-- The schema of an expression's result, read from the program text, never
from the data. An expression that reads no bound name is a constant of the
program, so evaluating it reads only the text (a literal table's columns,
a parameter); a bound name's schema is the one inferred when it was bound;
and an operation's comes from its rule. `none` where the checker has no
rule, or an input's schema is unknown. -/
partial def infer (env : Env) (schemas : List (String × S)) (e : Expr) : Option S :=
  let value (x : Expr) : Option Value := ((eval env x).toOption).bind fun d => (d.asArray "").toOption
  if !e.mentions (env.vars.map (·.1)) then
    match (eval env e).toOption with
    | some (.arr v) => some (.column (colOf "" v (v.shape.drop 1)))
    | some d => ofDatum d
    | none => none
  else
  match e with
  | .var n => schemas.lookup n
  | .table cols => do
    let cs ← cols.mapM fun (n, x) => do
      match ← infer env schemas x with
      | .column c => pure { c with name := n }
      | _ => none
    pure (.table cs)
  | .field x name =>
    match infer env schemas x with
    | some (.table cs) => (cs.find? (·.name == name)).map S.column
    | _ => none
  | .index x i =>
    match infer env schemas x, value i with
    | some (.table cs), some pos => some (if pos.isScalar then .record (allAbsent cs) else .table (allAbsent cs))
    | _, _ => none
  | .app c operand params data => do
    let ps ← params.mapM value
    let ins ← data.mapM fun d => infer env schemas d
    rule c operand.isSome ps ins
  | _ => none

/-- Does a result conform to its schema? `none` if it does, else what
differs. A column with no present cell takes its type from context (D45),
so only its absence is checked. -/
def conforms (predicted : S) (actual : Datum) : Option String :=
  let check (what : String) (p : Col) (name : String) (v : Value) (cell : List Nat) : Option String :=
    if p.name != name then some s!"{what} {name}, where the rule names {p.name}"
    else if v.typed && p.ty != v.ty then some s!"{what} {name} is {v.ty.name}, where the rule says {p.ty.name}"
    else if p.cell != cell then some s!"{what} {name} has cells of shape {cell}, where the rule says {p.cell}"
    else if !p.absent && v.elems.any Scalar.isAbsent then some s!"{what} {name} holds an absent cell, where the rule says it is present"
    else none
  match predicted, actual with
  | .table ps, .table t =>
    if ps.length != t.cols.length then some s!"{t.cols.length} columns, where the rule says {ps.length}"
    else ((ps.zip t.cols).filterMap fun (p, (n, c)) => check "the column" p n c (c.shape.drop 1)).head?
  | .record ps, .record fs =>
    if ps.length != fs.length then some s!"{fs.length} fields, where the rule says {ps.length}"
    else ((ps.zip fs).filterMap fun (p, (n, v)) => check "the field" p n v v.shape).head?
  | .column p, .arr v => check "the column" p p.name v (v.shape.drop 1)
  | _, other => some s!"the rule gives another kind of result than {other.kindName}"

/-- Check one expression: `none` when there is no rule, else whether it
conforms (`ok` or what differs). -/
def checkExpr (env : Env) (schemas : List (String × S)) (src : String) (actual : Datum) : Option (Except String Unit) :=
  match parse src with
  | .error _ => none
  | .ok e =>
    match infer env schemas e with
    | some s => some (match conforms s actual with | some msg => .error msg | none => .ok ())
    | none => none

end Garo.Schema

namespace Garo.Schema

/-- The tables the sweep runs every cell on: absent cells, an empty table,
shaped cells, an enum column, one shared type and several. -/
def sweepFixtures : List (String × String) :=
  [ ("t1", "Table {k: [`x, `y, `x], a: [1, `none, 3], b: [1.5, 2.5, 3.5]}"),
    ("t2", "Table {k: [`x, `z], c: [10, 20]}"),
    ("t3", "Table {k: [`x, `y, `x], e: E기 [0, 1, 1], v: [1, 2, 3]}"),
    ("t4", "Table {a: [1, 2, 3], b: [4, 5, 6]}"),
    ("t5", "Table {a: [1, 2], b: [`none, 4]}"),
    ("t6", "Table {a: 만 0 [1], b: 만 0 [1.0]}"),
    ("t7", "Table {m: [[1, 2], [3, 4]], n: [5, 6]}"),
    ("t8", "Table {k: [`x, `y, `x], a: [1, 2, 3], b: [1.5, 2.5, 3.5]}"),
    -- {key, value} tables, what the keyed merges 백 밴 뱀 align (D22).
    ("t9", "Table {key: [`a, `b], value: [1, 2]}"),
    ("t10", "Table {key: [`b, `c], value: [10, 20]}"),
    -- A key column of arrays, which a join refuses on either side (D79.5).
    ("t11", "Table {k: [[`x, `y], [`z, `x]], d: [7, 8]}") ]

def sweepParams : List String :=
  ["0", "1", "2", "5", "0.5", "`none", "[1, `none]", "[1, 0]", "`a", "[`b, `a]", "`k", "[`k, `e, `v]", "[`k, `kind, `val]", "[`k, `k]"]

/-- An operand for the bare forms whose schema does not depend on it. -/
def sweepOperand (c : Coord) : Option String :=
  match c.family, c.vowel with
  | .select, .trailing => some "{true}"
  | .shape, .keyed => some "+"
  | .order, .keyed => some "<"
  | _, _ => none

/-- Every minted cell, on every fixture and parameter that evaluates to a
table or a record: the predicted schema against the result. Returns the
cases checked and the mismatches. -/
def sweep : Nat × List String := Id.run do
  let env0 : Env := match ({} : Env).declareEnum "enum E = `p | `q | `r" with
    | .ok e => e
    | .error _ => {}
  -- Each fixture's schema is inferred from its source when it is bound.
  let (env, schemas) := sweepFixtures.foldl (fun (env, schemas) (n, src) =>
    let schemas := match parse src with
      | .ok e => match infer env schemas e with
        | some s => (n, s) :: schemas
        | none => schemas
      | .error _ => schemas
    match runIn env src with
    | .ok d => (env.bind n d, schemas)
    | .error _ => (env, schemas)) (env0, ([] : List (String × S)))
  let mut checked := 0
  let mut bad : List String := []
  let coords := Family.all.flatMap fun f => Vowel.all.flatMap fun v =>
    (none :: Quality.all.map some).map fun q => ({ family := f, vowel := v, quality := q } : Coord)
  for c in coords do
    let .minted form := cellOf c | continue
    let opnd := sweepOperand c
    if form.operand && opnd.isNone then continue
    let s := (if form.operand then opnd.getD "" else "") ++ String.singleton (encode c)
    let paramChoices := if form.params == 1 then sweepParams else [""]
    let dataChoices : List String := match form.data with
      | 1 => sweepFixtures.map (·.1)
      | 2 => ["t1 t2", "t8 t2", "t1.k t8", "t8.k t8", "t3.k t3", "t8.k t4", "t3.e t8", "t3.e (암 [`v] t3)", "(만 0 t8.k) (먼 0 t8)"]
      | _ => []
    for p in paramChoices do
      for d in dataChoices do
        let src := s!"{s} {p} {d}"
        match runIn env src with
        | .ok r =>
          if r matches .table _ || r matches .record _ then
            match checkExpr env schemas src r with
            | some (.ok ()) => checked := checked + 1
            | some (.error msg) => checked := checked + 1; bad := bad ++ [s!"{src}: {msg}"]
            | none => pure ()
        | .error _ => pure ()
  return (checked, bad)

end Garo.Schema
