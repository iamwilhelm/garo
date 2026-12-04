import Garo.Proofs.Structure

/-
§6.10's delta laws for operators (D98): what an engine does when rows
arrive, so that it touches only the new rows. D92 proved the aggregates'
laws; these are the maps, filters and joins between them.

- `map_concat`: `F기 (x 즘 y) = (F기 x) 즘 (F기 y)`. New elements, appended, are
  mapped on their own and appended.
- `select_concat`: `P니 (x 즘 y) = (P니 x) 즘 (P니 y)`. The same for a filter.
- `innerPairs_append_left`, `join_append_left`: new rows of A, appended, give
  the old join's rows, then the new rows' join, in order and column by
  column: `(A 즘 ΔA) 잼 B = (A 잼 B) 즘 (ΔA 잼 B)`. So an engine joins only the
  new rows and appends the result.
- `innerPairs_append_right_rows`, `innerPairs_append_right`: new rows of B
  add each A row's new pairs after its old ones, so the old and new rows interleave: the same rows as the
  old join's followed by the new rows' join, in another order.
- `concat_is_catRows`: on typed tables with the same columns, 즘 is `catRows`,
  each column's cells one table's rows after the other's.

A delete is the same law read backward, applied on each side of the removed
block: removing a block of a map's or filter's input, or of A's rows,
removes their results from the same place, since `F (a ++ b ++ c)` is
`F a ++ F b ++ F c` for each of these.

NOTE: the conditions are the operators' own, and one element type for the old
and new parts: 즘 converts an Int part that meets a Float one, which can
round it, so the surface law fails there (examples X9, X10). The map's F and the filter's P
do not fail and give one result of one type per element (§6.3's fusion
conditions); the join's keys are one lane (`KeyLane`, D79); the joined
tables' columns are well formed and A's two parts have the same columns,
with cells of one shape (`ColsCat`). Not covered: a grouping's delta, where
a new row joins its key's group (D83 proved coverage, not the groups'
order), and the outer joins' deltas, where a new B row can turn an
unmatched A row into a matched one.
-/
namespace Garo.Proofs.Delta

open Garo Garo.Core Garo.Proofs Garo.Proofs.Order Garo.Proofs.Fusion Garo.Proofs.Join Garo.Proofs.UnitFusion
  Garo.Proofs.JoinRows Garo.Proofs.Structure


variable {α : Type}

theorem matchesOf_append_left [DecidableEq α] (as das bs : List α) (i : Nat) (hi : i < as.length) :
    matchesOf (as ++ das) bs i = matchesOf as bs i := by
  unfold matchesOf
  apply List.filter_congr
  intro j _
  rw [List.getElem?_append_left hi]

theorem matchesOf_append_right [DecidableEq α] (as das bs : List α) (j : Nat) :
    matchesOf (as ++ das) bs (as.length + j) = matchesOf das bs j := by
  unfold matchesOf
  apply List.filter_congr
  intro b _
  rw [List.getElem?_append_right (by omega), Nat.add_sub_cancel_left]

/-- New rows of A, appended: the join's pairs are A's, then the new rows'
pairs, in order. So an engine appends the new rows' matches. -/
theorem innerPairs_append_left [DecidableEq α] (as das bs : List α) :
    innerPairs (as ++ das) bs = innerPairs as bs ++ (innerPairs das bs).map fun p => (p.1 + as.length, p.2) := by
  rw [innerPairs_eq, innerPairs_eq, innerPairs_eq, List.length_append, List.range_add, List.flatMap_append]
  congr 1
  · apply flatMap_congr'
    intro i hi
    rw [matchesOf_append_left as das bs i (List.mem_range.mp hi)]
  · rw [List.flatMap_map, List.map_flatMap]
    apply flatMap_congr'
    intro j _
    rw [matchesOf_append_right, List.map_map]
    simp [Function.comp_def, Nat.add_comm]

theorem matchesOf_append_B [DecidableEq α] (as bs dbs : List α) (i : Nat) :
    matchesOf as (bs ++ dbs) i = matchesOf as bs i ++ (matchesOf as dbs i).map (bs.length + ·) := by
  unfold matchesOf
  rw [List.length_append, List.range_add, List.filter_append, List.filter_map]
  congr 1
  · apply List.filter_congr
    intro j hj
    rw [List.getElem?_append_left (List.mem_range.mp hj)]
  · congr 1
    apply List.filter_congr
    intro j _
    simp only [Function.comp_apply]
    rw [List.getElem?_append_right (by omega), Nat.add_sub_cancel_left]

/-- New rows of B: each A row's pairs are its old ones, then its new ones. -/
theorem innerPairs_append_right_rows [DecidableEq α] (as bs dbs : List α) :
    innerPairs as (bs ++ dbs) = (List.range as.length).flatMap fun i => (matchesOf as bs i).map (i, ·)
      ++ ((matchesOf as dbs i).map (i, ·)).map fun p => (p.1, p.2 + bs.length) := by
  rw [innerPairs_eq]
  apply flatMap_congr'
  intro i _
  rw [matchesOf_append_B, List.map_append, List.map_map, List.map_map]
  simp [Function.comp_def, Nat.add_comm]

/-- So the join gains the new rows' pairs, but each lands beside its A row,
and the old and new pairs interleave. They are the same pairs as the old
join's followed by the new rows', in another order. -/
theorem innerPairs_append_right [DecidableEq α] (as bs dbs : List α) :
    (innerPairs as (bs ++ dbs)).Perm
      (innerPairs as bs ++ (innerPairs as dbs).map fun p => (p.1, p.2 + bs.length)) := by
  rw [innerPairs_append_right_rows, innerPairs_eq, innerPairs_eq, List.map_flatMap]
  exact perm_flatMap_append _ _ _

theorem vector_typed (ty : ElemTy) (es : List Scalar) (h : ∀ s ∈ es, s = .absent ∨ s.ty? = some ty) :
    Typed [es.length] ty (Value.vector ty es) :=
  { shape := rfl, ty := rfl, len := by simp [Value.vector, prodNat], elems := h }

theorem concat_vectors (ty : ElemTy) (es ds : List Scalar) (hes : ∀ s ∈ es, s = .absent ∨ s.ty? = some ty)
    (hds : ∀ s ∈ ds, s = .absent ∨ s.ty? = some ty) :
    concatArrays (Value.vector ty es) (Value.vector ty ds) = pure (Value.vector ty (es ++ ds)) := by
  rw [concat_typed _ _ (vector_typed ty es hes) (vector_typed ty ds hds)]
  simp [Value.vector]

/-- New elements, appended: a map of the whole is the map of the old, then
the map of the new (`F기 (x 즘 y) = (F기 x) 즘 (F기 y)`), for an F that does not
fail and gives one scalar of one type per element. -/
theorem map_concat (ty τ : ElemTy) (es ds : List Scalar) (F : Datum → Option Scalar → R Datum)
    (fs : Scalar → Scalar) (hF : ∀ s ∈ es ++ ds, F (elemUnit ty s) none = pure (elemUnit τ (fs s)))
    (hFT : ∀ s ∈ es ++ ds, fs s = .absent ∨ (fs s).ty? = some τ)
    (hty : ∀ s ∈ es ++ ds, s = .absent ∨ s.ty? = some ty)
    (empty : Nat → ElemTy → R (Option (List Nat × ElemTy))) (keepsLane : Option Bool)
    (emptyElem : ElemTy → R (Option (List Nat × ElemTy))) (he : emptyElem ty = pure (some ([], τ))) :
    (concatArrays (Value.vector ty es) (Value.vector ty ds) >>= fun xy =>
        eachUnit .elements (.arr xy) F empty keepsLane emptyElem)
      = (do
          let a ← eachUnit .elements (.arr (Value.vector ty es)) F empty keepsLane emptyElem
          let b ← eachUnit .elements (.arr (Value.vector ty ds)) F empty keepsLane emptyElem
          Datum.arr <$> concatArrays (← a.asArray "a map") (← b.asArray "a map")) := by
  have l : ∀ s ∈ es, s ∈ es ++ ds := fun s h => List.mem_append_left _ h
  have r : ∀ s ∈ ds, s ∈ es ++ ds := fun s h => List.mem_append_right _ h
  rw [concat_vectors ty es ds (fun s h => hty s (l s h)) (fun s h => hty s (r s h)), pure_bind,
    map_vector ty τ _ F fs hF hFT empty keepsLane emptyElem he,
    map_vector ty τ es F fs (fun s h => hF s (l s h)) (fun s h => hFT s (l s h)) empty keepsLane emptyElem he,
    map_vector ty τ ds F fs (fun s h => hF s (r s h)) (fun s h => hFT s (r s h)) empty keepsLane emptyElem he]
  simp only [pure_bind, Datum.asArray]
  rw [concat_vectors τ _ _ (fun t ht => by obtain ⟨s, hs, rfl⟩ := List.mem_map.mp ht; exact hFT s (l s hs))
    (fun t ht => by obtain ⟨s, hs, rfl⟩ := List.mem_map.mp ht; exact hFT s (r s hs)), List.map_append]
  rfl

/-- New elements, appended: a filter of the whole is the filter of the old,
then the filter of the new (`P니 (x 즘 y) = (P니 x) 즘 (P니 y)`), for a P that
does not fail. -/
theorem select_concat (ty : ElemTy) (es ds : List Scalar) (P : Datum → Option Scalar → R Datum)
    (p : Scalar → Bool) (hP : ∀ s ∈ es ++ ds, P (elemUnit ty s) none = pure (elemUnit .bool (.bool (p s))))
    (hty : ∀ s ∈ es ++ ds, s = .absent ∨ s.ty? = some ty)
    (empty : Nat → ElemTy → R (Option (List Nat × ElemTy))) (keepsLane : Option Bool)
    (emptyElem : ElemTy → R (Option (List Nat × ElemTy))) :
    (concatArrays (Value.vector ty es) (Value.vector ty ds) >>= fun xy => keep P xy empty keepsLane emptyElem)
      = (do
          let a ← keep P (Value.vector ty es) empty keepsLane emptyElem
          let b ← keep P (Value.vector ty ds) empty keepsLane emptyElem
          concatArrays a b) := by
  have l : ∀ s ∈ es, s ∈ es ++ ds := fun s h => List.mem_append_left _ h
  have r : ∀ s ∈ ds, s ∈ es ++ ds := fun s h => List.mem_append_right _ h
  rw [concat_vectors ty es ds (fun s h => hty s (l s h)) (fun s h => hty s (r s h)), pure_bind,
    keep_any ty _ P p hP empty keepsLane emptyElem,
    keep_any ty es P p (fun s h => hP s (l s h)) empty keepsLane emptyElem,
    keep_any ty ds P p (fun s h => hP s (r s h)) empty keepsLane emptyElem]
  simp only [pure_bind]
  rw [concat_vectors ty _ _ (fun s hs => hty s (l s (List.mem_filter.mp hs).1))
    (fun s hs => hty s (r s (List.mem_filter.mp hs).1)), List.filter_append]

/-! ### A join of new rows of A -/

/-- One column after another: the first's cells, then the second's. It has a
type when either does, as 즘 gives it (D108). -/
def rawCat (c d : Value) : Value :=
  { shape := (c.shape.headD 0 + d.shape.headD 0) :: c.shape.drop 1, ty := c.ty, elems := c.elems ++ d.elems,
    typed := c.typed || d.typed }

theorem item_cat (c d : Value) (n m : Nat) (hc : ColWF n c) (hsd : d.shape = m :: c.shape.drop 1) :
    (∀ p < n, ((rawCat c d).item p).elems = (c.item p).elems)
      ∧ (∀ q < m, ((rawCat c d).item (n + q)).elems = (d.item q).elems) := by
  have hds : d.shape.drop 1 = c.shape.drop 1 := by rw [hsd]; rfl
  have hcs : ((c.shape.headD 0 + d.shape.headD 0) :: c.shape.drop 1).drop 1 = c.shape.drop 1 := rfl
  refine ⟨fun p hp => ?_, fun q hq => ?_⟩
  · simp only [Value.item, rawCat, hcs]
    generalize hsz : prodNat (c.shape.drop 1) = sz
    have hlen : c.elems.length = n * sz := by rw [hc.len, hsz]
    have h1 : (p + 1) * sz ≤ n * sz := Nat.mul_le_mul_right _ hp
    rw [Nat.succ_mul] at h1
    rw [List.drop_append_of_le_length (by omega),
      List.take_append_of_le_length (by rw [List.length_drop]; omega)]
  · simp only [Value.item, rawCat, hcs, hds]
    rw [Nat.add_mul, ← hc.len, List.drop_length_add_append]
/-- Picking a column after another at the first's positions, then the
second's shifted past it, is the two picks one after the other. -/
theorem colPick_cat (c d : Value) (n m : Nat) (hc : ColWF n c) (hsd : d.shape = m :: c.shape.drop 1)
    (P Q : List Nat) (hP : ∀ p ∈ P, p < n) (hQ : ∀ q ∈ Q, q < m) :
    colPick (rawCat c d) ((P ++ Q.map (· + n)).map some) = rawCat (colPick c (P.map some)) (colPick d (Q.map some)) := by
  obtain ⟨hl, hr⟩ := item_cat c d n m hc hsd
  rw [colPick_some, colPick_some, colPick_some, List.flatMap_append, List.flatMap_map,
    flatMap_congr' (fun p hp => hl p (hP p hp)),
    flatMap_congr' (l := Q) (g := fun q => (d.item q).elems) (fun q hq => by
      show ((rawCat c d).item (q + n)).elems = _
      rw [Nat.add_comm]; exact hr q (hQ q hq))]
  have hds : d.shape.drop 1 = c.shape.drop 1 := by rw [hsd]; rfl
  simp [rawCat, hds]

/-- Picking one column at two lists of positions, one after the other, is the
two picks one after the other. -/
theorem colPick_append (c : Value) (P Q : List Nat) :
    colPick c ((P ++ Q).map some) = rawCat (colPick c (P.map some)) (colPick c (Q.map some)) := by
  rw [colPick_some, colPick_some, colPick_some]
  simp [rawCat, List.flatMap_append]

/-- Two tables with the same columns, one after the other: each column's
cells, the first's rows then the second's (what 즘 gives on typed columns,
`concat_tables`). -/
def catRows (X Y : Table) : Table := { cols := List.zipWith (fun a b => (a.1, rawCat a.2 b.2)) X.cols Y.cols }

/-- Two column lists that name the same columns in the same order. -/
def SameNames (X Y : List (String × Value)) : Prop := X.map (·.1) = Y.map (·.1)

theorem zipWith_filter (X Y : List (String × Value)) (h : SameNames X Y) (k : String) :
    (List.zipWith (fun a b => (a.1, rawCat a.2 b.2)) X Y).filter (·.1 != k)
      = List.zipWith (fun a b => (a.1, rawCat a.2 b.2)) (X.filter (·.1 != k)) (Y.filter (·.1 != k)) := by
  induction X generalizing Y with
  | nil => cases Y <;> simp_all [SameNames]
  | cons a X ih =>
    cases Y with
    | nil => simp [SameNames] at h
    | cons b Y =>
      simp only [SameNames, List.map_cons, List.cons.injEq] at h
      obtain ⟨hab, hXY⟩ := h
      simp only [List.zipWith_cons_cons, List.filter_cons]
      rw [← hab]
      by_cases hk : (a.1 != k) = true
      · simp only [hk, ↓reduceIte, List.zipWith_cons_cons, ih Y hXY]
      · simp only [hk, Bool.false_eq_true, ↓reduceIte, ih Y hXY]

theorem lookup_zipWith (X Y : List (String × Value)) (h : SameNames X Y) (k : String) (c d : Value)
    (hc : X.lookup k = some c) (hd : Y.lookup k = some d) :
    (List.zipWith (fun a b => (a.1, rawCat a.2 b.2)) X Y).lookup k = some (rawCat c d) := by
  induction X generalizing Y with
  | nil => simp at hc
  | cons a X ih =>
    cases Y with
    | nil => simp at hd
    | cons b Y =>
      simp only [SameNames, List.map_cons, List.cons.injEq] at h
      obtain ⟨hab, hXY⟩ := h
      obtain ⟨na, va⟩ := a
      obtain ⟨nb, vb⟩ := b
      simp only at hab
      subst hab
      simp only [List.zipWith_cons_cons, List.lookup] at hc hd ⊢
      by_cases hk : (k == na) = true
      · simp only [hk] at hc hd ⊢
        cases hc; cases hd; rfl
      · simp only [hk] at hc hd ⊢
        exact ih Y hXY hc hd

/-- Two tables' columns, pairwise of one name and cell shape, the first's
of n rows and the second's of m. -/
def ColsCat (n m : Nat) : List (String × Value) → List (String × Value) → Prop
  | [], [] => True
  | a :: X, b :: Y => a.1 = b.1 ∧ ColWF n a.2 ∧ b.2.shape = m :: a.2.shape.drop 1 ∧ ColsCat n m X Y
  | _, _ => False

theorem colsCat_names (n m : Nat) (X Y : List (String × Value)) (h : ColsCat n m X Y) : SameNames X Y := by
  induction X generalizing Y with
  | nil => cases Y <;> simp_all [ColsCat, SameNames]
  | cons a X ih =>
    cases Y with
    | nil => simp [ColsCat] at h
    | cons b Y =>
      obtain ⟨h1, -, -, h4⟩ := h
      have := ih Y h4
      simp only [SameNames, List.map_cons, List.cons.injEq] at this ⊢
      exact ⟨h1, this⟩

theorem colsCat_filter (n m : Nat) (X Y : List (String × Value)) (h : ColsCat n m X Y) (k : String) :
    ColsCat n m (X.filter (·.1 != k)) (Y.filter (·.1 != k)) := by
  induction X generalizing Y with
  | nil => cases Y <;> simp_all [ColsCat]
  | cons a X ih =>
    cases Y with
    | nil => simp [ColsCat] at h
    | cons b Y =>
      obtain ⟨h1, h2, h3, h4⟩ := h
      simp only [List.filter_cons]
      rw [← h1]
      by_cases hk : (a.1 != k) = true
      · simp only [hk, ↓reduceIte, ColsCat]; exact ⟨h1, h2, h3, ih Y h4⟩
      · simp only [hk, Bool.false_eq_true, ↓reduceIte]; exact ih Y h4

/-- Picking two tables one after the other at the first's rows, then the
second's shifted past them, is the two picks one after the other. -/
theorem pick_catRows (n m : Nat) (X Y : List (String × Value)) (h : ColsCat n m X Y)
    (P Q : List Nat) (hP : ∀ p ∈ P, p < n) (hQ : ∀ q ∈ Q, q < m) :
    (catRows ⟨X⟩ ⟨Y⟩).pick ((P ++ Q.map (· + n)).map some)
      = catRows ((Table.mk X).pick (P.map some)) ((Table.mk Y).pick (Q.map some)) := by
  simp only [catRows, table_pick, Table.mk.injEq]
  induction X generalizing Y with
  | nil => cases Y <;> simp_all [ColsCat]
  | cons a X ih =>
    cases Y with
    | nil => simp [ColsCat] at h
    | cons b Y =>
      obtain ⟨h1, h2, h3, h4⟩ := h
      simp only [List.zipWith_cons_cons, List.map_cons, List.cons.injEq]
      exact ⟨by rw [colPick_cat a.2 b.2 n m h2 h3 P Q hP hQ], ih Y h4⟩

/-- Picking one table at two lists of positions is the two picks one after
the other. -/
theorem pick_append_rows (X : List (String × Value)) (P Q : List Nat) :
    (Table.mk X).pick ((P ++ Q).map some) = catRows ((Table.mk X).pick (P.map some)) ((Table.mk X).pick (Q.map some)) := by
  simp only [catRows, table_pick, Table.mk.injEq]
  induction X with
  | nil => rfl
  | cons a X ih =>
    simp only [List.map_cons, List.zipWith_cons_cons, List.cons.injEq]
    exact ⟨by rw [colPick_append], ih⟩

theorem colsCat_length (n m : Nat) (X Y : List (String × Value)) (h : ColsCat n m X Y) : X.length = Y.length := by
  induction X generalizing Y with
  | nil => cases Y <;> simp_all [ColsCat]
  | cons a X ih =>
    cases Y with
    | nil => simp [ColsCat] at h
    | cons b Y => simp only [List.length_cons, ih Y h.2.2.2]

theorem rawCat_keyVec [DecidableEq α] (L : KeyLane α) (xs ys : List α) :
    rawCat (keyVec L xs) (keyVec L ys) = keyVec L (xs ++ ys) := by
  simp [rawCat, keyVec, Value.vector]

/-- §6.10's delta for a join: new rows of A, appended, give the old join's
rows, then the new rows' join, column by column: `(A 즘 ΔA) 잼 B` is
`(A 잼 B) 즘 (ΔA 잼 B)`. So an engine joins only the new rows. -/
theorem join_append_left [DecidableEq α] [Inhabited α] (L : KeyLane α) (k : String) (A A' B : Table)
    (as as' bs : List α) (hA : A.cols.lookup k = some (keyVec L as)) (hA' : A'.cols.lookup k = some (keyVec L as'))
    (hB : B.cols.lookup k = some (keyVec L bs)) (hcat : ColsCat as.length as'.length A.cols A'.cols)
    (hdisj : ∀ n ∈ (dropCol B k).cols.map (·.1), n ∉ (dropCol A k).cols.map (·.1)) :
    joinOnKey .inner k k (catRows A A') B
      = pure (.table (catRows (innerJoinOf L k A B as bs) (innerJoinOf L k A' B as' bs))) := by
  have hnames := colsCat_names _ _ _ _ hcat
  have hlk : (catRows A A').cols.lookup k = some (keyVec L (as ++ as')) := by
    rw [catRows, lookup_zipWith _ _ hnames k _ _ hA hA', rawCat_keyVec]
  have hdrop : dropCol (catRows A A') k = catRows (dropCol A k) (dropCol A' k) := by
    simp only [dropCol, catRows, zipWith_filter _ _ hnames]
  have hdn : (dropCol (catRows A A') k).cols.map (·.1) = (dropCol A k).cols.map (·.1) := by
    rw [hdrop]
    have hl := colsCat_length _ _ _ _ (colsCat_filter _ _ _ _ hcat k)
    simp only [catRows, dropCol] at hl ⊢
    generalize A.cols.filter (·.1 != k) = X at hl ⊢
    generalize A'.cols.filter (·.1 != k) = Y at hl ⊢
    induction X generalizing Y with
    | nil => rfl
    | cons a X ih => cases Y with
      | nil => simp at hl
      | cons b Y => simp only [List.zipWith_cons_cons, List.map_cons, ih Y (by simpa using hl)]
  rw [inner_join_is L k _ B _ bs hlk hB (by rw [hdn]; exact hdisj)]
  congr 2
  unfold innerJoinOf
  rw [innerPairs_append_left]
  have hIP : ∀ p ∈ innerPairs as bs, p.1 < as.length := fun p hp => (mem_innerPairs hp).1
  have hIP' : ∀ p ∈ innerPairs as' bs, p.1 < as'.length := fun p hp => (mem_innerPairs hp).1
  have hkey : ((innerPairs as bs ++ (innerPairs as' bs).map fun p => (p.1 + as.length, p.2)).map
        fun p => (as ++ as').getD p.1 default)
      = (innerPairs as bs).map (fun p => as.getD p.1 default)
        ++ (innerPairs as' bs).map (fun p => as'.getD p.1 default) := by
    rw [List.map_append, List.map_map]
    congr 1
    · apply List.map_congr_left; intro p hp
      simp only [List.getD_eq_getElem?_getD, List.getElem?_append_left (hIP p hp)]
    · apply List.map_congr_left; intro p _
      simp only [Function.comp_apply, List.getD_eq_getElem?_getD]
      rw [List.getElem?_append_right (by omega), Nat.add_sub_cancel]
  have hposA : ((innerPairs as bs ++ (innerPairs as' bs).map fun p => (p.1 + as.length, p.2)).map fun p => some p.1)
      = (((innerPairs as bs).map (·.1)) ++ ((innerPairs as' bs).map (·.1)).map (· + as.length)).map some := by
    simp [List.map_map, Function.comp_def]
  have hposB : ((innerPairs as bs ++ (innerPairs as' bs).map fun p => (p.1 + as.length, p.2)).map fun p => some p.2)
      = (((innerPairs as bs).map (·.2)) ++ ((innerPairs as' bs).map (·.2))).map some := by
    simp [List.map_map, Function.comp_def]
  have e1 : ∀ (t : Table) (xs : List α) (ys : List α), ((innerPairs xs ys).map fun p => some p.1)
      = ((innerPairs xs ys).map (·.1)).map some := fun _ _ _ => by simp [List.map_map, Function.comp_def]
  have e2 : ∀ (xs : List α) (ys : List α), ((innerPairs xs ys).map fun p => some p.2)
      = ((innerPairs xs ys).map (·.2)).map some := fun _ _ => by simp [List.map_map, Function.comp_def]
  rw [hkey, hposA, hposB, hdrop, e1 A as bs, e1 A' as' bs, e2 as bs, e2 as' bs]
  simp only [dropCol]
  rw [pick_catRows _ _ _ _ (colsCat_filter _ _ _ _ hcat k) _ _
      (fun p hp => by obtain ⟨q, hq, rfl⟩ := List.mem_map.mp hp; exact hIP q hq)
      (fun p hp => by obtain ⟨q, hq, rfl⟩ := List.mem_map.mp hp; exact hIP' q hq),
    pick_append_rows]
  have hlen : (({ cols := A.cols.filter (·.1 != k) } : Table).pick
        (((innerPairs as bs).map (·.1)).map some)).cols.length
      = (({ cols := A'.cols.filter (·.1 != k) } : Table).pick
        (((innerPairs as' bs).map (·.1)).map some)).cols.length := by
    simp only [table_pick, List.length_map]
    exact colsCat_length _ _ _ _ (colsCat_filter _ _ _ _ hcat k)
  simp only [catRows]
  rw [List.zipWith_append (by simp only [List.length_cons]; rw [hlen])]
  simp only [List.zipWith_cons_cons, rawCat_keyVec]

/-- On typed tables with the same columns, 즘 is `catRows`. -/
theorem concat_is_catRows (k : Nat) (name : Nat → String) (cell : Nat → List Nat) (ty : Nat → ElemTy) (rs rt : Nat)
    (cs ds : Nat → Value) (hinj : ∀ i < k, ∀ j < k, name i = name j → i = j)
    (hcs : ∀ j < k, Typed (rs :: cell j) (ty j) (cs j)) (hds : ∀ j < k, Typed (rt :: cell j) (ty j) (ds j)) :
    concatData .same (.table (colsTable k name cs)) (.table (colsTable k name ds))
      = pure (.table (catRows (colsTable k name cs) (colsTable k name ds))) := by
  rw [concat_tables k name cell ty rs rt cs ds hinj hcs hds]
  congr 2
  simp only [catRows, colsTable, Table.mk.injEq]
  rw [List.zipWith_map, List.zipWith_self]
  apply List.map_congr_left
  intro j hj
  have hj := List.mem_range.mp hj
  simp only [rawCat, (hcs j hj).shape, (hds j hj).shape, (hcs j hj).ty, List.headD_cons]
  rfl

end Garo.Proofs.Delta
