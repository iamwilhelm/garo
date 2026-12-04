import Garo.Value

/-
Scalar arithmetic: the primitive math symbols, pointwise application, and the
exact Float sum.

NOTE: the rules here are D45's (slice 1):
- Int ÷ Int is a Float, so 1 ÷ 2 = 0.5 and no division silently truncates.
- Bool is not numeric: `true + 1` is a type error. Bools are ordered,
  false < true, so max and min still work on them.
- A Float operation with no defined result (∞ − ∞, 0 × ∞) is a `domain
  error, like ÷0. Garo has no NaN, because a NaN spreads silently through
  every later result (principle 9).
- Pointwise application zips equal shapes and extends a rank-0 value over any
  shape. Any other mismatch is a `domain error; aligning two shapes is
  lift's job (ㅂ), with a policy the program states (§3.1, D13).
-/
namespace Garo

/-- The primitive functions: §4.5's lexical table (+ × ÷ ⌈ ⌊ < >), - (§4.5's
`(Id - Avg)`), and comparisons (= is equality inside an expression, §9.6). -/
inductive Prim where
  | add | sub | mul | div | max | min | lt | gt | le | ge | eq | ne
  deriving Repr, BEq, DecidableEq, Inhabited

def Prim.symbol : Prim → String
  | .add => "+" | .sub => "-" | .mul => "×" | .div => "÷" | .max => "⌈" | .min => "⌊"
  | .lt => "<" | .gt => ">" | .le => "≤" | .ge => "≥" | .eq => "=" | .ne => "≠"

def Prim.ofChar : Char → Option Prim
  | '+' => some .add | '-' => some .sub | '×' => some .mul | '÷' => some .div
  | '⌈' => some .max | '⌊' => some .min | '<' => some .lt | '>' => some .gt
  | '≤' => some .le | '≥' => some .ge | '=' => some .eq | '≠' => some .ne
  | _ => none

def Prim.isComparison : Prim → Bool
  | .lt | .gt | .le | .ge | .eq | .ne => true
  | _ => false

def floatResult (p : Prim) (r : Float) : R Scalar :=
  if r.isNaN then fail .domain s!"{p.symbol} has no defined Float result here (∞ - ∞, 0 × ∞): Garo has no NaN"
  else pure (.float r)

def compareBy (p : Prim) (lt eq : Bool) : Bool :=
  match p with
  | .lt => lt | .gt => !lt && !eq | .le => lt || eq | .ge => !lt
  | .eq => eq | .ne => !eq
  | _ => false

/-! ### Rounding exact values to a double

Every finite double is a whole number of units of 2⁻¹⁰⁷⁴, the smallest
subnormal. So an exact value (a sum of doubles, a quotient of Ints) can be
held as an integer count of finer units and rounded to a double once. -/

/-- The double nearest to a · 2⁻⁽¹⁰⁷⁴⁺ᵍ⁾, ties to even. Keep the top 53 bits of
a (never finer than the 2⁻¹⁰⁷⁴ grid) and round the rest away; the bit pattern of
a double is then just (dropped − g bits << 52) + kept bits, because doubles are
ordered like their bit patterns. Past the largest double the result is ∞. -/
def ofScaledUnits (a g : Nat) : Float :=
  let dropped := max (a.log2 + 1 - 53) g
  let kept := a >>> dropped
  let rest := a - (kept <<< dropped)
  let half := if dropped == 0 then 0 else 2 ^ (dropped - 1)
  let roundUp := dropped > 0 && (rest > half || (rest == half && kept % 2 == 1))
  let bits := min (((dropped - g) <<< 52) + (if roundUp then kept + 1 else kept)) 0x7FF0000000000000
  Float.ofBits bits.toUInt64

/-- The double nearest to n · 2⁻¹⁰⁷⁴, ties to even. -/
def ofUnits (n : Int) : Float :=
  let mag := ofScaledUnits n.natAbs 0
  if n < 0 then -mag else mag

/-- x ÷ y for Ints, as the double nearest to the exact quotient (D45.5),
rounded once. The quotient is computed in units of 2⁻ᴷ with K large enough
for 60 bits beyond the double's precision, plus a sticky bit for any
remainder, so the one rounding sees every bit that matters. Huge Ints never
overflow on the way to a Float: 10⁴⁰⁰ ÷ 10⁴⁰⁰ is 1.0. -/
def ratioToFloat (x y : Int) : Float :=
  let a := x.natAbs
  let b := y.natAbs
  let k := 1074 + 60 + b.log2 + 1
  let q := (a <<< k) / b
  let sticky := if (a <<< k) % b == 0 then 0 else 1
  let mag := ofScaledUnits (2 * q + sticky) (k + 1 - 1074)
  if (x < 0) != (y < 0) && x != 0 then -mag else mag

def intBinop (p : Prim) (x y : Int) : R Scalar :=
  match p with
  | .add => pure (.int (x + y))
  | .sub => pure (.int (x - y))
  | .mul => pure (.int (x * y))
  | .div =>
    if y == 0 then fail .domain "division by zero (§17.3)"
    else pure (.float (ratioToFloat x y))
  | .max => pure (.int (if x < y then y else x))
  | .min => pure (.int (if x < y then x else y))
  | _ => pure (.bool (compareBy p (decide (x < y)) (x == y)))

/-- -0.0: a zero with its sign bit set. -/
def isNegZero (x : Float) : Bool := x == 0 && x.toBits >>> 63 == 1

def floatBinop (p : Prim) (x y : Float) : R Scalar :=
  match p with
  | .add => floatResult p (x + y)
  | .sub => floatResult p (x - y)
  | .mul => floatResult p (x * y)
  | .div => if y == 0 then fail .domain "division by zero (§17.3), for Float too" else floatResult p (x / y)
  -- NOTE: max and min order -0.0 below 0.0, as IEEE 754-2019's maximum and
  -- minimum do, so of two tied zeros they pick the same one in either order
  -- and are commutative bit for bit (D89). Only the zeros tie: Garo has no
  -- NaN. `<` and `=` still tie the zeros.
  | .max => pure (.float (if x < y then y else if y < x then x else if isNegZero x then y else x))
  | .min => pure (.float (if x < y then x else if y < x then y else if isNegZero x then x else y))
  | _ => pure (.bool (compareBy p (x < y) (x == y)))

/-- Equality and order for the types without arithmetic. -/
def ordBinop (ty : String) (p : Prim) (lt eq : Bool) (pick : Bool → Scalar) : R Scalar :=
  match p with
  | .max => pure (pick (!lt))
  | .min => pure (pick lt)
  | .add | .sub | .mul | .div => fail .typeErr s!"{p.symbol} on {ty}: {ty} has no arithmetic (§5.3)"
  | _ => pure (.bool (compareBy p lt eq))

/-- A finite double as an exact count of units of 2⁻¹⁰⁷⁴. -/
def unitsOf (x : Float) : Int :=
  let b := x.toBits.toNat
  let exponent := (b >>> 52) &&& 0x7FF
  let fraction := b &&& (2 ^ 52 - 1)
  let mag := if exponent == 0 then fraction else (fraction + 2 ^ 52) <<< (exponent - 1)
  if b >>> 63 == 1 then -(mag : Int) else mag

/-- An Int against a Float, exactly (D90). An Int of at most 2⁵³ in size is
a Float exactly, so the two compare as Floats; a larger one is compared as a
count of units of 2⁻¹⁰⁷⁴, which every finite Float is. -/
def compareIntFloat (x : Int) (y : Float) : Ordering :=
  if y.isInf then (if y > 0 then .lt else .gt)
  else if x.natAbs ≤ 2 ^ 53 then
    let fx := Float.ofInt x
    if fx < y then .lt else if y < fx then .gt else .eq
  else compare (x * 2 ^ 1074) (unitsOf y)

/-- An Int meets a Float, the Int first or second. Arithmetic makes the Int a
Float (§5.3). Comparison, max and min compare the two exactly, so `=` stays
transitive across Int and Float keys and a join on them is associative (D90).
Max and min still give a Float; on a tie they are floatBinop's, so the zeros
order as D89 says. -/
def intFloatBinop (p : Prim) (x : Int) (y : Float) (intFirst : Bool) : R Scalar :=
  let byFloats := if intFirst then floatBinop p (Float.ofInt x) y else floatBinop p y (Float.ofInt x)
  let c := compareIntFloat x y
  match p with
  | .eq | .ne | .lt | .gt | .le | .ge =>
    let c := if intFirst then c else c.swap
    pure (.bool (compareBy p (c == .lt) (c == .eq)))
  | .max => if c == .eq then byFloats else pure (.float (if c == .gt then Float.ofInt x else y))
  | .min => if c == .eq then byFloats else pure (.float (if c == .lt then Float.ofInt x else y))
  | _ => byFloats

def scalarBinop (p : Prim) (a b : Scalar) : R Scalar :=
  match a, b with
  | .absent, _ | _, .absent => pure .absent
  | .int x, .int y => intBinop p x y
  | .int x, .float y => intFloatBinop p x y true
  | .float x, .int y => intFloatBinop p y x false
  | .float x, .float y => floatBinop p x y
  | .bool x, .bool y => ordBinop "Bool" p (!x && y) (x == y) (fun first => .bool (if first then x else y))
  | .sym x, .sym y => ordBinop "Sym" p (decide (x < y)) (x == y) (fun first => .sym (if first then x else y))
  -- Enum values order by declaration (D24); an enum meets a Sym only for
  -- equality, by name, since a Sym has no place in the enum's order (D67).
  | .enm s i, .enm t j =>
    if s != t then fail .typeErr s!"{p.symbol} between {s.name} and {t.name}: two enums do not mix (D67)"
    else ordBinop s.name p (decide (i < j)) (i == j) (fun first => .enm s (if first then i else j))
  | .enm s i, .sym y | .sym y, .enm s i =>
    match p with
    | .eq | .ne => pure (.bool (compareBy p false (s.values.getD i "" == y)))
    | _ => fail .typeErr s!"{p.symbol} between {s.name} and Sym: an enum's order is its declaration, which a Sym is outside (D67)"
  | .text x, .text y => ordBinop "Text" p (decide (x < y)) (x == y) (fun first => .text (if first then x else y))
  -- Dates and durations (§5.1, D72): a date minus a date is a duration, a date
  -- moves by a duration, durations add and scale; a date plus a date is nonsense.
  | .date x, .date y =>
    if p == .sub then pure (.duration (x - y))
    else ordBinop "Date" p (decide (x < y)) (x == y) (fun first => .date (if first then x else y))
  | .date x, .duration y =>
    match p with
    | .add => pure (.date (x + y))
    | .sub => pure (.date (x - y))
    | _ => fail .typeErr s!"{p.symbol} between Date and Duration: a date moves by + or - a duration (§5.1)"
  | .duration x, .date y =>
    if p == .add then pure (.date (x + y))
    else fail .typeErr s!"{p.symbol} between Duration and Date: write the date first (§5.1)"
  | .duration x, .duration y =>
    match p with
    | .add => pure (.duration (x + y))
    | .sub => pure (.duration (x - y))
    | .mul | .div => fail .typeErr s!"{p.symbol} between two durations: scale a duration by an Int (§5.1)"
    | _ => ordBinop "Duration" p (decide (x < y)) (x == y) (fun first => .duration (if first then x else y))
  | .duration x, .int k | .int k, .duration x =>
    if p == .mul then pure (.duration (x * k))
    else fail .typeErr s!"{p.symbol} between Duration and Int: a duration scales by × (§5.1)"
  | x, y =>
    fail .typeErr s!"{p.symbol} between {(x.ty?.map ElemTy.name).getD "?"} and {(y.ty?.map ElemTy.name).getD "?"}: no implicit conversion (D45)"

/-- The element type `scalarBinop p` gives on two element types, or `none`
where it refuses them. It is the check that runs before any element is
applied (§5.12): a fold's operand must give back its own result type on
every step, which no length can show (D76.3). -/
def Prim.typeOn (p : Prim) (x y : ElemTy) : Option ElemTy :=
  let num := (x == .int || x == .float) && (y == .int || y == .float)
  if p.isComparison then
    if num || x == y then some .bool
    else match x, y with
      | .enm _, .sym | .sym, .enm _ => if p == .eq || p == .ne then some .bool else none
      | _, _ => none
  else if num then
    if p == .div then some .float
    else if x == .float || y == .float then some .float else some .int
  else match p, x, y with
    | .max, x, y | .min, x, y => if x == y && x != .result then some x else none
    | .sub, .date, .date => some .duration
    | .add, .date, .duration | .sub, .date, .duration | .add, .duration, .date => some .date
    | .add, .duration, .duration | .sub, .duration, .duration => some .duration
    | .mul, .duration, .int | .mul, .int, .duration => some .duration
    | _, _, _ => none

/-- Whether p applies to two element types, checked without applying it to
any value, so no data can fail the check (§5.12): in `[`none, 1] ÷ [0, 1]`
the 1 and the 0 never meet. -/
def Prim.checkOn (p : Prim) (x y : ElemTy) : R Unit :=
  if (p.typeOn x y).isSome then pure ()
  else fail .typeErr s!"{p.symbol} between {x.name} and {y.name}: no implicit conversion (D45)"

def resultTy (p : Prim) (a b : ElemTy) : ElemTy :=
  if p.isComparison then .bool
  -- Two dates make a duration only by subtraction; max and min pick a date.
  else if a == .date && b == .date then (if p == .sub then .duration else .date)
  else if a == .date || b == .date then .date
  else if a == .duration || b == .duration then .duration
  else if p == .div then .float
  else if a == .float || b == .float then .float
  else a

/-- Apply a primitive pointwise: equal shapes zip, a rank-0 side extends. -/
def pointwise (p : Prim) (a b : Value) : R Value := do
  -- A side with no type yet takes the other's (D108): `[] ⌈ `a` is Sym.
  let (aTy, bTy) := (if a.typed then a.ty else b.ty, if b.typed then b.ty else a.ty)
  let ty := resultTy p aTy bTy
  -- The element types are checked before the shapes (§5.12): Bools plus
  -- Ints is a type error whatever the lengths, a typed empty side included,
  -- and a side with no type is checked as the other's type.
  if a.typed || b.typed then p.checkOn aTy bTy
  -- A rank is a type: two nonzero ranks that differ never pair, whatever
  -- the lengths; only a length mismatch is data (D76.2).
  if a.rank != b.rank && a.rank != 0 && b.rank != 0 then
    fail .typeErr s!"{p.symbol} between ranks {a.rank} and {b.rank}: only a scalar extends implicitly; align other ranks with lift (ㅂ, §3.1)"
  if a.shape == b.shape then
    let es ← (a.elems.zip b.elems).mapM (fun (x, y) => scalarBinop p x y)
    pure (Value.mk' a.shape ty es)
  else if a.isScalar then
    let es ← b.elems.mapM (scalarBinop p a.first)
    pure (Value.mk' b.shape ty es)
  else if b.isScalar then
    let es ← a.elems.mapM (fun x => scalarBinop p x b.first)
    pure (Value.mk' a.shape ty es)
  else
    fail .domain s!"{p.symbol} on shapes {a.shape} and {b.shape}: only a scalar extends implicitly; align other shapes with lift (ㅂ, §3.1)"

/-! ### The exact Float sum (D45, ruling #40)

A Float sum is the exact sum of its elements, rounded once to the nearest
double. That makes it independent of order and grouping, so a running total
kept up to date by additions and subtractions always equals a recompute (D30),
which a rounded-at-every-step sum cannot promise: (1e16 + 1) − 1e16 is 0.

Every finite double is a whole number of units of 2⁻¹⁰⁷⁴, the smallest
subnormal, so the exact sum is an integer count of those units, and rounding
it back is a few lines of bit arithmetic. -/

/-- A sum in progress: the exact finite part, and which infinities were seen. -/
structure SumState where
  units : Int := 0
  posInf : Bool := false
  negInf : Bool := false

def SumState.add (s : SumState) (x : Float) : SumState :=
  if !x.isInf then { s with units := s.units + unitsOf x }
  else if x > 0 then { s with posInf := true }
  else { s with negInf := true }

def SumState.result (s : SumState) : R Float :=
  if s.posInf && s.negInf then fail .domain "the sum of ∞ and -∞ has no defined result"
  else if s.posInf then pure floatInf
  else if s.negInf then pure (-floatInf)
  else pure (ofUnits s.units)

def exactSum (xs : List Float) : R Float :=
  (xs.foldl SumState.add {}).result

end Garo
