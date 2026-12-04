import Garo.Proofs.Incremental
import Garo.Proofs.Gather

/-!
# Float sums: what regroups and what does not (D104)

Garo sums Floats exactly (D45.1). Every finite double is a whole number of
units of 2⁻¹⁰⁷⁴, a lane's units add as Ints, and the total is rounded once.
`FoldTypes.lean` proves what that gives one lane: its order does not matter.
`Incremental.lean` proves what it gives an engine: an insert or a delete
merges or subtracts states. This file proves what it gives a sum made of
other sums, which is where a rollup, a running total and a tiled lane live.

NOTE: the rule these theorems pin is that Float sums regroup through their
exact state, never through their rounded totals. The state is the units and
the two infinity flags (`SumState`). Merging states is exact, so a total of
groups, a running sum across two batches, and a tiled lane are all exact when
an engine merges states. Adding rounded totals is a second rounding, and it
can give another double. The true forms need no fact about Floats; the
rounded forms are shown to fail by evaluating Lean's Float model on given
values (`decide +kernel`, so the kernel computes them and no axiom is added).

- `stateOf_append`, `stateOf_flatten`: the state of a concatenation is the
  merge of its parts' states, for any number of parts.
- `float_sum_rollup`: the sum of a lane cut into groups is the result of the
  groups' merged states.
- `float_running_sum_append`: a running sum across two batches continues from
  the first batch's state.
- `stateOf_tile`, `float_sum_tile`: k copies of a lane have k times its units.
- `float_sum_zeros`: zeros of either sign, inserted anywhere, leave a Float sum
  alone; `pad_fill_sum_float`: so padding a present lane with absent cells and
  filling them with 0 keeps its sum (D49.3).
- `float_sum_of_totals`: adding two groups' rounded totals is not the sum.
- `float_sum_tile_rounded`: three times the rounded sum is not the sum of
  three copies.
- `float_mean_doubled`: the mean of x ++ x is not the mean of x when the
  doubled sum passes the largest double.
- `float_sum_neg_zero`: `닫 [-0.0]` is 0.0 (D60.1).
-/

namespace Garo.Proofs.FloatSum

open Garo Garo.Core Garo.Proofs Garo.Proofs.FoldTypes Garo.Proofs.Incremental Garo.Proofs.Gather

/-! ### The state of a sum made of sums -/

theorem mergeState_empty (s : SumState) : mergeState {} s = s := by
  simp [mergeState]

theorem mergeState_comm (s t : SumState) : mergeState s t = mergeState t s := by
  simp only [mergeState, SumState.mk.injEq]
  exact ⟨Int.add_comm _ _, Bool.or_comm _ _, Bool.or_comm _ _⟩

theorem mergeState_assoc (s t u : SumState) :
    mergeState (mergeState s t) u = mergeState s (mergeState t u) := by
  simp only [mergeState, SumState.mk.injEq]
  exact ⟨Int.add_assoc _ _ _, Bool.or_assoc _ _ _, Bool.or_assoc _ _ _⟩

/-- The state of a concatenation is the merge of its parts' states. -/
theorem stateOf_append (as bs : List Float) : stateOf (as ++ bs) = mergeState (stateOf as) (stateOf bs) := by
  simpa using stateOf_insert as bs []

/-- And for any number of parts: the merge of every part's state. -/
theorem stateOf_flatten (gs : List (List Float)) :
    stateOf gs.flatten = gs.foldr (fun g s => mergeState (stateOf g) s) {} := by
  induction gs with
  | nil => rfl
  | cons g gs ih => rw [List.flatten_cons, stateOf_append, ih]; rfl

/-- §6.1 and §6.10 for a rollup: the sum of a lane cut into groups is the
result of the groups' merged states. So an engine that keeps each group's
state, not its rounded total, gives the recompute's double. -/
theorem float_sum_rollup (gs : List (List Float)) :
    aggregate .sum .float (gs.flatten.map .float)
      = (gs.foldr (fun g s => mergeState (stateOf g) s) {}).result >>= fun r => pure (.float r) := by
  rw [reduce_sum_float, stateOf_flatten]

/-- §6.2 across two batches: the running sum at the j-th element of the second
batch is the first batch's state merged with the second's first j + 1
elements. So a running total continues from the first batch's state. -/
theorem float_running_sum_append (as bs : List Float) (j : Nat) :
    aggregate .sum .float (((as ++ bs).map .float).take (as.length + (j + 1)))
      = (mergeState (stateOf as) (stateOf (bs.take (j + 1)))).result >>= fun r => pure (.float r) := by
  rw [← List.map_take, List.take_length_add_append, reduce_sum_float, stateOf_append]

/-- k copies of a lane (D49's tiling) have k times its units, and its
infinities whenever there is a copy. -/
theorem stateOf_tile (k : Nat) (xs : List Float) :
    stateOf (List.replicate k xs).flatten
      = { units := k * (stateOf xs).units,
          posInf := decide (0 < k) && (stateOf xs).posInf,
          negInf := decide (0 < k) && (stateOf xs).negInf } := by
  induction k with
  | zero => simp [stateOf]
  | succ k ih =>
    rw [List.replicate_succ, List.flatten_cons, stateOf_append, ih]
    simp only [mergeState, SumState.mk.injEq]
    refine ⟨by rw [Int.natCast_succ, Int.add_mul, Int.one_mul, Int.add_comm], ?_, ?_⟩ <;>
      cases k <;> simp

/-- So the sum of k copies is the tiled state's result: the k-fold units,
rounded once. -/
theorem float_sum_tile (k : Nat) (xs : List Float) :
    aggregate .sum .float ((List.replicate k xs).flatten.map .float)
      = ({ units := k * (stateOf xs).units,
           posInf := decide (0 < k) && (stateOf xs).posInf,
           negInf := decide (0 < k) && (stateOf xs).negInf } : SumState).result >>= fun r => pure (.float r) := by
  rw [reduce_sum_float, stateOf_tile]

/-- A zero of either sign has no units and is no infinity. -/
theorem stateOf_zeros (zs : List Float) (hz : ∀ z ∈ zs, z = 0.0 ∨ z = -0.0) : stateOf zs = {} := by
  have h0 : ∀ z ∈ zs, z.isInf = false ∧ unitsOf z = 0 := by
    intro z hm
    rcases hz z hm with rfl | rfl <;> exact ⟨by decide, by decide⟩
  rw [stateOf_closed]
  have hu : finiteUnits zs = 0 := by
    unfold finiteUnits
    induction zs with
    | nil => rfl
    | cons z zs ih =>
      have ⟨hi, hu⟩ := h0 z (by simp)
      simp only [List.filter_cons, hi, Bool.not_false, ↓reduceIte, List.map_cons, List.sum_cons, hu, Int.zero_add]
      exact ih (fun w hw => hz w (by simp [hw])) (fun w hw => h0 w (by simp [hw]))
  have hp : zs.any isPosInf = false := List.any_eq_false.mpr fun z hm => by simp [isPosInf, (h0 z hm).1]
  have hn : zs.any isNegInf = false := List.any_eq_false.mpr fun z hm => by simp [isNegInf, (h0 z hm).1]
  rw [hu, hp, hn]

/-- D49.2's zero padding for Floats: zeros of either sign, inserted anywhere,
leave a Float sum as it was. -/
theorem float_sum_zeros (as zs cs : List Float) (hz : ∀ z ∈ zs, z = 0.0 ∨ z = -0.0) :
    aggregate .sum .float ((as ++ zs ++ cs).map .float) = aggregate .sum .float ((as ++ cs).map .float) := by
  rw [reduce_sum_float, reduce_sum_float, stateOf_insert, stateOf_zeros zs hz, mergeState_comm, mergeState_empty]

/-- D49.3 for Floats: padding a lane with absent cells and filling them with
0 keeps its sum, for p at least its length, as `pad_fill_sum` proves for Ints.
The lane has no absent cell: 깊 fills those too, and a lane with one has an
absent sum (§17.5). The fill's 0 becomes 0.0, which adds no units. -/
theorem pad_fill_sum_float (xs : List Float) (p : Nat) (hp : xs.length ≤ p) :
    (gatherAlong (some 0) (Value.vector .float (xs.map .float)) (iota [p]) >>= fun y =>
        fill (Value.scalar (.int 0)) y >>= fun z => aggregate .sum .float z.elems)
      = aggregate .sum .float (xs.map .float) := by
  have hlen : (xs.map Scalar.float).length = xs.length := by simp
  rw [Garo.Proofs.Shape.gatherAlong_iota _ 0 p (by simp [Value.vector]), pure_bind]
  simp only [Value.vector, hlen]
  have hl : lanes [xs.length] 0 (xs.map Scalar.float) = [xs.map Scalar.float] := by rw [← hlen]; exact lanes_vector _
  rw [hl, List.map_cons, List.map_nil, assemble_vector]
  have hres : (List.range p).map (fun i => (Garo.Proofs.Shape.resize p (xs.map Scalar.float)).getD i .absent)
      = (List.range p).map fun i => if i < xs.length then Scalar.float (xs.getD i 0) else .absent := by
    apply List.map_congr_left
    intro i hi
    have hi := List.mem_range.mp hi
    by_cases h : i < xs.length
    · simp [Garo.Proofs.Shape.resize, List.getD_eq_getElem?_getD, List.getElem?_range hi, h]
    · simp [Garo.Proofs.Shape.resize, List.getD_eq_getElem?_getD, List.getElem?_range hi, h]
  rw [hres]
  have h0 : (Scalar.int 0).isAbsent = false := rfl
  have hu : unifyTy ElemTy.float (Value.scalar (Scalar.int 0)).ty = pure .float := rfl
  simp only [fill, Value.isScalar, Value.first, hu, pure_bind, List.map_map]
  simp only [Value.scalar, List.isEmpty_nil, ↓reduceIte, pure, Except.pure, bind, Except.bind]
  simp only [List.headD_cons, h0, Bool.false_eq_true, ↓reduceIte]
  have hif : (ElemTy.float == ElemTy.float) = true := rfl
  simp only [hif, ↓reduceIte]
  have hz : (List.range p).map (Scalar.toFloat ∘ (fun s => if s.isAbsent = true then Scalar.int 0 else s) ∘
      fun i => if i < xs.length then Scalar.float (xs.getD i 0) else Scalar.absent)
      = (xs ++ List.replicate (p - xs.length) (Float.ofInt 0) ++ []).map Scalar.float := by
    apply List.ext_getElem (by simp; omega)
    intro i h1 h2
    simp only [List.length_map, List.length_range] at h1
    simp only [List.getElem_map, List.getElem_range, Function.comp_def, List.append_nil]
    by_cases h : i < xs.length
    · simp [h, Scalar.isAbsent, Scalar.toFloat, List.getElem_append_left h, List.getD_eq_getElem?_getD]
    · have hge : xs.length ≤ i := by omega
      simp [h, Scalar.isAbsent, Scalar.toFloat, List.getElem_append_right hge]
  rw [hz, float_sum_zeros xs _ [] (fun z hz => by
    rw [List.mem_replicate] at hz; exact Or.inl (hz.2.trans (by decide))), List.append_nil]

/-! ### The rounded forms fail

Each is evaluated on Lean's Float model. `halfUlp` is 2⁻⁵³, half the gap
between 1.0 and the next double, so 1.0 + halfUlp is a tie that rounds back to
1.0 (ties to even), while 1.0 + 2 · halfUlp is the next double. -/

/-- A Float lane's sum, as bits, or `none` where it fails. -/
def floatSumBits (xs : List Float) : Option UInt64 :=
  match aggregate .sum .float (xs.map .float) with
  | .ok (.float a) => some a.toBits
  | _ => none

/-- A Float lane's mean, as bits, or `none` where it fails. -/
def floatMeanBits (xs : List Float) : Option UInt64 :=
  match aggregate .mean .float (xs.map .float) with
  | .ok (.float a) => some a.toBits
  | _ => none

/-- 2⁻⁵³. -/
def halfUlp : Float := Float.ofBits 0x3CA0000000000000

/-- The sum of `[1.0, h, h]` is the double after 1.0, 1.0000000000000002
(example F25). -/
theorem float_sum_exact : floatSumBits [1.0, halfUlp, halfUlp] = some 0x3FF0000000000001 := by
  decide +kernel

/-- Cut into the groups `[1.0, h]` and `[h]`, adding the groups' rounded
totals gives 1.0: each group's total rounds first, and h on its own then ties
back to 1.0 (examples F26, F27). A running total kept as its rounded value
does the same. So a rollup or a running total must merge states. -/
theorem float_sum_of_totals :
    ((floatSumBits [1.0, halfUlp]).bind fun t => (floatSumBits [halfUlp]).bind fun u =>
        floatSumBits [Float.ofBits t, Float.ofBits u]) = some 0x3FF0000000000000 := by
  decide +kernel

/-- Three copies of `[1.0, h]` sum to 3.0000000000000004, three times their
exact units rounded once. Three times the rounded sum is 3.0 (examples F28,
F29). So D49's `닫 (맘 3 x) = 3 × 닫 x` holds for Ints, not for Floats. -/
theorem float_sum_tile_rounded :
    floatSumBits ([1.0, halfUlp] ++ [1.0, halfUlp] ++ [1.0, halfUlp]) = some 0x4008000000000001
      ∧ ((floatSumBits [1.0, halfUlp]).map fun t => (3.0 * Float.ofBits t).toBits) = some 0x4008000000000000 := by
  decide +kernel

/-- §6.1's idempotence of the mean fails for Floats at the top of the range:
`[2¹⁰²³]` has mean 2¹⁰²³, but the sum of `[2¹⁰²³, 2¹⁰²³]` passes the largest
double, so their mean is ∞ (`Garo/Laws.lean` checks 당's idempotence on Ints
only, for this reason). -/
theorem float_mean_doubled :
    floatMeanBits [Float.ofBits 0x7FE0000000000000] = some 0x7FE0000000000000
      ∧ floatMeanBits ([Float.ofBits 0x7FE0000000000000] ++ [Float.ofBits 0x7FE0000000000000])
        = some 0x7FF0000000000000 := by
  decide +kernel

/-- D60.1: an exact sum has no signed zero, so `닫 [-0.0]` is 0.0. -/
theorem float_sum_neg_zero : floatSumBits [-0.0] = some 0 := by
  decide +kernel

end Garo.Proofs.FloatSum
