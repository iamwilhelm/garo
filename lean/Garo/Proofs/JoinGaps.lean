import Garo.Proofs.JoinRows

/-
The join laws D79 left open (D96): a key with a name on each side (D66), the
anti join (잿), the index pairs (쟂) and the predicate join (`F재`).

- `pair_key_rename`: `잼 (ka, kb) A B` is the one-name join after B's key is
  renamed ka, for every policy, when B's key is a key column and B has no
  other column named ka (a type error otherwise, D57.2). So every law about
  one-name joins (`Garo/Proofs/Join.lean`, `Garo/Proofs/JoinRows.lean`)
  holds for a pair of names.
- `anti_is`: `잿` keeps A's rows whose key is in no B row, with all of A's
  columns, in A's order. `anti_anti`: `(A 잿 B) 잿 C` is A's anti join
  against B's and C's keys together. `antiRows_self`: `A 잿 A` is empty.
  `antiRows_anti`: `A 잿 (A 잿 B)` keeps A's rows that have a match in B,
  the semi join. `semi_anti_perm`: those two sets of rows are all of A's.
- `pairs_is`: `쟂` gives the inner join's pairs of rows, A's positions and
  B's, in the order the inner join reads them.
- `thetaPairs_is`: `F재` keeps the pairs F gives true for, left-major.
  `theta_keys_equi`: on key equality those are the inner join's pairs, in
  its order. `theta_true_cross`: on `true`, the cross join's.

NOTE: the conditions are D79's: keys of one type whose `=` is equality
(`KeyLane`). The predicate join's F is taken as given: the theorems assume
what F returns on each pair of rows, since the evaluator that runs F is a
`partial def`. `thetaPairs` (`Garo/Core/Data.lean`) is the evaluator's loop,
moved into a function so it can be reasoned about.
-/
namespace Garo.Proofs.JoinGaps

open Garo Garo.Core Garo.Proofs Garo.Proofs.Order Garo.Proofs.Fusion Garo.Proofs.Join Garo.Proofs.JoinRows


/-- B with every column named `old` renamed `new`. -/
def renameCol (t : Table) (old new : String) : Table :=
  { cols := t.cols.map fun nc => (if nc.1 == old then new else nc.1, nc.2) }

theorem rename_lookup (cols : List (String × Value)) (kb ka : String) (h : ka ∉ cols.map (·.1)) :
    (cols.map fun nc => (if nc.1 == kb then ka else nc.1, nc.2)).lookup ka = cols.lookup kb := by
  induction cols with
  | nil => rfl
  | cons c cs ih =>
    obtain ⟨n, v⟩ := c
    simp only [List.map_cons, List.mem_cons, not_or] at h
    by_cases hn : n = kb
    · subst hn; simp [List.lookup]
    · have h1 : (n == kb) = false := by simpa using hn
      have h2 : (ka == n) = false := by simpa using h.1
      have h3 : (kb == n) = false := by simpa using Ne.symm hn
      simp only [List.map_cons, h1, Bool.false_eq_true, ↓reduceIte, List.lookup, h2, h3]
      exact ih h.2

theorem rename_filter (cols : List (String × Value)) (kb ka : String) (h : ka ∉ cols.map (·.1)) :
    (cols.map fun nc => (if nc.1 == kb then ka else nc.1, nc.2)).filter (·.1 != ka) = cols.filter (·.1 != kb) := by
  induction cols with
  | nil => rfl
  | cons c cs ih =>
    obtain ⟨n, v⟩ := c
    simp only [List.map_cons, List.mem_cons, not_or] at h
    by_cases hn : n = kb
    · subst hn
      simp only [List.map_cons, beq_self_eq_true, ↓reduceIte, List.filter_cons, bne_self_eq_false,
        Bool.false_eq_true]
      exact ih h.2
    · have h1 : (n == kb) = false := by simpa using hn
      simp only [List.map_cons, h1, Bool.false_eq_true, ↓reduceIte, List.filter_cons, bne_iff_ne, ne_eq,
        Ne.symm h.1, not_false_eq_true, hn, ih h.2]

theorem rename_self (t : Table) (k : String) : renameCol t k k = t := by
  obtain ⟨cols⟩ := t
  simp only [renameCol, Table.mk.injEq]
  conv => rhs; rw [← List.map_id cols]
  apply List.map_congr_left
  intro nc _
  obtain ⟨n, v⟩ := nc
  by_cases h : n = k
  · subst h; simp
  · simp [h]

/-- A key column's checks read only the column, not its name: a column that
passes under one name passes under another. -/
theorem keyColumn_same (s t : Table) (ks kt : String) (c : Value) (hl : t.cols.lookup kt = s.cols.lookup ks)
    (hs : keyColumn s ks = pure c) : keyColumn t kt = pure c := by
  unfold keyColumn at hs ⊢
  rw [hl]
  cases hc : s.cols.lookup ks with
  | none => rw [hc] at hs; cases hs
  | some c' =>
    rw [hc] at hs
    simp only at hs ⊢
    by_cases ha : c'.elems.any Scalar.isAbsent = true
    · simp only [ha, ↓reduceIte] at hs; cases hs
    · by_cases hr : (c'.rank != 1) = true
      · simp only [ha, hr, ↓reduceIte, Bool.false_eq_true] at hs; cases hs
      · simp only [ha, hr, ↓reduceIte, Bool.false_eq_true] at hs ⊢
        exact hs

/-- A pair of key names (D66) is a join on one name after renaming B's key
to A's: every policy, whenever B's key is a key column and B has no other
column of A's key's name. -/
theorem pair_key_rename (policy : JoinPolicy) (ka kb : String) (A B : Table) (c : Value)
    (hB : keyColumn B kb = pure c) (h : ka = kb ∨ ka ∉ B.cols.map (·.1)) :
    joinOnKey policy ka kb A B = joinOnKey policy ka ka A (renameCol B kb ka) := by
  rcases h with rfl | h
  · rw [rename_self]
  have hkc : keyColumn (renameCol B kb ka) ka = keyColumn B kb := by
    rw [hB]
    exact keyColumn_same B _ kb ka c (rename_lookup _ _ _ h) hB
  have hf : ((renameCol B kb ka).cols.filter (·.1 != ka)) = B.cols.filter (·.1 != kb) :=
    rename_filter _ _ _ h
  unfold joinOnKey
  rw [hkc]
  simp only [hf]

/-! ### The anti join -/

variable {α : Type}

/-- A's rows whose key is nowhere among B's keys, in A's order. -/
def antiRows [DecidableEq α] [Inhabited α] (as bs : List α) : List Nat :=
  (List.range as.length).filter fun i => decide (as.getD i default ∉ bs)

/-- A's rows whose key is among B's keys, in A's order. -/
def semiRows [DecidableEq α] [Inhabited α] (as bs : List α) : List Nat :=
  (List.range as.length).filter fun i => decide (as.getD i default ∈ bs)

theorem matchesOf_isEmpty [DecidableEq α] [Inhabited α] (as bs : List α) (i : Nat) (hi : i < as.length) :
    (matchesOf as bs i).isEmpty = decide (as.getD i default ∉ bs) := by
  unfold matchesOf
  rw [getElem?_getD as i hi]
  cases h : decide (as.getD i default ∉ bs) with
  | true =>
    have hn : as.getD i default ∉ bs := of_decide_eq_true h
    rw [List.isEmpty_iff, List.filter_eq_nil_iff]
    intro j hj hd
    have hj := List.mem_range.mp hj
    rw [List.getElem?_eq_getElem hj] at hd
    simp only [decide_eq_true_eq, Option.some.injEq] at hd
    exact hn (hd ▸ List.getElem_mem hj)
  | false =>
    have hm : as.getD i default ∈ bs := by simpa using h
    obtain ⟨j, hj, he⟩ := List.mem_iff_getElem.mp hm
    rw [Bool.eq_false_iff]
    intro hE
    rw [List.isEmpty_iff, List.filter_eq_nil_iff] at hE
    exact hE j (List.mem_range.mpr hj) (by rw [List.getElem?_eq_getElem hj, he]; simp)

/-- The anti join, 잿: A's rows whose key matches nothing in B, all of A's
columns, in A's order. The key may have a name on each side (D66). -/
theorem anti_is [DecidableEq α] [Inhabited α] (L : KeyLane α) (ka kb : String) (A B : Table) (as bs : List α)
    (hA : A.cols.lookup ka = some (keyVec L as)) (hB : B.cols.lookup kb = some (keyVec L bs)) :
    joinOnKey .anti ka kb A B = pure (.table (A.pick ((antiRows as bs).map some))) := by
  unfold joinOnKey
  rw [keyColumn_lane L A ka as hA, pure_bind, keyColumn_lane L B kb bs hB, pure_bind]
  simp only [keyVec, Value.vector]
  rw [joinPairs_lane L .anti as bs, pure_bind, anti_pairs_eq]
  simp only [unmatchedA, List.map_map, Function.comp_def, antiRows]
  congr 4
  apply List.filter_congr
  intro i hi
  exact matchesOf_isEmpty as bs i (List.mem_range.mp hi)

theorem lookup_pick (t : Table) (k : String) (c : Value) (ps : List (Option Nat)) (h : t.cols.lookup k = some c) :
    (t.pick ps).cols.lookup k = some (colPick c ps) := by
  rw [table_pick]
  obtain ⟨cols⟩ := t
  simp only at h ⊢
  induction cols with
  | nil => simp at h
  | cons nc cs ih =>
    obtain ⟨n, v⟩ := nc
    by_cases hn : k = n
    · subst hn; simp [List.lookup] at h ⊢; rw [h]
    · have hb : (k == n) = false := by simpa using hn
      simp only [List.lookup, hb, List.map_cons] at h ⊢
      exact ih h

theorem colPick_keyVec [DecidableEq α] [Inhabited α] (L : KeyLane α) (as : List α) (ps : List Nat)
    (hps : ∀ p ∈ ps, p < as.length) :
    colPick (keyVec L as) (ps.map some) = keyVec L (ps.map fun p => as.getD p default) := by
  rw [colPick_some]
  simp only [keyVec, Value.vector, List.length_map, List.drop_succ_cons, List.drop_zero, Value.mk.injEq,
    true_and, and_true, List.map_map]
  induction ps with
  | nil => rfl
  | cons p ps ih =>
    have hp := hps p List.mem_cons_self
    rw [List.flatMap_cons, List.map_cons, ih (fun q hq => hps q (List.mem_cons_of_mem _ hq))]
    simp only [Value.item, List.drop_one, List.tail_cons, prodNat, Function.comp_apply]
    rw [List.drop_eq_getElem_cons (by simpa using hp)]
    simp [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem hp]

/-- Two anti joins are one, against both tables' keys: `(A 잿 B) 잿 C` keeps
A's rows whose key is in neither. -/
theorem anti_anti [DecidableEq α] [Inhabited α] (L : KeyLane α) (ka kc : String) (A C : Table) (as bs cs : List α)
    (hA : A.cols.lookup ka = some (keyVec L as)) (hC : C.cols.lookup kc = some (keyVec L cs))
    (hwf : ∀ nc ∈ A.cols, ColWF as.length nc.2) :
    joinOnKey .anti ka kc (A.pick ((antiRows as bs).map some)) C
      = pure (.table (A.pick ((antiRows as (bs ++ cs)).map some))) := by
  have hP : ∀ p ∈ antiRows as bs, p < as.length := by
    intro p hp; simp only [antiRows, List.mem_filter, List.mem_range] at hp; exact hp.1
  have hA1 : (A.pick ((antiRows as bs).map some)).cols.lookup ka
      = some (keyVec L ((antiRows as bs).map fun p => as.getD p default)) := by
    rw [lookup_pick A ka _ _ hA, colPick_keyVec L as _ hP]
  rw [anti_is L ka kc _ C _ cs hA1 hC]
  congr 2
  have hQ : ∀ q ∈ antiRows ((antiRows as bs).map fun p => as.getD p default) cs, q < (antiRows as bs).length := by
    intro q hq; simp only [antiRows, List.mem_filter, List.mem_range, List.length_map] at hq; exact hq.1
  rw [pick_pick A as.length hwf _ _ hP hQ]
  congr 2
  -- The second join's rows, read through the first's, are the rows whose key
  -- is in neither table.
  have h1 : antiRows ((antiRows as bs).map fun p => as.getD p default) cs
      = (List.range (antiRows as bs).length).filter fun q =>
          decide (as.getD ((antiRows as bs).getD q 0) default ∉ cs) := by
    unfold antiRows
    simp only [List.length_map]
    apply List.filter_congr
    intro q hq
    have hq := List.mem_range.mp hq
    simp only [getD_map_in _ _ q hq 0 default]
  rw [h1]
  have h2 := filter_map_range_getD (antiRows as bs) 0 (fun i => decide (as.getD i default ∉ cs)) id
  simp only [id] at h2
  rw [h2, List.map_id]
  simp only [antiRows, List.filter_filter]
  apply List.filter_congr
  intro i _
  simp [List.mem_append, not_or, Bool.and_comm]

/-- A table's anti join with itself is empty. -/
theorem antiRows_self [DecidableEq α] [Inhabited α] (as : List α) : antiRows as as = [] := by
  rw [antiRows, List.filter_eq_nil_iff]
  intro i hi
  have hi := List.mem_range.mp hi
  simp only [decide_eq_true_eq, Classical.not_not]
  rw [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem hi, Option.getD_some]
  exact List.getElem_mem hi

/-- The anti join against the anti join is the semi join: `A 잿 (A 잿 B)`
keeps A's rows whose key is among B's. -/
theorem antiRows_anti [DecidableEq α] [Inhabited α] (as bs : List α) :
    antiRows as ((antiRows as bs).map fun p => as.getD p default) = semiRows as bs := by
  have h := filter_map_range_getD as default (fun a => decide (a ∉ bs)) id
  simp only [id, List.map_id] at h
  rw [show (antiRows as bs).map (fun p => as.getD p default) = as.filter fun a => decide (a ∉ bs) from h]
  unfold antiRows semiRows
  apply List.filter_congr
  intro i hi
  have hi := List.mem_range.mp hi
  have hmem : as.getD i default ∈ as := by
    rw [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem hi, Option.getD_some]
    exact List.getElem_mem hi
  rw [decide_eq_decide]
  simp only [List.mem_filter, decide_eq_true_eq, not_and, Classical.not_not]
  exact ⟨fun h => h hmem, fun h _ => h⟩

/-- A's rows split into those with a partner and those without. -/
theorem semi_anti_perm [DecidableEq α] [Inhabited α] (as bs : List α) :
    (semiRows as bs ++ antiRows as bs).Perm (List.range as.length) := by
  unfold semiRows antiRows
  have := List.filter_append_perm (fun i => decide (as.getD i default ∈ bs)) (List.range as.length)
  simpa using this

/-! ### The index pairs -/

/-- A column of row positions, as 쟂 writes them. -/
def posVec (xs : List Nat) : Value := Value.vector .int (xs.map fun i => .int (Int.ofNat i))

/-- The index pairs, 쟂: the inner join's pairs of rows, A's positions in
`left` and B's in `right`, left-major. They are where the inner join reads
its rows (`inner_join_is`). -/
theorem pairs_is [DecidableEq α] (L : KeyLane α) (ka kb : String) (A B : Table) (as bs : List α)
    (hA : A.cols.lookup ka = some (keyVec L as)) (hB : B.cols.lookup kb = some (keyVec L bs)) :
    joinOnKey .pairs ka kb A B = pure (.table { cols :=
      [("left", posVec ((innerPairs as bs).map (·.1))), ("right", posVec ((innerPairs as bs).map (·.2)))] }) := by
  unfold joinOnKey
  rw [keyColumn_lane L A ka as hA, pure_bind, keyColumn_lane L B kb bs hB, pure_bind]
  simp only [keyVec, Value.vector]
  rw [joinPairs_lane L .pairs as bs, pure_bind]
  have hp : pairsAfter .pairs (perAOf as bs) bs.length = (innerPairs as bs).map fun p => (some p.1, some p.2) :=
    pairsAfter_inner as bs bs.length
  simp only [hp, posVec, List.filterMap_map, Function.comp_def]
  simp [Value.vector, Function.comp_def]

/-! ### The predicate join -/

theorem filterMapM_pure {β γ : Type} (f : β → R (Option γ)) (g : β → Option γ) (l : List β)
    (h : ∀ a ∈ l, f a = pure (g a)) : l.filterMapM f = pure (l.filterMap g) := by
  induction l with
  | nil => rfl
  | cons a l ih =>
    rw [List.filterMapM_cons, h a List.mem_cons_self, pure_bind]
    have ih' := ih (fun b hb => h b (List.mem_cons_of_mem _ hb))
    cases hg : g a with
    | none => simp [ih', hg]
    | some x => simp [ih', hg]

theorem flatMapM_pure {β γ : Type} (f : β → R (List γ)) (g : β → List γ) (l : List β)
    (h : ∀ a ∈ l, f a = pure (g a)) : l.flatMapM f = pure (l.flatMap g) := by
  induction l with
  | nil => rfl
  | cons a l ih =>
    rw [List.flatMapM_cons, h a List.mem_cons_self, pure_bind, ih (fun b hb => h b (List.mem_cons_of_mem _ hb)),
      pure_bind, List.flatMap_cons]

theorem filterMap_if {β γ : Type} (l : List β) (p : β → Bool) (g : β → γ) :
    l.filterMap (fun x => if p x then some (g x) else none) = (l.filter p).map g := by
  induction l with
  | nil => rfl
  | cons a l ih => by_cases h : p a <;> simp [h, ih]

/-- The predicate join, `F재 A B`: when F gives a Bool for each pair of rows,
the pairs it keeps are the pairs it gives true for, left-major (A's order,
then B's), as an equi-join's are (D35). -/
theorem thetaPairs_is (f : Datum → Datum → R Datum) (s t : Table) (P : Nat → Nat → Bool)
    (hf : ∀ i < s.rows, ∀ j < t.rows, ∃ v, f (s.row i) (t.row j) = pure (.arr v) ∧ v.first = .bool (P i j)) :
    thetaPairs f s t = pure ((List.range s.rows).flatMap fun i =>
      ((List.range t.rows).filter (P i)).map fun j => (some i, some j)) := by
  unfold thetaPairs
  apply flatMapM_pure
  intro i hi
  have hi := List.mem_range.mp hi
  rw [filterMapM_pure _ (fun j => if P i j then some (some i, some j) else none)]
  · rw [filterMap_if]
  · intro j hj
    have hj := List.mem_range.mp hj
    obtain ⟨v, hv, hb⟩ := hf i hi j hj
    rw [hv, pure_bind]
    simp only [Datum.asArray, pure_bind, hb]
    cases P i j <;> rfl

/-- A predicate that is always true keeps every pair: `F재` is then the cross
join's pairs, 좀. -/
theorem theta_true_cross (f : Datum → Datum → R Datum) (s t : Table)
    (hf : ∀ i < s.rows, ∀ j < t.rows, ∃ v, f (s.row i) (t.row j) = pure (.arr v) ∧ v.first = .bool true) :
    thetaPairs f s t = pure (crossPairs s.rows t.rows) := by
  rw [thetaPairs_is f s t (fun _ _ => true) hf]
  have : ∀ l : List Nat, l.filter (fun _ => true) = l := fun l => List.filter_eq_self.mpr (fun _ _ => rfl)
  simp only [crossPairs, this]

/-- A predicate that compares the two rows' keys keeps the pairs an
equi-join keeps, in the same order: the equi-join is the predicate join on
key equality, its key once (D57.2, D66). -/
theorem theta_keys_equi [DecidableEq α] [Inhabited α] (f : Datum → Datum → R Datum) (s t : Table) (as bs : List α)
    (hs : s.rows = as.length) (ht : t.rows = bs.length)
    (hf : ∀ i < s.rows, ∀ j < t.rows, ∃ v, f (s.row i) (t.row j) = pure (.arr v)
      ∧ v.first = .bool (decide (as.getD i default = bs.getD j default))) :
    thetaPairs f s t = pure (matchedPairs as bs) := by
  rw [thetaPairs_is f s t _ hf, hs, ht]
  unfold matchedPairs matchesOf
  congr 1
  apply flatMap_congr'
  intro i hi
  have hi := List.mem_range.mp hi
  congr 1
  apply List.filter_congr
  intro j hj
  have hj := List.mem_range.mp hj
  rw [getElem?_getD as i hi, getElem?_getD bs j hj]
  simp

end Garo.Proofs.JoinGaps
