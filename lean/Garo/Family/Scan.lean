import Garo.Family.Reduce

/-
Scan (ㄹ): each output is the aggregation of everything up to that point
(§3.1). 랃 = running sum, 락 = running max, 란 = running min, 랄 = running
product, 람 = running count, 랑 = running mean, 라 = running fold.

ㅏ runs along each row, ㅓ down each column, ㅡ through the flat row-major order.
The shape never changes.
-/
namespace Garo.Scan

def cell (v : Vowel) (q : Option Quality) : Cell :=
  match v with
  | .elem => .refused .illegal "§3.2: scan with ㅣ is invalid"
  | .outer => .refused .illegal "§3.2: scan with ㅗ is invalid"
  | .inner => .refused .illegal "§3.2: scan with ㅜ is invalid"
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
    | some .flip => .refused .unminted "D45: 랏 is retired; it named no aggregation. A reverse scan is 삿 (랃 (삿 x))"
    | some .index => .refused .unminted "§3.3: scan has no ㅈ syllable"
    | some .absence => .refused .unminted "D42: scan + ㅍ is the documented gap (running aggregates over gaps)"
    | some _ => .minted .complete

open Core Term Reduce

def desugar (v : Vowel) (q : Option Quality) : Term :=
  let body := Term.agg (foldOf q) .prefix .unit
  match v with
  | .grouped => .require (.valueGroups 0) (.each (.groups .inPlace) body (.data 0))
  | .keyed => .require (.foldApplies (foldOf q) 1) <| .require .keyedRows (.each (.groups .inPlace) body keyedGroups)
  | _ => .require (.hasAxis "scan" 0) (.each (.lanes v) body (.data 0))

end Garo.Scan
