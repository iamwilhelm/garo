import Garo.Proofs.Join

/-
§6.8's join row counts (D57), proved about `joinOnKey`, `joinPairs` and
`pairedRows` (`Garo/Core/Data.lean`, `Garo/Core/Index.lean`):

- `join_row_counts`: `|잰| = |잼| + |잿|` (a left join is the inner join and
  A's unmatched rows), `|쟁| = |잰| + |B 잿 A|` (a full join adds B's unmatched
  rows), `|쟂| = |잼|` (the index pairs are the inner join's pairs) and
  `|A 잰 B| = |B 잭 A|`.
- `cross_rows`: `|좀| = |A| · |B|`.

The counts come from the row pairs each policy builds (`join_pair_counts`):
the matched pairs, A's unmatched rows and B's unmatched rows, split as
`Garo/Proofs/Join.lean` splits them for the ≅ laws. Each join then gives one
row per pair (`join_rows`, `anti_rows`, `pairs_rows`).

NOTE: the conditions are the join proofs' (D79): keys of one type whose `=`
is equality (`KeyLane`), and no column name on both tables but the key. The
cross join needs no key, only disjoint names and a column in A.
-/
namespace Garo.Proofs.JoinRows

open Garo Garo.Core Garo.Proofs Garo.Proofs.Order Garo.Proofs.Fusion Garo.Proofs.Join

variable {α : Type}

/-- A picked table has one row per position, when it has a column. -/
theorem pick_rows (t : Table) (ps : List (Option Nat)) (h : t.cols ≠ []) : (t.pick ps).rows = ps.length := by
  obtain ⟨c, cs, hc⟩ : ∃ c cs, t.cols = c :: cs := by
    cases hh : t.cols with
    | nil => exact absurd hh h
    | cons c cs => exact ⟨c, cs, rfl⟩
  simp [Table.pick, Table.rows, hc]

theorem joinOf_rows [DecidableEq α] [Inhabited α] (L : KeyLane α) (k : String) (A B : Table) (as bs : List α)
    (D : List (Option Nat × Option Nat)) : (joinOf L k A B as bs D).rows = D.length := by
  simp [joinOf, Table.rows, keyVec, Value.vector]

/-- How many rows each keyed join gives, from its row pairs. -/
theorem inner_pairs_eq [DecidableEq α] (as bs : List α) :
    pairsAfter .inner (perAOf as bs) bs.length = matchedPairs as bs := by
  simp [pairsAfter, perAOf, matchedPairs, List.flatMap_map]

theorem anti_pairs_eq [DecidableEq α] (as bs : List α) :
    pairsAfter .anti (perAOf as bs) bs.length = unmatchedA as bs := by
  simp [pairsAfter, perAOf, unmatchedA, List.filter_map, Function.comp_def, List.map_map]

theorem unmatched_lengths [DecidableEq α] (as bs : List α) :
    (unmatchedA bs as).length = (unmatchedB as bs).length := by
  simp [unmatchedA, unmatchedB]

theorem matched_lengths [DecidableEq α] (as bs : List α) :
    (matchedPairs bs as).length = (matchedPairs as bs).length := by
  have := (matched_swap as bs).length_eq
  simpa using this

/-- §6.8/D57's row counts, at the row pairs: a left join is the inner join and
the anti join; a full join is the left join and B's anti join; the index pairs
are the inner join's; and A's left join has B's right join's rows. -/
theorem join_pair_counts [DecidableEq α] (as bs : List α) :
    (pairsAfter .left (perAOf as bs) bs.length).length
        = (pairsAfter .inner (perAOf as bs) bs.length).length + (pairsAfter .anti (perAOf as bs) bs.length).length
    ∧ (pairsAfter .full (perAOf as bs) bs.length).length
        = (pairsAfter .left (perAOf as bs) bs.length).length + (pairsAfter .anti (perAOf bs as) as.length).length
    ∧ (pairsAfter .left (perAOf as bs) bs.length).length = (pairsAfter .right (perAOf bs as) as.length).length := by
  have hl := (left_pairs_perm as bs).length_eq
  have hf := (full_pairs_perm as bs).length_eq
  rw [inner_pairs_eq, anti_pairs_eq, anti_pairs_eq, right_pairs_eq]
  simp only [List.length_append] at hl hf ⊢
  have h1 := unmatched_lengths as bs
  have h2 := matched_lengths as bs
  have h3 := unmatched_lengths bs as
  refine ⟨hl, ?_, ?_⟩ <;> omega

theorem keyColumn_lane [DecidableEq α] (L : KeyLane α) (t : Table) (k : String) (as : List α)
    (h : t.cols.lookup k = some (keyVec L as)) : keyColumn t k = pure (keyVec L as) := by
  simp [keyColumn, h, keyVec, Value.vector, Value.rank, List.any_map, Function.comp_def, L.present]

theorem cols_ne_of_lookup (t : Table) (k : String) (v : Value) (h : t.cols.lookup k = some v) : t.cols ≠ [] := by
  intro he; rw [he] at h; simp at h

/-- The rows an inner, left, right or full join gives: one per row pair. -/
theorem join_rows [DecidableEq α] [Inhabited α] (L : KeyLane α) (k : String) (A B : Table) (as bs : List α)
    (policy : JoinPolicy) (hp : policy = .inner ∨ policy = .left ∨ policy = .right ∨ policy = .full)
    (hA : A.cols.lookup k = some (keyVec L as)) (hB : B.cols.lookup k = some (keyVec L bs))
    (hdisj : ∀ n ∈ (dropCol B k).cols.map (·.1), n ∉ (dropCol A k).cols.map (·.1)) :
    ∃ t, joinOnKey policy k k A B = pure (.table t) ∧ t.rows = (pairsAfter policy (perAOf as bs) bs.length).length :=
  ⟨_, join_is L k A B as bs policy hp hA hB hdisj, joinOf_rows L k A B as bs _⟩

/-- The anti join, 잿: A's rows that match nothing. -/
theorem anti_rows [DecidableEq α] (L : KeyLane α) (k : String) (A B : Table) (as bs : List α)
    (hA : A.cols.lookup k = some (keyVec L as)) (hB : B.cols.lookup k = some (keyVec L bs)) :
    ∃ t, joinOnKey .anti k k A B = pure (.table t) ∧ t.rows = (pairsAfter .anti (perAOf as bs) bs.length).length := by
  refine ⟨A.pick ((pairsAfter .anti (perAOf as bs) bs.length).map (·.1)), ?_, ?_⟩
  · unfold joinOnKey
    rw [keyColumn_lane L A k as hA, pure_bind, keyColumn_lane L B k bs hB, pure_bind]
    simp only [keyVec, Value.vector]
    rw [joinPairs_lane L .anti as bs, pure_bind]
  · rw [pick_rows A _ (cols_ne_of_lookup A k _ hA), List.length_map]

/-- The index pairs, 쟂: one row per matching pair. -/
theorem pairs_rows [DecidableEq α] (L : KeyLane α) (k : String) (A B : Table) (as bs : List α)
    (hA : A.cols.lookup k = some (keyVec L as)) (hB : B.cols.lookup k = some (keyVec L bs)) :
    ∃ t, joinOnKey .pairs k k A B = pure (.table t) ∧ t.rows = (matchedPairs as bs).length := by
  let D := pairsAfter .pairs (perAOf as bs) bs.length
  let ints (xs : List Nat) := Value.vector .int (xs.map fun i => .int (Int.ofNat i))
  refine ⟨{ cols := [("left", ints (D.filterMap (·.1))), ("right", ints (D.filterMap (·.2)))] }, ?_, ?_⟩
  · unfold joinOnKey
    rw [keyColumn_lane L A k as hA, pure_bind, keyColumn_lane L B k bs hB, pure_bind]
    simp only [keyVec, Value.vector]
    rw [joinPairs_lane L .pairs as bs, pure_bind]
    rfl
  · have hp : pairsAfter .pairs (perAOf as bs) bs.length = matchedPairs as bs := by
      simp [pairsAfter, perAOf, matchedPairs, List.flatMap_map]
    simp only [Table.rows, D, ints, Value.vector, List.head?_cons, Option.map_some, Option.getD_some,
      List.length_map, hp]
    simp [matchedPairs, List.filterMap_flatMap, List.length_flatMap, List.filterMap_map, Function.comp_def]

/-- The cross join, 좀: every pair of rows. -/
theorem cross_rows (s t : Table) (hs : s.cols ≠ []) (hdisj : ∀ n ∈ t.cols.map (·.1), n ∉ s.cols.map (·.1)) :
    pairedRows s t (crossPairs s.rows t.rows)
      = pure { cols := (s.pick ((crossPairs s.rows t.rows).map (·.1))).cols
                        ++ (t.pick ((crossPairs s.rows t.rows).map (·.2))).cols }
    ∧ ({ cols := (s.pick ((crossPairs s.rows t.rows).map (·.1))).cols
                  ++ (t.pick ((crossPairs s.rows t.rows).map (·.2))).cols } : Table).rows = s.rows * t.rows := by
  refine ⟨besideEachOther_disjoint _ _ (fun n hn => lookup_none_of_not_mem _ n (by
    rw [pick_names] at hn ⊢; exact hdisj n hn)), ?_⟩
  obtain ⟨c, cs, hc⟩ : ∃ c cs, s.cols = c :: cs := by
    cases hh : s.cols with
    | nil => exact absurd hh hs
    | cons c cs => exact ⟨c, cs, rfl⟩
  simp [Table.pick, Table.rows, hc, crossPairs, List.length_flatMap]
  generalize (Option.map (fun x => x.snd.shape.head?.getD 0) t.cols.head?).getD 0 = m
  generalize c.snd.shape.head?.getD 0 = n
  induction n with
  | zero => simp
  | succ n ih => rw [List.range_succ, List.map_append, List.sum_append, ih, Nat.succ_mul]; simp

/-- §6.8/D57's row counts: `|잰| = |잼| + |잿|`, `|쟁| = |잰| + |B 잿 A|`,
`|쟂| = |잼|` and `|A 잰 B| = |B 잭 A|`, for keys of one type whose `=` is
equality and tables that share only the key's name. -/
theorem join_row_counts [DecidableEq α] [Inhabited α] (L : KeyLane α) (k : String) (A B : Table) (as bs : List α)
    (hA : A.cols.lookup k = some (keyVec L as)) (hB : B.cols.lookup k = some (keyVec L bs))
    (hAB : ∀ n ∈ (dropCol B k).cols.map (·.1), n ∉ (dropCol A k).cols.map (·.1)) :
    ∃ tl ti ta tf tb tp tr : Table,
      joinOnKey .left k k A B = pure (.table tl) ∧ joinOnKey .inner k k A B = pure (.table ti) ∧
      joinOnKey .anti k k A B = pure (.table ta) ∧ joinOnKey .full k k A B = pure (.table tf) ∧
      joinOnKey .anti k k B A = pure (.table tb) ∧ joinOnKey .pairs k k A B = pure (.table tp) ∧
      joinOnKey .right k k B A = pure (.table tr) ∧
      tl.rows = ti.rows + ta.rows ∧ tf.rows = tl.rows + tb.rows ∧ tp.rows = ti.rows ∧ tl.rows = tr.rows := by
  have hBA : ∀ n ∈ (dropCol A k).cols.map (·.1), n ∉ (dropCol B k).cols.map (·.1) := fun n hn hb => hAB n hb hn
  obtain ⟨tl, hl, rl⟩ := join_rows L k A B as bs .left (by simp) hA hB hAB
  obtain ⟨ti, hi, ri⟩ := join_rows L k A B as bs .inner (by simp) hA hB hAB
  obtain ⟨ta, ha, ra⟩ := anti_rows L k A B as bs hA hB
  obtain ⟨tf, hf, rf⟩ := join_rows L k A B as bs .full (by simp) hA hB hAB
  obtain ⟨tb, hb, rb⟩ := anti_rows L k B A bs as hB hA
  obtain ⟨tp, hp, rp⟩ := pairs_rows L k A B as bs hA hB
  obtain ⟨tr, hr, rr⟩ := join_rows L k B A bs as .right (by simp) hB hA hBA
  obtain ⟨c1, c2, c3⟩ := join_pair_counts as bs
  refine ⟨tl, ti, ta, tf, tb, tp, tr, hl, hi, ha, hf, hb, hp, hr, ?_, ?_, ?_, ?_⟩
  · rw [rl, ri, ra]; exact c1
  · rw [rf, rl, rb]; exact c2
  · rw [rp, ri, inner_pairs_eq]
  · rw [rl, rr]; exact c3

end Garo.Proofs.JoinRows
