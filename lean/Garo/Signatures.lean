import Garo.Types

/-
The §18 index: every minted syllable's form, parameter and type, printed by
probing the static type rule (Garo/Types.lean) on vectors, matrices, tables
and groups of each element type.

NOTE: the index is derived, never written by hand. `garo signatures` prints
it, signatures.txt is the reviewed copy, and check.sh fails when the two
differ, so a change to the rule shows up as a diff of the index, as cells.txt
does for meanings. The rule itself is checked against evaluation by the type
sweep (`garo types`), so the index states only what is checked. A probe is a
fixed set of inputs: the index summarizes the rule on them, and §3.3 and §5
are the rule's prose.
-/
namespace Garo.Signatures

open Core Types

def env : Env :=
  match ({} : Env).declareEnum "enum Tier = `small | `medium | `large" with
  | .ok e => match e.declareEnum "enum E = `p | `q | `r" with
    | .ok e => e
    | .error _ => e
  | .error _ => {}

def datumOf (src : String) : Option Datum := (runIn env src).toOption

def valueOf (src : String) : Option Value :=
  match datumOf src with
  | some (.arr v) => some v
  | _ => none

def tier : ElemTy := ((valueOf "Tier 0").map (·.ty)).getD .sym

/-- The element types a signature ranges over, in the order it lists them. -/
def elems : List ElemTy := [.int, .float, .bool, .sym, tier, .text, .date, .duration]

def elemName (t : ElemTy) : String := if t == tier then "Enum" else t.name

/-- One value of each element type, for a parameter of the data's type. -/
def sampleOf (t : ElemTy) : String :=
  match t with
  | .int => "2" | .float => "0.5" | .bool => "true" | .sym => "`a" | .text => "\"x\""
  | .date => "Date [2026, 1, 1]" | .duration => "Days 1" | _ => "Tier 0"

def vectorOf (t : ElemTy) : String := s!"[{sampleOf t}, {sampleOf t}]"

/-- The fixed parameters, in the order a representative is chosen. -/
def paramProbes : List String :=
  ["2", "[2, 3]", "`a", "[`b, `a]", "0.5", "Days 1", "[`k, `e, `v]", "[`i, `v]", "0", "1", "-1", "`none", "[1, 0]"]

/-- How a cell's parameter relates to its data: one of the data's type (α,
or the keys' type κ), or a fixed kind (a count, names, dimensions). -/
inductive Role where
  | typed (sym : String)
  | fixed

/-! ### The inputs a cell is probed on -/

/-- The inputs for element type t, each with the ranks it stands for: a
keyed cell's keys are Syms, a grouped cell takes value groups. -/
def inputsFor (c : Coord) (data : Nat) (t : ElemTy) : List (List Nat × List STy) :=
  let a (r : Nat) := arr r (some t) false
  match c.vowel, data with
  | _, 0 => [([], [])]
  | .grouped, _ => [1, 2].map fun r => ([r], [.groups (some .sym) (a r)])
  | .keyed, 2 => [1, 2].map fun r => ([r], [arr 1 (some .sym) false, a r])
  | _, 1 => [0, 1, 2, 3].map fun r => ([r], [a r])
  | _, _ => [(0, 0), (1, 1), (2, 2), (1, 2), (2, 1), (0, 1), (1, 0)].map fun (r, s) => ([r, s], [a r, a s])

/-- The inputs a parameter's role is read from: a vector of t, or for a
keyed cell, keys of type t (a keyed parameter meets the keys, κ). -/
def paramInputs (c : Coord) (data : Nat) (t : ElemTy) : List STy :=
  let v (e : ElemTy) := arr 1 (some e) false
  match c.vowel, data with
  | _, 0 => []
  | .grouped, _ => [.groups (some .sym) (v t)]
  | .keyed, 2 => [v t, v .int]
  | _, 1 => [v t]
  | _, _ => [v t, v t]

def tableOf (src : String) : Option STy := (datumOf src).bind ofDatum

/-- The tables a cell is probed on, in the shapes its family takes: one
table (flat, with an Enum column, mixed), two with a shared key for a join,
two with distinct names for a zip, two {key, value} tables for a merge. -/
def tablesFor (c : Coord) (data : Nat) : List (List STy) :=
  let tabs := ["Table {a: [1, 2, 3], b: [4, 5, 6]}", "Table {k: [`x, `y, `x], e: E기 [0, 1, 1], v: [1, 2, 3]}",
    "Table {k: [`x, `y, `x], a: [1, 2, 3], b: [1.5, 2.5, 3.5]}"].filterMap tableOf
  let pair (a b : String) : List (List STy) := match tableOf a, tableOf b with
    | some x, some y => [[x, y]]
    | _, _ => []
  match c.family, c.vowel, data with
  | _, _, 0 => []
  -- A theta join (재) compares rows with F, so its tables share no name.
  | .combine, .keyed, _ =>
    if c.quality.isNone then pair "Table {a: [1, 2], b: [3, 4]}" "Table {c: [5], d: [`x]}"
    else pair "Table {a: [`x, `y], b: [1, 2]}" "Table {a: [`x, `z], c: [10, 20]}"
  | .combine, .elem, _ | .combine, .outer, _ => pair "Table {a: [1, 2], b: [3, 4]}" "Table {c: [5], d: [`x]}"
  | .lift, .keyed, _ => pair "Table {key: [`a, `b], value: [1, 2]}" "Table {key: [`b, `c], value: [10, 20]}"
  | _, .grouped, _ => tabs.map fun s => [.groups (some .sym) s]
  | _, .keyed, 2 => tabs.map fun s => [arr 1 (some .sym) false, s]
  | _, _, 1 => tabs.map ([·])
  | _, _, _ => tabs.map fun s => [s, s]

def takes (c : Coord) (op : Operand) (ins : List STy) (src : String) : Bool :=
  match valueOf src with
  | some v => !(rule c op [v] ins matches .reject _)
  | none => false

/-- The parameter's role: typed when a value of the data's type is taken and
the type it must be follows the data's. -/
def roleOf (c : Coord) (op : Operand) (data : Nat) : Role :=
  let sym := if c.vowel == .keyed && data == 2 then "κ" else "α"
  let acc (t : ElemTy) := takes c op (paramInputs c data t)
  let ts := elems.filter fun t => ([sampleOf t, vectorOf t] ++ paramProbes).any (acc t)
  let scalarA := !ts.isEmpty && ts.all fun t => acc t (sampleOf t)
  let vectorA := !ts.isEmpty && ts.all fun t => acc t (vectorOf t)
  let depends := ts.any fun t => ts.any fun u => !acc t (sampleOf u) && !acc t (vectorOf u)
  if depends && (scalarA || vectorA) then .typed sym else .fixed

/-- The parameters a probe may use, in order. An absent one is never
chosen, so a type that only meets `none (a shift of Syms by nothing) is
not listed as taking the cell. -/
def candidates (role : Role) (t : ElemTy) : List String :=
  let fixed := paramProbes.filter (· != "`none")
  match role with
  | .typed _ => [sampleOf t, vectorOf t] ++ fixed
  | .fixed => fixed

/-- The first candidate the rule takes with these inputs. -/
def paramFor (c : Coord) (op : Operand) (role : Role) (t : ElemTy) (ins : List STy) : List Value :=
  ((candidates role t).findSome? fun src => if takes c op ins src then valueOf src else none).toList

/-! ### Describing what the rule gives -/

/-- What the parameter may be, in words. -/
def paramWords (c : Coord) (op : Operand) (data : Nat) : String :=
  let role := roleOf c op data
  let acc (t : ElemTy) := takes c op (paramInputs c data t)
  let ts := elems.filter fun t => ([sampleOf t, vectorOf t] ++ paramProbes).any (acc t)
  -- With no array that takes a parameter (a join's key, a pivot's names),
  -- the words come from the table probes.
  let fixed (src : String) : Bool :=
    if ts.isEmpty then (tablesFor c data).any fun ins => takes c op ins src else ts.any (acc · src)
  let absent := if fixed "`none" then ", or absent" else ""
  match role with
  | .typed sym =>
    let vectorA := ts.all fun t => acc t (vectorOf t)
    let scalarA := ts.all fun t => acc t (sampleOf t)
    (if scalarA && vectorA then s!"{sym} or [{sym}]" else if scalarA then sym else s!"[{sym}], ascending") ++ absent
  | .fixed =>
    let scalar :=
      if fixed "0.5" && fixed "Days 1" then some "a number or a duration"
      else if fixed "0.5" then some "a number"
      else if fixed "-1" then some "an Int"
      else if fixed "0" then some "an Int ≥ 0"
      else if fixed "2" then some "an Int ≥ 1"
      else none
    let parts := [scalar,
      if fixed "`a" then some "a Sym" else none,
      if fixed "[2, 3]" then some (if fixed "[1, 0]" then "Ints" else "ascending Ints") else none,
      if fixed "[`b, `a]" then some "Syms" else none,
      if fixed "[`k, `e, `v]" && !fixed "[`b, `a]" then some "three names" else none].filterMap id
    if parts.isEmpty then "—" else ", or ".intercalate parts ++ absent

/-- How a result's rank follows the inputs', for one input (n) or two (n,
m). Two inputs of one rank are read as one. -/
partial def rankWord (pairs : List (List Nat × Nat)) : String :=
  let all (p : List Nat × Nat → Bool) := pairs.all p
  let first (rs : List Nat) := rs.headD 0
  let second (rs : List Nat) := rs.getD 1 0
  let two := pairs.any fun (rs, _) => rs.length == 2
  if two && all fun (rs, _) => first rs == second rs then
    rankWord (pairs.map fun (rs, o) => ([first rs], o))
  else if !two && all fun (rs, o) => o == first rs then "n"
  else if !two && all fun (rs, o) => o + 1 == first rs then "n-1"
  else if !two && all fun (rs, o) => o == first rs + 1 then "n+1"
  else if two && all fun (rs, o) => o == first rs + second rs then "n+m"
  else if two && all fun (rs, o) => o == max (first rs) (second rs) then "max(n, m)"
  else if two && all fun (rs, o) => o == first rs then "n"
  else if two && all fun (rs, o) => o == first rs - 1 + (second rs - 1) then "n+m-2"
  else match pairs with
    | (_, o) :: rest => if rest.all (·.2 == o) then toString o
      else ", ".intercalate (pairs.map fun (rs, o) => s!"{rs}→{o}")
    | [] => "?"

/-- A result's rank, from the inputs' and, where it follows p, the
parameter's: `n−1+rank p` for a pick by positions, `n−1+#p` for a split
into #p axes, `#p` for one that merges first. -/
def rankWordP (pairs : List (List Nat × (Nat × Nat) × Nat)) : String :=
  let plain := rankWord (pairs.map fun (rs, _, o) => (rs, o))
  let fits (f : Nat → Nat → Nat → Nat) : Bool := pairs.all fun (rs, (rp, lp), o) => o == f (rs.headD 0) rp lp
  let varies := match pairs with
    | (rs, _, o) :: rest => rest.any fun (rs', _, o') => rs' == rs && o' != o
    | [] => false
  if !varies then plain
  else if fits fun n rp _ => n + rp then "n+rank p"
  else if fits fun n rp _ => max n rp then "max(n, rank p)"
  else if fits fun n rp _ => n - 1 + rp then "n−1+rank p"
  else if fits fun n _ lp => n - 1 + lp then "n−1+#p"
  else if fits fun _ _ lp => lp then "#p"
  else if fits fun _ rp _ => rp then "rank p"
  else plain

/-- The inputs' ranks, as the index writes them: `n` from 0, `n≥1`, or the
one rank a cell takes. -/
def inWord (ranks : List (List Nat)) : String :=
  let two := ranks.any (·.length == 2)
  let lo (i : Nat) := (ranks.map (·.getD i 0)).foldl min 99
  let only (i : Nat) := match ranks.map (·.getD i 0) with
    | r :: rest => if rest.all (· == r) then some r else none
    | [] => none
  let word (i : Nat) (name : String) :=
    match only i with
    | some r => toString r
    | none => if lo i == 0 then name else s!"{name}≥{lo i}"
  if two then
    if ranks.all fun rs => rs.headD 0 == rs.getD 1 0 then s!"[{word 0 "n"}] α, [{word 0 "n"}] α"
    else s!"[{word 0 "n"}] α, [{word 1 "m"}] α"
  else s!"[{word 0 "n"}] α"

def elemWord (abstract : Bool) (t : ElemTy) (e : Option ElemTy) : String :=
  match e with
  | some e => if abstract && e == t then "α" else elemName e
  | none => "α"

/-- A result's kind. A partition keyed by the parameter (`첮 p x`) is keyed
by p's type, whatever the data's. -/
partial def kindWord (abstract : Bool) (t : ElemTy) (pTy : Option ElemTy) : STy → String
  | .arr a => s!"[{a.rank}] {if a.absent then "Absent " else ""}{elemWord abstract t a.elem}"
  | .tab (.table _) | .cols false _ => "Table"
  | .tab (.record _) | .cols true _ => "Record"
  | .tab (.column c) => s!"[1] {elemWord abstract t (some c.ty)}"
  | .partition k =>
    if pTy.isSome && k == pTy then "Partition (p's type)"
    else s!"Partition {elemWord abstract t k}"
  | .groups _ inner => s!"Groups of {kindWord abstract t pTy inner}"

def errWord (err : Bool) : String := if err then " !err" else ""

/-- A vector parameter's element type: what keys a partition when the
parameter is one key per row (`첮 p x`). -/
def keyTy (ps : List Value) : Option ElemTy :=
  ps.head?.bind fun v => if v.rank ≥ 1 && v.typed then some v.ty else none

/-- One probe's outcome: the input ranks, the result, whether it may fail
on data, and the parameter's element type. -/
abbrev Outcome := List Nat × STy × Bool × Option ElemTy × (Nat × Nat)

/-- A parameter's rank and its number of entries (a scalar has one): what
a rank that follows p is written in. -/
def paramShape (ps : List Value) : Nat × Nat :=
  match ps.head? with
  | some v => (v.rank, if v.rank == 0 then 1 else v.elems.length)
  | none => (0, 0)

/-- One element type's line: its inputs and what the rule gives. -/
def describe (c : Coord) (data : Nat) (abstract : Bool) (t : ElemTy) (outcomes : List Outcome) : String :=
  let ranks := outcomes.map (·.1)
  let err := outcomes.any (·.2.2.1)
  let pTy := (outcomes.head?.map (·.2.2.2.1)).join
  -- What the cell takes: a grouped cell, groups; a keyed one, keys first.
  let label (w : String) : String :=
    if c.vowel == .grouped then s!"Groups of {w}"
    else if c.vowel == .keyed && data == 2 && c.family != .combine && c.family != .lift then s!"[1] κ, {w}"
    else w
  let ins := if ranks.all (·.isEmpty) then "" else s!"{label (inWord ranks)} → "
  let arrays := outcomes.filterMap fun (rs, ty, _, _, sh) => match ty with
    | .arr o => some (rs, sh, o)
    | _ => none
  -- The results may be absent if any probe's is: the line is the union.
  let absent := arrays.any (·.2.2.absent)
  match outcomes, arrays with
  | (_, .arr o, _, _, _) :: _, _ :: _ =>
    if arrays.length == outcomes.length && arrays.all (fun (_, _, a) => a.elem == o.elem) then
      -- One input rank: the result's rank is a number, not a formula in n.
      let oneRank := match ranks with
        | r :: rest => rest.all (· == r)
        | [] => false
      let rank := if oneRank && arrays.all (·.2.2.rank == o.rank) then toString o.rank
        else rankWordP (arrays.map fun (rs, sh, a) => (rs, sh, a.rank))
      s!"{ins}[{rank}] {if absent then "Absent " else ""}{elemWord abstract t o.elem}{errWord err}"
    else s!"{ins}{kindWord abstract t pTy (.arr o)}{errWord err}"
  | (_, ty, _, _, _) :: _, _ => s!"{ins}{kindWord abstract t pTy ty}{errWord err}"
  | [], _ => ""

/-- Generate's line: its result from the parameter alone. A rank that is
the number of dimensions p names is written so. -/
def generateLine (c : Coord) (op : Operand) : Option String :=
  let probe (src : String) : Option (Nat × ATy) := (valueOf src).bind fun v =>
    match rule c op [v] [] with
    | .ok (.arr a) _ => some ((if v.isScalar then 1 else v.elems.length), a)
    | _ => none
  match ["2", "[2, 3]", "[2, 3, 4]"].filterMap probe with
  | [] => none
  | outs@((_, a) :: _) =>
    let elem := elemWord false .result a.elem
    if outs.length > 1 && outs.all fun (k, o) => o.rank == k then some s!"[#p] {elem}, one axis per dimension p names"
    else if outs.all (·.2.rank == a.rank) then some s!"[{a.rank}] {elem}"
    else some (", ".intercalate (outs.map fun (k, o) => s!"{k} dimensions → [{o.rank}] {elem}"))

/-- The type part of a cell's line: the element types grouped by what the
rule gives them, abstractly (α) or concretely, whichever needs fewer lines. -/
def typeLine (c : Coord) (op : Operand) (hasParam : Bool) (data : Nat) : Option String :=
  if data == 0 then generateLine c op else
  let role := roleOf c op data
  -- The parameters a probe tries: the representative, and the other shapes
  -- it may take, so a rank that follows p is seen to.
  -- A keyed cell's parameter meets the keys, which the probes make Syms.
  let shapes (t : ElemTy) : List String := match role with
    | .typed _ => let k := if c.vowel == .keyed && data == 2 then ElemTy.sym else t
      [sampleOf k, vectorOf k]
    | .fixed => ["2", "[2, 3]", "[2, 3, 4]"]
  let paramsFor (t : ElemTy) (ins : List STy) : List (List Value) :=
    if !hasParam then [[]] else
    let first := paramFor c op role t ins
    -- No parameter meets these inputs: the cell does not take them.
    if first.isEmpty then [] else
    -- The representative's own vector form too: a shift by durations.
    let twice : List Value := match first with
      | [v] => if v.isScalar then [Value.mk' [2] v.ty [v.first, v.first]] else []
      | _ => []
    let more := ((shapes t).filterMap fun src => if takes c op ins src then (valueOf src).map ([·]) else none)
      ++ (twice.filter fun v => !(rule c op [v] ins matches .reject _)).map ([·])
    let same (a b : List Value) : Bool := match a, b with
      | [x], [y] => x.same y && x.ty == y.ty
      | [], [] => true
      | _, _ => false
    first :: more.filter (!same · first)
  let perElem : List (ElemTy × List Outcome) := elems.map fun t =>
    (t, (inputsFor c data t).flatMap fun (rs, ins) =>
      (paramsFor t ins).filterMap fun ps =>
        match rule c op ps ins with
        | .ok ty err => some (rs, ty, err, keyTy ps, paramShape ps)
        | _ => none)
  let grouped (abstract : Bool) : List (String × List ElemTy) :=
    perElem.foldl (fun acc (t, outs) =>
      if outs.isEmpty then acc else
      let d := describe c data abstract t outs
      match acc.find? (·.1 == d) with
      | some _ => acc.map fun (k, ts) => if k == d then (k, ts ++ [t]) else (k, ts)
      | none => acc ++ [(d, [t])]) []
  let a := grouped true
  let k := grouped false
  -- Fewer distinct result types first, whether or not a line may fail
  -- (`!err` splits Floats off), then fewer lines; a tie goes to α.
  let kinds (g : List (String × List ElemTy)) : Nat := (g.map fun (d, _) => d.replace " !err" "").eraseDups.length
  let groups := if kinds k < kinds a then k else if kinds a < kinds k then a else if k.length < a.length then k else a
  if groups.isEmpty then none
  else some ("; ".intercalate (groups.map fun (d, ts) =>
    if ts.length == elems.length then s!"{d}, any α" else s!"{d}, α : {" ".intercalate (ts.map elemName)}"))

def tableWord (c : Coord) (op : Operand) (hasParam : Bool) (data : Nat) : String :=
  if data == 0 then "—" else
  let verdicts := (tablesFor c data).map fun ins =>
    let ps := if hasParam then (((sampleOf .int :: paramProbes).findSome? fun src =>
      if takes c op ins src then valueOf src else none).toList) else []
    (rule c op ps ins, keyTy ps)
  match verdicts.findSome? fun (v, pTy) => match v with | .ok ty err => some (ty, err, pTy) | _ => none with
  | some (ty, err, pTy) => s!"{kindWord false .result pTy ty}{errWord err}"
  | none => if verdicts.any (·.1 matches .unknown) then "F decides" else "✗"

/-- An open cell's type: with a function when the rule gives one (a select's
criterion), else with the first primitive it types, said so; a cell whose
type is F's alone says that. -/
def openLine (c : Coord) (hasParam : Bool) (data : Nat) : String × String :=
  -- Dispatch passes F a key and a group: no primitive instance says much.
  let dispatch := c.family == .map && c.vowel == .keyed
  let prims := [Prim.add, .max, .lt]
  let role := roleOf c .fn data
  -- Whether F could decide: some array probe is left open rather than refused.
  let open_ := elems.any fun t => (inputsFor c data t).any fun (_, ins) =>
    rule c .fn (if hasParam then paramFor c .fn role t ins else []) ins matches .unknown
  let arrays := match typeLine c .fn hasParam data with
    | some line => line
    | none =>
      if !open_ then "✗" else if dispatch then "F decides" else
      match prims.findSome? fun p => (typeLine c (.prim p) hasParam data).map (p, ·) with
      | some (p, line) => s!"F decides; with {p.symbol}: {line}"
      | none => "F decides"
  let table := match tableWord c .fn hasParam data with
    | "F decides" =>
      if dispatch then "F decides" else
      match prims.findSome? fun p =>
          let w := tableWord c (.prim p) hasParam data
          if w == "✗" || w == "F decides" then none else some (p, w) with
      | some (p, w) => s!"F decides; with {p.symbol}: {w}"
      | none => "F decides"
    | w => w
  (arrays, table)

def qualityWord : Option Quality → String
  | none => "bare"
  | some .greater => "ㄱ greater" | some .lesser => "ㄴ lesser" | some .additive => "ㄷ additive"
  | some .multiplicative => "ㄹ multiplicative" | some .cardinality => "ㅁ cardinality"
  | some .flip => "ㅅ flip" | some .balanced => "ㅇ balanced" | some .index => "ㅈ index"
  | some .absence => "ㅍ absence"

def coordWord (c : Coord) : String :=
  s!"{c.family.name} · {medialJamo[c.vowel.medialIndex]!} · {qualityWord c.quality}"

/-- One minted cell's row of the index, as the table prints it. -/
structure Row where
  form : String
  param : String
  arrays : String
  table : String

/-- A cell's form, parameter, type on arrays and type on a table, or none
when the coordinate is not minted. -/
def rowOf (c : Coord) : Option Row := do
  let .minted form := cellOf c | none
  let hasParam := form.params == 1
  let syl := String.singleton (encode c)
  let dataWords := match form.data with
    | 0 => "" | 1 => " x" | _ => " x y"
  let formWord := s!"`{if form.operand then "F" else ""}{syl}{if hasParam then " p" else ""}{dataWords}`"
  let (arrays, table) :=
    if form.operand then openLine c hasParam form.data
    else ((typeLine c .none hasParam form.data).getD "✗", tableWord c .none hasParam form.data)
  let op := if form.operand then Operand.fn else .none
  let param := if hasParam then paramWords c op form.data else "—"
  pure { form := formWord, param, arrays, table }

/-- One row per minted cell: syllable, coordinate, form, parameter, type on
arrays, and type on a table. -/
def lines : List String :=
  let coords := Family.all.flatMap fun f => Vowel.all.flatMap fun v =>
    (none :: Quality.all.map some).map fun q => ({ family := f, vowel := v, quality := q } : Coord)
  ["| syllable | coordinate | form | parameter | on arrays | on a table |",
    "| --- | --- | --- | --- | --- | --- |"] ++
  coords.filterMap fun c => (rowOf c).map fun r =>
    s!"| {encode c} | {coordWord c} | {r.form} | {r.param} | {r.arrays} | {r.table} |"

end Garo.Signatures
