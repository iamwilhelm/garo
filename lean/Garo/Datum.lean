import Garo.Value

/-
The kinds of data a Garo expression can produce (§2): arrays, and the
relational kinds built from them.

NOTE: none of these needs a nested array (D45.10 keeps arrays rectangular).
A table is named columns of one length (§2.2: "concretely a dictionary of
column arrays"). A record is one row, which is what a block sees when it runs
over a table's rows. A partition is §5.7's "index lists per group":
membership only, the content stays in the source. Value groups are a
partition applied to a column (`col[p]`, §6.7), the input of the grouped (ㅔ)
forms.
-/
namespace Garo

structure Table where
  /-- Columns in order; every column's first axis is the table's row count. -/
  cols : List (String × Value)
  deriving Inhabited

structure Partition where
  /-- One key per group, in first-appearance order (D35). -/
  keys : Value
  /-- Each group's row positions, ascending. -/
  members : List (List Nat)
  /-- How many rows were partitioned. -/
  size : Nat
  deriving Inhabited

inductive Datum where
  | arr (v : Value)
  | table (t : Table)
  /-- One row: each field is that row's cell, a value of the column's rank
  less one (a scalar for a vector column). -/
  | record (fields : List (String × Value))
  | partition (p : Partition)
  /-- Value groups: a partition and the column it groups (§6.7: `col[p]`). -/
  | groups (p : Partition) (col : Value)
  /-- A table's value groups, `t[p]`: its groups of rows, each a sub-table
  (D63.5). -/
  | rowGroups (p : Partition) (t : Table)
  deriving Inhabited

def Table.rows (t : Table) : Nat :=
  ((t.cols.head?.map fun (_, c) => c.shape.headD 0)).getD 0

/-- Row i as a record: each column's item i, whole. -/
def Table.row (t : Table) (i : Nat) : Datum :=
  .record (t.cols.map fun (name, c) => (name, c.item i))

/-- The rows at these positions, in this order; a position outside is a row
of absent cells (D50.3). -/
def Table.pick (t : Table) (positions : List (Option Nat)) : Table :=
  { cols := t.cols.map fun (name, c) =>
      let size := prodNat (c.shape.drop 1)
      let item (p : Option Nat) := match p with
        | some i => (c.item i).elems
        | none => List.replicate size .absent
      (name, { c with shape := positions.length :: c.shape.drop 1, elems := positions.flatMap item }) }

def Value.ofKeyedValues (keys values : Value) : Table :=
  { cols := [("key", keys), ("value", values)] }

def Datum.kindName : Datum → String
  | .arr _ => "an array" | .table _ => "a table" | .record _ => "a record"
  | .partition _ => "a partition" | .groups _ _ => "value groups" | .rowGroups _ _ => "groups of rows"

def Partition.render (p : Partition) (cell : List Nat → String) : String :=
  ", ".intercalate ((p.keys.elems.zip p.members).map fun (k, m) => s!"{k.render}: {cell m}")

partial def Datum.render : Datum → String
  | .arr v => v.render
  | .table t => "Table {" ++ ", ".intercalate (t.cols.map fun (n, c) => s!"{n}: {c.render}") ++ "}"
  | .record fs => "Record {" ++ ", ".intercalate (fs.map fun (n, v) => s!"{n}: {v.render}") ++ "}"
  | .partition p =>
    "Partition {" ++ p.render (fun m => "[" ++ ", ".intercalate (m.map toString) ++ "]") ++ "}"
  | .groups p col =>
    let arr := col.elems.toArray
    "Groups {" ++ p.render (fun m => "[" ++ ", ".intercalate (m.map fun i => (arr.getD i .absent).render) ++ "]") ++ "}"

  | .rowGroups p t =>
    "Groups {" ++ p.render (fun m => (Datum.table (t.pick (m.map some))).render) ++ "}"

/-- Sameness, as for arrays (Value.same): identical results. -/
def Datum.same : Datum → Datum → Bool
  | .arr a, .arr b => a.same b
  | .table a, .table b =>
    a.cols.length == b.cols.length && (a.cols.zip b.cols).all fun ((n, x), (m, y)) => n == m && x.same y
  | a, b => a.render == b.render

end Garo
