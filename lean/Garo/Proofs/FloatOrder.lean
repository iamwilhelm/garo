import Garo.Proofs.Order

/-
Float order, proved from Lean's own Float model: the facts that the Float
forms of §6's sort and max/min laws need (those laws are in FloatSort.lean
and FloatMaxMin.lean; `garo laws` only spot-checks them).

Lean 4.36 defines `Float` in Lean: a `Float` is a 64-bit pattern
(`Float.Model`), and `<` and `==` unpack both patterns (`UnpackedFloat`: an
infinity, NaN, a zero, or a finite sign, mantissa and exponent) and compare
them by cases (`UnpackedFloat.compare`). Lean ships no lemmas about it and
says users should prove their own. This file proves the few Garo needs, with
no axiom beyond Lean's standard three: no `native_decide`, no `bv_decide`.

- **The order.** On Floats that are not NaN, `<` is a strict weak order
  (`float_lt_asymm`, `float_lt_trans`, `float_not_lt_trans`), and two Floats
  neither of which is below the other are `==` (`float_trichotomy`,
  `float_beq_iff_tie`). The proof gives every unpacked Float a key, three
  Ints compared lexicographically (`key`), and shows that `<` and `==`
  compare keys (`lt_iff_key`, `beq_iff_key`). A lexicographic order is a
  total preorder whatever form its inputs take, so no fact about canonical
  forms is needed.
- **The one tie.** Two non-NaN Floats that are `==` are the same bits, or
  are 0.0 and -0.0 (`float_tie`). This needs `unpack` to be injective on bit
  patterns that are not NaN (`unpack_inj`), proved by reading the three
  fields (sign, exponent, mantissa) back out of the unpacked form
  (`unpack_cases`).
- **Garo's comparisons.** 산 sorts by `comparing .lt`, which on two Floats
  is Float `<` (`comparing_lt_float`), and 삭 by `comparing .gt`, which on
  two non-NaN Floats is `<` flipped (`comparing_gt_float`). Both are strict
  weak orders on `NFloat`, the non-NaN Floats (`fltN_strictWeak`,
  `fltN_flip_strictWeak`). Garo has no NaN (`floatResult` refuses one), so
  "not NaN" is a hypothesis every operand meets.

NOTE: these are theorems about Lean's Float model as Lean 4.36 defines it,
and about the interpreter's own kernels; a change to either that breaks one
fails the build. They are about Lean's model, not the C doubles the compiled
interpreter runs: Lean's `extern` tags say the two agree, and `garo laws`
still checks the compiled surface forms.
-/

namespace Garo.Proofs.FloatOrder

open Garo Garo.Core Garo.Proofs.Order
open Float.Model (UnpackedFloat Format)
open Float.Model.UnpackedFloat (Sign unpackMantissa unpackExponent unpackSign)

/-! ### Lean's Float model: the order as a key

`UnpackedFloat.compare` orders an infinity by its sign, all zeros equal,
finite values by sign and then lexicographically by (exponent, mantissa),
reversed for negatives. A lexicographic order is a total preorder whatever
form its inputs take, so no fact about canonical forms is needed: `key`
writes the comparison as one on three Ints. -/

/-- Where an unpacked Float sits in the order: -∞, negatives, the zeros,
positives, +∞, compared lexicographically. NaN's key is unused. -/
def key : UnpackedFloat → Int × Int × Int
  | .infinity .negative => (0, 0, 0)
  | .finite .negative m e _ => (1, -e, -(m : Int))
  | .zero _ => (2, 0, 0)
  | .finite .positive m e _ => (3, e, m)
  | .infinity .positive => (4, 0, 0)
  | .notANumber => (5, 0, 0)

/-- Lexicographic order on keys. -/
def KLt (a b : Int × Int × Int) : Prop :=
  a.1 < b.1 ∨ a.1 = b.1 ∧ (a.2.1 < b.2.1 ∨ a.2.1 = b.2.1 ∧ a.2.2 < b.2.2)

/-- The model's `<` on two non-NaN unpacked Floats compares their keys. -/
theorem lt_iff_key (a b : UnpackedFloat) (ha : a.isNaN = false) (hb : b.isNaN = false) :
    a.lt b = true ↔ KLt (key a) (key b) := by
  rcases a with (_ | _) | _ | (_ | _) | ⟨(_ | _), m, e, h⟩ <;>
  rcases b with (_ | _) | _ | (_ | _) | ⟨(_ | _), m', e', h'⟩ <;>
  simp [UnpackedFloat.isNaN] at ha hb <;>
  simp [UnpackedFloat.lt, UnpackedFloat.compare, key, KLt, Ordering.then_eq_lt, Ordering.then_eq_gt,
    Int.compare_eq_lt, Int.compare_eq_gt, Nat.compare_eq_lt, Nat.compare_eq_gt] <;> first | rfl | omega

/-- The model's `==` on two non-NaN unpacked Floats is equality of keys. -/
theorem beq_iff_key (a b : UnpackedFloat) (ha : a.isNaN = false) (hb : b.isNaN = false) :
    a.beq b = true ↔ key a = key b := by
  rcases a with (_ | _) | _ | (_ | _) | ⟨(_ | _), m, e, h⟩ <;>
  rcases b with (_ | _) | _ | (_ | _) | ⟨(_ | _), m', e', h'⟩ <;>
  simp [UnpackedFloat.isNaN] at ha hb <;>
  simp [UnpackedFloat.beq, UnpackedFloat.compare, key] <;> first | rfl | omega

/-- Equal keys: the same unpacked Float, or two zeros. -/
theorem key_eq (a b : UnpackedFloat) (ha : a.isNaN = false) (hb : b.isNaN = false) (h : key a = key b) :
    a = b ∨ ∃ s s', a = .zero s ∧ b = .zero s' := by
  rcases a with (_ | _) | _ | (_ | _) | ⟨(_ | _), m, e, hm⟩ <;>
  rcases b with (_ | _) | _ | (_ | _) | ⟨(_ | _), m', e', hm'⟩ <;>
  simp [UnpackedFloat.isNaN] at ha hb <;> simp [key] at h <;> simp <;> omega

/-! ### Lean's Float model: unpacking is injective

`unpack` reads the 64 bits as three fields, sign (bit 63), exponent (bits
52–62) and mantissa (bits 0–51), and builds the unpacked form from them.
`unpack_cases` says what it builds, in terms of the fields as numbers; each
field can be read back from the result, except a NaN's mantissa, so two bit
patterns that are not NaN and unpack alike are equal. -/

/-- The sign `unpack` reads from bit 63. -/
def sgn (b : BitVec 64) : Sign := if b.toNat / 2 ^ 63 = 0 then .positive else .negative

/-- What `unpack` gives each bit pattern: an infinity, NaN, a zero, a
subnormal or a normal number, by its exponent and mantissa fields. -/
theorem unpack_cases (b : BitVec 64) :
    (b.toNat / 2 ^ 52 % 2 ^ 11 = 2047 ∧ b.toNat % 2 ^ 52 = 0 ∧
      UnpackedFloat.unpack Format.binary64 b = .infinity (sgn b)) ∨
    (b.toNat / 2 ^ 52 % 2 ^ 11 = 2047 ∧ b.toNat % 2 ^ 52 ≠ 0 ∧
      UnpackedFloat.unpack Format.binary64 b = .notANumber) ∨
    (b.toNat / 2 ^ 52 % 2 ^ 11 = 0 ∧ b.toNat % 2 ^ 52 = 0 ∧
      UnpackedFloat.unpack Format.binary64 b = .zero (sgn b)) ∨
    (b.toNat / 2 ^ 52 % 2 ^ 11 = 0 ∧ ∃ h,
      UnpackedFloat.unpack Format.binary64 b = .finite (sgn b) (b.toNat % 2 ^ 52) (-1074) h) ∨
    (0 < b.toNat / 2 ^ 52 % 2 ^ 11 ∧ b.toNat / 2 ^ 52 % 2 ^ 11 < 2047 ∧ ∃ h,
      UnpackedFloat.unpack Format.binary64 b
        = .finite (sgn b) (2 ^ 52 + b.toNat % 2 ^ 52) ((b.toNat / 2 ^ 52 % 2 ^ 11 : Nat) - 1075) h) := by
  have hm : (unpackMantissa (spec := Format.binary64) b).toNat = b.toNat % 2 ^ 52 := by
    simp [unpackMantissa, BitVec.extractLsb'_toNat]
  have he : (unpackExponent (spec := Format.binary64) b).toNat = b.toNat / 2 ^ 52 % 2 ^ 11 := by
    simp [unpackExponent, BitVec.extractLsb'_toNat, Nat.shiftRight_eq_div_pow]
  have hs : Sign.ofBitVec (unpackSign (spec := Format.binary64) b) = sgn b := by
    have hlt := b.isLt
    have : (unpackSign (spec := Format.binary64) b).toNat = b.toNat / 2 ^ 63 := by
      simp [unpackSign, BitVec.extractLsb'_toNat, Nat.shiftRight_eq_div_pow]
      omega
    unfold Sign.ofBitVec sgn
    simp only [← BitVec.toNat_inj, this]
    rfl
  have hn1 : (-1#11 : BitVec 11).toNat = 2047 := by decide
  unfold UnpackedFloat.unpack
  simp only [hs]
  split
  · rename_i h1
    have h1' : b.toNat / 2 ^ 52 % 2 ^ 11 = 2047 := by rw [← he, ← hn1]; exact congrArg BitVec.toNat h1
    split
    · rename_i h2
      have h2' : b.toNat % 2 ^ 52 = 0 := by rw [← hm]; simpa using congrArg BitVec.toNat h2
      exact Or.inl ⟨h1', h2', rfl⟩
    · rename_i h2
      have h2' : b.toNat % 2 ^ 52 ≠ 0 := by
        rw [← hm]; intro h; exact h2 (BitVec.eq_of_toNat_eq (by simpa using h))
      exact Or.inr (Or.inl ⟨h1', h2', rfl⟩)
  · rename_i h1
    have h1' : b.toNat / 2 ^ 52 % 2 ^ 11 ≠ 2047 := by
      rw [← he, ← hn1]; intro h; exact h1 (BitVec.eq_of_toNat_eq h)
    split
    · rename_i h3
      have h3' : b.toNat / 2 ^ 52 % 2 ^ 11 = 0 := by rw [← he]; simpa using congrArg BitVec.toNat h3
      split
      · rename_i h2
        have h2' : b.toNat % 2 ^ 52 = 0 := by rw [← hm]; simpa using congrArg BitVec.toNat h2
        exact Or.inr (Or.inr (Or.inl ⟨h3', h2', rfl⟩))
      · rename_i h2
        have h2' : 0 < b.toNat % 2 ^ 52 := by
          rw [← hm]
          have : (unpackMantissa (spec := Format.binary64) b).toNat ≠ 0 := by
            intro h; exact h2 (BitVec.eq_of_toNat_eq (by simpa using h))
          omega
        refine Or.inr (Or.inr (Or.inr (Or.inl ⟨h3', h2', ?_⟩)))
        simp only [hm, he, h3']
        congr 1
    · rename_i h3
      have h3' : b.toNat / 2 ^ 52 % 2 ^ 11 ≠ 0 := by
        rw [← he]; intro h; exact h3 (BitVec.eq_of_toNat_eq (by simpa using h))
      refine Or.inr (Or.inr (Or.inr (Or.inr ⟨by omega, by omega, by omega, ?_⟩)))
      congr 1
      · rw [BitVec.toNat_append_eq_mul_add, hm]; simp
      · simp [he, Format.exponentBias]

/-- Two bit patterns with the same three fields are equal. -/
theorem bits_eq (b c : BitVec 64) (hm : b.toNat % 2 ^ 52 = c.toNat % 2 ^ 52)
    (he : b.toNat / 2 ^ 52 % 2 ^ 11 = c.toNat / 2 ^ 52 % 2 ^ 11) (hs : sgn b = sgn c) : b = c := by
  have hb := b.isLt
  have hc := c.isLt
  have hs' : b.toNat / 2 ^ 63 = c.toNat / 2 ^ 63 := by
    unfold sgn at hs
    split at hs <;> split at hs <;> first | omega | exact absurd hs (by decide)
  apply BitVec.eq_of_toNat_eq
  omega

/-- `unpack` is injective on the bit patterns that are not NaN. -/
theorem unpack_inj (b c : BitVec 64)
    (h : UnpackedFloat.unpack Format.binary64 b = UnpackedFloat.unpack Format.binary64 c)
    (hn : UnpackedFloat.unpack Format.binary64 b ≠ .notANumber) : b = c := by
  rcases unpack_cases b with ⟨e1, m1, u1⟩ | ⟨e1, m1, u1⟩ | ⟨e1, m1, u1⟩ | ⟨e1, p1, u1⟩ | ⟨e1, e1', p1, u1⟩ <;>
  rcases unpack_cases c with ⟨e2, m2, u2⟩ | ⟨e2, m2, u2⟩ | ⟨e2, m2, u2⟩ | ⟨e2, p2, u2⟩ | ⟨e2, e2', p2, u2⟩ <;>
  rw [u1, u2] at h <;> simp only [reduceCtorEq, UnpackedFloat.infinity.injEq, UnpackedFloat.zero.injEq,
    UnpackedFloat.finite.injEq] at h <;> (try rw [u1] at hn) <;> (try exact absurd rfl hn)
  all_goals first
    | exact bits_eq b c (by omega) (by omega) h
    | exact bits_eq b c (by omega) (by omega) h.1
    | (obtain ⟨hs, hm, hx⟩ := h; exact bits_eq b c (by omega) (by omega) hs)
    | (obtain ⟨hs, hm, hx⟩ := h; omega)

/-! ### The key order -/

theorem kLt_irrefl (a : Int × Int × Int) : ¬ KLt a a := by unfold KLt; omega

theorem kLt_asymm {a b : Int × Int × Int} (h : KLt a b) : ¬ KLt b a := by unfold KLt at *; omega

theorem kLt_trans {a b c : Int × Int × Int} (h₁ : KLt a b) (h₂ : KLt b c) : KLt a c := by
  unfold KLt at *; omega

theorem kLt_eq_of_not {a b : Int × Int × Int} (h₁ : ¬ KLt a b) (h₂ : ¬ KLt b a) : a = b := by
  obtain ⟨a1, a2, a3⟩ := a
  obtain ⟨b1, b2, b3⟩ := b
  simp only [KLt] at h₁ h₂
  simp only [Prod.mk.injEq]
  omega

/-! ### Floats: the order -/

/-- A Float as Lean's model compares it. -/
abbrev unpacked (x : Float) : UnpackedFloat := x.toModel.unpack

theorem isNaN_unpacked (x : Float) : x.isNaN = (unpacked x).isNaN := rfl

theorem decide_lt_unpacked (x y : Float) : decide (x < y) = (unpacked x).lt (unpacked y) := rfl

theorem beq_unpacked (x y : Float) : (x == y) = (unpacked x).beq (unpacked y) := rfl

/-- Float `<` on two non-NaN Floats compares their keys. -/
theorem float_lt_iff {x y : Float} (hx : x.isNaN = false) (hy : y.isNaN = false) :
    x < y ↔ KLt (key (unpacked x)) (key (unpacked y)) := by
  rw [← lt_iff_key _ _ hx hy, ← decide_lt_unpacked, decide_eq_true_iff]

/-- Float `==` on two non-NaN Floats is equality of keys. -/
theorem float_beq_iff {x y : Float} (hx : x.isNaN = false) (hy : y.isNaN = false) :
    (x == y) = true ↔ key (unpacked x) = key (unpacked y) := by
  rw [beq_unpacked]; exact beq_iff_key _ _ hx hy

/-- Two Floats, the first not NaN, that unpack alike are the same Float, bit
for bit. -/
theorem eq_of_unpacked {x y : Float} (hx : x.isNaN = false) (h : unpacked x = unpacked y) : x = y := by
  have hn : unpacked x ≠ .notANumber := fun e => by
    rw [isNaN_unpacked, e] at hx; exact absurd hx (by decide)
  have hb := unpack_inj x.toModel.toBits.toBitVec y.toModel.toBits.toBitVec h hn
  rcases x with ⟨⟨⟨bx⟩, vx⟩⟩
  rcases y with ⟨⟨⟨bY⟩, vy⟩⟩
  simp only at hb
  subst hb
  rfl

theorem float_lt_irrefl {x : Float} (hx : x.isNaN = false) : ¬ x < x := by
  rw [float_lt_iff hx hx]; exact kLt_irrefl _

theorem float_lt_asymm {x y : Float} (hx : x.isNaN = false) (hy : y.isNaN = false) (h : x < y) : ¬ y < x := by
  rw [float_lt_iff hx hy] at h; rw [float_lt_iff hy hx]; exact kLt_asymm h

theorem float_lt_trans {x y z : Float} (hx : x.isNaN = false) (hy : y.isNaN = false) (hz : z.isNaN = false)
    (h₁ : x < y) (h₂ : y < z) : x < z := by
  rw [float_lt_iff hx hy] at h₁; rw [float_lt_iff hy hz] at h₂; rw [float_lt_iff hx hz]
  exact kLt_trans h₁ h₂

/-- "Not below" is transitive: the half of a strict weak order that a sort
needs. -/
theorem float_not_lt_trans {x y z : Float} (hx : x.isNaN = false) (hy : y.isNaN = false) (hz : z.isNaN = false)
    (h₁ : ¬ y < x) (h₂ : ¬ z < y) : ¬ z < x := by
  rw [float_lt_iff hy hx] at h₁; rw [float_lt_iff hz hy] at h₂; rw [float_lt_iff hz hx]
  unfold KLt at *; omega

/-- Trichotomy: two non-NaN Floats neither of which is below the other are
`==`, and `==` Floats are below neither way. -/
theorem float_beq_iff_tie {x y : Float} (hx : x.isNaN = false) (hy : y.isNaN = false) :
    (x == y) = true ↔ ¬ x < y ∧ ¬ y < x := by
  rw [float_beq_iff hx hy, float_lt_iff hx hy, float_lt_iff hy hx]
  constructor
  · intro e; rw [e]; exact ⟨kLt_irrefl _, kLt_irrefl _⟩
  · intro ⟨h₁, h₂⟩; exact kLt_eq_of_not h₁ h₂

theorem float_trichotomy {x y : Float} (hx : x.isNaN = false) (hy : y.isNaN = false)
    (h₁ : ¬ x < y) (h₂ : ¬ y < x) : (x == y) = true :=
  (float_beq_iff_tie hx hy).mpr ⟨h₁, h₂⟩

theorem unpacked_pos_zero : unpacked 0.0 = .zero .positive := rfl
theorem unpacked_neg_zero : unpacked (-0.0) = .zero .negative := rfl

/-- The one tie: two non-NaN Floats that are `==` are the same bits, or are
0.0 and -0.0. So `<` and `==` tie no two different Floats but the zeros. -/
theorem float_tie {x y : Float} (hx : x.isNaN = false) (hy : y.isNaN = false) (h : (x == y) = true) :
    x = y ∨ (x = 0.0 ∧ y = -0.0) ∨ (x = -0.0 ∧ y = 0.0) := by
  rw [float_beq_iff hx hy] at h
  rcases key_eq _ _ hx hy h with e | ⟨s, s', ex, ey⟩
  · exact Or.inl (eq_of_unpacked hx e)
  · have hx' : ∀ t, unpacked x = .zero t → x = if t = .positive then 0.0 else -0.0 := by
      intro t e; cases t
      · exact eq_of_unpacked hx (by rw [e]; rfl)
      · exact eq_of_unpacked hx (by rw [e]; rfl)
    have hy' : ∀ t, unpacked y = .zero t → y = if t = .positive then 0.0 else -0.0 := by
      intro t e; cases t
      · exact eq_of_unpacked hy (by rw [e]; rfl)
      · exact eq_of_unpacked hy (by rw [e]; rfl)
    rw [hx' s ex, hy' s' ey]
    cases s <;> cases s' <;> simp

/-! ### Non-NaN Floats

A lane of Floats is a lane of non-NaN Floats (`NFloat`), the type on which
Float `<` is a strict weak order. FloatSort.lean and FloatMaxMin.lean prove
each law on `NFloat`s first and then state it for a `List Float` with no
NaN, the form the evaluator holds. -/

/-- A Float that is not NaN. Every Float Garo holds is one.

NOTE: a subtype, not a hypothesis on each lane, because Order.lean's
`StrictWeak` and `NoTies` are about every value of a type. On all Floats
`<` is not a strict weak order: NaN is below nothing and above nothing, so
"not below" is not transitive through it (1 is not below NaN, NaN is not
below 0, yet 0 is below 1). -/
abbrev NFloat := {x : Float // x.isNaN = false}

instance : Inhabited NFloat := ⟨⟨0.0, by decide⟩⟩

/-- How the evaluator holds a Float. -/
abbrev nf (a : NFloat) : Scalar := .float a.1

/-- The order 산 sorts Floats by: Float `<`. -/
def fltN (a b : NFloat) : Bool := decide (a.1 < b.1)

/-- Float `<` is a strict weak order on non-NaN Floats, so a sort by it is
sorted; and so is its flip, the order 삭 sorts by. -/
theorem fltN_strictWeak : StrictWeak fltN :=
  ⟨fun a b h => by
    simp only [fltN, decide_eq_true_eq, decide_eq_false_iff_not] at h ⊢; exact float_lt_asymm a.2 b.2 h,
   fun a b c h₁ h₂ => by
    simp only [fltN, decide_eq_false_iff_not] at h₁ h₂ ⊢; exact float_not_lt_trans a.2 b.2 c.2 h₁ h₂⟩

theorem fltN_flip_strictWeak : StrictWeak fun a b => fltN b a := fltN_strictWeak.flip

/-- 산's comparison on two Floats is Float `<`, for every Float. -/
theorem comparing_lt_float (x y : Float) : comparing .lt (.float x) (.float y) = pure (decide (x < y)) := rfl

/-- 삭's comparison on two non-NaN Floats is Float `<` flipped: "neither
below nor `==`" is "above", by trichotomy. -/
theorem comparing_gt_float {x y : Float} (hx : x.isNaN = false) (hy : y.isNaN = false) :
    comparing .gt (.float x) (.float y) = pure (decide (y < x)) := by
  have e : (!decide (x < y) && !(x == y)) = decide (y < x) := by
    by_cases h₁ : x < y
    · simp [h₁, float_lt_asymm hx hy h₁]
    · by_cases h₂ : y < x
      · have : (x == y) = false := by
          cases hb : (x == y)
          · rfl
          · exact absurd h₂ ((float_beq_iff_tie hx hy).mp hb).2
        simp [h₁, h₂, this]
      · simp [h₁, h₂, float_trichotomy hx hy h₁ h₂]
  simp only [comparing, scalarBinop, floatBinop, compareBy, e]
  rfl

/-- A lane of Floats, as the evaluator holds it. -/
abbrev floatVec (xs : List Float) : Value := Value.vector .float (xs.map .float)

/-- A lane with no NaN is a lane of `NFloat`s. -/
theorem nfloats_of {xs : List Float} (h : ∀ x ∈ xs, x.isNaN = false) : ∃ vs : List NFloat, xs = vs.map (·.1) := by
  refine ⟨xs.attach.map fun (x : {x // x ∈ xs}) => (Subtype.mk x.1 (h x.1 x.2) : NFloat), ?_⟩
  rw [List.map_map]
  exact (List.attach_map_subtype_val xs).symm

theorem floatVec_nf (vs : List NFloat) : floatVec (vs.map (·.1)) = Value.vector .float (vs.map nf) := by
  simp [floatVec]

end Garo.Proofs.FloatOrder
