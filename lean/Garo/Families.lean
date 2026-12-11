import Garo.Family.Reduce
import Garo.Family.Scan
import Garo.Family.Map
import Garo.Family.Select
import Garo.Family.Order
import Garo.Family.Shape
import Garo.Family.Ref
import Garo.Family.Generate
import Garo.Family.Local
import Garo.Family.Lift
import Garo.Family.Group
import Garo.Family.Combine

/-
The registry: every coordinate's cell, and the one dispatch from a minted
cell to its family's code. A coordinate reaches a family only through these
two functions, so the cell tables and the spec's §3.2/§3.3 tables can be
compared line by line.
-/
namespace Garo

def cellOf (c : Coord) : Cell :=
  if c.vowel == .ranked then
    .refused .deferred "D129: ㅢ is unassigned, so no ㅢ syllable is minted; rank is the combinator F'k (§5.2.2), and what ㅢ means is open"
  else
    match c.family with
    | .reduce => Reduce.cell c.vowel c.quality
    | .scan => Scan.cell c.vowel c.quality
    | .map => Map.cell c.vowel c.quality
    | .select => Select.cell c.vowel c.quality
    | .order => Order.cell c.vowel c.quality
    | .shape => Shape.cell c.vowel c.quality
    | .ref => Ref.cell c.vowel c.quality
    | .generate => Generate.cell c.vowel c.quality
    | .local_ => Local.cell c.vowel c.quality
    | .lift => Lift.cell c.vowel c.quality
    | .group => Group.cell c.vowel c.quality
    | .combine => Combine.cell c.vowel c.quality

/-- A minted cell's meaning: the core term its family's table gives it
(Core/Term.lean). Refused cells never reach here; `cellOf` stops them. -/
def termOf (c : Coord) : Core.Term :=
  match c.family with
  | .reduce => Reduce.desugar c.vowel c.quality
  | .scan => Scan.desugar c.vowel c.quality
  | .local_ => Local.desugar c.vowel c.quality
  | .map => Map.desugar c.vowel c.quality
  | .select => Select.desugar c.vowel c.quality
  | .ref => Ref.desugar c.vowel c.quality
  | .order => Order.desugar c.vowel c.quality
  | .lift => Lift.desugar c.vowel c.quality
  | .group => Group.desugar c.vowel c.quality
  | .combine => Combine.desugar c.vowel c.quality
  | .shape => Shape.desugar c.vowel c.quality
  | .generate => Generate.desugar c.vowel c.quality

/-- Apply a minted cell: evaluate its term on the syllable's arguments. A cell
takes exactly its form's data, so a unary syllable used as a function on two
arguments is a type error rather than ignoring one (§5.5). -/
def applyCell (c : Coord) (a : Args) : R Datum := do
  if let .minted form := cellOf c then
    unless a.data.length == form.data do
      fail .typeErr s!"this syllable takes {form.data} data argument{if form.data == 1 then "" else "s"}, not {a.data.length}"
  -- Data with no type yet (`[]`, `[`none]`) takes a typed parameter's type,
  -- as a side with none takes the other's (D108): `닉 `a []` keeps Syms. A
  -- count, position or shape parameter is an Int, the type it reads as anyway.
  let a := match a.params with
    | p :: _ =>
      if p.typed then
        { a with data := a.data.map fun
          | .arr x => if x.typed then .arr x else .arr { x.coerceTo p.ty with typed := true }
          | .table t => .table { t with cols := t.cols.map fun (n, c) =>
              (n, if c.typed then c else { c.coerceTo p.ty with typed := true }) }
          | d => d }
      else a
    | [] => a
  Core.run (termOf c) a

end Garo
