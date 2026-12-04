import Garo.Proofs.Join

/-
§6.7's partition laws and D56, proved about the grouping kernels (`classify`,
`chunks`, `runs`, `sessions` and `quantileBins` in `Garo/Core/Index.lean`, and
`partitionBy` and `groupValues` in `Garo/Core/Data.lean`):

- **Every partition holds every row once** (D56): `classify_covers` (첮 and 칮,
  by key or by value), `chunks_covers` (첨), `runs_covers` (첫),
  `sessions_covers` (첟) and `quantileBins_covers` (청). Each kernel's groups,
  joined, are its input's positions 0 … n − 1, in some order (in row order
  for chunks, runs and sessions). Those are the partition's rows when the
  column holds as many elements as its shape says: the partition records
  its size from the shape.
- **The groups add up** (D56): their sizes add up to the row count
  (`group_sizes_add_up`), and the grouped sum's values add up to the sum of
  an Int column (`group_sums_add_up`, `grouped_sums`): 닫 (덷 d[p]).value =
  닫 d, for any partition that covers every row once.
- **Keyed is grouped of the partition** (§6.7): `keyed_partition_is_grouped`.
  A keyed form, `댇 k d`, groups d by `칮 k` (its core term, cells.txt), and the
  grouped form `덷 d[첮 k d]` by `첮 k d`; both are `classify k`. So for
  programs that succeed the law holds by construction (D56.5), and this is
  the step that rests on. The two forms can report different errors: the
  keyed form checks the aggregation's type before grouping.
- **Indexing by where is filtering** (§6.7): `index_where_is_filter`,
  `x[닞 (P기 x)] = P니 x` on a nonempty vector, for a predicate that does not fail. P's
  map and the filter's criterion give the same mask, and both gather at its
  true positions. Indexing by grade is sorting holds by construction
  (Order.lean).
- `partition_meets_dispatch`: every partition by value with a row, an enum
  key's included, meets the group fusion law's partition hypotheses (D81,
  D84), for dispatch over value groups. F's own conditions remain, and
  dispatch over a table's rows is a separate kernel. `classify_meets_dispatch`
  adds that keys which are not an enum leave no group empty.

NOTE: the conditions are part of the result.

- **An enum key holds only its enum's values** (`EnumWF`). An enum key's
  partition has one group per declared value, in declaration order, empty
  ones included (D24, D67). So it can have empty groups, which D81's group
  law allows (D84; examples R11 and R12 in `group.md`).
- **Coverage needs no fact about `=`.** The grouping loop puts each row in
  exactly one group whatever the key comparison says, so these laws hold for
  Float keys too. Which rows share a group does depend on `=`.
- Quantile bins need at least one bin, which 청's count (≥ 1) gives.
- The group sums are for Ints; the coverage itself is for every type.

The evaluator around the kernels, which reads 첮's key and the data, is not
covered.
-/
namespace Garo.Proofs.Partition

open Garo Garo.Core Garo.Proofs Garo.Proofs.Order Garo.Proofs.Fusion Garo.Proofs.Join

/-- An invariant a loop's every yielding step keeps holds after the loop. -/
theorem forIn_inv {α σ : Type} (l : List α) (body : α → σ → R (ForInStep σ)) (Inv : List α → σ → Prop)
    (hstep : ∀ pre x s r, Inv pre s → body x s = .ok r → ∃ s', r = .yield s' ∧ Inv (pre ++ [x]) s') :
    ∀ pre init sf, Inv pre init → forIn l init body = .ok sf → Inv (pre ++ l) sf := by
  induction l with
  | nil => intro pre init sf h hf; simp at hf; cases hf; simpa using h
  | cons x l ih =>
    intro pre init sf h hf
    rw [List.forIn_cons] at hf
    cases hb : body x init with
    | error e => rw [hb] at hf; cases hf
    | ok r =>
      obtain ⟨s', rfl, hs'⟩ := hstep pre x init r h hb
      rw [hb] at hf
      simp only [bind, Except.bind] at hf
      have := ih (pre ++ [x]) s' sf hs' hf
      simpa using this

theorem findM?_some_mem {α : Type} (p : α → R Bool) (l : List α) (g : α)
    (h : l.findM? p = .ok (some g)) : g ∈ l := by
  induction l with
  | nil => simp [List.findM?] at h; cases h
  | cons a l ih =>
    simp only [List.findM?] at h
    cases hp : p a with
    | error e => rw [hp] at h; cases h
    | ok b =>
      rw [hp] at h
      cases b with
      | true => simp [bind, Except.bind, pure, Except.pure] at h; subst h; simp
      | false =>
        simp [bind, Except.bind] at h
        exact List.mem_cons_of_mem _ (ih h)

/-- Appending to group g keeps every position, plus the new one. -/
theorem flatten_set_append (members : List (List Nat)) (g i : Nat) (hg : g < members.length) :
    (members.set g (members.getD g [] ++ [i])).flatten.Perm (members.flatten ++ [i]) := by
  rw [List.set_eq_take_append_cons_drop]
  simp only [hg, ↓reduceIte]
  conv => rhs; rw [← List.take_append_drop g members, List.drop_eq_getElem_cons hg]
  simp only [List.flatten_append, List.flatten_cons, List.getD_eq_getElem?_getD, List.getElem?_eq_getElem hg,
    Option.getD_some, List.append_assoc]
  apply List.Perm.append_left
  apply List.Perm.append_left
  exact List.perm_append_comm.trans (by simp)

/-- What the grouping loop keeps true: the groups hold exactly the rows seen,
one group per key seen, and no group is empty. -/
def LoopInv (pre : List (Scalar × Nat)) (st : List Scalar × List (List Nat)) : Prop :=
  st.2.flatten.Perm (pre.map Prod.snd) ∧ st.2.length = st.1.length ∧ ∀ m ∈ st.2, m ≠ []

theorem classify_general (keys : Value) (p : Partition) (hty : ∀ t, keys.ty ≠ .enm t)
    (h : classify keys = .ok p) :
    p.members.flatten.Perm (List.range p.size) ∧ p.size = keys.elems.length ∧ (∀ m ∈ p.members, m ≠ [])
      ∧ p.keys.elems.length = p.members.length := by
  unfold classify at h
  by_cases hr : (keys.rank == 1) = true
  · simp only [hr, ↓reduceIte] at h
    cases hk : keys.ty
    case enm t => exact absurd hk (hty t)
    all_goals
      simp only [hk] at h
      simp only [bind, Except.bind, pure, Except.pure] at h
      split at h
      · cases h
      · rename_i sf hsf
        simp only [Except.ok.injEq] at h
        subst h
        have hinv := forIn_inv _ _ LoopInv (fun pre x st r hI hb => by
          obtain ⟨k, i⟩ := x
          obtain ⟨seen, members⟩ := st
          simp only at hb
          split at hb
          · simp [fail, throw, throwThe, MonadExceptOf.throw] at hb
          · split at hb
            · cases hb
            · rename_i v hv
              cases v with
              | some g =>
                simp only [Except.ok.injEq] at hb
                subst hb
                have hg : g < seen.length := by
                  simpa using findM?_some_mem _ _ _ hv
                refine ⟨_, rfl, ?_, ?_, ?_⟩
                · simp only [List.map_append, List.map_cons, List.map_nil]
                  exact (flatten_set_append members g i (by rw [hI.2.1]; exact hg)).trans (hI.1.append_right [i])
                · simp [hI.2.1]
                · intro m hm
                  rcases List.mem_or_eq_of_mem_set hm with hm | rfl
                  · exact hI.2.2 m hm
                  · simp
              | none =>
                simp only [Except.ok.injEq] at hb
                subst hb
                refine ⟨_, rfl, ?_, ?_, ?_⟩
                · simp only [List.map_append, List.map_cons, List.map_nil, List.flatten_append,
                    List.flatten_cons, List.flatten_nil, List.append_nil]
                  exact hI.1.append_right [i]
                · simp [hI.2.1]
                · intro m hm
                  rcases List.mem_append.mp hm with hm | hm
                  · exact hI.2.2 m hm
                  · simp at hm; subst hm; simp) [] ([], []) sf (by simp [LoopInv]) hsf
        obtain ⟨hp, hl, hne⟩ := hinv
        refine ⟨?_, rfl, hne, by simp [Value.vector, hl]⟩
        simpa [List.map_snd_zip] using hp
  · simp [hr, bind, Except.bind, fail, throw, throwThe, MonadExceptOf.throw] at h

theorem flatMap_single_ite {β : Type} (c : Nat) (a : β) :
    ∀ T, (List.range T).flatMap (fun g => if c == g then [a] else []) = if c < T then [a] else [] := by
  intro T
  induction T with
  | zero => simp
  | succ T ih =>
    rw [List.range_succ, List.flatMap_append, ih]
    by_cases h1 : c < T
    · simp [h1, show c < T + 1 by omega, show c ≠ T by omega]
    · by_cases h2 : c = T
      · subst h2; simp
      · simp [h1, h2, show ¬ c < T + 1 by omega]

/-- Grouping positions by a label below T keeps every position once. -/
theorem flatten_filter_by {β : Type} (T : Nat) (f : β → Nat) (l : List β) (hf : ∀ i ∈ l, f i < T) :
    ((List.range T).map fun g => l.filter fun i => f i == g).flatten.Perm l := by
  induction l with
  | nil => simp
  | cons a l ih =>
    have hsplit : ∀ g, (a :: l).filter (fun i => f i == g) = (if f a == g then [a] else []) ++ l.filter (fun i => f i == g) := by
      intro g; by_cases h : f a == g <;> simp [h]
    rw [← List.flatMap_def, show (fun g => (a :: l).filter fun i => f i == g)
      = (fun g => (if f a == g then [a] else []) ++ l.filter fun i => f i == g) from funext hsplit]
    refine (perm_flatMap_append _ _ _).trans ?_
    rw [flatMap_single_ite (f a) a T]
    simp only [hf a (by simp), ↓reduceIte, List.singleton_append]
    exact (List.Perm.cons a (by rw [List.flatMap_def]; exact ih (fun i hi => hf i (by simp [hi]))))

/-- An enum key's groups are its declared values, empty ones included; each
row is in the group of its value, when every key is one of the enum's values. -/
theorem classify_enum (keys : Value) (t : EnumTy) (p : Partition) (hk : keys.ty = .enm t)
    (hwf : ∀ s ∈ keys.elems, ∃ t' j, s = .enm t' j ∧ j < t.values.length)
    (h : classify keys = .ok p) :
    p.members.flatten.Perm (List.range p.size) ∧ p.size = keys.elems.length ∧ p.members.length = t.values.length
      ∧ p.keys.elems.length = t.values.length := by
  have hna : keys.elems.any Scalar.isAbsent = false := by
    rw [List.any_eq_false]
    intro s hs
    obtain ⟨t', j, rfl, -⟩ := hwf s hs
    simp [Scalar.isAbsent]
  unfold classify at h
  by_cases hr : (keys.rank == 1) = true
  · simp only [hr, ↓reduceIte, hk, hna, Bool.false_eq_true] at h
    simp only [pure, Except.pure, Except.ok.injEq] at h
    subst h
    refine ⟨?_, rfl, by simp, by simp [Value.vector]⟩
    simp only
    let f : Nat → Nat := fun i => match keys.elems.getD i .absent with
      | .enm _ j => j
      | _ => t.values.length
    have hf : ∀ i ∈ List.range keys.elems.length, f i < t.values.length := by
      intro i hi
      have hi := List.mem_range.mp hi
      obtain ⟨t', j, he, hj⟩ := hwf _ (List.getElem_mem hi)
      simp only [f, List.getD_eq_getElem?_getD, List.getElem?_eq_getElem hi, Option.getD_some, he]
      exact hj
    refine List.Perm.trans (List.Perm.of_eq ?_) (flatten_filter_by _ f _ hf)
    congr 1
    apply List.map_congr_left
    intro g hg
    have hg := List.mem_range.mp hg
    apply List.filter_congr
    intro i _
    simp only [f]
    generalize keys.elems.getD i Scalar.absent = s
    cases s <;> simp <;> omega
  · simp [hr, bind, Except.bind, fail, throw, throwThe, MonadExceptOf.throw] at h

/-! ### Runs and sessions: each row joins the last group or starts one -/

theorem flatten_extend_last (groups : List (List Nat)) (g : List Nat) (i : Nat) (h : groups.getLast? = some g) :
    (groups.dropLast ++ [g ++ [i]]).flatten = groups.flatten ++ [i] := by
  have hne : groups ≠ [] := by intro he; subst he; simp at h
  have hg : groups.getLast hne = g := by rw [List.getLast?_eq_some_getLast hne] at h; exact Option.some.inj h
  have := List.dropLast_concat_getLast hne
  rw [hg] at this
  conv => rhs; rw [← this]
  simp

/-- The groups hold exactly the rows seen, in order, and none is empty. -/
def RunInv {β : Type} (pos : β → Nat) (pre : List β) (gs : List (List Nat)) : Prop :=
  gs.flatten = pre.map pos ∧ ∀ m ∈ gs, m ≠ []

theorem runInv_last {β : Type} (pos : β → Nat) (pre : List β) (x : β) (gs : List (List Nat)) (g : List Nat)
    (hI : RunInv pos pre gs) (hg : gs.getLast? = some g) : RunInv pos (pre ++ [x]) (gs.dropLast ++ [g ++ [pos x]]) := by
  refine ⟨by rw [flatten_extend_last gs g _ hg, hI.1]; simp, ?_⟩
  intro m hm
  rcases List.mem_append.mp hm with hm | hm
  · exact hI.2 m (List.dropLast_subset _ hm)
  · simp at hm; subst hm; simp

theorem runInv_new {β : Type} (pos : β → Nat) (pre : List β) (x : β) (gs : List (List Nat))
    (hI : RunInv pos pre gs) : RunInv pos (pre ++ [x]) (gs ++ [[pos x]]) := by
  refine ⟨by simp [hI.1], ?_⟩
  intro m hm
  rcases List.mem_append.mp hm with hm | hm
  · exact hI.2 m hm
  · simp at hm; subst hm; simp

theorem runInv_first {β : Type} (pos : β → Nat) (pre : List β) (x : β) (gs : List (List Nat))
    (hI : RunInv pos pre gs) (hg : gs.getLast? = none) : RunInv pos (pre ++ [x]) [[pos x]] := by
  have : gs = [] := by simpa using hg
  subst this
  have hpre : pre.map pos = [] := by rw [← hI.1]; rfl
  refine ⟨by simp [List.map_eq_nil_iff.mp hpre], ?_⟩
  intro m hm; simp at hm; subst hm; simp

/-- 첫's runs hold every row once, in order, and none is empty. -/
theorem runs_covers (xs : List Scalar) (gs : List (List Nat)) (h : runs xs = .ok gs) :
    gs.flatten = List.range xs.length ∧ ∀ m ∈ gs, m ≠ [] := by
  unfold runs at h
  simp only [bind, Except.bind, pure, Except.pure] at h
  split at h
  · cases h
  · rename_i sf hsf
    simp only [Except.ok.injEq] at h
    subst h
    have hinv := forIn_inv _ _ (RunInv Prod.snd) (fun pre x st r hI hb => by
      split at hb
      · rename_i g hg
        split at hb
        · cases hb
        · rename_i v _
          split at hb
          · simp only [Except.ok.injEq] at hb; subst hb; exact ⟨_, rfl, runInv_last Prod.snd pre x st g hI hg⟩
          · simp only [Except.ok.injEq] at hb; subst hb; exact ⟨_, rfl, runInv_new Prod.snd pre x st hI⟩
      · rename_i hg
        simp only [Except.ok.injEq] at hb; subst hb; exact ⟨_, rfl, runInv_first Prod.snd pre x st hI hg⟩)
      [] [] sf ⟨rfl, by simp⟩ hsf
    obtain ⟨h1, h2⟩ := hinv
    exact ⟨by simpa [List.map_snd_zip] using h1, h2⟩

/-- 첟's sessions hold every row once, in order, and none is empty. -/
theorem sessions_covers (ty : ElemTy) (q : Scalar) (xs : List Scalar) (gs : List (List Nat))
    (h : sessions ty q xs = .ok gs) : gs.flatten = List.range xs.length ∧ ∀ m ∈ gs, m ≠ [] := by
  unfold sessions at h
  simp only [bind, Except.bind, pure, Except.pure] at h
  split at h
  · cases h
  · rename_i sf hsf
    simp only [Except.ok.injEq] at h
    subst h
    have hinv := forIn_inv _ _ (RunInv id) (fun pre x st r hI hb => by
      split at hb
      · rename_i hg
        simp only [Except.ok.injEq] at hb; subst hb; exact ⟨_, rfl, runInv_first id pre x st hI hg⟩
      · rename_i g hg
        split at hb
        · cases hb
        · split at hb
          · cases hb
          · split at hb
            · simp only [↓reduceIte, Except.ok.injEq] at hb; subst hb; exact ⟨_, rfl, runInv_new id pre x st hI⟩
            · simp only [Bool.false_eq_true, ↓reduceIte, Except.ok.injEq] at hb; subst hb
              exact ⟨_, rfl, runInv_last id pre x st g hI hg⟩)
      [] [] sf ⟨rfl, by simp⟩ hsf
    obtain ⟨h1, h2⟩ := hinv
    exact ⟨by simpa using h1, h2⟩

/-! ### Chunks -/

/-- 첨's first k chunks cover the positions before chunk k's start. -/
theorem chunks_prefix (n size k : Nat) (hk : k ≤ n) :
    ((List.range k).map fun g =>
      (List.range (size / n + (if g < size % n then 1 else 0))).map (g * (size / n) + min g (size % n) + ·)).flatten
      = List.range (k * (size / n) + min k (size % n)) := by
  induction k with
  | zero => simp
  | succ k ih =>
    rw [List.range_succ, List.map_append, List.flatten_append, ih (by omega)]
    simp only [List.map_cons, List.map_nil, List.flatten_cons, List.flatten_nil, List.append_nil]
    rw [← List.range_add]
    congr 1
    rw [Nat.succ_mul]
    by_cases h : k < size % n
    · simp [h, show min (k + 1) (size % n) = min k (size % n) + 1 by omega]; omega
    · simp [h, show min (k + 1) (size % n) = min k (size % n) by omega]; omega

/-- 첨's n chunks hold every row once, in order. -/
theorem chunks_covers (n size : Nat) (hn : 0 < n) : (chunks n size).flatten = List.range size := by
  unfold chunks
  simp only
  rw [chunks_prefix n size n (Nat.le_refl n)]
  congr 1
  have h1 := Nat.div_add_mod size n
  have h1' := Nat.div_add_mod' size n
  have h2 : size % n < n := Nat.mod_lt _ hn
  rw [show min n (size % n) = size % n by omega]
  omega

/-! ### Quantile bins -/

theorem insertStable_perm {α : Type} (before : α → α → R Bool) (x : α) (l r : List α)
    (h : insertStable before x l = .ok r) : r.Perm (x :: l) := by
  induction l generalizing r with
  | nil => simp [insertStable, pure, Except.pure] at h; subst h; exact List.Perm.refl _
  | cons y ys ih =>
    simp only [insertStable, bind, Except.bind] at h
    split at h
    · cases h
    · rename_i b _
      split at h
      · simp [pure, Except.pure] at h; subst h; exact List.Perm.refl _
      · split at h
        · cases h
        · rename_i r' hr'
          simp [pure, Except.pure] at h; subst h
          exact ((ih r' hr').cons y).trans (List.Perm.swap x y ys)

theorem sortStable_perm {α : Type} (before : α → α → R Bool) (l r : List α)
    (h : sortStable before l = .ok r) : r.Perm l := by
  unfold sortStable at h
  suffices ∀ acc r, l.foldlM (fun s x => insertStable before x s) acc = .ok r → r.Perm (acc ++ l) by
    simpa using this [] r h
  clear h
  induction l with
  | nil => intro acc r h; simp [pure, Except.pure] at h; subst h; simp
  | cons x xs ih =>
    intro acc r h
    simp only [List.foldlM_cons, bind, Except.bind] at h
    split at h
    · cases h
    · rename_i acc' hacc'
      refine (ih acc' r h).trans ?_
      refine ((insertStable_perm before x acc acc' hacc').append_right xs).trans ?_
      simpa using (List.perm_middle (a := x) (l₁ := acc) (l₂ := xs)).symm

/-- A grade lists every position once. -/
theorem grade_perm (before : Before) (xs : List Scalar) (order : List Nat) (h : grade before xs = .ok order) :
    order.Perm (List.range xs.length) := by
  unfold grade at h
  simp only [bind, Except.bind] at h
  split at h
  · cases h
  · split at h
    · cases h
    · rename_i sorted hs
      simp [pure, Except.pure] at h; subst h
      have := (sortStable_perm _ _ _ hs).map Prod.fst
      simpa [List.map_fst_zip] using this

theorem perm_flatten_map {β γ : Type} (l : List β) (f g : β → List γ) (h : ∀ a ∈ l, (f a).Perm (g a)) :
    (l.map f).flatten.Perm (l.map g).flatten := by
  induction l with
  | nil => simp
  | cons a l ih =>
    simp only [List.map_cons, List.flatten_cons]
    exact (h a (by simp)).append (ih (fun b hb => h b (by simp [hb])))

/-- 청's n bins hold every row once. -/
theorem quantileBins_covers (n : Nat) (hn : 0 < n) (x : Value) (gs : List (List Nat))
    (h : quantileBins n x = .ok gs) : gs.flatten.Perm (List.range x.elems.length) := by
  unfold quantileBins at h
  simp only [bind, Except.bind] at h
  split at h
  · cases h
  · rename_i order ho
    simp [pure, Except.pure] at h; subst h
    have hop := grade_perm _ _ _ ho
    refine (perm_flatten_map _ _ _ (fun b _ => List.mergeSort_perm _ _)).trans ?_
    generalize hB : (List.map (fun x => (x.1, x.2 * n / order.length)) (order.zip (List.range order.length))) = binOf
    have hbin : ∀ e ∈ binOf, e.2 < n := by
      intro e he
      rw [← hB] at he
      obtain ⟨⟨row, rank⟩, hz, rfl⟩ := List.mem_map.mp he
      have hr : rank < order.length := List.mem_range.mp (List.of_mem_zip hz).2
      simp only
      rw [Nat.div_lt_iff_lt_mul (by omega)]
      rw [Nat.mul_comm]
      exact Nat.mul_lt_mul_of_pos_left hr hn
    have hfst : binOf.map Prod.fst = order := by
      rw [← hB, List.map_map]
      show List.map Prod.fst (order.zip (List.range order.length)) = order
      exact List.map_fst_zip (by simp)
    have := (flatten_filter_by n Prod.snd binOf hbin).map Prod.fst
    rw [List.map_flatten, List.map_map, hfst] at this
    exact this.trans hop

/-! ### Every partition covers every row once (D56) -/

/-- An enum-typed key holds only that enum's declared values. -/
def EnumWF (v : Value) : Prop :=
  ∀ t, v.ty = .enm t → ∀ s ∈ v.elems, ∃ t' j, s = .enm t' j ∧ j < t.values.length

theorem classify_covers (keys : Value) (p : Partition) (hwf : EnumWF keys) (h : classify keys = .ok p) :
    p.members.flatten.Perm (List.range p.size) ∧ p.size = keys.elems.length := by
  cases hk : keys.ty
  case enm t =>
    obtain ⟨h1, h2, -, -⟩ := classify_enum keys t p hk (hwf t hk) h
    exact ⟨h1, h2⟩
  all_goals
    obtain ⟨h1, h2, -, -⟩ := classify_general keys p (fun t ht => by rw [hk] at ht; cases ht) h
    exact ⟨h1, h2⟩

/-- 첮 k d groups d's rows by k: it is k's classification, once k has a key per row. -/
theorem partitionBy_byKey (k : Value) (d : Datum) (n : Nat) (hn : rowCount d = .ok n) (hlen : k.elems.length = n) :
    partitionBy .byKey (some k) d = classify k := by
  unfold partitionBy
  simp only [bind, Except.bind, hn, pure, Except.pure]
  cases hc : classify k with
  | error e => rfl
  | ok q => simp [hlen]

/-- 칮 x groups x's elements by value: it is x's classification. -/
theorem partitionBy_byValue (x : Value) (hr : x.rank = 1) : partitionBy .byValue none (.arr x) = classify x := by
  have hns : x.isScalar = false := by
    simp [Value.isScalar]; intro h; simp [Value.rank, h] at hr
  have hb : (Keying.byValue == Keying.byValue) = true := rfl
  unfold partitionBy
  simp [bind, Except.bind, rowCount, hns, pure, Except.pure, Datum.asArray, hr, hb]

/-- §6.7: a keyed form's partition is the grouped form's. `댇 k d` groups d by
`칮 k` (its core term, cells.txt), and `덷 d[첮 k d]` by `첮 k d`: one partition. -/
theorem keyed_partition_is_grouped (k : Value) (d : Datum) (hr : k.rank = 1) (hn : rowCount d = .ok k.elems.length) :
    partitionBy .byValue none (.arr k) = partitionBy .byKey (some k) d := by
  rw [partitionBy_byValue k hr, partitionBy_byKey k d _ hn rfl]

/-! ### The groups add up (D56) -/

/-- The groups' sizes add up to the row count. -/
theorem group_sizes_add_up (ms : List (List Nat)) (n : Nat) (h : ms.flatten.Perm (List.range n)) :
    (ms.map List.length).sum = n := by
  rw [← List.length_flatten, h.length_eq, List.length_range]

/-- A group of an Int vector holds its rows' values. -/
theorem group_values (cs : List Int) (m : List Nat) (hm : ∀ i ∈ m, i < cs.length) :
    ((Value.vector .int (ints cs)).gather m).elems = ints (m.map fun i => cs.getD i 0) := by
  simp only [Value.gather, Value.vector, Value.item, ints, List.drop_succ_cons, List.drop_zero, prodNat,
    List.foldl_nil, List.map_map, Nat.mul_one]
  rw [flatMap_congr' (g := fun i => [Scalar.int (cs.getD i 0)]) (fun i hi => by
    have hi := hm i hi
    rw [List.drop_eq_getElem_cons (by simpa using hi)]
    simp [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem hi]), Garo.Proofs.Fusion.flatMap_single]
  rfl

/-- The groups' sums add up to the whole sum. -/
theorem group_sums_add_up (cs : List Int) (ms : List (List Nat)) (h : ms.flatten.Perm (List.range cs.length)) :
    (ms.map fun m => (m.map fun i => cs.getD i 0).sum).sum = cs.sum := by
  have hflat : (ms.map fun m => (m.map fun i => cs.getD i 0).sum).sum = (ms.flatten.map fun i => cs.getD i 0).sum := by
    have hs : ∀ L : List (List Int), L.flatten.sum = (L.map List.sum).sum := by
      intro L; induction L with
      | nil => rfl
      | cons a L ih => simp [List.sum_append, ih]
    rw [List.map_flatten, hs, List.map_map]; rfl
  rw [hflat, sum_perm _ _ (h.map _)]
  congr 1
  apply List.ext_getElem (by simp)
  intro i h1 h2
  simp [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem h2]

/-- The grouped sum, `덷 d[p]`, over an Int vector: each group's sum, and they add
up to `닫 d`, for any partition that covers every row once. -/
theorem grouped_sums (cs : List Int) (p : Partition) (hcov : p.members.flatten.Perm (List.range cs.length)) :
    (groupValues p (Value.vector .int (ints cs))).mapM (fun v => aggregate .sum .int v.elems)
      = pure ((p.members.map fun m => (m.map fun i => cs.getD i 0).sum).map .int)
    ∧ (p.members.map fun m => (m.map fun i => cs.getD i 0).sum).sum = cs.sum := by
  refine ⟨?_, group_sums_add_up cs p.members hcov⟩
  unfold groupValues
  rw [List.mapM_map, List.map_map]
  rw [mapM_congr_mem' _ (g := fun m => pure (Scalar.int (m.map fun i => cs.getD i 0).sum)) (fun m hm => by
    have hb : ∀ i ∈ m, i < cs.length := fun i hi =>
      List.mem_range.mp (hcov.subset (List.mem_flatten.mpr ⟨m, hm, hi⟩))
    simp only [Function.comp, group_values cs m hb, reduce_sum])]
  rw [List.mapM_pure]; rfl

/-! ### Indexing by where is filtering (§6.7) -/

/-- What `x[닞 (P기 x)]` runs on a vector: P's map over the elements, the
positions where it is true, and a gather at them. -/
def indexWhere (P : Datum → Option Scalar → R Datum) (x : Value)
    (empty : Nat → ElemTy → R (Option (List Nat × ElemTy))) (keepsLane : Option Bool)
    (emptyElem : ElemTy → R (Option (List Nat × ElemTy))) : R Value := do
  let m ← eachUnit .elements (.arr x) P empty keepsLane emptyElem
  gatherItems x (positionsValue (← whereTrue (← m.asArray "a criterion")))

/-- §6.7: `x[닞 (P기 x)] = P니 x` on a vector, for a predicate that does not fail. -/
theorem index_where_is_filter (ty : ElemTy) (es : List Scalar) (hne : es ≠ []) (P Q : Datum → Option Scalar → R Datum)
    (p : Scalar → Bool) (hP : ∀ s ∈ es, P (elemUnit ty s) none = pure (elemUnit .bool (.bool (p s))))
    (hQ : ∀ s ∈ es, Q (elemUnit ty s) none = pure (elemUnit .bool (.bool (p s))))
    (e₁ e₂ : Nat → ElemTy → R (Option (List Nat × ElemTy))) (k₁ k₂ : Option Bool)
    (ee₁ ee₂ : ElemTy → R (Option (List Nat × ElemTy))) :
    indexWhere P (Value.vector ty es) e₁ k₁ ee₁ = keep Q (Value.vector ty es) e₂ k₂ ee₂ := by
  rw [keep_vector ty es hne Q p hQ]
  unfold indexWhere
  rw [each_elements (c := []) (τ := .bool) (Value.vector ty es) (by simpa [Value.vector] using hne) P
    (fun s => { shape := [], ty := .bool, elems := [.bool (p s)] }) (fun s hs => hP s (by simpa [Value.vector] using hs))
    (fun s _ => ⟨rfl, rfl, rfl, fun t ht => by simp at ht; subst ht; simp [Scalar.ty?]⟩), pure_bind]
  simp only [Datum.asArray, pure_bind]
  have h := filterVec_of ty id (fun s => p s) es
  simp only [List.map_id] at h
  unfold filterVec at h
  simp only [Value.vector, List.append_nil, flatMap_single] at h ⊢
  exact h

/-- A partition by value over keys that are not an enum has, besides the group
fusion law's hypotheses (D81, D84), no empty group: one key per group, every
group a row, the groups' rows distinct, and each a row of the data. -/
theorem classify_meets_dispatch (keys : Value) (p : Partition) (hty : ∀ t, keys.ty ≠ .enm t)
    (h : classify keys = .ok p) (hrows : keys.elems ≠ []) :
    p.keys.elems.length = p.members.length ∧ p.members ≠ [] ∧ (∀ m ∈ p.members, m ≠ [])
      ∧ p.members.flatten.Nodup ∧ ∀ m ∈ p.members, ∀ j ∈ m, j < p.size := by
  obtain ⟨hcov, hsize, hne, hk⟩ := classify_general keys p hty h
  refine ⟨hk, ?_, hne, hcov.nodup_iff.mpr List.nodup_range, ?_⟩
  · intro he
    rw [he] at hcov
    have := hcov.length_eq
    simp [hsize] at this
    exact hrows (List.eq_nil_of_length_eq_zero this.symm)
  · intro m hm j hj
    exact List.mem_range.mp (hcov.subset (List.mem_flatten.mpr ⟨m, hm, hj⟩))

/-- Every partition by value meets the group fusion law's hypotheses (D81), an
enum key's included: one key per group, some group with a row, distinct
positions, each a row of the data. An enum key's partition may have empty
groups, which the law allows. -/
theorem partition_meets_dispatch (keys : Value) (p : Partition) (hwf : EnumWF keys)
    (h : classify keys = .ok p) (hrows : keys.elems ≠ []) :
    p.keys.elems.length = p.members.length ∧ (∃ i < p.members.length, p.members.getD i [] ≠ [])
      ∧ p.members.flatten.Nodup ∧ ∀ m ∈ p.members, ∀ j ∈ m, j < p.size := by
  obtain ⟨hcov, hsize⟩ := classify_covers keys p hwf h
  have hk : p.keys.elems.length = p.members.length := by
    cases hty : keys.ty
    case enm t =>
      obtain ⟨-, -, h3, h4⟩ := classify_enum keys t p hty (hwf t hty) h
      omega
    all_goals exact (classify_general keys p (fun t ht => by rw [hty] at ht; cases ht) h).2.2.2
  refine ⟨hk, ?_, hcov.nodup_iff.mpr List.nodup_range, ?_⟩
  · have hflat : p.members.flatten ≠ [] := by
      intro he
      rw [he] at hcov
      have := hcov.length_eq
      simp [hsize] at this
      exact hrows (List.eq_nil_of_length_eq_zero this.symm)
    obtain ⟨j, hj⟩ := List.exists_mem_of_ne_nil _ hflat
    obtain ⟨m, hm, hjm⟩ := List.mem_flatten.mp hj
    obtain ⟨i, hi, rfl⟩ := List.mem_iff_getElem.mp hm
    refine ⟨i, hi, ?_⟩
    simp only [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem hi, Option.getD_some]
    intro he; rw [he] at hjm; simp at hjm
  · intro m hm j hj
    exact List.mem_range.mp (hcov.subset (List.mem_flatten.mpr ⟨m, hm, hj⟩))

end Garo.Proofs.Partition
