import Garo.Core.Fold
import Garo.Axis

/-
L1, the index algebra: operations that compute positions from data or shape
and never move a value. A sort is a gather along a grade; a filter, a gather
along the positions of the true elements; a group, the positions of each
key's rows; a join, matched pairs of row positions. L2 (Data.lean) turns
positions back into values with one gather.

NOTE: positions are ordinary values, Int vectors, so a program can see and
compute them (§6.7: "every ㅈ-final operator returns positions, and bracket
indexing turns positions back into values"). A position outside the data is
absent when gathered (D50.3), which is how padding, outer joins and failed
lookups get their absent cells without a separate rule.
-/
namespace Garo.Core

/-- A position inside a length-n axis, if it is one (D50.3). -/
def inside (n : Nat) : Scalar → R (Option Nat)
  | .int i => pure (if 0 ≤ i && i < n then some i.toNat else none)
  | .absent => pure none
  | _ => fail .typeErr "a position is a whole number"

def positionsValue (ps : List Nat) : Value :=
  Value.vector .int (ps.map fun i => .int (Int.ofNat i))

/-- Positions 0, 1, 2, … in row-major order, in the given shape. -/
def iota (dims : List Nat) : Value :=
  { shape := dims, ty := .int, elems := (List.range (prodNat dims)).map fun i => .int (Int.ofNat i) }

/-- A count is a one-axis shape; a vector is a shape. -/
def dimsOf (p : Value) : R (List Nat) := do
  unless p.rank ≤ 1 do fail .typeErr "a shape is a count or a vector of dimensions"
  p.elems.mapM (countOf "a dimension")

/-- The length of the axis a gather runs along: the leading axis (`none` reads
the flat run as one axis). -/
def axisLength (x : Value) : Option Nat → Nat
  | some k => x.shape.getD k 0
  | none => x.elems.length

/-- 막 p: the positions 0 … p − 1 along a length-n axis. Those at n and past are
outside, so gathering at them pads with absent cells (D49.2). Pad cannot
shorten (D49.3). -/
def padPositions (p n : Nat) : R Value := do
  if p < n then fail .domain s!"막 {p} cannot shorten an axis of length {n}; trim with 만 (D49.3)"
  pure (iota [p])

/-- 만 p: the first p positions. Trim cannot lengthen (D49.3). -/
def trimPositions (p n : Nat) : R Value := do
  if p > n then fail .domain s!"만 {p} cannot lengthen an axis of length {n}; pad with 막 (D49.3)"
  pure (iota [p])

/-- 맘 p: the positions of a length-n axis, p times over. -/
def tilePositions (p n : Nat) : Value :=
  positionsValue ((List.range (n * p)).map (· % n))

/-- The positions of a length-n axis, last first. -/
def reversedPositions (n : Nat) : Value :=
  positionsValue ((List.range n).reverse)

/-- 님 k: the first k positions of a length-n axis, or all of them. -/
def firstPositions (k n : Nat) : Value :=
  positionsValue (List.range (min k n))

/-! ### Order -/

/-- "a goes before b". -/
abbrev Before := Scalar → Scalar → R Bool

def comparing (p : Prim) : Before := fun a b => do
  match ← scalarBinop p a b with
  | .bool r => pure r
  | _ => fail .typeErr "sorting needs ordered values"

/-- Stable insertion: x goes before the first element it comes before, so it
lands after every element equal to it. -/
def insertStable (before : α → α → R Bool) (x : α) : List α → R (List α)
  | [] => pure [x]
  | y :: ys => do
    if ← before x y then pure (x :: y :: ys)
    else pure (y :: (← insertStable before x ys))

/-- NOTE: every sort is this one definition, a stable insertion under a "comes
before" relation. Stability means equal elements keep their order, so
descending is not reverse-of-ascending when there are ties (D48.1), and the
definition fixes the result even for a comparison that is not a consistent
order, which D30's one-answer rule needs. -/
def sortStable (before : α → α → R Bool) (xs : List α) : R (List α) :=
  xs.foldlM (fun sorted x => insertStable before x sorted) []

def noAbsent (xs : List Scalar) : R Unit :=
  if xs.any Scalar.isAbsent then
    fail .typeErr "sorting compares values, and an absent one has no place: skip it (닢) or fill it (깊) first (D48.5)"
  else pure ()

/-- The positions that sort xs: the grade. -/
def grade (before : Before) (xs : List Scalar) : R (List Nat) := do
  noAbsent xs
  let items := (List.range xs.length).zip xs
  pure ((← sortStable (fun a b => before a.2 b.2) items).map (·.1))

/-! ### Selection -/

def boolOf (what : String) (r : Value) : R Bool :=
  match r.first with
  | .bool b => if r.isScalar then pure b else fail .typeErr s!"{what} must give one Bool per unit"
  | .absent => fail .typeErr s!"{what} is absent for some unit: skip absent elements first (닢) or fill them (깊) (D47.5)"
  | _ => fail .typeErr s!"{what} must return a Bool"

/-- The positions of the true elements of a Bool vector. A criterion that
comes out absent is an error, not a silent drop (D47.5): the program says
whether an absent element is skipped (닢) or filled (깊) before it is
compared. -/
def whereTrue (mask : Value) : R (List Nat) := do
  unless mask.rank ≤ 1 do fail .typeErr "a criterion must give one Bool per unit"
  -- With no unit there is nothing the criterion answered, so an empty mask
  -- passes whatever its type: a function operand's result type is not known
  -- when it never runs (#68).
  unless mask.ty == .bool || !mask.hasPresent do fail .typeErr "a criterion must give a Bool for each unit"
  let keep ← mask.elems.mapM fun s => boolOf "the criterion" (Value.scalar s)
  pure ((List.range keep.length).filter fun i => keep.getD i false)

/-! ### Grouping

A partition holds positions only; content stays in the source columns (D17).
Groups come in first-appearance order of their keys (D35), and the numbered
modes (sessions, chunks, runs, bins) key their groups 0, 1, … -/

def keysEqual (a b : Scalar) : R Bool := do
  match ← scalarBinop .eq a b with
  | .bool r => pure r
  | _ => pure false

/-- Group by a key per row. An absent key is an error: it must be discharged
before grouping (D56.1; D42 rejected SQL's null group). -/
def classify (keys : Value) : R Partition := do
  unless keys.rank == 1 do fail .typeErr "a grouping key is a vector, one key per row"
  -- An enum key's groups are its declared values, in declaration order, empty
  -- ones included: the key set comes from the type, not the data (D24, D67).
  if let .enm t := keys.ty then
    if keys.elems.any Scalar.isAbsent then
      fail .typeErr "an absent grouping key: fill it (깊) or skip the row (닢) first (D56)"
    let positions := List.range keys.elems.length
    let members := (List.range t.values.length).map fun g =>
      positions.filter fun i => match keys.elems.getD i .absent with
        | .enm _ j => j == g
        | _ => false
    return { keys := Value.vector keys.ty ((List.range t.values.length).map (Scalar.enm t)), members, size := keys.elems.length }
  let mut seen : List Scalar := []
  let mut members : List (List Nat) := []
  for (k, i) in keys.elems.zip (List.range keys.elems.length) do
    if k.isAbsent then
      fail .typeErr "an absent grouping key: fill it (깊) or skip the row (닢) first (D56)"
    match ← (List.range seen.length).findM? fun g => keysEqual (seen.getD g .absent) k with
    | some g => members := members.set g (members.getD g [] ++ [i])
    | none =>
      seen := seen ++ [k]
      members := members ++ [[i]]
  pure { keys := Value.vector keys.ty seen, members, size := keys.elems.length }

def numberedPartition (size : Nat) (members : List (List Nat)) : Partition :=
  { keys := Value.vector .int ((List.range members.length).map fun g => .int (Int.ofNat g)),
    members, size }

/-- 첟: a new group starts when adding the next value would push the running
sum past p. The running sum is 닫's own (exact for Ints and Floats, D45.1), so
a session boundary never depends on rounding. -/
def sessions (ty : ElemTy) (p : Scalar) (xs : List Scalar) : R (List (List Nat)) := do
  let mut groups : List (List Nat) := []
  for i in List.range xs.length do
    match groups.getLast? with
    | none => groups := [[i]]
    | some g =>
      let total ← sumOf ty ((g ++ [i]).map fun j => xs.getD j .absent)
      if (← scalarBinop .gt total p) matches .bool true then groups := groups ++ [[i]]
      else groups := groups.dropLast ++ [g ++ [i]]
  pure groups

/-- 첨: n chunks in order, sizes as equal as possible, the larger ones first. -/
def chunks (n size : Nat) : List (List Nat) :=
  let base := size / n
  let extra := size % n
  (List.range n).map fun g =>
    let start := g * base + min g extra
    let len := base + (if g < extra then 1 else 0)
    (List.range len).map (start + ·)

/-- 첫: consecutive runs of equal values. -/
def runs (xs : List Scalar) : R (List (List Nat)) := do
  let mut groups : List (List Nat) := []
  for (x, i) in xs.zip (List.range xs.length) do
    match groups.getLast? with
    | some g =>
      if ← keysEqual (xs.getD (g.getLast?.getD 0) .absent) x then groups := groups.dropLast ++ [g ++ [i]]
      else groups := groups ++ [[i]]
    | none => groups := [[i]]
  pure groups

/-- 청: n bins of equal frequency, by each value's rank (stable). -/
def quantileBins (n : Nat) (x : Value) : R (List (List Nat)) := do
  let order ← grade (comparing .lt) x.elems
  let len := order.length
  let binOf := (order.zip (List.range len)).map fun (row, rank) => (row, rank * n / len)
  pure ((List.range n).map fun b => ((binOf.filter (·.2 == b)).map (·.1)).mergeSort (· ≤ ·))

/-! ### Search -/

/-- 싲 b x: each element's bin among the ascending boundaries b, counted as the
boundaries at or below it, so a boundary belongs to the bin it opens
(left-closed, D35; D56.7). -/
def bins (bounds x : Value) : R Value := do
  unless bounds.rank == 1 do fail .typeErr "싲 takes a vector of boundaries"
  noAbsent bounds.elems
  let bs := bounds.elems
  for (lo, hi) in bs.zip (bs.drop 1) do
    -- The boundaries are a parameter, known before the data (D76.2).
    if ← comparing .gt lo hi then fail .typeErr "싲's boundaries must ascend (D56.7)"
  -- The boundaries meet the data's type before any element is placed, so an
  -- empty typed array is checked too (D76.2, D108).
  if x.typed && bounds.typed && !bs.isEmpty then Prim.le.checkOn bounds.ty x.ty
  let es ← x.elems.mapM fun e => do
    if e.isAbsent then return Scalar.absent
    let below ← bs.filterM fun b => comparing .le b e
    pure (Scalar.int (Int.ofNat below.length))
  pure { x with ty := .int, elems := es, typed := true }

/-- For each key, whether it is one of the values in `set`: membership,
SQL's `IN`, and equality when the set is one value (D75). An absent key or
value is an error, not a silent false (D47.5): discharge it first. -/
def memberMask (keys set : Value) : R Value := do
  if keys.elems.any Scalar.isAbsent || set.elems.any Scalar.isAbsent then
    fail .typeErr "an absent key or value in a membership test: fill it (깊) or skip it (닢) first (D47.5)"
  -- The types must meet even with no key to compare, so an empty input
  -- does not let an ill-typed membership through (D45).
  if let .error _ := unifyTy keys.ty set.ty then
    fail .typeErr s!"a membership test between {keys.ty.name} keys and {set.ty.name} values: no implicit conversion (D45)"
  let mask ← keys.elems.mapM fun k => do pure (Scalar.bool (← set.elems.anyM (keysEqual k)))
  pure { shape := keys.shape, ty := .bool, elems := mask }

/-- 앰's positions: where each query's key is, absent where it is not (D38:
a lookup that finds nothing is an expected failure). The keys must be
unique, or a lookup would be ambiguous (D50.4). -/
def lookupPositions (queries keys : Value) : R Value := do
  unless keys.rank == 1 do fail .typeErr "the keys of a lookup are a vector, one key per item"
  -- The queries' and keys' types meet before the keys are checked for
  -- duplicates (§5.12).
  match queries.elems.find? (!·.isAbsent), keys.elems.find? (!·.isAbsent) with
  | some q, some k => discard <| scalarBinop .eq q k
  | _, _ => pure ()
  let ks := keys.elems
  for i in [0:ks.length] do
    for j in [i + 1:ks.length] do
      if ← keysEqual ks[i]! ks[j]! then
        fail .domain s!"the key {ks[i]!.render} appears twice, so a lookup is ambiguous (D50.4)"
  let found ← queries.elems.mapM fun q => do
    match ← (List.range ks.length).findM? fun i => keysEqual q (ks.getD i .absent) with
    | some i => pure (Scalar.int (Int.ofNat i))
    | none => pure .absent
  pure { shape := queries.shape, ty := .int, elems := found }

/-! ### Rows of two tables

A join, a cross join and a zip all pair rows: each yields (row of A, row of
B) position pairs, none where a side has no partner, and L2 gathers both
tables at them. Rows come left-major: A's order, each A row's matches in B's
order, and B's unmatched rows last (D35, D57.3). -/

/-- The unmatched-row policies of an equi-join (D21, D57.4). -/
inductive JoinPolicy where
  | inner | left | right | full | anti | pairs
  deriving Repr, BEq

/-- For each A row, its matching B rows, and the pairs the policy keeps. -/
def joinPairs (policy : JoinPolicy) (ka kb : List Scalar) : R (List (Option Nat × Option Nat)) := do
  let perA ← (List.range ka.length).mapM fun i => do
    pure (i, ← (List.range kb.length).filterM fun j => keysEqual (ka.getD i .absent) (kb.getD j .absent))
  let matched := perA.flatMap fun (i, js) => js.map fun j => (some i, some j)
  let hitB := matched.filterMap (·.2)
  let unmatchedB := ((List.range kb.length).filter (!hitB.contains ·)).map fun j => ((none : Option Nat), some j)
  let leftMajor (keepA : Bool) := perA.flatMap fun (i, js) =>
    if js.isEmpty then (if keepA then [(some i, (none : Option Nat))] else []) else js.map fun j => (some i, some j)
  pure (match policy with
    | .left => leftMajor true
    | .right => leftMajor false ++ unmatchedB
    | .full => leftMajor true ++ unmatchedB
    | .anti => (perA.filter (·.2.isEmpty)).map fun (i, _) => (some i, (none : Option Nat))
    | .inner | .pairs => matched)

/-- Every pair, A's rows in order (the cross join 좀). -/
def crossPairs (na nb : Nat) : List (Option Nat × Option Nat) :=
  (List.range na).flatMap fun i => (List.range nb).map fun j => (some i, some j)

/-- Zip by position: 짐 equal counts, 진 keep A's rows, 직 keep B's, 징 both (D57.5). -/
inductive ZipPolicy where
  | equal | keepA | keepB | keepBoth
  deriving Repr, BEq

def zipPairs (policy : ZipPolicy) (na nb : Nat) : R (List (Option Nat × Option Nat)) := do
  if policy == .equal && na != nb then
    fail .domain s!"짐 zips equal row counts; these have {na} and {nb} (D45.8)"
  let n := match policy with
    | .keepB => nb
    | .keepBoth => max na nb
    | _ => na
  let rowAt (rows i : Nat) : Option Nat := if i < rows then some i else none
  pure ((List.range n).map fun i => (rowAt na i, rowAt nb i))

/-! ### Distinct rows (D59) -/

def sameRow (a b : List Scalar) : R Bool := do
  if a.length != b.length then return false
  (a.zip b).allM fun (x, y) => keysEqual x y

inductive SetOp where
  | union | intersect | except
  deriving Repr, BEq

/-- 즏 즌 즛 on the rows of A followed by the rows of B (the first nA): the
positions kept, distinct rows in first-appearance order (D35). -/
def setPositions (op : SetOp) (rows : List (List Scalar)) (nA : Nat) : R (List Nat) := do
  if rows.any (·.any Scalar.isAbsent) then
    fail .typeErr "a set operation compares whole rows, and an absent cell has no equality: discharge it first (D59)"
  let isFirst (i : Nat) : R Bool := do
    pure !(← (List.range i).anyM fun j => sameRow (rows.getD j []) (rows.getD i []))
  let inB (i : Nat) : R Bool := (List.range (rows.length - nA)).anyM fun j =>
    sameRow (rows.getD (nA + j) []) (rows.getD i [])
  (List.range rows.length).filterM fun i => do
    match op with
    | .union => isFirst i
    | .intersect => pure (i < nA) <&&> isFirst i <&&> inB i
    | .except => pure (i < nA) <&&> isFirst i <&&> (do pure !(← inB i))

/-! ### Axes -/

/-- Permute axes: output axis i is input axis perm[i]. -/
def permute (x : Value) (perm : List Nat) : Value :=
  let shape := perm.map (x.shape.getD · 0)
  let strides := (List.range x.rank).map fun i => prodNat (x.shape.drop (i + 1))
  let arr := x.elems.toArray
  let elems := (List.range (prodNat shape)).map fun idx =>
    let coords := (List.range shape.length).map fun i => (idx / prodNat (shape.drop (i + 1))) % shape.getD i 1
    let src := (List.range perm.length).foldl (fun acc i => acc + coords.getD i 0 * strides.getD (perm.getD i 0) 0) 0
    arr.getD src .absent
  { x with shape, elems }

end Garo.Core
