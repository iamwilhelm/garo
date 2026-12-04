import Garo.Core.Fold
import Garo.Core.Term

/-
Proofs about the fold kernels (`Garo/Core/Fold.lean`): what reduce, scan and
local give a lane of present Ints, and the §6 laws that follow, for every
lane, not a sample of them.

NOTE: these are theorems about the interpreter's own kernels, `aggregate`
(reduce, ㄷ), `aggregatePrefix` (scan, ㄹ) and `aggregateWindow` (local, ㅎ),
not about a model of them: a change to a kernel that breaks one fails the
build. They cover what those functions do to a lane. They do not cover the
plumbing that cuts an array into lanes and puts the results back (`each` in
`Core/Data.lean`, and the evaluator, which is a `partial def` Lean cannot
reason about); `garo laws` still checks the surface forms end to end.

They are for Ints. The Float forms are in `FoldTypes.lean` (a Float sum's
order independence, D45.1, and its scan), `Incremental.lean` (inserts and
deletes through the exact sum's state) and `FloatSum.lean` (rollups, running
totals across batches, tiling and zeros, D104, and where the rounded forms
fail). None needs a fact about Floats but what evaluating them gives. A mean of Ints is a Float,
but the theorems below only say which Int division it is, which needs no
fact about Floats. So a law that needs a fact about the division's rounding
is not here: §6.1's mean idempotence, 당 (x ++ x) = 당 x, needs
`ratioToFloat (2s) (2n) = ratioToFloat s n`, which `Garo/Proofs/Mean.lean`
proves from the bits the rounding (`ofScaledUnits`) picks (D82).

Two laws are about how a form resolves, not what a kernel computes (D99): a
bare form with `+`, `×`, `⌈` or `⌊` resolves to the aggregation its quality
final names (`bare_prim_is_final`, §3.4, D45.2), and the mean of A ++ B is
their sums over their counts (`mean_append`, §6.6).

The scan theorem is the one that compares two pieces of code: for Ints the
scan kernel is an incremental loop, not a reduce of each prefix, and
`scan_is_reduce_of_each_prefix` proves the two agree for every list
(the claim D30's oracle makes, and §6.2's law is its last element).
-/
namespace Garo.Proofs

open Garo Garo.Core

/-- A lane of present Ints. -/
def ints (xs : List Int) : List Scalar := xs.map .int

/-! ### Int arithmetic the proofs use -/

theorem foldl_add (c : Int) (l : List Int) : l.foldl (· + ·) c = c + l.sum := by
  induction l generalizing c with
  | nil => simp
  | cons y ys ih => simp [List.foldl_cons, ih]; omega

/-- The product the kernel computes: a left fold of × from 1. -/
def prod (l : List Int) : Int := l.foldl (· * ·) 1

theorem foldl_mul (c : Int) (l : List Int) : l.foldl (· * ·) c = c * prod l := by
  induction l generalizing c with
  | nil => simp [prod]
  | cons y ys ih => simp only [List.foldl_cons, prod]; rw [ih, ih (1 * y)]; simp [Int.mul_assoc]

@[simp] theorem prod_nil : prod [] = 1 := rfl
@[simp] theorem prod_cons (y : Int) (ys : List Int) : prod (y :: ys) = y * prod ys := by
  simp only [prod, List.foldl_cons]; rw [foldl_mul]; simp [prod]

theorem prod_append (a b : List Int) : prod (a ++ b) = prod a * prod b := by
  simp only [prod, List.foldl_append]; rw [foldl_mul]; rfl

theorem foldl_max_init (c d : Int) (l : List Int) : l.foldl max (max c d) = max c (l.foldl max d) := by
  induction l generalizing d with
  | nil => rfl
  | cons y ys ih => simp only [List.foldl_cons]; rw [Int.max_assoc, ih]

theorem foldl_min_init (c d : Int) (l : List Int) : l.foldl min (min c d) = min c (l.foldl min d) := by
  induction l generalizing d with
  | nil => rfl
  | cons y ys ih => simp only [List.foldl_cons]; rw [Int.min_assoc, ih]

/-- A running max is at least where it started. -/
theorem init_le_foldl_max (c : Int) (l : List Int) : c ≤ l.foldl max c := by
  induction l generalizing c with
  | nil => exact Int.le_refl c
  | cons y ys ih => exact Int.le_trans (Int.le_max_left c y) (ih (max c y))

theorem foldl_min_le_init (c : Int) (l : List Int) : l.foldl min c ≤ c := by
  induction l generalizing c with
  | nil => exact Int.le_refl c
  | cons y ys ih => exact Int.le_trans (ih (min c y)) (Int.min_le_left c y)

/-- Every element of a lane is at most its running max. -/
theorem le_foldl_max (c : Int) (l : List Int) (a : Int) (h : a ∈ c :: l) : a ≤ l.foldl max c := by
  induction l generalizing c with
  | nil => simp at h; subst h; exact Int.le_refl a
  | cons y ys ih =>
    simp only [List.foldl_cons]
    rcases List.mem_cons.mp h with h | h
    · subst h; exact Int.le_trans (Int.le_max_left a y) (init_le_foldl_max (max a y) ys)
    · rcases List.mem_cons.mp h with h | h
      · subst h; exact Int.le_trans (Int.le_max_right c a) (init_le_foldl_max (max c a) ys)
      · exact ih (max c y) (List.mem_cons_of_mem _ h)

theorem foldl_min_le (c : Int) (l : List Int) (a : Int) (h : a ∈ c :: l) : l.foldl min c ≤ a := by
  induction l generalizing c with
  | nil => simp at h; subst h; exact Int.le_refl a
  | cons y ys ih =>
    simp only [List.foldl_cons]
    rcases List.mem_cons.mp h with h | h
    · subst h; exact Int.le_trans (foldl_min_le_init (min a y) ys) (Int.min_le_left a y)
    · rcases List.mem_cons.mp h with h | h
      · subst h; exact Int.le_trans (foldl_min_le_init (min c a) ys) (Int.min_le_right c a)
      · exact ih (min c y) (List.mem_cons_of_mem _ h)

/-! ### The kernels' Int steps -/

@[simp] theorem takeWhile_true (l : List α) : List.takeWhile (fun _ => true) l = l := by
  induction l with
  | nil => rfl
  | cons x xs ih => simp [ih]

@[simp] theorem intsOf_ints (xs : List Int) : intsOf (xs.map .int) = xs := by
  induction xs with
  | nil => rfl
  | cons x xs ih => simp [intsOf] at *; exact ih

@[simp] theorem intsOf_single (v : Int) : intsOf [.int v] = [v] := rfl

@[simp] theorem intsOf_cons (v : Int) (l : List Scalar) : intsOf (.int v :: l) = v :: intsOf l := rfl

/-- The interpreter's Int max, min, + and ÷ are Lean's. -/
theorem binop_max (a b : Int) : scalarBinop .max (.int a) (.int b) = pure (.int (max a b)) := by
  simp only [scalarBinop, intBinop, Int.max_def]; congr 2; split <;> split <;> omega

theorem binop_min (a b : Int) : scalarBinop .min (.int a) (.int b) = pure (.int (min a b)) := by
  simp only [scalarBinop, intBinop, Int.min_def]; congr 2; split <;> split <;> omega

theorem binop_add (a b : Int) : scalarBinop .add (.int a) (.int b) = pure (.int (a + b)) := rfl

theorem binop_mul (a b : Int) : scalarBinop .mul (.int a) (.int b) = pure (.int (a * b)) := rfl

theorem binop_div (a b : Int) (h : b ≠ 0) : scalarBinop .div (.int a) (.int b) = pure (.float (ratioToFloat a b)) := by
  simp [scalarBinop, intBinop, h]

theorem foldlM_max (x : Int) (xs : List Int) :
    (xs.map Scalar.int).foldlM (scalarBinop .max) (.int x) = pure (.int (xs.foldl max x)) := by
  induction xs generalizing x with
  | nil => rfl
  | cons y ys ih => simp only [List.map_cons, List.foldlM_cons, binop_max, List.foldl_cons]; exact ih _

theorem foldlM_min (x : Int) (xs : List Int) :
    (xs.map Scalar.int).foldlM (scalarBinop .min) (.int x) = pure (.int (xs.foldl min x)) := by
  induction xs generalizing x with
  | nil => rfl
  | cons y ys ih => simp only [List.map_cons, List.foldlM_cons, binop_min, List.foldl_cons]; exact ih _

/-! ### What reduce gives a lane of present Ints -/

/-- What each quality final's reduce is, in Lean's Int arithmetic: the
lane's length, sum and product; its max and min, absent for no elements
(D45.3); and its mean, the Int division sum ÷ count (D45.5), absent for no
elements. -/
def reduceOf : Agg → List Int → Scalar
  | .count, l => .int l.length
  | .sum, l => .int l.sum
  | .prod, l => .int (prod l)
  | .max, [] => .absent
  | .max, y :: ys => .int (ys.foldl max y)
  | .min, [] => .absent
  | .min, y :: ys => .int (ys.foldl min y)
  | .mean, [] => .absent
  | .mean, y :: ys => .float (ratioToFloat (y :: ys).sum (y :: ys).length)
  | .fold _, _ => .absent

/-- The six quality finals' aggregations, as against a bare form's fold. -/
def IsFinal : Agg → Prop
  | .fold _ => False
  | _ => True

theorem reduce_count (l : List Int) : aggregate .count .int (ints l) = pure (.int l.length) := by
  simp [aggregate, ints, Scalar.isAbsent]

theorem reduce_sum (l : List Int) : aggregate .sum .int (ints l) = pure (.int l.sum) := by
  simp (config := { decide := true }) [aggregate, ints, Scalar.isAbsent, sumOf, needsNumbers, foldl_add]

theorem reduce_prod (l : List Int) : aggregate .prod .int (ints l) = pure (.int (prod l)) := by
  simp (config := { decide := true }) [aggregate, ints, Scalar.isAbsent, productOf, needsNumbers]; rfl

theorem reduce_max (x : Int) (l : List Int) : aggregate .max .int (ints (x :: l)) = pure (.int (l.foldl max x)) := by
  simp [aggregate, ints, Scalar.isAbsent]; exact foldlM_max x l

theorem reduce_min (x : Int) (l : List Int) : aggregate .min .int (ints (x :: l)) = pure (.int (l.foldl min x)) := by
  simp [aggregate, ints, Scalar.isAbsent]; exact foldlM_min x l

theorem reduce_mean (x : Int) (l : List Int) :
    aggregate .mean .int (ints (x :: l)) = pure (.float (ratioToFloat (x :: l).sum (x :: l).length)) := by
  simp (config := { decide := true }) [aggregate, ints, Scalar.isAbsent, sumOf, needsNumbers, foldl_add]
  rw [binop_div]
  all_goals first | omega | simp

/-- Reduce, for every quality final and every lane of present Ints. -/
theorem reduce_is (a : Agg) (ha : IsFinal a) (l : List Int) : aggregate a .int (ints l) = pure (reduceOf a l) := by
  cases a with
  | count => exact reduce_count l
  | sum => exact reduce_sum l
  | prod => exact reduce_prod l
  | max => cases l with
    | nil => rfl
    | cons y ys => exact reduce_max y ys
  | min => cases l with
    | nil => rfl
    | cons y ys => exact reduce_min y ys
  | mean => cases l with
    | nil => simp (config := { decide := true }) [aggregate, needsNumbers, reduceOf]
    | cons y ys => exact reduce_mean y ys
  | fold _ => exact absurd ha id

/-! ### What scan gives: the incremental loops -/

/-- The scan loop for sums: from any state, a lane of present Ints appends
each running total and adds the lane's sum. -/
theorem sum_loop (out : List Scalar) (u : SumState) (t : Int) (n : Nat) (ys : List Int) :
    List.foldl
      (fun (b : List Scalar × SumState × Int × Nat) a =>
        (b.fst ++ [Scalar.int (b.snd.snd.fst + (intsOf [a]).head?.getD 0)], b.snd.fst,
          b.snd.snd.fst + (intsOf [a]).head?.getD 0, b.snd.snd.snd + 1))
      (out, u, t, n) (List.map Scalar.int ys)
    = (out ++ (List.range ys.length).map (fun i => Scalar.int (t + (ys.take (i + 1)).sum)), u, t + ys.sum, n + ys.length) := by
  induction ys generalizing out t n with
  | nil => simp
  | cons y ys ih =>
    simp only [List.map_cons, List.foldl_cons]
    rw [ih]
    simp [intsOf, List.range_succ_eq_map, List.take_succ_cons]
    refine ⟨fun i _ => by omega, by omega, by omega⟩

/-- The scan loop for products. -/
theorem prod_loop (out : List Scalar) (c : Int) (ys : List Int) :
    List.foldl
      (fun (b : List Scalar × Scalar) a =>
        (b.fst ++ [Scalar.int ((intsOf [b.snd]).head?.getD 1 * (intsOf [a]).head?.getD 0)],
          Scalar.int ((intsOf [b.snd]).head?.getD 1 * (intsOf [a]).head?.getD 0)))
      (out, .int c) (List.map Scalar.int ys)
    = (out ++ (List.range ys.length).map (fun i => Scalar.int (c * prod (ys.take (i + 1)))), .int (c * prod ys)) := by
  induction ys generalizing out c with
  | nil => simp
  | cons y ys ih =>
    simp only [List.map_cons, List.foldl_cons, intsOf_single, List.head?_cons, Option.getD_some]
    rw [ih]
    simp [List.range_succ_eq_map, Function.comp_def, Int.mul_assoc]

/-- The scan loop for max and min: from a known accumulator, each step
appends the running max (or min) of the prefix. The loop's body is a
parameter, given by what one step does. -/
theorem forIn_running (op : Int → Int → Int) (f : Int → List Scalar × Option Scalar → R (ForInStep (List Scalar × Option Scalar)))
    (hf : ∀ a out c, f a (out, some (.int c)) = pure (.yield (out ++ [.int (op c a)], some (.int (op c a)))))
    (ys : List Int) (out : List Scalar) (c : Int) :
    forIn ys (out, some (.int c)) f
      = pure (out ++ (List.range ys.length).map (fun i => .int ((ys.take (i + 1)).foldl op c)), some (.int (ys.foldl op c))) := by
  induction ys generalizing out c with
  | nil => simp
  | cons y ys ih =>
    rw [List.forIn_cons, hf]
    simp only [pure_bind]
    rw [ih]
    simp [List.range_succ_eq_map, Function.comp_def]

/-- The scan loop for means: each step appends the running sum ÷ count. -/
theorem mean_loop (f : List Scalar × SumState × Int × Nat → Scalar → R (List Scalar × SumState × Int × Nat))
    (hf : ∀ out u t n v, f (out, u, t, n) (.int v) = pure (out ++ [.float (ratioToFloat (t + v) (↑n + 1))], u, t + v, n + 1))
    (ys : List Int) (out : List Scalar) (u : SumState) (t : Int) (n : Nat) :
    List.foldlM f (out, u, t, n) (List.map Scalar.int ys)
      = pure (out ++ (List.range ys.length).map (fun i => .float (ratioToFloat (t + (ys.take (i + 1)).sum) (↑n + ↑i + 1))),
          u, t + ys.sum, n + ys.length) := by
  induction ys generalizing out t n with
  | nil => simp
  | cons y ys ih =>
    rw [List.map_cons, List.foldlM_cons, hf]
    simp only [pure_bind]
    rw [ih]
    simp [List.range_succ_eq_map, Function.comp_def]
    simp only [Int.add_assoc, Int.add_left_comm, Int.add_comm, Nat.add_left_comm, Nat.add_comm]

theorem scan_count (xs : List Int) :
    aggregatePrefix .count .int (ints xs) = pure ((List.range xs.length).map fun i => .int (i + 1)) := by
  cases xs with
  | nil => rfl
  | cons x xs =>
    simp (config := { decide := true }) [aggregatePrefix, ints, Scalar.isAbsent, List.takeWhile_map, Function.comp_def]

theorem scan_sum (xs : List Int) :
    aggregatePrefix .sum .int (ints xs) = pure ((List.range xs.length).map fun i => .int ((xs.take (i + 1)).sum)) := by
  cases xs with
  | nil => rfl
  | cons x xs =>
    simp (config := { decide := true }) [aggregatePrefix, ints, Scalar.isAbsent, needsNumbers, List.takeWhile_map, Function.comp_def]
    rw [sum_loop]
    simp [List.range_succ_eq_map, Function.comp_def]

theorem scan_prod (xs : List Int) :
    aggregatePrefix .prod .int (ints xs) = pure ((List.range xs.length).map fun i => .int (prod (xs.take (i + 1)))) := by
  cases xs with
  | nil => rfl
  | cons x xs =>
    simp (config := { decide := true }) [aggregatePrefix, ints, Scalar.isAbsent, needsNumbers, List.takeWhile_map, Function.comp_def]
    rw [prod_loop]
    simp [List.range_succ_eq_map, Function.comp_def]

theorem scan_max (x : Int) (xs : List Int) :
    aggregatePrefix .max .int (ints (x :: xs))
      = pure ((List.range (xs.length + 1)).map fun i => .int (((x :: xs).take (i + 1)).tail.foldl max x)) := by
  simp (config := { decide := true }) [aggregatePrefix, ints, Scalar.isAbsent, List.takeWhile_map, Function.comp_def]
  rw [forIn_running max _ (by intro a out c; simp [binop_max])]
  simp [List.range_succ_eq_map, Function.comp_def]

theorem scan_min (x : Int) (xs : List Int) :
    aggregatePrefix .min .int (ints (x :: xs))
      = pure ((List.range (xs.length + 1)).map fun i => .int (((x :: xs).take (i + 1)).tail.foldl min x)) := by
  simp (config := { decide := true }) [aggregatePrefix, ints, Scalar.isAbsent, List.takeWhile_map, Function.comp_def]
  rw [forIn_running min _ (by intro a out c; simp [binop_min])]
  simp [List.range_succ_eq_map, Function.comp_def]

theorem scan_mean (x : Int) (xs : List Int) :
    aggregatePrefix .mean .int (ints (x :: xs))
      = pure ((List.range (xs.length + 1)).map fun i => .float (ratioToFloat ((x :: xs).take (i + 1)).sum (↑i + 1))) := by
  simp (config := { decide := true }) [aggregatePrefix, ints, Scalar.isAbsent, needsNumbers, List.takeWhile_map, Function.comp_def]
  rw [binop_div _ _ (by decide)]
  simp only [pure_bind]
  rw [mean_loop _ (by intro out u t n v; simp; rw [binop_div _ _ (by omega)]; rfl)]
  simp [List.range_succ_eq_map, Function.comp_def]
  simp only [Int.add_left_comm, Int.add_comm]

/-! ### Scan is reduce of each prefix (D30), and §6.2 -/

/-- One output of the mean scan is the mean of its prefix. -/
theorem mean_prefix (x : Int) (xs : List Int) (i : Nat) (hi : i ≤ xs.length) :
    Scalar.float (ratioToFloat ((x :: xs).take (i + 1)).sum (↑i + 1)) = reduceOf .mean ((x :: xs).take (i + 1)) := by
  rw [List.take_succ_cons]
  simp only [reduceOf]
  have hl : ((x :: xs.take i).length : Int) = ↑i + 1 := by simp [List.length_take, Nat.min_eq_left hi]
  rw [hl]

/-- Scan, for every quality final and every lane of present Ints: output i
is reduce of the first i + 1 elements. -/
theorem scan_is (a : Agg) (ha : IsFinal a) (xs : List Int) :
    aggregatePrefix a .int (ints xs) = pure ((List.range xs.length).map fun i => reduceOf a (xs.take (i + 1))) := by
  cases a with
  | count =>
    rw [scan_count]; congr 1
    apply List.map_congr_left; intro i hi
    simp [reduceOf, List.length_take]; simp at hi; omega
  | sum => exact scan_sum xs
  | prod => exact scan_prod xs
  | max => cases xs with
    | nil => rfl
    | cons x xs =>
      simp only [scan_max, List.length_cons]
      apply congrArg pure; apply List.map_congr_left; intro i _
      cases i <;> simp [reduceOf, List.take_succ_cons]
  | min => cases xs with
    | nil => rfl
    | cons x xs =>
      simp only [scan_min, List.length_cons]
      apply congrArg pure; apply List.map_congr_left; intro i _
      cases i <;> simp [reduceOf, List.take_succ_cons]
  | mean => cases xs with
    | nil => rfl
    | cons x xs =>
      -- No tactic that tries rfl on the whole: Lean would evaluate
      -- ratioToFloat symbolically and time out.
      simp only [scan_mean, List.length_cons]
      apply congrArg pure; apply List.map_congr_left; intro i hi
      exact mean_prefix x xs i (by simp at hi; omega)
  | fold _ => exact absurd ha id

/-- The scan kernel's incremental loop gives what reducing every prefix from
scratch gives (D30's oracle), for every quality final and every lane of
present Ints. -/
theorem scan_is_reduce_of_each_prefix (a : Agg) (ha : IsFinal a) (xs : List Int) :
    aggregatePrefix a .int (ints xs) = (List.range xs.length).mapM fun i => aggregate a .int (ints (xs.take (i + 1))) := by
  rw [scan_is a ha]
  simp only [reduce_is a ha]
  rw [List.mapM_pure]

/-- §6.2: the last of a scan is the reduce, for every quality final. -/
theorem last_scan_is_reduce (a : Agg) (ha : IsFinal a) (xs : List Int) (h : xs ≠ []) :
    List.getLast? <$> aggregatePrefix a .int (ints xs) = some <$> aggregate a .int (ints xs) := by
  rw [scan_is a ha, reduce_is a ha]
  have hn : xs.length ≠ 0 := by simpa using h
  simp [List.getLast?_map, List.getLast?_range, hn]
  congr 2
  rw [Nat.sub_add_cancel (by omega), List.take_length]

/-! ### §6.6: reductions distribute over A ++ B -/

theorem sum_append (a b : List Int) :
    aggregate .sum .int (ints (a ++ b))
      = (do let x ← aggregate .sum .int (ints a); let y ← aggregate .sum .int (ints b); scalarBinop .add x y) := by
  simp [reduce_sum, binop_add, List.sum_append]

theorem count_append (a b : List Int) :
    aggregate .count .int (ints (a ++ b))
      = (do let x ← aggregate .count .int (ints a); let y ← aggregate .count .int (ints b); scalarBinop .add x y) := by
  simp [reduce_count, binop_add]

theorem prod_append_law (a b : List Int) :
    aggregate .prod .int (ints (a ++ b))
      = (do let x ← aggregate .prod .int (ints a); let y ← aggregate .prod .int (ints b); scalarBinop .mul x y) := by
  simp [reduce_prod, binop_mul, prod_append]

/-- §6.6 for max: the max of A ++ B is the max of the two maxes, for
nonempty A and B (the max of nothing is absent, and absent ⌈ x is absent). -/
theorem max_append (x : Int) (a : List Int) (y : Int) (b : List Int) :
    aggregate .max .int (ints ((x :: a) ++ (y :: b)))
      = (do let p ← aggregate .max .int (ints (x :: a)); let q ← aggregate .max .int (ints (y :: b)); scalarBinop .max p q) := by
  rw [List.cons_append, reduce_max, reduce_max, reduce_max]
  simp [binop_max, List.foldl_append, foldl_max_init]

theorem min_append (x : Int) (a : List Int) (y : Int) (b : List Int) :
    aggregate .min .int (ints ((x :: a) ++ (y :: b)))
      = (do let p ← aggregate .min .int (ints (x :: a)); let q ← aggregate .min .int (ints (y :: b)); scalarBinop .min p q) := by
  rw [List.cons_append, reduce_min, reduce_min, reduce_min]
  simp [binop_min, List.foldl_append, foldl_min_init]

/-! ### §6.1: a reduce does not depend on order, and max and min are idempotent -/

theorem foldl_max_perm (y : Int) (ys : List Int) (y' : Int) (ys' : List Int) (h : (y :: ys).Perm (y' :: ys')) :
    ys.foldl max y = ys'.foldl max y' := by
  have e1 : ys.foldl max y = (y :: ys).foldl max y := by simp [Int.max_self]
  have e2 : (y :: ys).foldl max y = (y' :: ys').foldl max y :=
    h.foldl_eq' (fun _ _ _ _ z => by omega) y
  have e3 : (y' :: ys').foldl max y = max y (ys'.foldl max y') := by simp [List.foldl_cons, foldl_max_init]
  have hy : y ≤ ys'.foldl max y' := le_foldl_max y' ys' y ((h.mem_iff).mp List.mem_cons_self)
  rw [e1, e2, e3, Int.max_eq_right hy]

theorem foldl_min_perm (y : Int) (ys : List Int) (y' : Int) (ys' : List Int) (h : (y :: ys).Perm (y' :: ys')) :
    ys.foldl min y = ys'.foldl min y' := by
  have e1 : ys.foldl min y = (y :: ys).foldl min y := by simp [Int.min_self]
  have e2 : (y :: ys).foldl min y = (y' :: ys').foldl min y :=
    h.foldl_eq' (fun _ _ _ _ z => by omega) y
  have e3 : (y' :: ys').foldl min y = min y (ys'.foldl min y') := by simp [List.foldl_cons, foldl_min_init]
  have hy : ys'.foldl min y' ≤ y := foldl_min_le y' ys' y ((h.mem_iff).mp List.mem_cons_self)
  rw [e1, e2, e3, Int.min_eq_right hy]

theorem sum_perm (l l' : List Int) (h : l.Perm l') : l.sum = l'.sum := by
  have := h.foldl_eq' (f := (· + ·)) (fun _ _ _ _ z => by omega) 0
  rw [foldl_add, foldl_add] at this; omega

theorem prod_perm (l l' : List Int) (h : l.Perm l') : prod l = prod l' :=
  h.foldl_eq' (fun _ _ _ _ z => Int.mul_right_comm z _ _) 1

/-- §6.1: every quality final's reduce gives the same value for any
reordering of the lane, not only its reverse. -/
theorem reduce_perm (a : Agg) (ha : IsFinal a) (l l' : List Int) (h : l.Perm l') :
    aggregate a .int (ints l) = aggregate a .int (ints l') := by
  rw [reduce_is a ha, reduce_is a ha]
  cases a with
  | count => simp [reduceOf, h.length_eq]
  | sum => simp [reduceOf, sum_perm l l' h]
  | prod => simp [reduceOf, prod_perm l l' h]
  | max => cases l with
    | nil => rw [h.symm.eq_nil]
    | cons y ys => cases l' with
      | nil => exact absurd h.eq_nil (by simp)
      | cons y' ys' => simp [reduceOf, foldl_max_perm y ys y' ys' h]
  | min => cases l with
    | nil => rw [h.symm.eq_nil]
    | cons y ys => cases l' with
      | nil => exact absurd h.eq_nil (by simp)
      | cons y' ys' => simp [reduceOf, foldl_min_perm y ys y' ys' h]
  | mean => cases l with
    | nil => rw [h.symm.eq_nil]
    | cons y ys => cases l' with
      | nil => exact absurd h.eq_nil (by simp)
      | cons y' ys' => simp only [reduceOf]; rw [sum_perm _ _ h, h.length_eq]
  | fold _ => exact absurd ha id

/-- §6.1: max and min are idempotent, 닥 (x ++ x) = 닥 x. -/
theorem max_idempotent (l : List Int) : aggregate .max .int (ints (l ++ l)) = aggregate .max .int (ints l) := by
  cases l with
  | nil => rfl
  | cons y ys => rw [max_append, reduce_max]; simp [binop_max, Int.max_self]

theorem min_idempotent (l : List Int) : aggregate .min .int (ints (l ++ l)) = aggregate .min .int (ints l) := by
  cases l with
  | nil => rfl
  | cons y ys => rw [min_append, reduce_min]; simp [binop_min, Int.min_self]

/-! ### §6.12: the mean is the sum ÷ the count -/

theorem mean_is_sum_div_count (l : List Int) (h : l ≠ []) :
    aggregate .mean .int (ints l)
      = (do let s ← aggregate .sum .int (ints l); let c ← aggregate .count .int (ints l); scalarBinop .div s c) := by
  cases l with
  | nil => exact absurd rfl h
  | cons y ys =>
    rw [reduce_mean, reduce_sum, reduce_count]
    simp only [pure_bind]
    rw [binop_div _ _ (by simp; omega)]

/-- §6.6 for the mean: it does not distribute, but its two parts do:
`당 (A ++ B) = ((닫 A) + 닫 B) ÷ ((담 A) + 담 B)`. -/
theorem mean_append (a b : List Int) (h : a ++ b ≠ []) :
    aggregate .mean .int (ints (a ++ b)) = (do
      let s ← (do let x ← aggregate .sum .int (ints a); let y ← aggregate .sum .int (ints b); scalarBinop .add x y)
      let c ← (do let x ← aggregate .count .int (ints a); let y ← aggregate .count .int (ints b); scalarBinop .add x y)
      scalarBinop .div s c) := by
  rw [mean_is_sum_div_count _ h, sum_append, count_append]

/-! ### §3.4: a bare form with a primitive is the final -/

/-- §3.4, D45.2: a bare reduce or scan whose operand is `+`, `×`, `⌈` or `⌊`
resolves to the same aggregation as the quality final it twins: one
operation, not two that agree. -/
theorem bare_prim_is_final (a a' : Args) (p : Prim) (q : Quality) (agg : Agg)
    (hop : a.op = some (Op.ofPrim p)) (hnone : a'.op = none)
    (hpq : (p, q, agg) ∈ [(.add, .additive, .sum), (.mul, .multiplicative, .prod), (.max, .greater, .max),
      (.min, .lesser, .min)]) :
    Fold.resolve .operand a = pure agg ∧ Fold.resolve (.final q) a' = pure agg := by
  simp only [List.mem_cons, List.mem_nil_iff, or_false, Prod.mk.injEq] at hpq
  rcases hpq with ⟨rfl, rfl, rfl⟩ | ⟨rfl, rfl, rfl⟩ | ⟨rfl, rfl, rfl⟩ | ⟨rfl, rfl, rfl⟩ <;>
    simp [Fold.resolve, hop, hnone, Agg.ofOperand, Agg.ofQuality, Op.ofPrim]

/-! ### §6.9: the scan of A ++ B is A's scan, then B's moved up by A's sum -/

/-- The running sums of a lane. -/
def runningSums (l : List Int) : List Int := (List.range l.length).map fun i => (l.take (i + 1)).sum

theorem scan_sum_runs (l : List Int) : aggregatePrefix .sum .int (ints l) = pure ((runningSums l).map .int) := by
  rw [scan_sum]; simp [runningSums, Function.comp_def]

theorem runningSums_append (a b : List Int) :
    runningSums (a ++ b) = runningSums a ++ (runningSums b).map (a.sum + ·) := by
  simp only [runningSums, List.length_append, List.range_add, List.map_append, List.map_map]
  congr 1
  · apply List.map_congr_left; intro i hi; simp at hi
    rw [List.take_append_of_le_length (by omega)]
  · apply List.map_congr_left; intro j _
    simp only [Function.comp_def]
    rw [List.take_append, List.take_of_length_le (by omega), List.sum_append]
    congr 3; omega

/-- §6.9, 랃 (A ++ B) = (랃 A) ++ ((랃 B) + 닫 A), for every pair of lanes
of present Ints. -/
theorem scan_sum_append (a b : List Int) :
    aggregatePrefix .sum .int (ints (a ++ b))
      = pure ((runningSums a ++ (runningSums b).map (a.sum + ·)).map .int) := by
  rw [scan_sum_runs, runningSums_append]

/-! ### D52: windows -/

theorem window_is (a : Agg) (ha : IsFinal a) (w : Nat) (xs : List Int) :
    aggregateWindow a .int w (ints xs)
      = pure ((List.range xs.length).map fun i => if i + 1 < w then .absent else reduceOf a ((xs.drop (i + 1 - w)).take w)) := by
  have hlen : (ints xs).length = xs.length := by simp [ints]
  simp only [aggregateWindow, hlen]
  have e : (fun i => if i + 1 < w then (pure .absent : R Scalar) else aggregate a .int (((ints xs).drop (i + 1 - w)).take w))
      = fun i => pure (if i + 1 < w then .absent else reduceOf a ((xs.drop (i + 1 - w)).take w)) := by
    funext i
    split
    · rfl
    · simp only [ints, ← List.map_drop, ← List.map_take]; exact reduce_is a ha _
  rw [e, List.mapM_pure]

/-- D52: the full window is the reduce: the last output of a window as long
as the lane is the lane's reduce. -/
theorem last_full_window_is_reduce (a : Agg) (ha : IsFinal a) (xs : List Int) (h : xs ≠ []) :
    List.getLast? <$> aggregateWindow a .int xs.length (ints xs) = some <$> aggregate a .int (ints xs) := by
  rw [window_is a ha, reduce_is a ha]
  have hn : xs.length ≠ 0 := by simpa using h
  simp [List.getLast?_map, List.getLast?_range, hn]
  rw [ite_eq_right (by omega), Nat.sub_add_cancel (by omega), Nat.sub_self, List.drop_zero, List.take_length]

/-- D52: a window of one element is the element, for sum, max and min. -/
theorem window_one (a : Agg) (ha : a = .sum ∨ a = .max ∨ a = .min) (xs : List Int) :
    aggregateWindow a .int 1 (ints xs) = pure (ints xs) := by
  have hf : IsFinal a := by rcases ha with rfl | rfl | rfl <;> trivial
  rw [window_is a hf]
  congr 1
  apply List.ext_getElem (by simp [ints])
  intro i h1 _
  have hi : i < xs.length := by simpa using h1
  simp only [List.getElem_map, List.getElem_range, ints]
  rw [ite_eq_right (by omega), Nat.add_sub_cancel, List.drop_eq_getElem_cons hi]
  -- simp only: the default set's getElem_cons_drop would undo the rewrite.
  rcases ha with rfl | rfl | rfl <;> simp only [reduceOf, List.take, List.sum_cons, List.sum_nil, Int.add_zero, List.foldl_nil]

theorem reduceOf_mean (l : List Int) (h : l ≠ []) : reduceOf .mean l = .float (ratioToFloat l.sum l.length) := by
  cases l with
  | nil => exact absurd rfl h
  | cons y ys => simp only [reduceOf]

theorem mapM_congr_mem {f g : Nat → R Scalar} (l : List Nat) (h : ∀ x ∈ l, f x = g x) : l.mapM f = l.mapM g := by
  induction l with
  | nil => rfl
  | cons x xs ih =>
    simp only [List.mapM_cons]
    rw [h x List.mem_cons_self, ih (fun y hy => h y (List.mem_cons_of_mem _ hy))]

/-- D52.3: a window's mean is its sum ÷ the width, 항 w x = (핟 w x) ÷ w:
where a window is full it holds w elements, and where it is not, both are
absent. -/
theorem window_mean (w : Nat) (hw : 0 < w) (xs : List Int) :
    aggregateWindow .mean .int w (ints xs)
      = (do let s ← aggregateWindow .sum .int w (ints xs); s.mapM fun v => scalarBinop .div v (.int w)) := by
  rw [window_is .mean trivial, window_is .sum trivial]
  simp only [pure_bind, List.mapM_map]
  rw [mapM_congr_mem (g := fun i => pure (if i + 1 < w then .absent else reduceOf .mean ((xs.drop (i + 1 - w)).take w)))]
  · rw [List.mapM_pure]
  intro i hi
  have hi : i < xs.length := by simpa using hi
  simp only [Function.comp_def]
  by_cases hw' : i + 1 < w
  · simp only [hw', ite_true]; rfl
  · simp only [hw', ite_false]
    have hlen : ((xs.drop (i + 1 - w)).take w).length = w := by
      simp [List.length_take, List.length_drop]; omega
    have hne : (xs.drop (i + 1 - w)).take w ≠ [] := by
      intro h; rw [h] at hlen; simp at hlen; omega
    rw [reduceOf_mean _ hne, hlen]
    simp only [reduceOf]
    exact binop_div _ _ (by omega)

/-! ### D45.4: absence propagates through every quality final -/

theorem absent_propagates (a : Agg) (ha : IsFinal a) (ty : ElemTy) (xs : List Scalar) (h : xs.any Scalar.isAbsent) :
    aggregate a ty xs = pure .absent := by
  cases a with
  | fold _ => exact absurd ha id
  | _ => simp [aggregate, h]

end Garo.Proofs
