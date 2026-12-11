# Roadmap: every family of the lattice in the reference interpreter

Working notes for building the interpreter out from reduce and scan to all twelve
families. Kept in the repo so the plan survives between sessions.

## Operating rules (from the founder, 2026-11-27)

- The guide is the slate-and-sprite doc **Garo Design Principles** (binder
  "Garo"). Every decision cites the principles it applies, by number.
- The founder delegated the decisions, including the tensions and #40. The at-risk
  principles (A1–A8) and the tensions (T1–T5) are tentative: lean on them only with
  a stated reason.
- The spec of record is the slate-and-sprite doc **Garo Spec**. Read it there
  (`read_doc`, id 019df9015d38764a8d328c7e2379df1b), not the mirror.
- Decisions are recorded in `documentation/spec.decisions.md`, one D-entry per
  family (D45 onward), status "DECIDED (agent, under the Design Principles)". The
  spec is swept in one batch at the end, then the mirror is refreshed.
- One family at a time: example table first, then code, then laws, then
  `./check.sh` green, then a commit.
- Keep the Lean readable by a person: one file per family, a NOTE on each design
  choice, no clever tricks, prune what a ruling makes dead.

## Example-row statuses

| Status | Meaning |
| --- | --- |
| SPEC | the spec states it |
| DERIVED | one stated step from the spec, usually D39's composition rule |
| DECIDED | settled by an agent decision (D45+), citing the principles |
| UNDECIDED | refused on purpose because the founder pinned it (none at present) |
| SCOPE | defined by the spec, not implemented yet |

## Order of work

1. Close slice 1 (reduce ㄷ, scan ㄹ): D43 (left folds), #40, the open slice-1
   questions. Prune the candidate-reading machinery once nothing needs it.
2. Function values: primitives, blocks, derived syllables, `~`, `|`, `@`, `.`, trains —
   only as far as family examples need them.
3. Array families, in dependency order: map ㄱ, select ㄴ, order ㅅ, shape ㅁ,
   ref ㅇ, generate ㅌ, local ㅎ, lift ㅂ.
4. Relational: group ㅊ (partitions, a new value kind), then the keyed ㅐ and
   grouped ㅔ vowels across families, then combine ㅈ (tables).
5. Sweep the spec, refresh the mirror, final pruning pass.

## Cells in scope

Per §3.2's legality matrix: ✓ cells are implemented; ~ cells ("possible but niche")
and ⚠ cells stay refused unless the family's design work earns them (principles 4,
19); the ㅢ row is deferred by D35 for every family.

## Progress

- 2026-11-27: slice 1 closed (D45). Map (ㄱ) done (D46). Select (ㄴ) done (D47). Order (ㅅ) done (D48). Shape (ㅁ) done (D49). Ref (ㅇ) done (D50). Generate (ㅌ) done (D51). Local (ㅎ) done (D52). Lift (ㅂ) done for arrays (D53); keyed merges wait for tables. Inner product (D54). Tables (D55, R1). Group and the ㅐ/ㅔ vowels (D56, R2). Combine (D57, R3): every family is implemented.

## Slice-1 decisions (now D45 in spec.decisions.md)

1. #40: a Float sum is the exact sum rounded once (닫, 랃; 당 = 닫 ÷ 담).
2. A bare form whose operand is a primitive with a quality-final twin IS that final
   (`+다` = 닫, `×다` = 달, `⌈다` = 닥, `⌊다` = 단; same for scan).
3. Empty lanes: sum 0, product 1, count 0; max, min and mean are absent, for every
   element type; a bare fold of a block over an empty lane is absent.
4. Count propagates absence (D40 §2, in force; its stale "pending" header is fixed).
5. Int ÷ Int is a Float; the mean of Ints is a Float (§5.5 amended).
6. Bool is not numeric (no 0/1 coercion); Bool stays ordered, false < true.
7. 닺 and 랏 retired.
8. A shape mismatch is the `domain` error kind (no new kind).
9. Scalars (rank 0) extend implicitly; every other mismatch needs a lift; the
   lift + ㅣ cell is empty until earned (T1).
10. Kept as interpreter syntax, not spec: `[]` is Int, `-` glued to a digit is a
    negative literal, `` `none `` writes an absent element in tests. Ragged
    literals stay refused until a family needs nesting.

## The relational plan (decided 2026-11-27, to be recorded as D55–D57)

Done so far: the ten array families and the inner product (D45–D54). What
remains needs new kinds of value, so the evaluator moves from arrays to a
`Datum`: an array, a table (named columns of one length, §2.2), a record (one
row, for blocks over rows), a partition (keys + index lists per group, §5.7),
or value groups (`col[p]`, §6.7: a partition applied to a column).

R1 — tables (D55). Literal `Table {a: [..], b: [..]}` (§2.2), field access
`t.a` (§4.2), indexing `x[positions]` (§6.7), rows as records in blocks
(`{x.status = `shipped}니 t`, §9.6). Families on tables: select's bare form
keeps rows; ref's bare form projects rows (`{x.name}어 t`, "project / access by
function"); 엄 picks rows; 샌/색 sort rows by keys. Example rows can bind
fixtures (`name := expr`, status FIXTURE).

R2 — group (ㅊ) and the ㅐ/ㅔ vowels (D56). 첮 key data (first-appearance order,
D35), 칮 data (by its own values), 첟 p (sessionize by running sum), 첨 n (n
equal-count chunks, the founder's mint-pass ruling), 첫 (runs), 청 n (quantile
bins); 싲 bounds data (bins, the mint-pass ruling: order + ㅣ + ㅈ, left-closed,
D35). `col[p]` gives value groups. Grouped forms (ㅔ) consume value groups:
aggregations (덷, 뎀 also takes a bare partition) and 엠 n return a table
{key, value} (resolving #43: the output schema is stated); scans, windows and
sorts within groups return an array aligned to the rows. Keyed forms (ㅐ) are
the fused shorthand, keyed_f key data = grouped_f (data[첮 key data]) (§6.7);
F개 key data applies F to (key, group). Keyed lift 백/밴/뱀 merges two {key,
value} tables. Keyed select: `F내 k d` keeps items whose key passes F.

R3 — combine (ㅈ) (D57). Keyed joins take the key column's name as their value
parameter: `잼 `id A B` (§9.4.2: keys are always explicit; §3.3's infix
`A 잼 B` has no slot for one in the expression layer). Finals: 잼 inner, 잰
left, 잭 right, 쟁 full outer, 잿 anti, 쟂 index pairs {left, right}; bare
`F재 A B` theta-join over two records. Output: the key column once, then A's
columns, then B's; a name collision is an error; rows left-major, unmatched
right rows appended (D35). 좀 cross join (ㅗ), 짐/진/직/징 zip by position (ㅣ:
strict, keep left, keep right, keep both), 즘/증 concatenate (ㅡ: same columns,
union of columns). The other combine cells stay empty until earned.

## Remaining (after every family, 2026-11-27)

1. Done (D58): `@`, `.`, trains, a syllable with its parameters as a function.
2. Done: pruning (one count helper, dead helpers removed, no `unimplemented` cell).
3. Done in two passes: D43–D58 swept into the slate-and-sprite spec, the
   mirror replayed from the edit log and checked by SHA-256 against it.
   D44's types-and-level tag on every §6 law: done in the D67–D75 sweep, after
   `garo laws` gained a check for every surface law it could express.
4. Done: README, hindsight.

## The core and the data model (2026-11-27)

1. Done (D61): every family desugars into the core (`Garo/Core/`); the
   desugaring table is checked for duplicates and against `cells.txt`, and
   the D39 report lists the 21 finals whose term depends on the vowel, each
   by a recorded decision.
2. Done in the spec (D62–D65): the data model (§2.2), the vowels on a table
   (§2.2.1, a table is a matrix with named, typed columns), matrices and
   tables (§2.2.2), wide and long (§2.2.3), and the schema rule (§5.7).
3. Done (Phase C): tables under D63's vowels, with a law that a flat table and
   its matrix agree under every lane cell; groups of rows and a record per
   group (D63.5); D64's refusals; 맴, `F매`, 맷 (D65); and the schema checker
   (`Garo/Schema.lean`, D74), a second path to every table result's schema,
   absence included. Absence lives in the schema, not in runtime flags: the
   runtime sees only whether a column has absent cells, which the checker
   tests against the rule. Records as documents, sum types and schema
   versioning come after.

## Values and branching (slice 3, 2026-11-27)

Done: record literals and records as results (D69), `<<` (§4.7), Text (D71),
dates and durations (D72), enums (D67), the keyed-arm literal and named
parameters (D68), Try and Results (D70), `F개` as dispatch (D73), and 냄 for
`WHERE k IN p` (D75). A program may open with `enum` declarations, one per
line.

Still out of scope: the statement layer (sentences, named-function
declarations, guards), taking a text apart (#59), and `Time`.

## Types (D76, 2026-11-27)

Done: a static type rule for every minted cell (`Garo/Types.lean`), checked
against evaluation by `garo types`; the evaluator checks types and parameters
before data; the §18 index printed from the rule (`garo signatures`); and the
types written into the spec (§2.1, §3.3, §4.1, §5.10–§5.12, §18).

## Proofs (2026-11-28)

1. Done: the fold kernels' §6 laws on Ints, as theorems in core Lean
   (`Garo/Proofs/Fold.lean`): §6.2, §6.6, §6.9, §6.12, D45.4, D52's full
   window, window of one (sum, max, min) and window mean, and §6.1's order
   independence and max/min idempotence. Mean idempotence followed in step 8.
2. Done: the sort laws on Ints, in core Lean (`Garo/Proofs/Order.lean`):
   §6.4's idempotence, absorption and commuting with a filter, D48.1's
   descending-as-reversed-ascending, and the grade's exact order (by value,
   ties by position). Core Lean's `List.Perm` and `Perm.eq_of_pairwise` were
   enough; Mathlib was not needed. Covered since by D94: sorting by key on a table
   (equal keys tie, so laws there are about stability, such as §9.17.5's
   stable composition).
3. Done: the laws by element type (D77, `Garo/Proofs/Order.lean` and
   `Garo/Proofs/FoldTypes.lean`). The sort laws hold for every ordered type;
   count for every type; max and min for the ordered types; Duration sums and
   Date and Duration means. Floats get the exact sum's order independence
   and §6.2's scan oracle, with no fact about Floats. Found on the way: a Text
   sum depends on the order (spec amended, D77.1), and Float max and min
   depended on the order of two tied zeros (#70; now they order -0.0 below
   0.0, D89).
4. Done: §6.3's fusion laws, for every F and G (D78,
   `Garo/Proofs/Fusion.lean`). `eachUnit` is now total, with a termination
   measure. Map-map's general form replaced the one that failed for an
   array-valued F (#71, spec amended). The laws hold for functions that do
   not fail: fusion can change which error is reported first.
5. Done: §6.8's join laws (D79, `Garo/Proofs/Join.lean`): inner join's
   associativity, exactly, and the full outer join's symmetry and the
   left/right mirror, as the same rows. For keys of one type; mixed Int and
   Float keys compare exactly (D90), checked by example.
6. Done: §6.5's shape laws (D80, `Garo/Proofs/Shape.lean`): transpose is an
   involution on every vowel, split and merge are inverses on ㅏ's and ㅓ's
   axes (on ㅡ, for a vector or an r × c matrix), and trim undoes pad along
   any axis, for every element type. Under
   them, `lanes` and `assemble` are inverses (`Garo/Proofs/Lanes.lean`).
7. Done: map-map fusion on the other units, for every G (D81,
   `Garo/Proofs/UnitFusion.lean`): a matrix's lanes, a table's rows, and
   dispatch on value groups. A record field with no present value now keeps
   its own type when records stack (D81.3).
8. Done: §6.1's mean idempotence for Ints, Dates and Durations (D82,
   `Garo/Proofs/Mean.lean`). Doubling an Int division's sum and count gives
   the same double: one more exact quotient bit and the folded sticky bit
   round the same.
9. Done: §6.7's partition laws and §6.8's join row counts (D83,
   `Garo/Proofs/Partition.lean`, `Garo/Proofs/JoinRows.lean`). Every partition
   holds every row once, and a partition by value over keys that are not an
   enum meets D81's group law's partition hypotheses.
10. Done: D81's group law with empty groups (D84). The scatter reads only
    the groups with a row, so an empty group's placeholder never matters.
11. Done: §6.11's dispatch laws over value groups (D85,
    `Garo/Proofs/Dispatch.lean`), and over a table's rows with D81's fusion
    there (D86, `Garo/Proofs/DispatchTables.lean`). Dispatch's error order is
    its first failing group's (D88).
12. Done: keyed-arm coverage, key readings, and the Option literal as a fill
    (D87, `Garo/Proofs/Arms.lean`). The literal's type gap is closed (D91).
    Next, if wanted: a total evaluator, which needs a design decision; the
    Choose fork and dispatch itself wait for it.
13. Done: §6.10's incrementalization laws at the aggregate kernels (D92,
    `Garo/Proofs/Incremental.lean`). Deleting a Float ∞ needs a count the
    exact sum's state does not keep.
14. Done: the set operations' laws (D93, `Garo/Proofs/SetOps.lean`).
15. Done: sorting a table by key, and composed sorts (D94,
    `Garo/Proofs/TableSort.lean`).
16. Done: the pivot and unpivot round trips (D95, `Garo/Proofs/Reshape.lean`).
    Unpivot after pivot gives a complete key-major long table back, with the
    column key as Syms; pivot after unpivot is a type error (#75).
17. Done: the join laws D79 left open (D96, `Garo/Proofs/JoinGaps.lean`): a
    pair of key names is a rename; the anti join, index pairs and predicate
    join have closed forms and laws.
18. Done: the structure laws (D97, `Garo/Proofs/Structure.lean`): 즘 is
    associative with the empty array as its identity, 좀 and 짐 are
    associative, and inner join is symmetric for D79's keys (not Float keys).
    좀 has no identity.
19. Done: the delta laws of maps, filters and joins (D98,
    `Garo/Proofs/Delta.lean`): new elements and new rows of A pass through on
    their own; new rows of B give the same rows in another order. Not
    covered: a grouping's delta, and the outer joins'.
20. In progress: the laws `garo laws` only spot-checks (D99 onward), each
    filed in its family's proof file. Done: resolution of bare forms and
    sort twins, the mean, and the decoder (D99); the select family and
    membership (D100); gathers, generate and windows on vectors (D101); the
    vowel duality on matrices (D102); zip, lift and the inner product (D103);
    Float sums made of sums (D104); Float order, sorting, max and min, and set
    rows (D105); the vowel duality with a vector parameter (D106);
    interpolation on equal shapes (D107). Left:
    arg-max, lookup by position keys, the identity's row sums and generate's
    axis patterns, 닐 and 닝, and the Float laws that depend on rounding. Not
    provable as stated: D58's combinators and §4.7's `<<`, which run only
    through the evaluator and the parser.
21. Last: the type rule's soundness, once the rule stops changing.

Next for the static pass: typing function operands, so the 1,334 programs whose
type is F's get one (#68); arm coverage and a classifier's bucket count at
formation; and the open questions #63–#66 (#67, typed empty arrays, is resolved
by D108).
