import Garo.Proofs.UnitFusion
import Garo.Eval

/-
§4.8's keyed-arm literals, proved about the kernels the evaluator's dispatch
calls: `scrutinize` (how a key is read) and `checkArms` (the formation checks,
D23.3, D23.5, D68). Also §4.8's "`{ `some v ⇒ v, `none ⇒ 0 }` is what 깊 0
means", at the element map (`eachUnit`) and the fill kernel (`fill`).

- `arms_cover`: coverage. A literal with no else arm whose checks pass has an
  arm for its key, so "no arm for" never follows a passed check.
- `checkArms_closed`, `checkArms_openSym`: what the checks guarantee. With no
  else arm, a closed domain is exhaustive and every declared value has an
  arm; every arm's key is a declared value or `none; open Syms need an else
  arm.
- `scrutinize_option`, `scrutinize_bool`, `scrutinize_result`,
  `scrutinize_absent_passes`: how a key is read (D68.1–D68.3).
- `option_literal_fill`, `option_literal_fill_float`: the Option literal,
  mapped over an array, is `깊 p`, when p has the array's type, and when the
  array is Float with a present cell and p is an Int. These were D87's
  cases.
- `option_literal_fill_met`: under D91, which meets each arm's result to the
  type every arm's form gives, it is `깊 p` for every Int and Float pairing,
  whatever the data holds.

NOTE: the conditions are part of the result.

- The evaluator's `dispatch` is a `partial def`, so these theorems are about
  the kernels it calls. That it picks the arm whose key is the tag read, and
  binds the value the key carries, is read from the code, not proved. The
  theorems about 깊 take the literal's per-element results as a hypothesis
  on the operand.
- An enum key's index is in range. The interpreter refuses an enum value
  outside its declaration when it makes one.
- Before D91 the literal and 깊 could differ outside D87's two cases (tracker
  #74): `{ `some v ⇒ v, `none ⇒ 2.5 }기 [1, 2]` was `[1, 2]`, where
  `깊 2.5 [1, 2]` is `[1.0, 2.0]`. D91 meets each arm's result to every
  arm's type, and examples K37–K45 in `values.md` now agree with 깊. The
  enum-and-Sym pairing is checked by example only (K44, K45).
- The Choose fork (`Abs`, example K18 in `values.md`) runs through the
  evaluator, so it is pinned by example only. `Pick` (§4.8) is not in the
  interpreter.
-/
namespace Garo.Proofs.Arms

open Garo Garo.Core Garo.Proofs Garo.Proofs.Order Garo.Proofs.Fusion Garo.Proofs.UnitFusion

/-- The Option reading (§4.8, D68.1): when every key is `some or `none, a
present value is `some, carrying itself, and an absent one is `none. -/
theorem scrutinize_option (keys : List String) (hk : keys.all (fun k => k == "some" || k == "none") = true)
    (v : Value) (hv : v.isScalar = true) :
    scrutinize keys (.arr v) = .ok (some (if v.first.isAbsent
      then { tag := "none", payload := none, domain := .closed "Option" ["some", "none"] true }
      else { tag := "some", payload := some (.arr v), domain := .closed "Option" ["some", "none"] true })) := by
  simp [scrutinize, hv, hk]
  rfl

theorem bind_eq_ok {α β : Type} (M : R α) (k : α → R β) (x : β) (h : (M >>= k) = .ok x) :
    ∃ y, M = .ok y ∧ k y = .ok x := by
  cases hM : M with
  | error e => rw [hM] at h; cases h
  | ok y => rw [hM] at h; exact ⟨y, rfl, h⟩

/-- A loop whose every step yields or fails yields at every step when it
succeeds. -/
theorem forIn_all_yield {α : Type} (l : List α) (f : α → PUnit → R (ForInStep PUnit))
    (hf : ∀ a, f a PUnit.unit = .ok (.yield PUnit.unit) ∨ ∃ e, f a PUnit.unit = .error e)
    (h : forIn l PUnit.unit f = .ok PUnit.unit) : ∀ a ∈ l, f a PUnit.unit = .ok (.yield PUnit.unit) := by
  induction l with
  | nil => intro a ha; simp at ha
  | cons b l ih =>
    rw [List.forIn_cons] at h
    rcases hf b with hb | ⟨e, hb⟩
    · rw [hb] at h
      intro a ha
      rcases List.mem_cons.mp ha with rfl | ha
      · exact hb
      · exact ih h a ha
    · rw [hb] at h; cases h

/-- What checkArms makes of a closed domain with no else arm (D23.5, D68.1):
the domain is exhaustive, every declared value has an arm, and every arm's key
is a declared value or `none. -/
theorem checkArms_closed (keys : List String) (name : String) (values : List String) (ex : Bool)
    (h : checkArms keys false (.closed name values ex) = .ok ()) :
    ex = true ∧ (∀ v ∈ values, v ∈ keys) ∧ ∀ k ∈ keys, k ∈ values ∨ k = "none" := by
  simp [checkArms] at h
  obtain ⟨_, h1, h2⟩ := bind_eq_ok _ _ _ h
  have hkeys := forIn_all_yield keys _ (fun k => by
    by_cases hk : k ∈ values ∨ k = "none"
    · left; simp only [hk, ↓reduceIte]; rfl
    · right; simp only [hk, ↓reduceIte]; exact ⟨_, rfl⟩) h1
  cases ex with
  | false => simp at h2; cases h2
  | true =>
    simp only [ite_true] at h2
    have hvals := forIn_all_yield values _ (fun v => by
      by_cases hv : v ∈ keys
      · left; simp only [hv, ↓reduceIte]; rfl
      · right; simp only [hv, ↓reduceIte]; exact ⟨_, rfl⟩) h2
    refine ⟨rfl, fun v hv => ?_, fun k hk => ?_⟩
    · have := hvals v hv
      by_cases hin : v ∈ keys
      · exact hin
      · simp only [hin, ↓reduceIte] at this; cases this
    · have := hkeys k hk
      by_cases hin : k ∈ values ∨ k = "none"
      · exact hin
      · simp only [hin, ↓reduceIte] at this; cases this

theorem checkArms_openSym (keys : List String) : checkArms keys false .openSym ≠ .ok () := by
  simp [checkArms]
  intro h; cases h

/-- Coverage (D23.5, D68.1): a keyed-arm literal with no else arm whose
checks pass has an arm for its key, so "no arm for" never follows a passed
check. An enum key's index is in range, which the interpreter checks when it
makes an enum value. -/
theorem arms_cover (keys : List String) (d : Datum) (s : Scrutinee)
    (hs : scrutinize keys d = .ok (some s)) (hc : checkArms keys false s.domain = .ok ())
    (hwf : ∀ v, d = .arr v → ∀ t i, v.first = .enm t i → i < t.values.length) :
    s.tag ∈ keys := by
  cases d with
  | arr v =>
    by_cases hsc : v.isScalar = true
    · by_cases hall : (keys.all fun k => k == "some" || k == "none") = true
      · rw [scrutinize_option keys hall v hsc] at hs
        simp only [Except.ok.injEq, Option.some.injEq] at hs
        have hdom : s.domain = .closed "Option" ["some", "none"] true := by
          rw [← hs]; split <;> rfl
        rw [hdom] at hc
        obtain ⟨-, hcov, -⟩ := checkArms_closed _ _ _ _ hc
        have htag : s.tag = "none" ∨ s.tag = "some" := by
          rw [← hs]; split
          · exact Or.inl rfl
          · exact Or.inr rfl
        rcases htag with h | h <;> rw [h] <;> exact hcov _ (by simp)
      · simp only [Bool.not_eq_true] at hall
        cases hf : v.first with
        | absent =>
          simp [scrutinize, hsc, hall, hf] at hs
          by_cases hn : "none" ∈ keys
          · simp only [hn, ↓reduceIte, pure, Except.pure, Except.ok.injEq, Option.some.injEq] at hs
            rw [← hs]; exact hn
          · simp only [hn, ↓reduceIte, pure, Except.pure, Except.ok.injEq] at hs; cases hs
        | result ok shape ty es =>
          simp [scrutinize, hsc, hall, hf] at hs
          simp only [pure, Except.pure, Except.ok.injEq, Option.some.injEq] at hs
          rw [← hs] at hc ⊢
          obtain ⟨-, hcov, -⟩ := checkArms_closed _ _ _ _ hc
          cases ok <;> exact hcov _ (by simp)
        | bool b =>
          simp [scrutinize, hsc, hall, hf] at hs
          simp only [pure, Except.pure, Except.ok.injEq, Option.some.injEq] at hs
          rw [← hs] at hc ⊢
          obtain ⟨-, hcov, -⟩ := checkArms_closed _ _ _ _ hc
          cases b <;> exact hcov _ (by simp)
        | enm t i =>
          simp [scrutinize, hsc, hall, hf] at hs
          simp only [pure, Except.pure, Except.ok.injEq, Option.some.injEq] at hs
          rw [← hs] at hc ⊢
          obtain ⟨-, hcov, -⟩ := checkArms_closed _ _ _ _ hc
          have hi := hwf v rfl t i hf
          apply hcov
          simp only [List.getElem?_eq_getElem hi, Option.getD_some]
          exact List.getElem_mem hi
        | sym x =>
          simp [scrutinize, hsc, hall, hf] at hs
          simp only [pure, Except.pure, Except.ok.injEq, Option.some.injEq] at hs
          rw [← hs] at hc
          exact absurd hc (checkArms_openSym keys)
        | _ => simp [scrutinize, hsc, hall, hf] at hs; cases hs
    · simp [scrutinize, hsc] at hs
      cases hs
  | _ => simp [scrutinize] at hs; cases hs

/-! ### The Option literal is a fill

`{ `some v ⇒ v, `none ⇒ p }` maps each element to itself when present and
to p when absent (§4.8, D68.2): the operand the evaluator's dispatch is, per
element. Mapped over an array, it is `깊 p` (§4.8: "what 깊 0 means"), when the
types meet as below. -/

/-- The per-element result of the Option literal: the element, or p. -/
def optionCell (ty : ElemTy) (p s : Scalar) : Value :=
  if s.isAbsent then Value.scalar p else { shape := [], ty, elems := [s] }

theorem toFloat_float (s : Scalar) (h : s.ty? = some .float) : s.toFloat = s := by
  cases s <;> simp_all [Scalar.ty?, Scalar.toFloat]

/-- The Option literal mapped over an array is `깊 p`, when p has the array's
type. -/
theorem option_literal_fill (x : Value) (hx : x.elems ≠ []) (hwt : ∀ s ∈ x.elems, s = .absent ∨ s.ty? = some x.ty)
    (p : Scalar) (hp : p.ty? = some x.ty) (F : Datum → Option Scalar → R Datum)
    (hF : ∀ s ∈ x.elems, F (elemUnit x.ty s) none = pure (.arr (optionCell x.ty p s)))
    (e : Nat → ElemTy → R (Option (List Nat × ElemTy))) (kl : Option Bool) (ee : ElemTy → R (Option (List Nat × ElemTy))) :
    ∃ v, fill (Value.scalar p) x = .ok v ∧ eachUnit .elements (.arr x) F e kl ee = pure (.arr v) := by
  have hpa : p.isAbsent = false := by cases p <;> simp_all [Scalar.ty?, Scalar.isAbsent]
  have hT : ∀ s ∈ x.elems, Typed [] x.ty (optionCell x.ty p s) := by
    intro s hs
    unfold optionCell
    by_cases ha : s.isAbsent = true
    · simp only [ha, ↓reduceIte]
      exact ⟨rfl, by simp [Value.scalar, hp], rfl, fun u hu => by simp [Value.scalar] at hu; subst hu; exact Or.inr hp⟩
    · simp only [ha, Bool.false_eq_true, ↓reduceIte]
      refine ⟨rfl, rfl, rfl, fun u hu => ?_⟩
      simp at hu; subst hu
      exact hwt _ hs
  rw [each_elements x hx F (optionCell x.ty p) hF hT e kl ee]
  refine ⟨_, ?_, rfl⟩
  unfold fill
  simp only [Value.scalar, Value.isScalar, List.isEmpty_nil, Value.first, List.headD_cons, hpa, hp,
    Option.getD_some, unifyTy_self]
  simp only [pure, Except.pure, bind, Except.bind, Bool.false_eq_true, ↓reduceIte, List.append_nil]
  have hcells : (x.elems.flatMap fun s => (optionCell x.ty p s).elems) = x.elems.map fun s => if s.isAbsent then p else s := by
    rw [← flatMap_single]
    apply flatMap_congr_mem
    intro s _
    unfold optionCell
    by_cases ha : s.isAbsent = true <;> simp [ha, Value.scalar]
  rw [hcells]
  by_cases hf : x.ty = .float
  · simp only [hf, Except.ok.injEq, Value.mk.injEq, true_and, and_true, List.map_map]
    apply List.map_congr_left
    intro s hs
    simp only [Function.comp_apply]
    by_cases ha : s.isAbsent = true
    · simp only [ha, ↓reduceIte]; exact toFloat_float p (hf ▸ hp)
    · simp only [ha, Bool.false_eq_true, ↓reduceIte]
      rcases hwt s hs with h | h
      · subst h; simp [Scalar.isAbsent] at ha
      · exact toFloat_float s (hf ▸ h)
  · have hb : (x.ty == ElemTy.float) = false := by
      cases hty : x.ty with
      | float => exact absurd hty hf
      | _ => rfl
    simp only [hb, Bool.false_eq_true, ↓reduceIte]

/-- Unifying Ints and Floats, with a Float among them, gives Float. -/
theorem foldlM_unify_float (t : ElemTy) (ts : List ElemTy) (ht : t = .int ∨ t = .float)
    (hts : ∀ u ∈ ts, u = .int ∨ u = .float) (hf : t = .float ∨ .float ∈ ts) :
    ts.foldlM unifyTy t = pure .float := by
  induction ts generalizing t with
  | nil =>
    rcases hf with rfl | h
    · rfl
    · simp at h
  | cons u us ih =>
    rw [List.foldlM_cons]
    have hu := hts u List.mem_cons_self
    have hus : ∀ w ∈ us, w = .int ∨ w = .float := fun w hw => hts w (List.mem_cons_of_mem _ hw)
    rcases ht with rfl | rfl <;> rcases hu with rfl | rfl
    · -- int, int: the Float is further on.
      have hf' : ElemTy.float ∈ us := by
        rcases hf with h | h
        · cases h
        · rcases List.mem_cons.mp h with h | h
          · cases h
          · exact h
      exact ih .int (Or.inl rfl) hus (Or.inr hf')
    · exact ih .float (Or.inr rfl) hus (Or.inl rfl)
    · exact ih .float (Or.inr rfl) hus (Or.inl rfl)
    · exact ih .float (Or.inr rfl) hus (Or.inl rfl)

/-- Scalar results that are Ints and Floats, at least one a Float, stack into
a Float array, each Int made a Float. Each result has its type (D108):
stacking unifies only the types of results that have one. -/
theorem stackAfter_num (frame : List Nat) (fb : ElemTy) (vs : List Value)
    (hcell : ∀ v ∈ vs, v.shape = [] ∧ v.typed = true ∧ (v.ty = .int ∨ v.ty = .float)
      ∧ ∀ s ∈ v.elems, s.ty? = some v.ty)
    (hfl : ∃ v ∈ vs, v.ty = .float) :
    stackAfter frame fb vs = pure { shape := frame, ty := .float, elems := vs.flatMap fun v => v.elems.map Scalar.toFloat } := by
  obtain ⟨v0, rest, rfl⟩ : ∃ v0 rest, vs = v0 :: rest := by
    obtain ⟨v, hv, -⟩ := hfl
    cases vs with
    | nil => simp at hv
    | cons v0 rest => exact ⟨v0, rest, rfl⟩
  have h0 := hcell v0 List.mem_cons_self
  have hshape : ((v0 :: rest).all fun w => w.shape == []) = true := by
    simp only [List.all_eq_true]
    intro w hw; rw [(hcell w hw).1]; rfl
  have hpres : (v0 :: rest).filter Value.typed = v0 :: rest := by
    rw [List.filter_eq_self]; intro w hw; exact (hcell w hw).2.1
  have hfold : (rest.map (·.ty)).foldlM unifyTy v0.ty = pure .float := by
    apply foldlM_unify_float _ _ h0.2.2.1
    · intro u hu; obtain ⟨w, hw, rfl⟩ := List.mem_map.mp hu; exact (hcell w (List.mem_cons_of_mem _ hw)).2.2.1
    · obtain ⟨v, hv, hvf⟩ := hfl
      rcases List.mem_cons.mp hv with rfl | hv
      · exact Or.inl hvf
      · exact Or.inr (List.mem_map.mpr ⟨v, hv, hvf⟩)
  have hcoerce : ∀ w ∈ v0 :: rest, (w.coerceTo .float).elems = w.elems.map Scalar.toFloat := by
    intro w hw
    obtain ⟨-, -, hty, hel⟩ := hcell w hw
    rcases hty with h | h
    · simp [Value.coerceTo, h, elemTy_beq_self]
    · have hb : (w.ty == ElemTy.int) = false := by rw [h]; rfl
      simp only [Value.coerceTo, hb]
      have : (ElemTy.float == ElemTy.sym) = false := rfl
      simp only [this, Bool.false_eq_true, ↓reduceIte]
      conv => lhs; rw [← List.map_id w.elems]
      exact List.map_congr_left fun s hs => (toFloat_float s (h ▸ hel s hs)).symm
  have hany : ((v0 :: rest).any Value.typed) = true := by simp [h0.2.1]
  unfold stackAfter stack
  simp only [h0.1, hshape, ↓reduceIte, hpres, List.map_cons, hfold, pure_bind, hany]
  congr 1
  simp only [Value.mk.injEq, List.drop_succ_cons, List.drop_zero, List.append_nil, true_and, and_true]
  clear hshape hpres hfold hany h0 hfl
  induction rest generalizing v0 with
  | nil => simp [hcoerce v0 List.mem_cons_self]
  | cons w ws ih =>
    simp only [List.map_cons, List.foldr_cons, List.flatMap_cons] at ih ⊢
    rw [hcoerce v0 List.mem_cons_self]
    congr 1
    exact ih w (fun u hu => hcell u (List.mem_cons_of_mem _ hu)) (fun u hu => hcoerce u (List.mem_cons_of_mem _ hu))

theorem stackUnits_num (frame : List Nat) (fb : ElemTy) (vs : List Value)
    (hcell : ∀ v ∈ vs, v.shape = [] ∧ v.typed = true ∧ (v.ty = .int ∨ v.ty = .float)
      ∧ ∀ s ∈ v.elems, s.ty? = some v.ty)
    (hfl : ∃ v ∈ vs, v.ty = .float) :
    stackUnits frame fb (vs.map .arr)
      = pure (.arr { shape := frame, ty := .float, elems := vs.flatMap fun v => v.elems.map Scalar.toFloat }) := by
  cases vs with
  | nil => obtain ⟨v, hv, -⟩ := hfl; simp at hv
  | cons v rest =>
    simp only [stackUnits, List.map_cons, List.head?_cons]
    rw [← List.map_cons, mapM_asArray_arr, pure_bind, stackAfter_num frame fb (v :: rest) hcell hfl]
    rfl

/-- The Option literal mapped over a Float array with a present cell is
`깊 p` for an Int p: the Ints it gives are made Floats, as 깊 makes them. -/
theorem option_literal_fill_float (x : Value) (hx : x.elems ≠ []) (hxf : x.ty = .float)
    (hwt : ∀ s ∈ x.elems, s = .absent ∨ s.ty? = some .float) (hpres : ∃ s ∈ x.elems, s.isAbsent = false)
    (p : Scalar) (hp : p.ty? = some .int) (F : Datum → Option Scalar → R Datum)
    (hF : ∀ s ∈ x.elems, F (elemUnit x.ty s) none = pure (.arr (optionCell x.ty p s)))
    (e : Nat → ElemTy → R (Option (List Nat × ElemTy))) (kl : Option Bool) (ee : ElemTy → R (Option (List Nat × ElemTy))) :
    ∃ v, fill (Value.scalar p) x = .ok v ∧ eachUnit .elements (.arr x) F e kl ee = pure (.arr v) := by
  have hpa : p.isAbsent = false := by cases p <;> simp_all [Scalar.ty?, Scalar.isAbsent]
  have he : x.elems.isEmpty = false := by simpa using hx
  have hm : List.mapM (fun s => F (Datum.arr { shape := [], ty := x.ty, elems := [s] }) none) x.elems
      = pure ((x.elems.map (optionCell x.ty p)).map Datum.arr) := by
    rw [List.map_map]
    simpa [List.mapM_pure, Function.comp_def] using
      mapM_congr_mem' x.elems (f := fun s => F (Datum.arr { shape := [], ty := x.ty, elems := [s] }) none)
        (g := fun s => pure (Datum.arr (optionCell x.ty p s))) (fun s hs => hF s hs)
  have hcell : ∀ v ∈ x.elems.map (optionCell x.ty p), v.shape = [] ∧ v.typed = true
      ∧ (v.ty = .int ∨ v.ty = .float) ∧ ∀ s ∈ v.elems, s.ty? = some v.ty := by
    intro v hv
    obtain ⟨s, hs, rfl⟩ := List.mem_map.mp hv
    unfold optionCell
    by_cases ha : s.isAbsent = true
    · simp only [ha, ↓reduceIte]
      refine ⟨by simp [Value.scalar], by simp [Value.scalar, hpa], by simp [Value.scalar, hp], fun u hu => ?_⟩
      simp [Value.scalar] at hu; subst hu; simp [Value.scalar, hp]
    · simp only [ha, Bool.false_eq_true, ↓reduceIte]
      refine ⟨by simp, trivial, Or.inr hxf, fun u hu => ?_⟩
      simp at hu; subst hu
      rcases hwt _ hs with h | h
      · subst h; simp [Scalar.isAbsent] at ha
      · rw [h, hxf]
  have hfl : ∃ v ∈ x.elems.map (optionCell x.ty p), v.ty = .float := by
    obtain ⟨s, hs, ha⟩ := hpres
    exact ⟨_, List.mem_map.mpr ⟨s, hs, rfl⟩, by simp [optionCell, ha, hxf]⟩
  rw [eachUnit.eq_def]
  dsimp only
  simp only [Datum.asArray, pure_bind, he, Bool.false_eq_true, ite_false, hm]
  rw [stackUnits_num _ _ _ hcell hfl]
  refine ⟨_, ?_, rfl⟩
  unfold fill
  simp only [Value.scalar, Value.isScalar, List.isEmpty_nil, Value.first, List.headD_cons, hpa, hp,
    Option.getD_some, hxf]
  simp only [pure, Except.pure, bind, Except.bind, Bool.false_eq_true, ↓reduceIte]
  rw [show unifyTy .float .int = .ok .float from rfl]
  simp only [Except.ok.injEq, Value.mk.injEq, true_and, and_true, List.map_map]
  rw [List.flatMap_map]
  rw [← flatMap_single]
  apply flatMap_congr_mem
  intro s _
  unfold optionCell
  by_cases ha : s.isAbsent = true <;> simp [ha, Value.scalar]

/-! ### D91: the literal meets every arm's type

Under D91 each arm's result is met to the type every arm's form gives, so
the Option literal's cells are the element or p, met to the type the array
and the fill share. Then it is `깊 p` for every Int and Float pairing,
whatever the data holds. -/

theorem toFloat_ty (a : Scalar) (h : a.ty? = some .int ∨ a.ty? = some .float) : a.toFloat.ty? = some .float := by
  rcases h with h | h <;> cases a <;> simp_all [Scalar.ty?, Scalar.toFloat]

/-- An Option-literal cell met to Float: the element or p, made a Float. -/
theorem cell_float (ty : ElemTy) (p s : Scalar) (hty : ty = .int ∨ ty = .float)
    (hpty : p.ty? = some .int ∨ p.ty? = some .float) (hs : s.isAbsent = false → s.ty? = some ty) :
    (optionCell ty p s).coerceTo .float = { shape := [], ty := .float, elems := [(if s.isAbsent then p else s).toFloat] } := by
  -- An Int or Float fill is present, so it has a type (D108).
  have hpa : p.isAbsent = false := by rcases hpty with h | h <;> cases p <;> simp_all [Scalar.ty?, Scalar.isAbsent]
  unfold optionCell
  by_cases ha : s.isAbsent = true
  · simp only [ha, ↓reduceIte]
    rcases hpty with h | h
    · simp [Value.coerceTo, Value.scalar, h, elemTy_beq_self, hpa]
    · have hp : p.toFloat = p := toFloat_float p h
      have hb : (ElemTy.float == ElemTy.int) = false := rfl
      have hb2 : (ElemTy.float == ElemTy.sym) = false := rfl
      simp [Value.coerceTo, Value.scalar, h, hb, hb2, hp, hpa]
  · have hs' := hs (by simpa using ha)
    simp only [ha, Bool.false_eq_true, ↓reduceIte]
    rcases hty with h | h
    · subst h; simp [Value.coerceTo, elemTy_beq_self]
    · subst h
      have hb : (ElemTy.float == ElemTy.int) = false := rfl
      have hb2 : (ElemTy.float == ElemTy.sym) = false := rfl
      simp [Value.coerceTo, hb, hb2, toFloat_float s hs']

/-- D91's Option literal, mapped over an Int or Float array with an Int or
Float fill, is `깊 p`, whatever the data holds: each arm's result is met to
the arms' type, the type the array and the fill share. -/
theorem option_literal_fill_met (x : Value) (hx : x.elems ≠ []) (hwt : ∀ s ∈ x.elems, s = .absent ∨ s.ty? = some x.ty)
    (p : Scalar) (pty : ElemTy) (hp : p.ty? = some pty)
    (hxn : x.ty = .int ∨ x.ty = .float) (hpn : pty = .int ∨ pty = .float)
    (τ : ElemTy) (hτ : unifyTy x.ty pty = .ok τ) (F : Datum → Option Scalar → R Datum)
    (hF : ∀ s ∈ x.elems, F (elemUnit x.ty s) none = pure (.arr ((optionCell x.ty p s).coerceTo τ)))
    (e : Nat → ElemTy → R (Option (List Nat × ElemTy))) (kl : Option Bool) (ee : ElemTy → R (Option (List Nat × ElemTy))) :
    ∃ v, fill (Value.scalar p) x = .ok v ∧ eachUnit .elements (.arr x) F e kl ee = pure (.arr v) := by
  have hpa : p.isAbsent = false := by cases p <;> simp_all [Scalar.ty?, Scalar.isAbsent]
  -- Both Ints: the cells are already Ints, and D87's theorem applies.
  by_cases hii : x.ty = .int ∧ pty = .int
  · obtain ⟨h1, h2⟩ := hii
    have hτi : τ = .int := by rw [h1, h2] at hτ; cases hτ; rfl
    subst hτi
    apply option_literal_fill x hx hwt p (by rw [hp, h2, h1]) F
    intro s hs
    rw [hF s hs]
    congr 2
    have b1 : (ElemTy.int == ElemTy.float) = false := rfl
    have b2 : (ElemTy.int == ElemTy.sym) = false := rfl
    unfold optionCell
    by_cases ha : s.isAbsent = true
    · simp [ha, Value.coerceTo, Value.scalar, hp, h2, b1, b2]
    · simp [ha, Value.coerceTo, h1, b1, b2]
  -- Otherwise the arms meet at Float.
  have hτf : τ = .float := by
    rcases hxn with h1 | h1 <;> rcases hpn with h2 | h2 <;> rw [h1, h2] at hτ
    · exact absurd ⟨h1, h2⟩ hii
    all_goals (cases hτ; rfl)
  subst hτf
  have hpty : p.ty? = some .int ∨ p.ty? = some .float := by rcases hpn with h | h <;> rw [hp, h] <;> simp
  have hcell : ∀ s ∈ x.elems, (optionCell x.ty p s).coerceTo .float
      = { shape := [], ty := .float, elems := [(if s.isAbsent then p else s).toFloat] } := by
    intro s hs
    apply cell_float x.ty p s hxn hpty
    intro hn
    rcases hwt s hs with h | h
    · subst h; simp [Scalar.isAbsent] at hn
    · exact h
  have hT : ∀ s ∈ x.elems, Typed [] .float ((optionCell x.ty p s).coerceTo .float) := by
    intro s hs
    rw [hcell s hs]
    refine ⟨rfl, rfl, rfl, fun u hu => ?_⟩
    simp at hu; subst hu
    right
    apply toFloat_ty
    by_cases ha : s.isAbsent = true
    · simp only [ha, ↓reduceIte]; exact hpty
    · simp only [ha, Bool.false_eq_true, ↓reduceIte]
      rcases hwt s hs with h | h
      · subst h; simp [Scalar.isAbsent] at ha
      · rw [h]; rcases hxn with h' | h' <;> rw [h'] <;> simp
  rw [each_elements x hx F (fun s => (optionCell x.ty p s).coerceTo .float) hF hT e kl ee]
  refine ⟨_, ?_, rfl⟩
  unfold fill
  simp only [Value.scalar, Value.isScalar, List.isEmpty_nil, Value.first, List.headD_cons, hpa, hp,
    Option.getD_some, hτ]
  simp only [pure, Except.pure, bind, Except.bind, Bool.false_eq_true, ↓reduceIte, List.append_nil,
    Except.ok.injEq, Value.mk.injEq, true_and, and_true, List.map_map]
  rw [← flatMap_single]
  apply flatMap_congr_mem
  intro s hs
  rw [hcell s hs]
  rfl


/-! ### How a key is read (D68.1–D68.3) -/

/-- A Bool key is `true or `false, carrying nothing. -/
theorem scrutinize_bool (keys : List String) (hall : (keys.all fun k => k == "some" || k == "none") = false)
    (v : Value) (hv : v.isScalar = true) (b : Bool) (hb : v.first = .bool b) :
    scrutinize keys (.arr v)
      = .ok (some ⟨if b then "true" else "false", none, .closed "Bool" ["true", "false"] true⟩) := by
  simp [scrutinize, hv, hall, hb]; rfl

/-- A Result key is `ok or `err, carrying its value (D68.2), which has a type
(D108). -/
theorem scrutinize_result (keys : List String) (hall : (keys.all fun k => k == "some" || k == "none") = false)
    (v : Value) (hv : v.isScalar = true) (ok : Bool) (shape : List Nat) (ty : ElemTy) (es : List Scalar)
    (hr : v.first = .result ok shape ty es) :
    scrutinize keys (.arr v)
      = .ok (some ⟨if ok then "ok" else "err", some (.arr ⟨shape, ty, es, true⟩),
          .closed "Result" ["ok", "err"] true⟩) := by
  simp [scrutinize, hv, hall, hr]; rfl

/-- An absent key passes through unless the literal has a `none arm (§17.5,
D68.3). -/
theorem scrutinize_absent_passes (keys : List String) (hall : (keys.all fun k => k == "some" || k == "none") = false)
    (v : Value) (hv : v.isScalar = true) (ha : v.first = .absent) (hn : "none" ∉ keys) :
    scrutinize keys (.arr v) = .ok none := by
  simp [scrutinize, hv, hall, ha, hn]; rfl

end Garo.Proofs.Arms
