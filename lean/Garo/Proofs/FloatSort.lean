import Garo.Proofs.FloatOrder
import Garo.Proofs.TableSort

/-
§6.4's sort laws for Floats, bit for bit, and the grade's exact order
(`Garo/Core/Index.lean`, `Garo/Family/Order.lean`).

Floats are not an `OrderedLane`: Order.lean's lane laws use that no two
different values tie, and Float `<` ties 0.0 with -0.0. Stability fixes the
result anyway. Number the values by position and sort the pairs: the output
is in order by value and, among ties, by number (`sortL_staysBy`), and two
lists in that order that hold the same pairs are equal (`staysBy_unique`),
whatever ties there are. So for any strict weak order, ties allowed, a sort
is idempotent, absorbs an earlier sort that ties every two values it ties
(`sortL_absorbs_ties`), commutes with a filter (`sortL_filter_ties`), and
meets D48.1's 삭 x = 삿 (산 (삿 x)) (`sortL_reverse_ties`).

On a lane of Floats with no NaN that gives 산.산 = 산 (`float_sort_twice`),
삭.삭 = 삭 (`float_sort_desc_twice`), 산.삭 = 삭 (`float_sort_desc_absorbs`),
삭.산 = 산 (`float_sort_asc_absorbs`), a sort commuting with a filter
(`float_sort_filter`, `float_sort_desc_filter`), and D48.1
(`float_desc_is_reversed_asc`). Each sort gives a sorted permutation
(`float_sort_sorted`, `float_sort_desc_sorted`), and the grade lists the
positions by value, `==` values by position, and is the only list that does
(`float_grade_is`). `산 [0.0, -0.0, 0.0]` is `[0.0, -0.0, 0.0]`: the zeros
keep their order through every one of these.
-/
namespace Garo.Proofs.FloatSort

open Garo Garo.Core Garo.Proofs.Order Garo.Proofs.FloatOrder

local infixl:50 " ~ " => List.Perm

/-! ### Stable sorts where different values tie, for any strict weak order -/

section Ties

variable {α γ : Type}

/-- Pairs in order by their second part, ties ordered by r on their first:
b does not go before a, and if a does not go before b either, r a b. With r
as `<` on positions this is Order.lean's `StaysStable`. -/
def StaysBy (lt : α → α → Bool) (r : γ → γ → Prop) (a b : γ × α) : Prop :=
  lt b.2 a.2 = false ∧ (lt a.2 b.2 = false → r a.1 b.1)

theorem ins_staysBy {lt : α → α → Bool} {r : γ → γ → Prop} (w : StrictWeak lt) (x : γ × α) :
    ∀ l : List (γ × α), l.Pairwise (StaysBy lt r) →
      (∀ y ∈ l, lt x.2 y.2 = false → lt y.2 x.2 = false → r y.1 x.1) →
      (ins (fun a b => lt a.2 b.2) x l).Pairwise (StaysBy lt r)
  | [], _, _ => by simp [ins]
  | y :: ys, h, hx => by
    have hy := List.pairwise_cons.mp h
    unfold ins
    split
    · rename_i hxy
      refine List.pairwise_cons.mpr ⟨?_, h⟩
      have hyx : lt y.2 x.2 = false := w.asymm _ _ hxy
      intro z hz
      rcases List.mem_cons.mp hz with rfl | hz
      · exact ⟨hyx, fun h' => by simp [h'] at hxy⟩
      · have hzy := (hy.1 z hz).1
        refine ⟨w.negTrans _ _ _ hyx hzy, fun hxz => ?_⟩
        have := w.negTrans _ _ _ hzy hxz
        simp [this] at hxy
    · rename_i hxy
      have hxy : lt x.2 y.2 = false := by simpa using hxy
      refine List.pairwise_cons.mpr
        ⟨?_, ins_staysBy w x ys hy.2 fun z hz => hx z (List.mem_cons_of_mem _ hz)⟩
      intro z hz
      rcases List.mem_cons.mp ((ins_perm _ x ys).subset hz) with rfl | hz
      · exact ⟨hxy, fun hyx => hx _ List.mem_cons_self hxy hyx⟩
      · exact hy.1 z hz

/-- Stability, for any order on the numbers: sorting pairs whose ties come
in r's order leaves the ties in r's order. -/
theorem sortL_staysBy {lt : α → α → Bool} {r : γ → γ → Prop} (w : StrictWeak lt) (l : List (γ × α))
    (hl : l.Pairwise fun a b => lt a.2 b.2 = false → lt b.2 a.2 = false → r a.1 b.1) :
    (sortL (fun a b => lt a.2 b.2) l).Pairwise (StaysBy lt r) := by
  suffices ∀ acc : List (γ × α), acc.Pairwise (StaysBy lt r) →
      (∀ y ∈ acc, ∀ x ∈ l, lt x.2 y.2 = false → lt y.2 x.2 = false → r y.1 x.1) →
      (l.foldl (fun s x => ins (fun a b => lt a.2 b.2) x s) acc).Pairwise (StaysBy lt r) from
    this [] List.Pairwise.nil (by simp)
  induction l with
  | nil => intro acc h _; exact h
  | cons x xs ih =>
    intro acc h hacc
    have hx := List.pairwise_cons.mp hl
    refine ih hx.2 _ (ins_staysBy w x acc h fun y hy => hacc y hy x List.mem_cons_self) ?_
    intro y hy z hz
    rcases List.mem_cons.mp ((ins_perm _ x acc).subset hy) with rfl | hy
    · exact fun h₁ h₂ => hx.1 z hz h₂ h₁
    · exact hacc y hy z (List.mem_cons_of_mem _ hz)

/-- Two lists in order by value, ties by an asymmetric r, that are
permutations of each other are equal. No value need be unique. -/
theorem staysBy_unique {lt : α → α → Bool} {r : γ → γ → Prop} (hr : ∀ i j, r i j → r j i → False)
    {l₁ l₂ : List (γ × α)} (h₁ : l₁.Pairwise (StaysBy lt r)) (h₂ : l₂.Pairwise (StaysBy lt r))
    (p : l₁ ~ l₂) : l₁ = l₂ :=
  List.Perm.eq_of_pairwise (fun _ _ _ _ hab hba => (hr _ _ (hab.2 hba.1) (hba.2 hab.1)).elim) h₁ h₂ p

theorem numbered_snd (l : List α) : (numbered l).map (·.2) = l := List.map_snd_zip (by simp)

/-- Sorting values is sorting pairs by their values, then reading the values. -/
theorem sortL_snd (lt : α → α → Bool) (P : List (γ × α)) :
    sortL lt (P.map (·.2)) = (sortL (fun a b => lt a.2 b.2) P).map (·.2) :=
  (map_sortL (lt := lt) (fun p : γ × α => p.2) P).symm

theorem numbered_ties (lt : α → α → Bool) (l : List α) :
    (numbered l).Pairwise fun a b => lt a.2 b.2 = false → lt b.2 a.2 = false → a.1 < b.1 :=
  (numbered_increasing l).imp fun h _ _ => h

/-- A sort absorbs an earlier sort that ties every two values it ties: those
two kept their order through the earlier sort, and this one keeps it.
`lt'` = `lt` is idempotence; a flipped `lt` ties the same values. -/
theorem sortL_absorbs_ties {lt lt' : α → α → Bool} (w : StrictWeak lt) (w' : StrictWeak lt')
    (ht : ∀ a b, lt a b = false → lt b a = false → lt' a b = false) (l : List α) :
    sortL lt (sortL lt' l) = sortL lt l := by
  rw [← numbered_snd l, sortL_snd lt', sortL_snd lt, sortL_snd lt]
  congr 1
  apply staysBy_unique (r := (· < ·)) (fun i j h₁ h₂ => by omega)
  · apply sortL_staysBy w
    refine (sortL_staysBy (r := (· < ·)) w' _ (numbered_ties lt' l)).imp ?_
    intro a b hab h₁ h₂; exact hab.2 (ht _ _ h₁ h₂)
  · exact sortL_staysBy w _ (numbered_ties lt l)
  · exact (sortL_perm _ _).trans ((sortL_perm _ _).trans (sortL_perm _ _).symm)

theorem sortL_idempotent_ties {lt : α → α → Bool} (w : StrictWeak lt) (l : List α) :
    sortL lt (sortL lt l) = sortL lt l :=
  sortL_absorbs_ties w w (fun _ _ h _ => h) l

/-- A stable sort commutes with a filter, ties and all. -/
theorem sortL_filter_ties {lt : α → α → Bool} (w : StrictWeak lt) (p : α → Bool) (l : List α) :
    sortL lt (l.filter p) = (sortL lt l).filter p := by
  rw [← numbered_snd l, List.filter_map, sortL_snd lt, sortL_snd lt, List.filter_map]
  congr 1
  apply staysBy_unique (r := (· < ·)) (fun i j h₁ h₂ => by omega)
  · exact sortL_staysBy w _ ((numbered_ties lt l).filter _)
  · exact (sortL_staysBy w _ (numbered_ties lt l)).filter _
  · exact (sortL_perm _ _).trans ((sortL_perm _ _).filter _).symm

/-- D48.1 with ties: sorting a reversed list and reversing the result is the
flipped sort. Ties come out reversed twice, so in their original order. -/
theorem sortL_reverse_ties {lt : α → α → Bool} (w : StrictWeak lt) (l : List α) :
    (sortL lt l.reverse).reverse = sortL (fun a b => lt b a) l := by
  rw [← numbered_snd l, ← List.map_reverse, sortL_snd lt, ← List.map_reverse, sortL_snd (fun a b => lt b a)]
  congr 1
  apply staysBy_unique (lt := fun a b => lt b a) (r := (· < ·)) (fun i j h₁ h₂ => by omega)
  · rw [List.pairwise_reverse]
    refine (sortL_staysBy (r := fun i j => j < i) w _ ?_).imp fun h => h
    rw [List.pairwise_reverse]
    exact (numbered_increasing l).imp fun h _ _ => h
  · exact sortL_staysBy w.flip _ (numbered_ties (fun a b => lt b a) l)
  · exact (List.reverse_perm _).trans ((sortL_perm _ _).trans ((List.reverse_perm _).trans (sortL_perm _ _).symm))

/-- The grade where values tie: every position once, by value, and of two
positions whose values tie, the earlier first; and no other list of
positions is in that order. -/
theorem grade_ties [Inhabited α] {before : Before} {g : α → Scalar} {lt : α → α → Bool} (w : StrictWeak lt)
    (hg : ∀ a, (g a).isAbsent = false) (h : ∀ a b, before (g a) (g b) = pure (lt a b))
    (vs : List α) (gs : List Nat) :
    grade before (vs.map g) = pure gs ↔
      gs ~ List.range vs.length ∧ gs.Pairwise fun i j =>
        lt (vs.getD j default) (vs.getD i default) = false ∧
          (lt (vs.getD i default) (vs.getD j default) = false → i < j) := by
  rw [grade_of hg h]
  have hval : ∀ a ∈ sortedPairs lt vs, vs.getD a.1 default = a.2 := by
    intro a ha
    have := (mem_numbered ((sortL_perm _ _).subset ha)).2
    simp [List.getD_eq_getElem?_getD, this]
  have hperm : (sortedPairs lt vs).map (·.1) ~ List.range vs.length := by
    have := (sortL_perm (fun a b : Nat × α => lt a.2 b.2) (numbered vs)).map (·.1)
    rwa [List.map_fst_zip (by simp)] at this
  have hsorted : ((sortedPairs lt vs).map (·.1)).Pairwise fun i j =>
      lt (vs.getD j default) (vs.getD i default) = false ∧
        (lt (vs.getD i default) (vs.getD j default) = false → i < j) := by
    rw [List.pairwise_map]
    refine (sortL_stable w (numbered vs) (numbered_increasing vs)).imp_of_mem ?_
    intro a b ha hb hab
    simp only [hval a ha, hval b hb]
    exact hab
  constructor
  · intro h
    cases h
    exact ⟨hperm, hsorted⟩
  · intro ⟨hg, hgs⟩
    have : (sortedPairs lt vs).map (·.1) = gs :=
      List.Perm.eq_of_pairwise (fun a b _ _ hab hba => by have := hab.2 hba.1; have := hba.2 hab.1; omega)
        hsorted hgs (hperm.trans hg.symm)
    rw [this]

end Ties

/-! ### Floats, sorted -/

theorem nfloat_sort_asc (vs : List NFloat) :
    sortVec (comparing .lt) (Value.vector .float (vs.map nf))
      = pure (Value.vector .float ((sortL fltN vs).map nf)) :=
  sortVec_of .float (fun _ => rfl) (fun _ _ => rfl) vs

theorem nfloat_sort_desc (vs : List NFloat) :
    sortVec (comparing .gt) (Value.vector .float (vs.map nf))
      = pure (Value.vector .float ((sortL (fun a b => fltN b a) vs).map nf)) :=
  sortVec_of .float (fun _ => rfl) (fun a b => comparing_gt_float a.2 b.2) vs

/-- What 산 computes on any lane of Floats: the stable insertion sort under
Float `<`. -/
theorem float_sort_asc (xs : List Float) :
    sortVec (comparing .lt) (floatVec xs) = pure (floatVec (sortL (fun a b => decide (a < b)) xs)) :=
  sortVec_of .float (fun _ => rfl) (fun _ _ => rfl) xs

/-- What 삭 computes on a lane of Floats with no NaN: the stable insertion
sort under Float `<` flipped. -/
theorem float_sort_desc {xs : List Float} (h : ∀ x ∈ xs, x.isNaN = false) :
    sortVec (comparing .gt) (floatVec xs) = pure (floatVec (sortL (fun a b => decide (b < a)) xs)) := by
  obtain ⟨vs, rfl⟩ := nfloats_of h
  rw [floatVec_nf, nfloat_sort_desc, ← floatVec_nf]
  exact congrArg (pure ∘ floatVec) (map_sortL (lt := fun a b : Float => decide (b < a)) (fun v : NFloat => v.1) vs)

/-- 산 gives a permutation of the lane, ascending: no element is below one
before it. -/
theorem float_sort_sorted {xs : List Float} (h : ∀ x ∈ xs, x.isNaN = false) :
    ∃ ys, sortVec (comparing .lt) (floatVec xs) = pure (floatVec ys) ∧ ys ~ xs ∧ ys.Pairwise fun a b => ¬ b < a := by
  obtain ⟨vs, rfl⟩ := nfloats_of h
  refine ⟨(sortL fltN vs).map (·.1), by rw [floatVec_nf, nfloat_sort_asc, floatVec_nf], (sortL_perm _ _).map _, ?_⟩
  rw [List.pairwise_map]
  exact (sortL_sorted fltN_strictWeak vs).imp fun hab => by simpa [Stays, fltN] using hab

/-- 삭 gives a permutation of the lane, descending: no element is above one
before it. -/
theorem float_sort_desc_sorted {xs : List Float} (h : ∀ x ∈ xs, x.isNaN = false) :
    ∃ ys, sortVec (comparing .gt) (floatVec xs) = pure (floatVec ys) ∧ ys ~ xs ∧ ys.Pairwise fun a b => ¬ a < b := by
  obtain ⟨vs, rfl⟩ := nfloats_of h
  refine ⟨(sortL (fun a b => fltN b a) vs).map (·.1), by rw [floatVec_nf, nfloat_sort_desc, floatVec_nf],
    (sortL_perm _ _).map _, ?_⟩
  rw [List.pairwise_map]
  exact (sortL_sorted fltN_flip_strictWeak vs).imp fun hab => by simpa [Stays, fltN] using hab

/-! ### §6.4 on Floats, bit for bit -/

/-- 산.산 = 산 on Floats. -/
theorem float_sort_twice {xs : List Float} (h : ∀ x ∈ xs, x.isNaN = false) :
    (sortVec (comparing .lt) (floatVec xs) >>= sortVec (comparing .lt)) = sortVec (comparing .lt) (floatVec xs) := by
  obtain ⟨vs, rfl⟩ := nfloats_of h
  rw [floatVec_nf, nfloat_sort_asc, pure_bind, nfloat_sort_asc, sortL_idempotent_ties fltN_strictWeak]

/-- 삭.삭 = 삭 on Floats. -/
theorem float_sort_desc_twice {xs : List Float} (h : ∀ x ∈ xs, x.isNaN = false) :
    (sortVec (comparing .gt) (floatVec xs) >>= sortVec (comparing .gt)) = sortVec (comparing .gt) (floatVec xs) := by
  obtain ⟨vs, rfl⟩ := nfloats_of h
  rw [floatVec_nf, nfloat_sort_desc, pure_bind, nfloat_sort_desc, sortL_idempotent_ties fltN_flip_strictWeak]

/-- 산.삭 = 삭 on Floats: ascending, then descending, is descending. The
zeros' order survives both sorts, because both are stable and tie the same
values. -/
theorem float_sort_desc_absorbs {xs : List Float} (h : ∀ x ∈ xs, x.isNaN = false) :
    (sortVec (comparing .lt) (floatVec xs) >>= sortVec (comparing .gt)) = sortVec (comparing .gt) (floatVec xs) := by
  obtain ⟨vs, rfl⟩ := nfloats_of h
  rw [floatVec_nf, nfloat_sort_asc, pure_bind, nfloat_sort_desc, nfloat_sort_desc,
    sortL_absorbs_ties fltN_flip_strictWeak fltN_strictWeak (fun _ _ _ h => h)]

/-- 삭.산 = 산 on Floats: descending, then ascending, is ascending. -/
theorem float_sort_asc_absorbs {xs : List Float} (h : ∀ x ∈ xs, x.isNaN = false) :
    (sortVec (comparing .gt) (floatVec xs) >>= sortVec (comparing .lt)) = sortVec (comparing .lt) (floatVec xs) := by
  obtain ⟨vs, rfl⟩ := nfloats_of h
  rw [floatVec_nf, nfloat_sort_desc, pure_bind, nfloat_sort_asc, nfloat_sort_asc,
    sortL_absorbs_ties fltN_strictWeak fltN_flip_strictWeak (fun _ _ _ h => h)]

/-- 산 (P니 data) = P니 (산 data) on Floats: a sort commutes with a filter. -/
theorem float_sort_filter (p : Scalar → Bool) {xs : List Float} (h : ∀ x ∈ xs, x.isNaN = false) :
    (filterVec p (floatVec xs) >>= sortVec (comparing .lt))
      = (sortVec (comparing .lt) (floatVec xs) >>= filterVec p) := by
  obtain ⟨vs, rfl⟩ := nfloats_of h
  rw [floatVec_nf, filterVec_of, pure_bind, nfloat_sort_asc, nfloat_sort_asc, pure_bind, filterVec_of,
    sortL_filter_ties fltN_strictWeak]

/-- The same for 삭. -/
theorem float_sort_desc_filter (p : Scalar → Bool) {xs : List Float} (h : ∀ x ∈ xs, x.isNaN = false) :
    (filterVec p (floatVec xs) >>= sortVec (comparing .gt))
      = (sortVec (comparing .gt) (floatVec xs) >>= filterVec p) := by
  obtain ⟨vs, rfl⟩ := nfloats_of h
  rw [floatVec_nf, filterVec_of, pure_bind, nfloat_sort_desc, nfloat_sort_desc, pure_bind, filterVec_of,
    sortL_filter_ties fltN_flip_strictWeak]

/-- D48.1 on Floats, 삭 x = 삿 (산 (삿 x)): descending is the ascending sort
of the lane read backwards, read backwards. With ties this is stability: of
0.0 and -0.0, both sides keep the lane's order. -/
theorem float_desc_is_reversed_asc {xs : List Float} (h : ∀ x ∈ xs, x.isNaN = false) :
    (reverseVec (floatVec xs) >>= sortVec (comparing .lt) >>= reverseVec) = sortVec (comparing .gt) (floatVec xs) := by
  obtain ⟨vs, rfl⟩ := nfloats_of h
  rw [floatVec_nf, reverseVec_vector, pure_bind, ← List.map_reverse, nfloat_sort_asc, pure_bind, reverseVec_vector,
    nfloat_sort_desc, ← List.map_reverse, sortL_reverse_ties fltN_strictWeak]

/-- 샂 on Floats, exactly (D48.1): the grade lists every position once, by
value, and positions whose values are `==` (equal, or 0.0 and -0.0) by
position; and no other list of positions does. -/
theorem float_grade_is {xs : List Float} (h : ∀ x ∈ xs, x.isNaN = false) (gs : List Nat) :
    grade (comparing .lt) (xs.map .float) = pure gs ↔
      gs ~ List.range xs.length ∧ gs.Pairwise fun i j =>
        ¬ xs.getD j 0.0 < xs.getD i 0.0 ∧ ((xs.getD i 0.0 == xs.getD j 0.0) = true → i < j) := by
  obtain ⟨vs, rfl⟩ := nfloats_of h
  have hg : (vs.map (·.1)).map Scalar.float = vs.map nf := by simp
  have hd : ∀ i, (vs.map (·.1)).getD i 0.0 = (vs.getD i default).1 := fun i => by
    simp only [List.getD_eq_getElem?_getD, List.getElem?_map]
    cases vs[i]? <;> rfl
  have hrel : ∀ i j, (fltN (vs.getD j default) (vs.getD i default) = false ∧
        (fltN (vs.getD i default) (vs.getD j default) = false → i < j)) ↔
      (¬ (vs.map (·.1)).getD j 0.0 < (vs.map (·.1)).getD i 0.0 ∧
        (((vs.map (·.1)).getD i 0.0 == (vs.map (·.1)).getD j 0.0) = true → i < j)) := by
    intro i j
    rw [hd, hd]
    generalize vs.getD i default = a
    generalize vs.getD j default = b
    simp only [fltN, decide_eq_false_iff_not]
    constructor
    · intro ⟨h₁, h₂⟩; exact ⟨h₁, fun e => h₂ ((float_beq_iff_tie a.2 b.2).mp e).1⟩
    · intro ⟨h₁, h₂⟩; exact ⟨h₁, fun h₃ => h₂ (float_trichotomy a.2 b.2 h₃ h₁)⟩
  rw [hg, grade_ties fltN_strictWeak (fun _ => rfl) (fun _ _ => rfl) vs gs, List.length_map]
  constructor
  · intro ⟨hp, hs⟩; exact ⟨hp, hs.imp fun {i j} => (hrel i j).mp⟩
  · intro ⟨hp, hs⟩; exact ⟨hp, hs.imp fun {i j} => (hrel i j).mpr⟩

/-! ### Sorting a table by Float keys (§9.17.5, D94)

D94's composed key sorts hold for any key type with a strict weak order, and
Float `<` is one on Floats with no NaN, ties at the zeros included. So two
sorts by Float keys compose too: the last sort is the primary key, ties go to
the first key, then to the original position, and that order is the only
one. -/

theorem float_keys_sort_order (ks1 ks2 : List NFloat) (hlen : ks1.length = ks2.length) (p q : List Nat)
    (hp : grade (comparing .lt) (ks1.map nf) = pure p)
    (hq : grade (comparing .lt) ((p.map fun i => ks2.getD i default).map nf) = pure q) :
    let r := q.map fun j => p.getD j 0
    let row := fun i => (i, (ks1.getD i default, ks2.getD i default))
    List.Perm r (List.range ks1.length) ∧ r.Pairwise (fun i j => Garo.Proofs.TableSort.Lex2 fltN fltN (row i) (row j))
      ∧ ∀ r' : List Nat, List.Perm r' (List.range ks1.length) →
          r'.Pairwise (fun i j => Garo.Proofs.TableSort.Lex2 fltN fltN (row i) (row j)) → r' = r :=
  Garo.Proofs.TableSort.chained_sort_order (fun _ => rfl) (fun a b => comparing_lt_float a.1 b.1) fltN_strictWeak
    (fun _ => rfl) (fun a b => comparing_lt_float a.1 b.1) fltN_strictWeak ks1 ks2 hlen p q hp hq

end Garo.Proofs.FloatSort
