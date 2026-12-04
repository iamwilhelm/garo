import Garo.Proofs.FoldTypes

/-
§6.3's fusion laws, proved about the code they go through: `eachUnit`
(`Garo/Core/Data.lean`), which cuts an array into units, runs a function on
each, and stacks the results back. These are the first theorems about that
plumbing; the fold and sort proofs covered the kernels inside a lane.

Each law is stated for every F and G, as Lean functions, under the
conditions the proof needs, asked only of the values each function is given,
so an evaluator closure that refuses a value of the wrong type still meets
them on its own data. Those conditions are part of the result:

- **F and G do not fail.** Fusion reorders evaluation: unfused, F runs on
  every element before G runs on any; fused, F and G alternate. With a
  failing F or G the two forms can report different first errors, so the
  identity holds only for functions that do not fail. An engine that fuses
  must still report the unfused order's first error (§17.7, as §6.11 says
  for packing).
- **Each F and G gives one shape and one element type.** Stacking unifies
  the results' types (an Int among Floats becomes a Float) and refuses
  different shapes, so a function whose result type or shape follows the
  data is outside the law. A function the static type rule types (D76) has
  one result type.
- **Map-map's general form** is `G기 (F기 d) = {G기 (F x)}기 d`. The spec's
  `(F.G)기` form is its special case for an F that returns one scalar per
  element (`map_map`). For an F that returns arrays the outer map hands G one
  element of F's result at a time, which is what #71 found.

The laws: map-map in both forms, select-select (`G니 (F니 d) = {F x ⌊ G x}니 d`),
select-map ordering under `P (F x) = P x`, and `닥 (F기 d) = F (닥 d)` for a
non-decreasing F on a nonempty lane of any ordered type. The map laws hold
on arrays of any shape and element type; the select laws on vectors.

NOTE: an empty array never runs F, and its result's shape and type come
from the term (`elementResult`, D64). The map theorems take arrays with
elements, and an F whose results are nonempty, so that case never arises;
select-map takes the empty result as a hypothesis on `elementResult`.
-/
namespace Garo.Proofs.Fusion

open Garo Garo.Core Garo.Proofs.Order Garo.Proofs.FoldTypes


theorem elemTy_beq_self (τ : ElemTy) : (τ == τ) = true := by
  cases τ with
  | enm t => unfold BEq.beq; unfold instBEqElemTy; dsimp only; unfold instBEqElemTy.beq; simp [enum_beq_self]
  | _ => rfl

theorem unifyTy_self (τ : ElemTy) : unifyTy τ τ = pure τ := by
  cases τ with
  | enm t => simp [unifyTy, enum_beq_self]
  | _ => simp [unifyTy, elemTy_beq_self]

structure Typed (c : List Nat) (τ : ElemTy) (v : Value) : Prop where
  shape : v.shape = c
  ty : v.ty = τ
  len : v.elems.length = prodNat c
  elems : ∀ s ∈ v.elems, s = .absent ∨ s.ty? = some τ

/-- A value that has a type is unchanged by marking it typed (D108): a kernel
that computes its result marks it typed, and gives a typed input back. -/
theorem with_typed_self (v : Value) (h : v.typed = true) : { v with typed := true } = v := by
  cases v; simp_all

/-- Whether a value has a type yet is not part of `Typed`: a value with no
type yet (D108) can still hold cells of one shape and type. -/
theorem Typed.withTyped {c τ} {v : Value} (h : Typed c τ v) (b : Bool) : Typed c τ { v with typed := b } :=
  ⟨h.shape, h.ty, h.len, h.elems⟩

theorem toSym_typed {s : Scalar} (h : s = .absent ∨ s.ty? = some .sym) : s.toSym = s := by
  rcases h with rfl | h
  · rfl
  · cases s <;> simp_all [Scalar.ty?, Scalar.toSym]

theorem coerceTo_elems {c τ} {v : Value} (h : Typed c τ v) (t : ElemTy) (ht : t = τ ∨ t = .int) :
    (v.coerceTo t).elems = v.elems := by
  rcases ht with rfl | rfl
  · have hty := h.ty
    cases t with
    | sym =>
      simp (config := { decide := true }) [Value.coerceTo, hty]
      conv => rhs; rw [← List.map_id v.elems]
      exact List.map_congr_left fun s hs' => toSym_typed (h.elems s hs')
    | enm e =>
      have e1 : (ElemTy.enm e == ElemTy.float) = false := rfl
      have e2 : (ElemTy.enm e == ElemTy.sym) = false := rfl
      simp [Value.coerceTo, hty, e1, e2]
    | _ => simp (config := { decide := true }) [Value.coerceTo, hty]
  · simp (config := { decide := true }) [Value.coerceTo]

theorem coerceTo_typed (v : Value) (t : ElemTy) : (v.coerceTo t).typed = v.typed := by
  unfold Value.coerceTo; split <;> (try split) <;> rfl

theorem foldlM_unify_same (τ : ElemTy) (ts : List ElemTy) (h : ∀ t ∈ ts, t = τ) :
    ts.foldlM unifyTy τ = pure τ := by
  induction ts with
  | nil => rfl
  | cons t ts ih =>
    rw [List.foldlM_cons, h t List.mem_cons_self, unifyTy_self, pure_bind]
    exact ih fun u hu => h u (List.mem_cons_of_mem _ hu)

theorem foldr_elems (cells vs : List Value) (h : cells.map (·.elems) = vs.map (·.elems)) :
    cells.foldr (fun w acc => w.elems ++ acc) [] = vs.flatMap (·.elems) := by
  induction cells generalizing vs with
  | nil => cases vs <;> simp_all
  | cons w ws ih =>
    cases vs with
    | nil => simp at h
    | cons v vs =>
      simp only [List.map_cons, List.cons.injEq] at h
      simp [List.foldr_cons, ih vs h.2, h.1]

theorem stackAfter_typed {c τ} (frame : List Nat) (fb : ElemTy) (vs : List Value) (hne : vs ≠ [])
    (h : ∀ v ∈ vs, Typed c τ v) :
    stackAfter frame fb vs = pure { shape := frame ++ c, ty := τ, elems := vs.flatMap (·.elems) } := by
  cases vs with
  | nil => exact absurd rfl hne
  | cons v rest =>
    have hv := h v List.mem_cons_self
    have hshape : ((v :: rest).all fun w => w.shape == v.shape) = true := by
      simp only [List.all_eq_true]
      intro w hw; rw [(h w hw).shape, hv.shape]; simp
    have htys : ∀ t ∈ ((v :: rest).filter Value.typed).map (·.ty), t = τ := by
      intro t ht
      obtain ⟨w, hw, rfl⟩ := List.mem_map.mp ht
      exact (h w (List.mem_filter.mp hw).1).ty
    unfold stackAfter stack
    simp only [hshape, ite_true]
    have hel : ∀ t, t = τ ∨ t = .int →
        List.foldr (fun w acc => w.elems ++ acc) [] (List.map (Value.coerceTo t) (v :: rest))
          = (v :: rest).flatMap (·.elems) := by
      intro t ht
      apply foldr_elems
      rw [List.map_map]
      exact List.map_congr_left fun w hw => coerceTo_elems (h w hw) t ht
    generalize hT : List.map (fun x => x.ty) (List.filter Value.typed (v :: rest)) = T at htys
    cases T with
    | nil =>
      have hany : ((v :: rest).any Value.typed) = false := by
        have : List.filter Value.typed (v :: rest) = [] := by simpa using hT
        simpa [List.filter_eq_nil_iff] using this
      simp only [pure_bind, hel .int (Or.inr rfl), hany, hv.shape, hv.ty]
      simp
    | cons t ts =>
      have ht : t = τ := htys t List.mem_cons_self
      have hts : ts.foldlM unifyTy t = pure τ := by
        rw [ht]; exact foldlM_unify_same τ ts fun u hu => htys u (List.mem_cons_of_mem _ hu)
      simp only [hts, pure_bind, hel τ (Or.inl rfl), hv.shape, hv.ty]
      simp

theorem mapM_asArray_arr (what : String) (vs : List Value) :
    (vs.map Datum.arr).mapM (·.asArray what) = pure vs := by
  induction vs with
  | nil => rfl
  | cons v vs ih => rw [List.map_cons, List.mapM_cons, ih]; rfl

theorem stackUnits_typed {c τ} (frame : List Nat) (fb : ElemTy) (vs : List Value) (hne : vs ≠ [])
    (h : ∀ v ∈ vs, Typed c τ v) :
    stackUnits frame fb (vs.map .arr)
      = pure (.arr { shape := frame ++ c, ty := τ, elems := vs.flatMap (·.elems) }) := by
  cases vs with
  | nil => exact absurd rfl hne
  | cons v rest =>
    simp only [stackUnits, List.map_cons, List.head?_cons]
    rw [← List.map_cons, mapM_asArray_arr, pure_bind, stackAfter_typed frame fb (v :: rest) hne h]
    rfl

/-- An element of x as `each` hands it to F: a scalar of x's type. -/
def elemUnit (ty : ElemTy) (s : Scalar) : Datum := .arr { shape := [], ty, elems := [s] }

theorem each_elements {c τ} (x : Value) (hx : x.elems ≠ []) (F : Datum → Option Scalar → R Datum)
    (fv : Scalar → Value) (hF : ∀ s ∈ x.elems, F (elemUnit x.ty s) none = pure (.arr (fv s)))
    (hT : ∀ s ∈ x.elems, Typed c τ (fv s)) (empty : Nat → ElemTy → R (Option (List Nat × ElemTy)))
    (keepsLane : Option Bool) (emptyElem : ElemTy → R (Option (List Nat × ElemTy))) :
    eachUnit .elements (.arr x) F empty keepsLane emptyElem
      = pure (.arr { shape := x.shape ++ c, ty := τ, elems := x.elems.flatMap fun s => (fv s).elems }) := by
  have he : x.elems.isEmpty = false := by simpa using hx
  have hm : List.mapM (fun s => F (Datum.arr { shape := [], ty := x.ty, elems := [s] }) none) x.elems
      = pure ((x.elems.map fv).map Datum.arr) := by
    rw [List.map_map]
    simpa [List.mapM_pure, Function.comp_def] using
      mapM_congr_mem' x.elems (f := fun s => F (Datum.arr { shape := [], ty := x.ty, elems := [s] }) none)
        (g := fun s => pure (Datum.arr (fv s))) (fun s hs => hF s hs)
  rw [eachUnit.eq_def]
  dsimp only
  simp only [Datum.asArray, pure_bind, he, Bool.false_eq_true, ite_false, hm]
  rw [stackUnits_typed _ _ _ (by simpa using hx) fun v hv => by
    obtain ⟨s, hs, rfl⟩ := List.mem_map.mp hv; exact hT s hs]
  simp [List.flatMap_map]

/-- With no elements, `each` gives the cell the term's types say one element's
result has (the evaluator's `elementResult`, D64), and runs F on nothing. -/
theorem each_elements_empty (x : Value) (hx : x.elems = []) (F : Datum → Option Scalar → R Datum)
    (empty : Nat → ElemTy → R (Option (List Nat × ElemTy))) (keepsLane : Option Bool)
    (emptyElem : ElemTy → R (Option (List Nat × ElemTy))) (cell : List Nat) (ty : ElemTy)
    (he : emptyElem x.ty = pure (some (cell, ty))) :
    eachUnit .elements (.arr x) F empty keepsLane emptyElem
      = pure (.arr { shape := x.shape ++ cell, ty, elems := [] }) := by
  rw [eachUnit.eq_def]
  dsimp only
  simp only [Datum.asArray, pure_bind, hx, List.isEmpty_nil, ite_true, he]

/-! ### Map-map fusion -/

theorem flatMap_single {β γ : Type} (l : List β) (f : β → γ) : (l.flatMap fun a => [f a]) = l.map f := by
  induction l with
  | nil => rfl
  | cons a as ih => simp [ih]

theorem prodNat_append (a b : List Nat) : prodNat (a ++ b) = prodNat a * prodNat b := by
  have : ∀ (c : Nat) (l : List Nat), l.foldl (· * ·) c = c * l.foldl (· * ·) 1 := by
    intro c l
    induction l generalizing c with
    | nil => simp
    | cons y ys ih => simp only [List.foldl_cons]; rw [ih, ih (1 * y)]; simp [Nat.mul_assoc]
  simp only [prodNat, List.foldl_append]; rw [this]

theorem length_flatMap_const {β : Type} (l : List β) (f : β → List Scalar) (k : Nat)
    (h : ∀ b ∈ l, (f b).length = k) : (l.flatMap f).length = l.length * k := by
  induction l with
  | nil => simp
  | cons b bs ih =>
    simp only [List.flatMap_cons, List.length_append, List.length_cons,
      h b List.mem_cons_self, ih fun c hc => h c (List.mem_cons_of_mem _ hc)]
    simp [Nat.succ_mul, Nat.add_comm]

/-- Map-map fusion, the general form (#71): mapping G over F's map is mapping
`{G기 (F x)}` once. F's results are arrays of one shape c and type τ, with
elements; G's are arrays of one shape and type. -/
theorem map_map_general {c τ c' τ'} (x : Value) (hx : x.elems ≠ []) (hc : prodNat c ≠ 0)
    (F G : Datum → Option Scalar → R Datum) (fv gv : Scalar → Value)
    (hF : ∀ s ∈ x.elems, F (elemUnit x.ty s) none = pure (.arr (fv s)))
    (hFT : ∀ s ∈ x.elems, Typed c τ (fv s))
    (hG : ∀ s ∈ x.elems, ∀ t ∈ (fv s).elems, G (elemUnit τ t) none = pure (.arr (gv t)))
    (hGT : ∀ s ∈ x.elems, ∀ t ∈ (fv s).elems, Typed c' τ' (gv t))
    (e₁ e₂ : Nat → ElemTy → R (Option (List Nat × ElemTy))) (k₁ k₂ : Option Bool)
    (ee₁ ee₂ ee₃ : ElemTy → R (Option (List Nat × ElemTy))) (e₃ : Nat → ElemTy → R (Option (List Nat × ElemTy)))
    (k₃ : Option Bool) :
    (eachUnit .elements (.arr x) F e₁ k₁ ee₁ >>= fun d => eachUnit .elements d G e₂ k₂ ee₂)
      = eachUnit .elements (.arr x)
          (fun u k => F u k >>= fun r => eachUnit .elements r G e₂ k₂ ee₂) e₃ k₃ ee₃ := by
  -- What F's map gives: the results' elements, in order, in shape x.shape ++ c.
  have nonempty : ∀ s ∈ x.elems, (fv s).elems ≠ [] := fun s hs h => hc (by rw [← (hFT s hs).len, h]; rfl)
  have hX : (x.elems.flatMap fun s => (fv s).elems) ≠ [] := by
    obtain ⟨s, hs⟩ := List.exists_mem_of_ne_nil x.elems hx
    intro h
    exact nonempty s hs (List.eq_nil_of_subset_nil (fun a ha => by
      rw [← h]; exact List.mem_flatMap.mpr ⟨s, hs, ha⟩))
  rw [each_elements x hx F fv hF hFT, pure_bind,
    each_elements _ hX G gv (fun t ht => by
      obtain ⟨s, hs, ht⟩ := List.mem_flatMap.mp ht; exact hG s hs t ht) (fun t ht => by
      obtain ⟨s, hs, ht⟩ := List.mem_flatMap.mp ht; exact hGT s hs t ht)]
  -- What the fused map gives each element: G's map over F's result.
  have hH : ∀ s ∈ x.elems, (F (elemUnit x.ty s) none >>= fun r => eachUnit .elements r G e₂ k₂ ee₂)
      = pure (.arr { shape := c ++ c', ty := τ', elems := (fv s).elems.flatMap fun t => (gv t).elems }) := by
    intro s hs
    rw [hF s hs, pure_bind, each_elements (fv s) (nonempty s hs) G gv
      (fun t ht => by rw [(hFT s hs).ty]; exact hG s hs t ht) (hGT s hs), (hFT s hs).shape]
  have hHT : ∀ s ∈ x.elems, Typed (c ++ c') τ'
      { shape := c ++ c', ty := τ', elems := (fv s).elems.flatMap fun t => (gv t).elems } := by
    intro s hs
    refine ⟨rfl, rfl, ?_, ?_⟩
    · rw [length_flatMap_const _ _ (prodNat c') fun t ht => (hGT s hs t ht).len, (hFT s hs).len,
        prodNat_append]
    · intro t ht
      obtain ⟨u, hu, hu'⟩ := List.mem_flatMap.mp ht
      exact (hGT s hs u hu).elems t hu'
  rw [each_elements x hx _ _ hH hHT]
  simp [List.append_assoc, List.flatMap_assoc]

/-- §6.3's map-map fusion, `G기 (F기 d) = (F.G)기 d`, for an F that returns one
scalar of type τ per element: then G runs on F's own result. -/
theorem map_map {c' τ'} (x : Value) (hx : x.elems ≠ []) (τ : ElemTy)
    (F G : Datum → Option Scalar → R Datum) (fs : Scalar → Scalar) (gv : Scalar → Value)
    (hF : ∀ s ∈ x.elems, F (elemUnit x.ty s) none = pure (elemUnit τ (fs s)))
    (hFT : ∀ s ∈ x.elems, fs s = .absent ∨ (fs s).ty? = some τ)
    (hG : ∀ s ∈ x.elems, G (elemUnit τ (fs s)) none = pure (.arr (gv (fs s))))
    (hGT : ∀ s ∈ x.elems, Typed c' τ' (gv (fs s)))
    (e₁ e₂ e₃ : Nat → ElemTy → R (Option (List Nat × ElemTy))) (k₁ k₂ k₃ : Option Bool)
    (ee₁ ee₂ ee₃ : ElemTy → R (Option (List Nat × ElemTy))) :
    (eachUnit .elements (.arr x) F e₁ k₁ ee₁ >>= fun d => eachUnit .elements d G e₂ k₂ ee₂)
      = eachUnit .elements (.arr x) (fun u k => F u k >>= fun r => G r none) e₃ k₃ ee₃ := by
  let fv : Scalar → Value := fun s => { shape := [], ty := τ, elems := [fs s] }
  have hFT' : ∀ s ∈ x.elems, Typed [] τ (fv s) := fun s hs =>
    ⟨rfl, rfl, rfl, fun t ht => by simp [fv] at ht; subst ht; exact hFT s hs⟩
  have hF' : ∀ s ∈ x.elems, F (elemUnit x.ty s) none = pure (.arr (fv s)) := hF
  rw [each_elements x hx F fv hF' hFT', pure_bind]
  have hX : (x.elems.flatMap fun s => (fv s).elems) ≠ [] := by
    simp only [fv, flatMap_single]; simpa using hx
  rw [each_elements _ hX G gv (fun t ht => by
    simp only [fv, flatMap_single] at ht
    obtain ⟨s, hs, rfl⟩ := List.mem_map.mp ht; exact hG s hs) (fun t ht => by
    simp only [fv, flatMap_single] at ht
    obtain ⟨s, hs, rfl⟩ := List.mem_map.mp ht; exact hGT s hs)]
  rw [each_elements x hx _ (fun s => gv (fs s)) (fun s hs => by rw [hF s hs, pure_bind]; exact hG s hs) hGT]
  simp [fv, List.flatMap_assoc]

/-! ### Selecting -/

/-- Item i of a vector is its element i, as a scalar unit. -/
theorem item_vector (ty : ElemTy) (es : List Scalar) (i : Nat) (hi : i < es.length) :
    Datum.arr ((Value.vector ty es).item i) = elemUnit ty es[i] := by
  simp [Value.item, Value.vector, elemUnit, prodNat, List.take_one, List.head?_drop,
    List.getElem?_eq_getElem hi]

/-- A predicate's mask over a vector's items: P's Bool for each element. -/
theorem each_items_mask (ty : ElemTy) (es : List Scalar) (hne : es ≠ []) (P : Datum → Option Scalar → R Datum)
    (p : Scalar → Bool) (hP : ∀ s ∈ es, P (elemUnit ty s) none = pure (elemUnit .bool (.bool (p s))))
    (empty : Nat → ElemTy → R (Option (List Nat × ElemTy))) (keepsLane : Option Bool)
    (emptyElem : ElemTy → R (Option (List Nat × ElemTy))) :
    eachUnit .items (.arr (Value.vector ty es)) P empty keepsLane emptyElem
      = pure (.arr (Value.vector .bool ((es.map p).map .bool))) := by
  have hm : (List.range es.length).mapM (fun i => P (.arr ((Value.vector ty es).item i)) none)
      = pure ((es.map fun s => ({ shape := [], ty := .bool, elems := [.bool (p s)] } : Value)).map Datum.arr) := by
    rw [mapM_congr_mem' (List.range es.length)
      (g := fun i => pure (Datum.arr { shape := [], ty := .bool, elems := [.bool (p (es.getD i .absent))] }))]
    · rw [List.mapM_pure]
      congr 1
      simp only [List.map_map]
      conv => rhs; rw [← map_getD_range es .absent]
      rw [List.map_map]; rfl
    · intro i hi
      have hi := List.mem_range.mp hi
      rw [item_vector ty es i hi, hP _ (List.getElem_mem hi)]
      simp [elemUnit, List.getD_eq_getElem?_getD, List.getElem?_eq_getElem hi]
  rw [eachUnit.eq_def]
  dsimp only
  have hn : es.length ≠ 0 := by simpa using hne
  simp only [needsAxis, Value.vector, Value.isScalar, List.isEmpty_cons, Bool.false_eq_true, ite_false,
    pure_bind, List.headD_cons]
  rw [show (Value.vector ty es) = { shape := [es.length], ty := ty, elems := es } from rfl] at hm
  rw [hm, pure_bind, stackUnits_typed _ _ _ (by simpa using hne) fun v hv => by
    obtain ⟨s, _, rfl⟩ := List.mem_map.mp hv
    exact ⟨rfl, rfl, rfl, fun t ht => by simp at ht; subst ht; exact Or.inr rfl⟩]
  simp only [List.flatMap_map, flatMap_single]
  simp [List.map_map, Function.comp_def]

/-- What `P니 x` runs on a vector (Select.lean's `keep`): P's mask over the
items, the positions where it is true, and a gather at them. -/
def keep (P : Datum → Option Scalar → R Datum) (x : Value)
    (empty : Nat → ElemTy → R (Option (List Nat × ElemTy))) (keepsLane : Option Bool)
    (emptyElem : ElemTy → R (Option (List Nat × ElemTy))) : R Value := do
  let m ← eachUnit .items (.arr x) P empty keepsLane emptyElem
  gatherItems x (positionsValue (← whereTrue (← m.asArray "a criterion")))

theorem keep_vector (ty : ElemTy) (es : List Scalar) (hne : es ≠ []) (P : Datum → Option Scalar → R Datum)
    (p : Scalar → Bool) (hP : ∀ s ∈ es, P (elemUnit ty s) none = pure (elemUnit .bool (.bool (p s))))
    (empty : Nat → ElemTy → R (Option (List Nat × ElemTy))) (keepsLane : Option Bool)
    (emptyElem : ElemTy → R (Option (List Nat × ElemTy))) :
    keep P (Value.vector ty es) empty keepsLane emptyElem = pure (Value.vector ty (es.filter p)) := by
  unfold keep
  rw [each_items_mask ty es hne P p hP, pure_bind]
  simp only [Datum.asArray, pure_bind]
  have h := filterVec_of ty id (fun s => p s) es
  simp only [List.map_id] at h
  unfold filterVec at h
  simp only [Value.vector, List.map_map, Function.comp_def, id] at h ⊢
  exact h

/-- On an empty vector the mask is empty, so nothing is kept. -/
theorem keep_nil (ty : ElemTy) (P : Datum → Option Scalar → R Datum)
    (empty : Nat → ElemTy → R (Option (List Nat × ElemTy))) (keepsLane : Option Bool)
    (emptyElem : ElemTy → R (Option (List Nat × ElemTy))) :
    keep P (Value.vector ty []) empty keepsLane emptyElem = pure (Value.vector ty []) := by
  have hm : eachUnit .items (.arr (Value.vector ty [])) P empty keepsLane emptyElem
      = pure (.arr { shape := [0], ty, elems := [] }) := by
    rw [eachUnit.eq_def]
    simp (config := { decide := true }) [needsAxis, Value.vector, Value.isScalar, stackUnits, stackAfter]
  unfold keep
  rw [hm]
  simp (config := { decide := true }) [Datum.asArray, whereTrue, Value.rank, Value.hasPresent]
  have := gatherItems_vector ty [] [] (by simp)
  simpa [Value.vector] using this

theorem keep_any (ty : ElemTy) (es : List Scalar) (P : Datum → Option Scalar → R Datum)
    (p : Scalar → Bool) (hP : ∀ s ∈ es, P (elemUnit ty s) none = pure (elemUnit .bool (.bool (p s))))
    (empty : Nat → ElemTy → R (Option (List Nat × ElemTy))) (keepsLane : Option Bool)
    (emptyElem : ElemTy → R (Option (List Nat × ElemTy))) :
    keep P (Value.vector ty es) empty keepsLane emptyElem = pure (Value.vector ty (es.filter p)) := by
  cases es with
  | nil => exact keep_nil ty P empty keepsLane emptyElem
  | cons s ss => exact keep_vector ty (s :: ss) (by simp) P p hP empty keepsLane emptyElem

/-- §6.3's select-select fusion, `G니 (F니 d) = {F x ⌊ G x}니 d`: keeping by P
and then by Q is keeping by both, for predicates that do not fail. -/
theorem select_select (ty : ElemTy) (es : List Scalar) (P Q PQ : Datum → Option Scalar → R Datum)
    (p q : Scalar → Bool)
    (hP : ∀ s ∈ es, P (elemUnit ty s) none = pure (elemUnit .bool (.bool (p s))))
    (hQ : ∀ s ∈ es, p s = true → Q (elemUnit ty s) none = pure (elemUnit .bool (.bool (q s))))
    (hPQ : ∀ s ∈ es, PQ (elemUnit ty s) none = pure (elemUnit .bool (.bool (p s && q s))))
    (e₁ e₂ e₃ : Nat → ElemTy → R (Option (List Nat × ElemTy))) (k₁ k₂ k₃ : Option Bool)
    (ee₁ ee₂ ee₃ : ElemTy → R (Option (List Nat × ElemTy))) :
    (keep P (Value.vector ty es) e₁ k₁ ee₁ >>= fun y => keep Q y e₂ k₂ ee₂)
      = keep PQ (Value.vector ty es) e₃ k₃ ee₃ := by
  rw [keep_any ty es P p hP, pure_bind,
    keep_any ty _ Q q (fun s hs => hQ s (List.mem_filter.mp hs).1 (List.mem_filter.mp hs).2),
    keep_any ty es PQ _ hPQ, List.filter_filter]
  congr 3
  funext s
  exact Bool.and_comm _ _

/-- What `F기` gives a vector with elements, when F returns one scalar of
type τ per element. -/
theorem map_vector_ne (ty τ : ElemTy) (es : List Scalar) (hne : es ≠ []) (F : Datum → Option Scalar → R Datum)
    (fs : Scalar → Scalar) (hF : ∀ s ∈ es, F (elemUnit ty s) none = pure (elemUnit τ (fs s)))
    (hFT : ∀ s ∈ es, fs s = .absent ∨ (fs s).ty? = some τ)
    (empty : Nat → ElemTy → R (Option (List Nat × ElemTy))) (keepsLane : Option Bool)
    (emptyElem : ElemTy → R (Option (List Nat × ElemTy))) :
    eachUnit .elements (.arr (Value.vector ty es)) F empty keepsLane emptyElem
      = pure (.arr (Value.vector τ (es.map fs))) := by
  rw [each_elements (Value.vector ty es) (by simpa [Value.vector] using hne) F
    (fun t => { shape := [], ty := τ, elems := [fs t] }) hF
    (fun t ht => ⟨rfl, rfl, rfl, fun u hu => by simp at hu; subst hu; exact hFT t ht⟩)]
  simp [Value.vector, flatMap_single]

/-- What `F기` gives a vector when F returns one scalar of type τ per
element, and the term gives an empty map that type (`elementResult`). -/
theorem map_vector (ty τ : ElemTy) (es : List Scalar) (F : Datum → Option Scalar → R Datum)
    (fs : Scalar → Scalar) (hF : ∀ s ∈ es, F (elemUnit ty s) none = pure (elemUnit τ (fs s)))
    (hFT : ∀ s ∈ es, fs s = .absent ∨ (fs s).ty? = some τ)
    (empty : Nat → ElemTy → R (Option (List Nat × ElemTy))) (keepsLane : Option Bool)
    (emptyElem : ElemTy → R (Option (List Nat × ElemTy))) (he : emptyElem ty = pure (some ([], τ))) :
    eachUnit .elements (.arr (Value.vector ty es)) F empty keepsLane emptyElem
      = pure (.arr (Value.vector τ (es.map fs))) := by
  cases es with
  | nil =>
    rw [each_elements_empty _ rfl F empty keepsLane emptyElem [] τ he]
    rfl
  | cons s ss => exact map_vector_ne ty τ (s :: ss) (by simp) F fs hF hFT empty keepsLane emptyElem

/-- §6.3's select-map ordering, `F기 (P니 d) = P니 (F기 d)`, when P does not
care whether F ran: P (F x) = P x. -/
theorem select_map (ty τ : ElemTy) (es : List Scalar) (F P P' : Datum → Option Scalar → R Datum)
    (fs : Scalar → Scalar) (p p' : Scalar → Bool)
    (hF : ∀ s ∈ es, F (elemUnit ty s) none = pure (elemUnit τ (fs s)))
    (hFT : ∀ s ∈ es, fs s = .absent ∨ (fs s).ty? = some τ)
    (hP : ∀ s ∈ es, P (elemUnit ty s) none = pure (elemUnit .bool (.bool (p s))))
    (hP' : ∀ s ∈ es, P' (elemUnit τ (fs s)) none = pure (elemUnit .bool (.bool (p' (fs s)))))
    (hind : ∀ s ∈ es, p' (fs s) = p s)
    (e₁ : Nat → ElemTy → R (Option (List Nat × ElemTy))) (k₁ : Option Bool)
    (ee₁ : ElemTy → R (Option (List Nat × ElemTy))) (he : ee₁ ty = pure (some ([], τ)))
    (e₃ e₄ : Nat → ElemTy → R (Option (List Nat × ElemTy))) (k₃ k₄ : Option Bool)
    (ee₃ ee₄ : ElemTy → R (Option (List Nat × ElemTy))) :
    (keep P (Value.vector ty es) e₃ k₃ ee₃ >>= fun y => eachUnit .elements (.arr y) F e₁ k₁ ee₁)
      = (eachUnit .elements (.arr (Value.vector ty es)) F e₁ k₁ ee₁ >>= fun d => do
          let y ← d.asArray "a filter"
          Datum.arr <$> keep P' y e₄ k₄ ee₄) := by
  rw [keep_any ty es P p hP, pure_bind,
    map_vector ty τ _ F fs (fun s hs => hF s (List.mem_filter.mp hs).1)
      (fun s hs => hFT s (List.mem_filter.mp hs).1) e₁ k₁ ee₁ he,
    map_vector ty τ es F fs hF hFT e₁ k₁ ee₁ he, pure_bind]
  simp only [Datum.asArray, pure_bind]
  rw [keep_any τ _ P' p' (fun t ht => by obtain ⟨s, hs, rfl⟩ := List.mem_map.mp ht; exact hP' s hs),
    List.filter_map]
  have hf : es.filter (p' ∘ fs) = es.filter p :=
    List.filter_congr fun s hs => by simp [hind s hs]
  rw [hf]
  rfl

/-! ### Max of a non-decreasing map -/

/-- A non-decreasing function moves a max to the max of the moved values. -/
theorem maxOf_mono {α : Type} (L : FoldLane α) (fa : α → α)
    (mono : ∀ a b, L.lt a b = true → L.lt (fa b) (fa a) = false) (a b : α) :
    maxOf L.lt (fa a) (fa b) = fa (maxOf L.lt a b) := by
  unfold maxOf
  by_cases hab : L.lt a b = true
  · by_cases h : L.lt (fa a) (fa b) = true
    · simp [hab, h]
    · have e := L.noTies _ _ (by simpa using h) (mono a b hab)
      simp [hab, e]
  · have hab' : L.lt a b = false := by simpa using hab
    by_cases hba : L.lt b a = true
    · simp [hab', mono b a hba]
    · have e := L.noTies a b hab' (by simpa using hba)
      subst e
      simp

theorem foldl_maxOf_mono {α : Type} (L : FoldLane α) (fa : α → α)
    (mono : ∀ a b, L.lt a b = true → L.lt (fa b) (fa a) = false) (a : α) (as : List α) :
    (as.map fa).foldl (maxOf L.lt) (fa a) = fa (as.foldl (maxOf L.lt) a) := by
  induction as generalizing a with
  | nil => rfl
  | cons b bs ih => simp only [List.map_cons, List.foldl_cons, maxOf_mono L fa mono, ih]

/-- §6.3's `닥 (F기 d) = F (닥 d)`, for a non-decreasing F on a nonempty lane of
any ordered type: F runs once, on the max, not once per element. F need only
act as `fa` on the lane's own values (the max is one of them). -/
theorem max_of_monotone_map {α : Type} (L : FoldLane α) (hty : ∀ a, (L.g a).ty? = some L.ty)
    (F : Datum → Option Scalar → R Datum) (fs : Scalar → Scalar) (fa : α → α) (a : α) (as : List α)
    (hF : ∀ b ∈ a :: as, F (elemUnit L.ty (L.g b)) none = pure (elemUnit L.ty (fs (L.g b))))
    (hfa : ∀ b ∈ a :: as, fs (L.g b) = L.g (fa b))
    (mono : ∀ a b, L.lt a b = true → L.lt (fa b) (fa a) = false)
    (empty : Nat → ElemTy → R (Option (List Nat × ElemTy))) (keepsLane : Option Bool)
    (emptyElem : ElemTy → R (Option (List Nat × ElemTy))) :
    (eachUnit .elements (.arr (L.vec (a :: as))) F empty keepsLane emptyElem >>= fun d => do
        aggregate .max L.ty (← d.asArray "a max").elems)
      = (aggregate .max L.ty ((a :: as).map L.g) >>= fun r => do
          pure (← (← F (elemUnit L.ty r) none).asArray "F").first) := by
  have hF' : ∀ s ∈ (a :: as).map L.g, F (elemUnit L.ty s) none = pure (elemUnit L.ty (fs s)) := by
    intro s hs; obtain ⟨b, hb, rfl⟩ := List.mem_map.mp hs; exact hF b hb
  have hT : ∀ s ∈ (a :: as).map L.g, fs s = .absent ∨ (fs s).ty? = some L.ty := by
    intro s hs
    obtain ⟨b, hb, rfl⟩ := List.mem_map.mp hs
    rw [hfa b hb]; exact Or.inr (hty _)
  rw [map_vector_ne L.ty L.ty _ (by simp) F fs hF' hT, pure_bind]
  simp only [Datum.asArray, pure_bind, Value.vector]
  have hm : ((a :: as).map L.g).map fs = ((a :: as).map fa).map L.g := by
    rw [List.map_map, List.map_map]
    exact List.map_congr_left fun b hb => hfa b hb
  rw [hm, reduce_max_is L, reduce_max_is L]
  have h1 := foldlM_bin L.maxE (fa a) (as.map fa)
  have h2 := foldlM_bin L.maxE a as
  simp only [FoldLane.maxE] at h1 h2
  have hmem := foldl_maxOf_mem L.lt a as
  simp only [extremeOf, List.map_cons, FoldLane.maxE, h1, h2, pure_bind, hF _ hmem]
  rw [foldl_maxOf_mono L fa mono, hfa _ hmem]
  rfl

/-! ### The hypotheses can be met

A law whose hypotheses no function satisfies would say nothing. Doubling,
then adding one, on a vector of Ints, meets `map_map`'s, though both refuse
anything but an Int, as the evaluator's closures refuse values of the wrong
type: the hypotheses ask only about the values the maps visit. -/

private def dbl : Scalar → Scalar | .int v => .int (2 * v) | s => s

/-- Doubling, which refuses anything but an Int, as the evaluator's `{x × 2}`
refuses a Sym. -/
private def doubleF : Datum → Option Scalar → R Datum := fun u _ => match u with
  | .arr v => match v.first with
    | .int n => pure (elemUnit .int (.int (2 * n)))
    | _ => fail .typeErr "doubling needs an Int"
  | _ => fail .typeErr "doubling needs an array"

private def addOneG : Datum → Option Scalar → R Datum := fun u _ => match u with
  | .arr v => match v.first with
    | .int n => pure (elemUnit .int (.int (n + 1)))
    | _ => fail .typeErr "adding one needs an Int"
  | _ => fail .typeErr "adding one needs an array"

example (e : Nat → ElemTy → R (Option (List Nat × ElemTy))) (k : Option Bool)
    (ee : ElemTy → R (Option (List Nat × ElemTy))) :
    (eachUnit .elements (.arr (Value.vector .int [.int 1, .int 2])) doubleF e k ee >>= fun d =>
        eachUnit .elements d addOneG e k ee)
      = eachUnit .elements (.arr (Value.vector .int [.int 1, .int 2]))
          (fun u k => doubleF u k >>= fun r => addOneG r none) e k ee :=
  map_map _ (by simp [Value.vector]) .int doubleF addOneG dbl
    (fun s => { shape := [], ty := .int, elems := [match s with | .int n => .int (n + 1) | s => s] })
    (fun s hs => by simp [Value.vector] at hs; rcases hs with rfl | rfl <;> rfl)
    (fun s hs => by simp [Value.vector] at hs; rcases hs with rfl | rfl <;> simp [dbl, Scalar.ty?])
    (fun s hs => by simp [Value.vector] at hs; rcases hs with rfl | rfl <;> rfl)
    (fun s hs => by
      simp [Value.vector] at hs
      rcases hs with rfl | rfl <;>
        exact ⟨rfl, rfl, rfl, by intro t ht; simp [dbl] at ht; subst ht; simp [Scalar.ty?]⟩)
    e e e k k k ee ee ee

end Garo.Proofs.Fusion
