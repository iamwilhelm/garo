import Garo.Core.Index

/-
L2, the data core: the operations that move and combine values. There are
few of them:

  gather     read values at positions (L1 computes the positions)
  each       run a function on every unit the vowel names, and put the
             results back in place
  pairs      run a function on pairs of units from two data
  aggregate  collapse a lane along a relation (Fold.lean)
  concat     the rows of one datum after another's

The rest of this file is what the finals name for one unit (map's flip,
normalize, fill, …), the alignments lift and the keyed merges need, and how a
table's rows are put together after a join.

NOTE: `each` is where the vowel's meaning lives, once (D39: a vowel means the
same in every family). The family supplies the function; `each` cuts the
data into units and assembles the results, so a reduce (a scalar per lane),
a scan (a lane per lane) and a map (any shape per unit) share one assembly:
each result takes its unit's place.
-/
namespace Garo.Core

def needsAxis (family : String) (x : Value) : R Unit :=
  if x.isScalar then
    fail .typeErr s!"{family} needs an array of rank ≥ 1; a scalar has no axis (§5.2)"
  else pure ()

/-- Results stacked after a frame: frame ++ the results' one shape. Stacking
unifies their types as an array literal does (an Int among Floats becomes a
Float), and results of different shapes are an error, since arrays are
rectangular (D46.2). A result with no type yet keeps the first result's. The
stacked results are computed, so they have a type (D108). -/
def stackAfter (frame : List Nat) (fallback : ElemTy) (rs : List Value) : R Value := do
  match rs with
  | [] => pure { shape := frame, ty := fallback, elems := [] }
  | r :: _ =>
    let s ← stack rs
    let ty := if rs.any Value.typed then s.ty else r.ty
    pure { s with shape := frame ++ s.shape.drop 1, ty, typed := true }

/-- Results stacked after a frame, where a result may be a record: records
stack into a table's rows (D62.3: a record is one row), so a map whose
function returns a record makes a table. Records need a one-axis frame and
one schema, the same field names in the same order (D64).

NOTE: with no units there is no record to read a schema from, so the
result is an empty array; a static pass would know the schema from F's type. -/
def stackUnits (frame : List Nat) (fallback : ElemTy) (rs : List Datum) : R Datum := do
  match rs.head? with
  | some (.record fs) =>
    unless frame.length == 1 do
      fail .typeErr s!"records stack along one axis into a table's rows (D62.3), and these units have a frame of shape {frame}"
    let names := fs.map (·.1)
    let fields ← rs.mapM fun r => match r with
      | .record gs =>
        if gs.map (·.1) == names then pure (gs.map (·.2))
        else fail .typeErr "the records have different fields; the results share one schema (D64)"
      | other => fail .typeErr s!"some results are records and some are {other.kindName}"
    -- A field with no present value keeps its own type, as an array result
    -- does (stackAfter): `stack` alone would make it an Int column, so a
    -- map of G over F's records would see other types than G of F (D81).
    let cols ← (List.range names.length).mapM fun c => do
      pure (names.getD c "", ← stackAfter [fields.length] .int (fields.map fun f => f.getD c default))
    pure (.table { cols })
  | _ => pure (.arr (← stackAfter frame fallback (← rs.mapM (·.asArray "a unit's result"))))

/-! ### Gather -/

/-- The positions a gather reads, each inside a length-n axis or not (D50.3). -/
def positionsIn (n : Nat) (pos : Value) : R (List (Option Nat)) :=
  pos.elems.mapM (inside n)

/-- The items of x (its cells along the leading axis) at the positions, in the
positions' shape; a position outside gives an item of absent cells. -/
def gatherItems (x : Value) (pos : Value) : R Value := do
  needsAxis "a gather" x
  let size := prodNat (x.shape.drop 1)
  let ps ← positionsIn (x.shape.headD 0) pos
  let elems := ps.flatMap fun
    | some i => (x.item i).elems
    | none => List.replicate size .absent
  pure { shape := pos.shape ++ x.shape.drop 1, ty := x.ty, elems }

/-- Gather along axis k: every lane along k gives up the elements at the
positions, which take the axis's place (so picking along the leading axis
of a matrix gives rows). `none` gathers from the flat run. -/
def gatherAlong (k : Option Nat) (x pos : Value) : R Value := do
  needsAxis "a gather" x
  let pickFrom (lane : List Scalar) : R (List Scalar) := do
    let arr := lane.toArray
    pure ((← positionsIn lane.length pos).map fun | some i => arr.getD i .absent | none => .absent)
  match k with
  | none => pure { shape := pos.shape, ty := x.ty, elems := ← pickFrom x.elems }
  | some k =>
    let picked ← (lanes x.shape k x.elems).mapM pickFrom
    let (shape, elems) := assemble x.shape k pos.shape picked
    pure { shape, ty := x.ty, elems }

/-- Rows of a table at the positions: one position gives the row as a record
(D55.3), a vector of them a table. -/
def gatherRows (t : Table) (pos : Value) : R Datum := do
  let ps ← positionsIn t.rows pos
  let picked := t.pick ps
  if pos.isScalar then pure (picked.row 0) else pure (.table picked)

/-- Some groups of value groups, in the positions' order: SQL's HAVING keeps
groups the way a filter keeps rows. -/
def gatherGroups (p : Partition) (col : Value) (pos : Value) : R Datum := do
  let ps ← positionsIn p.members.length pos
  let ps ← ps.mapM fun | some i => pure i | none => fail .domain "a position outside the groups"
  let keys := ps.map fun i => p.keys.elems.getD i .absent
  pure (.groups { keys := { p.keys with shape := [keys.length], elems := keys },
                  members := ps.map fun i => p.members.getD i [], size := p.size } col)

/-- Gather along the leading axis of any datum: items of an array, rows of a
table, groups of value groups. -/
def gatherLeading (d : Datum) (pos : Value) : R Datum := do
  match d with
  | .arr x => pure (.arr (← gatherItems x pos))
  | .table t => gatherRows t pos
  | .groups p col => gatherGroups p col pos
  | .rowGroups p t =>
    match ← gatherGroups p (positionsValue (List.range p.size)) pos with
    | .groups q _ => pure (.rowGroups q t)
    | other => pure other
  | other => fail .typeErr s!"cannot gather from {other.kindName}"

/-! ### Tables as matrices with names (D63) -/

/-- A flat table whose columns share an element type, as its n × k matrix,
column j the matrix's column j (§2.2.2). A table's row is a record; a family
that needs a row, or every cell, as an array needs this (D63.1). -/
def tableMatrix (t : Table) (what : String) : R Value := do
  for (name, c) in t.cols do
    unless c.rank == 1 do
      fail .typeErr s!"{what} needs the rows as arrays, and the column {name} has shaped cells: only a flat table is a matrix (§2.2.2)"
  -- The shared type comes from every column's type, present cells or not
  -- (D64); a column with nothing present whose type is only a default
  -- (an absent literal) takes the others'.
  let ty ← match t.cols with
    | [] => pure ElemTy.int
    | (_, c) :: rest => rest.foldlM (fun ty (name, d) =>
        match unifyTy ty d.ty with
        | .ok u => pure u
        | .error _ =>
          if !d.typed then pure ty
          else if t.cols.all (fun (n, e) => n == name || !e.typed) then pure d.ty
          else fail .typeErr s!"{what} needs the rows as arrays, so the columns share one type (D63.1): the column {name} is {d.ty.name}, the others {ty.name}") c.ty
  let cs := t.cols.map fun (_, c) => (c.coerceTo ty).elems
  pure { shape := [t.rows, t.cols.length], ty, elems := (List.range t.rows).flatMap fun i => cs.map (·.getD i .absent) }

/-- An n × k matrix as a table with these k names. -/
def Table.ofMatrix (names : List String) (m : Value) : Table :=
  let (n, k) := (m.shape.headD 0, names.length)
  { cols := (List.range k).map fun j =>
      (names.getD j "", { shape := [n], ty := m.ty, elems := (List.range n).map fun i => m.elems.getD (i * k + j) .absent }) }

/-- Column j of an array whose first two axes are rows and columns: its
cells keep the trailing axes. -/
def columnOf (m : Value) (j : Nat) : Value :=
  let (n, k) := (m.shape.headD 0, m.shape.getD 1 0)
  let cell := m.shape.drop 2
  let size := prodNat cell
  { shape := n :: cell, ty := m.ty,
    elems := (List.range n).flatMap fun i => (m.elems.drop ((i * k + j) * size)).take size }

/-- A result whose first two axes are the table's rows and columns takes the
table's names back, its cells keeping any trailing axes (D63.2). -/
def namesBack (t : Table) (r : Datum) : Datum :=
  match r with
  | .arr v =>
    if v.shape.take 2 == [t.rows, t.cols.length] then
      .table { cols := (List.range t.cols.length).map fun j => ((t.cols.map (·.1)).getD j "", columnOf v j) }
    else r
  | other => other

/-- Each column's result, under its name: a table when every result keeps the
rows (a scan, a map that keeps the length), a record when none does (a
reduction down the columns, `덛 t`, D63.2).

NOTE: whether a result keeps the rows is the term's to say (`keepsRows`),
never the data's (D64): a replicate count equal to the row count must not
turn a record into a table. Only a function operand's result, whose type
this interpreter does not know, is read from its shape. -/
def assembleColumns (t : Table) (results : List (String × Datum)) (keepsRows : Option Bool := none) : R Datum := do
  let keeps (d : Datum) : Bool := match keepsRows, d with
    | some b, _ => b
    | none, .arr v => v.rank ≥ 1 && v.shape.headD 0 == t.rows
    | none, _ => false
  let arrays ← results.mapM fun (n, d) => do pure (n, ← d.asArray s!"the column {n}'s result")
  if results.all (keeps ·.2) then pure (.table { cols := arrays })
  else if results.all (!keeps ·.2) then pure (.record arrays)
  else fail .typeErr "some columns' results keep the rows and some do not, and the results share one type (D64)"

/-- Columns of a table by position or by name (§2.2.1's 암): one gives the
column, a vector of them projects, in the parameter's order. -/
def gatherColumns (t : Table) (pos : Value) : R Datum := do
  let k := t.cols.length
  let pick (s : Scalar) : R (String × Value) := do
    match s with
    | .int i =>
      match t.cols[i.toNat]? with
      -- The columns are the schema, so a position past them is a type
      -- error; only rows are data (D64).
      | some c => if i ≥ 0 then pure c else fail .typeErr s!"there is no column {i}: the table has {k} (0 to {k - 1})"
      | none => fail .typeErr s!"there is no column {i}: the table has {k} (0 to {k - 1})"
    | .sym n | .text n =>
      match t.cols.lookup n with
      | some c => pure (n, c)
      | none => fail .typeErr s!"the table has no column {n}"
    | .enm e j => match t.cols.lookup (e.values.getD j "") with
      | some c => pure (e.values.getD j "", c)
      | none => fail .typeErr s!"the table has no column {e.values.getD j ""}"
    | _ => fail .typeErr "a column is picked by its position (an Int) or its name (a Sym)"
  if pos.isScalar then return .arr (← pick pos.first).2
  let cols ← pos.elems.mapM pick
  unless (cols.map (·.1)).eraseDups.length == cols.length do
    fail .typeErr "a projection names a column twice, and a table has each name once (D57.2)"
  pure (.table { cols })

/-! ### Units -/

/-- How the results for each group come back (D56.2, D56.3). -/
inductive Back where
  /-- One result per group, as the table {key, value}. -/
  | table
  /-- One result per group, as a plain array (a criterion per group). -/
  | vector
  /-- Each group's results back in its rows' places. -/
  | inPlace
  deriving Repr, BEq

/-- What one unit of data is: the vowel's meaning. -/
inductive Units where
  /-- ㅣ: each element, as a scalar. -/
  | elements
  /-- ㅏ ㅓ: each lane along the vowel's axis. ㅡ: the flat run as one lane,
  and a result as long as the run takes the array's shape. -/
  | lanes (v : Vowel)
  /-- The shaped array as one unit (map's ㅡ: F sees the whole array). -/
  | whole
  /-- The items along the leading axis: a vector's elements, a matrix's
  rows, a table's rows as records. -/
  | items
  /-- ㅏ for a function operand: a matrix's rows, a table's rows as records
  (D63.1). A final that needs the row as an array takes `lanes ㅏ`. -/
  | rows
  /-- ㅡ for a final: the whole array, and a table as its matrix (D63.1),
  since the final needs every cell as one array. A function operand sees a
  table whole (`whole`). -/
  | flat
  /-- Each group of value groups (ㅔ), or of a bare partition's positions. -/
  | groups (back : Back)
  deriving Repr, BEq

/-- Group g's items of col (its major cells, in row order). -/
def groupValues (p : Partition) (col : Value) : List Value :=
  p.members.map col.gather

/-- One result per row: group g's result has one item per row of the group,
and item j goes back to the group's j-th row (the scatter that closes the
loop, §4.8). A result of another length is an error, not a guess: a dispatch
arm keeps its group's rows (D73). -/
def scatterRows (p : Partition) (fallback : Value) (results : List Value) : R Value := do
  let filled := (p.members.zip results).filter fun (m, _) => !m.isEmpty
  for (m, r) in filled do
    unless r.rank ≥ 1 && r.shape.headD 0 == m.length do
      fail .domain s!"each group's result has one item per row of the group (§4.8, D73): a group of {m.length} rows gave shape {r.shape}; for one value per group, use the grouped form on value groups (게)"
  let cell := ((filled.head?.map fun (_, r) => r.shape.drop 1)).getD (fallback.shape.drop 1)
  unless filled.all (fun (_, r) => r.shape.drop 1 == cell) do
    fail .typeErr "the groups' results have different item shapes: the arms give one type (D23.4)"
  let tys := (filled.filter (·.2.typed)).map (·.2.ty)
  let ty ← match tys with
    | [] => pure ((filled.head?.map (·.2.ty)).getD fallback.ty)
    | t :: ts => ts.foldlM unifyTy t
  let placed := filled.flatMap fun (m, r) =>
    let r := r.coerceTo ty
    (List.range m.length).map fun j => (m.getD j 0, (r.item j).elems)
  let size := prodNat cell
  let elems := (List.range p.size).flatMap fun i =>
    ((placed.find? (·.1 == i)).map (·.2)).getD (List.replicate size .absent)
  pure { shape := p.size :: cell, ty, elems }

/-- Each group's result, a table of the group's rows with one set of columns,
back in the rows' places (dispatch over a table, §4.8, D73). -/
def scatterTableRows (p : Partition) (t : Table) (results : List (Option Datum)) : R Table := do
  let filled := (p.members.zip results).filterMap fun (m, r) => r.map (m, ·)
  let tables ← filled.mapM fun (m, r) => do
    match r with
    | .table s =>
      unless s.rows == m.length do
        fail .domain s!"each group's result has one row per row of the group (§4.8, D73): a group of {m.length} rows gave {s.rows}"
      pure (m, s)
    | other => fail .typeErr s!"a group of a table's rows gives back a table of those rows, not {other.kindName} (D73)"
  let names := match tables.head? with
    | some (_, s) => s.cols.map (·.1)
    | none => t.cols.map (·.1)
  unless tables.all (fun (_, s) => s.cols.map (·.1) == names) do
    fail .typeErr "the groups' results have different columns: the arms give one schema (D23.4, D64)"
  let cols ← names.mapM fun name => do
    let parts := tables.map fun (m, s) => (m, (s.cols.lookup name).getD default)
    let fallback := match t.cols.lookup name with
      | some c => c
      | none => (parts.head?.map (·.2)).getD default
    let groupsOfRows : Partition := { p with members := parts.map (·.1) }
    let byGroup := (p.members.map fun m => (parts.find? (·.1 == m)).map (·.2))
    pure (name, ← scatterRows { groupsOfRows with members := p.members } fallback
      (byGroup.zip p.members |>.map fun (r, m) => r.getD { fallback with shape := m.length :: fallback.shape.drop 1, elems := [] }))
  pure { cols }

/-- What `eachUnit`'s termination counts: a table is cut into its columns or
its matrix, and the rows unit into items or lanes, so each counts more than
what it becomes. -/
def datumWeight : Datum → Nat
  | .table _ => 2
  | _ => 0

def unitsWeight : Units → Nat
  | .rows => 1
  | _ => 0

/-- What one unit's result looks like when there is no unit to run f on
(D109). The term says it for every complete syllable (`empty`, `emptyElem`);
for a function operand nothing does, so f runs once on a stand-in made of
absent cells, the value Garo pads with, and only the shape and type of what
it gives are kept. APL, J, BQN and pandas learn an empty result's shape the
same way. f cannot be seen to run: Garo's expression functions are pure
(§10's one-way write rule). When f fails on the stand-in, the shape cannot
be known and the map fails, naming the open question (#77). -/
def standIn (f : Datum → Option Scalar → R Datum) (unit : Value) : R Datum :=
  match f (.arr unit) none with
  | .ok r => pure r
  | .error e => fail e.kind s!"there is no unit to run the function on, and it fails on a stand-in of absent cells, so the result's shape is not known (D109, open question #77): {e.msg}"

/-- A unit's result with no units: zero of what the stand-in gave, after the
frame. A record gives a table with no rows and the record's fields. The
result is computed, so it has a type, as `stackAfter` gives the units'
results one (D108). -/
def noUnitsOf (frame : List Nat) (r : Datum) : R Datum :=
  match r with
  | .arr v => pure (.arr { shape := frame ++ v.shape, ty := v.ty, elems := [] })
  | .record fs =>
    if frame.length == 1 then
      pure (.table { cols := fs.map fun (n, v) => (n, { v with shape := 0 :: v.shape, elems := [], typed := true }) })
    else fail .typeErr s!"records stack along one axis into a table's rows (D62.3), and these units have a frame of shape {frame}"
  | other => fail .typeErr s!"a unit's result is a value or a record, not {other.kindName}"

/-- Run f on every unit and put the results back in place. f also gets the
unit's group key, when the units are groups.

NOTE: with no lanes at all (a 0 × 3 matrix has no rows), no result says what
shape a lane's result has, so `empty n ty` gives it: the cell a length-n lane
of type ty would produce, read from the cell's term. A function operand's
term says nothing, so f runs once on a stand-in lane of absent cells, and
only the shape and type it gives are kept (`standIn`, D109).

NOTE: total, not `partial`, so that proofs can reason about it
(Proofs/Fusion.lean). It calls itself only to go from a table to its
columns or matrix, from rows to items, and from rows on an array to its
lanes, so a table counting 2 and the rows unit 1 decreases on every call. -/
def eachUnit (u : Units) (d : Datum) (f : Datum → Option Scalar → R Datum)
    (empty : Nat → ElemTy → R (Option (List Nat × ElemTy)) := fun _ _ => pure none)
    (keepsLane : Option Bool := none)
    (emptyElem : ElemTy → R (Option (List Nat × ElemTy)) := fun _ => pure none) : R Datum := do
  let call (unit : Datum) (key : Option Scalar) : R Value := do
    (← f unit key).asArray "a unit's result"
  match u, d with
  -- On a table (D63): ㅣ and ㅓ run on each column, under its name; ㅏ and ㅡ
  -- on the matrix the table is, its names coming back on a result of the
  -- matrix's shape; a function operand on ㅏ gets each row as a record.
  -- ㅣ on a table is each cell (§2.2.1): a flat column's elements, a shaped
  -- column's items, whole. With no rows, the term gives the cell's shape.
  | .elements, .table t =>
    let cellsOf (c : Value) : R Datum := do
      if c.rank ≤ 1 then return ← eachUnit .elements (.arr c) f empty none emptyElem
      if c.shape.headD 0 == 0 then
        if let some (pShape, ty) ← emptyElem c.ty then
          let cell := c.shape.drop 1
          let cell := if pShape.isEmpty then cell else if cell.isEmpty then pShape else cell
          return .arr { shape := 0 :: cell, ty, elems := [] }
      eachUnit .items (.arr c) f empty
    assembleColumns t (← t.cols.mapM fun (n, c) => do pure (n, ← cellsOf c)) (some true)
  | .lanes .leading, .table t =>
    assembleColumns t (← t.cols.mapM fun (n, c) => do pure (n, ← eachUnit (.lanes .leading) (.arr c) f empty)) keepsLane
  -- The names come back when the term keeps each row as a row (a scan, a
  -- sort, a pointwise final), never because a result's lengths happen to
  -- match the table's (D64); only an operand's result is read by its shape.
  | .lanes v, .table t =>
    let r ← eachUnit (.lanes v) (.arr (← tableMatrix t "this syllable")) f empty keepsLane
    pure (if keepsLane == some false then r else namesBack t r)
  | .rows, .table t => eachUnit .items (.table t) f empty
  | .rows, other => eachUnit (.lanes .trailing) other f empty
  | .flat, .table t =>
    let r ← f (.arr (← tableMatrix t "this syllable")) none
    pure (if keepsLane == some false then r else namesBack t r)
  | .flat, _ => f d none
  | _, _ =>
  match u with
  | .whole => f d none
  | .rows | .flat => fail .typeErr "unreachable: rows and flat are handled above"
  | .elements =>
    let x ← d.asArray "this syllable"
    -- With no elements, the term says what one element's result would be,
    -- so an empty column keeps the cell shape its type gives (D64).
    if x.elems.isEmpty then
      if let some (cell, ty) ← emptyElem x.ty then
        return .arr { shape := x.shape ++ cell, ty, elems := [] }
      -- A function operand: its result's shape comes from one run on an
      -- absent cell of the array's type (D109).
      return ← noUnitsOf x.shape (← standIn f { shape := [], ty := x.ty, elems := [.absent], typed := x.typed })
    -- Each element keeps its array's type, absent ones too: an absent
    -- scalar alone would default to Int (D45), and a fill of a Float
    -- column would then give Ints where it had cells and Floats where not.
    stackUnits x.shape x.ty (← x.elems.mapM fun s => f (.arr { shape := [], ty := x.ty, elems := [s] }) none)
  | .lanes v =>
    let x ← d.asArray "this syllable"
    match laneAxis v x.rank with
    | none =>
      let r ← call (.arr (Value.vector x.ty x.elems)) none
      pure (.arr (if r.shape == [x.elems.length] then { r with shape := x.shape } else r))
    | some k =>
      needsAxis "this syllable" x
      let ls := lanes x.shape k x.elems
      if ls.isEmpty then
        if let some (cell, ty) ← empty (x.shape.getD k 0) x.ty then
          let (shape, elems) := assemble x.shape k cell []
          return .arr { shape, ty, elems }
        -- A function operand: one run on a lane of absent cells, as long as a
        -- lane would be, gives its result's shape and type (D109):
        -- `{x + [10, 20]}가` on a matrix with no rows is a 0 × 2 matrix.
        let n := x.shape.getD k 0
        let r ← standIn f { shape := [n], ty := x.ty, elems := List.replicate n .absent, typed := x.typed }
        match r with
        | .record _ =>
          if x.rank == 2 then return ← noUnitsOf [0] r
          else fail .typeErr "records stack along one axis into a table's rows (D62.3); these lanes are not along one"
        | _ =>
          let v ← r.asArray "a unit's result"
          let (shape, _) := assemble x.shape k v.shape []
          return .arr { shape, ty := v.ty, elems := [] }
      let results ← ls.mapM fun l => f (.arr (Value.vector x.ty l)) none
      -- A record per lane of a matrix is a row of a table, one per lane.
      if results.any (· matches .record _) then
        if x.rank == 2 then return ← stackUnits [results.length] x.ty results
        else fail .typeErr "records stack along one axis into a table's rows (D62.3); these lanes are not along one"
      let rs ← results.mapM (·.asArray "a unit's result")
      let r ← stackAfter [rs.length] x.ty rs
      let cell := r.shape.drop 1
      let cells := (List.range rs.length).map fun i => (r.elems.drop (i * prodNat cell)).take (prodNat cell)
      let (shape, elems) := assemble x.shape k cell cells
      pure (.arr { shape, ty := r.ty, elems })
  | .items =>
    match d with
    | .table t =>
      stackUnits [t.rows] .int (← (List.range t.rows).mapM fun i => f (t.row i) none)
    | .arr x =>
      needsAxis "this syllable" x
      let n := x.shape.headD 0
      stackUnits [n] x.ty (← (List.range n).mapM fun i => f (.arr (x.item i)) none)
    | other => fail .typeErr s!"cannot take the items of {other.kindName}"
  | .groups back =>
    -- A table's groups are sub-tables, and their results go back in rows.
    if let .rowGroups p t := d then
      let units := p.members.map fun m => Datum.table (t.pick (m.map some))
      return ← match back with
        | .table =>
          match ← stackUnits [p.keys.elems.length] .int (← (units.zip p.keys.elems).mapM fun (g, k) => f g (some k)) with
          | .table r =>
            if r.cols.any (·.1 == "key") then
              fail .typeErr "a group's result has a field named key, which the group's key column takes (D57.2: one name, once)"
            pure (.table { cols := ("key", p.keys) :: r.cols })
          | other => pure (.table (Value.ofKeyedValues p.keys (← other.asArray "a group's result")))
        | .vector => stackUnits [p.keys.elems.length] .int (← (units.zip p.keys.elems).mapM fun (g, k) => f g (some k))
        | .inPlace =>
          let rs ← ((units.zip p.keys.elems).zip p.members).mapM fun ((g, k), m) =>
            if m.isEmpty then pure none else do pure (some (← f g (some k)))
          pure (.table (← scatterTableRows p t rs))
    let (p, units, whole) ← match d with
      | .groups p col => pure (p, (groupValues p col).map Datum.arr, col)
      | .partition p => pure (p, p.members.map fun m => Datum.arr (positionsValue m), positionsValue (List.range p.size))
      | other => fail .typeErr s!"a grouped (ㅔ) form takes value groups, col[p] (§6.7), not {other.kindName}"
    match back with
    | .table =>
      -- One row per group: the key, then F's value, or F's record's fields
      -- when F returns a record (D63.5).
      match ← stackUnits [p.keys.elems.length] whole.ty (← (units.zip p.keys.elems).mapM fun (g, k) => f g (some k)) with
      | .table t =>
        if t.cols.any (·.1 == "key") then
          fail .typeErr "the record has a field named key, which the group's key column takes (D57.2: one name, once)"
        pure (.table { cols := ("key", p.keys) :: t.cols })
      | other => pure (.table (Value.ofKeyedValues p.keys (← other.asArray "a group's result")))
    | .vector => pure (.arr (← stack (← (units.zip p.keys.elems).mapM fun (g, k) => call g (some k))))
    | .inPlace =>
      -- A group with no rows has no row to give a result to, so f never runs
      -- on it: every row receives f, and only rows do (§6.11's semantics).
      let rs ← ((units.zip p.keys.elems).zip p.members).mapM fun ((g, k), m) =>
        if m.isEmpty then pure { whole with shape := 0 :: whole.shape.drop 1, elems := [] } else call g (some k)
      -- With no rows, no group runs f, so the result's element type comes
      -- from the term, as a lane function's does (D64, D108): a keyed mean
      -- over no rows is an empty Float array.
      if p.members.all (·.isEmpty) then
        if let some (_, ty) ← empty 0 whole.ty then
          return .arr { shape := 0 :: whole.shape.drop 1, ty, elems := [] }
      pure (.arr (← scatterRows p whole rs))
termination_by datumWeight d + unitsWeight u
decreasing_by all_goals (simp_wf; simp [datumWeight, unitsWeight] at *; try omega)

/-! ### Pairs of units -/

/-- Lift's alignment policies, for two axes of different lengths (D53.1). -/
inductive Policy where
  | extend | clip | tile | strict | interpolate
  deriving Repr, BEq

/-- The keyed merges' key sets (D22, D56.6): the union, the shared keys, or
strictly equal sets. -/
inductive Merge where
  | union | shared | strict
  deriving Repr, BEq

inductive Pairing where
  /-- Every pair of elements (map's 고). -/
  | outer
  /-- Corresponding elements; a scalar extends over any shape (map's 구). -/
  | zip
  /-- Each lane along A's last axis with each lane along B's first: the
  inner product's pairs (D54). -/
  | lanes
  /-- Corresponding elements after aligning the shapes (lift, D53). -/
  | aligned (v : Vowel) (p : Policy)
  /-- Values with the same key in two {key, value} tables (D22). -/
  | byKey (m : Merge)
  deriving Repr, BEq

/-- One rank for both: the lower-rank side gets length-1 axes on the side the
vowel names, and each axis is marked missing or real. -/
def withRank (v : Vowel) (r : Nat) (x : Value) : Value × List Bool :=
  let extra := r - x.rank
  if v == .leading then
    ({ x with shape := x.shape ++ List.replicate extra 1 },
     List.replicate x.rank false ++ List.replicate extra true)
  else
    ({ x with shape := List.replicate extra 1 ++ x.shape },
     List.replicate extra true ++ List.replicate x.rank false)

/-- Linear resampling of a lane to n points, endpoints kept (D53.1). -/
def resample (lane : List Scalar) (n : Nat) : R (List Scalar) := do
  let arr := lane.toArray
  let a := lane.length
  if a == 0 then fail .domain "cannot interpolate an empty axis"
  (List.range n).mapM fun j => do
    if a == 1 || n == 1 then return (arr.getD 0 .absent).toFloat
    let t := Float.ofNat j * Float.ofNat (a - 1) / Float.ofNat (n - 1)
    let i := t.floor.toUInt64.toNat
    let lo := arr.getD i .absent
    let hi := arr.getD (min (i + 1) (a - 1)) .absent
    let frac := t - Float.ofNat i
    scalarBinop .add lo (← scalarBinop .mul (.float frac) (← scalarBinop .sub hi lo))

/-- Bring axis k of x to length n by the policy. Every policy but
interpolation is a gather: extend reads past the end (absent), clip reads a
prefix, tile reads the positions round again. -/
def fit (policy : Policy) (x : Value) (k n : Nat) : R Value := do
  let len := x.shape.getD k 0
  match policy with
  | .extend | .clip => gatherAlong (some k) x (iota [n])
  | .tile =>
    if len == 0 || n % len != 0 then
      fail .domain s!"a length-{len} axis does not tile a length-{n} one (D53.1)"
    gatherAlong (some k) x (tilePositions (n / len) len)
  | .strict => fail .domain s!"strict lift: axis lengths {len} and {n} differ"
  | .interpolate =>
    match x.ty with
    | .int | .float =>
      let lanes' ← (lanes x.shape k x.elems).mapM (resample · n)
      let (shape, elems) := assemble (x.shape.set k n) k [n] lanes'
      pure { shape, ty := .float, elems }
    | _ => fail .typeErr "interpolation needs numbers"

/-- Align two arrays: the axes the lower-rank side lacks are broadcast (its one
value is read n times, a gather at position 0), and two real axes of
different lengths are fitted by the policy. A real length-1 axis is not
broadcast (D53.2). -/
def align (v : Vowel) (policy : Policy) (a b : Value) : R (Value × Value) := do
  -- Interpolation works in Floats whether or not a length differs, so the
  -- element type never depends on the lengths (D64).
  let (a, b) ← if policy == .interpolate then do
      for x in [a, b] do
        if x.typed && !(x.ty == .int || x.ty == .float) then fail .typeErr "interpolation needs numbers"
      pure (a.coerceTo .float, b.coerceTo .float)
    else pure (a, b)
  let r := max a.rank b.rank
  let (a, missingA) := withRank v r a
  let (b, missingB) := withRank v r b
  let mut a := a
  let mut b := b
  for k in [0:r] do
    let la := a.shape.getD k 0
    let lb := b.shape.getD k 0
    if missingA.getD k false then a ← gatherAlong (some k) a (positionsValue (List.replicate lb 0))
    else if missingB.getD k false then b ← gatherAlong (some k) b (positionsValue (List.replicate la 0))
    else if la != lb then
      let target := match policy with
        | .clip => min la lb
        | _ => max la lb
      if la != target then a ← fit policy a k target
      if lb != target then b ← fit policy b k target
  pure (a, b)

/-- A keyed series: a table {key, value}, as keyed and grouped aggregation give. -/
def keyedSeries (d : Datum) : R (Value × Value) :=
  match d with
  | .table t =>
    match t.cols.lookup "key", t.cols.lookup "value" with
    | some k, some v => if t.cols.length == 2 then pure (k, v) else fail .typeErr "a keyed merge takes tables {key, value}"
    | _, _ => fail .typeErr "a keyed merge takes tables {key, value}, as keyed aggregation gives"
  | other => fail .typeErr s!"a keyed merge takes tables \{key, value}, not {other.kindName}"

def scalarsOf (x : Value) : List Datum := x.elems.map fun s => .arr (Value.scalar s)

/-- Run f on pairs of units from a and b, and put the results together. -/
def pairUnits (how : Pairing) (a b : Datum) (f : Datum → Datum → R Datum)
    -- The element type of a result with no pairs, when the pair function's
    -- is known (a primitive's, D108); otherwise the left input's.
    (emptyTy : Option ElemTy := none) : R Datum := do
  let call (x y : Datum) : R Value := do (← f x y).asArray "a pair's result"
  match how with
  | .byKey m =>
    let (ka, va) ← keyedSeries a
    let (kb, vb) ← keyedSeries b
    let find (keys : List Scalar) (k : Scalar) : R (Option Nat) :=
      (List.range keys.length).findM? fun i => keysEqual (keys.getD i .absent) k
    let inB ← ka.elems.mapM fun k => do pure (← find kb.elems k).isSome
    let onlyB ← kb.elems.filterM fun k => do pure (← find ka.elems k).isNone
    let keys := match m with
      | .shared => (ka.elems.zip inB).filterMap fun (k, both) => if both then some k else none
      | _ => ka.elems ++ onlyB
    if m == .strict && (inB.any (!·) || !onlyB.isEmpty) then
      fail .domain "뱀 is strict: both sides must have the same keys"
    let side (ks vs : Value) (k : Scalar) : R Datum := do
      match ← find ks.elems k with
      | some i => pure (.arr (Value.scalar (vs.elems.getD i .absent)))
      | none => pure (.arr (Value.scalar .absent))
    let vals ← keys.mapM fun k => do call (← side ka va k) (← side kb vb k)
    -- With no keys, the merged values take the pair function's type (D108).
    let merged ← if vals.isEmpty then pure { shape := [0], ty := emptyTy.getD va.ty, elems := [] } else stack vals
    pure (.table (Value.ofKeyedValues (Value.vector ka.ty keys) merged))
  | _ =>
  let x ← a.asArray "this syllable"
  let y ← b.asArray "this syllable"
  match how with
  | .outer =>
    let rs ← (scalarsOf x).mapM fun s => (scalarsOf y).mapM (call s)
    pure (.arr (← stackAfter (x.shape ++ y.shape) (emptyTy.getD x.ty) rs.flatten))
  | .lanes =>
    needsAxis "the inner product" x
    needsAxis "the inner product" y
    let k := x.shape.getLast?.getD 0
    unless k == y.shape.headD 0 do
      fail .domain s!"둗: A's last axis has {k} elements and B's first has {y.shape.headD 0} (D45.8)"
    let rows := lanes x.shape (x.rank - 1) x.elems
    let cols := lanes y.shape 0 y.elems
    let rs ← rows.flatMapM fun r => cols.mapM fun c => call (.arr (Value.vector x.ty r)) (.arr (Value.vector y.ty c))
    pure (.arr (← stackAfter (x.shape.dropLast ++ y.shape.drop 1) (emptyTy.getD x.ty) rs))
  | _ =>
    let (x, y) ← match how with
      | .aligned v p => align v p x y
      | _ => pure (x, y)
    let fb := emptyTy.getD x.ty
    if x.shape == y.shape then
      pure (.arr (← stackAfter x.shape fb (← ((scalarsOf x).zip (scalarsOf y)).mapM fun (s, t) => call s t)))
    else if x.isScalar then pure (.arr (← stackAfter y.shape fb (← (scalarsOf y).mapM (call (.arr x)))))
    else if y.isScalar then pure (.arr (← stackAfter x.shape fb (← (scalarsOf x).mapM (call · (.arr y)))))
    else fail .domain s!"구 on shapes {x.shape} and {y.shape}: pairwise needs equal shapes (D45.8)"

/-! ### What a map final does to one unit (D46) -/

inductive UnitFn where
  /-- 깃: negate numbers, NOT Bools. Map flips values, never structure (D46.3). -/
  | flip
  /-- 긍: subtract the unit's mean and divide by its population σ (D46.4). -/
  | normalize
  /-- 긎: each element's position within the unit, row-major (D46.4). -/
  | positions
  /-- Whether the unit has no absent cell: an element, a lane, a table row. -/
  | complete
  deriving Repr, BEq

def applyUnitFn (f : UnitFn) (d : Datum) : R Datum := do
  match f with
  | .complete =>
    match d with
    | .record fs => pure (.arr (Value.scalar (.bool (fs.all fun (_, v) => !v.elems.any Scalar.isAbsent))))
    | other => let u ← other.asArray "this syllable"; pure (.arr (Value.scalar (.bool !u.elems.any Scalar.isAbsent)))
  | _ =>
  let u ← d.asArray "this syllable"
  match f with
  | .flip =>
    let es ← u.elems.mapM fun
      | .int v => pure (.int (-v))
      | .float v => pure (.float (-v))
      | .bool b => pure (.bool !b)
      -- Duration is Negate (§5.1); a date has no negation.
      | .duration d => pure (.duration (-d))
      | .absent => pure .absent
      | s => fail .typeErr s!"깃 on {(s.ty?.map ElemTy.name).getD "?"}: it has no flip (§5.3)"
    pure (.arr { u with elems := es })
  | .normalize =>
    needsNumbers "normalize" u.ty
    if u.elems.any Scalar.isAbsent then
      return .arr { u with ty := .float, elems := u.elems.map fun _ => .absent, typed := true }
    let xs := floatsOf u.elems
    let (mean, sd) ← meanAndSd xs
    if sd == 0 || xs.isEmpty then fail .domain "normalize: the unit has no spread (σ = 0)"
    pure (.arr { u with ty := .float, elems := xs.map fun x => .float ((x - mean) / sd), typed := true })
  -- Positions are Ints whatever the unit holds, so they have a type (D108).
  | .positions =>
    pure (.arr { u with ty := .int, elems := (List.range u.elems.length).map fun i => .int (Int.ofNat i), typed := true })
  | .complete => pure d

/-- 김 p: p copies of the unit, stacked on a new leading axis (D46.5). -/
def replicate (p u : Value) : R Value := do
  let n ← match p.first with
    | .int n => if p.isScalar && n ≥ 0 then pure n.toNat else fail .typeErr "김 takes a count ≥ 0"
    | _ => fail .typeErr "김 takes a whole-number count"
  if n == 0 then return { u with shape := 0 :: u.shape, elems := [] }
  stack (List.replicate n u)

/-- 깊 p: replace each absent element with p (§17.5, D42). -/
def fill (dflt x : Value) : R Value := do
  unless dflt.isScalar do
    fail .typeErr "깊 takes a scalar value parameter (§17.5: `깊 0 data`)"
  let d := dflt.first
  if d.isAbsent then fail .typeErr "깊's value parameter must be present"
  -- The result's type is the one the array and the fill share (§5.3), so
  -- it never depends on which cells are present (D64). Only an array whose
  -- type shares none with the fill, which must then have no type yet (an
  -- absent literal's type is a default, D45, D108), takes the fill's.
  let ty ← match unifyTy x.ty dflt.ty with
    | .ok u => pure u
    | .error e => if x.typed then throw e else pure dflt.ty
  let es := x.elems.map fun s => if s.isAbsent then d else s
  let es := if ty == .float then es.map Scalar.toFloat else es
  pure { shape := x.shape, ty, elems := es }

/-- 닝 p: which elements lie within p population σ of the mean (D47). -/
def withinSd (p x : Value) : R Value := do
  -- The width first (§5.12): one present number, since it counts σ; a Sym
  -- was once read as 0 (D76.2).
  unless p.isScalar do fail .typeErr "this select criterion takes a scalar parameter"
  if p.first.isAbsent then fail .typeErr "닝's width is absent: the criterion would be (D47.5)"
  needsNumbers "닝's width" p.ty
  needsNumbers "닝" x.ty
  if x.elems.any Scalar.isAbsent then
    fail .typeErr "the mean is absent: skip absent elements first (닢) or fill them (깊) (D47.5)"
  let (mean, sd) ← meanAndSd (floatsOf x.elems)
  let k := (floatsOf [p.first]).headD 0
  pure (Value.vector .bool ((floatsOf x.elems).map fun v => .bool ((v - mean).abs ≤ k * sd)))

/-! ### Generators (D51) -/

def constant (s : Scalar) (dims : List Nat) : Value :=
  { shape := dims, ty := s.ty?.getD .int, elems := List.replicate (prodNat dims) s }

/-- 틈 n: the n × n identity. -/
def identity (p : Value) : R Value := do
  unless p.isScalar do fail .typeErr "틈 takes the size of the identity matrix"
  let n ← countOf "the size" 0 p.first
  pure { shape := [n, n], ty := .int, elems := (List.range (n * n)).map fun i => .int (if i / n == i % n then 1 else 0) }

/-- 틀 (r, n)'s seed: 1, then r, n − 1 times. Its running product is 1, r, r², …,
so 틀 is a scan (D51.1). -/
def powersSeed (p : Value) : R Value := do
  unless p.elems.length == 2 && p.rank == 1 do fail .typeErr "틀 takes (ratio, count)"
  let r := p.elems.getD 0 .absent
  -- `(0.5, 3)` is one literal, so its count arrives as the Float 3.0.
  let n ← countOf "the count" 0 (match p.elems.getD 1 .absent with
    | .float f => if f == f.floor && f ≥ 0 then .int f.toUInt64.toNat else .float f
    | s => s)
  stack ((List.range n).map fun i => Value.scalar (if i == 0 then .int 1 else r))

/-! ### Shape (D49): axes merged, split, or permuted -/

inductive AxesOp where
  /-- 맏: merge two axes into one (ㅏ the last two, ㅓ the first two, ㅡ all). -/
  | merge
  /-- 망 d: split the axis into the dims d (ㅡ: reshape the flat run). -/
  | split
  /-- 맛: swap the last two axes (ㅏ), the first two (ㅓ), or reverse them all (ㅡ). -/
  | transpose
  deriving Repr, BEq

def needsRank (n : Nat) (what : String) (x : Value) : R Unit :=
  if x.rank < n then fail .typeErr s!"{what} needs at least {n} axes" else pure ()

def reshapeAxes (op : AxesOp) (v : Vowel) (x : Value) (dims : Value) : R Value := do
  needsAxis "shape" x
  let r := x.rank
  match op with
  | .transpose =>
    match v with
    | .whole => pure (permute x (List.range r).reverse)
    | .leading => needsRank 2 "맛 (transpose)" x; pure (permute x ([1, 0] ++ (List.range r).drop 2))
    | _ => needsRank 2 "맛 (transpose)" x; pure (permute x (List.range (r - 2) ++ [r - 1, r - 2]))
  | .merge =>
    if v == .whole then return { x with shape := [x.elems.length] }
    needsRank 2 "맏 (merge two axes)" x
    let shape := if v == .leading then (x.shape.getD 0 0 * x.shape.getD 1 0) :: x.shape.drop 2
      else x.shape.dropLast.dropLast ++ [x.shape.getD (r - 2) 0 * x.shape.getD (r - 1) 0]
    pure { x with shape }
  | .split =>
    unless dims.rank ≤ 1 do fail .typeErr "망 takes a vector of dimensions"
    let ds ← dims.elems.mapM (countOf "a dimension")
    let (n, shape) := match v with
      | .whole => (x.elems.length, ds)
      | .leading => (x.shape.headD 0, ds ++ x.shape.drop 1)
      | _ => (x.shape.getLast?.getD 0, x.shape.dropLast ++ ds)
    unless prodNat ds == n do
      fail .domain s!"망 {ds} needs {prodNat ds} elements along the axis, which has {n} (D49.3)"
    pure { x with shape }

/-! ### Partitions (group, ㅊ) -/

/-- The group family's keying modes (D56.1). -/
inductive Keying where
  /-- 첮 k d: by a key per row. -/
  | byKey
  /-- 칮 d: by the values themselves. -/
  | byValue
  /-- 첟 p d: a new group when the running sum would exceed p. -/
  | sessions
  /-- 첨 n d: n equal-count chunks. -/
  | chunks
  /-- 첫 d: runs of equal values. -/
  | runs
  /-- 청 n d: n equal-frequency bins. -/
  | quantiles
  deriving Repr, BEq

def rowCount : Datum → R Nat
  | .arr v => if v.isScalar then fail .typeErr "a scalar has no rows to group" else pure (v.shape.headD 0)
  | .table t => pure t.rows
  | d => fail .typeErr s!"cannot group {d.kindName}"

def numbersOf (what : String) (x : Value) : R Unit := do
  needsNumbers what x.ty
  if x.elems.any Scalar.isAbsent then fail .typeErr s!"{what}: an absent value has no place; fill or skip it first"

def partitionBy (k : Keying) (param : Option Value) (d : Datum) : R Partition := do
  let size ← rowCount d
  let column (what : String) : R Value := do
    let x ← d.asArray what
    unless x.rank == 1 do fail .typeErr s!"{what} groups the elements of a vector"
    pure x
  let param ← match param with
    | some p => pure p
    | none => if k == .byValue || k == .runs then pure (Value.vector .int []) else fail .typeErr "this syllable takes one value parameter"
  let count (what : String) : R Nat := do
    unless param.isScalar do fail .typeErr s!"{what} must be one number"
    countOf what 1 param.first
  match k with
  | .byValue => classify (← column "칮")
  | .byKey =>
    -- The keys' type before their count (§5.12): an absent key is a type
    -- error whatever the number of rows.
    let p ← classify param
    unless param.elems.length == size do
      fail .domain s!"{param.elems.length} keys for {size} rows: 첮 needs one key per row (D45.8)"
    pure p
  | .sessions =>
    unless param.isScalar do fail .typeErr "첟's limit is one number"
    let x ← column "첟"
    numbersOf "첟" x
    numbersOf "첟" param
    pure (numberedPartition size (← sessions x.ty param.first x.elems))
  | .chunks => pure (numberedPartition size (chunks (← count "a group count") size))
  | .runs => pure (numberedPartition size (← runs (← column "첫").elems))
  | .quantiles =>
    let x ← column "청"
    numbersOf "청" x
    pure (numberedPartition size (← quantileBins (← count "a group count") x))

/-- `col[p]`: the value groups of an array; over a table, its rows are the
partition's positions themselves, so counting them needs no column. -/
def groupsOf (p : Partition) (d : Datum) : R Datum := do
  let n ← rowCount d
  unless n == p.size do
    fail .domain s!"the partition covers {p.size} rows and the data has {n} (D45.8)"
  match d with
  | .arr col => pure (.groups p col)
  | .table t => pure (.rowGroups p t)
  | _ => pure (.partition p)

/-! ### Wide and long: pivot and unpivot (D65) -/

/-- The three names a reshape by key takes, in one parameter (D65.3). -/
def threeNames (what : String) (names : Value) : R (String × String × String) := do
  let ns ← names.elems.mapM fun | .sym s => pure s | _ => fail .typeErr s!"{what} takes three column names, Syms: (`row, `column, `value)"
  match ns with
  | [r, c, v] => pure (r, c, v)
  | _ => fail .typeErr s!"{what} takes three column names, (`row, `column, `value), in one parameter (D65.3)"

def columnNamed (t : Table) (name : String) : R Value :=
  match t.cols.lookup name with
  | some c => pure c
  | none => fail .typeErr s!"the table has no column {name}"

/-- 맴 (r, c, v) t and `F매 (r, c, v) t` (D65.1): one row per value of r,
in first-appearance order (D35), and one column per declared value of c,
which must be an Enum or a Bool, so the schema comes from c's type, not
the data (D64). A cell is the pair's value, absent where there is none;
two values for a pair are a `domain` error unless F folds them, left to
right (D43). -/
def pivotTable (names : Value) (t : Table) (combine : Option (Scalar → Scalar → R Scalar)) : R Table := do
  let (r, c, v) ← threeNames "a pivot" names
  let (rows, cols, vals) := (← columnNamed t r, ← columnNamed t c, ← columnNamed t v)
  -- A pivot reads one value per row from each of its three columns.
  for (name, col) in [(r, rows), (c, cols), (v, vals)] do
    unless col.rank == 1 do
      fail .typeErr s!"a pivot reads one value per row, and the column {name} has shaped cells (D65.1)"
  let colValues : List Scalar ← match cols.ty with
    | .enm e => pure ((List.range e.values.length).map (Scalar.enm e))
    | .bool => pure [.bool false, .bool true]
    | ty => fail .typeErr s!"a pivot's column key must be an Enum or a Bool, whose declared values give the columns without the data (D64.2); {c} is {ty.name}"
  let name (s : Scalar) : String := match s with
    | .enm e i => e.values.getD i "" | .bool b => toString b | _ => ""
  if colValues.any (name · == r) then
    fail .typeErr s!"the column key has a value named {r}, the row key's name (D57.2: one name, once)"
  let n := t.rows
  for i in List.range n do
    if (cols.elems.getD i .absent).isAbsent || (rows.elems.getD i .absent).isAbsent then
      fail .typeErr "an absent key in a pivot: fill it (깊) or drop the row (낲) first (D56)"
  let mut keys : List Scalar := []
  for i in List.range n do
    let k := rows.elems.getD i .absent
    unless ← keys.anyM (keysEqual k) do keys := keys ++ [k]
  let cells ← colValues.mapM fun cv => do
    let col ← keys.mapM fun k => do
      let mut acc : Option Scalar := none
      for i in List.range n do
        if (← keysEqual (rows.elems.getD i .absent) k) && (← keysEqual (cols.elems.getD i .absent) cv) then
          let x := vals.elems.getD i .absent
          acc ← match acc, combine with
            | none, _ => pure (some x)
            | some _, none => fail .domain s!"two values for the pair ({k.render}, {cv.render}): 맴 is strict; fold them with F매 (D65.1)"
            | some a, some f => pure (some (← f a x))
      pure (acc.getD .absent)
    pure (name cv, Value.mk' [keys.length] vals.ty col)
  pure { cols := (r, { rows with shape := [keys.length], elems := keys }) :: cells }

/-- 맷 (r, c, v) t (D65.2): the row key stays, and every other column (one
shared type) becomes rows, row-major, its name a Sym in the new column c.
On an array of rank k, 맷 takes k + 1 names: each element's positions along
the axes, then its value, the array's long form (§2.2.2). -/
def unpivot (names : Value) (d : Datum) : R Table := do
  let ns ← names.elems.mapM fun | .sym s => pure s | _ => fail .typeErr "맷 takes column names, Syms"
  unless ns.eraseDups.length == ns.length do fail .typeErr "맷's names must differ (D57.2: one name, once)"
  match d with
  | .arr x =>
    unless ns.length == x.rank + 1 do
      fail .typeErr s!"an array of rank {x.rank} has a long form of {x.rank + 1} columns: one name per axis, then the value's (D65.2)"
    let idx := (List.range x.elems.length).map fun flat =>
      (List.range x.rank).map fun a =>
        let stride := prodNat (x.shape.drop (a + 1))
        Scalar.int (Int.ofNat ((flat / stride) % x.shape.getD a 1))
    let posCols := (List.range x.rank).map fun a =>
      (ns.getD a "", Value.vector .int (idx.map fun p => p.getD a .absent))
    pure { cols := posCols ++ [(ns.getLastD "", { shape := [x.elems.length], ty := x.ty, elems := x.elems })] }
  | .table t =>
    let (r, c, v) ← match ns with
      | [r, c, v] => pure (r, c, v)
      | _ => fail .typeErr "맷 on a table takes three names, (`row, `column, `value), in one parameter (D65.3)"
    let rows ← columnNamed t r
    let others := t.cols.filter (·.1 != r)
    if others.any (fun (n, _) => n == c || n == v) then
      fail .typeErr s!"맷's new columns {c} and {v} must be new names (D57.2)"
    let m ← tableMatrix { cols := others } "맷"
    let k := others.length
    -- The row key stays whole: a shaped key cell repeats as a cell (§2.2.3).
    let rowKeys := (List.range t.rows).flatMap fun i => (List.replicate k (rows.item i).elems).flatten
    let colNames := (List.range t.rows).flatMap fun _ => others.map fun (n, _) => Scalar.sym n
    pure { cols := [(r, { rows with shape := (t.rows * k) :: rows.shape.drop 1, elems := rowKeys }),
                    (c, Value.vector .sym colNames),
                    (v, { shape := [m.elems.length], ty := m.ty, elems := m.elems })] }
  | other => fail .typeErr s!"맷 reshapes an array or a table, not {other.kindName}"

/-! ### Tables: concatenation, pairing rows, distinct rows (D57, D59) -/

/-- What two arrays' items must share to concatenate, from their types
alone: a rank and an element type (D76.2). -/
def concatType (x y : Value) : R ElemTy := do
  -- Ranks are types and lengths data: items of another rank never
  -- concatenate; items of other lengths fail on the data.
  unless x.rank ≥ 1 && x.rank == y.rank do
    fail .typeErr s!"즘 concatenates items of one rank; these arrays have ranks {x.rank} and {y.rank}"
  -- Only a value with no type yet (`[]`, `[`none]`) takes the other's; a
  -- typed empty array keeps its own (D108).
  if x.typed && y.typed then unifyTy x.ty y.ty
  else pure (if x.typed then x.ty else y.ty)

/-- The items of y after the items of x (one item shape; types unify). -/
def concatArrays (x y : Value) : R Value := do
  let ty ← concatType x y
  unless x.shape.drop 1 == y.shape.drop 1 do
    fail .domain "즘 concatenates items of one shape"
  let (x, y) := (x.coerceTo ty, y.coerceTo ty)
  pure { shape := (x.shape.headD 0 + y.shape.headD 0) :: x.shape.drop 1, ty, elems := x.elems ++ y.elems,
         typed := x.typed || y.typed }

/-- 즘 needs the same columns; 증 takes their union, a column one side lacks
being absent there (D21). -/
inductive Columns where
  | same | union
  deriving Repr, BEq

def concatData (how : Columns) (a b : Datum) : R Datum := do
  match a, b with
  | .arr x, .arr y =>
    unless how == .same do fail .typeErr "증 unions table columns; concatenate arrays with 즘"
    pure (.arr (← concatArrays x y))
  | .table s, .table t =>
    let names := if how == .same then s.cols.map (·.1)
      else s.cols.map (·.1) ++ ((t.cols.map (·.1)).filter fun n => (s.cols.lookup n).isNone)
    if how == .same && names != t.cols.map (·.1) then
      fail .typeErr "즘 concatenates tables with the same columns; 증 takes the union of columns"
    -- A column one side lacks is absent there, in the other side's cell
    -- shape and type, so a column of shaped cells keeps its shape (D62.4).
    let column (u other : Table) (n : String) : Value :=
      (u.cols.lookup n).getD <|
        let o := (other.cols.lookup n).getD { shape := [0], ty := .int, elems := [] }
        let cell := o.shape.drop 1
        { shape := u.rows :: cell, ty := o.ty, elems := List.replicate (u.rows * cell.foldl (· * ·) 1) .absent }
    -- Every column's type before any column's lengths (§5.12).
    for n in names do discard <| concatType (column s t n) (column t s n)
    let cols ← names.mapM fun n => do pure (n, ← concatArrays (column s t n) (column t s n))
    pure (.table { cols })
  | _, _ => fail .typeErr "concatenation takes two arrays or two tables"

def tableArg (what : String) : Datum → R Table
  | .table t => pure t
  | d => fail .typeErr s!"{what} takes tables, not {d.kindName}"

/-- Columns side by side; one name on both sides is an error (D57.2: no silent renames). -/
def besideEachOther (a b : Table) : R Table := do
  for (n, _) in b.cols do
    if (a.cols.lookup n).isSome then
      fail .typeErr s!"both tables have a column named {n}; rename one first (D57: no silent renames)"
  pure { cols := a.cols ++ b.cols }

/-- The rows of A and B at paired positions, side by side (none = absent). -/
def pairedRows (a b : Table) (rows : List (Option Nat × Option Nat)) : R Table :=
  besideEachOther (a.pick (rows.map (·.1))) (b.pick (rows.map (·.2)))

/-- The pairs of rows a predicate join `F재 A B` keeps: left-major, each A row
with the B rows for which F gives true. F gives one Bool per pair.
NOTE: a function of its own, not inline in the evaluator, so that the
predicate join's laws can be stated about it (D96); the evaluator passes F. -/
def thetaPairs (f : Datum → Datum → R Datum) (s t : Table) : R (List (Option Nat × Option Nat)) :=
  (List.range s.rows).flatMapM fun i => (List.range t.rows).filterMapM fun j => do
    let r ← (← f (s.row i) (t.row j)).asArray "a join predicate's result"
    match r.first with
    | .bool true => pure (some (some i, some j))
    | .bool false => pure none
    | _ => fail .typeErr "a join predicate must return one Bool"

def keyColumn (t : Table) (key : String) : R Value := do
  match t.cols.lookup key with
  | some c =>
    if c.elems.any Scalar.isAbsent then
      fail .typeErr s!"an absent key in {key}: discharge it before joining (D57, as D56.1)"
    -- A join matches one key per row. A key column of shaped cells would be
    -- matched element by element, as if each element were a row, which
    -- builds a table whose columns disagree on the row count (D79).
    if c.rank != 1 then
      fail .typeErr s!"the key {key} holds an array in each row; a join's key is one value per row (D79)"
    pure c
  | none => fail .typeErr s!"the table has no key column {key}"

/-- A join's key: one symbol naming a column both tables have (D57.1), or a
pair, A's key then B's (D66). -/
def keyNames (p : Value) : R (String × String) := do
  let sym : Scalar → R String
    | .sym n => pure n
    | _ => fail .typeErr "a join names its key with a symbol, 잼 `id A B, or a pair, 잼 (`customer, `id) A B (§9.4.2, D66)"
  match p.shape, p.elems with
  | [], [s] => let n ← sym s; pure (n, n)
  | [2], [s, t] => pure (← sym s, ← sym t)
  | _, _ => fail .typeErr "a join's key is one symbol, or a pair naming A's key then B's (D66)"

/-- An equi-join on the named key columns (D57, D66): both sides' columns, the
key once and first, under A's name; 잿 keeps A's unmatched rows, 쟂 gives the
index pairs. -/
def joinOnKey (policy : JoinPolicy) (key keyB : String) (a b : Table) : R Datum := do
  let ka ← keyColumn a key
  let kb ← keyColumn b keyB
  let rows ← joinPairs policy ka.elems kb.elems
  match policy with
  | .anti => pure (.table (a.pick (rows.map (·.1))))
  | .pairs =>
    let ints (xs : List Nat) := Value.vector .int (xs.map fun i => .int (Int.ofNat i))
    pure (.table { cols := [("left", ints (rows.filterMap (·.1))), ("right", ints (rows.filterMap (·.2)))] })
  | _ =>
    let keyCells := rows.map fun (i, j) => match i, j with
      | some i, _ => ka.elems.getD i .absent
      | none, some j => kb.elems.getD j .absent
      | none, none => .absent
    let ty ← unifyTy ka.ty kb.ty
    let keyCol := Value.mk' [rows.length] ty (keyCells.map fun s => if ty == .float then s.toFloat else s)
    let without (t : Table) (k : String) : Table := { cols := t.cols.filter (·.1 != k) }
    let rest ← pairedRows (without a key) (without b keyB) rows
    if (rest.cols.lookup key).isSome then
      fail .typeErr s!"B has a column named {key}, A's key; rename one first (D57.2: no silent renames)"
    pure (.table { cols := (key, keyCol) :: rest.cols })

/-- The rows of an array (its items) or a table, each as its cells. -/
def rowsOf : Datum → List (List Scalar)
  | .arr x => (List.range (x.shape.headD 0)).map fun i => (x.item i).elems
  | .table t => (List.range t.rows).map fun i => t.cols.flatMap fun (_, c) => (c.item i).elems
  | _ => []

/-- 즏 즌 즛: union, intersection and difference of distinct rows (D59). The
rows of A and B are first concatenated as 즘 does, which checks that they
have the same columns. -/
def setOperation (op : SetOp) (a b : Datum) : R Datum := do
  let all ← concatData .same a b
  -- NOTE: rows are compared as each side holds them, not as concatenation
  -- converts them: an Int and a Float compare by exact value (D90), and
  -- concatenating makes the Int a Float, which can round it. The two sides'
  -- columns are in one order (concatData checks), so their rows line up.
  let keep ← setPositions op (rowsOf a ++ rowsOf b) (rowsOf a).length
  gatherLeading all (positionsValue keep)

end Garo.Core
