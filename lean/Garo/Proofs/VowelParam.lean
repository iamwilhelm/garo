import Garo.Proofs.Vowels

/-!
# The vowel duality with a vector parameter (D106)

D102 proved that on a matrix, ㅓ is ㅏ on the transpose, transposed back, for
every per-lane function that gives each lane one shape and one type. For the
pointwise map finals (긱 긴 긷 길 and their vowels) it proved more, but only
with a scalar parameter: then the vowel does not matter at all
(`pointwise_every_vowel`).

A vector parameter has an axis, and the vowel picks it: `갇 [10, 20] m` adds
the vector along each row, `걷 [10, 20] m` down each column. So the vowels
differ, by design. What still holds is the duality itself:

- `pointwise_vectors`: a pointwise primitive on two vectors of one length is
  the primitive on each pair, the kernel `pointwiseUnit` runs on each lane.
- `pointwise_columns_is_transposed_rows`: 걷 q m = 맛 (갇 q (맛 m)), for a
  pointwise final with a vector parameter q, one entry per row of m: down each
  column of m is along each row of mᵀ, transposed back. This is D102's
  direction; the other follows by applying it to mᵀ.

NOTE: the conditions are D102's, with the scalar's replaced by the vector's.
The matrix is well formed (r × c elements) and has a lane on the axis the
right side cuts. The primitive does not fail on any element of m paired with
any element of q, and gives absent or the result type. The parameter is as
long as a lane: with another length, `pointwise` fails on the shapes, on both
sides alike, and the law says nothing.
-/

namespace Garo.Proofs.VowelParam

open Garo Garo.Core Garo.Proofs Garo.Proofs.Fusion Garo.Proofs.Lanes Garo.Proofs.Shape Garo.Proofs.UnitFusion Garo.Proofs.Vowels

/-- The primitive on each pair of two equal-length lists, when it succeeds on
every pair. -/
theorem mapM_zip_pairs (p : Prim) (l qs : List Scalar) (g : Scalar → Scalar → Scalar)
    (hg : ∀ s ∈ l, ∀ t ∈ qs, scalarBinop p s t = pure (g s t)) :
    (l.zip qs).mapM (fun (x : Scalar × Scalar) => scalarBinop p x.1 x.2) = pure (List.zipWith g l qs) := by
  induction l generalizing qs with
  | nil => rfl
  | cons s l ih =>
    cases qs with
    | nil => rfl
    | cons t qs =>
      simp only [List.zip_cons_cons, List.mapM_cons, List.zipWith_cons_cons]
      rw [hg s (by simp) t (by simp), ih qs (fun s' hs' t' ht' => hg s' (by simp [hs']) t' (by simp [ht']))]
      rfl

/-- A pointwise primitive on two vectors of one length is the primitive on
each pair (§3.1: equal shapes zip). -/
theorem pointwise_vectors (p : Prim) (ty qty : ElemTy) (l qs : List Scalar) (hlen : l.length = qs.length)
    (g : Scalar → Scalar → Scalar) (hchk : p.checkOn ty qty = pure ())
    (hg : ∀ s ∈ l, ∀ t ∈ qs, scalarBinop p s t = pure (g s t))
    (hgt : ∀ s ∈ l, ∀ t ∈ qs, g s t = .absent ∨ (g s t).ty? = some (resultTy p ty qty)) :
    pointwise p (Value.vector ty l) (Value.vector qty qs)
      = pure { shape := [l.length], ty := resultTy p ty qty, elems := List.zipWith g l qs } := by
  have hm := mapM_zip_pairs p l qs g hg
  have hmk := Garo.Proofs.Reshape.mk'_typed_or_absent [l.length] (resultTy p ty qty) (List.zipWith g l qs)
    (fun s hs => by
      obtain ⟨i, hi, rfl⟩ := List.mem_iff_getElem.mp hs
      rw [List.getElem_zipWith]
      exact hgt _ (List.getElem_mem _) _ (List.getElem_mem _))
  have hsh : ([l.length] == [qs.length]) = true := by simp [hlen]
  unfold pointwise
  simp only [Value.vector, hchk, Value.rank, List.length_cons, List.length_nil, bne_self_eq_false,
    ↓reduceIte, hsh, hm, pure_bind, hmk]
  split <;> rfl

/-- What the pointwise final gives a lane of m: the primitive on the lane's
elements paired with q's, a vector as long as the lane. -/
theorem pointwiseUnit_lane (p : Prim) (m : Value) (kk : Nat) (hk : kk < m.shape.length)
    (hwf : m.elems.length = prodNat m.shape) (qty : ElemTy) (qs : List Scalar)
    (hq : qs.length = m.shape.getD kk 0) (g : Scalar → Scalar → Scalar) (hchk : p.checkOn m.ty qty = pure ())
    (hg : ∀ s ∈ m.elems, ∀ t ∈ qs, scalarBinop p s t = pure (g s t))
    (hgt : ∀ s ∈ m.elems, ∀ t ∈ qs, g s t = .absent ∨ (g s t).ty? = some (resultTy p m.ty qty)) :
    ∀ l ∈ lanes m.shape kk m.elems,
      pointwiseUnit p (Value.vector qty qs) (.arr (Value.vector m.ty l)) none
        = pure (.arr { shape := [l.length], ty := resultTy p m.ty qty, elems := List.zipWith g l qs }) := by
  intro l hl
  have hmem := lanes_mem m.shape kk m.elems hk hwf l hl
  have hlen : l.length = qs.length := by rw [hq]; exact lanes_lane_length m.shape kk m.elems l hl
  unfold pointwiseUnit
  simp only [Datum.asArray, pure_bind]
  rw [pointwise_vectors p m.ty qty l qs hlen g hchk (fun s hs => hg s (hmem s hs))
    (fun s hs => hgt s (hmem s hs))]
  rfl

/-- That result is one shape and one type for every lane: a vector as long
as the lane. -/
theorem pointwiseUnit_typed (p : Prim) (m : Value) (kk : Nat) (hk : kk < m.shape.length)
    (hwf : m.elems.length = prodNat m.shape) (qty : ElemTy) (qs : List Scalar)
    (hq : qs.length = m.shape.getD kk 0) (g : Scalar → Scalar → Scalar)
    (hgt : ∀ s ∈ m.elems, ∀ t ∈ qs, g s t = .absent ∨ (g s t).ty? = some (resultTy p m.ty qty)) :
    ∀ l ∈ lanes m.shape kk m.elems,
      Typed [m.shape.getD kk 0] (resultTy p m.ty qty)
        { shape := [l.length], ty := resultTy p m.ty qty, elems := List.zipWith g l qs } := by
  intro l hl
  have hmem := lanes_mem m.shape kk m.elems hk hwf l hl
  have hll := lanes_lane_length m.shape kk m.elems l hl
  refine ⟨by rw [hll], rfl, by simp [prodNat_single, hll, hq], fun s hs => ?_⟩
  obtain ⟨i, hi, rfl⟩ := List.mem_iff_getElem.mp hs
  rw [List.getElem_zipWith]
  exact hgt _ (hmem _ (List.getElem_mem _)) _ (List.getElem_mem _)

/-- D39 with a vector parameter: down each column (ㅓ) is along each row (ㅏ)
of the transpose, transposed back. For 걷: `걷 q m = 맛 (갇 q (맛 m))`, with q
with one entry per row of m (its length is r, m's row count). -/
theorem pointwise_columns_is_transposed_rows (p : Prim) (m : Value) (r c : Nat) (hs : m.shape = [r, c])
    (hc : 0 < c) (hwf : m.elems.length = r * c) (qty : ElemTy) (qs : List Scalar) (hq : qs.length = r)
    (g : Scalar → Scalar → Scalar) (hchk : p.checkOn m.ty qty = pure ())
    (hg : ∀ s ∈ m.elems, ∀ t ∈ qs, scalarBinop p s t = pure (g s t))
    (hgt : ∀ s ∈ m.elems, ∀ t ∈ qs, g s t = .absent ∨ (g s t).ty? = some (resultTy p m.ty qty)) (e : Value)
    (e₁ e₂ : Nat → ElemTy → R (Option (List Nat × ElemTy))) (k₁ k₂ : Option Bool)
    (ee₁ ee₂ : ElemTy → R (Option (List Nat × ElemTy))) :
    (reshapeAxes .transpose .trailing m e >>= fun y =>
        eachUnit (.lanes .trailing) (.arr y) (pointwiseUnit p (Value.vector qty qs)) e₂ k₂ ee₂ >>=
        fun d => d.asArray "shape" >>= fun z => reshapeAxes .transpose .trailing z e >>= fun t => pure (Datum.arr t))
      = eachUnit (.lanes .leading) (.arr m) (pointwiseUnit p (Value.vector qty qs)) e₁ k₁ ee₁ := by
  have hk : 0 < m.shape.length := by simp [hs]
  have hwf' : m.elems.length = prodNat m.shape := by rw [hs, prodNat_two]; exact hwf
  have hq' : qs.length = m.shape.getD 0 0 := by simp [hs, hq]
  have hT := pointwiseUnit_typed p m 0 hk hwf' qty qs hq' g hgt
  rw [show m.shape.getD 0 0 = r by simp [hs]] at hT
  exact lanes_leading_is_transposed_trailing m r c r hs hc (pointwiseUnit p (Value.vector qty qs))
    (fun l => { shape := [l.length], ty := resultTy p m.ty qty, elems := List.zipWith g l qs })
    (pointwiseUnit_lane p m 0 hk hwf' qty qs hq' g hchk hg hgt) hT e e₁ e₂ k₁ k₂ ee₁ ee₂

end Garo.Proofs.VowelParam
