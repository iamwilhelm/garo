import Garo.Proofs.Fusion
import Garo.Proofs.Join
import Garo.Proofs.Lanes
import Garo.Proofs.UnitFusion

/-
Pivot and unpivot round trips (§2.2.3, D65). `맴 (r, c, v) t` (`pivotTable`,
strict: no combine) turns a long table into a wide one: the row key's
distinct values in first-appearance order, then one column per declared
value of the column key. `맷 (r, c, v)` (`unpivot`) turns a wide table back
into a long one, row-major, each column's name a Sym.

- `pivot_long`: on a complete long table, every (row key, column value)
  pair once, key-major, pivot gives the wide table: the keys, then column j
  holds each key's value for the key's j-th declared value. For an enum
  column key and for a Bool one (`ColKey`), and row keys of one key lane
  (`KeyLane`: Int, Sym, Text, Bool, Date, Duration or one enum).
- `unpivot_wide`: unpivot of that wide table gives the long table back, with
  the column key as its names, Syms (`longSym`).
- `unpivot_pivot`: so unpivot ∘ pivot is the identity on complete key-major
  long tables, up to the column key's type: an enum or Bool column comes
  back as the Syms that name its values.
- `pivot_unpivot_sym`: and pivot cannot run on what unpivot gives: its
  column key is a Sym, not an Enum or a Bool (D64.2), so pivot ∘ unpivot is
  a type error, for every long table of this form.

NOTE: the theorems take the table in the order unpivot writes it, key-major.
A long table in another row order, or with pairs missing, still pivots (the
keys in first-appearance order, a missing pair absent), and unpivot then
gives the completed, key-major table; the examples show it, and no theorem
here covers it.
-/
namespace Garo.Proofs.Reshape

open Garo Garo.Core Garo.Proofs Garo.Proofs.Join Garo.Proofs.UnitFusion


/-- A loop whose state is a lane's keys, while it stays one, is a fold. -/
theorem forIn_keys_fold {β α : Type} (l : List β) (g : α → Scalar) (s0 : List α)
    (body : β → List Scalar → R (ForInStep (List Scalar))) (step : List α → β → List α)
    (h : ∀ x ∈ l, ∀ ss : List α, body x (ss.map g) = pure (.yield ((step ss x).map g))) :
    forIn l (s0.map g) body = pure ((l.foldl step s0).map g) := by
  induction l generalizing s0 with
  | nil => rfl
  | cons a l ih =>
    rw [List.forIn_cons, h a List.mem_cons_self, pure_bind]
    exact ih _ (fun x hx s => h x (List.mem_cons_of_mem _ hx) s)

/-- Once found, a value stays: no later step matches. -/
theorem forIn_keep (l : List Nat) (v : Scalar) (body : Nat → Option Scalar → R (ForInStep (Option Scalar)))
    (h : ∀ i ∈ l, body i (some v) = pure (.yield (some v))) : forIn l (some v) body = pure (some v) := by
  induction l with
  | nil => rfl
  | cons a l ih =>
    rw [List.forIn_cons, h a List.mem_cons_self, pure_bind]
    exact ih (fun i hi => h i (List.mem_cons_of_mem _ hi))

/-- A search loop that keeps the one element that matches: with exactly one
match, at i0, it gives that element's value. -/
theorem forIn_find_one (l : List Nat) (hl : l.Nodup) (i0 : Nat) (hi0 : i0 ∈ l) (P : Nat → Bool) (x : Nat → Scalar)
    (hP : ∀ i ∈ l, P i = true ↔ i = i0)
    (body : Nat → Option Scalar → R (ForInStep (Option Scalar)))
    (hnone : ∀ i ∈ l, body i none = pure (.yield (if P i then some (x i) else none)))
    (hsome : ∀ i ∈ l, P i = false → ∀ v, body i (some v) = pure (.yield (some v))) :
    forIn l none body = pure (some (x i0)) := by
  induction l with
  | nil => simp at hi0
  | cons a l ih =>
    rw [List.forIn_cons, hnone a List.mem_cons_self, pure_bind]
    have hnd := List.nodup_cons.mp hl
    by_cases ha : a = i0
    · subst ha
      have hPa : P a = true := (hP a List.mem_cons_self).mpr rfl
      simp only [hPa, ↓reduceIte]
      -- After the match, nothing else matches, and the value stays.
      apply forIn_keep
      intro i hi
      have hb : P i = false := by
        cases hpb : P i with
        | false => rfl
        | true =>
          have := (hP i (List.mem_cons_of_mem _ hi)).mp hpb
          exact absurd (this ▸ hi) hnd.1
      exact hsome i (List.mem_cons_of_mem _ hi) hb _
    · have hPa : P a = false := by
        cases hpa : P a with
        | false => rfl
        | true => exact absurd ((hP a List.mem_cons_self).mp hpa) ha
      simp only [hPa, Bool.false_eq_true, ↓reduceIte]
      exact ih hnd.2 (by simpa [Ne.symm ha] using hi0)
        (fun i hi => hP i (List.mem_cons_of_mem _ hi))
        (fun i hi => hnone i (List.mem_cons_of_mem _ hi))
        (fun i hi => hsome i (List.mem_cons_of_mem _ hi))

variable {α : Type}

/-- A long table's keys, key-major: row p holds key p / m and column value p % m. -/
def keyAt [Inhabited α] (ks : List α) (m p : Nat) : α := ks.getD (p / m) default

/-- The first-appearance loop's step: a key not seen yet is added. -/
def dedupStep [DecidableEq α] (ss : List α) (k : α) : List α := if k ∈ ss then ss else ss ++ [k]

theorem foldl_dedup_present [DecidableEq α] (l acc : List α) (h : ∀ k ∈ l, k ∈ acc) : l.foldl dedupStep acc = acc := by
  induction l with
  | nil => rfl
  | cons k l ih =>
    rw [List.foldl_cons]
    simp only [dedupStep, h k List.mem_cons_self, ↓reduceIte]
    exact ih (fun k' hk' => h k' (List.mem_cons_of_mem _ hk'))

theorem keyAt_block [Inhabited α] (ks : List α) (m i q : Nat) (hm : 0 < m) (hq : q < m) (hi : i < ks.length) :
    keyAt ks m (i * m + q) = ks[i] := by
  simp only [keyAt, List.getD_eq_getElem?_getD]
  rw [show (i * m + q) / m = i by
    rw [Nat.add_comm, Nat.add_mul_div_right _ _ hm, Nat.div_eq_of_lt hq, Nat.zero_add],
    List.getElem?_eq_getElem hi, Option.getD_some]

theorem dedup_key_major [DecidableEq α] [Inhabited α] (ks : List α) (hks : ks.Nodup) (m : Nat) (hm : 0 < m) :
    ∀ i ≤ ks.length, ((List.range (i * m)).map (keyAt ks m)).foldl dedupStep [] = ks.take i := by
  intro i
  induction i with
  | zero => intro; simp
  | succ i ih =>
    intro hi
    have hi' : i < ks.length := by omega
    have hnot : ks[i] ∉ ks.take i := by
      intro hm'
      obtain ⟨j, hj, he⟩ := List.mem_iff_getElem.mp hm'
      simp only [List.length_take] at hj
      rw [List.getElem_take] at he
      exact List.pairwise_iff_getElem.mp hks j i (by omega) hi' (by omega) he
    have htake : ks.take (i + 1) = ks.take i ++ [ks[i]] := by
      rw [List.take_add_one, List.getElem?_eq_getElem hi', Option.toList_some]
    rw [show (i + 1) * m = i * m + m by rw [Nat.succ_mul], List.range_add, List.map_append, List.foldl_append,
      ih (by omega), htake]
    obtain ⟨m', rfl⟩ : ∃ m', m = m' + 1 := ⟨m - 1, by omega⟩
    rw [List.range_succ_eq_map, List.map_map, List.map_cons, List.foldl_cons]
    have h0 : (keyAt ks (m' + 1) ∘ fun q => i * (m' + 1) + q) 0 = ks[i] := by
      simpa using keyAt_block ks (m' + 1) i 0 hm (by omega) hi'
    rw [h0]
    simp only [dedupStep, hnot, ↓reduceIte]
    apply foldl_dedup_present
    intro k hk
    simp only [List.map_map, List.mem_map, List.mem_range, Function.comp_apply] at hk
    obtain ⟨q, hq, rfl⟩ := hk
    rw [keyAt_block ks (m' + 1) i (q + 1) hm (by omega) hi']
    first
      | exact List.mem_append_right _ (List.mem_singleton_self _)
      | (rw [htake]; exact List.mem_append_right _ (List.mem_singleton_self _))

theorem anyM_keys [DecidableEq α] (L : KeyLane α) (a : α) (ss : List α) :
    (ss.map L.g).anyM (keysEqual (L.g a)) = pure (decide (a ∈ ss)) := by
  induction ss with
  | nil => rfl
  | cons b ss ih =>
    simp only [List.map_cons, List.anyM, keysEqual_lane, pure_bind]
    by_cases hab : a = b
    · subst hab; simp
    · simp only [hab, decide_false]
      rw [ih]
      simp [hab]

theorem forIn_keys_nil {β : Type} (l : List β) (g : α → Scalar)
    (body : β → List Scalar → R (ForInStep (List Scalar))) (step : List α → β → List α)
    (h : ∀ x ∈ l, ∀ ss : List α, body x (ss.map g) = pure (.yield ((step ss x).map g))) :
    forIn l [] body = pure ((l.foldl step []).map g) :=
  forIn_keys_fold l g [] body step h

theorem mk'_typed_or_absent (shape : List Nat) (τ : ElemTy) (es : List Scalar) (h : ∀ s ∈ es, s = .absent ∨ s.ty? = some τ) :
    Value.mk' shape τ es = { shape, ty := τ, elems := es } := by
  have htys : ∀ t ∈ es.filterMap Scalar.ty?, t = τ := by
    intro t ht
    obtain ⟨s, hs, hst⟩ := List.mem_filterMap.mp ht
    rcases h s hs with rfl | h'
    · simp [Scalar.ty?] at hst
    · rw [h'] at hst; cases hst; rfl
  have hcond : ((es.filterMap Scalar.ty?).contains .float && (es.filterMap Scalar.ty?).contains .int) = false := by
    cases hf : (es.filterMap Scalar.ty?).contains .float
    · rfl
    · cases hi : (es.filterMap Scalar.ty?).contains .int
      · rfl
      · exfalso
        obtain ⟨b1, hb1, e1⟩ := List.contains_iff_exists_mem_beq.mp hf
        obtain ⟨b2, hb2, e2⟩ := List.contains_iff_exists_mem_beq.mp hi
        rw [htys b1 hb1] at e1
        rw [htys b2 hb2] at e2
        cases τ <;> first | exact absurd e1 (by decide) | exact absurd e2 (by decide) | cases e1 | cases e2
  unfold Value.mk'
  simp only [hcond, Bool.false_eq_true, ↓reduceIte]
  congr 1
  cases hh : (es.filterMap Scalar.ty?).head? with
  | none => rfl
  | some t => simp only [Option.getD_some]; exact htys t (List.mem_of_head? hh)

theorem keyAt_eq_iff [Inhabited α] (ks : List α) (hks : ks.Nodup) (m p i : Nat) (hm : 0 < m) (hp : p < ks.length * m)
    (hi : i < ks.length) : keyAt ks m p = ks[i] ↔ p / m = i := by
  have hpm : p / m < ks.length := by
    rw [Nat.div_lt_iff_lt_mul hm]; exact hp
  simp only [keyAt, List.getD_eq_getElem?_getD, List.getElem?_eq_getElem hpm, Option.getD_some]
  constructor
  · intro he
    by_cases hne : p / m = i
    · exact hne
    · exfalso
      rcases Nat.lt_or_gt_of_ne hne with hlt | hgt
      · exact List.pairwise_iff_getElem.mp hks _ _ hpm hi hlt he
      · exact List.pairwise_iff_getElem.mp hks _ _ hi hpm hgt he.symm
  · intro he; subst he; rfl

theorem mapM_map' {β γ δ : Type} (h : β → γ) (f : γ → R δ) (l : List β) :
    (l.map h).mapM f = l.mapM (f ∘ h) := by
  induction l with
  | nil => rfl
  | cons a l ih => simp only [List.map_cons, List.mapM_cons, ih, Function.comp_apply]

/-- A pivot's column key: an enum or a Bool, whose declared values give the
columns without the data (D64.2), in declaration order (false before true). -/
inductive ColKey where
  | enm (e : EnumTy)
  | bool

def ColKey.ty : ColKey → ElemTy
  | .enm e => .enm e
  | .bool => .bool

def ColKey.count : ColKey → Nat
  | .enm e => e.values.length
  | .bool => 2

def ColKey.val : ColKey → Nat → Scalar
  | .enm e, j => .enm e j
  | .bool, j => .bool (j == 1)

def ColKey.name : ColKey → Nat → String
  | .enm e, j => e.values.getD j ""
  | .bool, j => toString (j == 1)

theorem keysEqual_colkey (K : ColKey) (a b : Nat) (ha : a < K.count) (hb : b < K.count) :
    keysEqual (K.val a) (K.val b) = pure (decide (a = b)) := by
  cases K with
  | enm e => exact keysEqual_lane (enumKeys e) a b
  | bool =>
    simp only [ColKey.count] at ha hb
    obtain rfl | rfl : a = 0 ∨ a = 1 := by omega
    all_goals obtain rfl | rfl : b = 0 ∨ b = 1 := by omega
    all_goals rfl

/-- A complete long table: row p of n·m has key p / m, the column key's value
p % m, and the value w (p / m) (p % m). Every (key, value) pair once, key-major. -/
def longTable [DecidableEq α] [Inhabited α] (L : KeyLane α) (K : ColKey) (τ : ElemTy) (r c v : String) (ks : List α) (w : Nat → Nat → Scalar) : Table :=
  { cols := [(r, Value.vector L.ty ((List.range (ks.length * K.count)).map fun p => L.g (keyAt ks K.count p))),
             (c, Value.vector K.ty ((List.range (ks.length * K.count)).map fun p => K.val (p % K.count))),
             (v, Value.vector τ ((List.range (ks.length * K.count)).map fun p => w (p / K.count) (p % K.count)))] }

/-- The wide table: the row key, then one column per declared value, in order. -/
def wideTable [DecidableEq α] [Inhabited α] (L : KeyLane α) (K : ColKey) (τ : ElemTy) (r : String) (ks : List α) (w : Nat → Nat → Scalar) : Table :=
  { cols := (r, Value.vector L.ty (ks.map L.g)) :: (List.range K.count).map fun j =>
      (K.name j, Value.vector τ ((List.range ks.length).map fun i => w i j)) }

theorem pivot_long [DecidableEq α] [Inhabited α] (L : KeyLane α) (K : ColKey) (τ : ElemTy) (r c v : String) (ks : List α) (w : Nat → Nat → Scalar)
    (hrc : r ≠ c) (hrv : r ≠ v) (hcv : c ≠ v) (hname : ∀ j < K.count, K.name j ≠ r)
    (hm : 0 < K.count) (hks : ks.Nodup) (hw : ∀ i j, w i j = .absent ∨ (w i j).ty? = some τ) :
    pivotTable (Value.vector .sym [.sym r, .sym c, .sym v]) (longTable L K τ r c v ks w) none = pure (wideTable L K τ r ks w) := by
  unfold pivotTable
  have h3 : threeNames "a pivot" (Value.vector .sym [.sym r, .sym c, .sym v]) = pure (r, c, v) := rfl
  have hr : columnNamed (longTable L K τ r c v ks w) r = pure (Value.vector L.ty ((List.range (ks.length * K.count)).map fun p => L.g (keyAt ks K.count p))) := by
    simp [columnNamed, longTable]
  have bcr : (c == r) = false := by simpa using Ne.symm hrc
  have bvr : (v == r) = false := by simpa using Ne.symm hrv
  have bvc : (v == c) = false := by simpa using Ne.symm hcv
  have hc : columnNamed (longTable L K τ r c v ks w) c = pure (Value.vector K.ty ((List.range (ks.length * K.count)).map fun p => K.val (p % K.count))) := by
    simp [columnNamed, longTable, List.lookup_cons, bcr]
  have hv : columnNamed (longTable L K τ r c v ks w) v = pure (Value.vector τ ((List.range (ks.length * K.count)).map fun p => w (p / K.count) (p % K.count))) := by
    simp [columnNamed, longTable, List.lookup_cons, bvr, bvc]
  have hrows : (longTable L K τ r c v ks w).rows = ks.length * K.count := by
    simp [longTable, Table.rows, Value.vector]
  have hrowAt : ∀ i < ks.length * K.count,
      (Value.vector L.ty ((List.range (ks.length * K.count)).map fun p =>
        L.g (keyAt ks K.count p))).elems.getD i Scalar.absent = L.g (keyAt ks K.count i) := by
    intro i hi
    simp [Value.vector, List.getD_eq_getElem?_getD, hi]
  have hcolAt : ∀ p < ks.length * K.count,
      (Value.vector K.ty ((List.range (ks.length * K.count)).map fun p =>
        K.val (p % K.count))).elems.getD p Scalar.absent = K.val (p % K.count) := by
    intro p hp
    simp [Value.vector, List.getD_eq_getElem?_getD, hp]
  have hvalAt : ∀ p < ks.length * K.count,
      (Value.vector τ ((List.range (ks.length * K.count)).map fun p =>
        w (p / K.count) (p % K.count))).elems.getD p Scalar.absent = w (p / K.count) (p % K.count) := by
    intro p hp
    simp [Value.vector, List.getD_eq_getElem?_getD, hp]
  have hpresent : ∀ p, (K.val p).isAbsent = false := by
    intro p; cases K <;> rfl
  rw [h3, pure_bind]
  simp only []
  rw [hr, pure_bind, hc, pure_bind, hv, pure_bind]
  rw [forIn_yield_ok _ _ (fun x hx => by
    simp only [List.mem_cons, List.mem_nil_iff, or_false] at hx
    rcases hx with rfl | rfl | rfl <;> rfl), pure_bind]
  rw [show (Value.vector K.ty ((List.range (ks.length * K.count)).map fun p => K.val (p % K.count))).ty = K.ty from rfl]
  -- The column key's declared values (D64.2) and the name check (D57.2)
  -- read the key's kind; everything after them reads only K.val and K.name.
  rcases K with e | _
  -- An enum: its values in declaration order.
  rw [show (ColKey.enm e).ty = ElemTy.enm e from rfl]
  dsimp only
  rw [pure_bind, show ElemTy.enm e = (ColKey.enm e).ty from rfl]
  have hclash : ((List.range e.values.length).any fun j => e.values.getD j "" == r) = false := by
    rw [List.any_eq_false]
    intro j hj
    simpa [ColKey.name] using hname j (List.mem_range.mp hj)
  simp only [List.any_map, Function.comp_def]
  simp only [hclash, Bool.false_eq_true, ↓reduceIte]
  rw [show (List.range e.values.length).map (fun x => Scalar.enm e x)
    = (List.range (ColKey.enm e).count).map (ColKey.enm e).val from rfl]
  generalize hK : ColKey.enm e = K at *
  rotate_left
  -- A Bool: false, then true.
  rw [show ColKey.bool.ty = ElemTy.bool from rfl]
  dsimp only
  rw [pure_bind, show ElemTy.bool = ColKey.bool.ty from rfl]
  have h0 : (toString false == r) = false := by simpa [ColKey.name] using hname 0 (by decide)
  have h1 : (toString true == r) = false := by simpa [ColKey.name] using hname 1 (by decide)
  simp only [List.any_cons, List.any_nil, h0, h1, Bool.or_false, Bool.false_eq_true, ↓reduceIte]
  rw [show [Scalar.bool false, Scalar.bool true] = (List.range ColKey.bool.count).map ColKey.bool.val from rfl]
  generalize hK : ColKey.bool = K at *
  rotate_left
  -- From here the proof reads the key only through K.val, K.count and K.name.
  all_goals
    rw [hrows]
    rw [forIn_yield_ok _ _ (fun i hi => by
      have hi := List.mem_range.mp hi
      rw [hcolAt i hi, hrowAt i hi, hpresent, L.present]
      rfl), pure_bind]
    rw [forIn_keys_nil (List.range (ks.length * K.count)) L.g _
      (fun ss i => dedupStep ss (keyAt ks K.count i)) (fun i hi ss => by
        rw [hrowAt i (List.mem_range.mp hi), anyM_keys, pure_bind]
        by_cases hin : keyAt ks K.count i ∈ ss
        · simp [hin, dedupStep]
        · simp [hin, dedupStep]), pure_bind]
    have hkeys : (List.range (ks.length * K.count)).foldl (fun ss i => dedupStep ss (keyAt ks K.count i)) [] = ks := by
      have := dedup_key_major ks hks K.count hm ks.length (Nat.le_refl _)
      rw [List.foldl_map, List.take_length] at this
      exact this
    rw [hkeys]
    have hks' : ks.map L.g = (List.range ks.length).map fun i => L.g (ks.getD i default) := by
      apply List.ext_getElem (by simp)
      intro i h1 h2
      simp [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem (by simpa using h1 : i < ks.length)]
    rw [hks']
    rw [mapM_map', Garo.Proofs.Lanes.mapM_eq_pure_map _
      (fun j => (K.name j, Value.vector τ ((List.range ks.length).map fun i => w i j))) _ ?cell, pure_bind]
    · simp only [wideTable, Value.vector, hks', List.length_map, List.length_range]
    case cell =>
      intro j hj
      have hj := List.mem_range.mp hj
      simp only [Function.comp_apply]
      rw [mapM_map', Garo.Proofs.Lanes.mapM_eq_pure_map _ (fun i => w i j) _ ?find, pure_bind]
      · rw [show (Value.vector τ ((List.range (ks.length * K.count)).map fun p =>
            w (p / K.count) (p % K.count))).ty = τ from rfl,
          mk'_typed_or_absent _ τ _ (fun s hs => by
            simp only [List.mem_map, List.mem_range] at hs
            obtain ⟨i, _, rfl⟩ := hs
            exact hw i j)]
        subst hK
        simp [Value.vector, ColKey.val, ColKey.name]
      case find =>
        intro i hi
        have hi := List.mem_range.mp hi
        simp only [Function.comp_apply]
        have hgi : ks.getD i default = ks[i] := by simp [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem hi]
        have hlt : i * K.count + j < ks.length * K.count := by
          calc i * K.count + j < i * K.count + K.count := by omega
            _ = (i + 1) * K.count := by rw [Nat.succ_mul]
            _ ≤ ks.length * K.count := Nat.mul_le_mul_right _ hi
        have hdiv : (i * K.count + j) / K.count = i := by
          rw [Nat.add_comm, Nat.add_mul_div_right _ _ hm, Nat.div_eq_of_lt hj, Nat.zero_add]
        have hmod : (i * K.count + j) % K.count = j := by
          rw [Nat.add_comm, Nat.add_mul_mod_self_right, Nat.mod_eq_of_lt hj]
        rw [forIn_find_one (List.range (ks.length * K.count)) List.nodup_range (i * K.count + j)
          (List.mem_range.mpr hlt)
          (fun p => decide (keyAt ks K.count p = ks.getD i default) && decide (p % K.count = j))
          (fun p => w (p / K.count) (p % K.count))
          (fun p hp => by
            have hp := List.mem_range.mp hp
            rw [hgi]
            simp only [Bool.and_eq_true, decide_eq_true_eq]
            rw [keyAt_eq_iff ks hks _ p i hm hp hi]
            constructor
            · intro ⟨h1, h2⟩; rw [← h1, ← h2]; exact (Nat.div_add_mod' p _).symm
            · intro hpe; subst hpe; exact ⟨hdiv, hmod⟩)
          _ (fun p hp => by
            have hp := List.mem_range.mp hp
            simp only [hrowAt p hp, hcolAt p hp, hvalAt p hp, keysEqual_lane,
              keysEqual_colkey K (p % K.count) j (Nat.mod_lt _ hm) hj, pure_bind]
            cases (decide (keyAt ks K.count p = ks.getD i default) && decide (p % K.count = j)) <;> rfl)
          (fun p hp hPf v => by
            have hp := List.mem_range.mp hp
            have hPf' : (decide (keyAt ks K.count p = ks.getD i default) && decide (p % K.count = j)) = false := hPf
            simp only [hrowAt p hp, hcolAt p hp, keysEqual_lane,
              keysEqual_colkey K (p % K.count) j (Nat.mod_lt _ hm) hj, pure_bind, hPf', Bool.false_eq_true,
              ↓reduceIte]), pure_bind]
        simp only [Option.getD_some, hdiv, hmod]

theorem flatMap_range_mul {β : Type} (n m : Nat) (hm : 0 < m) (f : Nat → Nat → β) :
    (List.range n).flatMap (fun i => (List.range m).map (f i)) = (List.range (n * m)).map (fun p => f (p / m) (p % m)) := by
  induction n with
  | zero => simp
  | succ n ih =>
    rw [List.range_succ, List.flatMap_append, ih, show (n + 1) * m = n * m + m by rw [Nat.succ_mul],
      List.range_add, List.map_append, List.map_map]
    simp only [List.flatMap_cons, List.flatMap_nil, List.append_nil]
    congr 1
    apply List.map_congr_left
    intro q hq
    have hq := List.mem_range.mp hq
    simp only [Function.comp_apply]
    rw [Nat.add_comm, Nat.add_mul_div_right _ _ hm, Nat.div_eq_of_lt hq, Nat.zero_add, Nat.add_mul_mod_self_right,
      Nat.mod_eq_of_lt hq]

theorem foldlM_keep {β σ : Type} (f : σ → β → R σ) (l : List β) (s : σ) (h : ∀ x ∈ l, f s x = pure s) :
    l.foldlM f s = pure s := by
  induction l with
  | nil => rfl
  | cons x l ih =>
    rw [List.foldlM_cons, h x List.mem_cons_self, pure_bind]
    exact ih (fun y hy => h y (List.mem_cons_of_mem _ hy))

open Garo.Proofs.Fusion in
/-- k columns of one type, n rows each, read as the n × k matrix. -/
theorem tableMatrix_cols (nm : Nat → String) (τ : ElemTy) (n m : Nat) (hm : 0 < m) (x : Nat → Nat → Scalar)
    (hx : ∀ i j, x i j = .absent ∨ (x i j).ty? = some τ) (what : String) :
    tableMatrix { cols := (List.range m).map fun j => (nm j, Value.vector τ ((List.range n).map fun i => x i j)) } what
      = pure { shape := [n, m], ty := τ, elems := (List.range n).flatMap fun i => (List.range m).map fun j => x i j } := by
  unfold tableMatrix
  rw [forIn_yield_ok _ _ (fun col hcol => by
    simp only [List.mem_map, List.mem_range] at hcol
    obtain ⟨j, _, rfl⟩ := hcol
    simp [Value.vector, Value.rank]), pure_bind]
  obtain ⟨m', rfl⟩ : ∃ m', m = m' + 1 := ⟨m - 1, by omega⟩
  rw [List.range_succ_eq_map]
  simp only [List.map_cons, List.map_map]
  rw [show (Value.vector τ ((List.range n).map fun i => x i 0)).ty = τ from rfl]
  rw [foldlM_keep _ _ τ (fun d hd => by
    simp only [List.mem_map, List.mem_range, Function.comp_apply] at hd
    obtain ⟨j, _, rfl⟩ := hd
    simp only [Value.vector, unifyTy_self]
    rfl), pure_bind]
  have hT : ∀ j, Typed [n] τ (Value.vector τ ((List.range n).map fun i => x i j)) := fun j =>
    { shape := by simp [Value.vector]
      ty := rfl
      len := by simp [Value.vector, prodNat]
      elems := fun s hs => by
        simp only [Value.vector, List.mem_map, List.mem_range] at hs
        obtain ⟨i, _, rfl⟩ := hs
        exact hx i j }
  have hce := fun j => coerceTo_elems (hT j) τ (Or.inl rfl)
  simp only [Value.vector, List.length_map, List.length_range] at hce
  simp only [Table.rows, List.head?_cons, Option.map_some, Option.getD_some, Value.vector, List.length_map,
    List.length_range, List.headD_cons, List.length_cons]
  congr 2
  apply flatMap_congr_mem
  intro i hi
  have hi := List.mem_range.mp hi
  simp [List.getD_eq_getElem?_getD, hce, hi]

/-- The long table unpivot gives: the column key as its Sym names. -/
def longSym [DecidableEq α] [Inhabited α] (L : KeyLane α) (K : ColKey) (τ : ElemTy) (r c v : String) (ks : List α) (w : Nat → Nat → Scalar) : Table :=
  { cols := [(r, Value.vector L.ty ((List.range (ks.length * K.count)).map fun p => L.g (keyAt ks K.count p))),
             (c, Value.vector .sym ((List.range (ks.length * K.count)).map fun p => .sym (K.name (p % K.count)))),
             (v, Value.vector τ ((List.range (ks.length * K.count)).map fun p => w (p / K.count) (p % K.count)))] }

theorem unpivot_wide [DecidableEq α] [Inhabited α] (L : KeyLane α) (K : ColKey) (τ : ElemTy) (r c v : String) (ks : List α) (w : Nat → Nat → Scalar)
    (hrc : r ≠ c) (hrv : r ≠ v) (hcv : c ≠ v) (hname : ∀ j < K.count, K.name j ≠ r)
    (hnc : ∀ j < K.count, K.name j ≠ c) (hnv : ∀ j < K.count, K.name j ≠ v)
    (hm : 0 < K.count) (hw : ∀ i j, w i j = .absent ∨ (w i j).ty? = some τ) :
    unpivot (Value.vector .sym [.sym r, .sym c, .sym v]) (.table (wideTable L K τ r ks w)) = pure (longSym L K τ r c v ks w) := by
  unfold unpivot
  simp only [Value.vector, List.mapM_cons, List.mapM_nil, pure_bind]
  have hdist : ([r, c, v].eraseDups.length == [r, c, v].length) = true := by
    have bcr : (c == r) = false := by simpa using Ne.symm hrc
    have bvr : (v == r) = false := by simpa using Ne.symm hrv
    have bvc : (v == c) = false := by simpa using Ne.symm hcv
    simp [List.eraseDups, List.eraseDupsBy, List.eraseDupsBy.loop, bcr, bvr, bvc]
  simp only [hdist, ↓reduceIte]
  have hwr : columnNamed (wideTable L K τ r ks w) r = pure (Value.vector L.ty (ks.map L.g)) := by
    simp [columnNamed, wideTable]
  have hothers : (wideTable L K τ r ks w).cols.filter (fun x => x.fst != r)
      = (List.range K.count).map fun j => (K.name j, Value.vector τ ((List.range ks.length).map fun i => w i j)) := by
    simp only [wideTable, List.filter_cons, bne_self_eq_false, Bool.false_eq_true, ↓reduceIte, List.filter_map]
    rw [List.filter_eq_self.mpr]
    intro j hj
    have hj := List.mem_range.mp hj
    simpa [Function.comp_apply] using hname j hj
  have hany : (((List.range K.count).map fun j =>
      (K.name j, Value.vector τ ((List.range ks.length).map fun i => w i j))).any
        fun x => x.fst == c || x.fst == v) = false := by
    rw [List.any_eq_false]
    intro x hx
    simp only [List.mem_map, List.mem_range] at hx
    obtain ⟨j, hj, rfl⟩ := hx
    simp only [Bool.or_eq_true, beq_iff_eq, not_or]
    exact ⟨hnc j hj, hnv j hj⟩
  have hrowsW : (wideTable L K τ r ks w).rows = ks.length := by
    simp [wideTable, Table.rows, Value.vector]
  rw [hwr, pure_bind, hothers]
  simp only [hany, Bool.false_eq_true, ↓reduceIte]
  rw [tableMatrix_cols _ τ ks.length K.count hm w hw, pure_bind, hrowsW]
  simp only [List.length_map, List.length_range, List.map_map]
  have hitem : ∀ i ∈ List.range ks.length,
      (List.replicate K.count ((Value.vector L.ty (ks.map L.g)).item i).elems).flatten
        = (List.range K.count).map fun _ => L.g (ks.getD i default) := by
    intro i hi
    have hi := List.mem_range.mp hi
    have h1 : ((Value.vector L.ty (ks.map L.g)).item i).elems = [L.g (ks.getD i default)] := by
      simp only [Value.item, Value.vector, List.drop_one, List.tail_cons, prodNat]
      rw [List.drop_eq_getElem_cons (by simpa using hi)]
      simp [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem hi]
    rw [h1]
    apply List.ext_getElem (by simp)
    intro q h2 h3
    simp
  have hcn : ∀ i ∈ List.range ks.length,
      List.map ((fun x => Scalar.sym x.fst) ∘ fun j =>
          (K.name j, Value.vector τ (List.map (fun i => w i j) (List.range ks.length))))
        (List.range K.count) = (List.range K.count).map fun j => Scalar.sym (K.name j) := by
    intro _ _; rfl
  rw [flatMap_congr_mem _ _ _ hitem, flatMap_congr_mem _ _ _ hcn]
  rw [flatMap_range_mul _ _ hm (fun i _ => L.g (ks.getD i default)),
    flatMap_range_mul _ _ hm (fun _ j => Scalar.sym (K.name j)),
    flatMap_range_mul _ _ hm w]
  simp [longSym, Value.vector, keyAt]

theorem unpivot_pivot [DecidableEq α] [Inhabited α] (L : KeyLane α) (K : ColKey) (τ : ElemTy) (r c v : String) (ks : List α) (w : Nat → Nat → Scalar)
    (hrc : r ≠ c) (hrv : r ≠ v) (hcv : c ≠ v) (hname : ∀ j < K.count, K.name j ≠ r)
    (hnc : ∀ j < K.count, K.name j ≠ c) (hnv : ∀ j < K.count, K.name j ≠ v)
    (hm : 0 < K.count) (hks : ks.Nodup) (hw : ∀ i j, w i j = .absent ∨ (w i j).ty? = some τ) :
    (pivotTable (Value.vector .sym [.sym r, .sym c, .sym v]) (longTable L K τ r c v ks w) none >>= fun t =>
      unpivot (Value.vector .sym [.sym r, .sym c, .sym v]) (.table t)) = pure (longSym L K τ r c v ks w) := by
  rw [pivot_long L K τ r c v ks w hrc hrv hcv hname hm hks hw, pure_bind,
    unpivot_wide L K τ r c v ks w hrc hrv hcv hname hnc hnv hm hw]

theorem pivot_unpivot_sym [DecidableEq α] [Inhabited α] (L : KeyLane α) (K : ColKey) (τ : ElemTy) (r c v : String) (ks : List α) (w : Nat → Nat → Scalar)
    (hrc : r ≠ c) (hrv : r ≠ v) (hcv : c ≠ v) :
    ∃ msg, pivotTable (Value.vector .sym [.sym r, .sym c, .sym v]) (longSym L K τ r c v ks w) none
      = .error { kind := .typeErr, msg } := by
  have bcr : (c == r) = false := by simpa using Ne.symm hrc
  have bvr : (v == r) = false := by simpa using Ne.symm hrv
  have bvc : (v == c) = false := by simpa using Ne.symm hcv
  unfold pivotTable
  have h3 : threeNames "a pivot" (Value.vector .sym [.sym r, .sym c, .sym v]) = pure (r, c, v) := rfl
  rw [h3, pure_bind]
  simp only [columnNamed, longSym, List.lookup_cons, bcr, bvr, bvc, beq_self_eq_true, pure_bind]
  rw [forIn_yield_ok _ _ (fun x hx => by
    simp only [List.mem_cons, List.mem_nil_iff, or_false] at hx
    rcases hx with rfl | rfl | rfl <;> rfl), pure_bind]
  exact ⟨_, rfl⟩

end Garo.Proofs.Reshape
