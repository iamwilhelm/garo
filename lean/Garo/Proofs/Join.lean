import Garo.Proofs.Fusion

/-
§6.8's join laws, proved about the join code (`joinPairs` in
`Garo/Core/Index.lean`, `joinOnKey`, `pairedRows` and `besideEachOther` in
`Garo/Core/Data.lean`, and `Table.pick`):

- `inner_assoc`: inner join is associative, `(A 잼 B) 잼 C = A 잼 (B 잼 C)`,
  exactly: the same rows in the same order, the same columns in the same
  order, the same key column.
- `full_outer_symm`: full outer alignment is symmetric, `A 쟁 B ≅ B 쟁 A`.
- `left_right_mirror`: `A 잰 B ≅ B 잭 A`.

≅ is `SameRows`: the same column names in any order, and the same rows in
any order, each row read as a function from column names to cells.

NOTE: the conditions are part of the result.

- **Keys of one type whose `=` is equality** (`KeyLane`: Int, Sym, Text,
  Bool, Date, Duration, an enum's values). The proofs need key equality to
  be transitive, which it is across Int and Float keys too, since they
  compare by exact value (D90; it was not when `=` rounded the Int, tracker
  #72). Mixed and Float keys are still not covered here: Lean has no
  lemmas about its Float model's `==`.
- **One key value per row.** The key column is a vector (`keyVec`). A key
  column of arrays is refused (`keyColumn`, D79.5): it was matched element
  by element, as if each element were a row.
- **Well-formed columns**: each column of n rows holds n cells of one shape.
- **No column name on two tables**, the key aside. A shared name is refused
  (D57.2), and which refusal is reported can depend on the grouping.
- The key has one name on both sides, `` 잼 `k A B ``; a pair of names
  (D66) is the one-name join after a rename (`pair_key_rename`,
  `Garo/Proofs/JoinGaps.lean`, D96).

The anti join (잿), the index pairs (쟂) and the predicate join (`F재`) are
covered in `Garo/Proofs/JoinGaps.lean` (D96). The evaluator around
`joinOnKey`, which only reads the key's name and the two tables, is not.

How: `joinPairs` and `joinOnKey` have closed forms for lawful keys
(`joinPairs_lane`, `join_is`). For associativity, both groupings enumerate
the same triples of rows (`left_grouping`, `right_grouping`), and picking
rows from picked rows composes (`pick_pick`). For the two ≅ laws, each
policy's row pairs split into matched pairs, A's unmatched rows and B's
unmatched rows, and swapping the tables swaps those roles (`double_enum`,
`full_pairs_symm`, `right_left_pairs`).
-/
namespace Garo.Proofs.Join

open Garo Garo.Core Garo.Proofs.Order Garo.Proofs.Fusion


variable {α : Type}

/-- A key type whose `=` is equality: keys of one type that compare exactly. -/
structure KeyLane (α : Type) [DecidableEq α] where
  ty : ElemTy
  g : α → Scalar
  eq : ∀ a b, scalarBinop .eq (g a) (g b) = pure (.bool (decide (a = b)))
  present : ∀ a, (g a).isAbsent = false
  gty : ∀ a, (g a).ty? = some ty
  notFloat : (ty == .float) = false

theorem keysEqual_lane [DecidableEq α] (L : KeyLane α) (a b : α) :
    keysEqual (L.g a) (L.g b) = pure (decide (a = b)) := by
  simp [keysEqual, L.eq]

def intKeys : KeyLane Int where
  ty := .int
  g := .int
  eq := fun a b => by simp [scalarBinop, intBinop, compareBy]; rfl
  present := fun _ => rfl
  gty := fun _ => rfl
  notFloat := rfl

def symKeys : KeyLane String where
  ty := .sym
  g := .sym
  eq := fun a b => by simp [scalarBinop, ordBinop, compareBy]; rfl
  present := fun _ => rfl
  gty := fun _ => rfl
  notFloat := rfl

def textKeys : KeyLane String where
  ty := .text
  g := .text
  eq := fun a b => by simp [scalarBinop, ordBinop, compareBy]; rfl
  present := fun _ => rfl
  gty := fun _ => rfl
  notFloat := rfl

def boolKeys : KeyLane Bool where
  ty := .bool
  g := .bool
  eq := fun a b => by cases a <;> cases b <;> rfl
  present := fun _ => rfl
  gty := fun _ => rfl
  notFloat := rfl

def dateKeys : KeyLane Int where
  ty := .date
  g := .date
  eq := fun a b => by simp (config := { decide := true }) [scalarBinop, ordBinop, compareBy]; rfl
  present := fun _ => rfl
  gty := fun _ => rfl
  notFloat := rfl

def durationKeys : KeyLane Int where
  ty := .duration
  g := .duration
  eq := fun a b => by simp (config := { decide := true }) [scalarBinop, ordBinop, compareBy]; rfl
  present := fun _ => rfl
  gty := fun _ => rfl
  notFloat := rfl

def enumKeys (s : EnumTy) : KeyLane Nat where
  ty := .enm s
  g := .enm s
  eq := fun a b => by simp [scalarBinop, bne, enum_beq_self, ordBinop, compareBy]; rfl
  present := fun _ => rfl
  gty := fun _ => rfl
  notFloat := rfl

theorem filterAuxM_pure {β : Type} (f : β → R Bool) (p : β → Bool) (l acc : List β)
    (h : ∀ j ∈ l, f j = pure (p j)) :
    List.filterAuxM f l acc = pure ((l.filter p).reverse ++ acc) := by
  induction l generalizing acc with
  | nil => simp [List.filterAuxM]
  | cons j js ih =>
    simp only [List.filterAuxM, h j List.mem_cons_self, pure_bind]
    rw [ih _ fun x hx => h x (List.mem_cons_of_mem _ hx)]
    cases hp : p j <;> simp [hp]

theorem filterM_pure' {β : Type} (f : β → R Bool) (p : β → Bool) (l : List β)
    (h : ∀ j ∈ l, f j = pure (p j)) : l.filterM f = pure (l.filter p) := by
  simp [List.filterM, filterAuxM_pure f p l [] h]

/-- The B rows a row i of A matches. -/
def matchesOf [DecidableEq α] (as bs : List α) (i : Nat) : List Nat :=
  (List.range bs.length).filter fun j => decide (as[i]? = bs[j]?)

def perAOf [DecidableEq α] (as bs : List α) : List (Nat × List Nat) :=
  (List.range as.length).map fun i => (i, matchesOf as bs i)

/-- `joinPairs` after its per-A matches, as the code computes it. -/
def pairsAfter (policy : JoinPolicy) (perA : List (Nat × List Nat)) (nb : Nat) : List (Option Nat × Option Nat) :=
  let matched := perA.flatMap fun (i, js) => js.map fun j => (some i, some j)
  let hitB := matched.filterMap (·.2)
  let unmatchedB := ((List.range nb).filter (!hitB.contains ·)).map fun j => ((none : Option Nat), some j)
  let leftMajor (keepA : Bool) := perA.flatMap fun (i, js) =>
    if js.isEmpty then (if keepA then [(some i, (none : Option Nat))] else []) else js.map fun j => (some i, some j)
  match policy with
    | .left => leftMajor true
    | .right => leftMajor false ++ unmatchedB
    | .full => leftMajor true ++ unmatchedB
    | .anti => (perA.filter (·.2.isEmpty)).map fun (i, _) => (some i, (none : Option Nat))
    | .inner | .pairs => matched

theorem joinPairs_lane [DecidableEq α] (L : KeyLane α) (policy : JoinPolicy) (as bs : List α) :
    joinPairs policy (as.map L.g) (bs.map L.g) = pure (pairsAfter policy (perAOf as bs) bs.length) := by
  have hper : ((List.range (as.map L.g).length).mapM fun i => do
      pure (i, ← (List.range (bs.map L.g).length).filterM fun j =>
        keysEqual ((as.map L.g).getD i .absent) ((bs.map L.g).getD j .absent)))
      = pure (perAOf as bs) := by
    rw [mapM_congr_mem' _ (g := fun i => pure (i, matchesOf as bs i))]
    · simp [List.mapM_pure, perAOf]
    · intro i hi
      have hi : i < as.length := by simpa using hi
      rw [filterM_pure' _ (fun j => decide (as[i]? = bs[j]?))]
      · simp only [pure_bind, List.length_map]; rfl
      · intro j hj
        have hj : j < bs.length := by simpa using hj
        simp [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem hi, List.getElem?_eq_getElem hj,
          keysEqual_lane]
  unfold joinPairs
  rw [hper, pure_bind]
  simp only [List.length_map]
  rfl


theorem besideEachOther_disjoint (a b : Table) (h : ∀ n ∈ b.cols.map (·.1), a.cols.lookup n = none) :
    besideEachOther a b = pure { cols := a.cols ++ b.cols } := by
  unfold besideEachOther
  suffices ∀ l : List (String × Value), (∀ n ∈ l.map (·.1), a.cols.lookup n = none) →
      (forIn l PUnit.unit fun (x : String × Value) (r : PUnit) => do
        if (a.cols.lookup x.1).isSome = true then
          fail ErrKind.typeErr s!"both tables have a column named {x.1}; rename one first (D57: no silent renames)"
        pure (ForInStep.yield PUnit.unit) : R PUnit) = pure PUnit.unit by
    rw [this b.cols h]; rfl
  intro l hl
  induction l with
  | nil => rfl
  | cons x xs ih =>
    rw [List.forIn_cons]
    have hx : a.cols.lookup x.1 = none := hl x.1 (by simp)
    simp only [hx, Option.isSome_none, Bool.false_eq_true, ite_false, pure_bind]
    exact ih fun n hn => hl n (by simp only [List.map_cons]; exact List.mem_cons_of_mem _ hn)

/-- A table's columns other than k (`joinOnKey`'s `without`). -/
def dropCol (t : Table) (k : String) : Table := { cols := t.cols.filter (·.1 != k) }

/-- The inner join's matched pairs: A's order, then each A row's matches in B's order. -/
def innerPairs [DecidableEq α] (as bs : List α) : List (Nat × Nat) :=
  (perAOf as bs).flatMap fun (i, js) => js.map (i, ·)

theorem pairsAfter_inner [DecidableEq α] (as bs : List α) (n : Nat) :
    pairsAfter .inner (perAOf as bs) n = (innerPairs as bs).map fun p => (some p.1, some p.2) := by
  simp [pairsAfter, innerPairs, List.map_flatMap, Function.comp_def]

/-- A key column of these keys. -/
def keyVec [DecidableEq α] (L : KeyLane α) (as : List α) : Value := Value.vector L.ty (as.map L.g)

/-- What an inner join gives: the key, then A's other columns and B's, at the
matched pairs. -/
def innerJoinOf [DecidableEq α] [Inhabited α] (L : KeyLane α) (k : String) (A B : Table) (as bs : List α) : Table :=
  { cols := (k, keyVec L ((innerPairs as bs).map fun p => as.getD p.1 default))
      :: ((dropCol A k).pick ((innerPairs as bs).map fun p => some p.1)).cols
        ++ ((dropCol B k).pick ((innerPairs as bs).map fun p => some p.2)).cols }

theorem mk'_typed (shape : List Nat) (τ : ElemTy) (es : List Scalar) (h : ∀ s ∈ es, s.ty? = some τ)
    (hf : (τ == .float) = false) : Value.mk' shape τ es = { shape, ty := τ, elems := es } := by
  have htys : es.filterMap Scalar.ty? = es.map fun _ => τ := by
    induction es with
    | nil => rfl
    | cons s ss ih =>
      simp [h s List.mem_cons_self, ih fun t ht => h t (List.mem_cons_of_mem _ ht)]
  have hf' : (ElemTy.float == τ) = false := by
    cases τ <;> first | rfl | (exfalso; revert hf; decide)
  have hnf : (es.map fun _ => τ).contains .float = false := by
    simp [List.contains_eq_any_beq, hf']
  unfold Value.mk'
  simp only [htys, hnf, Bool.false_and, Bool.false_eq_true, ite_false]
  cases es <;> simp

theorem mem_innerPairs [DecidableEq α] {as bs : List α} {p : Nat × Nat} (h : p ∈ innerPairs as bs) :
    p.1 < as.length ∧ p.2 < bs.length ∧ as[p.1]? = bs[p.2]? := by
  simp [innerPairs, perAOf, matchesOf] at h
  obtain ⟨i, js, ⟨i', hi, rfl, rfl⟩, j, hj, rfl⟩ := h
  simp only [List.mem_filter, List.mem_range, decide_eq_true_eq] at hj
  exact ⟨hi, hj.1, hj.2⟩

theorem pick_names (t : Table) (ps : List (Option Nat)) : (t.pick ps).cols.map (·.1) = t.cols.map (·.1) := by
  simp [Table.pick, List.map_map, Function.comp_def]

theorem lookup_none_of_not_mem {β : Type} (cols : List (String × β)) (n : String) (h : n ∉ cols.map (·.1)) :
    cols.lookup n = none := by
  induction cols with
  | nil => rfl
  | cons c cs ih =>
    obtain ⟨m, v⟩ := c
    simp only [List.map_cons, List.mem_cons, not_or] at h
    have hne : (n == m) = false := by simpa using h.1
    simp [List.lookup, hne, ih h.2]

theorem dropCol_names (t : Table) (k : String) : ∀ n ∈ (dropCol t k).cols.map (·.1), n ≠ k := by
  intro n hn
  simp only [dropCol, List.mem_map, List.mem_filter, bne_iff_ne, ne_eq] at hn
  obtain ⟨c, ⟨_, hc⟩, rfl⟩ := hn
  exact hc

theorem inner_join_is [DecidableEq α] [Inhabited α] (L : KeyLane α) (k : String) (A B : Table) (as bs : List α)
    (hA : A.cols.lookup k = some (keyVec L as)) (hB : B.cols.lookup k = some (keyVec L bs))
    (hdisj : ∀ n ∈ (dropCol B k).cols.map (·.1), n ∉ (dropCol A k).cols.map (·.1)) :
    joinOnKey .inner k k A B = pure (.table (innerJoinOf L k A B as bs)) := by
  have hka : keyColumn A k = pure (keyVec L as) := by
    simp [keyColumn, hA, keyVec, Value.vector, Value.rank, List.any_map, Function.comp_def, L.present]
  have hkb : keyColumn B k = pure (keyVec L bs) := by
    simp [keyColumn, hB, keyVec, Value.vector, Value.rank, List.any_map, Function.comp_def, L.present]
  unfold joinOnKey
  rw [hka, pure_bind, hkb, pure_bind]
  simp only [keyVec, Value.vector] at *
  rw [joinPairs_lane L .inner as bs, pure_bind, pairsAfter_inner]
  simp only [unifyTy_self, pure_bind, L.notFloat, Bool.false_eq_true, ite_false]
  have hpr : pairedRows { cols := A.cols.filter fun x => x.fst != k } { cols := B.cols.filter fun x => x.fst != k }
      ((innerPairs as bs).map fun p => (some p.fst, some p.snd))
      = pure { cols := ((dropCol A k).pick ((innerPairs as bs).map fun p => some p.1)).cols
          ++ ((dropCol B k).pick ((innerPairs as bs).map fun p => some p.2)).cols } := by
    unfold pairedRows
    rw [show (((innerPairs as bs).map fun p => (some p.fst, some p.snd)).map (·.1))
        = (innerPairs as bs).map (fun p => some p.1) by simp,
      show (((innerPairs as bs).map fun p => (some p.fst, some p.snd)).map (·.2))
        = (innerPairs as bs).map (fun p => some p.2) by simp]
    exact besideEachOther_disjoint _ _ fun n hn => lookup_none_of_not_mem _ n (by
      rw [pick_names] at hn ⊢; exact hdisj n hn)
  rw [hpr, pure_bind]
  have hk : List.lookup k (((dropCol A k).pick ((innerPairs as bs).map fun p => some p.1)).cols
      ++ ((dropCol B k).pick ((innerPairs as bs).map fun p => some p.2)).cols) = none := by
    apply lookup_none_of_not_mem
    simp only [List.map_append, pick_names, List.mem_append, not_or]
    exact ⟨fun h => dropCol_names A k k h rfl, fun h => dropCol_names B k k h rfl⟩
  simp only [hk, Option.isSome_none, Bool.false_eq_true, ite_false]
  simp only [innerJoinOf, keyVec, Value.vector, List.map_id']
  congr 3
  have hcell : ∀ p ∈ innerPairs as bs, (as.map L.g).getD p.1 Scalar.absent = L.g (as.getD p.1 default) := by
    intro p hp
    have := (mem_innerPairs hp).1
    simp [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem this]
  rw [mk'_typed]
  · simp only [List.map_map, List.length_map, Function.comp_def]
    rw [List.map_congr_left fun p hp => hcell p hp]
    rfl
  · intro s hs
    simp only [List.map_map, List.mem_map, Function.comp_def] at hs
    obtain ⟨p, hp, rfl⟩ := hs
    rw [hcell p hp]; exact L.gty _
  · exact L.notFloat

/-! ### Both groupings enumerate the same triples -/

theorem flatMap_range_getD {β γ : Type} (l : List β) (x : β) (F : β → List γ) :
    (List.range l.length).flatMap (fun u => F (l.getD u x)) = l.flatMap F := by
  induction l with
  | nil => rfl
  | cons a l ih =>
    rw [List.length_cons, List.range_succ_eq_map, List.flatMap_cons, List.flatMap_map]
    simp only [List.getD_cons_zero, List.getD_cons_succ, ih, List.flatMap_cons]

theorem filter_map_range_getD {β γ : Type} (l : List β) (x : β) (q : β → Bool) (h : β → γ) :
    ((List.range l.length).filter (fun v => q (l.getD v x))).map (fun v => h (l.getD v x))
      = (l.filter q).map h := by
  induction l with
  | nil => rfl
  | cons a l ih =>
    rw [List.length_cons, List.range_succ_eq_map, List.filter_cons, List.filter_map]
    by_cases hq : q a <;> simp [hq, Function.comp_def] <;>
      simpa [List.getD_eq_getElem?_getD] using ih

theorem flatMap_filter_ite {β γ : Type} (l : List β) (p : β → Bool) (g : β → List γ) :
    (l.filter p).flatMap g = l.flatMap fun a => if p a then g a else [] := by
  induction l with
  | nil => rfl
  | cons a l ih => by_cases hp : p a <;> simp [hp, ih]

theorem filter_flatMap' {β γ : Type} (l : List β) (f : β → List γ) (p : γ → Bool) :
    (l.flatMap f).filter p = l.flatMap fun a => (f a).filter p := by
  induction l with
  | nil => rfl
  | cons a l ih => simp [List.filter_append, ih]

theorem innerPairs_eq [DecidableEq α] (as bs : List α) :
    innerPairs as bs = (List.range as.length).flatMap fun i => (matchesOf as bs i).map (i, ·) := by
  simp [innerPairs, perAOf, List.flatMap_map]

theorem flatMap_congr' {β γ : Type} {l : List β} {f g : β → List γ} (h : ∀ x ∈ l, f x = g x) :
    l.flatMap f = l.flatMap g := by
  induction l with
  | nil => rfl
  | cons a l ih =>
    simp only [List.flatMap_cons, h a List.mem_cons_self, ih fun x hx => h x (List.mem_cons_of_mem _ hx)]

theorem getElem?_getD [Inhabited α] (l : List α) (i : Nat) (hi : i < l.length) :
    l[i]? = some (l.getD i default) := by
  simp [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem hi]

/-- The triples both groupings of A ⋈ B ⋈ C enumerate: A's order, then B's,
then C's, where A's key equals B's and B's equals C's. -/
def triples [DecidableEq α] (as bs cs : List α) : List (Nat × Nat × Nat) :=
  (List.range as.length).flatMap fun i => (List.range bs.length).flatMap fun j =>
    if as[i]? = bs[j]? then ((List.range cs.length).filter fun l => decide (bs[j]? = cs[l]?)).map (i, j, ·)
    else []

theorem left_grouping [DecidableEq α] [Inhabited α] (as bs cs : List α) :
    (innerPairs ((innerPairs as bs).map fun p => as.getD p.1 default) cs).map
        (fun q => (((innerPairs as bs).getD q.1 (0, 0)).1, ((innerPairs as bs).getD q.1 (0, 0)).2, q.2))
      = triples as bs cs := by
  rw [innerPairs_eq ((innerPairs as bs).map fun p => as.getD p.1 default) cs, List.map_flatMap]
  simp only [List.length_map, List.map_map, Function.comp_def]
  -- Each A ⋈ B row u is a pair P[u]; its matches in C depend only on that pair.
  have hu : ∀ u ∈ List.range (innerPairs as bs).length,
      ((matchesOf ((innerPairs as bs).map fun p => as.getD p.1 default) cs u).map fun l =>
          (((innerPairs as bs).getD u (0, 0)).1, ((innerPairs as bs).getD u (0, 0)).2, l))
        = (fun p : Nat × Nat => ((List.range cs.length).filter fun l =>
            decide (some (as.getD p.1 default) = cs[l]?)).map (p.1, p.2, ·)) ((innerPairs as bs).getD u (0, 0)) := by
    intro u hu
    have hu := List.mem_range.mp hu
    simp only [matchesOf, List.getElem?_map, List.getElem?_eq_getElem hu,
      Option.map_some, List.getD_eq_getElem?_getD, Option.getD_some]
  rw [flatMap_congr' hu, flatMap_range_getD (innerPairs as bs) (0, 0) (fun p : Nat × Nat =>
    ((List.range cs.length).filter fun l => decide (some (as.getD p.1 default) = cs[l]?)).map (p.1, p.2, ·)),
    innerPairs_eq as bs, List.flatMap_assoc]
  unfold triples
  apply flatMap_congr'
  intro i hi
  have hi := List.mem_range.mp hi
  simp only [List.flatMap_map, matchesOf, flatMap_filter_ite]
  apply flatMap_congr'
  intro j _
  by_cases hij : as[i]? = bs[j]?
  · simp only [hij, decide_true, ite_true]
    rw [← hij, getElem?_getD as i hi]
  · simp [hij]

theorem right_grouping [DecidableEq α] [Inhabited α] (as bs cs : List α) :
    (innerPairs as ((innerPairs bs cs).map fun p => bs.getD p.1 default)).map
        (fun q => (q.1, ((innerPairs bs cs).getD q.2 (0, 0)).1, ((innerPairs bs cs).getD q.2 (0, 0)).2))
      = triples as bs cs := by
  rw [innerPairs_eq as ((innerPairs bs cs).map fun p => bs.getD p.1 default), List.map_flatMap]
  unfold triples
  apply flatMap_congr'
  intro i hi
  have hi := List.mem_range.mp hi
  simp only [List.map_map, Function.comp_def, matchesOf, List.length_map]
  -- The B ⋈ C rows that match A's row i, read through the pairs R.
  have hf : ((List.range (innerPairs bs cs).length).filter fun v =>
        decide (as[i]? = ((innerPairs bs cs).map fun p => bs.getD p.1 default)[v]?))
      = (List.range (innerPairs bs cs).length).filter fun v =>
        (fun r : Nat × Nat => decide (as[i]? = some (bs.getD r.1 default))) ((innerPairs bs cs).getD v (0, 0)) := by
    apply List.filter_congr
    intro v hv
    have hv := List.mem_range.mp hv
    simp [List.getElem?_map, List.getElem?_eq_getElem hv, List.getD_eq_getElem?_getD]
  rw [hf, filter_map_range_getD (innerPairs bs cs) (0, 0)
    (fun r => decide (as[i]? = some (bs.getD r.1 default))) (fun r => (i, r.1, r.2))]
  rw [innerPairs_eq bs cs, filter_flatMap', List.map_flatMap]
  apply flatMap_congr'
  intro j hj
  have hj := List.mem_range.mp hj
  have hb : some (bs[j]?.getD default) = bs[j]? := by simp [List.getElem?_eq_getElem hj]
  by_cases hij : as[i]? = bs[j]?
  · simp [hij, hb, matchesOf, List.filter_map, Function.comp_def]
  · simp [hij, hb, List.filter_map, Function.comp_def]

/-! ### Picking rows twice -/

/-- A column of n items, each a cell of one shape: its elements are n blocks. -/
structure ColWF (n : Nat) (c : Value) : Prop where
  len : c.elems.length = n * prodNat (c.shape.drop 1)

theorem take_drop_blocks {β : Type} (bs : List (List β)) (s : Nat) (h : ∀ b ∈ bs, b.length = s)
    (u : Nat) (hu : u < bs.length) : ((bs.flatten).drop (u * s)).take s = bs.getD u [] := by
  induction bs generalizing u with
  | nil => simp at hu
  | cons b bs ih =>
    have hb := h b List.mem_cons_self
    cases u with
    | zero => simp [hb]
    | succ u =>
      simp only [List.flatten_cons, List.getD_cons_succ]
      rw [show (u + 1) * s = b.length + u * s by rw [hb, Nat.succ_mul, Nat.add_comm], List.drop_length_add_append]
      exact ih (fun c hc => h c (List.mem_cons_of_mem _ hc)) u (by simp at hu; omega)

theorem item_elems_length (c : Value) (n : Nat) (h : ColWF n c) (i : Nat) (hi : i < n) :
    (c.item i).elems.length = prodNat (c.shape.drop 1) := by
  simp only [Value.item, List.length_take, List.length_drop, h.len]
  rw [← Nat.sub_mul]
  exact Nat.min_eq_left (Nat.le_mul_of_pos_left _ (by omega))

/-- One column, picked at positions (what `Table.pick` does to each column). -/
def colPick (c : Value) (ps : List (Option Nat)) : Value :=
  let size := prodNat (c.shape.drop 1)
  let item (p : Option Nat) : List Scalar := match p with
    | some i => (c.item i).elems
    | none => List.replicate size .absent
  { c with shape := ps.length :: c.shape.drop 1, elems := ps.flatMap item }

theorem table_pick (t : Table) (ps : List (Option Nat)) :
    t.pick ps = { cols := t.cols.map fun nc => (nc.1, colPick nc.2 ps) } := rfl

theorem colPick_some (c : Value) (ps : List Nat) :
    colPick c (ps.map some)
      = { c with shape := ps.length :: c.shape.drop 1, elems := ps.flatMap (fun p => (c.item p).elems) } := by
  simp [colPick, List.flatMap_map]

theorem getD_map_in {β γ : Type} (l : List β) (f : β → γ) (q : Nat) (hq : q < l.length) (d : β) (d' : γ) :
    (l.map f).getD q d' = f (l.getD q d) := by
  simp [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem hq]

theorem colPick_colPick (c : Value) (n : Nat) (hc : ColWF n c) (ps qs : List Nat)
    (hps : ∀ p ∈ ps, p < n) (hqs : ∀ q ∈ qs, q < ps.length) :
    colPick (colPick c (ps.map some)) (qs.map some) = colPick c ((qs.map fun q => ps.getD q 0).map some) := by
  rw [colPick_some, colPick_some, colPick_some]
  obtain ⟨sh, ty, es, tp⟩ := c
  simp only [Value.mk.injEq, List.length_map, List.drop_succ_cons, List.drop_zero, true_and, and_true,
    List.flatMap_map]
  apply flatMap_congr'
  intro q hq
  have hq := hqs q hq
  simp only [Value.item, List.drop_succ_cons, List.drop_zero]
  rw [show (ps.flatMap fun p => List.take (prodNat (sh.drop 1)) (List.drop (p * prodNat (sh.drop 1)) es))
      = (ps.map fun p => List.take (prodNat (sh.drop 1)) (List.drop (p * prodNat (sh.drop 1)) es)).flatten by
    simp [List.flatMap_def], take_drop_blocks _ (prodNat (sh.drop 1))
      (fun b hb => by
        obtain ⟨p, hp, rfl⟩ := List.mem_map.mp hb
        exact item_elems_length _ n hc p (hps p hp)) q (by simpa using hq),
    getD_map_in _ _ q hq 0]

theorem pick_pick (t : Table) (n : Nat) (hwf : ∀ nc ∈ t.cols, ColWF n nc.2) (ps qs : List Nat)
    (hps : ∀ p ∈ ps, p < n) (hqs : ∀ q ∈ qs, q < ps.length) :
    (t.pick (ps.map some)).pick (qs.map some) = t.pick ((qs.map fun q => ps.getD q 0).map some) := by
  simp only [table_pick, List.map_map, Function.comp_def, Table.mk.injEq]
  apply List.map_congr_left
  intro nc hnc
  rw [colPick_colPick nc.2 n (hwf nc hnc) ps qs hps hqs, List.map_map]
  rfl

/-! ### Inner join is associative -/

/-- A ⋈ B ⋈ C at the triples: the key, then A's, B's and C's other columns. -/
def tripleJoin [DecidableEq α] [Inhabited α] (L : KeyLane α) (k : String) (A B C : Table) (as : List α)
    (T : List (Nat × Nat × Nat)) : Table :=
  { cols := (k, keyVec L (T.map fun t => as.getD t.1 default))
      :: ((dropCol A k).pick (T.map fun t => some t.1)).cols
        ++ ((dropCol B k).pick (T.map fun t => some t.2.1)).cols
        ++ ((dropCol C k).pick (T.map fun t => some t.2.2)).cols }

theorem innerJoinOf_def [DecidableEq α] [Inhabited α] (L : KeyLane α) (k : String) (A B : Table)
    (as bs : List α) : innerJoinOf L k A B as bs
      = { cols := (k, keyVec L ((innerPairs as bs).map fun p => as.getD p.1 default))
          :: ((dropCol A k).pick ((innerPairs as bs).map fun p => some p.1)).cols
            ++ ((dropCol B k).pick ((innerPairs as bs).map fun p => some p.2)).cols } := rfl

theorem dropCol_innerJoinOf [DecidableEq α] [Inhabited α] (L : KeyLane α) (k : String) (A B : Table)
    (as bs : List α) :
    dropCol (innerJoinOf L k A B as bs) k
      = { cols := ((dropCol A k).pick ((innerPairs as bs).map fun p => some p.1)).cols
          ++ ((dropCol B k).pick ((innerPairs as bs).map fun p => some p.2)).cols } := by
  simp only [dropCol, innerJoinOf]
  rw [List.cons_append, List.filter_cons_of_neg (by simp)]
  congr 1
  apply List.filter_eq_self.mpr
  intro nc hnc
  have : nc.1 ≠ k := by
    have hn : nc.1 ∈ ((((dropCol A k).pick ((innerPairs as bs).map fun p => some p.1)).cols
        ++ ((dropCol B k).pick ((innerPairs as bs).map fun p => some p.2)).cols).map (·.1)) :=
      List.mem_map_of_mem hnc
    simp only [List.map_append, pick_names, List.mem_append] at hn
    rcases hn with hn | hn
    · exact dropCol_names A k _ hn
    · exact dropCol_names B k _ hn
  simpa using this

theorem pick_append (cs₁ cs₂ : List (String × Value)) (ps : List (Option Nat)) :
    ({ cols := cs₁ ++ cs₂ } : Table).pick ps
      = { cols := (({ cols := cs₁ } : Table).pick ps).cols ++ (({ cols := cs₂ } : Table).pick ps).cols } := by
  simp [table_pick]

theorem map_some_comp {β : Type} (l : List β) (f : β → Nat) :
    (l.map fun x => some (f x)) = (l.map f).map some := by simp

theorem mem_innerPairs_fst [DecidableEq α] {as bs : List α} :
    ∀ i ∈ (innerPairs as bs).map (·.1), i < as.length := by
  intro i hi; obtain ⟨p, hp, rfl⟩ := List.mem_map.mp hi; exact (mem_innerPairs hp).1

theorem mem_innerPairs_snd [DecidableEq α] {as bs : List α} :
    ∀ j ∈ (innerPairs as bs).map (·.2), j < bs.length := by
  intro j hj; obtain ⟨p, hp, rfl⟩ := List.mem_map.mp hj; exact (mem_innerPairs hp).2.1

/-- Picking rows of a pick, at pairs: the composed positions. -/
theorem pick_pairs (t : Table) (n : Nat) (hwf : ∀ nc ∈ t.cols, ColWF n nc.2)
    (P : List (Nat × Nat)) (f : Nat × Nat → Nat) (hf : ∀ p ∈ P, f p < n)
    (Q : List (Nat × Nat)) (h : Nat × Nat → Nat) (hQ : ∀ q ∈ Q, h q < P.length) :
    (({ cols := (t.pick (P.map fun p => some (f p))).cols } : Table).pick (Q.map fun q => some (h q)))
      = t.pick (Q.map fun q => some (f (P.getD (h q) (0, 0)))) := by
  rw [map_some_comp P f, map_some_comp Q h]
  rw [show ({ cols := (t.pick ((P.map f).map some)).cols } : Table) = t.pick ((P.map f).map some) from rfl,
    pick_pick t n hwf (P.map f) (Q.map h)
      (fun i hi => by obtain ⟨p, hp, rfl⟩ := List.mem_map.mp hi; exact hf p hp)
      (fun i hi => by obtain ⟨q, hq, rfl⟩ := List.mem_map.mp hi; simpa using hQ q hq)]
  congr 1
  simp only [List.map_map, Function.comp_def]
  apply List.map_congr_left
  intro q hq
  rw [getD_map_in P f (h q) (hQ q hq) (0, 0) 0]

theorem left_table [DecidableEq α] [Inhabited α] (L : KeyLane α) (k : String) (A B C : Table)
    (as bs cs : List α)
    (hwfA : ∀ nc ∈ (dropCol A k).cols, ColWF as.length nc.2)
    (hwfB : ∀ nc ∈ (dropCol B k).cols, ColWF bs.length nc.2) :
    innerJoinOf L k (innerJoinOf L k A B as bs) C ((innerPairs as bs).map fun p => as.getD p.1 default) cs
      = tripleJoin L k A B C as (triples as bs cs) := by
  have hQ : ∀ q ∈ innerPairs ((innerPairs as bs).map fun p => as.getD p.1 default) cs,
      q.1 < (innerPairs as bs).length := fun q hq => by simpa using (mem_innerPairs hq).1
  rw [← left_grouping as bs cs,
    innerJoinOf_def L k (innerJoinOf L k A B as bs) C ((innerPairs as bs).map fun p => as.getD p.1 default) cs]
  unfold tripleJoin
  rw [dropCol_innerJoinOf, pick_append,
    pick_pairs (dropCol A k) as.length hwfA (innerPairs as bs) (·.1) (fun p hp => (mem_innerPairs hp).1) _ (·.1) hQ,
    pick_pairs (dropCol B k) bs.length hwfB (innerPairs as bs) (·.2) (fun p hp => (mem_innerPairs hp).2.1) _ (·.1) hQ]
  simp only [List.map_map, Function.comp_def, List.append_assoc, List.cons_append]
  congr 3
  congr 1
  apply List.map_congr_left
  intro q hq
  rw [getD_map_in _ _ q.1 (hQ q hq) (0, 0) default]

theorem right_table [DecidableEq α] [Inhabited α] (L : KeyLane α) (k : String) (A B C : Table)
    (as bs cs : List α)
    (hwfB : ∀ nc ∈ (dropCol B k).cols, ColWF bs.length nc.2)
    (hwfC : ∀ nc ∈ (dropCol C k).cols, ColWF cs.length nc.2) :
    innerJoinOf L k A (innerJoinOf L k B C bs cs) as ((innerPairs bs cs).map fun p => bs.getD p.1 default)
      = tripleJoin L k A B C as (triples as bs cs) := by
  have hS : ∀ q ∈ innerPairs as ((innerPairs bs cs).map fun p => bs.getD p.1 default),
      q.2 < (innerPairs bs cs).length := fun q hq => by simpa using (mem_innerPairs hq).2.1
  rw [← right_grouping as bs cs,
    innerJoinOf_def L k A (innerJoinOf L k B C bs cs) as ((innerPairs bs cs).map fun p => bs.getD p.1 default)]
  unfold tripleJoin
  rw [dropCol_innerJoinOf, pick_append,
    pick_pairs (dropCol B k) bs.length hwfB (innerPairs bs cs) (·.1) (fun p hp => (mem_innerPairs hp).1) _ (·.2) hS,
    pick_pairs (dropCol C k) cs.length hwfC (innerPairs bs cs) (·.2) (fun p hp => (mem_innerPairs hp).2.1) _ (·.2) hS]
  simp only [List.map_map, Function.comp_def, List.append_assoc, List.cons_append]

/-- §6.8: inner join is associative, `(A 잼 B) 잼 C = A 잼 (B 잼 C)`, exactly: the
same rows in the same order, the same columns in the same order. For keys of
one type whose `=` is equality, well-formed columns, and column names the
three tables do not share. -/
theorem inner_assoc [DecidableEq α] [Inhabited α] (L : KeyLane α) (k : String) (A B C : Table)
    (as bs cs : List α)
    (hA : A.cols.lookup k = some (keyVec L as)) (hB : B.cols.lookup k = some (keyVec L bs))
    (hC : C.cols.lookup k = some (keyVec L cs))
    (hwfA : ∀ nc ∈ (dropCol A k).cols, ColWF as.length nc.2)
    (hwfB : ∀ nc ∈ (dropCol B k).cols, ColWF bs.length nc.2)
    (hwfC : ∀ nc ∈ (dropCol C k).cols, ColWF cs.length nc.2)
    (hAB : ∀ n ∈ (dropCol B k).cols.map (·.1), n ∉ (dropCol A k).cols.map (·.1))
    (hAC : ∀ n ∈ (dropCol C k).cols.map (·.1), n ∉ (dropCol A k).cols.map (·.1))
    (hBC : ∀ n ∈ (dropCol C k).cols.map (·.1), n ∉ (dropCol B k).cols.map (·.1)) :
    (joinOnKey .inner k k A B >>= fun d => do joinOnKey .inner k k (← tableArg "a join" d) C)
      = (joinOnKey .inner k k B C >>= fun d => do joinOnKey .inner k k A (← tableArg "a join" d)) := by
  have hlook : ∀ (X Y : Table) (xs ys : List α), (innerJoinOf L k X Y xs ys).cols.lookup k
      = some (keyVec L ((innerPairs xs ys).map fun p => xs.getD p.1 default)) := by
    intro X Y xs ys; simp [innerJoinOf_def]
  have d1 : ∀ n ∈ (dropCol C k).cols.map (·.1), n ∉ (dropCol (innerJoinOf L k A B as bs) k).cols.map (·.1) := by
    intro n hn
    rw [dropCol_innerJoinOf]
    simp only [List.map_append, pick_names, List.mem_append, not_or]
    exact ⟨hAC n hn, hBC n hn⟩
  have d2 : ∀ n ∈ (dropCol (innerJoinOf L k B C bs cs) k).cols.map (·.1), n ∉ (dropCol A k).cols.map (·.1) := by
    intro n hn
    rw [dropCol_innerJoinOf] at hn
    simp only [List.map_append, pick_names, List.mem_append] at hn
    rcases hn with hn | hn
    · exact hAB n hn
    · exact hAC n hn
  rw [inner_join_is L k A B as bs hA hB hAB, pure_bind, inner_join_is L k B C bs cs hB hC hBC, pure_bind]
  simp only [tableArg, pure_bind]
  rw [inner_join_is L k _ C _ cs (hlook A B as bs) hC d1, inner_join_is L k A _ as _ hA (hlook B C bs cs) d2,
    left_table L k A B C as bs cs hwfA hwfB, right_table L k A B C as bs cs hwfB hwfC]


/-! ### Joins that keep unmatched rows -/

/-- A row's key: A's when the row has an A side, else B's. -/
def keyOf [Inhabited α] (as bs : List α) : Option Nat × Option Nat → α
  | (some i, _) => as.getD i default
  | (none, some j) => bs.getD j default
  | (none, none) => default

/-- Each row has a side, and each side is a row of its table. -/
def DValid (na nb : Nat) (D : List (Option Nat × Option Nat)) : Prop :=
  ∀ d ∈ D, (∀ i, d.1 = some i → i < na) ∧ (∀ j, d.2 = some j → j < nb) ∧ (d.1.isSome ∨ d.2.isSome)

/-- What a join gives at its row pairs D. -/
def joinOf [DecidableEq α] [Inhabited α] (L : KeyLane α) (k : String) (A B : Table) (as bs : List α)
    (D : List (Option Nat × Option Nat)) : Table :=
  { cols := (k, keyVec L (D.map (keyOf as bs)))
      :: ((dropCol A k).pick (D.map (·.1))).cols ++ ((dropCol B k).pick (D.map (·.2))).cols }

theorem pairsAfter_valid [DecidableEq α] (as bs : List α) (policy : JoinPolicy)
    (hp : policy = .inner ∨ policy = .left ∨ policy = .right ∨ policy = .full) :
    DValid as.length bs.length (pairsAfter policy (perAOf as bs) bs.length) := by
  have hm : ∀ i j, j ∈ matchesOf as bs i → j < bs.length := by
    intro i j hj; simp [matchesOf] at hj; exact hj.1
  intro d hd
  have hleft : ∀ i js, i < as.length → matchesOf as bs i = js →
      d ∈ (if js = [] then [(some i, none)] else js.map fun j => (some i, some j)) →
      (∀ i', d.1 = some i' → i' < as.length) ∧ (∀ j, d.2 = some j → j < bs.length) ∧
        (d.1.isSome ∨ d.2.isSome) := by
    intro i js hi hjs hd
    split at hd
    · simp at hd; subst hd; simp [hi]
    · obtain ⟨j, hj, rfl⟩ := List.mem_map.mp hd
      subst hjs; simp [hi, hm _ _ hj]
  rcases hp with rfl | rfl | rfl | rfl <;>
    simp [pairsAfter, perAOf, List.mem_flatMap, List.mem_append] at hd
  · obtain ⟨i, js, ⟨i', hi, rfl, rfl⟩, j, hj, rfl⟩ := hd; simp [hi, hm _ _ hj]
  · obtain ⟨i, js, ⟨i', hi, rfl, hjs⟩, hd⟩ := hd; exact hleft i' js hi hjs hd
  · rcases hd with ⟨i, js, ⟨i', hi, rfl, rfl⟩, -, j, hj, rfl⟩ | ⟨j, ⟨hj, -⟩, rfl⟩
    · simp [hi, hm _ _ hj]
    · simp [hj]
  · rcases hd with ⟨i, js, ⟨i', hi, rfl, hjs⟩, hd⟩ | ⟨j, ⟨hj, -⟩, rfl⟩
    · exact hleft i' js hi hjs hd
    · simp [hj]

theorem keyCell_valid [DecidableEq α] [Inhabited α] (L : KeyLane α) (as bs : List α) (d : Option Nat × Option Nat)
    (hd : (∀ i, d.1 = some i → i < as.length) ∧ (∀ j, d.2 = some j → j < bs.length) ∧ (d.1.isSome ∨ d.2.isSome)) :
    (match d.1, d.2 with
      | some i, _ => (as.map L.g).getD i Scalar.absent
      | none, some j => (bs.map L.g).getD j Scalar.absent
      | none, none => Scalar.absent) = L.g (keyOf as bs d) := by
  obtain ⟨o₁, o₂⟩ := d
  obtain ⟨h₁, h₂, h₃⟩ := hd
  cases o₁ with
  | some i =>
    have hi := h₁ i rfl
    simp [keyOf, List.getD_eq_getElem?_getD, List.getElem?_eq_getElem hi]
  | none =>
    cases o₂ with
    | some j =>
      have hj := h₂ j rfl
      simp [keyOf, List.getD_eq_getElem?_getD, List.getElem?_eq_getElem hj]
    | none => simp at h₃

/-- What `joinOnKey` gives for an inner, left, right or full join: the key,
then A's and B's other columns, at the policy's row pairs. -/
theorem join_is [DecidableEq α] [Inhabited α] (L : KeyLane α) (k : String) (A B : Table) (as bs : List α)
    (policy : JoinPolicy) (hp : policy = .inner ∨ policy = .left ∨ policy = .right ∨ policy = .full)
    (hA : A.cols.lookup k = some (keyVec L as)) (hB : B.cols.lookup k = some (keyVec L bs))
    (hdisj : ∀ n ∈ (dropCol B k).cols.map (·.1), n ∉ (dropCol A k).cols.map (·.1)) :
    joinOnKey policy k k A B = pure (.table (joinOf L k A B as bs (pairsAfter policy (perAOf as bs) bs.length))) := by
  have hval := pairsAfter_valid as bs policy hp
  have hka : keyColumn A k = pure (keyVec L as) := by
    simp [keyColumn, hA, keyVec, Value.vector, Value.rank, List.any_map, Function.comp_def, L.present]
  have hkb : keyColumn B k = pure (keyVec L bs) := by
    simp [keyColumn, hB, keyVec, Value.vector, Value.rank, List.any_map, Function.comp_def, L.present]
  have tail : ∀ D : List (Option Nat × Option Nat), DValid as.length bs.length D →
      (do
        let ty ← unifyTy L.ty L.ty
        let keyCol := Value.mk' [D.length] ty ((D.map fun x => match x.1, x.2 with
          | some i, _ => (as.map L.g).getD i Scalar.absent
          | none, some j => (bs.map L.g).getD j Scalar.absent
          | none, none => Scalar.absent).map fun s => if ty == .float then s.toFloat else s)
        let rest ← pairedRows { cols := A.cols.filter fun x => x.fst != k } { cols := B.cols.filter fun x => x.fst != k } D
        if (rest.cols.lookup k).isSome then
          fail ErrKind.typeErr s!"B has a column named {k}, A's key; rename one first (D57.2: no silent renames)"
        pure (Datum.table { cols := (k, keyCol) :: rest.cols }) : R Datum)
        = pure (.table (joinOf L k A B as bs D)) := by
    intro D hD
    simp only [unifyTy_self, pure_bind, L.notFloat, Bool.false_eq_true, ite_false]
    have hpr : pairedRows { cols := A.cols.filter fun x => x.fst != k } { cols := B.cols.filter fun x => x.fst != k } D
        = pure { cols := ((dropCol A k).pick (D.map (·.1))).cols ++ ((dropCol B k).pick (D.map (·.2))).cols } :=
      besideEachOther_disjoint _ _ fun n hn => lookup_none_of_not_mem _ n (by
        rw [pick_names] at hn ⊢; exact hdisj n hn)
    rw [hpr, pure_bind]
    have hk : List.lookup k (((dropCol A k).pick (D.map (·.1))).cols ++ ((dropCol B k).pick (D.map (·.2))).cols)
        = none := by
      apply lookup_none_of_not_mem
      simp only [List.map_append, pick_names, List.mem_append, not_or]
      exact ⟨fun h => dropCol_names A k k h rfl, fun h => dropCol_names B k k h rfl⟩
    simp only [hk, Option.isSome_none, Bool.false_eq_true, ite_false, List.map_id']
    rw [List.map_congr_left fun d hd => keyCell_valid L as bs d (hD d hd), mk'_typed _ L.ty _
      (fun s hs => by obtain ⟨d, _, rfl⟩ := List.mem_map.mp hs; exact L.gty _) L.notFloat]
    simp [joinOf, keyVec, Value.vector, dropCol, Function.comp_def]
  unfold joinOnKey
  rw [hka, pure_bind, hkb, pure_bind]
  simp only [keyVec, Value.vector] at *
  rw [joinPairs_lane L policy as bs, pure_bind]
  rcases hp with rfl | rfl | rfl | rfl <;> exact tail _ hval

/-! ### Rows, whatever their order -/

theorem perm_flatMap_append {β γ : Type} (l : List β) (f g : β → List γ) :
    (l.flatMap fun a => f a ++ g a).Perm (l.flatMap f ++ l.flatMap g) := by
  induction l with
  | nil => simp
  | cons a l ih =>
    simp only [List.flatMap_cons, List.append_assoc]
    refine List.Perm.append_left (f a) ?_
    refine (List.Perm.append_left (g a) ih).trans ?_
    exact List.perm_append_comm_assoc (g a) (l.flatMap f) (l.flatMap g)

/-- Enumerating the pairs that match, A-major or B-major, gives the same pairs. -/
theorem double_enum {β γ : Type} (X : List β) (Y : List γ) (R : β → γ → Bool) :
    (X.flatMap fun x => (Y.filter (R x)).map (x, ·)).Perm
      (Y.flatMap fun y => (X.filter fun x => R x y).map (·, y)) := by
  induction X with
  | nil => simp
  | cons x X ih =>
    simp only [List.flatMap_cons, List.filter_cons]
    have : (Y.flatMap fun y => (if R x y then (x, y) :: (X.filter fun x' => R x' y).map (·, y)
        else (X.filter fun x' => R x' y).map (·, y)))
        = Y.flatMap fun y => (if R x y then [(x, y)] else []) ++ (X.filter fun x' => R x' y).map (·, y) := by
      apply flatMap_congr'; intro y _; split <;> simp
    rw [show (fun y => ((if R x y = true then x :: X.filter fun x' => R x' y else X.filter fun x' => R x' y).map
        (·, y))) = (fun y => if R x y then (x, y) :: (X.filter fun x' => R x' y).map (·, y)
          else (X.filter fun x' => R x' y).map (·, y)) by funext y; split <;> simp, this]
    refine (List.Perm.append_left _ ih).trans ?_
    refine List.Perm.trans ?_ (perm_flatMap_append Y _ _).symm
    rw [← flatMap_filter_ite, flatMap_single]

def matchedPairs [DecidableEq α] (as bs : List α) : List (Option Nat × Option Nat) :=
  (List.range as.length).flatMap fun i => (matchesOf as bs i).map fun j => (some i, some j)

/-- A's rows that match nothing in B. -/
def unmatchedA [DecidableEq α] (as bs : List α) : List (Option Nat × Option Nat) :=
  ((List.range as.length).filter fun i => (matchesOf as bs i).isEmpty).map fun i => (some i, none)

/-- B's rows that match nothing in A. -/
def unmatchedB [DecidableEq α] (as bs : List α) : List (Option Nat × Option Nat) :=
  ((List.range bs.length).filter fun j => (matchesOf bs as j).isEmpty).map fun j => (none, some j)

theorem leftMajor_split [DecidableEq α] (as bs : List α) :
    ((perAOf as bs).flatMap fun x => if x.2.isEmpty then [(some x.1, (none : Option Nat))]
        else x.2.map fun j => (some x.1, some j)).Perm (matchedPairs as bs ++ unmatchedA as bs) := by
  simp only [perAOf, List.flatMap_map]
  have : ((List.range as.length).flatMap fun i => if (matchesOf as bs i).isEmpty then [(some i, (none : Option Nat))]
        else (matchesOf as bs i).map fun j => (some i, some j))
      = (List.range as.length).flatMap fun i => (matchesOf as bs i).map (fun j => (some i, some j))
          ++ (if (matchesOf as bs i).isEmpty then [(some i, (none : Option Nat))] else []) := by
    apply flatMap_congr'; intro i _
    cases h : (matchesOf as bs i).isEmpty
    · simp
    · simp [List.isEmpty_iff.mp h]
  rw [this]
  refine (perm_flatMap_append _ _ _).trans ?_
  rw [← flatMap_filter_ite, flatMap_single]
  rfl

theorem leftMajor_inner [DecidableEq α] (as bs : List α) :
    ((perAOf as bs).flatMap fun x => if x.2.isEmpty then ([] : List (Option Nat × Option Nat))
        else x.2.map fun j => (some x.1, some j)) = matchedPairs as bs := by
  simp only [perAOf, List.flatMap_map, matchedPairs]
  apply flatMap_congr'; intro i _
  cases h : (matchesOf as bs i).isEmpty
  · simp
  · simp [List.isEmpty_iff.mp h]

/-- B row j is hit by some A row exactly when its own matches in A are not empty. -/
theorem hit_iff [DecidableEq α] (as bs : List α) (j : Nat) (hj : j < bs.length) :
    (((perAOf as bs).flatMap fun x => x.2.map fun j => (some x.1, some j)).filterMap (·.2)).contains j
      = !(matchesOf bs as j).isEmpty := by
  rw [Bool.eq_iff_iff]
  simp [perAOf, matchesOf, List.mem_flatMap, List.mem_filterMap, hj, List.filter_eq_nil_iff]
  constructor
  · rintro ⟨_, i, _, ⟨i', hi, rfl, rfl⟩, hm, rfl⟩
    simp only [List.mem_filter, List.mem_range, decide_eq_true_eq] at hm
    exact ⟨i', hi, by rw [hm.2, List.getElem?_eq_getElem hj]⟩
  · rintro ⟨i, hi, he⟩
    refine ⟨some i, i, _, ⟨i, hi, rfl, rfl⟩, ?_, rfl⟩
    simp only [List.mem_filter, List.mem_range, decide_eq_true_eq]
    exact ⟨hj, by rw [← he, List.getElem?_eq_getElem hj]⟩

theorem unmatched_code [DecidableEq α] (as bs : List α) :
    ((List.range bs.length).filter (fun j => !(((perAOf as bs).flatMap fun x =>
        x.2.map fun j => (some x.1, some j)).filterMap (·.2)).contains j)).map
      (fun j => ((none : Option Nat), some j)) = unmatchedB as bs := by
  unfold unmatchedB
  congr 1
  apply List.filter_congr
  intro j hj
  rw [hit_iff as bs j (List.mem_range.mp hj)]
  simp

theorem full_pairs_perm [DecidableEq α] (as bs : List α) :
    (pairsAfter .full (perAOf as bs) bs.length).Perm (matchedPairs as bs ++ unmatchedA as bs ++ unmatchedB as bs) := by
  simp only [pairsAfter, ite_true]
  rw [unmatched_code]
  exact (leftMajor_split as bs).append_right _

theorem left_pairs_perm [DecidableEq α] (as bs : List α) :
    (pairsAfter .left (perAOf as bs) bs.length).Perm (matchedPairs as bs ++ unmatchedA as bs) := by
  simp only [pairsAfter, ite_true]
  exact leftMajor_split as bs

theorem right_pairs_eq [DecidableEq α] (as bs : List α) :
    pairsAfter .right (perAOf as bs) bs.length = matchedPairs as bs ++ unmatchedB as bs := by
  simp only [pairsAfter, Bool.false_eq_true, ite_false]
  rw [leftMajor_inner, unmatched_code]

def swapP (d : Option Nat × Option Nat) : Option Nat × Option Nat := (d.2, d.1)

theorem matched_swap [DecidableEq α] (as bs : List α) :
    ((matchedPairs bs as).map swapP).Perm (matchedPairs as bs) := by
  have h := double_enum (List.range as.length) (List.range bs.length) fun i j => decide (as[i]? = bs[j]?)
  have e₁ : matchedPairs as bs = ((List.range as.length).flatMap fun i =>
      ((List.range bs.length).filter fun j => decide (as[i]? = bs[j]?)).map (i, ·)).map
        fun p => (some p.1, some p.2) := by
    simp [matchedPairs, matchesOf, List.map_flatMap, List.map_map, Function.comp_def]
  have e₂ : (matchedPairs bs as).map swapP = ((List.range bs.length).flatMap fun j =>
      ((List.range as.length).filter fun i => decide (as[i]? = bs[j]?)).map (·, j)).map
        fun p => (some p.1, some p.2) := by
    simp only [matchedPairs, matchesOf, List.map_flatMap, List.map_map, Function.comp_def, swapP]
    apply flatMap_congr'; intro j _
    congr 1
    apply List.filter_congr; intro i _; simp [eq_comm]
  rw [e₁, e₂]
  exact (h.map _).symm

theorem unmatchedA_swap [DecidableEq α] (as bs : List α) : (unmatchedA bs as).map swapP = unmatchedB as bs := by
  simp [unmatchedA, unmatchedB, swapP, List.map_map, Function.comp_def]

theorem unmatchedB_swap [DecidableEq α] (as bs : List α) : (unmatchedB bs as).map swapP = unmatchedA as bs := by
  simp [unmatchedA, unmatchedB, swapP, List.map_map, Function.comp_def]

/-- The full outer join's row pairs, either way round, are the same pairs. -/
theorem full_pairs_symm [DecidableEq α] (as bs : List α) :
    ((pairsAfter .full (perAOf bs as) as.length).map swapP).Perm (pairsAfter .full (perAOf as bs) bs.length) := by
  refine ((full_pairs_perm bs as).map swapP).trans ?_
  refine List.Perm.trans ?_ (full_pairs_perm as bs).symm
  simp only [List.map_append, unmatchedA_swap, unmatchedB_swap, List.append_assoc]
  exact ((matched_swap as bs).append (List.perm_append_comm))

/-- A right join of B and A is a left join of A and B, either way round. -/
theorem right_left_pairs [DecidableEq α] (as bs : List α) :
    ((pairsAfter .right (perAOf bs as) as.length).map swapP).Perm (pairsAfter .left (perAOf as bs) bs.length) := by
  rw [right_pairs_eq, List.map_append, unmatchedB_swap]
  exact ((matched_swap as bs).append_right _).trans (left_pairs_perm as bs).symm

/-- A column's cell on one side of a row pair: its item, or absent cells. It
has the column's type, and has one when the column does (D108). -/
def cellAt (c : Value) (o : Option Nat) : Value :=
  { c with
    shape := c.shape.drop 1
    elems := match o with
      | some i => (c.item i).elems
      | none => List.replicate (prodNat (c.shape.drop 1)) .absent }

theorem colPick_item (c : Value) (n : Nat) (hc : ColWF n c) (D : List (Option Nat))
    (hD : ∀ o ∈ D, ∀ i, o = some i → i < n) (r : Nat) (hr : r < D.length) :
    (colPick c D).item r = cellAt c (D.getD r none) := by
  obtain ⟨sh, ty, es, tp⟩ := c
  simp only [colPick, Value.item, cellAt, List.drop_succ_cons, List.drop_zero, Value.mk.injEq, true_and,
    and_true]
  let blk : Option Nat → List Scalar := fun p => match p with
    | some i => List.take (prodNat (sh.drop 1)) (List.drop (i * prodNat (sh.drop 1)) es)
    | none => List.replicate (prodNat (sh.drop 1)) Scalar.absent
  have hblocks : ∀ b ∈ D.map blk, b.length = prodNat (sh.drop 1) := by
    intro b hb
    obtain ⟨o, ho, rfl⟩ := List.mem_map.mp hb
    cases o with
    | some i => exact item_elems_length { shape := sh, ty := ty, elems := es, typed := tp } n hc i (hD _ ho i rfl)
    | none => simp [blk]
  rw [show D.flatMap blk = (D.map blk).flatten by simp [List.flatMap_def],
    take_drop_blocks _ _ hblocks r (by simpa using hr), getD_map_in _ _ r hr none]

/-- A table's rows as functions from column names to cells: rows compared
whatever order the columns come in. -/
def rowFns (t : Table) : List (String → Option Value) :=
  (List.range t.rows).map fun r n => (t.cols.lookup n).map (·.item r)

/-- §6.8's ≅: the same column names, and the same rows, each in any order. -/
def SameRows (t t' : Table) : Prop :=
  (t.cols.map (·.1)).Perm (t'.cols.map (·.1)) ∧ (rowFns t).Perm (rowFns t')

/-- One row of a join, as a function of column names. -/
def joinRow [DecidableEq α] [Inhabited α] (L : KeyLane α) (k : String) (A B : Table) (as bs : List α)
    (d : Option Nat × Option Nat) : String → Option Value := fun n =>
  (((k, ({ shape := [], ty := L.ty, elems := [L.g (keyOf as bs d)] } : Value))
    :: ((dropCol A k).cols.map fun nc => (nc.1, cellAt nc.2 d.1)))
    ++ ((dropCol B k).cols.map fun nc => (nc.1, cellAt nc.2 d.2))).lookup n

theorem lookup_map_val {β : Type} (l : List (String × β)) (n : String) (g : β → Value) :
    (l.lookup n).map g = (l.map fun nc => (nc.1, g nc.2)).lookup n := by
  induction l with
  | nil => rfl
  | cons c cs ih =>
    obtain ⟨m, v⟩ := c
    by_cases h : n = m
    · subst h; simp [List.lookup]
    · have : (n == m) = false := by simpa using h
      simp [List.lookup, this, ih]

theorem map_range_getD {β γ : Type} (l : List β) (x : β) (f : β → γ) :
    (List.range l.length).map (fun r => f (l.getD r x)) = l.map f := by
  apply List.ext_getElem (by simp)
  intro i h₁ h₂
  have hi : i < l.length := by simpa using h₂
  simp [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem hi]

theorem rowFns_joinOf [DecidableEq α] [Inhabited α] (L : KeyLane α) (k : String) (A B : Table) (as bs : List α)
    (hwfA : ∀ nc ∈ (dropCol A k).cols, ColWF as.length nc.2)
    (hwfB : ∀ nc ∈ (dropCol B k).cols, ColWF bs.length nc.2)
    (D : List (Option Nat × Option Nat)) (hD : DValid as.length bs.length D) :
    rowFns (joinOf L k A B as bs D) = D.map (joinRow L k A B as bs) := by
  have hrows : (joinOf L k A B as bs D).rows = D.length := by
    simp [joinOf, Table.rows, keyVec, Value.vector]
  unfold rowFns
  rw [hrows, ← map_range_getD D (none, none)]
  apply List.map_congr_left
  intro r hr
  have hr := List.mem_range.mp hr
  funext n
  rw [lookup_map_val]
  unfold joinRow joinOf
  congr 1
  simp only [List.map_cons, List.map_append, table_pick, List.map_map, Function.comp_def, List.cons_append]
  congr 1
  · simp [keyVec, Value.vector, Value.item, prodNat, List.take_one, List.head?_drop, List.getElem?_map,
      List.getElem?_eq_getElem hr, List.getD_eq_getElem?_getD]
  · congr 1
    · apply List.map_congr_left
      intro nc hnc
      rw [colPick_item nc.2 as.length (hwfA nc hnc) (D.map (·.1))
        (fun o ho i hoi => by obtain ⟨d, hd, rfl⟩ := List.mem_map.mp ho; exact (hD d hd).1 i hoi) r (by simpa using hr),
        getD_map_in D (·.1) r hr (none, none) none]
    · apply List.map_congr_left
      intro nc hnc
      rw [colPick_item nc.2 bs.length (hwfB nc hnc) (D.map (·.2))
        (fun o ho j hoj => by obtain ⟨d, hd, rfl⟩ := List.mem_map.mp ho; exact (hD d hd).2.1 j hoj) r (by simpa using hr),
        getD_map_in D (·.2) r hr (none, none) none]

theorem lookup_append' {β : Type} (X Y : List (String × β)) (n : String) :
    (X ++ Y).lookup n = match X.lookup n with
      | some v => some v
      | none => Y.lookup n := by
  induction X with
  | nil => rfl
  | cons c cs ih =>
    obtain ⟨m, v⟩ := c
    by_cases h : n = m
    · subst h; simp [List.lookup]
    · have : (n == m) = false := by simpa using h
      simp [List.lookup, this, ih]

theorem lookup_some_mem {β : Type} (X : List (String × β)) (n : String) (v : β) (h : X.lookup n = some v) :
    n ∈ X.map (·.1) := by
  induction X with
  | nil => simp [List.lookup] at h
  | cons c cs ih =>
    obtain ⟨m, w⟩ := c
    by_cases hn : n = m
    · subst hn; simp
    · have : (n == m) = false := by simpa using hn
      simp [List.lookup, this] at h
      exact List.mem_cons_of_mem _ (ih h)

/-- With no name on both sides, the order of two lists of columns does not
change a lookup. -/
theorem lookup_append_comm {β : Type} (X Y : List (String × β))
    (h : ∀ n ∈ Y.map (·.1), n ∉ X.map (·.1)) (n : String) : (X ++ Y).lookup n = (Y ++ X).lookup n := by
  rw [lookup_append', lookup_append']
  cases hx : X.lookup n with
  | some v =>
    have hy : Y.lookup n = none :=
      lookup_none_of_not_mem Y n fun hm => h n hm (lookup_some_mem X n v hx)
    simp [hy]
  | none => cases Y.lookup n <;> rfl

theorem keyOf_swap [Inhabited α] (as bs : List α) (d : Option Nat × Option Nat)
    (hcons : ∀ i j, d = (some i, some j) → as.getD i default = bs.getD j default) :
    keyOf bs as (swapP d) = keyOf as bs d := by
  obtain ⟨o₁, o₂⟩ := d
  cases o₁ <;> cases o₂ <;> simp [keyOf, swapP]
  exact (hcons _ _ rfl).symm

theorem joinRow_swap [DecidableEq α] [Inhabited α] (L : KeyLane α) (k : String) (A B : Table) (as bs : List α)
    (hdisj : ∀ n ∈ (dropCol B k).cols.map (·.1), n ∉ (dropCol A k).cols.map (·.1))
    (d : Option Nat × Option Nat)
    (hcons : ∀ i j, d = (some i, some j) → as.getD i default = bs.getD j default) :
    joinRow L k B A bs as (swapP d) = joinRow L k A B as bs d := by
  funext n
  unfold joinRow
  rw [keyOf_swap as bs d hcons]
  simp only [List.cons_append, List.lookup]
  split
  · rfl
  · simp only [swapP]
    exact (lookup_append_comm _ _ (by simpa [List.map_map, Function.comp_def] using hdisj) n).symm

theorem matched_keys [DecidableEq α] [Inhabited α] (as bs : List α) (policy : JoinPolicy)
    (hp : policy = .inner ∨ policy = .left ∨ policy = .right ∨ policy = .full) :
    ∀ d ∈ pairsAfter policy (perAOf as bs) bs.length, ∀ i j, d = (some i, some j) →
      as.getD i default = bs.getD j default := by
  have hm : ∀ i j, (some i, some j) ∈ matchedPairs as bs → as.getD i default = bs.getD j default := by
    intro i j h
    simp only [matchedPairs, matchesOf, List.mem_flatMap, List.mem_range, List.mem_map, List.mem_filter,
      decide_eq_true_eq, Prod.mk.injEq, Option.some.injEq] at h
    obtain ⟨i', hi, j', ⟨hj, he⟩, rfl, rfl⟩ := h
    simp [List.getD_eq_getElem?_getD, he]
  have hua : ∀ i j, (some i, some j) ∉ unmatchedA as bs := by simp [unmatchedA]
  have hub : ∀ i j, (some i, some j) ∉ unmatchedB as bs := by simp [unmatchedB]
  intro d hd i j hdij
  subst hdij
  rcases hp with rfl | rfl | rfl | rfl
  · rw [pairsAfter_inner] at hd
    obtain ⟨p, hp, hpe⟩ := List.mem_map.mp hd
    simp only [Prod.mk.injEq, Option.some.injEq] at hpe
    obtain ⟨rfl, rfl⟩ := hpe
    have := mem_innerPairs hp
    simp [List.getD_eq_getElem?_getD, this.2.2]
  · rcases List.mem_append.mp ((left_pairs_perm as bs).mem_iff.mp hd) with h | h
    · exact hm i j h
    · exact absurd h (hua i j)
  · rw [right_pairs_eq] at hd
    rcases List.mem_append.mp hd with h | h
    · exact hm i j h
    · exact absurd h (hub i j)
  · rcases List.mem_append.mp ((full_pairs_perm as bs).mem_iff.mp hd) with h | h
    · rcases List.mem_append.mp h with h | h
      · exact hm i j h
      · exact absurd h (hua i j)
    · exact absurd h (hub i j)

theorem joinOf_names [DecidableEq α] [Inhabited α] (L : KeyLane α) (k : String) (A B : Table) (as bs : List α)
    (D : List (Option Nat × Option Nat)) :
    (joinOf L k A B as bs D).cols.map (·.1) = k :: ((dropCol A k).cols.map (·.1) ++ (dropCol B k).cols.map (·.1)) := by
  simp [joinOf, pick_names]

theorem rows_swapped [DecidableEq α] [Inhabited α] (L : KeyLane α) (k : String) (A B : Table) (as bs : List α)
    (hBA : ∀ n ∈ (dropCol A k).cols.map (·.1), n ∉ (dropCol B k).cols.map (·.1))
    (policy : JoinPolicy) (hp : policy = .inner ∨ policy = .left ∨ policy = .right ∨ policy = .full) :
    (pairsAfter policy (perAOf bs as) as.length).map (joinRow L k B A bs as)
      = ((pairsAfter policy (perAOf bs as) as.length).map swapP).map (joinRow L k A B as bs) := by
  rw [List.map_map]
  apply List.map_congr_left
  intro d hd
  exact (joinRow_swap L k B A bs as hBA d (matched_keys bs as policy hp d hd)).symm

/-- §6.8: full outer alignment is symmetric, `A 쟁 B ≅ B 쟁 A`: the same column
names and the same rows, each in another order. -/
theorem full_outer_symm [DecidableEq α] [Inhabited α] (L : KeyLane α) (k : String) (A B : Table) (as bs : List α)
    (hA : A.cols.lookup k = some (keyVec L as)) (hB : B.cols.lookup k = some (keyVec L bs))
    (hwfA : ∀ nc ∈ (dropCol A k).cols, ColWF as.length nc.2)
    (hwfB : ∀ nc ∈ (dropCol B k).cols, ColWF bs.length nc.2)
    (hAB : ∀ n ∈ (dropCol B k).cols.map (·.1), n ∉ (dropCol A k).cols.map (·.1)) :
    ∃ t t', joinOnKey .full k k A B = pure (.table t) ∧ joinOnKey .full k k B A = pure (.table t')
      ∧ SameRows t t' := by
  have hBA : ∀ n ∈ (dropCol A k).cols.map (·.1), n ∉ (dropCol B k).cols.map (·.1) := fun n hn hb => hAB n hb hn
  refine ⟨_, _, join_is L k A B as bs .full (by simp) hA hB hAB, join_is L k B A bs as .full (by simp) hB hA hBA,
    ?_, ?_⟩
  · rw [joinOf_names, joinOf_names]; exact List.perm_append_comm.cons k
  · rw [rowFns_joinOf L k A B as bs hwfA hwfB _ (pairsAfter_valid as bs .full (by simp)),
      rowFns_joinOf L k B A bs as hwfB hwfA _ (pairsAfter_valid bs as .full (by simp)),
      rows_swapped L k A B as bs hBA .full (by simp)]
    exact ((full_pairs_symm as bs).map _).symm

/-- §6.8: left and right joins are mirrors, `A 잰 B ≅ B 잭 A`. -/
theorem left_right_mirror [DecidableEq α] [Inhabited α] (L : KeyLane α) (k : String) (A B : Table) (as bs : List α)
    (hA : A.cols.lookup k = some (keyVec L as)) (hB : B.cols.lookup k = some (keyVec L bs))
    (hwfA : ∀ nc ∈ (dropCol A k).cols, ColWF as.length nc.2)
    (hwfB : ∀ nc ∈ (dropCol B k).cols, ColWF bs.length nc.2)
    (hAB : ∀ n ∈ (dropCol B k).cols.map (·.1), n ∉ (dropCol A k).cols.map (·.1)) :
    ∃ t t', joinOnKey .left k k A B = pure (.table t) ∧ joinOnKey .right k k B A = pure (.table t')
      ∧ SameRows t t' := by
  have hBA : ∀ n ∈ (dropCol A k).cols.map (·.1), n ∉ (dropCol B k).cols.map (·.1) := fun n hn hb => hAB n hb hn
  refine ⟨_, _, join_is L k A B as bs .left (by simp) hA hB hAB, join_is L k B A bs as .right (by simp) hB hA hBA,
    ?_, ?_⟩
  · rw [joinOf_names, joinOf_names]; exact List.perm_append_comm.cons k
  · rw [rowFns_joinOf L k A B as bs hwfA hwfB _ (pairsAfter_valid as bs .left (by simp)),
      rowFns_joinOf L k B A bs as hwfB hwfA _ (pairsAfter_valid bs as .right (by simp)),
      rows_swapped L k A B as bs hBA .right (by simp)]
    exact ((right_left_pairs as bs).map _).symm
/-! ### The hypotheses can be met

Three small tables keyed by Ints meet `inner_assoc`'s hypotheses. -/

private def tA : Table := { cols := [("k", keyVec intKeys [1, 2]), ("a", Value.vector .int [.int 10, .int 20])] }
private def tB : Table := { cols := [("k", keyVec intKeys [2, 2]), ("b", Value.vector .int [.int 3, .int 4])] }
private def tC : Table := { cols := [("k", keyVec intKeys [2, 1]), ("c", Value.vector .int [.int 7, .int 8])] }

example : (joinOnKey .inner "k" "k" tA tB >>= fun d => do joinOnKey .inner "k" "k" (← tableArg "a join" d) tC)
    = (joinOnKey .inner "k" "k" tB tC >>= fun d => do joinOnKey .inner "k" "k" tA (← tableArg "a join" d)) :=
  inner_assoc intKeys "k" tA tB tC [1, 2] [2, 2] [2, 1]
    (by simp [tA]) (by simp [tB]) (by simp [tC])
    (by intro nc hnc; simp [dropCol, tA] at hnc; subst hnc; exact ⟨rfl⟩)
    (by intro nc hnc; simp [dropCol, tB] at hnc; subst hnc; exact ⟨rfl⟩)
    (by intro nc hnc; simp [dropCol, tC] at hnc; subst hnc; exact ⟨rfl⟩)
    (by simp [dropCol, tA, tB]) (by simp [dropCol, tA, tC]) (by simp [dropCol, tB, tC])

end Garo.Proofs.Join
