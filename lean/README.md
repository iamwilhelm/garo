# Garo reference interpreter (Lean 4)

The language was named Kyul (결) until 2026-12-03, so git history, pull
requests, tickets and review traces from before then use that name.

An executable reading of the Garo spec (the slate-and-sprite doc
"Garo Spec"; mirrored at `../documentation/spec.md`). Its job is to find
where the spec contradicts itself or says nothing. Every result it gives
cites the spec sentence or the recorded decision that fixes it, and the
decisions it needed are in `../documentation/spec.decisions.md` (D45 onward,
made under the slate-and-sprite doc "Garo Design Principles").

It is a pure recompute engine, which D30 makes the conformance oracle: the
meaning of an expression is what evaluating it from scratch gives.

## Run

    ./check.sh                                   # build, then all checks
    .lake/build/bin/garo eval '닫 [[1, 2], [3, 4]]'
    .lake/build/bin/garo                         # the REPL (also: garo repl)

Needs the Lean toolchain (`elan`); `lean-toolchain` pins the version. There are
no dependencies, and no Mathlib.

To run Garo in a browser, `../runtime` builds this interpreter as WebAssembly
against its own C runtime in place of Lean's: `../runtime/build.py wasm`. The
`Web` library (`Web.lean`) is the entry point it exports, `garo_eval`.

## Words, the pipe, and arrays

Glued steps make a *word* that runs left to right: `닫닥` is sum, then max. Words apply
right to left, so `닫닥 m` is 닥 (닫 m) while the spaced `닫 닥 m` is 닫 (닥 m): words
read head-last, phrases head-first (D112). An open syllable glued to a word takes the whole
word (`긎닫가` is (positions, then sum) for each row); a parameter glues to its syllable
(`긱0`) and must inside a word. A value before a dot is a pipe, the data first:
`[3, 1, 4, 1, 5].{x > 1}니산님3` (D113). Arrays are written in brackets; parentheses only
group (D111). Rows W1–W19 in `examples/combinators.md` pin each rule.

## A function's item, rank and signature

A function may declare what one item of its argument looks like, and a call then runs it once
per item of a larger argument, keeping the stack's shape (D124). `F'k` declares it, where the
function is used or defined: `{듣 x}'1 day` sums each box's sides, while `{듣 x} day` sums
everything (D129). `F'(1, 0)` gives each of two arguments its own rank; equal stacks pair up,
and an argument with no stack is reused (D124.4). The operation sets the largest piece and the
rank only cuts it down, so `F'2가` is a type error and `F'0가` is `F기`. Reduce and scan with a
function that is not a primitive hand it whole slices along their path, so `Heavier더 days`
can keep the heavier of two whole days. A program names a function with `Size = {듣 x}'1`
and may declare its signature, `Size : [1] Float → Float`, which must agree with the mark
(D130). `examples/rank.md` pins each rule.

## The REPL

`garo repl` (or `garo` alone) is a session for writing expressions. Top to
bottom, the screen holds:

- the history of inputs and results (click an input to copy it back);
- the input line;
- the grapheme bar, the jamo that can come next at the cursor, which you can
  click or type;
- the explainer for the Hangul nearest before the cursor.

The bar follows the character before the cursor:

- at a new syllable, the twelve family initials;
- after a lone initial, the vowels that make a syllable with it;
- after a syllable with no final, the finals that complete one;
- after a complete one-input syllable such as 닫, the initials again, labeled
  "then": a glued syllable is the next step of the word, which runs left to
  right (`닫닥` is sum, then max);
- after a two-input or lift syllable (`곧`, `+박`), the initials too: an open
  syllable glued there takes it as F (`곧다` reduces by 곧);
- after a syllable that takes a parameter, a hint: glued (`닏3`) inside a word,
  glued or spaced when the syllable stands alone.

When the cursor is in a glued word, the explainer also shows the order its
steps run in: "this word runs left to right: 깃 → 샂 → 암0".

A click composes jamo into a syllable: ㄷ, then ㅏ makes 다, then ㄷ makes 닫.
Typing a lone jamo composes the same way, and a syllable typed whole through a
Korean input method goes in as it is. Backspace takes a syllable apart in the
same steps, so a final can be changed with one backspace and one click.

The explainer depends on what is in focus:

- for a jamo, it gives its meaning and lists the next jamo's choices;
- for a syllable, it gives its gloss and its three parts, the form and
  parameter, the type on arrays and on a table, and the core term;
- it also shows the shortest example from `examples/` that runs on its own.

The glosses are prose from spec §3. The form, types and term are computed
from the interpreter (§18's index and `cells.txt`), so they are the authority.

A line can be an expression, an `enum` declaration, or a binding
`name := expr`, as in the example tables' FIXTURE rows. Declarations and
bindings last for the rest of the session.

Keys:

- Enter runs the line;
- ↑ and ↓ browse the history;
- Ctrl-A and Ctrl-E move to the start and the end;
- Ctrl-U and Ctrl-K delete before and after the cursor, Ctrl-W the word
  before it;
- Ctrl-C clears the line, and Ctrl-D on an empty line quits.

When it quits, the session's history is printed to the terminal. When stdin
is not a terminal, it runs one line at a time and prints each result, so
`garo repl < session.txt` runs a saved session.

The REPL is the `Cli` library (`Cli/*.lean`), built around the core: `Garo`
never imports it. Its logic is pure: a state, a step per key, and a render to
screen text. `garo repl-check` drives that logic with scripted keys and
clicks, and `Cli/Terminal.lean` is the thin loop around it.

## How it is built

A syllable is three coordinates: family (initial consonant), traversal
(vowel), quality (final). D39 says its meaning is the composition of the three
and nothing else. The code gives every syllable its meaning one way, as a
term over a small core (D61, spec §3.7):

- `Core/Index.lean` (L1) computes positions and never moves a value: the
  grade, where, the partitions, lookup, bins, the row pairs of joins.
- `Core/Data.lean` (L2) moves values: gather, `each` (a vowel's units and
  their assembly, once for every family), pairs, concatenation.
  `Core/Fold.lean` aggregates a lane along a relation: all (reduce), each
  prefix (scan), each window (local).
- `Core/Term.lean` is the term type and its one evaluator.
- Each family file has a `cell` table (its row of the spec's legality matrix)
  and a `desugar` that gives every minted cell its term. A sort is
  `gather leading unit (grade < unit)` per lane; 닏 p is a gather at the
  leading positions where the running sum is below p, up to the first
  overrun (D110).
- `Families.lean` maps a coordinate to its cell and its term, and
  `garo cells` prints the whole table (`cells.txt`, checked by check.sh).

## What it covers

All twelve families of the lattice, each with an example table in
`examples/`: reduce and scan (`reduce-scan.md`), map, select, order, shape,
ref, generate, local, lift, group with the keyed (ㅐ) and grouped (ㅔ) vowels
(`group.md`), combine, plus tables (`tables.md`) and the combinators the
family examples need (`combinators.md`), and the other kinds of value and
the branching construct (`values.md`: Text, dates, enums, keyed-arm literals,
Try). Every cell of every family is either
implemented or refused with the reason the spec or a decision gives: `illegal`
(§3.2's "—"), `unminted` (no syllable minted there), `unresolved` (a ⚠ cell
still open, §8's named axes), `deferred` (the ㅢ row, D35). Statement-layer
syntax (sentences, named-function declarations, guards) is out of scope; a
program may open with `enum` declarations, one per line.

## Checks

`./check.sh` runs them all: the example tables (each row's status checked
too, and every table result checked against its schema rule), the
randomized laws (`garo laws`, one per §6 surface law it can express, plus
the duality laws and D63.2's table-is-a-matrix law), the decoder against
`../tools/verify-syllable.py`, the exact Float sum against `math.fsum`, Int ÷
Int against Python, `garo schemas` (every minted cell on tables with absent
cells, no rows and shaped cells: the result's schema against the one its rule
gives without the data, D64), the desugaring table against `cells.txt`, and
the type sweep and the §18 index (below), and the REPL's checks
(`garo repl-check`).

`GARO=<path> ./check.sh` runs every check against another build of this
command line, such as `../runtime`'s native or 32-bit WebAssembly build. It
then also diffs `garo runtime-check` (big-number and string results at the
edges of 32- and 64-bit words) between that build and Lean's own, so a
runtime that computes differently fails even where no example reaches.

## Types (D76)

`Garo/Types.lean` is the static type rule, spec §3.3 and §5.10–§5.12 in
executable form: every minted cell's result type from its inputs' types and
its parameters' values, never the data, or a static error. Only a function
operand's result type leaves a result open.

- `garo types` runs every minted cell on arrays, tables, groups and
  partitions of every element type, rank and absence, with parameters and
  operands (tens of thousands of programs). A result must have the type the rule
  gives, the rule must reject exactly what evaluation refuses as a type error,
  and a failure on data must be one the rule marks `!err`. A result that holds
  nothing is compared too: a value records whether it has a type yet, and only
  `[]` and `` [`none] `` have none (D108). A map with a function over no units
  learns its result's shape from one run on a stand-in of absent cells (D109).
- `garo signatures` prints spec §18 from the rule, by probing it.
  `signatures.txt` is the reviewed copy; check.sh compares it with the program
  and with the spec mirror's §18.
- The evaluator checks types and parameters before data (D76.2), so a wrong
  program is wrong on every input; `examples/types.md` pins each case.

## Proofs

`Garo/Proofs/Fold.lean` proves the §6 laws of the fold kernels, for every
lane of present Ints, as Lean theorems; `lake build` checks them, so a kernel
change that breaks one fails the build. Reduce, scan and local each get a
closed form for all six quality finals, and from those:

- scan is reduce of each prefix (D30's oracle), so the last of a scan is the
  reduce (§6.2). For Ints the scan kernel is an incremental loop, so this
  compares two pieces of code;
- sum, count and product distribute over `A ++ B`, and max and min do when
  both sides are nonempty (§6.6). Every reduce gives the
  same value for any reordering of the lane (§6.1); max and min are
  idempotent, and so is the mean (`Garo/Proofs/Mean.lean`, D82): doubling an
  Int division's sum and count gives the same double;
- the mean is the sum ÷ the count (§6.12), and the scan of `A ++ B` is A's
  scan, then B's moved up by A's sum (§6.9);
- the full window is the reduce, a window's mean is its sum ÷ the width,
  and for sum, max and min a window of one is the element (D52);
- absence propagates through every quality final (D45.4).

`Garo/Proofs/Order.lean` does the same for sorting. A sort is a gather at
the grade, and the grade is one stable insertion sort (`sortStable`), so the
theorems are about `grade`, `gatherItems` and `whereTrue`. They are stated
once for any `OrderedLane`: an element type with the order Garo's comparison
gives it, proved a strict weak order with no ties. The instances are every
type with an order Lean can reason about: Int, Date and Duration (as Ints),
Bool, Sym and Text (by code point), and an enum's values (by declaration):

- the grade lists every position once, by value, and equal values by
  position, and it is the only list of positions that does (D48.1's
  stability); a sort of a lane is its values in ascending or descending order;
- §6.4: sorting twice is sorting once (산.산 = 산, 삭.삭 = 삭), a sort
  forgets the order it was given (산.삭 = 삭, 삭.산 = 산), and a sort
  commutes with a filter, `산 (P니 x) = P니 (산 x)`, for any P;
- D48.1's 삭 x = 삿 (산 (삿 x)), and 삿 (삿 x) = x for a vector of any type;
- on Ints, sorting keeps every quality final's reduce, and a sorted lane is
  its own running max (락 (산 x) = 산 x).

`Garo/Proofs/FoldTypes.lean` takes the fold laws to the other types (D77).
What a law looks at decides where it holds:
- count looks at nothing, so its laws hold for every type;
- max and min look only at the order. For every ordered type they ignore
  the lane's order, ignore repeats, split over `A ++ B` when both are
  nonempty, and survive a sort;
- sum and mean use the type's arithmetic. A Duration is a whole number of
  days, so its sum, and a Date's or a Duration's mean, ignore the order. A
  Text's sum is its concatenation, so `text_sum_depends_on_order` and
  `sort_changes_text_sum` prove that §6.1's commutativity fails for Text.

Floats need no fact about Floats for two results. A Float sum is exact
(D45.1), so the sum and the mean ignore the lane's order. And the incremental
scan gives each prefix's reduce, bit for bit, for every final
(`float_scan_is_prefix_reduce`, D30's oracle). For every other type the scan
reduces each prefix by construction.

§6.4's grade correspondence, `x[샂 x] = 산 x`, holds by construction: 산
desugars to a gather at 샂's grade.

`Garo/Proofs/Fusion.lean` proves §6.3's fusion laws about `eachUnit`, the
code that cuts an array into units, runs a function on each, and stacks the
results back (D78). `eachUnit` was a `partial def`; it is now total, so these
are the first theorems about that plumbing. Each law holds for every F and G
that do not fail and give one result shape and element type:

- map-map, in its general form `G기 (F기 d) = {G기 (F x)}기 d`, on arrays of any
  shape and type, and as `(F.G)기 d` when F returns one scalar per element
  (#71: with an array-valued F the two forms differ);
- select-select, `G니 (F니 d) = {F x ⌊ G x}니 d`, on vectors;
- select-map ordering, `F기 (P니 d) = P니 (F기 d)`, under `P (F x) = P x`, when the
  term gives F's map of nothing F's result type (when P keeps nothing and F
  changes the type, the two empty results differ in type, #68);
- `닥 (F기 d) = F (닥 d)` for a non-decreasing F, on a nonempty lane of any
  ordered type.

The conditions are part of the result, and each asks only about the values
the functions are given: a real closure, which refuses a value of the wrong
type, still meets them on its own data. Fusion reorders evaluation, so with a
failing F or G the two forms can report different first errors; and stacking
refuses different shapes and widens Ints among Floats, which a fused pass does
not. A concrete F and G in the file show the hypotheses can be met.

`Garo/Proofs/Join.lean` proves §6.8's join laws about the join code
(`joinPairs`, `joinOnKey`, `Table.pick`, D79): inner join is associative,
exactly (the same rows, columns and key column, in the same order), full
outer alignment is symmetric, and left and right joins are mirrors, the last
two as the same rows and columns in any order. The keys must be of one type
whose `=` is equality, one key value per row (a key column of arrays is now
refused: it built malformed tables), the columns well formed, and no column
name on two tables but the key. Int and Float keys mixed compare by exact value
(D90), so `=` stays transitive and the join associative; that case is checked by
example, since a law over all Floats needs lemmas about Lean's Float model.

`Garo/Proofs/Shape.lean` proves §6.5's shape laws, for every element type
(D80): transpose is an involution on every vowel (`맛.맛 x = x`, and 멋 and 믓
likewise), split and merge are inverses on ㅏ's and ㅓ's axes whatever the
other axes are, and trim undoes pad along any axis. The array must hold as
many elements as its shape says, and the dimensions must fit. ㅡ's split,
merge, pad and trim read the flat run, so there the laws hold for a vector,
and merge then split for an r × c matrix. Transpose rests on a general theorem: permuting an array's axes
twice by any involution gives it back. Pad and trim rest on
`Garo/Proofs/Lanes.lean`: `lanes`, which cuts an array into lanes along an
axis, and `assemble`, which puts them back, are inverses.

`Garo/Proofs/UnitFusion.lean` proves map-map fusion on the other units, for
every G (D81): on a matrix's lanes (가 on its rows, 거 on its columns), on a
table's rows, and for dispatch on value groups (개). Both forms hand G the
same units in the same order, so G has no condition. The input must have at
least one unit, and F must not fail, with its result for each unit what the
next pass cuts back into that unit (a vector of one length per lane, a record
of one schema per row, an item per row of each group). Proving the table-row law found that a record field with
no present value became an Int column; it now keeps its own type, as a map's
array results do (D81.3, example T25).

`Garo/Proofs/Partition.lean` proves §6.7's partition laws (D83). Every
partition holds every row once, whatever the keying (첮 칮 첨 첫 첟 청), with no
fact about `=` needed. The groups' sizes add up to the row count, and the
grouped sums of an Int column add up to its sum, for a column that holds as
many elements as its shape says. A keyed form's partition is the grouped
form's, so `keyed_f key data = grouped_f (data[첮 key data])` holds for
programs that succeed; the two can report different errors. And `x[닞 (P기 x)]
= P니 x` on a nonempty vector. Every partition by value with a row meets D81's
group law's partition hypotheses, an enum key's included: its unused values'
empty groups are allowed (D84).

`Garo/Proofs/Dispatch.lean` proves §6.11's dispatch laws over value groups
(D85). Restoration is exact: row j of a group's rows holds item j of its
result. For arms that work row by row, the grouped run gives each row what its
arm gives that row alone (the factorization), and for total ones it is a
select (if-conversion). Only taken arms matter, and an operand that ignores its
key depends only on the partition. An arm that reads its whole group sees the
group, so for it the grouped form is the meaning. Dispatch reports the first
failing group's error, in partition order (§17.7, D88).

`Garo/Proofs/DispatchTables.lean` proves the same laws for dispatch over a
table's rows, where each group gives back a table of its rows (D86): a group's
rows of the result are its result table, the factorization and if-conversion
for row-by-row arms, untaken arms, key-ignoring, and the error rule. It also
proves D81's group fusion there, for every second operand. The scatter reads
the data table only when no group has a result.

`Garo/Proofs/Arms.lean` proves keyed-arm coverage: a literal with no else arm
whose checks pass has an arm for its key (D87). It proves how a key is read,
and that the Option literal mapped over an array is `깊 p` when the fill has
the array's type, or the array is Float with a present cell and the fill an
Int, and under D91, which meets each arm's result to every arm's type, for
every Int and Float pairing whatever the data holds (Design queue #74, resolved). The evaluator's dispatch is partial, so these are
theorems about the kernels it calls.
`Garo/Proofs/JoinRows.lean` proves §6.8's join row counts (D57): `|잰| = |잼| +
|잿|`, `|쟁| = |잰| + |B 잿 A|`, `|쟂| = |잼|`, `|A 잰 B| = |B 잭 A|` and `|좀| =
|A| · |B|`.

`Garo/Proofs/Incremental.lean` proves §6.10's incrementalization laws at the
aggregate kernels (D92). Sum, count and product are fully incremental for Ints,
product except at a zero factor. A Float sum is fully incremental through the
exact sum's state, for finite elements; deleting an infinity needs a count of
infinities, which that state does not keep. Max and min insert anywhere for
every ordered type and at the end for Floats, and a delete needs more than the
max. A Text sum joins its parts, a mean is its sum over
its count, and absence is counted.

`Garo/Proofs/SetOps.lean` proves the set operations' laws (D93): exactly which
rows 즏 즌 즛 keep, that every result is in first-appearance order with no two
rows that compared equal, that A ∪ A and A ∩ A are A's distinct rows and A ∖ A
is empty, and that union loses no row, for equality among the input's rows that
is reflexive and transitive.

`Garo/Proofs/TableSort.lean` proves that two stable sorts by key compose, the
last as the primary key (D94): a sort by key 1 then by key 2 orders the rows by
key 2, ties by key 1, ties by original position, and only that order does. It
holds at the interpreter's grade, and the two gathers are one.

`Garo/Proofs/Reshape.lean` proves the pivot round trips (D95). On a long table
with every (row key, column value) pair once, key-major, 맴 gives the wide table
and 맷 gives the long table back, with the column key as its names, Syms. 맴
after 맷 is a type error, because that key is a Sym (#75). The column key is an
enum or a Bool, and its value names differ from the three column names, since
they become the wide table's columns; the row key has one key type.

`Garo/Proofs/JoinGaps.lean` proves the join laws D79 left open (D96). A key
named on each side is the one-name join after B's key is renamed. The anti
join keeps A's rows whose key is in no row of B: two anti joins are one
against both tables' keys, `A 잿 A` is empty, and `A 잿 (A 잿 B)` is the semi
join. 쟂 gives the inner join's pairs, and `F재` the pairs F gives true for;
on key equality those are the inner join's.

`Garo/Proofs/Structure.lean` proves the structure laws (D97). 즘 is
associative, on arrays of one type and item shape and on tables with the same
columns, and the empty array of that item shape is its identity. 좀 and 짐 are
associative, and inner join is symmetric for D79's keys (not Float keys). 좀
has no identity, since a table with no columns has no rows.

`Garo/Proofs/Delta.lean` proves the delta laws of maps, filters and joins
(D98), §6.10 for the operators between the aggregates. A map or filter of
`x 즘 y` is the map or filter of each, concatenated. New rows of A give the
old join, then the new rows' join: `(A 즘 ΔA) 잼 B = (A 잼 B) 즘 (ΔA 잼 B)`.
New rows of B give the same rows, in another order. The parts must have one
element type: 즘 converts an Int part meeting a Float one, which can round it.

The laws `garo laws` only spot-checks are being proved, filed in their
family's file (D99). So far: a bare form with `+ × ⌈ ⌊` is the final it twins
(`Fold.lean`), `<사` and `>사` are 산 and 삭 (`Order.lean`), a mean is its sum
over its count for Ints and Floats on a lane with an element
(`FoldTypes.lean`), the mean's two parts distribute over A ++ B when it has
an element (`Fold.lean`), and the decoder inverts the encoder on
all 1080 coordinates (`Lattice.lean`). The select family's laws are in
`Select.lean` (D100): 닉 p and 닌 p are their bare forms, a criterion and its
complement split the count, 님 n keeps the first n, 닞 counts the trues, 냄 is
`{x = v}내`, and 닏 p is the first items while the running sum stays below p,
for every Int since D110. D101
adds the gathers (`Gather.lean`: picks, tiling, zero padding), the generate
family (`Generate.lean`: 튿 is the positions, and their sum), and how many
windows 닢 keeps (`Select.lean`). D102 proves the vowel duality on matrices
(`Vowels.lean`): ㅓ on m is ㅏ on its transpose, transposed back when the
result keeps the axis, for reduce, scan, sort, window, select, shape and pick.
D106 adds a pointwise final with a vector parameter (`VowelParam.lean`): the
vowel picks the vector's axis, so 갇 and 걷 differ, and 걷 q m is still
맛 (갇 q (맛 m)). D107 writes down three rules that decide the edge cases, and
proves the one law it restates: on equal shapes an interpolating lift is the
zip of the two Float conversions (`lift_interpolate_same` in `Lift.lean`).
D103 proves the zip, lift and inner-product laws (`Lift.lean`): on equal shapes a
lift is pointwise (but interpolation), from the right it is a map over rows
when the row fits the matrix and the matrix has a row, and `둗 a b = 닫 (a × b)`.
D104 proves how Float sums combine (`FloatSum.lean`): a concatenation's
exact-sum state is the merge of its parts' states, so a rollup of groups, a
running total across batches and a tiled lane are exact through their states,
and zeros of either sign leave a sum alone. Adding rounded totals, or
multiplying a rounded sum, is shown to give another double.
D105 proves Float order from Lean's Float model and the order laws on it:
sorting Floats, the grade, Float max and min bit for bit (D89), Float keys in a
table sort, and Float rows in the set operations. One law fails for Floats: a
sorted lane need not be its own running max, since `락 (산 [0.0, -0.0])` is
`[0.0, 0.0]`.

The kernel theorems are about the kernels and the plumbing that cuts arrays
into units, not the evaluator around them. The evaluator around `eachUnit` is a `partial def`, which Lean
cannot reason about, so the fusion theorems take the functions it hands
`eachUnit` as given. Lean 4.36 defines `Float` in Lean, as an IEEE 754
binary64 model, so a fact about given Floats is proved by evaluating it
(`float_prod_order`, `float_sum_of_totals`). A law over all Floats is proved
in two cases. The sum laws run on the exact sum's integer units and need no
fact about the model (D45.1, D92, D104). The order laws need facts about the
model's comparison, which Lean does not ship, so `FloatOrder.lean` proves them
from the model's definitions (D105): `<` is a strict weak order on Floats with
no NaN, `==` holds when neither is below the other, and two tied Floats are the
same bits or the two zeros. On those rest sorting Floats (`FloatSort.lean`),
Float max and min under D89 (`FloatMaxMin.lean`), and Float rows in the set
operations (`FloatSets.lean`). Not proved: the laws that depend on how a Float
result rounds (a product, the mean of doubled data), and comparison between an
Int and a Float (D90). Sorting a table by key gathers its rows at the keys'
grade, and D94 proves that two key sorts compose (`TableSort.lean`), for Float
keys too. `garo laws` still checks the surface forms end to end, and the Float forms.
The proofs use core Lean only: its `List.Perm`, `List.Pairwise` and
`Perm.eq_of_pairwise` (two sorted permutations of one list are equal) are all
the sort proofs need.

## Layout

| File | What it holds |
| --- | --- |
| `examples/*.md` | The example tables, one per family group: spec and test in one. Read these first. |
| `ROADMAP.md` | The order of work and the rules it follows |
| `Garo/Lattice.lean` | Syllable decoding (§3), and the `Form` and `Cell` types |
| `Garo/Value.lean` | Scalars, arrays, printing, array literals |
| `Garo/Datum.lean` | The other kinds of value: tables, records, partitions, value groups |
| `Garo/Num.lean` | The primitive math symbols, pointwise application, the exact Float sum |
| `Garo/Axis.lean` | Lanes along an axis, and how results go back in place |
| `Garo/Op.lean` | Function operands, and a syllable's arguments |
| `Garo/Core/*.lean` | The core every cell is written in: Index (L1), Data and Fold (L2), Term |
| `Garo/Family/*.lean` | One file per family: its cell table and its desugaring |
| `Garo/Families.lean` | The registry: coordinate → cell, and coordinate → term |
| `Garo/Cells.lean` | The desugaring table: printing, duplicates, the D39 report |
| `cells.txt` | Every minted cell's term, reviewed; check.sh compares it |
| `Garo/Syntax.lean` | Lexer and right-to-left parser (§14.2) |
| `Garo/Eval.lean` | The evaluator: enum declarations, named functions, keyed-arm dispatch, Try |
| `Garo/Schema.lean` | The schema checker: each table result's schema, a second way (D64, D74) |
| `Garo/Types.lean` | The static type rule for every minted cell, and the type sweep (D76) |
| `Garo/Signatures.lean` | Prints spec §18 by probing the type rule |
| `signatures.txt` | The §18 index, reviewed; check.sh compares it |
| `Garo/Proofs/Fold.lean` | Theorems: the fold kernels' §6 laws on Ints |
| `Garo/Proofs/Order.lean` | Theorems: the grade, and the sort laws (§6.4, D48.1), for every ordered type |
| `Garo/Proofs/FoldTypes.lean` | Theorems: the fold laws for the types other than Int, and the Text sum's order dependence (D77) |
| `Garo/Proofs/Fusion.lean` | Theorems: §6.3's fusion laws about `eachUnit`, for every F and G (D78) |
| `Garo/Proofs/Join.lean` | Theorems: §6.8's join laws, for keys of one type (D79) |
| `Garo/Proofs/Lanes.lean` | Theorems: `lanes` and `assemble` are inverses |
| `Garo/Proofs/Shape.lean` | Theorems: §6.5's shape laws, on every vowel (D80) |
| `Garo/Proofs/UnitFusion.lean` | Theorems: map-map fusion on lanes, a table's rows and groups, for every G (D81) |
| `Garo/Proofs/Mean.lean` | Theorems: §6.1's mean idempotence for Ints, Dates and Durations, and the Int division's rounding (D82) |
| `Garo/Proofs/Partition.lean` | Theorems: every partition holds every row once, the groups add up, keyed is grouped, indexing by where is filtering (§6.7, D83) |
| `Garo/Proofs/JoinRows.lean` | Theorems: §6.8's join row counts (D57, D83) |
| `Garo/Proofs/Dispatch.lean` | Theorems: §6.11's dispatch laws over value groups (D85) |
| `Garo/Proofs/DispatchTables.lean` | Theorems: the same laws over a table's rows, and D81's fusion there (D86) |
| `Garo/Proofs/Arms.lean` | Theorems: keyed-arm coverage, key readings, and the Option literal as a fill (D87) |
| `Garo/Proofs/Incremental.lean` | Theorems: §6.10's incrementalization laws, at the aggregate kernels (D92) |
| `Garo/Proofs/SetOps.lean` | Theorems: the set operations' laws, 즏 즌 즛 (D93) |
| `Garo/Proofs/TableSort.lean` | Theorems: sorting a table by key, and composed sorts (D94) |
| `Garo/Proofs/Reshape.lean` | Theorems: the pivot and unpivot round trips (D95) |
| `Garo/Proofs/JoinGaps.lean` | Theorems: a key with two names, the anti, index-pair and predicate joins (D96) |
| `Garo/Proofs/Structure.lean` | Theorems: concatenation, cross join and zip laws, and inner join's symmetry (D97) |
| `Garo/Proofs/Delta.lean` | Theorems: the delta laws of maps, filters and joins (D98) |
| `Garo/Proofs/Lattice.lean` | Theorem: the decoder inverts the encoder on every coordinate (D99) |
| `Garo/Proofs/Select.lean` | Theorems: the select family's laws, D47 and D75 (D100), and D52.2 (D101) |
| `Garo/Proofs/Gather.lean` | Theorems: gathers on a vector: picks, tiling, zero padding (D101) |
| `Garo/Proofs/Generate.lean` | Theorems: the generate family's positions and their sum (D101) |
| `Garo/Proofs/Vowels.lean` | Theorems: the vowel duality on matrices, ㅓ as ㅏ on the transpose (D102) |
| `Garo/Proofs/Lift.lean` | Theorems: the zip, lift and inner-product laws (D103) |
| `Garo/Proofs/FloatSum.lean` | Theorems: Float sums made of sums, through the exact state (D104) |
| `Garo/Proofs/FloatOrder.lean` | Theorems: Float `<` and `==` from Lean's Float model; ties are the same bits or the two zeros (D105) |
| `Garo/Proofs/FloatSort.lean` | Theorems: §6.4's sort laws, the grade and composed key sorts for Floats (D105) |
| `Garo/Proofs/FloatMaxMin.lean` | Theorems: Float max and min under D89, bit for bit (D105) |
| `Garo/Proofs/FloatSets.lean` | Theorems: Float rows meet the set operations' hypotheses (D105) |
| `Garo/Proofs/VowelParam.lean` | Theorems: the vowel duality with a vector parameter (D106) |
| `Garo/Examples.lean` | Runs the example tables and checks each row's status |
| `Garo/Laws.lean` | Randomized checks of the §6 laws |
| `Main.lean` | The command line: dispatches `garo eval`, `garo repl` and the check commands |
| `Cli/Keys.lean` | The REPL: terminal bytes decoded to keys and clicks |
| `Cli/Line.lean` | The REPL: the input line's edits, and jamo composed into syllables |
| `Cli/Explain.lean` | The REPL: the grapheme bar's choices and the explainer's text |
| `Cli/Repl.lean` | The REPL: session state, a step per key, and the screen |
| `Cli/Terminal.lean` | The REPL: raw mode, the read-and-paint loop, the line mode without a terminal |
| `Cli/Checks.lean` | The REPL's checks, driven with scripted keys (`garo repl-check`) |
| `Cli/RuntimeCheck.lean` | Big-number and string results for comparing runtimes (`garo runtime-check`) |
| `Web.lean` | The C entry point for embedding, `garo_eval`, which `../runtime` builds into WebAssembly |
| `../tools/check-sums.py` | Checks the exact Float sum against Python's `math.fsum` |
| `../tools/check-quotients.py` | Checks Int ÷ Int against Python's correctly rounded `int / int` |
