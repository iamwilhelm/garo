import Garo.Family.Reduce

/-
Map (ㄱ): apply a function to each unit (§3.1). The vowel names the unit
(Axis.lean); the final, or the glued operand, names the function (D46):

  긱 p  max(·, p)      긴 p  min(·, p)     긷 p  · + p       길 p  · × p
  김 p  p copies       깃    negate / NOT   깊 p  fill absent with p
  긍    normalize (on ㅡ ㅏ ㅓ)             긎    positions (on ㅡ ㅏ ㅓ)
  F기   F

On ㅗ (outer: every pair) and ㅜ (inner: corresponding elements) map takes two
arrays, and the two-argument finals take their second argument from the
second array: 곧 A B is the addition table, 굳 A B adds pairwise.

NOTE: map is the core's `each` with the final as the unit function. A unit's
result takes the unit's place (Core.eachUnit, the same assembly every family
uses). That one rule makes `{닫 x}가 m` equal 닫 m, keeps the shape when a
row maps to a row, and adds an axis when an element maps to a vector. It is
also why normalize and positions are not minted on ㅣ: an element alone has
no spread and no position (D46.4).
-/
namespace Garo.Map

def cell (v : Vowel) (q : Option Quality) : Cell :=
  match v with
  | .keyed => if q.isNone then .minted .bareDyadic else .refused .unminted "D56: keyed map is the bare form, `F개 k d`"
  | .grouped => if q.isNone then .minted .bare else .refused .unminted "D56: grouped map is the bare form, `F게 g`"
  | .ranked => .refused .deferred "D129: ㅢ is unassigned; rank is the combinator F'k (§5.2.2), and what ㅢ means is open"
  | .outer | .inner =>
    match q with
    | none => .minted .bareDyadic
    | some .greater | some .lesser | some .additive | some .multiplicative => .minted { data := 2 }
    | some .cardinality => .refused .unminted "D46.6: replicating by a second array would be ragged"
    | some .absence => .refused .unminted "D46.6: a pairwise fill (COALESCE) is empty until earned"
    | some _ => .refused .unminted "D46.6: this final takes one argument, and ㅗ/ㅜ combine two arrays"
  | .elem =>
    match q with
    | none => .minted .bare
    | some .balanced => .refused .unminted "D46.4: one element has no spread to normalize; normalize the whole array with 긍, each row with 강"
    | some .index => .refused .unminted "D46.4: one element has no position; 긎 numbers the flat array, 갖 each row"
    | some .flip => .minted .complete
    | some _ => .minted .withParam
  | .whole | .trailing | .leading =>
    match q with
    | none => .minted .bare
    | some .flip | some .balanced | some .index => .minted .complete
    | some _ => .minted .withParam

open Core Term Reduce

/-- The two-argument function a final names (D46.1). -/
def binaryOf : Quality → Option Prim
  | .greater => some .max
  | .lesser => some .min
  | .additive => some .add
  | .multiplicative => some .mul
  | _ => none

/-- What the final, or the operand, does to one unit. -/
def unitFn : Option Quality → Term
  | none => .call1 .unit
  | some .flip => .ufn .flip .unit
  | some .balanced => .ufn .normalize .unit
  | some .index => .ufn .positions .unit
  | some .cardinality => .replicate .param .unit
  | some .absence => .fill .param .unit
  | some q =>
    match binaryOf q with
    | some p => .pointwise p .unit .param
    | none => .refuse .unminted "no map function for this final"

/-- What the final, or the operand, does to a pair of elements (고, 구). -/
def pairFn : Option Quality → Term
  | none => .call2 .unit .other
  | some q =>
    match binaryOf q with
    | some p => .pointwise p .unit .other
    | none => .refuse .unminted "no two-argument map function for this final"

/-- A replicate's count and a fill's value are checked before any unit, so an
empty array cannot hide a wrong one (§5.12). -/
def paramGuard (v : Vowel) (q : Option Quality) (t : Term) : Term :=
  match q with
  | some .cardinality => .require (.countParam 0) t
  | some .absence => .require .presentParam t
  | some q =>
    -- A pointwise final's parameter meets the units' types and ranks first.
    match binaryOf q, v with
    | some p, .elem | some p, .whole | some p, .trailing | some p, .leading => .require (.pointwiseParam p v) t
    | _, _ => t
  | none => t

/-- A bare form applies F to one unit, except the pairs and dispatch, which
pass two arguments: there a primitive is a type error before any unit. -/
def operandGuard (v : Vowel) (q : Option Quality) (t : Term) : Term :=
  if q.isNone && !(v == .outer || v == .inner || v == .keyed) then .require .unaryOperand t else t

def desugar (v : Vowel) (q : Option Quality) : Term :=
  paramGuard v q <| operandGuard v q <|
  match v with
  | .outer => .pairs .outer (pairFn q) (.data 0) (.data 1)
  | .inner => .pairs .zip (pairFn q) (.data 0) (.data 1)
  -- `F게 g`: F of each group's values, as a table {key, value} (D56.2).
  | .grouped => .require (.valueGroups 0) (.each (.groups .table) (.call1 .unit) (.data 0))
  -- `F개 k d` is dispatch (§4.8, D73): F of each (key, group), §3.2's operand
  -- `Key → Group → r`, and each group's result back in its rows' places.
  | .keyed => .require .operandMeetsKeys <| .require .keyedRows (.each (.groups .inPlace) (.call2 .groupKey .unit) keyedGroups)
  | .elem => .each .elements (unitFn q) (.data 0)
  -- A final on ㅡ needs every cell as one array: a table's matrix (D63.1).
  | .whole => .each (if q.isNone then .whole else .flat) (unitFn q) (.data 0)
  -- `F가 t`: F of each row; on a table the row is a record (D63.1).
  | .trailing => if q.isNone then .require (.hasAxis "map" 0) (.each .rows (unitFn q) (.data 0))
    else .require (.hasAxis "map" 0) (.each (.lanes v) (unitFn q) (.data 0))
  | _ => .require (.hasAxis "map" 0) (.each (.lanes v) (unitFn q) (.data 0))

end Garo.Map
