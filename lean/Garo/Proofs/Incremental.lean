import Garo.Proofs.FoldTypes

/-
§6.10's incrementalization classes, proved about the aggregate kernels
(`aggregate`, and the exact Float sum's `SumState`). The table says which
aggregates a reactive runtime may keep up to date from inserts and deletes
instead of recomputing; these theorems say when that equals a recompute.

- **Fully incremental, for Ints:** sum, count and product. Inserting a batch
  anywhere adds its sum and count, or multiplies by its product; deleting an
  element subtracts it, and one, or divides by it (`int_sum_count`,
  `int_prod`). A zero factor is the exception: `[0, 0]` and `[0, 5]` have
  product 0, and deleting a 0 leaves 0 and 5 (`int_prod_zero_needs_rescan`).
- **Fully incremental, for Floats, through the exact sum's state** (D45.1).
  The state is the finite elements' units of 2⁻¹⁰⁷⁴ and whether +∞ or −∞
  appeared (`state_closed`). Inserting a batch merges its state
  (`stateOf_insert`); deleting a finite element subtracts its units
  (`stateOf_delete`); and the sum is the state's result, so the maintained
  sum equals a recompute (`float_sum_delete`, `float_sum_insert`; D30).
- **Deleting an infinity cannot be done from that state**
  (`stateOf_delete_inf`): it records whether an infinity appeared, not how
  many, so an engine counts the infinities.
- **Insert-only:** max and min continue their fold from the current value.
  Appending holds for every type, Floats included (`max_insert`,
  `min_insert`); inserting anywhere holds for every ordered type
  (`max_insert_anywhere`, `min_insert_anywhere`), and for Floats too
  (`float_max_insert_anywhere`, `float_min_insert_anywhere` in
  `FloatMaxMin.lean`, D105). A delete cannot be
  done from the max alone: `[3, 3]` and `[3, 1]` have max 3, and deleting a
  3 leaves 3 and 1 (`max_delete_needs_rescan`), so an engine rescans or
  keeps more than the max.
- **Decomposable:** a Text sum joins its parts' sums in order
  (`text_sum_parts`); a delete cannot be done from the sum and the deleted
  text alone (`text_delete_needs_place`): it needs the element's place.
- **By decomposition:** a mean is its sum divided by its count
  (`mean_is_sum_over_count`), for Ints and Floats, so it is kept as the two.
  A Date or Duration mean is the day sum's floor over the count
  (`reduce_mean_days`).
- **Absence is counted:** every aggregate but a fold is absent while its
  lane holds an absent element (`absent_while_any`), so an engine counts
  those too.

NOTE: these are laws about the kernels. The interpreter recomputes; it keeps
no incremental state. The theorems say what an engine that keeps one may do.
A Float product rounds at each step, so it is not incremental (§6.1):
`float_prod_order` and `float_prod_delete` show one case, by evaluating
Lean's Float model (an IEEE 754 binary64 defined in Lean). No law here
assumes a fact about Floats.
-/
namespace Garo.Proofs.Incremental

open Garo Garo.Core Garo.Proofs Garo.Proofs.Order Garo.Proofs.FoldTypes

/-- +∞ and −∞, as the exact sum's state sees them. -/
def isPosInf (x : Float) : Bool := x.isInf && decide (x > 0)
def isNegInf (x : Float) : Bool := x.isInf && !decide (x > 0)

/-- The units of a lane's finite elements. -/
def finiteUnits (xs : List Float) : Int := ((xs.filter (!·.isInf)).map unitsOf).sum

/-- The exact Float sum's state over a lane, in closed form: its finite
elements' units, and whether it holds +∞ or −∞. -/
theorem state_closed (s : SumState) (xs : List Float) :
    xs.foldl SumState.add s = { units := s.units + finiteUnits xs,
                                posInf := s.posInf || xs.any isPosInf,
                                negInf := s.negInf || xs.any isNegInf } := by
  induction xs generalizing s with
  | nil => simp [finiteUnits]
  | cons x xs ih =>
    rw [List.foldl_cons, ih]
    unfold SumState.add
    by_cases h : x.isInf = true
    · by_cases hp : x > 0
      · simp [h, hp, isPosInf, isNegInf, finiteUnits]
      · simp [h, hp, isPosInf, isNegInf, finiteUnits]
    · simp [h, isPosInf, isNegInf, finiteUnits]
      omega

/-- A lane's exact-sum state. -/
def stateOf (xs : List Float) : SumState := xs.foldl SumState.add {}

theorem stateOf_closed (xs : List Float) :
    stateOf xs = { units := finiteUnits xs, posInf := xs.any isPosInf, negInf := xs.any isNegInf } := by
  rw [stateOf, state_closed]; simp

/-- Two states merged: what inserting one lane's elements into the other does. -/
def mergeState (s t : SumState) : SumState :=
  { units := s.units + t.units, posInf := s.posInf || t.posInf, negInf := s.negInf || t.negInf }

/-- Inserting a batch anywhere merges its state into the lane's (§6.10: sum is
fully incremental). The order of the elements does not matter (D45.1). -/
theorem stateOf_insert (as bs cs : List Float) :
    stateOf (as ++ bs ++ cs) = mergeState (stateOf (as ++ cs)) (stateOf bs) := by
  simp only [stateOf_closed, mergeState, finiteUnits, List.filter_append, List.map_append, List.sum_append,
    List.any_append, SumState.mk.injEq]
  refine ⟨by omega, ?_, ?_⟩ <;> cases List.any as _ <;> cases List.any bs _ <;> cases List.any cs _ <;> rfl

/-- A lane split at position i: the elements before, the element, the elements after. -/
theorem split_at {α : Type} (xs : List α) (i : Nat) (hi : i < xs.length) :
    xs = xs.take i ++ xs[i] :: xs.drop (i + 1) ∧ xs.eraseIdx i = xs.take i ++ xs.drop (i + 1) := by
  refine ⟨?_, List.eraseIdx_eq_take_drop_succ xs i⟩
  conv => lhs; rw [← List.take_append_drop i xs]
  rw [List.drop_eq_getElem_cons hi]

/-- Deleting a finite element subtracts its units, and leaves the infinities
as they were (§6.10: sum is fully incremental, for finite elements). -/
theorem stateOf_delete (xs : List Float) (i : Nat) (hi : i < xs.length) (hfin : xs[i].isInf = false) :
    stateOf (xs.eraseIdx i) = { stateOf xs with units := (stateOf xs).units - unitsOf xs[i] } := by
  obtain ⟨hx, he⟩ := split_at xs i hi
  have hs : stateOf xs = stateOf (xs.take i ++ xs[i] :: xs.drop (i + 1)) := congrArg stateOf hx
  rw [he, hs]
  have hp : isPosInf xs[i] = false := by simp [isPosInf, hfin]
  have hn : isNegInf xs[i] = false := by simp [isNegInf, hfin]
  simp only [stateOf_closed, finiteUnits, List.filter_append, List.filter_cons, hfin, Bool.not_false, ↓reduceIte,
    List.map_append, List.map_cons, List.sum_append, List.sum_cons, List.any_append, List.any_cons, hp, hn,
    Bool.false_or, SumState.mk.injEq]
  refine ⟨by omega, trivial, trivial⟩

/-- Deleting an infinity cannot be done from the state: a lane holding +∞
once and one holding it twice have the same state, and deleting one +∞
leaves different states. So an engine keeps how many infinities it saw. -/
theorem stateOf_delete_inf (x : Float) (hinf : x.isInf = true) (hpos : x > 0) :
    stateOf [x] = stateOf [x, x] ∧ stateOf ([x].eraseIdx 0) ≠ stateOf ([x, x].eraseIdx 0) := by
  have hp : isPosInf x = true := by simp [isPosInf, hinf, hpos]
  refine ⟨?_, ?_⟩
  · simp [stateOf_closed, finiteUnits, hinf, hp]
  · simp [stateOf_closed, finiteUnits, hinf, hp]

/-- A Float lane's sum is its state's result: the engine that keeps the state
gives what a recompute gives. -/
theorem reduce_sum_float (xs : List Float) :
    aggregate .sum .float (xs.map .float) = (stateOf xs).result >>= fun r => pure (.float r) := by
  simp (config := { decide := true }) only [aggregate, sumOf, needsNumbers, List.any_map, Function.comp_def,
    Scalar.isAbsent, floatsOf, List.map_map]
  simp [exactSum, stateOf]

/-- So a Float sum after deleting a finite element is the maintained state's
result (D30: a running total kept by additions and subtractions equals a
recompute). -/
theorem float_sum_delete (xs : List Float) (i : Nat) (hi : i < xs.length) (hfin : xs[i].isInf = false) :
    aggregate .sum .float ((xs.eraseIdx i).map .float)
      = ({ stateOf xs with units := (stateOf xs).units - unitsOf xs[i] } : SumState).result >>= fun r => pure (.float r) := by
  rw [reduce_sum_float, stateOf_delete xs i hi hfin]

theorem float_sum_insert (as bs cs : List Float) :
    aggregate .sum .float ((as ++ bs ++ cs).map .float)
      = (mergeState (stateOf (as ++ cs)) (stateOf bs)).result >>= fun r => pure (.float r) := by
  rw [reduce_sum_float, stateOf_insert]

/-! ### Ints: sum, count and product -/

theorem sum_eraseIdx (xs : List Int) (i : Nat) (hi : i < xs.length) : (xs.eraseIdx i).sum = xs.sum - xs[i] := by
  obtain ⟨hx, he⟩ := split_at xs i hi
  have hs : xs.sum = (xs.take i ++ xs[i] :: xs.drop (i + 1)).sum := congrArg List.sum hx
  rw [he, hs]
  simp only [List.sum_append, List.sum_cons]
  omega

theorem length_eraseIdx' {α : Type} (xs : List α) (i : Nat) (hi : i < xs.length) : (xs.eraseIdx i).length = xs.length - 1 := by
  simp [List.length_eraseIdx, hi]

/-- §6.10, sum and count: inserting a batch adds its sum and its count, and
deleting an element subtracts it and one. -/
theorem int_sum_count (as bs cs : List Int) (xs : List Int) (i : Nat) (hi : i < xs.length) :
    aggregate .sum .int (ints (as ++ bs ++ cs)) = pure (.int ((as ++ cs).sum + bs.sum))
    ∧ aggregate .count .int (ints (as ++ bs ++ cs)) = pure (.int ((as ++ cs).length + bs.length))
    ∧ aggregate .sum .int (ints (xs.eraseIdx i)) = pure (.int (xs.sum - xs[i]))
    ∧ aggregate .count .int (ints (xs.eraseIdx i)) = pure (.int (xs.length - 1)) := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · rw [reduce_sum]; simp only [List.sum_append]; congr 2; omega
  · rw [reduce_count]; simp only [List.length_append]; congr 2; omega
  · rw [reduce_sum, sum_eraseIdx xs i hi]
  · rw [reduce_count, length_eraseIdx' xs i hi]
    congr 2
    omega

theorem prod_eraseIdx (xs : List Int) (i : Nat) (hi : i < xs.length) : prod (xs.eraseIdx i) * xs[i] = prod xs := by
  obtain ⟨hx, he⟩ := split_at xs i hi
  have hs : prod xs = prod (xs.take i ++ xs[i] :: xs.drop (i + 1)) := congrArg prod hx
  rw [he, hs, prod_append, prod_append, show xs[i] :: xs.drop (i + 1) = [xs[i]] ++ xs.drop (i + 1) from rfl,
    prod_append]
  simp only [prod, List.foldl_cons, List.foldl_nil, Int.one_mul]
  rw [Int.mul_assoc, Int.mul_comm (List.foldl (· * ·) 1 (List.drop (i + 1) xs)) xs[i], ← Int.mul_assoc]

/-- §6.10, product, for Ints: inserting a batch multiplies by its product, and
deleting a nonzero element divides by it, exactly. -/
theorem int_prod (as bs cs : List Int) (xs : List Int) (i : Nat) (hi : i < xs.length) (hnz : xs[i] ≠ 0) :
    aggregate .prod .int (ints (as ++ bs ++ cs)) = pure (.int (prod (as ++ cs) * prod bs))
    ∧ aggregate .prod .int (ints (xs.eraseIdx i)) = pure (.int (prod xs / xs[i])) := by
  refine ⟨?_, ?_⟩
  · rw [reduce_prod, prod_append, prod_append, prod_append]
    congr 2
    rw [Int.mul_assoc, Int.mul_comm (prod bs) (prod cs), ← Int.mul_assoc]
  · rw [reduce_prod, ← prod_eraseIdx xs i hi, Int.mul_ediv_cancel _ hnz]

/-- A zero factor is why §6.1's product inverse has its asterisk: `[0, 0]`
and `[0, 5]` both have product 0, and deleting their first 0 leaves 0 and 5.
So no rule from the product and the deleted value gives the new product. -/
theorem int_prod_zero_needs_rescan :
    prod [0, 0] = prod [0, 5] ∧ ([0, 0] : List Int)[0] = ([0, 5] : List Int)[0]
      ∧ prod ([0, 0].eraseIdx 0) ≠ prod ([0, 5].eraseIdx 0) := by
  decide

/-- A Float product's bits, as the kernel computes it, or none if it fails. -/
def floatProdBits (xs : List Float) : Option UInt64 :=
  match aggregate .prod .float (xs.map .float) with
  | .ok (.float a) => some a.toBits
  | _ => none

/-- A Float product rounds at each step, left to right (D43), so its order
matters: `[0.1, 0.2, 0.3]` gives 0.006000000000000001 and `[0.1, 0.3, 0.2]`
gives 0.006 (examples F21, F22). Unlike a Float sum, it has no exact state to
keep. Proved by evaluating Lean's Float model, an IEEE 754 binary64 defined
in Lean, so no fact about Floats is assumed. -/
theorem float_prod_order : floatProdBits [0.1, 0.2, 0.3] ≠ floatProdBits [0.1, 0.3, 0.2] := by
  decide

/-- And dividing a deleted factor back out is not the recompute: 0.2 out of
`[0.1, 0.2, 0.3]` gives 0.030000000000000002, and `[0.1, 0.3]` gives 0.03
(examples F23, F24). So a Float product is not incremental. -/
theorem float_prod_delete :
    ((floatProdBits [0.1, 0.2, 0.3]).map fun b => (Float.ofBits b / 0.2).toBits) ≠ floatProdBits [0.1, 0.3] := by
  decide

/-! ### Max and min: insert-only -/

/-- §6.10, max: appending compares the new elements with the current max, for
every element type, Floats included: the lane's fold continues from it. -/
theorem max_insert (ty : ElemTy) (x : Scalar) (rest ys : List Scalar)
    (h : ∀ s ∈ x :: rest ++ ys, s.isAbsent = false) :
    aggregate .max ty (x :: rest ++ ys) = aggregate .max ty (x :: rest) >>= fun m => ys.foldlM (scalarBinop .max) m := by
  have h1 : (x :: (rest ++ ys)).any Scalar.isAbsent = false := no_absent_any (by simpa using h)
  have h2 : (x :: rest).any Scalar.isAbsent = false :=
    no_absent_any fun s hs => h s (by simp at hs ⊢; rcases hs with hs | hs <;> simp [hs])
  simp only [aggregate, List.cons_append, h1, h2, Bool.false_eq_true, ↓reduceIte]
  rw [List.foldlM_append]
theorem min_insert (ty : ElemTy) (x : Scalar) (rest ys : List Scalar)
    (h : ∀ s ∈ x :: rest ++ ys, s.isAbsent = false) :
    aggregate .min ty (x :: rest ++ ys) = aggregate .min ty (x :: rest) >>= fun m => ys.foldlM (scalarBinop .min) m := by
  have h1 : (x :: (rest ++ ys)).any Scalar.isAbsent = false := no_absent_any (by simpa using h)
  have h2 : (x :: rest).any Scalar.isAbsent = false :=
    no_absent_any fun s hs => h s (by simp at hs ⊢; rcases hs with hs | hs <;> simp [hs])
  simp only [aggregate, List.cons_append, h1, h2, Bool.false_eq_true, ↓reduceIte]
  rw [List.foldlM_append]
/-- §6.10, max and min, for every ordered type: inserting a batch anywhere in a
nonempty lane, its front included, compares it with the current value,
because they ignore the lane's order (§6.1). Floats get only `max_insert`'s insert at the end: their order
independence (D89) needs facts Lean's `Float` does not give. -/
theorem max_insert_anywhere {α : Type} (L : FoldLane α) (as bs cs : List α) (hne : as ++ cs ≠ []) :
    aggregate .max L.ty ((as ++ bs ++ cs).map L.g)
      = aggregate .max L.ty ((as ++ cs).map L.g) >>= fun m => (bs.map L.g).foldlM (scalarBinop .max) m := by
  obtain ⟨x, rest, hxr⟩ : ∃ x rest, as ++ cs = x :: rest := by
    cases h : as ++ cs with
    | nil => exact absurd h hne
    | cons x rest => exact ⟨x, rest, rfl⟩
  have hp : List.Perm (as ++ bs ++ cs) (x :: rest ++ bs) := by
    rw [← hxr]
    simp only [List.append_assoc]
    exact List.Perm.append_left _ List.perm_append_comm
  rw [max_perm L hp, hxr]
  have := max_insert L.ty (L.g x) (rest.map L.g) (bs.map L.g)
    (fun s hs => by
      simp only [List.cons_append, List.mem_cons, List.mem_append, List.mem_map] at hs
      rcases hs with rfl | ⟨a, -, rfl⟩ | ⟨a, -, rfl⟩ <;> exact L.present _)
  simpa [List.map_append] using this

theorem min_insert_anywhere {α : Type} (L : FoldLane α) (as bs cs : List α) (hne : as ++ cs ≠ []) :
    aggregate .min L.ty ((as ++ bs ++ cs).map L.g)
      = aggregate .min L.ty ((as ++ cs).map L.g) >>= fun m => (bs.map L.g).foldlM (scalarBinop .min) m := by
  obtain ⟨x, rest, hxr⟩ : ∃ x rest, as ++ cs = x :: rest := by
    cases h : as ++ cs with
    | nil => exact absurd h hne
    | cons x rest => exact ⟨x, rest, rfl⟩
  have hp : List.Perm (as ++ bs ++ cs) (x :: rest ++ bs) := by
    rw [← hxr]
    simp only [List.append_assoc]
    exact List.Perm.append_left _ List.perm_append_comm
  rw [min_perm L hp, hxr]
  have := min_insert L.ty (L.g x) (rest.map L.g) (bs.map L.g)
    (fun s hs => by
      simp only [List.cons_append, List.mem_cons, List.mem_append, List.mem_map] at hs
      rcases hs with rfl | ⟨a, -, rfl⟩ | ⟨a, -, rfl⟩ <;> exact L.present _)
  simpa [List.map_append] using this

/-- §6.10, max: a delete cannot be done from the max alone. `[3, 3]` and
`[3, 1]` have the same max, and deleting the same value, their first 3, leaves
3 and 1. So an engine rescans, or keeps more than the max. -/
theorem max_delete_needs_rescan :
    aggregate .max .int (ints [3, 3]) = aggregate .max .int (ints [3, 1])
      ∧ ([3, 3] : List Int)[0] = ([3, 1] : List Int)[0]
      ∧ aggregate .max .int (ints ([3, 3].eraseIdx 0)) ≠ aggregate .max .int (ints ([3, 1].eraseIdx 0)) := by
  refine ⟨?_, rfl, ?_⟩
  · show aggregate .max .int (ints (3 :: [3])) = aggregate .max .int (ints (3 :: [1]))
    rw [reduce_max, reduce_max]; rfl
  · show aggregate .max .int (ints (3 :: [])) ≠ aggregate .max .int (ints (1 :: []))
    rw [reduce_max, reduce_max]
    simp [pure, Except.pure]

/-! ### Mean, Text, absence -/

/-- §6.10, mean: a mean is its sum divided by its count, so an engine keeps
the two, each fully incremental, and divides on demand (`당 = 닫 ÷ 담`). -/
theorem mean_is_sum_over_count (ty : ElemTy) (hty : ty = .int ∨ ty = .float) (x : Scalar) (rest : List Scalar)
    (h : ∀ s ∈ x :: rest, s.isAbsent = false) :
    aggregate .mean ty (x :: rest)
      = (aggregate .sum ty (x :: rest) >>= fun s => aggregate .count ty (x :: rest) >>= fun c => scalarBinop .div s c) := by
  have h1 := no_absent_any h
  rcases hty with rfl | rfl <;>
    simp (config := { decide := true }) only [aggregate, h1, Bool.false_eq_true, ↓reduceIte, needsNumbers,
      List.isEmpty_cons, sumOf] <;> simp [bind, Except.bind, pure, Except.pure] <;> rfl

/-- §6.10, Text sum: decomposable. A batch's sum joins the parts' sums in their
order. -/
theorem text_sum_parts (a b c : List String) :
    aggregate .sum .text ((a ++ b ++ c).map .text) = pure (.text (String.join a ++ String.join b ++ String.join c)) := by
  rw [reduce_sum_text, String.join_append, String.join_append]

/-- A Text sum's delete needs the element's place: in `["a", "b", "a"]`,
deleting the first "a" leaves "ba" and the last leaves "ab", from the same sum
and the same deleted text. -/
theorem text_delete_needs_place :
    aggregate .sum .text (["a", "b", "a"].eraseIdx 0 |>.map .text)
      ≠ aggregate .sum .text (["a", "b", "a"].eraseIdx 2 |>.map .text) := by
  rw [reduce_sum_text, reduce_sum_text]
  simp only [pure, Except.pure, ne_eq, Except.ok.injEq, Scalar.text.injEq]
  decide

/-- Absence is counted, not folded: any aggregate but a fold is absent while
its lane holds an absent element (§17.5), so an engine keeps how many it has. -/
theorem absent_while_any (agg : Agg) (hagg : ∀ f, agg ≠ .fold f) (ty : ElemTy) (xs : List Scalar)
    (h : ∃ x ∈ xs, x.isAbsent = true) : aggregate agg ty xs = pure .absent := by
  have hany : xs.any Scalar.isAbsent = true := List.any_eq_true.mpr h
  cases agg with
  | fold f => exact absurd rfl (hagg f)
  | _ => simp [aggregate, hany]

end Garo.Proofs.Incremental
