import Garo.Proofs.DispatchTables

/-
Sorting a table by key, and §9.17.5's composition of stable sorts. A sort by
key, `샌 k t`, gathers t's rows at the key's grade (`Garo/Family/Order.lean`);
the grade is stable, by value and ties by position (`grade_is`,
`Garo/Proofs/Order.lean`). Here two sorts compose.

- `chained_sorted`, `lex2_unique`: a stable sort by key 1, then by key 2,
  orders rows by key 2, ties by key 1, ties by original position, and no
  other arrangement is in that order.
- `chained_grade`, `chained_sort_order`: the same, at the interpreter's
  `grade`. Sort by key 1, then sort the result by its key-2 column, and the
  rows land at the original positions ordered by (key 2, key 1, position),
  every row once, and that order is the only one.
- `gather_gather`, `pick_pick`: picking a table's rows at p, then at q, is
  picking them at q read through p. So two sorts are one gather at
  `chained_sort_order`'s positions.

NOTE: the comparisons are strict weak orders on the keys, so equal keys tie
and the earlier row stays first; any key type with such an order (every
element type but Float and Result, as `OrderedLane` records), ascending or
descending. The evaluator's term for `샌` is unfolded by reading, not proved:
it is the gather at the grade.
-/
namespace Garo.Proofs.TableSort

open Garo Garo.Core Garo.Proofs Garo.Proofs.Order Garo.Proofs.UnitFusion Garo.Proofs.Dispatch
  Garo.Proofs.DispatchTables

variable {α γ : Type}

/-- The order two stable sorts leave, a sort by key 1 then a sort by key 2:
by key 2, ties by key 1, ties by original position. Each element is its
original position with its two keys. -/
def Lex2 (lt1 : α → α → Bool) (lt2 : γ → γ → Bool) (x y : Nat × (α × γ)) : Prop :=
  lt2 y.2.2 x.2.2 = false ∧ (lt2 x.2.2 y.2.2 = false → lt1 y.2.1 x.2.1 = false ∧ (lt1 x.2.1 y.2.1 = false → x.1 < y.1))

theorem strictWeak_comp {β δ : Type} {lt : β → β → Bool} (w : StrictWeak lt) (f : δ → β) :
    StrictWeak fun a b => lt (f a) (f b) :=
  ⟨fun _ _ h => w.asymm _ _ h, fun _ _ _ h₁ h₂ => w.negTrans _ _ _ h₁ h₂⟩

/-- §9.17.5: a stable sort by key 1, then a stable sort by key 2, orders the
rows by key 2, ties by key 1, ties by their original position. The last sort
is the primary key. -/
theorem chained_sorted {lt1 : α → α → Bool} {lt2 : γ → γ → Bool} (w1 : StrictWeak lt1) (w2 : StrictWeak lt2)
    (l : List (Nat × (α × γ))) (hl : l.Pairwise fun a b => a.1 < b.1) :
    (sortL (fun a b => lt2 a.2.2 b.2.2) (sortL (fun a b => lt1 a.2.1 b.2.1) l)).Pairwise (Lex2 lt1 lt2) := by
  let S1 := sortL (fun a b => lt1 a.2.1 b.2.1) l
  have hS1 : S1.Pairwise (StaysStable fun p q : α × γ => lt1 p.1 q.1) :=
    sortL_stable (strictWeak_comp w1 Prod.fst) l hl
  -- Number S1 by position, sort that by key 2 with sortL_stable, and read back.
  have hN := sortL_stable (lt := fun x y : Nat × (α × γ) => lt2 x.2.2 y.2.2) (strictWeak_comp w2 fun x : Nat × (α × γ) => x.2.2)
    (numbered S1) (numbered_increasing S1)
  have hmap : (sortL (fun a b : Nat × (Nat × (α × γ)) => lt2 a.2.2.2 b.2.2.2) (numbered S1)).map (·.2)
      = sortL (fun a b => lt2 a.2.2 b.2.2) S1 := by
    rw [map_sortL (lt := fun a b : Nat × (α × γ) => lt2 a.2.2 b.2.2) (·.2) (numbered S1)]
    congr 1
    simp [numbered, List.map_snd_zip]
  show (sortL (fun a b => lt2 a.2.2 b.2.2) S1).Pairwise (Lex2 lt1 lt2)
  rw [← hmap, List.pairwise_map]
  refine hN.imp_of_mem fun {u v} hu hv huv => ?_
  have hu' := (sortL_perm _ _).subset hu
  have hv' := (sortL_perm _ _).subset hv
  obtain ⟨hu1, hu2⟩ := mem_numbered hu'
  obtain ⟨hv1, hv2⟩ := mem_numbered hv'
  refine ⟨huv.1, fun htie => ?_⟩
  have hpos := huv.2 htie
  have := List.pairwise_iff_getElem.mp hS1 u.1 v.1 hu1 hv1 hpos
  have eu : S1[u.1] = u.2 := by simpa [List.getElem?_eq_getElem hu1] using hu2
  have ev : S1[v.1] = v.2 := by simpa [List.getElem?_eq_getElem hv1] using hv2
  rw [eu, ev] at this
  exact this

/-- No two different arrangements are both in that order: it decides the
rows' order completely. -/
theorem lex2_unique {lt1 : α → α → Bool} {lt2 : γ → γ → Bool} {m₁ m₂ : List (Nat × (α × γ))}
    (h₁ : m₁.Pairwise (Lex2 lt1 lt2)) (h₂ : m₂.Pairwise (Lex2 lt1 lt2)) (p : List.Perm m₁ m₂) : m₁ = m₂ :=
  List.Perm.eq_of_pairwise (le := Lex2 lt1 lt2) (fun a b _ _ hab hba => by
    have x := (hab.2 hba.1).2 (hba.2 hab.1).1
    have y := (hba.2 hab.1).2 (hab.2 hba.1).1
    omega) h₁ h₂ p

/-- A table's rows, numbered, with their two keys. -/
abbrev rows2 (ks1 : List α) (ks2 : List γ) : List (Nat × (α × γ)) := numbered (ks1.zip ks2)

theorem rows2_fst [Inhabited α] [Inhabited γ] (ks1 : List α) (ks2 : List γ) (h : ks1.length = ks2.length) :
    (rows2 ks1 ks2).map (fun x => (x.1, x.2.1)) = numbered ks1 := by
  apply List.ext_getElem (by simp [h])
  intro i h1 h2
  simp [numbered]

theorem rows2_mem [Inhabited α] [Inhabited γ] (ks1 : List α) (ks2 : List γ) (h : ks1.length = ks2.length)
    (x : Nat × (α × γ)) (hx : x ∈ rows2 ks1 ks2) :
    x.1 < ks1.length ∧ x.2 = (ks1.getD x.1 default, ks2.getD x.1 default) := by
  obtain ⟨hi, he⟩ := mem_numbered hx
  have hi' : x.1 < ks1.length := by simp at hi; omega
  refine ⟨hi', ?_⟩
  have hi2 : x.1 < ks2.length := by omega
  simp [List.getElem?_zip_eq_some, List.getElem?_eq_getElem hi', List.getElem?_eq_getElem hi2] at he
  simp only [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem hi', List.getElem?_eq_getElem hi2, Option.getD_some]
  rw [he.1, he.2]

theorem numbered_map {β δ : Type} (l : List β) (f : β → δ) :
    numbered (l.map f) = (numbered l).map fun y => (y.1, f y.2) := by
  apply List.ext_getElem (by simp)
  intro i h1 h2
  simp [numbered]

/-- §9.17.5, at the interpreter's grade: sort a table by key 1, then sort the
result by key 2 (its key-2 column gathered at the first grade). The rows land
at the original positions the pure double sort gives. -/
theorem chained_grade [Inhabited α] [Inhabited γ] {b1 b2 : Before} {g1 : α → Scalar} {g2 : γ → Scalar}
    {lt1 : α → α → Bool} {lt2 : γ → γ → Bool}
    (hg1 : ∀ a, (g1 a).isAbsent = false) (hb1 : ∀ a b, b1 (g1 a) (g1 b) = pure (lt1 a b))
    (hg2 : ∀ a, (g2 a).isAbsent = false) (hb2 : ∀ a b, b2 (g2 a) (g2 b) = pure (lt2 a b))
    (ks1 : List α) (ks2 : List γ) (hlen : ks1.length = ks2.length) (p q : List Nat)
    (hp : grade b1 (ks1.map g1) = pure p)
    (hq : grade b2 ((p.map fun i => ks2.getD i default).map g2) = pure q) :
    (q.map fun j => p.getD j 0)
      = (sortL (fun a b => lt2 a.2.2 b.2.2) (sortL (fun a b => lt1 a.2.1 b.2.1) (rows2 ks1 ks2))).map (·.1) := by
  let S1 := sortL (fun a b : Nat × (α × γ) => lt1 a.2.1 b.2.1) (rows2 ks1 ks2)
  have hmem1 : ∀ x ∈ S1, x ∈ rows2 ks1 ks2 := fun x hx => (sortL_perm _ _).subset hx
  -- The first grade is S1's original positions.
  rw [grade_of hg1 hb1] at hp
  have hp' : p = S1.map (·.1) := by
    simp only [pure, Except.pure, Except.ok.injEq] at hp
    rw [← hp]
    have := map_sortL (lt := fun a b : Nat × α => lt1 a.2 b.2) (fun x : Nat × (α × γ) => (x.1, x.2.1)) (rows2 ks1 ks2)
    rw [rows2_fst ks1 ks2 hlen] at this
    show (sortL (fun a b : Nat × α => lt1 a.2 b.2) (numbered ks1)).map (·.1) = S1.map (·.1)
    rw [← this, List.map_map]
    rfl
  -- After the first sort, the key-2 column is S1's second keys.
  have hk2 : (p.map fun i => ks2.getD i default) = S1.map (·.2.2) := by
    rw [hp', List.map_map]
    apply List.map_congr_left
    intro x hx
    simp only [Function.comp_apply]
    rw [(rows2_mem ks1 ks2 hlen x (hmem1 x hx)).2]
  rw [hk2, grade_of hg2 hb2] at hq
  simp only [pure, Except.pure, Except.ok.injEq] at hq
  let S2' := sortL (fun a b : Nat × (Nat × (α × γ)) => lt2 a.2.2.2 b.2.2.2) (numbered S1)
  have hq' : q = S2'.map (·.1) := by
    rw [← hq]
    show (sortL (fun a b : Nat × γ => lt2 a.2 b.2) (numbered (S1.map (·.2.2)))).map (·.1) = S2'.map (·.1)
    rw [numbered_map]
    have := map_sortL (lt := fun a b : Nat × γ => lt2 a.2 b.2) (fun y : Nat × (Nat × (α × γ)) => (y.1, y.2.2.2)) (numbered S1)
    rw [← this, List.map_map]
    rfl
  have hmap : S2'.map (·.2) = sortL (fun a b => lt2 a.2.2 b.2.2) S1 := by
    rw [map_sortL (lt := fun a b : Nat × (α × γ) => lt2 a.2.2 b.2.2) (·.2) (numbered S1)]
    congr 1
    simp [numbered, List.map_snd_zip]
  rw [hq', show sortL (fun a b => lt2 a.2.2 b.2.2) (sortL (fun a b => lt1 a.2.1 b.2.1) (rows2 ks1 ks2))
      = sortL (fun a b => lt2 a.2.2 b.2.2) S1 from rfl, ← hmap, List.map_map, List.map_map]
  apply List.map_congr_left
  intro y hy
  obtain ⟨hy1, hy2⟩ := mem_numbered ((sortL_perm _ _).subset hy)
  simp only [Function.comp_apply]
  rw [hp', List.getD_eq_getElem?_getD, List.getElem?_map, hy2]
  rfl

/-- §9.17.5: sorting a table by key 1 and then by key 2 puts every original
row once, ordered by key 2, ties by key 1, ties by original position; and no
other order of the rows does. The last sort is the primary key. -/
theorem chained_sort_order [Inhabited α] [Inhabited γ] {b1 b2 : Before} {g1 : α → Scalar} {g2 : γ → Scalar}
    {lt1 : α → α → Bool} {lt2 : γ → γ → Bool}
    (hg1 : ∀ a, (g1 a).isAbsent = false) (hb1 : ∀ a b, b1 (g1 a) (g1 b) = pure (lt1 a b)) (w1 : StrictWeak lt1)
    (hg2 : ∀ a, (g2 a).isAbsent = false) (hb2 : ∀ a b, b2 (g2 a) (g2 b) = pure (lt2 a b)) (w2 : StrictWeak lt2)
    (ks1 : List α) (ks2 : List γ) (hlen : ks1.length = ks2.length) (p q : List Nat)
    (hp : grade b1 (ks1.map g1) = pure p)
    (hq : grade b2 ((p.map fun i => ks2.getD i default).map g2) = pure q) :
    let r := q.map fun j => p.getD j 0
    let row := fun i => (i, (ks1.getD i default, ks2.getD i default))
    List.Perm r (List.range ks1.length) ∧ r.Pairwise (fun i j => Lex2 lt1 lt2 (row i) (row j))
      ∧ ∀ r' : List Nat, List.Perm r' (List.range ks1.length) →
          r'.Pairwise (fun i j => Lex2 lt1 lt2 (row i) (row j)) → r' = r := by
  intro r row
  have hr := chained_grade hg1 hb1 hg2 hb2 ks1 ks2 hlen p q hp hq
  let S2 := sortL (fun a b : Nat × (α × γ) => lt2 a.2.2 b.2.2) (sortL (fun a b => lt1 a.2.1 b.2.1) (rows2 ks1 ks2))
  have hS2 : S2.Pairwise (Lex2 lt1 lt2) := chained_sorted w1 w2 _ (numbered_increasing _)
  have hperm : List.Perm S2 (rows2 ks1 ks2) := (sortL_perm _ _).trans (sortL_perm _ _)
  have hrow : ∀ x ∈ S2, row x.1 = x := fun x hx => by
    have := rows2_mem ks1 ks2 hlen x (hperm.subset hx)
    simp only [row]; rw [← this.2]
  have hS2r : S2 = r.map row := by
    show S2 = (q.map fun j => p.getD j 0).map row
    rw [hr, List.map_map]
    conv => lhs; rw [← List.map_id S2]
    apply List.map_congr_left
    intro x hx
    exact (hrow x hx).symm
  have hrange : (rows2 ks1 ks2).map (·.1) = List.range ks1.length := by
    simp [List.map_fst_zip, hlen]
  have hpr : List.Perm r (List.range ks1.length) := by
    have : r = S2.map (·.1) := by
      show (q.map fun j => p.getD j 0) = S2.map (·.1)
      exact hr
    rw [this, ← hrange]
    exact hperm.map _
  refine ⟨hpr, ?_, fun r' hr' hs' => ?_⟩
  · rw [hS2r, List.pairwise_map] at hS2; exact hS2
  · have hinj : ∀ (l : List Nat), (l.map row).map (·.1) = l := fun l => by simp [List.map_map, row, Function.comp_def]
    have := lex2_unique (m₁ := r'.map row) (m₂ := r.map row) (List.pairwise_map.mpr hs')
      (List.pairwise_map.mpr (by rw [hS2r, List.pairwise_map] at hS2; exact hS2)) ((hr'.trans hpr.symm).map row)
    rw [← hinj r', this, hinj]

/-- Gathering at p, then at q, is gathering at q read through p. -/
theorem gather_gather (v : Value) (p q : List Nat) (hq : ∀ j ∈ q, j < p.length)
    (hlen : ∀ i ∈ p, (v.item i).elems.length = prodNat (v.shape.drop 1)) :
    (v.gather p).gather q = v.gather (q.map fun j => p.getD j 0) := by
  have hit : ∀ j ∈ q, ((v.gather p).item j).elems = (v.item (p.getD j 0)).elems := by
    intro j hj
    rw [gather_item v p j (hq j hj) hlen, List.getD_eq_getElem?_getD, List.getElem?_eq_getElem (hq j hj),
      Option.getD_some]
  simp only [Value.gather, List.drop_succ_cons, List.drop_zero, List.length_map, Value.mk.injEq, true_and,
    and_true]
  rw [List.flatMap_map]
  exact flatMap_congr_mem _ _ _ hit

/-- A table's rows picked at p, then at q, are its rows picked at q read
through p, when every column's items have their cell's size. So a sort by key
1 and then by key 2 is one gather at `chained_sort_order`'s positions. -/
theorem pick_pick (t : Table) (p q : List Nat) (hq : ∀ j ∈ q, j < p.length)
    (hcols : ∀ c ∈ t.cols, ∀ i ∈ p, (c.2.item i).elems.length = prodNat (c.2.shape.drop 1)) :
    (t.pick (p.map some)).pick (q.map some) = t.pick ((q.map fun j => p.getD j 0).map some) := by
  rw [pick_some, pick_some, pick_some]
  simp only [List.map_map]
  congr 1
  apply List.map_congr_left
  intro c hc
  obtain ⟨n, v⟩ := c
  simp only [Function.comp_apply]
  rw [gather_gather v p q hq (hcols (n, v) hc)]

end Garo.Proofs.TableSort
