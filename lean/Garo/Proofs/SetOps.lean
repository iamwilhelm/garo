import Garo.Core.Data

/-
The set operations' laws (D59), proved about `setPositions` and
`setOperation`: 즏 union, 즌 intersection and 즛 difference, each on distinct
rows in first-appearance order, comparing rows as each side holds them (D90).

- `union_keeps`, `intersect_keeps`, `except_keeps`: exactly which positions
  each keeps, among A's rows then B's. Union keeps the first appearances;
  intersection keeps A's first appearances that some row of B equals;
  difference keeps A's first appearances that no row of B equals.
- `set_ordered_distinct`: the kept positions ascend, and no two kept rows are
  equal as their sides hold them, so every result is in first-appearance
  order with no two rows that compared equal. The output is gathered from the
  concatenation, which can make an Int past 2⁵³ a Float, so two kept rows
  can print alike (example U11).
- `set_self`: when every row equals itself, A ∪ A and A ∩ A keep the
  positions of A's distinct rows, and A ∖ A keeps none.
- `union_covers`: when equality among the input's rows is reflexive and
  transitive, every row of A and B equals a kept row at or before it, so
  union loses no row.
- `setOperation_is`: the operation gathers the concatenation at the kept
  positions. `set_absent`: an absent cell is a type error.

NOTE: the conditions are part of the result. "Equal" is `sameRow`, which
compares cells with `=` (`keysEqual`); its reflexivity and transitivity on
the input's rows are hypotheses here, since across types it is not
transitive (two enums' values can each equal one Sym, D67). For rows of
Floats with no NaN they hold (`FloatSets.lean`, D105). Core Lean has no lemmas for
`filterM` or `anyM` in a monad that can fail, so `filterM_ok` and `anyM_ok`
prove what a successful run computed.
-/
namespace Garo.Proofs.SetOps

open Garo Garo.Core

/-- A check that came back true. -/
def okTrue : R Bool → Bool
  | .ok true => true
  | _ => false

theorem filterAuxM_ok {α : Type} (p : α → R Bool) (l acc r : List α) (h : List.filterAuxM p l acc = .ok r) :
    (∀ x ∈ l, ∃ b, p x = .ok b) ∧ r = (l.filter fun x => okTrue (p x)).reverse ++ acc := by
  induction l generalizing acc with
  | nil => simp [List.filterAuxM, pure, Except.pure] at h; exact ⟨by simp, by simp [h]⟩
  | cons a t ih =>
    simp only [List.filterAuxM] at h
    cases hp : p a with
    | error e => rw [hp] at h; cases h
    | ok b =>
      rw [hp] at h
      simp only [bind, Except.bind] at h
      obtain ⟨hall, hr⟩ := ih _ h
      refine ⟨fun x hx => ?_, ?_⟩
      · rcases List.mem_cons.mp hx with rfl | hx
        · exact ⟨b, hp⟩
        · exact hall x hx
      · rw [hr]
        cases b <;> simp [okTrue, hp]

theorem filterM_ok {α : Type} (p : α → R Bool) (l r : List α) (h : l.filterM p = .ok r) :
    (∀ x ∈ l, ∃ b, p x = .ok b) ∧ r = l.filter fun x => okTrue (p x) := by
  simp only [List.filterM, bind, Except.bind] at h
  cases ha : List.filterAuxM p l [] with
  | error e => rw [ha] at h; cases h
  | ok r' =>
    rw [ha] at h
    simp only [pure, Except.pure, Except.ok.injEq] at h
    obtain ⟨hall, hr⟩ := filterAuxM_ok p l [] r' ha
    exact ⟨hall, by rw [← h, hr]; simp⟩

theorem anyM_ok {α : Type} (p : α → R Bool) (l : List α) (b : Bool) (h : l.anyM p = .ok b) :
    (b = true → ∃ x ∈ l, p x = .ok true) ∧ (b = false → ∀ x ∈ l, p x = .ok false) := by
  induction l with
  | nil => simp [List.anyM, pure, Except.pure] at h; subst h; simp
  | cons a t ih =>
    simp only [List.anyM, bind, Except.bind] at h
    cases hp : p a with
    | error e => rw [hp] at h; cases h
    | ok c =>
      rw [hp] at h
      cases c with
      | true =>
        simp only [pure, Except.pure, Except.ok.injEq] at h
        subst h
        exact ⟨fun _ => ⟨a, List.mem_cons_self, hp⟩, by simp⟩
      | false =>
        obtain ⟨h1, h2⟩ := ih h
        refine ⟨fun hb => ?_, fun hb x hx => ?_⟩
        · obtain ⟨x, hx, hpx⟩ := h1 hb
          exact ⟨x, List.mem_cons_of_mem _ hx, hpx⟩
        · rcases List.mem_cons.mp hx with rfl | hx
          · exact hp
          · exact h2 hb x hx

/-! ### What setPositions checks -/

/-- Row i, as setPositions reads it. -/
abbrev rowAt (rows : List (List Scalar)) (i : Nat) : List Scalar := rows.getD i []

/-- No earlier row equals row i: it is a first appearance (D35). -/
def First (rows : List (List Scalar)) (i : Nat) : Prop :=
  ∀ j < i, sameRow (rowAt rows j) (rowAt rows i) = .ok false

/-- Some row of B (the rows from nA on) equals row i. -/
def Matched (rows : List (List Scalar)) (nA i : Nat) : Prop :=
  ∃ j < rows.length - nA, sameRow (rowAt rows (nA + j)) (rowAt rows i) = .ok true

/-- No row of B equals row i. -/
def Unmatched (rows : List (List Scalar)) (nA i : Nat) : Prop :=
  ∀ j < rows.length - nA, sameRow (rowAt rows (nA + j)) (rowAt rows i) = .ok false

def firstAt (rows : List (List Scalar)) (i : Nat) : R Bool := do
  pure !(← (List.range i).anyM fun j => sameRow (rowAt rows j) (rowAt rows i))

def inBAt (rows : List (List Scalar)) (nA i : Nat) : R Bool :=
  (List.range (rows.length - nA)).anyM fun j => sameRow (rowAt rows (nA + j)) (rowAt rows i)

def setPred (op : SetOp) (rows : List (List Scalar)) (nA i : Nat) : R Bool :=
  match op with
  | .union => firstAt rows i
  | .intersect => pure (i < nA) <&&> firstAt rows i <&&> inBAt rows nA i
  | .except => pure (i < nA) <&&> firstAt rows i <&&> (do pure !(← inBAt rows nA i))

theorem setPositions_eq (op : SetOp) (rows : List (List Scalar)) (nA : Nat)
    (h : rows.any (·.any Scalar.isAbsent) = false) :
    setPositions op rows nA = (List.range rows.length).filterM (setPred op rows nA) := by
  unfold setPositions
  simp only [h, Bool.false_eq_true, ↓reduceIte]
  cases op <;> rfl

theorem firstAt_ok (rows : List (List Scalar)) (i : Nat) (b : Bool) (h : firstAt rows i = .ok b) :
    (b = true ↔ First rows i) ∧ (b = false → ∃ j < i, sameRow (rowAt rows j) (rowAt rows i) = .ok true) := by
  unfold firstAt at h
  simp only [bind, Except.bind] at h
  cases ha : (List.range i).anyM fun j => sameRow (rowAt rows j) (rowAt rows i) with
  | error e => rw [ha] at h; cases h
  | ok c =>
    rw [ha] at h
    simp only [pure, Except.pure, Except.ok.injEq] at h
    subst h
    obtain ⟨h1, h2⟩ := anyM_ok _ _ c ha
    cases c with
    | false =>
      refine ⟨by simp only [Bool.not_false, true_iff]; exact fun j hj => h2 rfl j (List.mem_range.mpr hj), by simp⟩
    | true =>
      obtain ⟨j, hj, hjs⟩ := h1 rfl
      refine ⟨⟨by simp, fun hf => ?_⟩, fun _ => ⟨j, List.mem_range.mp hj, hjs⟩⟩
      have := hf j (List.mem_range.mp hj)
      rw [hjs] at this; cases this

theorem inBAt_ok (rows : List (List Scalar)) (nA i : Nat) (b : Bool) (h : inBAt rows nA i = .ok b) :
    (b = true → Matched rows nA i) ∧ (b = false → Unmatched rows nA i) := by
  obtain ⟨h1, h2⟩ := anyM_ok _ _ b h
  exact ⟨fun hb => by obtain ⟨j, hj, hs⟩ := h1 hb; exact ⟨j, List.mem_range.mp hj, hs⟩,
    fun hb j hj => h2 hb j (List.mem_range.mpr hj)⟩

theorem matched_not_unmatched (rows : List (List Scalar)) (nA i : Nat) :
    Matched rows nA i → Unmatched rows nA i → False := by
  intro ⟨j, hj, hs⟩ hu
  have := hu j hj; rw [hs] at this; cases this

theorem first_not_dup (rows : List (List Scalar)) (i : Nat) :
    First rows i → (∃ j < i, sameRow (rowAt rows j) (rowAt rows i) = .ok true) → False := by
  intro hf ⟨j, hj, hs⟩
  have := hf j hj; rw [hs] at this; cases this

/-- What a successful set operation keeps: no row holds an absent cell, and
the kept positions are the range filtered by the check, each check having
come back. -/
theorem set_kept (op : SetOp) (rows : List (List Scalar)) (nA : Nat) (keep : List Nat)
    (h : setPositions op rows nA = .ok keep) :
    rows.any (·.any Scalar.isAbsent) = false
      ∧ keep = (List.range rows.length).filter (fun i => okTrue (setPred op rows nA i))
      ∧ ∀ i < rows.length, ∃ b, setPred op rows nA i = .ok b := by
  have hna : rows.any (·.any Scalar.isAbsent) = false := by
    cases hc : rows.any (·.any Scalar.isAbsent) with
    | false => rfl
    | true => unfold setPositions at h; simp [hc] at h; cases h
  rw [setPositions_eq op rows nA hna] at h
  obtain ⟨hall, hk⟩ := filterM_ok _ _ _ h
  exact ⟨hna, hk, fun i hi => hall i (List.mem_range.mpr hi)⟩

theorem okTrue_iff (r : R Bool) (b : Bool) (h : r = .ok b) : okTrue r = true ↔ b = true := by
  subst h; cases b <;> simp [okTrue]

/-- 즏: union keeps exactly the first appearances among A's rows then B's. -/
theorem union_keeps (rows : List (List Scalar)) (nA : Nat) (keep : List Nat)
    (h : setPositions .union rows nA = .ok keep) (i : Nat) :
    i ∈ keep ↔ i < rows.length ∧ First rows i := by
  obtain ⟨-, hk, hall⟩ := set_kept _ _ _ _ h
  rw [hk, List.mem_filter, List.mem_range]
  constructor
  · intro ⟨hi, hp⟩
    obtain ⟨b, hb⟩ := hall i hi
    exact ⟨hi, ((firstAt_ok rows i b hb).1).mp ((okTrue_iff _ _ hb).mp hp)⟩
  · intro ⟨hi, hf⟩
    obtain ⟨b, hb⟩ := hall i hi
    exact ⟨hi, (okTrue_iff _ _ hb).mpr (((firstAt_ok rows i b hb).1).mpr hf)⟩

theorem andM_ok (x y : R Bool) (b : Bool) (h : (x <&&> y) = .ok b) :
    ∃ a, x = .ok a ∧ (a = true → y = .ok b) ∧ (a = false → b = false) := by
  unfold andM at h
  simp only [bind, Except.bind] at h
  cases hx : x with
  | error e => rw [hx] at h; cases h
  | ok a =>
    rw [hx] at h
    cases a with
    | true => exact ⟨true, rfl, fun _ => h, by simp⟩
    | false =>
      simp only [toBool, pure, Except.pure, Except.ok.injEq] at h
      exact ⟨false, rfl, by simp, fun _ => h.symm⟩

/-- An intersection's or difference's check, `pure (i < nA) <&&> firstAt i <&&> rest`
(right-nested), that came back with `b`: true exactly when i is A's, a first
appearance, and the rest is true. -/
theorem checkA_ok (rows : List (List Scalar)) (nA i : Nat) (rest : R Bool) (b : Bool)
    (h : (pure (decide (i < nA)) <&&> (firstAt rows i <&&> rest)) = .ok b) :
    (b = true ↔ i < nA ∧ First rows i ∧ rest = .ok true)
      ∧ (i < nA → First rows i → rest = .ok b) := by
  obtain ⟨a, ha, h1, h2⟩ := andM_ok _ _ b h
  simp only [pure, Except.pure, Except.ok.injEq] at ha
  cases a with
  | false =>
    have hb := h2 rfl; subst hb
    have hn : ¬ i < nA := of_decide_eq_false ha
    exact ⟨by simp [hn], fun hi => absurd hi hn⟩
  | true =>
    have hi : i < nA := of_decide_eq_true ha
    obtain ⟨c, hc, h1', h2'⟩ := andM_ok _ _ b (h1 rfl)
    have hfc := firstAt_ok rows i c hc
    cases c with
    | false =>
      have hb := h2' rfl; subst hb
      refine ⟨by simp only [Bool.false_eq_true, false_iff, not_and]; intro _ hf; exact absurd (hfc.1.mpr hf) (by simp), ?_⟩
      intro _ hf; exact absurd (hfc.1.mpr hf) (by simp)
    | true =>
      have hr := h1' rfl
      have hf := hfc.1.mp rfl
      refine ⟨⟨fun hb => ⟨hi, hf, hb ▸ hr⟩, fun ⟨_, _, hr'⟩ => ?_⟩, fun _ _ => hr⟩
      rw [hr] at hr'; cases hr'; rfl

/-- 즌: intersection keeps exactly A's first appearances that some row of B
equals. -/
theorem intersect_keeps (rows : List (List Scalar)) (nA : Nat) (keep : List Nat)
    (h : setPositions .intersect rows nA = .ok keep) (i : Nat) :
    i ∈ keep ↔ i < rows.length ∧ i < nA ∧ First rows i ∧ Matched rows nA i := by
  obtain ⟨-, hk, hall⟩ := set_kept _ _ _ _ h
  rw [hk, List.mem_filter, List.mem_range]
  by_cases hi : i < rows.length
  · obtain ⟨b, hb⟩ := hall i hi
    rw [okTrue_iff _ _ hb]
    simp only [setPred] at hb
    obtain ⟨hiff, hrest⟩ := checkA_ok rows nA i _ b hb
    constructor
    · intro ⟨_, hbt⟩
      obtain ⟨hiA, hf, hr⟩ := hiff.mp hbt
      exact ⟨hi, hiA, hf, (inBAt_ok rows nA i true hr).1 rfl⟩
    · intro ⟨_, hiA, hf, hmat⟩
      refine ⟨hi, ?_⟩
      have hr := hrest hiA hf
      cases b with
      | true => rfl
      | false => exact absurd ((inBAt_ok rows nA i false hr).2 rfl) (matched_not_unmatched rows nA i hmat)
  · simp [hi]

/-- 즛: difference keeps exactly A's first appearances that no row of B
equals. -/
theorem except_keeps (rows : List (List Scalar)) (nA : Nat) (keep : List Nat)
    (h : setPositions .except rows nA = .ok keep) (i : Nat) :
    i ∈ keep ↔ i < rows.length ∧ i < nA ∧ First rows i ∧ Unmatched rows nA i := by
  obtain ⟨-, hk, hall⟩ := set_kept _ _ _ _ h
  rw [hk, List.mem_filter, List.mem_range]
  have hnot (b : Bool) (hr : (do pure !(← inBAt rows nA i) : R Bool) = .ok b) :
      (b = true → Unmatched rows nA i) ∧ (b = false → Matched rows nA i) := by
    simp only [bind, Except.bind] at hr
    cases hin : inBAt rows nA i with
    | error e => rw [hin] at hr; cases hr
    | ok d =>
      rw [hin] at hr
      simp only [pure, Except.pure, Except.ok.injEq] at hr
      subst hr
      have hm := inBAt_ok rows nA i d hin
      cases d <;> simp [hm.1, hm.2]
  by_cases hi : i < rows.length
  · obtain ⟨b, hb⟩ := hall i hi
    rw [okTrue_iff _ _ hb]
    simp only [setPred] at hb
    obtain ⟨hiff, hrest⟩ := checkA_ok rows nA i _ b hb
    constructor
    · intro ⟨_, hbt⟩
      obtain ⟨hiA, hf, hr⟩ := hiff.mp hbt
      exact ⟨hi, hiA, hf, (hnot true hr).1 rfl⟩
    · intro ⟨_, hiA, hf, hu⟩
      refine ⟨hi, ?_⟩
      have hr := hrest hiA hf
      cases b with
      | true => rfl
      | false => exact absurd ((hnot false hr).2 rfl) (fun hmat => matched_not_unmatched rows nA i hmat hu)
  · simp [hi]

/-- Every set operation's kept positions are first appearances. -/
theorem kept_first (op : SetOp) (rows : List (List Scalar)) (nA : Nat) (keep : List Nat)
    (h : setPositions op rows nA = .ok keep) (i : Nat) (hi : i ∈ keep) : i < rows.length ∧ First rows i := by
  cases op with
  | union => exact (union_keeps rows nA keep h i).mp hi
  | intersect => obtain ⟨h1, -, h2, -⟩ := (intersect_keeps rows nA keep h i).mp hi; exact ⟨h1, h2⟩
  | except => obtain ⟨h1, -, h2, -⟩ := (except_keeps rows nA keep h i).mp hi; exact ⟨h1, h2⟩

/-- D59: every set operation gives distinct rows, in first-appearance order:
its kept positions ascend, and no two kept rows are equal. -/
theorem set_ordered_distinct (op : SetOp) (rows : List (List Scalar)) (nA : Nat) (keep : List Nat)
    (h : setPositions op rows nA = .ok keep) :
    keep.Pairwise (· < ·)
      ∧ ∀ i ∈ keep, ∀ j ∈ keep, i < j → sameRow (rowAt rows i) (rowAt rows j) = .ok false := by
  obtain ⟨-, hk, -⟩ := set_kept _ _ _ _ h
  refine ⟨hk ▸ List.Pairwise.filter _ List.pairwise_lt_range, fun i _ j hj hij => ?_⟩
  exact (kept_first op rows nA keep h j hj).2 i hij

/-- Two ascending lists with the same members are one list. -/
theorem eq_of_same_members (k₁ k₂ : List Nat) (h₁ : k₁.Pairwise (· < ·)) (h₂ : k₂.Pairwise (· < ·))
    (h : ∀ i, i ∈ k₁ ↔ i ∈ k₂) : k₁ = k₂ := by
  have n₁ : k₁.Nodup := h₁.imp Nat.ne_of_lt
  have n₂ : k₂.Nodup := h₂.imp Nat.ne_of_lt
  apply List.Perm.eq_of_pairwise (le := (· < ·)) (fun a b _ _ hab hba => absurd (Nat.lt_trans hab hba) (Nat.lt_irrefl a)) h₁ h₂
  exact (List.perm_ext_iff_of_nodup n₁ n₂).mpr h

theorem rowAt_self_append (rA : List (List Scalar)) (j : Nat) (hj : j < rA.length) :
    rowAt (rA ++ rA) j = rowAt rA j ∧ rowAt (rA ++ rA) (rA.length + j) = rowAt rA j := by
  constructor
  · simp [rowAt, List.getD_eq_getElem?_getD, List.getElem?_append_left hj]
  · simp [rowAt, List.getD_eq_getElem?_getD, List.getElem?_append_right (Nat.le_add_right _ _)]

theorem first_self_append (rA : List (List Scalar)) (i : Nat) (hi : i < rA.length) :
    First (rA ++ rA) i ↔ First rA i := by
  unfold First
  constructor
  · intro hf j hj
    have := hf j hj
    rwa [(rowAt_self_append rA j (by omega)).1, (rowAt_self_append rA i hi).1] at this
  · intro hf j hj
    rw [(rowAt_self_append rA j (by omega)).1, (rowAt_self_append rA i hi).1]
    exact hf j hj

/-- §6.1's idempotence for set operations: when every row equals itself,
A ∪ A and A ∩ A keep the same positions as A's distinct rows, all within A,
and A ∖ A keeps none. -/
theorem set_self (rA : List (List Scalar)) (hrefl : ∀ r ∈ rA, sameRow r r = .ok true)
    (k₀ k₁ k₂ k₃ : List Nat)
    (h₀ : setPositions .union rA rA.length = .ok k₀)
    (h₁ : setPositions .union (rA ++ rA) rA.length = .ok k₁)
    (h₂ : setPositions .intersect (rA ++ rA) rA.length = .ok k₂)
    (h₃ : setPositions .except (rA ++ rA) rA.length = .ok k₃) :
    k₁ = k₀ ∧ k₂ = k₀ ∧ k₃ = [] := by
  have hrefl' : ∀ i < rA.length, sameRow (rowAt rA i) (rowAt rA i) = .ok true := fun i hi => by
    apply hrefl
    simp only [rowAt, List.getD_eq_getElem?_getD, List.getElem?_eq_getElem hi, Option.getD_some]
    exact List.getElem_mem hi
  have hmatch : ∀ i < rA.length, Matched (rA ++ rA) rA.length i := fun i hi =>
    ⟨i, by simp; omega, by rw [(rowAt_self_append rA i hi).2, (rowAt_self_append rA i hi).1]; exact hrefl' i hi⟩
  have hk0 : ∀ i, i ∈ k₀ ↔ i < rA.length ∧ First rA i := union_keeps rA rA.length k₀ h₀
  refine ⟨?_, ?_, ?_⟩
  · apply eq_of_same_members _ _ (set_ordered_distinct _ _ _ _ h₁).1 (set_ordered_distinct _ _ _ _ h₀).1
    intro i
    rw [union_keeps _ _ _ h₁, hk0]
    constructor
    · intro ⟨hi, hf⟩
      by_cases hin : i < rA.length
      · exact ⟨hin, (first_self_append rA i hin).mp hf⟩
      · exfalso
        obtain ⟨m, rfl⟩ : ∃ m, i = rA.length + m := ⟨i - rA.length, by omega⟩
        have hm : m < rA.length := by simp at hi; omega
        have := hf m (by omega)
        rw [(rowAt_self_append rA m hm).1, (rowAt_self_append rA m hm).2, hrefl' m hm] at this
        cases this
    · intro ⟨hi, hf⟩
      exact ⟨by simp; omega, (first_self_append rA i hi).mpr hf⟩
  · apply eq_of_same_members _ _ (set_ordered_distinct _ _ _ _ h₂).1 (set_ordered_distinct _ _ _ _ h₀).1
    intro i
    rw [intersect_keeps _ _ _ h₂, hk0]
    constructor
    · intro ⟨_, hi, hf, _⟩; exact ⟨hi, (first_self_append rA i hi).mp hf⟩
    · intro ⟨hi, hf⟩; exact ⟨by simp; omega, hi, (first_self_append rA i hi).mpr hf, hmatch i hi⟩
  · cases k₃ with
    | nil => rfl
    | cons i rest =>
      exfalso
      obtain ⟨_, hi, _, hu⟩ := (except_keeps _ _ _ h₃ i).mp List.mem_cons_self
      exact matched_not_unmatched _ _ _ (hmatch i hi) hu

/-- 즏 loses no row: when equality among the input's rows is reflexive and
transitive, every row of A and B equals a kept row at or before it. The
hypotheses are about these rows only: across all scalars `=` is not
transitive, since two enums' values can each equal one Sym (D67) without
being comparable to each other. -/
theorem union_covers (rows : List (List Scalar)) (nA : Nat) (keep : List Nat)
    (h : setPositions .union rows nA = .ok keep)
    (hrefl : ∀ i < rows.length, sameRow (rowAt rows i) (rowAt rows i) = .ok true)
    (htrans : ∀ i < rows.length, ∀ j < rows.length, ∀ k < rows.length,
      sameRow (rowAt rows i) (rowAt rows j) = .ok true → sameRow (rowAt rows j) (rowAt rows k) = .ok true →
        sameRow (rowAt rows i) (rowAt rows k) = .ok true) :
    ∀ i < rows.length, ∃ k ∈ keep, k ≤ i ∧ sameRow (rowAt rows k) (rowAt rows i) = .ok true := by
  obtain ⟨-, -, hall⟩ := set_kept _ _ _ _ h
  intro i
  induction i using Nat.strongRecOn with
  | ind i ih =>
    intro hi
    obtain ⟨b, hb⟩ := hall i hi
    simp only [setPred] at hb
    have hfa := firstAt_ok rows i b hb
    cases b with
    | true => exact ⟨i, (union_keeps rows nA keep h i).mpr ⟨hi, hfa.1.mp rfl⟩, Nat.le_refl i, hrefl i hi⟩
    | false =>
      obtain ⟨j, hj, hs⟩ := hfa.2 rfl
      obtain ⟨k, hk, hkj, hks⟩ := ih j hj (by omega)
      exact ⟨k, hk, by omega, htrans k (by omega) j (by omega) i hi hks hs⟩

/-- A set operation gathers the concatenation at the kept positions, compared
as each side holds its rows (D90). -/
theorem setOperation_is (op : SetOp) (a b : Datum) :
    setOperation op a b = (concatData .same a b >>= fun all =>
      setPositions op (rowsOf a ++ rowsOf b) (rowsOf a).length >>= fun keep => gatherLeading all (positionsValue keep)) := rfl

/-- An absent cell is a type error: rows compare whole, and absence has no
equality (D59). -/
theorem set_absent (op : SetOp) (rows : List (List Scalar)) (nA : Nat)
    (h : ∃ r ∈ rows, ∃ s ∈ r, s.isAbsent = true) : ∃ e, setPositions op rows nA = .error e := by
  have hc : rows.any (·.any Scalar.isAbsent) = true := by
    obtain ⟨r, hr, s, hs, ha⟩ := h
    exact List.any_eq_true.mpr ⟨r, hr, List.any_eq_true.mpr ⟨s, hs, ha⟩⟩
  unfold setPositions
  simp only [hc, ↓reduceIte]
  exact ⟨_, rfl⟩

end Garo.Proofs.SetOps
