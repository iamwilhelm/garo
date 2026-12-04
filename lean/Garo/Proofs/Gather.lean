import Garo.Proofs.Partition
import Garo.Proofs.Reshape
import Garo.Proofs.Shape

/-
Gathers along an axis, on a vector (D49, D50): the laws `garo
laws` spot-checks for picking, tiling and padding (D101).

- `lanes_vector`, `assemble_vector`, `gatherAlong_vector`: a vector has one
  lane, so gathering along its axis at positions inside it reads the
  elements at the positions; `gatherAlong_is_items`: so it agrees with the
  item gather (`gatherItems`) a sort uses.
- `pick_positions`: `엄 (긎 x) x = x`, picking every position in order.
- `pick_grade`: `엄 (샂 x) x = 산 x`, picking at the grade is sorting: the
  grade's positions are the vector's, so the pick and the sort read the
  same elements (D50.2).
- `tile_sum`: `닫 (맘 p x) = p × 닫 x` for Ints (D49).
- `pad_fill_sum`: `닫 (깊 0 (막 p x)) = 닫 x` for Ints, p at least x's length
  (D49.3).

NOTE: these are about the kernels the terms call (`gatherAlong`, `fill`,
`aggregate`), read from the family files; the evaluator is a `partial def`.
The gathers are on vectors; on a matrix the same laws hold lane by lane, which
the vowel proofs take up. Not proved here: arg-max (D45.7), looking up by
position keys (D50.4), whose duplicate check runs range loops, and the
identity's row sums (D51).
-/
namespace Garo.Proofs.Gather

open Garo Garo.Core Garo.Proofs Garo.Proofs.Order Garo.Proofs.Fusion Garo.Proofs.UnitFusion Garo.Proofs.Join


theorem lanes_vector (es : List Scalar) : lanes [es.length] 0 es = [es] := by
  simp only [lanes, List.take_zero, List.drop_succ_cons, List.drop_zero]
  simp [prodNat, List.getD_eq_getElem?_getD]
  apply List.ext_getElem (by simp)
  intro i h1 h2
  simp [List.getElem?_eq_getElem h2]

/-- On a vector, gathering along its one axis, at positions inside it, is
gathering its items: both read the elements at the positions. -/
theorem gatherAlong_vector (ty : ElemTy) (es : List Scalar) (ps : List Nat) (hps : ∀ i ∈ ps, i < es.length) :
    gatherAlong (some 0) (Value.vector ty es) (positionsValue ps)
      = pure (Value.vector ty (ps.map fun i => es.getD i .absent)) := by
  have hpos : positionsIn es.length (positionsValue ps) = pure (ps.map some) := by
    simp only [positionsIn, positionsValue, Value.vector, List.mapM_map]
    exact Garo.Proofs.Lanes.mapM_eq_pure_map _ _ _ (fun i hi => by simp [inside, hps i hi])
  unfold gatherAlong
  simp only [Value.vector, lanes_vector]
  have hna : needsAxis "a gather" ({ shape := [es.length], ty := ty, elems := es } : Value) = pure () := by
    simp [needsAxis, Value.isScalar]
  rw [hna, pure_bind]
  simp only [List.mapM_cons, List.mapM_nil, hpos, pure_bind, List.map_map]
  simp only [Function.comp_def, Array.getD_eq_getD_getElem?, List.getElem?_toArray]
  congr 2
  · simp [assemble, positionsValue, Value.vector, prodNat]
  · simp only [assemble, positionsValue, Value.vector, List.eraseIdx_cons_zero, List.take_nil, List.drop_nil,
      List.nil_append, List.append_nil, prodNat, List.length_map]
    apply List.ext_getElem (by simp)
    intro j h1 h2
    simp only [List.length_map, List.length_range, List.foldl_cons, List.foldl_nil, Nat.one_mul] at h1
    simp [Nat.div_eq_of_lt h1, Nat.mod_eq_of_lt h1, List.getD_eq_getElem?_getD, Nat.mod_one, h1]

/-- And `gatherItems` at those positions reads the same elements (Order's
`gatherItems_vector`), so the two gathers agree on a vector. -/
theorem gatherAlong_is_items (ty : ElemTy) (es : List Scalar) (ps : List Nat) (hps : ∀ i ∈ ps, i < es.length) :
    gatherAlong (some 0) (Value.vector ty es) (positionsValue ps) = gatherItems (Value.vector ty es) (positionsValue ps) := by
  rw [gatherAlong_vector ty es ps hps, gatherItems_vector ty es ps hps]

/-- D50.2: picking every position in order gives the vector back,
`엄 (긎 x) x = x`. -/
theorem pick_positions (ty : ElemTy) (es : List Scalar) :
    gatherAlong (some 0) (Value.vector ty es) (positionsValue (List.range es.length)) = pure (Value.vector ty es) := by
  rw [gatherAlong_vector ty es _ (fun i hi => List.mem_range.mp hi)]
  congr 2
  apply List.ext_getElem (by simp)
  intro i h1 h2
  simp [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem h2]

/-- D50.2: picking at the grade is sorting, `엄 (샂 x) x = 산 x`: whatever the
order, a grade's positions are the vector's, so the pick and the sort's
gather read the same elements. -/
theorem pick_grade (ty : ElemTy) (es : List Scalar) (before : Before) (order : List Nat)
    (h : grade before es = .ok order) :
    gatherAlong (some 0) (Value.vector ty es) (positionsValue order) = gatherItems (Value.vector ty es) (positionsValue order) := by
  have hp := Garo.Proofs.Partition.grade_perm before es order h
  exact gatherAlong_is_items ty es order (fun i hi => List.mem_range.mp (hp.subset hi))

theorem sum_flatMap_const (L : List Int) (p : Nat) : ((List.range p).flatMap fun _ => L).sum = p * L.sum := by
  induction p with
  | zero => simp
  | succ p ih => rw [List.range_succ, List.flatMap_append, List.sum_append, ih]; simp; rw [Int.add_mul, Int.one_mul]

theorem sum_tile (xs : List Int) (p : Nat) :
    ((List.range (xs.length * p)).map fun i => xs.getD (i % xs.length) 0).sum = p * xs.sum := by
  rcases Nat.eq_zero_or_pos xs.length with h | h
  · rw [List.length_eq_zero_iff.mp h]; simp
  · have := Garo.Proofs.Reshape.flatMap_range_mul p xs.length h (fun _ j => xs.getD j 0)
    rw [Nat.mul_comm, ← this, sum_flatMap_const]
    have hs : ((List.range xs.length).map fun j => xs.getD j 0).sum = xs.sum := by
      congr 1
      apply List.ext_getElem (by simp)
      intro j h1 h2
      simp [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem h2]
    rw [hs]

/-- D49: tiling multiplies the sum, `닫 (맘 p x) = p × 닫 x`, for Ints: the tile's
positions read x p times over. -/
theorem tile_sum (xs : List Int) (p : Nat) :
    (gatherAlong (some 0) (Value.vector .int (ints xs)) (tilePositions p xs.length) >>= fun y =>
        aggregate .sum .int y.elems) = pure (.int (p * xs.sum)) := by
  have hlen : (ints xs).length = xs.length := by simp [ints]
  unfold tilePositions
  rw [← hlen, gatherAlong_vector _ _ _ (fun i hi => by
    obtain ⟨q, hq, rfl⟩ := List.mem_map.mp hi
    have := List.mem_range.mp hq
    exact Nat.mod_lt _ (Nat.pos_of_ne_zero fun h => by simp [h] at this)), pure_bind]
  have he : (((List.range ((ints xs).length * p)).map (· % (ints xs).length)).map fun i => (ints xs).getD i .absent)
      = ints ((List.range (xs.length * p)).map fun i => xs.getD (i % xs.length) 0) := by
    simp only [ints, List.map_map, List.length_map]
    apply List.map_congr_left
    intro i hi
    have := List.mem_range.mp hi
    have hl : i % xs.length < xs.length := Nat.mod_lt _ (Nat.pos_of_ne_zero fun h => by simp [h] at this)
    simp [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem hl]
  simp only [Value.vector]
  rw [he, reduce_sum, sum_tile]

theorem sum_zeros (d : Nat) : ((List.range d).map fun (_ : Nat) => (0 : Int)).sum = 0 := by
  induction d with
  | zero => rfl
  | succ d ih => rw [List.range_succ, List.map_append, List.sum_append, ih]; rfl

theorem assemble_vector (n p : Nat) (r : List Scalar) :
    assemble [n] 0 [p] [r] = ([p], (List.range p).map fun i => r.getD i .absent) := by
  simp only [assemble, List.eraseIdx_cons_zero, List.take_nil, List.drop_nil, List.nil_append, List.append_nil]
  simp only [prodNat, List.foldl_cons, List.foldl_nil, Nat.one_mul, Nat.mul_one, Prod.mk.injEq, true_and]
  apply List.map_congr_left
  intro i hi
  have hi := List.mem_range.mp hi
  simp [Nat.div_eq_of_lt hi, Nat.mod_eq_of_lt hi, List.getD_eq_getElem?_getD, Nat.mod_one]

/-- D49.3: zero padding keeps the sum, `닫 (깊 0 (막 p x)) = 닫 x`, for Ints, p at
least x's length: padding adds absent cells, 깊 0 makes them 0, and 0s add
nothing. -/
theorem pad_fill_sum (xs : List Int) (p : Nat) (hp : xs.length ≤ p) :
    (gatherAlong (some 0) (Value.vector .int (ints xs)) (iota [p]) >>= fun y =>
        fill (Value.scalar (.int 0)) y >>= fun z => aggregate .sum .int z.elems) = pure (.int xs.sum) := by
  have hlen : (ints xs).length = xs.length := by simp [ints]
  rw [Garo.Proofs.Shape.gatherAlong_iota _ 0 p (by simp [Value.vector]), pure_bind]
  simp only [Value.vector, hlen]
  have hl : lanes [xs.length] 0 (ints xs) = [ints xs] := by rw [← hlen]; exact lanes_vector _
  rw [hl, List.map_cons, List.map_nil, assemble_vector]
  -- The padded lane, then filled: x's elements, then 0s.
  have hres : (List.range p).map (fun i => (Garo.Proofs.Shape.resize p (ints xs)).getD i .absent)
      = (List.range p).map fun i => if i < xs.length then Scalar.int (xs.getD i 0) else .absent := by
    apply List.map_congr_left
    intro i hi
    have hi := List.mem_range.mp hi
    by_cases h : i < xs.length
    · simp [Garo.Proofs.Shape.resize, List.getD_eq_getElem?_getD, List.getElem?_range hi, ints, h]
    · simp [Garo.Proofs.Shape.resize, List.getD_eq_getElem?_getD, List.getElem?_range hi, ints, h]
  rw [hres]
  have h0 : (Scalar.int 0).isAbsent = false := rfl
  have hu : unifyTy ElemTy.int (Value.scalar (Scalar.int 0)).ty = pure .int := unifyTy_self _
  simp only [fill, Value.isScalar, Value.first, hu, pure_bind, List.map_map]
  have hif : (ElemTy.int == ElemTy.float) = false := rfl
  simp only [Value.scalar, List.isEmpty_nil, ↓reduceIte, pure, Except.pure, bind, Except.bind]
  simp only [List.headD_cons, h0, hif, Bool.false_eq_true, ↓reduceIte]
  have hz : ((List.range p).map ((fun s => if s.isAbsent = true then Scalar.int 0 else s) ∘
      fun i => if i < xs.length then Scalar.int (xs.getD i 0) else Scalar.absent))
      = ints ((List.range p).map fun i => xs.getD i 0) := by
    simp only [ints, List.map_map]
    apply List.map_congr_left
    intro i hi
    by_cases h : i < xs.length
    · simp [h, Scalar.isAbsent]
    · simp [h, Scalar.isAbsent, List.getD_eq_getElem?_getD]
  have hsum : ((List.range p).map fun i => xs.getD i 0).sum = xs.sum := by
    obtain ⟨d, rfl⟩ : ∃ d, p = xs.length + d := ⟨p - xs.length, by omega⟩
    rw [List.range_add, List.map_append, List.sum_append, List.map_map]
    have h1 : ((List.range xs.length).map fun i => xs.getD i 0).sum = xs.sum := by
      congr 1
      apply List.ext_getElem (by simp)
      intro j h1 h2
      simp [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem h2]
    have h2 : ((List.range d).map ((fun i => xs.getD i 0) ∘ (xs.length + ·))).sum = 0 := by
      have : ((List.range d).map ((fun i => xs.getD i 0) ∘ (xs.length + ·))) = (List.range d).map fun _ => 0 := by
        apply List.map_congr_left
        intro i _
        simp [List.getD_eq_getElem?_getD]
      rw [this, sum_zeros]
    rw [h1, h2, Int.add_zero]
  rw [hz]
  show aggregate .sum .int (ints _) = _
  rw [reduce_sum, hsum]
  rfl

end Garo.Proofs.Gather
