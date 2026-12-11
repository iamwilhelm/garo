import Garo.Core.Term

/-
Generate (ㅌ): make an array from a specification (§3.1). It takes a value
parameter, a count or a shape, and no data (D51):

  튿 dims  positions 0, 1, 2, … in row-major order (탇: along each row, 턷: along each column)
  특 dims  ones             튼 dims  zeros
  틈 n     the n×n identity  틀 (r, n)  1, r, r², …, n terms
  F트 n    F of each position

NOTE: most generators are other families applied to positions, and the
desugaring says so: F트 n is map's F기 over the positions, 탇 and 턷 number
each row or column as map's 갖 and 겆 would (D51.1), and 틀's powers are the
running product (scan) of 1, r, r, …. There is no random syllable. A random
value is not a function of the ground state (D30); randomness, like any other
outside source, enters through a ground table (the boundary doctrine), where
it is recorded data (D51.3).
-/
namespace Garo.Generate

def spec : Form := { params := 1, data := 0 }

def cell (v : Vowel) (q : Option Quality) : Cell :=
  match v with
  | .whole =>
    match q with
    | none => .minted { spec with operand := true }
    | some .additive | some .greater | some .lesser | some .cardinality | some .multiplicative => .minted spec
    | some .balanced => .refused .unminted "D51.3: a random value is not a function of the data (D30); randomness enters through a ground table"
    | some _ => .refused .unminted "§3.3: generate has no syllable for this final"
  | .trailing | .leading =>
    match q with
    | some .additive => .minted spec
    | some .balanced => .refused .unminted "D51.3: a random value is not a function of the data (D30); randomness enters through a ground table"
    | _ => .refused .unminted "D51.2: only positions have an axis pattern; fills, the identity and powers are minted on ㅡ"
  | .elem => .refused .unminted "§3.2 marks generate + ㅣ (a single scalar) \"~ niche\": empty until earned"
  | .inner => .refused .illegal "§3.2: generate with ㅜ is invalid"
  | .outer => .refused .unminted "D51.4: the outer-product structure (the identity) is minted once, as 틈"
  | .keyed => .refused .unminted "D58: a key-value table is written as a literal or made by keyed aggregation; generate + ㅐ is empty until earned"
  | .grouped => .refused .unminted "§3.2 marks generate + ㅔ \"~\": empty until earned"
  | .ranked => .refused .deferred "D129: ㅢ is unassigned; rank is the combinator F'k (§5.2.2), and what ㅢ means is open"

open Core Term

def desugar (v : Vowel) (q : Option Quality) : Term :=
  match v, q with
  | _, none => .require .unaryOperand (.each .elements (.call1 .unit) (.iota .param))
  -- 튿 탇 턷: the positions 0, 1, 2, … within each unit of an array of ones,
  -- the flat run (ㅡ), each row (ㅏ) or each column (ㅓ), as map's 긎 갖 겆 (D51.1).
  | _, some .additive => .each (.lanes v) (.ufn .positions .unit) (.constant (.int 1) .param)
  | _, some .greater => .constant (.int 1) .param
  | _, some .lesser => .constant (.int 0) .param
  | _, some .cardinality => .identity .param
  | _, some .multiplicative => .agg (.final .multiplicative) .prefix (.powersSeed .param)
  | _, some _ => .refuse .unminted "no generator for this final"

end Garo.Generate
