import Garo.Proofs.FloatOrder
import Garo.Proofs.SetOps
/-!
# Float rows in the set operations (D105)

D93 proved the set operations' laws with two hypotheses about `=` among the
input's rows: each row equals itself, and equality is transitive. They were
hypotheses because Lean ships no lemmas about its Float model's `==`, and
because across types `=` is not transitive (two enums' values can each equal
one Sym, D67). `FloatOrder.lean` proves that on Floats with no NaN, `==`
compares the model's keys, so it is reflexive and transitive. This file
carries that to rows: `sameRow` on two rows of Floats is cell-by-cell `==`
(`sameRow_float`), so both hypotheses hold for Float rows with no NaN, and
D93's laws need no hypothesis there.

- `float_beq_refl`, `float_beq_trans`: `==` on Floats with no NaN.
- `sameRow_float`, `floatRowsEq_refl`, `floatRowsEq_trans`: the same for rows.
- `float_set_self`: A ∪ A and A ∩ A are A's distinct rows, A ∖ A is empty.
- `float_union_covers`: union loses no row.

Equal rows may still differ in bits: 0.0 and -0.0 are `==`, so the union of
`[[0.0]]` and `[[-0.0]]` keeps only the first, as D90's rows that print alike.
-/

namespace Garo.Proofs.FloatSets
open Garo Garo.Core Garo.Proofs.FloatOrder Garo.Proofs.SetOps

theorem float_beq_refl {x : Float} (hx : x.isNaN = false) : (x == x) = true := (float_beq_iff hx hx).mpr rfl

theorem float_beq_trans {x y z : Float} (hx : x.isNaN = false) (hy : y.isNaN = false) (hz : z.isNaN = false)
    (h₁ : (x == y) = true) (h₂ : (y == z) = true) : (x == z) = true :=
  (float_beq_iff hx hz).mpr (((float_beq_iff hx hy).mp h₁).trans ((float_beq_iff hy hz).mp h₂))

theorem keysEqual_float (x y : Float) : keysEqual (.float x) (.float y) = pure (x == y) := rfl

/-- Two rows of Floats are equal cell by cell: same length, and each pair `==`. -/
def floatRowsEq : List Float → List Float → Bool
  | [], [] => true
  | x :: a, y :: b => (x == y) && floatRowsEq a b
  | _, _ => false

theorem allM_float_pairs (a b : List Float) (h : a.length = b.length) :
    ((a.map Scalar.float).zip (b.map Scalar.float)).allM (fun (p : Scalar × Scalar) => keysEqual p.1 p.2)
      = pure (floatRowsEq a b) := by
  induction a generalizing b with
  | nil => cases b with
    | nil => rfl
    | cons _ _ => simp at h
  | cons x a ih => cases b with
    | nil => simp at h
    | cons y b =>
      simp only [List.map_cons, List.zip_cons_cons, List.allM_cons, keysEqual_float, floatRowsEq, pure_bind]
      cases hxy : (x == y) with
      | false => rfl
      | true => simpa using ih b (by simpa using h)

theorem sameRow_float (a b : List Float) : sameRow (a.map .float) (b.map .float) = pure (floatRowsEq a b) := by
  unfold sameRow
  by_cases h : a.length = b.length
  · simp only [List.length_map, h, bne_self_eq_false, Bool.false_eq_true, ↓reduceIte]
    exact allM_float_pairs a b h
  · have hne : (a.length != b.length) = true := by simpa using h
    have : floatRowsEq a b = false := by
      induction a generalizing b with
      | nil => cases b with | nil => simp at h | cons _ _ => rfl
      | cons x a ih => cases b with
        | nil => rfl
        | cons y b => simp only [floatRowsEq]; rw [ih b (by simpa using h) (by simpa using h)]; simp
    simp [hne, this]

theorem floatRowsEq_refl (a : List Float) (h : ∀ x ∈ a, x.isNaN = false) : floatRowsEq a a = true := by
  induction a with
  | nil => rfl
  | cons x a ih =>
    simp only [floatRowsEq, float_beq_refl (h x (by simp)), Bool.true_and]
    exact ih fun y hy => h y (by simp [hy])

theorem floatRowsEq_trans (a b c : List Float) (ha : ∀ x ∈ a, x.isNaN = false) (hb : ∀ x ∈ b, x.isNaN = false)
    (hc : ∀ x ∈ c, x.isNaN = false) (h₁ : floatRowsEq a b = true) (h₂ : floatRowsEq b c = true) :
    floatRowsEq a c = true := by
  induction a generalizing b c with
  | nil => cases b with
    | nil => exact h₂
    | cons _ _ => simp [floatRowsEq] at h₁
  | cons x a ih => cases b with
    | nil => simp [floatRowsEq] at h₁
    | cons y b => cases c with
      | nil => simp [floatRowsEq] at h₂
      | cons z c =>
        simp only [floatRowsEq, Bool.and_eq_true] at h₁ h₂ ⊢
        exact ⟨float_beq_trans (ha x (by simp)) (hb y (by simp)) (hc z (by simp)) h₁.1 h₂.1,
          ih b c (fun w hw => ha w (by simp [hw])) (fun w hw => hb w (by simp [hw]))
            (fun w hw => hc w (by simp [hw])) h₁.2 h₂.2⟩

/-- A list of Float rows, as the set operations hold them. -/
abbrev floatRows (rs : List (List Float)) : List (List Scalar) := rs.map (·.map .float)

theorem rowAt_floatRows (rs : List (List Float)) (i : Nat) : rowAt (floatRows rs) i = (rs.getD i []).map .float := by
  simp only [rowAt, floatRows, List.getD_eq_getElem?_getD, List.getElem?_map]
  cases rs[i]? <;> rfl

theorem getD_noNaN {rs : List (List Float)} (h : ∀ r ∈ rs, ∀ x ∈ r, x.isNaN = false) (i : Nat) :
    ∀ x ∈ rs.getD i [], x.isNaN = false := by
  intro x hx
  rw [List.getD_eq_getElem?_getD] at hx
  cases hg : rs[i]? with
  | none => simp [hg] at hx
  | some r => simp only [hg, Option.getD_some] at hx; exact h r (List.mem_of_getElem? hg) x hx

/-- D93's A ∪ A, A ∩ A and A ∖ A on Float rows with no NaN: their hypothesis,
each row equal to itself, holds. -/
theorem float_set_self (rs : List (List Float)) (h : ∀ r ∈ rs, ∀ x ∈ r, x.isNaN = false)
    (k₀ k₁ k₂ k₃ : List Nat)
    (h₀ : setPositions .union (floatRows rs) rs.length = .ok k₀)
    (h₁ : setPositions .union (floatRows rs ++ floatRows rs) rs.length = .ok k₁)
    (h₂ : setPositions .intersect (floatRows rs ++ floatRows rs) rs.length = .ok k₂)
    (h₃ : setPositions .except (floatRows rs ++ floatRows rs) rs.length = .ok k₃) :
    k₁ = k₀ ∧ k₂ = k₀ ∧ k₃ = [] := by
  have hl : (floatRows rs).length = rs.length := List.length_map _
  refine set_self (floatRows rs) (fun r hr => ?_) k₀ k₁ k₂ k₃ (hl ▸ h₀) (hl ▸ h₁) (hl ▸ h₂) (hl ▸ h₃)
  obtain ⟨r', hr', rfl⟩ := List.mem_map.mp hr
  rw [sameRow_float, floatRowsEq_refl r' (h r' hr')]; rfl

/-- D93's union loses no row, on Float rows with no NaN: its hypotheses,
equality reflexive and transitive among the rows, hold. -/
theorem float_union_covers (rs : List (List Float)) (h : ∀ r ∈ rs, ∀ x ∈ r, x.isNaN = false)
    (nA : Nat) (keep : List Nat) (hk : setPositions .union (floatRows rs) nA = .ok keep) :
    ∀ i < rs.length, ∃ k ∈ keep, k ≤ i ∧ sameRow (rowAt (floatRows rs) k) (rowAt (floatRows rs) i) = .ok true := by
  have hl : (floatRows rs).length = rs.length := List.length_map _
  have := union_covers (floatRows rs) nA keep hk
    (fun i _ => by rw [rowAt_floatRows, sameRow_float, floatRowsEq_refl _ (getD_noNaN h i)]; rfl)
    (fun i _ j _ k _ hij hjk => by
      rw [rowAt_floatRows, rowAt_floatRows, sameRow_float] at hij hjk ⊢
      have e₁ : floatRowsEq (rs.getD i []) (rs.getD j []) = true := by injection hij
      have e₂ : floatRowsEq (rs.getD j []) (rs.getD k []) = true := by injection hjk
      rw [floatRowsEq_trans _ _ _ (getD_noNaN h i) (getD_noNaN h j) (getD_noNaN h k) e₁ e₂]; rfl)
  exact fun i hi => this i (hl ▸ hi)

end Garo.Proofs.FloatSets
