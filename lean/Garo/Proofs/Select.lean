import Garo.Proofs.FoldTypes
import Garo.Proofs.Reshape

/-
The select family's laws (D47, D75), which `garo laws` spot-checks (D100).
A select is a gather at the true positions of a criterion (§6.7), and each
final is a criterion written in the other families' terms
(`Garo/Family/Select.lean`). The theorems are about those kernels in the
order the select terms call them: `pointwise`, `whereTrue`, then
`gatherItems`; the evaluator that runs a term is a `partial def`, so the
term is read from `Select.lean`, not proved.

- `pointwise_gt`, `pointwise_lt`: a lane compared with one of its values
  gives one Bool per element, in the lane's own order (`OrderedLane`).
- `keep_mask`: a mask's true positions, gathered, are the lane's filter.
- `above_is_bare`, `below_is_bare`: 닉 p and 닌 p keep what `{x > p}니` and
  `{x < p}니` keep, for a predicate that does not fail and says the same.
- `keep_complement`: a criterion and its negation split the count.
- `first_n`: 님 n keeps the first n items, every item when there are fewer.
- `where_count`: 닞 m has as many positions as `{x}니 m` keeps items.
- `budget_take`: for every list of Ints, 닏 p, the leading items while every
  running sum stays below p, is 님 k for k the number of leading running sums
  below p, `x[닞 (란 ((랃 x) < p))]` (D110): the running min of the mask is a
  running AND, true at exactly the first k positions (`leading_positions`).
- `budget_take_nonneg`: on non-negative Ints, k is the count of all running
  sums below p, so `닏 p x = 님 (담 (닌 p (랃 x))) x` (D100.5; `prefix_mask`:
  on such data the mask's trues all come first).
- `memberMask_lane`, `member_is_bare`: 냄's mask is each key's membership,
  so `냄 v k d` keeps what `{x = v}내 k d` keeps, for keys of one lane.
- `full_windows`: 닢 after a window sum keeps the full windows,
  `담 (닢 (핟 w x)) = n + 1 − w` for w ≥ 1 (D52.2, D101).

NOTE: the conditions are the kernels'. The lanes are of one ordered type
(`OrderedLane`, every type but Float and Result) or one key lane (`KeyLane`),
and the predicates given as functions do not fail and return one Bool per
element. `budget_take` holds for every Int; only its count form,
`budget_take_nonneg`, needs non-negative data, since a negative element can
bring a running sum back below p after an overrun: `닏 2 [3, -2, 1]` is `[]`,
but one running sum, 1, is below 2, so the count form would keep `[3]`.
-/
namespace Garo.Proofs.Select

open Garo Garo.Core Garo.Proofs Garo.Proofs.Order Garo.Proofs.Fusion Garo.Proofs.Join


variable {α : Type}

theorem comparing_ok (p : Prim) (x y : Scalar) (r : Bool) (h : comparing p x y = pure r) :
    scalarBinop p x y = pure (.bool r) := by
  unfold comparing at h
  cases hb : scalarBinop p x y with
  | error e => rw [hb] at h; cases h
  | ok s =>
    rw [hb] at h
    cases s <;> first | (cases h; rfl) | (simp [bind, Except.bind, pure, Except.pure] at h ⊢; cases h; rfl) | skip
    all_goals simp [bind, Except.bind, fail, throw, throwThe, MonadExceptOf.throw, pure, Except.pure] at h

/-- A lane compared with one of its values, element by element: `x > p` is
p's place in the order before each element. -/
theorem pointwise_gt (O : OrderedLane α) (vs : List α) (p : α) (hchk : Prim.checkOn .gt O.ty (Value.scalar (O.g p)).ty = pure ()) :
    pointwise .gt (O.vec vs) (Value.scalar (O.g p)) = pure (Value.vector .bool (vs.map fun v => .bool (O.lt p v))) := by
  have hes : (O.vec vs).elems.mapM (fun x => scalarBinop .gt x (Value.scalar (O.g p)).first)
      = pure (vs.map fun v => .bool (O.lt p v)) := by
    simp only [OrderedLane.vec, Value.vector, Value.scalar, Value.first, List.headD_cons, List.mapM_map]
    exact Garo.Proofs.Lanes.mapM_eq_pure_map _ _ _ (fun v _ => comparing_ok _ _ _ _ (O.desc v p))
  unfold pointwise
  simp only [OrderedLane.vec, Value.vector] at hes ⊢
  have hr1 : ({ shape := [(List.map O.g vs).length], ty := O.ty, elems := List.map O.g vs } : Value).rank = 1 := rfl
  have hr0 : (Value.scalar (O.g p)).rank = 0 := rfl
  have hsh : ([(List.map O.g vs).length] == (Value.scalar (O.g p)).shape) = false := rfl
  have hs1 : ({ shape := [(List.map O.g vs).length], ty := O.ty, elems := List.map O.g vs } : Value).isScalar = false := rfl
  have hs0 : (Value.scalar (O.g p)).isScalar = true := rfl
  have hrt : resultTy .gt O.ty (Value.scalar (O.g p)).ty = .bool := rfl
  -- The criterion's value is present, so it has a type (D108).
  have hty : (Value.scalar (O.g p)).typed = true := by simp [Value.scalar, O.present p]
  have hmk : Value.mk' [(List.map O.g vs).length] .bool (vs.map fun v => .bool (O.lt p v))
      = Value.vector .bool (vs.map fun v => .bool (O.lt p v)) := by
    rw [mk'_typed _ .bool _ (fun t ht => by obtain ⟨v, _, rfl⟩ := List.mem_map.mp ht; rfl) rfl]
    simp [Value.vector]
  simp only [hr1, hr0, hsh, hs1, hs0, hty, Bool.true_or, ↓reduceIte, hrt, bne_self_eq_false, Bool.and_false,
    Bool.false_eq_true, hes, pure_bind, hmk, hchk]
  rfl

/-- The same for `x < p`. -/
theorem pointwise_lt (O : OrderedLane α) (vs : List α) (p : α) (hchk : Prim.checkOn .lt O.ty (Value.scalar (O.g p)).ty = pure ()) :
    pointwise .lt (O.vec vs) (Value.scalar (O.g p)) = pure (Value.vector .bool (vs.map fun v => .bool (O.lt v p))) := by
  have hes : (O.vec vs).elems.mapM (fun x => scalarBinop .lt x (Value.scalar (O.g p)).first)
      = pure (vs.map fun v => .bool (O.lt v p)) := by
    simp only [OrderedLane.vec, Value.vector, Value.scalar, Value.first, List.headD_cons, List.mapM_map]
    exact Garo.Proofs.Lanes.mapM_eq_pure_map _ _ _ (fun v _ => comparing_ok _ _ _ _ (O.asc v p))
  unfold pointwise
  simp only [OrderedLane.vec, Value.vector] at hes ⊢
  have hr1 : ({ shape := [(List.map O.g vs).length], ty := O.ty, elems := List.map O.g vs } : Value).rank = 1 := rfl
  have hr0 : (Value.scalar (O.g p)).rank = 0 := rfl
  have hsh : ([(List.map O.g vs).length] == (Value.scalar (O.g p)).shape) = false := rfl
  have hs1 : ({ shape := [(List.map O.g vs).length], ty := O.ty, elems := List.map O.g vs } : Value).isScalar = false := rfl
  have hs0 : (Value.scalar (O.g p)).isScalar = true := rfl
  have hrt : resultTy .lt O.ty (Value.scalar (O.g p)).ty = .bool := rfl
  -- The criterion's value is present, so it has a type (D108).
  have hty : (Value.scalar (O.g p)).typed = true := by simp [Value.scalar, O.present p]
  have hmk : Value.mk' [(List.map O.g vs).length] .bool (vs.map fun v => .bool (O.lt v p))
      = Value.vector .bool (vs.map fun v => .bool (O.lt v p)) := by
    rw [mk'_typed _ .bool _ (fun t ht => by obtain ⟨v, _, rfl⟩ := List.mem_map.mp ht; rfl) rfl]
    simp [Value.vector]
  simp only [hr1, hr0, hsh, hs1, hs0, hty, Bool.true_or, ↓reduceIte, hrt, bne_self_eq_false, Bool.and_false,
    Bool.false_eq_true, hes, pure_bind, hmk, hchk]
  rfl

/-- What a criterion's mask keeps: the items where it is true, in order. -/
theorem keep_mask (O : OrderedLane α) (vs : List α) (q : α → Bool) :
    (whereTrue (Value.vector .bool (vs.map fun v => .bool (q v))) >>= fun ps =>
        gatherItems (O.vec vs) (positionsValue ps)) = pure (O.vec (vs.filter q)) := by
  have h := filterVec_of O.ty O.g (fun _ => true) vs
  rw [show vs.map (fun v => Scalar.bool (q v)) = (vs.map q).map Scalar.bool by simp [Function.comp_def],
    whereTrue_bools, pure_bind, gatherItems_vector]
  · simp only [OrderedLane.vec]
    congr 2
    have := filtered_positions O.g Scalar.absent q vs
    simpa [List.length_map] using this
  · intro i hi
    simp only [List.mem_filter, List.mem_range, List.length_map] at hi
    simpa using hi.1

/-- D47: 닉 p, the items above p, is the bare form `{x > p}니`: the same items,
for a predicate that does not fail and says x > p. -/
theorem above_is_bare (O : OrderedLane α) (vs : List α) (p : α)
    (hchk : Prim.checkOn .gt O.ty (Value.scalar (O.g p)).ty = pure ())
    (P : Datum → Option Scalar → R Datum) (p' : Scalar → Bool)
    (hP : ∀ s ∈ vs.map O.g, P (elemUnit O.ty s) none = pure (elemUnit .bool (.bool (p' s))))
    (hp' : ∀ v ∈ vs, p' (O.g v) = O.lt p v)
    (empty : Nat → ElemTy → R (Option (List Nat × ElemTy))) (keepsLane : Option Bool)
    (emptyElem : ElemTy → R (Option (List Nat × ElemTy))) :
    (pointwise .gt (O.vec vs) (Value.scalar (O.g p)) >>= fun m => whereTrue m >>= fun ps =>
        gatherItems (O.vec vs) (positionsValue ps))
      = keep P (O.vec vs) empty keepsLane emptyElem := by
  rw [pointwise_gt O vs p hchk, pure_bind, keep_mask, keep_any O.ty _ P p' hP, List.filter_map]
  simp only [OrderedLane.vec]
  congr 3
  exact (List.filter_congr fun v hv => by simp [hp' v hv]).symm

/-- D47: 닌 p, the items below p, is the bare form `{x < p}니`. -/
theorem below_is_bare (O : OrderedLane α) (vs : List α) (p : α)
    (hchk : Prim.checkOn .lt O.ty (Value.scalar (O.g p)).ty = pure ())
    (P : Datum → Option Scalar → R Datum) (p' : Scalar → Bool)
    (hP : ∀ s ∈ vs.map O.g, P (elemUnit O.ty s) none = pure (elemUnit .bool (.bool (p' s))))
    (hp' : ∀ v ∈ vs, p' (O.g v) = O.lt v p)
    (empty : Nat → ElemTy → R (Option (List Nat × ElemTy))) (keepsLane : Option Bool)
    (emptyElem : ElemTy → R (Option (List Nat × ElemTy))) :
    (pointwise .lt (O.vec vs) (Value.scalar (O.g p)) >>= fun m => whereTrue m >>= fun ps =>
        gatherItems (O.vec vs) (positionsValue ps))
      = keep P (O.vec vs) empty keepsLane emptyElem := by
  rw [pointwise_lt O vs p hchk, pure_bind, keep_mask, keep_any O.ty _ P p' hP, List.filter_map]
  simp only [OrderedLane.vec]
  congr 3
  exact (List.filter_congr fun v hv => by simp [hp' v hv]).symm

/-- D47: a criterion and its complement split the count: the items P keeps
and the items Q keeps, for Q the negation of P, are all the items. -/
theorem keep_complement (ty : ElemTy) (es : List Scalar) (P Q : Datum → Option Scalar → R Datum)
    (p : Scalar → Bool) (hP : ∀ s ∈ es, P (elemUnit ty s) none = pure (elemUnit .bool (.bool (p s))))
    (hQ : ∀ s ∈ es, Q (elemUnit ty s) none = pure (elemUnit .bool (.bool (!p s))))
    (e₁ e₂ : Nat → ElemTy → R (Option (List Nat × ElemTy))) (k₁ k₂ : Option Bool)
    (ee₁ ee₂ : ElemTy → R (Option (List Nat × ElemTy))) :
    ∃ a b, keep P (Value.vector ty es) e₁ k₁ ee₁ = pure a ∧ keep Q (Value.vector ty es) e₂ k₂ ee₂ = pure b
      ∧ a.elems.length + b.elems.length = es.length := by
  refine ⟨_, _, keep_any ty es P p hP e₁ k₁ ee₁, keep_any ty es Q (fun s => !p s) hQ e₂ k₂ ee₂, ?_⟩
  simp only [Value.vector]
  clear hP hQ
  induction es with
  | nil => rfl
  | cons x xs ih =>
    cases hx : p x <;> simp [hx] <;> omega

/-- D47.2: 님 n keeps the first n items, all of them when there are fewer. -/
theorem first_n (ty : ElemTy) (es : List Scalar) (n : Nat) :
    gatherItems (Value.vector ty es) (firstPositions n es.length) = pure (Value.vector ty (es.take n)) := by
  unfold firstPositions
  rw [gatherItems_vector _ _ _ (fun i hi => by simp at hi; omega)]
  congr 2
  apply List.ext_getElem (by simp)
  intro i h1 h2
  simp only [List.length_map, List.length_range] at h1
  simp [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem (show i < es.length by omega)]

/-- D47.3: 닞 m finds every true element: as many positions as `{x}니 m`
keeps items. -/
theorem where_count (bs : List Bool) (P : Datum → Option Scalar → R Datum)
    (hP : ∀ s ∈ bs.map Scalar.bool, P (elemUnit .bool s) none = pure (elemUnit .bool s))
    (empty : Nat → ElemTy → R (Option (List Nat × ElemTy))) (keepsLane : Option Bool)
    (emptyElem : ElemTy → R (Option (List Nat × ElemTy))) :
    ∃ ps a, whereTrue (Value.vector .bool (bs.map .bool)) = pure ps
      ∧ keep P (Value.vector .bool (bs.map .bool)) empty keepsLane emptyElem = pure a
      ∧ ps.length = a.elems.length := by
  have hP' : ∀ s ∈ bs.map Scalar.bool, P (elemUnit .bool s) none
      = pure (elemUnit .bool (.bool (match s with | .bool b => b | _ => false))) := by
    intro s hs
    obtain ⟨b, _, rfl⟩ := List.mem_map.mp hs
    exact hP _ hs
  refine ⟨_, _, whereTrue_bools bs, keep_any .bool _ P _ hP' empty keepsLane emptyElem, ?_⟩
  simp only [Value.vector, List.filter_map, List.length_map]
  have := filtered_positions (fun b => b) false (fun b => b) bs
  simp only [List.map_id'] at this
  rw [← List.length_map (f := fun i => bs.getD i false), this]
  simp [Function.comp_def]

/-- D75: 냄's mask: each key is true when it is one of the values, for keys
of one lane. -/
theorem memberMask_lane [DecidableEq α] (L : KeyLane α) (ks vs : List α) :
    memberMask (keyVec L ks) (keyVec L vs) = pure (Value.vector .bool (ks.map fun k => .bool (decide (k ∈ vs)))) := by
  unfold memberMask
  have ha : ∀ (xs : List α), (keyVec L xs).elems.any Scalar.isAbsent = false := by
    intro xs; simp [keyVec, Value.vector, List.any_map, Function.comp_def, L.present]
  simp only [ha, Bool.or_false, Bool.false_eq_true, ↓reduceIte]
  have hu : unifyTy (keyVec L ks).ty (keyVec L vs).ty = pure L.ty := unifyTy_self L.ty
  rw [hu]
  simp only [keyVec, Value.vector, List.mapM_map]
  rw [Garo.Proofs.Lanes.mapM_eq_pure_map _ (fun k => Scalar.bool (decide (k ∈ vs))) _ (fun k _ => by
    simp only [Function.comp_apply, Garo.Proofs.Reshape.anyM_keys, pure_bind])]
  simp
  rfl

/-- D75: 냄 v k d keeps the items `{x = v}내 k d` keeps: the membership mask
and the bare form's mask are true at the same keys, for a predicate that
does not fail and says the key is one of the values. -/
theorem member_is_bare [DecidableEq α] (L : KeyLane α) (ks vs : List α) (hne : ks ≠ [])
    (P : Datum → Option Scalar → R Datum) (p' : Scalar → Bool)
    (hP : ∀ s ∈ ks.map L.g, P (elemUnit L.ty s) none = pure (elemUnit .bool (.bool (p' s))))
    (hp' : ∀ k ∈ ks, p' (L.g k) = decide (k ∈ vs))
    (empty : Nat → ElemTy → R (Option (List Nat × ElemTy))) (keepsLane : Option Bool)
    (emptyElem : ElemTy → R (Option (List Nat × ElemTy))) :
    (memberMask (keyVec L ks) (keyVec L vs) >>= whereTrue)
      = (eachUnit .items (.arr (keyVec L ks)) P empty keepsLane emptyElem >>= fun d => do
          whereTrue (← d.asArray "a criterion")) := by
  rw [memberMask_lane, pure_bind, keyVec, each_items_mask L.ty _ (by simpa using hne) P p' hP, pure_bind]
  simp only [Datum.asArray, pure_bind, List.map_map]
  have hm : ks.map (fun k => Scalar.bool (decide (k ∈ vs))) = ks.map (Scalar.bool ∘ p' ∘ L.g) :=
    List.map_congr_left fun k hk => by simp [hp' k hk]
  rw [hm]

/-- A mask that is all its trues, then all its falses, is true exactly at its
first positions. -/
theorem prefix_mask (bs : List Bool) (h : ∀ i j (hj : j < bs.length), i ≤ j → bs[j] = true → bs.getD i false = true) :
    (List.range bs.length).filter (fun i => bs.getD i false) = List.range (bs.filter id).length := by
  induction bs with
  | nil => rfl
  | cons b bs ih =>
    have h' : ∀ i j (hj : j < bs.length), i ≤ j → bs[j] = true → bs.getD i false = true := by
      intro i j hj hij hb
      have := h (i + 1) (j + 1) (by simp; omega) (by omega) (by simpa using hb)
      simpa using this
    cases hb : b with
    | false =>
      subst hb
      -- With the first false, every element is false.
      have hall : ∀ j (hj : j < bs.length), bs[j] = false := by
        intro j hj
        cases hbj : bs[j] with
        | false => rfl
        | true =>
          have := h 0 (j + 1) (by simp; omega) (by omega) (by simpa using hbj)
          simp at this
      have hf : bs.filter id = [] := by
        rw [List.filter_eq_nil_iff]; intro x hx
        obtain ⟨j, hj, rfl⟩ := List.mem_iff_getElem.mp hx
        simp [hall j hj]
      have lhs : (List.range (bs.length + 1)).filter (fun i => (false :: bs).getD i false) = [] := by
        rw [List.filter_eq_nil_iff]; intro i hi
        have hi := List.mem_range.mp hi
        cases i with
        | zero => simp
        | succ i =>
          simp [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem (show i < bs.length by omega), hall i (by omega)]
      simp only [List.length_cons, lhs, List.filter_cons, id, Bool.false_eq_true, ↓reduceIte, hf, List.length_nil,
        List.range_zero]
    | true =>
      rw [List.length_cons, List.range_succ_eq_map, List.filter_cons]
      simp only [List.getD_cons_zero, ↓reduceIte, List.filter_cons_of_pos, id, List.length_cons]
      rw [List.range_succ_eq_map, List.filter_map]
      congr 1
      simp only [Function.comp_def, List.getD_cons_succ]
      rw [← ih h']

theorem sum_nonneg (xs : List Int) (h : ∀ x ∈ xs, 0 ≤ x) : 0 ≤ xs.sum := by
  induction xs with
  | nil => simp
  | cons x xs ih =>
    simp only [List.sum_cons]
    have := h x List.mem_cons_self
    have := ih (fun y hy => h y (List.mem_cons_of_mem _ hy))
    omega

/-- On non-negative data the running sums never fall. -/
theorem runningSums_mono (xs : List Int) (hnn : ∀ x ∈ xs, 0 ≤ x) (i j : Nat) (hij : i ≤ j) :
    (xs.take (i + 1)).sum ≤ (xs.take (j + 1)).sum := by
  obtain ⟨d, rfl⟩ : ∃ d, j = i + d := ⟨j - i, by omega⟩
  have ht : xs.take ((i + 1) + d) = xs.take (i + 1) ++ (xs.drop (i + 1)).take d := List.take_add ..
  rw [show i + d + 1 = (i + 1) + d by omega, ht, List.sum_append]
  have := sum_nonneg ((xs.drop (i + 1)).take d) (fun x hx => hnn x (List.mem_of_mem_drop (List.mem_of_mem_take hx)))
  omega

/-! ### D110: the budget take stops at the first overrun -/

theorem min_step (c a : Bool) : scalarBinop .min (.bool c) (.bool a) = pure (.bool (c && a)) := by
  cases c <;> cases a <;> rfl

theorem foldl_min_bools (c : Bool) (as : List Bool) :
    (as.map Scalar.bool).foldlM (scalarBinop .min) (.bool c) = pure (.bool (c && as.all id)) := by
  induction as generalizing c with
  | nil => simp
  | cons a as ih =>
    simp only [List.map_cons, List.foldlM_cons, min_step, pure_bind, ih, List.all_cons, id, Bool.and_assoc]

/-- The min of a lane of Bools is their AND: false once any is false. -/
theorem min_bools (bs : List Bool) (h : bs ≠ []) : aggregate .min .bool (bs.map .bool) = pure (.bool (bs.all id)) := by
  obtain ⟨c, as, rfl⟩ := List.exists_cons_of_ne_nil h
  simp [aggregate, Scalar.isAbsent, List.any_map, Function.comp_def, foldl_min_bools]

/-- So the running min of a Bool lane is its running AND: output i is true
while elements 0 … i all are. -/
theorem scan_min_bools (bs : List Bool) :
    aggregatePrefix .min .bool (bs.map .bool)
      = pure ((List.range bs.length).map fun i => Scalar.bool ((bs.take (i + 1)).all id)) := by
  rw [FoldTypes.scan_is_prefix_reduce_other .min trivial .bool ⟨by decide, by decide⟩, FoldTypes.prefixReduce,
    List.length_map]
  apply Garo.Proofs.Lanes.mapM_eq_pure_map
  intro i hi
  rw [← List.map_take, min_bools _ (List.ne_nil_of_length_pos (by simp at hi; simp; omega))]

/-- The positions where q has held at every element so far are the first
ones, as many as the leading elements where q holds. -/
theorem leading_positions {β : Type} (l : List β) (q : β → Bool) :
    (List.range l.length).filter (fun i => (l.take (i + 1)).all q) = List.range (l.takeWhile q).length := by
  induction l with
  | nil => rfl
  | cons b l ih =>
    rw [List.length_cons, List.range_succ_eq_map, List.filter_cons, List.filter_map]
    cases hb : q b with
    | false => simp [hb]
    | true =>
      simp only [Function.comp_def, List.take_succ_cons, List.all_cons, hb, Bool.true_and, ih]
      simp [hb, List.range_succ_eq_map]

/-- D110: 닏 p, the leading items while every running sum stays below p, is
님 k, the first k items, for k the number of leading running sums below p
(`x[닞 (란 ((랃 x) < p))]`), for every list of Ints. The kernels are the
term's, in its order: the running sum, the comparison with p, the running
min of that mask (a running AND on Bools, so false from the first overrun
on), its true positions, then the gather. The running min is called as the
`.agg … .prefix` branch calls it, on the mask's type and elements, with its
result built by `Value.mk'` in the mask's shape (min keeps the mask's type). -/
theorem budget_take (xs : List Int) (p : Int) :
    (aggregatePrefix .sum .int (ints xs) >>= fun rs =>
        pointwise .lt (Value.vector .int rs) (Value.scalar (.int p)) >>= fun m =>
          aggregatePrefix .min m.ty m.elems >>= fun ms => whereTrue (Value.mk' m.shape m.ty ms) >>= fun ps =>
            gatherItems (Value.vector .int (ints xs)) (positionsValue ps))
      = gatherItems (Value.vector .int (ints xs))
          (firstPositions ((runningSums xs).takeWhile fun r => decide (r < p)).length xs.length) := by
  rw [scan_sum_runs, pure_bind]
  have hv : Value.vector .int ((runningSums xs).map .int) = intLane.vec (runningSums xs) := rfl
  rw [hv, show Value.scalar (Scalar.int p) = Value.scalar (intLane.g p) from rfl,
    pointwise_lt intLane _ p rfl, pure_bind]
  have hb : (runningSums xs).map (fun v => Scalar.bool (intLane.lt v p))
      = ((runningSums xs).map fun r => decide (r < p)).map Scalar.bool := by
    simp [Function.comp_def, intLane, ltI]
  rw [hb]
  simp only [Value.vector]
  rw [scan_min_bools, pure_bind]
  -- The running AND, as a Bool lane: true while every sum so far is below p.
  have hmk : Value.mk' [((((runningSums xs).map fun r => decide (r < p))).map Scalar.bool).length] .bool
      ((List.range ((runningSums xs).map fun r => decide (r < p)).length).map fun i =>
        Scalar.bool ((((runningSums xs).map fun r => decide (r < p)).take (i + 1)).all id))
      = Value.vector .bool (((List.range (runningSums xs).length).map fun i =>
          ((runningSums xs).take (i + 1)).all fun r => decide (r < p)).map .bool) := by
    rw [mk'_typed _ .bool _ (fun t ht => by obtain ⟨v, _, rfl⟩ := List.mem_map.mp ht; rfl) rfl]
    simp only [Value.vector, List.length_map, List.length_range, List.map_map, Function.comp_def, ← List.map_take,
      List.all_map, id]
  rw [hmk, whereTrue_bools, pure_bind]
  unfold firstPositions
  congr 2
  have hle : ((runningSums xs).takeWhile fun r => decide (r < p)).length ≤ xs.length := by
    have := (List.takeWhile_sublist (fun r => decide (r < p)) (l := runningSums xs)).length_le
    simpa [runningSums] using this
  rw [Nat.min_eq_left hle, List.length_map, List.length_range, ← leading_positions]
  apply List.filter_congr
  intro i hi
  have hi := List.mem_range.mp hi
  simp [List.getD_eq_getElem?_getD, hi]

/-- D100.5: on non-negative data, k is the count of all the running sums
below p, so 닏 p x is `님 (담 (닌 p (랃 x))) x`. The sums never fall, so the
mask's trues all come first (`prefix_mask`), and the running AND is the mask
itself. -/
theorem budget_take_nonneg (xs : List Int) (hnn : ∀ x ∈ xs, 0 ≤ x) (p : Int) :
    (aggregatePrefix .sum .int (ints xs) >>= fun rs =>
        pointwise .lt (Value.vector .int rs) (Value.scalar (.int p)) >>= fun m =>
          aggregatePrefix .min m.ty m.elems >>= fun ms => whereTrue (Value.mk' m.shape m.ty ms) >>= fun ps =>
            gatherItems (Value.vector .int (ints xs)) (positionsValue ps))
      = gatherItems (Value.vector .int (ints xs))
          (firstPositions ((runningSums xs).filter fun r => decide (r < p)).length xs.length) := by
  rw [budget_take]
  -- The mask below p is true at a sum only when it is true at every earlier
  -- one, since the sums never fall.
  have hmask : ∀ i j (hj : j < ((runningSums xs).map fun r => decide (r < p)).length), i ≤ j →
      ((runningSums xs).map fun r => decide (r < p))[j] = true →
      ((runningSums xs).map fun r => decide (r < p)).getD i false = true := by
    intro i j hj hij hbj
    simp only [List.length_map, runningSums, List.length_range] at hj
    simp only [List.getElem_map, runningSums, List.getElem_range, decide_eq_true_eq] at hbj
    have hi : i < xs.length := by omega
    simp only [List.getD_eq_getElem?_getD, List.getElem?_map, runningSums, List.getElem?_range hi, Option.map_some,
      Option.getD_some, decide_eq_true_eq]
    exact Int.lt_of_le_of_lt (runningSums_mono xs hnn i j hij) hbj
  -- So every sum so far is below p exactly where this one is: the running
  -- AND and the mask are true at the same positions.
  have hagree : ∀ i ∈ List.range (runningSums xs).length,
      (((runningSums xs).take (i + 1)).all fun r => decide (r < p))
        = ((runningSums xs).map fun r => decide (r < p)).getD i false := by
    intro i hi
    have hi := List.mem_range.mp hi
    rw [Bool.eq_iff_iff, List.all_eq_true]
    constructor
    · intro h
      have := h (runningSums xs)[i] (List.mem_iff_getElem.mpr ⟨i, by simp; omega, by simp⟩)
      simpa [List.getD_eq_getElem?_getD, hi] using this
    · intro hq x hx
      obtain ⟨j, hj, rfl⟩ := List.mem_iff_getElem.mp hx
      simp only [List.length_take] at hj
      have := hmask j i (by simp; omega) (by omega) (by simpa [List.getD_eq_getElem?_getD, hi] using hq)
      simpa [List.getD_eq_getElem?_getD, show j < (runningSums xs).length by omega] using this
  have htrues := prefix_mask _ hmask
  rw [List.length_map] at htrues
  have e := (leading_positions (runningSums xs) _).symm.trans ((List.filter_congr hagree).trans htrues)
  have hk := congrArg List.length e
  simp only [List.length_range, List.filter_map, List.length_map, Function.comp_def, id] at hk
  rw [hk]

/-! ### D52.2: 닢 keeps the full windows -/
theorem count_from (n k : Nat) : ((List.range n).filter fun i => decide (k ≤ i)).length = n - k := by
  induction n with
  | zero => simp
  | succ n ih =>
    rw [List.range_succ, List.filter_append, List.length_append, ih]
    by_cases h : k ≤ n
    · simp [h]; omega
    · simp [h]; omega

/-- D52.2: only full windows are present, `담 (닢 (핟 w x)) = max(0, n − w + 1)`,
for a window w ≥ 1 of an Int lane: the window sum is absent before the
first full window and present after, so 닢 keeps n + 1 − w of them. -/
theorem full_windows (w : Nat) (hw : 1 ≤ w) (xs : List Int) (P : Datum → Option Scalar → R Datum)
    (hP : ∀ s, P (elemUnit .int s) none = pure (elemUnit .bool (.bool (!s.isAbsent))))
    (empty : Nat → ElemTy → R (Option (List Nat × ElemTy))) (keepsLane : Option Bool)
    (emptyElem : ElemTy → R (Option (List Nat × ElemTy))) :
    ∃ v, (aggregateWindow .sum .int w (ints xs) >>= fun es => keep P (Value.vector .int es) empty keepsLane emptyElem)
        = pure v ∧ v.elems.length = xs.length + 1 - w := by
  rw [window_is .sum trivial w xs, pure_bind, keep_any .int _ P (fun s => !s.isAbsent) (fun s _ => hP s)]
  refine ⟨_, rfl, ?_⟩
  simp only [Value.vector, List.filter_map, List.length_map]
  have : ((List.range xs.length).filter ((fun s => !s.isAbsent) ∘ fun i =>
      if i + 1 < w then Scalar.absent else reduceOf .sum ((xs.drop (i + 1 - w)).take w)))
      = (List.range xs.length).filter fun i => decide (w - 1 ≤ i) := by
    apply List.filter_congr
    intro i _
    by_cases h : i + 1 < w
    · simp [h, Scalar.isAbsent]
    · simp [h, reduceOf, Scalar.isAbsent]
      omega
  rw [this, count_from]
  omega

end Garo.Proofs.Select
