import Garo.Core.Data

/-
The terms every minted cell desugars to. A cell's meaning is one Term over
the syllable's arguments (its data, its value parameter, its function
operand), written once, in its family's file; `eval` is the only interpreter.
So the lattice is a table of terms built from the core (Index.lean, L1, and
Data.lean, L2), and a reader can see what each syllable is made of:

  산 x       = each (lanes ㅡ) (gather leading unit (grade < unit)) x
  닏 p x     = gather leading x (whereTrue (pointwise < (agg + prefix x) p))
  댇 k d     = each (groups table) (agg + all unit) (groupsOf (partition byKey) d)

NOTE: a term names its vowel only through `Units` and `Along`, and its final
only through a role (a fold's monoid, a sort's comparison, a join's policy).
That is D39 (a syllable means the composition of its three parts) made
checkable: two cells with the same term are duplicates, and a family whose
cells do not share one term shape has cells that are not compositions.
-/
namespace Garo.Core

/-- The monoid an aggregation folds with: the final's, or the operand's. -/
inductive Fold where
  | final (q : Quality)
  | operand
  deriving Repr, BEq

/-- The relation an aggregation collapses a lane along (Fold.lean). -/
inductive Rel where
  | all | prefix
  /-- The window's size is the value parameter. -/
  | window
  deriving Repr, BEq

/-- What "goes before" means for a sort: the final's order, or the operand's. -/
inductive Comparison where
  | final (q : Quality)
  | operand
  deriving Repr, BEq

/-- Which axis a gather reads along. -/
inductive Along where
  /-- The leading axis: a vector's elements, a matrix's rows, a table's rows,
  value groups' groups. -/
  | leading
  /-- The vowel's lane axis (ㅏ the last, ㅓ the first, ㅡ the flat run). A
  table's rows, on a table. -/
  | axis (v : Vowel)
  /-- The axis a matrix's lanes are numbered by: rows for ㅏ, columns for ㅓ. -/
  | frame (v : Vowel)
  deriving Repr, BEq

/-- Positions computed from an axis's length (Index.lean). -/
inductive Positions where
  | first | pad | trim | tile | reversed
  deriving Repr, BEq

/-- What a cell checks before it computes, on its data argument `i`. -/
inductive Guard where
  /-- Rank ≥ 1: the family needs an axis. -/
  | hasAxis (family : String) (i : Nat)
  /-- Select's data: not a scalar; a vector or table for ㅣ; a matrix for ㅏ ㅓ. -/
  | selectable (i : Nat)
  | vectorOrTable (i : Nat)
  | matrix (i : Nat)
  /-- A comparison criterion's parameter is one value. -/
  | scalarParam
  /-- 어 runs over a table's rows. -/
  | table (i : Nat)
  /-- A grouped form that aggregates values needs value groups, col[p]. -/
  | valueGroups (i : Nat)
  /-- One key in data 0 per item of data 1. -/
  | oneKeyPerItem
  /-- An array, not a table: values to aggregate, not rows to count. -/
  | array (i : Nat)
  /-- The keyed (ㅐ) forms' check, made before grouping: one key in data 0
  for each row of data 1, an array of rank ≥ 1 or a table (D45.8). -/
  | keyedRows
  /-- A sort's or a lookup's keys are a vector, one key per item. -/
  | keyVector (i : Nat)
  /-- This cell has no meaning on a table, for the reason given (D63, D64). -/
  | noTable (i : Nat) (why : String)
  /-- The value parameter is a count of at least `min`, one Int. Checked
  before any data, so a wrong parameter is the error even when there are no
  units to apply it to (§5.12: types and parameters before data). -/
  | countParam (min : Int)
  /-- The value parameter is one present value. -/
  | presentParam
  /-- The value parameter holds no absent value. -/
  | noAbsentParam
  /-- The keys (data 0) and the value parameter share a type. -/
  | keysMeetParam
  /-- The function operand takes one argument, so a primitive, which is
  dyadic, is a type error before any unit (§5.12, D20): `+기 []` fails as
  `+기 [1]` does. -/
  | unaryOperand
  /-- The operand compares two items: a primitive must be < or > (D48.4),
  checked before any pair is compared. -/
  | comparisonOperand
  /-- Data i is not groups: the vowels other than ㅔ have no meaning on a
  Groups value (a pick within each group is 엠, §6.7). -/
  | notGroups (i : Nat)
  /-- The aggregation applies to data i's element type (each column's, on a
  table), checked before a keyed form counts its keys (§5.12). -/
  | foldApplies (f : Fold) (i : Nat)
  /-- A primitive operand meets the keys (data 0) and the data (data 1),
  checked before the keys are counted (§5.12). -/
  | operandMeetsKeys
  /-- A pointwise final's parameter meets the data's element type, every
  column's on a table, and a rank the vowel's units can meet: a lane is a
  vector, and the whole array meets p as one (§5.12; a rank is a type). -/
  | pointwiseParam (p : Prim) (v : Vowel)
  deriving Repr, BEq

/-- Terms compare their literals bit for bit, as results do (Value.same). -/
instance : BEq Scalar := ⟨Scalar.same⟩

inductive Term where
  /-- The i-th data argument. -/
  | data (i : Nat)
  | param
  /-- The current unit, inside `each` or `pairs`. -/
  | unit
  /-- The second unit, inside `pairs`. -/
  | other
  /-- The current group's key, inside `each (groups _)`. -/
  | groupKey
  /-- The function operand, on one or two arguments. -/
  | call1 (x : Term)
  | call2 (x y : Term)
  -- L2
  | each (u : Units) (body src : Term)
  | pairs (how : Pairing) (body a b : Term)
  | agg (f : Fold) (r : Rel) (src : Term)
  | gather (along : Along) (src positions : Term)
  | pointwise (p : Prim) (a b : Term)
  | ufn (f : UnitFn) (src : Term)
  | replicate (count src : Term)
  | fill (dflt src : Term)
  | withinSd (k src : Term)
  | axes (op : AxesOp) (v : Vowel) (src : Term)
  | concat (how : Columns) (a b : Term)
  | iota (dims : Term)
  | constant (s : Scalar) (dims : Term)
  | identity (n : Term)
  | powersSeed (spec : Term)
  -- L1
  | grade (c : Comparison) (src : Term)
  | whereTrue (mask : Term)
  | positions (k : Positions) (p : Term) (along : Along) (src : Term)
  | partition (k : Keying) (src : Term)
  | groupsOf (p d : Term)
  | lookup (queries keys : Term)
  /-- Whether each key is one of the values of `set` (D75). -/
  | memberOf (keys set : Term)
  | bins (bounds xs : Term)
  -- rows of two tables
  | joinOnKey (policy : JoinPolicy) (key a b : Term)
  | thetaJoin (a b : Term)
  | crossJoin (a b : Term)
  | zipRows (policy : ZipPolicy) (a b : Term)
  | setOp (op : SetOp) (a b : Term)
  /-- Wide and long (D65): a pivot, strict or folding with the operand, and
  an unpivot. -/
  | pivot (fold : Fold) (names src : Term)
  | unpivot (names src : Term)
  -- checks
  /-- The criterion must give one Bool, checked as each unit's result comes,
  so the first unit to fail is the one reported (§17.7, D41). -/
  | oneBool (criterion : Term)
  | require (g : Guard) (body : Term)
  | refuse (kind : ErrKind) (why : String)
  deriving Repr, BEq, Inhabited

structure Env where
  args : Args
  units : List Datum := []
  key : Option Scalar := none

def Fold.resolve (f : Fold) (a : Args) : R Agg :=
  match f, a.op with
  | .final q, none =>
    match Agg.ofQuality q with
    | some agg => pure agg
    | none => fail .unminted "no aggregation for this final"
  | .operand, some op => pure (Agg.ofOperand op)
  | .operand, none => fail .typeErr "a bare form needs a function operand glued on its left (§3.4, D14)"
  | .final _, some _ => fail .typeErr "a complete syllable takes no function operand (§3.3)"

/-- What a unit's result would be, its cell shape and element type, for a lane
of length n and type ty, read from the term without running it. Used only when
there are no lanes. An operand's result is not known, so `none`. -/
def laneResult (a : Args) (body : Term) (n : Nat) (ty : ElemTy) : R (Option (List Nat × ElemTy)) := do
  match body with
  | .agg f r .unit => pure (some (if r == .all then [] else [n], (← f.resolve a).outTy ty))
  | .gather .leading .unit _ => pure (some ([n], ty))
  | .replicate .param .unit => do
    match (← a.param).first with
    | .int k => pure (some ([k.toNat, n], ty))
    | _ => pure none
  | .grade _ .unit => pure (some ([n], .int))
  | .ufn .positions .unit => pure (some ([n], .int))
  | .ufn .flip .unit => pure (some ([n], ty))
  | .ufn .normalize .unit => pure (some ([n], .float))
  | .ufn .complete .unit | .oneBool _ => pure (some ([], .bool))
  | .pointwise p .unit .param => pure (some ([n], resultTy p ty (← a.param).ty))
  -- 깊 p keeps the unit's shape and takes the type it shares with p (Core.fill).
  | .fill .param .unit => let p ← a.param; pure (some ([n], ((unifyTy ty p.ty).toOption).getD p.ty))
  | _ => pure none

/-- What one element's result would be, its cell shape and type, read from
the term (the elementwise analog of `laneResult`); used only when there are
no elements. An operand's result is not known, so `none`. -/
def elementResult (a : Args) (body : Term) (ty : ElemTy) : R (Option (List Nat × ElemTy)) := do
  match body with
  | .pointwise p .unit .param => let q ← a.param; pure (some (q.shape, resultTy p ty q.ty))
  | .ufn .flip .unit => pure (some ([], ty))
  | .fill .param .unit => let p ← a.param; pure (some ([], ((unifyTy ty p.ty).toOption).getD p.ty))
  | .replicate .param .unit => do
    match (← a.param).first with
    | .int n => pure (some ([n.toNat], ty))
    | _ => pure none
  | _ => pure none

/-- Does a lane function keep its lane as the leading axis of its result
(a scan, a sort, a pointwise map), or collapse or bury it (a reduction, a
replicate)? `none` for a function operand, whose result type is not known. -/
def laneKeepsAxis : Term → Option Bool
  | .agg _ r .unit => some (r != .all)
  | .gather .leading .unit _ | .grade _ .unit => some true
  | .ufn .complete .unit | .oneBool _ => some false
  | .ufn _ .unit | .pointwise _ .unit .param | .fill .param .unit => some true
  | .replicate _ .unit => some false
  | _ => none

/-- The order a final or a comparison operand names. A primitive with a twin
is that final (D48.4, as D45.2): `<사` is 산, `>사` is 삭. -/
def Comparison.resolve (c : Comparison) (a : Args) : R Before := do
  match c with
  | .final .lesser => pure (comparing .lt)
  | .final .greater => pure (comparing .gt)
  | .final _ => fail .unminted "no sort order for this final"
  | .operand =>
    let f ← a.operand
    match f.prim with
    | some .lt => pure (comparing .lt)
    | some .gt => pure (comparing .gt)
    | _ => pure fun x y => do
      let r ← f.dyad (Value.scalar x) (Value.scalar y)
      match r.first with
      | .bool b => if r.isScalar then pure b else fail .typeErr "a comparison must return one Bool"
      | _ => fail .typeErr "a comparison must return a Bool: x goes before y when it is true (D48.4)"

def Along.axisOf (along : Along) (x : Value) : R (Option Nat) := do
  match along with
  | .leading => pure (some 0)
  | .axis v => pure (laneAxis v x.rank)
  | .frame v =>
    match laneAxis v 2 with
    | some k => pure (some (1 - k))
    | none => fail .typeErr "lanes of a matrix are rows (ㅏ) or columns (ㅓ)"

def Guard.check (g : Guard) (a : Args) : R Unit := do
  let arg (i : Nat) : R Datum :=
    match a.data[i]? with
    | some d => pure d
    | none => fail .typeErr "this syllable takes more data"
  match g with
  | .hasAxis family i =>
    if let .arr x ← arg i then needsAxis family x
  | .selectable i =>
    if let .arr x ← arg i then
      if x.isScalar then fail .typeErr "select needs a vector or a matrix; a scalar has no units to keep (§5.2)"
  | .vectorOrTable i =>
    if let .arr x ← arg i then
      unless x.rank == 1 do
        fail .typeErr "select with ㅣ keeps elements of a vector; on a matrix the result would be ragged, so select rows (ㅏ) or flatten first (D47.6)"
  | .matrix i =>
    match ← arg i with
    | .arr x =>
      unless x.rank == 2 do
        fail .typeErr "select with ㅏ or ㅓ keeps rows or columns of a matrix; a vector is one row, so select its elements with ㅣ (D47.6)"
    | .table _ => pure ()
    | other => fail .typeErr s!"select with ㅏ or ㅓ keeps rows or columns of a matrix or a table, not {other.kindName}"
  | .noTable i why =>
    if (← arg i) matches .table _ then fail .typeErr why
  | .countParam min =>
    let p ← a.param
    match p.first with
    | .int n => unless p.isScalar && n ≥ min do fail .typeErr s!"this parameter is one Int, at least {min}"
    | _ => fail .typeErr s!"this parameter is one Int, at least {min}"
  | .presentParam =>
    let p ← a.param
    unless p.isScalar && p.hasPresent do fail .typeErr "this parameter is one present value"
  | .keysMeetParam =>
    let keys ← (← arg 0).asArray "the keys"
    let p ← a.param
    if keys.typed && p.typed then
      if let .error _ := unifyTy keys.ty p.ty then
        fail .typeErr s!"{keys.ty.name} keys and {p.ty.name} values: no implicit conversion (D45)"
  | .unaryOperand =>
    if let some p := (← a.operand).prim then
      fail .typeErr s!"{p.symbol} is dyadic here: Garo's math symbols have no monadic meaning (use {p.symbol}| for x {p.symbol} x)"
  | .comparisonOperand =>
    if let some p := (← a.operand).prim then
      unless p == .lt || p == .gt do fail .typeErr "a sort's operand compares: it must return a Bool (D48.4)"
  | .notGroups i =>
    match ← arg i with
    | .groups _ _ | .rowGroups _ _ => fail .typeErr "a Groups value takes the grouped vowel ㅔ: 엠 picks within each group (§6.7)"
    | _ => pure ()
  | .foldApplies f i =>
    let agg ← f.resolve a
    match ← arg i with
    | .arr x => if x.typed then aggTypeCheck agg x.ty
    | .table t => for (_, c) in t.cols do if c.typed then aggTypeCheck agg c.ty
    | _ => pure ()
  | .operandMeetsKeys =>
    if let some p := (← a.operand).prim then
      match ← arg 0, ← arg 1 with
      | .arr k, .arr d => if k.typed && d.typed then p.checkOn k.ty d.ty
      | _, _ => pure ()
  | .pointwiseParam prim v =>
    let p ← a.param
    let d ← arg 0
    let arrays : List Value := match d with
      | .arr x => [x]
      | .table t => t.cols.map (·.2)
      | _ => []
    -- A side with no type yet takes the other's (D108), so the primitive
    -- must apply to that type: `+` with `none on Bools is an error.
    for x in arrays do
      if x.typed || p.typed then
        prim.checkOn (if x.typed then x.ty else p.ty) (if p.typed then p.ty else x.ty)
    if let .arr x := d then
      match v with
      | .trailing | .leading =>
        if p.rank > 1 then fail .typeErr s!"each lane is a vector, so the parameter is a scalar or one vector, not rank {p.rank} (§5.2)"
      | .whole =>
        if p.rank != 0 && x.rank != 0 && p.rank != x.rank then
          fail .typeErr s!"{prim.symbol} between ranks {x.rank} and {p.rank}: only a scalar extends implicitly; align other ranks with lift (ㅂ, §3.1)"
      | _ => pure ()
  | .noAbsentParam =>
    if (← a.param).elems.any Scalar.isAbsent then
      fail .typeErr "this parameter holds an absent value: fill (깊) or skip (닢) it first (D47.5)"
  | .scalarParam =>
    unless (← a.param).isScalar do fail .typeErr "this select criterion takes a scalar parameter"
  | .table i =>
    unless (← arg i) matches .table _ do
      fail .typeErr "projection by a function (어) runs over a table's rows; on an array, map it (기, 가)"
  | .valueGroups i =>
    match ← arg i with
    | .groups _ _ | .rowGroups _ _ => pure ()
    | .partition _ => fail .typeErr "a partition holds positions only: index a column by it first, col[p] (§6.7)"
    | _ => fail .typeErr "a grouped (ㅔ) form takes value groups, col[p] (§6.7)"
  | .array i =>
    let d ← arg i
    unless d matches .arr _ do fail .typeErr s!"this syllable needs an array, not {d.kindName}"
  -- Types first, then counts: a key matrix or a scalar of data is a type
  -- error whatever its length, and only a count that differs is data.
  | .keyedRows =>
    let keys ← (← arg 0).asArray "the keys"
    unless keys.rank == 1 do fail .typeErr "a keyed form's keys are a vector, one key per row"
    match ← arg 1 with
    | .arr d =>
      if d.rank == 0 then fail .typeErr "a keyed form groups the rows of an array, and a scalar has none"
      unless keys.elems.length == d.shape.headD 0 do
        fail .domain "a keyed form needs one key per row of its data (D45.8)"
    | .table t =>
      unless keys.elems.length == t.rows do
        fail .domain "a keyed form needs one key per row of the table (D45.8)"
    | other => fail .typeErr s!"a keyed form groups the rows of an array or a table, not {other.kindName}"
  | .keyVector i =>
    unless (← (← arg i).asArray "the keys").rank == 1 do
      fail .typeErr "the keys are a vector, one key per item"
  | .oneKeyPerItem =>
    let keys ← (← arg 0).asArray "the keys"
    let n ← rowCount (← arg 1)
    unless keys.elems.length == n do
      fail .domain s!"{keys.elems.length} keys for {n} items: one key per item (D45.8)"

/-- The table an aggregation per group gives when there are no groups: the
key, then the aggregate column or columns, empty, with the types the
aggregation gives (§5.5). `none` when there are groups. -/
def emptyGroupAggregate (a : Args) (f : Fold) (d : Datum) : R (Option Datum) := do
  let empty (c : Value) (ty : ElemTy) : Value := { shape := 0 :: c.shape.drop 1, ty, elems := [] }
  match d with
  -- An aggregation of a value group collapses all of it to one value, so
  -- the value column is a vector, whatever the group's cell shape.
  | .groups p col =>
    unless p.members.isEmpty do return none
    let agg ← f.resolve a
    pure (some (.table (Value.ofKeyedValues p.keys { shape := [0], ty := agg.outTy col.ty, elems := [] })))
  | .rowGroups p t =>
    unless p.members.isEmpty do return none
    -- Counting a group of rows counts its rows (D56.4).
    if let .final .cardinality := f then
      return some (.table (Value.ofKeyedValues p.keys { shape := [0], ty := .int, elems := [] }))
    let agg ← f.resolve a
    if t.cols.any (·.1 == "key") then
      fail .typeErr "a group's result has a field named key, which the group's key column takes (D57.2: one name, once)"
    pure (some (.table { cols := ("key", p.keys) :: t.cols.map fun (n, c) => (n, empty c (agg.outTy c.ty)) }))
  | _ => pure none

/-- A bare fold or scan of an array of rank 2 or more by a function that is
not a primitive (D129.2): it travels along the vowel's axis, and each step
hands the function the whole slice there, everything but that axis. The
function's own rank cuts the slice down (D129.3): `F'0` sees numbers. `none`
when the lane kernel applies. A primitive works number by number, so whole
slices would give the same result, and it keeps the lane kernel the fold
proofs are about. -/
def sliceFold (op? : Option Op) (u : Units) (body : Term) (d : Datum) : R (Option Datum) := do
  let some op := op? | return none
  if op.prim.isSome then return none
  let .lanes v := u | return none
  let .agg .operand r .unit := body | return none
  let .arr x := d | return none
  if x.rank < 2 || !(r == .all || r == .prefix) then return none
  let axis ← match v with
    | .trailing => pure (x.rank - 1)
    | .leading => pure 0
    | _ => return none
  let n := x.rank
  -- The traveled axis first: its items are the slices, in order.
  let toFront := axis :: (List.range n).filter (· != axis)
  let y := permute x toFront
  let slices := (List.range (y.shape.headD 0)).map y.item
  let sliceShape := y.shape.drop 1
  let step (acc s : Value) : R Value := do
    (← op.dyadD (.arr acc) (.arr s)).asArray s!"{op.label}'s result"
  match r, slices with
  -- No slice to start from: absent in every place a slice has, as each empty
  -- lane is absent under the lane kernel (D45.3).
  | .all, [] =>
    pure (some (.arr { shape := sliceShape, ty := x.ty, typed := x.typed,
                       elems := List.replicate (prodNat sliceShape) .absent }))
  | .all, s :: rest => pure (some (.arr (← rest.foldlM step s)))
  | _, [] => pure (some d)
  | _, s :: rest =>
    let mut acc := s
    let mut accs : Array Value := #[s]
    for t in rest do
      acc ← step acc t
      unless acc.shape == sliceShape do
        fail .typeErr s!"a scan's function keeps a slice's shape, so each running value can take the slice's place: {op.label} gave shape {acc.shape} on slices of shape {sliceShape} (D129)"
      accs := accs.push acc
    -- Each running value back in its slice's place.
    let back := (List.range n).map fun i => toFront.findIdx (· == i)
    pure (some (.arr (permute (← stack accs.toList) back)))

partial def eval (env : Env) : Term → R Datum
  | .data i =>
    match env.args.data[i]? with
    | some d => pure d
    | none => fail .typeErr "this syllable takes more data"
  | .param => do pure (.arr (← env.args.param))
  | .unit =>
    match env.units with
    | u :: _ => pure u
    | [] => fail .typeErr "no unit here"
  | .other =>
    match env.units with
    | _ :: o :: _ => pure o
    | _ => fail .typeErr "no second unit here"
  | .groupKey =>
    match env.key with
    | some k => pure (.arr (Value.scalar k))
    | none => fail .typeErr "no group key here"
  | .call1 x => do (← env.args.operand).monadD (← eval env x)
  | .call2 x y => do (← env.args.operand).dyadD (← eval env x) (← eval env y)
  | .each u body src => do
    -- A window's size is checked before any unit runs, even when there is none.
    if body matches .agg _ .window _ then discard <| env.args.count "a window size" 1
    let d ← eval env src
    -- Data with no type yet takes the parameter's, as a side with none takes
    -- the other's in pointwise (D108): `긱 `a []` is an empty Sym array.
    let d ← match body, d with
      | .pointwise _ .unit .param, .arr x =>
        if x.typed then pure d else do
          let p ← env.args.param
          pure (if p.typed then .arr { x.coerceTo p.ty with typed := true } else d)
      | .pointwise _ .unit .param, .table t => do
        let p ← env.args.param
        pure (if p.typed then .table { t with cols := t.cols.map fun (n, c) =>
          (n, if c.typed then c else { c.coerceTo p.ty with typed := true }) } else d)
      | _, _ => pure d
    if let some r ← sliceFold env.args.op u body d then return r
    -- A unit function's type restriction holds before any unit runs, so a
    -- typed empty array is checked too (D108): flip takes numbers,
    -- durations and Bools, and normalize numbers.
    let unitArrays : List Value := match d with
      | .arr x => [x]
      | .table t => t.cols.map (·.2)
      | _ => []
    match body with
    | .ufn .flip .unit =>
      for x in unitArrays do
        if x.typed && !(x.ty == .int || x.ty == .float || x.ty == .bool || x.ty == .duration) then
          fail .typeErr s!"깃 on {x.ty.name}: it has no flip (§5.3)"
    | .ufn .normalize .unit =>
      for x in unitArrays do
        if x.typed then needsNumbers "normalize" x.ty
    | _ => pure ()
    -- A lane aggregation meets the data's element type before any unit runs,
    -- so data with no units is checked too (D76.3, D108): `<다` on a table
    -- with no rows still folds Floats by `<`.
    if let .agg f _ .unit := body then
      let agg ← f.resolve env.args
      match d with
      | .arr x => if x.typed then aggTypeCheck agg x.ty
      | .table t => for (_, c) in t.cols do if c.typed then aggTypeCheck agg c.ty
      | _ => pure ()
    -- 깊's value must share a type with a typed array before any cell is
    -- filled, so an empty one is checked too (D76, D108).
    if let .fill .param .unit := body then
      let p ← env.args.param
      let arrays : List Value := match d with
        | .arr x => [x]
        | .table t => t.cols.map (·.2)
        | _ => []
      for x in arrays do
        if x.typed && p.typed then discard <| unifyTy x.ty p.ty
    -- An aggregation over no groups still has the columns its term gives
    -- them: a schema never depends on whether there are rows (D64).
    if let (.groups .table, .agg f .all .unit) := (u, body) then
      if let some r ← emptyGroupAggregate env.args f d then return r
    eachUnit u d (fun d key => eval { env with units := d :: env.units, key } body)
      (laneResult env.args body) (laneKeepsAxis body) (elementResult env.args body)
  | .pairs how body a b => do
    let da ← eval env a
    let db ← eval env b
    -- A pair's element types before its shapes (§5.12): a primitive meets
    -- the two arrays' types, and arrays of two nonzero ranks that differ
    -- never pair element by element, whatever their lengths (a rank is a
    -- type, D76.2).
    let prim : Option Prim ← match body with
      | .pointwise p _ _ => pure (some p)
      | .agg _ _ (.pointwise p _ _) => pure (some p)
      | .call2 _ _ => do pure (← env.args.operand).prim
      | _ => pure none
    if let .arr x := da then
      if let .arr y := db then
        if let some p := prim then
          -- A side with no type yet takes the other's (D108).
          if x.typed || y.typed then
            p.checkOn (if x.typed then x.ty else y.ty) (if y.typed then y.ty else x.ty)
        if how == .zip && x.rank != y.rank && x.rank != 0 && y.rank != 0 then
          fail .typeErr s!"구 pairs arrays of one rank, or a scalar with any; these have ranks {x.rank} and {y.rank} (§5.2)"
    -- A keyed merge pairs two tables' value columns: the primitive meets
    -- their types before any key is merged, so empty tables are checked too.
    let valuesOf : Datum → R (Option Value) := fun d => match how, d with
      | .byKey _, .table _ => do pure (some (← keyedSeries d).2)
      | _, .arr x => pure (some x)
      | _, _ => pure none
    let sides : Option (Value × Value) ← do
      match ← valuesOf da, ← valuesOf db with
      | some x, some y => pure (some (x, y))
      | _, _ => pure none
    if let (some p, some (x, y), .byKey _) := (prim, sides, how) then
      if x.typed || y.typed then
        p.checkOn (if x.typed then x.ty else y.ty) (if y.typed then y.ty else x.ty)
    -- With no pairs, a primitive's result type is the result's (D108):
    -- `<구` on two typed empty arrays is an empty Bool array. Interpolation
    -- works in Floats whatever the inputs (D64), so its sides are Floats.
    let emptyTy : Option ElemTy := match prim, sides with
      | some p, some (x, y) =>
        let (xt, yt) := match how with
          | .aligned _ .interpolate => (ElemTy.float, ElemTy.float)
          | _ => (if x.typed then x.ty else y.ty, if y.typed then y.ty else x.ty)
        some (resultTy p xt yt)
      | _, _ => none
    pairUnits how da db (fun x y => eval { env with units := x :: y :: env.units } body) emptyTy
  | .agg f r src => do
    let d ← eval env src
    -- A table's rows aggregate column by column (a group of rows, D63.5);
    -- counting them needs no values, so it is the row count (D56.4).
    if let .table t := d then
      if let .final .cardinality := f then
        if r == .all then return .arr (Value.scalar (.int t.rows))
      -- Every typed column's type before any lane runs, so a column with no
      -- rows is checked too (D76.3, D108).
      let agg ← f.resolve env.args
      for (_, c) in t.cols do
        if c.typed then aggTypeCheck agg c.ty
      return ← assembleColumns t (← t.cols.mapM fun (n, c) => do
        pure (n, ← eachUnit (.lanes .leading) (.arr c) (fun lane _ => eval { env with units := lane :: env.units } (.agg f r .unit))
          (laneResult env.args (.agg f r .unit)))) (some (r != .all))
    let x ← d.asArray "this syllable"
    let agg ← f.resolve env.args
    if x.typed then aggTypeCheck agg x.ty
    let out := agg.outTy x.ty
    -- A primitive fold's result takes the fold's type, whatever its lanes'
    -- lengths (D76.3): only an Int lane under ÷ widens, to Float. A block's
    -- results keep their own types, so a mix is still caught where they
    -- are assembled; coerceTo would only relabel them.
    let typed (v : Value) : Value := match agg with
      | .fold f => if f.prim.isSome && out == .float then v.coerceTo .float else v
      | _ => v
    match r with
    | .all => pure (.arr (typed (Value.mk' [] out [← aggregate agg x.ty x.elems])))
    | .prefix => pure (.arr (typed (Value.mk' x.shape out (← aggregatePrefix agg x.ty x.elems))))
    | .window =>
      let w ← env.args.count "a window size" 1
      pure (.arr (typed (Value.mk' x.shape out (← aggregateWindow agg x.ty w x.elems))))
  | .gather along src pos => do
    let d ← eval env src
    let p ← (← eval env pos).asArray "the positions"
    match d, along with
    | .arr x, .leading => pure (.arr (← gatherItems x p))
    | .arr x, _ => pure (.arr (← gatherAlong (← along.axisOf x) x p))
    -- A table's axes are a matrix's: rows first, then columns (D63).
    | .table t, _ =>
      match ← along.axisOf { shape := [t.rows, t.cols.length], ty := .int, elems := [] } with
      | some 0 => gatherLeading d p
      | some _ => gatherColumns t p
      | none => pure (.arr (← gatherAlong none (← tableMatrix t "a gather from the flat run") p))
    | other, _ => gatherLeading other p
  | .pointwise p a b => do
    pure (.arr (← pointwise p (← (← eval env a).asArray p.symbol) (← (← eval env b).asArray p.symbol)))
  | .ufn f src => do applyUnitFn f (← eval env src)
  | .replicate n src => do
    pure (.arr (← replicate (← (← eval env n).asArray "김") (← (← eval env src).asArray "김")))
  | .fill d src => do
    pure (.arr (← fill (← (← eval env d).asArray "깊") (← (← eval env src).asArray "깊")))
  | .withinSd k src => do
    pure (.arr (← withinSd (← (← eval env k).asArray "닝") (← (← eval env src).asArray "닝")))
  | .axes op v src => do
    let dims ← if op == .split then env.args.param else pure (Value.vector .int [])
    pure (.arr (← reshapeAxes op v (← (← eval env src).asArray "shape") dims))
  | .concat how a b => do concatData how (← eval env a) (← eval env b)
  | .iota dims => do pure (.arr (iota (← dimsOf (← (← eval env dims).asArray "a shape"))))
  | .constant s dims => do pure (.arr (constant s (← dimsOf (← (← eval env dims).asArray "a shape"))))
  | .identity n => do pure (.arr (← identity (← (← eval env n).asArray "틈")))
  | .powersSeed spec => do pure (.arr (← powersSeed (← (← eval env spec).asArray "틀")))
  | .grade c src => do
    let x ← (← eval env src).asArray "a sort"
    unless x.rank ≤ 1 do fail .typeErr "a grade orders a vector"
    pure (.arr (positionsValue (← grade (← c.resolve env.args) x.elems)))
  | .whereTrue mask => do
    let m ← (← eval env mask).asArray "a criterion"
    -- When the criterion is the data itself (닞), it is a value with a type,
    -- so a typed empty array that is not Bools is refused like any other
    -- (D108). A function's results over no units have no type to check (#68).
    if let .data _ := mask then
      if m.typed && m.ty != .bool then fail .typeErr "닞 takes Bools: a criterion must give a Bool for each unit"
    pure (.arr (positionsValue (← whereTrue m)))
  | .positions k p along src => do
    let x ← match ← eval env src with
      | .arr x => pure x
      | .table t => pure { shape := [t.rows, t.cols.length], ty := .int, elems := [] }
      | other => fail .typeErr s!"no positions in {other.kindName}"
    let n := axisLength x (← along.axisOf x)
    let count (what : String) : R Nat := do
      let v ← (← eval env p).asArray what
      unless v.isScalar do fail .typeErr s!"{what} must be one number"
      countOf what 0 v.first
    match k with
    | .reversed => pure (.arr (reversedPositions n))
    | .first => pure (.arr (firstPositions (← count "님's count") n))
    | .pad => pure (.arr (← padPositions (← count "a length") n))
    | .trim => pure (.arr (← trimPositions (← count "a length") n))
    | .tile => pure (.arr (tilePositions (← count "a length") n))
  | .partition k src => do
    pure (.partition (← partitionBy k env.args.params.head? (← eval env src)))
  | .groupsOf p d => do
    match ← eval env p with
    | .partition part => groupsOf part (← eval env d)
    | other => fail .typeErr s!"col[p] needs a partition, not {other.kindName}"
  | .memberOf k set => do
    pure (.arr (← memberMask (← (← eval env k).asArray "the keys") (← (← eval env set).asArray "the values")))
  | .lookup q k => do
    pure (.arr (← lookupPositions (← (← eval env q).asArray "the queries") (← (← eval env k).asArray "the keys")))
  | .bins b x => do
    pure (.arr (← bins (← (← eval env b).asArray "싲") (← (← eval env x).asArray "싲")))
  | .joinOnKey policy key a b => do
    let (k, kB) ← keyNames (← (← eval env key).asArray "the key")
    joinOnKey policy k kB (← tableArg "a join" (← eval env a)) (← tableArg "a join" (← eval env b))
  | .thetaJoin a b => do
    let f ← env.args.operand
    let s ← tableArg "a join" (← eval env a)
    let t ← tableArg "a join" (← eval env b)
    -- The names meet before any row is compared (§5.12).
    discard <| besideEachOther s t
    pure (.table (← pairedRows s t (← thetaPairs f.dyadD s t)))
  | .crossJoin a b => do
    let s ← tableArg "a cross join" (← eval env a)
    let t ← tableArg "a cross join" (← eval env b)
    pure (.table (← pairedRows s t (crossPairs s.rows t.rows)))
  | .zipRows policy a b => do
    let s ← tableArg "a zip" (← eval env a)
    let t ← tableArg "a zip" (← eval env b)
    -- A name on both sides is a type error whatever the row counts (§5.12).
    discard <| besideEachOther s t
    pure (.table (← pairedRows s t (← zipPairs policy s.rows t.rows)))
  | .setOp op a b => do setOperation op (← eval env a) (← eval env b)
  | .pivot f names src => do
    let t ← tableArg "a pivot" (← eval env src)
    let ns ← (← eval env names).asArray "a pivot's names"
    -- `F매`'s fold has its type before any pair is folded, and its result
    -- columns have that type whether or not a pair repeats (D76.3): a pivot
    -- whose pairs are distinct never applies F.
    let valueTy : Option ElemTy := match ns.elems.getD 2 .absent with
      | .sym v => (t.cols.lookup v).bind fun c => if c.typed then some c.ty else none
      | _ => none
    let (combine, widen) ← match f with
      | .operand => do
        let op ← env.args.operand
        if let some ty := valueTy then aggTypeCheck (.fold op) ty
        let widen := match op.prim, valueTy with
          | some p, some ty => p.typeOn ty ty == some .float && ty == .int
          | _, _ => false
        pure (some op.dyadScalar, widen)
      | .final _ => pure (none, false)
    let out ← pivotTable ns t combine
    let rowName := match ns.elems.getD 0 .absent with
      | .sym r => r
      | _ => ""
    pure (.table (if widen then { cols := out.cols.map fun (n, c) => if n == rowName then (n, c) else (n, c.coerceTo .float) } else out))
  | .unpivot names src => do
    pure (.table (← unpivot (← (← eval env names).asArray "맷's names") (← eval env src)))
  | .oneBool c => do pure (.arr (Value.scalar (.bool (← boolOf "the predicate" (← (← eval env c).asArray "the predicate's result")))))
  | .require g body => do g.check env.args; eval env body
  | .refuse kind why => fail kind why

/-- How many arguments a term gives its function operand, read without running
it: one for `F(u)`; two for `F(u, w)`, a fold or a sort by F, a θ-join and a
pivot by F; `none` when it never calls the operand. No minted term calls it both
ways (all of cells.txt, 2026-12-10), so the first call found answers. -/
partial def Term.operandGets : Term → Option Takes
  | .call1 _ => some .one
  | .call2 _ _ | .thetaJoin _ _ | .agg .operand _ _ | .grade .operand _ | .pivot .operand _ _ => some .two
  | .data _ | .param | .unit | .other | .groupKey | .refuse _ _ => none
  | .agg _ _ s | .ufn _ s | .axes _ _ s | .iota s | .constant _ s | .identity s | .powersSeed s
  | .grade _ s | .whereTrue s | .partition _ s | .oneBool s | .require _ s => s.operandGets
  | .each _ a b | .gather _ a b | .pointwise _ a b | .replicate a b | .fill a b | .withinSd a b
  | .concat _ a b | .positions _ a _ b | .groupsOf a b | .lookup a b | .memberOf a b | .bins a b
  | .crossJoin a b | .zipRows _ a b | .setOp _ a b | .pivot _ a b | .unpivot a b =>
    a.operandGets <|> b.operandGets
  | .pairs _ a b c | .joinOnKey _ a b c => a.operandGets <|> b.operandGets <|> c.operandGets

/-- Run a cell's term on a syllable's arguments. An operand whose form fixes
its argument count meets what the term gives it before any data is read
(§5.12, D131): `(+|)다 [1]` fails as `(+|)다 [1, 2]` does. -/
def run (t : Term) (a : Args) : R Datum := do
  if let some { takes, refusal } := a.op.bind (·.fixed) then
    if let some gets := t.operandGets then
      unless gets == takes do fail .typeErr refusal
  eval { args := a } t

end Garo.Core
