import Garo.Signatures
import Garo.Cells
import Cli.Line

/-
What the REPL says about the Hangul under the cursor, and which jamo the
grapheme bar offers there.

NOTE: two kinds of source. The parts' meanings and each cell's gloss below are
prose taken from the spec (§3.1 families, §3.2 vowels, §3.3 finals and the
per-family tables), so they can lag the code. Everything else is computed
from the interpreter itself: which syllables exist (`cellOf`), the form,
parameter and types (`Signatures.rowOf`, the §18 index), and the core term
(`termOf`, the meaning `cells.txt` pins). So the gloss is a reading aid, and
the core term printed beside it is the authority.
-/
namespace Cli

open Garo

def familyMeaning : Family → String
  | .map => "transform each unit"
  | .select => "filter: keep some items"
  | .reduce => "collapse a dimension: totals, counts, means"
  | .scan => "running (cumulative) aggregates"
  | .shape => "reshape: pad, trim, merge, split, tile, transpose"
  | .lift => "broadcast: align two shapes, then apply F"
  | .order => "sort, reverse, grade"
  | .ref => "pick a position"
  | .combine => "join, zip or concatenate two datasets"
  | .group => "split into a partition"
  | .generate => "create arrays: ones, zeros, ranges"
  | .local_ => "aggregate over a sliding window"

def vowelMeaning : Vowel → String
  | .elem => "each element"
  | .whole => "the whole array, flattened"
  | .trailing => "the last axis (each row)"
  | .leading => "the first axis (each column)"
  | .outer => "every pair (outer)"
  | .inner => "corresponding pairs (inner)"
  | .keyed => "by key: the keys come first"
  | .grouped => "within each group"
  | .ranked => "unassigned (D129)"

def qualityMeaning : Option Quality → String
  | none => "bare: takes a function F glued on its left"
  | some .greater => "toward greater (max)"
  | some .lesser => "toward lesser (min)"
  | some .additive => "additive (sum)"
  | some .multiplicative => "multiplicative (product)"
  | some .cardinality => "cardinality (count, exactly N)"
  | some .flip => "flip"
  | some .balanced => "balanced (mean, normalize)"
  | some .index => "index (positions)"
  | some .absence => "absence-aware (the present items)"

def jamoOfFamily (f : Family) : String := initialJamo.getD f.initialIndex "?"
def jamoOfVowel (v : Vowel) : String := medialJamo.getD v.medialIndex "?"
def jamoOfQuality (q : Option Quality) : String := if q.isNone then "" else finalJamo.getD (finalIndex q) "?"

/-- What a minted cell does, in a few words (the spec's §3.3 tables). The
vowel-specific lines come first: they are the 24 places where the vowel makes
a different cell (§3.3, `garo cells`). Reduce's sums also name what they add
up, because a bare "sum" said less than the landing page's hero needs from
닫, 덛 and 듣. -/
def gloss (c : Coord) : String :=
  match c.family, c.vowel, c.quality with
  | .reduce, .inner, some .additive => "inner product: the sum of x × y"
  | .reduce, .trailing, some .additive => "sum of each row"
  | .reduce, .leading, some .additive => "sum of each column"
  | .reduce, .whole, some .additive => "sum of every item"
  | .reduce, _, some .greater => "max"
  | .reduce, _, some .lesser => "min"
  | .reduce, _, some .additive => "sum"
  | .reduce, _, some .multiplicative => "product"
  | .reduce, _, some .cardinality => "count"
  | .reduce, _, some .balanced => "mean"
  | .reduce, _, _ => "reduce by F"
  | .scan, _, some .greater => "running max"
  | .scan, _, some .lesser => "running min"
  | .scan, _, some .additive => "running sum"
  | .scan, _, some .multiplicative => "running product"
  | .scan, _, some .cardinality => "running count"
  | .scan, _, some .balanced => "running mean"
  | .scan, _, _ => "scan by F"
  | .local_, _, some .greater => "max of each window of p"
  | .local_, _, some .lesser => "min of each window of p"
  | .local_, _, some .additive => "sum of each window of p"
  | .local_, _, some .multiplicative => "product of each window of p"
  | .local_, _, some .cardinality => "count of each window of p"
  | .local_, _, some .balanced => "mean of each window of p"
  | .local_, _, _ => "F of each window of p"
  | .map, .outer, none => "F of every pair from x and y (a table)"
  | .map, .inner, none => "F of corresponding items of x and y"
  | .map, .keyed, none => "F of each key and its group (dispatch)"
  | .map, .outer, some .greater => "max of every pair from x and y (a table)"
  | .map, .outer, some .lesser => "min of every pair from x and y (a table)"
  | .map, .outer, some .additive => "x + y for every pair (the addition table)"
  | .map, .outer, some .multiplicative => "x × y for every pair (the times table)"
  | .map, .inner, some .greater => "max of corresponding items of x and y"
  | .map, .inner, some .lesser => "min of corresponding items of x and y"
  | .map, .inner, some .additive => "x + y, item by item"
  | .map, .inner, some .multiplicative => "x × y, item by item"
  | .map, _, some .greater => "max(x, p): clamp below p"
  | .map, _, some .lesser => "min(x, p): clamp above p"
  | .map, _, some .additive => "x + p"
  | .map, _, some .multiplicative => "x × p"
  | .map, _, some .cardinality => "repeat each unit p times, on a new axis"
  | .map, _, some .flip => "flip values: negate numbers, NOT Bools"
  | .map, _, some .balanced => "normalize to mean 0, variance 1"
  | .map, _, some .index => "positions 0, 1, 2…"
  | .map, _, some .absence => "fill absent cells with p"
  | .map, _, _ => "apply F"
  | .select, .keyed, none => "keep y's rows whose key in x passes F"
  | .select, .grouped, none => "keep the groups for which F is true"
  | .select, .keyed, some .cardinality => "keep y's rows whose key in x is one of p"
  | .select, _, some .greater => "keep items > p"
  | .select, _, some .lesser => "keep items < p"
  | .select, _, some .additive => "keep leading items while the running sum stays below p"
  | .select, _, some .multiplicative => "keep leading items while the running product stays below p"
  | .select, _, some .cardinality => "keep the first p items"
  | .select, _, some .balanced => "keep items within p standard deviations of the mean"
  | .select, _, some .index => "positions of the true items"
  | .select, _, some .absence => "keep the present items"
  | .select, _, _ => "keep items where F is true"
  | .shape, .keyed, none => "pivot: long to wide by the names p, combining repeated pairs with F"
  | .shape, .keyed, some .cardinality => "pivot: long to wide, by the three names p"
  | .shape, .keyed, some .flip => "unpivot: wide to long, into the names p"
  | .shape, _, some .greater => "pad the axis to length p with absent cells"
  | .shape, _, some .lesser => "trim the axis to length p"
  | .shape, _, some .additive => "merge axes (flatten)"
  | .shape, _, some .cardinality => "tile p times"
  | .shape, _, some .flip => "transpose"
  | .shape, _, some .balanced => "split the axis into the shape p"
  | .shape, _, _ => "permute named axes"
  | .lift, .keyed, some .greater => "merge keyed series: F on every key, absent for a side that lacks it"
  | .lift, .keyed, some .lesser => "merge keyed series: F on the keys both have"
  | .lift, .keyed, some .cardinality => "merge keyed series: the keys must match, then F"
  | .lift, _, some .greater => "extend to the larger shape (absent pads), then F"
  | .lift, _, some .lesser => "clip to the smaller shape, then F"
  | .lift, _, some .additive => "tile to fill the larger shape, then F"
  | .lift, _, some .cardinality => "strict: the shapes must match, then F"
  | .lift, _, some .balanced => "interpolate to match, then F (in Floats)"
  | .lift, _, _ => "align, then F"
  | .order, .keyed, none => "sort y by its keys x, comparing with F"
  | .order, .keyed, some .greater => "sort y by its keys x, descending"
  | .order, .keyed, some .lesser => "sort y by its keys x, ascending"
  | .order, .elem, some .index => "bins: which bin of the edges p each item falls in"
  | .order, _, some .greater => "sort descending"
  | .order, _, some .lesser => "sort ascending"
  | .order, _, some .flip => "reverse"
  | .order, _, some .index => "ascending grade: the positions that would sort it"
  | .order, _, _ => "sort by the comparison F"
  | .ref, .keyed, _ => "lookup: the item of y whose key in x is p"
  | .ref, .grouped, _ => "pick position p within each group"
  | .ref, _, _ => "pick position p"
  | .combine, .elem, some .greater => "zip two tables by position, keep y's rows"
  | .combine, .elem, some .lesser => "zip two tables by position, keep x's rows"
  | .combine, .elem, some .cardinality => "zip two tables by position; row counts must match"
  | .combine, .elem, some .balanced => "zip two tables by position, keep both sides' rows"
  | .combine, .whole, some .additive => "the rows in either, each once (union)"
  | .combine, .whole, some .lesser => "the rows in both (intersection)"
  | .combine, .whole, some .cardinality => "concatenate rows, same columns (UNION ALL)"
  | .combine, .whole, some .flip => "x's rows not in y (except)"
  | .combine, .whole, some .balanced => "concatenate rows, the union of columns"
  | .combine, .outer, _ => "cross join: every pair of rows"
  | .combine, _, some .greater => "right join on the key p"
  | .combine, _, some .lesser => "left join on the key p"
  | .combine, _, some .cardinality => "inner join on the key p"
  | .combine, _, some .flip => "anti-join: x's rows with no match on p"
  | .combine, _, some .balanced => "full outer join on the key p"
  | .combine, _, some .index => "index-pair join on the key p: the matching row positions"
  | .combine, _, _ => "join where F matches"
  | .group, .elem, some .index => "partition by the values themselves"
  | .group, _, some .additive => "sessionize: a new group when the running sum passes p"
  | .group, _, some .cardinality => "p equal-count chunks, in order"
  | .group, _, some .flip => "runs: cut where the value changes"
  | .group, _, some .balanced => "p quantile bins"
  | .group, _, _ => "partition by the key p"
  | .generate, _, some .greater => "ones, in the shape p"
  | .generate, _, some .lesser => "zeros, in the shape p"
  | .generate, _, some .additive => "the range 0, 1, 2… in the shape p"
  | .generate, _, some .multiplicative => "the geometric sequence 1, r, r², … from p = (r, n)"
  | .generate, _, some .cardinality => "the p × p identity matrix"
  | .generate, _, _ => "items made by F, in the shape p"

/-! ### The grapheme bar -/

structure BarItem where
  jamo : Char
  role : Role
  deriving Repr, BEq, Inhabited

def minted (c : Coord) : Bool := match cellOf c with | .minted _ => true | .refused _ _ => false

def familiesInJamoOrder : List Family :=
  Family.all.mergeSort fun a b => a.initialIndex ≤ b.initialIndex

def vowelsInJamoOrder : List Vowel :=
  Vowel.all.mergeSort fun a b => a.medialIndex ≤ b.medialIndex

/-- The vowels that make some minted syllable with this family. -/
def vowelsOf (f : Family) : List Vowel :=
  vowelsInJamoOrder.filter fun v => (none :: Quality.all.map some).any fun q => minted { family := f, vowel := v, quality := q }

/-- The finals that complete a minted syllable from this family and vowel. -/
def finalsOf (f : Family) (v : Vowel) : List Quality :=
  Quality.all.filter fun q => minted { family := f, vowel := v, quality := some q }

def firstChar (s : String) : Char := s.toList.headD '?'

/-- What can be entered at the cursor, judged by the character before it. -/
inductive Context where
  /-- A new syllable can start: the family initials. -/
  | start
  /-- A lone initial that starts a family: its vowels. -/
  | initial (f : Family)
  /-- A syllable with no final: the finals that complete it. -/
  | open_ (c : Coord)
  /-- A syllable with a final. What may be glued after it depends on its form
  (D112): a one-input syllable with no parameter takes the next step of a
  word, a syllable with a parameter takes the parameter, and a two-input or
  lift syllable takes nothing glued (a space, then its data). -/
  | closed (c : Coord)
  /-- Hangul that is not part of a Garo syllable. -/
  | foreign (ch : Char)
  deriving Repr, BEq, Inhabited

def familyOfJamo (ch : Char) : Option Family := (initialIndexOf ch).bind familyOfInitial

def contextOf (before : Option Char) : Context :=
  match before with
  | none => .start
  | some ch =>
    if let some f := familyOfJamo ch then .initial f
    else if (initialIndexOf ch).isSome || (medialIndexOf ch).isSome || (finalIndexOf ch).isSome then .foreign ch
    else if isHangulSyllable ch then
      match decode ch with
      | some c => if c.quality.isNone then .open_ c else .closed c
      | none => .foreign ch
    else .start

/-- Can a glued syllable follow this complete one (D112)? Yes for a minted
syllable that takes data and no parameter: after a one-input syllable a glued
syllable is the word's next step (`닫닥` is sum, then max), and after a
two-input or lift syllable an open syllable takes it as F (`곧다`, `+박다`). A
syllable with a parameter takes the parameter next, and a generate gives a
value. -/
def takesNextStep (c : Coord) : Bool :=
  match cellOf c with
  | .minted form => form.params == 0 && form.data >= 1
  | .refused _ _ => false

def familyItems : List BarItem :=
  familiesInJamoOrder.map fun f => { jamo := firstChar (jamoOfFamily f), role := .initial }

def barItems : Context → List BarItem
  | .start => familyItems
  | .initial f => (vowelsOf f).map fun v => { jamo := firstChar (jamoOfVowel v), role := .vowel }
  | .open_ c => (finalsOf c.family c.vowel).map fun q => { jamo := firstChar (jamoOfQuality (some q)), role := .final }
  | .closed c => if takesNextStep c then familyItems else []
  | .foreign _ => []

/-- What the bar says when it offers nothing. -/
def barHint : Context → String
  | .closed c =>
    let ch := encode c
    match cellOf c with
    | .minted form =>
      -- Only a one-input syllable can be a word's step, so only its hint
      -- speaks of words: a combine takes two tables, a generate gives a value.
      if form.params > 0 && form.data == 1 then
        s!"{ch} takes a parameter: glued ({ch}p) inside a word; standing alone, glued or spaced ({ch} p)"
      else if form.params > 0 && form.data == 2 then s!"{ch} takes a parameter, then two inputs: {ch} p x y"
      else if form.params > 0 then s!"{ch} takes a parameter: {ch} p"
      else if form.data == 2 then s!"{ch} takes two inputs: a space, then both"
      else s!"a space, then its data"
    | .refused _ _ => "not a minted syllable: backspace takes its final off"
  | .foreign ch => s!"{ch} has no meaning in the lattice: backspace removes it"
  | _ => ""

/-! ### The explainer -/

/-- One example per syllable: the shortest example-table expression that uses
it, evaluates on its own and says something. One on an empty literal (`닫 []`
is 0) or with an empty result shows a corner, so it is shown only when nothing
else runs. -/
def exampleFor (exprs : List String) (syl : String) : Option (String × String) :=
  let uses := (exprs.filter fun e => (e.splitOn syl).length > 1).mergeSort fun a b => a.length ≤ b.length
  let runs := uses.filterMap fun e => match run e with
    | .ok d => some (e, d.render)
    | .error _ => none
  let telling := fun ((e, r) : String × String) => (e.splitOn "[]").length == 1 && r != "[]"
  match runs.find? telling with
  | some ex => some ex
  | none => runs.head?

def partsLine (c : Coord) : String :=
  let q := if c.quality.isNone then "no final · bare" else s!"{jamoOfQuality c.quality} {qualityMeaning c.quality}"
  s!"{jamoOfFamily c.family} {c.family.name} · {jamoOfVowel c.vowel} {vowelMeaning c.vowel} · {q}"

def options (items : List (String × String)) : String := " · ".intercalate (items.map fun (j, m) => s!"{j} {m}")

/-- The finals that would complete an open syllable, each with its gloss. -/
def finalOptions (c : Coord) : String :=
  options ((finalsOf c.family c.vowel).map fun q => (jamoOfQuality (some q), gloss { c with quality := some q }))

def startLines : List String :=
  ["a syllable starts with a family: " ++
    options (familiesInJamoOrder.map fun f => (jamoOfFamily f, f.name)),
   "glued syllables make a word that runs left to right (닫닥: sum, then max); a value before a dot pipes into one (xs.닫닥)",
   "click a jamo below or type · Enter runs · ↑↓ history · backspace takes a syllable apart · Ctrl-D quits"]

/-- The explainer for one Hangul character, given its example (if any). -/
def explainChar (ch : Char) (example_ : Option (String × String)) : List String :=
  let exLine := example_.map fun (e, r) => s!"example  {e}  ⇒  {r}"
  if let some f := familyOfJamo ch then
    [s!"{ch}  {f.name}: {familyMeaning f}",
     "next, a vowel says what it runs over: " ++
       options ((vowelsOf f).map fun v => (jamoOfVowel v, vowelMeaning v))]
  else if (medialIndexOf ch).isSome then
    let v := (medialIndexOf ch).bind vowelOfMedial
    [s!"{ch}  " ++ (v.map vowelMeaning |>.getD "a vowel with no lattice meaning"),
     "a vowel follows a family's initial: click or type an initial first"]
  else if (initialIndexOf ch).isSome || (finalIndexOf ch).isSome then
    [s!"{ch} starts no family", "the families: " ++ options (familiesInJamoOrder.map fun f => (jamoOfFamily f, f.name))]
  else match decode ch with
  | none => [s!"{ch} is not a Garo syllable: its initial, vowel or final has no lattice meaning (§3)"]
  | some c =>
    match cellOf c, c.quality with
    | .refused _ why, none =>
      [s!"{ch}  {partsLine c}", s!"the bare form is not minted: {why}"] ++
        (if (finalsOf c.family c.vowel).isEmpty then [] else ["next, a final completes it: " ++ finalOptions c])
    | .refused _ why, some _ => [s!"{ch}  {partsLine c}", s!"not minted: {why}"]
    | .minted _, _ =>
      let row := Signatures.rowOf c
      let use := row.map fun r => s!"use      {r.form}" ++ (if r.param == "—" then "" else s!"   p: {r.param}")
      let types := row.map fun r => [s!"arrays   {r.arrays}", s!"table    {r.table}"]
      let completes := if c.quality.isNone && !(finalsOf c.family c.vowel).isEmpty
        then ["or a final completes it: " ++ finalOptions c] else []
      -- What may be glued next (D112), so the explainer agrees with the bar.
      let next := match cellOf c with
        | .minted form =>
          if form.operand then
            [s!"its F: a symbol, block or group glued directly before {ch} is F alone (+{ch}); otherwise F is the whole word before {ch} (깃닫{ch})"] ++
              (if c.quality.isSome then [s!"next: a space, then two inputs, or glue an open syllable to make {ch} its F"] else [])
          else if form.params > 0 && form.data == 1 then
            [s!"next: its parameter, glued ({ch}p); spaced ({ch} p) only when {ch} stands alone, not inside a word"]
          else if form.params > 0 && form.data == 2 then [s!"next: its parameter, then two inputs: {ch} p x y"]
          else if form.params > 0 then [s!"next: its parameter; {ch} p is a value"]
          else if form.data == 1 then
            [s!"next: glue a syllable and the word runs {ch} first, then it; or a space, then the data"]
          else [s!"next: a space, then two inputs ({ch} x y), or glue an open syllable to make {ch} its F ({ch}다: reduce by {ch})"]
        | .refused _ _ => []
      let next := next ++ completes
      [s!"{ch}  {gloss c}", partsLine c] ++ use.toList ++ types.getD [] ++
        [s!"core     {(termOf c).show}"] ++ exLine.toList ++ next

/-- Whether a character gets its own explainer. -/
def isHangul (ch : Char) : Bool :=
  isHangulSyllable ch || (initialIndexOf ch).isSome || (medialIndexOf ch).isSome || (finalIndexOf ch).isSome

/-- The Hangul the explainer is about: the nearest before the cursor, so a
syllable stays explained while its arguments are typed; else the first after
it. -/
def focusOf (l : Line) : Option Char :=
  match (l.chars.take l.cursor).reverse.find? isHangul with
  | some ch => some ch
  | none => (l.chars.drop l.cursor).find? isHangul

def familiesLine : String := "families: " ++ options (familiesInJamoOrder.map fun f => (jamoOfFamily f, f.name))

/-! ### Run order

A glued word runs left to right while words apply right to left (D112), so a
space can reverse a program without an error: `갇b2깃샂암0 y` adds b2 first,
`갇b2 깃샂암0 y` last. The explainer shows the order a word's steps run in. -/

/-- Where the explainer's focus sits: the nearest Hangul before the cursor,
else the first after it. -/
def focusIndexOf (l : Line) : Option Nat :=
  match (List.range l.cursor).reverse.find? fun i => (l.chars[i]?.map isHangul).getD false with
  | some i => some i
  | none => ((List.range (l.chars.length - l.cursor)).map (· + l.cursor)).find? fun i =>
      (l.chars[i]?.map isHangul).getD false

/-- The line's runs of glued characters, as index ranges. A space inside
brackets, braces or parentheses does not end a run: `망[2, 2]닫` is one. -/
def gluedRuns (cs : List Char) : List (Nat × Nat) := Id.run do
  let mut out : List (Nat × Nat) := []
  let mut start := 0
  let mut depth := 0
  for (c, i) in cs.zip (List.range cs.length) do
    if c == '[' || c == '(' || c == '{' then depth := depth + 1
    else if (c == ']' || c == ')' || c == '}') && depth > 0 then depth := depth - 1
    else if c == ' ' && depth == 0 then
      if i > start then out := out ++ [(start, i)]
      start := i + 1
  if cs.length > start then out := out ++ [(start, cs.length)]
  return out

def isMathSymbol (c : Char) : Bool := "+-×÷⌈⌊<>≤≥=≠".toList.contains c

/-- A run's steps, in the order they run: a Hangul syllable starts a step,
what follows it is its parameter, a dot separates steps, and a symbol, block
or group before an open syllable joins that syllable's step (`+다`). What is
inside brackets belongs to the step it is in. -/
def runSteps (run : List Char) : List String := Id.run do
  let mut steps : List String := []
  let mut cur : List Char := []
  let mut hasSyl := false
  let mut depth := 0
  let mut prev : Char := ' '
  for (c, k) in run.zip (List.range run.length) do
    -- A dot between digits is a decimal point, part of a parameter (`긷0.5`).
    let decimal := c == '.' && prev.isDigit && ((run[k + 1]?).map Char.isDigit).getD false
    if depth > 0 || decimal then
      cur := cur ++ [c]
      if c == '[' || c == '(' || c == '{' then depth := depth + 1
      else if (c == ']' || c == ')' || c == '}') && depth > 0 then depth := depth - 1
    else if c == '.' then
      if !cur.isEmpty then steps := steps ++ [String.ofList cur]
      cur := []
      hasSyl := false
    else if isHangulSyllable c then
      if hasSyl then
        steps := steps ++ [String.ofList cur]
        cur := [c]
      else cur := cur ++ [c]
      hasSyl := true
    else if (c == '{' || c == '(' || (isMathSymbol c && !(c == '-' && isHangulSyllable prev))) && hasSyl then
      -- An operand for the next open syllable starts a new step (`긱0+다`).
      steps := steps ++ [String.ofList cur]
      cur := [c]
      hasSyl := false
      if c == '{' || c == '(' then depth := 1
    else
      cur := cur ++ [c]
      if c == '[' || c == '(' || c == '{' then depth := 1
    prev := c
  if !cur.isEmpty then steps := steps ++ [String.ofList cur]
  return steps

/-- "runs left to right: 긎 → 닫 → 가" for the word the explainer is about,
when it has two or more steps. -/
def runOrderLine (l : Line) : Option String := do
  let i ← focusIndexOf l
  let (a, b) ← (gluedRuns l.chars).find? fun (a, b) => a ≤ i && i < b
  let steps := runSteps ((l.chars.drop a).take (b - a))
  if steps.length < 2 then none
  else some ("this word runs left to right: " ++ " → ".intercalate steps)

end Cli
