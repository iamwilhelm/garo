import Garo.Schema

/-
The static types of the syllables (spec §5.10–§5.12, §3.3, §18): what each
minted cell gives from the types of its inputs and the values of its
parameters, never from the data.

NOTE: this is the type rule the spec writes down, in executable form, so it
can be checked. `garo types` runs every minted cell on arrays and tables of
every element type, rank and absence, and compares the rule with what
evaluation returns (the type sweep): the same kind, rank and element type,
no absent cell where the rule says present, a runtime type error exactly
where the rule rejects, and a failure on data only where the rule says the
cell may fail (`!err`, §5.9). `garo signatures` prints the §18 index from
the same rule, by probing it, so the index cannot drift from what is
checked.

A type here keeps an array's rank, never its lengths: lengths are data
(D64). An element type of `none` is a value with nothing present yet, `[]`
or `[`none]`, which takes any element type.
-/
namespace Garo.Types

open Core

structure ATy where
  rank : Nat
  elem : Option ElemTy
  absent : Bool
  deriving BEq, Repr, Inhabited

inductive STy where
  | arr (a : ATy)
  | tab (s : Schema.S)
  /-- A table (or, with `record`, a record) whose columns are given as cell
  types: a column of rank-r cells, a field of a rank-r value. -/
  | cols (record : Bool) (cs : List (String × ATy))
  | partition (key : Option ElemTy)
  | groups (key : Option ElemTy) (inner : STy)

/-- What the rule says of an application. -/
inductive Verdict where
  /-- Well typed: the result's type, and whether it may fail on data. -/
  | ok (ty : STy) (err : Bool)
  /-- A static type error. -/
  | reject (why : String)
  /-- No rule: the result depends on a function operand's type. -/
  | unknown

/-- How the cell's function operand is known. -/
inductive Operand where
  | none
  | prim (p : Prim)
  | fn
  deriving BEq

def arr (rank : Nat) (elem : Option ElemTy) (absent : Bool) : STy := .arr { rank, elem, absent }

/-! ### Element types -/

def isNum : ElemTy → Bool
  | .int | .float => true
  | _ => false

def isOrd : ElemTy → Bool
  | .result => false
  | _ => true

/-- A primitive's result type on two element types (Num.scalarBinop's rules),
`none` for a type error. An unknown side takes the other's type. -/
def binTy (p : Prim) (a b : Option ElemTy) : Option (Option ElemTy) :=
  match a, b with
  | none, none => some (if p.isComparison then some .bool else none)
  -- A side with no type yet takes the other's (D108), so the primitive must
  -- apply to that type on both sides: `+` on two Syms is an error.
  | none, some t | some t, none => (p.typeOn t t).map some
  | some x, some y => (p.typeOn x y).map some

/-- What an aggregation gives an element type (§5.4, §5.5), `none` for a type
error. -/
def aggTy (agg : Agg) (t : Option ElemTy) : Option (Option ElemTy) :=
  match agg, t with
  | .count, _ => some (some .int)
  -- Nothing present yet: the sum and product of nothing are their identities,
  -- 0 and 1, which are Ints; a mean is a Float; max and min stay unknown.
  | .sum, none | .prod, none => some (some .int)
  | _, none => some (if agg matches .mean then some .float else none)
  | .sum, some t => if isNum t || t == .text || t == .duration then some (some t) else none
  | .prod, some t => if isNum t then some (some t) else none
  | .max, some t | .min, some t => if isOrd t then some (some t) else none
  | .mean, some t =>
    if isNum t then some (some .float) else if t == .date || t == .duration then some (some t) else none
  | .fold _, _ => none

/-- A fold by a primitive with no quality twin (`-`, `÷`, a comparison): its
type is what the primitive gives on two elements, and every later step
must give that type back, or a lane's type would depend on its length
(D76.3): `<다 [3]` would be 3, `<다 [1, 2]` true, and `<다 [1, 2, 3]` an
error. `÷다` on Ints is a Float fold. -/
def primFold (p : Prim) (e : Option ElemTy) : Option (Option ElemTy) :=
  match e with
  | none => some (if p.isComparison then some .bool else none)
  | some t => match p.typeOn t t with
    | some r => if p.typeOn r t == some r then some (some r) else none
    | none => none

/-- What a reduce, scan or window gives an element type: the aggregation's
type and whether a lane of nothing is absent, a type error, or open when
the operand is a function. -/
inductive FoldTy where
  | ty (e : Option ElemTy) (emptyAbsent : Bool)
  | bad (why : String)
  | open_

/-- Max, min and mean of nothing are absent (D45.3), and a lane's length is
data, so they may always be absent. -/
def emptyAbsent : Agg → Bool
  | .max | .min | .mean => true
  | _ => false

/-- A final's aggregation, or a primitive operand's twin (D45.2). -/
def aggOf (q : Option Quality) (op : Operand) : Option Agg :=
  match q, op with
  | some q, _ => Agg.ofQuality q
  | none, .prim .add => some .sum
  | none, .prim .mul => some .prod
  | none, .prim .max => some .max
  | none, .prim .min => some .min
  | _, _ => none

def foldTy (q : Option Quality) (op : Operand) (e : Option ElemTy) : FoldTy :=
  match aggOf q op, op with
  | some agg, _ => match aggTy agg e with
    | some r => .ty r (emptyAbsent agg)
    | none => .bad s!"this aggregation does not apply to {(e.map ElemTy.name).getD "?"} (§5.4)"
  | none, .prim p => match primFold p e with
    | some r => .ty r true
    | none => .bad s!"a fold's operand gives back its own type on every step; {p.symbol} on {(e.map ElemTy.name).getD "?"} does not (D76.3)"
  | none, _ => .open_

/-- Whether a primitive can fail on data (§5.11 point 7): division fails on
zero, and Float arithmetic has no result for ∞ − ∞ or 0 × ∞ (Garo has no NaN,
D45.8). Int arithmetic is exact and never fails. -/
def primMayFail (p : Prim) (x y : Option ElemTy) : Bool :=
  match p with
  | .div => true
  | .add | .sub | .mul => x == some .float || y == some .float
  | _ => false

/-- Whether a fold can fail on data: a Float sum, product or mean (∞ − ∞, 0 ×
∞), and a fold by a primitive that can. -/
def foldMayFail (q : Option Quality) (op : Operand) (e : Option ElemTy) : Bool :=
  match aggOf q op, op with
  | some .sum, _ | some .prod, _ | some .mean, _ => e == some .float
  | some _, _ => false
  | none, .prim p => primMayFail p e e
  | none, _ => false

/-- A verdict that may also fail on data. -/
def withErr (b : Bool) : Verdict → Verdict
  | .ok t e => .ok t (e || b)
  | v => v

def mapPrim : Quality → Option Prim
  | .greater => some .max
  | .lesser => some .min
  | .additive => some .add
  | .multiplicative => some .mul
  | _ => none

def flipOk : ElemTy → Bool
  | .int | .float | .bool | .duration => true
  | _ => false

def unknownOr (t : Option ElemTy) (ok : ElemTy → Bool) : Bool := (t.map ok).getD true

/-! ### Reading a value's type -/

def ofValue (v : Value) : ATy :=
  { rank := v.rank, elem := if v.typed then some v.ty else none, absent := v.elems.any Scalar.isAbsent }

def ofDatum : Datum → Option STy
  | .arr v => some (.arr (ofValue v))
  | .table t => (Schema.ofDatum (.table t)).map STy.tab
  | .record fs => (Schema.ofDatum (.record fs)).map STy.tab
  | .partition p => some (.partition (some p.keys.ty))
  | .groups p col => some (.groups (some p.keys.ty) (.arr (ofValue col)))
  | .rowGroups p t => ((Schema.ofDatum (.table t)).map STy.tab).map (.groups (some p.keys.ty))

def toSchema : STy → Option Schema.S
  | .tab s => some s
  | .arr a => if a.rank == 1 then some (.column { name := "", ty := a.elem.getD .int, cell := [], absent := a.absent }) else none
  | _ => none

/-! ### The rule -/

def ok (ty : STy) (err : Bool := false) : Verdict := .ok ty err

def needAxis (a : ATy) (k : ATy → Verdict) : Verdict :=
  if a.rank == 0 then .reject "a scalar has no axis (§5.2)" else k a

def paramRank (ps : List Value) : Nat := (ps.head?.map (·.rank)).getD 0

def paramInt (ps : List Value) : Option Int :=
  match ps.head? with
  | some v => match v.first with
    | .int i => if v.isScalar then some i else none
    | _ => none
  | none => none

def intsOf (v : Value) : Option (List Int) := v.elems.mapM fun | .int i => some i | _ => none

/-- A count or a size: Ints, at least `lo`; one, or a vector when `dims`. -/
def countOk (v : Value) (lo : Int) (dims : Bool) : Bool :=
  (v.isScalar || (dims && v.rank == 1)) && (match intsOf v with
    | some is => is.all (· ≥ lo)
    | none => false)

/-- What a cell's value parameter must be (§3.3), checked from its value: a
parameter is program text, so a wrong one is a static error (D64.1). A
parameter computed from data is checked when it is computed. -/
def paramProblem (c : Coord) (ps : List Value) : Option String :=
  match ps.head? with
  | none => none
  | some p =>
    let need (ok : Bool) (what : String) : Option String := if ok then none else some what
    let syms := p.elems.all fun | .sym _ => true | _ => false
    match c.family, c.vowel, c.quality with
    | .select, .keyed, _ => none
    | .select, _, some .cardinality => need (countOk p 0 false) "a count is an Int ≥ 0"
    | .select, _, some _ => need p.isScalar "this criterion takes one value"
    | .shape, .keyed, _ => need syms "column names are Syms"
    | .shape, _, some .balanced => need (countOk p 0 true) "dimensions are Ints ≥ 0"
    | .shape, _, some _ => need (countOk p 0 false) "a length is an Int ≥ 0"
    | .local_, _, _ => need (countOk p 1 false) "a window size is an Int ≥ 1"
    | .map, _, some .cardinality => need (countOk p 0 false) "a count is an Int ≥ 0"
    | .map, _, some .absence => need (p.isScalar && p.hasPresent) "깊 takes one present value"
    | .ref, .keyed, _ => none
    | .ref, v, _ =>
      let ints := p.elems.all fun | .int _ | .absent => true | _ => false
      need (ints || (syms && v == .trailing)) (if v == .trailing then "positions are Ints, or column names" else "positions are Ints")
    | .group, .leading, some .cardinality | .group, .leading, some .balanced => need (countOk p 1 false) "a group count is an Int ≥ 1"
    | .group, .leading, some .additive => need (p.isScalar && p.hasPresent && isNum p.ty) "a session limit is a number"
    | .order, .elem, _ =>
      let asc := (List.range (p.elems.length - 1)).all fun i =>
        match scalarBinop .le (p.elems.getD i .absent) (p.elems.getD (i + 1) .absent) with
        | .ok (.bool b) => b
        | _ => false
      need (p.rank == 1 && asc) "boundaries are a vector, ascending (D56.7)"
    | .group, .leading, some .index => need (p.rank == 1) "첮's key is a vector, one key per row"
    | .generate, _, some .cardinality => need (countOk p 0 false) "the identity's size is an Int ≥ 0"
    | .generate, _, some .multiplicative => need (p.rank == 1 && p.elems.length == 2 && (p.elems.getD 1 .absent) matches .int _) "틀 takes (ratio, count)"
    | .generate, _, _ => need (countOk p 0 true) "dimensions are Ints ≥ 0"
    | _, _, _ => none

/-- What a cell's function operand must be, where its form alone says (D20):
a criterion, a map's function and a fold's function take one argument, or a
comparison returns a Bool. A primitive is dyadic, so `+니` is a type error.
These are static: an evaluation that never applies the operand (no units,
one element to sort) cannot see them. -/
def operandProblem (c : Coord) (op : Operand) : Option String :=
  match op with
  | .prim p =>
    match c.family, c.vowel, c.quality with
    | .select, _, none => some "a primitive is dyadic, and a criterion takes one argument (§4)"
    | .map, v, none =>
      if v == .outer || v == .inner || v == .keyed then none else some "a primitive is dyadic, and a map's function takes one argument (§4)"
    | .order, _, none =>
      if p == .lt || p == .gt then none else some "a sort's operand compares: it must return a Bool (D48.4)"
    | .generate, _, none => some "a primitive is dyadic, and generate's function takes one argument (§4)"
    | _, _, _ => none
  | _ => none

/-- 구's pairs: two arrays of one rank pair element by element, and fail on
data when their lengths differ; a scalar extends over the other (§5.2); two
other ranks never pair, a rank being a type. -/
def zipTy (x y : ATy) (e : Option ElemTy) : Verdict :=
  let absent := x.absent || y.absent
  if x.rank == y.rank then ok (arr x.rank e absent) (x.rank != 0)
  else if x.rank == 0 then ok (arr y.rank e absent)
  else if y.rank == 0 then ok (arr x.rank e absent)
  else .reject "구 pairs arrays of one rank, or a scalar with any (§5.2)"

/-- Arrays: the rule per family (§3.3). Tables go to the schema rule. -/
def arrayRule (c : Coord) (op : Operand) (ps : List Value) (ins : List ATy) : Verdict :=
  let p := ps.head?
  let pTy := p.bind fun v => if v.typed then some v.ty else none
  let pAbs := (p.map fun v => v.elems.any Scalar.isAbsent).getD false
  match c.family, c.vowel, c.quality, ins with
  -- Map (ㄱ): a unit's result takes the unit's place (§5.11).
  | .map, v, some q, [x] =>
    let lanes := v == .trailing || v == .leading
    if lanes && x.rank == 0 then .reject "a scalar has no axis (§5.2)" else
    match q, mapPrim q with
    | _, some prim => withErr (primMayFail prim x.elem pTy) <|
      match binTy prim x.elem pTy with
      | none => .reject "no implicit conversion (D45)"
      | some e =>
        let pr := paramRank ps
        match v with
        | .elem => ok (arr (x.rank + pr) e (x.absent || pAbs))
        | .whole =>
          -- The whole array meets the parameter: a scalar side extends
          -- (§5.2), and other ranks never meet, a rank being a type.
          if pr == 0 then ok (arr x.rank e (x.absent || pAbs))
          else if x.rank == 0 then ok (arr pr e (x.absent || pAbs))
          else if x.rank != pr then .reject "only a scalar extends implicitly; align other ranks with lift (ㅂ, §3.1)"
          else ok (arr x.rank e (x.absent || pAbs)) true
        | _ =>
          -- Each lane is a vector: the parameter is a scalar or one vector.
          if pr == 0 then ok (arr x.rank e (x.absent || pAbs))
          else if pr > 1 then .reject "each lane is a vector, so the parameter is a scalar or one vector (§5.2)"
          else ok (arr x.rank e (x.absent || pAbs)) true
    | .cardinality, _ => match paramInt ps with
      | some n => if n < 0 then .reject "a negative count" else ok (arr (x.rank + 1) x.elem x.absent)
      | none => .reject "김 takes an Int count"
    | .flip, _ => if unknownOr x.elem flipOk then ok (.arr x) else .reject "no flip for this type (§5.3)"
    | .balanced, _ => if unknownOr x.elem isNum then ok (arr x.rank (some .float) x.absent) true else .reject "normalize needs numbers"
    | .index, _ => ok (arr x.rank (some .int) false)
    | .absence, _ =>
      if !(p.map Value.isScalar).getD false || pAbs then .reject "깊 takes one present value" else
      match x.elem, pTy with
      | none, t => ok (arr x.rank t false)
      | some t, some u => match unifyTy t u with
        | .ok w => ok (arr x.rank (some w) false)
        | .error _ => .reject "깊's value and the array share no type"
      | some t, none => ok (arr x.rank (some t) false)
    | _, _ => .unknown
  | .map, .outer, some q, [x, y] => match (mapPrim q).bind fun prim => binTy prim x.elem y.elem with
    | some e => ok (arr (x.rank + y.rank) e (x.absent || y.absent)) ((mapPrim q).any fun prim => primMayFail prim x.elem y.elem)
    | none => .reject "no implicit conversion (D45)"
  | .map, .inner, some q, [x, y] => match (mapPrim q).bind fun prim => binTy prim x.elem y.elem with
    | some e => withErr ((mapPrim q).any fun prim => primMayFail prim x.elem y.elem) (zipTy x y e)
    | none => .reject "no implicit conversion (D45)"
  -- A primitive operand on the pair maps and on dispatch is applied as the
  -- pointwise finals are (D45.2): `+고` is 곧, and `+개 k d` adds each
  -- group's key to its rows.
  | .map, .outer, none, [x, y] => match op with
    | .prim prim => match binTy prim x.elem y.elem with
      | some e => ok (arr (x.rank + y.rank) e (x.absent || y.absent)) (primMayFail prim x.elem y.elem)
      | none => .reject "no implicit conversion (D45)"
    | _ => .unknown
  | .map, .inner, none, [x, y] => match op with
    | .prim prim => match binTy prim x.elem y.elem with
      | some e => withErr (primMayFail prim x.elem y.elem) (zipTy x y e)
      | none => .reject "no implicit conversion (D45)"
    | _ => if x.rank != y.rank && x.rank != 0 && y.rank != 0 then .reject "구 pairs arrays of one rank, or a scalar with any (§5.2)" else .unknown
  | .map, .keyed, none, [k, d] =>
    if k.rank != 1 || d.rank == 0 then .reject "one key per row" else
    if k.absent then .reject "an absent grouping key (D56)" else
    match op with
    | .prim prim =>
      match binTy prim k.elem d.elem with
      | some e => ok (arr d.rank e d.absent) true
      | none => .reject "no implicit conversion (D45)"
    | _ => .unknown
  -- F of each lane needs an axis, whatever F is.
  | .map, v, none, [x] =>
    if (v == .trailing || v == .leading) && x.rank == 0 then .reject "a scalar has no axis (§5.2)" else .unknown
  -- Select (ㄴ): the kept units keep their type.
  | .select, _, none, _ =>
    if op matches .prim _ then .reject "a primitive is dyadic, and a criterion takes one argument (§4)"
    else match c.vowel, ins with
      | .elem, [x] => if x.rank != 1 then .reject "select with ㅣ keeps the elements of a vector (D47.6)" else if x.absent then .unknown else ok (.arr x)
      | .trailing, [x] | .leading, [x] => if x.rank != 2 then .reject "select with ㅏ or ㅓ keeps rows or columns of a matrix (D47.6)" else ok (.arr x)
      | .keyed, [k, d] => if k.rank != 1 || d.rank == 0 then .reject "one key per row" else ok (.arr d) true
      | .grouped, _ => .reject "a grouped form takes value groups, col[p] (§6.7)"
      | _, _ => .unknown
  | .select, .elem, q, [x] =>
    if x.rank != 1 then .reject "select with ㅣ keeps the elements of a vector (D47.6)" else
    -- A criterion over values that may be absent may be absent, which is an
    -- error, not a silent drop (D47.5): skip (닢) or fill (깊) first.
    let absentCrit : Verdict := .reject "the criterion may be absent: skip absent elements (닢) or fill them (깊) first (D47.5)"
    let x := if pAbs && q != some .cardinality && q != some .absence && q != some .index then { x with absent := true } else x
    match q with
    | none => if x.absent then .unknown else ok (.arr x)
    | some .greater | some .lesser =>
      if x.absent then absentCrit
      else match binTy .gt x.elem pTy with
        | some _ => ok (.arr x)
        | none => .reject "no implicit conversion (D45)"
    | some .additive | some .multiplicative =>
      if x.absent then absentCrit
      else if !unknownOr x.elem (fun t => if q == some .additive then (aggTy .sum (some t)).isSome else isNum t) then .reject "a running total needs Add or numbers"
      else match binTy .lt x.elem pTy with
        | some _ => ok (.arr x) (x.elem == some .float)
        | none => .reject "no implicit conversion (D45)"
    | some .cardinality => ok (.arr x)
    | some .balanced =>
      if x.absent then absentCrit else
      if !unknownOr pTy isNum then .reject "닝's width is a number of σ" else
      if unknownOr x.elem isNum then ok (.arr x) true else .reject "σ needs numbers"
    | some .index => if x.absent then absentCrit else if unknownOr x.elem (· == .bool) then ok (arr 1 (some .int) false) else .reject "닞 takes Bools"
    | some .absence => ok (.arr { x with absent := false })
    | some _ => .unknown
  | .select, .trailing, q, [x] | .select, .leading, q, [x] =>
    if x.rank != 2 then .reject "select with ㅏ or ㅓ keeps rows or columns of a matrix (D47.6)" else
    match q with
    | some .absence => ok (.arr { x with absent := false })
    | _ => ok (.arr x)
  | .select, .keyed, some .cardinality, [k, d] =>
    if k.rank != 1 || d.rank == 0 then .reject "one key per row"
    else if k.absent || pAbs then .reject "an absent key in a membership test (D47.5)"
    else match k.elem, pTy with
      | some a, some b => if (unifyTy a b).toOption.isSome then ok (.arr d) true else .reject "no implicit conversion (D45)"
      | _, _ => ok (.arr d) true
  -- A grouped (ㅔ) form takes value groups; an array is not one.
  | _, .grouped, _, [_] => .reject "a grouped form takes value groups, col[p] (§6.7)"
  -- Reduce (ㄷ): the vowel's axis collapses; ㅡ collapses them all.
  | .reduce, v, q, [x] =>
    if v == .elem || v == .outer then .unknown else
    if x.rank == 0 then .reject "a scalar has no axis (§5.2)" else
    match foldTy q op x.elem with
    | .open_ => .unknown
    | f =>
      match f with
      | .bad why => .reject why
      | .open_ => .unknown
      | .ty e empty => ok (arr (if v == .whole then 0 else x.rank - 1) e (x.absent || empty)) (foldMayFail q op x.elem)
  | .reduce, .inner, _, [x, y] =>
    if x.rank == 0 || y.rank == 0 then .reject "an inner product needs axes" else
    match binTy .mul x.elem y.elem with
    | some e => if unknownOr e isNum then ok (arr (x.rank - 1 + (y.rank - 1)) e (x.absent || y.absent)) true else .reject "an inner product needs numbers"
    | none => .reject "an inner product needs numbers"
  -- Scan (ㄹ) and local (ㅎ): same shape, running or windowed values.
  | .scan, _, q, [x] | .local_, _, q, [x] =>
    if x.rank == 0 then .reject "a scalar has no axis (§5.2)" else
    match foldTy q op x.elem with
    | .open_ => .unknown
    | f =>
      match f with
      | .bad why => .reject why
      | .open_ => .unknown
      | .ty e _ =>
        let window := c.family == .local_
        let badWindow := window && (match paramInt ps with | some w => w < 1 | none => true)
        if badWindow then .reject "a window size is a positive Int"
        else ok (arr x.rank e (x.absent || window)) (foldMayFail q op x.elem)
  -- Order (ㅅ): units rearranged, or their positions.
  | .order, .elem, _, [x] =>
    match p with
    | none => .reject "싲 takes boundaries"
    | some _ =>
      match binTy .lt x.elem pTy with
      | some _ => ok (arr x.rank (some .int) x.absent) true
      | none => .reject "no implicit conversion (D45)"
  | .order, .keyed, q, [k, d] =>
    if k.rank != 1 || d.rank == 0 then .reject "one key per item" else
    if k.absent then .reject "an absent key has no place in an order" else
    match q, op with
    | none, .prim p => if p == .lt || p == .gt then ok (.arr d) true else .reject "a sort's operand compares: it must return a Bool (D48.4)"
    | none, _ => .unknown
    | some _, _ => if unknownOr k.elem isOrd then ok (.arr d) true else .reject "the keys need an order"
  | .order, _, q, [x] =>
    if x.rank == 0 then .reject "a scalar has no axis (§5.2)" else
    match q with
    | some .flip => ok (.arr x)
    | some .index => if x.absent then .reject "an absent element has no place in an order" else ok (arr x.rank (some .int) false)
    -- A comparison operand must give a Bool: < and > do, + and ⌈ do not (D48.4).
    | none => match op with
      | .prim p => if p == .lt || p == .gt then (if x.absent then .reject "an absent element has no place in an order" else ok (.arr x))
        else .reject "a sort's operand compares: it must return a Bool (D48.4)"
      | _ => if x.absent then .reject "an absent element has no place in an order" else .unknown
    | some _ => if x.absent then .reject "an absent element has no place in an order"
      else if unknownOr x.elem isOrd then ok (.arr x) else .reject "no order for this type"
  -- Shape (ㅁ): extents and axes; elements never change. 맷 on an array is
  -- its long form: one Int column per axis, then the values (D65.2).
  | .shape, .keyed, some .flip, [x] =>
    let names := (p.map fun v => v.elems.filterMap fun | .sym s => some s | _ => none).getD []
    if names.length != x.rank + 1 || names.eraseDups.length != names.length then .reject "an array of rank r takes r + 1 distinct names (D65.2)" else
    ok (.tab (.table ((List.range (x.rank + 1)).map fun i =>
      ({ name := names.getD i "", ty := if i < x.rank then .int else x.elem.getD .int, cell := [], absent := i == x.rank && x.absent } : Schema.Col)))) false
  | .shape, .keyed, _, [_] => .unknown
  | .shape, v, some q, [x] =>
    if x.rank == 0 then .reject "a scalar has no axis (§5.2)" else
    let two := v != .whole
    -- On ㅡ, pad, trim and tile work on the flat run, a vector.
    let run (a : ATy) : ATy := if two then a else { a with rank := 1 }
    match q with
    | .greater => ok (.arr (run { x with absent := true })) true
    | .lesser => ok (.arr (run x)) true
    | .cardinality => ok (.arr (run x))
    | .additive => if two && x.rank < 2 then .reject "a merge needs two axes" else ok (arr (if two then x.rank - 1 else 1) x.elem x.absent)
    | .flip => if two && x.rank < 2 then .reject "a transpose needs two axes" else ok (.arr x)
    | .balanced =>
      let m := paramRank ps
      let dims := (p.map fun v => v.elems.length).getD 0
      let d := if m == 0 then 1 else dims
      ok (arr (if two then x.rank - 1 + d else d) x.elem x.absent) true
    | _ => .unknown
  -- Lift (ㅂ): two arrays aligned along an axis, then combined by a primitive.
  | .lift, v, some q, [x, y] =>
    if v == .keyed then .unknown else
    if q == .balanced && !(unknownOr x.elem isNum && unknownOr y.elem isNum) then .reject "interpolation needs numbers" else
    withErr (match op with | .prim prim => primMayFail prim x.elem y.elem | _ => false) <|
    match op with
    | .prim prim => match binTy prim x.elem y.elem with
      | none => .reject "no implicit conversion (D45)"
      | some e =>
        let r := max x.rank y.rank
        match q with
        | .greater => ok (arr r e true)
        | .lesser => ok (arr r e (x.absent || y.absent))
        | .additive | .cardinality => ok (arr r e (x.absent || y.absent)) true
        | .balanced =>
          if !(unknownOr x.elem isNum && unknownOr y.elem isNum) then .reject "interpolation needs numbers"
          else match binTy prim (some .float) (some .float) with
            | some e => ok (arr r e (x.absent || y.absent)) true
            | none => .reject "no implicit conversion (D45)"
        | _ => .unknown
    | _ => .unknown
  -- Ref (ㅇ): a gather at positions; a position may be past the end (D50.3).
  | .ref, .keyed, _, [k, d] =>
    if k.rank != 1 || d.rank == 0 then .reject "one key per item" else
    match binTy .eq k.elem pTy with
    | some _ => ok (arr (d.rank - 1 + paramRank ps) d.elem true) true
    | none => .reject "the queries and the keys share no type (D45)"
  | .ref, v, some .cardinality, [x] =>
    if x.rank == 0 then .reject "a scalar has no axis (§5.2)" else
    if !(p.map fun q => !q.typed || q.ty == .int).getD false then .reject "positions are Ints" else
    ok (arr (if v == .whole then paramRank ps else x.rank - 1 + paramRank ps) x.elem true)
  -- Combine (ㅈ) on arrays: concatenation and the set operations.
  | .combine, .whole, some .cardinality, [x, y] | .combine, .whole, some .additive, [x, y]
  | .combine, .whole, some .lesser, [x, y] | .combine, .whole, some .flip, [x, y] =>
    if x.rank == 0 || x.rank != y.rank then .reject "items of one shape" else
    if c.quality != some .cardinality && (x.absent || y.absent) then .reject "a set operation compares rows, and an absent cell has no equality (D59)" else
    match x.elem, y.elem with
    | some a, some b => if (unifyTy a b).toOption.isSome then ok (arr x.rank ((unifyTy a b).toOption) (x.absent || y.absent)) true else .reject "no implicit conversion (D45)"
    | a, b => ok (arr x.rank (a <|> b) (x.absent || y.absent)) true
  -- Group (ㅊ): a partition; numbered modes key their groups 0, 1, … (D56).
  | .group, .elem, some .index, [x] =>
    if x.rank != 1 then .reject "groups the elements of a vector" else
    if x.absent then .reject "an absent grouping key (D56)" else ok (.partition x.elem)
  | .group, .leading, some .index, [x] =>
    if x.rank == 0 then .reject "a scalar has no rows to group" else
    match p with
    | some k => if k.elems.any Scalar.isAbsent then .reject "an absent grouping key (D56)"
      else ok (.partition (if k.typed then some k.ty else none)) true
    | none => .reject "첮 takes its key"
  -- Chunks, runs and quantile bins never fail on data; sessions sum, so on
  -- Floats they can (∞ − ∞), and 첮's key count can (§5.11's !err).
  | .group, .leading, some q, [x] =>
    if q == .cardinality then (if x.rank == 0 then .reject "a scalar has no rows to group" else ok (.partition (some .int))) else
    if x.rank != 1 then .reject "groups the elements of a vector" else
    if (q == .additive || q == .balanced) && (x.absent || !unknownOr x.elem isNum) then .reject "sessions and quantiles need present numbers"
    else ok (.partition (some .int)) (q == .additive && x.elem == some .float)
  -- Generate (ㅌ): a new array from its dimensions.
  | .generate, _, some q, [] =>
    let dims := match p with
      | some d => if d.isScalar then 1 else d.elems.length
      | none => 0
    match q with
    | .cardinality => ok (arr 2 (some .int) false)
    | .multiplicative => ok (arr 1 (some .int) false)
    | _ => ok (arr dims (some .int) false)
  | _, _, _, _ => .unknown

/-- Each column's fold over groups of rows, or the first column it does not
apply to. -/
def columnFolds (q : Option Quality) (op : Operand) (cs : List Schema.Col) : Except String (Option (List (Schema.Col × Option ElemTy × Bool))) :=
  cs.foldlM (init := some []) fun acc col =>
    match acc, foldTy q op (some col.ty) with
    | _, .bad why => .error s!"the column {col.name}: {why}"
    | none, _ | _, .open_ => .ok none
    | some xs, .ty e empty => .ok (some (xs ++ [(col, e, empty)]))

/-- A keyed or grouped reduce over groups of rows: the key, then each
column's aggregate; a count is the rows per group (D56.4). -/
def rowsReduce (q : Option Quality) (op : Operand) (kt : Option ElemTy) (cs : List Schema.Col) (err : Bool) : Verdict :=
  let keyCol : Schema.Col := { name := "key", ty := kt.getD .int, cell := [], absent := false }
  let emptyGroups := kt.any (· matches .enm _)
  if aggOf q op matches some .count then
    ok (.tab (.table [keyCol, { name := "value", ty := .int, cell := [], absent := false }])) err
  else match columnFolds q op cs with
    | .error why => .reject why
    | .ok none => .unknown
    | .ok (some cols) =>
      ok (.tab (.table (keyCol :: cols.map fun (col, e, empty) =>
        { col with ty := e.getD col.ty, absent := col.absent || (emptyGroups && empty) })))
        (err || cs.any fun col => foldMayFail q op (some col.ty))

/-- A keyed or grouped scan or window over groups of rows: the rows in
place, each column with its running or windowed type; a window's first
rows are absent (D52.2). -/
def rowsScan (c : Coord) (q : Option Quality) (op : Operand) (cs : List Schema.Col) (err : Bool) : Verdict :=
  match columnFolds q op cs with
  | .error why => .reject why
  | .ok none => .unknown
  | .ok (some cols) =>
    ok (.tab (.table (cols.map fun (col, e, _) =>
      { col with ty := e.getD col.ty, absent := col.absent || c.family == .local_ })))
      (err || cs.any fun col => foldMayFail q op (some col.ty))

/-- Keyed (ㅐ) and grouped (ㅔ) forms over arrays, and the forms that make or
take groups. -/
def groupRule (c : Coord) (op : Operand) (ps : List Value) (ins : List STy) : Option Verdict :=
  let key (k : Option ElemTy) : Schema.Col := { name := "key", ty := k.getD .int, cell := [], absent := false }
  let value (e : Option ElemTy) (absent : Bool) : Schema.Col := { name := "value", ty := e.getD .int, cell := [], absent }
  match c.family, c.vowel, c.quality, ins with
  -- Keyed reduce: one row per group, {key, value} (D56.2).
  | .reduce, .keyed, q, [.arr k, .arr d] => some <|
    if k.rank != 1 || d.rank == 0 then .reject "one key per row" else
    if k.absent then .reject "an absent grouping key (D56)" else
    match foldTy q op d.elem with
    | .open_ => .unknown
    | .bad why => .reject why
    | .ty e empty =>
        let emptyGroups := k.elem.any (· matches .enm _)
        ok (.tab (.table [key k.elem, value e (d.absent || (emptyGroups && empty))])) true
  | .reduce, .grouped, q, [.groups kt (.arr d)] => some <|
    match foldTy q op d.elem with
    | .open_ => .unknown
    | .bad why => .reject why
    | .ty e empty =>
        let emptyGroups := kt.any (· matches .enm _)
        ok (.tab (.table [key kt, value e (d.absent || (emptyGroups && empty))])) (foldMayFail q op d.elem)
  | .reduce, .grouped, some .cardinality, [.partition kt] => some (ok (.tab (.table [key kt, value (some .int) false])))
  -- Over groups of rows: the key, then each column's aggregate (D63.5).
  | .reduce, .keyed, q, [.arr k, .tab (.table cs)] => some <|
    if k.rank != 1 then .reject "one key per row" else
    if k.absent then .reject "an absent grouping key (D56)" else
    rowsReduce q op k.elem cs true
  | .reduce, .grouped, q, [.groups kt (.tab (.table cs))] => some (rowsReduce q op kt cs false)
  -- Scans and windows over groups of rows run down each column, in place.
  | .scan, .keyed, q, [.arr k, .tab (.table cs)] | .local_, .keyed, q, [.arr k, .tab (.table cs)] => some <|
    if k.rank != 1 then .reject "one key per row" else
    if k.absent then .reject "an absent grouping key (D56)" else
    rowsScan c q op cs true
  | .scan, .grouped, q, [.groups _ (.tab (.table cs))] | .local_, .grouped, q, [.groups _ (.tab (.table cs))] =>
    some (rowsScan c q op cs false)
  -- A pick within each group of rows: the key, then that row's cells.
  | .ref, .grouped, some .cardinality, [.groups kt (.tab (.table cs))] => some <|
    if paramRank ps != 0 then .reject "one row per group: several would give each group a table"
    else ok (.tab (.table ({ name := "key", ty := kt.getD .int, cell := [], absent := false } :: cs.map fun col => { col with absent := true })))
  -- Keyed and grouped scans, windows and sorts: one value per row, in place.
  | .scan, .keyed, q, [.arr k, .arr d] | .local_, .keyed, q, [.arr k, .arr d] => some <|
    if k.rank != 1 || d.rank == 0 then .reject "one key per row" else
    if k.absent then .reject "an absent grouping key (D56)" else
    match foldTy q op d.elem with
    | .open_ => .unknown
    | .bad why => .reject why
    | .ty e _ => ok (arr d.rank e (d.absent || c.family == .local_)) true
  | .scan, .grouped, q, [.groups _ (.arr d)] | .local_, .grouped, q, [.groups _ (.arr d)] => some <|
    match foldTy q op d.elem with
    | .open_ => .unknown
    | .bad why => .reject why
    | .ty e _ => ok (arr d.rank e (d.absent || c.family == .local_)) (foldMayFail q op d.elem)
  | .order, .grouped, some _, [.groups _ (.arr d)] => some <|
    if d.absent then .reject "an absent element has no place in an order" else ok (.arr d)
  -- Grouped select keeps groups; grouped pick takes one item per group.
  | .select, .grouped, none, [g@(.groups _ _)] => some (ok g)
  | .ref, .grouped, some .cardinality, [.groups kt (.arr d)] => some <|
    ok (.cols false [("key", { rank := 0, elem := kt, absent := false }), ("value", { rank := d.rank - 1 + paramRank ps, elem := d.elem, absent := true })])
  | _, _, _, _ => none

/-- The other cells with a meaning on tables: a flat position into the
table's matrix (음, one shared type), grouping the rows (첨, 첮), and the
union of two tables' columns (증). `none` for the rest. -/
def tableRule (c : Coord) (op : Operand) (ps : List Value) (ins : List STy) : Option Verdict :=
  let p := ps.head?
  -- Two tables side by side: a name on both is a type error (D57.2).
  let beside (a b : List Schema.Col) (absA absB : Bool) : Verdict :=
    match b.find? fun y => a.any (·.name == y.name) with
    | some y => .reject s!"both tables have a column named {y.name}; rename one first (D57: no silent renames)"
    | none => ok (.tab (.table (a.map (fun x => { x with absent := x.absent || absA }) ++ b.map fun y => { y with absent := y.absent || absB })))
  match c.family, c.vowel, c.quality, ins with
  -- Select on a table keeps rows (ㅏ) or columns by position or name (ㅓ):
  -- kept cells would be ragged, and columns kept by their values would
  -- make the schema depend on the data, whatever F is (D63.4, D64.2).
  | .select, .elem, _, [.tab (.table _)] =>
    some (.reject "select with ㅣ keeps cells, and a table's cells kept would be ragged (D47.6, D63.4)")
  | .select, .leading, q, [.tab (.table _)] =>
    if q == some .cardinality then none
    else some (.reject "keeping a table's columns by their values would make its schema depend on the data (D64.2)")
  -- `F매 p t`: three names of t's columns, and a column key the schema can
  -- spell (D65); F decides the values' type.
  | .shape, .keyed, none, [.tab (.table cs)] => some <|
    let names := (p.map fun v => v.elems.filterMap fun | .sym n => some n | _ => none).getD []
    match names with
    | [r, k, v] =>
      match [r, k, v].find? fun n => !cs.any (·.name == n) with
      | some n => .reject s!"the table has no column {n}"
      | none =>
        let keyTy : Option ElemTy := (cs.find? (·.name == k)).map Schema.Col.ty
        let row := (cs.find? (·.name == r)).getD default
        let val := (cs.find? (·.name == v)).getD default
        let declared : Option (List String) := match keyTy with
          | some (ElemTy.enm e) => some e.values
          | some ElemTy.bool => some ["false", "true"]
          | _ => none
        match declared with
        | none => .reject "a pivot's column key is an Enum or a Bool, so the schema is known (D65.2)"
        | some keys => match op with
          | .prim prim => match primFold prim (some val.ty) with
            | some e => ok (.tab (.table (row :: keys.map fun n => { val with name := n, ty := e.getD val.ty, absent := true }))) true
            | none => .reject s!"a fold's operand gives back its own type on every step; {prim.symbol} on {val.ty.name} does not (D76.3)"
          | _ => .unknown
    | _ => .reject "a pivot takes three column names, [`row, `column, `value], in one parameter (D65.3)"
  -- The positional zips (D57.5): 짐 equal counts, 진 A's rows, 직 B's, 징
  -- both; the side a row is missing from is absent. 좀 is every pair.
  | .combine, .elem, some q, [.tab (.table a), .tab (.table b)] => some <|
    match q with
    | .cardinality => match beside a b false false with
      | .ok ty _ => ok ty true
      | v => v
    | .lesser => beside a b false true
    | .greater => beside a b true false
    | .balanced => beside a b true true
    | _ => .reject "no zip for this final"
  | .combine, .outer, some .cardinality, [.tab (.table a), .tab (.table b)] => some (beside a b false false)
  -- A theta join's names meet before F runs (D57.2); F decides the rest.
  | .combine, .keyed, none, [.tab (.table a), .tab (.table b)] =>
    match b.find? fun y => a.any (·.name == y.name) with
    | some y => some (.reject s!"both tables have a column named {y.name}; rename one first (D57: no silent renames)")
    | none => none
  -- The keyed merges (D22): two tables {key, value}, the values paired by
  -- key with the operand; 백 makes an unmatched side absent, 뱀 is strict.
  | .lift, .keyed, some q, [.tab (.table a), .tab (.table b)] => some <|
    let kv (cs : List Schema.Col) : Option (Schema.Col × Schema.Col) :=
      match cs with
      | [x, y] => if x.name == "key" && y.name == "value" then some (x, y)
        else if y.name == "key" && x.name == "value" then some (y, x) else none
      | _ => none
    match kv a, kv b with
    | some (ka, va), some (kb, vb) =>
      if (unifyTy ka.ty kb.ty).toOption.isNone then .reject "the two keys share no type (D45)" else
      if !va.cell.isEmpty || !vb.cell.isEmpty then .reject "a keyed merge pairs one value per key" else
      match op with
      | .prim prim => match binTy prim (some va.ty) (some vb.ty) with
        | some e =>
          let value : Schema.Col := { name := "value", ty := e.getD va.ty, cell := [], absent := va.absent || vb.absent || q == .greater }
          ok (.tab (.table [{ ka with absent := false }, value])) (q == .cardinality || primMayFail prim (some va.ty) (some vb.ty))
        | none => .reject "no implicit conversion (D45)"
      | _ => .unknown
    | _, _ => .reject "a keyed merge takes tables {key, value}, as keyed aggregation gives"
  | .ref, .whole, some .cardinality, [.tab (.table cs)] => some <|
    if cs.any (!·.cell.isEmpty) then .reject "only a flat table is a matrix (§2.2.2)" else
    match Schema.sharedTy cs with
    | some ty => ok (arr (paramRank ps) (some ty) true)
    | none => .reject "a flat position needs the columns to share one type (D63.1)"
  | .group, .leading, some .cardinality, [.tab (.table _)] => some (ok (.partition (some .int)))
  | .group, .leading, some .index, [.tab (.table _)] => some <|
    match p with
    | some k => if k.elems.any Scalar.isAbsent then .reject "an absent grouping key (D56)"
      else ok (.partition (if k.typed then some k.ty else none)) true
    | none => .reject "첮 takes its key"
  | .group, _, _, [.tab (.table _)] => some (.reject "groups the elements of a vector")
  | .combine, .whole, some .balanced, [.tab (.table a), .tab (.table b)] => some <|
    let names := a.map (·.name) ++ ((b.filter fun y => !a.any (·.name == y.name)).map (·.name))
    let cols := names.mapM fun n =>
      match a.find? (·.name == n), b.find? (·.name == n) with
      | some x, some y =>
        if x.cell != y.cell then none
        else (unifyTy x.ty y.ty).toOption.map fun u => { x with ty := u, absent := x.absent || y.absent }
      | some x, none => some { x with absent := true }
      | none, some y => some { y with absent := true }
      | none, none => none
    match cols with
    | some cs => ok (.tab (.table cs))
    | none => .reject "a column on both sides needs one type and cell shape (D45)"
  -- 즘 and the set operations take two tables with the same columns, in
  -- order; a set operation compares rows, so no cell may be absent (D59).
  | .combine, .whole, some q, [.tab (.table a), .tab (.table b)] =>
    if !(q == .cardinality || q == .additive || q == .lesser || q == .flip) then none else some <|
    if a.map (·.name) != b.map (·.name) then .reject "즘 concatenates tables with the same columns; 증 takes the union of columns" else
    if q != .cardinality && (a.any (·.absent) || b.any (·.absent)) then
      .reject "a set operation compares rows, and an absent cell has no equality (D59)" else
    match (a.zip b).mapM fun (x, y) =>
        if x.cell != y.cell then none
        else (unifyTy x.ty y.ty).toOption.map fun u => { x with ty := u, absent := x.absent || y.absent } with
    | some cs => ok (.tab (.table cs)) true
    | none => .reject "a column on both sides needs one type and cell shape (D45)"
  -- A join's key columns must be present, and no other name may be on both
  -- sides (D57.2: no silent renames); the schema rule gives the rest.
  | .combine, .keyed, some q, [.tab (.table a), .tab (.table b)] =>
    let names := (p.map fun v => v.elems.filterMap fun | .sym n => some n | _ => none).getD []
    let (ka, kb) := match names with
      | [k] => (k, k)
      | [k, j] => (k, j)
      | _ => ("", "")
    match a.find? (·.name == ka), b.find? (·.name == kb) with
    | some x, some y =>
      if x.absent then some (.reject s!"an absent key in {ka}: discharge it before joining (D57, as D56.1)") else
      if y.absent then some (.reject s!"an absent key in {kb}: discharge it before joining (D57, as D56.1)") else
      if x.cell != [] then some (.reject s!"the key {ka} holds an array in each row; a join's key is one value per row (D79)") else
      if y.cell != [] then some (.reject s!"the key {kb} holds an array in each row; a join's key is one value per row (D79)") else
      if q == .flip || q == .index then none else
      let restA := a.filter (·.name != ka)
      let restB := b.filter (·.name != kb)
      match restB.find? fun c => restA.any (·.name == c.name) with
      | some c => some (.reject s!"both tables have a column named {c.name}; rename one first (D57: no silent renames)")
      | none =>
        if restB.any (·.name == ka) then some (.reject s!"B has a column named {ka}, A's key; rename one first (D57.2: no silent renames)")
        else none
    | _, _ => none
  | _, _, _, _ => none

/-- The lane families on a table (D63): ㅣ and ㅓ run the array rule on each
column, ㅏ and ㅡ on the table's matrix (a flat table, one shared type). A
column's result keeps the rows when its rank is the column's (ㅣ always
does), and otherwise is a record's field. `none` for the other families. -/
def tableLanes (c : Coord) (op : Operand) (ps : List Value) (ins : List STy) : Option Verdict := do
  let [.tab (.table cs)] := ins | none
  unless [Family.map, .reduce, .scan, .local_, .order].contains c.family do none
  unless [Vowel.elem, .whole, .trailing, .leading].contains c.vowel do none
  if c.family == .order && c.vowel == .elem then none
  -- F of a row (map ㅏ) takes the row as a record, and F of the whole table
  -- the table: only the other lane forms need the rows as arrays.
  let mapsF := c.family == .map && op != .none
  if !mapsF && (c.vowel == .trailing || c.vowel == .whole) && cs.all (·.cell.isEmpty) && (Schema.sharedTy cs).isNone && !cs.isEmpty then
    return .reject "this syllable needs the rows as arrays, so the columns share one type (D63.1)"
  let col (k : Schema.Col) : ATy := { rank := 1 + k.cell.length, elem := some k.ty, absent := k.absent }
  if c.vowel == .elem || c.vowel == .leading then
    let mut results : List (String × ATy) := []
    let mut err := false
    for k in cs do
      -- ㅣ on a table is each cell: a shaped cell is one unit, the whole of it.
      let cellwise := c.vowel == .elem && !k.cell.isEmpty
      let v := if cellwise then
          match arrayRule { c with vowel := .whole } op ps [{ col k with rank := k.cell.length }] with
          | .ok (.arr r) e => Verdict.ok (.arr { r with rank := r.rank + 1 }) e
          | other => other
        else arrayRule c op ps [col k]
      match v with
      | .ok (.arr r) e => results := results ++ [(k.name, r)]; err := err || e
      | .ok _ _ => return .unknown
      | .reject why => return .reject s!"the column {k.name}: {why}"
      | .unknown => return .unknown
    let keeps := c.vowel == .elem || results.all fun (n, r) => r.rank == (col ((cs.find? (·.name == n)).getD default)).rank
    if keeps then
      return ok (.cols false (results.map fun (n, r) => (n, { r with rank := r.rank - 1 }))) err
    else return ok (.cols true results) err
  else
    if mapsF then return .unknown
    -- The rows as arrays need a flat table of one shared type, whatever F
    -- is (D63.1); only then can F's result decide.
    unless cs.all (·.cell.isEmpty) do return .reject "the rows as arrays need a flat table (§2.2.2)"
    let shared : Option ElemTy ← match cs with
      | [] => some none
      | k :: rest => match rest.foldlM (fun t k => (unifyTy t k.ty).toOption) k.ty with
        | some t => some (some t)
        | none => none
    let m : ATy := { rank := 2, elem := shared, absent := cs.any (·.absent) }
    match arrayRule c op ps [m] with
    | .ok (.arr r) e =>
      if r.rank == 2 then return ok (.cols false (cs.map fun k => (k.name, { r with rank := 0 }))) e
      else return ok (.arr r) e
    | v => return v

/-- A lookup's queries, a membership's values, and a keyed sort's or a
keyed form's keys: their types meet and they are present, on a table as on an
array (§5.12). -/
def keysProblem (c : Coord) (ps : List Value) (ins : List STy) : Option String :=
  let keyed := c.vowel == .keyed
  match ins.head?, ps.head? with
  | some (.arr k), p =>
    if keyed && k.rank != 1 && c.family != .combine && c.family != .lift && c.family != .shape then some "the keys are a vector, one key per row"
    else match c.family, c.quality, p with
      | .select, some .cardinality, some v | .ref, some .cardinality, some v =>
        if !keyed then none
        else if v.elems.any Scalar.isAbsent && c.family == .select then some "an absent value in a membership test (D47.5)"
        else match k.elem, v.typed with
          | some a, true => if (binTy .eq (some a) (some v.ty)).isNone then some "the keys and the values share no type (D45)" else none
          | _, _ => none
      | _, _, _ => none
  | _, _ => none

/-- The kind of data a cell takes, whatever its operand (§3.3): a function
cannot make a table into an array, so these hold for `F기 t` as for `기 t`. -/
def kindProblem (c : Coord) (ins : List STy) : Option String :=
  let isTab : STy → Bool := fun | .tab (.table _) => true | _ => false
  let isArr : STy → Bool := fun | .arr _ => true | _ => false
  match c.family, c.vowel, ins with
  -- Joins and the keyed merges take two tables.
  | .combine, .keyed, [a, b] =>
    if isTab a && isTab b then none else some "a join takes tables (§9.4)"
  | .lift, .keyed, [a, b] =>
    if isTab a && isTab b then none else some "a keyed merge takes tables {key, value}, as keyed aggregation gives (D22)"
  -- A keyed form's keys are an array, one key per row (D56).
  | _, .keyed, [k, _] =>
    if isArr k then none else some "a keyed form's keys are an array, one key per row (D56)"
  -- A grouped form takes groups: col[p] or t[p]; counting takes a partition too (§6.7).
  | f, .grouped, [x] =>
    match x with
    | .groups _ _ => none
    | .partition _ => if f == .reduce && c.quality == some .cardinality then none
      else some "a grouped (ㅔ) form takes value groups, col[p], or groups of rows, t[p] (§6.7)"
    | _ => some "a grouped (ㅔ) form takes value groups, col[p], or groups of rows, t[p] (§6.7)"
  -- Pairs of elements and lift's alignments take arrays; tables pair rows
  -- by key (잼) or by position (짐).
  | .map, .outer, [a, b] | .map, .inner, [a, b] | .lift, .trailing, [a, b] | .lift, .leading, [a, b] =>
    if isArr a && isArr b then none else some "this syllable pairs the elements of arrays; pair a table's rows with a join (잼) or a zip (짐)"
  -- A pivot takes a table (맷 also takes an array, D65).
  | .shape, .keyed, [x] =>
    if c.quality == some .flip || isTab x then none else some "a pivot takes a table (D65)"
  -- Groups and partitions take the grouped vowel ㅔ (D76.4); `F그` is F of
  -- the whole value, whatever it is.
  | f, v, xs =>
    let wholeF := f == .map && v == .whole && c.quality.isNone
    if !wholeF && v != .grouped && xs.any (fun | .groups _ _ | .partition _ => true | _ => false) then
      some "a Groups value takes the grouped vowel ㅔ: 엠 picks within each group (§6.7)"
    else none

/-- The rule for one application, before its default. -/
def ruleOrUnknown (c : Coord) (op : Operand) (ps : List Value) (ins : List STy) : Verdict :=
  if let some why := paramProblem c ps then .reject why else
  if let some why := operandProblem c op then .reject why else
  if let some why := kindProblem c ins then .reject why else
  if let some why := keysProblem c ps ins then .reject why else
  if let some v := groupRule c op ps ins then v else
  if ins.all (· matches .arr _) then
    arrayRule c op ps (ins.filterMap fun | .arr a => some a | _ => none)
  else if let some v := tableLanes c op ps ins then v
  else if let some v := tableRule c op ps ins then v
  else match ins.mapM toSchema with
    | some ss => match Schema.rule c (op matches .fn | .prim _) ps ss with
      | some s => ok (.tab s) true
      | none => .unknown
    | none => .unknown

/-- The rule for one application: a cell, its operand, its parameters' values
and its inputs' types. Only a function operand's result type may leave it
open; with no function, an application the rule gives no type is a type
error, so every closed program is checked (§5.11). -/
def ruleOnce (c : Coord) (op : Operand) (ps : List Value) (ins : List STy) : Verdict :=
  match ruleOrUnknown c op ps ins with
  | .unknown => if op == .fn then .unknown else .reject "no meaning for these inputs (§3.3)"
  | v => v

/-- An input with no element type yet, read as the type t: a typed
parameter's, else Int, as a literal alone is (D45). -/
def asTy (t : ElemTy) : STy → STy
  | .arr a => .arr (if a.elem.isNone then { a with elem := some t } else a)
  | s => s

/-- D108: an operation's result has an element type. Data with no type yet
(`[]`, `[`none]`) takes a typed parameter's, as the interpreter gives it
(`닉 `a []` keeps Syms); with no typed input or parameter at all, it reads
as Int, as a literal alone does (D45): `÷다 []` is a Float, `먼 1 []` an Int. -/
def rule (c : Coord) (op : Operand) (ps : List Value) (ins : List STy) : Verdict :=
  let pTy := ps.head?.bind fun p => if p.typed then some p.ty else none
  let ins := match pTy with
    | some t => ins.map (asTy t)
    | none => ins
  -- With no typed input or parameter to take a type from, the untyped
  -- inputs read as Int (`<드 []` folds Ints); beside a typed input they take
  -- its type instead, which the per-family rules do (`즘 [] ["a"]`).
  let noType := ins.all fun | .arr a => a.elem.isNone | _ => true
  ruleOnce c op ps (if noType then ins.map (asTy .int) else ins)

/-! ### Checking the rule against evaluation -/

def conformsArr (p a : ATy) : Option String :=
  if p.rank != a.rank then some s!"rank {a.rank}, where the rule says {p.rank}"
  else match p.elem, a.elem with
    | some pe, some ae => if pe != ae then some s!"element type {ae.name}, where the rule says {pe.name}"
      else if !p.absent && a.absent then some "an absent cell, where the rule says present" else none
    | none, some ae => some s!"element type {ae.name}, where the rule says it is unknown"
    | _, none => if !p.absent && a.absent then some "an absent cell, where the rule says present" else none

partial def conforms (p : STy) (d : Datum) : Option String :=
  match p, d with
  | .arr pa, .arr v => conformsArr pa (ofValue v)
  | .tab s, d => Schema.conforms s d
  | .cols false ps, .table t =>
    if ps.map (·.1) != t.cols.map (·.1) then some "other column names"
    else ((ps.zip t.cols).filterMap fun ((n, p), (_, c)) =>
      (conformsArr p { ofValue c with rank := c.rank - 1 }).map (s!"the column {n}: " ++ ·)).head?
  | .cols true ps, .record fs =>
    if ps.map (·.1) != fs.map (·.1) then some "other field names"
    else ((ps.zip fs).filterMap fun ((n, p), (_, v)) => (conformsArr p (ofValue v)).map (s!"the field {n}: " ++ ·)).head?
  | .partition pk, .partition q =>
    match pk with
    | some k => if q.keys.typed && q.keys.ty != k then some s!"partition keys of {q.keys.ty.name}, where the rule says {k.name}" else none
    | none => none
  | .groups _ inner, .groups _ col => conforms inner (.arr col)
  | .groups _ inner, .rowGroups _ t => conforms inner (.table t)
  | _, other => some s!"another kind of result than {other.kindName}"

/-! ### The type sweep -/

def sweepArrays : List String :=
  [ "5", "[1, 2, 3]", "[3]", "[[1, 2], [3, 4]]", "[[[1, 2]], [[3, 4]]]", "[1.5, -0.5, 2.0]",
    "[1, `none, 3]", "[[1.5, `none], [2.5, 3.5]]", "[true, false, true]", "[`a, `b, `a]",
    "[\"x\", \"y\"]", "[Date [2026, 1, 1], Date [2026, 1, 3]]", "[Days 1, Days 2]",
    "(Tier기 [0, 2, 0])", "(만 0 [1])", "[]", "[`none]", "[∞, -∞]", "[8, 0, 2]" ]

def sweepData1 : List String :=
  sweepArrays ++ Schema.sweepFixtures.map (·.1) ++
    [ "[10, 20, 30][칮 [`a, `b, `a]]", "[1.5, 2.5][칮 (Tier기 [0, 0])]", "t8[칮 t8.k]", "(칮 [`a, `b, `a])" ]

def sweepData2 : List String :=
  [ "[1, 2, 3] [10, 20, 30]", "[1, 2] [10, 20, 30]", "[[1, 2], [3, 4]] [10, 20]", "[1.5, 2.5] [1, 2]",
    "[`a, `b, `a] [1, 2, 3]", "(Tier기 [0, 2, 0]) [1.5, 2.5, 3.5]", "[1, 2, 3] [`a, `b]",
    "[Date [2026, 1, 1]] [Days 2]", "[1, `none] [2, 3]", "[[1, 2]] [[3], [4]]",
    "t1 t2", "t8 t2", "t4 t4", "t8 t1", "t2 t4", "t4 t7", "t2 t3", "t9 t10", "t9 t9", "t11 t2", "t2 t11",
    "t8.k t8", "t3.e t8", "t2.k t2", "(만 0 [`x]) (만 0 [1])", "[∞] [-∞]", "[1, 2] [0, 1]" ]

def sweepParams : List String :=
  [ "0", "1", "2", "-1", "0.5", "`none", "[1, 0]", "[2, 3]", "[0, 1]", "`a", "[`b, `a]",
    "`k", "[`k, `e, `v]", "[`i, `v]", "t8.k", "[`x]", "Days 1" ]

def sweepOperands : List (String × Operand) :=
  [ ("+", .prim .add), ("⌈", .prim .max), ("<", .prim .lt), ("÷", .prim .div), ("-", .prim .sub),
    ("{x > 0}", .fn), ("{x}", .fn) ]

/-- What the type sweep found. `staticOnly` counts programs the rule rejects
that evaluation runs anyway (an operand never applied, or an input holding
nothing); `dataFirst` counts rejected programs whose evaluation stopped on a
data failure before reaching the type error. Neither is a disagreement. -/
structure SweepResult where
  checked : Nat
  unknown : Nat
  staticOnly : Nat
  dataFirst : Nat
  bad : List String

/-- Every minted cell on every input it takes: the rule's verdict against
evaluation. -/
def sweep : SweepResult := Id.run do
  let env0 : Env := match ({} : Env).declareEnum "enum Tier = `small | `medium | `large" with
    | .ok e => match e.declareEnum "enum E = `p | `q | `r" with
      | .ok e => e
      | .error _ => e
    | .error _ => {}
  let env := Schema.sweepFixtures.foldl (fun env (n, src) =>
    match runIn env src with
    | .ok d => env.bind n d
    | .error _ => env) env0
  -- A value knows whether it has a type (D108): `만 0 [`x]` is Sym, and
  -- only `[]` and `[`none]` have no element type yet.
  let typeOf (src : String) : Option STy :=
    match runIn env src with
    | .ok d => ofDatum d
    | .error _ => none
  let valueOf (src : String) : Option Value :=
    match runIn env src with
    | .ok (.arr v) => some v
    | _ => none
  -- Split a data string into its arguments, by depth-0 spaces.
  let args (s : String) : List String := Id.run do
    let mut out : List String := []
    let mut cur := ""
    let mut depth : Int := 0
    for ch in s.toList do
      if ch == '(' || ch == '[' || ch == '{' then depth := depth + 1
      if ch == ')' || ch == ']' || ch == '}' then depth := depth - 1
      if ch == ' ' && depth == 0 then
        if cur != "" then out := out ++ [cur]
        cur := ""
      else cur := cur.push ch
    if cur != "" then out := out ++ [cur]
    return out
  let mut checked := 0
  let mut unknown := 0
  let mut staticOnly := 0
  let mut dataFirst := 0
  let mut bad : List String := []
  let coords := Family.all.flatMap fun f => Vowel.all.flatMap fun v =>
    (none :: Quality.all.map some).map fun q => ({ family := f, vowel := v, quality := q } : Coord)
  for c in coords do
    let .minted form := cellOf c | continue
    let ops : List (String × Operand) := if form.operand then sweepOperands else [("", .none)]
    let params : List String := if form.params == 1 then sweepParams else [""]
    let datas : List String := match form.data with
      | 0 => [""]
      | 1 => sweepData1
      | _ => sweepData2
    for (opSrc, op) in ops do
      for pSrc in params do
        for d in datas do
          let src := s!"{opSrc}{String.singleton (encode c)} {if pSrc == "" then "" else s!"({pSrc})"} {d}"
          let ps := if pSrc == "" then some [] else (valueOf pSrc).map ([·])
          let ins := (args d).mapM typeOf
          match ps, ins with
          | some ps, some ins =>
            let verdict := rule c op ps ins
            match runIn env src, verdict with
            | .ok r, .ok ty _ =>
              checked := checked + 1
              if let some msg := conforms ty r then bad := bad ++ [s!"{src}: {msg}"]
            | .ok _, .reject why =>
              checked := checked + 1
              -- Some static errors no evaluation can see: an operand never
              -- applied, or a type mismatch with an array that holds nothing.
              let nothingPresent := (args d).any fun a => match runIn env a with
                | .ok (.arr v) => !v.typed
                | .ok (.table t) => t.cols.all (!·.2.typed)
                | .ok (.groups _ col) => !col.typed
                | _ => false
              if (operandProblem c op).isSome || nothingPresent then staticOnly := staticOnly + 1
              else bad := bad ++ [s!"{src}: evaluates, but the rule rejects it ({why})"]
            | .error e, .ok _ err =>
              checked := checked + 1
              -- A block's own type errors are its own: this rule does not type blocks.
              if e.kind == .typeErr && op == .fn then pure ()
              else if e.kind == .typeErr then bad := bad ++ [s!"{src}: a type error the rule misses ({e.msg})"]
              else if e.kind == .domain && !err then bad := bad ++ [s!"{src}: fails on data, and the rule does not say !err ({e.msg})"]
            | .error e, .reject _ =>
              checked := checked + 1
              -- A wrong parameter value is a static error; evaluation may
              -- meet it as a data failure, and either way the program stops.
              if e.kind == .domain then dataFirst := dataFirst + 1
            | r, .unknown =>
              unknown := unknown + 1
              if op != .fn then
                bad := bad ++ [s!"{src}: no rule ({match r with | .ok _ => "evaluates" | .error e => e.render})"]
          | _, _ => pure ()
  return { checked, unknown, staticOnly, dataFirst, bad }

end Garo.Types
