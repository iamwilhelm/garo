import Garo.Proofs.Gather

/-
The generate family's spot-checked laws (D51, D101).

- `positions_whole`: `튿 dims`, the positions of an array of ones along ㅡ, is
  `iota dims`, the positions 0, 1, 2, … in row-major order. So `F트 n`, which
  desugars to a map over `iota [n]`, is `F기 (튿 n)` (D51.1).
- `two_sum_range`, `range_count_sum`: `튿 n` has n positions, and twice their
  sum is n(n − 1), so `닫 (튿 n) = n(n − 1)/2`.

NOTE: `positions_whole` takes the function the term hands each unit as a
hypothesis, `applyUnitFn .positions`, read from `Garo/Family/Generate.lean`.
Not proved here: the axis patterns 탇 and 턷 (along each row or column), and
the identity 틈, whose row sums are its ones.
-/
namespace Garo.Proofs.Generate

open Garo Garo.Core Garo.Proofs
/-- D51.1: 튿 dims, the positions of an array of ones along ㅡ, is `iota dims`,
the positions 0, 1, 2, … in row-major order, for the function the term
gives each unit (the positions, `applyUnitFn .positions`). So `F트 n`, map
over `iota [n]`, is `F기 (튿 n)`. -/
theorem positions_whole (dims : List Nat) (F : Datum → Option Scalar → R Datum)
    (hF : ∀ d, F d none = applyUnitFn .positions d)
    (empty : Nat → ElemTy → R (Option (List Nat × ElemTy))) (keepsLane : Option Bool)
    (emptyElem : ElemTy → R (Option (List Nat × ElemTy))) :
    eachUnit (.lanes .whole) (.arr (constant (.int 1) dims)) F empty keepsLane emptyElem = pure (.arr (iota dims)) := by
  rw [eachUnit.eq_def]
  simp only [Datum.asArray, pure_bind, laneAxis, hF]
  simp [applyUnitFn, Datum.asArray, constant, iota, Value.vector]

theorem two_sum_range (n : Nat) : 2 * (List.range n).sum = n * (n - 1) := by
  induction n with
  | zero => rfl
  | succ n ih =>
    rw [List.range_succ, List.sum_append, Nat.mul_add, ih]
    cases n with
    | zero => rfl
    | succ m => simp only [List.sum_cons, List.sum_nil, Nat.add_sub_cancel, Nat.add_mul, Nat.mul_add]; omega

/-- D51: 튿 n has n positions, and they sum to n(n − 1)/2: twice the sum is
n(n − 1). -/
theorem range_count_sum (n : Nat) :
    (iota [n]).elems.length = n
      ∧ aggregate .sum .int (iota [n]).elems = pure (.int ((List.range n).sum : Nat))
      ∧ 2 * (List.range n).sum = n * (n - 1) := by
  refine ⟨by simp [iota, prodNat], ?_, two_sum_range n⟩
  have h := reduce_sum ((List.range n).map fun (i : Nat) => (Int.ofNat i))
  simp only [ints, List.map_map] at h
  have he : (iota [n]).elems = (List.range n).map (Scalar.int ∘ fun (i : Nat) => Int.ofNat i) := by
    simp [iota, prodNat, Function.comp_def]
  rw [he, h]
  congr 2
  clear h he
  induction n with
  | zero => rfl
  | succ n ih => rw [List.range_succ, List.map_append, List.sum_append, List.sum_append, ih]; simp

end Garo.Proofs.Generate
