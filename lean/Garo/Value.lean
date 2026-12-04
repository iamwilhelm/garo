import Garo.Error

/-
Values (spec §2.1, §5.1): every value is an array, and a scalar is a rank-0
array. Elements are Int, Float, Bool, Sym, or absent (D33: absence is a
state a value can be in; §17.5 auto-lifts it through pointwise operations).

NOTE: an array is a flat row-major list of elements plus a shape, and it is
always rectangular (D45): a ragged literal is a type error, not a nested
array. Partitions and tables, which other array languages build from nested
arrays, are their own kinds of value in Garo (§5.7).
-/
namespace Garo

/-- A declared enum (§5.1): `enum Tier = `small | `medium | `large`. Its
values' declaration order is its order (D24), and value i is stored as the
ordinal i, so the type carries the names. -/
structure EnumTy where
  name : String
  values : List String
  /-- A non-exhaustive enum may gain values, so dispatch over it always needs
  an else arm (§17.3's error kinds). -/
  exhaustive : Bool := true
  deriving Repr, BEq, DecidableEq, Inhabited

/-- The kinds of error a program can see (§17.3), which `?F` reifies. `type`
and `syntax` are not among them: they are formation errors, which block the
build (§17.9), so no program can catch one. -/
def kindEnum : EnumTy :=
  { name := "Kind", values := ["domain", "fuel", "overlap", "guard", "require", "unhandled_case", "hole"], exhaustive := false }

inductive ElemTy where
  | int | float | bool | sym | text | date | duration
  | enm (t : EnumTy)
  /-- `` `ok v `` or `` `err kind ``, what `?F` returns (§17.6). -/
  | result
  deriving Repr, BEq, DecidableEq, Inhabited

inductive Scalar where
  | int (v : Int)
  | float (v : Float)
  | bool (v : Bool)
  /-- An atomic label, `` `north `` (§5.1): equality and order only. -/
  | sym (s : String)
  /-- A character sequence, `"user@example.com"` (§5.1): equality, order and
  concatenation. One text is one element (D71), so a column of texts of
  different lengths is still a rectangular array (D45.10). -/
  | text (s : String)
  /-- A calendar date, as days since 1970-01-01 (§5.1, D72). -/
  | date (days : Int)
  /-- A span of whole days (§5.1, D72). -/
  | duration (days : Int)
  /-- Value i of a declared enum (D67): a Sym from a closed set. -/
  | enm (t : EnumTy) (i : Nat)
  /-- A Result (§17.6, D70): `ok and the value F gave, which keeps its shape,
  or `err and the error's kind, a `Kind` value. -/
  | result (ok : Bool) (shape : List Nat) (ty : ElemTy) (payload : List Scalar)
  | absent
  deriving Repr, Inhabited

def ElemTy.name : ElemTy → String
  | .int => "Int" | .float => "Float" | .bool => "Bool" | .sym => "Sym" | .text => "Text"
  | .date => "Date" | .duration => "Duration" | .enm t => t.name | .result => "Result"

def Scalar.ty? : Scalar → Option ElemTy
  | .int _ => some .int
  | .float _ => some .float
  | .bool _ => some .bool
  | .sym _ => some .sym
  | .text _ => some .text
  | .date _ => some .date
  | .duration _ => some .duration
  | .enm t _ => some (.enm t)
  | .result .. => some .result
  | .absent => none

def Scalar.isAbsent : Scalar → Bool
  | .absent => true
  | _ => false

/-- Bit-level sameness. The reference interpreter is D30's recompute oracle,
so "equal" means identical results: 0.6 and 0.6000000000000001 differ. -/
partial def Scalar.same : Scalar → Scalar → Bool
  | .int a, .int b => a == b
  | .float a, .float b => a.toBits == b.toBits
  | .bool a, .bool b => a == b
  | .sym a, .sym b => a == b
  | .text a, .text b => a == b
  | .date a, .date b | .duration a, .duration b => a == b
  | .enm a i, .enm b j => a.name == b.name && i == j
  | .result o s _ xs, .result p t _ ys =>
    o == p && s == t && xs.length == ys.length && (xs.zip ys).all fun (x, y) => x.same y
  | .absent, .absent => true
  | _, _ => false

def prodNat (l : List Nat) : Nat := l.foldl (· * ·) 1

def floatInf : Float := 1.0 / 0.0

/-! ### Printing floats

Lean's `toString` on Float keeps six decimals, which would print 0.6 and
0.6000000000000001 identically, the exact difference U1 is about. This prints
the shortest decimal that reads back to the same bits. -/

/-- |x| = a × 10^(-k), exactly, for a finite double. -/
def exactDecimal (x : Float) : Nat × Nat :=
  let b := x.toBits.toNat
  let e := (b >>> 52) &&& 0x7FF
  let m := b &&& 0xFFFFFFFFFFFFF
  let (mant, exp2) : Nat × Int :=
    if e == 0 then (m, -1074) else (m + 2 ^ 52, (e : Int) - 1075)
  if exp2 ≥ 0 then (mant * 2 ^ exp2.toNat, 0)
  else
    let k := (-exp2).toNat
    (mant * 5 ^ k, k)

/-- Round a × 10^(-k) to p significant digits: q × 10^e10. -/
def roundSig (a k p : Nat) : Nat × Int :=
  let n := (toString a).length
  if n ≤ p then (a, -(k : Int))
  else
    let d := n - p
    let q := a / 10 ^ d
    let r := a % 10 ^ d
    let q := if 2 * r ≥ 10 ^ d then q + 1 else q
    (q, (d : Int) - k)

def floatOfDecimal (q : Nat) (e10 : Int) : Float :=
  if e10 ≥ 0 then Float.ofScientific (q * 10 ^ e10.toNat) false 0
  else Float.ofScientific q true (-e10).toNat

def formatDecimal (q : Nat) (e10 : Int) : String :=
  let s := (toString q).toList
  if e10 ≥ 0 then
    String.ofList (s ++ List.replicate e10.toNat '0') ++ ".0"
  else
    let f := (-e10).toNat
    let (ip, fp) :=
      if s.length > f then (s.take (s.length - f), s.drop (s.length - f))
      else (['0'], List.replicate (f - s.length) '0' ++ s)
    let fp := (fp.reverse.dropWhile (· == '0')).reverse
    String.ofList ip ++ "." ++ (if fp.isEmpty then "0" else String.ofList fp)

def renderFloat (x : Float) : String :=
  if x.isNaN then "nan"
  else if x.isInf then (if x > 0 then "∞" else "-∞")
  else
    let neg := x.toBits >>> 63 == 1
    let sign := if neg then "-" else ""
    if x == 0 then sign ++ "0.0"
    else
      let mag := x.abs
      let (a, k) := exactDecimal mag
      let candidates := (List.range 17).map (fun i => roundSig a k (i + 1))
      let (q, e10) := (candidates.find? fun (q, e10) =>
        (floatOfDecimal q e10).toBits == mag.toBits).getD (roundSig a k 17)
      sign ++ formatDecimal q e10

/-! ### Dates

A date is a day count from 1970-01-01, so date arithmetic is integer
arithmetic. The civil conversions are Howard Hinnant's algorithms, on the
proleptic Gregorian calendar. -/

def daysFromCivil (y m d : Int) : Int :=
  let y := if m ≤ 2 then y - 1 else y
  let era := Int.ediv y 400
  let yoe := y - era * 400
  let mp := Int.emod (m + 9) 12
  let doy := Int.ediv (153 * mp + 2) 5 + d - 1
  let doe := yoe * 365 + Int.ediv yoe 4 - Int.ediv yoe 100 + doy
  era * 146097 + doe - 719468

def civilFromDays (z : Int) : Int × Int × Int :=
  let z := z + 719468
  let era := Int.ediv z 146097
  let doe := z - era * 146097
  let yoe := Int.ediv (doe - Int.ediv doe 1460 + Int.ediv doe 36524 - Int.ediv doe 146096) 365
  let y := yoe + era * 400
  let doy := doe - (365 * yoe + Int.ediv yoe 4 - Int.ediv yoe 100)
  let mp := Int.ediv (5 * doy + 2) 153
  let d := doy - Int.ediv (153 * mp + 2) 5 + 1
  let m := if mp < 10 then mp + 3 else mp - 9
  (if m ≤ 2 then y + 1 else y, m, d)

mutual

partial def Scalar.render : Scalar → String
  | .int v => toString v
  | .float v => renderFloat v
  | .bool b => if b then "true" else "false"
  | .sym s => "`" ++ s
  | .text s => "\"" ++ s ++ "\""
  | .date d => let (y, m, dd) := civilFromDays d; s!"Date [{y}, {m}, {dd}]"
  | .duration d => s!"Days {d}"
  | .enm t i => "`" ++ t.values.getD i "?"
  | .result ok shape _ es => (if ok then "`ok " else "`err ") ++ renderElems shape es
  | .absent => "`none"

partial def renderElems (shape : List Nat) (es : List Scalar) : String :=
  match shape with
  | [] => (es.headD .absent).render
  | [_] => "[" ++ ", ".intercalate (es.map Scalar.render) ++ "]"
  | n :: rest =>
    let size := prodNat rest
    let chunks := (List.range n).map fun i => (es.drop (i * size)).take size
    "[" ++ ", ".intercalate (chunks.map (renderElems rest)) ++ "]"

end

/-! ### Arrays -/

structure Value where
  shape : List Nat
  /-- The element type. A value without one (`typed` false) takes its type
  from context, and on its own reads as Int (D45). -/
  ty : ElemTy
  elems : List Scalar
  /-- Whether the value has an element type yet. Only the literals that hold
  nothing, `[]` and `` `none `` (and arrays built from nothing else), start
  without one. Every other value keeps its type when it holds no present
  cell: `먼 0 [0.0]` is a Float array, so the type never depends on whether a
  cell is present (D64, D108). -/
  typed : Bool := true
  deriving Repr, Inhabited

def Value.rank (v : Value) : Nat := v.shape.length

def Value.isScalar (v : Value) : Bool := v.shape.isEmpty

def Value.hasPresent (v : Value) : Bool := v.elems.any (fun s => !s.isAbsent)

/-- Item i of v: its cell along the leading axis, a value of rank one less (a
vector's element, a matrix's row, a table column's cell in row i). Every
gather by row position slices through here, so an item with a shape of its
own is never cut to its first element. -/
def Value.item (v : Value) (i : Nat) : Value :=
  let size := prodNat (v.shape.drop 1)
  { v with shape := v.shape.drop 1, elems := (v.elems.drop (i * size)).take size }

/-- The items at these positions, in this order, along a new leading axis. -/
def Value.gather (v : Value) (positions : List Nat) : Value :=
  { v with shape := positions.length :: v.shape.drop 1, elems := positions.flatMap fun i => (v.item i).elems }

/-- One scalar. An absent one carries no type of its own, so it has none
yet and takes one from context (D108). -/
def Value.scalar (s : Scalar) : Value :=
  { shape := [], ty := s.ty?.getD .int, elems := [s], typed := !s.isAbsent }

def Value.vector (ty : ElemTy) (es : List Scalar) : Value :=
  { shape := [es.length], ty, elems := es }

/-- Build a value from computed elements. Its type is its first present
element's, except that Ints among Floats become Floats, as in an array literal
(§5.3's coercion): a division scan starts with an Int and continues in Floats. -/
def Value.mk' (shape : List Nat) (fallback : ElemTy) (elems : List Scalar) : Value :=
  let tys := elems.filterMap Scalar.ty?
  if tys.contains .float && tys.contains .int then
    { shape, ty := .float, elems := elems.map fun | .int v => .float (Float.ofInt v) | s => s }
  else { shape, ty := (tys.head?).getD fallback, elems }

def Value.first (v : Value) : Scalar := v.elems.headD .absent

def Value.render (v : Value) : String := renderElems v.shape v.elems

def Value.same (a b : Value) : Bool :=
  a.shape == b.shape
    && a.elems.length == b.elems.length
    && (a.elems.zip b.elems).all (fun (x, y) => x.same y)
    && (if a.elems.isEmpty then a.ty == b.ty else true)

/-! ### Numeric coercion

§5.3 gives Num "numeric coercion" without saying more. Read as: an Int
meeting a Float becomes a Float. Bool is not numeric (D45: §5.3's class table,
and no implicit coercion, principle 17). -/

def Scalar.toFloat : Scalar → Scalar
  | .int v => .float (Float.ofInt v)
  | s => s

/-- An enum value as the Sym it is a subtype of (§5.1). -/
def Scalar.toSym : Scalar → Scalar
  | .enm t i => .sym (t.values.getD i "?")
  | s => s

def unifyTy (a b : ElemTy) : R ElemTy :=
  match a, b with
  | .float, .int | .int, .float => pure .float
  -- An enum meets a Sym as the Sym it is (§5.1: an enum value works anywhere a
  -- Sym does); two different enums do not meet (D67).
  | .enm _, .sym | .sym, .enm _ => pure .sym
  | .enm s, .enm t =>
    if s == t then pure a
    else fail .typeErr s!"an array mixes the enums {s.name} and {t.name} (D67)"
  | _, _ =>
    if a == b then pure a
    else fail .typeErr s!"an array mixes {a.name} with {b.name}"

def Value.coerceTo (t : ElemTy) (v : Value) : Value :=
  if t == .float && v.ty == .int then
    { v with ty := .float, elems := v.elems.map Scalar.toFloat }
  else if t == .sym then { v with ty := t, elems := v.elems.map Scalar.toSym }
  else { v with ty := t }

/-- An array literal `[a, b, c]`: the items become the major cells. The
element type is the one the typed items share; items with no type yet take
it, and when no item has one the array has none either (D108). -/
def stack (vs : List Value) : R Value := do
  match vs with
  | [] => pure { shape := [0], ty := .int, elems := [], typed := false }
  | v :: _ =>
    unless vs.all (fun w => w.shape == v.shape) do
      fail .typeErr "a ragged array: its items have different shapes, and Garo arrays are rectangular (D45)"
    let tys := (vs.filter Value.typed).map (·.ty)
    let ty ← match tys with
      | [] => pure ElemTy.int
      | t :: ts => ts.foldlM unifyTy t
    let cells := vs.map (Value.coerceTo ty)
    pure { shape := vs.length :: v.shape, ty, elems := cells.foldr (fun w acc => w.elems ++ acc) [],
           typed := !tys.isEmpty }

end Garo
