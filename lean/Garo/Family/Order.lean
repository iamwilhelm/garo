import Garo.Core.Term

/-
Order (ㅅ): rearrange the elements of each unit, keeping the shape (§3.1,
§5.2). Units: within each row (ㅏ), each column (ㅓ), the flat array (ㅡ). The
final names the arrangement (D48):

  산  ascending        삭  descending       삿  reverse what is there
  샂  the ascending grade (the positions that would sort)
  F사 sort by a comparison: x goes before y when F x y is true

On the keyed vowel the order comes from a second array: 샌 k d and 색 k d sort
d by the keys k, and `F새 k d` by a comparison on the keys.

NOTE: a sort is a gather along a grade (the positions that would sort), so
this family is the core's `grade` (Index.lean, one stable sort for all of
them, D48.1) and `gather`, per unit. Sorting by keys gathers the data at the
keys' grade; reversing gathers at the positions last first.
-/
namespace Garo.Order

def cell (v : Vowel) (q : Option Quality) : Cell :=
  match v with
  | .elem =>
    if q == some .index then .minted .withParam
    else .refused .illegal "§3.2: order with ㅣ is invalid (scalars have no order); only the bins 싲 are minted here (D42 mint pass)"
  | .outer | .inner => .refused .illegal "§3.2: order with ㅗ or ㅜ is invalid"
  | .grouped =>
    match q with
    | some .greater | some .lesser => .minted .complete
    | _ => .refused .unminted "D56: sorting within groups is 섹 (descending) or 센 (ascending)"
  | .ranked => .refused .deferred "D129: ㅢ is unassigned; rank is the combinator F'k (§5.2.2), and what ㅢ means is open"
  | .keyed =>
    match q with
    | none => .minted .bareDyadic
    | some .greater | some .lesser => .minted { data := 2 }
    | some _ => .refused .unminted "D48.6: only ascending (샌) and descending (색) sorts by key are minted"
  | .whole | .trailing | .leading =>
    match q with
    | none => .minted .bare
    | some .greater | some .lesser | some .flip | some .index => .minted .complete
    | some .absence => .refused .unminted "D42: order + ㅍ is displaced; sort with a presence key"
    | some _ => .refused .unminted "§3.3: order has no syllable for this final"

open Core Term

/-- Each unit of x, rearranged by f: per lane (ㅏ ㅓ) or the flat run (ㅡ). -/
def perLane (v : Vowel) (f : Term) : Term :=
  .require (.hasAxis "order" 0) (.each (.lanes v) f (.data 0))

def sortedBy (c : Comparison) : Term := .gather .leading .unit (.grade c .unit)

def desugar (v : Vowel) (q : Option Quality) : Term :=
  match v, q with
  -- 싲 b x: each element's bin among ascending boundaries (D56.7).
  | .elem, _ => .bins .param (.data 0)
  -- 섹 g / 센 g: sort within each group, back in the rows' places (D56.3).
  | .grouped, some q => .require (.valueGroups 0) (.each (.groups .inPlace) (sortedBy (.final q)) (.data 0))
  | .grouped, none => .refuse .unminted "no grouped sort without a final"
  -- 샌 k d / 색 k d / F새 k d: d's items (a table's rows) at the keys' grade.
  | .keyed, q =>
    (if q.isNone then .require .comparisonOperand else id) <|
    .require (.keyVector 0) <| .require (.hasAxis "a keyed sort" 1) <| .require .oneKeyPerItem
      (.gather .leading (.data 1) (.grade (q.elim .operand .final) (.data 0)))
  | _, some .flip => perLane v (.gather .leading .unit (.positions .reversed .param .leading .unit))
  | _, some .index => perLane v (.grade (.final .lesser) .unit)
  | _, some q => perLane v (sortedBy (.final q))
  | _, none => .require .comparisonOperand (perLane v (sortedBy .operand))

end Garo.Order
