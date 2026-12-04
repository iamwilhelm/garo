import Garo.Proofs.FloatSort
import Garo.Proofs.Incremental

/-
Max and min on Floats (D89), and the fold laws that FoldTypes.lean and
Incremental.lean prove for the other ordered types.

Garo's Float max and min (`floatBinop`) break the zeros' tie: -0.0 is below
0.0. That makes them the max and min of one strict total order on non-NaN
Floats (`lt89`), with no ties at all. Its key is `key` with the zeros told
apart by sign (`tkey`), and the kernel picks by it (`max89`, `min89`). So
FoldTypes.lean's `Extreme` machinery applies (`floatMax`, `floatMin`), and:

- binary max and min are commutative and associative bit for bit
  (`float_max_comm`, `float_max_assoc`, `float_min_comm`, `float_min_assoc`):
  of 0.0 and -0.0, max gives 0.0 and min gives -0.0, in either order;
- 닥 and 단 depend only on which Floats the lane holds
  (`float_max_same_elements`), so they ignore its order (§6.1,
  `float_max_perm`) and repeats (§6.1's 닥 (x ++ x) = 닥 x,
  `float_max_idempotent`), split over `A ++ B` (§6.6, `float_max_append`),
  continue from the current value when a batch is inserted anywhere (§6.10,
  `float_max_insert_anywhere`), and survive a sort
  (`float_sort_keeps_extremes`). The min forms are alongside.

One Int law does not carry over. A sorted lane of Ints is its own running
max (Order.lean's `running_max_of_sort`), but 산 keeps 0.0 before -0.0
where they tie, and the running max then makes the -0.0 a 0.0:
락 (산 [0.0, -0.0]) is [0.0, 0.0] (`float_running_max_of_sort_differs`).
-/
namespace Garo.Proofs.FloatMaxMin

open Garo Garo.Core Garo.Proofs.Order Garo.Proofs.FoldTypes Garo.Proofs.FloatOrder Garo.Proofs.FloatSort
open Float.Model (UnpackedFloat Format)

local infixl:50 " ~ " => List.Perm

/-! ### D89's order: Float `<`, with -0.0 below 0.0 -/

/-- Whether an unpacked Float is -0.0. -/
def negZ : UnpackedFloat → Bool
  | .zero .negative => true
  | _ => false

/-- `isNegZero` reads -0.0 as Lean's model unpacks it. -/
theorem isNegZero_unpacked {x : Float} (hx : x.isNaN = false) : isNegZero x = negZ (unpacked x) := by
  have hbits : (x.toBits >>> 63 == 1) = decide (x.toModel.toBits.toBitVec.toNat / 2 ^ 63 = 1) := by
    rw [Bool.eq_iff_iff, beq_iff_eq, decide_eq_true_iff, ← UInt64.toNat_inj, UInt64.toNat_shiftRight,
      Nat.shiftRight_eq_div_pow]
    rfl
  have h0 : unpacked 0 = .zero .positive := rfl
  have hu : unpacked x = UnpackedFloat.unpack Format.binary64 x.toModel.toBits.toBitVec := rfl
  unfold isNegZero
  rw [hbits, beq_unpacked, h0, hu]
  rw [isNaN_unpacked, hu] at hx
  have hlt := x.toModel.toBits.toBitVec.isLt
  generalize x.toModel.toBits.toBitVec = b at hlt hx ⊢
  rcases unpack_cases b with ⟨_, _, u⟩ | ⟨_, _, u⟩ | ⟨_, _, u⟩ | ⟨_, _, u⟩ | ⟨_, _, _, u⟩ <;> rw [u] at hx ⊢
  · cases sgn b <;> rfl
  · exact absurd hx (by decide)
  · unfold sgn; split <;> simp [negZ, UnpackedFloat.beq, UnpackedFloat.compare] <;> omega
  · cases sgn b <;> rfl
  · cases sgn b <;> rfl

/-- `key`, with -0.0 below 0.0. -/
def tkey : UnpackedFloat → Int × Int × Int
  | .infinity .negative => (0, 0, 0)
  | .finite .negative m e _ => (1, -e, -(m : Int))
  | .zero .negative => (2, 0, 0)
  | .zero .positive => (2, 1, 0)
  | .finite .positive m e _ => (3, e, m)
  | .infinity .positive => (4, 0, 0)
  | .notANumber => (5, 0, 0)

theorem tkey_inj (a b : UnpackedFloat) (ha : a.isNaN = false) (hb : b.isNaN = false) (h : tkey a = tkey b) :
    a = b := by
  rcases a with (_ | _) | _ | (_ | _) | ⟨(_ | _), m, e, hm⟩ <;>
  rcases b with (_ | _) | _ | (_ | _) | ⟨(_ | _), m', e', hm'⟩ <;>
  simp [UnpackedFloat.isNaN] at ha hb <;> simp [tkey] at h <;> simp <;> omega

/-- The order Garo's Float max and min are taken in (D89): Float `<`, and of
the two zeros, -0.0 below 0.0. -/
def lt89 (a b : NFloat) : Bool := decide (a.1 < b.1) || (a.1 == b.1 && isNegZero a.1 && !isNegZero b.1)

theorem lt89_iff (a b : NFloat) : lt89 a b = true ↔ KLt (tkey (unpacked a.1)) (tkey (unpacked b.1)) := by
  have hx := a.2
  have hy := b.2
  unfold lt89
  rw [isNegZero_unpacked hx, isNegZero_unpacked hy]
  simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_iff, float_lt_iff hx hy, float_beq_iff hx hy,
    Bool.not_eq_true']
  rw [isNaN_unpacked] at hx hy
  generalize unpacked a.1 = u at hx ⊢
  generalize unpacked b.1 = v at hy ⊢
  rcases u with (_ | _) | _ | (_ | _) | ⟨(_ | _), m, e, hm⟩ <;>
  rcases v with (_ | _) | _ | (_ | _) | ⟨(_ | _), m', e', hm'⟩ <;>
  simp [UnpackedFloat.isNaN] at hx hy <;> simp [key, tkey, KLt, negZ] <;> omega

theorem lt89_strictWeak : StrictWeak lt89 :=
  ⟨fun a b h => by
    rw [lt89_iff] at h
    cases h' : lt89 b a
    · rfl
    · rw [lt89_iff] at h'; exact absurd h' (kLt_asymm h),
   fun a b c h₁ h₂ => by
    cases h : lt89 c a
    · rfl
    · rw [lt89_iff] at h
      have hb : KLt (tkey (unpacked b.1)) (tkey (unpacked a.1)) ∨ KLt (tkey (unpacked c.1)) (tkey (unpacked b.1)) := by
        unfold KLt at h ⊢; omega
      rcases hb with hb | hb
      · rw [← lt89_iff] at hb; simp [hb] at h₁
      · rw [← lt89_iff] at hb; simp [hb] at h₂⟩

/-- No two different non-NaN Floats tie in D89's order: it is total. -/
theorem lt89_noTies : NoTies lt89 := fun a b h₁ h₂ => by
  have e₁ : ¬ KLt (tkey (unpacked a.1)) (tkey (unpacked b.1)) := fun h => by rw [← lt89_iff] at h; simp [h] at h₁
  have e₂ : ¬ KLt (tkey (unpacked b.1)) (tkey (unpacked a.1)) := fun h => by rw [← lt89_iff] at h; simp [h] at h₂
  exact Subtype.ext (eq_of_unpacked a.2 (tkey_inj _ _ a.2 b.2 (kLt_eq_of_not e₁ e₂)))

/-- Two `==` Floats with the same sign of zero are the same Float. -/
theorem tie_eq {x y : Float} (hx : x.isNaN = false) (hy : y.isNaN = false) (h : (x == y) = true)
    (hz : isNegZero x = isNegZero y) : x = y := by
  rw [float_beq_iff hx hy] at h
  rw [isNegZero_unpacked hx, isNegZero_unpacked hy] at hz
  rcases key_eq _ _ hx hy h with e | ⟨s, s', ex, ey⟩
  · exact eq_of_unpacked hx e
  · have ex : unpacked x = .zero s := ex
    have ey : unpacked y = .zero s' := ey
    rw [ex, ey] at hz
    refine eq_of_unpacked hx ?_
    rw [ex, ey]
    cases s <;> cases s' <;> first | rfl | exact absurd hz (by decide)

/-- Garo's Float max is the max in D89's order. -/
theorem max89 (a b : NFloat) : floatBinop .max a.1 b.1 = pure (.float (maxOf lt89 a b).1) := by
  have hx := a.2
  have hy := b.2
  simp only [floatBinop, maxOf, lt89]
  by_cases h₁ : a.1 < b.1
  · simp [h₁]
  · by_cases h₂ : b.1 < a.1
    · have : (a.1 == b.1) = false := by
        cases hb : (a.1 == b.1)
        · rfl
        · exact absurd h₂ ((float_beq_iff_tie hx hy).mp hb).2
      simp [h₁, h₂, this]
    · have he := float_trichotomy hx hy h₁ h₂
      by_cases n₁ : isNegZero a.1 = true
      · by_cases n₂ : isNegZero b.1 = true
        · have : a = b := Subtype.ext (tie_eq hx hy he (by rw [n₁, n₂]))
          subst this
          simp
        · simp [h₁, h₂, he, n₁, n₂]
      · simp [h₁, h₂, he, n₁]

/-- Garo's Float min is the max in D89's order flipped. -/
theorem min89 (a b : NFloat) : floatBinop .min a.1 b.1 = pure (.float (maxOf (fun x y => lt89 y x) a b).1) := by
  have hx := a.2
  have hy := b.2
  simp only [floatBinop, maxOf, lt89]
  by_cases h₁ : a.1 < b.1
  · have : (b.1 == a.1) = false := by
      cases hb : (b.1 == a.1)
      · rfl
      · exact absurd h₁ ((float_beq_iff_tie hy hx).mp hb).2
    simp [h₁, float_lt_asymm hx hy h₁, this]
  · by_cases h₂ : b.1 < a.1
    · simp [h₁, h₂]
    · have he := float_trichotomy hy hx h₂ h₁
      by_cases n₁ : isNegZero a.1 = true
      · simp [h₁, h₂, n₁]
      · by_cases n₂ : isNegZero b.1 = true
        · simp [h₁, h₂, he, n₁, n₂]
        · have : b = a := Subtype.ext (tie_eq hy hx he (by simp at n₁ n₂; rw [n₁, n₂]))
          subst this
          simp

/-- 닥 on Floats, as FoldTypes.lean's `Extreme`: the max in D89's order. -/
def floatMax : Extreme NFloat :=
  ⟨nf, lt89, .max, fun _ => rfl, max89, lt89_strictWeak, lt89_noTies⟩

/-- 단 on Floats: the max in D89's order flipped. -/
def floatMin : Extreme NFloat :=
  ⟨nf, fun x y => lt89 y x, .min, fun _ => rfl, min89, lt89_strictWeak.flip, lt89_noTies.flip⟩

/-! ### Binary max and min, bit for bit (D89) -/

section Binary

variable {α : Type}

/-- The larger of two under a strict weak order is associative, ties or
not: of tied values it keeps the first. -/
theorem maxOf_assoc {lt : α → α → Bool} (w : StrictWeak lt) (a b c : α) :
    maxOf lt (maxOf lt a b) c = maxOf lt a (maxOf lt b c) := by
  unfold maxOf
  by_cases hab : lt a b = true
  · by_cases hbc : lt b c = true
    · simp [hab, hbc, lt_trans' w hab hbc]
    · simp [hab, hbc]
  · have hab : lt a b = false := by simpa using hab
    by_cases hbc : lt b c = true
    · simp [hab, hbc]
    · have hbc : lt b c = false := by simpa using hbc
      simp [hab, hbc, w.flip.negTrans a b c hab hbc]

/-- And commutative where no two different values tie. -/
theorem maxOf_comm {lt : α → α → Bool} (w : StrictWeak lt) (t : NoTies lt) (a b : α) :
    maxOf lt a b = maxOf lt b a := by
  unfold maxOf
  by_cases h₁ : lt a b = true
  · simp [h₁, w.asymm a b h₁]
  · have h₁ : lt a b = false := by simpa using h₁
    by_cases h₂ : lt b a = true
    · simp [h₁, h₂]
    · have h₂ : lt b a = false := by simpa using h₂
      rw [t a b h₁ h₂]

end Binary

/-- D89: Float max is commutative bit for bit. Of 0.0 and -0.0 it gives 0.0
in either order. -/
theorem float_max_comm {x y : Float} (hx : x.isNaN = false) (hy : y.isNaN = false) :
    scalarBinop .max (.float x) (.float y) = scalarBinop .max (.float y) (.float x) := by
  show floatBinop .max x y = floatBinop .max y x
  rw [max89 ⟨x, hx⟩ ⟨y, hy⟩, max89 ⟨y, hy⟩ ⟨x, hx⟩, maxOf_comm lt89_strictWeak lt89_noTies]

/-- D89: Float min is commutative bit for bit. Of 0.0 and -0.0 it gives -0.0
in either order. -/
theorem float_min_comm {x y : Float} (hx : x.isNaN = false) (hy : y.isNaN = false) :
    scalarBinop .min (.float x) (.float y) = scalarBinop .min (.float y) (.float x) := by
  show floatBinop .min x y = floatBinop .min y x
  rw [min89 ⟨x, hx⟩ ⟨y, hy⟩, min89 ⟨y, hy⟩ ⟨x, hx⟩, maxOf_comm lt89_strictWeak.flip lt89_noTies.flip]

/-- Float max is associative bit for bit. -/
theorem float_max_assoc {x y z : Float} (hx : x.isNaN = false) (hy : y.isNaN = false) (hz : z.isNaN = false) :
    (scalarBinop .max (.float x) (.float y) >>= fun m => scalarBinop .max m (.float z))
      = (scalarBinop .max (.float y) (.float z) >>= fun m => scalarBinop .max (.float x) m) := by
  show (floatBinop .max x y >>= fun m => scalarBinop .max m (.float z))
    = (floatBinop .max y z >>= fun m => scalarBinop .max (.float x) m)
  rw [max89 ⟨x, hx⟩ ⟨y, hy⟩, max89 ⟨y, hy⟩ ⟨z, hz⟩, pure_bind, pure_bind]
  show floatBinop .max _ z = floatBinop .max x _
  rw [max89 _ ⟨z, hz⟩, max89 ⟨x, hx⟩, maxOf_assoc lt89_strictWeak]

/-- Float min is associative bit for bit. -/
theorem float_min_assoc {x y z : Float} (hx : x.isNaN = false) (hy : y.isNaN = false) (hz : z.isNaN = false) :
    (scalarBinop .min (.float x) (.float y) >>= fun m => scalarBinop .min m (.float z))
      = (scalarBinop .min (.float y) (.float z) >>= fun m => scalarBinop .min (.float x) m) := by
  show (floatBinop .min x y >>= fun m => scalarBinop .min m (.float z))
    = (floatBinop .min y z >>= fun m => scalarBinop .min (.float x) m)
  rw [min89 ⟨x, hx⟩ ⟨y, hy⟩, min89 ⟨y, hy⟩ ⟨z, hz⟩, pure_bind, pure_bind]
  show floatBinop .min _ z = floatBinop .min x _
  rw [min89 _ ⟨z, hz⟩, min89 ⟨x, hx⟩, maxOf_assoc lt89_strictWeak.flip]

/-! ### 닥 and 단 on Floats -/

theorem nfloat_reduce_max (vs : List NFloat) : aggregate .max .float (vs.map nf) = extremeOf floatMax vs := by
  cases vs with
  | nil => rfl
  | cons c as =>
    have hany : (nf c :: as.map nf).any Scalar.isAbsent = false :=
      List.any_eq_false.mpr fun x hx => by
        rcases List.mem_cons.mp hx with rfl | hx
        · exact Bool.false_ne_true
        · obtain ⟨v, _, rfl⟩ := List.mem_map.mp hx; exact Bool.false_ne_true
    simp only [aggregate, List.map_cons, hany, Bool.false_eq_true, ↓reduceIte, extremeOf]
    rfl

theorem nfloat_reduce_min (vs : List NFloat) : aggregate .min .float (vs.map nf) = extremeOf floatMin vs := by
  cases vs with
  | nil => rfl
  | cons c as =>
    have hany : (nf c :: as.map nf).any Scalar.isAbsent = false :=
      List.any_eq_false.mpr fun x hx => by
        rcases List.mem_cons.mp hx with rfl | hx
        · exact Bool.false_ne_true
        · obtain ⟨v, _, rfl⟩ := List.mem_map.mp hx; exact Bool.false_ne_true
    simp only [aggregate, List.map_cons, hany, Bool.false_eq_true, ↓reduceIte, extremeOf]
    rfl

theorem map_val_float (vs : List NFloat) : (vs.map (·.1)).map Scalar.float = vs.map nf := by simp

/-- Two lanes holding the same Floats hold the same `NFloat`s. -/
theorem nfloat_mem_iff {vs vs' : List NFloat} (h : ∀ x, x ∈ vs.map (·.1) ↔ x ∈ vs'.map (·.1)) :
    ∀ v, v ∈ vs ↔ v ∈ vs' := by
  intro v
  have hv := h v.1
  simp only [List.mem_map] at hv
  constructor
  · intro hm
    obtain ⟨w, hw, e⟩ := hv.mp ⟨v, hm, rfl⟩
    rwa [← Subtype.ext e]
  · intro hm
    obtain ⟨w, hw, e⟩ := hv.mpr ⟨v, hm, rfl⟩
    rwa [← Subtype.ext e]

/-- 닥 on Floats depends only on which Floats the lane holds: not their
order, not how often each appears. -/
theorem float_max_same_elements {xs xs' : List Float} (h : ∀ x ∈ xs, x.isNaN = false)
    (h' : ∀ x ∈ xs', x.isNaN = false) (hm : ∀ x, x ∈ xs ↔ x ∈ xs') :
    aggregate .max .float (xs.map .float) = aggregate .max .float (xs'.map .float) := by
  obtain ⟨vs, rfl⟩ := nfloats_of h
  obtain ⟨vs', rfl⟩ := nfloats_of h'
  rw [map_val_float, map_val_float, nfloat_reduce_max, nfloat_reduce_max]
  exact extreme_same_elements floatMax (nfloat_mem_iff hm)

theorem float_min_same_elements {xs xs' : List Float} (h : ∀ x ∈ xs, x.isNaN = false)
    (h' : ∀ x ∈ xs', x.isNaN = false) (hm : ∀ x, x ∈ xs ↔ x ∈ xs') :
    aggregate .min .float (xs.map .float) = aggregate .min .float (xs'.map .float) := by
  obtain ⟨vs, rfl⟩ := nfloats_of h
  obtain ⟨vs', rfl⟩ := nfloats_of h'
  rw [map_val_float, map_val_float, nfloat_reduce_min, nfloat_reduce_min]
  exact extreme_same_elements floatMin (nfloat_mem_iff hm)

/-- §6.1 on Floats: 닥 ignores the lane's order, bit for bit. -/
theorem float_max_perm {xs xs' : List Float} (h : ∀ x ∈ xs, x.isNaN = false) (p : xs ~ xs') :
    aggregate .max .float (xs.map .float) = aggregate .max .float (xs'.map .float) :=
  float_max_same_elements h (fun x hx => h x (p.symm.subset hx)) fun _ => p.mem_iff

theorem float_min_perm {xs xs' : List Float} (h : ∀ x ∈ xs, x.isNaN = false) (p : xs ~ xs') :
    aggregate .min .float (xs.map .float) = aggregate .min .float (xs'.map .float) :=
  float_min_same_elements h (fun x hx => h x (p.symm.subset hx)) fun _ => p.mem_iff

/-- §6.1 on Floats: 닥 (x ++ x) = 닥 x, bit for bit. -/
theorem float_max_idempotent {xs : List Float} (h : ∀ x ∈ xs, x.isNaN = false) :
    aggregate .max .float ((xs ++ xs).map .float) = aggregate .max .float (xs.map .float) :=
  float_max_same_elements (fun x hx => by rcases List.mem_append.mp hx with hx | hx <;> exact h x hx) h
    fun _ => by simp

/-- §6.1 on Floats: 단 (x ++ x) = 단 x, bit for bit. -/
theorem float_min_idempotent {xs : List Float} (h : ∀ x ∈ xs, x.isNaN = false) :
    aggregate .min .float ((xs ++ xs).map .float) = aggregate .min .float (xs.map .float) :=
  float_min_same_elements (fun x hx => by rcases List.mem_append.mp hx with hx | hx <;> exact h x hx) h
    fun _ => by simp

/-- §6.6 on Floats: 닥 of `A ++ B`, both nonempty, is ⌈ of their maxes. -/
theorem float_max_append {xs ys : List Float} (h : ∀ x ∈ xs ++ ys, x.isNaN = false) (hx : xs ≠ []) (hy : ys ≠ []) :
    aggregate .max .float ((xs ++ ys).map .float)
      = (do let x ← aggregate .max .float (xs.map .float)
            let y ← aggregate .max .float (ys.map .float)
            scalarBinop .max x y) := by
  obtain ⟨vs, rfl⟩ := nfloats_of fun x m => h x (List.mem_append_left _ m)
  obtain ⟨ws, rfl⟩ := nfloats_of fun x m => h x (List.mem_append_right _ m)
  rw [← List.map_append, map_val_float, map_val_float, map_val_float, nfloat_reduce_max, nfloat_reduce_max,
    nfloat_reduce_max]
  cases vs with
  | nil => exact absurd rfl hx
  | cons c as =>
    cases ws with
    | nil => exact absurd rfl hy
    | cons d bs => exact extreme_append floatMax c as d bs

/-- §6.6 on Floats: 단 of `A ++ B`, both nonempty, is ⌊ of their mins. -/
theorem float_min_append {xs ys : List Float} (h : ∀ x ∈ xs ++ ys, x.isNaN = false) (hx : xs ≠ []) (hy : ys ≠ []) :
    aggregate .min .float ((xs ++ ys).map .float)
      = (do let x ← aggregate .min .float (xs.map .float)
            let y ← aggregate .min .float (ys.map .float)
            scalarBinop .min x y) := by
  obtain ⟨vs, rfl⟩ := nfloats_of fun x m => h x (List.mem_append_left _ m)
  obtain ⟨ws, rfl⟩ := nfloats_of fun x m => h x (List.mem_append_right _ m)
  rw [← List.map_append, map_val_float, map_val_float, map_val_float, nfloat_reduce_min, nfloat_reduce_min,
    nfloat_reduce_min]
  cases vs with
  | nil => exact absurd rfl hx
  | cons c as =>
    cases ws with
    | nil => exact absurd rfl hy
    | cons d bs => exact extreme_append floatMin c as d bs

/-- §6.10 on Floats: inserting a batch anywhere in a nonempty lane, its front
included, continues 닥 from the current max, bit for bit. Incremental.lean
proves the insert at the end for every type; anywhere follows from 닥
ignoring the lane's order. -/
theorem float_max_insert_anywhere {as bs cs : List Float} (h : ∀ x ∈ as ++ bs ++ cs, x.isNaN = false)
    (hne : as ++ cs ≠ []) :
    aggregate .max .float ((as ++ bs ++ cs).map .float)
      = aggregate .max .float ((as ++ cs).map .float) >>= fun m => (bs.map .float).foldlM (scalarBinop .max) m := by
  obtain ⟨x, rest, hxr⟩ : ∃ x rest, as ++ cs = x :: rest := by
    cases e : as ++ cs with
    | nil => exact absurd e hne
    | cons x rest => exact ⟨x, rest, rfl⟩
  have hp : (as ++ bs ++ cs) ~ (x :: rest ++ bs) := by
    rw [← hxr]
    simp only [List.append_assoc]
    exact List.Perm.append_left _ List.perm_append_comm
  rw [float_max_perm h hp, hxr]
  have := Incremental.max_insert .float (.float x) (rest.map .float) (bs.map .float) (fun s hs => by
    simp only [List.cons_append, List.mem_cons, List.mem_append, List.mem_map] at hs
    rcases hs with rfl | ⟨a, -, rfl⟩ | ⟨a, -, rfl⟩ <;> rfl)
  simpa [List.map_append] using this

theorem float_min_insert_anywhere {as bs cs : List Float} (h : ∀ x ∈ as ++ bs ++ cs, x.isNaN = false)
    (hne : as ++ cs ≠ []) :
    aggregate .min .float ((as ++ bs ++ cs).map .float)
      = aggregate .min .float ((as ++ cs).map .float) >>= fun m => (bs.map .float).foldlM (scalarBinop .min) m := by
  obtain ⟨x, rest, hxr⟩ : ∃ x rest, as ++ cs = x :: rest := by
    cases e : as ++ cs with
    | nil => exact absurd e hne
    | cons x rest => exact ⟨x, rest, rfl⟩
  have hp : (as ++ bs ++ cs) ~ (x :: rest ++ bs) := by
    rw [← hxr]
    simp only [List.append_assoc]
    exact List.Perm.append_left _ List.perm_append_comm
  rw [float_min_perm h hp, hxr]
  have := Incremental.min_insert .float (.float x) (rest.map .float) (bs.map .float) (fun s hs => by
    simp only [List.cons_append, List.mem_cons, List.mem_append, List.mem_map] at hs
    rcases hs with rfl | ⟨a, -, rfl⟩ | ⟨a, -, rfl⟩ <;> rfl)
  simpa [List.map_append] using this

/-- Sorting keeps 닥 and 단 on Floats, bit for bit: a sort is a permutation. -/
theorem float_sort_keeps_extremes {xs : List Float} (h : ∀ x ∈ xs, x.isNaN = false) :
    (sortVec (comparing .lt) (floatVec xs) >>= fun x => aggregate .max .float x.elems)
      = aggregate .max .float (xs.map .float)
    ∧ (sortVec (comparing .lt) (floatVec xs) >>= fun x => aggregate .min .float x.elems)
      = aggregate .min .float (xs.map .float) := by
  rw [float_sort_asc, pure_bind, pure_bind]
  have p := sortL_perm (fun a b : Float => decide (a < b)) xs
  exact ⟨float_max_perm (fun x hx => h x (p.subset hx)) p, float_min_perm (fun x hx => h x (p.subset hx)) p⟩

/-! ### A law that holds for Ints but not for Floats -/

theorem sort_zeros : sortL (fun a b : Float => decide (a < b)) [0.0, -0.0] = [0.0, -0.0] := by decide

theorem running_max_zeros :
    aggregatePrefix .max .float [.float 0.0, .float (-0.0)] = pure [.float 0.0, .float 0.0] := rfl

/-- 락 (산 x) = 산 x holds for Ints (`running_max_of_sort`), not bit for bit
for Floats: 산 [0.0, -0.0] keeps the tied zeros' order, and the running max
of [0.0, -0.0] is [0.0, 0.0]. -/
theorem float_running_max_of_sort_differs :
    (sortVec (comparing .lt) (floatVec [0.0, -0.0]) >>= fun x => aggregatePrefix .max .float x.elems)
      ≠ (sortVec (comparing .lt) (floatVec [0.0, -0.0]) >>= fun x => pure x.elems) := by
  rw [float_sort_asc, sort_zeros, pure_bind, pure_bind]
  show aggregatePrefix .max .float [.float 0.0, .float (-0.0)] ≠ pure [.float 0.0, .float (-0.0)]
  rw [running_max_zeros]
  intro h
  have : (0.0 : Float) = -0.0 := by injection h with h; injection h with _ h; injection h with h; injection h
  exact absurd this (by decide)

end Garo.Proofs.FloatMaxMin
