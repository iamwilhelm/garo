import Garo.Proofs.Fold
import Garo.Core.Data

/-
Proofs about sorting (`Garo/Core/Index.lean`, `Garo/Family/Order.lean`):
what the grade and a sort give a lane of present values of any ordered type,
and §6.4's sort laws that follow, for every lane.

A sort is a gather at the grade. Order.lean desugars 산 and 삭 to
`.gather .leading .unit (.grade c .unit)`, which the evaluator runs as
`grade` (one stable insertion sort, `sortStable`, under the comparison)
followed by `gatherItems` at the positions. `sortVec` below is those two calls.
A filter, `P니`, is likewise `whereTrue` on P's Bools followed by
`gatherItems` (Select.lean's `keep`), and `filterVec` is those two calls; a
reversal, 삿, is `gatherItems` at the positions last first (`reverseVec`). So
§6.4's grade correspondence, `data[샂 data] = 산 data`, holds by
construction: both sides are `gatherItems` at `grade`'s positions.
`sortVec_of` proves what that computes.

The laws are stated once, for any `OrderedLane`: an element type, how its
values are held as scalars, and the order Garo's comparison gives them. The
instances are every type with an order Lean can reason about: Int, Date and
Duration (as Ints), Bool (false before true), Sym and Text (by code point, as
Lean's strings), and an enum's values (by declaration). Besides §6.4's laws
(`sort_twice`, `sort_desc_twice`, `sort_desc_absorbs`, `sort_asc_absorbs`,
`sort_filter`, `sort_desc_filter`), the file proves D48.1's
삭 x = 삿 (산 (삿 x)) (`desc_is_reversed_asc`) and the grade's exact order
(`grade_is`) for every instance, 삿 (삿 x) = x for a vector of any type, and,
on Ints, that sorting keeps every reduce and 락 (산 x) = 산 x. D48.4's twins,
`<사` = 산 and `>사` = 삭, resolve to one comparison (`twin_comparison`, D99).

NOTE: as with the fold proofs (Proofs/Fold.lean), these are theorems about
the interpreter's own kernels, not a model of them; a change to `grade`,
`sortStable`, `gatherItems`, `whereTrue` or a type's comparison that breaks
one fails the build. They do not cover `each`, which cuts an array into
lanes, or the evaluator, a `partial def`; `garo laws` still checks the
surface forms. Nor do they cover Floats directly: -0.0 and 0.0 tie under
`<`, so the no-ties route below does not apply to them. `FloatSort.lean`
proves the Float forms through stability instead (D105).

The proof needs no library beyond core Lean. `sortStable` is first shown to
equal a pure insertion sort (`sortL`), which gives a permutation of its
input, sorted. Then core's `List.Perm.eq_of_pairwise` (two sorted
permutations of one list are equal) gives the laws: under each instance's
order no two different values tie, so the sorted values are fixed by the
values alone. That is why the laws hold for a lane of values and why a sort
forgets the order it was given. A grade or a sort by key is different: equal
keys tie, and stability decides. `grade_is` proves that the grade lists the
positions by value, and equal values by position (D48.1's stability), and
that it is the only list of positions that does.
-/
namespace Garo.Proofs.Order

open Garo Garo.Core

local infixl:50 " ~ " => List.Perm

variable {α β : Type}

/-! ### A pure model of the stable insertion sort -/

/-- `insertStable` under a comparison that cannot fail: x goes before the
first element it comes before. -/
def ins (lt : α → α → Bool) (x : α) : List α → List α
  | [] => [x]
  | y :: ys => if lt x y then x :: y :: ys else y :: ins lt x ys

/-- `sortStable` under a comparison that cannot fail. -/
def sortL (lt : α → α → Bool) (l : List α) : List α :=
  l.foldl (fun s x => ins lt x s) []

/-- The kernel is the model, through a map g into the values it compares,
whenever its comparison on g's values cannot fail. -/
theorem insertStable_map {before : β → β → R Bool} {lt : α → α → Bool} (g : α → β)
    (h : ∀ a b, before (g a) (g b) = pure (lt a b)) (x : α) (l : List α) :
    insertStable before (g x) (l.map g) = pure ((ins lt x l).map g) := by
  induction l with
  | nil => rfl
  | cons y ys ih =>
    simp only [List.map_cons, insertStable, h, ins]
    by_cases hxy : lt x y
    · simp [hxy]
    · simp [hxy, ih]

theorem sortStable_map {before : β → β → R Bool} {lt : α → α → Bool} (g : α → β)
    (h : ∀ a b, before (g a) (g b) = pure (lt a b)) (l : List α) :
    sortStable before (l.map g) = pure ((sortL lt l).map g) := by
  suffices ∀ acc : List α,
      (l.map g).foldlM (fun s x => insertStable before x s) (acc.map g)
        = pure ((l.foldl (fun s x => ins lt x s) acc).map g) from this []
  induction l with
  | nil => intro; rfl
  | cons x xs ih =>
    intro acc
    simp only [List.map_cons, List.foldlM_cons, List.foldl_cons, insertStable_map g h, pure_bind]
    exact ih _

/-! ### A sort is a permutation, sorted -/

theorem ins_perm (lt : α → α → Bool) (x : α) (l : List α) : ins lt x l ~ x :: l := by
  induction l with
  | nil => exact List.Perm.refl _
  | cons y ys ih =>
    unfold ins
    split
    · exact List.Perm.refl _
    · exact (ih.cons y).trans (List.Perm.swap x y ys)

theorem foldl_ins_perm (lt : α → α → Bool) (l acc : List α) :
    l.foldl (fun s x => ins lt x s) acc ~ acc ++ l := by
  induction l generalizing acc with
  | nil => simp
  | cons x xs ih =>
    simp only [List.foldl_cons]
    refine (ih _).trans ?_
    refine ((ins_perm lt x acc).append_right xs).trans ?_
    simpa using (List.perm_middle (a := x) (l₁ := acc) (l₂ := xs)).symm

theorem sortL_perm (lt : α → α → Bool) (l : List α) : sortL lt l ~ l := by
  simpa [sortL] using foldl_ins_perm lt l []

/-- "a may stay before b": b does not go before a. -/
def Stays (lt : α → α → Bool) (a b : α) : Prop := lt b a = false

/-- What a comparison needs for its sort to be sorted: it is asymmetric, and
"does not go before" is transitive (a strict weak order). `<` and `>` on
Ints are. -/
structure StrictWeak (lt : α → α → Bool) : Prop where
  asymm : ∀ a b, lt a b = true → lt b a = false
  negTrans : ∀ a b c, lt b a = false → lt c b = false → lt c a = false

theorem ins_sorted {lt : α → α → Bool} (w : StrictWeak lt) (x : α) :
    ∀ l : List α, l.Pairwise (Stays lt) → (ins lt x l).Pairwise (Stays lt)
  | [], _ => by simp [ins]
  | y :: ys, h => by
    have hy := List.pairwise_cons.mp h
    unfold ins
    split
    · rename_i hxy
      refine List.pairwise_cons.mpr ⟨?_, h⟩
      have hyx : lt y x = false := w.asymm x y hxy
      intro z hz
      rcases List.mem_cons.mp hz with rfl | hz
      · exact hyx
      · exact w.negTrans x y z hyx (hy.1 z hz)
    · rename_i hxy
      have hxy : lt x y = false := by simpa using hxy
      refine List.pairwise_cons.mpr ⟨?_, ins_sorted w x ys hy.2⟩
      intro z hz
      rcases List.mem_cons.mp ((ins_perm lt x ys).subset hz) with rfl | hz
      · exact hxy
      · exact hy.1 z hz

theorem sortL_sorted {lt : α → α → Bool} (w : StrictWeak lt) (l : List α) :
    (sortL lt l).Pairwise (Stays lt) := by
  suffices ∀ acc : List α, acc.Pairwise (Stays lt) →
      (l.foldl (fun s x => ins lt x s) acc).Pairwise (Stays lt) from this [] List.Pairwise.nil
  induction l with
  | nil => intro acc h; exact h
  | cons x xs ih => intro acc h; exact ih _ (ins_sorted w x acc h)

/-! ### The sort laws, where no two different values tie -/

/-- Two values neither of which goes before the other are equal. True of `<`
and `>` on Ints; false of a sort by key, where equal keys tie. -/
def NoTies (lt : α → α → Bool) : Prop := ∀ a b, lt a b = false → lt b a = false → a = b

theorem sorted_unique {lt : α → α → Bool} (t : NoTies lt) {l₁ l₂ : List α}
    (h₁ : l₁.Pairwise (Stays lt)) (h₂ : l₂.Pairwise (Stays lt)) (p : l₁ ~ l₂) : l₁ = l₂ :=
  List.Perm.eq_of_pairwise (fun a b _ _ hab hba => t a b hba hab) h₁ h₂ p

/-- A sort forgets the order it was given: sorting a permutation of l is
sorting l. -/
theorem sortL_perm_eq {lt : α → α → Bool} (w : StrictWeak lt) (t : NoTies lt) {l l' : List α}
    (p : l' ~ l) : sortL lt l' = sortL lt l :=
  sorted_unique t (sortL_sorted w _) (sortL_sorted w _)
    (((sortL_perm lt l').trans p).trans (sortL_perm lt l).symm)

theorem sortL_idempotent {lt : α → α → Bool} (w : StrictWeak lt) (t : NoTies lt) (l : List α) :
    sortL lt (sortL lt l) = sortL lt l :=
  sortL_perm_eq w t (sortL_perm lt l)

theorem sortL_absorbs {lt lt' : α → α → Bool} (w : StrictWeak lt) (t : NoTies lt) (l : List α) :
    sortL lt (sortL lt' l) = sortL lt l :=
  sortL_perm_eq w t (sortL_perm lt' l)

theorem sortL_filter {lt : α → α → Bool} (w : StrictWeak lt) (t : NoTies lt) (p : α → Bool)
    (l : List α) : sortL lt (l.filter p) = (sortL lt l).filter p :=
  sorted_unique t (sortL_sorted w _) ((sortL_sorted w l).filter p)
    ((sortL_perm lt _).trans ((sortL_perm lt l).filter p).symm)

/-! ### Sorting by a key, and stability -/

theorem map_ins {lt : β → β → Bool} (f : α → β) (x : α) (l : List α) :
    (ins (fun a b => lt (f a) (f b)) x l).map f = ins lt (f x) (l.map f) := by
  induction l with
  | nil => rfl
  | cons y ys ih => unfold ins; split <;> simp_all

/-- Sorting by a key, then keeping only the keys, is sorting the keys. -/
theorem map_sortL {lt : β → β → Bool} (f : α → β) (l : List α) :
    (sortL (fun a b => lt (f a) (f b)) l).map f = sortL lt (l.map f) := by
  suffices ∀ acc, (l.foldl (fun s x => ins (fun a b => lt (f a) (f b)) x s) acc).map f
      = (l.map f).foldl (fun s x => ins lt x s) (acc.map f) from this []
  induction l with
  | nil => intro; rfl
  | cons x xs ih => intro acc; simp only [List.foldl_cons, List.map_cons]; rw [ih, map_ins]

/-- Pairs sorted by their second part, where the first part numbers them:
an earlier pair stays before a later one, and of two that tie, the one
numbered first comes first. -/
def StaysStable (lt : β → β → Bool) (a b : Nat × β) : Prop :=
  lt b.2 a.2 = false ∧ (lt a.2 b.2 = false → a.1 < b.1)

theorem ins_stable {lt : β → β → Bool} (w : StrictWeak lt) (x : Nat × β) :
    ∀ l : List (Nat × β), l.Pairwise (StaysStable lt) → (∀ y ∈ l, y.1 < x.1) →
      (ins (fun a b => lt a.2 b.2) x l).Pairwise (StaysStable lt)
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
      refine List.pairwise_cons.mpr ⟨?_, ins_stable w x ys hy.2 fun z hz => hx z (List.mem_cons_of_mem _ hz)⟩
      intro z hz
      rcases List.mem_cons.mp ((ins_perm _ x ys).subset hz) with rfl | hz
      · exact ⟨hxy, fun _ => hx y List.mem_cons_self⟩
      · exact hy.1 z hz

/-- Stability: sorting numbered pairs, given in the order of their numbers,
orders them by value and ties by number. -/
theorem sortL_stable {lt : β → β → Bool} (w : StrictWeak lt) (l : List (Nat × β))
    (hl : l.Pairwise fun a b => a.1 < b.1) :
    (sortL (fun a b => lt a.2 b.2) l).Pairwise (StaysStable lt) := by
  suffices ∀ acc : List (Nat × β), acc.Pairwise (StaysStable lt) →
      (∀ y ∈ acc, ∀ x ∈ l, y.1 < x.1) →
      (l.foldl (fun s x => ins (fun a b => lt a.2 b.2) x s) acc).Pairwise (StaysStable lt) from
    this [] List.Pairwise.nil (by simp)
  induction l with
  | nil => intro acc h _; exact h
  | cons x xs ih =>
    intro acc h hacc
    have hx := List.pairwise_cons.mp hl
    refine ih hx.2 _ (ins_stable w x acc h fun y hy => hacc y hy x List.mem_cons_self) ?_
    intro y hy z hz
    rcases List.mem_cons.mp ((ins_perm _ x acc).subset hy) with rfl | hy
    · exact hx.1 z hz
    · exact hacc y hy z (List.mem_cons_of_mem _ hz)

/-! ### The flipped comparison: a descending sort -/

theorem StrictWeak.flip {lt : α → α → Bool} (w : StrictWeak lt) : StrictWeak fun a b => lt b a :=
  ⟨fun a b h => w.asymm b a h, fun a b c h₁ h₂ => w.negTrans c b a h₂ h₁⟩

theorem NoTies.flip {lt : α → α → Bool} (t : NoTies lt) : NoTies fun a b => lt b a :=
  fun a b h₁ h₂ => t a b h₂ h₁

/-! ### A lane of one ordered type -/

/-- An element type whose values sort: how a value is held as a scalar, and
the order Garo's comparison gives two of them (`comparing .lt` for 산,
`comparing .gt` for 삭, as `Comparison.resolve` picks). The order is a strict
weak order with no ties between different values. Every element type but
Float and Result is one; see the instances below. -/
structure OrderedLane (α : Type) where
  ty : ElemTy
  g : α → Scalar
  lt : α → α → Bool
  present : ∀ a, (g a).isAbsent = false
  asc : ∀ a b, comparing .lt (g a) (g b) = pure (lt a b)
  desc : ∀ a b, comparing .gt (g a) (g b) = pure (lt b a)
  weak : StrictWeak lt
  noTies : NoTies lt

/-- A lane of these values, as the evaluator holds it. -/
abbrev OrderedLane.vec (O : OrderedLane α) (vs : List α) : Value := Value.vector O.ty (vs.map O.g)

/-! ### The grade -/

/-- What a grade is fed: each position with its value. -/
abbrev numbered (vs : List α) : List (Nat × α) := (List.range vs.length).zip vs

theorem mem_numbered {vs : List α} {p : Nat × α} (h : p ∈ numbered vs) :
    p.1 < vs.length ∧ vs[p.1]? = some p.2 := by
  obtain ⟨i, hi, rfl⟩ := List.mem_iff_getElem.mp h
  simp only [List.length_zip, List.length_range, Nat.min_self] at hi
  simp [hi]

theorem numbered_increasing (vs : List α) : (numbered vs).Pairwise fun a b => a.1 < b.1 := by
  rw [List.pairwise_iff_getElem]
  intro i j hi hj hij
  simpa using hij

theorem noAbsent_present {g : α → Scalar} (hg : ∀ a, (g a).isAbsent = false) (vs : List α) :
    noAbsent (vs.map g) = pure () := by
  simp [noAbsent, hg]

/-- The numbered values, sorted by value. -/
def sortedPairs (lt : α → α → Bool) (vs : List α) : List (Nat × α) :=
  sortL (fun a b => lt a.2 b.2) (numbered vs)

/-- The grade of a lane is the pure sort of its numbered values, by value,
read back as positions. -/
theorem grade_of {before : Before} {g : α → Scalar} {lt : α → α → Bool}
    (hg : ∀ a, (g a).isAbsent = false) (h : ∀ a b, before (g a) (g b) = pure (lt a b)) (vs : List α) :
    grade before (vs.map g) = pure ((sortedPairs lt vs).map (·.1)) := by
  have hz : (List.range (vs.map g).length).zip (vs.map g) = (numbered vs).map (fun p => (p.1, g p.2)) := by
    simp [numbered, List.zip_map_right, Prod.map]
  have hb : ∀ a b : Nat × α, before (a.1, g a.2).2 (b.1, g b.2).2 = pure (lt a.2 b.2) :=
    fun a b => h a.2 b.2
  simp only [grade, noAbsent_present hg, hz,
    sortStable_map (before := fun a b => before a.2 b.2) (lt := fun a b => lt a.2 b.2)
      (fun p : Nat × α => (p.1, g p.2)) hb]
  simp [List.map_map]
  rfl

/-! ### Gathering, and the sort of a lane -/

theorem inside_ofNat (n i : Nat) (h : i < n) : inside n (.int (Int.ofNat i)) = pure (some i) := by
  simp [inside, h]

theorem mapM_congr_mem' {f g : α → R β} (l : List α) (h : ∀ x ∈ l, f x = g x) :
    l.mapM f = l.mapM g := by
  induction l with
  | nil => rfl
  | cons x xs ih =>
    simp only [List.mapM_cons]
    rw [h x List.mem_cons_self, ih (fun y hy => h y (List.mem_cons_of_mem _ hy))]

/-- Gathering a vector at positions inside it reads each position's element. -/
theorem gatherItems_vector (ty : ElemTy) (es : List Scalar) (ps : List Nat)
    (h : ∀ i ∈ ps, i < es.length) :
    gatherItems (Value.vector ty es) (positionsValue ps)
      = pure (Value.vector ty (ps.map fun i => es.getD i .absent)) := by
  have hin : ps.mapM (inside es.length ∘ fun i : Nat => Scalar.int (i : Int)) = pure (ps.map some) := by
    rw [mapM_congr_mem' ps (f := inside es.length ∘ fun i : Nat => Scalar.int (i : Int))
      (g := fun i => pure (some i)) (fun i hi => inside_ofNat _ _ (h i hi)), List.mapM_pure]
  simp [gatherItems, needsAxis, positionsIn, positionsValue, Value.vector, Value.isScalar, hin]
  congr 2
  clear hin
  induction ps with
  | nil => rfl
  | cons i is ih =>
    have hi := h i List.mem_cons_self
    simp only [List.map_cons, List.flatMap_cons]
    rw [ih (fun j hj => h j (List.mem_cons_of_mem _ hj))]
    simp [Value.item, prodNat, List.take_one, List.head?_drop, List.getElem?_eq_getElem hi]

/-- The sort a lane goes through: a gather at its grade (Order.lean's
`sortedBy`, as the evaluator runs it). -/
def sortVec (before : Before) (x : Value) : R Value := do
  gatherItems x (positionsValue (← grade before x.elems))

/-- A sort of a lane gives the pure sort of its values. -/
theorem sortVec_of {before : Before} {g : α → Scalar} {lt : α → α → Bool} (ty : ElemTy)
    (hg : ∀ a, (g a).isAbsent = false) (h : ∀ a b, before (g a) (g b) = pure (lt a b)) (vs : List α) :
    sortVec before (Value.vector ty (vs.map g)) = pure (Value.vector ty ((sortL lt vs).map g)) := by
  have hmem : ∀ p ∈ sortedPairs lt vs, p ∈ numbered vs := fun p hp => (sortL_perm _ _).subset hp
  have hin : ∀ i ∈ (sortedPairs lt vs).map (·.1), i < (vs.map g).length := by
    intro i hi
    obtain ⟨p, hp, rfl⟩ := List.mem_map.mp hi
    simpa using (mem_numbered (hmem p hp)).1
  have hvals : ((sortedPairs lt vs).map (·.1)).map (fun i => (vs.map g).getD i .absent)
      = (sortL lt vs).map g := by
    rw [List.map_map]
    have : (sortedPairs lt vs).map ((fun i => (vs.map g).getD i .absent) ∘ (·.1))
        = ((sortedPairs lt vs).map (·.2)).map g := by
      rw [List.map_map]
      apply List.map_congr_left
      intro p hp
      have := (mem_numbered (hmem p hp)).2
      simp [this]
    rw [this]
    have hk := map_sortL (lt := lt) (fun p : Nat × α => p.2) (numbered vs)
    rw [List.map_snd_zip (by simp)] at hk
    simp only [sortedPairs, hk]
  show (do gatherItems (Value.vector ty (vs.map g)) (positionsValue (← grade before (vs.map g)))) = _
  rw [grade_of hg h vs]
  show gatherItems (Value.vector ty (vs.map g)) (positionsValue ((sortedPairs lt vs).map (·.1))) = _
  rw [gatherItems_vector _ _ _ hin, hvals]

theorem OrderedLane.sort_asc (O : OrderedLane α) (vs : List α) :
    sortVec (comparing .lt) (O.vec vs) = pure (O.vec (sortL O.lt vs)) :=
  sortVec_of O.ty O.present O.asc vs

theorem OrderedLane.sort_desc (O : OrderedLane α) (vs : List α) :
    sortVec (comparing .gt) (O.vec vs) = pure (O.vec (sortL (fun a b => O.lt b a) vs)) :=
  sortVec_of O.ty O.present O.desc vs

/-! ### §6.4: the sort laws, on a lane of any ordered type -/

/-- 산.산 = 산: sorting twice is sorting once. -/
theorem sort_twice (O : OrderedLane α) (vs : List α) :
    (sortVec (comparing .lt) (O.vec vs) >>= sortVec (comparing .lt)) = sortVec (comparing .lt) (O.vec vs) := by
  rw [O.sort_asc, pure_bind, O.sort_asc, sortL_idempotent O.weak O.noTies]

/-- 삭.삭 = 삭 -/
theorem sort_desc_twice (O : OrderedLane α) (vs : List α) :
    (sortVec (comparing .gt) (O.vec vs) >>= sortVec (comparing .gt)) = sortVec (comparing .gt) (O.vec vs) := by
  rw [O.sort_desc, pure_bind, O.sort_desc, sortL_idempotent O.weak.flip O.noTies.flip]

/-- 산.삭 = 삭: ascending, then descending, is descending. -/
theorem sort_desc_absorbs (O : OrderedLane α) (vs : List α) :
    (sortVec (comparing .lt) (O.vec vs) >>= sortVec (comparing .gt)) = sortVec (comparing .gt) (O.vec vs) := by
  rw [O.sort_asc, pure_bind, O.sort_desc, O.sort_desc, sortL_absorbs O.weak.flip O.noTies.flip]

/-- 삭.산 = 산: descending, then ascending, is ascending. -/
theorem sort_asc_absorbs (O : OrderedLane α) (vs : List α) :
    (sortVec (comparing .gt) (O.vec vs) >>= sortVec (comparing .lt)) = sortVec (comparing .lt) (O.vec vs) := by
  rw [O.sort_desc, pure_bind, O.sort_asc, O.sort_asc, sortL_absorbs O.weak O.noTies]

/-! ### Filtering -/

theorem boolOf_bool (what : String) (b : Bool) : boolOf what (Value.scalar (.bool b)) = pure b := rfl

theorem whereTrue_bools (bs : List Bool) :
    whereTrue (Value.vector .bool (bs.map .bool))
      = pure ((List.range bs.length).filter fun i => bs.getD i false) := by
  have hpure : bs.mapM (fun b => (pure b : R Bool)) = pure bs := by
    simpa using List.mapM_pure (m := R) (l := bs) (f := id)
  simp (config := { decide := true }) [whereTrue, Value.vector, Value.rank, List.mapM_map,
    Function.comp_def, boolOf_bool, hpure]

/-- The positions where q holds, read back, are the elements where q holds. -/
theorem filtered_positions {γ : Type} (g : α → γ) (d : γ) (q : α → Bool) (vs : List α) :
    ((List.range vs.length).filter fun i => (vs.map q).getD i false).map (fun i => (vs.map g).getD i d)
      = (vs.filter q).map g := by
  induction vs with
  | nil => rfl
  | cons v vs ih =>
    rw [List.length_cons, List.range_succ_eq_map, List.filter_cons, List.filter_map]
    by_cases hq : q v <;> simp [hq, Function.comp_def] at ih ⊢ <;> exact ih

/-- The filter a lane goes through for `P니`: P's Bool for each element, the
positions where it is true, and a gather at them (Select.lean's `keep`). The
mask is what `each` gives when P returns a Bool for every element. -/
def filterVec (p : Scalar → Bool) (x : Value) : R Value := do
  gatherItems x (positionsValue (← whereTrue (Value.vector .bool (x.elems.map fun s => .bool (p s)))))

theorem filterVec_of (ty : ElemTy) (g : α → Scalar) (p : Scalar → Bool) (vs : List α) :
    filterVec p (Value.vector ty (vs.map g)) = pure (Value.vector ty ((vs.filter fun v => p (g v)).map g)) := by
  have hmask : (vs.map g).map (fun s => Scalar.bool (p s)) = (vs.map fun v => p (g v)).map .bool := by
    simp [Function.comp_def]
  show (whereTrue (Value.vector .bool ((vs.map g).map fun s => .bool (p s))) >>= fun ps => gatherItems (Value.vector ty (vs.map g)) (positionsValue ps)) = _
  rw [hmask, whereTrue_bools, pure_bind]
  have hin : ∀ i ∈ (List.range (vs.map fun v => p (g v)).length).filter
      (fun i => (vs.map fun v => p (g v)).getD i false), i < (vs.map g).length := by
    intro i hi
    simpa using (List.mem_filter.mp hi).1
  rw [gatherItems_vector _ _ _ hin]
  simp only [List.length_map] at *
  rw [filtered_positions]

theorem OrderedLane.filter (O : OrderedLane α) (p : Scalar → Bool) (vs : List α) :
    filterVec p (O.vec vs) = pure (O.vec (vs.filter fun v => p (O.g v))) :=
  filterVec_of O.ty O.g p vs

/-- 산 (P니 data) = P니 (산 data): a sort commutes with a filter. -/
theorem sort_filter (O : OrderedLane α) (p : Scalar → Bool) (vs : List α) :
    (filterVec p (O.vec vs) >>= sortVec (comparing .lt))
      = (sortVec (comparing .lt) (O.vec vs) >>= filterVec p) := by
  rw [O.filter, pure_bind, O.sort_asc, O.sort_asc, pure_bind, O.filter, sortL_filter O.weak O.noTies]

/-- The same for a descending sort. -/
theorem sort_desc_filter (O : OrderedLane α) (p : Scalar → Bool) (vs : List α) :
    (filterVec p (O.vec vs) >>= sortVec (comparing .gt))
      = (sortVec (comparing .gt) (O.vec vs) >>= filterVec p) := by
  rw [O.filter, pure_bind, O.sort_desc, O.sort_desc, pure_bind, O.filter,
    sortL_filter O.weak.flip O.noTies.flip]

/-! ### The grade, exactly (D48.1) -/

/-- Position i comes before position j: its value goes first, or the values
are equal and i is earlier. -/
def ByValueThenPosition [Inhabited α] (lt : α → α → Bool) (vs : List α) (i j : Nat) : Prop :=
  lt (vs.getD i default) (vs.getD j default) = true ∨ (vs.getD i default = vs.getD j default ∧ i < j)

/-- 샂 lists every position once, by value, and equal values by position,
and no other list of positions does. So it is stable: of two equal values,
the earlier comes first. -/
theorem grade_is [Inhabited α] (O : OrderedLane α) (vs : List α) (g : List Nat) :
    grade (comparing .lt) (vs.map O.g) = pure g ↔
      g ~ List.range vs.length ∧ g.Pairwise (ByValueThenPosition O.lt vs) := by
  rw [grade_of O.present O.asc]
  have hval : ∀ a ∈ sortedPairs O.lt vs, vs.getD a.1 default = a.2 := by
    intro a ha
    have := (mem_numbered ((sortL_perm _ _).subset ha)).2
    simp [List.getD_eq_getElem?_getD, this]
  have hperm : (sortedPairs O.lt vs).map (·.1) ~ List.range vs.length := by
    have := (sortL_perm (fun a b : Nat × α => O.lt a.2 b.2) (numbered vs)).map (·.1)
    rwa [List.map_fst_zip (by simp)] at this
  have hsorted : ((sortedPairs O.lt vs).map (·.1)).Pairwise (ByValueThenPosition O.lt vs) := by
    rw [List.pairwise_map]
    refine (sortL_stable O.weak (numbered vs) (numbered_increasing vs)).imp_of_mem ?_
    intro a b ha hb hab
    simp only [ByValueThenPosition, hval a ha, hval b hb]
    by_cases hlt : O.lt a.2 b.2 = true
    · exact Or.inl hlt
    · have hf : O.lt a.2 b.2 = false := by simpa using hlt
      exact Or.inr ⟨O.noTies _ _ hf hab.1, hab.2 hf⟩
  constructor
  · intro h
    cases h
    exact ⟨hperm, hsorted⟩
  · intro ⟨hg, hgs⟩
    have : (sortedPairs O.lt vs).map (·.1) = g :=
      List.Perm.eq_of_pairwise (le := ByValueThenPosition O.lt vs)
        (fun a b _ _ hab hba => by
          unfold ByValueThenPosition at hab hba
          generalize vs.getD a default = x at hab hba
          generalize vs.getD b default = y at hab hba
          rcases hab with hab | ⟨e, hab⟩ <;> rcases hba with hba | ⟨e', hba⟩
          · simp [O.weak.asymm _ _ hab] at hba
          · subst e'; simp [O.weak.asymm _ _ hab] at hab
          · subst e; simp [O.weak.asymm _ _ hba] at hba
          · omega)
        hsorted hgs (hperm.trans hg.symm)
    rw [this]

/-! ### Reversal, and D48.1 -/

/-- The reversal a lane goes through for 삿: a gather at its positions, last
first (Order.lean, `.positions .reversed`, along the lane's one axis). -/
def reverseVec (x : Value) : R Value := gatherItems x (reversedPositions (axisLength x (some 0)))

theorem map_getD_range {γ : Type} (es : List γ) (d : γ) :
    (List.range es.length).map (fun i => es.getD i d) = es := by
  apply List.ext_getElem (by simp)
  intro i h₁ h₂
  simp [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem h₂]

/-- A reversal of any vector reverses its elements, whatever their type. -/
theorem reverseVec_vector (ty : ElemTy) (es : List Scalar) :
    reverseVec (Value.vector ty es) = pure (Value.vector ty es.reverse) := by
  have hin : ∀ i ∈ (List.range es.length).reverse, i < es.length := by simp
  show gatherItems (Value.vector ty es) (positionsValue (List.range es.length).reverse) = _
  rw [gatherItems_vector _ _ _ hin, List.map_reverse, map_getD_range]

/-- 삿 (삿 x) = x, for a vector of any type. -/
theorem reverse_twice (ty : ElemTy) (es : List Scalar) :
    (reverseVec (Value.vector ty es) >>= reverseVec) = pure (Value.vector ty es) := by
  rw [reverseVec_vector, pure_bind, reverseVec_vector, List.reverse_reverse]

theorem OrderedLane.reverse (O : OrderedLane α) (vs : List α) :
    reverseVec (O.vec vs) = pure (O.vec vs.reverse) := by
  show reverseVec (Value.vector O.ty (vs.map O.g)) = pure (Value.vector O.ty (vs.reverse.map O.g))
  rw [reverseVec_vector, List.map_reverse]

/-- D48.1, 삭 x = 삿 (산 (삿 x)): descending is the ascending sort of the lane
read backwards, read backwards. On a lane of values this follows from there
being one sorted order; on a grade or a sort by key it is stability. -/
theorem desc_is_reversed_asc (O : OrderedLane α) (vs : List α) :
    (reverseVec (O.vec vs) >>= sortVec (comparing .lt) >>= reverseVec) = sortVec (comparing .gt) (O.vec vs) := by
  have e : (sortL O.lt vs.reverse).reverse = sortL (fun a b => O.lt b a) vs := by
    refine sorted_unique O.noTies.flip ?_ (sortL_sorted O.weak.flip vs) ?_
    · rw [List.pairwise_reverse]
      exact (sortL_sorted O.weak _).imp fun h => by simpa [Stays] using h
    · exact (List.reverse_perm _).trans ((sortL_perm O.lt _).trans
        ((List.reverse_perm vs).trans (sortL_perm _ vs).symm))
  rw [O.reverse, pure_bind, O.sort_asc, pure_bind, O.reverse, O.sort_desc, e]

/-! ### The ordered types -/

/-- Ints, Dates and Durations order as Ints: x goes before y when x < y. -/
def ltI (a b : Int) : Bool := decide (a < b)

theorem int_gt (a b : Int) : (!decide (a < b) && !a == b) = decide (b < a) := by
  rcases Int.lt_trichotomy a b with h | rfl | h
  · simp [h, Int.not_lt.mpr (Int.le_of_lt h)]
  · simp
  · simp [h, Int.not_lt.mpr (Int.le_of_lt h), Int.ne_of_gt h]

theorem ltI_strictWeak : StrictWeak ltI :=
  ⟨fun a b h => by simp [ltI] at h ⊢; omega, fun a b c h₁ h₂ => by simp [ltI] at h₁ h₂ ⊢; omega⟩

theorem ltI_noTies : NoTies ltI := fun a b h₁ h₂ => by simp [ltI] at h₁ h₂; omega

def intLane : OrderedLane Int where
  ty := .int
  g := .int
  lt := ltI
  present := fun _ => rfl
  asc := fun _ _ => rfl
  desc := fun a b => by simp only [comparing, scalarBinop, intBinop, compareBy, int_gt]; rfl
  weak := ltI_strictWeak
  noTies := ltI_noTies

def dateLane : OrderedLane Int where
  ty := .date
  g := .date
  lt := ltI
  present := fun _ => rfl
  asc := fun _ _ => rfl
  desc := fun a b => by simp only [comparing, scalarBinop, ordBinop, compareBy, int_gt]; rfl
  weak := ltI_strictWeak
  noTies := ltI_noTies

def durationLane : OrderedLane Int where
  ty := .duration
  g := .duration
  lt := ltI
  present := fun _ => rfl
  asc := fun _ _ => rfl
  desc := fun a b => by simp only [comparing, scalarBinop, ordBinop, compareBy, int_gt]; rfl
  weak := ltI_strictWeak
  noTies := ltI_noTies

/-- Bools order false before true. -/
def boolLane : OrderedLane Bool where
  ty := .bool
  g := .bool
  lt := fun a b => !a && b
  present := fun _ => rfl
  asc := fun _ _ => rfl
  desc := fun a b => by cases a <;> cases b <;> rfl
  weak := ⟨by decide, by decide⟩
  noTies := by unfold NoTies; decide

/-- Syms and Texts order by code point, as Lean's strings do (D71.1). -/
def ltS (a b : String) : Bool := decide (a < b)

theorem str_gt (a b : String) : (!decide (a < b) && !a == b) = decide (b < a) := by
  by_cases h : a < b
  · simp [h, Std.not_gt_of_lt h]
  · by_cases e : a = b
    · subst e; simp [Std.lt_irrefl]
    · have hba : b ≤ a := Std.not_lt.mp h
      have : b < a := Std.not_le.mp fun hab => e (Std.le_antisymm hab hba)
      simp [h, e, this]

theorem ltS_strictWeak : StrictWeak ltS :=
  ⟨fun a b h => by simp only [ltS, decide_eq_true_eq, decide_eq_false_iff_not] at h ⊢; exact Std.not_gt_of_lt h,
   fun a b c h₁ h₂ => by
    simp only [ltS, decide_eq_false_iff_not] at h₁ h₂ ⊢
    exact Std.not_lt.mpr (Std.le_trans (Std.not_lt.mp h₁) (Std.not_lt.mp h₂))⟩

theorem ltS_noTies : NoTies ltS := fun a b h₁ h₂ => by
  simp only [ltS, decide_eq_false_iff_not] at h₁ h₂
  exact Std.le_antisymm (Std.not_lt.mp h₂) (Std.not_lt.mp h₁)

def symLane : OrderedLane String where
  ty := .sym
  g := .sym
  lt := ltS
  present := fun _ => rfl
  asc := fun _ _ => rfl
  desc := fun a b => by simp only [comparing, scalarBinop, ordBinop, compareBy, str_gt]; rfl
  weak := ltS_strictWeak
  noTies := ltS_noTies

def textLane : OrderedLane String where
  ty := .text
  g := .text
  lt := ltS
  present := fun _ => rfl
  asc := fun _ _ => rfl
  desc := fun a b => by simp only [comparing, scalarBinop, ordBinop, compareBy, str_gt]; rfl
  weak := ltS_strictWeak
  noTies := ltS_noTies

theorem enum_beq_self (s : EnumTy) : (s == s) = true := by
  cases s; unfold BEq.beq; unfold instBEqEnumTy; dsimp only; unfold instBEqEnumTy.beq; simp

theorem nat_gt (a b : Nat) : (!decide (a < b) && !a == b) = decide (b < a) := by
  by_cases h : a < b
  · simp [h, Nat.not_lt.mpr (Nat.le_of_lt h)]
  · by_cases e : a = b
    · subst e; simp
    · have : b < a := by omega
      simp [h, e, this]

/-- An enum's values, by their place in its declaration (D24, D67), all of one
enum: two enums do not mix. -/
def enumLane (s : EnumTy) : OrderedLane Nat where
  ty := .enm s
  g := .enm s
  lt := fun a b => decide (a < b)
  present := fun _ => rfl
  asc := fun a b => by simp only [comparing, scalarBinop, bne, enum_beq_self]; rfl
  desc := fun a b => by
    simp only [comparing, scalarBinop, bne, enum_beq_self, ordBinop, compareBy, nat_gt]; rfl
  weak := ⟨fun a b h => by simp at h ⊢; omega, fun a b c h₁ h₂ => by simp at h₁ h₂ ⊢; omega⟩
  noTies := fun a b h₁ h₂ => by simp at h₁ h₂; omega

/-! ### Sorting with the other kernels, on Ints -/

/-- Sorting keeps every quality final's reduce on Ints (닫 산 x = 닫 x, …), by
the fold proofs' order independence: a sort is a permutation. The other
types' reduces are in Proofs/FoldTypes.lean. -/
theorem sort_keeps_reduce (a : Agg) (ha : IsFinal a) (vs : List Int) :
    (sortVec (comparing .lt) (intLane.vec vs) >>= fun x => aggregate a .int x.elems)
      = aggregate a .int (ints vs) := by
  rw [intLane.sort_asc, pure_bind]
  exact reduce_perm a ha _ _ (sortL_perm ltI vs)

/-- The upper bound a running max stays under. -/
theorem foldl_max_le (b y : Int) (ys : List Int) (hy : y ≤ b) (hys : ∀ z ∈ ys, z ≤ b) :
    ys.foldl max y ≤ b := by
  induction ys generalizing y with
  | nil => exact hy
  | cons z zs ih =>
    simp only [List.foldl_cons]
    exact ih _ (by have := hys z List.mem_cons_self; omega) fun w hw => hys w (List.mem_cons_of_mem _ hw)

/-- An ascending list of Ints is its own running max. -/
theorem running_max_of_sorted (vs : List Int) :
    aggregatePrefix .max .int (ints (sortL ltI vs)) = pure (ints (sortL ltI vs)) := by
  have hs : (sortL ltI vs).Pairwise (· ≤ ·) :=
    (sortL_sorted ltI_strictWeak vs).imp fun h => by simpa [Stays, ltI] using h
  rw [scan_is .max trivial]
  congr 1
  apply List.ext_getElem (by simp [ints])
  intro i h₁ h₂
  have hi : i < (sortL ltI vs).length := by simpa using h₁
  simp only [List.getElem_map, List.getElem_range, ints]
  rw [List.take_add_one, List.getElem?_eq_getElem hi, Option.toList_some]
  cases ht : (sortL ltI vs).take i with
  | nil =>
    simp [reduceOf]
  | cons y ys =>
    simp only [List.cons_append, reduceOf, List.foldl_append, List.foldl_cons, List.foldl_nil]
    congr 1
    have hall : ∀ z ∈ y :: ys, z ≤ (sortL ltI vs)[i] := by
      intro z hz
      rw [← ht] at hz
      obtain ⟨j, hj, rfl⟩ := List.mem_iff_getElem.mp hz
      simp only [List.length_take] at hj
      simp only [List.getElem_take]
      exact List.pairwise_iff_getElem.mp hs j i (by omega) hi (by omega)
    have := foldl_max_le _ y ys (hall y List.mem_cons_self) fun z hz => hall z (List.mem_cons_of_mem _ hz)
    omega

/-- 락 (산 x) = 산 x: the running max of a sorted lane of Ints is the lane. -/
theorem running_max_of_sort (vs : List Int) :
    (sortVec (comparing .lt) (intLane.vec vs) >>= fun x => aggregatePrefix .max .int x.elems)
      = (sortVec (comparing .lt) (intLane.vec vs) >>= fun x => pure x.elems) := by
  rw [intLane.sort_asc, pure_bind, pure_bind]
  exact running_max_of_sorted vs

/-! ### D48.4: the bare sorts with `<` and `>` -/

/-- D48.4: `<사` is 산 and `>사` is 삭: a bare sort whose operand is the
primitive `<` or `>` compares as the final does. -/
theorem twin_comparison (a a' : Args) (p : Prim) (q : Quality) (hop : a.op = some (Op.ofPrim p))
    (hpq : (p, q) = (.lt, .lesser) ∨ (p, q) = (.gt, .greater)) :
    Comparison.resolve .operand a = Comparison.resolve (.final q) a' := by
  rcases hpq with h | h <;> (simp only [Prod.mk.injEq] at h; obtain ⟨rfl, rfl⟩ := h) <;>
    simp [Comparison.resolve, Args.operand, hop, Op.ofPrim, bind, Except.bind, pure, Except.pure]

end Garo.Proofs.Order
