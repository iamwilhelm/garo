import Garo.Proofs.Lanes

/-
Fusion on the units other than elements: what `eachUnit` does with lanes, a
table's rows, and groups, and the map-map laws on each.

- `map_map_lanes`: on an array's lanes (가 on its rows, 거 on its columns),
  mapping G over F's map is mapping `{G (F x)}` once.
- `map_map_table_rows`: the same on a table's rows, each a record.
- `map_map_groups`: the same for keyed dispatch (개), each group's result back
  in its rows' places.

NOTE: each law holds for every G. Both forms hand G the same units in the
same order, with the same keys, so even a failing G fails at the same unit
with the same error. The input has at least one unit (on an empty table,
`{1}가 ({Record {b: x.a}}가 t)` is `1` and the fused form `[]`). The other
conditions are on F: it does not fail, and its results are what the next pass
cuts back into the same units.

- **Lanes**: F gives every lane a vector of one length m and one type. A
  scalar per lane (a reduce) drops the axis, so the next pass's lanes are
  other lanes; and stacking widens an Int among Floats, which G of F would
  not see.
- **A table's rows**: F gives every row a record with the same fields, at
  least one, each holding values of one shape and one type, and having a
  type (D108): stacking gives a field with none yet, like `[]`, a type. With
  no field, the stacked table has no rows.
- **Groups**: some group has a row, the groups' rows are distinct positions
  inside the data, and F gives each group that has a row an array with one
  item per row of the group, of one item shape and one type, which it has
  (D108: the scatter types a result with none yet). Empty groups
  are allowed (D84): F never runs on one, and the scatter never reads its
  placeholder. Every partition by value with a row meets the first two
  (`Garo.Proofs.Partition.partition_meets_dispatch`), an enum key's
  included.

How: `each_lanes` and `stackUnits_records` give F's pass in closed form;
`lanes_assemble` (`Garo.Proofs.Lanes`), `stacked_rows` and `gather_scatter`
show the next pass cuts it back into F's results; and the congruence lemmas
(`each_lanes_congr`, `stackUnits_fallback`, `scatterRows_fallback`) show the
rest of each pass reads the array only through those units.
-/
namespace Garo.Proofs.UnitFusion

open Garo Garo.Core Garo.Proofs.Order Garo.Proofs.Fusion Garo.Proofs.Lanes

/-- Cutting a concatenation of equal-length lists back into those lists. -/
theorem chunks_flatMap {α : Type} (L : List (List α)) (w : Nat) (h : ∀ l ∈ L, l.length = w) :
    (List.range L.length).map (fun i => ((L.flatMap id).drop (i * w)).take w) = L := by
  induction L with
  | nil => simp
  | cons a L ih =>
    have ha : a.length = w := h a (by simp)
    rw [List.length_cons, List.range_succ_eq_map, List.map_cons, List.map_map]
    congr 1
    · simp [ha]
    · conv => rhs; rw [← ih (fun l hl => h l (by simp [hl]))]
      apply List.map_congr_left
      intro i _
      simp only [Function.comp, List.flatMap_cons, id]
      rw [Nat.succ_mul, Nat.add_comm (i * w) w, ← List.drop_drop, List.drop_append_of_le_length (by omega)]
      simp [List.drop_eq_nil_of_le (show a.length ≤ w by omega)]

/-- `each` on lanes, when F gives every lane a result of one shape c and type τ:
the results take the lanes' places (`assemble`). -/
theorem each_lanes {c τ} (v : Vowel) (x : Value) (k : Nat) (hv : laneAxis v x.rank = some k)
    (hk : k < x.shape.length) (hne : lanes x.shape k x.elems ≠ [])
    (F : Datum → Option Scalar → R Datum) (fv : List Scalar → Value)
    (hF : ∀ l ∈ lanes x.shape k x.elems, F (.arr (Value.vector x.ty l)) none = pure (.arr (fv l)))
    (hT : ∀ l ∈ lanes x.shape k x.elems, Typed c τ (fv l))
    (empty : Nat → ElemTy → R (Option (List Nat × ElemTy))) (keepsLane : Option Bool)
    (emptyElem : ElemTy → R (Option (List Nat × ElemTy))) :
    eachUnit (.lanes v) (.arr x) F empty keepsLane emptyElem
      = pure (.arr { shape := (assemble x.shape k c ((lanes x.shape k x.elems).map fun l => (fv l).elems)).1,
                     ty := τ,
                     elems := (assemble x.shape k c ((lanes x.shape k x.elems).map fun l => (fv l).elems)).2 }) := by
  have hns : x.isScalar = false := by
    simp [Value.isScalar]; intro h; simp [h] at hk
  have hie : (lanes x.shape k x.elems).isEmpty = false := by simpa using hne
  have hm : (lanes x.shape k x.elems).mapM (fun l => F (.arr (Value.vector x.ty l)) none)
      = pure (((lanes x.shape k x.elems).map fv).map Datum.arr) := by
    rw [List.map_map]
    simpa [List.mapM_pure, Function.comp_def] using
      mapM_congr_mem' (lanes x.shape k x.elems) (f := fun l => F (.arr (Value.vector x.ty l)) none)
        (g := fun l => pure (Datum.arr (fv l))) (fun l hl => hF l hl)
  have hany : ∀ l : List (List Scalar), (l.any fun _ => false) = false := by
    intro l; induction l <;> simp_all
  rw [eachUnit.eq_def]
  dsimp only
  simp only [show (Datum.arr x).asArray "this syllable" = pure x from rfl, pure_bind, hv, needsAxis, hns,
    Bool.false_eq_true, hie, hm, List.any_map, Function.comp_def, hany, ↓reduceIte]
  rw [mapM_asArray_arr, pure_bind, stackAfter_typed _ _ _ (by simpa using hne) (fun w hw => by
    obtain ⟨l, hl, rfl⟩ := List.mem_map.mp hw; exact hT l hl), pure_bind]
  have hch := chunks_flatMap ((lanes x.shape k x.elems).map fun l => (fv l).elems) (prodNat c)
    (fun l hl => by obtain ⟨l0, hl0, rfl⟩ := List.mem_map.mp hl; exact (hT l0 hl0).len)
  have hflat : ((lanes x.shape k x.elems).map fv).flatMap (fun x => x.elems)
      = ((lanes x.shape k x.elems).map fun l => (fv l).elems).flatMap id := by
    simp [List.flatMap_map]
  simp only [List.singleton_append, List.drop_succ_cons, List.drop_zero, hflat]
  rw [show ((lanes x.shape k x.elems).map fv).length = ((lanes x.shape k x.elems).map fun l => (fv l).elems).length
    by simp, hch]

theorem laneAxis_lt (v : Vowel) (r k : Nat) (hr : 1 ≤ r) (h : laneAxis v r = some k) : k < r := by
  cases v <;> simp [laneAxis] at h <;> omega

/-! ### For every G -/

theorem mapM_ok_length {α β : Type} (f : α → R β) (l : List α) (r : List β) (h : l.mapM f = .ok r) :
    r.length = l.length := by
  induction l generalizing r with
  | nil => simp [List.mapM_nil] at h; cases h; rfl
  | cons a l ih =>
    rw [List.mapM_cons] at h
    cases ha : f a with
    | error e => rw [ha] at h; cases h
    | ok b =>
      rw [ha] at h
      cases hl : l.mapM f with
      | error e => rw [hl] at h; cases h
      | ok bs =>
        rw [hl] at h
        cases h
        simp [ih bs hl]

theorem bind_congr_ok {α β : Type} (M : R α) (f g : α → R β) (h : ∀ r, M = .ok r → f r = g r) :
    M >>= f = M >>= g := by
  cases hM : M with
  | error e => rfl
  | ok r => exact h r hM

theorem stackAfter_fallback (frame : List Nat) (a b : ElemTy) (rs : List Value) (h : rs ≠ []) :
    stackAfter frame a rs = stackAfter frame b rs := by
  cases rs with
  | nil => exact absurd rfl h
  | cons r rs => rfl

theorem stackUnits_fallback (frame : List Nat) (a b : ElemTy) (rs : List Datum) (h : rs ≠ []) :
    stackUnits frame a rs = stackUnits frame b rs := by
  unfold stackUnits
  split
  · rfl
  · apply bind_congr_ok
    intro vs hvs
    rw [stackAfter_fallback _ a b vs (by
      intro he; subst he; have := mapM_ok_length _ _ _ hvs; simp at this; exact h (List.eq_nil_of_length_eq_zero this.symm))]

/-- `each` on lanes reads the array only through its lanes, its rank and the
other axes: two arrays whose lanes give the same results give the same value. -/
theorem each_lanes_congr (v : Vowel) (x y : Value) (k : Nat) (hvx : laneAxis v x.rank = some k)
    (hrank : y.rank = x.rank) (hkx : k < x.shape.length) (hky : k < y.shape.length)
    (hframe : y.shape.eraseIdx k = x.shape.eraseIdx k)
    (hnx : lanes x.shape k x.elems ≠ []) (hny : lanes y.shape k y.elems ≠ [])
    (F G : Datum → Option Scalar → R Datum)
    (hM : (lanes y.shape k y.elems).mapM (fun l => G (.arr (Value.vector y.ty l)) none)
      = (lanes x.shape k x.elems).mapM (fun l => F (.arr (Value.vector x.ty l)) none))
    (e₁ e₂ : Nat → ElemTy → R (Option (List Nat × ElemTy))) (k₁ k₂ : Option Bool)
    (ee₁ ee₂ : ElemTy → R (Option (List Nat × ElemTy))) :
    eachUnit (.lanes v) (.arr y) G e₁ k₁ ee₁ = eachUnit (.lanes v) (.arr x) F e₂ k₂ ee₂ := by
  have hnsx : x.isScalar = false := by
    simp [Value.isScalar]; intro h; simp [h] at hkx
  have hnsy : y.isScalar = false := by
    simp [Value.isScalar]; intro h; simp [h] at hky
  have hvy : laneAxis v y.rank = some k := by rw [hrank]; exact hvx
  have hix : (lanes x.shape k x.elems).isEmpty = false := by simpa using hnx
  have hiy : (lanes y.shape k y.elems).isEmpty = false := by simpa using hny
  have hA : ∀ cell cells, assemble y.shape k cell cells = assemble x.shape k cell cells :=
    fun cell cells => assemble_frame _ _ k hframe cell cells
  rw [eachUnit.eq_def, eachUnit.eq_def]
  dsimp only
  simp only [show (Datum.arr x).asArray "this syllable" = pure x from rfl,
    show (Datum.arr y).asArray "this syllable" = pure y from rfl, pure_bind, hvx, needsAxis, hnsx, hnsy,
    Bool.false_eq_true, hix, hiy, ↓reduceIte, hrank, hA]
  rw [hM]
  apply bind_congr_ok
  intro r hr
  have hrne : r ≠ [] := by
    intro he; subst he
    have := mapM_ok_length _ _ _ hr; simp at this; exact hnx (List.eq_nil_of_length_eq_zero this.symm)
  split
  · split
    · exact stackUnits_fallback _ _ _ _ hrne
    · rfl
  · apply bind_congr_ok
    intro rs hrs
    have hrsne : rs ≠ [] := by
      intro he; subst he
      have := mapM_ok_length _ _ _ hrs; simp at this; exact hrne (List.eq_nil_of_length_eq_zero this.symm)
    rw [stackAfter_fallback _ y.ty x.ty rs hrsne]

/-- Map-map fusion on lanes (가 on an array's rows, 거 on its columns): mapping G
over the lanes of F's map is mapping `{G (F x)}` once, for every G, when F gives
every lane a vector of one length m and one type τ. -/
theorem map_map_lanes {τ} (v : Vowel) (x : Value) (k : Nat) (hv : laneAxis v x.rank = some k)
    (hk : k < x.shape.length) (hne : lanes x.shape k x.elems ≠ []) (m : Nat)
    (F G : Datum → Option Scalar → R Datum) (fv : List Scalar → List Scalar)
    (hF : ∀ l ∈ lanes x.shape k x.elems, F (.arr (Value.vector x.ty l)) none = pure (.arr (Value.vector τ (fv l))))
    (hFT : ∀ l ∈ lanes x.shape k x.elems, Typed [m] τ (Value.vector τ (fv l)))
    (e₁ e₂ e₃ : Nat → ElemTy → R (Option (List Nat × ElemTy))) (k₁ k₂ k₃ : Option Bool)
    (ee₁ ee₂ ee₃ : ElemTy → R (Option (List Nat × ElemTy))) :
    (eachUnit (.lanes v) (.arr x) F e₁ k₁ ee₁ >>= fun d => eachUnit (.lanes v) d G e₂ k₂ ee₂)
      = eachUnit (.lanes v) (.arr x) (fun u key => F u key >>= fun r => G r key) e₃ k₃ ee₃ := by
  have hlen : ∀ l ∈ lanes x.shape k x.elems, (fv l).length = m := fun l hl => by
    simpa [Value.vector, prodNat] using (hFT l hl).len
  rw [each_lanes v x k hv hk hne F _ hF hFT, pure_bind]
  rw [show (fun l => (Value.vector τ (fv l)).elems) = fv from rfl]
  have hys := assemble_shape x.shape k m hk ((lanes x.shape k x.elems).map fv)
  have hyl := lanes_assemble x.shape k m hk ((lanes x.shape k x.elems).map fv) (by simp [lanes_length])
    (fun l hl => by obtain ⟨l0, hl0, rfl⟩ := List.mem_map.mp hl; exact hlen l0 hl0)
  have hlen' : (assemble x.shape k [m] ((lanes x.shape k x.elems).map fv)).1.length = x.shape.length := by
    rw [hys]; simp; omega
  apply each_lanes_congr v x _ k hv (by simp only [Value.rank]; exact hlen') hk (by simp only; omega)
    (by simp only; rw [hys]; exact eraseIdx_replace x.shape k m hk) hne (by simp only; rw [hyl]; simpa using hne)
  simp only
  rw [hyl, List.mapM_map]
  apply mapM_congr_mem'
  intro l hl
  show G (.arr (Value.vector τ (fv l))) none = F (.arr (Value.vector x.ty l)) none >>= fun r => G r none
  rw [hF l hl, pure_bind]

/-! ### A table's rows -/

theorem each_rows_table (t : Table) (F : Datum → Option Scalar → R Datum)
    (e : Nat → ElemTy → R (Option (List Nat × ElemTy))) (kl : Option Bool) (ee : ElemTy → R (Option (List Nat × ElemTy))) :
    eachUnit .rows (.table t) F e kl ee
      = ((List.range t.rows).mapM fun i => F (t.row i) none) >>= stackUnits [t.rows] .int := by
  rw [eachUnit.eq_def]
  dsimp only
  rw [eachUnit.eq_def]

theorem each_rows_arr (x : Value) (F : Datum → Option Scalar → R Datum)
    (e : Nat → ElemTy → R (Option (List Nat × ElemTy))) (kl : Option Bool) (ee : ElemTy → R (Option (List Nat × ElemTy))) :
    eachUnit .rows (.arr x) F e kl ee = eachUnit (.lanes .trailing) (.arr x) F e := by
  rw [eachUnit.eq_def]

/-- Field j of the records 0 … n − 1, stacked into a column. -/
def stackedField (n : Nat) (recs : Nat → List (String × Value)) (cs : Nat → List Nat) (τs : Nat → ElemTy)
    (j : Nat) : Value :=
  { shape := n :: cs j, ty := τs j,
    elems := (List.range n).flatMap fun i => (((recs i).map (fun p : String × Value => p.2)).getD j default).elems }

/-- Records of one schema, stacked: each field j becomes a column of the
fields' values, which have one shape and type each. -/
theorem stackUnits_records (n : Nat) (hn : 0 < n) (fb : ElemTy) (names : List String)
    (recs : Nat → List (String × Value)) (hnames : ∀ i < n, (recs i).map (·.1) = names)
    (cs : Nat → List Nat) (τs : Nat → ElemTy)
    (hT : ∀ i < n, ∀ j < names.length, Typed (cs j) (τs j) (((recs i).map (·.2)).getD j default)) :
    stackUnits [n] fb ((List.range n).map fun i => .record (recs i))
      = pure (.table { cols := (List.range names.length).map fun j => (names.getD j "", stackedField n recs cs τs j) }) := by
  obtain ⟨n', rfl⟩ : ∃ n', n = n' + 1 := ⟨n - 1, by omega⟩
  have h0 := hnames 0 (by omega)
  have hhead : ((List.range (n' + 1)).map fun i => Datum.record (recs i)).head? = some (.record (recs 0)) := by
    simp [List.range_succ_eq_map]
  unfold stackUnits
  rw [hhead]
  simp only [List.length_singleton, beq_self_eq_true, ↓reduceIte, List.mapM_map]
  rw [mapM_congr_mem' _ (g := fun i => pure ((recs i).map (·.2))) (fun i hi => by
    have := hnames i (List.mem_range.mp hi)
    simp [Function.comp, this, h0])]
  rw [List.mapM_pure, pure_bind, h0]
  rw [mapM_congr_mem' _ (g := fun j => pure (names.getD j "", stackedField (n' + 1) recs cs τs j)) (fun j hj => by
    have hj := List.mem_range.mp hj
    rw [List.map_map, List.length_map, List.length_range]
    rw [stackAfter_typed _ _ _ (by simp [List.range_succ_eq_map]) (fun w hw => by
      obtain ⟨i, hi, rfl⟩ := List.mem_map.mp hw
      exact hT i (List.mem_range.mp hi) j hj), pure_bind]
    simp [stackedField, List.flatMap_map])]
  rw [List.mapM_pure, pure_bind]

/-- Item i of a concatenation of equal-length lists is list i. -/
theorem chunk_at {α : Type} (L : List (List α)) (w i : Nat) (h : ∀ l ∈ L, l.length = w) (hi : i < L.length) :
    ((L.flatMap id).drop (i * w)).take w = L[i] := by
  have := congrArg (fun M => M[i]?) (chunks_flatMap L w h)
  simp only [List.getElem?_map, List.getElem?_range hi, Option.map_some, List.getElem?_eq_getElem hi] at this
  exact Option.some.inj this

/-- The stacked records' table has their rows, and row i is record i, each
field now typed: stacking computes the columns, so they have a type (D108). -/
theorem stacked_rows (n : Nat) (names : List String) (hne : names ≠ []) (recs : Nat → List (String × Value))
    (hnames : ∀ i < n, (recs i).map (·.1) = names) (cs : Nat → List Nat) (τs : Nat → ElemTy)
    (hT : ∀ i < n, ∀ j < names.length, Typed (cs j) (τs j) (((recs i).map (·.2)).getD j default)) :
    let r : Table := { cols := (List.range names.length).map fun j => (names.getD j "", stackedField n recs cs τs j) }
    r.rows = n ∧ ∀ i < n, r.row i = .record ((recs i).map fun f => (f.1, { f.2 with typed := true })) := by
  intro r
  have hL : 0 < names.length := List.length_pos_iff.mpr hne
  refine ⟨?_, ?_⟩
  · obtain ⟨L, hL'⟩ : ∃ L, names.length = L + 1 := ⟨names.length - 1, by omega⟩
    simp [r, Table.rows, hL', List.range_succ_eq_map, stackedField]
  · intro i hi
    simp only [r, Table.row, List.map_map]
    congr 1
    have hlen : (recs i).length = names.length := by rw [← hnames i hi, List.length_map]
    apply List.ext_getElem (by simp [hlen])
    intro j h1 h2
    have hj : j < names.length := by simpa using h1
    replace h2 : j < (recs i).length := by simpa using h2
    have hTj := hT i hi j hj
    have hfst : (recs i)[j].1 = names.getD j "" := by
      have := congrArg (fun l => l[j]?) (hnames i hi)
      simp only [List.getElem?_map, List.getElem?_eq_getElem h2, Option.map_some] at this
      simp [List.getD_eq_getElem?_getD, ← this]
    have hsnd : ((recs i).map (·.2)).getD j default = (recs i)[j].2 := by
      simp [List.getD_eq_getElem?_getD, h2]
    rw [hsnd] at hTj
    simp only [Function.comp, List.getElem_map, List.getElem_range]
    rw [← hfst]
    congr 1
    -- The column's item i is field j of record i.
    have hchunk := chunk_at ((List.range n).map fun i =>
        (((recs i).map (fun p : String × Value => p.2)).getD j default).elems)
      (prodNat (cs j)) i (fun l hl => by
        obtain ⟨i', hi', rfl⟩ := List.mem_map.mp hl
        exact (hT i' (List.mem_range.mp hi') j hj).len) (by simpa using hi)
    simp only [List.getElem_map, List.getElem_range] at hchunk
    rw [hsnd] at hchunk
    have hfm : ((List.range n).map fun i => (((recs i).map (fun p : String × Value => p.2)).getD j default).elems).flatMap id
        = (List.range n).flatMap fun i => (((recs i).map (fun p : String × Value => p.2)).getD j default).elems := by
      simp [List.flatMap_map]
    rw [hfm] at hchunk
    generalize (recs i)[j].2 = w at hTj hchunk ⊢
    obtain ⟨sh, ty, es, tp⟩ := w
    obtain ⟨hs, ht, -, -⟩ := hTj
    simp only at hs ht
    subst hs ht
    simp only [Value.item, stackedField, List.drop_succ_cons, List.drop_zero]
    rw [hchunk]

/-- Map-map fusion on a table's rows (가, each row a record): mapping G over the
rows of F's map is mapping `{G (F x)}` once, for every G, when F gives every row
a record with the same fields (at least one), each field holding values of one
shape and one type, and having that type (D108). A field with no type yet,
like `[]`, comes out of the stacked table typed, so G could tell the two
forms apart. -/
theorem map_map_table_rows (t : Table) (hn : 0 < t.rows) (names : List String) (hne : names ≠ [])
    (F G : Datum → Option Scalar → R Datum) (recs : Nat → List (String × Value))
    (hF : ∀ i < t.rows, F (t.row i) none = pure (.record (recs i)))
    (hnames : ∀ i < t.rows, (recs i).map (·.1) = names) (cs : Nat → List Nat) (τs : Nat → ElemTy)
    (hT : ∀ i < t.rows, ∀ j < names.length, Typed (cs j) (τs j) (((recs i).map (·.2)).getD j default))
    (hFieldsTyped : ∀ i < t.rows, ∀ f ∈ recs i, f.2.typed = true)
    (e₁ e₂ e₃ : Nat → ElemTy → R (Option (List Nat × ElemTy))) (k₁ k₂ k₃ : Option Bool)
    (ee₁ ee₂ ee₃ : ElemTy → R (Option (List Nat × ElemTy))) :
    (eachUnit .rows (.table t) F e₁ k₁ ee₁ >>= fun d => eachUnit .rows d G e₂ k₂ ee₂)
      = eachUnit .rows (.table t) (fun u key => F u key >>= fun r => G r key) e₃ k₃ ee₃ := by
  rw [each_rows_table, mapM_congr_mem' _ (g := fun i => pure (.record (recs i)))
    (fun i hi => hF i (List.mem_range.mp hi))]
  rw [List.mapM_pure, pure_bind, stackUnits_records t.rows hn .int names recs hnames cs τs hT, pure_bind]
  obtain ⟨hrows, hrow⟩ := stacked_rows t.rows names hne recs hnames cs τs hT
  rw [each_rows_table, each_rows_table, hrows]
  congr 1
  apply mapM_congr_mem'
  intro i hi
  have hi := List.mem_range.mp hi
  have hrec : (recs i).map (fun f => (f.1, { f.2 with typed := true })) = recs i := by
    conv => rhs; rw [← List.map_id (recs i)]
    exact List.map_congr_left fun f hf => by rw [with_typed_self _ (hFieldsTyped i hi f hf)]; rfl
  rw [hrow i hi, hrec, hF i hi, pure_bind]


/-! ### Groups: keyed dispatch, each result back in its rows' places -/

/-- A loop whose every step yields passes. -/
theorem forIn_yield_ok {α : Type} (l : List α) (body : α → PUnit → R (ForInStep PUnit))
    (h : ∀ x ∈ l, body x PUnit.unit = pure (.yield PUnit.unit)) :
    forIn l PUnit.unit body = pure PUnit.unit := by
  induction l with
  | nil => rfl
  | cons a l ih =>
    rw [List.forIn_cons, h a (by simp), pure_bind]
    exact ih (fun x hx => h x (by simp [hx]))

/-- The entry a key-unique list holds for key i. -/
theorem find?_key {β : Type} (L : List (Nat × β)) (hnd : (L.map (·.1)).Nodup) (i : Nat) (b : β)
    (hmem : (i, b) ∈ L) : L.find? (·.1 == i) = some (i, b) := by
  induction L with
  | nil => simp at hmem
  | cons a L ih =>
    rw [List.map_cons, List.nodup_cons] at hnd
    rcases List.mem_cons.mp hmem with h | h
    · subst h; simp
    · have hne : a.1 ≠ i := by
        intro he; apply hnd.1; rw [he]; exact List.mem_map.mpr ⟨(i, b), h, rfl⟩
      rw [List.find?_cons, show (a.1 == i) = false by simpa using hne]
      exact ih hnd.2 h

/-- A list cut into chunks of S and joined back is itself. -/
theorem flatMap_chunks {α : Type} (n S : Nat) (l : List α) (h : l.length = n * S) :
    (List.range n).flatMap (fun j => (l.drop (j * S)).take S) = l := by
  induction n generalizing l with
  | zero => simp at h ⊢; exact List.eq_nil_of_length_eq_zero (by simpa using h)
  | succ n ih =>
    rw [List.range_succ_eq_map, List.flatMap_cons, List.flatMap_map]
    have hd : (l.drop S).length = n * S := by simp [h, Nat.succ_mul]
    have := ih (l.drop S) hd
    simp only [Nat.zero_mul, List.drop_zero]
    conv => rhs; rw [← List.take_append_drop S l]
    congr 1
    rw [← this]
    congr 1
    funext j
    simp only [Nat.succ_mul]
    rw [Nat.add_comm (j * S) S, ← List.drop_drop]

theorem flatMap_range_getD {β : Type} (l : List Nat) (f : Nat → List β) :
    l.flatMap f = (List.range l.length).flatMap (fun j => f (l.getD j 0)) := by
  conv => lhs; rw [show l = (List.range l.length).map (l.getD · 0) from by
    apply List.ext_getElem (by simp); intro i h1 h2; simp [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem h1]]
  rw [List.flatMap_map]

theorem flatMap_congr_mem {α β : Type} (l : List α) (f g : α → List β) (h : ∀ a ∈ l, f a = g a) :
    l.flatMap f = l.flatMap g := by
  induction l with
  | nil => rfl
  | cons a l ih =>
    rw [List.flatMap_cons, List.flatMap_cons, h a (by simp), ih (fun b hb => h b (by simp [hb]))]

/-- What `scatterRows` builds: position i holds the item of the group whose row it is. -/
def scattered (p : Partition) (rs : List Value) (c : List Nat) (τ : ElemTy) : Value :=
  { shape := p.size :: c, ty := τ,
    elems := (List.range p.size).flatMap fun i =>
      (Option.map (fun x => x.snd)
        (List.find? (fun x => x.fst == i)
          (List.flatMap (fun x => List.map (fun j => (x.fst.getD j 0, ((Value.coerceTo τ x.snd).item j).elems))
            (List.range x.fst.length)) (p.members.zip rs)))).getD (List.replicate (prodNat c) Scalar.absent) }

theorem gather_scattered (p : Partition) (rs : List Value) (c : List Nat) (τ : ElemTy)
    (hlen : rs.length = p.members.length) (hnd : p.members.flatten.Nodup) (hlt : ∀ m ∈ p.members, ∀ j ∈ m, j < p.size)
    (hT : ∀ m r, (m, r) ∈ p.members.zip rs → m ≠ [] → Typed (m.length :: c) τ r) :
    ∀ m r, (m, r) ∈ p.members.zip rs → m ≠ [] → (scattered p rs c τ).gather m = { r with typed := true } := by
  intro m r hmr hm0
  have hTr := hT m r hmr hm0
  have hpc : ∀ (a : Nat) (l : List Nat), prodNat (a :: l) = a * prodNat l := fun a l => by
    have := prodNat_append [a] l; rwa [prodNat_single] at this
  -- Every entry the scatter places holds one item, of S elements.
  have hitem : ∀ (m' : List Nat) (r' : Value), (m', r') ∈ p.members.zip rs → ∀ j < m'.length,
      ((r'.coerceTo τ).item j).elems = (r'.item j).elems ∧ (r'.item j).elems.length = prodNat c := by
    intro m' r' hx j hj
    have hT' := hT m' r' hx (by intro he; subst he; simp at hj)
    have hce := coerceTo_elems hT' τ (Or.inl rfl)
    have hsh : (r'.coerceTo τ).shape = r'.shape := by
      unfold Value.coerceTo; split
      · rfl
      · split <;> rfl
    refine ⟨by simp only [Value.item, hce, hsh], ?_⟩
    simp only [Value.item, hT'.shape, List.drop_succ_cons, List.drop_zero, List.length_take, List.length_drop,
      hT'.len, hpc]
    have : j * prodNat c + prodNat c ≤ m'.length * prodNat c := by
      rw [← Nat.succ_mul]; exact Nat.mul_le_mul_right _ hj
    omega
  generalize hP : (List.flatMap (fun x => List.map (fun j => (x.fst.getD j 0, ((Value.coerceTo τ x.snd).item j).elems))
    (List.range x.fst.length)) (p.members.zip rs)) = placed
  have hplen : ∀ e ∈ placed, e.2.length = prodNat c := by
    intro e he
    rw [← hP] at he
    obtain ⟨⟨m', r'⟩, hx, he⟩ := List.mem_flatMap.mp he
    obtain ⟨j, hj, rfl⟩ := List.mem_map.mp he
    obtain ⟨h1, h2⟩ := hitem m' r' hx j (List.mem_range.mp hj)
    simp only; rw [h1, h2]
  have hkeys : (placed.map (·.1)).Nodup := by
    rw [← hP, List.map_flatMap]
    have : (p.members.zip rs).flatMap (fun x => (List.map (fun j => (x.fst.getD j 0,
        ((Value.coerceTo τ x.snd).item j).elems)) (List.range x.fst.length)).map (·.1)) = p.members.flatten := by
      rw [show p.members.flatten = (p.members.zip rs).flatMap (·.1) from by
        rw [← List.flatMap_id, show (p.members.zip rs).flatMap (fun x => x.fst)
            = ((p.members.zip rs).map Prod.fst).flatMap id by simp [List.flatMap_map],
          List.map_fst_zip (by omega)]]
      congr 1; funext x
      rw [List.map_map]
      apply List.ext_getElem (by simp); intro i h1 h2
      simp [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem h2]
    rw [this]; exact hnd
  have hmem : m ∈ p.members := (List.of_mem_zip hmr).1
  -- Position m[j] holds item j of r.
  have hlook : ∀ j < m.length,
      ((placed.find? (·.1 == m.getD j 0)).map (·.2)).getD (List.replicate (prodNat c) .absent) = (r.item j).elems := by
    intro j hj
    have hin : (m.getD j 0, ((r.coerceTo τ).item j).elems) ∈ placed := by
      rw [← hP]
      exact List.mem_flatMap.mpr ⟨(m, r), hmr, List.mem_map.mpr ⟨j, List.mem_range.mpr hj, rfl⟩⟩
    rw [find?_key placed hkeys _ _ hin]
    simp [(hitem m r hmr j hj).1]
  -- Every position's chunk has S elements.
  have hlooklen : ∀ i, (((placed.find? (·.1 == i)).map (·.2)).getD (List.replicate (prodNat c) .absent)).length
      = prodNat c := by
    intro i
    cases h : placed.find? (·.1 == i) with
    | none => simp
    | some e => simpa using hplen e (List.mem_of_find?_eq_some h)
  unfold scattered
  rw [hP]
  obtain ⟨rsh, rty, res, rtp⟩ := r
  obtain ⟨hs, ht, hl, -⟩ := hTr
  simp only at hs ht hl
  subst hs ht
  simp only [Value.gather, Value.item, List.drop_succ_cons, List.drop_zero, Value.mk.injEq, true_and, and_true]
  rw [flatMap_range_getD]
  have hchunk : ∀ j < m.length,
      ((((List.range p.size).flatMap fun i =>
        ((placed.find? (·.1 == i)).map (·.2)).getD (List.replicate (prodNat c) .absent)).drop
          (m.getD j 0 * prodNat c)).take (prodNat c))
        = ((res.drop (j * prodNat c)).take (prodNat c)) := by
    intro j hj
    have hi : m.getD j 0 < p.size := hlt m hmem _ (by
      simp [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem hj])
    rw [show ((List.range p.size).flatMap fun i =>
        ((placed.find? (·.1 == i)).map (·.2)).getD (List.replicate (prodNat c) .absent))
        = ((List.range p.size).map fun i =>
        ((placed.find? (·.1 == i)).map (·.2)).getD (List.replicate (prodNat c) .absent)).flatMap id by
      simp [List.flatMap_map]]
    rw [chunk_at _ _ _ (fun l hl => by obtain ⟨i, _, rfl⟩ := List.mem_map.mp hl; exact hlooklen i) (by simpa using hi)]
    simp only [List.getElem_map, List.getElem_range]
    have := hlook j hj
    simp only [Value.item, List.drop_succ_cons, List.drop_zero] at this
    exact this
  rw [flatMap_congr_mem _ _ _ (fun j hj => hchunk j (List.mem_range.mp hj))]
  exact flatMap_chunks _ _ _ (by rw [hl, hpc])

/-- An empty group places nothing, so the scatter's entries over the groups with
a row are its entries over them all. -/
theorem flatMap_filter_ne {β : Type} (l : List (List Nat × Value)) (f : List Nat × Value → List β)
    (hf : ∀ x ∈ l, x.1 = [] → f x = []) :
    (l.filter fun x => !x.fst.isEmpty).flatMap f = l.flatMap f := by
  induction l with
  | nil => rfl
  | cons x l ih =>
    have ih' := ih (fun y hy => hf y (by simp [hy]))
    by_cases hm : x.1 = []
    · simp [hm, hf x (by simp) hm, ih']
    · simp [hm, ih']

/-- Scattering each group's result into its rows, then gathering a group's rows,
gives the group's result back, for every group with a row, when some group
has one, the groups' rows are distinct positions inside the data, and each
such result has one item per row of its group, of one item shape c and one
type τ. An empty group's result is never read. The scatter computes its
result, so a result with no type yet comes back typed (D108). -/
theorem scatter_gather (p : Partition) (fb : Value) (rs : List Value) (c : List Nat) (τ : ElemTy)
    (hlen : rs.length = p.members.length) (hpos : ∃ m r, (m, r) ∈ p.members.zip rs ∧ m ≠ [])
    (hnd : p.members.flatten.Nodup) (hlt : ∀ m ∈ p.members, ∀ j ∈ m, j < p.size)
    (hT : ∀ m r, (m, r) ∈ p.members.zip rs → m ≠ [] → Typed (m.length :: c) τ r) :
    ∃ y, scatterRows p fb rs = pure y ∧ y.shape = p.size :: c ∧ y.ty = τ ∧
      (∀ m r, (m, r) ∈ p.members.zip rs → m ≠ [] → y.gather m = { r with typed := true }) ∧
      y = scattered p rs c τ := by
  have hmemF : ∀ x ∈ (p.members.zip rs).filter (fun (m, _) => !m.isEmpty), x ∈ p.members.zip rs ∧ x.1 ≠ [] := by
    intro ⟨m, r⟩ hx
    obtain ⟨h1, h2⟩ := List.mem_filter.mp hx
    exact ⟨h1, by simpa using h2⟩
  obtain ⟨m0, r0, hm0⟩ : ∃ m0 r0, ((p.members.zip rs).filter fun (m, _) => !m.isEmpty).head? = some (m0, r0) := by
    obtain ⟨m, r, hmr, hm⟩ := hpos
    cases hF : (p.members.zip rs).filter (fun (m, _) => !m.isEmpty) with
    | nil =>
      have : (m, r) ∈ (p.members.zip rs).filter (fun (m, _) => !m.isEmpty) := List.mem_filter.mpr ⟨hmr, by simpa using hm⟩
      rw [hF] at this; simp at this
    | cons x rest => exact ⟨x.1, x.2, by simp⟩
  have hx0 : (m0, r0) ∈ (p.members.zip rs).filter (fun (m, _) => !m.isEmpty) := List.mem_of_head? hm0
  obtain ⟨hz0, hne0⟩ := hmemF _ hx0
  have hT0 := hT m0 r0 hz0 hne0
  have hcell : List.drop 1 r0.shape = c := by rw [hT0.shape]; rfl
  have hall : (((p.members.zip rs).filter fun (m, _) => !m.isEmpty).all fun x => List.drop 1 x.snd.shape == c) = true := by
    rw [List.all_eq_true]
    intro x hx
    obtain ⟨hz, hne⟩ := hmemF x hx
    simp [(hT x.1 x.2 hz hne).shape]
  unfold scatterRows
  simp only [hm0, Option.map_some, Option.getD_some, hcell]
  rw [forIn_yield_ok _ _ (fun x hx => by
    obtain ⟨hz, hne⟩ := hmemF x hx
    have hTx := hT x.1 x.2 hz hne
    simp [Value.rank, hTx.shape]), pure_bind]
  simp only [hall, ↓reduceIte]
  have htys : ∀ t ∈ List.map (fun x => x.snd.ty)
      (List.filter (fun x => x.snd.typed) (List.filter (fun x => !x.fst.isEmpty) (p.members.zip rs))), t = τ := by
    intro t ht
    obtain ⟨⟨m, r⟩, hx, rfl⟩ := List.mem_map.mp ht
    obtain ⟨hx1, -⟩ := List.mem_filter.mp hx
    obtain ⟨hz, hne⟩ := List.mem_filter.mp hx1
    exact (hT m r hz (by simpa using hne)).ty
  have hg := gather_scattered p rs c τ hlen hnd hlt hT
  generalize List.map (fun x => x.snd.ty)
    (List.filter (fun x => x.snd.typed) (List.filter (fun x => !x.fst.isEmpty) (p.members.zip rs))) = T at htys ⊢
  cases T with
  | nil =>
    simp only [pure_bind, hT0.ty]
    rw [flatMap_filter_ne _ _ (fun x _ hx => by simp [hx])]
    exact ⟨_, rfl, rfl, rfl, hg, rfl⟩
  | cons t ts =>
    have ht : t = τ := htys t List.mem_cons_self
    subst ht
    simp only [foldlM_unify_same t ts (fun u hu => htys u (List.mem_cons_of_mem _ hu)), pure_bind]
    rw [flatMap_filter_ne _ _ (fun x _ hx => by simp [hx])]
    exact ⟨_, rfl, rfl, rfl, hg, rfl⟩

/-- The scatter reads the results only through the groups that have a row, and
its fallback only when there are none. -/
theorem scatterRows_congr (p : Partition) (a b : Value) (rs₁ rs₂ : List Value)
    (hfill : ((p.members.zip rs₁).filter fun (m, _) => !m.isEmpty) = ((p.members.zip rs₂).filter fun (m, _) => !m.isEmpty))
    (hpos : ((p.members.zip rs₂).filter fun (m, _) => !m.isEmpty) ≠ []) :
    scatterRows p a rs₁ = scatterRows p b rs₂ := by
  obtain ⟨x, rest, hx⟩ : ∃ x rest, ((p.members.zip rs₂).filter fun (m, _) => !m.isEmpty) = x :: rest := by
    cases h : ((p.members.zip rs₂).filter fun (m, _) => !m.isEmpty) with
    | nil => exact absurd h hpos
    | cons x rest => exact ⟨x, rest, rfl⟩
  unfold scatterRows
  rw [hfill, hx]
  simp only [List.head?_cons, Option.map_some, Option.getD_some]
  rfl

/-- Two result lists that agree on every group with a row keep the same groups. -/
theorem filter_zip_agree (ms : List (List Nat)) (r₁ r₂ : List Value) (hl : r₁.length = r₂.length)
    (h : ∀ i (h₁ : i < ms.length) (h₂ : i < r₁.length) (h₃ : i < r₂.length), ms[i] ≠ [] → r₁[i] = r₂[i]) :
    ((ms.zip r₁).filter fun (m, _) => !m.isEmpty) = ((ms.zip r₂).filter fun (m, _) => !m.isEmpty) := by
  induction ms generalizing r₁ r₂ with
  | nil => simp
  | cons m ms ih =>
    cases r₁ with
    | nil => cases r₂ with
      | nil => rfl
      | cons _ _ => simp at hl
    | cons x xs => cases r₂ with
      | nil => simp at hl
      | cons y ys =>
        have ih' := ih xs ys (by simpa using hl) (fun i h₁ h₂ h₃ hm => h (i + 1) (by simpa using h₁)
          (by simpa using h₂) (by simpa using h₃) (by simpa using hm))
        by_cases hm : m = []
        · subst hm; simp [ih']
        · have hxy : x = y := h 0 (by simp) (by simp) (by simp) (by simpa using hm)
          subst hxy
          simp [hm, ih']

/-- Running a list of steps where some return a fixed placeholder: changing the
placeholder changes only those results. -/
theorem mapM_placeholder {β : Type} (l : List Nat) (e : Nat → Bool) (g : Nat → R β) (a b : β) :
    l.mapM (fun i => if e i = true then pure a else g i)
      = (l.mapM (fun i => if e i = true then pure b else g i)).map
          (fun rs => (l.zip rs).map fun q => if e q.1 = true then a else q.2) := by
  induction l with
  | nil => rfl
  | cons i l ih =>
    rw [List.mapM_cons, List.mapM_cons, ih]
    by_cases hi : e i = true
    · simp only [hi, ↓reduceIte, pure_bind]
      cases hm : l.mapM (fun i => if e i = true then pure b else g i) with
      | error err => rfl
      | ok rs => simp [Except.map, bind, Except.bind, pure, Except.pure, hi]
    · simp only [hi, Bool.false_eq_true, ↓reduceIte]
      cases hg : g i with
      | error err => rfl
      | ok r =>
        cases hm : l.mapM (fun i => if e i = true then pure b else g i) with
        | error err => rfl
        | ok rs => simp [Except.map, bind, Except.bind, pure, Except.pure, hi]

/-- The groups `each` walks: group i's values, key and rows. -/
theorem groups_zip (p : Partition) (v : Value) (hk : p.keys.elems.length = p.members.length) :
    (((groupValues p v).map Datum.arr).zip p.keys.elems).zip p.members
      = (List.range p.members.length).map fun i =>
          ((Datum.arr (v.gather (p.members.getD i [])), p.keys.elems.getD i .absent), p.members.getD i []) := by
  apply List.ext_getElem (by simp [groupValues, hk])
  intro i h1 h2
  have hi : i < p.members.length := by simpa using h2
  simp [groupValues, List.getD_eq_getElem?_getD, List.getElem?_eq_getElem hi,
    List.getElem?_eq_getElem (show i < p.keys.elems.length by omega)]

/-- Map-map fusion on groups, for keyed dispatch (개, each group's result back
in its rows' places): dispatching G over the groups of F's dispatch is
dispatching `{G (F x)}` once, for every G, when some group has a row, the
groups' rows are distinct positions inside the data, and F gives each group
that has a row an array with one item per row of the group, of one item
shape c and one type τ, which it has (D108: the scatter gives back a result
with no type yet, like `[`none]`, typed, so G could tell the two forms
apart). An empty group gets a placeholder that the scatter never reads, so
empty groups are allowed: an enum key's partition has one for each declared
value no row holds. -/
theorem map_map_groups {τ} (p : Partition) (col : Value) (c : List Nat)
    (hk : p.keys.elems.length = p.members.length) (hpos : ∃ i < p.members.length, p.members.getD i [] ≠ [])
    (hnd : p.members.flatten.Nodup) (hlt : ∀ m ∈ p.members, ∀ j ∈ m, j < p.size)
    (F G : Datum → Option Scalar → R Datum) (fv : Nat → Value)
    (hF : ∀ i < p.members.length, p.members.getD i [] ≠ [] →
      F (.arr (col.gather (p.members.getD i []))) (some (p.keys.elems.getD i .absent)) = pure (.arr (fv i)))
    (hFT : ∀ i < p.members.length, p.members.getD i [] ≠ [] → Typed ((p.members.getD i []).length :: c) τ (fv i))
    (hResultsTyped : ∀ i < p.members.length, p.members.getD i [] ≠ [] → (fv i).typed = true)
    (e₁ e₂ e₃ : Nat → ElemTy → R (Option (List Nat × ElemTy))) (k₁ k₂ k₃ : Option Bool)
    (ee₁ ee₂ ee₃ : ElemTy → R (Option (List Nat × ElemTy))) :
    (eachUnit (.groups .inPlace) (.groups p col) F e₁ k₁ ee₁ >>= fun d =>
      groupsOf p d >>= fun g => eachUnit (.groups .inPlace) g G e₂ k₂ ee₂)
      = eachUnit (.groups .inPlace) (.groups p col) (fun u key => F u key >>= fun r => G r key) e₃ k₃ ee₃ := by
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
  obtain ⟨y, hy, hys, hyt, hyg, -⟩ := scatter_gather p col ((List.range p.members.length).map fv') c τ (by simp)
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
  have hgather : ∀ i < p.members.length, p.members.getD i [] ≠ [] → y.gather (p.members.getD i []) = fv i := by
    intro i hi hm
    have hfalse : (p.members.getD i []).isEmpty = false := (hne_iff i).mpr hm
    have := hyg (p.members.getD i []) (fv' i) (by rw [hzip]; exact List.mem_map.mpr ⟨i, List.mem_range.mpr hi, rfl⟩) hm
    simp only [fv', hfalse, Bool.false_eq_true, ↓reduceIte] at this
    rw [this, with_typed_self _ (hResultsTyped i hi hm)]
  have hgroups : groupsOf p (.arr y) = pure (.groups p y) := by
    have hns : y.isScalar = false := by simp [Value.isScalar, hys]
    simp [groupsOf, rowCount, hns, hys]
  -- Some group has a row, so no pass takes the all-empty early return.
  have hall : (p.members.all fun m => m.isEmpty) = false := by
    rw [Bool.eq_false_iff]
    intro h
    have hmem : p.members.getD i0 [] ∈ p.members := by
      rw [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem hi0, Option.getD_some]
      exact List.getElem_mem hi0
    exact hne0 (by simpa using List.all_eq_true.mp h _ hmem)
  rw [eachUnit.eq_def (.groups .inPlace) (.groups p col) F e₁ k₁ ee₁]
  dsimp only
  simp only [pure_bind]
  rw [groups_zip p col hk, List.mapM_map]
  simp only [Function.comp_def, bind_assoc]
  rw [hrs, pure_bind]
  simp only [hall, Bool.false_eq_true, ↓reduceIte]
  rw [hy, pure_bind, pure_bind, hgroups, pure_bind]
  rw [eachUnit.eq_def (.groups .inPlace) (.groups p y) G e₂ k₂ ee₂,
    eachUnit.eq_def (.groups .inPlace) (.groups p col) _ e₃ k₃ ee₃]
  dsimp only
  simp only [pure_bind, hall, Bool.false_eq_true, ↓reduceIte]
  rw [groups_zip p y hk, groups_zip p col hk, List.mapM_map, List.mapM_map]
  simp only [Function.comp_def]
  let g (i : Nat) : R Value := G (.arr (fv i)) (some (p.keys.elems.getD i .absent)) >>= Datum.asArray "a unit's result"
  symm
  rw [mapM_congr_mem' _ (g := fun i => if (p.members.getD i []).isEmpty = true then pure (ph col) else g i)
    (fun i hi => by
      have hi := List.mem_range.mp hi
      by_cases he : (p.members.getD i []).isEmpty = true
      · simp only [he, ↓reduceIte, ph]
      · have hne : p.members.getD i [] ≠ [] := (hne_iff i).mp (by simpa using he)
        simp only [he, Bool.false_eq_true, ↓reduceIte, hF i hi hne, pure_bind, g])]
  symm
  rw [mapM_congr_mem' _ (g := fun i => if (p.members.getD i []).isEmpty = true then pure (ph y) else g i)
    (fun i hi => by
      have hi := List.mem_range.mp hi
      by_cases he : (p.members.getD i []).isEmpty = true
      · simp only [he, ↓reduceIte, ph]
      · have hne : p.members.getD i [] ≠ [] := (hne_iff i).mp (by simpa using he)
        simp only [he, Bool.false_eq_true, ↓reduceIte, hgather i hi hne, g])]
  have hpl := mapM_placeholder (List.range p.members.length) (fun i => (p.members.getD i []).isEmpty) g (ph y) (ph col)
  rw [hpl]
  cases hb : (List.range p.members.length).mapM (fun i => if (p.members.getD i []).isEmpty = true then pure (ph col) else g i) with
  | error err => rfl
  | ok rs =>
    have hrl : rs.length = p.members.length := by simpa using mapM_ok_length _ _ _ hb
    simp only [Except.map, bind, Except.bind]
    let rs' := ((List.range p.members.length).zip rs).map fun q =>
      if (p.members.getD q.1 []).isEmpty = true then ph y else q.2
    have hfill := filter_zip_agree p.members rs' rs (by simp [rs', hrl]) (fun i h1 h2 h3 hm => by
      have hfalse : (p.members.getD i []).isEmpty = false := (hne_iff i).mpr (by
        simpa [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem h1] using hm)
      simp only [rs', List.getElem_map, List.getElem_zip, List.getElem_range]
      rw [hfalse]
      rfl)
    have hposF : ((p.members.zip rs).filter fun (m, _) => !m.isEmpty) ≠ [] := by
      intro he
      have hi0' : i0 < rs.length := by omega
      have hmem : (p.members.getD i0 [], rs[i0]) ∈ (p.members.zip rs).filter (fun (m, _) => !m.isEmpty) := by
        apply List.mem_filter.mpr
        refine ⟨?_, by simpa using hne0⟩
        rw [List.mem_iff_getElem]
        exact ⟨i0, by simp [hrl]; omega, by simp [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem hi0]⟩
      rw [he] at hmem; simp at hmem
    rw [scatterRows_congr p y col rs' rs hfill hposF]

/-! ### The hypotheses can be met

A 2 × 2 matrix's rows, a one-column table's rows, a partition of three rows
into two groups, and one with an empty group meet the laws' hypotheses, for
every G. -/

private def m22 : Value := { shape := [2, 2], ty := .int, elems := [.int 1, .int 2, .int 3, .int 4] }
private def idF : Datum → Option Scalar → R Datum := fun u _ => pure u

example (G : Datum → Option Scalar → R Datum) (e : Nat → ElemTy → R (Option (List Nat × ElemTy)))
    (kl : Option Bool) (ee : ElemTy → R (Option (List Nat × ElemTy))) :
    (eachUnit (.lanes .trailing) (.arr m22) idF e kl ee >>= fun d => eachUnit (.lanes .trailing) d G e kl ee)
      = eachUnit (.lanes .trailing) (.arr m22) (fun u key => idF u key >>= fun r => G r key) e kl ee := by
  have hl : lanes m22.shape 1 m22.elems = [[.int 1, .int 2], [.int 3, .int 4]] := by rfl
  exact map_map_lanes (τ := .int) .trailing m22 1 rfl (by decide) (by rw [hl]; simp) 2 idF G id
    (fun l _ => rfl)
    (fun l hl' => by
      rw [hl] at hl'
      simp at hl'
      rcases hl' with rfl | rfl <;>
        exact ⟨rfl, rfl, rfl, fun s hs => by
          simp [Value.vector] at hs; rcases hs with rfl | rfl <;> simp [Scalar.ty?]⟩) e e e kl kl kl ee ee ee

private def p2 : Partition := { keys := Value.vector .sym [.sym "a", .sym "b"], members := [[0, 2], [1]], size := 3 }
private def c3 : Value := Value.vector .int [.int 1, .int 2, .int 3]

example (G : Datum → Option Scalar → R Datum) (e : Nat → ElemTy → R (Option (List Nat × ElemTy)))
    (kl : Option Bool) (ee : ElemTy → R (Option (List Nat × ElemTy))) :
    (eachUnit (.groups .inPlace) (.groups p2 c3) idF e kl ee >>= fun d =>
      groupsOf p2 d >>= fun g => eachUnit (.groups .inPlace) g G e kl ee)
      = eachUnit (.groups .inPlace) (.groups p2 c3) (fun u key => idF u key >>= fun r => G r key) e kl ee :=
  map_map_groups (τ := .int) p2 c3 [] rfl ⟨0, by decide, by decide⟩ (by decide) (by decide) idF G
    (fun i => c3.gather (p2.members.getD i [])) (fun i _ _ => rfl)
    (fun i hi _ => by
      simp [p2] at hi
      rcases (by omega : i = 0 ∨ i = 1) with rfl | rfl <;>
        exact ⟨rfl, rfl, rfl, fun s hs => by
          simp [c3, p2, Value.vector, Value.gather, Value.item, prodNat] at hs
          rcases hs with rfl | rfl <;> simp [Scalar.ty?]⟩)
    (fun _ _ _ => rfl) e e e kl kl kl ee ee ee

/-- An enum key's partition: `` `b `` is declared, and no row holds it. -/
private def p3 : Partition :=
  { keys := Value.vector .sym [.sym "a", .sym "b", .sym "c"], members := [[0, 2], [], [1]], size := 3 }

example (G : Datum → Option Scalar → R Datum) (e : Nat → ElemTy → R (Option (List Nat × ElemTy)))
    (kl : Option Bool) (ee : ElemTy → R (Option (List Nat × ElemTy))) :
    (eachUnit (.groups .inPlace) (.groups p3 c3) idF e kl ee >>= fun d =>
      groupsOf p3 d >>= fun g => eachUnit (.groups .inPlace) g G e kl ee)
      = eachUnit (.groups .inPlace) (.groups p3 c3) (fun u key => idF u key >>= fun r => G r key) e kl ee :=
  map_map_groups (τ := .int) p3 c3 [] rfl ⟨0, by decide, by decide⟩ (by decide) (by decide) idF G
    (fun i => c3.gather (p3.members.getD i [])) (fun i _ _ => rfl)
    (fun i hi hm => by
      simp [p3] at hi
      rcases (by omega : i = 0 ∨ i = 1 ∨ i = 2) with rfl | rfl | rfl
      · exact ⟨rfl, rfl, rfl, fun s hs => by
          simp [c3, p3, Value.vector, Value.gather, Value.item, prodNat] at hs
          rcases hs with rfl | rfl <;> simp [Scalar.ty?]⟩
      · exact absurd rfl hm
      · exact ⟨rfl, rfl, rfl, fun s hs => by
          simp [c3, p3, Value.vector, Value.gather, Value.item, prodNat] at hs
          subst hs; simp [Scalar.ty?]⟩)
    (fun _ _ _ => rfl) e e e kl kl kl ee ee ee

private def colA : Value := Value.vector .int [.int 1, .int 2]
private def tA2 : Table := { cols := [("a", colA)] }
/-- F renames each row's field a to b. -/
private def renameF : Datum → Option Scalar → R Datum := fun u _ =>
  match u with
  | .record fs => pure (.record [("b", (fs.lookup "a").getD default)])
  | other => pure other

example (G : Datum → Option Scalar → R Datum) (e : Nat → ElemTy → R (Option (List Nat × ElemTy)))
    (kl : Option Bool) (ee : ElemTy → R (Option (List Nat × ElemTy))) :
    (eachUnit .rows (.table tA2) renameF e kl ee >>= fun d => eachUnit .rows d G e kl ee)
      = eachUnit .rows (.table tA2) (fun u key => renameF u key >>= fun r => G r key) e kl ee := by
  have hrows : tA2.rows = 2 := rfl
  exact map_map_table_rows tA2 (by rw [hrows]; omega) ["b"] (by simp) renameF G (fun i => [("b", colA.item i)])
    (fun i _ => by simp [renameF, Table.row, tA2])
    (fun i _ => rfl) (fun _ => []) (fun _ => .int)
    (fun i hi j hj => by
      rw [hrows] at hi
      simp at hj; subst hj
      rcases (by omega : i = 0 ∨ i = 1) with rfl | rfl <;>
        exact ⟨rfl, rfl, rfl, fun s hs => by
          simp [colA, Value.vector, Value.item, prodNat] at hs; subst hs; simp [Scalar.ty?]⟩)
    (fun i _ f hf => by simp only [List.mem_singleton] at hf; subst hf; rfl) e e e kl kl kl ee ee ee

end Garo.Proofs.UnitFusion
