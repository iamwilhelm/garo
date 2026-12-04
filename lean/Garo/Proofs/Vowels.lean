import Garo.Proofs.Reshape
import Garo.Proofs.Shape
import Garo.Proofs.UnitFusion

/-
The vowel duality laws, which `garo laws` spot-checks (`Garo/Laws.lean`): a
syllable's vowel names the axis it works along, ㅏ the last (a matrix's rows
are its lanes), ㅓ the first (its columns), ㅡ the flat run. On a matrix m,
ㅓ on m is ㅏ on its transpose mᵀ, transposed back when the result keeps the
axis. The theorems are about the kernels in the order the terms call them
(`each` is `eachUnit`, a gather is `gatherAlong`, 맛 is `reshapeAxes`, which
is `permute m [1, 0]` on a matrix); `eval` is a `partial def`, so the terms
are read from `Garo/Family/*.lean`, not proved.

The shared lemma, for an r × c matrix m and mᵀ = `permute m [1, 0]`:

- `transpose2`: mᵀ has shape [c, r] and the elements `tr r c`, entry (i, j)
  being m's entry (j, i) (`tr_getD`).
- `lanes_transpose_leading`, `lanes_transpose_trailing`: the lanes of m along
  its first axis (its columns) are the lanes of mᵀ along its last (its rows),
  in order, and the other way round.
- `assemble_tr_scalar`, `assemble_tr_lead`, `assemble_tr_trail`: `assemble`
  commutes with the transpose. A scalar per lane lands in the same place
  along either axis; a lane per lane lands transposed.
- `each_leading_scalar`, `each_leading_lane`, and `gather_leading_vec`,
  `gather_leading_scalar`, `gather_trailing_vec`, `gather_trailing_scalar`:
  the same for `each` on lanes and for gathers along an axis.

The laws:

- §3.2/D39 ㅓ on m = ㅏ on mᵀ, in both families (Laws ~241):
  `reduce_leading_is_trailing_of_transpose` (덛 m = 닫 (맛 m)) and
  `lanes_leading_is_transposed_trailing` (럳 m = 맛 (랃 (맛 m))).
- Map with a reduce per unit is that reduce (~274): `map_rows_of_reduce`
  (`{닫 x}가 = 닫`), `map_of_reduce_lanes` at ㅓ (`{닫 x}거 = 덛`), and
  `map_whole_is_operand` (`{닫 x}그 m` is the operand on m, so `닫 m`).
- D39 a pointwise map final with a scalar parameter means the same at every
  vowel (~281): `pointwise_every_vowel`, and `pointwise_every_vowel_int` for
  긱 긴 긷 길 on an Int matrix. A vector parameter pairs with each lane along
  its own axis, so 갇 and 걷 then differ; the duality still holds
  (`VowelParam.lean`, D106).
- Selecting columns is selecting rows of the transpose (~330): `select_columns`
  (너 and 넢: `너 P m = (나 P mᵀ)ᵀ`) and `first_columns` (`넘 n m = (남 n mᵀ)ᵀ`).
- Sorting or reversing columns is doing it to the rows of the transpose (~351):
  `lanes_leading_is_transposed_trailing` with F the per-lane sort or reverse
  (`each_leading_lane` states it with mᵀ written out, as Laws does).
- D49 `담 (믇 m) = 듬 m` (~357, the count part): `reduce_flat_is_reduce_whole`,
  for every reduce whose result has a type (D108: ㅏ stacks it, which types
  it, and ㅡ hands it back as it is).
- D49.4 맛 is transposition (~364): `transpose_is_transposition`.
- A shape change on the leading axis is the same change on the transpose's
  last axis (~376): `pad_leading` (먹), `trim_leading` (먼), `tile_leading` (멈),
  from `shape_leading_is_transposed_trailing`.
- `암 n m = 엄 n (맛 m)` (~389): `pick_trailing_is_pick_leading_of_transpose`.
- `헏 w m = 맛 (핟 w (맛 m))` (~420): `lanes_leading_is_transposed_trailing` with F
  the per-lane window.

NOTE: the conditions are part of the result.

- **Matrices**: rank 2, shape [r, c]. 맛 swaps the two axes on every vowel
  there (`transpose_matrix`). The lanes and gather lemmas need nothing else:
  `lanes` and `assemble` read past the end as absent on both sides alike.
  The pointwise law also needs a well-formed matrix (r × c elements), since
  there a lane's elements must be the matrix's.
- **At least one lane** (0 < c for the columns, 0 < r for the rows), as in
  `Garo.Proofs.UnitFusion`: with none, the cell comes from the term, not F.
- **Per-lane functions** (a reduce, scan, sort, window or criterion) enter as
  hypotheses on what they return, as in `Garo.Proofs.Fusion`: F does not fail
  and gives every lane a value of one shape (a scalar, or a vector of one
  length n) and one element type. Both sides hand F the same lanes in the same
  order (`lanes_transpose_leading`), so F's results are the same list; only
  where `assemble` puts them differs. The operand of `{닫 x}가` is a G that
  runs the reduce's `each` on the lane as a vector.
- **Pointwise finals** run `pointwise p unit q` (`pointwiseUnit`, the evaluator's
  branch for that term) with a scalar q: the primitive does not fail on the
  matrix's elements and gives absent or one type, which holds for max, min,
  + and × on Ints (`pointwise_every_vowel_int`). q has a type, and the matrix
  has one or reads as q's (D108). ㅡ hands the matrix itself to `pointwise`,
  where a side with no type takes the other's: a Float matrix with no type
  yet gives Float on ㅣ, ㅏ and ㅓ and Int on ㅡ against an Int q. The
  evaluator gives such data q's type before it maps.
- **The evaluator around the kernels is not covered**: the `require` guards
  (rank, a count parameter, a matrix for select), the window size check, and
  reading the parameter. They read the operand's rank and the parameter,
  which agree on both sides of each law.
- Laws ~330's spot check also accepts two empty results. `select_columns`
  needs no such exception: it holds whatever the mask keeps, none included
  (`{(닫 x) > 100}너 [[1, 2, 3], [4, 5, 6]]` and `맛` of the row form on the
  transpose are both `[[], []]`).
-/

namespace Garo.Proofs.Vowels

open Garo Garo.Core Garo.Proofs.Fusion Garo.Proofs.Lanes Garo.Proofs.Shape Garo.Proofs.UnitFusion

/-- The transpose of an r × c matrix's elements, in row-major order. -/
def tr (r c : Nat) (es : List Scalar) : List Scalar :=
  (List.range (c * r)).map fun idx => es.getD (idx % r * c + idx / r) .absent

theorem transpose2 (m : Value) (r c : Nat) (hs : m.shape = [r, c]) :
    permute m [1, 0] = { m with shape := [c, r], elems := tr r c m.elems } := by
  obtain ⟨sh, ty, es, tp⟩ := m
  simp only at hs
  subst hs
  have h2 : List.range 2 = [0, 1] := rfl
  simp [permute, Value.rank, prodNat, tr, h2]
  intro a ha
  have : a / r < c := by
    rw [Nat.div_lt_iff_lt_mul (by rcases Nat.eq_zero_or_pos r with h | h <;> simp_all)]
    exact ha
  rw [Nat.mod_eq_of_lt this, Nat.add_comm]

theorem tr_length (r c : Nat) (es : List Scalar) : (tr r c es).length = c * r := by simp [tr]

theorem pair_lt {i j a b : Nat} (hi : i < a) (hj : j < b) : i * b + j < a * b := by
  calc i * b + j < i * b + b := by omega
    _ = (i + 1) * b := by rw [Nat.succ_mul]
    _ ≤ a * b := Nat.mul_le_mul_right b hi

theorem pair_div {i j b : Nat} (hj : j < b) : (i * b + j) / b = i := by
  rw [Nat.mul_comm, Nat.mul_add_div (by omega), Nat.div_eq_of_lt hj, Nat.add_zero]

theorem pair_mod {i j b : Nat} (hj : j < b) : (i * b + j) % b = j := by
  rw [Nat.mul_comm, Nat.mul_add_mod, Nat.mod_eq_of_lt hj]

theorem getD_map_range {β : Type} (N i : Nat) (g : Nat → β) (d : β) (h : i < N) :
    ((List.range N).map g).getD i d = g i := by
  simp [List.getD_eq_getElem?_getD, List.getElem?_range h]

/-- Entry (i, j) of the transpose is entry (j, i) of the matrix. -/
theorem tr_getD (r c : Nat) (es : List Scalar) (i j : Nat) (hi : i < c) (hj : j < r) :
    (tr r c es).getD (i * r + j) .absent = es.getD (j * c + i) .absent := by
  rw [tr, getD_map_range _ _ _ _ (pair_lt hi hj), pair_div hj, pair_mod hj]

/-- The columns of m (its lanes along the first axis) are the rows of mᵀ (its lanes along the last). -/
theorem lanes_tr_leading (r c : Nat) (es : List Scalar) :
    lanes [r, c] 0 es = lanes [c, r] 1 (tr r c es) := by
  rw [lanes_eq, lanes_eq]
  simp only [List.take_zero, List.drop_succ_cons, List.drop_zero, List.take_succ_cons, List.drop_nil,
    List.getD_cons_zero, List.getD_cons_succ, prodNat_single]
  have h1 : prodNat ([] : List Nat) = 1 := rfl
  rw [h1, Nat.one_mul, Nat.mul_one]
  apply List.map_congr_left
  intro t ht
  have ht := List.mem_range.mp ht
  apply List.map_congr_left
  intro i hi
  have hi := List.mem_range.mp hi
  rw [Nat.div_eq_of_lt ht, Nat.mod_eq_of_lt ht, Nat.div_one, Nat.mod_one, Nat.mul_one, Nat.add_zero, Nat.zero_mul,
    Nat.zero_add, tr_getD r c es t i ht hi, Nat.mul_comm i c]

/-- The rows of m (its lanes along the last axis) are the columns of mᵀ (its lanes along the first). -/
theorem lanes_tr_trailing (r c : Nat) (es : List Scalar) :
    lanes [r, c] 1 es = lanes [c, r] 0 (tr r c es) := by
  rw [lanes_eq, lanes_eq]
  simp only [List.take_zero, List.drop_succ_cons, List.drop_zero, List.take_succ_cons, List.drop_nil,
    List.getD_cons_zero, List.getD_cons_succ, prodNat_single]
  have h1 : prodNat ([] : List Nat) = 1 := rfl
  rw [h1, Nat.one_mul, Nat.mul_one]
  apply List.map_congr_left
  intro t ht
  have ht := List.mem_range.mp ht
  apply List.map_congr_left
  intro i hi
  have hi := List.mem_range.mp hi
  rw [Nat.div_eq_of_lt ht, Nat.mod_eq_of_lt ht, Nat.div_one, Nat.mod_one, Nat.mul_one, Nat.add_zero, Nat.zero_mul,
    Nat.zero_add, tr_getD r c es i t hi ht]

/-! ### `assemble` on a matrix's two axes -/

/-- Element j of lane i's result, as `assemble` reads it. -/
def cellAt (R : List (List Scalar)) (i j : Nat) : Scalar := (R.getD i []).getD j .absent

theorem table_getD (R : List (List Scalar)) (i j : Nat) :
    (((R.map List.toArray).toArray.getD i #[]).getD j .absent) = cellAt R i j := by
  simp only [cellAt, Array.getD_eq_getD_getElem?, List.getElem?_toArray, List.getElem?_map,
    List.getD_eq_getElem?_getD]
  cases R[i]? <;> simp

theorem prodNat_two (a b : Nat) : prodNat [a, b] = a * b := by simp [prodNat]

theorem pos_of_lt_mul {i a b : Nat} (h : i < a * b) : 0 < a ∧ 0 < b := by
  constructor
  · rcases Nat.eq_zero_or_pos a with h0 | h0
    · simp [h0] at h
    · exact h0
  · rcases Nat.eq_zero_or_pos b with h0 | h0
    · simp [h0] at h
    · exact h0

/-- Results put back along the first axis of an a × b matrix: a lane's result
of length n becomes column j, so the shape is [n, b]. -/
theorem assemble_lead (a b n : Nat) (R : List (List Scalar)) :
    assemble [a, b] 0 [n] R = ([n, b], (List.range (n * b)).map fun idx => cellAt R (idx % b) (idx / b)) := by
  simp only [assemble, List.eraseIdx_cons_zero, List.take_zero, List.drop_zero, List.nil_append,
    List.singleton_append, prodNat_single, prodNat_two, table_getD]
  congr 1
  apply List.map_congr_left
  intro idx hidx
  have hidx := List.mem_range.mp hidx
  obtain ⟨hn, hb⟩ := pos_of_lt_mul hidx
  have hq : idx / b < n := by rw [Nat.div_lt_iff_lt_mul hb]; exact hidx
  rw [Nat.div_eq_of_lt hidx, Nat.zero_mul, Nat.zero_add, Nat.mod_eq_of_lt hq]

/-- Results put back along the last axis of an a × b matrix: lane i's result of
length n becomes row i, so the shape is [a, n]. -/
theorem assemble_trail (a b n : Nat) (R : List (List Scalar)) :
    assemble [a, b] 1 [n] R = ([a, n], (List.range (a * n)).map fun idx => cellAt R (idx / n) (idx % n)) := by
  simp only [assemble, List.eraseIdx_cons_succ, List.eraseIdx_cons_zero, List.take_succ_cons, List.take_zero,
    List.drop_succ_cons, List.drop_nil, List.append_nil, prodNat_single, table_getD]
  have h1 : prodNat ([] : List Nat) = 1 := rfl
  simp only [h1, Nat.mul_one, Nat.div_one, Nat.mod_one, Nat.add_zero, List.cons_append, List.nil_append,
    prodNat_two]

/-- A scalar per lane, put back along the first axis: one per column. -/
theorem assemble_lead_scalar (a b : Nat) (R : List (List Scalar)) :
    assemble [a, b] 0 [] R = ([b], (List.range b).map fun idx => cellAt R idx 0) := by
  simp only [assemble, List.eraseIdx_cons_zero, List.take_zero, List.drop_zero, List.nil_append,
    List.append_nil, prodNat_single, table_getD]
  have h1 : prodNat ([] : List Nat) = 1 := rfl
  simp only [h1, Nat.one_mul, Nat.mod_one]
  congr 1
  apply List.map_congr_left
  intro idx hidx
  have hidx := List.mem_range.mp hidx
  rw [Nat.div_eq_of_lt hidx, Nat.zero_mul, Nat.zero_add, Nat.mod_eq_of_lt hidx]

/-- A scalar per lane, put back along the last axis: one per row. -/
theorem assemble_trail_scalar (a b : Nat) (R : List (List Scalar)) :
    assemble [a, b] 1 [] R = ([a], (List.range a).map fun idx => cellAt R idx 0) := by
  simp only [assemble, List.eraseIdx_cons_succ, List.eraseIdx_cons_zero, List.take_succ_cons, List.take_zero,
    List.drop_succ_cons, List.drop_nil, List.append_nil, prodNat_single, table_getD]
  have h1 : prodNat ([] : List Nat) = 1 := rfl
  simp only [h1, Nat.mul_one, Nat.div_one, Nat.mod_one, Nat.add_zero]

/-! ### `assemble` commutes with the transpose -/

/-- A scalar per lane: the columns' results along the first axis of m are the
rows' results along the last axis of mᵀ, in the same places. -/
theorem assemble_tr_scalar (r c : Nat) (R : List (List Scalar)) :
    assemble [r, c] 0 [] R = assemble [c, r] 1 [] R := by
  rw [assemble_lead_scalar, assemble_trail_scalar]

/-- A lane per lane: results put back along the first axis of m are the
transpose of the same results put back along the last axis of mᵀ. -/
theorem assemble_tr_lead (r c n : Nat) (R : List (List Scalar)) :
    assemble [r, c] 0 [n] R = ([n, c], tr c n (assemble [c, r] 1 [n] R).2) := by
  rw [assemble_lead, assemble_trail]
  congr 1
  unfold tr
  apply List.map_congr_left
  intro idx hidx
  have hidx := List.mem_range.mp hidx
  obtain ⟨hn, hc⟩ := pos_of_lt_mul hidx
  have hq : idx / c < n := by rw [Nat.div_lt_iff_lt_mul hc]; exact hidx
  have hm : idx % c < c := Nat.mod_lt _ hc
  rw [getD_map_range _ _ _ _ (pair_lt hm hq), pair_div hq, pair_mod hq]

/-- And results put back along the last axis of m are the transpose of the
same results put back along the first axis of mᵀ. -/
theorem assemble_tr_trail (r c n : Nat) (R : List (List Scalar)) :
    assemble [r, c] 1 [n] R = ([r, n], tr n r (assemble [c, r] 0 [n] R).2) := by
  rw [assemble_lead, assemble_trail]
  congr 1
  unfold tr
  apply List.map_congr_left
  intro idx hidx
  have hidx := List.mem_range.mp hidx
  obtain ⟨hr, hn⟩ := pos_of_lt_mul hidx
  have hq : idx / n < r := by rw [Nat.div_lt_iff_lt_mul hn]; exact hidx
  have hm : idx % n < n := Nat.mod_lt _ hn
  rw [getD_map_range _ _ _ _ (pair_lt hm hq), pair_div hq, pair_mod hq]

/-! ### The shared lemma, on values -/

theorem transpose_shape (m : Value) (r c : Nat) (hs : m.shape = [r, c]) : (permute m [1, 0]).shape = [c, r] := by
  rw [transpose2 m r c hs]

theorem transpose_ty (m : Value) : (permute m [1, 0]).ty = m.ty := rfl

/-- The lanes of m along its first axis (its columns, ㅓ's units) are the lanes
of mᵀ along its last (its rows, ㅏ's units), in the same order. -/
theorem lanes_transpose_leading (m : Value) (r c : Nat) (hs : m.shape = [r, c]) :
    lanes (permute m [1, 0]).shape 1 (permute m [1, 0]).elems = lanes m.shape 0 m.elems := by
  rw [transpose2 m r c hs, hs, lanes_tr_leading]

/-- And the lanes of m along its last axis (its rows) are the lanes of mᵀ along its first. -/
theorem lanes_transpose_trailing (m : Value) (r c : Nat) (hs : m.shape = [r, c]) :
    lanes (permute m [1, 0]).shape 0 (permute m [1, 0]).elems = lanes m.shape 1 m.elems := by
  rw [transpose2 m r c hs, hs, lanes_tr_trailing]

theorem lanes_ne_nil_leading (m : Value) (r c : Nat) (hs : m.shape = [r, c]) (hc : 0 < c) :
    lanes m.shape 0 m.elems ≠ [] := by
  intro h
  have := lanes_length m.shape 0 m.elems
  rw [h, hs] at this
  simp [prodNat] at this
  omega

theorem lanes_ne_nil_trailing (m : Value) (r c : Nat) (hs : m.shape = [r, c]) (hr : 0 < r) :
    lanes m.shape 1 m.elems ≠ [] := by
  intro h
  have := lanes_length m.shape 1 m.elems
  rw [h, hs] at this
  simp [prodNat] at this
  omega

/-! ### Per-lane functions: ㅓ on m is ㅏ on mᵀ -/

/-- §3.2/D39, a scalar per lane (a reduce, 덛 m = 닫 mᵀ): F run on the columns of
m gives what F run on the rows of mᵀ gives, for any F that gives every lane a
scalar of one type. -/
theorem each_leading_scalar {τ} (m : Value) (r c : Nat) (hs : m.shape = [r, c]) (hc : 0 < c)
    (F : Datum → Option Scalar → R Datum) (fv : List Scalar → Value)
    (hF : ∀ l ∈ lanes m.shape 0 m.elems, F (.arr (Value.vector m.ty l)) none = pure (.arr (fv l)))
    (hT : ∀ l ∈ lanes m.shape 0 m.elems, Typed [] τ (fv l))
    (e₁ e₂ : Nat → ElemTy → R (Option (List Nat × ElemTy))) (k₁ k₂ : Option Bool)
    (ee₁ ee₂ : ElemTy → R (Option (List Nat × ElemTy))) :
    eachUnit (.lanes .leading) (.arr m) F e₁ k₁ ee₁
      = eachUnit (.lanes .trailing) (.arr (permute m [1, 0])) F e₂ k₂ ee₂ := by
  have hL := lanes_transpose_leading m r c hs
  have hts := transpose_shape m r c hs
  have hne := lanes_ne_nil_leading m r c hs hc
  rw [each_lanes .leading m 0 rfl (by rw [hs]; simp) hne F fv hF hT,
    each_lanes .trailing (permute m [1, 0]) 1 (by simp [Value.rank, hts, laneAxis]) (by rw [hts]; simp)
      (by rw [hL]; exact hne) F fv (by rw [hL]; exact hF) (by rw [hL]; exact hT), hL, hs, hts,
    assemble_tr_scalar]

/-- §3.2/D39, a lane per lane (a scan, a sort, a window: 럳 m = (랃 mᵀ)ᵀ): F run on
the columns of m gives the transpose of what F run on the rows of mᵀ gives,
for any F that gives every lane a vector of one length and type. -/
theorem each_leading_lane {τ} (m : Value) (r c n : Nat) (hs : m.shape = [r, c]) (hc : 0 < c)
    (F : Datum → Option Scalar → R Datum) (fv : List Scalar → Value)
    (hF : ∀ l ∈ lanes m.shape 0 m.elems, F (.arr (Value.vector m.ty l)) none = pure (.arr (fv l)))
    (hT : ∀ l ∈ lanes m.shape 0 m.elems, Typed [n] τ (fv l))
    (e₁ e₂ : Nat → ElemTy → R (Option (List Nat × ElemTy))) (k₁ k₂ : Option Bool)
    (ee₁ ee₂ : ElemTy → R (Option (List Nat × ElemTy))) :
    ∃ y, y.shape = [c, n] ∧ eachUnit (.lanes .trailing) (.arr (permute m [1, 0])) F e₂ k₂ ee₂ = pure (.arr y) ∧
      eachUnit (.lanes .leading) (.arr m) F e₁ k₁ ee₁ = pure (.arr (permute y [1, 0])) := by
  have hL := lanes_transpose_leading m r c hs
  have hts := transpose_shape m r c hs
  have hne := lanes_ne_nil_leading m r c hs hc
  have hy := each_lanes .trailing (permute m [1, 0]) 1 (by simp [Value.rank, hts, laneAxis]) (by rw [hts]; simp)
    (by rw [hL]; exact hne) F fv (by rw [hL]; exact hF) (by rw [hL]; exact hT) e₂ k₂ ee₂
  refine ⟨_, by simp only [hts, assemble_trail], hy, ?_⟩
  rw [each_lanes .leading m 0 rfl (by rw [hs]; simp) hne F fv hF hT, hL, hs, hts]
  rw [transpose2 _ c n (by rw [assemble_trail]), assemble_tr_lead]

/-! ### Gathers: along ㅓ's axis of m is along ㅏ's axis of mᵀ -/

theorem gatherAlong_some (k : Nat) (x pos : Value) (hns : x.isScalar = false) :
    gatherAlong (some k) x pos =
      ((lanes x.shape k x.elems).mapM (fun lane => do
          pure ((← positionsIn lane.length pos).map fun | some i => lane.toArray.getD i .absent | none => .absent))
        >>= fun picked => pure { shape := (assemble x.shape k pos.shape picked).1, ty := x.ty,
                                 elems := (assemble x.shape k pos.shape picked).2 }) := by
  simp only [gatherAlong, needsAxis, hns, Bool.false_eq_true, ↓reduceIte, pure_bind]
  rfl

theorem matrix_not_scalar (m : Value) (r c : Nat) (hs : m.shape = [r, c]) : m.isScalar = false := by
  simp [Value.isScalar, hs]

/-- Gathering at a vector of positions along the first axis of m (pad, trim or
tile ㅓ: 먹, 먼, 멈) is the transpose of the same gather along the last axis of mᵀ. -/
theorem gather_leading_vec (m : Value) (r c : Nat) (hs : m.shape = [r, c]) (pos : Value) (n : Nat)
    (hp : pos.shape = [n]) :
    gatherAlong (some 0) m pos = (gatherAlong (some 1) (permute m [1, 0]) pos >>= fun y => pure (permute y [1, 0])) := by
  have hts := transpose_shape m r c hs
  rw [gatherAlong_some 0 m pos (matrix_not_scalar m r c hs),
    gatherAlong_some 1 _ pos (matrix_not_scalar _ c r hts), lanes_transpose_leading m r c hs, bind_assoc]
  apply bind_congr_ok
  intro picked _
  rw [pure_bind, hp, hs, hts, transpose2 _ c n (by rw [assemble_trail]), assemble_tr_lead]
  rfl

/-- One position along the first axis of m is one position along the last axis of mᵀ. -/
theorem gather_leading_scalar (m : Value) (r c : Nat) (hs : m.shape = [r, c]) (pos : Value)
    (hp : pos.shape = []) :
    gatherAlong (some 0) m pos = gatherAlong (some 1) (permute m [1, 0]) pos := by
  have hts := transpose_shape m r c hs
  rw [gatherAlong_some 0 m pos (matrix_not_scalar m r c hs),
    gatherAlong_some 1 _ pos (matrix_not_scalar _ c r hts), lanes_transpose_leading m r c hs, hp, hs, hts]
  simp only [assemble_tr_scalar]
  rfl

/-- Gathering at a vector of positions along the last axis of m (picking or
keeping columns: 너, 넘, 넢 keep columns, which lie along it) is the transpose of
the same gather along the first axis of mᵀ. -/
theorem gather_trailing_vec (m : Value) (r c : Nat) (hs : m.shape = [r, c]) (pos : Value) (n : Nat)
    (hp : pos.shape = [n]) :
    gatherAlong (some 1) m pos = (gatherAlong (some 0) (permute m [1, 0]) pos >>= fun y => pure (permute y [1, 0])) := by
  have hts := transpose_shape m r c hs
  rw [gatherAlong_some 1 m pos (matrix_not_scalar m r c hs),
    gatherAlong_some 0 _ pos (matrix_not_scalar _ c r hts), lanes_transpose_trailing m r c hs, bind_assoc]
  apply bind_congr_ok
  intro picked _
  rw [pure_bind, hp, hs, hts, transpose2 _ n r (by rw [assemble_lead]), assemble_tr_trail]
  rfl

/-- One position along the last axis of m (암 n m, column n) is one position along
the first axis of mᵀ (엄 n mᵀ, its row n). -/
theorem gather_trailing_scalar (m : Value) (r c : Nat) (hs : m.shape = [r, c]) (pos : Value)
    (hp : pos.shape = []) :
    gatherAlong (some 1) m pos = gatherAlong (some 0) (permute m [1, 0]) pos := by
  have hts := transpose_shape m r c hs
  rw [gatherAlong_some 1 m pos (matrix_not_scalar m r c hs),
    gatherAlong_some 0 _ pos (matrix_not_scalar _ c r hts), lanes_transpose_trailing m r c hs, hp, hs, hts]
  simp only [← assemble_tr_scalar]
  rfl

/-! ### 맛 on a matrix -/

/-- On a matrix every vowel's 맛 swaps the two axes. -/
theorem transpose_matrix (v : Vowel) (m : Value) (r c : Nat) (hs : m.shape = [r, c]) (e : Value) :
    reshapeAxes .transpose v m e = pure (permute m [1, 0]) := by
  rw [transpose_eq v m e (by rw [hs]; simp), hs]
  cases v <;> rfl

/-- D49.4: 맛 is transposition. On an r × c matrix it gives a c × r matrix of
the same type whose entry (i, j) is entry (j, i) of m. -/
theorem transpose_is_transposition (v : Vowel) (m : Value) (r c : Nat) (hs : m.shape = [r, c]) (e : Value) :
    ∃ t, reshapeAxes .transpose v m e = pure t ∧ t.shape = [c, r] ∧ t.ty = m.ty ∧ t.elems.length = c * r ∧
      ∀ i < c, ∀ j < r, t.elems.getD (i * r + j) .absent = m.elems.getD (j * c + i) .absent := by
  refine ⟨_, transpose_matrix v m r c hs e, ?_⟩
  rw [transpose2 m r c hs]
  exact ⟨rfl, rfl, tr_length r c m.elems, fun i hi j hj => tr_getD r c m.elems i j hi hj⟩

/-! ### The laws: reduce, scan, sort, reverse, window -/

/-- §3.2/D39, reduce: ㅓ on m is ㅏ on 맛 m (덛 m = 닫 (맛 m), and every final
or operand fold), for any per-lane F that gives a scalar of one type. -/
theorem reduce_leading_is_trailing_of_transpose {τ} (m : Value) (r c : Nat) (hs : m.shape = [r, c]) (hc : 0 < c)
    (F : Datum → Option Scalar → R Datum) (fv : List Scalar → Value)
    (hF : ∀ l ∈ lanes m.shape 0 m.elems, F (.arr (Value.vector m.ty l)) none = pure (.arr (fv l)))
    (hT : ∀ l ∈ lanes m.shape 0 m.elems, Typed [] τ (fv l)) (e : Value)
    (e₁ e₂ : Nat → ElemTy → R (Option (List Nat × ElemTy))) (k₁ k₂ : Option Bool)
    (ee₁ ee₂ : ElemTy → R (Option (List Nat × ElemTy))) :
    (reshapeAxes .transpose .trailing m e >>= fun y => eachUnit (.lanes .trailing) (.arr y) F e₂ k₂ ee₂)
      = eachUnit (.lanes .leading) (.arr m) F e₁ k₁ ee₁ := by
  rw [transpose_matrix .trailing m r c hs e, pure_bind, each_leading_scalar m r c hs hc F fv hF hT e₁ e₂ k₁ k₂ ee₁ ee₂]

/-- §3.2/D39, a lane per lane: ㅓ on m is 맛 of ㅏ on 맛 m. This is scan's
`럳 m = 맛 (랃 (맛 m))`, the sorts' and reverse's `선 m = 맛 (산 (맛 m))` and
`섯 m = 맛 (삿 (맛 m))`, and the windows' `헏 w m = 맛 (핟 w (맛 m))`, for any
per-lane F that gives every lane a vector of one length and type. -/
theorem lanes_leading_is_transposed_trailing {τ} (m : Value) (r c n : Nat) (hs : m.shape = [r, c]) (hc : 0 < c)
    (F : Datum → Option Scalar → R Datum) (fv : List Scalar → Value)
    (hF : ∀ l ∈ lanes m.shape 0 m.elems, F (.arr (Value.vector m.ty l)) none = pure (.arr (fv l)))
    (hT : ∀ l ∈ lanes m.shape 0 m.elems, Typed [n] τ (fv l)) (e : Value)
    (e₁ e₂ : Nat → ElemTy → R (Option (List Nat × ElemTy))) (k₁ k₂ : Option Bool)
    (ee₁ ee₂ : ElemTy → R (Option (List Nat × ElemTy))) :
    (reshapeAxes .transpose .trailing m e >>= fun y => eachUnit (.lanes .trailing) (.arr y) F e₂ k₂ ee₂ >>=
        fun d => d.asArray "shape" >>= fun z => reshapeAxes .transpose .trailing z e >>= fun t => pure (Datum.arr t))
      = eachUnit (.lanes .leading) (.arr m) F e₁ k₁ ee₁ := by
  obtain ⟨y, hys, hy, hm⟩ := each_leading_lane m r c n hs hc F fv hF hT e₁ e₂ k₁ k₂ ee₁ ee₂
  rw [transpose_matrix .trailing m r c hs e, pure_bind, hy, pure_bind, hm]
  show (reshapeAxes .transpose .trailing y e >>= fun t => pure (Datum.arr t)) = _
  rw [transpose_matrix .trailing y c n hys e, pure_bind]

/-! ### The laws: map with a reduce per unit -/

/-- A vector is its own one lane, along ㅏ's axis and ㅓ's. -/
theorem lanes_vector (l : List Scalar) : lanes [l.length] 0 l = [l] := by
  rw [lanes_eq]
  have h1 : prodNat ([] : List Nat) = 1 := rfl
  simp only [List.take_zero, List.drop_succ_cons, List.drop_zero, List.getD_cons_zero, h1,
    Nat.div_one, Nat.mod_one, Nat.mul_one, Nat.add_zero]
  show [_] = [l]
  congr 1
  apply List.ext_getElem (by simp)
  intro i h1 h2
  simp [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem h2]

/-- A scalar result per lane, put back on a vector's one axis: the scalar. -/
theorem assemble_vector_scalar (n : Nat) (s : Scalar) : assemble [n] 0 [] [[s]] = ([], [s]) := by
  simp [assemble, prodNat]

theorem typed_scalar {τ} (w : Value) (h : Typed [] τ w) :
    ∃ s b, w = { shape := [], ty := τ, elems := [s], typed := b } := by
  obtain ⟨sh, ty, es, tp⟩ := w
  have h1 := h.shape
  have h2 := h.ty
  have h3 := h.len
  simp only at h1 h2 h3
  subst h1 h2
  match es, h3 with
  | [s], _ => exact ⟨s, tp, rfl⟩

/-- A reduce of a vector (닫 on its one lane, along ㅏ or ㅓ) is F of the vector,
typed: `each` stacks the lanes' results, so its result has a type (D108). -/
theorem each_vector_scalar {τ} (v : Vowel) (hv : laneAxis v 1 = some 0) (x : Value) (hx : x.shape = [x.elems.length])
    (F : Datum → Option Scalar → R Datum) (w : Value) (hF : F (.arr (Value.vector x.ty x.elems)) none = pure (.arr w))
    (hT : Typed [] τ w) (e : Nat → ElemTy → R (Option (List Nat × ElemTy))) (k : Option Bool)
    (ee : ElemTy → R (Option (List Nat × ElemTy))) :
    eachUnit (.lanes v) (.arr x) F e k ee = pure (.arr { w with typed := true }) := by
  have hL : lanes x.shape 0 x.elems = [x.elems] := by rw [hx]; exact lanes_vector x.elems
  have hr : x.rank = 1 := by simp [Value.rank, hx]
  rw [each_lanes v x 0 (by rw [hr]; exact hv) (by simp [hx]) (by rw [hL]; simp) F (fun _ => w)
    (by rw [hL]; intro l' hl'; simp at hl'; subst hl'; exact hF) (by rw [hL]; intro _ _; exact hT), hL, hx]
  obtain ⟨s, b, rfl⟩ := typed_scalar w hT
  simp only [List.map_cons, List.map_nil, assemble_vector_scalar]

/-- §3.2/D39: a map whose function is a reduce of its unit is that reduce, on the
lanes of any vowel. G is the operand `{닫 x}`: on a lane it runs the reduce's
`each` over the lane as a vector, whose one lane F' reduces as F does. With
ㅓ this is `{닫 x}거 = 덛`. -/
theorem map_of_reduce_lanes {τ} (v : Vowel) (m : Value) (k : Nat) (hv : laneAxis v m.rank = some k)
    (hk : k < m.shape.length) (hne : lanes m.shape k m.elems ≠ [])
    (F F' G : Datum → Option Scalar → R Datum) (fv : List Scalar → Value)
    (hF : ∀ l ∈ lanes m.shape k m.elems, F (.arr (Value.vector m.ty l)) none = pure (.arr (fv l)))
    (hF' : ∀ l ∈ lanes m.shape k m.elems, F' (.arr (Value.vector m.ty l)) none = pure (.arr (fv l)))
    (hT : ∀ l ∈ lanes m.shape k m.elems, Typed [] τ (fv l))
    (v' : Vowel) (hv' : laneAxis v' 1 = some 0) (e' : Nat → ElemTy → R (Option (List Nat × ElemTy)))
    (k' : Option Bool) (ee' : ElemTy → R (Option (List Nat × ElemTy)))
    (hG : ∀ l ∈ lanes m.shape k m.elems,
      G (.arr (Value.vector m.ty l)) none = eachUnit (.lanes v') (.arr (Value.vector m.ty l)) F' e' k' ee')
    (e₁ e₂ : Nat → ElemTy → R (Option (List Nat × ElemTy))) (k₁ k₂ : Option Bool)
    (ee₁ ee₂ : ElemTy → R (Option (List Nat × ElemTy))) :
    eachUnit (.lanes v) (.arr m) G e₁ k₁ ee₁ = eachUnit (.lanes v) (.arr m) F e₂ k₂ ee₂ := by
  -- G's results are F's, typed; the stack reads only their cells.
  rw [each_lanes v m k hv hk hne G (fun l => { fv l with typed := true }) (fun l hl => by
      rw [hG l hl, each_vector_scalar v' hv' (Value.vector m.ty l) rfl F' (fv l) (hF' l hl) (hT l hl)])
      (fun l hl => (hT l hl).withTyped true),
    each_lanes v m k hv hk hne F fv hF hT]

/-- `{닫 x}가 = 닫`: 가 with an operand runs it on each row (`rows`, an array's
lanes along ㅏ), so a reduce per row is the reduce. -/
theorem map_rows_of_reduce {τ} (m : Value) (k : Nat) (hv : laneAxis .trailing m.rank = some k)
    (hk : k < m.shape.length) (hne : lanes m.shape k m.elems ≠ [])
    (F F' G : Datum → Option Scalar → R Datum) (fv : List Scalar → Value)
    (hF : ∀ l ∈ lanes m.shape k m.elems, F (.arr (Value.vector m.ty l)) none = pure (.arr (fv l)))
    (hF' : ∀ l ∈ lanes m.shape k m.elems, F' (.arr (Value.vector m.ty l)) none = pure (.arr (fv l)))
    (hT : ∀ l ∈ lanes m.shape k m.elems, Typed [] τ (fv l))
    (e' : Nat → ElemTy → R (Option (List Nat × ElemTy))) (k' : Option Bool)
    (ee' : ElemTy → R (Option (List Nat × ElemTy)))
    (hG : ∀ l ∈ lanes m.shape k m.elems,
      G (.arr (Value.vector m.ty l)) none = eachUnit (.lanes .trailing) (.arr (Value.vector m.ty l)) F' e' k' ee')
    (e₁ e₂ : Nat → ElemTy → R (Option (List Nat × ElemTy))) (k₁ k₂ : Option Bool)
    (ee₁ ee₂ : ElemTy → R (Option (List Nat × ElemTy))) :
    eachUnit .rows (.arr m) G e₁ k₁ ee₁ = eachUnit (.lanes .trailing) (.arr m) F e₂ k₂ ee₂ := by
  rw [each_rows_arr]
  exact map_of_reduce_lanes .trailing m k hv hk hne F F' G fv hF hF' hT .trailing rfl e' k' ee' hG _ _ _ _ _ _

/-- `{닫 x}그 m = 닫 m`: ㅡ's unit is the whole array, so the map is its operand on m. -/
theorem map_whole_is_operand (m : Value) (G : Datum → Option Scalar → R Datum)
    (e : Nat → ElemTy → R (Option (List Nat × ElemTy))) (k : Option Bool)
    (ee : ElemTy → R (Option (List Nat × ElemTy))) :
    eachUnit .whole (.arr m) G e k ee = G (.arr m) none := by
  rw [eachUnit.eq_def]

/-! ### The laws: a reduce of the flat run -/

/-- 믇 gives the flat run as a vector, typed as m is (D108). -/
theorem merge_whole (m : Value) (hns : m.isScalar = false) (e : Value) :
    reshapeAxes .merge .whole m e = pure { m with shape := [m.elems.length] } := by
  simp (config := { decide := true }) [reshapeAxes, needsAxis, hns]

/-- ㅡ's lane is the flat run: a reduce gives F's scalar of the run as a vector. -/
theorem each_whole_scalar {τ} (m : Value) (F : Datum → Option Scalar → R Datum) (w : Value)
    (hF : F (.arr (Value.vector m.ty m.elems)) none = pure (.arr w)) (hT : Typed [] τ w)
    (e : Nat → ElemTy → R (Option (List Nat × ElemTy))) (k : Option Bool)
    (ee : ElemTy → R (Option (List Nat × ElemTy))) :
    eachUnit (.lanes .whole) (.arr m) F e k ee = pure (.arr w) := by
  have hw : (w.shape == [m.elems.length]) = false := by simp [hT.shape]
  rw [eachUnit.eq_def]
  simp only [pure_bind, laneAxis, hF, Datum.asArray, hw, Bool.false_eq_true, ↓reduceIte]

/-- D49: `담 (믇 m) = 듬 m`, and the same for every reduce: a reduce along ㅏ of
the flattened array is the reduce along ㅡ, for any F that gives the flat run a
scalar of one type (F for ㅏ's one lane, F' for ㅡ's), which has its type
(D108): ㅏ stacks its one lane's result, which gives it a type, and ㅡ hands
F's result back as it is. -/
theorem reduce_flat_is_reduce_whole {τ} (m : Value) (hns : m.isScalar = false) (e : Value)
    (F F' : Datum → Option Scalar → R Datum) (w : Value)
    (hF : F (.arr (Value.vector m.ty m.elems)) none = pure (.arr w))
    (hF' : F' (.arr (Value.vector m.ty m.elems)) none = pure (.arr w)) (hT : Typed [] τ w)
    (hResultTyped : w.typed = true)
    (e₁ e₂ : Nat → ElemTy → R (Option (List Nat × ElemTy))) (k₁ k₂ : Option Bool)
    (ee₁ ee₂ : ElemTy → R (Option (List Nat × ElemTy))) :
    (reshapeAxes .merge .whole m e >>= fun y => eachUnit (.lanes .trailing) (.arr y) F e₁ k₁ ee₁)
      = eachUnit (.lanes .whole) (.arr m) F' e₂ k₂ ee₂ := by
  rw [merge_whole m hns e, pure_bind, each_vector_scalar .trailing rfl { m with shape := [m.elems.length] } rfl F w hF hT,
    each_whole_scalar m F' w hF' hT, with_typed_self w hResultTyped]

/-! ### The laws: pad, trim, tile, pick and select along an axis -/

theorem axisLength_leading (m : Value) (r c : Nat) (hs : m.shape = [r, c]) :
    axisLength (permute m [1, 0]) (some 1) = axisLength m (some 0) := by
  simp [axisLength, transpose_shape m r c hs, hs]

theorem axisLength_trailing (m : Value) (r c : Nat) (hs : m.shape = [r, c]) :
    axisLength (permute m [1, 0]) (some 0) = axisLength m (some 1) := by
  simp [axisLength, transpose_shape m r c hs, hs]

/-- §3.2/D39: a shape change on the first axis of m is the same change on the
last axis of mᵀ, transposed back, for any positions computed from the axis's
length that come out as a vector. -/
theorem shape_leading_is_transposed_trailing (m : Value) (r c : Nat) (hs : m.shape = [r, c])
    (pos : Nat → R Value) (hpos : ∀ n p, pos n = .ok p → ∃ k, p.shape = [k]) :
    (pos (axisLength m (some 0)) >>= fun p => gatherAlong (some 0) m p)
      = (pos (axisLength (permute m [1, 0]) (some 1)) >>= fun p =>
          gatherAlong (some 1) (permute m [1, 0]) p >>= fun y => pure (permute y [1, 0])) := by
  rw [axisLength_leading m r c hs]
  apply bind_congr_ok
  intro p hp
  obtain ⟨k, hk⟩ := hpos _ p hp
  exact gather_leading_vec m r c hs p k hk

theorem padPositions_shape (p n : Nat) (q : Value) (h : padPositions p n = .ok q) : q.shape = [p] := by
  unfold padPositions at h
  split at h
  · cases h
  · cases h; rfl

theorem trimPositions_shape (p n : Nat) (q : Value) (h : trimPositions p n = .ok q) : q.shape = [p] := by
  unfold trimPositions at h
  split at h
  · cases h
  · cases h; rfl

/-- `먹 p m = (막 p mᵀ)ᵀ`: padding the columns is padding the rows of the transpose. -/
theorem pad_leading (m : Value) (r c p : Nat) (hs : m.shape = [r, c]) :
    (padPositions p (axisLength m (some 0)) >>= fun q => gatherAlong (some 0) m q)
      = (padPositions p (axisLength (permute m [1, 0]) (some 1)) >>= fun q =>
          gatherAlong (some 1) (permute m [1, 0]) q >>= fun y => pure (permute y [1, 0])) :=
  shape_leading_is_transposed_trailing m r c hs (padPositions p) fun n q h => ⟨p, padPositions_shape p n q h⟩

/-- `먼 p m = (만 p mᵀ)ᵀ`: trimming the columns is trimming the rows of the transpose. -/
theorem trim_leading (m : Value) (r c p : Nat) (hs : m.shape = [r, c]) :
    (trimPositions p (axisLength m (some 0)) >>= fun q => gatherAlong (some 0) m q)
      = (trimPositions p (axisLength (permute m [1, 0]) (some 1)) >>= fun q =>
          gatherAlong (some 1) (permute m [1, 0]) q >>= fun y => pure (permute y [1, 0])) :=
  shape_leading_is_transposed_trailing m r c hs (trimPositions p) fun n q h => ⟨p, trimPositions_shape p n q h⟩

/-- `멈 p m = (맘 p mᵀ)ᵀ`: tiling down the columns is tiling along the rows of the transpose. -/
theorem tile_leading (m : Value) (r c p : Nat) (hs : m.shape = [r, c]) :
    gatherAlong (some 0) m (tilePositions p (axisLength m (some 0)))
      = (gatherAlong (some 1) (permute m [1, 0]) (tilePositions p (axisLength (permute m [1, 0]) (some 1))) >>=
          fun y => pure (permute y [1, 0])) := by
  have h := shape_leading_is_transposed_trailing m r c hs (fun n => pure (tilePositions p n))
    (fun n q h => by cases h; exact ⟨_, rfl⟩)
  simpa only [pure_bind] using h

/-- §3.2/D39: `암 n m = 엄 n (맛 m)`. One position along the last axis of m
(column n, an element of each row) is one position along the first axis of
맛 m (its row n), for any one position. -/
theorem pick_trailing_is_pick_leading_of_transpose (m : Value) (r c : Nat) (hs : m.shape = [r, c]) (q : Value)
    (hq : q.shape = []) (e : Value) :
    gatherAlong (some 1) m q = (reshapeAxes .transpose .trailing m e >>= fun y => gatherAlong (some 0) y q) := by
  rw [transpose_matrix .trailing m r c hs e, pure_bind, gather_trailing_scalar m r c hs q hq]

theorem gather_trailing_positions (m : Value) (r c : Nat) (hs : m.shape = [r, c]) (ps : List Nat) :
    gatherAlong (some 1) m (positionsValue ps)
      = (gatherAlong (some 0) (permute m [1, 0]) (positionsValue ps) >>= fun y => pure (permute y [1, 0])) :=
  gather_trailing_vec m r c hs _ ps.length (by simp [positionsValue, Value.vector])

/-- §3.2/D39: selecting columns is selecting rows of the transpose, `너 P m =
(나 P mᵀ)ᵀ` (and 넢, whose criterion is per lane too), for any per-lane
criterion P that gives every column one value of one type: the columns of m
and the rows of mᵀ are the same lanes, so the masks, their true positions and
the kept lanes agree. -/
theorem select_columns {τ} (m : Value) (r c : Nat) (hs : m.shape = [r, c]) (hc : 0 < c)
    (P : Datum → Option Scalar → R Datum) (pv : List Scalar → Value)
    (hP : ∀ l ∈ lanes m.shape 0 m.elems, P (.arr (Value.vector m.ty l)) none = pure (.arr (pv l)))
    (hT : ∀ l ∈ lanes m.shape 0 m.elems, Typed [] τ (pv l))
    (e₁ e₂ : Nat → ElemTy → R (Option (List Nat × ElemTy))) (k₁ k₂ : Option Bool)
    (ee₁ ee₂ : ElemTy → R (Option (List Nat × ElemTy))) :
    (eachUnit (.lanes .leading) (.arr m) P e₁ k₁ ee₁ >>= fun d => d.asArray "a criterion" >>= fun mask =>
        whereTrue mask >>= fun ps => gatherAlong (some 1) m (positionsValue ps))
      = (eachUnit .rows (.arr (permute m [1, 0])) P e₂ k₂ ee₂ >>= fun d => d.asArray "a criterion" >>= fun mask =>
          whereTrue mask >>= fun ps => gatherAlong (some 0) (permute m [1, 0]) (positionsValue ps) >>=
            fun y => pure (permute y [1, 0])) := by
  rw [each_rows_arr, each_leading_scalar m r c hs hc P pv hP hT e₁ e₂ k₁ none ee₁ (fun _ => pure none)]
  simp only [gather_trailing_positions m r c hs]

/-- `넘 n m = (남 n mᵀ)ᵀ`: the first n columns are the first n rows of the transpose. -/
theorem first_columns (m : Value) (r c n : Nat) (hs : m.shape = [r, c]) :
    gatherAlong (some 1) m (firstPositions n (axisLength m (some 1)))
      = (gatherAlong (some 0) (permute m [1, 0]) (firstPositions n (axisLength (permute m [1, 0]) (some 0))) >>=
          fun y => pure (permute y [1, 0])) := by
  rw [axisLength_trailing m r c hs]
  exact gather_trailing_positions m r c hs _

/-! ### The laws: a pointwise final at every vowel -/

/-- A pointwise final's unit function, as the evaluator runs `pointwise p unit param`
on a unit d with the parameter q. -/
def pointwiseUnit (p : Prim) (q : Value) (d : Datum) (_ : Option Scalar) : R Datum := do
  pure (.arr (← pointwise p (← d.asArray p.symbol) (← (Datum.arr q).asArray p.symbol)))

/-- An array of rank ≥ 1 against a scalar: the primitive on each element. The
parameter has a type, and the array has one or reads as the parameter's
(D108: a side with no type takes the other's). -/
theorem pointwise_lane (p : Prim) (a q : Value) (q0 : Scalar) (ha : a.shape ≠ []) (hqs : q.shape = [])
    (hqe : q.elems = [q0]) (hdataTy : a.typed = true ∨ a.ty = q.ty) (hparamTyped : q.typed = true)
    (g : Scalar → Scalar) (hchk : p.checkOn a.ty q.ty = pure ())
    (hg : ∀ s ∈ a.elems, scalarBinop p s q0 = pure (g s))
    (hgt : ∀ s ∈ a.elems, g s = .absent ∨ (g s).ty? = some (resultTy p a.ty q.ty)) :
    pointwise p a q = pure { shape := a.shape, ty := resultTy p a.ty q.ty, elems := a.elems.map g } := by
  have hm : a.elems.mapM (fun x => scalarBinop p x q.first) = pure (a.elems.map g) := by
    rw [show q.first = q0 by simp [Value.first, hqe]]
    exact mapM_eq_pure_map _ _ _ hg
  have hne : (a.shape == q.shape) = false := by
    rw [hqs]; cases h : a.shape with
    | nil => exact absurd h ha
    | cons _ _ => rfl
  have hsa : a.isScalar = false := by simp [Value.isScalar, ha]
  have hsq : q.isScalar = true := by simp [Value.isScalar, hqs]
  have hrq : q.rank = 0 := by simp [Value.rank, hqs]
  have hmk := Garo.Proofs.Reshape.mk'_typed_or_absent a.shape (resultTy p a.ty q.ty) (a.elems.map g) (fun s hs => by
    obtain ⟨t, ht, rfl⟩ := List.mem_map.mp hs; exact hgt t ht)
  have haTy : (if a.typed = true then a.ty else q.ty) = a.ty := by
    rcases hdataTy with h | h
    · simp [h]
    · split <;> simp [h]
  unfold pointwise
  simp only [haTy, hparamTyped, Bool.or_true, ↓reduceIte, hchk, hne, hsa, hsq, hrq, hm, hmk, bne_self_eq_false,
    Bool.and_false, Bool.false_eq_true, pure_bind]

/-- A scalar against a scalar: the primitive on the two. The parameter has a
type (D108). -/
theorem pointwise_elem (p : Prim) (ty : ElemTy) (s : Scalar) (q : Value) (q0 : Scalar) (hqs : q.shape = [])
    (hqe : q.elems = [q0]) (hparamTyped : q.typed = true) (g : Scalar → Scalar) (hchk : p.checkOn ty q.ty = pure ())
    (hg : scalarBinop p s q0 = pure (g s)) (hgt : g s = .absent ∨ (g s).ty? = some (resultTy p ty q.ty)) :
    pointwise p { shape := [], ty, elems := [s] } q = pure { shape := [], ty := resultTy p ty q.ty, elems := [g s] } := by
  have hmk := Garo.Proofs.Reshape.mk'_typed_or_absent [] (resultTy p ty q.ty) [g s] (fun t ht => by
    simp at ht; subst ht; exact hgt)
  unfold pointwise
  simp only [hparamTyped, Bool.or_true, ↓reduceIte, hchk, hqe, Value.rank, hqs, List.length_nil, bne_self_eq_false,
    Bool.and_false, Bool.false_eq_true,
    pure_bind, List.zip_cons_cons, List.zip_nil_left, List.mapM_cons, List.mapM_nil, hg, hmk]
  rfl

/-- Each lane's elements are elements of the array, when the array is well formed. -/
theorem lanes_getD_lt (s : List Nat) (k : Nat) (es : List Scalar) (hk : k < s.length) (hwf : es.length = prodNat s)
    (t i : Nat) (ht : t < prodNat (s.take k) * prodNat (s.drop (k + 1))) (hi : i < s.getD k 0) :
    (t / prodNat (s.drop (k + 1)) * s.getD k 0 + i) * prodNat (s.drop (k + 1)) + t % prodNat (s.drop (k + 1))
      < es.length := by
  rw [hwf, prodNat_split s k hk]
  generalize prodNat (s.drop (k + 1)) = inner at *
  generalize prodNat (s.take k) = outer at *
  obtain ⟨_, hinner⟩ := pos_of_lt_mul ht
  exact idx_lt _ _ _ _ _ _ (by rw [Nat.div_lt_iff_lt_mul hinner]; exact ht) hi (Nat.mod_lt _ hinner)

theorem lanes_mem (s : List Nat) (k : Nat) (es : List Scalar) (hk : k < s.length) (hwf : es.length = prodNat s) :
    ∀ l ∈ lanes s k es, ∀ x ∈ l, x ∈ es := by
  intro l hl x hx
  rw [lanes_eq] at hl
  obtain ⟨t, ht, rfl⟩ := List.mem_map.mp hl
  obtain ⟨i, hi, rfl⟩ := List.mem_map.mp hx
  have hlt := lanes_getD_lt s k es hk hwf t i (List.mem_range.mp ht) (List.mem_range.mp hi)
  rw [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem hlt, Option.getD_some]
  exact List.getElem_mem hlt

theorem getD_map_of_lt (es : List Scalar) (g : Scalar → Scalar) (i : Nat) (h : i < es.length) :
    (es.map g).getD i .absent = g (es.getD i .absent) := by
  simp [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem h]

/-- Mapping the elements maps every lane, when the array is well formed. -/
theorem lanes_map (s : List Nat) (k : Nat) (es : List Scalar) (hk : k < s.length) (hwf : es.length = prodNat s)
    (g : Scalar → Scalar) : lanes s k (es.map g) = (lanes s k es).map (List.map g) := by
  rw [lanes_eq, lanes_eq, List.map_map]
  apply List.map_congr_left
  intro t ht
  simp only [Function.comp, List.map_map]
  apply List.map_congr_left
  intro i hi
  exact getD_map_of_lt es g _ (lanes_getD_lt s k es hk hwf t i (List.mem_range.mp ht) (List.mem_range.mp hi))

/-- A pointwise final on the lanes of any vowel is the primitive on every element. -/
theorem pointwise_lanes (p : Prim) (v : Vowel) (m : Value) (kk : Nat) (hv : laneAxis v m.rank = some kk)
    (hk : kk < m.shape.length) (hne : lanes m.shape kk m.elems ≠ []) (hwf : m.elems.length = prodNat m.shape)
    (q : Value) (q0 : Scalar) (hqs : q.shape = []) (hqe : q.elems = [q0]) (hparamTyped : q.typed = true)
    (g : Scalar → Scalar)
    (hchk : p.checkOn m.ty q.ty = pure ()) (hg : ∀ s ∈ m.elems, scalarBinop p s q0 = pure (g s))
    (hgt : ∀ s ∈ m.elems, g s = .absent ∨ (g s).ty? = some (resultTy p m.ty q.ty))
    (e : Nat → ElemTy → R (Option (List Nat × ElemTy))) (k : Option Bool)
    (ee : ElemTy → R (Option (List Nat × ElemTy))) :
    eachUnit (.lanes v) (.arr m) (pointwiseUnit p q) e k ee
      = pure (.arr { shape := m.shape, ty := resultTy p m.ty q.ty, elems := m.elems.map g }) := by
  have hlen := lanes_lane_length m.shape kk m.elems
  have hmem := lanes_mem m.shape kk m.elems hk hwf
  rw [each_lanes (c := [m.shape.getD kk 0]) (τ := resultTy p m.ty q.ty) v m kk hv hk hne (pointwiseUnit p q)
    (fun l => { shape := [l.length], ty := resultTy p m.ty q.ty, elems := l.map g })
    (fun l hl => by
      unfold pointwiseUnit
      simp only [Datum.asArray, pure_bind]
      rw [pointwise_lane p (Value.vector m.ty l) q q0 (by simp [Value.vector]) hqs hqe (Or.inl rfl) hparamTyped g hchk
        (fun s hs => hg s (hmem l hl s hs)) (fun s hs => hgt s (hmem l hl s hs))]
      rfl)
    (fun l hl => ⟨by rw [hlen l hl], rfl, by simp [prodNat_single, hlen l hl], fun s hs => by
      obtain ⟨t, ht, rfl⟩ := List.mem_map.mp hs; exact hgt t (hmem l hl t ht)⟩)]
  have hl : ((lanes m.shape kk m.elems).map fun l => l.map g) = lanes m.shape kk (m.elems.map g) :=
    (lanes_map m.shape kk m.elems hk hwf g).symm
  simp only [hl, assemble_lanes m.shape kk (m.elems.map g) hk (by simp [hwf])]

/-- A pointwise final on each element (ㅣ) is the primitive on every element. -/
theorem pointwise_elements (p : Prim) (m : Value) (hx : m.elems ≠ []) (q : Value) (q0 : Scalar)
    (hqs : q.shape = []) (hqe : q.elems = [q0]) (hparamTyped : q.typed = true) (g : Scalar → Scalar)
    (hchk : p.checkOn m.ty q.ty = pure ()) (hg : ∀ s ∈ m.elems, scalarBinop p s q0 = pure (g s))
    (hgt : ∀ s ∈ m.elems, g s = .absent ∨ (g s).ty? = some (resultTy p m.ty q.ty))
    (e : Nat → ElemTy → R (Option (List Nat × ElemTy))) (k : Option Bool)
    (ee : ElemTy → R (Option (List Nat × ElemTy))) :
    eachUnit .elements (.arr m) (pointwiseUnit p q) e k ee
      = pure (.arr { shape := m.shape, ty := resultTy p m.ty q.ty, elems := m.elems.map g }) := by
  rw [each_elements (c := []) (τ := resultTy p m.ty q.ty) m hx (pointwiseUnit p q)
    (fun s => { shape := [], ty := resultTy p m.ty q.ty, elems := [g s] })
    (fun s hs => by
      unfold pointwiseUnit elemUnit
      simp only [Datum.asArray, pure_bind]
      rw [pointwise_elem p m.ty s q q0 hqs hqe hparamTyped g hchk (hg s hs) (hgt s hs)]
      rfl)
    (fun s hs => ⟨rfl, rfl, rfl, fun t ht => by simp at ht; subst ht; exact hgt s hs⟩)]
  simp [flatMap_single]

/-- A pointwise final on the flat run (ㅡ, `.flat`) is the primitive on every element. -/
theorem pointwise_flat (p : Prim) (m : Value) (hns : m.shape ≠ []) (q : Value) (q0 : Scalar)
    (hqs : q.shape = []) (hqe : q.elems = [q0]) (hdataTy : m.typed = true ∨ m.ty = q.ty)
    (hparamTyped : q.typed = true) (g : Scalar → Scalar)
    (hchk : p.checkOn m.ty q.ty = pure ()) (hg : ∀ s ∈ m.elems, scalarBinop p s q0 = pure (g s))
    (hgt : ∀ s ∈ m.elems, g s = .absent ∨ (g s).ty? = some (resultTy p m.ty q.ty))
    (e : Nat → ElemTy → R (Option (List Nat × ElemTy))) (k : Option Bool)
    (ee : ElemTy → R (Option (List Nat × ElemTy))) :
    eachUnit .flat (.arr m) (pointwiseUnit p q) e k ee
      = pure (.arr { shape := m.shape, ty := resultTy p m.ty q.ty, elems := m.elems.map g }) := by
  rw [eachUnit.eq_def]
  unfold pointwiseUnit
  simp only [Datum.asArray, pure_bind]
  rw [pointwise_lane p m q q0 hns hqs hqe hdataTy hparamTyped g hchk hg hgt]
  rfl

/-- D39: a pointwise map final (긱 긴 긷 길 and their vowels) means the same at
every vowel. On a well-formed matrix with a scalar parameter, the final on each
element (ㅣ), on each row (ㅏ), on each column (ㅓ) and on the whole array (ㅡ)
is the primitive applied to every element, for a primitive that does not fail
on the matrix's elements and gives one type. The parameter has a type, and
the matrix has one or reads as the parameter's (D108): ㅡ hands the matrix
itself to the primitive, where a side with no type takes the other's, and the
evaluator gives data with no type the parameter's before it maps. -/
theorem pointwise_every_vowel (p : Prim) (m : Value) (r c : Nat) (hs : m.shape = [r, c]) (hr : 0 < r) (hc : 0 < c)
    (hwf : m.elems.length = r * c) (q : Value) (q0 : Scalar) (hqs : q.shape = []) (hqe : q.elems = [q0])
    (hdataTy : m.typed = true ∨ m.ty = q.ty) (hparamTyped : q.typed = true)
    (g : Scalar → Scalar) (hchk : p.checkOn m.ty q.ty = pure ())
    (hg : ∀ s ∈ m.elems, scalarBinop p s q0 = pure (g s))
    (hgt : ∀ s ∈ m.elems, g s = .absent ∨ (g s).ty? = some (resultTy p m.ty q.ty))
    (e : Nat → ElemTy → R (Option (List Nat × ElemTy))) (k : Option Bool)
    (ee : ElemTy → R (Option (List Nat × ElemTy))) :
    let res : R Datum := pure (.arr { shape := m.shape, ty := resultTy p m.ty q.ty, elems := m.elems.map g })
    eachUnit .elements (.arr m) (pointwiseUnit p q) e k ee = res ∧
      eachUnit (.lanes .trailing) (.arr m) (pointwiseUnit p q) e k ee = res ∧
      eachUnit (.lanes .leading) (.arr m) (pointwiseUnit p q) e k ee = res ∧
      eachUnit .flat (.arr m) (pointwiseUnit p q) e k ee = res := by
  have hwf' : m.elems.length = prodNat m.shape := by rw [hs, prodNat_two]; exact hwf
  have hx : m.elems ≠ [] := by
    intro h; rw [h] at hwf; simp at hwf; have := Nat.mul_pos hr hc; omega
  refine ⟨pointwise_elements p m hx q q0 hqs hqe hparamTyped g hchk hg hgt e k ee,
    pointwise_lanes p .trailing m 1 (by simp [Value.rank, hs, laneAxis]) (by simp [hs])
      (lanes_ne_nil_trailing m r c hs hr) hwf' q q0 hqs hqe hparamTyped g hchk hg hgt e k ee,
    pointwise_lanes p .leading m 0 rfl (by simp [hs]) (lanes_ne_nil_leading m r c hs hc) hwf' q q0 hqs hqe
      hparamTyped g hchk hg hgt e k ee,
    pointwise_flat p m (by simp [hs]) q q0 hqs hqe hdataTy hparamTyped g hchk hg hgt e k ee⟩

/-- 긱 긴 긷 길's primitives (max, min, +, ×) on two Ints. -/
def intPrim (p : Prim) (a b : Int) : Int :=
  match p with
  | .max => if a < b then b else a
  | .min => if a < b then a else b
  | .add => a + b
  | .mul => a * b
  | _ => 0

/-- The primitive against the Int b, on one element: an absent element stays absent. -/
def intPointwise (p : Prim) (b : Int) : Scalar → Scalar
  | .int a => .int (intPrim p a b)
  | _ => .absent

/-- D39 on Ints: 긱 b, 긴 b, 긷 b and 길 b on an Int matrix (its elements Ints
or absent) give the same matrix on ㅣ, ㅏ, ㅓ and ㅡ. -/
theorem pointwise_every_vowel_int (p : Prim) (hp : p = .max ∨ p = .min ∨ p = .add ∨ p = .mul) (m : Value)
    (r c : Nat) (hs : m.shape = [r, c]) (hr : 0 < r) (hc : 0 < c) (hwf : m.elems.length = r * c)
    (hty : m.ty = .int) (hint : ∀ s ∈ m.elems, s = .absent ∨ ∃ a, s = .int a) (b : Int)
    (e : Nat → ElemTy → R (Option (List Nat × ElemTy))) (k : Option Bool)
    (ee : ElemTy → R (Option (List Nat × ElemTy))) :
    let q := Value.scalar (.int b)
    let res : R Datum := pure (.arr { shape := m.shape, ty := .int, elems := m.elems.map (intPointwise p b) })
    eachUnit .elements (.arr m) (pointwiseUnit p q) e k ee = res ∧
      eachUnit (.lanes .trailing) (.arr m) (pointwiseUnit p q) e k ee = res ∧
      eachUnit (.lanes .leading) (.arr m) (pointwiseUnit p q) e k ee = res ∧
      eachUnit .flat (.arr m) (pointwiseUnit p q) e k ee = res := by
  have hrt : resultTy p m.ty (Value.scalar (.int b)).ty = .int := by
    rw [hty]; rcases hp with rfl | rfl | rfl | rfl <;> rfl
  have h := pointwise_every_vowel p m r c hs hr hc hwf (Value.scalar (.int b)) (.int b) rfl rfl
    (Or.inr (by rw [hty]; rfl)) rfl (intPointwise p b)
    (by rw [hty]; rcases hp with rfl | rfl | rfl | rfl <;> rfl)
    (fun s hs => by
      rcases hint s hs with rfl | ⟨a, rfl⟩
      · rfl
      · rcases hp with rfl | rfl | rfl | rfl <;> rfl)
    (fun s hs => by
      rw [hrt]
      rcases hint s hs with rfl | ⟨a, rfl⟩
      · exact Or.inl rfl
      · exact Or.inr rfl) e k ee
  simp only [hrt] at h
  exact h

end Garo.Proofs.Vowels
