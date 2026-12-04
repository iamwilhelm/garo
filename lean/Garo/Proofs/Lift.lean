import Garo.Proofs.UnitFusion
import Garo.Proofs.Shape
import Garo.Proofs.JoinGaps

/-
The zip (구), lift (ㅂ) and inner product (둗) laws, which `garo laws`
spot-checks (`Garo/Laws.lean`). Each syllable desugars to a `pairs` term (구 in
`Garo/Family/Map.lean`, the lift in `Garo/Family/Lift.lean`, 둗 in
`Garo/Family/Reduce.lean`), which `eval` runs as `pairUnits`
(`Garo/Core/Data.lean`), with the term's body as the pair function. The
theorems are about those kernels in the order the terms call them; the
evaluator is a `partial def`, so the terms are read from the family files,
not proved.

- `zip_is_pointwise`: zip-map with a primitive is the primitive pointwise
  (`+구 a b = a + b`, `⌈구 a b = a ⌈ b`): zipping two Int arrays of one shape
  through the operand p is the operand p on the arrays.
- `lift_same_is_pointwise`: D53's strict lift on equal shapes is pointwise
  (`+밤 a b = a + b`); so is every policy but interpolation (`align_same`).
- `flip_lift`: `(F~)박 b a = F박 a b`, for every operand F, on two vectors of
  one type, under extend or clip: the alignment is symmetric
  (`align_vectors`), so the flipped operand meets each pair in order.
- `lift_rows_is_map`, `lift_cols_is_map`: D53.1, aligning from the right is a
  map over rows (`+박 m row = {x + row}가 m`), from the left a map over
  columns (`+벅 m col = {x + col}거 m`). The vector is as long as the axis it
  meets, and the matrix has at least one lane: with a longer vector the lift
  extends while the map's `+` fails, and with no lanes the map cannot learn its
  result's shape (it gives [0] where the lift keeps [0, c]). The vector is
  broadcast across the matrix (`align_rows`, `align_cols`), and the map's
  results take their lanes' places (`each_lanes`).
- `extend_is_pad`, `clip_is_trim`: D53.1 on vectors, `+박 a b = (막 n a) + 막 n b`
  for n the longer length, and `+반 a b = (만 n a) + 만 n b` for n the shorter.
- `align_interpolate_same`, `lift_interpolate_same`: D107, on equal shapes an
  interpolating lift is the zip of the two Float conversions, for any function.
- `inner_is_sum_of_products`: D54, `둗 a b = 닫 (a × b)` on two Int vectors of
  one length; both are the one Int Σ aᵢ × bᵢ.
- `inner_identity`: D54, `둗 m (틈 c) = m` for an r × c Int matrix.

Most of them rest on `lift_is_align_then_pointwise`: a lift through a
primitive is its alignment, then the primitive pointwise on the aligned
arrays (`pointwise_cells` is that pointwise rule on two arrays of one shape).

NOTE: the conditions are part of the result.
- **Ints.** The arrays hold Ints or absent cells (`Cells`), and the
  primitive takes two Ints to an Int (`IntArith`: + - × ⌈ ⌊; ÷ gives a
  Float, a comparison a Bool). Absent cells are allowed because extend pads
  with them; the inner product's laws take present Ints. There is no Float
  law: it would need lemmas about Lean's Float model that Lean does not ship.
- **Function operands enter as hypotheses.** The flip law holds for every F.
  The row and column laws take any F that gives each lane what the block
  `{x p row}` gives it: the primitive's operand on the lane and the vector.
- **The terms' bodies are read, not proved.** A primitive operand is
  `Op.ofPrim p`, which is also what `a + b` applies, so `a + b` is
  `(Op.ofPrim .add).dyadD a b`. 둗's pair function and 닫's lane function are
  written out (`dotBody`, `sumBody`) from the evaluator's `.pointwise` and
  `.agg (.final .additive) .all` branches, where the final ㄷ is the sum
  (`sumAll`).
- **The checks around the kernels are not covered.** Before `pairUnits` the
  `pairs` term checks the primitive against the element types, which passes
  on Ints (`checkOn_int`), and for 구 that the ranks match; the map checks for
  an axis and a unary operand. The pad and trim chains run the right operand
  first, as `.dyadic` evaluates.
- **Shapes.** The zip and strict laws hold on arrays of any one shape; the
  row and column laws on r × c matrices, with a row (for 가) or a column (for
  거), and a vector as long as the axis it aligns with; the identity law on
  any r × c matrix; the flip, extend and clip laws on vectors.
  Interpolation (ㅇ) works in Floats whatever the lengths, so on equal Int
  shapes `+방 [1, 2] [3, 4]` is `[4.0, 6.0]`, not `[1, 2] + [3, 4]`: it is
  outside `lift_same_is_pointwise`.
-/

namespace Garo.Proofs.Lift

open Garo Garo.Core Garo.Proofs Garo.Proofs.Order Garo.Proofs.Fusion Garo.Proofs.Lanes Garo.Proofs.Shape
  Garo.Proofs.UnitFusion

/-! ### Int cells and the primitives on them -/

/-- The primitives that take two Ints to an Int: + - × ⌈ ⌊. -/
def IntArith (p : Prim) : Prop := p = .add ∨ p = .sub ∨ p = .mul ∨ p = .max ∨ p = .min

/-- The Int each of them gives, in Lean's arithmetic. -/
def intOp : Prim → Int → Int → Int
  | .add => (· + ·)
  | .sub => (· - ·)
  | .mul => (· * ·)
  | .max => max
  | .min => min
  | _ => fun _ _ => 0

/-- A cell of an Int array: an Int, or absent. -/
def IntCell (s : Scalar) : Prop := s = .absent ∨ s.ty? = some .int

/-- What p gives two cells: absent when either is (§17.5). -/
def cellOp (p : Prim) : Scalar → Scalar → Scalar
  | .int a, .int b => .int (intOp p a b)
  | _, _ => .absent

theorem intCell_cases {s : Scalar} (h : IntCell s) : s = .absent ∨ ∃ a, s = .int a := by
  rcases h with rfl | h
  · exact Or.inl rfl
  · cases s <;> simp_all [Scalar.ty?]

theorem intCell_int (a : Int) : IntCell (.int a) := Or.inr rfl

theorem cellOp_cell (p : Prim) (s t : Scalar) : IntCell (cellOp p s t) := by
  unfold cellOp
  split
  · exact intCell_int _
  · exact Or.inl rfl

theorem zipWith_cells (p : Prim) (l₁ l₂ : List Scalar) : ∀ c ∈ List.zipWith (cellOp p) l₁ l₂, IntCell c := by
  induction l₁ generalizing l₂ with
  | nil => simp
  | cons a l₁ ih =>
    cases l₂ with
    | nil => simp
    | cons b l₂ =>
      intro c hc
      rcases List.mem_cons.mp hc with rfl | hc
      · exact cellOp_cell p a b
      · exact ih l₂ c hc

theorem binop_cell {p : Prim} (hp : IntArith p) {s t : Scalar} (hs : IntCell s) (ht : IntCell t) :
    scalarBinop p s t = pure (cellOp p s t) := by
  rcases intCell_cases hs with rfl | ⟨a, rfl⟩
  · cases t <;> rfl
  rcases intCell_cases ht with rfl | ⟨b, rfl⟩
  · rfl
  rcases hp with rfl | rfl | rfl | rfl | rfl
  · rfl
  · rfl
  · rfl
  · exact binop_max a b
  · exact binop_min a b

theorem checkOn_int {p : Prim} (hp : IntArith p) : Prim.checkOn p .int .int = pure () := by
  rcases hp with rfl | rfl | rfl | rfl | rfl <;> rfl

theorem resultTy_int {p : Prim} (hp : IntArith p) : resultTy p .int .int = .int := by
  rcases hp with rfl | rfl | rfl | rfl | rfl <;> rfl

theorem mk'_cells (shape : List Nat) (es : List Scalar) (h : ∀ s ∈ es, IntCell s) :
    Value.mk' shape .int es = { shape, ty := .int, elems := es } := by
  have htys : ∀ t ∈ es.filterMap Scalar.ty?, t = .int := by
    intro t ht
    obtain ⟨s, hs, hst⟩ := List.mem_filterMap.mp ht
    rcases h s hs with rfl | h'
    · simp [Scalar.ty?] at hst
    · rw [h'] at hst; cases hst; rfl
  have hnf : (es.filterMap Scalar.ty?).contains .float = false := by
    rw [List.contains_eq_any_beq, List.any_eq_false]
    intro t ht; rw [htys t ht]; decide
  unfold Value.mk'
  simp only [hnf, Bool.false_and, Bool.false_eq_true, ite_false]
  congr
  cases hl : es.filterMap Scalar.ty? with
  | nil => rfl
  | cons t ts => simp [htys t (by rw [hl]; exact List.mem_cons_self)]

/-- An array of Int cells. -/
structure Cells (x : Value) : Prop where
  ty : x.ty = .int
  cells : ∀ s ∈ x.elems, IntCell s

/-- §5.2's pointwise rule on two arrays of one shape: the cells pair up in
order. -/
theorem pointwise_cells {p : Prim} (hp : IntArith p) (x y : Value) (hs : x.shape = y.shape)
    (hx : Cells x) (hy : Cells y) :
    pointwise p x y = pure { shape := x.shape, ty := .int, elems := List.zipWith (cellOp p) x.elems y.elems } := by
  have hrank : (x.rank != y.rank) = false := by simp [Value.rank, hs]
  have hm : (x.elems.zip y.elems).mapM (fun (a, b) => scalarBinop p a b)
      = pure ((x.elems.zip y.elems).map fun (a, b) => cellOp p a b) :=
    mapM_eq_pure_map _ _ _ fun ab hab => binop_cell hp (hx.cells _ (List.of_mem_zip hab).1)
      (hy.cells _ (List.of_mem_zip hab).2)
  have hz : ((x.elems.zip y.elems).map fun (a, b) => cellOp p a b) = List.zipWith (cellOp p) x.elems y.elems := by
    rw [List.zip_eq_zipWith, List.map_zipWith]
  unfold pointwise
  simp only [hx.ty, hy.ty, ite_self, checkOn_int hp, hrank, Bool.false_and, Bool.false_eq_true, ↓reduceIte, hs,
    beq_self_eq_true, hm, pure_bind, resultTy_int hp, hz]
  rw [mk'_cells _ _ (zipWith_cells p _ _)]

/-- A cell as a scalar, as `pairUnits` hands it to the operand. An absent one
has no type yet (D108). -/
theorem scalar_cell {s : Scalar} (h : IntCell s) :
    Value.scalar s = { shape := [], ty := .int, elems := [s], typed := !s.isAbsent } := by
  rcases intCell_cases h with rfl | ⟨a, rfl⟩ <;> rfl

/-- The operand a primitive is, on two cells: the primitive's cell. -/
theorem prim_cells {p : Prim} (hp : IntArith p) {s t : Scalar} (hs : IntCell s) (ht : IntCell t) :
    (Op.ofPrim p).dyadD (.arr (Value.scalar s)) (.arr (Value.scalar t))
      = pure (.arr { shape := [], ty := .int, elems := [cellOp p s t] }) := by
  simp only [Op.ofPrim, Datum.asArray, pure_bind]
  rw [scalar_cell hs, scalar_cell ht,
    pointwise_cells hp { shape := [], ty := .int, elems := [s], typed := !s.isAbsent }
      { shape := [], ty := .int, elems := [t], typed := !t.isAbsent } rfl ⟨rfl, by simpa using hs⟩
      ⟨rfl, by simpa using ht⟩]
  rfl

/-- One cell as a value of its own, what the operand gives a pair. -/
def cellValue (c : Scalar) : Value := { shape := [], ty := .int, elems := [c] }

/-- The cells' values stacked after a frame: the cells, in that frame. -/
theorem stack_cells (frame : List Nat) (fb : ElemTy) (hfb : fb = .int) (cs : List Scalar) (h : ∀ c ∈ cs, IntCell c) :
    stackAfter frame fb (cs.map cellValue) = pure { shape := frame, ty := .int, elems := cs } := by
  cases cs with
  | nil => subst hfb; rfl
  | cons c cs =>
    rw [stackAfter_typed (c := []) (τ := .int) frame fb _ (by simp) (fun v hv => by
      obtain ⟨d, hd, rfl⟩ := List.mem_map.mp hv
      exact ⟨rfl, rfl, rfl, by simpa [cellValue, IntCell] using h d hd⟩)]
    simp [cellValue, List.flatMap_map]

/-- The pairs of cells of two arrays of one shape, through a primitive operand. -/
theorem zip_mapM_cells {p : Prim} (hp : IntArith p) (x y : Value) (hx : Cells x) (hy : Cells y) :
    ((scalarsOf x).zip (scalarsOf y)).mapM (fun (s, t) => do (← (Op.ofPrim p).dyadD s t).asArray "a pair's result")
      = pure ((List.zipWith (cellOp p) x.elems y.elems).map cellValue) := by
  simp only [scalarsOf, List.zip_map, List.mapM_map]
  rw [mapM_eq_pure_map _ (fun (ab : Scalar × Scalar) => cellValue (cellOp p ab.1 ab.2)) _ (fun ab hab => by
    simp only [Function.comp_apply, Prod.map_fst, Prod.map_snd]
    rw [prim_cells hp (hx.cells _ (List.of_mem_zip hab).1) (hy.cells _ (List.of_mem_zip hab).2)]
    rfl)]
  congr 1
  rw [List.zip_eq_zipWith, List.map_zipWith, List.map_zipWith]

/-- `pairUnits` on two arrays of one shape, zipped (map's 구). -/
theorem pairUnits_zip (x y : Value) (hs : x.shape = y.shape) (f : Datum → Datum → R Datum) :
    pairUnits .zip (.arr x) (.arr y) f
      = (((scalarsOf x).zip (scalarsOf y)).mapM (fun (s, t) => do (← f s t).asArray "a pair's result")
          >>= fun rs => do pure (.arr (← stackAfter x.shape x.ty rs))) := by
  simp only [pairUnits, Datum.asArray, pure_bind, hs, beq_self_eq_true, ↓reduceIte, Option.getD_none]

/-- Zip-map with a primitive is the primitive pointwise (`+구 a b = a + b`,
`⌈구 a b = a ⌈ b`): pairing the cells of two Int arrays of one shape through
the operand p is the operand on the arrays. -/
theorem zip_is_pointwise {p : Prim} (hp : IntArith p) (x y : Value) (hs : x.shape = y.shape)
    (hx : Cells x) (hy : Cells y) :
    pairUnits .zip (.arr x) (.arr y) (Op.ofPrim p).dyadD = (Op.ofPrim p).dyadD (.arr x) (.arr y) := by
  rw [pairUnits_zip x y hs, zip_mapM_cells hp x y hx hy, pure_bind, stack_cells _ _ hx.ty _ (zipWith_cells p _ _)]
  simp only [Op.ofPrim, Datum.asArray, pure_bind, pointwise_cells hp x y hs hx hy]

/-! ### Alignment -/

theorem withRank_same (v : Vowel) (x : Value) : withRank v x.rank x = (x, List.replicate x.rank false) := by
  unfold withRank
  split <;> simp

theorem getD_replicate_false (n k : Nat) : (List.replicate n false).getD k false = false := by
  rw [List.getD_eq_getElem?_getD, List.getElem?_replicate]
  split <;> rfl

/-- A loop whose every step yields its state unchanged gives that state. -/
theorem forIn_yield_same {β : Type} (l : List Nat) (s : β) (body : Nat → β → R (ForInStep β))
    (h : ∀ k ∈ l, body k s = pure (.yield s)) : forIn l s body = pure s := by
  induction l with
  | nil => rfl
  | cons a l ih =>
    rw [List.forIn_cons, h a (by simp), pure_bind]
    exact ih (fun k hk => h k (by simp [hk]))

/-- Two arrays of one shape are already aligned, under every policy but
interpolation (which works in Floats whatever the lengths). -/
theorem align_same (v : Vowel) (pol : Policy) (hpol : pol ≠ .interpolate) (x y : Value) (hs : x.shape = y.shape) :
    align v pol x y = pure (x, y) := by
  have hpi : (pol == .interpolate) = false := by cases pol <;> simp_all <;> rfl
  have hr : max x.rank y.rank = x.rank := by simp [Value.rank, hs]
  have hry : y.rank = x.rank := by simp [Value.rank, hs]
  unfold align
  simp only [hpi, Bool.false_eq_true, ↓reduceIte, pure_bind, hr]
  rw [withRank_same, ← hry, withRank_same, hry]
  simp only [Std.Legacy.Range.forIn_eq_forIn_range']
  rw [forIn_yield_same _ (x, y) _ (fun k _ => by simp only [getD_replicate_false]; simp [hs])]
  rfl

/-- `pairUnits` after an alignment that gives two arrays of one shape: their
cells, zipped. -/
theorem pairUnits_aligned (v : Vowel) (pol : Policy) (x y x' y' : Value) (ha : align v pol x y = pure (x', y'))
    (hs : x'.shape = y'.shape) (f : Datum → Datum → R Datum) :
    pairUnits (.aligned v pol) (.arr x) (.arr y) f
      = (((scalarsOf x').zip (scalarsOf y')).mapM (fun (s, t) => do (← f s t).asArray "a pair's result")
          >>= fun rs => do pure (.arr (← stackAfter x'.shape x'.ty rs))) := by
  simp only [pairUnits, Datum.asArray, pure_bind, ha, hs, beq_self_eq_true, ↓reduceIte, Option.getD_none]

/-- A lift through a primitive is its alignment, then the primitive pointwise
on the aligned arrays, when they are Int arrays of one shape. -/
theorem lift_is_align_then_pointwise {p : Prim} (hp : IntArith p) (v : Vowel) (pol : Policy) (x y x' y' : Value)
    (ha : align v pol x y = pure (x', y')) (hs : x'.shape = y'.shape) (hx : Cells x') (hy : Cells y') :
    pairUnits (.aligned v pol) (.arr x) (.arr y) (Op.ofPrim p).dyadD = (Op.ofPrim p).dyadD (.arr x') (.arr y') := by
  rw [pairUnits_aligned v pol x y x' y' ha hs, ← pairUnits_zip x' y' hs]
  exact zip_is_pointwise hp x' y' hs hx hy

/-- D53: a lift on two Int arrays of one shape is the primitive pointwise
(`+밤 a b = a + b`), under the strict policy and every other but
interpolation: equal shapes need no alignment. -/
theorem lift_same_is_pointwise {p : Prim} (hp : IntArith p) (v : Vowel) (pol : Policy) (hpol : pol ≠ .interpolate)
    (x y : Value) (hs : x.shape = y.shape) (hx : Cells x) (hy : Cells y) :
    pairUnits (.aligned v pol) (.arr x) (.arr y) (Op.ofPrim p).dyadD = (Op.ofPrim p).dyadD (.arr x) (.arr y) := by
  exact lift_is_align_then_pointwise hp v pol x y x y (align_same v pol hpol x y hs) hs hx hy

/-! ### Vectors: pad, trim, and lift's extend and clip -/

theorem map_getD_self (es : List Scalar) : (List.range es.length).map (es.getD · .absent) = es := by
  apply List.ext_getElem (by simp)
  intro i h1 h2
  simp [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem h2]

/-- A vector is its own one lane. -/
theorem lanes_vector (es : List Scalar) : lanes [es.length] 0 es = [es] := by
  rw [lanes_eq]
  simp only [List.take_zero, List.drop_succ_cons, List.drop_zero, prodNat, List.foldl_nil, Nat.mul_one,
    List.range_one, List.map_cons, List.map_nil, Nat.zero_div, Nat.zero_mul, Nat.zero_add, Nat.zero_mod,
    Nat.add_zero, List.getD_cons_zero, List.cons.injEq, and_true]
  exact map_getD_self es

theorem resize_self (es : List Scalar) : resize es.length es = es := map_getD_self es

/-- Gathering a vector at `0 … p − 1` resizes it to p: a prefix, or the
vector padded with absent cells. -/
theorem gatherAlong_vector (ty : ElemTy) (es : List Scalar) (p : Nat) :
    gatherAlong (some 0) (Value.vector ty es) (iota [p]) = pure (Value.vector ty (resize p es)) := by
  rw [gatherAlong_iota _ 0 p (by simp [Value.vector])]
  simp only [Value.vector]
  have h := assemble_lanes [(resize p es).length] 0 (resize p es) (by simp) (by simp [prodNat])
  rw [lanes_vector] at h
  simp only [List.getD_cons_zero, resize_length] at h
  rw [lanes_vector, List.map_cons, List.map_nil, assemble_frame [es.length] [p] 0 rfl [p] [resize p es], h]
  simp [resize_length]

/-- The length two lift axes of different lengths meet at: the longer for
extend (ㄱ), the shorter for clip (ㄴ). -/
def target (pol : Policy) (n m : Nat) : Nat :=
  match pol with
  | .clip => min n m
  | _ => max n m

theorem fit_vector (pol : Policy) (hpol : pol = .extend ∨ pol = .clip) (ty : ElemTy) (es : List Scalar) (p : Nat) :
    fit pol (Value.vector ty es) 0 p = pure (Value.vector ty (resize p es)) := by
  rcases hpol with rfl | rfl <;> exact gatherAlong_vector ty es p

/-- Two vectors aligned by extend or clip: each resized to the target length. -/
theorem align_vectors (v : Vowel) (pol : Policy) (hpol : pol = .extend ∨ pol = .clip) (ty₁ ty₂ : ElemTy)
    (es ds : List Scalar) :
    align v pol (Value.vector ty₁ es) (Value.vector ty₂ ds)
      = pure (Value.vector ty₁ (resize (target pol es.length ds.length) es),
          Value.vector ty₂ (resize (target pol es.length ds.length) ds)) := by
  have hpi : (pol == .interpolate) = false := by rcases hpol with rfl | rfl <;> rfl
  have hr : max (Value.vector ty₁ es).rank (Value.vector ty₂ ds).rank = (Value.vector ty₁ es).rank := rfl
  unfold align
  simp only [hpi, Bool.false_eq_true, ↓reduceIte, pure_bind, hr]
  rw [withRank_same, show (Value.vector ty₁ es).rank = (Value.vector ty₂ ds).rank from rfl, withRank_same]
  have h2 : (Value.vector ty₂ ds).rank = 1 := rfl
  have hsa : (Value.vector ty₁ es).shape = [es.length] := rfl
  have hsb : (Value.vector ty₂ ds).shape = [ds.length] := rfl
  have hfa := fit_vector pol hpol ty₁ es
  have hfb := fit_vector pol hpol ty₂ ds
  have hra := resize_self es
  have hrb := resize_self ds
  simp only [Std.Legacy.Range.forIn_eq_forIn_range', Std.Legacy.Range.size, getD_replicate_false]
  simp only [h2, show (1 - 0 + 1 - 1) / 1 = 1 from rfl, List.range'_one, List.forIn_cons, List.forIn_nil, hsa, hsb,
    List.getD_cons_zero]
  rcases hpol with rfl | rfl
  all_goals
    simp only [target]
    by_cases he : es.length = ds.length
    · simp only [he, bne_self_eq_false, Bool.false_eq_true, ↓reduceIte, pure_bind, Nat.max_self, Nat.min_self]
      rw [← he] at hrb ⊢
      rw [hra, hrb]
    · have hne : (es.length != ds.length) = true := by simpa using he
      simp only [hne, Bool.false_eq_true, ↓reduceIte]
      rcases Nat.lt_or_gt_of_ne he with hlt | hlt
      · simp [Nat.max_eq_right (Nat.le_of_lt hlt), Nat.min_eq_left (Nat.le_of_lt hlt), hfa, hfb, hra, hrb,
          Nat.ne_of_lt hlt, Nat.ne_of_gt hlt]
      · simp [Nat.max_eq_left (Nat.le_of_lt hlt), Nat.min_eq_right (Nat.le_of_lt hlt), hfa, hfb, hra, hrb,
          Nat.ne_of_lt hlt, Nat.ne_of_gt hlt]

theorem zip_swap {α β : Type} (l₁ : List α) (l₂ : List β) : (l₁.zip l₂).map Prod.swap = l₂.zip l₁ := by
  induction l₁ generalizing l₂ with
  | nil => cases l₂ <;> rfl
  | cons a l₁ ih => cases l₂ with
    | nil => rfl
    | cons b l₂ => simp [ih]

theorem target_comm (pol : Policy) (n m : Nat) : target pol n m = target pol m n := by
  cases pol <;> simp [target, Nat.max_comm, Nat.min_comm]

/-- D53: `(F~)박 b a = F박 a b`. Lifting with the flipped operand over the
swapped data is the same lift, for every operand F, on two vectors of one
type, under extend or clip: the alignment is symmetric, so the flipped
operand meets each pair in its original order. -/
theorem flip_lift (v : Vowel) (pol : Policy) (hpol : pol = .extend ∨ pol = .clip) (ty : ElemTy)
    (es ds : List Scalar) (f : Datum → Datum → R Datum) :
    pairUnits (.aligned v pol) (.arr (Value.vector ty ds)) (.arr (Value.vector ty es)) (fun x y => f y x)
      = pairUnits (.aligned v pol) (.arr (Value.vector ty es)) (.arr (Value.vector ty ds)) f := by
  have hs : ∀ (a b : List Scalar) (T : Nat), (Value.vector ty (resize T a)).shape = (Value.vector ty (resize T b)).shape :=
    fun a b T => by simp [Value.vector, resize_length]
  rw [pairUnits_aligned v pol _ _ _ _ (align_vectors v pol hpol ty ty ds es) (hs _ _ _),
    pairUnits_aligned v pol _ _ _ _ (align_vectors v pol hpol ty ty es ds) (hs _ _ _), target_comm pol ds.length,
    ← zip_swap, List.mapM_map, hs ds es]
  rfl

theorem getD_cell (es : List Scalar) (h : ∀ s ∈ es, IntCell s) (i : Nat) : IntCell (es.getD i .absent) := by
  rw [List.getD_eq_getElem?_getD]
  cases hi : es[i]? with
  | none => exact Or.inl rfl
  | some t => exact h t (List.mem_of_getElem? hi)

theorem resize_cells (n : Nat) (es : List Scalar) (h : ∀ s ∈ es, IntCell s) : ∀ s ∈ resize n es, IntCell s := by
  intro s hs
  obtain ⟨i, -, rfl⟩ := List.mem_map.mp hs
  exact getD_cell es h i

theorem vector_cells (es : List Scalar) (h : ∀ s ∈ es, IntCell s) : Cells (Value.vector .int es) := ⟨rfl, h⟩

/-- D53.1: extend is pad-then-apply (`+박 a b = (막 n a) + 막 n b` for n the
longer length): on two Int vectors, a lift that extends is the primitive on
both padded to the longer. Pad's kernels run in the order `막` calls them:
its positions (`padPositions`), then the gather. -/
theorem extend_is_pad {p : Prim} (hp : IntArith p) (v : Vowel) (es ds : List Scalar)
    (hes : ∀ s ∈ es, IntCell s) (hds : ∀ s ∈ ds, IntCell s) :
    pairUnits (.aligned v .extend) (.arr (Value.vector .int es)) (.arr (Value.vector .int ds)) (Op.ofPrim p).dyadD
      = (do
          let b ← padPositions (max es.length ds.length) ds.length >>= gatherAlong (some 0) (Value.vector .int ds)
          let a ← padPositions (max es.length ds.length) es.length >>= gatherAlong (some 0) (Value.vector .int es)
          (Op.ofPrim p).dyadD (.arr a) (.arr b)) := by
  rw [lift_is_align_then_pointwise hp v .extend _ _ _ _ (align_vectors v .extend (Or.inl rfl) .int .int es ds)
    (by simp [Value.vector, resize_length]) (vector_cells _ (resize_cells _ _ hes)) (vector_cells _ (resize_cells _ _ hds)),
    padPositions_eq _ _ (Nat.le_max_left _ _), padPositions_eq _ _ (Nat.le_max_right _ _)]
  simp only [pure_bind, gatherAlong_vector]
  rfl

/-- D53.1: clip is trim-then-apply (`+반 a b = (만 n a) + 만 n b` for n the
shorter length). -/
theorem clip_is_trim {p : Prim} (hp : IntArith p) (v : Vowel) (es ds : List Scalar)
    (hes : ∀ s ∈ es, IntCell s) (hds : ∀ s ∈ ds, IntCell s) :
    pairUnits (.aligned v .clip) (.arr (Value.vector .int es)) (.arr (Value.vector .int ds)) (Op.ofPrim p).dyadD
      = (do
          let b ← trimPositions (min es.length ds.length) ds.length >>= gatherAlong (some 0) (Value.vector .int ds)
          let a ← trimPositions (min es.length ds.length) es.length >>= gatherAlong (some 0) (Value.vector .int es)
          (Op.ofPrim p).dyadD (.arr a) (.arr b)) := by
  rw [lift_is_align_then_pointwise hp v .clip _ _ _ _ (align_vectors v .clip (Or.inr rfl) .int .int es ds)
    (by simp [Value.vector, resize_length]) (vector_cells _ (resize_cells _ _ hes)) (vector_cells _ (resize_cells _ _ hds)),
    trimPositions_eq _ _ (Nat.min_le_left _ _), trimPositions_eq _ _ (Nat.min_le_right _ _)]
  simp only [pure_bind, gatherAlong_vector]
  rfl

/-! ### A matrix's rows and columns -/

theorem prodNat_two (r c : Nat) : prodNat [r, c] = r * c := by simp [prodNat]

/-- The lanes along a matrix's last axis are its rows. -/
theorem lanes_rows (r c : Nat) (es : List Scalar) :
    lanes [r, c] 1 es = (List.range r).map fun t => (List.range c).map fun i => es.getD (t * c + i) .absent := by
  rw [lanes_eq]
  simp [prodNat, Nat.mod_one]

/-- The lanes along a matrix's first axis are its columns. -/
theorem lanes_cols (r c : Nat) (es : List Scalar) :
    lanes [r, c] 0 es = (List.range c).map fun t => (List.range r).map fun i => es.getD (i * c + t) .absent := by
  rw [lanes_eq]
  simp only [List.take_zero, List.drop_succ_cons, List.drop_zero, prodNat, List.foldl_nil, List.foldl_cons,
    Nat.one_mul, List.getD_cons_zero]
  apply List.map_congr_left
  intro t ht
  have ht := List.mem_range.mp ht
  simp [Nat.div_eq_of_lt ht, Nat.mod_eq_of_lt ht]

/-- Results put back along a matrix's last axis: result t is row t. -/
theorem assemble_rows (r c : Nat) (R : List (List Scalar)) :
    assemble [r, c] 1 [c] R = ([r, c], (List.range (r * c)).map fun idx => (R.getD (idx / c) []).getD (idx % c) .absent) := by
  simp [assemble, prodNat, Array.getD_eq_getD_getElem?, List.getD_eq_getElem?_getD, Nat.mod_one]

/-- Results put back along a matrix's first axis: result t is column t. -/
theorem assemble_cols (r c : Nat) (R : List (List Scalar)) :
    assemble [r, c] 0 [r] R = ([r, c], (List.range (r * c)).map fun idx => (R.getD (idx % c) []).getD (idx / c) .absent) := by
  simp only [assemble, List.eraseIdx_cons_zero, List.take_zero, List.drop_zero, List.nil_append, List.singleton_append,
    prodNat_two, Prod.mk.injEq, true_and]
  apply List.map_congr_left
  intro idx hidx
  have hidx := List.mem_range.mp hidx
  have hc : 0 < c := Nat.pos_of_ne_zero (by rintro rfl; simp at hidx)
  have hq : idx / c < r := by rw [Nat.div_lt_iff_lt_mul hc]; exact hidx
  have h0 : idx / (r * c) = 0 := Nat.div_eq_of_lt hidx
  simp [h0, prodNat, Nat.mod_eq_of_lt hq, Array.getD_eq_getD_getElem?, List.getD_eq_getElem?_getD]

/-! ### Broadcasting: a missing axis read n times -/

theorem positionsIn_zeros (n : Nat) : positionsIn 1 (positionsValue (List.replicate n 0)) = pure (List.replicate n (some 0)) := by
  simp only [positionsIn, positionsValue, Value.vector, List.map_replicate]
  induction n with
  | zero => rfl
  | succ n ih => rw [List.replicate_succ, List.mapM_cons, ih]; rfl

/-- Gathering position 0 n times along a length-1 axis: each one-element lane
becomes n copies of its element. -/
theorem gatherAlong_broadcast (x : Value) (k n : Nat) (hns : x.isScalar = false) (L : List Scalar)
    (hl : lanes x.shape k x.elems = L.map fun a => [a]) :
    gatherAlong (some k) x (positionsValue (List.replicate n 0))
      = pure { shape := (assemble x.shape k [n] (L.map fun a => List.replicate n a)).1, ty := x.ty,
               elems := (assemble x.shape k [n] (L.map fun a => List.replicate n a)).2 } := by
  simp only [gatherAlong, needsAxis, hns, Bool.false_eq_true, ↓reduceIte, pure_bind, hl, List.mapM_map]
  rw [mapM_eq_pure_map _ (fun a => List.replicate n a) _ (fun a _ => by
    simp only [Function.comp_apply, List.length_singleton, positionsIn_zeros, pure_bind, List.map_replicate]
    rfl), pure_bind]
  simp [positionsValue, Value.vector]

/-- A vector read as a [1, c] matrix has one-element lanes down its columns. -/
theorem lanes_one_row (row : List Scalar) : lanes [1, row.length] 0 row = row.map fun a => [a] := by
  rw [lanes_cols]
  apply List.ext_getElem (by simp)
  intro t h1 h2
  simp only [List.length_map, List.length_range] at h1
  simp [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem h1]

/-- A vector read as an [r, 1] matrix has one-element lanes along its rows. -/
theorem lanes_one_col (col : List Scalar) : lanes [col.length, 1] 1 col = col.map fun a => [a] := by
  rw [lanes_rows]
  apply List.ext_getElem (by simp)
  intro t h1 h2
  simp only [List.length_map, List.length_range] at h1
  simp [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem h1]

/-- The row, repeated down r rows: element idx of the [r, c] result. -/
def rowsOf (r : Nat) (row : List Scalar) : List Scalar :=
  (List.range (r * row.length)).map fun idx => row.getD (idx % row.length) .absent

/-- The column, repeated across c columns. -/
def colsOf (c : Nat) (col : List Scalar) : List Scalar :=
  (List.range (col.length * c)).map fun idx => col.getD (idx / c) .absent

theorem broadcast_rows (ty : ElemTy) (r : Nat) (row : List Scalar) :
    gatherAlong (some 0) { shape := [1, row.length], ty, elems := row } (positionsValue (List.replicate r 0))
      = pure { shape := [r, row.length], ty, elems := rowsOf r row } := by
  rw [gatherAlong_broadcast { shape := [1, row.length], ty, elems := row } 0 r rfl row (lanes_one_row row), assemble_frame [1, row.length] [r, row.length] 0 rfl,
    assemble_cols]
  simp only [rowsOf]
  congr 2
  apply List.map_congr_left
  intro idx hidx
  have hidx := List.mem_range.mp hidx
  have hc : 0 < row.length := Nat.pos_of_ne_zero (by intro h; rw [h] at hidx; simp at hidx)
  have hq : idx / row.length < r := by rw [Nat.div_lt_iff_lt_mul hc]; exact hidx
  have hm : idx % row.length < row.length := Nat.mod_lt _ hc
  simp [List.getD_eq_getElem?_getD, hm, hq]

theorem broadcast_cols (ty : ElemTy) (c : Nat) (col : List Scalar) :
    gatherAlong (some 1) { shape := [col.length, 1], ty, elems := col } (positionsValue (List.replicate c 0))
      = pure { shape := [col.length, c], ty, elems := colsOf c col } := by
  rw [gatherAlong_broadcast { shape := [col.length, 1], ty, elems := col } 1 c rfl col (lanes_one_col col), assemble_frame [col.length, 1] [col.length, c] 1 rfl,
    assemble_rows]
  simp only [colsOf]
  congr 2
  apply List.map_congr_left
  intro idx hidx
  have hidx := List.mem_range.mp hidx
  have hc : 0 < c := Nat.pos_of_ne_zero (by intro h; rw [h] at hidx; simp at hidx)
  have hq : idx / c < col.length := by rw [Nat.div_lt_iff_lt_mul hc]; exact hidx
  have hm : idx % c < c := Nat.mod_lt _ hc
  simp [List.getD_eq_getElem?_getD, hm, hq]

/-- D53.1: aligning a vector to a matrix from the right (ㅏ) reads it as the
matrix's last axis, and repeats it down the rows. -/
theorem align_rows (pol : Policy) (hpol : pol ≠ .interpolate) (ty₁ ty₂ : ElemTy) (r : Nat) (es row : List Scalar) :
    align .trailing pol { shape := [r, row.length], ty := ty₁, elems := es } (Value.vector ty₂ row)
      = pure ({ shape := [r, row.length], ty := ty₁, elems := es },
          { shape := [r, row.length], ty := ty₂, elems := rowsOf r row }) := by
  have hpi : (pol == .interpolate) = false := by cases pol <;> simp_all <;> rfl
  unfold align
  simp only [hpi, Bool.false_eq_true, ↓reduceIte, pure_bind]
  have htl : (Vowel.trailing == Vowel.leading) = false := by decide
  simp [withRank, Value.rank, Value.vector, Std.Legacy.Range.forIn_eq_forIn_range', Std.Legacy.Range.size, htl,
    List.range'_succ, broadcast_rows]

/-- D53.1: aligning a vector to a matrix from the left (ㅓ) reads it as the
matrix's first axis, and repeats it across the columns. -/
theorem align_cols (pol : Policy) (hpol : pol ≠ .interpolate) (ty₁ ty₂ : ElemTy) (c : Nat) (es col : List Scalar) :
    align .leading pol { shape := [col.length, c], ty := ty₁, elems := es } (Value.vector ty₂ col)
      = pure ({ shape := [col.length, c], ty := ty₁, elems := es },
          { shape := [col.length, c], ty := ty₂, elems := colsOf c col }) := by
  have hpi : (pol == .interpolate) = false := by cases pol <;> simp_all <;> rfl
  unfold align
  simp only [hpi, Bool.false_eq_true, ↓reduceIte, pure_bind]
  have hll : (Vowel.leading == Vowel.leading) = true := by decide
  simp [withRank, Value.rank, Value.vector, Std.Legacy.Range.forIn_eq_forIn_range', Std.Legacy.Range.size, hll,
    List.range'_succ, broadcast_cols]

theorem zipWith_getD (p : Prim) (l₁ l₂ : List Scalar) (i : Nat) (h₁ : i < l₁.length) (h₂ : i < l₂.length) :
    (List.zipWith (cellOp p) l₁ l₂).getD i .absent = cellOp p (l₁.getD i .absent) (l₂.getD i .absent) := by
  simp [List.getD_eq_getElem?_getD, List.getElem?_zipWith, List.getElem?_eq_getElem h₁, List.getElem?_eq_getElem h₂]

theorem zipWith_range (p : Prim) (es : List Scalar) (n : Nat) (hn : es.length = n) (g : Nat → Scalar) :
    List.zipWith (cellOp p) es ((List.range n).map g) = (List.range n).map fun i => cellOp p (es.getD i .absent) (g i) := by
  apply List.ext_getElem (by simp [hn])
  intro i h1 h2
  have hi : i < n := by simpa using h2
  simp [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem (show i < es.length by omega)]

theorem lane_cells (s : List Nat) (k : Nat) (es : List Scalar) (h : ∀ x ∈ es, IntCell x) :
    ∀ l ∈ lanes s k es, ∀ x ∈ l, IntCell x := by
  intro l hl x hx
  rw [lanes_eq] at hl
  obtain ⟨t, -, rfl⟩ := List.mem_map.mp hl
  obtain ⟨i, -, rfl⟩ := List.mem_map.mp hx
  exact getD_cell es h _

/-- What the operand `{x p row}` gives one lane: the lane and the row, cell by
cell. -/
theorem prim_lane {p : Prim} (hp : IntArith p) (l w : List Scalar) (hlw : l.length = w.length)
    (hl : ∀ s ∈ l, IntCell s) (hw : ∀ s ∈ w, IntCell s) :
    (Op.ofPrim p).dyadD (.arr (Value.vector .int l)) (.arr (Value.vector .int w))
      = pure (.arr { shape := [l.length], ty := .int, elems := List.zipWith (cellOp p) l w }) := by
  simp only [Op.ofPrim, Datum.asArray, pure_bind]
  rw [pointwise_cells hp _ _ (by simp [Value.vector, hlw]) (vector_cells l hl) (vector_cells w hw)]
  rfl

/-- D53.1: aligning from the right is a map over rows (`+박 m row = {x + row}가 m`):
lifting a primitive between an r × c Int matrix and a length-c Int vector is
mapping the operand `{x p row}` over the matrix's rows, for any F that gives
each row what `x p row` gives it. The map is `eachUnit .rows`, the term of 가
with an operand (`Garo/Family/Map.lean`). -/
theorem lift_rows_is_map {p : Prim} (hp : IntArith p) (pol : Policy) (hpol : pol ≠ .interpolate) (r : Nat) (hr : 0 < r)
    (es row : List Scalar) (hes : es.length = r * row.length) (hesc : ∀ s ∈ es, IntCell s) (hrowc : ∀ s ∈ row, IntCell s)
    (F : Datum → Option Scalar → R Datum)
    (hF : ∀ l ∈ lanes [r, row.length] 1 es,
      F (.arr (Value.vector .int l)) none = (Op.ofPrim p).dyadD (.arr (Value.vector .int l)) (.arr (Value.vector .int row)))
    (e : Nat → ElemTy → R (Option (List Nat × ElemTy))) (kl : Option Bool) (ee : ElemTy → R (Option (List Nat × ElemTy))) :
    pairUnits (.aligned .trailing pol) (.arr { shape := [r, row.length], ty := .int, elems := es })
        (.arr (Value.vector .int row)) (Op.ofPrim p).dyadD
      = eachUnit .rows (.arr { shape := [r, row.length], ty := .int, elems := es }) F e kl ee := by
  have hlen : ∀ l ∈ lanes [r, row.length] 1 es, l.length = row.length := fun l hl => by
    simpa using lanes_lane_length [r, row.length] 1 es l hl
  have hlc := lane_cells [r, row.length] 1 es hesc
  rw [lift_is_align_then_pointwise hp .trailing pol _ _ _ _ (align_rows pol hpol .int .int r es row) rfl
    ⟨rfl, hesc⟩ ⟨rfl, fun s hs => by obtain ⟨i, -, rfl⟩ := List.mem_map.mp hs; exact getD_cell row hrowc _⟩,
    each_rows_arr]
  rw [each_lanes (c := [row.length]) (τ := .int) .trailing _ 1 rfl (by simp)
    (by rw [lanes_rows]; simp; omega) F (fun l => { shape := [l.length], ty := .int, elems := List.zipWith (cellOp p) l row })
    (fun l hl => by rw [hF l hl]; exact prim_lane hp l row (hlen l hl) (hlc l hl) hrowc)
    (fun l hl => ⟨by simp [hlen l hl], rfl, by simp [prodNat, hlen l hl],
      fun s hs => by simpa [IntCell] using zipWith_cells p l row s hs⟩)]
  simp only [Op.ofPrim, Datum.asArray, pure_bind]
  rw [pointwise_cells hp { shape := [r, row.length], ty := .int, elems := es }
    { shape := [r, row.length], ty := .int, elems := rowsOf r row } rfl ⟨rfl, hesc⟩ ⟨rfl, fun s hs => by
    obtain ⟨i, -, rfl⟩ := List.mem_map.mp hs; exact getD_cell row hrowc _⟩, assemble_rows]
  simp only [rowsOf]
  rw [zipWith_range p es _ hes, pure_bind, lanes_rows]
  congr 3
  apply List.map_congr_left
  intro idx hidx
  have hidx := List.mem_range.mp hidx
  have hc : 0 < row.length := Nat.pos_of_ne_zero (by intro h; rw [h] at hidx; simp at hidx)
  have hq : idx / row.length < r := by rw [Nat.div_lt_iff_lt_mul hc]; exact hidx
  have hm : idx % row.length < row.length := Nat.mod_lt _ hc
  have hrow : ((List.map (fun l => List.zipWith (cellOp p) l row)
      (List.map (fun t => List.map (fun i => es.getD (t * row.length + i) Scalar.absent) (List.range row.length))
        (List.range r))).getD (idx / row.length) [])
      = List.zipWith (cellOp p) ((List.range row.length).map fun i => es.getD (idx / row.length * row.length + i) .absent)
          row := by
    simp [List.getD_eq_getElem?_getD, List.getElem?_range hq]
  rw [hrow, zipWith_getD p _ _ _ (by simpa using hm) hm]
  simp [List.getD_eq_getElem?_getD, List.getElem?_range hm, Nat.div_add_mod']

/-- D53.1: aligning from the left is a map over columns (`+벅 m col = {x + col}거 m`):
lifting a primitive between an r × c Int matrix and a length-r Int vector is
mapping the operand `{x p col}` over the matrix's columns, for any F that
gives each column what `x p col` gives it. The map is `eachUnit (.lanes ㅓ)`,
the term of 거 with an operand (`Garo/Family/Map.lean`). -/
theorem lift_cols_is_map {p : Prim} (hp : IntArith p) (pol : Policy) (hpol : pol ≠ .interpolate) (c : Nat) (hc : 0 < c)
    (es col : List Scalar) (hes : es.length = col.length * c) (hesc : ∀ s ∈ es, IntCell s) (hcolc : ∀ s ∈ col, IntCell s)
    (F : Datum → Option Scalar → R Datum)
    (hF : ∀ l ∈ lanes [col.length, c] 0 es,
      F (.arr (Value.vector .int l)) none = (Op.ofPrim p).dyadD (.arr (Value.vector .int l)) (.arr (Value.vector .int col)))
    (e : Nat → ElemTy → R (Option (List Nat × ElemTy))) (kl : Option Bool) (ee : ElemTy → R (Option (List Nat × ElemTy))) :
    pairUnits (.aligned .leading pol) (.arr { shape := [col.length, c], ty := .int, elems := es })
        (.arr (Value.vector .int col)) (Op.ofPrim p).dyadD
      = eachUnit (.lanes .leading) (.arr { shape := [col.length, c], ty := .int, elems := es }) F e kl ee := by
  have hlen : ∀ l ∈ lanes [col.length, c] 0 es, l.length = col.length := fun l hl => by
    simpa using lanes_lane_length [col.length, c] 0 es l hl
  have hlc := lane_cells [col.length, c] 0 es hesc
  rw [lift_is_align_then_pointwise hp .leading pol _ _ _ _ (align_cols pol hpol .int .int c es col) rfl
    ⟨rfl, hesc⟩ ⟨rfl, fun s hs => by obtain ⟨i, -, rfl⟩ := List.mem_map.mp hs; exact getD_cell col hcolc _⟩]
  rw [each_lanes (c := [col.length]) (τ := .int) .leading _ 0 rfl (by simp)
    (by rw [lanes_cols]; simp; omega) F (fun l => { shape := [l.length], ty := .int, elems := List.zipWith (cellOp p) l col })
    (fun l hl => by rw [hF l hl]; exact prim_lane hp l col (hlen l hl) (hlc l hl) hcolc)
    (fun l hl => ⟨by simp [hlen l hl], rfl, by simp [prodNat, hlen l hl],
      fun s hs => by simpa [IntCell] using zipWith_cells p l col s hs⟩)]
  simp only [Op.ofPrim, Datum.asArray, pure_bind]
  rw [pointwise_cells hp { shape := [col.length, c], ty := .int, elems := es }
    { shape := [col.length, c], ty := .int, elems := colsOf c col } rfl ⟨rfl, hesc⟩ ⟨rfl, fun s hs => by
    obtain ⟨i, -, rfl⟩ := List.mem_map.mp hs; exact getD_cell col hcolc _⟩, assemble_cols]
  simp only [colsOf]
  rw [zipWith_range p es _ hes, pure_bind, lanes_cols]
  congr 3
  apply List.map_congr_left
  intro idx hidx
  have hidx := List.mem_range.mp hidx
  have hq : idx / c < col.length := by rw [Nat.div_lt_iff_lt_mul hc]; exact hidx
  have hm : idx % c < c := Nat.mod_lt _ hc
  have hcol : ((List.map (fun l => List.zipWith (cellOp p) l col)
      (List.map (fun t => List.map (fun i => es.getD (i * c + t) Scalar.absent) (List.range col.length))
        (List.range c))).getD (idx % c) [])
      = List.zipWith (cellOp p) ((List.range col.length).map fun i => es.getD (i * c + idx % c) .absent) col := by
    simp [List.getD_eq_getElem?_getD, List.getElem?_range hm]
  rw [hcol, zipWith_getD p _ _ _ (by simpa using hq) hq]
  simp [List.getD_eq_getElem?_getD, List.getElem?_range hq, Nat.div_add_mod']

/-! ### The inner product (D54) -/

/-- What the term `.agg (.final .additive) .all src` makes of the array its
source gave, with no function operand: the evaluator's `.agg` branch, where
the final ㄷ resolves to the sum (`Agg.ofQuality`) and a sum keeps its type. -/
def sumAll (x : Value) : R Datum := do
  if x.typed then aggTypeCheck .sum x.ty
  pure (.arr (Value.mk' [] (Agg.sum.outTy x.ty) [← aggregate .sum x.ty x.elems]))

/-- 둗's pair function, its term `.agg (.final .additive) .all (.pointwise .mul .unit .other)`
on a pair of units: the units multiplied pointwise, then summed. -/
def dotBody (x y : Datum) : R Datum := do
  sumAll (← pointwise .mul (← x.asArray "×") (← y.asArray "×"))

/-- 닫's lane function, its term `.agg (.final .additive) .all .unit` on a unit. -/
def sumBody (d : Datum) (_ : Option Scalar) : R Datum := do
  sumAll (← d.asArray "this syllable")

theorem ints_cells (l : List Int) : ∀ s ∈ ints l, IntCell s := by
  intro s hs
  obtain ⟨a, -, rfl⟩ := List.mem_map.mp hs
  exact intCell_int a

theorem zipWith_ints (p : Prim) (as bs : List Int) :
    List.zipWith (cellOp p) (ints as) (ints bs) = ints (List.zipWith (intOp p) as bs) := by
  induction as generalizing bs with
  | nil => rfl
  | cons a as ih => cases bs with
    | nil => rfl
    | cons b bs => simp only [ints, List.map_cons, List.zipWith_cons_cons] at ih ⊢; rw [ih]; rfl

/-- p on two Int vectors of one length, in Lean's arithmetic. -/
theorem pointwise_ints {p : Prim} (hp : IntArith p) (as bs : List Int) (hlen : as.length = bs.length) :
    pointwise p (Value.vector .int (ints as)) (Value.vector .int (ints bs))
      = pure (Value.vector .int (ints (List.zipWith (intOp p) as bs))) := by
  rw [pointwise_cells hp _ _ (by simp [Value.vector, ints, hlen]) (vector_cells _ (ints_cells as))
    (vector_cells _ (ints_cells bs))]
  simp only [Value.vector, zipWith_ints]
  simp [ints, hlen]

/-- The sum of an Int vector, as 닫 gives it: one Int. -/
theorem sumAll_ints (l : List Int) : sumAll (Value.vector .int (ints l)) = pure (.arr (Value.scalar (.int l.sum))) := by
  simp only [sumAll, Value.vector]
  rw [reduce_sum]
  cases l <;> rfl

/-- D54: the inner product of two Int vectors is the sum of their products
(`둗 a b = 닫 (a × b)`): 둗's pairs (`pairUnits .lanes`, each lane of a with
each lane of b) on vectors are one pair, and both sides are the one Int. -/
theorem inner_is_sum_of_products (as bs : List Int) (hlen : as.length = bs.length)
    (e : Nat → ElemTy → R (Option (List Nat × ElemTy))) (kl : Option Bool) (ee : ElemTy → R (Option (List Nat × ElemTy))) :
    pairUnits .lanes (.arr (Value.vector .int (ints as))) (.arr (Value.vector .int (ints bs))) dotBody
      = (pointwise .mul (Value.vector .int (ints as)) (Value.vector .int (ints bs)) >>= fun v =>
          eachUnit (.lanes .whole) (.arr v) sumBody e kl ee)
      ∧ pairUnits .lanes (.arr (Value.vector .int (ints as))) (.arr (Value.vector .int (ints bs))) dotBody
      = pure (.arr (Value.scalar (.int (List.zipWith (· * ·) as bs).sum))) := by
  have hd : dotBody (.arr (Value.vector .int (ints as))) (.arr (Value.vector .int (ints bs)))
      = pure (.arr (cellValue (.int (List.zipWith (· * ·) as bs).sum))) := by
    simp only [dotBody, Datum.asArray, pure_bind]
    rw [pointwise_ints (Or.inr (Or.inr (Or.inl rfl))) as bs hlen, pure_bind, sumAll_ints]
    rfl
  have hlen' : (ints as).length = (ints bs).length := by simp [ints, hlen]
  have hpu : pairUnits .lanes (.arr (Value.vector .int (ints as))) (.arr (Value.vector .int (ints bs))) dotBody
      = pure (.arr (Value.scalar (.int (List.zipWith (· * ·) as bs).sum))) := by
    simp only [pairUnits, Datum.asArray, pure_bind, needsAxis, Value.isScalar, Value.vector, Value.rank,
      List.length_singleton, Nat.sub_self, List.isEmpty_cons, Bool.false_eq_true, ↓reduceIte, List.getLast?_singleton,
      Option.getD_some, List.headD_cons, lanes_vector, List.flatMapM_cons, List.flatMapM_nil, List.mapM_cons,
      List.mapM_nil]
    simp only [hlen', beq_self_eq_true, ↓reduceIte]
    simp only [Value.vector] at hd
    rw [hlen'] at hd
    rw [hd]
    simp only [pure_bind, List.append_nil, List.dropLast_singleton, List.drop_one, List.tail_cons, Option.getD_none]
    rw [show [cellValue (.int (List.zipWith (· * ·) as bs).sum)] = [Scalar.int (List.zipWith (· * ·) as bs).sum].map cellValue
      from rfl, stack_cells [] .int rfl _ (fun s hs => by simp at hs; subst hs; exact intCell_int _)]
    rfl
  refine ⟨?_, hpu⟩
  rw [hpu, pointwise_ints (Or.inr (Or.inr (Or.inl rfl))) as bs hlen, pure_bind, eachUnit.eq_def]
  simp only [Datum.asArray, pure_bind, laneAxis, sumBody]
  rw [show Value.vector (Value.vector ElemTy.int (ints (List.zipWith (intOp Prim.mul) as bs))).ty
      (Value.vector ElemTy.int (ints (List.zipWith (intOp Prim.mul) as bs))).elems
      = Value.vector .int (ints (List.zipWith (intOp Prim.mul) as bs)) from rfl, sumAll_ints]
  have hne : ((Value.scalar (.int (List.zipWith (intOp Prim.mul) as bs).sum)).shape
      == [(Value.vector ElemTy.int (ints (List.zipWith (intOp Prim.mul) as bs))).elems.length]) = false := rfl
  simp only [pure_bind, hne, Bool.false_eq_true, ↓reduceIte]
  rfl

/-- Column j of the c × c identity, as Ints. -/
def unitInts (c j : Nat) : List Int := (List.range c).map fun i => if i = j then 1 else 0

/-- The c × c identity's elements, row-major (`identity`, 틈). -/
def identityElems (c : Nat) : List Scalar :=
  (List.range (c * c)).map fun i => .int (if i / c == i % c then 1 else 0)

theorem identity_eq (c : Nat) :
    identity (Value.scalar (.int c)) = pure { shape := [c, c], ty := .int, elems := identityElems c } := by
  simp only [identity, Value.scalar, Value.isScalar, List.isEmpty_nil, ↓reduceIte, Value.first, List.headD_cons]
  rw [countOf_nat]
  rfl

/-- The identity's columns are the unit vectors. -/
theorem identity_cols (c : Nat) : lanes [c, c] 0 (identityElems c) = (List.range c).map fun j => ints (unitInts c j) := by
  rw [lanes_cols]
  apply List.map_congr_left
  intro j hj
  have hj := List.mem_range.mp hj
  simp only [unitInts, ints, List.map_map]
  apply List.map_congr_left
  intro i hi
  have hi := List.mem_range.mp hi
  have hlt : i * c + j < c * c := by
    have := Nat.mul_le_mul_right c (show i + 1 ≤ c by omega)
    rw [Nat.succ_mul] at this; omega
  have hd : (i * c + j) / c = i := by
    rw [Nat.mul_comm, Nat.mul_add_div (by omega), Nat.div_eq_of_lt hj, Nat.add_zero]
  have hm : (i * c + j) % c = j := by
    rw [Nat.mul_comm, Nat.mul_add_mod, Nat.mod_eq_of_lt hj]
  simp [identityElems, List.getD_eq_getElem?_getD, List.getElem?_range hlt, hd, hm]

/-- A lane's dot product with unit vector j is its element j. -/
theorem dot_unit (f : Nat → Int) (c j : Nat) (hj : j < c) :
    (List.zipWith (· * ·) ((List.range c).map f) (unitInts c j)).sum = f j := by
  have h : ∀ n, (List.zipWith (· * ·) ((List.range n).map f) (unitInts n j)).sum = if j < n then f j else 0 := by
    intro n
    induction n with
    | zero => simp [unitInts]
    | succ n ih =>
      simp only [unitInts] at ih ⊢
      rw [List.range_succ, List.map_append, List.map_append, List.zipWith_append (by simp), List.sum_append, ih]
      by_cases hjn : j < n
      · simp [hjn, show j < n + 1 by omega, show n ≠ j by omega]
      · by_cases hje : j = n
        · subst hje; simp
        · simp [hjn, show ¬ j < n + 1 by omega, show n ≠ j by omega]
  rw [h c]
  simp [hj]

theorem flatMapM_map_pure {α β γ : Type} (f : β → R (List γ)) (h : α → β) (g : α → List γ) (l : List α)
    (H : ∀ a ∈ l, f (h a) = pure (g a)) : (l.map h).flatMapM f = pure (l.flatMap g) := by
  induction l with
  | nil => rfl
  | cons a l ih =>
    rw [List.map_cons, List.flatMapM_cons, H a List.mem_cons_self, pure_bind, ih (fun b hb => H b (List.mem_cons_of_mem _ hb)),
      pure_bind, List.flatMap_cons]

/-- The Ints of row t of an r × c matrix. -/
def rowInts (c : Nat) (ms : List Int) (t : Nat) : List Int := (List.range c).map fun i => ms.getD (t * c + i) 0

theorem matrix_rows (r c : Nat) (ms : List Int) (hms : ms.length = r * c) :
    lanes [r, c] 1 (ints ms) = (List.range r).map fun t => ints (rowInts c ms t) := by
  rw [lanes_rows]
  apply List.map_congr_left
  intro t ht
  have ht := List.mem_range.mp ht
  simp only [rowInts, ints, List.map_map]
  apply List.map_congr_left
  intro i hi
  have hi := List.mem_range.mp hi
  have hlt : t * c + i < ms.length := by
    have := Nat.mul_le_mul_right c (show t + 1 ≤ r by omega)
    rw [Nat.succ_mul] at this; omega
  simp [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem hlt]

/-- D54: the inner product of an r × c Int matrix with the c × c identity is
the matrix (`둗 m (틈 c) = m`). The kernels run in the order the terms call
them: 틈's `identity`, then 둗's pairs, each row of m with each column of the
identity, through 둗's pair function. -/
theorem inner_identity (r c : Nat) (ms : List Int) (hms : ms.length = r * c) :
    (identity (Value.scalar (.int c)) >>= fun I =>
        pairUnits .lanes (.arr { shape := [r, c], ty := .int, elems := ints ms }) (.arr I) dotBody)
      = pure (.arr { shape := [r, c], ty := .int, elems := ints ms }) := by
  rw [identity_eq, pure_bind]
  simp only [pairUnits, Datum.asArray, pure_bind, needsAxis, Value.isScalar, Value.rank, List.isEmpty_cons,
    Bool.false_eq_true, ↓reduceIte, List.length_cons, List.length_nil]
  have hk : ([r, c].getLast?.getD 0 == [c, c].headD 0) = true := by simp
  have hrow : ∀ t ∈ List.range r,
      ((List.range c).map fun j => ints (unitInts c j)).mapM (fun col => do
          (← dotBody (.arr (Value.vector .int (ints (rowInts c ms t)))) (.arr (Value.vector .int col))).asArray
            "a pair's result")
        = pure ((List.range c).map fun j => cellValue (.int (ms.getD (t * c + j) 0))) := by
    intro t _
    rw [List.mapM_map]
    apply mapM_eq_pure_map
    intro j hj
    have hj := List.mem_range.mp hj
    simp only [Function.comp_apply, dotBody, Datum.asArray, pure_bind]
    rw [pointwise_ints (Or.inr (Or.inr (Or.inl rfl))) _ _ (by simp [rowInts, unitInts]), pure_bind, sumAll_ints]
    simp only [pure_bind, show intOp .mul = (· * ·) from rfl, rowInts, dot_unit _ c j hj]
    rfl
  simp only [hk, ↓reduceIte, show 0 + 1 + 1 - 1 = 1 from rfl, matrix_rows r c ms hms, identity_cols]
  rw [flatMapM_map_pure _ _ _ _ hrow, pure_bind]
  have hflat : ((List.range r).flatMap fun t => (List.range c).map fun j => cellValue (.int (ms.getD (t * c + j) 0)))
      = (ints ms).map cellValue := by
    rw [flatMap_range_map r c (fun t j => cellValue (.int (ms.getD (t * c + j) 0)))]
    apply List.ext_getElem (by simp [ints, hms])
    intro idx h1 h2
    have hidx : idx < ms.length := by simpa [ints] using h2
    simp [ints, Nat.div_add_mod', List.getD_eq_getElem?_getD, List.getElem?_eq_getElem hidx]
  rw [hflat, Option.getD_none, stack_cells _ _ rfl _ (ints_cells ms)]
  rfl

/-! ### The hypotheses can be met

The laws' own examples, as the checks in `Garo/Laws.lean` build them. -/

private def v123 : Value := Value.vector .int (ints [1, 2, 3])
private def v456 : Value := Value.vector .int (ints [4, 5, 6])

example : pairUnits .zip (.arr v123) (.arr v456) (Op.ofPrim .max).dyadD = (Op.ofPrim .max).dyadD (.arr v123) (.arr v456) :=
  zip_is_pointwise (Or.inr (Or.inr (Or.inr (Or.inl rfl)))) _ _ rfl (vector_cells _ (ints_cells _))
    (vector_cells _ (ints_cells _))

example : pairUnits (.aligned .trailing .strict) (.arr v123) (.arr v456) (Op.ofPrim .add).dyadD
    = (Op.ofPrim .add).dyadD (.arr v123) (.arr v456) :=
  lift_same_is_pointwise (Or.inl rfl) .trailing .strict (by intro h; cases h) _ _ rfl (vector_cells _ (ints_cells _))
    (vector_cells _ (ints_cells _))

example : pairUnits (.aligned .trailing .extend) (.arr (Value.vector .int (ints [3, 4, 5]))) (.arr (Value.vector .int (ints [1, 2])))
      (fun x y => (Op.ofPrim .add).dyadD y x)
    = pairUnits (.aligned .trailing .extend) (.arr (Value.vector .int (ints [1, 2])))
      (.arr (Value.vector .int (ints [3, 4, 5]))) (Op.ofPrim .add).dyadD :=
  flip_lift .trailing .extend (Or.inl rfl) .int _ _ _

example (e : Nat → ElemTy → R (Option (List Nat × ElemTy))) (kl : Option Bool) (ee : ElemTy → R (Option (List Nat × ElemTy))) :
    pairUnits (.aligned .trailing .extend) (.arr { shape := [2, 2], ty := .int, elems := ints [1, 2, 3, 4] })
        (.arr (Value.vector .int (ints [10, 20]))) (Op.ofPrim .add).dyadD
      = eachUnit .rows (.arr { shape := [2, 2], ty := .int, elems := ints [1, 2, 3, 4] })
          (fun d _ => (Op.ofPrim .add).dyadD d (.arr (Value.vector .int (ints [10, 20])))) e kl ee :=
  lift_rows_is_map (Or.inl rfl) .extend (by intro h; cases h) 2 (by decide) (ints [1, 2, 3, 4]) (ints [10, 20]) rfl
    (ints_cells _) (ints_cells _) _ (fun _ _ => rfl) e kl ee

example (e : Nat → ElemTy → R (Option (List Nat × ElemTy))) (kl : Option Bool) (ee : ElemTy → R (Option (List Nat × ElemTy))) :
    pairUnits (.aligned .leading .extend) (.arr { shape := [2, 2], ty := .int, elems := ints [1, 2, 3, 4] })
        (.arr (Value.vector .int (ints [10, 20]))) (Op.ofPrim .add).dyadD
      = eachUnit (.lanes .leading) (.arr { shape := [2, 2], ty := .int, elems := ints [1, 2, 3, 4] })
          (fun d _ => (Op.ofPrim .add).dyadD d (.arr (Value.vector .int (ints [10, 20])))) e kl ee :=
  lift_cols_is_map (Or.inl rfl) .extend (by intro h; cases h) 2 (by decide) (ints [1, 2, 3, 4]) (ints [10, 20]) rfl
    (ints_cells _) (ints_cells _) _ (fun _ _ => rfl) e kl ee

example : (identity (Value.scalar (.int 3)) >>= fun I =>
      pairUnits .lanes (.arr { shape := [2, 3], ty := .int, elems := ints [1, 2, 3, 4, 5, 6] }) (.arr I) dotBody)
    = pure (.arr { shape := [2, 3], ty := .int, elems := ints [1, 2, 3, 4, 5, 6] }) :=
  inner_identity 2 3 _ rfl


/-! ### Interpolation on equal shapes (D107)

Interpolation is the one policy `lift_same_is_pointwise` leaves out, because
it works in Floats whatever the lengths: `align` makes both sides Floats
first (D64), so the element type never depends on the lengths. On equal
shapes nothing is resampled, so the lift is the zip of the two Float
conversions: `+방 [1, 2] [3, 4]` is `+구 [1.0, 2.0] [3.0, 4.0]`, `[4.0, 6.0]`. -/

theorem coerceTo_shape (t : ElemTy) (x : Value) : (x.coerceTo t).shape = x.shape := by
  unfold Value.coerceTo; split
  · rfl
  · split <;> rfl

theorem coerceTo_rank (t : ElemTy) (x : Value) : (x.coerceTo t).rank = x.rank := by
  simp [Value.rank, coerceTo_shape]

theorem align_interpolate_same (v : Vowel) (x y : Value) (hs : x.shape = y.shape)
    (hx : x.typed = false ∨ x.ty = .int ∨ x.ty = .float)
    (hy : y.typed = false ∨ y.ty = .int ∨ y.ty = .float) :
    align v .interpolate x y = pure (x.coerceTo .float, y.coerceTo .float) := by
  have hchk : ∀ z : Value, (z.typed = false ∨ z.ty = .int ∨ z.ty = .float) →
      (z.typed && !(z.ty == .int || z.ty == .float)) = false := by
    intro z hz; rcases hz with h | h | h <;> rw [h] <;> cases z.typed <;> rfl
  have hs' : (x.coerceTo .float).shape = (y.coerceTo .float).shape := by simp [coerceTo_shape, hs]
  have hr : max (x.coerceTo .float).rank (y.coerceTo .float).rank = (x.coerceTo .float).rank := by
    simp [Value.rank, hs']
  have hry : (y.coerceTo .float).rank = (x.coerceTo .float).rank := by simp [Value.rank, hs']
  have hpi : (Policy.interpolate == Policy.interpolate) = true := rfl
  unfold align
  simp only [hpi, ↓reduceIte, List.forIn_cons, List.forIn_nil, hchk x hx, hchk y hy,
    Bool.false_eq_true, pure_bind, hr]
  rw [withRank_same, ← hry, withRank_same, hry]
  simp only [Std.Legacy.Range.forIn_eq_forIn_range']
  rw [forIn_yield_same _ (x.coerceTo .float, y.coerceTo .float) _
    (fun k _ => by simp only [getD_replicate_false]; simp [hs'])]
  rfl

/-- D107: on equal shapes an interpolating lift is the zip of the two Float
conversions, for any function: `F방 a b = F구 (a as Floats) (b as Floats)`. -/
theorem lift_interpolate_same (v : Vowel) (x y : Value) (hs : x.shape = y.shape)
    (hx : x.typed = false ∨ x.ty = .int ∨ x.ty = .float)
    (hy : y.typed = false ∨ y.ty = .int ∨ y.ty = .float) (f : Datum → Datum → R Datum) :
    pairUnits (.aligned v .interpolate) (.arr x) (.arr y) f
      = pairUnits .zip (.arr (x.coerceTo .float)) (.arr (y.coerceTo .float)) f := by
  have hs' : (x.coerceTo .float).shape = (y.coerceTo .float).shape := by simp [coerceTo_shape, hs]
  rw [pairUnits_aligned v .interpolate x y _ _ (align_interpolate_same v x y hs hx hy) hs' f,
    pairUnits_zip _ _ hs' f]

end Garo.Proofs.Lift
