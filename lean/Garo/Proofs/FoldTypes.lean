import Garo.Proofs.Order

/-
The fold laws for the element types other than Int (`Garo/Core/Fold.lean`):
which of §6's reduce and scan laws hold for each type, proved, and which do
not, shown by a counterexample.

What each law needs depends on what it looks at:

- **Count** looks only at how many elements there are, so its laws hold for
  every type.
- **Max and min** look only at the order. For every type with an order Lean
  can reason about (the `OrderedLane` instances: Int, Date, Duration, Bool,
  Sym, Text, an enum's values) they ignore the lane's order, ignore repeats,
  and split over `A ++ B` when both are nonempty. Each is "the element
  nothing in the lane is above", which is one element because two
  different values never tie.
- **Sum and mean** use each type's arithmetic. A Duration is a whole number
  of days, so its sum and mean behave as an Int's. A Date's mean is too. A
  Text's sum is its concatenation (D71.1): it splits over `A ++ B`, but it
  depends on the order, so §6.1's commutativity of sum does not hold for
  Text, and sorting changes a Text's sum.
- **Floats.** A law over all Floats' arithmetic is not here: it would need
  lemmas about how Lean's Float model rounds. Two laws need none. A Float sum
  is exact (D45.1): each Float becomes a whole number of units, the units
  add as Ints, and the total is rounded once. So the sum, and the mean, do
  not depend on the lane's order. And §6.2's oracle claim, that the
  incremental scan gives each prefix's reduce bit for bit, holds for every
  final, because the scan's loop calls the same Float operations, in the
  same order, as the reduce does on each prefix. And a mean is the sum divided by the count, for
  Ints and Floats alike (`mean_is_sum_div_count_num`, §6.12, D99).

Float max and min are in `FloatMaxMin.lean` (D105), from the order facts
`FloatOrder.lean` proves about Lean's Float model. They order -0.0 below 0.0
(D89), so of two tied zeros they pick the same one in either order; examples
F16–F19 in `reduce-scan.md` pin it.
-/
namespace Garo.Proofs.FoldTypes

open Garo Garo.Core Garo.Proofs.Order

local infixl:50 " ~ " => List.Perm

variable {α : Type}

/-! ### Count, for every type -/

theorem no_absent_any {xs : List Scalar} (h : ∀ x ∈ xs, x.isAbsent = false) :
    xs.any Scalar.isAbsent = false := by
  simpa using h

theorem reduce_count_any (ty : ElemTy) (xs : List Scalar) (h : ∀ x ∈ xs, x.isAbsent = false) :
    aggregate .count ty xs = pure (.int xs.length) := by
  simp [aggregate, no_absent_any h]

theorem count_perm (ty : ElemTy) {xs xs' : List Scalar} (h : ∀ x ∈ xs, x.isAbsent = false) (p : xs ~ xs') :
    aggregate .count ty xs = aggregate .count ty xs' := by
  rw [reduce_count_any ty xs h, reduce_count_any ty xs' fun x hx => h x (p.symm.subset hx), p.length_eq]

theorem count_append (ty : ElemTy) (a b : List Scalar) (h : ∀ x ∈ a ++ b, x.isAbsent = false) :
    aggregate .count ty (a ++ b) = pure (.int (a.length + b.length)) := by
  rw [reduce_count_any ty _ h]; simp

/-! ### Max and min, for every ordered type -/

/-- The larger of two values under lt: b if a goes before it. -/
def maxOf (lt : α → α → Bool) (a b : α) : α := if lt a b then b else a

/-- A lane type whose max and min Garo computes by its order (`intBinop` for
Ints, `ordBinop` for the rest). -/
structure FoldLane (α : Type) extends OrderedLane α where
  binMax : ∀ a b, scalarBinop .max (g a) (g b) = pure (g (maxOf lt a b))
  binMin : ∀ a b, scalarBinop .min (g a) (g b) = pure (g (if lt a b then a else b))

theorem lt_trans' {lt : α → α → Bool} (w : StrictWeak lt) {a b c : α}
    (h₁ : lt a b = true) (h₂ : lt b c = true) : lt a c = true := by
  cases h : lt a c
  · have := w.negTrans c a b h (w.asymm a b h₁)
    simp [this] at h₂
  · rfl

theorem lt_irrefl' {lt : α → α → Bool} (w : StrictWeak lt) (a : α) : lt a a = false := by
  cases h : lt a a
  · rfl
  · have := w.asymm a a h; simp [this] at h

/-- A min is a max under the flipped order. -/
theorem min_is_flipped_max {lt : α → α → Bool} (w : StrictWeak lt) (t : NoTies lt) (a b : α) :
    (if lt a b then a else b) = maxOf (fun x y => lt y x) a b := by
  unfold maxOf
  by_cases h₁ : lt a b = true
  · simp [h₁, w.asymm a b h₁]
  · have h₁ : lt a b = false := by simpa using h₁
    by_cases h₂ : lt b a = true
    · simp [h₁, h₂]
    · have h₂ : lt b a = false := by simpa using h₂
      simp [t a b h₁ h₂]

/-- One of max or min, as a running fold over a lane: the scalar each value is
held as, the order it is the max under, and the primitive that steps it. -/
structure Extreme (α : Type) where
  g : α → Scalar
  lt : α → α → Bool
  p : Prim
  present : ∀ a, (g a).isAbsent = false
  bin : ∀ a b, scalarBinop p (g a) (g b) = pure (g (maxOf lt a b))
  weak : StrictWeak lt
  noTies : NoTies lt

def FoldLane.maxE (L : FoldLane α) : Extreme α :=
  ⟨L.g, L.lt, .max, L.present, L.binMax, L.weak, L.noTies⟩

def FoldLane.minE (L : FoldLane α) : Extreme α :=
  ⟨L.g, fun x y => L.lt y x, .min, L.present,
    fun a b => by rw [L.binMin, min_is_flipped_max L.weak L.noTies], L.weak.flip, L.noTies.flip⟩

theorem foldlM_bin (E : Extreme α) (c : α) (as : List α) :
    (as.map E.g).foldlM (scalarBinop E.p) (E.g c) = pure (E.g (as.foldl (maxOf E.lt) c)) := by
  induction as generalizing c with
  | nil => rfl
  | cons a as ih => simp only [List.map_cons, List.foldlM_cons, E.bin, pure_bind, List.foldl_cons, ih]

theorem foldl_maxOf_mem (lt : α → α → Bool) (c : α) (as : List α) : as.foldl (maxOf lt) c ∈ c :: as := by
  induction as generalizing c with
  | nil => simp
  | cons a as ih =>
    simp only [List.foldl_cons]
    have hm : maxOf lt c a = c ∨ maxOf lt c a = a := by unfold maxOf; split <;> simp
    rcases List.mem_cons.mp (ih (maxOf lt c a)) with h | h
    · rw [h]; rcases hm with e | e <;> rw [e] <;> simp
    · simp [h]

/-- The running max is above nothing in the lane. -/
theorem foldl_maxOf_top (E : Extreme α) (c : α) (as : List α) :
    ∀ y ∈ c :: as, E.lt (as.foldl (maxOf E.lt) c) y = false := by
  induction as generalizing c with
  | nil => intro y hy; simp at hy; subst hy; exact lt_irrefl' E.weak y
  | cons a as ih =>
    simp only [List.foldl_cons]
    have top := ih (maxOf E.lt c a)
    have hm : E.lt (as.foldl (maxOf E.lt) (maxOf E.lt c a)) (maxOf E.lt c a) = false :=
      top _ List.mem_cons_self
    -- The step's result is above neither of its two inputs.
    have hc : E.lt (maxOf E.lt c a) c = false := by
      unfold maxOf; split
      · rename_i h; exact E.weak.asymm _ _ h
      · exact lt_irrefl' E.weak c
    have ha : E.lt (maxOf E.lt c a) a = false := by
      unfold maxOf; split
      · exact lt_irrefl' E.weak a
      · rename_i h; simpa using h
    intro y hy
    rcases List.mem_cons.mp hy with rfl | hy
    · exact E.weak.negTrans _ _ _ hc hm
    rcases List.mem_cons.mp hy with rfl | hy
    · exact E.weak.negTrans _ _ _ ha hm
    · exact top y (List.mem_cons_of_mem _ hy)

/-- Two elements of a lane that are each above nothing in it are equal. -/
theorem top_unique (E : Extreme α) {l : List α} {m m' : α} (hm : m ∈ l) (hm' : m' ∈ l)
    (h : ∀ y ∈ l, E.lt m y = false) (h' : ∀ y ∈ l, E.lt m' y = false) : m = m' :=
  E.noTies m m' (h m' hm') (h' m hm)

/-- What max or min gives a lane: absent for none, otherwise the running fold. -/
def extremeOf (E : Extreme α) : List α → R Scalar
  | [] => pure .absent
  | c :: as => (as.map E.g).foldlM (scalarBinop E.p) (E.g c)

theorem reduce_max_is (L : FoldLane α) (vs : List α) :
    aggregate .max L.ty (vs.map L.g) = extremeOf L.maxE vs := by
  cases vs with
  | nil => rfl
  | cons c as =>
    simp only [aggregate, List.map_cons, List.any_cons, L.present, List.any_map, Function.comp_def,
      Bool.false_or, extremeOf]
    simp; rfl

theorem reduce_min_is (L : FoldLane α) (vs : List α) :
    aggregate .min L.ty (vs.map L.g) = extremeOf L.minE vs := by
  cases vs with
  | nil => rfl
  | cons c as =>
    simp only [aggregate, List.map_cons, List.any_cons, L.present, List.any_map, Function.comp_def,
      Bool.false_or, extremeOf]
    simp; rfl

/-- The max (or min) of a lane is the element nothing in it is above, so any
two lanes with the same elements have the same one. -/
theorem extreme_same_elements (E : Extreme α) {l l' : List α} (h : ∀ x, x ∈ l ↔ x ∈ l') :
    extremeOf E l = extremeOf E l' := by
  cases l with
  | nil =>
    cases l' with
    | nil => rfl
    | cons c' as' => exact absurd ((h c').mpr List.mem_cons_self) (by simp)
  | cons c as =>
    cases l' with
    | nil => exact absurd ((h c).mp List.mem_cons_self) (by simp)
    | cons c' as' =>
      simp only [extremeOf, foldlM_bin]
      congr 2
      exact top_unique E (foldl_maxOf_mem _ c as) ((h _).mpr (foldl_maxOf_mem _ c' as'))
        (foldl_maxOf_top E c as) (fun y hy => foldl_maxOf_top E c' as' y ((h y).mp hy))

/-- §6.1: max ignores the lane's order, for every ordered type. -/
theorem max_perm (L : FoldLane α) {vs vs' : List α} (p : vs ~ vs') :
    aggregate .max L.ty (vs.map L.g) = aggregate .max L.ty (vs'.map L.g) := by
  rw [reduce_max_is, reduce_max_is]; exact extreme_same_elements _ fun _ => p.mem_iff

theorem min_perm (L : FoldLane α) {vs vs' : List α} (p : vs ~ vs') :
    aggregate .min L.ty (vs.map L.g) = aggregate .min L.ty (vs'.map L.g) := by
  rw [reduce_min_is, reduce_min_is]; exact extreme_same_elements _ fun _ => p.mem_iff

/-- §6.1: max and min are idempotent, 닥 (x ++ x) = 닥 x. -/
theorem max_idempotent (L : FoldLane α) (vs : List α) :
    aggregate .max L.ty ((vs ++ vs).map L.g) = aggregate .max L.ty (vs.map L.g) := by
  rw [reduce_max_is, reduce_max_is]; exact extreme_same_elements _ fun _ => by simp

theorem min_idempotent (L : FoldLane α) (vs : List α) :
    aggregate .min L.ty ((vs ++ vs).map L.g) = aggregate .min L.ty (vs.map L.g) := by
  rw [reduce_min_is, reduce_min_is]; exact extreme_same_elements _ fun _ => by simp

/-- The max of two lanes' maxes is the max of both lanes. -/
theorem extreme_append (E : Extreme α) (c : α) (as : List α) (d : α) (bs : List α) :
    extremeOf E ((c :: as) ++ (d :: bs))
      = (do let x ← extremeOf E (c :: as); let y ← extremeOf E (d :: bs); scalarBinop E.p x y) := by
  simp only [extremeOf, foldlM_bin, pure_bind, E.bin, List.cons_append, List.map_cons, List.map_append]
  rw [← List.map_cons (f := E.g) (a := d) (l := bs), ← List.map_append, foldlM_bin]
  congr 2
  let mA := as.foldl (maxOf E.lt) c
  let mB := bs.foldl (maxOf E.lt) d
  have tA := foldl_maxOf_top E c as
  have tB := foldl_maxOf_top E d bs
  -- maxOf mA mB is in both lanes together and above nothing in them.
  have inA : ∀ y ∈ c :: as, y ∈ c :: (as ++ d :: bs) := by
    intro y hy
    rcases List.mem_cons.mp hy with rfl | hy
    · exact List.mem_cons_self
    · exact List.mem_cons_of_mem _ (List.mem_append_left _ hy)
  have inB : ∀ y ∈ d :: bs, y ∈ c :: (as ++ d :: bs) :=
    fun y hy => List.mem_cons_of_mem _ (List.mem_append_right _ hy)
  have hmem : maxOf E.lt mA mB ∈ c :: (as ++ d :: bs) := by
    unfold maxOf; split
    · exact inB _ (foldl_maxOf_mem E.lt d bs)
    · exact inA _ (foldl_maxOf_mem E.lt c as)
  have htop : ∀ y ∈ c :: (as ++ d :: bs), E.lt (maxOf E.lt mA mB) y = false := by
    intro y hy
    have hy' : y ∈ c :: as ∨ y ∈ d :: bs := by
      rcases List.mem_cons.mp hy with rfl | hy
      · exact Or.inl List.mem_cons_self
      · rcases List.mem_append.mp hy with hy | hy
        · exact Or.inl (List.mem_cons_of_mem _ hy)
        · exact Or.inr hy
    unfold maxOf
    split
    · rename_i hab
      rcases hy' with hy | hy
      · cases h : E.lt mB y
        · rfl
        · exact Bool.noConfusion ((lt_trans' E.weak hab h).symm.trans (tA y hy))
      · exact tB y hy
    · rename_i hab
      have hab : E.lt mA mB = false := by simpa using hab
      rcases hy' with hy | hy
      · exact tA y hy
      · exact E.weak.negTrans _ _ _ (tB y hy) hab
  exact top_unique E (foldl_maxOf_mem _ c (as ++ d :: bs)) hmem
    (foldl_maxOf_top E c (as ++ d :: bs)) htop

/-- §6.6: max distributes over `A ++ B` when both are nonempty, for every
ordered type. -/
theorem max_append (L : FoldLane α) (c : α) (as : List α) (d : α) (bs : List α) :
    aggregate .max L.ty (((c :: as) ++ (d :: bs)).map L.g)
      = (do let x ← aggregate .max L.ty ((c :: as).map L.g)
            let y ← aggregate .max L.ty ((d :: bs).map L.g)
            scalarBinop .max x y) := by
  rw [reduce_max_is, reduce_max_is, reduce_max_is]; exact extreme_append L.maxE c as d bs

theorem min_append (L : FoldLane α) (c : α) (as : List α) (d : α) (bs : List α) :
    aggregate .min L.ty (((c :: as) ++ (d :: bs)).map L.g)
      = (do let x ← aggregate .min L.ty ((c :: as).map L.g)
            let y ← aggregate .min L.ty ((d :: bs).map L.g)
            scalarBinop .min x y) := by
  rw [reduce_min_is, reduce_min_is, reduce_min_is]; exact extreme_append L.minE c as d bs

/-- Sorting keeps the count, the max and the min, for every ordered type. -/
theorem sort_keeps_extremes (L : FoldLane α) (vs : List α) :
    (sortVec (comparing .lt) (L.vec vs) >>= fun x => aggregate .max L.ty x.elems) = aggregate .max L.ty (vs.map L.g)
    ∧ (sortVec (comparing .lt) (L.vec vs) >>= fun x => aggregate .min L.ty x.elems) = aggregate .min L.ty (vs.map L.g)
    ∧ (sortVec (comparing .lt) (L.vec vs) >>= fun x => aggregate .count L.ty x.elems) = aggregate .count L.ty (vs.map L.g) := by
  rw [L.sort_asc]
  simp only [pure_bind]
  refine ⟨max_perm L (sortL_perm _ _), min_perm L (sortL_perm _ _), ?_⟩
  exact count_perm L.ty (fun x hx => by obtain ⟨a, _, rfl⟩ := List.mem_map.mp hx; exact L.present a)
    ((sortL_perm _ _).map _)

/-! ### The ordered types' max and min -/

theorem maxOf_ltI (a b : Int) : maxOf ltI a b = if a < b then b else a := by simp [maxOf, ltI]

def intFold : FoldLane Int :=
  { intLane with
    binMax := fun a b => by simp only [scalarBinop, intBinop, intLane, maxOf_ltI]
    binMin := fun a b => by simp only [scalarBinop, intBinop, intLane, ltI, decide_eq_true_eq] }

def dateFold : FoldLane Int :=
  { dateLane with
    binMax := fun a b => by
      by_cases h : a < b <;> simp (config := { decide := true }) [scalarBinop, ordBinop, dateLane, maxOf, ltI, h]
    binMin := fun a b => by
      by_cases h : a < b <;> simp (config := { decide := true }) [scalarBinop, ordBinop, dateLane, ltI, h] }

def durationFold : FoldLane Int :=
  { durationLane with
    binMax := fun a b => by
      by_cases h : a < b <;> simp (config := { decide := true }) [scalarBinop, ordBinop, durationLane, maxOf, ltI, h]
    binMin := fun a b => by
      by_cases h : a < b <;> simp (config := { decide := true }) [scalarBinop, ordBinop, durationLane, ltI, h] }

def boolFold : FoldLane Bool :=
  { boolLane with
    binMax := fun a b => by cases a <;> cases b <;> rfl
    binMin := fun a b => by cases a <;> cases b <;> rfl }

def symFold : FoldLane String :=
  { symLane with
    binMax := fun a b => by
      by_cases h : a < b <;> simp (config := { decide := true }) [scalarBinop, ordBinop, symLane, maxOf, ltS, h]
    binMin := fun a b => by
      by_cases h : a < b <;> simp (config := { decide := true }) [scalarBinop, ordBinop, symLane, ltS, h] }

def textFold : FoldLane String :=
  { textLane with
    binMax := fun a b => by
      by_cases h : a < b <;> simp (config := { decide := true }) [scalarBinop, ordBinop, textLane, maxOf, ltS, h]
    binMin := fun a b => by
      by_cases h : a < b <;> simp (config := { decide := true }) [scalarBinop, ordBinop, textLane, ltS, h] }

def enumFold (s : EnumTy) : FoldLane Nat :=
  { enumLane s with
    binMax := fun a b => by
      by_cases h : a < b <;> simp [scalarBinop, bne, enum_beq_self, ordBinop, enumLane, maxOf, h]
    binMin := fun a b => by
      by_cases h : a < b <;> simp [scalarBinop, bne, enum_beq_self, ordBinop, enumLane, h] }

/-! ### Durations and Dates: sums and means of days -/

theorem foldl_add_int (c : Int) (l : List Int) : l.foldl (· + ·) c = c + l.sum := by
  induction l generalizing c with
  | nil => simp
  | cons y ys ih => simp [List.foldl_cons, ih]; omega

theorem sum_perm_int {l l' : List Int} (h : l ~ l') : l.sum = l'.sum := by
  have := h.foldl_eq' (f := (· + ·)) (fun _ _ _ _ z => by omega) 0
  rw [foldl_add_int, foldl_add_int] at this; omega

theorem reduce_sum_duration (ds : List Int) :
    aggregate .sum .duration (ds.map .duration) = pure (.duration ds.sum) := by
  simp (config := { decide := true }) [aggregate, sumOf, Scalar.isAbsent, Function.comp_def, foldl_add_int]

/-- §6.1 and §6.6 for Durations: their sum ignores the order and splits over
`A ++ B`. -/
theorem duration_sum_perm {ds ds' : List Int} (h : ds ~ ds') :
    aggregate .sum .duration (ds.map .duration) = aggregate .sum .duration (ds'.map .duration) := by
  rw [reduce_sum_duration, reduce_sum_duration, sum_perm_int h]

theorem duration_sum_append (a b : List Int) :
    aggregate .sum .duration ((a ++ b).map .duration) = pure (.duration (a.sum + b.sum)) := by
  rw [reduce_sum_duration]; simp

theorem reduce_mean_days (ty : ElemTy) (g : Int → Scalar) (hty : ty = .date ∨ ty = .duration)
    (hg : g = .date ∨ g = .duration) (d : Int) (ds : List Int) :
    aggregate .mean ty ((d :: ds).map g)
      = pure (if ty == .date then .date (Int.fdiv (d :: ds).sum (d :: ds).length)
              else .duration (Int.fdiv (d :: ds).sum (d :: ds).length)) := by
  rcases hty with rfl | rfl <;> rcases hg with rfl | rfl <;>
    simp (config := { decide := true }) [aggregate, Scalar.isAbsent, Function.comp_def, foldl_add_int]

/-- The mean of Dates, or of Durations, ignores the order: the mean day
count, rounded down (D72). -/
theorem date_mean_perm {d d' : Int} {ds ds' : List Int} (h : (d :: ds) ~ (d' :: ds')) :
    aggregate .mean .date ((d :: ds).map .date) = aggregate .mean .date ((d' :: ds').map .date) := by
  rw [reduce_mean_days .date .date (Or.inl rfl) (Or.inl rfl), reduce_mean_days .date .date (Or.inl rfl) (Or.inl rfl),
    sum_perm_int h, h.length_eq]

theorem duration_mean_perm {d d' : Int} {ds ds' : List Int} (h : (d :: ds) ~ (d' :: ds')) :
    aggregate .mean .duration ((d :: ds).map .duration) = aggregate .mean .duration ((d' :: ds').map .duration) := by
  rw [reduce_mean_days .duration .duration (Or.inr rfl) (Or.inr rfl),
    reduce_mean_days .duration .duration (Or.inr rfl) (Or.inr rfl), sum_perm_int h, h.length_eq]

/-! ### Texts: a sum is a concatenation -/

theorem reduce_sum_text (ss : List String) :
    aggregate .sum .text (ss.map .text) = pure (.text (String.join ss)) := by
  simp (config := { decide := true }) [aggregate, sumOf, Scalar.isAbsent, Function.comp_def]

/-- §6.6 for Texts: the sum of `A ++ B` is A's sum followed by B's. -/
theorem text_sum_append (a b : List String) :
    aggregate .sum .text ((a ++ b).map .text) = pure (.text (String.join a ++ String.join b)) := by
  rw [reduce_sum_text, String.join_append]

/-- §6.1's commutativity of sum fails for Texts: 닫 ["a", "b"] is "ab" and
닫 ["b", "a"] is "ba". -/
theorem text_sum_depends_on_order :
    aggregate .sum .text (["a", "b"].map .text) ≠ aggregate .sum .text (["b", "a"].map .text) := by
  rw [reduce_sum_text, reduce_sum_text]
  intro h
  cases h

/-- So sorting changes a Text's sum: 닫 (산 ["b", "a"]) is "ab", not "ba". -/
theorem sort_changes_text_sum :
    (sortVec (comparing .lt) (textLane.vec ["b", "a"]) >>= fun x => aggregate .sum .text x.elems)
      ≠ aggregate .sum .text (["b", "a"].map .text) := by
  rw [textLane.sort_asc, pure_bind]
  have : sortL textLane.lt ["b", "a"] = ["a", "b"] := by decide
  rw [this]
  exact text_sum_depends_on_order

/-! ### Floats: the exact sum -/

/-- Adding two Floats to an exact sum's state in either order gives one state:
the units add as Ints, and each infinity only sets its flag. -/
theorem SumState.add_right_comm (s : SumState) (x y : Float) : (s.add x).add y = (s.add y).add x := by
  unfold SumState.add
  by_cases hx : x.isInf <;> by_cases hy : y.isInf <;> by_cases px : x > 0 <;> by_cases py : y > 0 <;>
    simp [hx, hy, px, py] <;> omega

theorem exactSum_perm {xs xs' : List Float} (h : xs ~ xs') : exactSum xs = exactSum xs' := by
  unfold exactSum
  rw [h.foldl_eq' (fun _ _ _ _ s => SumState.add_right_comm s _ _)]

/-- §6.1 for Floats: a Float sum ignores the order (D45.1), with no fact
about Floats needed. -/
theorem float_sum_perm {xs xs' : List Float} (h : xs ~ xs') :
    aggregate .sum .float (xs.map .float) = aggregate .sum .float (xs'.map .float) := by
  simp (config := { decide := true }) only [aggregate, sumOf, needsNumbers, List.any_map, Function.comp_def,
    Scalar.isAbsent, floatsOf, List.map_map]
  simp
  rw [exactSum_perm h]

/-- So does a Float mean: the exact sum, then one division by the count. -/
theorem float_mean_perm {xs xs' : List Float} (h : xs ~ xs') :
    aggregate .mean .float (xs.map .float) = aggregate .mean .float (xs'.map .float) := by
  simp (config := { decide := true }) only [aggregate, sumOf, needsNumbers, List.any_map, Function.comp_def,
    Scalar.isAbsent, floatsOf, List.map_map, List.isEmpty_map, List.length_map]
  simp [h.length_eq, h.isEmpty_eq]
  rw [exactSum_perm h]

/-! ### §6.2 on Floats: the incremental scan is the reduce of each prefix

The scan kernel keeps a running state (the exact sum's units, the running
max, the product so far) and appends one output per element. D30's oracle
says each output is what the reduce gives that prefix. These loop lemmas
prove it by induction, for any step, failing or not: a step that fails
fails both sides at the same element, with the same error. -/

theorem except_cases {β : Type} (m : R β) : (∃ e, m = Except.error e) ∨ (∃ r, m = pure r) := by
  cases m with
  | error e => exact Or.inl ⟨e, rfl⟩
  | ok r => exact Or.inr ⟨r, rfl⟩

@[simp] theorem error_bind' {β γ : Type} (e : KErr) (f : β → R γ) : (Except.error e >>= f : R γ) = Except.error e := rfl

@[simp] theorem error_map' {β γ : Type} (e : KErr) (f : β → γ) : (f <$> (Except.error e : R β)) = Except.error e := rfl

theorem running_foldlM (step : Scalar → Scalar → R Scalar) (ys : List Scalar) (out : List Scalar) (c : Scalar) :
    Prod.fst <$> ys.foldlM (fun b a => (fun r => (b.1 ++ [r], r)) <$> step b.2 a) (out, c)
      = (out ++ ·) <$> (List.range ys.length).mapM (fun i => (ys.take (i + 1)).foldlM step c) := by
  induction ys generalizing out c with
  | nil => simp
  | cons y ys ih =>
    rw [List.foldlM_cons, List.length_cons, List.range_succ_eq_map, List.mapM_cons, List.mapM_map]
    rcases except_cases (step c y) with ⟨e, h⟩ | ⟨r, h⟩
    · simp [h]
    · simp only [h, map_pure, pure_bind, List.take_zero, List.foldlM_nil, Function.comp_def,
        List.take_succ_cons, List.foldlM_cons]
      rw [ih]
      simp only [bind_pure_comp, Functor.map_map, List.append_assoc, List.singleton_append]

theorem running_forIn (step : Scalar → Float → R Scalar)
    (body : Float → List Scalar × Option Scalar → R (ForInStep (List Scalar × Option Scalar)))
    (hb : ∀ a out c, body a (out, some c) = (fun r => ForInStep.yield (out ++ [r], some r)) <$> step c a)
    (ys : List Float) (out : List Scalar) (c : Scalar) :
    Prod.fst <$> forIn ys (out, some c) body
      = (out ++ ·) <$> (List.range ys.length).mapM (fun i => (ys.take (i + 1)).foldlM step c) := by
  induction ys generalizing out c with
  | nil => simp
  | cons y ys ih =>
    rw [List.forIn_cons, hb, List.length_cons, List.range_succ_eq_map, List.mapM_cons, List.mapM_map]
    rcases except_cases (step c y) with ⟨e, h⟩ | ⟨r, h⟩
    · simp [h]
    · simp only [h, map_pure, pure_bind, List.take_zero, List.foldlM_nil, Function.comp_def,
        List.take_succ_cons, List.foldlM_cons]
      rw [ih]
      simp only [bind_pure_comp, Functor.map_map, List.append_assoc, List.singleton_append]

theorem sum_running (f : List Scalar × SumState × Int × Nat → Scalar → R (List Scalar × SumState × Int × Nat))
    (hf : ∀ out u t n v, f (out, u, t, n) (.float v)
      = (fun c => (out ++ [Scalar.float c], u.add v, t, n + 1)) <$> (u.add v).result)
    (ys : List Float) (out : List Scalar) (u : SumState) (t : Int) (n : Nat) :
    Prod.fst <$> (ys.map Scalar.float).foldlM f (out, u, t, n)
      = (out ++ ·) <$> (List.range ys.length).mapM
          (fun i => Scalar.float <$> ((ys.take (i + 1)).foldl SumState.add u).result) := by
  induction ys generalizing out u n with
  | nil => simp
  | cons y ys ih =>
    rw [List.map_cons, List.foldlM_cons, hf, List.length_cons, List.range_succ_eq_map, List.mapM_cons,
      List.mapM_map]
    rcases except_cases (u.add y).result with ⟨e, h⟩ | ⟨r, h⟩
    · simp [h]
    · simp only [h, map_pure, pure_bind, List.take_zero, List.foldl_nil, Function.comp_def,
        List.take_succ_cons, List.foldl_cons]
      rw [ih]
      simp only [bind_pure_comp, Functor.map_map, List.append_assoc, List.singleton_append]

theorem mean_running
    (body : Float → List Scalar × SumState × Int × Nat → R (ForInStep (List Scalar × SumState × Int × Nat)))
    (hb : ∀ a out u t n, body a (out, u, t, n) = (do
        let s ← (u.add a).result
        (fun r => ForInStep.yield (out ++ [r], u.add a, t, n + 1)) <$> scalarBinop .div (.float s) (.int (↑n + 1))))
    (ys : List Float) (out : List Scalar) (u : SumState) (t : Int) (n : Nat) :
    Prod.fst <$> forIn ys (out, u, t, n) body
      = (out ++ ·) <$> (List.range ys.length).mapM (fun i => do
          let s ← ((ys.take (i + 1)).foldl SumState.add u).result
          scalarBinop .div (.float s) (.int (↑(n + i + 1)))) := by
  induction ys generalizing out u n with
  | nil => simp
  | cons y ys ih =>
    rw [List.forIn_cons, hb, List.length_cons, List.range_succ_eq_map, List.mapM_cons, List.mapM_map]
    rcases except_cases (u.add y).result with ⟨e, h⟩ | ⟨s, h⟩
    · simp [h]
    · rcases except_cases (scalarBinop .div (.float s) (.int (↑n + 1))) with ⟨e, h₂⟩ | ⟨r, h₂⟩
      · simp [h, h₂]
      · simp only [h, h₂, map_pure, pure_bind, List.take_zero, List.foldl_nil, Function.comp_def,
          List.take_succ_cons, List.foldl_cons, Nat.add_zero]
        have h₂' : scalarBinop .div (.float s) (.int ↑(n + 1)) = pure r := by
          rw [← h₂]; congr 2
        rw [h₂', pure_bind, ih]
        simp only [bind_pure_comp, Functor.map_map, List.append_assoc, List.singleton_append,
          Nat.add_assoc, Nat.add_comm 1]

/-- The reduce of each prefix: the oracle a scan must equal (D30). -/
def prefixReduce (agg : Agg) (ty : ElemTy) (xs : List Scalar) : R (List Scalar) :=
  (List.range xs.length).mapM fun i => aggregate agg ty (xs.take (i + 1))

theorem prefixReduce_cons (agg : Agg) (ty : ElemTy) (x : Scalar) (xs : List Scalar) :
    prefixReduce agg ty (x :: xs) = (do
      let a ← aggregate agg ty [x]
      let rest ← (List.range xs.length).mapM fun i => aggregate agg ty (x :: xs.take (i + 1))
      pure (a :: rest)) := by
  simp only [prefixReduce, List.length_cons, List.range_succ_eq_map, List.mapM_cons, List.mapM_map,
    Function.comp_def, List.take_succ_cons, List.take_zero]

theorem extreme_floats (p : Prim) (agg : Agg) (hp : agg = .max ∧ p = .max ∨ agg = .min ∧ p = .min)
    (x : Float) (l : List Float) :
    aggregate agg .float (.float x :: l.map .float) = l.foldlM (fun c a => scalarBinop p c (.float a)) (.float x) := by
  rcases hp with ⟨rfl, rfl⟩ | ⟨rfl, rfl⟩ <;>
    simp (config := { decide := true }) [aggregate, Scalar.isAbsent, Function.comp_def, List.foldlM_map]

theorem scan_extreme_float (p : Prim) (agg : Agg) (hp : agg = .max ∧ p = .max ∨ agg = .min ∧ p = .min)
    (x : Float) (xs : List Float) :
    aggregatePrefix agg .float ((x :: xs).map .float) = prefixReduce agg .float ((x :: xs).map .float) := by
  have hl : aggregatePrefix agg .float ((x :: xs).map .float)
      = (Scalar.float x :: ·) <$> (List.range xs.length).mapM
          (fun i => (xs.take (i + 1)).foldlM (fun c a => scalarBinop p c (.float a)) (.float x)) := by
    rcases hp with ⟨rfl, rfl⟩ | ⟨rfl, rfl⟩ <;>
      simp (config := { decide := true }) [aggregatePrefix, Scalar.isAbsent, List.takeWhile_map, Function.comp_def] <;>
      rw [running_forIn (fun c a => scalarBinop _ c (.float a)) _ (fun _ _ _ => rfl)] <;> rfl
  have h0 : aggregate agg .float [.float x] = pure (.float x) := by
    have := extreme_floats p agg hp x []; simpa using this
  rw [hl, List.map_cons, prefixReduce_cons]
  simp only [← List.map_take, extreme_floats p agg hp, h0, pure_bind, List.length_map, bind_pure_comp]

theorem sum_floats (l : List Float) : aggregate .sum .float (l.map .float) = Scalar.float <$> exactSum l := by
  simp (config := { decide := true }) [aggregate, sumOf, needsNumbers, Scalar.isAbsent, Function.comp_def,
    floatsOf, List.map_map]

theorem fl_float (v : Float) : (floatsOf [Scalar.float v]).head?.getD 0 = v := rfl

theorem scan_sum_float (x : Float) (xs : List Float) :
    aggregatePrefix .sum .float ((x :: xs).map .float) = prefixReduce .sum .float ((x :: xs).map .float) := by
  have h0 : aggregate .sum .float [.float x] = Scalar.float <$> (SumState.add {} x).result := by
    have := sum_floats [x]; simpa [exactSum] using this
  have hrest : ∀ i, aggregate .sum .float (.float x :: (xs.map .float).take (i + 1))
      = Scalar.float <$> ((xs.take (i + 1)).foldl SumState.add (SumState.add {} x)).result := by
    intro i; rw [← List.map_take, ← List.map_cons, sum_floats]; simp [exactSum]
  rw [List.map_cons, prefixReduce_cons, h0]
  simp only [hrest, List.length_map]
  simp (config := { decide := true }) only [aggregatePrefix, List.isEmpty_cons, Scalar.isAbsent]
  simp (config := { decide := true }) [List.takeWhile_map, Function.comp_def, fl_float, needsNumbers]
  rcases except_cases (SumState.add {} x).result with ⟨e, h⟩ | ⟨a, h⟩
  · simp [h]
  · simp only [h, pure_bind]
    rw [sum_running]
    · simp
    · intros; rfl

theorem scan_prod_float (x : Float) (xs : List Float) :
    aggregatePrefix .prod .float ((x :: xs).map .float) = prefixReduce .prod .float ((x :: xs).map .float) := by
  have hp : ∀ l : List Scalar, (∀ y ∈ l, y.isAbsent = false) →
      aggregate .prod .float l = l.foldlM (scalarBinop .mul) (.float 1.0) := by
    intro l hl
    simp (config := { decide := true }) [aggregate, productOf, needsNumbers, no_absent_any hl]
  have pres : ∀ i, ∀ y ∈ Scalar.float x :: (xs.map Scalar.float).take (i + 1), y.isAbsent = false := by
    intro i y hy
    rcases List.mem_cons.mp hy with rfl | hy
    · rfl
    · obtain ⟨z, _, rfl⟩ := List.mem_map.mp (List.mem_of_mem_take hy); rfl
  have h0 : aggregate .prod .float [.float x] = [Scalar.float x].foldlM (scalarBinop .mul) (.float 1.0) :=
    hp _ fun y hy => by simp at hy; subst hy; rfl
  have hrest : ∀ i, aggregate .prod .float (.float x :: (xs.map .float).take (i + 1))
      = (Scalar.float x :: (xs.map .float).take (i + 1)).foldlM (scalarBinop .mul) (.float 1.0) :=
    fun i => hp _ (pres i)
  rw [List.map_cons, prefixReduce_cons, h0]
  simp only [hrest, List.foldlM_cons, List.foldlM_nil, List.length_map]
  simp (config := { decide := true }) only [aggregatePrefix, List.isEmpty_cons, Scalar.isAbsent]
  simp (config := { decide := true }) [List.takeWhile_map, Function.comp_def, needsNumbers]
  rcases except_cases (scalarBinop .mul (.float 1.0) (.float x)) with ⟨e, h⟩ | ⟨a, h⟩
  · simp [h]
  · simp only [h, pure_bind]
    rw [running_foldlM]
    simp

theorem scan_mean_float (x : Float) (xs : List Float) :
    aggregatePrefix .mean .float ((x :: xs).map .float) = prefixReduce .mean .float ((x :: xs).map .float) := by
  have hm : ∀ l : List Float, l ≠ [] → aggregate .mean .float (l.map .float)
      = (do let s ← exactSum l; scalarBinop .div (.float s) (.int l.length)) := by
    intro l hl
    simp (config := { decide := true }) [aggregate, sumOf, needsNumbers, Scalar.isAbsent, Function.comp_def,
      floatsOf, List.map_map, hl]
  have hrest : ∀ i ∈ List.range xs.length,
      aggregate .mean .float (.float x :: (xs.map .float).take (i + 1))
        = (do let s ← ((xs.take (i + 1)).foldl SumState.add (SumState.add {} x)).result
              scalarBinop .div (.float s) (.int (↑(1 + i + 1)))) := by
    intro i hi
    rw [← List.map_take, ← List.map_cons, hm _ (by simp)]
    have : (x :: xs.take (i + 1)).length = 1 + i + 1 := by
      simp [List.length_take]; have := List.mem_range.mp hi; omega
    simp only [exactSum, List.foldl_cons, this]
  have h0 : aggregate .mean .float [.float x]
      = (do let s ← (SumState.add {} x).result; scalarBinop .div (.float s) (.int 1)) := by
    have := hm [x] (by simp); simpa [exactSum] using this
  rw [List.map_cons, prefixReduce_cons, h0, List.length_map, mapM_congr_mem' _ hrest]
  simp (config := { decide := true }) only [aggregatePrefix, List.isEmpty_cons, Scalar.isAbsent]
  simp (config := { decide := true }) [List.takeWhile_map, Function.comp_def, fl_float, needsNumbers]
  rcases except_cases (SumState.add {} x).result with ⟨e, h⟩ | ⟨s, h⟩
  · simp [h]
  · rcases except_cases (scalarBinop .div (.float s) (.int 1)) with ⟨e, h₂⟩ | ⟨r, h₂⟩
    · simp [h, h₂]
    · simp only [h, h₂, pure_bind]
      rw [mean_running]
      · simp
      · intros; rfl

theorem scan_count_float (xs : List Float) :
    aggregatePrefix .count .float (xs.map .float) = prefixReduce .count .float (xs.map .float) := by
  cases xs with
  | nil => rfl
  | cons x xs =>
    have hr : prefixReduce .count .float ((x :: xs).map .float)
        = pure ((List.range (xs.length + 1)).map fun i => Scalar.int (↑i + 1)) := by
      unfold prefixReduce
      rw [mapM_congr_mem' (f := fun i => aggregate .count .float (((x :: xs).map Scalar.float).take (i + 1)))
        (g := fun i => pure (Scalar.int (↑i + 1)))]
      · simp [List.mapM_pure]
      · intro i hi
        rw [reduce_count_any _ _ (by intro y hy; obtain ⟨z, _, rfl⟩ := List.mem_map.mp (List.mem_of_mem_take hy); rfl)]
        have := List.mem_range.mp hi
        simp only [List.length_map, List.length_cons] at this
        simp only [List.length_take, List.length_map, List.length_cons]
        rw [show min (i + 1) (xs.length + 1) = i + 1 by omega]; simp
    rw [hr]
    simp (config := { decide := true }) [aggregatePrefix, Scalar.isAbsent, List.takeWhile_map, Function.comp_def]

/-- §6.2 on Floats, every final: the incremental scan of a lane of present
Floats gives each prefix's reduce, bit for bit (D30's oracle), with no fact
about Floats needed. The last prefix is the whole lane, so the scan's last
output is the reduce. -/
theorem float_scan_is_prefix_reduce (agg : Agg) (ha : IsFinal agg) (xs : List Float) :
    aggregatePrefix agg .float (xs.map .float) = prefixReduce agg .float (xs.map .float) := by
  cases xs with
  | nil => cases agg <;> rfl
  | cons x xs =>
    cases agg with
    | count => exact scan_count_float _
    | sum => exact scan_sum_float x xs
    | prod => exact scan_prod_float x xs
    | max => exact scan_extreme_float .max .max (Or.inl ⟨rfl, rfl⟩) x xs
    | min => exact scan_extreme_float .min .min (Or.inr ⟨rfl, rfl⟩) x xs
    | mean => exact scan_mean_float x xs
    | fold _ => exact absurd ha id

/-- §6.2 on every type but Int and Float: the scan kernel reduces each
prefix, by construction. -/
theorem scan_is_prefix_reduce_other (agg : Agg) (ha : IsFinal agg) (ty : ElemTy)
    (hty : ty ≠ .int ∧ ty ≠ .float) (xs : List Scalar) :
    aggregatePrefix agg ty xs = prefixReduce agg ty xs := by
  cases xs with
  | nil => cases agg <;> rfl
  | cons x xs =>
    have h : (!(ty == .int || ty == .float)) = true := by
      cases ty <;> first | rfl | simp_all
    cases agg with
    | fold _ => exact absurd ha id
    | _ => simp [aggregatePrefix, h, prefixReduce]

/-! ### §6.12 for Ints and Floats -/

/-- §6.12 for Ints and Floats: a mean is the sum divided by the count, on a
lane with an element and nothing absent. For Floats the sum is the exact sum
rounded once (D45.1), so no Float fact is used. -/
theorem mean_is_sum_div_count_num (ty : ElemTy) (hty : ty = .int ∨ ty = .float) (xs : List Scalar) (hne : xs ≠ [])
    (hpres : ∀ x ∈ xs, x.isAbsent = false) :
    aggregate .mean ty xs = (do
      let s ← aggregate .sum ty xs
      let c ← aggregate .count ty xs
      scalarBinop .div s c) := by
  have hany : xs.any Scalar.isAbsent = false := by
    rw [List.any_eq_false]; intro x hx; simp [hpres x hx]
  have hempty : xs.isEmpty = false := by cases xs <;> simp_all
  rcases hty with rfl | rfl <;>
    simp (config := { decide := true }) [aggregate, hany, hempty, needsNumbers, pure_bind]

end Garo.Proofs.FoldTypes
