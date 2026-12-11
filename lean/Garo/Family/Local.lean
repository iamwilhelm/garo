import Garo.Family.Reduce

/-
Local (ㅎ): aggregate over a sliding window (§3.1). 학 w max, 한 w min, 핟 w
sum, 할 w product, 함 w count, 항 w mean (a moving average), `F하 w` a fold
with F; w is the window size. ㅏ slides along each row, ㅓ down each column.

NOTE: output i aggregates the w elements ending at i, so the shape is kept
(§5.2) and only the past is used (D52.1). The first w − 1 outputs have no
full window and are absent (D52.2): aggregating fewer elements would answer
a different question silently, and a fill value would be invented data.
-/
namespace Garo.Local

def cell (v : Vowel) (q : Option Quality) : Cell :=
  match v with
  | .trailing | .leading =>
    match q with
    | none => .minted { operand := true, params := 1 }
    | some .flip => .refused .unminted "§3.3: local has no ㅅ syllable (\"use ㅓ vowel for other direction\")"
    | some .index => .refused .unminted "§3.3: local has no ㅈ syllable"
    | some .absence => .refused .unminted "D42: local + ㅍ is the documented gap (rolling over gaps)"
    | some _ => .minted .withParam
  | .outer => .refused .unminted "D52.4: the 2D window is \"~\" niche; earned, it would take (h, w)"
  | .whole => .refused .unminted "§3.2 marks local + ㅡ (a window over the flat array) \"~ niche\""
  | .elem => .refused .illegal "§3.2: local with ㅣ is invalid"
  | .inner => .refused .illegal "§3.2: local with ㅜ is invalid"
  | .keyed =>
    match q with
    | none => .minted { operand := true, params := 1, data := 2 }
    | some .flip | some .index | some .absence => .refused .unminted "D56: the keyed window exists for the aggregation finals only"
    | some _ => .minted { params := 1, data := 2 }
  | .grouped =>
    match q with
    | none => .minted { operand := true, params := 1 }
    | some .flip | some .index | some .absence => .refused .unminted "D56: the grouped window exists for the aggregation finals only"
    | some _ => .minted .withParam
  | .ranked => .refused .deferred "D129: ㅢ is unassigned; rank is the combinator F'k (§5.2.2), and what ㅢ means is open"

open Core Term Reduce

def desugar (v : Vowel) (q : Option Quality) : Term :=
  let body := Term.agg (foldOf q) .window .unit
  -- The window size is checked before the keys or the data (§5.12).
  .require (.countParam 1) <|
  match v with
  | .grouped => .require (.valueGroups 0) (.each (.groups .inPlace) body (.data 0))
  | .keyed => .require (.foldApplies (foldOf q) 1) <| .require .keyedRows (.each (.groups .inPlace) body keyedGroups)
  | _ => .require (.hasAxis "local" 0) (.each (.lanes v) body (.data 0))

end Garo.Local
