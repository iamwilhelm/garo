import Garo.Proofs.Fusion

/-
What `lanes` and `assemble` (`Garo/Axis.lean`) compute, for the proofs about
every unit that runs along an axis: §6.5's pad and trim here, and fusion on
lanes.

- `lanes_eq`: `lanes` as one map over the lanes. Lane t is (o, j) = (t / inner,
  t % inner), and its element i sits at ((o × n + i) × inner + j) in row-major
  order, where n is the axis's length, and outer and inner are the sizes of
  the axes before and after it.
- `assemble_lanes`: putting an array's own lanes back gives the array.
- `lanes_assemble`: cutting an assembled array into lanes gives back the lanes
  it was assembled from, when there is one per lane and each has one length.
- `assemble_frame`: `assemble` reads the shape only through the other axes.

NOTE: the arithmetic is three facts about a position (o, c, j) on an axis of
length n with inner positions after it: `idx_parts` reads o, c and j back out
of ((o × n + c) × inner + j), `idx_decomp` puts any position back together
from its parts, and `idx_lt` bounds it. Everything else is list bookkeeping.
-/
namespace Garo.Proofs.Lanes

open Garo Garo.Core Garo.Proofs.Fusion

/-! ### Row-major arithmetic for an axis: position (o, c, j) -/

theorem idx_decomp (idx n inner : Nat) : (idx / (n * inner) * n + idx / inner % n) * inner + idx % inner = idx := by
  have h1 := Nat.div_add_mod idx (n * inner)
  have h2 : idx % (n * inner) = idx % inner + inner * (idx / inner % n) := by
    rw [Nat.mul_comm n inner]; exact Nat.mod_mul
  rw [h2] at h1
  rw [Nat.add_mul, Nat.mul_assoc, Nat.mul_comm (idx / inner % n) inner]
  rw [Nat.mul_comm (n * inner)] at h1
  omega

theorem idx_parts (o c j n inner : Nat) (hc : c < n) (hj : j < inner) :
    ((o * n + c) * inner + j) / (n * inner) = o ∧ ((o * n + c) * inner + j) / inner % n = c ∧
      ((o * n + c) * inner + j) % inner = j := by
  have hi : 0 < inner := by omega
  have hn : 0 < n := by omega
  have hdiv : ((o * n + c) * inner + j) / inner = o * n + c := by
    rw [Nat.mul_comm _ inner, Nat.mul_add_div hi, Nat.div_eq_of_lt hj, Nat.add_zero]
  refine ⟨?_, ?_, ?_⟩
  · rw [Nat.mul_comm n inner, ← Nat.div_div_eq_div_mul, hdiv, Nat.mul_comm o n, Nat.mul_add_div hn,
      Nat.div_eq_of_lt hc, Nat.add_zero]
  · rw [hdiv, Nat.mul_comm o n, Nat.mul_add_mod, Nat.mod_eq_of_lt hc]
  · rw [Nat.mul_comm _ inner, Nat.mul_add_mod, Nat.mod_eq_of_lt hj]

theorem idx_lt (o c j n inner outer : Nat) (ho : o < outer) (hc : c < n) (hj : j < inner) :
    (o * n + c) * inner + j < outer * (n * inner) := by
  calc (o * n + c) * inner + j < (o * n + c) * inner + inner := by omega
    _ = (o * n + c + 1) * inner := by rw [Nat.succ_mul]
    _ ≤ (o * n + n) * inner := Nat.mul_le_mul_right inner (by omega)
    _ = ((o + 1) * n) * inner := by rw [Nat.succ_mul]
    _ ≤ (outer * n) * inner := Nat.mul_le_mul_right inner (Nat.mul_le_mul_right n ho)
    _ = outer * (n * inner) := Nat.mul_assoc _ _ _

/-- A flatMap over a grid of equal-length rows, as one map over the grid's positions. -/
theorem flatMap_range_map {α : Type} (a w : Nat) (g : Nat → Nat → α) :
    (List.range a).flatMap (fun o => (List.range w).map (g o)) =
      (List.range (a * w)).map (fun t => g (t / w) (t % w)) := by
  induction a with
  | zero => simp
  | succ a ih =>
    rw [List.range_succ, List.flatMap_append, ih, Nat.succ_mul, List.range_add, List.map_append]
    congr 1
    simp only [List.flatMap_cons, List.flatMap_nil, List.append_nil, List.map_map]
    apply List.map_congr_left
    intro i hi
    have hi := List.mem_range.mp hi
    simp only [Function.comp]
    rw [Nat.mul_comm a w, Nat.mul_add_div (by omega), Nat.div_eq_of_lt hi, Nat.add_zero, Nat.mul_add_mod,
      Nat.mod_eq_of_lt hi]

/-! ### `lanes` and `assemble` -/

/-- `lanes`, as one map over the lanes: lane t is (o, j) = (t / inner, t % inner). -/
theorem lanes_eq (s : List Nat) (k : Nat) (es : List Scalar) :
    lanes s k es = (List.range (prodNat (s.take k) * prodNat (s.drop (k + 1)))).map (fun t =>
      (List.range (s.getD k 0)).map (fun i =>
        es.getD ((t / prodNat (s.drop (k + 1)) * s.getD k 0 + i) * prodNat (s.drop (k + 1)) +
          t % prodNat (s.drop (k + 1))) .absent)) := by
  unfold lanes
  rw [flatMap_range_map]
  simp only [Array.getD_eq_getD_getElem?, List.getElem?_toArray, List.getD_eq_getElem?_getD]

theorem lanes_length (s : List Nat) (k : Nat) (es : List Scalar) :
    (lanes s k es).length = prodNat (s.take k) * prodNat (s.drop (k + 1)) := by
  simp [lanes_eq]

theorem lanes_lane_length (s : List Nat) (k : Nat) (es : List Scalar) :
    ∀ l ∈ lanes s k es, l.length = s.getD k 0 := by
  intro l hl
  rw [lanes_eq] at hl
  obtain ⟨t, _, rfl⟩ := List.mem_map.mp hl
  simp

theorem prodNat_single (m : Nat) : prodNat [m] = m := by simp [prodNat]

theorem frame_take (s : List Nat) (k : Nat) (hk : k < s.length) : (s.eraseIdx k).take k = s.take k := by
  rw [List.eraseIdx_eq_take_drop_succ, List.take_append_of_le_length (by simp; omega), List.take_take,
    Nat.min_self]

theorem frame_drop (s : List Nat) (k : Nat) (hk : k < s.length) : (s.eraseIdx k).drop k = s.drop (k + 1) := by
  rw [List.eraseIdx_eq_take_drop_succ, List.drop_append_of_le_length (by simp; omega)]
  simp

/-- `assemble` reads the shape only through its frame. -/
theorem assemble_frame (s s' : List Nat) (k : Nat) (h : s.eraseIdx k = s'.eraseIdx k) (cell : List Nat)
    (R : List (List Scalar)) : assemble s k cell R = assemble s' k cell R := by
  simp only [assemble, h]

theorem prodNat_split (s : List Nat) (k : Nat) (hk : k < s.length) :
    prodNat s = prodNat (s.take k) * (s.getD k 0 * prodNat (s.drop (k + 1))) := by
  conv => lhs; rw [← List.take_append_drop k s, List.drop_eq_getElem_cons hk]
  rw [prodNat_append, show s[k] :: s.drop (k + 1) = [s[k]] ++ s.drop (k + 1) from rfl, prodNat_append,
    prodNat_single]
  simp [List.getD_eq_getElem?_getD, hk]

/-- Putting an array's own lanes back gives the array. -/
theorem assemble_lanes (s : List Nat) (k : Nat) (es : List Scalar) (hk : k < s.length)
    (hwf : es.length = prodNat s) :
    assemble s k [s.getD k 0] (lanes s k es) = (s, es) := by
  have hshape : (s.eraseIdx k).take k ++ [s.getD k 0] ++ (s.eraseIdx k).drop k = s := by
    rw [frame_take s k hk, frame_drop s k hk]
    conv => rhs; rw [← List.take_append_drop k s, List.drop_eq_getElem_cons hk]
    simp [List.getD_eq_getElem?_getD, hk]
  have hp := prodNat_split s k hk
  unfold assemble
  dsimp only
  rw [hshape, prodNat_single, frame_drop s k hk]
  rw [lanes_eq]
  congr 1
  apply List.ext_getElem (by simp [hwf])
  intro idx h1 h2
  have hlt : idx < prodNat s := by simpa using h1
  rw [hp] at hlt
  simp only [List.getElem_map, List.getElem_range]
  generalize hn : s.getD k 0 = n at *
  generalize hi : prodNat (s.drop (k + 1)) = inner at *
  generalize ho : prodNat (s.take k) = outer at *
  have hinner : 0 < inner := by
    rcases Nat.eq_zero_or_pos inner with h | h
    · simp [h] at hlt
    · exact h
  have hnpos : 0 < n := by
    rcases Nat.eq_zero_or_pos n with h | h
    · simp [h] at hlt
    · exact h
  have hoo : idx / (n * inner) < outer := by
    rw [Nat.div_lt_iff_lt_mul (Nat.mul_pos hnpos hinner)]; exact hlt
  have hc : idx / inner % n < n := Nat.mod_lt _ hnpos
  have hj : idx % inner < inner := Nat.mod_lt _ hinner
  have ht : idx / (n * inner) * inner + idx % inner < outer * inner := by
    calc idx / (n * inner) * inner + idx % inner < idx / (n * inner) * inner + inner := by omega
      _ = (idx / (n * inner) + 1) * inner := by rw [Nat.succ_mul]
      _ ≤ outer * inner := Nat.mul_le_mul_right _ hoo
  have htd : (idx / (n * inner) * inner + idx % inner) / inner = idx / (n * inner) := by
    rw [Nat.mul_comm _ inner, Nat.mul_add_div hinner, Nat.div_eq_of_lt hj, Nat.add_zero]
  have htm : (idx / (n * inner) * inner + idx % inner) % inner = idx % inner := by
    rw [Nat.mul_comm _ inner, Nat.mul_add_mod, Nat.mod_mod]
  simp only [Array.getD_eq_getD_getElem?, List.getElem?_toArray,
    List.getElem?_map, List.getElem?_range ht, Option.map_some, Option.getD_some, htd, htm,
    List.getElem?_range hc, idx_decomp, List.getD_eq_getElem?_getD, List.getElem?_eq_getElem h2]

/-- The shape `assemble` builds when each lane's result is a lane of length m. -/
theorem assemble_shape (s : List Nat) (k m : Nat) (hk : k < s.length) (R : List (List Scalar)) :
    (assemble s k [m] R).1 = s.take k ++ [m] ++ s.drop (k + 1) := by
  simp only [assemble, frame_take s k hk, frame_drop s k hk]

/-- Cutting an assembled array into lanes gives back the lanes it was assembled from,
when there is one per lane of s and each has length m. -/
theorem lanes_assemble (s : List Nat) (k m : Nat) (hk : k < s.length) (R : List (List Scalar))
    (hR : R.length = prodNat (s.take k) * prodNat (s.drop (k + 1))) (hl : ∀ l ∈ R, l.length = m) :
    lanes (assemble s k [m] R).1 k (assemble s k [m] R).2 = R := by
  rw [assemble_shape s k m hk]
  have hlen : (s.take k).length = k := by simp; omega
  have htk : (s.take k ++ [m] ++ s.drop (k + 1)).take k = s.take k := by
    rw [List.append_assoc, List.take_append_of_le_length (by omega), List.take_of_length_le (by omega)]
  have hdk : (s.take k ++ [m] ++ s.drop (k + 1)).drop (k + 1) = s.drop (k + 1) := by
    rw [List.append_assoc, List.drop_append, hlen]
    simp [List.drop_eq_nil_of_le, hlen, show k + 1 - k = 1 by omega]
  have hgk : (s.take k ++ [m] ++ s.drop (k + 1)).getD k 0 = m := by
    simp [List.getD_eq_getElem?_getD, hlen]
  rw [lanes_eq, htk, hdk, hgk]
  simp only [assemble, frame_take s k hk, frame_drop s k hk, prodNat_single]
  generalize hi : prodNat (s.drop (k + 1)) = inner at *
  generalize ho : prodNat (s.take k) = outer at *
  have hshape : prodNat (s.take k ++ [m] ++ s.drop (k + 1)) = outer * (m * inner) := by
    rw [prodNat_append, prodNat_append, prodNat_single, ho, hi, Nat.mul_assoc]
  apply List.ext_getElem (by simp [hR])
  intro t h1 h2
  have ht : t < outer * inner := by simpa using h1
  have hinner : 0 < inner := by
    rcases Nat.eq_zero_or_pos inner with h | h
    · simp [h] at ht
    · exact h
  have hto : t / inner < outer := by rw [Nat.div_lt_iff_lt_mul hinner]; exact ht
  have htj : t % inner < inner := Nat.mod_lt _ hinner
  have hRt : R[t].length = m := hl _ (List.getElem_mem _)
  simp only [List.getElem_map, List.getElem_range]
  apply List.ext_getElem (by simp [hRt])
  intro i hi1 hi2
  have hi : i < m := by simpa using hi1
  obtain ⟨hpo, hpc, hpj⟩ := idx_parts (t / inner) i (t % inner) m inner hi htj
  have hidx := idx_lt (t / inner) i (t % inner) m inner outer hto hi htj
  have htt : t / inner * inner + t % inner = t := by
    rw [Nat.mul_comm]; exact Nat.div_add_mod t inner
  simp only [List.getElem_map, List.getElem_range, List.getD_eq_getElem?_getD, hshape,
    List.getElem?_map, List.getElem?_range hidx, Option.map_some, Option.getD_some, hpo, hpc, hpj, htt,
    Array.getD_eq_getD_getElem?, List.getElem?_toArray, List.getElem?_eq_getElem h2, List.getElem?_eq_getElem hi2]

/-- Replacing axis k's length leaves the frame the other axes make. -/
theorem eraseIdx_replace (s : List Nat) (k m : Nat) (hk : k < s.length) :
    (s.take k ++ [m] ++ s.drop (k + 1)).eraseIdx k = s.eraseIdx k := by
  have hlen : (s.take k).length = k := by simp; omega
  rw [List.eraseIdx_eq_take_drop_succ, List.eraseIdx_eq_take_drop_succ, List.append_assoc,
    List.take_append_of_le_length (by omega), List.take_of_length_le (by omega), List.drop_append, hlen]
  simp [List.drop_eq_nil_of_le, hlen, show k + 1 - k = 1 by omega]

theorem mapM_eq_pure_map {α β : Type} (f : α → R β) (g : α → β) (l : List α)
    (h : ∀ a ∈ l, f a = pure (g a)) : l.mapM f = pure (l.map g) := by
  induction l with
  | nil => rfl
  | cons a l ih =>
    rw [List.mapM_cons, h a (by simp), pure_bind, ih (fun b hb => h b (by simp [hb])), pure_bind]
    rfl

end Garo.Proofs.Lanes
