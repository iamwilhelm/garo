import Garo.Proofs.JoinGaps
import Garo.Proofs.Reshape
import Garo.Proofs.Shape

/-
The basic structure laws (D97): concatenation, the cross join, zip and the
inner join, as the algebra of how tables and arrays combine.

- `concat_typed`, `concat_tables`: `즘` on two arrays of one element type and
  one item shape gives x's items then y's; on two tables with the same
  columns, in the same order, it does that column by column.
- `concat_assoc`, `concat_tables_assoc`: so `즘` is associative.
- `concat_empty`, `concat_tables_empty`: and the empty array of that item
  shape and type (`먼 0 x`), or the table with those columns and no rows, is
  its identity on either side. It has its type, so an array with no type yet
  (`[`none]`) comes back typed (D108). A bare `[]` is not one for a matrix:
  its rank differs, and 즘 refuses it.
- `cross_assoc`: `좀` is associative, the same rows in the same order. It has
  no identity: a table with no columns has no rows, so a cross join with one
  is empty.
- `zip_is`, `zip_assoc`: `짐` on tables of one row count is their columns side
  by side, so it is associative.
- `inner_symm`: `A 잼 B ≅ B 잼 A`, the same column names and rows, each in
  another order, for D79's keys (`KeyLane`, which leaves out Float keys;
  D79's other laws are in `Garo/Proofs/Join.lean`).

NOTE: the conditions are part of the result. Columns are typed (`Typed`): one
element type and one cell shape, so 즘 never converts an Int to a Float;
names differ across tables where the forms put columns side by side (D57.2);
and the evaluator's `좀` and `짐` are `pairedRows` at `crossPairs` and
`zipPairs`, read from the evaluator, not proved, since it is a `partial def`.
-/
namespace Garo.Proofs.Structure

open Garo Garo.Core Garo.Proofs Garo.Proofs.Order Garo.Proofs.Fusion Garo.Proofs.Join Garo.Proofs.UnitFusion
  Garo.Proofs.JoinRows Garo.Proofs.Shape


/-- Two arrays of one element type and one item shape concatenate to their
items in order: `x 즘 y`, which has a type when either does (D108). -/
theorem concat_typed {τ : ElemTy} {n m : Nat} {cell : List Nat} (x y : Value)
    (hx : Typed (n :: cell) τ x) (hy : Typed (m :: cell) τ y) :
    concatArrays x y
      = pure { shape := (n + m) :: cell, ty := τ, elems := x.elems ++ y.elems, typed := x.typed || y.typed } := by
  unfold concatArrays concatType
  have hrx : x.rank = cell.length + 1 := by simp [Value.rank, hx.shape]
  have hry : y.rank = cell.length + 1 := by simp [Value.rank, hy.shape]
  have hrank : (x.rank ≥ 1 && x.rank == y.rank) = true := by simp [hrx, hry]
  simp only [hrank, ↓reduceIte]
  have hty : (if x.typed && y.typed then unifyTy x.ty y.ty
      else pure (if x.typed then x.ty else y.ty)) = (pure τ : R ElemTy) := by
    rw [hx.ty, hy.ty, unifyTy_self]; split <;> simp
  rw [hty, pure_bind]
  have hcell : (List.drop 1 x.shape == List.drop 1 y.shape) = true := by simp [hx.shape, hy.shape]
  simp only [hcell, ↓reduceIte]
  have ex := coerceTo_elems hx τ (Or.inl rfl)
  have ey := coerceTo_elems hy τ (Or.inl rfl)
  have sx : (Value.coerceTo τ x).shape = x.shape := by unfold Value.coerceTo; split <;> (try split) <;> rfl
  have sy : (Value.coerceTo τ y).shape = y.shape := by unfold Value.coerceTo; split <;> (try split) <;> rfl
  rw [ex, ey, sx, sy, coerceTo_typed, coerceTo_typed, hx.shape, hy.shape]
  rfl

theorem typed_concat {τ : ElemTy} {n m : Nat} {cell : List Nat} (x y : Value)
    (hx : Typed (n :: cell) τ x) (hy : Typed (m :: cell) τ y) :
    Typed ((n + m) :: cell) τ
      { shape := (n + m) :: cell, ty := τ, elems := x.elems ++ y.elems, typed := x.typed || y.typed } where
  shape := rfl
  ty := rfl
  len := by
    rw [List.length_append, hx.len, hy.len, prodNat_cons, prodNat_cons, prodNat_cons, Nat.add_mul]
  elems := fun s hs => by
    rcases List.mem_append.mp hs with h | h
    · exact hx.elems s h
    · exact hy.elems s h

/-- 즘 is associative on arrays of one type and item shape. -/
theorem concat_assoc {τ : ElemTy} {n m k : Nat} {cell : List Nat} (x y z : Value)
    (hx : Typed (n :: cell) τ x) (hy : Typed (m :: cell) τ y) (hz : Typed (k :: cell) τ z) :
    (concatArrays x y >>= fun xy => concatArrays xy z) = (concatArrays y z >>= fun yz => concatArrays x yz) := by
  rw [concat_typed x y hx hy, pure_bind, concat_typed y z hy hz, pure_bind,
    concat_typed _ z (typed_concat x y hx hy) hz, concat_typed x _ hx (typed_concat y z hy hz),
    Nat.add_assoc, List.append_assoc, Bool.or_assoc]

/-- The empty array of an item shape and type is 즘's identity on arrays of
that item shape and type. It has its type, so an array with no type yet
(`[`none]`) comes back typed (D108). -/
theorem concat_empty {τ : ElemTy} {n : Nat} {cell : List Nat} (x : Value) (hx : Typed (n :: cell) τ x) :
    concatArrays x { shape := 0 :: cell, ty := τ, elems := [] } = pure { x with typed := true }
      ∧ concatArrays { shape := 0 :: cell, ty := τ, elems := [] } x = pure { x with typed := true } := by
  have he : Typed (0 :: cell) τ { shape := 0 :: cell, ty := τ, elems := [] } :=
    { shape := rfl, ty := rfl, len := by rw [prodNat_cons]; simp, elems := fun _ h => by simp at h }
  obtain ⟨sh, ty, es, tp⟩ := x
  have hs : sh = n :: cell := hx.shape
  have ht : ty = τ := hx.ty
  subst hs ht
  refine ⟨?_, ?_⟩
  · rw [concat_typed _ _ hx he]; simp
  · rw [concat_typed _ _ he hx]; simp

theorem concatType_typed {τ : ElemTy} {n m : Nat} {cell : List Nat} (x y : Value)
    (hx : Typed (n :: cell) τ x) (hy : Typed (m :: cell) τ y) : concatType x y = pure τ := by
  unfold concatType
  have hrank : (x.rank ≥ 1 && x.rank == y.rank) = true := by simp [Value.rank, hx.shape, hy.shape]
  simp only [hrank, ↓reduceIte]
  rw [hx.ty, hy.ty, unifyTy_self]; split <;> simp

/-- A table of k named columns. -/
def colsTable (k : Nat) (name : Nat → String) (col : Nat → Value) : Table :=
  { cols := (List.range k).map fun j => (name j, col j) }

theorem lookup_colsTable (k : Nat) (name : Nat → String) (col : Nat → Value)
    (hinj : ∀ i < k, ∀ j < k, name i = name j → i = j) (j : Nat) (hj : j < k) :
    (colsTable k name col).cols.lookup (name j) = some (col j) := by
  unfold colsTable
  simp only
  have key : ∀ (l : List Nat), (∀ i ∈ l, i < k) → j ∈ l →
      (l.map fun i => (name i, col i)).lookup (name j) = some (col j) := by
    intro l hl hjl
    induction l with
    | nil => simp at hjl
    | cons i l ih =>
      simp only [List.map_cons, List.lookup]
      by_cases h : name j = name i
      · have := hinj j hj i (hl i List.mem_cons_self) h
        subst this; simp
      · have hb : (name j == name i) = false := by simpa using h
        simp only [hb]
        exact ih (fun i' hi' => hl i' (List.mem_cons_of_mem _ hi'))
          (by rcases List.mem_cons.mp hjl with rfl | h' <;> simp_all)
  exact key _ (fun i hi => List.mem_range.mp hi) (List.mem_range.mpr hj)

/-- 즘 on two tables with the same named columns, each pair of one type and
cell shape: each column's cells, A's rows then B's. -/
theorem concat_tables (k : Nat) (name : Nat → String) (cell : Nat → List Nat) (ty : Nat → ElemTy) (rs rt : Nat)
    (cs ds : Nat → Value) (hinj : ∀ i < k, ∀ j < k, name i = name j → i = j)
    (hcs : ∀ j < k, Typed (rs :: cell j) (ty j) (cs j)) (hds : ∀ j < k, Typed (rt :: cell j) (ty j) (ds j)) :
    concatData .same (.table (colsTable k name cs)) (.table (colsTable k name ds))
      = pure (.table (colsTable k name fun j =>
          { shape := (rs + rt) :: cell j, ty := ty j, elems := (cs j).elems ++ (ds j).elems,
            typed := (cs j).typed || (ds j).typed })) := by
  have hl : ∀ (col : Nat → Value), ∀ j < k, (colsTable k name col).cols.lookup (name j) = some (col j) :=
    fun col j hj => lookup_colsTable k name col hinj j hj
  unfold concatData
  have hsame : (Columns.same == Columns.same) = true := rfl
  have hnames : (colsTable k name cs).cols.map (·.1) = (List.range k).map name := by
    simp [colsTable, Function.comp_def]
  have hnames' : (colsTable k name ds).cols.map (·.1) = (List.range k).map name := by
    simp [colsTable, Function.comp_def]
  simp only [hsame, ↓reduceIte, hnames, hnames', bne_self_eq_false, Bool.and_false, Bool.false_eq_true]
  rw [forIn_yield_ok _ _ (fun n hn => by
    obtain ⟨j, hj, rfl⟩ := List.mem_map.mp hn
    have hj := List.mem_range.mp hj
    simp only [hl cs j hj, hl ds j hj, Option.getD_some, concatType_typed _ _ (hcs j hj) (hds j hj)]
    rfl), pure_bind]
  rw [Garo.Proofs.Reshape.mapM_map', Garo.Proofs.Lanes.mapM_eq_pure_map _
    (fun j => (name j, ({ shape := (rs + rt) :: cell j, ty := ty j, elems := (cs j).elems ++ (ds j).elems,
                          typed := (cs j).typed || (ds j).typed } : Value)))
    _ (fun j hj => by
      have hj := List.mem_range.mp hj
      simp only [Function.comp_apply, hl cs j hj, hl ds j hj, Option.getD_some,
        concat_typed _ _ (hcs j hj) (hds j hj)]
      rfl), pure_bind]
  rfl

theorem concat_tables_typed (k : Nat) (cell : Nat → List Nat) (ty : Nat → ElemTy) (rs rt : Nat) (cs ds : Nat → Value)
    (hcs : ∀ j < k, Typed (rs :: cell j) (ty j) (cs j)) (hds : ∀ j < k, Typed (rt :: cell j) (ty j) (ds j)) :
    ∀ j < k, Typed ((rs + rt) :: cell j) (ty j)
      { shape := (rs + rt) :: cell j, ty := ty j, elems := (cs j).elems ++ (ds j).elems,
        typed := (cs j).typed || (ds j).typed } :=
  fun j hj => typed_concat _ _ (hcs j hj) (hds j hj)

/-- 즘 is associative on tables with the same named columns, each column of
one type and cell shape. -/
theorem concat_tables_assoc (k : Nat) (name : Nat → String) (cell : Nat → List Nat) (ty : Nat → ElemTy)
    (rs rt ru : Nat) (cs ds es : Nat → Value) (hinj : ∀ i < k, ∀ j < k, name i = name j → i = j)
    (hcs : ∀ j < k, Typed (rs :: cell j) (ty j) (cs j)) (hds : ∀ j < k, Typed (rt :: cell j) (ty j) (ds j))
    (hes : ∀ j < k, Typed (ru :: cell j) (ty j) (es j)) :
    (concatData .same (.table (colsTable k name cs)) (.table (colsTable k name ds)) >>= fun ab =>
        concatData .same ab (.table (colsTable k name es)))
      = (concatData .same (.table (colsTable k name ds)) (.table (colsTable k name es)) >>= fun bc =>
        concatData .same (.table (colsTable k name cs)) bc) := by
  rw [concat_tables k name cell ty rs rt cs ds hinj hcs hds, pure_bind,
    concat_tables k name cell ty rt ru ds es hinj hds hes, pure_bind,
    concat_tables k name cell ty (rs + rt) ru _ es hinj (concat_tables_typed k cell ty rs rt cs ds hcs hds) hes,
    concat_tables k name cell ty rs (rt + ru) cs _ hinj hcs (concat_tables_typed k cell ty rt ru ds es hds hes)]
  simp only [Nat.add_assoc, List.append_assoc, Bool.or_assoc]

/-- The table with the same columns and no rows is 즘's identity. Its columns
have their types, so a column with no type yet comes back typed (D108). -/
theorem concat_tables_empty (k : Nat) (name : Nat → String) (cell : Nat → List Nat) (ty : Nat → ElemTy) (rs : Nat)
    (cs : Nat → Value) (hinj : ∀ i < k, ∀ j < k, name i = name j → i = j)
    (hcs : ∀ j < k, Typed (rs :: cell j) (ty j) (cs j)) :
    concatData .same (.table (colsTable k name cs))
        (.table (colsTable k name fun j => { shape := 0 :: cell j, ty := ty j, elems := [] }))
        = pure (.table (colsTable k name fun j => { cs j with typed := true }))
      ∧ concatData .same (.table (colsTable k name fun j => { shape := 0 :: cell j, ty := ty j, elems := [] }))
        (.table (colsTable k name cs)) = pure (.table (colsTable k name fun j => { cs j with typed := true })) := by
  have he : ∀ j < k, Typed (0 :: cell j) (ty j) ({ shape := 0 :: cell j, ty := ty j, elems := [] } : Value) :=
    fun j _ => { shape := rfl, ty := rfl, len := by rw [prodNat_cons]; simp, elems := fun _ h => by simp at h }
  have heta : ∀ j < k, ({ shape := rs :: cell j, ty := ty j, elems := (cs j).elems } : Value)
      = { cs j with typed := true } := by
    intro j hj
    rw [← (hcs j hj).shape, ← (hcs j hj).ty]
  refine ⟨?_, ?_⟩
  · rw [concat_tables k name cell ty rs 0 cs _ hinj hcs he]
    simp only [colsTable, Nat.add_zero, List.append_nil, Bool.or_true]
    congr 3
    apply List.map_congr_left
    intro j hj
    rw [heta j (List.mem_range.mp hj)]
  · rw [concat_tables k name cell ty 0 rs _ cs hinj he hcs]
    simp only [colsTable, Nat.zero_add, List.nil_append, Bool.true_or]
    congr 3
    apply List.map_congr_left
    intro j hj
    rw [heta j (List.mem_range.mp hj)]

/-! ### The cross join -/

theorem crossPairs_eq (a b : Nat) :
    crossPairs a b = (List.range (a * b)).map fun p => (some (p / b), some (p % b)) := by
  unfold crossPairs
  cases b with
  | zero => simp
  | succ b => exact Garo.Proofs.Reshape.flatMap_range_mul a (b + 1) (by omega) (fun i j => (some i, some j))

theorem pick_cols_append (c1 c2 : List (String × Value)) (ps : List (Option Nat)) :
    (Table.mk (c1 ++ c2)).pick ps = { cols := ((Table.mk c1).pick ps).cols ++ ((Table.mk c2).pick ps).cols } := by
  simp [table_pick]

/-- Two tables side by side at row pairs, when their names differ. -/
theorem pairedRows_disjoint (s t : Table) (D : List (Option Nat × Option Nat))
    (h : ∀ n ∈ t.cols.map (·.1), n ∉ s.cols.map (·.1)) :
    pairedRows s t D = pure { cols := (s.pick (D.map (·.1))).cols ++ (t.pick (D.map (·.2))).cols } := by
  unfold pairedRows
  exact besideEachOther_disjoint _ _ fun n hn => lookup_none_of_not_mem _ n (by
    rw [pick_names] at hn ⊢; exact h n hn)

theorem rows_append (X : Table) (Y : List (String × Value)) (h : X.cols ≠ []) :
    ({ cols := X.cols ++ Y } : Table).rows = X.rows := by
  obtain ⟨c, cs, hc⟩ : ∃ c cs, X.cols = c :: cs := by
    cases hh : X.cols with
    | nil => exact absurd hh h
    | cons c cs => exact ⟨c, cs, rfl⟩
  simp [Table.rows, hc]

theorem pick_ne (t : Table) (ps : List (Option Nat)) (h : t.cols ≠ []) : (t.pick ps).cols ≠ [] := by
  simp [table_pick, h]

/-- The positions a cross join reads one side at. -/
theorem cross_fst (a b : Nat) : (crossPairs a b).map (·.1) = ((List.range (a * b)).map (· / b)).map some := by
  rw [crossPairs_eq]; simp [List.map_map, Function.comp_def]

theorem cross_snd (a b : Nat) : (crossPairs a b).map (·.2) = ((List.range (a * b)).map (· % b)).map some := by
  rw [crossPairs_eq]; simp [List.map_map, Function.comp_def]

/-- 좀 is associative, `(A 좀 B) 좀 C = A 좀 (B 좀 C)`: the same rows in the
same order, and the same columns, for tables whose names all differ. -/
theorem cross_assoc (A B C : Table) (hAc : A.cols ≠ []) (hBc : B.cols ≠ [])
    (hwfA : ∀ nc ∈ A.cols, ColWF A.rows nc.2) (hwfB : ∀ nc ∈ B.cols, ColWF B.rows nc.2)
    (hwfC : ∀ nc ∈ C.cols, ColWF C.rows nc.2)
    (hAB : ∀ n ∈ B.cols.map (·.1), n ∉ A.cols.map (·.1)) (hAC : ∀ n ∈ C.cols.map (·.1), n ∉ A.cols.map (·.1))
    (hBC : ∀ n ∈ C.cols.map (·.1), n ∉ B.cols.map (·.1)) :
    (pairedRows A B (crossPairs A.rows B.rows) >>= fun AB => pairedRows AB C (crossPairs AB.rows C.rows))
      = (pairedRows B C (crossPairs B.rows C.rows) >>= fun BC => pairedRows A BC (crossPairs A.rows BC.rows)) := by
  rw [pairedRows_disjoint A B _ hAB, pure_bind, pairedRows_disjoint B C _ hBC, pure_bind]
  rw [rows_append _ _ (pick_ne A _ hAc), pick_rows A _ hAc, rows_append _ _ (pick_ne B _ hBc), pick_rows B _ hBc]
  simp only [List.length_map, List.length_range, cross_fst, cross_snd]
  rw [pairedRows_disjoint _ C _ (fun n hn => by
      simp only [List.map_append, pick_names, List.mem_append, not_or]; exact ⟨hAC n hn, hBC n hn⟩),
    pairedRows_disjoint A _ _ (fun n hn => by
      simp only [List.map_append, pick_names, List.mem_append] at hn
      rcases hn with hn | hn
      · exact hAB n hn
      · exact hAC n hn)]
  simp only [cross_fst, cross_snd, pick_cols_append]
  -- Each table is read once, at positions computed from a triple index.
  have hdiv : ∀ {x m k : Nat}, x < m * k → x / k < m := fun {x m k} h => by
    rcases Nat.eq_zero_or_pos k with rfl | hk
    · simp at h
    · exact (Nat.div_lt_iff_lt_mul hk).mpr h
  have hmod : ∀ {x m k : Nat}, x < m * k → x % k < k := fun {x m k} h => by
    rcases Nat.eq_zero_or_pos k with rfl | hk
    · simp at h
    · exact Nat.mod_lt _ hk
  rw [pick_pick A A.rows hwfA _ _ (fun p hp => by
        obtain ⟨x, hx, rfl⟩ := List.mem_map.mp hp; exact hdiv (List.mem_range.mp hx))
        (fun q hq => by
          obtain ⟨x, hx, rfl⟩ := List.mem_map.mp hq
          simpa using hdiv (List.mem_range.mp hx)),
    pick_pick B B.rows hwfB _ _ (fun p hp => by
        obtain ⟨x, hx, rfl⟩ := List.mem_map.mp hp; exact hmod (List.mem_range.mp hx))
        (fun q hq => by
          obtain ⟨x, hx, rfl⟩ := List.mem_map.mp hq
          simpa using hdiv (List.mem_range.mp hx)),
    pick_pick B B.rows hwfB _ _ (fun p hp => by
        obtain ⟨x, hx, rfl⟩ := List.mem_map.mp hp; exact hdiv (List.mem_range.mp hx))
        (fun q hq => by
          obtain ⟨x, hx, rfl⟩ := List.mem_map.mp hq
          simpa using hmod (List.mem_range.mp hx)),
    pick_pick C C.rows hwfC _ _ (fun p hp => by
        obtain ⟨x, hx, rfl⟩ := List.mem_map.mp hp; exact hmod (List.mem_range.mp hx))
        (fun q hq => by
          obtain ⟨x, hx, rfl⟩ := List.mem_map.mp hq
          simpa using hmod (List.mem_range.mp hx))]
  have hrg : ∀ {n q : Nat}, q < n → (List.range n).getD q 0 = q := fun {n q} h => by
    simp [List.getD_eq_getElem?_getD, List.getElem?_range h]
  have pA : ((List.range (A.rows * B.rows * C.rows)).map (· / C.rows)).map (fun q => ((List.range (A.rows * B.rows)).map (· / B.rows)).getD q 0)
      = (List.range (A.rows * (B.rows * C.rows))).map (· / (B.rows * C.rows)) := by
    rw [← Nat.mul_assoc, List.map_map]
    apply List.map_congr_left
    intro x hx
    have hx := List.mem_range.mp hx
    simp only [Function.comp_apply]
    rw [getD_map_in _ _ _ (by simpa using hdiv hx) 0 0, hrg (hdiv hx), Nat.div_div_eq_div_mul, Nat.mul_comm C.rows B.rows]
  have pB : ((List.range (A.rows * B.rows * C.rows)).map (· / C.rows)).map (fun q => ((List.range (A.rows * B.rows)).map (· % B.rows)).getD q 0)
      = ((List.range (A.rows * (B.rows * C.rows))).map (· % (B.rows * C.rows))).map (fun q => ((List.range (B.rows * C.rows)).map (· / C.rows)).getD q 0) := by
    rw [← Nat.mul_assoc, List.map_map, List.map_map]
    apply List.map_congr_left
    intro x hx
    have hx := List.mem_range.mp hx
    have hx' : x < A.rows * (B.rows * C.rows) := by rw [← Nat.mul_assoc]; exact hx
    simp only [Function.comp_apply]
    rw [getD_map_in _ _ _ (by simpa using hdiv hx) 0 0, hrg (hdiv hx),
      getD_map_in _ _ _ (by simpa using hmod hx') 0 0, hrg (hmod hx'), Nat.mul_comm B.rows C.rows,
      Nat.mod_mul_right_div_self]
  have pC : (List.range (A.rows * B.rows * C.rows)).map (· % C.rows)
      = ((List.range (A.rows * (B.rows * C.rows))).map (· % (B.rows * C.rows))).map (fun q => ((List.range (B.rows * C.rows)).map (· % C.rows)).getD q 0) := by
    rw [← Nat.mul_assoc, List.map_map]
    apply List.map_congr_left
    intro x hx
    have hx := List.mem_range.mp hx
    have hx' : x < A.rows * (B.rows * C.rows) := by rw [← Nat.mul_assoc]; exact hx
    simp only [Function.comp_apply]
    rw [getD_map_in _ _ _ (by simpa using hmod hx') 0 0, hrg (hmod hx'),
      Nat.mod_mod_of_dvd _ (Nat.dvd_mul_left C.rows B.rows)]
  rw [pA, pB, pC, List.append_assoc]

/-! ### Zip and the inner join -/

/-- A column of n rows, each a cell of one shape. -/
structure RowsCol (n : Nat) (c : Value) : Prop where
  shape : c.shape = n :: c.shape.drop 1
  wf : ColWF n c

theorem blocks_all {β : Type} (s : Nat) : ∀ (n : Nat) (es : List β), es.length = n * s →
    (List.range n).flatMap (fun p => (es.drop (p * s)).take s) = es := by
  intro n
  induction n with
  | zero => intro es h; simp at h ⊢; exact (List.length_eq_zero_iff.mp (by simpa using h))
  | succ n ih =>
    intro es h
    rw [List.range_succ_eq_map, List.flatMap_cons, List.flatMap_map]
    have h' : (es.drop s).length = n * s := by rw [List.length_drop, h, Nat.succ_mul]; omega
    have := ih (es.drop s) h'
    simp only [Nat.zero_mul, List.drop_zero, Nat.succ_mul, Nat.add_comm _ s, ← List.drop_drop]
    rw [this, List.take_append_drop]

/-- Picking every row, in order, is the table itself. -/
theorem pick_all (t : Table) (n : Nat) (h : ∀ nc ∈ t.cols, RowsCol n nc.2) :
    t.pick ((List.range n).map some) = t := by
  rw [table_pick]
  obtain ⟨cols⟩ := t
  simp only [Table.mk.injEq]
  conv => rhs; rw [← List.map_id cols]
  apply List.map_congr_left
  intro nc hnc
  obtain ⟨name, c⟩ := nc
  have hc := h _ hnc
  simp only [id]
  congr 1
  rw [colPick_some]
  obtain ⟨sh, ty, es, tp⟩ := c
  have hs : sh = n :: sh.drop 1 := hc.shape
  simp only [List.length_range, Value.mk.injEq, true_and, and_true]
  refine ⟨hs.symm, ?_⟩
  simp only [Value.item]
  exact blocks_all _ n es hc.wf.len

/-- 짐 on two tables of n rows each is their columns side by side. -/
theorem zip_is (A B : Table) (n : Nat) (hA : ∀ nc ∈ A.cols, RowsCol n nc.2) (hB : ∀ nc ∈ B.cols, RowsCol n nc.2)
    (hAB : ∀ m ∈ B.cols.map (·.1), m ∉ A.cols.map (·.1)) :
    (zipPairs .equal n n >>= pairedRows A B) = pure { cols := A.cols ++ B.cols } := by
  have hz : zipPairs .equal n n = pure ((List.range n).map fun i => (some i, some i)) := by
    unfold zipPairs
    simp only [bne_self_eq_false, Bool.and_false, Bool.false_eq_true, ↓reduceIte]
    congr 1
    apply List.map_congr_left
    intro i hi
    have hi := List.mem_range.mp hi
    simp [hi]
  rw [hz, pure_bind, pairedRows_disjoint A B _ hAB]
  simp only [List.map_map, Function.comp_def]
  rw [show (List.range n).map (fun x => some x) = (List.range n).map some from rfl, pick_all A n hA, pick_all B n hB]

/-- 짐 is associative on tables of one row count whose names all differ: both
groupings are the three tables' columns side by side. -/
theorem zip_assoc (A B C : Table) (n : Nat) (hA : ∀ nc ∈ A.cols, RowsCol n nc.2)
    (hB : ∀ nc ∈ B.cols, RowsCol n nc.2) (hC : ∀ nc ∈ C.cols, RowsCol n nc.2)
    (hAB : ∀ m ∈ B.cols.map (·.1), m ∉ A.cols.map (·.1)) (hAC : ∀ m ∈ C.cols.map (·.1), m ∉ A.cols.map (·.1))
    (hBC : ∀ m ∈ C.cols.map (·.1), m ∉ B.cols.map (·.1)) :
    ((zipPairs .equal n n >>= pairedRows A B) >>= fun AB => zipPairs .equal n n >>= pairedRows AB C)
      = ((zipPairs .equal n n >>= pairedRows B C) >>= fun BC => zipPairs .equal n n >>= pairedRows A BC) := by
  have hAB' : ∀ nc ∈ ({ cols := A.cols ++ B.cols } : Table).cols, RowsCol n nc.2 := by
    intro nc hnc
    rcases List.mem_append.mp hnc with h | h
    · exact hA nc h
    · exact hB nc h
  have hBC' : ∀ nc ∈ ({ cols := B.cols ++ C.cols } : Table).cols, RowsCol n nc.2 := by
    intro nc hnc
    rcases List.mem_append.mp hnc with h | h
    · exact hB nc h
    · exact hC nc h
  rw [zip_is A B n hA hB hAB, pure_bind, zip_is B C n hB hC hBC, pure_bind,
    zip_is _ C n hAB' hC (fun m hm => by simp only [List.map_append, List.mem_append, not_or]; exact ⟨hAC m hm, hBC m hm⟩),
    zip_is A _ n hA hBC' (fun m hm => by
      simp only [List.map_append, List.mem_append] at hm
      rcases hm with hm | hm
      · exact hAB m hm
      · exact hAC m hm),
    List.append_assoc]

variable {α : Type}

/-- §6.8: inner join is symmetric for keys of one lane (not Float keys),
`A 잼 B ≅ B 잼 A`: the same column names and
the same rows, each in another order. -/
theorem inner_symm [DecidableEq α] [Inhabited α] (L : KeyLane α) (k : String) (A B : Table) (as bs : List α)
    (hA : A.cols.lookup k = some (keyVec L as)) (hB : B.cols.lookup k = some (keyVec L bs))
    (hwfA : ∀ nc ∈ (dropCol A k).cols, ColWF as.length nc.2)
    (hwfB : ∀ nc ∈ (dropCol B k).cols, ColWF bs.length nc.2)
    (hAB : ∀ n ∈ (dropCol B k).cols.map (·.1), n ∉ (dropCol A k).cols.map (·.1)) :
    ∃ t t', joinOnKey .inner k k A B = pure (.table t) ∧ joinOnKey .inner k k B A = pure (.table t')
      ∧ SameRows t t' := by
  have hBA : ∀ n ∈ (dropCol A k).cols.map (·.1), n ∉ (dropCol B k).cols.map (·.1) := fun n hn hb => hAB n hb hn
  refine ⟨_, _, join_is L k A B as bs .inner (by simp) hA hB hAB, join_is L k B A bs as .inner (by simp) hB hA hBA,
    ?_, ?_⟩
  · rw [joinOf_names, joinOf_names]; exact List.perm_append_comm.cons k
  · rw [rowFns_joinOf L k A B as bs hwfA hwfB _ (pairsAfter_valid as bs .inner (by simp)),
      rowFns_joinOf L k B A bs as hwfB hwfA _ (pairsAfter_valid bs as .inner (by simp)),
      rows_swapped L k A B as bs hBA .inner (by simp)]
    rw [inner_pairs_eq, inner_pairs_eq]
    exact ((matched_swap as bs).map _).symm

end Garo.Proofs.Structure
