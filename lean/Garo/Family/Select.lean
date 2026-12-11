import Garo.Core.Term

/-
Select (ㄴ): keep or drop units (§3.1). The vowel names the units: elements of
a vector (ㅣ), rows of a matrix (ㅏ), columns of a matrix (ㅓ). The final names
the criterion (D47):

  닉 p  above p           닌 p  below p
  닏 p  running sum < p   닐 p  running product < p
  님 p  the first p       닝 p  within p σ of the mean
  닢    present           F니   F returns true
  닞    the positions of the true elements of a Bool vector

NOTE: select is a gather at the positions of the true elements of a
criterion (§6.7: "indexing by where = filtering"), so every final is a
criterion written in the other families' terms: 닉 p is the pointwise x > p,
닏 p is the running sum (scan's prefix) below p, 님 n the first n positions.
A criterion that comes out absent is an error, not a silent drop (D47.5):
the program says whether an absent element is skipped (닢) or filled (깊)
first. And select never makes a ragged array: elements are selected from a
vector, rows and columns from a matrix (D47.6). A table's units are its
rows, as records (D55.1).
-/
namespace Garo.Select

def scalarOnly : Cell :=
  .refused .unminted "D47.6: this criterion compares a scalar, and a row or column is not one; use a predicate that returns one Bool per unit"

def cell (v : Vowel) (q : Option Quality) : Cell :=
  match v with
  | .elem =>
    match q with
    | none => .minted .bare
    | some .flip => .refused .unminted "D47.4: a complete syllable has no criterion for ㅅ to flip; write {깃 (x > 3)}니"
    | some .index | some .absence => .minted .complete
    | some _ => .minted .withParam
  | .trailing | .leading =>
    match q with
    | none => .minted .bare
    | some .cardinality => .minted .withParam
    | some .absence => .minted .complete
    | some _ => scalarOnly
  | .whole => .refused .unminted "§3.2 marks select + ㅡ (keep or drop the whole array) \"~ niche\": empty until earned"
  | .outer | .inner => .refused .illegal "§3.2: select with ㅗ or ㅜ is invalid"
  | .keyed =>
    match q with
    | none => .minted .bareDyadic
    -- 냄 p k d: the items whose key is one of p, SQL's WHERE IN (D75).
    | some .cardinality => .minted { params := 1, data := 2 }
    | some _ => .refused .unminted "D56, D75: keyed select is the bare form `F내 k d`, or membership, `냄 p k d`"
  | .grouped => if q.isNone then .minted .bare else .refused .unminted "D56: grouped select is the bare form, `F네 g`"
  | .ranked => .refused .deferred "D129: ㅢ is unassigned; rank is the combinator F'k (§5.2.2), and what ㅢ means is open"

open Core Term

/-- The items (elements, a table's rows) of x where the criterion is true. -/
def keep (criterion : Term) : Term := .gather .leading (.data 0) (.whereTrue criterion)

-- A budget take (D110): the leading items while every running total stays
-- below p, so it stops at the first overrun. The mask is the running total
-- below p, then its running min, which on Bools is a running AND: once false
-- it stays false. `닏 2 [3, -2, 1]` is `[]`, since the first item overruns.
def below (running : Quality) : Term :=
  .require .scalarParam (.require .presentParam (keep
    (.agg (.final .lesser) .prefix (.pointwise .lt (.agg (.final running) .prefix (.data 0)) .param))))

-- An absent p makes every criterion absent, an error whatever the data
-- (D47.5), so p must be present before any element is compared, an empty
-- array included (D108).
def elementCriterion : Option Quality → Term
  | none => keep (.each .items (.oneBool (.call1 .unit)) (.data 0))
  | some .greater => .require .scalarParam (.require .presentParam (keep (.pointwise .gt (.data 0) .param)))
  | some .lesser => .require .scalarParam (.require .presentParam (keep (.pointwise .lt (.data 0) .param)))
  | some .additive => below .additive
  | some .multiplicative => below .multiplicative
  | some .cardinality => .gather .leading (.data 0) (.positions .first .param .leading (.data 0))
  | some .balanced => keep (.withinSd .param (.data 0))
  | some .absence => keep (.each .items (.ufn .complete .unit) (.data 0))
  -- 닞: the positions themselves (D47.3).
  | some .index => .whereTrue (.data 0)
  | some _ => .refuse .unminted "no select criterion for this final"

/-- Rows (ㅏ) or columns (ㅓ) of a matrix, gathered along the axis they are numbered by. -/
def laneCriterion (v : Vowel) : Option Quality → Term
  -- A table's row is a record (D63.1), so ㅏ's units are `rows`.
  | none =>
    let units := if v == .trailing then Units.rows else .lanes v
    .gather (.frame v) (.data 0) (.whereTrue (.each units (.oneBool (.call1 .unit)) (.data 0)))
  | some .cardinality => .gather (.frame v) (.data 0) (.positions .first .param (.frame v) (.data 0))
  | some .absence =>
    let units := if v == .trailing then Units.rows else .lanes v
    .gather (.frame v) (.data 0) (.whereTrue (.each units (.ufn .complete .unit) (.data 0)))
  | some _ => .refuse .unminted "no row criterion for this final"

/-- Keeping a table's columns by their values would make the schema depend
on the data (D64.2); keeping cells would be ragged (D47.6). -/
def onTable (v : Vowel) (q : Option Quality) : Term → Term :=
  match v, q with
  | .elem, _ => .require (.noTable 0 "select with ㅣ keeps cells, and a table's cells kept would be ragged (D47.6): keep its rows with ㅏ (나 F t, 남 n t, 낲 t), D63.4")
  | .leading, some .cardinality => id
  | .leading, _ => .require (.noTable 0 "keeping a table's columns by their values would make its schema depend on the data (D64.2): keep columns by position (넘 n t) or by name (암 names t)")
  | _, _ => id

/-- A bare select's criterion takes one argument, so a primitive is a type
error before any unit (§5.12). -/
def desugar (v : Vowel) (q : Option Quality) : Term :=
  (if q.isNone then .require .unaryOperand else id) <|
  match v with
  -- `F네 g`: the groups for which F of the group's values is true (SQL's HAVING).
  | .grouped =>
    .require (.valueGroups 0)
      (.gather .leading (.data 0) (.whereTrue (.each (.groups .vector) (.oneBool (.call1 .unit)) (.data 0))))
  -- `냄 p k d`: the items of d whose key is one of p (D75): WHERE col IN p,
  -- and WHERE col = v when p is one value.
  | .keyed =>
    if q == some .cardinality then
      .require .noAbsentParam <| .require (.keyVector 0) <| .require .keysMeetParam <| .require .keyedRows
        (.gather .leading (.data 1) (.whereTrue (.memberOf (.data 0) .param)))
    else
  -- `F내 k d`: the items of d whose key passes F (D56.5).
    .require (.array 0) <| .require .keyedRows
      (.gather .leading (.data 1) (.whereTrue (.each .items (.oneBool (.call1 .unit)) (.data 0))))
  | .elem => onTable v q (.require (.selectable 0) (.require (.vectorOrTable 0) (elementCriterion q)))
  | _ => onTable v q (.require (.selectable 0) (.require (.matrix 0) (laneCriterion v q)))

end Garo.Select
