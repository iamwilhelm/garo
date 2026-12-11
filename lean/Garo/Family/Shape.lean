import Garo.Core.Term

/-
Shape (ㅁ): change an array's extent or dimensionality, never its elements
(§3.1). The vowel names the axis: the last (ㅏ), the first (ㅓ), or the array as
its flat run of elements (ㅡ). The final names the change (D49):

  막 p  pad the axis to length p, with absent cells
  만 p  trim the axis to length p
  맏    merge two axes into one (ㅏ the last two, ㅓ the first two, ㅡ all)
  맘 p  tile p times along the axis
  맛    transpose (ㅏ the last two axes, ㅓ the first two, ㅡ all, reversed)
  망 d  split the axis into the dims d (ㅡ: reshape the flat elements to d)

NOTE: pad, trim and tile are gathers along the axis, at positions computed
from its length: pad reads past the end (where a gather gives absent cells,
not zeros, D49.2: `깊 0 (막 p x)` writes the zero padding visibly), trim reads
a prefix, tile reads the positions round again. Merge, split and transpose
are maps of the axes themselves. Extents are exact (D49.3): pad cannot
shorten, trim cannot lengthen, a split must use every element; each mismatch
is a `domain` error rather than a silent no-op or APL's cycling fill.
-/
namespace Garo.Shape

def cell (v : Vowel) (q : Option Quality) : Cell :=
  match v with
  | .elem => .refused .illegal "§3.2: shape with ㅣ is invalid (elements have no shape)"
  | .outer | .inner => .refused .unminted "D49.5: unsqueeze is a split (망 [1, n] x) and squeeze a merge (먿 m)"
  -- Reshape by key (D65): 맴 pivots, F매 pivots folding a pair's values,
  -- 맷 unpivots. The rest of the row stays empty until earned.
  | .keyed =>
    match q with
    | some .cardinality | some .flip => .minted .withParam
    | none => .minted { operand := true, params := 1 }
    | some _ => .refused .unminted "D65: reshape by key is 맴 (pivot), F매 (pivot, folding) and 맷 (unpivot)"
  | .grouped => .refused .unminted "§3.2 marks shape + ㅔ \"~\" (reshape per group): empty until earned"
  | .ranked => .refused .deferred "D129: ㅢ is unassigned; rank is the combinator F'k (§5.2.2), and what ㅢ means is open"
  | .whole | .trailing | .leading =>
    match q with
    | none => .refused .unresolved "D49.5: the bare form 마 permutes named axes, which is §8's design"
    | some .greater | some .lesser | some .cardinality | some .balanced => .minted .withParam
    | some .additive | some .flip => .minted .complete
    | some .absence => .refused .unminted "D49.2: padding already adds absent cells; shape needs no ㅍ"
    | some _ => .refused .unminted "§3.3: shape has no syllable for this final"

open Core Term

def alongAxis (v : Vowel) (k : Positions) : Term :=
  .gather (.axis v) (.data 0) (.positions k .param (.axis v) (.data 0))

/-- What shape means on a table (§2.2.1): its rows pad, trim and tile like a
matrix's; its first p columns are kept by name. Padding or tiling columns
would invent names, and rows and columns are not interchangeable, so merging,
splitting and transposing a table are type errors (D63). -/
def onTable (v : Vowel) (q : Option Quality) : Term → Term :=
  match v, q with
  | .leading, some .greater | .leading, some .lesser | .leading, some .cardinality => id
  | .trailing, some .lesser => id
  | .trailing, some .greater | .trailing, some .cardinality =>
    .require (.noTable 0 "padding or tiling a table's columns would invent their names (D63): make the columns, then join them")
  | _, _ => .require (.noTable 0 "a table's rows and columns are not interchangeable, so it cannot merge, split or transpose (D63); convert to a matrix first (§2.2.2)")

def desugar (v : Vowel) (q : Option Quality) : Term :=
  if v == .keyed then
    match q with
    | some .flip => .unpivot .param (.data 0)
    | some _ => .pivot (.final .cardinality) .param (.data 0)
    | none => .pivot .operand .param (.data 0)
  else
  onTable v q <| .require (.hasAxis "shape" 0) <|
    match q with
    | some .greater => alongAxis v .pad
    | some .lesser => alongAxis v .trim
    | some .cardinality => alongAxis v .tile
    | some .additive => .axes .merge v (.data 0)
    | some .balanced => .axes .split v (.data 0)
    | some .flip => .axes .transpose v (.data 0)
    | _ => .refuse .unminted "no shape change for this final"

end Garo.Shape
