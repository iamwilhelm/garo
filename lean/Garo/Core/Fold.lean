import Garo.Op
import Garo.Lattice

/-
Folds: what a lane of values collapses to, and how one lane is aggregated
along each of the three relations the families use (§3.1):

  all     every element goes to one output          reduce (ㄷ)
  prefix  output i collects elements 0 … i          scan (ㄹ)
  window  output i collects the w elements ending at i   local (ㅎ)

So reduce, scan and local are one operation, aggregate-along-a-relation,
with three relations. The final names the monoid (ㄱ max, ㄴ min, ㄷ sum,
ㄹ product, ㅁ count, ㅇ mean) or the bare form folds with the operand.

NOTE: the rules, with the decision behind each:
- Fold order is left: ((x₁ f x₂) f …) f xₙ (D43). It matters only for an
  operand whose result depends on grouping: `-다 [1, 2, 3]` is −4.
- A Float sum is the exact sum rounded once (D45.1), so it never depends on
  order: 닫 [0.1, 0.2, 0.3] is 0.6. A Float product folds left (D43).
- Absence propagates through every aggregation, count included: `담 [1,
  `none, 3]` is absent. To aggregate the present elements, skip the absent
  ones first: `담 (닢 x)`.
- An empty lane: sum 0, product 1, count 0, the true values. Max, min, mean,
  and a fold of a block have no true value for nothing, so they are absent
  (D45.3).
- Mean is sum ÷ count (§6.12), and Int ÷ Int is a Float (D45.5).

Each relation has its own kernel. A prefix is computed incrementally, one
step per element, and gives bit for bit what folding every prefix from
scratch gives (D30's oracle, which `aggregate` on each prefix is): the exact
sum carries its state in units, max, min and the folds are left folds, and
absence, once seen, stays.
-/
namespace Garo.Core

def needsNumbers (what : String) (ty : ElemTy) : R Unit :=
  match ty with
  | .int | .float => pure ()
  | _ => fail .typeErr s!"{what} needs numbers; {ty.name} has no arithmetic (§5.3, D45)"

def floatsOf (xs : List Scalar) : List Float :=
  xs.map fun | .int v => Float.ofInt v | .float v => v | _ => 0.0

def intsOf (xs : List Scalar) : List Int :=
  xs.map fun | .int v => v | _ => 0

def sumOf (ty : ElemTy) (xs : List Scalar) : R Scalar := do
  -- A sum of texts is their concatenation (§5.5: 닫 needs Add or Concat), "" for none.
  if ty == .text then
    return .text (String.join (xs.map fun | .text s => s | _ => ""))
  -- Durations add; dates do not (§5.1).
  if ty == .duration then
    return .duration ((xs.map fun | .duration d => d | _ => 0).foldl (· + ·) 0)
  if ty == .date then fail .typeErr "a sum of dates has no meaning: dates are not Add (§5.1); subtract two to get a duration"
  needsNumbers "sum" ty
  if ty == .float then pure (.float (← exactSum (floatsOf xs)))
  else pure (.int ((intsOf xs).foldl (· + ·) 0))

def productOf (ty : ElemTy) (xs : List Scalar) : R Scalar := do
  needsNumbers "product" ty
  if ty == .float then xs.foldlM (scalarBinop .mul) (.float 1.0)
  else pure (.int ((intsOf xs).foldl (· * ·) 1))

/-- The mean and the population σ of some Floats, from exact sums (D45.1). -/
def meanAndSd (xs : List Float) : R (Float × Float) := do
  let n := Float.ofNat xs.length
  let mean := (← exactSum xs) / n
  -- With ∞ in the data the deviations are ∞ − ∞, so σ has no value:
  -- Garo has no NaN (D45.8), and 긍 once gave [nan, nan].
  if mean.isNaN || mean.isInf then
    fail .domain "σ has no defined result: the data holds ∞ (Garo has no NaN, D45.8)"
  let sd := Float.sqrt ((← exactSum (xs.map fun x => (x - mean) * (x - mean))) / n)
  -- Squared deviations of values near the Float limit overflow, so σ is ∞,
  -- and a deviation divided by it may be ∞ / ∞: no result either (D45.8).
  if sd.isNaN || sd.isInf then
    fail .domain "σ has no Float result: the squared deviations overflow (Garo has no NaN, D45.8)"
  pure (mean, sd)

inductive Agg where
  | sum | prod | max | min | count | mean
  /-- A bare form: fold with the function operand (§3.4). -/
  | fold (f : Op)

/-- The aggregation a quality final names. -/
def Agg.ofQuality : Quality → Option Agg
  | .greater => some .max
  | .lesser => some .min
  | .additive => some .sum
  | .multiplicative => some .prod
  | .cardinality => some .count
  | .balanced => some .mean
  | _ => none

/-- A bare form's aggregation. A primitive operand with a quality-final twin
is that final (D45.2), so `+다` and 닫 are one operation, not two that agree. -/
def Agg.ofOperand (f : Op) : Agg :=
  match f.prim with
  | some .add => .sum
  | some .mul => .prod
  | some .max => .max
  | some .min => .min
  | _ => .fold f

def Agg.outTy (agg : Agg) (ty : ElemTy) : ElemTy :=
  match agg with
  | .count => .int
  | .mean => if ty == .date || ty == .duration then ty else .float
  -- A fold by a primitive has the primitive's type on two elements, so a
  -- one-element lane is that type too (`÷다 [8]` is 8.0, D76.3).
  | .fold f => match f.prim with
    | some p => (p.typeOn ty ty).getD ty
    | none => ty
  | _ => ty

/-- Whether an aggregation applies to an element type, checked before any
lane is folded (§5.12): a product of durations is a type error even when a
window never fills. -/
def aggTypeCheck (agg : Agg) (ty : ElemTy) : R Unit :=
  match agg with
  | .sum => if ty == .int || ty == .float || ty == .text || ty == .duration then pure () else
      fail .typeErr s!"sum needs numbers, texts or durations; {ty.name} has none (§5.3, D45)"
  | .prod => needsNumbers "product" ty
  | .mean => if ty == .int || ty == .float || ty == .date || ty == .duration then pure () else needsNumbers "mean" ty
  | .max | .min => if ty == .result then fail .typeErr "a Result has no order" else pure ()
  -- A fold by a primitive must give back its own type on every step, or a
  -- lane's type would depend on its length: `<다 [3]` would be 3 and
  -- `<다 [1, 2]` true (D76.3).
  | .fold f => match f.prim with
    | some p =>
      match p.typeOn ty ty with
      | some r => unless p.typeOn r ty == some r do
          fail .typeErr s!"a fold's operand must give back its own type: {p.symbol} on two {ty.name}s gives a {r.name}, and {r.name} {p.symbol} {ty.name} has no type (D76.3)"
      | none => fail .typeErr s!"{p.symbol} does not apply to {ty.name} (§5.3)"
    | none => pure ()
  | _ => pure ()

/-- Collapse one lane: the `all` relation, and the definition the other two
kernels reproduce. -/
def aggregate (agg : Agg) (ty : ElemTy) (xs : List Scalar) : R Scalar := do
  if let .fold f := agg then
    return ← match xs with
      | [] => pure .absent
      | x :: rest => rest.foldlM f.dyadScalar x
  if xs.any Scalar.isAbsent then return .absent
  match agg with
  | .count => pure (.int xs.length)
  | .sum => sumOf ty xs
  | .prod => productOf ty xs
  | .max => match xs with
    | [] => pure .absent
    | x :: rest => rest.foldlM (scalarBinop .max) x
  | .min => match xs with
    | [] => pure .absent
    | x :: rest => rest.foldlM (scalarBinop .min) x
  | .mean =>
    unless ty == .date || ty == .duration do needsNumbers "mean" ty
    if xs.isEmpty then return .absent
    -- The mean of dates is a date, of durations a duration (§5.5): the mean
    -- day count, rounded down to a whole day (D72).
    if ty == .date || ty == .duration then
      let days := xs.map fun | .date d | .duration d => d | _ => 0
      let mean := Int.fdiv (days.foldl (· + ·) 0) (Int.ofNat xs.length)
      return if ty == .date then .date mean else .duration mean
    scalarBinop .div (← sumOf ty xs) (.int xs.length)
  | .fold _ => pure .absent

/-- The `prefix` relation: output i aggregates elements 0 … i, in one pass.
Each step keeps what the next prefix needs (the running fold, the exact sum's
units, the count), so the result is the per-prefix definition's, bit for bit. -/
def aggregatePrefix (agg : Agg) (ty : ElemTy) (xs : List Scalar) : R (List Scalar) := do
  if xs.isEmpty then return []
  -- The incremental kernel is for numbers; other types fold each prefix.
  if !(ty == .int || ty == .float) && !(agg matches .fold _) then
    return ← (List.range xs.length).mapM fun i => aggregate agg ty (xs.take (i + 1))
  match agg with
  | .fold f =>
    let mut out : List Scalar := []
    let mut acc : Option Scalar := none
    for x in xs do
      let next ← match acc with
        | none => pure x
        | some a => f.dyadScalar a x
      acc := some next
      out := out ++ [next]
    pure out
  | _ =>
    -- Once an absent element is in the prefix, every later prefix is absent.
    let present := xs.takeWhile (!·.isAbsent)
    let tail := List.replicate (xs.length - present.length) Scalar.absent
    if present.isEmpty then return tail
    match agg with
    | .count => pure ((List.range present.length).map (fun i => Scalar.int (Int.ofNat (i + 1))) ++ tail)
    | .sum | .mean =>
      needsNumbers (if agg matches .mean then "mean" else "sum") ty
      let mut out : List Scalar := []
      let mut units : SumState := {}
      let mut total : Int := 0
      let mut n : Nat := 0
      for x in present do
        n := n + 1
        let s ← if ty == .float then do
            units := units.add ((floatsOf [x]).headD 0)
            pure (Scalar.float (← units.result))
          else do
            total := total + (intsOf [x]).headD 0
            pure (Scalar.int total)
        out := out ++ [← if agg matches .mean then scalarBinop .div s (.int n) else pure s]
      pure (out ++ tail)
    | .prod =>
      needsNumbers "product" ty
      let mut out : List Scalar := []
      let mut acc : Scalar := if ty == .float then .float 1.0 else .int 1
      for x in present do
        acc ← if ty == .float then scalarBinop .mul acc x
          else pure (.int ((intsOf [acc]).headD 1 * (intsOf [x]).headD 0))
        out := out ++ [acc]
      pure (out ++ tail)
    | .max | .min =>
      let p : Prim := if agg matches .max then .max else .min
      let mut out : List Scalar := []
      let mut acc : Option Scalar := none
      for x in present do
        let next ← match acc with
          | none => pure x
          | some a => scalarBinop p a x
        acc := some next
        out := out ++ [next]
      pure (out ++ tail)
    | .fold _ => pure tail

/-- The `window` relation: output i aggregates the w elements ending at i; the
first w − 1 outputs have no full window and are absent (D52.2). -/
def aggregateWindow (agg : Agg) (ty : ElemTy) (w : Nat) (xs : List Scalar) : R (List Scalar) :=
  (List.range xs.length).mapM fun i =>
    if i + 1 < w then pure .absent
    else aggregate agg ty ((xs.drop (i + 1 - w)).take w)

end Garo.Core
