import Garo.Proofs.FoldTypes

/-
§6.1's mean idempotence, `당 (x ++ x) = 당 x`, for Ints, Dates and Durations.

- `mean_idempotent`: on Ints. The mean is the Int division sum ÷ count
  (`reduce_mean`), a Float rounded once (D45.5). Doubling the list doubles
  both, so the law is `ratio_double`: `ratioToFloat (2x) (2y) = ratioToFloat x y`.
- `date_mean_idempotent`, `duration_mean_idempotent`: the mean day, rounded
  down (D72), is the floor of sum ÷ count, and doubling both keeps it.

NOTE: `ratio_double` is a fact about the rounding, proved with no fact about
Floats: the double is built from its bits (`ofScaledUnits`), and the proof
shows both divisions pick the same bits. `ratioToFloat` computes the exact
quotient with 60 bits to spare, then a sticky bit for any remainder. The
doubled division computes one more quotient bit, t, and its own sticky bit,
σ'. The original's sticky bit is set exactly when t or σ' is
(`osu_double`). With at least two bits dropped, the kept bits are the same,
the half-way test sees the same answer, and so does the tie (`kept % 2`).

Floats are not covered: their mean divides an exact sum, rounded once, by the
count, in Lean's `Float` division, which Lean models but has no lemmas about.
-/
namespace Garo.Proofs.Mean

open Garo Garo.Core Garo.Proofs Garo.Proofs.FoldTypes

/-! ### The rounding -/

theorem log2_two_mul_add (q s : Nat) (hq : 1 ≤ q) (hs : s < 2) : (2 * q + s).log2 = q.log2 + 1 := by
  rw [Nat.log2_def, ite_eq_left_iff.mpr (by omega)]
  congr 1
  congr 1
  omega

/-- One more bit of the exact quotient, and the sticky bit folded in, round the same. -/
theorem osu_double (q t σ' g : Nat) (hq : 1 ≤ q) (ht : t < 2) (hs : σ' < 2) (hg : 2 ≤ g) :
    ofScaledUnits (4 * q + 2 * t + σ') (g + 1) = ofScaledUnits (2 * q + (if t = 0 ∧ σ' = 0 then 0 else 1)) g := by
  generalize hσ : (if t = 0 ∧ σ' = 0 then 0 else 1) = σ
  have hσ2 : σ < 2 := by rw [← hσ]; split <;> omega
  have hlogA : (2 * q + σ).log2 = q.log2 + 1 := log2_two_mul_add q σ hq hσ2
  have hlogA' : (4 * q + 2 * t + σ').log2 = q.log2 + 2 := by
    rw [show 4 * q + 2 * t + σ' = 2 * (2 * q + t) + σ' by omega, log2_two_mul_add _ _ (by omega) hs,
      log2_two_mul_add q t hq ht]
  have hσc : (t = 0 ∧ σ' = 0 ∧ σ = 0) ∨ (¬(t = 0 ∧ σ' = 0) ∧ σ = 1) := by
    rw [← hσ]; by_cases h : t = 0 ∧ σ' = 0 <;> simp [h]
  unfold ofScaledUnits
  simp only [hlogA, hlogA']
  rw [show max (q.log2 + 2 + 1 - 53) (g + 1) = max (q.log2 + 1 + 1 - 53) g + 1 by omega]
  generalize hD : max (q.log2 + 1 + 1 - 53) g = d
  obtain ⟨e, rfl⟩ : ∃ e, d = e + 2 := ⟨d - 2, by omega⟩
  have hP : 2 ^ (e + 2) = 2 * 2 ^ (e + 1) := by rw [Nat.pow_succ]; omega
  have hP' : 2 ^ (e + 2 + 1) = 4 * 2 ^ (e + 1) := by rw [Nat.pow_succ, hP]; omega
  have hW : 2 ^ (e + 1) = 2 * 2 ^ e := by rw [Nat.pow_succ]; omega
  simp only [Nat.shiftRight_eq_div_pow, Nat.shiftLeft_eq, show e + 2 + 1 - 1 = e + 2 by omega,
    show e + 2 - 1 = e + 1 by omega, show (e + 2 + 1 == 0) = false by simp, show (e + 2 == 0) = false by simp,
    Bool.false_eq_true, ↓reduceIte, hP, hP', show e + 2 + 1 - (g + 1) = e + 2 - g by omega]
  have hPpos : 0 < 2 ^ (e + 1) := Nat.two_pow_pos _
  generalize hPdef : 2 ^ (e + 1) = P at *
  generalize hWdef : 2 ^ e = W at *
  have hq : P * (q / P) + q % P = q := Nat.div_add_mod q P
  have hw : q % P < P := Nat.mod_lt _ hPpos
  generalize q / P = h at *
  generalize q % P = w at *
  have h1 : (2 * q + σ) / (2 * P) = h := by
    rw [← Nat.div_div_eq_div_mul, show (2 * q + σ) / 2 = q by omega, ← hq,
      Nat.mul_add_div hPpos, Nat.div_eq_of_lt hw, Nat.add_zero]
  have h2 : (4 * q + 2 * t + σ') / (4 * P) = h := by
    rw [← Nat.div_div_eq_div_mul, show (4 * q + 2 * t + σ') / 4 = q by omega, ← hq,
      Nat.mul_add_div hPpos, Nat.div_eq_of_lt hw, Nat.add_zero]
  have hm2 : h * (2 * P) = 2 * (P * h) := by rw [Nat.mul_comm h, Nat.mul_assoc]
  have hm4 : h * (4 * P) = 4 * (P * h) := by rw [Nat.mul_comm h, Nat.mul_assoc]
  have h3 : 2 * q + σ - h * (2 * P) = 2 * w + σ := by rw [hm2]; omega
  have h4 : 4 * q + 2 * t + σ' - h * (4 * P) = 4 * w + 2 * t + σ' := by rw [hm4]; omega
  simp only [h1, h2, h3, h4]
  have hc : (decide (4 * w + 2 * t + σ' > 2 * P) || (4 * w + 2 * t + σ' == 2 * P && h % 2 == 1))
      = (decide (2 * w + σ > P) || (2 * w + σ == P && h % 2 == 1)) := by
    rw [Bool.eq_iff_iff]
    simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq, beq_iff_eq]
    omega
  rw [hc]
  simp only [show decide (e + 2 + 1 > 0) = true by simp, show decide (e + 2 > 0) = true by simp]

theorem osu_zero (g : Nat) (hg : 1 ≤ g) : ofScaledUnits 0 g = ofScaledUnits 0 (g + 1) := by
  unfold ofScaledUnits
  simp [show ¬ (g = 0) by omega]

/-- Doubling both sides of an Int division gives the same double. -/
theorem ratio_double (x y : Int) (hy : y ≠ 0) : ratioToFloat (2 * x) (2 * y) = ratioToFloat x y := by
  unfold ratioToFloat
  have ha : (2 * x).natAbs = 2 * x.natAbs := by rw [Int.natAbs_mul]; rfl
  have hb : (2 * y).natAbs = 2 * y.natAbs := by rw [Int.natAbs_mul]; rfl
  have hbpos : 1 ≤ y.natAbs := by have := Int.natAbs_pos.mpr hy; omega
  have hlogb : (2 * y.natAbs).log2 = y.natAbs.log2 + 1 := by
    simpa using log2_two_mul_add y.natAbs 0 hbpos (by omega)
  simp only [ha, hb, hlogb]
  have e1 : decide (2 * x < 0) = decide (x < 0) := by simp only [decide_eq_decide]; omega
  have e2 : decide (2 * y < 0) = decide (y < 0) := by simp only [decide_eq_decide]; omega
  have e3 : (2 * x != 0) = (x != 0) := by
    by_cases h : x = 0
    · subst h; rfl
    · have : 2 * x ≠ 0 := by omega
      rw [show (2 * x != 0) = true from bne_iff_ne.mpr this, show (x != 0) = true from bne_iff_ne.mpr h]
  simp only [e1, e2, e3]
  generalize x.natAbs = a
  generalize hbdef : y.natAbs = b at hbpos
  generalize hL : b.log2 = L
  have hbk : b < 2 ^ (1074 + 60 + L + 1) := by
    have h1 : b < 2 ^ (L + 1) := hL ▸ Nat.lt_log2_self
    have h2 : 2 ^ (L + 1) ≤ 2 ^ (1074 + 60 + L + 1) := Nat.pow_le_pow_right (by omega) (by omega)
    omega
  rw [show 1074 + 60 + (L + 1) + 1 = (1074 + 60 + L + 1) + 1 by omega]
  have hkge : 1135 ≤ 1074 + 60 + L + 1 := by omega
  generalize 1074 + 60 + L + 1 = k at hbk hkge ⊢
  have hkey : ofScaledUnits (2 * ((2 * a) <<< (k + 1) / (2 * b)) +
        if ((2 * a) <<< (k + 1) % (2 * b) == 0) = true then 0 else 1) (k + 1 + 1 - 1074)
      = ofScaledUnits (2 * (a <<< k / b) + if (a <<< k % b == 0) = true then 0 else 1) (k + 1 - 1074) := by
    rw [show k + 1 + 1 - 1074 = (k + 1 - 1074) + 1 by omega]
    rcases Nat.eq_zero_or_pos a with ha0 | hapos
    · subst ha0
      simp only [Nat.mul_zero, Nat.zero_shiftLeft, Nat.zero_div, Nat.zero_mod]
      exact (osu_zero _ (by omega)).symm
    have hN : (2 * a) <<< (k + 1) = 2 * (2 * (a <<< k)) := by
      simp only [Nat.shiftLeft_eq, Nat.pow_succ, Nat.mul_assoc, Nat.mul_comm, Nat.mul_left_comm]
    have hNge : 2 ^ k ≤ a <<< k := by rw [Nat.shiftLeft_eq]; exact Nat.le_mul_of_pos_left _ hapos
    rw [hN]
    generalize a <<< k = N at hNge ⊢
    have hq : 1 ≤ N / b := Nat.div_pos (by omega) (by omega)
    have hNqr : b * (N / b) + N % b = N := Nat.div_add_mod N b
    have hr : N % b < b := Nat.mod_lt _ (by omega)
    generalize N / b = q at hq hNqr ⊢
    generalize N % b = r at hr hNqr ⊢
    have h2N : 2 * N = 2 * r + b * (2 * q) := by rw [← hNqr, Nat.mul_add, Nat.mul_left_comm]; omega
    have hdiv : 2 * (2 * N) / (2 * b) = 2 * q + 2 * r / b := by
      rw [Nat.mul_div_mul_left _ _ (by omega), h2N, Nat.add_mul_div_left _ _ (by omega)]; omega
    have hmod : 2 * (2 * N) % (2 * b) = 2 * (2 * r % b) := by
      rw [Nat.mul_mod_mul_left, h2N, Nat.add_mul_mod_self_left]
    rw [hdiv, hmod]
    have ht : 2 * r / b < 2 := by
      rw [Nat.div_lt_iff_lt_mul (by omega)]; omega
    have hdm := Nat.div_add_mod (2 * r) b
    generalize 2 * r / b = t at ht hdm ⊢
    generalize 2 * r % b = u at hdm ⊢
    have hs' : (if (2 * u == 0) = true then 0 else 1) = (if u = 0 then 0 else 1) := by
      by_cases hu : u = 0 <;> simp [hu] <;> omega
    have hs : (if (r == 0) = true then 0 else 1) = (if t = 0 ∧ (if u = 0 then 0 else 1) = 0 then 0 else 1) := by
      rcases (by omega : t = 0 ∨ t = 1) with rfl | rfl
      · simp only [Nat.mul_zero, Nat.zero_add] at hdm
        by_cases hu : u = 0
        · have : r = 0 := by omega
          simp [hu, this]
        · have : r ≠ 0 := by omega
          simp [hu, this]
      · simp only [Nat.mul_one] at hdm
        have : r ≠ 0 := by omega
        simp [this]
    rw [hs', hs, show 2 * (2 * q + t) + (if u = 0 then 0 else 1) = 4 * q + 2 * t + (if u = 0 then 0 else 1)
      by omega]
    exact osu_double q t _ _ hq ht (by split <;> omega) (by omega)
  rw [hkey]

/-! ### The law -/

/-- §6.1: the mean of Ints is idempotent, 당 (x ++ x) = 당 x. -/
theorem mean_idempotent (l : List Int) :
    aggregate .mean .int (ints (l ++ l)) = aggregate .mean .int (ints l) := by
  cases l with
  | nil => rfl
  | cons y ys =>
    rw [show (y :: ys) ++ (y :: ys) = y :: (ys ++ y :: ys) from rfl, reduce_mean, reduce_mean]
    have hs : (y :: (ys ++ y :: ys)).sum = 2 * (y :: ys).sum := by simp [List.sum_append]; omega
    have hn : (((y :: (ys ++ y :: ys)).length : Nat) : Int) = 2 * (((y :: ys).length : Nat) : Int) := by
      simp; omega
    rw [hs, hn, ratio_double _ _ (by simp; omega)]

theorem fdiv_double (s : Int) (n : Nat) (hn : 0 < n) :
    Int.fdiv (2 * s) ((2 * n : Nat) : Int) = Int.fdiv s (n : Int) := by
  rw [Int.fdiv_eq_ediv_of_nonneg _ (by omega), Int.fdiv_eq_ediv_of_nonneg _ (by omega),
    show ((2 * n : Nat) : Int) = 2 * (n : Int) by omega]
  exact Int.mul_ediv_mul_of_pos _ _ (by omega)

/-- And of Dates and Durations: the mean day of x ++ x is x's. -/
theorem days_mean_idempotent (ty : ElemTy) (g : Int → Scalar) (hty : ty = .date ∨ ty = .duration)
    (hg : g = .date ∨ g = .duration) (l : List Int) :
    aggregate .mean ty ((l ++ l).map g) = aggregate .mean ty (l.map g) := by
  cases l with
  | nil => rfl
  | cons y ys =>
    rw [show (y :: ys) ++ (y :: ys) = y :: (ys ++ y :: ys) from rfl, reduce_mean_days ty g hty hg,
      reduce_mean_days ty g hty hg]
    have hs : (y :: (ys ++ y :: ys)).sum = 2 * (y :: ys).sum := by simp [List.sum_append]; omega
    have hn : (y :: (ys ++ y :: ys)).length = 2 * (y :: ys).length := by simp; omega
    rw [hs, hn, fdiv_double _ _ (by simp)]

theorem date_mean_idempotent (l : List Int) :
    aggregate .mean .date ((l ++ l).map .date) = aggregate .mean .date (l.map .date) :=
  days_mean_idempotent .date .date (Or.inl rfl) (Or.inl rfl) l

theorem duration_mean_idempotent (l : List Int) :
    aggregate .mean .duration ((l ++ l).map .duration) = aggregate .mean .duration (l.map .duration) :=
  days_mean_idempotent .duration .duration (Or.inr rfl) (Or.inr rfl) l

end Garo.Proofs.Mean
