import Garo.Core.Term

/-
Reduce (ㄷ): collapse each unit to one value (§3.1). 닫 = sum, 닥 = max,
단 = min, 달 = product, 담 = count, 당 = mean, 다 = fold by a function.

ㅏ collapses each row, ㅓ each column, ㅡ everything: `듣 [[1, 2], [3, 4]]` is
10, a scalar from a matrix. §5.2's "n → n−1" holds for ㅏ and ㅓ; ㅡ goes to
rank 0 (D45, by §3.2's "total over all elements").

NOTE: reduce, scan (ㄹ) and local (ㅎ) are one core operation, aggregating
a lane along a relation (Core/Fold.lean): every element to one output here,
each prefix for scan, each window for local. The vowel names the lanes; the
final names the monoid, or the bare form folds with the operand. Grouped (ㅔ)
forms aggregate each group of value groups; keyed (ㅐ) forms group by the key
in hand first, so keyed_f key data = grouped_f (data[첮 key data]) holds by
construction (§6.7, D56.5).
-/
namespace Garo.Reduce

def cell (v : Vowel) (q : Option Quality) : Cell :=
  match v with
  | .elem => .refused .illegal "§3.2: reduce with ㅣ is invalid (scalars can't reduce)"
  | .outer => .refused .illegal "§3.2: reduce with ㅗ is invalid"
  | .inner =>
    if q == some .additive then .minted { data := 2 }
    else .refused .unminted "D54: only the inner product 둗 (sum of products) is minted on ㅜ; another reduction or pairing would need two function operands (D14)"
  | .keyed =>
    match q with
    | none => .minted .bareDyadic
    | some .flip | some .index | some .absence => .refused .unminted "D56: the keyed form exists for the aggregation finals only"
    | some _ => .minted { data := 2 }
  | .grouped =>
    match q with
    | none => .minted .bare
    | some .flip | some .index | some .absence => .refused .unminted "D56: the grouped form exists for the aggregation finals only"
    | some _ => .minted .complete
  | .ranked => .refused .deferred "D129: ㅢ is unassigned; rank is the combinator F'k (§5.2.2), and what ㅢ means is open"
  | .whole | .trailing | .leading =>
    match q with
    | none => .minted .bare
    | some .flip => .refused .unminted "§3.3: reduce has no ㅅ syllable (\"use ㅓ vowel for other direction\")"
    | some .index => .refused .unminted "D45: 닺 is retired; ㅈ cannot also say which extremum. Arg-max is the first entry of a descending grade"
    | some .absence => .refused .unminted "D42: reduce + ㅍ is displaced; sum the present elements with 닫 (닢 x)"
    | some _ => .minted .complete

open Core Term

/-- The monoid: the final's, or the operand's for a bare form. -/
def foldOf (q : Option Quality) : Fold := q.elim .operand .final

/-- The keyed (ㅐ) forms' groups: data 1 grouped by the keys in data 0. -/
def keyedGroups : Term := .groupsOf (.partition .byValue (.data 0)) (.data 1)

def desugar (v : Vowel) (q : Option Quality) : Term :=
  let one := Term.agg (foldOf q) .all .unit
  match v, q with
  -- 둗 A B: each row of A with each column of B, the exact sum of products (D54).
  | .inner, _ => .pairs .lanes (.agg (.final .additive) .all (.pointwise .mul .unit .other)) (.data 0) (.data 1)
  -- 뎀 counts a bare partition's groups too (§6.7: 댐 key t = 뎀 (첮 key t)).
  | .grouped, some .cardinality => .each (.groups .table) one (.data 0)
  | .grouped, _ => .require (.valueGroups 0) (.each (.groups .table) one (.data 0))
  | .keyed, some .cardinality => .require .keyedRows (.each (.groups .table) one keyedGroups)
  -- The aggregation's type before the keys are counted (§5.12).
  | .keyed, _ => .require (.foldApplies (foldOf q) 1) <| .require .keyedRows (.each (.groups .table) one keyedGroups)
  | _, _ => .require (.hasAxis "reduce" 0) (.each (.lanes v) one (.data 0))

end Garo.Reduce
