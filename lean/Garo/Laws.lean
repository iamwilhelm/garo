import Garo.Eval

/-
Law checks: the spec's algebraic laws run as randomized tests, end to end
through the parser.

NOTE: the example table pins single cases; these check that a law holds
across many generated inputs. They use a fixed-seed generator, so a failure
reproduces. No dependency: Plausible would add shrinking, but slice 1 does
not need it. Each law runs on the element types it claims (D44): Ints, and
Floats where the law holds for Floats. Sums are exact for both (D45), so the
sum laws hold for Floats; a law involving a rounded Float product or a
rounded `+` between two sums is stated for Ints only.

NOTE: the fold kernels' laws on Ints are now theorems (`Garo/Proofs/Fold.lean`):
§6.2 (scan is reduce of each prefix, so its last is the reduce), §6.6's
distributive laws, §6.1's order independence and max/min idempotence (mean
idempotence is in `Garo/Proofs/Mean.lean`, D82), §6.12,
§6.9's scan law, D52's full window, window mean and window of one (sum, max,
min), and D45.4. The sort laws are theorems for every ordered type: Int,
Date, Duration, Bool, Sym, Text and an enum's values (`Garo/Proofs/Order.lean`).
They cover §6.4's idempotence, absorption and commuting with a filter, both
directions; D48.1's 삭 x = 삿 (산 (삿 x)); and the grade's exact order (by
value, ties by position). 삿 (삿 x) = x holds for a vector of any type. On Ints,
sorting keeps every reduce and a sorted lane is its own running max. The other
types' folds are in `Garo/Proofs/FoldTypes.lean` (D77):
- count's laws, for every type;
- max's and min's, for the ordered types;
- Duration sums, and Date and Duration means;
- a theorem that a Text's sum depends on the order;
- for Floats, the exact sum's and the mean's order independence, and the
  scan's agreement with each prefix's reduce, for every final.

The §6.3 fusion laws are theorems about `eachUnit`, the plumbing that cuts an
array into units (`Garo/Proofs/Fusion.lean`, D78), for every F and G that do
not fail and give one result shape and type: map-map in its general form
G기 (F기 m) = {G기 (F x)}기 m and as (F.G)기, select-select, select-map ordering
and 닥 (F기 x) = F (닥 x) for a non-decreasing F. The §6.8 join laws are
theorems for keys of one type (`Garo/Proofs/Join.lean`, D79); with Int and
Float keys mixed, inner join is not associative (#72). The §6.5 shape laws are
theorems on every vowel (`Garo/Proofs/Shape.lean`, D80), and map-map fusion on
lanes, a table's rows and groups for every G (`Garo/Proofs/UnitFusion.lean`,
D81). §6.7's partition laws and D56, and §6.8's join row counts, are theorems
too (`Garo/Proofs/Partition.lean`, `Garo/Proofs/JoinRows.lean`, D83), and so
are §6.11's dispatch laws over value groups and a table's rows
(`Garo/Proofs/Dispatch.lean`, D85; `Garo/Proofs/DispatchTables.lean`, D86), and
keyed-arm coverage and the Option literal as a fill (`Garo/Proofs/Arms.lean`, D87), and
§6.10's incrementalization laws (`Garo/Proofs/Incremental.lean`, D92), and the set
operations' laws (`Garo/Proofs/SetOps.lean`, D93), and composed sorts by key
(`Garo/Proofs/TableSort.lean`, D94), and the pivot round trips
(`Garo/Proofs/Reshape.lean`, D95), and the anti, index-pair and predicate
joins and a key with two names (`Garo/Proofs/JoinGaps.lean`, D96), and the
structure laws of 즘, 좀 and 짐 (`Garo/Proofs/Structure.lean`, D97), and the
delta laws of maps, filters and joins (`Garo/Proofs/Delta.lean`, D98). D99
onward proves, family by family, laws these checks only sample.
The kernel theorems are
about the kernels. These checks still run the surface forms end to end, through the
parser and the evaluator around `eachUnit`.
They also check the laws over all Floats' arithmetic, which would need lemmas
about how Lean's Float model rounds; Float order and equality are proved (D105). For Ints and Floats the scan kernel is an incremental loop, not
a reduce of each prefix, so §6.2 compares two pieces of code; only for other
element types does scan reduce each prefix. The ㅓ/ㅏ law holds by
construction, since both vowels go through the same `lanes` function
(swapping the two axes fails 17 examples and no law). The laws that compare
two independent paths (bare form vs quality final, §6.9, §6.12,
commutativity) can fail: mapping 닥 to min fails the bare-form law at once.
Absolute meaning (ㅏ is the last axis, 닫 is sum) is pinned only by the example
table.
-/
namespace Garo

structure Rng where
  s : Nat

def Rng.next (r : Rng) : Nat × Rng :=
  let s := (r.s * 6364136223846793005 + 1442695040888963407) % 2 ^ 64
  (s >>> 33, ⟨s⟩)

def Rng.below (r : Rng) (n : Nat) : Nat × Rng :=
  let (x, r) := r.next
  (x % n, r)

def Rng.int (r : Rng) (lo hi : Int) : Int × Rng :=
  let (x, r) := r.below (hi - lo + 1).toNat
  (lo + x, r)

def Rng.ints (r : Rng) (len : Nat) (lo hi : Int) : List Int × Rng :=
  (List.range len).foldl (fun (acc, r) _ => let (x, r) := r.int lo hi; (acc ++ [x], r)) ([], r)

def litInts (xs : List Int) : String := "[" ++ ", ".intercalate (xs.map toString) ++ "]"

def litMatrix (rows : List (List Int)) : String := "[" ++ ", ".intercalate (rows.map litInts) ++ "]"

def transpose (rows : List (List Int)) : List (List Int) :=
  match rows with
  | [] => []
  | r :: _ => (List.range r.length).map fun j => rows.map fun row => row.getD j 0

/-- Random vectors of tenths, 0.1 to 0.9: the Floats on which rounding shows. -/
def litTenths (xs : List Int) : String :=
  "[" ++ ", ".intercalate (xs.map fun k => renderFloat (Float.ofNat ((k.natAbs % 9) + 1) / 10.0)) ++ "]"

/-- Random vectors (length 1–8) and matrices (1–4 × 1–4) of small Ints. -/
def vectors (seed count : Nat) : List (List Int) :=
  ((List.range count).foldl (fun (acc, r) _ =>
    let (len, r) := r.below 8
    let (xs, r) := r.ints (len + 1) (-9) 9
    (acc ++ [xs], r)) ([], Rng.mk seed)).1

def matrices (seed count : Nat) : List (List (List Int)) :=
  ((List.range count).foldl (fun (acc, r) _ =>
    let (nr, r) := r.below 4
    let (nc, r) := r.below 4
    let (rows, r) := (List.range (nr + 1)).foldl (fun (rows, r) _ =>
      let (xs, r) := r.ints (nc + 1) (-9) 9
      (rows ++ [xs], r)) ([], r)
    (acc ++ [rows], r)) ([], Rng.mk seed)).1

/-- The transpose of a rank-2 value (for the duality laws). -/
def transposeValue (v : Value) : Value :=
  match v.shape with
  | [r, c] =>
    let arr := v.elems.toArray
    { v with shape := [c, r], elems := (List.range (r * c)).map fun idx => arr.getD ((idx % r) * c + idx / r) .absent }
  | _ => v

/-- Keys from a small alphabet, so groups repeat: `k0, `k1, `k2. -/
def litKeys (xs : List Int) : String :=
  "[" ++ ", ".intercalate (xs.map fun k => s!"`k{k.natAbs % 3}") ++ "]"

def syllable (f : Family) (v : Vowel) (q : Option Quality) : String :=
  String.singleton (encode { family := f, vowel := v, quality := q })

def lastOf (v : Value) : Value := Value.scalar (v.elems.getLastD .absent)

/-- A law is a name and its cases; a case is (description, holds?). -/
structure Law where
  name : String
  cases : List (String × Bool)

def sameRun (a b : String) : Bool :=
  match runValue a, runValue b with
  | .ok x, .ok y => x.same y
  | _, _ => false

/-- Two runs give the same datum, tables included. -/
def sameRun' (a b : String) : Bool :=
  match run a, run b with
  | .ok x, .ok y => x.same y
  | _, _ => false

def quals : List Quality := [.greater, .lesser, .additive, .multiplicative, .cardinality]

/-- A matrix's flat table, column j named cj (§2.2.2). -/
def litTableOf (rows : List (List Int)) : String :=
  let cols := transpose rows
  "Table {" ++ ", ".intercalate ((List.range cols.length).map fun j => s!"c{j}: {litInts (cols.getD j [])}") ++ "}"

/-- Does a syllable's result on a flat table agree with its result on the
table's matrix, up to the names (D63.2)? A matrix-shaped result is the table,
a result with one item per column the record, anything else the same array,
and an error the same kind. -/
def agreesUpToNames (n k : Nat) (onTable onMatrix : R Datum) : Bool :=
  let names := (List.range k).map fun j => s!"c{j}"
  match onTable, onMatrix with
  | .error a, .error b => a.kind == b.kind
  | .ok (.table t), .ok (.arr m) =>
    m.shape.take 2 == [n, k] && t.cols.map (·.1) == names &&
      ((List.range k).zip t.cols).all fun (j, (_, a)) => a.same (Core.columnOf m j)
  -- A record's field j is the matrix result's slice j along its last axis,
  -- where the columns stay when a lane's result replaces the lane.
  | .ok (.record fs), .ok (.arr m) =>
    let cell := m.shape.dropLast
    m.rank ≥ 1 && m.shape.getLastD 0 == k && fs.map (·.1) == names &&
      ((List.range k).zip fs).all fun (j, (_, v)) =>
        v.same { shape := cell, ty := m.ty, elems := (List.range (prodNat cell)).map fun i => m.elems.getD (i * k + j) .absent }
  | .ok (.arr a), .ok (.arr b) => a.same b
  | _, _ => false

/-- A table's rows as sets of (column, cell): equality modulo the order of
rows and of columns, the ≅ of §6.8. -/
def rowSet (d : Datum) : Option (List String) :=
  match d with
  | .table t =>
    let rows := (List.range t.rows).map fun i =>
      let cells := t.cols.map fun (n, c) => s!"{n}={(c.item i).render}"
      ", ".intercalate (cells.toArray.qsort (· < ·)).toList
    some (rows.toArray.qsort (· < ·)).toList
  | _ => none

def sameRows (a b : String) : Bool :=
  match run a, run b with
  | .ok x, .ok y => (rowSet x).isSome && rowSet x == rowSet y
  | _, _ => false

/-- A small table keyed by k, for the join laws. -/
def litKeyed (col : String) (keys vals : List Int) : String :=
  s!"(Table \{k: {litKeys keys}, {col}: {litInts (vals.take keys.length)}})"

/-- Every minted one-argument cell of the lane families, with no operand. -/
def tableLawCoords : List (Coord × Form) :=
  [Family.reduce, .scan, .local_, .order, .map].flatMap fun f =>
    [Vowel.elem, .whole, .trailing, .leading].flatMap fun v =>
      [Quality.greater, .lesser, .additive, .multiplicative, .cardinality, .flip, .balanced, .index, .absence].filterMap fun q =>
        let c : Coord := { family := f, vowel := v, quality := some q }
        match cellOf c with
        | .minted form => if form.data == 1 && !form.operand then some (c, form) else none
        | _ => none

def laws : List Law :=
  let vs := vectors 1 60
  let ms := matrices 2 40
  let fvs := vectors 3 40
  [ { name := "D63.2 a flat table whose columns share a type is a matrix with names: S t = S m, for every minted lane cell"
      cases := tableLawCoords.flatMap fun (c, form) => (matrices 4 12).map fun m =>
        let s := String.singleton (encode c) ++ (if form.params == 1 then " 2" else "")
        let (n, k) := (m.length, (m.headD []).length)
        (s!"{s} {litMatrix m}", agreesUpToNames n k (run s!"{s} {litTableOf m}") (run s!"{s} {litMatrix m}")) },
    { name := "§6.2 last (scan x) = reduce x, for ㄱ ㄴ ㄷ ㄹ ㅁ"
      cases := quals.flatMap fun q => vs.map fun xs =>
        let s := syllable .scan .trailing (some q) ++ " " ++ litInts xs
        let r := syllable .reduce .trailing (some q) ++ " " ++ litInts xs
        (s, match runValue s, runValue r with
          | .ok a, .ok b => (lastOf a).same b
          | _, _ => false) },
    { name := "§6.12 당 = 닫 ÷ 담, Ints and Floats"
      cases := (vs.map litInts ++ fvs.map litTenths).map fun l =>
        (s!"당 {l}", sameRun s!"당 {l}" s!"(닫 {l}) ÷ 담 {l}") },
    { name := "§6.1 a Float sum does not depend on order (D45: exact sums)"
      cases := fvs.map fun xs =>
        (s!"닫 {litTenths xs}", sameRun s!"닫 {litTenths xs}" s!"닫 {litTenths xs.reverse}") },
    { name := "§6.9 랃 (A ++ B) = (랃 A) ++ ((랃 B) + 닫 A)"
      cases := (vs.zip vs.reverse).map fun (a, b) =>
        let lhs := runValue s!"랃 {litInts (a ++ b)}"
        let ra := runValue s!"랃 {litInts a}"
        let rb := runValue s!"(랃 {litInts b}) + 닫 {litInts a}"
        (s!"A = {litInts a}, B = {litInts b}", match lhs, ra, rb with
          | .ok x, .ok y, .ok z => (x.elems.zip (y.elems ++ z.elems)).all (fun (p, q) => p.same q)
              && x.elems.length == y.elems.length + z.elems.length
          | _, _, _ => false) },
    { name := "§3.2/D39 ㅓ on m = ㅏ on mᵀ, in both families"
      cases := quals.flatMap fun q => ms.flatMap fun m =>
        let mt := transpose m
        let red := (s!"{syllable .reduce .leading (some q)} {litMatrix m}",
          sameRun s!"{syllable .reduce .leading (some q)} {litMatrix m}"
                  s!"{syllable .reduce .trailing (some q)} {litMatrix mt}")
        let scanLead := runValue s!"{syllable .scan .leading (some q)} {litMatrix m}"
        let scanTrail := runValue s!"{syllable .scan .trailing (some q)} {litMatrix mt}"
        let sc := (s!"{syllable .scan .leading (some q)} {litMatrix m}",
          match scanLead, scanTrail with
          | .ok a, .ok b =>
            -- transpose b back: b has shape [cols, rows] of m
            let rows := m.length
            let cols := mt.length
            let bt := (List.range (rows * cols)).map fun idx =>
              b.elems.getD ((idx % cols) * rows + idx / cols) .absent
            a.shape == [rows, cols] && (a.elems.zip bt).all (fun (p, q) => p.same q)
          | _, _ => false)
        [red, sc] },
    { name := "§3.4 bare form with a primitive = the quality final (+ × ⌈ ⌊, all three vowels)"
      cases :=
        let pairs : List (String × Quality) :=
          [("+", .additive), ("×", .multiplicative), ("⌈", .greater), ("⌊", .lesser)]
        let vowels : List Vowel := [.trailing, .leading, .whole]
        pairs.flatMap fun (sym, q) => vowels.flatMap fun v =>
          [Family.reduce, Family.scan].flatMap fun f =>
            (ms.map litMatrix ++ vs.map litInts).map fun lit =>
              let bare := s!"{sym}{syllable f v none} {lit}"
              (bare, sameRun bare s!"{syllable f v (some q)} {lit}") },
    { name := "§6.1 commutativity: reduce x = reduce (reverse x), for ㄱ ㄴ ㄷ ㄹ ㅁ"
      cases := quals.flatMap fun q => vs.map fun xs =>
        let s := syllable .reduce .trailing (some q)
        (s!"{s} {litInts xs}", sameRun s!"{s} {litInts xs}" s!"{s} {litInts xs.reverse}") },
    { name := "§3.2/D39 map with a reduce per unit is that reduce: {닫 x}가 = 닫, {닫 x}거 = 덛, {닫 x}그 = 닫 m"
      cases := quals.flatMap fun q => ms.flatMap fun m =>
        let red (v : Vowel) := syllable .reduce v (some q)
        let lit := litMatrix m
        [(s!"{red .trailing} via 가", sameRun s!"\{{red .trailing} x}가 {lit}" s!"{red .trailing} {lit}"),
         (s!"{red .leading} via 거", sameRun s!"\{{red .trailing} x}거 {lit}" s!"{red .leading} {lit}"),
         (s!"{red .trailing} via 그", sameRun s!"\{{red .trailing} x}그 {lit}" s!"{red .trailing} {lit}")] },
    { name := "D39 a pointwise map final means the same at every vowel (긱 긴 긷 길 on ㅣ ㅏ ㅓ ㅡ)"
      cases := [Quality.greater, .lesser, .additive, .multiplicative].flatMap fun q => ms.flatMap fun m =>
        let lit := litMatrix m
        [Vowel.trailing, .leading, .whole].map fun v =>
          (s!"{syllable .map v (some q)} 3 {lit}",
            sameRun s!"{syllable .map v (some q)} 3 {lit}" s!"{syllable .map .elem (some q)} 3 {lit}") },
    { name := "§6.3/D44 닥 (F기 x) = F (닥 x) for non-decreasing F (긷 3, 길 2, 긱 0), Ints"
      cases := ["긷 3", "길 2", "긱 0"].flatMap fun f => vs.map fun xs =>
        let lit := litInts xs
        (s!"{f}, {lit}", sameRun s!"닥 {f} {lit}" s!"{f} 닥 {lit}") },
    { name := "map identity and composition: {x}기 m = m; §6.3's G기 (F기 m) = (F.G)기 m, Ints and Floats"
      cases := (ms.map litMatrix ++ fvs.map litTenths).flatMap fun lit =>
        [(s!"identity {lit}", sameRun s!"\{x}기 {lit}" lit),
         (s!"composition {lit}", sameRun s!"\{x + 1}기 (\{x × 2}기 {lit})" s!"\{(x × 2) + 1}기 {lit}"),
         (s!"(F.G)기 {lit}", sameRun s!"\{x + 1}기 (\{x × 2}기 {lit})" s!"(\{x × 2}.\{x + 1})기 {lit}")] },
    -- #71: when F returns an array, the outer map hands G each element of it,
    -- so the law is G기 (F기 m) = {G기 (F x)}기 m, and (F.G) is its scalar case.
    { name := "§6.3/D78 map-map's general form when F returns an array: G기 (F기 m) = {G기 (F x)}기 m, Ints and Floats"
      cases := (ms.map litMatrix ++ fvs.map litTenths).flatMap fun lit =>
        [(s!"pointwise G {lit}", sameRun s!"\{x + 1}기 (\{[x, x × 2]}기 {lit})" s!"\{\{x + 1}기 [x, x × 2]}기 {lit}"),
         (s!"array-valued G {lit}", sameRun s!"\{[x, x]}기 (\{[x, x × 2]}기 {lit})" s!"\{\{[x, x]}기 [x, x × 2]}기 {lit}")] },
    { name := "zip-map with a primitive is the primitive pointwise: +구 a b = a + b, ⌈구 a b = a ⌈ b"
      cases := (vs.zip vs.reverse).filterMap fun (a, b) =>
        if a.length != b.length then none
        else some (s!"{litInts a} {litInts b}",
          sameRun s!"+구 {litInts a} {litInts b}" s!"{litInts a} + {litInts b}"
            && sameRun s!"⌈구 {litInts a} {litInts b}" s!"{litInts a} ⌈ {litInts b}") },
    { name := "D47 a select final is its bare-form predicate: 닉 p = {x > p}니, 닌 p = {x < p}니"
      cases := vs.flatMap fun xs =>
        let l := litInts xs
        [(s!"닉 2 {l}", sameRun s!"닉 2 {l}" s!"\{x > 2}니 {l}"),
         (s!"닌 2 {l}", sameRun s!"닌 2 {l}" s!"\{x < 2}니 {l}")] },
    { name := "D47 a criterion and its complement split the count: 담 {x > p}니 + 담 {x ≤ p}니 = 담"
      cases := vs.map fun xs =>
        let l := litInts xs
        (l, sameRun s!"(담 \{x > 0}니 {l}) + 담 \{x ≤ 0}니 {l}" s!"담 {l}") },
    { name := "D47.2 님 n keeps the first n: 담 (님 n x) = n ⌊ 담 x, and 님 n x is a prefix"
      cases := (List.range 10).flatMap fun n => vs.take 10 |>.map fun xs =>
        let l := litInts xs
        (s!"님 {n} {l}", sameRun s!"담 님 {n} {l}" s!"{n} ⌊ 담 {l}"
          && sameRun s!"님 {n} {l}" (litInts (xs.take n))) },
    { name := "D47 budget-take is a prefix on non-negative data: 닏 p x = 님 (담 (닌 p (랃 x))) x"
      cases := vs.map fun xs =>
        let l := litInts (xs.map Int.natAbs |>.map Int.ofNat)
        (l, sameRun s!"닏 12 {l}" s!"님 (담 (닌 12 (랃 {l}))) {l}") },
    { name := "D110 budget-take stops at the first overrun, every Int: 닏 p x = x[닞 (란 ((랃 x) < p))], and 닐 likewise"
      cases := vs.map fun xs =>
        let l := litInts xs
        (l, sameRun s!"닏 3 {l}" s!"{l}[닞 (란 ((랃 {l}) < 3))]"
          && sameRun s!"닐 10 {l}" s!"{l}[닞 (란 ((랄 {l}) < 10))]") },
    { name := "D47.3 닞 finds every true element: 담 (닞 m) = 담 ({x}니 m)"
      cases := vs.map fun xs =>
        let m := s!"(\{x > 0}기 {litInts xs})"
        (m, sameRun s!"담 닞 {m}" s!"담 \{x}니 {m}") },
    { name := "§3.2/D39 selecting columns is selecting rows of the transpose (너, 넘, 넢)"
      cases := ms.flatMap fun m =>
        let lit := litMatrix m
        let litT := litMatrix (transpose m)
        ["{(닫 x) > 0}", "1"].map fun crit =>
          let (rowForm, colForm) := if crit == "1" then (s!"남 1 {litT}", s!"넘 1 {lit}") else (s!"{crit}나 {litT}", s!"{crit}너 {lit}")
          (colForm, match runValue colForm, runValue rowForm with
            | .ok a, .ok b => a.same (transposeValue b) || (a.elems.isEmpty && b.elems.isEmpty)
            | _, _ => false) },
    { name := "D48.1 descending is stable: 삭 x = 삿 (산 (삿 x))"
      cases := vs.map fun xs => let l := litInts xs; (l, sameRun s!"삭 {l}" s!"삿 (산 (삿 {l}))") },
    { name := "order: 삿 (삿 x) = x; sorting keeps the sum and the count; 산 is idempotent"
      cases := vs.map fun xs => let l := litInts xs
        (l, sameRun s!"삿 삿 {l}" l && sameRun s!"닫 산 {l}" s!"닫 {l}"
          && sameRun s!"담 산 {l}" s!"담 {l}" && sameRun s!"산 산 {l}" s!"산 {l}") },
    -- Ints only: a sorted Float lane can hold -0.0 after 0.0, since `<` ties
    -- them, and its running max then gives 0.0 twice (D89, D105, S14 in
    -- reduce-scan.md).
    { name := "order: a sorted vector is its own running max, 락 (산 x) = 산 x"
      cases := vs.map fun xs => let l := litInts xs; (l, sameRun s!"락 산 {l}" s!"산 {l}") },
    { name := "D48.4/D48.6 twins: <사 = 산, >사 = 삭, 샌 x x = 산 x, 색 x x = 삭 x"
      cases := vs.map fun xs => let l := litInts xs
        (l, sameRun s!"<사 {l}" s!"산 {l}" && sameRun s!">사 {l}" s!"삭 {l}"
          && sameRun s!"샌 {l} {l}" s!"산 {l}" && sameRun s!"색 {l} {l}" s!"삭 {l}") },
    { name := "§3.2/D39 sorting or reversing columns is doing it to the rows of the transpose (선, 섯)"
      cases := ["산", "삿"].flatMap fun syl => ms.map fun m =>
        let col := if syl == "산" then "선" else "섯"
        (s!"{col} {litMatrix m}", match runValue s!"{col} {litMatrix m}", runValue s!"{syl} {litMatrix (transpose m)}" with
          | .ok a, .ok b => a.same (transposeValue b)
          | _, _ => false) },
    { name := "D49 shape keeps elements: 담 (믇 m) = 듬 m; 믕 [r, c] (믇 m) = m; 맛 (맛 m) = m"
      cases := ms.map fun m =>
        let l := litMatrix m
        let r := m.length
        let c := (m.headD []).length
        (l, sameRun s!"담 믇 {l}" s!"듬 {l}" && sameRun s!"믕 [{r}, {c}] (믇 {l})" l
          && sameRun s!"맛 맛 {l}" l) },
    { name := "D49.4 맛 is transposition"
      cases := ms.map fun m =>
        (litMatrix m, match runValue s!"맛 {litMatrix m}" with
          | .ok v => v.same (transposeValue (match runValue (litMatrix m) with | .ok w => w | .error _ => default))
          | .error _ => false) },
    { name := "D49.2/D49.3 trim undoes pad, and zero padding keeps the sum: 만 n (막 (n+2) x) = x, 닫 (깊 0 (막 (n+2) x)) = 닫 x"
      cases := vs.map fun xs =>
        let l := litInts xs
        (l, sameRun s!"만 {xs.length} (막 {xs.length + 2} {l})" l
          && sameRun s!"닫 깊 0 (막 {xs.length + 2} {l})" s!"닫 {l}") },
    -- Ints only: a Float sum of three copies rounds three times the exact
    -- units once, and 3 × the rounded sum rounds twice (D104, F28 and F29).
    { name := "D49 tiling multiplies the sum: 닫 (맘 3 x) = 3 × 닫 x"
      cases := vs.map fun xs => let l := litInts xs; (l, sameRun s!"닫 맘 3 {l}" s!"3 × 닫 {l}") },
    { name := "§3.2/D39 a shape change on the leading axis is the same change on the transpose's last axis (먹, 먼, 멈)"
      cases := ["막", "만", "맘"].flatMap fun syl => ms.filterMap fun m =>
        let lead := match syl with | "막" => "먹" | "만" => "먼" | _ => "멈"
        let p := if syl == "만" then 1 else m.length + 1
        let lit := litMatrix m
        some (s!"{lead} {p} {lit}", match runValue s!"{lead} {p} {lit}", runValue s!"{syl} {p} {litMatrix (transpose m)}" with
          | .ok a, .ok b => a.same (transposeValue b)
          | _, _ => false) },
    { name := "D50.2 the grade sorts, and gathering every position is the identity: 엄 (샂 x) x = 산 x, 엄 (긎 x) x = x, Ints and Floats"
      cases := (vs.map litInts ++ fvs.map litTenths).map fun l =>
        (l, sameRun s!"엄 (샂 {l}) {l}" s!"산 {l}" && sameRun s!"{l}[샂 {l}]" s!"산 {l}" && sameRun s!"엄 (긎 {l}) {l}" l) },
    { name := "D45.7/D50 arg-max picks the max: 엄 (엄 0 (샂 (깃 x))) x = 닥 x"
      cases := vs.map fun xs => let l := litInts xs; (l, sameRun s!"엄 (엄 0 (샂 (깃 {l}))) {l}" s!"닥 {l}") },
    { name := "§3.2/D39 picking along the trailing axis is picking along the leading axis of the transpose: 암 n m = 엄 n (맛 m)"
      cases := ms.flatMap fun m => (List.range 3).map fun n =>
        let l := litMatrix m
        (s!"암 {n} {l}", sameRun s!"암 {n} {l}" s!"엄 {n} (맛 {l})") },
    { name := "D50.4 looking up by position keys is picking: 앰 i (긎 d) d = 엄 i d"
      cases := vs.flatMap fun xs => (List.range 4).map fun i =>
        let l := litInts xs
        (s!"{i} {l}", sameRun s!"앰 {i} (긎 {l}) {l}" s!"엄 {i} {l}") },
    { name := "D51 ranges: 담 (튿 n) = n, 닫 (튿 n) = n(n-1)/2, and F트 n = F기 (튿 n)"
      cases := (List.range 15).map fun n =>
        (s!"{n}", sameRun s!"담 튿 {n}" s!"{n}" && sameRun s!"닫 튿 {n}" s!"{n * (n - 1) / 2}"
          && sameRun s!"\{x × x + 1}트 {n}" s!"\{x × x + 1}기 (튿 {n})") },
    { name := "D51.1/D46.4 generate's axis patterns are map's positions: 튿 = 긎, 탇 = 갖, 턷 = 겆 (of 튼 dims)"
      cases := (List.range 4).flatMap fun r => (List.range 4).map fun c =>
        let d := s!"[{r + 1}, {c + 1}]"
        (d, sameRun s!"튿 {d}" s!"긎 (튼 {d})" && sameRun s!"탇 {d}" s!"갖 (튼 {d})"
          && sameRun s!"턷 {d}" s!"겆 (튼 {d})") },
    { name := "D51 the identity: 닫 (틈 n) = 특 n, 맛 (틈 n) = 틈 n"
      cases := (List.range 6).map fun n =>
        (s!"{n + 1}", sameRun s!"닫 틈 {n + 1}" s!"특 {n + 1}" && sameRun s!"맛 틈 {n + 1}" s!"틈 {n + 1}") },
    { name := "D52 windows: 핟 1 x = x, 학 1 x = x, 항 w x = (핟 w x) ÷ w, and the full window is the reduce"
      cases := vs.flatMap fun xs => [1, 2, 3].map fun w =>
        let l := litInts xs
        let n := xs.length
        (s!"{w} {l}", sameRun s!"핟 1 {l}" l && sameRun s!"학 1 {l}" l
          && sameRun s!"항 {w} {l}" s!"(핟 {w} {l}) ÷ {w}"
          && sameRun s!"엄 {n - 1} (핟 {n} {l})" s!"닫 {l}") },
    { name := "D52.2 only full windows are present: 담 (닢 (핟 w x)) = max(0, n − w + 1)"
      cases := vs.flatMap fun xs => [1, 2, 3, 9].map fun w =>
        let l := litInts xs
        (s!"{w} {l}", sameRun s!"담 닢 (핟 {w} {l})" s!"{(xs.length + 1) - w}") },
    { name := "§3.2/D39 a window down the columns is a window along the rows of the transpose: 헏 w m = 맛 (핟 w (맛 m))"
      cases := ms.flatMap fun m => [1, 2].map fun w =>
        let l := litMatrix m
        (s!"{w} {l}", sameRun s!"헏 {w} {l}" s!"맛 (핟 {w} (맛 {l}))") },
    { name := "D53 strict lift on equal shapes is pointwise: +밤 a b = a + b; and (+~)박 b a = +박 a b"
      cases := (vs.zip vs.reverse).map fun (a, b) =>
        let (la, lb) := (litInts a, litInts b)
        (s!"{la} {lb}", (a.length != b.length || sameRun s!"+밤 {la} {lb}" s!"{la} + {lb}")
          && sameRun s!"(+~)박 {lb} {la}" s!"+박 {la} {lb}") },
    { name := "D53.1 aligning from the right is map over rows, from the left map over columns"
      cases := ms.map fun m =>
        let l := litMatrix m
        let row := litInts ((m.headD []).map (· * 10))
        let col := litInts (m.map fun r => r.headD 0)
        (l, sameRun s!"+박 {l} {row}" s!"\{x + {row}}가 {l}"
          && sameRun s!"+벅 {l} {col}" s!"\{x + {col}}거 {l}") },
    { name := "D53.1 extend is pad-then-apply, clip is trim-then-apply (vectors)"
      cases := (vs.zip vs.reverse).map fun (a, b) =>
        let (la, lb) := (litInts a, litInts b)
        let big := max a.length b.length
        let small := min a.length b.length
        (s!"{la} {lb}", sameRun s!"+박 {la} {lb}" s!"(막 {big} {la}) + 막 {big} {lb}"
          && sameRun s!"+반 {la} {lb}" s!"(만 {small} {la}) + 만 {small} {lb}") },
    { name := "D54 the inner product: 둗 a b = 닫 (a × b), and 둗 m (틈 c) = m"
      cases := (vs.zip vs.reverse).filterMap (fun (a, b) =>
          if a.length != b.length then none
          else some (s!"{litInts a} {litInts b}", sameRun s!"둗 {litInts a} {litInts b}" s!"닫 {litInts a} × {litInts b}"))
        ++ ms.map fun m =>
          let l := litMatrix m
          (l, sameRun s!"둗 {l} (틈 {(m.headD []).length})" l) },
    { name := "§6.7 keyed = grouped of the partition, for every aggregation final, mean included, keyed reduce and keyed scan: 댇 k d = 덷 d[첮 k d], 랟 k d = 렏 d[첮 k d]"
      cases := (quals ++ [Quality.balanced]).flatMap fun q => (vs.zip vs.reverse).filterMap fun (ks, ds) =>
        if ks.length != ds.length then none
        else
          let (k, d) := (litKeys ks, litInts ds)
          let keyed := syllable .reduce .keyed (some q)
          let grouped := syllable .reduce .grouped (some q)
          some (s!"{keyed} {k} {d}", (match run s!"{keyed} {k} {d}", run s!"{grouped} {d}[첮 {k} {d}]" with
            | .ok a, .ok b => a.same b
            | _, _ => false)
            && (match run s!"{syllable .scan .keyed (some q)} {k} {d}", run s!"{syllable .scan .grouped (some q)} {d}[첮 {k} {d}]" with
            | .ok a, .ok b => a.same b
            | _, _ => false)) },
    -- Ints only: adding Float groups' rounded totals can miss the exact sum;
    -- a Float rollup merges the groups' exact states (D104, F26).
    { name := "D56 a partition covers every row once, and group sums add up: 닫 (뎀 p).value = 담 d, 닫 (덷 d[p]).value = 닫 d"
      cases := (vs.zip vs.reverse).flatMap fun (ks, ds) =>
        let d := litInts ds
        let parts := [s!"(첨 3 {d})", s!"(첫 {d})", s!"(청 2 {d})", s!"(칮 {d})", s!"(첟 10 (깃 깃 {d}))"]
          ++ (if ks.length == ds.length then [s!"(첮 {litKeys ks} {d})"] else [])
        parts.map fun p =>
          (s!"{p}", sameRun s!"닫 (뎀 {p}).value" s!"담 {d}" && sameRun s!"닫 (덷 {d}[{p}]).value" s!"닫 {d}") },
    { name := "§6.8/D57 join cardinalities: |잰| = |잼| + |잿|, |쟁| = |잰| + |B 잿 A|, |쟂| = |잼|, |A 잰 B| = |B 잭 A|, |좀| = |A|·|B|"
      cases := (vs.zip vs.reverse).map fun (ka, kb) =>
        let a := s!"(Table \{k: {litKeys ka}, v: {litInts ka}})"
        let b := s!"(Table \{k: {litKeys kb}, w: {litInts kb}})"
        let rows (src : String) : String := s!"담 ({src}).k"
        (s!"{a} {b}", sameRun (rows s!"잰 `k {a} {b}") s!"({rows s!"잼 `k {a} {b}"}) + {rows s!"잿 `k {a} {b}"}"
          && sameRun (rows s!"쟁 `k {a} {b}") s!"({rows s!"잰 `k {a} {b}"}) + {rows s!"잿 `k {b} {a}"}"
          && sameRun s!"담 (쟂 `k {a} {b}).left" (rows s!"잼 `k {a} {b}")
          && sameRun (rows s!"잰 `k {a} {b}") (rows s!"잭 `k {b} {a}")
          && sameRun s!"담 (좀 {a} (Table \{w: {litInts kb}})).v" s!"{ka.length * kb.length}") },
    { name := "D58 combinators: (닫 ÷ 담) x = 당 x, (긱 0).닫 x = 닫 (긱 0 x), a (+ @ ×|) b = (a × a) + b × b"
      cases := (vs.zip vs.reverse).map fun (a, b) =>
        let (la, lb) := (litInts a, litInts b)
        (la, sameRun s!"(닫 ÷ 담) {la}" s!"당 {la}" && sameRun s!"(긱 0).닫 {la}" s!"닫 (긱 0 {la})"
          && (a.length != b.length || sameRun s!"{la} (+ @ ×|) {lb}" s!"({la} × {la}) + {lb} × {lb}")) },
    -- Mean is idempotent for Ints only: a doubled Float sum can overflow to
    -- ∞ (x = [2¹⁰²³]), so 당 (x ++ x) is not 당 x for every Float array.
    { name := "§6.1 idempotence: 닥 (x ++ x) = 닥 x and 단 likewise, Ints and Floats; 당 likewise, Ints"
      cases := (vs.map litInts ++ fvs.map litTenths).flatMap (fun l =>
          ["닥", "단"].map fun r => (s!"{r} {l}", sameRun s!"{r} (즘 {l} {l})" s!"{r} {l}"))
        ++ vs.map fun xs => let l := litInts xs; (s!"당 {l}", sameRun s!"당 (즘 {l} {l})" s!"당 {l}") },
    { name := "§6.2 last (scan x) = reduce x for every final, Floats and mean included (D43: both fold left)"
      cases := (quals ++ [Quality.balanced]).flatMap fun q => (fvs.map litTenths ++ vs.map litInts).map fun l =>
        let s := syllable .scan .trailing (some q) ++ " " ++ l
        let r := syllable .reduce .trailing (some q) ++ " " ++ l
        (s, match runValue s, runValue r with
          | .ok a, .ok b => (lastOf a).same b
          | _, _ => false) },
    { name := "§6.3 select-select fusion: {x < b}니 ({x > a}니 x) = {(x > a) ⌊ (x < b)}니 x (⌊ on Bools is AND), Ints"
      cases := vs.flatMap fun xs => [(-3, 4), (0, 0), (-9, 9)].map fun (a, b) =>
        let l := litInts xs
        (s!"a = {a}, b = {b}, {l}", sameRun s!"\{x < {b}}니 (\{x > {a}}니 {l})" s!"\{(x > {a}) ⌊ (x < {b})}니 {l}") },
    { name := "§6.3 select-map ordering when P (F x) = P x: {x × 2}기 ({x > 0}니 x) = {x > 0}니 ({x × 2}기 x), Ints"
      cases := vs.map fun xs =>
        let l := litInts xs
        (l, sameRun s!"\{x × 2}기 (\{x > 0}니 {l})" s!"\{x > 0}니 (\{x × 2}기 {l})") },
    { name := "§6.4 sort absorption, 삭.삭 = 삭, 산.삭 = 삭, 삭.산 = 산, and sorting commutes with filtering, Ints and Floats"
      cases := (vs.map litInts ++ fvs.map litTenths).flatMap fun l =>
        [(s!"산.산 {l}", sameRun s!"산.산 {l}" s!"산 {l}"),
         (s!"삭.삭 {l}", sameRun s!"삭.삭 {l}" s!"삭 {l}"),
         (s!"산.삭 {l}", sameRun s!"산.삭 {l}" s!"삭 {l}"),
         (s!"삭.산 {l}", sameRun s!"삭.산 {l}" s!"산 {l}"),
         (s!"산 (P니 {l})", sameRun s!"산 (\{x > 0.3}니 {l})" s!"\{x > 0.3}니 (산 {l})")] },
    { name := "§6.5 split and merge are inverses: 맏 (망 [r, c] v) = v, 망 [r, c] (맏 m) = m"
      cases := ms.flatMap fun m =>
        let (r, c) := (m.length, (m.headD []).length)
        let flat := litInts m.flatten
        [(s!"맏 (망 [{r}, {c}] {flat})", sameRun s!"맏 (망 [{r}, {c}] {flat})" flat),
         (s!"망 [{r}, {c}] (맏 {litMatrix m})", sameRun s!"망 [{r}, {c}] (맏 {litMatrix m})" (litMatrix m))] },
    { name := "§6.6 distributive laws over A ++ B: 닫 (Ints), 담, 달 (Ints), 닥 by ⌈, 단 by ⌊, and 당 weighted by count"
      cases := (vs.zip vs.reverse).flatMap fun (a, b) =>
        let (la, lb) := (litInts a, litInts b)
        let ab := s!"(즘 {la} {lb})"
        [(s!"닫 {la} {lb}", sameRun s!"닫 {ab}" s!"(닫 {la}) + 닫 {lb}"),
         (s!"담 {la} {lb}", sameRun s!"담 {ab}" s!"(담 {la}) + 담 {lb}"),
         (s!"달 {la} {lb}", sameRun s!"달 {ab}" s!"(달 {la}) × 달 {lb}"),
         (s!"닥 {la} {lb}", sameRun s!"닥 {ab}" s!"(닥 {la}) ⌈ 닥 {lb}"),
         (s!"단 {la} {lb}", sameRun s!"단 {ab}" s!"(단 {la}) ⌊ 단 {lb}"),
         (s!"당 {la} {lb}", sameRun s!"당 {ab}" s!"((닫 {la}) + 닫 {lb}) ÷ ((담 {la}) + 담 {lb})")] },
    { name := "§6.7 indexing by where is filtering: x[닞 ({x > p}기 x)] = {x > p}니 x, Ints"
      cases := vs.flatMap fun xs => [-2, 0, 3].map fun p =>
        let l := litInts xs
        (s!"p = {p}, {l}", sameRun s!"{l}[닞 (\{x > {p}}기 {l})]" s!"\{x > {p}}니 {l}") },
    { name := "§6.8 join laws: A 쟁 B ≅ B 쟁 A and A 잰 B ≅ B 잭 A (as sets of rows), (A 잼 B) 잼 C = A 잼 (B 잼 C)"
      cases := ((vs.zip vs.reverse).zip (vs.drop 7)).map fun ((ka, kb), kc) =>
        let a := litKeyed "a" ka (vs.headD [])
        let b := litKeyed "b" kb ((vs.drop 1).headD [] ++ List.replicate 8 0)
        let c := litKeyed "c" kc ((vs.drop 2).headD [] ++ List.replicate 8 0)
        let a := litKeyed "a" ka ((vs.headD []) ++ List.replicate 8 0)
        (s!"A {a}, B {b}, C {c}",
          sameRows s!"쟁 `k {a} {b}" s!"쟁 `k {b} {a}"
            && sameRows s!"잰 `k {a} {b}" s!"잭 `k {b} {a}"
            && sameRun' s!"잼 `k (잼 `k {a} {b}) {c}" s!"잼 `k {a} (잼 `k {b} {c})") },
    { name := "D75 membership is its bare-form predicate: 냄 v k d = {x = v}내 k d, and 냄 [a, b] k d keeps what either keeps"
      cases := vs.flatMap fun xs => [-1, 0, 4].map fun v =>
        let l := litInts xs
        (s!"v = {v}, {l}", sameRun s!"냄 {v} {l} {l}" s!"\{x = {v}}내 {l} {l}"
          && sameRun s!"냄 [{v}, 2] {l} {l}" s!"\{(x = {v}) ⌈ (x = 2)}내 {l} {l}") },
    { name := "§4.7 the math-order mirror: (G << F) x = (F.G) x, Ints"
      cases := vs.map fun xs =>
        let l := litInts xs
        (l, sameRun s!"(\{x × 2} << \{x + 1}) {l}" s!"(\{x + 1}.\{x × 2}) {l}"
          && sameRun s!"(닫 << \{x × 2}) {l}" s!"(\{x × 2}.닫) {l}") },
    { name := "decoder: decode (encode c) = c for all 1080 lattice coordinates"
      cases := Family.all.flatMap fun f => Vowel.all.flatMap fun v =>
        (none :: Quality.all.map some).map fun q =>
          let c : Coord := { family := f, vowel := v, quality := q }
          (String.singleton (encode c), decode (encode c) == some c) } ]

/-- One line per generated Float vector: its elements, then Garo's sum. The
checker sums the same elements with Python's math.fsum, an independent exact
summation, and the two must agree bit for bit. -/
def sumCheckLines : List String :=
  ((vectors 5 300).map fun xs => xs.map fun k => Float.ofInt k / 7.0 * 1.0e10 ^ (Float.ofInt (k.natAbs % 3))).map fun fs =>
    let lit := "[" ++ ", ".intercalate (fs.map renderFloat) ++ "]"
    match runValue s!"닫 {lit}" with
    | .ok v => " ".intercalate (fs.map renderFloat) ++ "\t" ++ v.render
    | .error e => e.render

/-- The cases a random pair almost never hits, each where rounding a quotient
can go wrong: subnormal results (including ties, which go to the even
neighbor), the boundary to the smallest normal, ties among normals, the edge
where a finite result becomes ∞, zero (D60.2: an exact zero quotient is 0.0),
and Ints far past the largest double. -/
def quotientEdgeCases : List (Int × Int) :=
  let p (n : Nat) : Int := 2 ^ n
  let maxDouble := (p 53 - 1) * p 971
  [ (1, p 1074), (3, p 1076), (1, p 1075), (3, p 1075), (1, 3 * p 1070),
    (1, 10 ^ 310), (7, 10 ^ 323), (1, 10 ^ 400), (-1, 10 ^ 400), (1, -(10 ^ 400)),
    (p 53 - 1, p 1075), (p 52, p 1074 * 4),
    (p 53 + 1, 1), (p 53 + 3, 1), (p 54 + 2, 2), (p 54 + 3, 2), (-(p 53 + 1), 1),
    (maxDouble, 1), (p 1024 - p 970, 1), (p 1024 - p 970 - 1, 1), (p 1024, 1),
    (-(p 1024), 1), (p 1100, p 80),
    (0, 5), (0, -5), (10 ^ 400, 10 ^ 400), (10 ^ 400 + 1, 10 ^ 400), (10 ^ 400, 3 * 10 ^ 399) ]

/-- One line per Int pair: x, y, then Garo's x ÷ y. The checker divides the
same Ints with Python's int true division, which is correctly rounded, and the
two must agree bit for bit (D45.5, D60.2). The random pairs run from small
magnitudes to far past the largest double; the edge cases follow them. -/
def quotientCheckLines : List String :=
  let random := ((vectors 6 300).zip (vectors 7 300)).map fun (xs, ys) =>
    let big (ds : List Int) : Int := ds.foldl (fun acc d => acc * 1000003 + d) 1
    let x := big (xs ++ xs ++ xs) * (if xs.length % 2 == 0 then 1 else -1)
    let y := big (ys.take (ys.length % 4 + 1))
    let y := if y == 0 then 7 else y
    let x := if xs.length > 6 then x ^ 40 else x
    (x, y)
  (random ++ quotientEdgeCases).map fun (x, y) =>
    match run s!"{x} ÷ {y}" with
    | .ok v => s!"{x} {y} {v.render}"
    | .error e => e.render

def runLaws : IO UInt32 := do
  let mut failed := 0
  for law in laws do
    match law.cases.find? (fun (_, ok) => !ok) with
    | none => IO.println s!"PASS {law.name} ({law.cases.length} cases)"
    | some (desc, _) =>
      failed := failed + 1
      IO.println s!"FAIL {law.name}: counterexample {desc}"
  pure (if failed == 0 then 0 else 1)

/-- One line per Hangul syllable, in the format tools/dump-syllables.py prints,
so the decoder can be diffed against the verifier. -/
def decodeAllLines : List String :=
  (List.range hangulCount).map fun code =>
    let ch := Char.ofNat (hangulBase + code)
    let l := code / 588
    let v := (code % 588) / 28
    let t := code % 28
    let fam := ((familyOfInitial l).map Family.name).getD "-"
    let fin := if t == 0 then "-" else finalJamo[t]!
    let valid := if (decode ch).isSome then "1" else "0"
    s!"{ch}\t{initialJamo[l]!}\t{medialJamo[v]!}\t{fin}\t{fam}\t{valid}"

end Garo
