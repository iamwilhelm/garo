import Garo.Proofs.Dispatch

/-
§6.11's dispatch laws over a table's rows, `F개 k t` (`eachUnit` on
`.rowGroups` with `.inPlace`, and `scatterTableRows`). Each group is a
sub-table and gives back a table of its rows (D73); the scatter puts each
column back with `scatterRows`, as on value groups (D85).

- `scatter_tables`, `each_table_dispatch`: one dispatch in closed form. Every
  column of the result holds each group's column in that group's rows.
- `table_dispatch_pick`: restoration is exact (§4.8). A group's rows of the
  result are that group's result table, and the result has the data's rows.
- `table_dispatch_rowwise`: the factorization, for arms that work row by row.
  When F's result on a group is its results on the group's rows alone,
  stacked, each row of the dispatch is what F gives that row alone.
- `table_if_conversion`: when every key's arm, run on the whole table,
  succeeds and works row by row there, row r is row r of its key's arm's run
  on the whole table.
- `table_untaken`: only taken arms matter (D23.1, D73).
- `table_ignores_keys`: an operand that ignores its key depends only on the
  partition's rows.
- `table_first_failing_group`: the error rule (§17.7, D88), the first
  failing group's error in partition order.
- `map_map_table_groups`: D81's group fusion over a table's rows, for every
  G. Dispatching F, then G on the result's groups, is dispatching F then G per
  group. It rests on `scatterTableRows_indep`: the scatter reads the data
  table only when no group has a result.

NOTE: the conditions are part of the result.

- Each group's result table has the same column names, distinct, and each
  column one cell shape and type across the groups, as D23.4 and D64 ask of
  the arms. A result with no columns has no rows, so it cannot meet D73's
  one row per row of its group.
- The partition conditions are D81's and D84's, as on value groups.
- The scatter computes each column, so a column with no type yet comes back
  typed (D108): `table_dispatch_pick` says so, and the factorization, the
  if-conversion and the fusion law take result columns that have a type.
- The value laws need arms that do not fail. Untaken arms and key-ignoring
  hold for any operand. The fusion law needs F to succeed with the conditions
  above, and holds for any second operand G.
-/
namespace Garo.Proofs.DispatchTables

open Garo Garo.Core Garo.Proofs Garo.Proofs.Order Garo.Proofs.Fusion Garo.Proofs.Lanes Garo.Proofs.UnitFusion
  Garo.Proofs.Dispatch

/-- The groups `each` walks over a table's rows: group i's rows as a table, its
key, and its rows. -/
theorem rowGroups_zip (p : Partition) (t : Table) (hk : p.keys.elems.length = p.members.length) :
    ((p.members.map fun m => Datum.table (t.pick (m.map some))).zip p.keys.elems).zip p.members
      = (List.range p.members.length).map fun i =>
          ((Datum.table (t.pick ((p.members.getD i []).map some)), p.keys.elems.getD i .absent), p.members.getD i []) := by
  apply List.ext_getElem (by simp [hk])
  intro i h1 h2
  have hi : i < p.members.length := by simpa using h2
  simp [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem hi,
    List.getElem?_eq_getElem (show i < p.keys.elems.length by omega)]

/-- Only taken arms matter, over a table's rows. -/
theorem table_untaken (p : Partition) (t : Table) (hk : p.keys.elems.length = p.members.length)
    (F F' : Datum → Option Scalar → R Datum)
    (hagree : ∀ i < p.members.length, p.members.getD i [] ≠ [] →
      F (.table (t.pick ((p.members.getD i []).map some))) (some (p.keys.elems.getD i .absent))
        = F' (.table (t.pick ((p.members.getD i []).map some))) (some (p.keys.elems.getD i .absent)))
    (e e' : Nat → ElemTy → R (Option (List Nat × ElemTy))) (kl kl' : Option Bool)
    (ee ee' : ElemTy → R (Option (List Nat × ElemTy))) :
    eachUnit (.groups .inPlace) (.rowGroups p t) F e kl ee = eachUnit (.groups .inPlace) (.rowGroups p t) F' e' kl' ee' := by
  rw [eachUnit.eq_def (.groups .inPlace) (.rowGroups p t) F e kl ee,
    eachUnit.eq_def (.groups .inPlace) (.rowGroups p t) F' e' kl' ee']
  dsimp only
  rw [rowGroups_zip p t hk, List.mapM_map, List.mapM_map]
  simp only [Function.comp_def]
  congr 1
  apply mapM_congr_mem'
  intro i hi
  have hi := List.mem_range.mp hi
  by_cases he : (p.members.getD i []).isEmpty = true
  · simp only [he, ↓reduceIte]
  · have hne : p.members.getD i [] ≠ [] := by intro h; rw [h] at he; simp at he
    simp only [he, Bool.false_eq_true, ↓reduceIte, hagree i hi hne]

/-- A table's rows at these positions: each column gathered there. -/
theorem pick_some (t : Table) (m : List Nat) :
    t.pick (m.map some) = { cols := t.cols.map fun (n, c) => (n, c.gather m) } := by
  simp [Table.pick, Value.gather, List.flatMap_map]

/-- Distinct groups of a partition share no row. -/
theorem flatten_disjoint (ms : List (List Nat)) (hnd : ms.flatten.Nodup) :
    ∀ i j (hi : i < ms.length) (hj : j < ms.length), i ≠ j → ∀ x ∈ ms[i], x ∉ ms[j] := by
  induction ms with
  | nil => intro i j hi; simp at hi
  | cons a l ih =>
    rw [List.flatten_cons, List.nodup_append] at hnd
    obtain ⟨-, hl, hdis⟩ := hnd
    intro i j hi hj hij x hx hxj
    cases i with
    | zero =>
      cases j with
      | zero => exact hij rfl
      | succ j =>
        simp only [List.getElem_cons_zero, List.getElem_cons_succ] at hx hxj
        exact hdis x hx x (List.mem_flatten.mpr ⟨_, List.getElem_mem _, hxj⟩) rfl
    | succ i =>
      cases j with
      | zero =>
        simp only [List.getElem_cons_zero, List.getElem_cons_succ] at hx hxj
        exact hdis x hxj x (List.mem_flatten.mpr ⟨_, List.getElem_mem _, hx⟩) rfl
      | succ j =>
        simp only [List.getElem_cons_succ] at hx hxj
        simp only [List.length_cons] at hi hj
        exact ih hl i j (by omega) (by omega) (by omega) x hx hxj

/-- Two groups with a row are different lists. -/
theorem members_ne (ms : List (List Nat)) (hnd : ms.flatten.Nodup) (i j : Nat) (hi : i < ms.length)
    (hj : j < ms.length) (hij : i ≠ j) (hne : ms.getD i [] ≠ []) : ms.getD i [] ≠ ms.getD j [] := by
  intro he
  obtain ⟨x, hx⟩ := List.exists_mem_of_ne_nil _ hne
  have hx' : x ∈ ms.getD j [] := he ▸ hx
  simp only [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem hi, List.getElem?_eq_getElem hj,
    Option.getD_some] at hx hx'
  exact flatten_disjoint ms hnd i j hi hj hij x hx hx'

/-- `find?` returns the one element that passes. -/
theorem find?_unique {α : Type} (l : List α) (q : α → Bool) (a : α) (ha : a ∈ l) (hq : q a = true)
    (hu : ∀ x ∈ l, q x = true → x = a) : l.find? q = some a := by
  induction l with
  | nil => simp at ha
  | cons b l ih =>
    by_cases hb : q b = true
    · rw [List.find?_cons_of_pos hb, hu b List.mem_cons_self hb]
    · rw [List.find?_cons_of_neg hb]
      rcases List.mem_cons.mp ha with h | h
      · subst h; exact absurd hq hb
      · exact ih h (fun x hx => hu x (List.mem_cons_of_mem _ hx))

/-- Keeping the somes of an `if`: a filter, then a map. -/
theorem filterMap_ite {α β : Type} (l : List α) (q : α → Bool) (h : α → β) :
    l.filterMap (fun i => if q i then none else some (h i)) = (l.filter fun i => !q i).map h := by
  induction l with
  | nil => rfl
  | cons a l ih =>
    by_cases hq : q a = true
    · simp [hq, ih]
    · simp [hq, ih]

/-- A loop that gives each name its pair. -/
theorem mapM_pair_ok {β : Type} (names : List String) (f : String → R (String × β)) (P : String → β → Prop)
    (h : ∀ n ∈ names, ∃ y, f n = .ok (n, y) ∧ P n y) :
    ∃ ys, names.mapM f = .ok ys ∧ ys.map (·.1) = names ∧ ∀ x ∈ ys, P x.1 x.2 := by
  induction names with
  | nil => exact ⟨[], rfl, rfl, by simp⟩
  | cons n ns ih =>
    obtain ⟨y, hy, hP⟩ := h n List.mem_cons_self
    obtain ⟨ys, hys, hm, hPs⟩ := ih (fun n' hn' => h n' (List.mem_cons_of_mem _ hn'))
    refine ⟨(n, y) :: ys, ?_, by simp [hm], ?_⟩
    · simp [List.mapM_cons, hy, hys, bind, Except.bind, pure, Except.pure]
    · intro x hx
      rcases List.mem_cons.mp hx with rfl | hx
      · exact hP
      · exact hPs x hx

/-- The groups with a row, by index. -/
def nonemptyIdx (p : Partition) : List Nat :=
  (List.range p.members.length).filter fun i => !(p.members.getD i []).isEmpty

/-- What `each` hands the table scatter: group i's result, or nothing for a
group with no row. -/
def tableResults (p : Partition) (sv : Nat → Table) : List (Option Datum) :=
  (List.range p.members.length).map fun i => if (p.members.getD i []).isEmpty then none else some (.table (sv i))

theorem zip_tableResults (p : Partition) (sv : Nat → Table) :
    p.members.zip (tableResults p sv) = (List.range p.members.length).map fun i =>
      (p.members.getD i [], if (p.members.getD i []).isEmpty then none else some (Datum.table (sv i))) := by
  apply List.ext_getElem (by simp [tableResults])
  intro i h1 h2
  have hi : i < p.members.length := by simpa using h2
  simp [tableResults, List.getD_eq_getElem?_getD, List.getElem?_eq_getElem hi]

theorem filled_tableResults (p : Partition) (sv : Nat → Table) :
    (p.members.zip (tableResults p sv)).filterMap (fun (m, r) => r.map (m, ·))
      = (nonemptyIdx p).map fun i => (p.members.getD i [], Datum.table (sv i)) := by
  rw [zip_tableResults, List.filterMap_map]
  rw [show ((fun (x : List Nat × Option Datum) => match x with | (m, r) => r.map (m, ·)) ∘ fun i =>
      (p.members.getD i [], if (p.members.getD i []).isEmpty then none else some (Datum.table (sv i))))
      = fun i => if (p.members.getD i []).isEmpty then none else some (p.members.getD i [], Datum.table (sv i)) by
    funext i
    cases h : (p.members.getD i []).isEmpty <;>
      simp only [Function.comp_apply, h, Bool.false_eq_true, ↓reduceIte, Option.map_some, Option.map_none]]
  exact filterMap_ite _ _ _

theorem mem_nonemptyIdx (p : Partition) (i : Nat) :
    i ∈ nonemptyIdx p ↔ i < p.members.length ∧ p.members.getD i [] ≠ [] := by
  simp [nonemptyIdx, List.mem_filter, List.mem_range]

/-- Each column's results, as the table scatter lines them up: a group with a
row finds its own result, since groups with rows are distinct lists. -/
theorem col_at (p : Partition) (hnd : p.members.flatten.Nodup) (col : Nat → Value) (fb : Value)
    (i : Nat) (hi : i < p.members.length) (hne : p.members.getD i [] ≠ []) :
    (((p.members.map fun m => ((((nonemptyIdx p).map fun i => (p.members.getD i [], col i)).find?
        (fun x => x.fst == m)).map (fun x => x.snd))).zip p.members).map
        (fun x => x.fst.getD { fb with shape := x.snd.length :: List.drop 1 fb.shape, elems := [] })).getD i default
      = col i := by
  have hgi : p.members[i] = p.members.getD i [] := by
    simp [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem hi]
  have hfind : (((nonemptyIdx p).map fun i => (p.members.getD i [], col i)).find? (fun x => x.fst == p.members.getD i []))
      = some (p.members.getD i [], col i) := by
    apply find?_unique
    · exact List.mem_map.mpr ⟨i, (mem_nonemptyIdx p i).mpr ⟨hi, hne⟩, rfl⟩
    · simp
    · intro x hx hq
      obtain ⟨j, hj, rfl⟩ := List.mem_map.mp hx
      obtain ⟨hjl, hjne⟩ := (mem_nonemptyIdx p j).mp hj
      simp only [beq_iff_eq] at hq
      by_cases hij : j = i
      · subst hij; rfl
      · exact absurd hq (members_ne p.members hnd j i hjl hi hij hjne)
  rw [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem (by simpa using hi), Option.getD_some]
  simp only [List.getElem_map, List.getElem_zip, hgi]
  rw [hfind]
  rfl

/-- The check each group's result table passes: it is a table with one row per
row of its group. -/
theorem tables_check (p : Partition) (sv : Nat → Table)
    (hrows : ∀ i < p.members.length, p.members.getD i [] ≠ [] → (sv i).rows = (p.members.getD i []).length)
    (f : List Nat × Datum → R (List Nat × Table))
    (hf : ∀ i ∈ nonemptyIdx p, (sv i).rows = (p.members.getD i []).length →
      f (p.members.getD i [], Datum.table (sv i)) = pure (p.members.getD i [], sv i)) :
    ((nonemptyIdx p).map fun i => (p.members.getD i [], Datum.table (sv i))).mapM f
      = pure ((nonemptyIdx p).map fun i => (p.members.getD i [], sv i)) := by
  rw [List.mapM_map, mapM_congr_mem' (g := fun i => pure (p.members.getD i [], sv i)) _ (fun i hi => by
    obtain ⟨hil, hine⟩ := (mem_nonemptyIdx p i).mp hi
    exact hf i hi (hrows i hil hine)), List.mapM_pure]

/-- A loop that gives each name its pair, then the table of them. -/
theorem mapM_pair_table (names : List String) (F : String → R (String × Value)) (P : String → Value → Prop)
    (Q : List (String × Value) → Prop)
    (h : ∀ n ∈ names, ∃ y, F n = .ok (n, y) ∧ P n y)
    (hQ : ∀ ys : List (String × Value), ys.map (·.1) = names → (∀ x ∈ ys, P x.1 x.2) → Q ys) :
    ∃ ys, (names.mapM F >>= fun cols => (pure { cols := cols } : R Table)) = .ok { cols := ys } ∧ Q ys := by
  obtain ⟨ys, hys, hm, hP⟩ := mapM_pair_ok names F P h
  exact ⟨ys, by rw [hys]; rfl, hQ ys hm hP⟩

/-- One named column of the table scatter: `scatter_gather`, with each group's
result named by index, and given back typed (D108). -/
theorem scatter_named (p : Partition) (n : String) (fb : Value) (rs : List Value) (c : List Nat) (τ : ElemTy)
    (col : Nat → Value) (hnd : p.members.flatten.Nodup) (hlt : ∀ m ∈ p.members, ∀ j ∈ m, j < p.size)
    (hpos : ∃ i < p.members.length, p.members.getD i [] ≠ [])
    (hlen : rs.length = p.members.length)
    (hat : ∀ i < p.members.length, p.members.getD i [] ≠ [] → rs.getD i default = col i)
    (hT : ∀ i < p.members.length, p.members.getD i [] ≠ [] → Typed ((p.members.getD i []).length :: c) τ (col i)) :
    ∃ y, (scatterRows p fb rs >>= fun v => (pure (n, v) : R (String × Value))) = .ok (n, y)
      ∧ y.shape = p.size :: c ∧ y.ty = τ
      ∧ (∀ i < p.members.length, p.members.getD i [] ≠ [] →
          y.gather (p.members.getD i []) = { col i with typed := true })
      ∧ ∀ r < p.size, (y.item r).elems.length = prodNat c := by
  have hzipmem : ∀ i < p.members.length, (p.members.getD i [], rs.getD i default) ∈ p.members.zip rs := by
    intro i hi
    apply List.mem_iff_getElem.mpr
    refine ⟨i, by simp [hlen, hi], ?_⟩
    simp [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem hi, List.getElem?_eq_getElem (show i < rs.length by omega)]
  have hmem : ∀ m r, (m, r) ∈ p.members.zip rs → ∃ i < p.members.length, m = p.members.getD i [] ∧ r = rs.getD i default := by
    intro m r hmr
    obtain ⟨k, hk, he⟩ := List.mem_iff_getElem.mp hmr
    have hk1 : k < p.members.length := by simp at hk; omega
    have hk2 : k < rs.length := by omega
    refine ⟨k, hk1, ?_, ?_⟩
    · simp only [List.getElem_zip, Prod.mk.injEq] at he
      simp [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem hk1, he.1]
    · simp only [List.getElem_zip, Prod.mk.injEq] at he
      simp [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem hk2, he.2]
  obtain ⟨i0, hi0, hne0⟩ := hpos
  have hTz : ∀ m r, (m, r) ∈ p.members.zip rs → m ≠ [] → Typed (m.length :: c) τ r := fun m r hmr hm => by
    obtain ⟨i, hi, rfl, rfl⟩ := hmem m r hmr
    rw [hat i hi hm]; exact hT i hi hm
  obtain ⟨y, hy, hys, hyt, hg, hsc⟩ := scatter_gather p fb rs c τ hlen ⟨_, _, hzipmem i0 hi0, hne0⟩ hnd hlt hTz
  refine ⟨y, by rw [hy]; rfl, hys, hyt, fun i hi hne => ?_, fun r hr => ?_⟩
  · rw [← hat i hi hne]
    exact hg _ _ (hzipmem i hi) hne
  · have := scattered_item_len p rs c τ hTz r hr
    rw [← hsc, hys] at this
    simpa using this

/-- The table scatter, in closed form: when each group with a row gives back a
table of its rows with one schema (the names, each column of one cell shape
and type), every column of the result is the groups' columns, each in its
group's rows, typed (D108). -/
theorem scatter_tables (p : Partition) (t : Table) (hpos : ∃ i < p.members.length, p.members.getD i [] ≠ [])
    (hnd : p.members.flatten.Nodup) (hlt : ∀ m ∈ p.members, ∀ j ∈ m, j < p.size)
    (sv : Nat → Table) (names : List String) (cs : String → List Nat) (τs : String → ElemTy)
    (hrows : ∀ i < p.members.length, p.members.getD i [] ≠ [] → (sv i).rows = (p.members.getD i []).length)
    (hnames : ∀ i < p.members.length, p.members.getD i [] ≠ [] → (sv i).cols.map (·.1) = names)
    (hT : ∀ i < p.members.length, p.members.getD i [] ≠ [] → ∀ n ∈ names,
      Typed ((p.members.getD i []).length :: cs n) (τs n) (((sv i).cols.lookup n).getD default)) :
    ∃ ys, scatterTableRows p t (tableResults p sv) = .ok { cols := ys } ∧ ys.map (·.1) = names
      ∧ ∀ x ∈ ys, x.2.shape = p.size :: cs x.1 ∧ x.2.ty = τs x.1
        ∧ (∀ i < p.members.length, p.members.getD i [] ≠ [] →
            x.2.gather (p.members.getD i []) = { ((sv i).cols.lookup x.1).getD default with typed := true })
        ∧ ∀ r < p.size, (x.2.item r).elems.length = prodNat (cs x.1) := by
  obtain ⟨i0, hi0, hne0⟩ := hpos
  obtain ⟨j0, rest, h0⟩ : ∃ j0 rest, nonemptyIdx p = j0 :: rest := by
    cases h : nonemptyIdx p with
    | nil =>
      have : i0 ∈ nonemptyIdx p := (mem_nonemptyIdx p i0).mpr ⟨hi0, hne0⟩
      rw [h] at this; simp at this
    | cons j rest => exact ⟨j, rest, rfl⟩
  obtain ⟨hj0, hjne0⟩ := (mem_nonemptyIdx p j0).mp (by rw [h0]; exact List.mem_cons_self)
  have hhead : ((nonemptyIdx p).map fun i => (p.members.getD i [], sv i)).head? = some (p.members.getD j0 [], sv j0) := by
    rw [h0]; rfl
  have hall : ((nonemptyIdx p).map fun i => (p.members.getD i [], sv i)).all
      (fun x => x.snd.cols.map (fun x => x.fst) == names) = true := by
    rw [List.all_eq_true]
    intro x hx
    obtain ⟨i, hi, rfl⟩ := List.mem_map.mp hx
    obtain ⟨hil, hine⟩ := (mem_nonemptyIdx p i).mp hi
    simp [hnames i hil hine]
  unfold scatterTableRows
  rw [filled_tableResults]
  simp only []
  rw [tables_check p sv hrows _ (fun i _ h => by simp only [h, beq_self_eq_true, ↓reduceIte])]
  simp only [pure_bind]
  rw [hhead]
  simp only [hnames j0 hj0 hjne0, hall, ↓reduceIte, List.map_map, Function.comp_def]
  refine mapM_pair_table names _ (fun n y => y.shape = p.size :: cs n ∧ y.ty = τs n
      ∧ (∀ i < p.members.length, p.members.getD i [] ≠ [] →
          y.gather (p.members.getD i []) = { ((sv i).cols.lookup n).getD default with typed := true })
      ∧ ∀ r < p.size, (y.item r).elems.length = prodNat (cs n)) _
    (fun n hn => ?_) (fun ys hm hP => ⟨hm, hP⟩)
  exact scatter_named p n _ _ (cs n) (τs n) (fun i => ((sv i).cols.lookup n).getD default) hnd hlt
    ⟨i0, hi0, hne0⟩ (by simp) (fun i hi hne => col_at p hnd _ _ i hi hne) (fun i hi hne => hT i hi hne n hn)

/-- A table whose names are distinct is its names, each with its column. -/
theorem cols_eq_lookup (cols : List (String × Value)) (h : (cols.map (·.1)).Nodup) :
    cols = (cols.map (·.1)).map fun n => (n, (cols.lookup n).getD default) := by
  induction cols with
  | nil => rfl
  | cons a rest ih =>
    obtain ⟨a, v⟩ := a
    rw [List.map_cons, List.nodup_cons] at h
    obtain ⟨ha, hrest⟩ := h
    simp only [List.map_cons, List.lookup_cons, beq_self_eq_true, Option.getD_some, List.cons.injEq, true_and]
    conv => lhs; rw [ih hrest]
    apply List.map_congr_left
    intro n hn
    have hne : n ≠ a := fun he => ha (he ▸ hn)
    have hb : (n == a) = false := by simp [hne]
    simp only [hb]

/-- One dispatch over a table's rows, in closed form. -/
theorem each_table_dispatch (p : Partition) (t : Table) (hk : p.keys.elems.length = p.members.length)
    (hpos : ∃ i < p.members.length, p.members.getD i [] ≠ [])
    (hnd : p.members.flatten.Nodup) (hlt : ∀ m ∈ p.members, ∀ j ∈ m, j < p.size)
    (F : Datum → Option Scalar → R Datum) (sv : Nat → Table) (names : List String) (cs : String → List Nat)
    (τs : String → ElemTy)
    (hF : ∀ i < p.members.length, p.members.getD i [] ≠ [] →
      F (.table (t.pick ((p.members.getD i []).map some))) (some (p.keys.elems.getD i .absent)) = pure (.table (sv i)))
    (hrows : ∀ i < p.members.length, p.members.getD i [] ≠ [] → (sv i).rows = (p.members.getD i []).length)
    (hnames : ∀ i < p.members.length, p.members.getD i [] ≠ [] → (sv i).cols.map (·.1) = names)
    (hT : ∀ i < p.members.length, p.members.getD i [] ≠ [] → ∀ n ∈ names,
      Typed ((p.members.getD i []).length :: cs n) (τs n) (((sv i).cols.lookup n).getD default))
    (e : Nat → ElemTy → R (Option (List Nat × ElemTy))) (kl : Option Bool) (ee : ElemTy → R (Option (List Nat × ElemTy))) :
    ∃ ys, eachUnit (.groups .inPlace) (.rowGroups p t) F e kl ee = pure (.table { cols := ys }) ∧ ys.map (·.1) = names
      ∧ ∀ x ∈ ys, x.2.shape = p.size :: cs x.1 ∧ x.2.ty = τs x.1
        ∧ (∀ i < p.members.length, p.members.getD i [] ≠ [] →
            x.2.gather (p.members.getD i []) = { ((sv i).cols.lookup x.1).getD default with typed := true })
        ∧ ∀ r < p.size, (x.2.item r).elems.length = prodNat (cs x.1) := by
  obtain ⟨ys, hys, hm, hP⟩ := scatter_tables p t hpos hnd hlt sv names cs τs hrows hnames hT
  refine ⟨ys, ?_, hm, hP⟩
  rw [eachUnit.eq_def (.groups .inPlace) (.rowGroups p t) F e kl ee]
  dsimp only
  rw [rowGroups_zip p t hk, List.mapM_map]
  simp only [Function.comp_def]
  rw [mapM_congr_mem' (g := fun i => pure (if (p.members.getD i []).isEmpty then none
      else some (Datum.table (sv i)))) _ (fun i hi => by
    have hi := List.mem_range.mp hi
    by_cases he : (p.members.getD i []).isEmpty = true
    · simp only [he, ↓reduceIte]
    · have hne : p.members.getD i [] ≠ [] := by intro h; rw [h] at he; simp at he
      simp only [he, Bool.false_eq_true, ↓reduceIte, hF i hi hne, pure_bind]), List.mapM_pure, pure_bind]
  rw [show ((List.range p.members.length).map fun i => if (p.members.getD i []).isEmpty then none
      else some (Datum.table (sv i))) = tableResults p sv from rfl, hys]
  rfl

/-- Restoration is exact over a table's rows (§4.8, D73): the result's rows of
each group with a row are that group's result table, each column typed (D108:
the scatter computes its columns), and it has the data's rows. -/
theorem table_dispatch_pick (p : Partition) (t : Table) (hk : p.keys.elems.length = p.members.length)
    (hpos : ∃ i < p.members.length, p.members.getD i [] ≠ [])
    (hnd : p.members.flatten.Nodup) (hlt : ∀ m ∈ p.members, ∀ j ∈ m, j < p.size)
    (F : Datum → Option Scalar → R Datum) (sv : Nat → Table) (names : List String) (cs : String → List Nat)
    (τs : String → ElemTy) (hnodup : names.Nodup)
    (hF : ∀ i < p.members.length, p.members.getD i [] ≠ [] →
      F (.table (t.pick ((p.members.getD i []).map some))) (some (p.keys.elems.getD i .absent)) = pure (.table (sv i)))
    (hrows : ∀ i < p.members.length, p.members.getD i [] ≠ [] → (sv i).rows = (p.members.getD i []).length)
    (hnames : ∀ i < p.members.length, p.members.getD i [] ≠ [] → (sv i).cols.map (·.1) = names)
    (hT : ∀ i < p.members.length, p.members.getD i [] ≠ [] → ∀ n ∈ names,
      Typed ((p.members.getD i []).length :: cs n) (τs n) (((sv i).cols.lookup n).getD default))
    (e : Nat → ElemTy → R (Option (List Nat × ElemTy))) (kl : Option Bool) (ee : ElemTy → R (Option (List Nat × ElemTy))) :
    ∃ T, eachUnit (.groups .inPlace) (.rowGroups p t) F e kl ee = pure (.table T) ∧ T.rows = p.size
      ∧ ∀ i < p.members.length, p.members.getD i [] ≠ [] →
          T.pick ((p.members.getD i []).map some)
            = { cols := (sv i).cols.map fun nc => (nc.1, { nc.2 with typed := true }) } := by
  obtain ⟨ys, hy, hm, hP⟩ := each_table_dispatch p t hk hpos hnd hlt F sv names cs τs hF hrows hnames hT e kl ee
  obtain ⟨i0, hi0, hne0⟩ := hpos
  refine ⟨{ cols := ys }, hy, ?_, fun i hi hne => ?_⟩
  · -- The first column has the data's rows, and there is one: a group's
    -- result with no columns would have no rows.
    cases ys with
    | nil =>
      have h0 := hrows i0 hi0 hne0
      have hn := hnames i0 hi0 hne0
      simp only [List.map_nil] at hm
      rw [← hm, List.map_eq_nil_iff] at hn
      simp only [Table.rows, hn, List.head?_nil, Option.map_none, Option.getD_none] at h0
      exact absurd (List.eq_nil_of_length_eq_zero h0.symm) hne0
    | cons x rest =>
      simp [Table.rows, (hP x List.mem_cons_self).1]
  · rw [pick_some]
    have hn := hnames i hi hne
    have hcols : (sv i).cols = (ys.map (·.1)).map (fun n => (n, ((sv i).cols.lookup n).getD default)) := by
      rw [hm, ← hn]; exact cols_eq_lookup (sv i).cols (hn ▸ hnodup)
    have hPi : ∀ x ∈ ys,
        x.2.gather (p.members.getD i []) = { ((sv i).cols.lookup x.1).getD default with typed := true } :=
      fun x hx => (hP x hx).2.2.1 i hi hne
    cases hsv : sv i with
    | mk svc =>
      simp only [hsv] at hcols hPi
      simp only [Table.mk.injEq]
      rw [hcols, List.map_map, List.map_map]
      apply List.map_congr_left
      intro x hx
      obtain ⟨n, c⟩ := x
      exact Prod.ext rfl (hPi (n, c) hx)

/-- An operand that ignores its key gives a dispatch over a table's rows that
depends only on the partition's rows (§6.11). -/
theorem table_ignores_keys (p p' : Partition) (t : Table) (hmem : p'.members = p.members) (hsize : p'.size = p.size)
    (hk : p.keys.elems.length = p.members.length) (hk' : p'.keys.elems.length = p'.members.length)
    (F : Datum → Option Scalar → R Datum) (hF : ∀ u k k', F u k = F u k')
    (e : Nat → ElemTy → R (Option (List Nat × ElemTy))) (kl : Option Bool) (ee : ElemTy → R (Option (List Nat × ElemTy))) :
    eachUnit (.groups .inPlace) (.rowGroups p t) F e kl ee = eachUnit (.groups .inPlace) (.rowGroups p' t) F e kl ee := by
  rw [eachUnit.eq_def (.groups .inPlace) (.rowGroups p t) F e kl ee,
    eachUnit.eq_def (.groups .inPlace) (.rowGroups p' t) F e kl ee]
  dsimp only
  rw [rowGroups_zip p t hk, rowGroups_zip p' t hk', List.mapM_map, List.mapM_map]
  simp only [Function.comp_def]
  obtain ⟨k1, m1, s1⟩ := p
  obtain ⟨k2, m2, s2⟩ := p'
  simp only at hmem hsize ⊢
  subst hmem hsize
  congr 1
  apply mapM_congr_mem'
  intro i _
  by_cases he : (m2.getD i []).isEmpty = true
  · simp only [he, ↓reduceIte]
  · simp only [he, Bool.false_eq_true, ↓reduceIte]
    rw [hF _ (some (k1.elems.getD i .absent)) (some (k2.elems.getD i .absent))]

/-- The error rule over a table's rows (§17.7, D88): the first failing
group's error, in the partition's group order. -/
theorem table_first_failing_group (p : Partition) (t : Table) (hk : p.keys.elems.length = p.members.length)
    (F : Datum → Option Scalar → R Datum) (i0 : Nat) (hi0 : i0 < p.members.length) (hne0 : p.members.getD i0 [] ≠ [])
    (err : KErr)
    (hfail : F (.table (t.pick ((p.members.getD i0 []).map some))) (some (p.keys.elems.getD i0 .absent)) = .error err)
    (hok : ∀ i < i0, p.members.getD i [] ≠ [] →
      ∃ v, F (.table (t.pick ((p.members.getD i []).map some))) (some (p.keys.elems.getD i .absent)) = .ok v)
    (e : Nat → ElemTy → R (Option (List Nat × ElemTy))) (kl : Option Bool) (ee : ElemTy → R (Option (List Nat × ElemTy))) :
    eachUnit (.groups .inPlace) (.rowGroups p t) F e kl ee = .error err := by
  rw [eachUnit.eq_def (.groups .inPlace) (.rowGroups p t) F e kl ee]
  dsimp only
  rw [rowGroups_zip p t hk, List.mapM_map]
  simp only [Function.comp_def]
  have hfalse0 : (p.members.getD i0 []).isEmpty = false := by simpa using hne0
  rw [mapM_range_first_error _ _ i0 hi0 err (by simp only [hfalse0, Bool.false_eq_true, ↓reduceIte, hfail]; rfl)
    (fun i hi => by
      by_cases he : (p.members.getD i []).isEmpty = true
      · simp only [he, ↓reduceIte]; exact ⟨_, rfl⟩
      · have hne : p.members.getD i [] ≠ [] := by intro h; rw [h] at he; simp at he
        obtain ⟨v, hv⟩ := hok i hi hne
        simp only [he, Bool.false_eq_true, ↓reduceIte, hv]; exact ⟨some v, rfl⟩)]
  rfl

theorem mapM_ok_getElem {α β : Type} (f : α → R β) (l : List α) (r : List β) (h : l.mapM f = .ok r) :
    ∀ k (hk : k < l.length) (hk' : k < r.length), f l[k] = .ok r[k] := by
  induction l generalizing r with
  | nil => intro k hk; simp at hk
  | cons a l ih =>
    rw [List.mapM_cons] at h
    cases ha : f a with
    | error e => rw [ha] at h; cases h
    | ok b =>
      rw [ha] at h
      cases hl : l.mapM f with
      | error e => simp [hl, bind, Except.bind] at h
      | ok bs =>
        simp only [hl, bind, Except.bind, pure, Except.pure, Except.ok.injEq] at h
        subst h
        intro k hk hk'
        cases k with
        | zero => simpa using ha
        | succ k => simpa using ih bs hl k (by simpa using hk) (by simpa using hk')

/-- A loop whose steps keep each pair's first part keeps every first part. -/
theorem mapM_ok_fst {β γ δ : Type} (f : β × γ → R (β × δ)) (l : List (β × γ)) (r : List (β × δ))
    (h : l.mapM f = .ok r) (hf : ∀ x y, f x = .ok y → y.1 = x.1) : ∀ x ∈ l, ∃ y ∈ r, y.1 = x.1 := by
  intro x hx
  obtain ⟨k, hk, rfl⟩ := List.mem_iff_getElem.mp hx
  have hlen := mapM_ok_length f l r h
  have hk' : k < r.length := by omega
  exact ⟨r[k], List.getElem_mem hk', hf _ _ (mapM_ok_getElem f l r h k hk hk')⟩

theorem getD_of_isSome {α : Type} (o : Option α) (a b : α) (h : o.isSome) : o.getD a = o.getD b := by
  cases o with
  | none => simp at h
  | some v => rfl

theorem filter_ne_nil_of_getElem (l : List (List Nat × Value)) (i : Nat) (hi : i < l.length) (h : l[i].1 ≠ []) :
    (l.filter fun (m, _) => !m.isEmpty) ≠ [] := by
  apply List.ne_nil_of_mem (a := l[i])
  apply List.mem_filter.mpr
  refine ⟨List.getElem_mem hi, ?_⟩
  generalize l[i] = x at h ⊢
  obtain ⟨m, v⟩ := x
  simpa using h

/-- The table scatter reads the data table only when no group has a result:
a group with a row finds its own column, and the scatter ignores the empty
groups' placeholders (`scatterRows_congr`). -/
theorem scatterTableRows_indep (p : Partition) (t t' : Table) (rs : List (Option Datum))
    (hlen : rs.length = p.members.length)
    (hsome : ∀ i < p.members.length, p.members.getD i [] ≠ [] → (rs.getD i none).isSome)
    (hpos : ∃ i < p.members.length, p.members.getD i [] ≠ []) :
    scatterTableRows p t rs = scatterTableRows p t' rs := by
  unfold scatterTableRows
  dsimp only
  apply bind_congr_ok
  intro tables htab
  -- Every group with a row has its table among the results.
  have hcover : ∀ i < p.members.length, p.members.getD i [] ≠ [] → ∃ y ∈ tables, y.1 = p.members.getD i [] := by
    intro i hi hne
    obtain ⟨d, hd⟩ := Option.isSome_iff_exists.mp (hsome i hi hne)
    have hi' : i < rs.length := by omega
    have hmem : (p.members.getD i [], d) ∈ (p.members.zip rs).filterMap (fun x => Option.map (fun x_1 => (x.fst, x_1)) x.snd) := by
      apply List.mem_filterMap.mpr
      refine ⟨(p.members.getD i [], rs.getD i none), ?_, by simp only []; rw [hd]; rfl⟩
      apply List.mem_iff_getElem.mpr
      refine ⟨i, by simp; omega, ?_⟩
      simp [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem hi, List.getElem?_eq_getElem hi']
    exact mapM_ok_fst _ _ _ htab (fun x y hy => by
      obtain ⟨m, r⟩ := x
      simp only at hy
      split at hy
      · split at hy
        · cases hy; rfl
        · cases hy
      · cases hy) _ hmem
  obtain ⟨i0, hi0, hne0⟩ := hpos
  cases tables with
  | nil => obtain ⟨y, hy, -⟩ := hcover i0 hi0 hne0; simp at hy
  | cons a rest =>
    simp only [List.head?_cons]
    by_cases hC : ((a :: rest).all fun x => List.map (fun x => x.fst) x.snd.cols == List.map (fun x => x.fst) a.snd.cols) = true
    · simp only [hC, ↓reduceIte]
      congr 1
      apply mapM_congr_mem'
      intro name _
      congr 1
      apply scatterRows_congr
      · apply filter_zip_agree _ _ _ (by simp)
        intro i h₁ h₂ h₃ hne
        simp only [List.getElem_map, List.getElem_zip]
        apply getD_of_isSome
        rw [Option.isSome_map, List.find?_isSome]
        have hi : i < p.members.length := h₁
        have hgi : p.members[i] = p.members.getD i [] := by
          simp [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem hi]
        obtain ⟨y, hy, hy1⟩ := hcover i hi (by rw [← hgi]; exact hne)
        exact ⟨_, List.mem_map.mpr ⟨y, hy, rfl⟩, by simp [hy1, hgi]⟩
      · apply filter_ne_nil_of_getElem _ i0 (by simp; omega)
        have hgi : p.members[i0] = p.members.getD i0 [] := by
          simp [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem hi0]
        simpa [List.getElem_zip, hgi] using hne0
    · simp only [hC, Bool.false_eq_true, ↓reduceIte]
      rfl

/-- D81's group fusion over a table's rows, for every G: dispatching F, then
dispatching G on the result's groups, is dispatching F then G per group. Each
group's result columns have a type (D108): the scatter gives a column with
none yet back typed, so G could tell the two forms apart. -/
theorem map_map_table_groups (p : Partition) (t : Table) (hk : p.keys.elems.length = p.members.length)
    (hpos : ∃ i < p.members.length, p.members.getD i [] ≠ [])
    (hnd : p.members.flatten.Nodup) (hlt : ∀ m ∈ p.members, ∀ j ∈ m, j < p.size)
    (F G : Datum → Option Scalar → R Datum) (sv : Nat → Table) (names : List String) (cs : String → List Nat)
    (τs : String → ElemTy) (hnodup : names.Nodup)
    (hF : ∀ i < p.members.length, p.members.getD i [] ≠ [] →
      F (.table (t.pick ((p.members.getD i []).map some))) (some (p.keys.elems.getD i .absent)) = pure (.table (sv i)))
    (hrows : ∀ i < p.members.length, p.members.getD i [] ≠ [] → (sv i).rows = (p.members.getD i []).length)
    (hnames : ∀ i < p.members.length, p.members.getD i [] ≠ [] → (sv i).cols.map (·.1) = names)
    (hT : ∀ i < p.members.length, p.members.getD i [] ≠ [] → ∀ n ∈ names,
      Typed ((p.members.getD i []).length :: cs n) (τs n) (((sv i).cols.lookup n).getD default))
    (hColsTyped : ∀ i < p.members.length, p.members.getD i [] ≠ [] → ∀ n ∈ names,
      (((sv i).cols.lookup n).getD default).typed = true)
    (e₁ e₂ e₃ : Nat → ElemTy → R (Option (List Nat × ElemTy))) (k₁ k₂ k₃ : Option Bool)
    (ee₁ ee₂ ee₃ : ElemTy → R (Option (List Nat × ElemTy))) :
    (eachUnit (.groups .inPlace) (.rowGroups p t) F e₁ k₁ ee₁ >>= fun d =>
      groupsOf p d >>= fun g => eachUnit (.groups .inPlace) g G e₂ k₂ ee₂)
      = eachUnit (.groups .inPlace) (.rowGroups p t) (fun u key => F u key >>= fun r => G r key) e₃ k₃ ee₃ := by
  obtain ⟨T, hT1, hTrows, hpick'⟩ :=
    table_dispatch_pick p t hk hpos hnd hlt F sv names cs τs hnodup hF hrows hnames hT e₁ k₁ ee₁
  -- Each group's result columns have a type, so reading them back gives them.
  have hpick : ∀ i < p.members.length, p.members.getD i [] ≠ [] → T.pick ((p.members.getD i []).map some) = sv i := by
    intro i hi hne
    rw [hpick' i hi hne]
    have hn := hnames i hi hne
    have hcols := cols_eq_lookup (sv i).cols (hn ▸ hnodup)
    cases hsv : sv i with
    | mk svc =>
      simp only [hsv] at hcols hn
      simp only [Table.mk.injEq]
      conv => rhs; rw [← List.map_id svc]
      apply List.map_congr_left
      intro x hx
      have hx' : x ∈ (svc.map (·.1)).map fun n => (n, (svc.lookup n).getD default) := hcols ▸ hx
      obtain ⟨n, hnm, rfl⟩ := List.mem_map.mp hx'
      have hty := hColsTyped i hi hne n (hn ▸ hnm)
      rw [hsv] at hty
      rw [with_typed_self _ hty]; rfl
  rw [hT1, pure_bind]
  have hg : groupsOf p (.table T) = pure (.rowGroups p T) := by
    simp [groupsOf, rowCount, hTrows]
  rw [hg, pure_bind]
  rw [eachUnit.eq_def (.groups .inPlace) (.rowGroups p T) G e₂ k₂ ee₂,
    eachUnit.eq_def (.groups .inPlace) (.rowGroups p t) _ e₃ k₃ ee₃]
  dsimp only
  rw [rowGroups_zip p T hk, rowGroups_zip p t hk, List.mapM_map, List.mapM_map]
  simp only [Function.comp_def]
  -- Both sides run G on group i's result table, the left after reading it back.
  let g : Nat → R (Option Datum) := fun i =>
    if (p.members.getD i []).isEmpty then pure none
    else G (.table (sv i)) (some (p.keys.elems.getD i .absent)) >>= fun x => pure (some x)
  rw [mapM_congr_mem' (g := g) _ (fun i hi => by
    have hi := List.mem_range.mp hi
    by_cases he : (p.members.getD i []).isEmpty = true
    · simp only [g, he, ↓reduceIte]
    · have hne : p.members.getD i [] ≠ [] := by intro h; rw [h] at he; simp at he
      simp only [g, he, Bool.false_eq_true, ↓reduceIte, hpick i hi hne])]
  conv => rhs; rw [mapM_congr_mem' (g := g) _ (fun i hi => by
    have hi := List.mem_range.mp hi
    by_cases he : (p.members.getD i []).isEmpty = true
    · simp only [g, he, ↓reduceIte]
    · have hne : p.members.getD i [] ≠ [] := by intro h; rw [h] at he; simp at he
      simp only [g, he, Bool.false_eq_true, ↓reduceIte, hF i hi hne, pure_bind])]
  apply bind_congr_ok
  intro rs hrs
  have hlen : rs.length = p.members.length := by rw [mapM_ok_length _ _ _ hrs]; simp
  rw [scatterTableRows_indep p T t rs hlen (fun i hi hne => by
    have hi' : i < (List.range p.members.length).length := by simpa using hi
    have hstep := mapM_ok_getElem _ _ _ hrs i hi' (by omega)
    have hfalse : (p.members.getD i []).isEmpty = false := by simpa using hne
    simp only [List.getElem_range, g, hfalse, Bool.false_eq_true, ↓reduceIte] at hstep
    rw [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem (by omega), Option.getD_some]
    cases hG : G (.table (sv i)) (some (p.keys.elems.getD i .absent)) with
    | error e => rw [hG] at hstep; cases hstep
    | ok x =>
      rw [hG] at hstep
      simp only [bind, Except.bind, pure, Except.pure, Except.ok.injEq] at hstep
      rw [← hstep]; rfl) hpos]

/-- Tables of the same names stacked along their rows: each name's column is
that column's cells from each table, in order. -/
def stackTables (names : List String) (cs : String → List Nat) (τs : String → ElemTy) (ts : List Table) : Table :=
  { cols := names.map fun n => (n, stackRows (cs n) (τs n) (ts.map fun s => (s.cols.lookup n).getD default)) }

theorem lookup_map_self {β : Type} (names : List String) (f : String → β) (n : String) (h : n ∈ names) :
    (names.map fun n => (n, f n)).lookup n = some (f n) := by
  induction names with
  | nil => simp at h
  | cons a rest ih =>
    by_cases hna : n = a
    · subst hna; simp
    · have hb : (n == a) = false := by simp [hna]
      simp only [List.map_cons, List.lookup_cons, hb]
      exact ih (by simpa [hna] using h)

theorem prodNat_cons (a : Nat) (l : List Nat) : prodNat (a :: l) = a * prodNat l := by
  have := prodNat_append [a] l; rwa [prodNat_single] at this

/-- Rows of one shape and type, stacked, have that shape and type. -/
theorem stackRows_typed (c : List Nat) (τ : ElemTy) (vs : List Value) (h : ∀ v ∈ vs, Typed (1 :: c) τ v) :
    Typed (vs.length :: c) τ (stackRows c τ vs) := by
  refine ⟨rfl, rfl, ?_, ?_⟩
  · simp only [stackRows]
    rw [length_flatMap_const _ _ (prodNat c) (fun v hv => by rw [(h v hv).len, prodNat_cons, Nat.one_mul]),
      prodNat_cons]
  · intro s hs
    obtain ⟨v, hv, hs⟩ := List.mem_flatMap.mp hs
    exact (h v hv).elems s hs

/-- Item j of stacked rows is row j's cells. -/
theorem stackRows_item (c : List Nat) (τ : ElemTy) (vs : List Value) (j : Nat)
    (h : ∀ v ∈ vs, v.elems.length = prodNat c) (hj : j < vs.length) :
    ((stackRows c τ vs).item j).elems = vs[j].elems := by
  have hchunk := chunk_at (vs.map (·.elems)) (prodNat c) j
    (fun l hl => by obtain ⟨v, hv, rfl⟩ := List.mem_map.mp hl; exact h v hv) (by simpa using hj)
  simp only [List.getElem_map] at hchunk
  rw [show (vs.map (·.elems)).flatMap id = vs.flatMap (·.elems) by simp [List.flatMap_map]] at hchunk
  simp only [stackRows, Value.item, List.drop_succ_cons, List.drop_zero]
  exact hchunk

/-- §6.11's factorization over a table's rows, for arms that work row by row:
when F's result on a group is its results on the group's rows alone, stacked,
the dispatch gives each row what F gives that row alone, with its group's
key. Each row's result columns have a type (D108): the scatter gives a
column with none yet back typed. -/
theorem table_dispatch_rowwise (p : Partition) (t : Table) (hk : p.keys.elems.length = p.members.length)
    (hpos : ∃ i < p.members.length, p.members.getD i [] ≠ [])
    (hnd : p.members.flatten.Nodup) (hlt : ∀ m ∈ p.members, ∀ j ∈ m, j < p.size)
    (F : Datum → Option Scalar → R Datum) (names : List String) (cs : String → List Nat) (τs : String → ElemTy)
    (hnodup : names.Nodup) (hne : names ≠ []) (frow : Nat → Table)
    (hrowN : ∀ i < p.members.length, ∀ r ∈ p.members.getD i [], (frow r).cols.map (·.1) = names)
    (hrowT : ∀ i < p.members.length, ∀ r ∈ p.members.getD i [], ∀ n ∈ names,
      Typed (1 :: cs n) (τs n) (((frow r).cols.lookup n).getD default))
    (hrowsTyped : ∀ i < p.members.length, ∀ r ∈ p.members.getD i [], ∀ n ∈ names,
      (((frow r).cols.lookup n).getD default).typed = true)
    (hlocal : ∀ i < p.members.length, p.members.getD i [] ≠ [] →
      F (.table (t.pick ((p.members.getD i []).map some))) (some (p.keys.elems.getD i .absent))
        = pure (.table (stackTables names cs τs ((p.members.getD i []).map frow))))
    (hsingle : ∀ i < p.members.length, ∀ r ∈ p.members.getD i [],
      F (.table (t.pick [some r])) (some (p.keys.elems.getD i .absent)) = pure (.table (frow r)))
    (e : Nat → ElemTy → R (Option (List Nat × ElemTy))) (kl : Option Bool) (ee : ElemTy → R (Option (List Nat × ElemTy))) :
    ∃ T, eachUnit (.groups .inPlace) (.rowGroups p t) F e kl ee = pure (.table T)
      ∧ ∀ i < p.members.length, ∀ r ∈ p.members.getD i [],
          F (.table (t.pick [some r])) (some (p.keys.elems.getD i .absent)) = pure (.table (T.pick [some r])) := by
  let sv : Nat → Table := fun i => stackTables names cs τs ((p.members.getD i []).map frow)
  have hlk : ∀ i n, n ∈ names → ((sv i).cols.lookup n).getD default
      = stackRows (cs n) (τs n) (((p.members.getD i []).map frow).map fun s => (s.cols.lookup n).getD default) := by
    intro i n hn
    simp only [sv, stackTables]
    rw [lookup_map_self names _ n hn, Option.getD_some]
  obtain ⟨n0, ns, rfl⟩ : ∃ n0 ns, names = n0 :: ns := by
    cases names with
    | nil => exact absurd rfl hne
    | cons n0 ns => exact ⟨n0, ns, rfl⟩
  have hrows : ∀ i < p.members.length, p.members.getD i [] ≠ [] → (sv i).rows = (p.members.getD i []).length := by
    intro i _ _
    simp [sv, stackTables, Table.rows, stackRows]
  have hnames : ∀ i < p.members.length, p.members.getD i [] ≠ [] → (sv i).cols.map (·.1) = n0 :: ns := by
    intro i _ _
    simp [sv, stackTables, List.map_map, Function.comp_def]
  have hT : ∀ i < p.members.length, p.members.getD i [] ≠ [] → ∀ n ∈ n0 :: ns,
      Typed ((p.members.getD i []).length :: cs n) (τs n) (((sv i).cols.lookup n).getD default) := by
    intro i hi _ n hn
    rw [hlk i n hn]
    have := stackRows_typed (cs n) (τs n) (((p.members.getD i []).map frow).map fun s => (s.cols.lookup n).getD default)
      (fun v hv => by
        obtain ⟨s, hs, rfl⟩ := List.mem_map.mp hv
        obtain ⟨r, hr, rfl⟩ := List.mem_map.mp hs
        exact hrowT i hi r hr n hn)
    simpa using this
  obtain ⟨ys, hy, hm, hP⟩ := each_table_dispatch p t hk hpos hnd hlt F sv (n0 :: ns) cs τs hlocal hrows hnames hT e kl ee
  refine ⟨{ cols := ys }, hy, fun i hi r hr => ?_⟩
  rw [hsingle i hi r hr]
  have hmne : p.members.getD i [] ≠ [] := by intro h; rw [h] at hr; simp at hr
  have hmem : p.members.getD i [] ∈ p.members := by
    simp only [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem hi, Option.getD_some]; exact List.getElem_mem hi
  obtain ⟨j, hj, hrj⟩ := List.mem_iff_getElem.mp hr
  -- Row r of each column is row r of F's result on r alone.
  have hcol : ∀ x ∈ ys, x.2.gather [r] = ((frow r).cols.lookup x.1).getD default := by
    intro x hx
    obtain ⟨hxs, hxt, hxg, hxl⟩ := hP x hx
    have hn : x.1 ∈ n0 :: ns := by rw [← hm]; exact List.mem_map.mpr ⟨x, hx, rfl⟩
    have hg := hxg i hi hmne
    rw [hlk i x.1 hn] at hg
    -- The scattered column is typed, as its gather shows.
    have hxty : x.2.typed = true := by simpa [Value.gather] using congrArg Value.typed hg
    have hit := gather_item x.2 (p.members.getD i []) j hj (fun q hq => by
      rw [hxs]; simpa using hxl q (hlt _ hmem q hq))
    rw [hg, hrj] at hit
    have hcell := hrowT i hi r hr x.1 hn
    have hcty := hrowsTyped i hi r hr x.1 hn
    have hitem : (x.2.item r).elems = (((frow r).cols.lookup x.1).getD default).elems := by
      rw [show (x.2.item r).elems = ((stackRows (cs x.1) (τs x.1) (((p.members.getD i []).map frow).map
          fun s => (s.cols.lookup x.1).getD default)).item j).elems by rw [← hit]; rfl]
      rw [stackRows_item _ _ _ j (fun v hv => by
        obtain ⟨s, hs, rfl⟩ := List.mem_map.mp hv
        obtain ⟨r', hr', rfl⟩ := List.mem_map.mp hs
        rw [(hrowT i hi r' hr' x.1 hn).len, prodNat_cons, Nat.one_mul]) (by simpa using hj)]
      simp only [List.getElem_map]
      rw [hrj]
    generalize ((frow r).cols.lookup x.1).getD default = v at hcell hcty hitem ⊢
    obtain ⟨vs, vt, ve, vtp⟩ := v
    obtain ⟨hs1, ht1, -, -⟩ := hcell
    simp only at hs1 ht1 hcty hitem
    subst hs1 ht1 hcty
    simp [Value.gather, hxs, hxt, hxty, hitem]
  congr 2
  rw [show [some r] = [r].map some from rfl, pick_some]
  cases hf : frow r with
  | mk fcols =>
    have hfn : fcols.map (·.1) = n0 :: ns := by have := hrowN i hi r hr; rw [hf] at this; exact this
    have hfeq := cols_eq_lookup fcols (hfn ▸ hnodup)
    simp only [hf] at hcol
    simp only [Table.mk.injEq]
    rw [hfeq, hfn, ← hm, List.map_map]
    symm
    apply List.map_congr_left
    intro x hx
    obtain ⟨n, c⟩ := x
    exact Prod.ext rfl (hcol (n, c) hx)

/-- §6.11's if-conversion over a table's rows: when every key's arm, run on the
whole table, succeeds and works row by row there, row r of the dispatch is row
r of its key's arm's run on the whole table. Each row's result columns have a
type, as in the factorization (D108). -/
theorem table_if_conversion (p : Partition) (t : Table) (hk : p.keys.elems.length = p.members.length)
    (hpos : ∃ i < p.members.length, p.members.getD i [] ≠ [])
    (hnd : p.members.flatten.Nodup) (hlt : ∀ m ∈ p.members, ∀ j ∈ m, j < p.size)
    (F : Datum → Option Scalar → R Datum) (names : List String) (cs : String → List Nat) (τs : String → ElemTy)
    (hnodup : names.Nodup) (hne : names ≠ []) (frow : Nat → Table)
    (hrowN : ∀ i < p.members.length, ∀ r ∈ p.members.getD i [], (frow r).cols.map (·.1) = names)
    (hrowT : ∀ i < p.members.length, ∀ r ∈ p.members.getD i [], ∀ n ∈ names,
      Typed (1 :: cs n) (τs n) (((frow r).cols.lookup n).getD default))
    (hrowsTyped : ∀ i < p.members.length, ∀ r ∈ p.members.getD i [], ∀ n ∈ names,
      (((frow r).cols.lookup n).getD default).typed = true)
    (hlocal : ∀ i < p.members.length, p.members.getD i [] ≠ [] →
      F (.table (t.pick ((p.members.getD i []).map some))) (some (p.keys.elems.getD i .absent))
        = pure (.table (stackTables names cs τs ((p.members.getD i []).map frow))))
    (hsingle : ∀ i < p.members.length, ∀ r ∈ p.members.getD i [],
      F (.table (t.pick [some r])) (some (p.keys.elems.getD i .absent)) = pure (.table (frow r)))
    (hwhole : ∀ i < p.members.length, ∃ W, F (.table t) (some (p.keys.elems.getD i .absent)) = pure (.table W)
      ∧ ∀ r < p.size, F (.table (t.pick [some r])) (some (p.keys.elems.getD i .absent)) = pure (.table (W.pick [some r])))
    (e : Nat → ElemTy → R (Option (List Nat × ElemTy))) (kl : Option Bool) (ee : ElemTy → R (Option (List Nat × ElemTy))) :
    ∃ T, eachUnit (.groups .inPlace) (.rowGroups p t) F e kl ee = pure (.table T)
      ∧ ∀ i < p.members.length, ∀ r ∈ p.members.getD i [],
          ∃ W, F (.table t) (some (p.keys.elems.getD i .absent)) = pure (.table W) ∧ T.pick [some r] = W.pick [some r] := by
  obtain ⟨T, hT, hrow⟩ :=
    table_dispatch_rowwise p t hk hpos hnd hlt F names cs τs hnodup hne frow hrowN hrowT hrowsTyped hlocal hsingle e kl ee
  refine ⟨T, hT, fun i hi r hr => ?_⟩
  have hmem : p.members.getD i [] ∈ p.members := by
    simp only [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem hi, Option.getD_some]; exact List.getElem_mem hi
  obtain ⟨W, hW, hWrow⟩ := hwhole i hi
  refine ⟨W, hW, ?_⟩
  have h1 := hrow i hi r hr
  rw [hWrow r (hlt _ hmem r hr)] at h1
  simp only [pure, Except.pure, Except.ok.injEq, Datum.table.injEq] at h1
  exact h1.symm

/-! ### The hypotheses can be met

The identity operand works row by row, on a one-column table of three rows
partitioned into two groups, so the factorization and the if-conversion
apply. -/

private def pAB : Partition := { keys := Value.vector .sym [.sym "a", .sym "b"], members := [[0, 2], [1]], size := 3 }
private def tX : Table := { cols := [("x", Value.vector .int [.int 1, .int 2, .int 3])] }
private def idOp : Datum → Option Scalar → R Datum := fun u _ => pure u

example (e : Nat → ElemTy → R (Option (List Nat × ElemTy))) (kl : Option Bool) (ee : ElemTy → R (Option (List Nat × ElemTy))) :
    ∃ T, eachUnit (.groups .inPlace) (.rowGroups pAB tX) idOp e kl ee = pure (.table T)
      ∧ ∀ i < pAB.members.length, ∀ r ∈ pAB.members.getD i [],
          ∃ W, idOp (.table tX) (some (pAB.keys.elems.getD i .absent)) = pure (.table W)
            ∧ T.pick [some r] = W.pick [some r] :=
  table_if_conversion pAB tX rfl ⟨0, by decide, by decide⟩ (by decide) (by decide) idOp ["x"] (fun _ => []) (fun _ => .int)
    (by decide) (by simp) (fun r => tX.pick [some r])
    (fun _ _ _ _ => rfl)
    (fun i hi r hr n hn => by
      simp [pAB] at hi hn
      subst hn
      rcases (by omega : i = 0 ∨ i = 1) with rfl | rfl <;> simp [pAB] at hr <;>
        rcases hr with rfl | rfl <;>
        exact ⟨rfl, rfl, rfl, fun s hs => by
          simp [tX, Table.pick, Value.vector, Value.item, prodNat] at hs; subst hs; simp [Scalar.ty?]⟩)
    (fun _ _ _ _ n hn => by simp at hn; subst hn; simp [tX, Table.pick, Value.vector])
    (fun i hi _ => by
      simp [pAB] at hi
      rcases (by omega : i = 0 ∨ i = 1) with rfl | rfl <;> rfl)
    (fun _ _ _ _ => rfl) (fun _ _ => ⟨tX, rfl, fun _ _ => rfl⟩) e kl ee

example (G : Datum → Option Scalar → R Datum)
    (e₁ e₂ e₃ : Nat → ElemTy → R (Option (List Nat × ElemTy))) (k₁ k₂ k₃ : Option Bool)
    (ee₁ ee₂ ee₃ : ElemTy → R (Option (List Nat × ElemTy))) :
    (eachUnit (.groups .inPlace) (.rowGroups pAB tX) idOp e₁ k₁ ee₁ >>= fun d =>
      groupsOf pAB d >>= fun g => eachUnit (.groups .inPlace) g G e₂ k₂ ee₂)
      = eachUnit (.groups .inPlace) (.rowGroups pAB tX) (fun u key => idOp u key >>= fun r => G r key) e₃ k₃ ee₃ :=
  map_map_table_groups pAB tX rfl ⟨0, by decide, by decide⟩ (by decide) (by decide) idOp G
    (fun i => tX.pick ((pAB.members.getD i []).map some)) ["x"] (fun _ => []) (fun _ => .int) (by decide)
    (fun _ _ _ => rfl)
    (fun i hi _ => by simp [pAB] at hi; rcases (by omega : i = 0 ∨ i = 1) with rfl | rfl <;> rfl)
    (fun i hi _ => by simp [pAB] at hi; rcases (by omega : i = 0 ∨ i = 1) with rfl | rfl <;> rfl)
    (fun i hi _ n hn => by
      simp [pAB] at hi hn
      subst hn
      rcases (by omega : i = 0 ∨ i = 1) with rfl | rfl <;>
        exact ⟨rfl, rfl, rfl, fun s hs => by
          simp [tX, pAB, Table.pick, Value.vector, Value.item, prodNat] at hs
          rcases hs with rfl | rfl <;> simp [Scalar.ty?]⟩)
    (fun _ _ _ n hn => by simp at hn; subst hn; simp [tX, Table.pick, Value.vector])
    e₁ e₂ e₃ k₁ k₂ k₃ ee₁ ee₂ ee₃

end Garo.Proofs.DispatchTables
