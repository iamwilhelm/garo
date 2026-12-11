import Garo.Num
import Garo.Datum

/-
A function operand, as a family sees it.

NOTE: an open syllable (a bare form, or lift) takes a function glued on its
left (§3.4, D14): a primitive (`+다`), a block (`{x - y}다`), a named or
derived function (`(긱 0)`, `×|`). The families never see syntax: the
evaluator turns each operand into an `Op` with its monadic and dyadic
meanings, so a family's code is plain semantics over values.

An operand takes any datum (`monadD`, `dyadD`), so a block can run over a
table's rows as records (§9.6: `{x.status = `shipped}니 t`); `dyad` is the
array face a fold and a comparison use.

`prim` is kept when the operand is a bare primitive, because a bare form with
a primitive that has a quality-final twin IS that final (D45): `+다` is 닫,
`⌈라` is 락. The twin shares its code, so the §3.4 law holds by construction.
-/
namespace Garo

/-- How many arguments a function takes when its form fixes the count (D8):
swap, a two-name block and a two-data syllable take two; self, a one-name block
and a one-data syllable take one. -/
inductive Takes where
  | one | two
  deriving BEq, Repr

/-- A fixed argument count, and what a call with the other count says. -/
structure Fixed where
  takes : Takes
  refusal : String

structure Op where
  /-- How the operand is written, for messages. -/
  label : String
  prim : Option Prim := none
  /-- The argument count the operand's form fixes, if it fixes one. A syllable
  checks it against what its term gives the operand before reading any data
  (§5.12, D131), so `(+|)다 [1]` fails as `(+|)다 [1, 2]` does. A primitive
  is checked by its own guards and leaves this empty. -/
  fixed : Option Fixed := none
  monadD : Datum → R Datum
  dyadD : Datum → Datum → R Datum

def Datum.asArray (what : String) : Datum → R Value
  | .arr v => pure v
  | d => fail .typeErr s!"{what} needs an array, not {d.kindName}"

def Op.dyad (f : Op) (x y : Value) : R Value := do
  (← f.dyadD (.arr x) (.arr y)).asArray s!"{f.label}'s result"

def Op.ofPrim (p : Prim) : Op where
  label := p.symbol
  prim := some p
  monadD _ := fail .typeErr s!"{p.symbol} is dyadic here: Garo's math symbols have no monadic meaning (use {p.symbol}| for x {p.symbol} x)"
  dyadD a b := do
    pure (.arr (← pointwise p (← a.asArray p.symbol) (← b.asArray p.symbol)))

/-- Apply a dyadic operand to two scalars, as a fold does. -/
def Op.dyadScalar (f : Op) (a b : Scalar) : R Scalar := do
  let r ← f.dyad (Value.scalar a) (Value.scalar b)
  if r.isScalar then pure r.first
  else fail .typeErr s!"{f.label} must return a scalar when it combines two elements"

/-- What a syllable is applied to: its glued operand (open syllables only),
its value parameters, and its data, in the counts its `Form` declares. -/
structure Args where
  op : Option Op := none
  params : List Value := []
  data : List Datum := []

def Args.operand (a : Args) : R Op :=
  match a.op with
  | some f => pure f
  | none => fail .typeErr "this syllable is open: it needs a function operand glued on its left (§3.4, D14)"

def Args.param (a : Args) : R Value :=
  match a.params with
  | [p] => pure p
  | _ => fail .typeErr "this syllable takes one value parameter"

/-- A whole number ≥ least: a count, a length, a window size, a dimension. -/
def countOf (what : String) (least : Nat := 0) (s : Scalar) : R Nat :=
  match s with
  | .int n => if n ≥ least then pure n.toNat else fail .typeErr s!"{what} must be ≥ {least}"
  | _ => fail .typeErr s!"{what} must be a whole number"

/-- The value parameter as one whole number ≥ least. -/
def Args.count (a : Args) (what : String) (least : Nat := 0) : R Nat := do
  let p ← a.param
  unless p.isScalar do fail .typeErr s!"{what} must be one number"
  countOf what least p.first

end Garo
