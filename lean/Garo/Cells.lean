import Garo.Families

/-
The desugaring table, read back: every minted cell's core term (Families.termOf),
printed, checked for duplicates, and compared across vowels.

NOTE: two cells with the same term mean the same thing on every input, so a
duplicate is a cell principle 4 ("one cell per meaning that differs") says
should not be minted; `check.sh` fails on one. The composition report asks
D39's question of each family: does a final keep one term shape on every
vowel, once the vowel's own parts (its units, its axis, its guard, the keyed
vowel's grouping by the key in hand) are erased? A final that does not is a
place where the final's meaning depends on the vowel. That is a design fact
to know, not an error: map's finals, for instance, take their second
argument from the second array on ㅗ and ㅜ (D46.1).
-/
namespace Garo.Cells

open Core

def minted : List Coord :=
  Family.all.flatMap fun f => Vowel.all.flatMap fun v => (none :: Quality.all.map some).filterMap fun q =>
    let c : Coord := { family := f, vowel := v, quality := q }
    match cellOf c with
    | .minted _ => some c
    | .refused _ _ => none

def syllable (c : Coord) : String := (encode c).toString

def _root_.Garo.Vowel.name (v : Vowel) : String := medialJamo.getD v.medialIndex "?"
def _root_.Garo.Quality.name (q : Quality) : String := finalJamo.getD (finalIndex (some q)) "?"

/-! ### A compact notation for terms -/

def _root_.Garo.Core.Units.show : Units → String
  | .elements => "elements" | .lanes v => s!"lanes {v.name}" | .whole => "whole" | .items => "items" | .rows => "rows" | .flat => "flat"
  | .groups .table => "groups→table" | .groups .vector => "groups→vector" | .groups .inPlace => "groups→rows"

def _root_.Garo.Core.Along.show : Along → String
  | .leading => "leading" | .axis v => s!"axis {v.name}" | .frame v => s!"frame {v.name}"

/-- An enum's constructor name, without its namespace: `prefix`, not
`Garo.Core.Rel.prefix`. -/
def short [Repr α] (x : α) : String := ((reprStr x).splitOn ".").getLastD ""

def _root_.Garo.Core.Pairing.show : Pairing → String
  | .aligned v p => s!"aligned {v.name} {short p}"
  | .byKey m => s!"byKey {short m}"
  | p => short p

def _root_.Garo.Core.Guard.show : Guard → String
  | .hasAxis _ _ => "axis" | .selectable _ => "selectable" | .vectorOrTable _ => "vector|table"
  | .matrix _ => "matrix" | .scalarParam => "scalar p" | .table _ => "table"
  | .valueGroups _ => "groups" | .oneKeyPerItem => "keys=items" | .array i => s!"array {if i == 0 then "x" else "y"}"
  | .keyedRows => "keys=rows" | .keyVector _ => "key vector" | .noTable _ _ => "not a table"
  | .countParam m => s!"p ≥ {m}" | .presentParam => "p present" | .noAbsentParam => "p complete" | .keysMeetParam => "keys ~ p"
  | .unaryOperand => "F unary" | .comparisonOperand => "F compares" | .notGroups _ => "not groups"
  | .foldApplies f _ => s!"{match f with | .final q => q.name | .operand => "F"} applies" | .operandMeetsKeys => "F meets keys" | .pointwiseParam _ _ => "p meets units"

def _root_.Garo.Core.Fold.show : Fold → String
  | .final q => q.name | .operand => "F"

partial def _root_.Garo.Core.Term.show : Term → String
  | .data 0 => "x" | .data 1 => "y" | .data i => s!"data{i}"
  | .param => "p" | .unit => "u" | .other => "w" | .groupKey => "key"
  | .call1 a => s!"F({a.show})"
  | .call2 a b => s!"F({a.show}, {b.show})"
  | .each u body src => s!"each[{u.show}]({body.show}) {src.show}"
  | .pairs how body a b => s!"pairs[{how.show}]({body.show}) {a.show} {b.show}"
  | .agg f r src => s!"agg[{f.show} {short r}] {src.show}"
  | .gather along src pos => s!"{src.show}@{along.show}[{pos.show}]"
  | .pointwise p a b => s!"({a.show} {p.symbol} {b.show})"
  | .ufn f src => s!"{short f}({src.show})"
  | .replicate n src => s!"replicate({n.show}, {src.show})"
  | .fill d src => s!"fill({d.show}, {src.show})"
  | .withinSd k src => s!"withinSd({k.show}, {src.show})"
  | .axes op v src => s!"{short op}[{v.name}] {src.show}"
  | .concat how a b => s!"concat[{short how}] {a.show} {b.show}"
  | .iota d => s!"iota({d.show})"
  | .constant s d => s!"constant({s.render}, {d.show})"
  | .identity n => s!"identity({n.show})"
  | .powersSeed s => s!"powersSeed({s.show})"
  | .grade c src => s!"grade[{match c with | .final q => q.name | .operand => "F"}]({src.show})"
  | .whereTrue m => s!"where({m.show})"
  | .positions k p along src => s!"positions[{short k} {along.show}]({p.show}, {src.show})"
  | .partition k src => s!"partition[{short k}]({src.show})"
  | .groupsOf p d => s!"{d.show}[{p.show}]"
  | .lookup q k => s!"lookup({q.show}, {k.show})"
  | .bins b x => s!"bins({b.show}, {x.show})"
  | .joinOnKey pol key a b => s!"join[{short pol}]({key.show}) {a.show} {b.show}"
  | .thetaJoin a b => s!"join[F] {a.show} {b.show}"
  | .crossJoin a b => s!"cross {a.show} {b.show}"
  | .zipRows pol a b => s!"zip[{short pol}] {a.show} {b.show}"
  | .setOp op a b => s!"{short op} {a.show} {b.show}"
  | .pivot f names src => s!"pivot[{f.show}]({names.show}) {src.show}"
  | .memberOf k set => s!"({k.show} ∈ {set.show})"
  | .unpivot names src => s!"unpivot({names.show}) {src.show}"
  | .oneBool c => s!"bool({c.show})"
  | .require g body => s!"⟨{g.show}⟩ {body.show}"
  | .refuse k _ => s!"!{k.name}"

/-! ### Duplicates -/

def duplicates : List (Coord × Coord) :=
  let cells := minted.map fun c => (c, termOf c)
  cells.flatMap fun (c, t) =>
    (cells.filter fun (d, u) => syllable c < syllable d && t == u).map fun (d, _) => (c, d)

/-! ### Composition across vowels (D39) -/

/-- A term with its vowel's parts erased: the units, the axis, the guards, and
the keyed vowel's grouping of y by the key x become placeholders. -/
partial def _root_.Garo.Core.Term.erase : Term → Term
  | .require _ body => body.erase
  | .groupsOf (.partition .byValue (.data 0)) (.data 1) => .data 0
  | .each _ body src => .each .whole body.erase src.erase
  | .gather _ src pos => .gather .leading src.erase pos.erase
  | .positions k p _ src => .positions k p.erase .leading src.erase
  | .pairs (.aligned _ pol) body a b => .pairs (.aligned .whole pol) body.erase a.erase b.erase
  | .pairs how body a b => .pairs how body.erase a.erase b.erase
  | .axes op _ src => .axes op .whole src.erase
  | .call1 a => .call1 a.erase
  | .call2 a b => .call2 a.erase b.erase
  | .agg f r src => .agg f r src.erase
  | .pointwise p a b => .pointwise p a.erase b.erase
  | .ufn f src => .ufn f src.erase
  | .replicate n src => .replicate n.erase src.erase
  | .fill d src => .fill d.erase src.erase
  | .withinSd k src => .withinSd k.erase src.erase
  | .grade c src => .grade c src.erase
  | .whereTrue m => .whereTrue m.erase
  | .oneBool c => .oneBool c.erase
  | t => t

/-- For each family and final, the cells whose erased terms differ: the final
means one thing on some vowels and another on others. -/
def vowelDependent : List (Family × Option Quality × List (List Coord)) :=
  Family.all.flatMap fun f => (none :: Quality.all.map some).filterMap fun q =>
    let cells := minted.filter fun c => c.family == f && c.quality == q
    let shapes := cells.foldl (fun (acc : List (Term × List Coord)) c =>
      let s := (termOf c).erase
      match acc.find? (·.1 == s) with
      | some _ => acc.map fun (t, cs) => if t == s then (t, cs ++ [c]) else (t, cs)
      | none => acc ++ [(s, [c])]) []
    if shapes.length > 1 then some (f, q, shapes.map (·.2)) else none

def finalName : Option Quality → String
  | none => "bare"
  | some q => q.name

/-- The table, one line per minted cell, then the two checks. -/
def report : List String :=
  let table := minted.map fun c => s!"{syllable c}  {(termOf c).show}"
  let dups := duplicates.map fun (c, d) => s!"DUPLICATE {syllable c} = {syllable d}"
  let vary := vowelDependent.map fun (f, q, groups) =>
    s!"{f.name} {finalName q}: " ++ " | ".intercalate (groups.map fun cs => String.join (cs.map syllable))
  table ++ [""] ++ dups ++ ["", s!"finals whose term changes with the vowel ({vary.length}):"] ++ vary

end Garo.Cells
