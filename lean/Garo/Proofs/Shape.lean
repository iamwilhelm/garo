import Garo.Proofs.Lanes

/-
§6.5's shape laws, proved about the shape kernels: `reshapeAxes` (split 망,
merge 맏, transpose 맛) in `Garo/Core/Data.lean`, `permute` in
`Garo/Core/Index.lean`, and the gather pad (막) and trim (만) run
(`gatherAlong` at `padPositions` and `trimPositions`).

- **Split and merge are inverses** on ㅏ's and ㅓ's axes, whatever the other
  axes are: `merge_split_trailing` (`맏 (망 [r, c] v) = v` on the last axis),
  `split_merge_trailing` (`망 [r, c] (맏 m) = m` on the last two), and their ㅓ
  forms on the first axes. On the flat run (ㅡ) they hold for a vector
  (`merge_split_whole`) and an r × c matrix (`split_merge_whole`).
- **Transpose is an involution** on every vowel, at every rank it accepts
  (`transpose_twice`, `transpose_twice_whole`). It rests on
  `permute_permute`: permuting a well-formed array's axes twice by any
  involution of the axes gives it back.
- **Trim undoes pad** along any axis (`trim_after_pad`, `pad_then_trim`), and on
  the flat run of a vector (`pad_then_trim_flat`). A gather computes its
  result, so an array with no type yet (`[]`) comes back typed (D108).

NOTE: the conditions are part of the result.

- **Well-formed arrays**: an array of shape s holds `prodNat s` elements. The
  kernels read positions past the end as absent, so on a malformed array
  transpose and pad can invent cells.
- **The dimensions fit**: a split's dimensions multiply to the axis's length,
  and pad's length is at least the axis's (D49.3). Otherwise the first step
  fails and there is nothing to undo.
- **Rank**: transposing ㅏ or ㅓ needs two axes; ㅡ needs one.
- ㅡ's split, merge, pad and trim read the flat run, so they give back a
  vector or the dimensions given, not the array's own shape: `믄 4 (믁 6 m)`
  flattens a 2 × 2 matrix, and `믕 [2, 3] (믇 x)` gives a [2, 3, 1] array back
  as [2, 3].

The laws are about the kernels. The evaluator around them reads the
operand and the length parameter, and is not covered.

How: a row-major position and its multi-index are inverses (`encode_digit`,
`digit_encode`), and `permute`'s source position is a sum that an involution
reindexes (`sumR_involution`, from `List.Perm.foldl_eq'`). Pad and trim
resize each lane (`gatherAlong_iota`), and `lanes` and `assemble` are
inverses (`Garo.Proofs.Lanes`).
-/
namespace Garo.Proofs.Shape

open Garo Garo.Core Garo.Proofs.Fusion Garo.Proofs.Lanes

/-! ### Split and merge -/

theorem countOf_nat (w : String) (r : Nat) : countOf w 0 (.int (r : Int)) = pure r := by
  simp [countOf]

/-- 망's dimensions, as a vector of Ints. -/
def dimsVec (ds : List Nat) : Value := Value.vector .int (ds.map fun d => .int (Int.ofNat d))

/-- §6.5: merging the axes a split made gives the value back, `맏 (망 [r, c] v) = v`,
on the last axis (ㅏ). -/
theorem merge_split_trailing (x : Value) (s : List Nat) (n r c : Nat) (hs : x.shape = s ++ [n]) (hrc : r * c = n)
    (e : Value) :
    (reshapeAxes .split .trailing x (dimsVec [r, c]) >>= fun y => reshapeAxes .merge .trailing y e) = pure x := by
  have hne : x.shape ≠ [] := by simp [hs]
  simp (config := { decide := true }) [reshapeAxes, needsAxis, Value.isScalar, dimsVec, Value.vector, Value.rank,
    hs, prodNat, countOf_nat, hrc, needsRank]
  obtain ⟨sh, ty, es⟩ := x
  simp only at hs
  subst hs
  simp [show ¬ (s.length + 2 < 2) by omega]

/-- `망 [r, c] (맏 m) = m` on the last two axes (ㅏ). -/
theorem split_merge_trailing (x : Value) (s : List Nat) (r c : Nat) (hs : x.shape = s ++ [r, c]) (e : Value) :
    (reshapeAxes .merge .trailing x e >>= fun y => reshapeAxes .split .trailing y (dimsVec [r, c])) = pure x := by
  obtain ⟨sh, ty, es⟩ := x
  simp only at hs
  subst hs
  simp (config := { decide := true }) [reshapeAxes, needsAxis, Value.isScalar, dimsVec, Value.vector, Value.rank,
    prodNat, countOf_nat, needsRank, show ¬ (s.length + 2 < 2) by omega]

/-- The same on the first axis (ㅓ). -/
theorem merge_split_leading (x : Value) (s : List Nat) (n r c : Nat) (hs : x.shape = n :: s) (hrc : r * c = n)
    (e : Value) :
    (reshapeAxes .split .leading x (dimsVec [r, c]) >>= fun y => reshapeAxes .merge .leading y e) = pure x := by
  obtain ⟨sh, ty, es⟩ := x
  simp only at hs
  subst hs
  simp (config := { decide := true }) [reshapeAxes, needsAxis, Value.isScalar, dimsVec, Value.vector, Value.rank,
    prodNat, countOf_nat, needsRank, hrc, show ¬ (s.length + 1 + 1 < 2) by omega]

theorem split_merge_leading (x : Value) (s : List Nat) (r c : Nat) (hs : x.shape = r :: c :: s) (e : Value) :
    (reshapeAxes .merge .leading x e >>= fun y => reshapeAxes .split .leading y (dimsVec [r, c])) = pure x := by
  obtain ⟨sh, ty, es⟩ := x
  simp only at hs
  subst hs
  simp (config := { decide := true }) [reshapeAxes, needsAxis, Value.isScalar, dimsVec, Value.vector, Value.rank,
    prodNat, countOf_nat, needsRank, show ¬ (s.length + 1 + 1 < 2) by omega]

/-- On the flat run (ㅡ): splitting the elements into [r, c] and merging all
axes gives the vector back. -/
theorem merge_split_whole (x : Value) (n r c : Nat) (hs : x.shape = [n]) (hlen : x.elems.length = n)
    (hrc : r * c = n) (e : Value) :
    (reshapeAxes .split .whole x (dimsVec [r, c]) >>= fun y => reshapeAxes .merge .whole y e) = pure x := by
  obtain ⟨sh, ty, es⟩ := x
  simp only at hs hlen
  subst hs
  simp (config := { decide := true }) [reshapeAxes, needsAxis, Value.isScalar, dimsVec, Value.vector, Value.rank,
    prodNat, countOf_nat, hrc, hlen]

/-- And merging all of an r × c matrix's axes, then splitting the run into [r, c],
gives the matrix back. -/
theorem split_merge_whole (x : Value) (r c : Nat) (hs : x.shape = [r, c]) (hlen : x.elems.length = r * c)
    (e : Value) :
    (reshapeAxes .merge .whole x e >>= fun y => reshapeAxes .split .whole y (dimsVec [r, c])) = pure x := by
  obtain ⟨sh, ty, es⟩ := x
  simp only at hs hlen
  subst hs
  simp (config := { decide := true }) [reshapeAxes, needsAxis, Value.isScalar, dimsVec, Value.vector, Value.rank,
    prodNat, countOf_nat, hlen]

/-! ### Transpose -/

theorem prodNat_cons (d : Nat) (s : List Nat) : prodNat (d :: s) = d * prodNat s := by
  have h := prodNat_append [d] s
  simpa [prodNat] using h

/-- A sum over `0 … n − 1`, folded the way `permute` folds a source position. -/
def sumR (n : Nat) (f : Nat → Nat) : Nat := (List.range n).foldl (fun acc i => acc + f i) 0

theorem foldl_add_init (l : List Nat) (f : Nat → Nat) (a : Nat) :
    l.foldl (fun acc i => acc + f i) a = a + l.foldl (fun acc i => acc + f i) 0 := by
  induction l generalizing a with
  | nil => simp
  | cons y ys ih => simp only [List.foldl_cons]; rw [ih, ih (0 + f y)]; omega

theorem sumR_succ_left (n : Nat) (f : Nat → Nat) : sumR (n + 1) f = f 0 + sumR n (fun i => f (i + 1)) := by
  simp only [sumR, List.range_succ_eq_map, List.foldl_cons, List.foldl_map, Nat.succ_eq_add_one]
  rw [foldl_add_init]; omega

theorem sumR_congr (n : Nat) (f g : Nat → Nat) (h : ∀ i < n, f i = g i) : sumR n f = sumR n g := by
  unfold sumR
  have : ∀ (l : List Nat) (a : Nat), (∀ i ∈ l, f i = g i) →
      l.foldl (fun acc i => acc + f i) a = l.foldl (fun acc i => acc + g i) a := by
    intro l
    induction l with
    | nil => simp
    | cons y ys ih =>
      intro a hl
      simp only [List.foldl_cons]
      rw [hl y (by simp)]
      exact ih _ (fun i hi => hl i (by simp [hi]))
  exact this _ _ (fun i hi => h i (List.mem_range.mp hi))

/-- Reindexing a sum by an involution of `0 … n − 1`. -/
theorem sumR_involution (n : Nat) (p : Nat → Nat) (hlt : ∀ i < n, p i < n) (hinv : ∀ i < n, p (p i) = i)
    (f : Nat → Nat) : sumR n f = sumR n (fun i => f (p i)) := by
  have hperm : ((List.range n).map p).Perm (List.range n) := by
    rw [List.perm_ext_iff_of_nodup]
    · intro a
      simp only [List.mem_map, List.mem_range]
      constructor
      · rintro ⟨i, hi, rfl⟩; exact hlt i hi
      · intro ha; exact ⟨p a, hlt a ha, hinv a ha⟩
    · rw [List.Nodup, List.pairwise_map]
      refine List.Pairwise.imp_of_mem ?_ List.nodup_range
      intro a b ha hb hab heq
      apply hab
      rw [← hinv a (List.mem_range.mp ha), ← hinv b (List.mem_range.mp hb), heq]
    · exact List.nodup_range
  unfold sumR
  rw [← List.foldl_map (f := p) (g := fun acc i => acc + f i)]
  exact (hperm.foldl_eq' (fun _ _ _ _ z => by omega) 0).symm

/-! ### Row-major positions -/

/-- How far apart neighbors along axis j are, in row-major order. -/
def stride (s : List Nat) (j : Nat) : Nat := prodNat (s.drop (j + 1))

/-- Position `idx`'s index along axis i, in shape s (what `permute` calls a coordinate). -/
def digit (s : List Nat) (idx i : Nat) : Nat := idx / stride s i % s.getD i 1

/-- The position of the multi-index m in shape s. -/
def encode (s : List Nat) (m : Nat → Nat) : Nat := sumR s.length (fun i => m i * stride s i)

theorem stride_cons_zero (d : Nat) (s : List Nat) : stride (d :: s) 0 = prodNat s := by simp [stride]
theorem stride_cons_succ (d : Nat) (s : List Nat) (i : Nat) : stride (d :: s) (i + 1) = stride s i := by
  simp [stride]
theorem digit_cons_succ (d : Nat) (s : List Nat) (idx i : Nat) : digit (d :: s) idx (i + 1) = digit s idx i := by
  simp [digit, stride_cons_succ]

theorem encode_cons (d : Nat) (s : List Nat) (m : Nat → Nat) :
    encode (d :: s) m = m 0 * prodNat s + encode s (fun i => m (i + 1)) := by
  simp only [encode, List.length_cons, sumR_succ_left, stride_cons_zero, stride_cons_succ]

/-- Decoding then encoding a position gives it back, modulo the shape's size. -/
theorem encode_digit (s : List Nat) (idx : Nat) : encode s (digit s idx) = idx % prodNat s := by
  induction s with
  | nil => simp [encode, sumR, prodNat, Nat.mod_one]
  | cons d s ih =>
    rw [encode_cons]
    simp only [digit_cons_succ]
    rw [ih]
    simp only [digit, stride_cons_zero, List.getD_cons_zero, prodNat_cons]
    rw [Nat.mul_comm d, Nat.mod_mul]
    rw [Nat.mul_comm]; omega

/-- A multi-index inside the shape encodes to a position inside it. -/
theorem encode_lt (s : List Nat) (m : Nat → Nat) (hm : ∀ i < s.length, m i < s.getD i 1) :
    encode s m < prodNat s := by
  induction s generalizing m with
  | nil => simp [encode, sumR, prodNat]
  | cons d s ih =>
    rw [encode_cons, prodNat_cons]
    have h0 : m 0 < d := by simpa using hm 0 (by simp)
    have hr : encode s (fun i => m (i + 1)) < prodNat s :=
      ih _ (fun i hi => by simpa using hm (i + 1) (by simp; omega))
    calc m 0 * prodNat s + encode s (fun i => m (i + 1)) < m 0 * prodNat s + prodNat s := by omega
      _ = (m 0 + 1) * prodNat s := by rw [Nat.succ_mul]
      _ ≤ d * prodNat s := Nat.mul_le_mul_right _ h0

/-- Adding whole copies of the shape's size doesn't change a digit. -/
theorem digit_add_mul (s : List Nat) (k e i : Nat) (hi : i < s.length) :
    digit s (k * prodNat s + e) i = digit s e i := by
  induction s generalizing k i with
  | nil => simp at hi
  | cons d s ih =>
    cases i with
    | zero =>
      simp only [digit, stride_cons_zero, List.getD_cons_zero, prodNat_cons]
      have hpos : 0 < prodNat s ∨ prodNat s = 0 := by omega
      rcases hpos with hpos | hz
      · rw [show k * (d * prodNat s) + e = e + (k * d) * prodNat s by rw [Nat.mul_assoc]; omega]
        rw [Nat.add_mul_div_right _ _ hpos, Nat.add_mul_mod_self_right]
      · simp [hz]
    | succ i =>
      simp only [digit_cons_succ, prodNat_cons]
      rw [show k * (d * prodNat s) = (k * d) * prodNat s by rw [Nat.mul_assoc]]
      exact ih (k * d) i (by simpa using hi)

/-- Encoding then decoding a multi-index inside the shape gives it back. -/
theorem digit_encode (s : List Nat) (m : Nat → Nat) (hm : ∀ i < s.length, m i < s.getD i 1) :
    ∀ i < s.length, digit s (encode s m) i = m i := by
  induction s generalizing m with
  | nil => intro i hi; simp at hi
  | cons d s ih =>
    intro i hi
    have hr : encode s (fun i => m (i + 1)) < prodNat s :=
      encode_lt s _ (fun i hi => by simpa using hm (i + 1) (by simp; omega))
    rw [encode_cons]
    cases i with
    | zero =>
      have h0 : m 0 < d := by simpa using hm 0 (by simp)
      simp only [digit, stride_cons_zero, List.getD_cons_zero]
      have hpos : 0 < prodNat s := by omega
      rw [Nat.add_comm, Nat.add_mul_div_right _ _ hpos, Nat.div_eq_of_lt hr, Nat.zero_add, Nat.mod_eq_of_lt h0]
    | succ i =>
      rw [digit_cons_succ, digit_add_mul s _ _ i (by simpa using hi)]
      exact ih _ (fun j hj => by simpa using hm (j + 1) (by simp; omega)) i (by simpa using hi)

/-! ### `permute` -/

/-- What `permute` does with its fold and its coordinate list, in the terms above:
the element at position idx of the result is x's element at the source position. -/
theorem permute_eq (x : Value) (perm : List Nat) (hlen : perm.length = x.shape.length)
    (hlt : ∀ i < perm.length, perm.getD i 0 < perm.length) :
    permute x perm =
      { x with
        shape := perm.map (x.shape.getD · 0)
        elems := (List.range (prodNat (perm.map (x.shape.getD · 0)))).map (fun idx =>
          x.elems.getD (sumR perm.length (fun i =>
            digit (perm.map (x.shape.getD · 0)) idx i * stride x.shape (perm.getD i 0))) .absent) } := by
  simp only [permute, Value.rank]
  congr 1
  apply List.map_congr_left
  intro idx _
  rw [Array.getD_eq_getD_getElem?, List.getElem?_toArray, ← List.getD_eq_getElem?_getD]
  congr 1
  change sumR _ _ = sumR _ _
  apply sumR_congr
  intro i hi
  have hp : perm[i] < x.shape.length := by
    have := hlt i hi
    simp [List.getD_eq_getElem?_getD, hi] at this
    omega
  simp [digit, stride, List.getD_eq_getElem?_getD, hi, hp]

/-- A shape with at least one position has no zero-length axis. -/
theorem getD_pos_of_prodNat_pos (s : List Nat) (h : 0 < prodNat s) : ∀ i < s.length, 0 < s.getD i 1 := by
  induction s with
  | nil => intro i hi; simp at hi
  | cons d s ih =>
    rw [prodNat_cons] at h
    have hd : 0 < d := Nat.pos_of_mul_pos_right h
    have hs : 0 < prodNat s := Nat.pos_of_mul_pos_left h
    intro i hi
    cases i with
    | zero => simpa using hd
    | succ i => simpa using ih hs i (by simpa using hi)

/-- §6.5: permuting a well-formed array's axes twice by an involution gives it back.
Transpose (맛, 멋, 믓) is such a permutation on every vowel. -/
theorem permute_permute (x : Value) (perm : List Nat) (hlen : perm.length = x.shape.length)
    (hlt : ∀ i < perm.length, perm.getD i 0 < perm.length)
    (hinv : ∀ i < perm.length, perm.getD (perm.getD i 0) 0 = i)
    (hwf : x.elems.length = prodNat x.shape) :
    permute (permute x perm) perm = x := by
  obtain ⟨s, ty, es, tp⟩ := x
  simp only at hlen hwf
  -- The permuted shape, read at j, is s at perm j.
  have hgs : ∀ j < perm.length, (perm.map (s.getD · 0)).getD j 1 = s.getD (perm.getD j 0) 1 := by
    intro j hj
    have hp := hlt j hj
    simp only [List.getD_eq_getElem?_getD, List.getElem?_map, List.getElem?_eq_getElem hj, Option.map_some,
      Option.getD_some] at hp ⊢
    rw [List.getElem?_eq_getElem (by omega)]; rfl
  have hshape : perm.map ((perm.map (s.getD · 0)).getD · 0) = s := by
    apply List.ext_getElem (by simp [hlen])
    intro j h1 h2
    have hj : j < perm.length := by simpa using h1
    have hp := hlt j hj
    have hpp := hinv j hj
    simp only [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem hj, Option.getD_some] at hp hpp
    rw [List.getElem?_eq_getElem hp, Option.getD_some] at hpp
    simp only [List.getElem_map, List.getD_eq_getElem?_getD, List.getElem?_map, List.getElem?_eq_getElem hp,
      Option.map_some, Option.getD_some, hpp, List.getElem?_eq_getElem h2]
  rw [permute_eq ⟨s, ty, es, tp⟩ perm hlen hlt]
  rw [permute_eq _ perm (by simp [hlen]) hlt]
  simp only
  rw [hshape]
  congr 1
  apply List.ext_getElem (by simp [hwf])
  intro n h1 h2
  have hn : n < prodNat s := by simpa using h1
  have hpos := getD_pos_of_prodNat_pos s (by omega)
  simp only [List.getElem_map, List.getElem_range]
  -- The middle position, where the first permute put element n.
  have hmid : sumR perm.length (fun i => digit s n i * stride (perm.map (s.getD · 0)) (perm.getD i 0)) =
      encode (perm.map (s.getD · 0)) (fun j => digit s n (perm.getD j 0)) := by
    rw [sumR_involution perm.length (perm.getD · 0) hlt hinv]
    simp only [encode, List.length_map]
    apply sumR_congr
    intro j hj
    rw [hinv j hj]
  have hbound : ∀ j < (perm.map (s.getD · 0)).length,
      digit s n (perm.getD j 0) < (perm.map (s.getD · 0)).getD j 1 := by
    intro j hj
    rw [List.length_map] at hj
    rw [hgs j hj]
    exact Nat.mod_lt _ (hpos _ (by have := hlt j hj; omega))
  have hlt' := encode_lt _ _ hbound
  have hdig := digit_encode _ _ hbound
  rw [hmid, List.getD_eq_getElem?_getD, List.getElem?_map, List.getElem?_range hlt', Option.map_some,
    Option.getD_some]
  -- The source position of the middle one is n.
  have hsrc : sumR perm.length (fun i => digit (perm.map (s.getD · 0))
      (encode (perm.map (s.getD · 0)) (fun j => digit s n (perm.getD j 0))) i * stride s (perm.getD i 0)) = n := by
    rw [sumR_congr perm.length _ (fun i => digit s n (perm.getD i 0) * stride s (perm.getD i 0))
      (fun i hi => by rw [hdig i (by simpa using hi)])]
    rw [← sumR_involution perm.length (perm.getD · 0) hlt hinv (fun j => digit s n j * stride s j)]
    have := encode_digit s n
    simp only [encode, ← hlen] at this
    rw [this, Nat.mod_eq_of_lt hn]
  rw [hsrc, List.getD_eq_getElem?_getD, List.getElem?_eq_getElem h2, Option.getD_some]

/-- The same, for a permutation given as a function on `0 … r − 1`. -/
theorem permute_permute_fn (x : Value) (f : Nat → Nat) (hlt : ∀ i < x.shape.length, f i < x.shape.length)
    (hinv : ∀ i < x.shape.length, f (f i) = i) (hwf : x.elems.length = prodNat x.shape) :
    permute (permute x ((List.range x.shape.length).map f)) ((List.range x.shape.length).map f) = x := by
  have hget : ∀ i < x.shape.length, ((List.range x.shape.length).map f).getD i 0 = f i := by
    intro i hi; simp [List.getD_eq_getElem?_getD, hi]
  apply permute_permute x _ (by simp) _ _ hwf
  · intro i hi
    simp only [List.length_map, List.length_range] at hi ⊢
    rw [hget i hi]; exact hlt i hi
  · intro i hi
    simp only [List.length_map, List.length_range] at hi
    rw [hget i hi, hget (f i) (hlt i hi), hinv i hi]

/-- ㅡ's permutation, every axis reversed. -/
theorem reverse_range_eq (r : Nat) : (List.range r).reverse = (List.range r).map (fun i => r - 1 - i) := by
  apply List.ext_getElem (by simp)
  intro i h1 h2
  simp only [List.length_reverse, List.length_range] at h1
  simp [List.getElem_reverse]

/-- ㅓ's permutation, the first two axes swapped. -/
theorem swap_leading_eq (r : Nat) (hr : 2 ≤ r) :
    [1, 0] ++ (List.range r).drop 2 = (List.range r).map (fun i => if i = 0 then 1 else if i = 1 then 0 else i) := by
  apply List.ext_getElem (by simp; omega)
  intro i h1 h2
  rcases i with _ | _ | i
  · simp
  · simp
  · simp only [List.length_map, List.length_range] at h2
    simp [List.getElem_drop]
    omega

/-- ㅏ's (and every other vowel's), the last two axes swapped. -/
theorem swap_trailing_eq (r : Nat) (hr : 2 ≤ r) :
    List.range (r - 2) ++ [r - 1, r - 2] =
      (List.range r).map (fun i => if i = r - 2 then r - 1 else if i = r - 1 then r - 2 else i) := by
  apply List.ext_getElem (by simp; omega)
  intro i h1 h2
  simp only [List.length_map, List.length_range] at h2
  by_cases hi : i < r - 2
  · rw [List.getElem_append_left (by simpa using hi)]
    simp only [List.getElem_range, List.getElem_map]
    simp [show i ≠ r - 2 by omega, show i ≠ r - 1 by omega]
  · rw [List.getElem_append_right (by simpa using hi)]
    have : i = r - 2 ∨ i = r - 1 := by omega
    rcases this with rfl | rfl
    · simp
    · simp [show r - 1 - (r - 2) = 1 by omega]; omega

/-- The axis permutation each vowel's transpose applies (`reshapeAxes`). -/
def transPerm (v : Vowel) (r : Nat) : List Nat :=
  match v with
  | .whole => (List.range r).reverse
  | .leading => [1, 0] ++ (List.range r).drop 2
  | _ => List.range (r - 2) ++ [r - 1, r - 2]

theorem transpose_eq (v : Vowel) (x : Value) (e : Value) (hr : 2 ≤ x.shape.length) :
    reshapeAxes .transpose v x e = pure (permute x (transPerm v x.shape.length)) := by
  have hns : x.isScalar = false := by
    simp [Value.isScalar]; intro h; simp [h] at hr
  have hrk : ¬ x.shape.length < 2 := by omega
  cases v <;> simp [reshapeAxes, needsAxis, needsRank, hns, Value.rank, hrk, transPerm]

/-- `transPerm` as a function on axes. -/
def transFn (v : Vowel) (r : Nat) (i : Nat) : Nat :=
  match v with
  | .whole => r - 1 - i
  | .leading => if i = 0 then 1 else if i = 1 then 0 else i
  | _ => if i = r - 2 then r - 1 else if i = r - 1 then r - 2 else i

theorem transPerm_eq_map (v : Vowel) (r : Nat) (hr : 2 ≤ r) :
    transPerm v r = (List.range r).map (transFn v r) := by
  cases v <;> simp only [transPerm] <;>
    first | exact reverse_range_eq r | exact swap_leading_eq r hr | exact swap_trailing_eq r hr

theorem transFn_lt (v : Vowel) (r : Nat) (hr : 2 ≤ r) : ∀ i < r, transFn v r i < r := by
  intro i hi
  cases v <;> simp only [transFn] <;> (try split) <;> (try split) <;> omega

theorem transFn_inv (v : Vowel) (r : Nat) (hr : 2 ≤ r) : ∀ i < r, transFn v r (transFn v r i) = i := by
  intro i hi
  cases v <;> simp only [transFn] <;> (repeat' split) <;> omega

/-- §6.5: `맛.맛 x = x`, and likewise 멋 and 믓, on a well-formed array of rank 2 or more. -/
theorem transpose_twice (v : Vowel) (x : Value) (e : Value) (hr : 2 ≤ x.shape.length)
    (hwf : x.elems.length = prodNat x.shape) :
    (reshapeAxes .transpose v x e >>= fun y => reshapeAxes .transpose v y e) = pure x := by
  rw [transpose_eq v x e hr, pure_bind]
  have hlen : (permute x (transPerm v x.shape.length)).shape.length = x.shape.length := by
    simp [permute, transPerm_eq_map v _ hr]
  rw [transpose_eq v _ e (by omega), hlen, transPerm_eq_map v _ hr]
  congr 1
  exact permute_permute_fn x (transFn v x.shape.length) (transFn_lt v _ hr) (transFn_inv v _ hr) hwf

/-- 믓 reverses every axis, so it needs only one: `믓.믓 x = x` on a vector too. -/
theorem transpose_twice_whole (x : Value) (e : Value) (hr : 1 ≤ x.shape.length)
    (hwf : x.elems.length = prodNat x.shape) :
    (reshapeAxes .transpose .whole x e >>= fun y => reshapeAxes .transpose .whole y e) = pure x := by
  have hstep : ∀ y : Value, 1 ≤ y.shape.length →
      reshapeAxes .transpose .whole y e = pure (permute y (List.range y.shape.length).reverse) := by
    intro y hy
    have hns : y.isScalar = false := by
      simp [Value.isScalar]; intro h; simp [h] at hy
    simp [reshapeAxes, needsAxis, hns, Value.rank]
  rw [hstep x hr, pure_bind]
  have hlen : (permute x (List.range x.shape.length).reverse).shape.length = x.shape.length := by
    simp [permute]
  rw [hstep _ (by omega), hlen, reverse_range_eq]
  congr 1
  exact permute_permute_fn x _ (fun i hi => by omega) (fun i hi => by omega) hwf

/-! ### Gathering at `0 … p − 1`: what pad (막) and trim (만) gather at -/

/-- A lane read at positions `0 … p − 1`: cut to p, or padded with absent cells. -/
def resize (p : Nat) (lane : List Scalar) : List Scalar := (List.range p).map (lane.getD · .absent)

theorem resize_length (p : Nat) (lane : List Scalar) : (resize p lane).length = p := by simp [resize]

theorem resize_resize (p : Nat) (lane : List Scalar) (hp : lane.length ≤ p) :
    resize lane.length (resize p lane) = lane := by
  apply List.ext_getElem (by simp [resize])
  intro i h1 h2
  have hi : i < lane.length := by simpa [resize] using h1
  simp [resize, List.getD_eq_getElem?_getD, List.getElem?_range (show i < p by omega), hi]

theorem positionsIn_iota (n p : Nat) :
    positionsIn n (iota [p]) = pure ((List.range p).map fun i => if i < n then some i else none) := by
  simp only [positionsIn, iota, prodNat_single, List.mapM_map]
  rw [show (inside n ∘ fun i => Scalar.int (Int.ofNat i)) = fun i => pure (if i < n then some i else none) from ?_]
  · exact List.mapM_pure
  · funext i
    simp [inside]

/-- Gathering along axis k at `0 … p − 1` resizes every lane to p. -/
theorem gatherAlong_iota (x : Value) (k p : Nat) (hk : k < x.shape.length) :
    gatherAlong (some k) x (iota [p]) =
      pure { shape := (assemble x.shape k [p] ((lanes x.shape k x.elems).map (resize p))).1, ty := x.ty,
             elems := (assemble x.shape k [p] ((lanes x.shape k x.elems).map (resize p))).2 } := by
  have hns : x.isScalar = false := by
    simp [Value.isScalar]; intro h; simp [h] at hk
  simp only [gatherAlong, needsAxis, hns, Bool.false_eq_true, ↓reduceIte, pure_bind]
  rw [show (iota [p]).shape = [p] from rfl]
  rw [mapM_eq_pure_map _ (resize p) _ (fun lane _ => ?_), pure_bind]
  rw [positionsIn_iota, pure_bind, List.map_map]
  congr 1
  apply List.map_congr_left
  intro i _
  by_cases h : i < lane.length <;> simp [h, List.getD_eq_getElem?_getD, Array.getD_eq_getD_getElem?]

/-- §6.5: `만 n (막 p x) = x` along axis k: padding axis k from n to p, then trimming
it back to n, gives the array back. A gather computes its result, so the array
comes back typed: `[]` has no element type yet, and `만 0 (막 2 [])` is an empty
Int array (D108). -/
theorem trim_after_pad (x : Value) (k p : Nat) (hk : k < x.shape.length) (hp : x.shape.getD k 0 ≤ p)
    (hwf : x.elems.length = prodNat x.shape) :
    (gatherAlong (some k) x (iota [p]) >>= fun y => gatherAlong (some k) y (iota [x.shape.getD k 0])) =
      pure { x with typed := true } := by
  rw [gatherAlong_iota x k p hk, pure_bind]
  have hys := assemble_shape x.shape k p hk ((lanes x.shape k x.elems).map (resize p))
  have hk' : k < (assemble x.shape k [p] ((lanes x.shape k x.elems).map (resize p))).1.length := by
    rw [hys]; simp; omega
  rw [gatherAlong_iota _ k _ hk']
  simp only
  rw [lanes_assemble x.shape k p hk _ (by simp [lanes_length])
    (fun l hl => by obtain ⟨l0, _, rfl⟩ := List.mem_map.mp hl; exact resize_length _ _)]
  rw [List.map_map]
  have hl : (lanes x.shape k x.elems).map (resize (x.shape.getD k 0) ∘ resize p) = lanes x.shape k x.elems := by
    conv => rhs; rw [← List.map_id (lanes x.shape k x.elems)]
    apply List.map_congr_left
    intro lane hlane
    have hll := lanes_lane_length x.shape k x.elems lane hlane
    simp only [Function.comp, id]
    rw [← hll]
    exact resize_resize p lane (by omega)
  rw [hl, assemble_frame _ x.shape k (by rw [hys]; exact eraseIdx_replace x.shape k p hk),
    assemble_lanes x.shape k x.elems hk hwf]

theorem padPositions_eq (p n : Nat) (h : n ≤ p) : padPositions p n = pure (iota [p]) := by
  simp [padPositions, show ¬ p < n by omega]

theorem trimPositions_eq (p n : Nat) (h : p ≤ n) : trimPositions p n = pure (iota [p]) := by
  simp [trimPositions, show ¬ p > n by omega]

/-- The same law with pad's and trim's own checks: pad's length passes (it is
at least the axis's), and so does trim's (the axis is now p long). -/
theorem pad_then_trim (x : Value) (k p : Nat) (hk : k < x.shape.length) (hp : x.shape.getD k 0 ≤ p)
    (hwf : x.elems.length = prodNat x.shape) :
    ((padPositions p (x.shape.getD k 0) >>= fun pos => gatherAlong (some k) x pos) >>= fun y =>
      trimPositions (x.shape.getD k 0) (y.shape.getD k 0) >>= fun pos => gatherAlong (some k) y pos) =
      pure { x with typed := true } := by
  have h := trim_after_pad x k p hk hp hwf
  rw [gatherAlong_iota x k p hk, pure_bind] at h
  rw [padPositions_eq p _ hp, pure_bind, gatherAlong_iota x k p hk, pure_bind]
  have hlen : (x.shape.take k).length = k := by simp; omega
  have hgk : (assemble x.shape k [p] ((lanes x.shape k x.elems).map (resize p))).1.getD k 0 = p := by
    rw [assemble_shape x.shape k p hk]
    simp [List.getD_eq_getElem?_getD, hlen]
  simp only at h ⊢
  rw [hgk, trimPositions_eq _ _ hp, pure_bind]
  exact h

/-- On the flat run (ㅡ), gathering at `0 … p − 1` resizes the run to p. -/
theorem gatherAlong_none_iota (x : Value) (p : Nat) (hns : x.isScalar = false) :
    gatherAlong none x (iota [p]) = pure { shape := [p], ty := x.ty, elems := resize p x.elems } := by
  simp only [gatherAlong, needsAxis, hns, Bool.false_eq_true, ↓reduceIte, pure_bind]
  rw [positionsIn_iota, pure_bind, List.map_map, pure_bind, show (iota [p]).shape = [p] from rfl]
  congr 2
  apply List.map_congr_left
  intro i _
  by_cases h : i < x.elems.length <;> simp [h, List.getD_eq_getElem?_getD, Array.getD_eq_getD_getElem?]

/-- 믁 then 믄 give a vector back. (On an array of higher rank they give its flat
run, a vector.) -/
theorem pad_then_trim_flat (x : Value) (p : Nat) (hs : x.shape = [x.elems.length]) (hp : x.elems.length ≤ p) :
    ((padPositions p x.elems.length >>= fun pos => gatherAlong none x pos) >>= fun y =>
      trimPositions x.elems.length y.elems.length >>= fun pos => gatherAlong none y pos) =
      pure { x with typed := true } := by
  have hns : x.isScalar = false := by simp [Value.isScalar, hs]
  rw [padPositions_eq p _ hp, pure_bind, gatherAlong_none_iota x p hns, pure_bind]
  simp only
  rw [resize_length, trimPositions_eq _ _ hp, pure_bind, gatherAlong_none_iota _ _ (by simp [Value.isScalar])]
  simp only
  rw [resize_resize p x.elems hp]
  obtain ⟨sh, ty, es, tp⟩ := x
  simp only at hs ⊢
  rw [hs]

/-! ### The hypotheses can be met

A 2 × 3 matrix meets each law's hypotheses. -/

private def m23 : Value :=
  { shape := [2, 3], ty := .int, elems := [.int 1, .int 2, .int 3, .int 4, .int 5, .int 6] }

example (e : Value) : (reshapeAxes .transpose .trailing m23 e >>= fun y => reshapeAxes .transpose .trailing y e)
    = pure m23 := transpose_twice .trailing m23 e (by decide) rfl

example (e : Value) : (reshapeAxes .merge .trailing m23 e >>= fun y => reshapeAxes .split .trailing y (dimsVec [2, 3]))
    = pure m23 := split_merge_trailing m23 [] 2 3 rfl e

example : ((padPositions 5 3 >>= fun pos => gatherAlong (some 1) m23 pos) >>= fun y =>
    trimPositions 3 (y.shape.getD 1 0) >>= fun pos => gatherAlong (some 1) y pos) = pure m23 :=
  pad_then_trim m23 1 5 (by decide) (by decide) rfl

end Garo.Proofs.Shape
