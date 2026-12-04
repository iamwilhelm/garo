import Garo.Proofs.UnitFusion

/-
§6.11's dispatch laws, proved about dispatch over value groups, `F개 k d`
(`eachUnit` on `.groups .inPlace`, with `scatterRows`):

- `each_dispatch`: one dispatch in closed form, each group's result in its
  rows' places.
- `dispatch_item`: restoration is exact (§4.8). Row j of group i's rows holds
  item j of group i's result.
- `dispatch_rowwise`: the factorization law, for arms that work row by row.
  When F's result on a group is its results on the group's rows alone,
  stacked, the dispatch gives each row what F gives that row alone with its
  group's key. So partition, apply per key, scatter back is the row-by-row
  semantics (every row independently receives its arm).
- `if_conversion`: when every arm, run on the whole column, succeeds and
  works row by row there, the dispatch is a select. Row r takes row r of its
  key's arm's run on the whole column (`Pick`'s mask-merge). Every key's arm
  must succeed, an empty group's included, since the select runs them all.
- `dispatch_untaken`: only taken arms matter (D23.1, D73). Two operands that
  agree on every group with a row give the same dispatch, whatever they do
  on empty groups, failing included. When no group has a row, the result's
  element type is the term's (D108), so the two terms must give one.
- `dispatch_ignores_keys`: an operand that ignores its key gives a dispatch
  that depends only on the partition's rows (§6.11: it is a grouped map).
- `dispatch_first_failing_group`: the error rule (§17.7, D88). The
  reported error is the first failing group's, in the partition's order:
  an enum key's declaration order, and otherwise each key's first row.

NOTE: the conditions are part of the result.

- **The factorization needs arms that work row by row.** An arm gets its
  whole group (§4.8, `Key → Group → r`), so an arm that reads the group, like
  `{x ÷ (닫 x)}`, gives `[0.25, 2.0, 0.75]` on keys `` [`east, `west, `east] ``
  and data `[1, 2, 3]`, where running each east row alone gives `1.0`.
  For such arms the grouped form is the meaning.
- **Errors.** A dispatch reports its first failing group's error, in
  partition order (§17.7, D88), not its first failing row's: with east's arm
  `{1 ÷ (x - 3)}` and west's `{x + `a}`, dispatch reports east's division by
  zero (row 2), not west's type error (row 1). The value laws above hold for
  arms that do not fail; untaken arms and key-ignoring hold for any.
- **Types (D108).** The scatter computes its result, so a group's result with
  no type yet, like `[`none]`, comes back typed (`each_dispatch`,
  `dispatch_item`). The factorization and if-conversion take row results that
  have a type.
- The partition conditions are the group fusion law's (D81, D84), which every
  partition by value with a row meets (`Garo.Proofs.Partition`).
- Dispatch over a table's rows (`scatterTableRows`) and the evaluator around
  the kernels are not covered.
-/
namespace Garo.Proofs.Dispatch

open Garo Garo.Core Garo.Proofs Garo.Proofs.Order Garo.Proofs.Fusion Garo.Proofs.Lanes Garo.Proofs.UnitFusion

/-- Item j of a gather is the item at its j-th position, when those items have
one size. -/
theorem gather_item (v : Value) (ps : List Nat) (j : Nat) (hj : j < ps.length)
    (h : ∀ i ∈ ps, (v.item i).elems.length = prodNat (v.shape.drop 1)) :
    (v.gather ps).item j = v.item ps[j] := by
  have hc := chunk_at (ps.map fun i => (v.item i).elems) (prodNat (v.shape.drop 1)) j
    (fun l hl => by obtain ⟨i, hi, rfl⟩ := List.mem_map.mp hl; exact h i hi) (by simpa using hj)
  simp only [List.getElem_map] at hc
  simp only [Value.gather, Value.item, List.drop_succ_cons, List.drop_zero] at hc ⊢
  rw [show (ps.map fun i => (List.take (prodNat (List.drop 1 v.shape)) (List.drop (i * prodNat (List.drop 1 v.shape)) v.elems))).flatMap id
      = ps.flatMap fun i => List.take (prodNat (List.drop 1 v.shape)) (List.drop (i * prodNat (List.drop 1 v.shape)) v.elems)
      by simp [List.flatMap_map]] at hc
  rw [hc]

/-- One dispatch, `F개 k d` over value groups, in closed form: each group's result
in its rows' places. The scatter computes its result, so a group's result
with no type yet comes back typed (D108). -/
theorem each_dispatch {τ} (p : Partition) (col : Value) (c : List Nat)
    (hk : p.keys.elems.length = p.members.length) (hpos : ∃ i < p.members.length, p.members.getD i [] ≠ [])
    (hnd : p.members.flatten.Nodup) (hlt : ∀ m ∈ p.members, ∀ j ∈ m, j < p.size)
    (F : Datum → Option Scalar → R Datum) (fv : Nat → Value)
    (hF : ∀ i < p.members.length, p.members.getD i [] ≠ [] →
      F (.arr (col.gather (p.members.getD i []))) (some (p.keys.elems.getD i .absent)) = pure (.arr (fv i)))
    (hFT : ∀ i < p.members.length, p.members.getD i [] ≠ [] → Typed ((p.members.getD i []).length :: c) τ (fv i))
    (e : Nat → ElemTy → R (Option (List Nat × ElemTy))) (kl : Option Bool) (ee : ElemTy → R (Option (List Nat × ElemTy))) :
    ∃ y, eachUnit (.groups .inPlace) (.groups p col) F e kl ee = pure (.arr y) ∧ y.shape = p.size :: c ∧ y.ty = τ
      ∧ (∀ i < p.members.length, p.members.getD i [] ≠ [] →
          y.gather (p.members.getD i []) = { fv i with typed := true })
      ∧ ∃ rs, y = scattered p rs c τ ∧ rs.length = p.members.length
        ∧ (∀ i < p.members.length, p.members.getD i [] ≠ [] → rs.getD i default = fv i)
        ∧ ∀ m r, (m, r) ∈ p.members.zip rs → m ≠ [] → Typed (m.length :: c) τ r := by
  have hne_iff : ∀ i, (p.members.getD i []).isEmpty = false ↔ p.members.getD i [] ≠ [] := by
    intro i; simp
  let ph (v : Value) : Value := { v with shape := 0 :: List.drop 1 v.shape, elems := [] }
  let fv' (i : Nat) : Value := if (p.members.getD i []).isEmpty = true then ph col else fv i
  -- F's dispatch: each group's result, and a placeholder for each empty group.
  have hrs : (List.range p.members.length).mapM (fun i =>
      if (p.members.getD i []).isEmpty = true then
        pure ({ col with shape := 0 :: List.drop 1 col.shape, elems := [] } : Value)
      else (F (.arr (col.gather (p.members.getD i []))) (some (p.keys.elems.getD i .absent)) >>=
        Datum.asArray "a unit's result")) = pure ((List.range p.members.length).map fv') := by
    rw [mapM_congr_mem' _ (g := fun i => pure (fv' i)) (fun i hi => by
      have hi := List.mem_range.mp hi
      by_cases he : (p.members.getD i []).isEmpty = true
      · simp only [he, ↓reduceIte, fv']; rfl
      · have hne : p.members.getD i [] ≠ [] := (hne_iff i).mp (by simpa using he)
        simp only [he, Bool.false_eq_true, ↓reduceIte, fv', hF i hi hne]; rfl)]
    exact List.mapM_pure
  have hzip : p.members.zip ((List.range p.members.length).map fv')
      = (List.range p.members.length).map fun i => (p.members.getD i [], fv' i) := by
    apply List.ext_getElem (by simp)
    intro i h1 h2
    have hi : i < p.members.length := by simpa using h2
    simp [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem hi]
  obtain ⟨i0, hi0, hne0⟩ := hpos
  obtain ⟨y, hy, hys, hyt, hyg, hsc⟩ := scatter_gather p col ((List.range p.members.length).map fv') c τ (by simp)
    ⟨p.members.getD i0 [], fv' i0, by rw [hzip]; exact List.mem_map.mpr ⟨i0, List.mem_range.mpr hi0, rfl⟩, hne0⟩
    hnd hlt (fun m r hx hm => by
      rw [hzip] at hx
      obtain ⟨i, hi, he⟩ := List.mem_map.mp hx
      simp only [Prod.mk.injEq] at he
      obtain ⟨rfl, rfl⟩ := he
      have hi := List.mem_range.mp hi
      have hfalse : (p.members.getD i []).isEmpty = false := (hne_iff i).mpr hm
      simp only [fv', hfalse, Bool.false_eq_true, ↓reduceIte]
      exact hFT i hi hm)
  have hgather : ∀ i < p.members.length, p.members.getD i [] ≠ [] →
      y.gather (p.members.getD i []) = { fv i with typed := true } := by
    intro i hi hm
    have hfalse : (p.members.getD i []).isEmpty = false := (hne_iff i).mpr hm
    have := hyg (p.members.getD i []) (fv' i) (by rw [hzip]; exact List.mem_map.mpr ⟨i, List.mem_range.mpr hi, rfl⟩) hm
    simp only [fv', hfalse, Bool.false_eq_true, ↓reduceIte] at this
    exact this
  refine ⟨y, ?_, hys, hyt, hgather, (List.range p.members.length).map fv', hsc, by simp, fun i hi hm => by
      have hfalse : (p.members.getD i []).isEmpty = false := (hne_iff i).mpr hm
      rw [List.getD_eq_getElem?_getD, List.getElem?_map, List.getElem?_range hi, Option.map_some, Option.getD_some]
      simp only [fv', hfalse, Bool.false_eq_true, ↓reduceIte], fun m r hx hm => by
      rw [hzip] at hx
      obtain ⟨i, hi, he⟩ := List.mem_map.mp hx
      simp only [Prod.mk.injEq] at he
      obtain ⟨rfl, rfl⟩ := he
      have hi := List.mem_range.mp hi
      have hfalse : (p.members.getD i []).isEmpty = false := (hne_iff i).mpr hm
      simp only [fv', hfalse, Bool.false_eq_true, ↓reduceIte]
      exact hFT i hi hm⟩
  -- Some group has a row, so the all-empty early return is not taken.
  have hall : (p.members.all fun m => m.isEmpty) = false := by
    rw [Bool.eq_false_iff]
    intro h
    have hmem : p.members.getD i0 [] ∈ p.members := by
      rw [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem hi0, Option.getD_some]
      exact List.getElem_mem hi0
    exact hne0 (by simpa using List.all_eq_true.mp h _ hmem)
  rw [eachUnit.eq_def (.groups .inPlace) (.groups p col) F e kl ee]
  dsimp only
  simp only [pure_bind]
  rw [groups_zip p col hk, List.mapM_map]
  simp only [Function.comp_def]
  rw [hrs, pure_bind]
  simp only [hall, Bool.false_eq_true, ↓reduceIte]
  rw [hy, pure_bind]

/-- Every row of the scattered array has the item size. -/
theorem scattered_item_len (p : Partition) (rs : List Value) (c : List Nat) (τ : ElemTy)
    (hT : ∀ m r, (m, r) ∈ p.members.zip rs → m ≠ [] → Typed (m.length :: c) τ r) :
    ∀ i < p.size, ((scattered p rs c τ).item i).elems.length = prodNat ((scattered p rs c τ).shape.drop 1) := by
  have hpc : ∀ (a : Nat) (l : List Nat), prodNat (a :: l) = a * prodNat l := fun a l => by
    have := prodNat_append [a] l; rwa [prodNat_single] at this
  generalize hP : (List.flatMap (fun x => List.map (fun j => (x.fst.getD j 0, ((Value.coerceTo τ x.snd).item j).elems))
    (List.range x.fst.length)) (p.members.zip rs)) = placed
  have hplen : ∀ e ∈ placed, e.2.length = prodNat c := by
    intro e he
    rw [← hP] at he
    obtain ⟨⟨m', r'⟩, hx, he⟩ := List.mem_flatMap.mp he
    obtain ⟨j, hj, rfl⟩ := List.mem_map.mp he
    have hj := List.mem_range.mp hj
    have hT' := hT m' r' hx (by intro h; subst h; simp at hj)
    have hce := coerceTo_elems hT' τ (Or.inl rfl)
    have hsh : (r'.coerceTo τ).shape = r'.shape := by
      unfold Value.coerceTo; split
      · rfl
      · split <;> rfl
    simp only [Value.item, hce, hsh, hT'.shape, List.drop_succ_cons, List.drop_zero, List.length_take,
      List.length_drop, hT'.len, hpc]
    have : j * prodNat c + prodNat c ≤ m'.length * prodNat c := by
      rw [← Nat.succ_mul]; exact Nat.mul_le_mul_right _ hj
    omega
  have hlook : ∀ i, (((placed.find? (·.1 == i)).map (·.2)).getD (List.replicate (prodNat c) .absent)).length
      = prodNat c := by
    intro i
    cases h : placed.find? (·.1 == i) with
    | none => simp
    | some e => simpa using hplen e (List.mem_of_find?_eq_some h)
  intro i hi
  unfold scattered
  rw [hP]
  simp only [Value.item, List.drop_succ_cons, List.drop_zero]
  have hlen : ((List.range p.size).flatMap fun i =>
      ((placed.find? (·.1 == i)).map (·.2)).getD (List.replicate (prodNat c) .absent)).length = p.size * prodNat c := by
    rw [List.length_flatMap]
    rw [List.map_congr_left (fun i _ => hlook i)]
    clear hi
    induction p.size with
    | zero => simp
    | succ n ih => rw [List.range_succ, List.map_append, List.sum_append, ih, Nat.succ_mul]; simp
  rw [List.length_take, List.length_drop, hlen]
  have : i * prodNat c + prodNat c ≤ p.size * prodNat c := by rw [← Nat.succ_mul]; exact Nat.mul_le_mul_right _ hi
  omega

/-- Restoration is exact (§4.8): row j of group i's rows holds item j of its
result, typed (D108: the scatter computes its result). -/
theorem dispatch_item {τ} (p : Partition) (col : Value) (c : List Nat)
    (hk : p.keys.elems.length = p.members.length) (hpos : ∃ i < p.members.length, p.members.getD i [] ≠ [])
    (hnd : p.members.flatten.Nodup) (hlt : ∀ m ∈ p.members, ∀ j ∈ m, j < p.size)
    (F : Datum → Option Scalar → R Datum) (fv : Nat → Value)
    (hF : ∀ i < p.members.length, p.members.getD i [] ≠ [] →
      F (.arr (col.gather (p.members.getD i []))) (some (p.keys.elems.getD i .absent)) = pure (.arr (fv i)))
    (hFT : ∀ i < p.members.length, p.members.getD i [] ≠ [] → Typed ((p.members.getD i []).length :: c) τ (fv i))
    (e : Nat → ElemTy → R (Option (List Nat × ElemTy))) (kl : Option Bool) (ee : ElemTy → R (Option (List Nat × ElemTy))) :
    ∃ y, eachUnit (.groups .inPlace) (.groups p col) F e kl ee = pure (.arr y) ∧ y.shape = p.size :: c ∧ y.ty = τ
      ∧ ∀ i < p.members.length, p.members.getD i [] ≠ [] → ∀ j < (p.members.getD i []).length,
          y.item ((p.members.getD i []).getD j 0) = { (fv i).item j with typed := true } := by
  obtain ⟨y, hy, hys, hyt, hg, rs, hsc, -, -, hT⟩ := each_dispatch p col c hk hpos hnd hlt F fv hF hFT e kl ee
  refine ⟨y, hy, hys, hyt, fun i hi hm j hj => ?_⟩
  have hmem : p.members.getD i [] ∈ p.members := by
    simp only [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem hi, Option.getD_some]; exact List.getElem_mem hi
  have hlen : ∀ r ∈ p.members.getD i [], (y.item r).elems.length = prodNat (y.shape.drop 1) := by
    intro r hr
    rw [hsc]
    exact scattered_item_len p rs c τ hT r (hlt _ hmem r hr)
  have := gather_item y (p.members.getD i []) j hj hlen
  rw [hg i hi hm] at this
  rw [show (p.members.getD i []).getD j 0 = (p.members.getD i [])[j] by
    rw [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem hj, Option.getD_some]]
  exact this.symm

/-- Rows stacked along the leading axis: each is one item of shape c. -/
def stackRows (c : List Nat) (τ : ElemTy) (vs : List Value) : Value :=
  { shape := vs.length :: c, ty := τ, elems := vs.flatMap (·.elems) }

/-- §6.11's factorization, for arms that work row by row: when F's result on a
group is its results on the group's rows alone, stacked, the dispatch gives
each row what F gives that row alone, with its group's key. So the grouped
run (partition, apply per key, scatter back) is the row-by-row semantics
(every row independently receives its arm). Each row's result has a type
(D108): the scatter gives back a row with none yet, like `[`none]`, typed. -/
theorem dispatch_rowwise {τ} (p : Partition) (col : Value) (c : List Nat)
    (hk : p.keys.elems.length = p.members.length) (hpos : ∃ i < p.members.length, p.members.getD i [] ≠ [])
    (hnd : p.members.flatten.Nodup) (hlt : ∀ m ∈ p.members, ∀ j ∈ m, j < p.size)
    (F : Datum → Option Scalar → R Datum) (frow : Nat → Value)
    (hrowT : ∀ i < p.members.length, ∀ r ∈ p.members.getD i [], Typed (1 :: c) τ (frow r))
    (hrowsTyped : ∀ i < p.members.length, ∀ r ∈ p.members.getD i [], (frow r).typed = true)
    (hlocal : ∀ i < p.members.length, p.members.getD i [] ≠ [] →
      F (.arr (col.gather (p.members.getD i []))) (some (p.keys.elems.getD i .absent))
        = pure (.arr (stackRows c τ ((p.members.getD i []).map frow))))
    (hsingle : ∀ i < p.members.length, ∀ r ∈ p.members.getD i [],
      F (.arr (col.gather [r])) (some (p.keys.elems.getD i .absent)) = pure (.arr (frow r)))
    (e : Nat → ElemTy → R (Option (List Nat × ElemTy))) (kl : Option Bool) (ee : ElemTy → R (Option (List Nat × ElemTy))) :
    ∃ y, eachUnit (.groups .inPlace) (.groups p col) F e kl ee = pure (.arr y) ∧ y.shape = p.size :: c ∧ y.ty = τ
      ∧ ∀ i < p.members.length, ∀ r ∈ p.members.getD i [],
          F (.arr (col.gather [r])) (some (p.keys.elems.getD i .absent)) = pure (.arr (y.gather [r])) := by
  have hpc : ∀ (a : Nat) (l : List Nat), prodNat (a :: l) = a * prodNat l := fun a l => by
    have := prodNat_append [a] l; rwa [prodNat_single] at this
  have hT : ∀ i < p.members.length, p.members.getD i [] ≠ [] →
      Typed ((p.members.getD i []).length :: c) τ (stackRows c τ ((p.members.getD i []).map frow)) := by
    intro i hi _
    refine ⟨by simp [stackRows], rfl, ?_, ?_⟩
    · simp only [stackRows]
      rw [length_flatMap_const _ _ (prodNat c) (fun v hv => by
        obtain ⟨r, hr, rfl⟩ := List.mem_map.mp hv
        rw [(hrowT i hi r hr).len, hpc, Nat.one_mul]), List.length_map, hpc]
    · intro s hs
      obtain ⟨v, hv, hs⟩ := List.mem_flatMap.mp hs
      obtain ⟨r, hr, rfl⟩ := List.mem_map.mp hv
      exact (hrowT i hi r hr).elems s hs
  obtain ⟨y, hy, hys, hyt, hitem⟩ := dispatch_item p col c hk hpos hnd hlt F _ hlocal hT e kl ee
  refine ⟨y, hy, hys, hyt, fun i hi r hr => ?_⟩
  have hm : p.members.getD i [] ≠ [] := by intro h; rw [h] at hr; simp at hr
  obtain ⟨j, hj, rfl⟩ := List.mem_iff_getElem.mp hr
  have hit := hitem i hi hm j hj
  rw [show (p.members.getD i []).getD j 0 = (p.members.getD i [])[j] by
    rw [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem hj, Option.getD_some]] at hit
  rw [hsingle i hi _ hr]
  congr 2
  -- Item j of the stacked rows is row j alone.
  have hfT := hrowT i hi _ hr
  have hchunk := chunk_at (((p.members.getD i []).map frow).map (·.elems)) (prodNat c) j
    (fun l hl => by
      obtain ⟨v, hv, rfl⟩ := List.mem_map.mp hl
      obtain ⟨r', hr', rfl⟩ := List.mem_map.mp hv
      rw [(hrowT i hi r' hr').len, hpc, Nat.one_mul]) (by simpa using hj)
  simp only [List.getElem_map] at hchunk
  rw [show (((p.members.getD i []).map frow).map (·.elems)).flatMap id
      = ((p.members.getD i []).map frow).flatMap (·.elems) by simp [List.flatMap_map]] at hchunk
  obtain ⟨hs1, ht1, -, -⟩ := hfT
  have hft := hrowsTyped i hi _ hr
  have hyi : (y.item (p.members.getD i [])[j]).elems = (frow (p.members.getD i [])[j]).elems := by
    rw [hit]
    simp only [stackRows, Value.item, List.drop_succ_cons, List.drop_zero]
    exact hchunk
  -- The scatter is typed, as its item shows.
  have hyty : y.typed = true := by simpa [Value.item] using congrArg Value.typed hit
  have hgat : y.gather [(p.members.getD i [])[j]]
      = { shape := 1 :: c, ty := τ, elems := (y.item (p.members.getD i [])[j]).elems } := by
    simp [Value.gather, hys, hyt, hyty]
  rw [hgat, hyi]
  generalize frow (p.members.getD i [])[j] = v at hs1 ht1 hft ⊢
  obtain ⟨vs, vt, ve, vtp⟩ := v
  simp only at hs1 ht1 hft
  subst hs1 ht1 hft
  rfl

/-- §6.11's if-conversion: when every key's arm, run on the whole column,
succeeds and works row by row there, the dispatch is a select. Row r takes row
r of its key's arm's run on the whole column. Each row's result has a type,
as in the factorization (D108). -/
theorem if_conversion {τ} (p : Partition) (col : Value) (c : List Nat)
    (hk : p.keys.elems.length = p.members.length) (hpos : ∃ i < p.members.length, p.members.getD i [] ≠ [])
    (hnd : p.members.flatten.Nodup) (hlt : ∀ m ∈ p.members, ∀ j ∈ m, j < p.size)
    (F : Datum → Option Scalar → R Datum) (frow : Nat → Value)
    (hrowT : ∀ i < p.members.length, ∀ r ∈ p.members.getD i [], Typed (1 :: c) τ (frow r))
    (hrowsTyped : ∀ i < p.members.length, ∀ r ∈ p.members.getD i [], (frow r).typed = true)
    (hlocal : ∀ i < p.members.length, p.members.getD i [] ≠ [] →
      F (.arr (col.gather (p.members.getD i []))) (some (p.keys.elems.getD i .absent))
        = pure (.arr (stackRows c τ ((p.members.getD i []).map frow))))
    (hsingle : ∀ i < p.members.length, ∀ r ∈ p.members.getD i [],
      F (.arr (col.gather [r])) (some (p.keys.elems.getD i .absent)) = pure (.arr (frow r)))
    (hwhole : ∀ i < p.members.length, ∃ w, F (.arr col) (some (p.keys.elems.getD i .absent)) = pure (.arr w)
      ∧ ∀ r < p.size, F (.arr (col.gather [r])) (some (p.keys.elems.getD i .absent)) = pure (.arr (w.gather [r])))
    (e : Nat → ElemTy → R (Option (List Nat × ElemTy))) (kl : Option Bool) (ee : ElemTy → R (Option (List Nat × ElemTy))) :
    ∃ y, eachUnit (.groups .inPlace) (.groups p col) F e kl ee = pure (.arr y)
      ∧ ∀ i < p.members.length, ∀ r ∈ p.members.getD i [],
          ∃ w, F (.arr col) (some (p.keys.elems.getD i .absent)) = pure (.arr w) ∧ y.gather [r] = w.gather [r] := by
  obtain ⟨y, hy, -, -, hrow⟩ := dispatch_rowwise p col c hk hpos hnd hlt F frow hrowT hrowsTyped hlocal hsingle e kl ee
  refine ⟨y, hy, fun i hi r hr => ?_⟩
  have hmem : p.members.getD i [] ∈ p.members := by
    simp only [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem hi, Option.getD_some]; exact List.getElem_mem hi
  obtain ⟨w, hw, hwrow⟩ := hwhole i hi
  refine ⟨w, hw, ?_⟩
  have h1 := hrow i hi r hr
  rw [hwrow r (hlt _ hmem r hr)] at h1
  simp only [pure, Except.pure, Except.ok.injEq, Datum.arr.injEq] at h1
  exact h1.symm

/-- Only taken arms matter (D23.1, D73): two operands that agree on every group
with a row give the same dispatch, whatever they do on empty groups. When no
group has a row, the result's element type comes from the term (D108), so the
two terms give an empty result one type. -/
theorem dispatch_untaken (p : Partition) (col : Value) (hk : p.keys.elems.length = p.members.length)
    (F F' : Datum → Option Scalar → R Datum)
    (hagree : ∀ i < p.members.length, p.members.getD i [] ≠ [] →
      F (.arr (col.gather (p.members.getD i []))) (some (p.keys.elems.getD i .absent))
        = F' (.arr (col.gather (p.members.getD i []))) (some (p.keys.elems.getD i .absent)))
    (e e' : Nat → ElemTy → R (Option (List Nat × ElemTy))) (kl kl' : Option Bool)
    (ee ee' : ElemTy → R (Option (List Nat × ElemTy))) (hempty : e 0 col.ty = e' 0 col.ty) :
    eachUnit (.groups .inPlace) (.groups p col) F e kl ee = eachUnit (.groups .inPlace) (.groups p col) F' e' kl' ee' := by
  rw [eachUnit.eq_def (.groups .inPlace) (.groups p col) F e kl ee,
    eachUnit.eq_def (.groups .inPlace) (.groups p col) F' e' kl' ee']
  dsimp only
  simp only [pure_bind]
  rw [groups_zip p col hk, List.mapM_map, List.mapM_map]
  simp only [Function.comp_def]
  congr 1
  · apply mapM_congr_mem'
    intro i hi
    have hi := List.mem_range.mp hi
    by_cases he : (p.members.getD i []).isEmpty = true
    · simp only [he, ↓reduceIte]
    · have hne : p.members.getD i [] ≠ [] := by intro h; rw [h] at he; simp at he
      simp only [he, Bool.false_eq_true, ↓reduceIte, hagree i hi hne]
  · funext rs
    rw [hempty]

/-- A dispatch whose operand ignores its key depends only on the partition's
rows, not its keys (§6.11: such a dispatch is a grouped map). -/
theorem dispatch_ignores_keys (p p' : Partition) (col : Value) (hmem : p'.members = p.members) (hsize : p'.size = p.size)
    (hk : p.keys.elems.length = p.members.length) (hk' : p'.keys.elems.length = p'.members.length)
    (F : Datum → Option Scalar → R Datum) (hF : ∀ u k k', F u k = F u k')
    (e : Nat → ElemTy → R (Option (List Nat × ElemTy))) (kl : Option Bool) (ee : ElemTy → R (Option (List Nat × ElemTy))) :
    eachUnit (.groups .inPlace) (.groups p col) F e kl ee = eachUnit (.groups .inPlace) (.groups p' col) F e kl ee := by
  rw [eachUnit.eq_def (.groups .inPlace) (.groups p col) F e kl ee,
    eachUnit.eq_def (.groups .inPlace) (.groups p' col) F e kl ee]
  dsimp only
  simp only [pure_bind]
  rw [groups_zip p col hk, groups_zip p' col hk', List.mapM_map, List.mapM_map]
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

theorem mapM_ok_of_all {α β : Type} (f : α → R β) (l : List α) (h : ∀ x ∈ l, ∃ v, f x = .ok v) :
    ∃ vs, l.mapM f = .ok vs := by
  induction l with
  | nil => exact ⟨[], rfl⟩
  | cons a l ih =>
    obtain ⟨v, hv⟩ := h a (by simp)
    obtain ⟨vs, hvs⟩ := ih (fun x hx => h x (by simp [hx]))
    exact ⟨v :: vs, by simp [List.mapM_cons, hv, hvs, bind, Except.bind, pure, Except.pure]⟩

/-- A loop over 0 … n − 1 stops at its first failing step, with that step's error. -/
theorem mapM_range_first_error {β : Type} (f : Nat → R β) (n i0 : Nat) (hi0 : i0 < n) (err : KErr)
    (hfail : f i0 = .error err) (hok : ∀ i < i0, ∃ v, f i = .ok v) :
    (List.range n).mapM f = .error err := by
  have hsplit : List.range n = List.range i0 ++ i0 :: (List.range (n - i0 - 1)).map (i0 + 1 + ·) := by
    rw [show n = i0 + (1 + (n - i0 - 1)) by omega, List.range_add, List.range_add]
    simp [List.map_map, Function.comp_def, Nat.add_assoc]
  rw [hsplit, List.mapM_append]
  obtain ⟨vs, hvs⟩ := mapM_ok_of_all f _ (fun i hi => hok i (List.mem_range.mp hi))
  simp [hvs, List.mapM_cons, hfail, bind, Except.bind]

/-- The error rule for dispatch (§17.7, D88): the reported error is the
first failing group's, in the partition's group order. For a partition by
value that is an enum key's declaration order, and otherwise the order of each
key's first row. -/
theorem dispatch_first_failing_group (p : Partition) (col : Value) (hk : p.keys.elems.length = p.members.length)
    (F : Datum → Option Scalar → R Datum) (i0 : Nat) (hi0 : i0 < p.members.length) (hne0 : p.members.getD i0 [] ≠ [])
    (err : KErr)
    (hfail : F (.arr (col.gather (p.members.getD i0 []))) (some (p.keys.elems.getD i0 .absent)) = .error err)
    (hok : ∀ i < i0, p.members.getD i [] ≠ [] →
      ∃ v, F (.arr (col.gather (p.members.getD i []))) (some (p.keys.elems.getD i .absent)) = .ok (.arr v))
    (e : Nat → ElemTy → R (Option (List Nat × ElemTy))) (kl : Option Bool) (ee : ElemTy → R (Option (List Nat × ElemTy))) :
    eachUnit (.groups .inPlace) (.groups p col) F e kl ee = .error err := by
  rw [eachUnit.eq_def (.groups .inPlace) (.groups p col) F e kl ee]
  dsimp only
  simp only [pure_bind]
  rw [groups_zip p col hk, List.mapM_map]
  simp only [Function.comp_def]
  have hfalse0 : (p.members.getD i0 []).isEmpty = false := by simpa using hne0
  rw [mapM_range_first_error _ _ i0 hi0 err (by simp only [hfalse0, Bool.false_eq_true, ↓reduceIte, hfail]; rfl)
    (fun i hi => by
      by_cases he : (p.members.getD i []).isEmpty = true
      · simp only [he, ↓reduceIte]; exact ⟨_, rfl⟩
      · have hne : p.members.getD i [] ≠ [] := by intro h; rw [h] at he; simp at he
        obtain ⟨v, hv⟩ := hok i hi hne
        simp only [he, Bool.false_eq_true, ↓reduceIte, hv]; exact ⟨v, rfl⟩)]
  rfl

/-! ### The hypotheses can be met

The identity operand works row by row, on a partition of three rows into two
groups, so both the factorization and the if-conversion apply. -/

private def pAB : Partition := { keys := Value.vector .sym [.sym "a", .sym "b"], members := [[0, 2], [1]], size := 3 }
private def c123 : Value := Value.vector .int [.int 1, .int 2, .int 3]
private def idOp : Datum → Option Scalar → R Datum := fun u _ => pure u

example (e : Nat → ElemTy → R (Option (List Nat × ElemTy))) (kl : Option Bool) (ee : ElemTy → R (Option (List Nat × ElemTy))) :
    ∃ y, eachUnit (.groups .inPlace) (.groups pAB c123) idOp e kl ee = pure (.arr y)
      ∧ ∀ i < pAB.members.length, ∀ r ∈ pAB.members.getD i [],
          ∃ w, idOp (.arr c123) (some (pAB.keys.elems.getD i .absent)) = pure (.arr w) ∧ y.gather [r] = w.gather [r] :=
  if_conversion (τ := .int) pAB c123 [] rfl ⟨0, by decide, by decide⟩ (by decide) (by decide) idOp
    (fun r => c123.gather [r])
    (fun i hi r hr => by
      simp [pAB] at hi
      rcases (by omega : i = 0 ∨ i = 1) with rfl | rfl <;> simp [pAB] at hr <;>
        rcases hr with rfl | rfl <;>
        exact ⟨rfl, rfl, rfl, fun s hs => by
          simp [c123, Value.vector, Value.gather, Value.item, prodNat] at hs; subst hs; simp [Scalar.ty?]⟩)
    (fun _ _ _ _ => rfl)
    (fun i hi _ => by
      simp [pAB] at hi
      rcases (by omega : i = 0 ∨ i = 1) with rfl | rfl <;> rfl)
    (fun i _ r _ => rfl) (fun _ _ => ⟨c123, rfl, fun _ _ => rfl⟩) e kl ee

end Garo.Proofs.Dispatch
