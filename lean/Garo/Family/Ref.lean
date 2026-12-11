import Garo.Core.Term

/-
Ref (ㅇ): reach in and pick (§3.1). The final ㅁ ("exact": the nth) picks by
position; the vowel names the axis (D50):

  엄 n x    the nth item along the leading axis (a matrix's row n)
  암 n x    the nth element of each row (a matrix's column n)
  음 n x    the nth element of the flat run
  앰 q k d  the item of d whose key in k is q

NOTE: ref is the core's gather with positions the program writes. Picking
along an axis takes the nth element of every lane along it, just as a reduce
collapses every lane, which is why 엄 on a matrix gives a row: each column (a
lane along the leading axis) gives up its nth element. A vector of positions
gathers, and its shape takes the axis's place. A position that is not in the
array gives absence (D38 §1: a lookup that finds nothing is an expected
failure), and a lookup by key is a gather at the keys' positions.
-/
namespace Garo.Ref

def cell (v : Vowel) (q : Option Quality) : Cell :=
  match v with
  | .elem => .refused .unminted "D50.5: an element is not a lane, so it has nothing to pick from; a vector of positions already picks per element"
  | .outer | .inner => .refused .illegal "§3.2: ref with ㅗ or ㅜ is invalid"
  | .grouped =>
    if q == some .cardinality then .minted .withParam
    else .refused .unminted "D56: picking from each group is 엠 n g"
  | .ranked => .refused .deferred "D129: ㅢ is unassigned; rank is the combinator F'k (§5.2.2), and what ㅢ means is open"
  | .keyed =>
    match q with
    | some .cardinality => .minted { params := 1, data := 2 }
    | none => .refused .unminted "D58: lookup by key is 앰; projection by a function is 어 (D55)"
    | some _ => .refused .unminted "§3.3: ref has no syllable for this final"
  | .whole | .trailing | .leading =>
    match q with
    | some .cardinality => .minted .withParam
    | none => .refused .unminted "D63.4: F of each row is map's 가 (F가 t), so the bare ref form is unminted"
    | some .greater | some .lesser => .refused .unminted "§3.3, D15: deleted (duplicated 닥/닺)"
    | some _ => .refused .unminted "§3.3: ref has no syllable for this final"

open Core Term

def desugar (v : Vowel) (q : Option Quality) : Term :=
  match v, q with
  -- 앰 q k d: the item of d whose key in k is q (D50.4).
  | .keyed, _ =>
    .require (.keyVector 0) <| .require .keysMeetParam <| .require (.hasAxis "a lookup" 1) <| .require .oneKeyPerItem
      (.gather .leading (.data 1) (.lookup .param (.data 0)))
  -- 엠 n g: the nth of each group, as a table {key, value} (D56.2).
  | .grouped, _ =>
    .require (.valueGroups 0) (.each (.groups .table) (.gather (.axis .leading) .unit .param) (.data 0))
  | _, none => .refuse .unminted "D63.4: F of each row is map's 가"
  -- 엄 / 암 / 음 n x: along the vowel's axis; a table's rows (D55.3).
  | _, some _ => .require (.notGroups 0) <| .require (.hasAxis "ref" 0) (.gather (.axis v) (.data 0) .param)

end Garo.Ref
