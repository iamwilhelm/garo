# Types before data (§5.12, D76)

What a program's types decide, and the order the interpreter checks them in.
Statuses are as in `reduce-scan.md`.

## Decisions this table rests on

1. **Every minted cell has a static type rule** (D76.1), written per family in
   §3.3 and indexed in §18. `Garo/Types.lean` computes it from the inputs'
   types and the parameters' values, never from the data, and `garo types`
   runs every minted cell against it: a result must have the type the rule
   gives, and the rule must reject exactly what evaluation refuses as a type
   error.
2. **Types and parameters are checked before data** (D76.2). A wrong
   parameter, or a primitive operand where the cell applies its function to
   one argument, is the error even when there is nothing to apply it to, and
   so is a wrong element type once an element is present. Only then do
   counts, lengths and values decide: a key count that differs from the row
   count is a `domain` error, because lengths are data. An array with
   nothing present carries no element type the interpreter can trust (the
   literal `[]` has none), so a type error on one is the static rule's to
   find: `garo types` counts these programs separately, and §17.9's
   production profile refuses them.
3. **No result's type is read from its lengths** (D76.3, after D64).
   Interpolation computes in Floats whether or not a length differs; the sum
   and product of nothing are the Ints 0 and 1. A fold by a primitive with
   no quality twin has the type the primitive gives two elements, and every
   step must give that type back: `÷다` on Ints is a Float fold, so `÷다 [8]`
   is 8.0, and `<다` on Ints is a type error, since `<다 [3]` would be 3,
   `<다 [1, 2]` true and `<다 [1, 2, 3]` an error.

4. **A Groups value takes the grouped vowel ㅔ** (D76.4). A pick by position
   with ㅏ, ㅓ or ㅡ on groups fell through to the gather `F네` uses to keep
   whole groups, and gave a Groups value of the picked group; no decision
   gives it that meaning, and the three vowels would mean one thing. `엠`
   picks within each group.

## P. Parameters before data (D76.2)

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| P1 | `김 (-1) []` | `!type` | DECIDED | D76.2 | a replicate count, with no elements to replicate |
| P2 | `김 1.5 [1]` | `!type` | DECIDED | D76.2 | a count is one Int |
| P3 | `김 2 []` | `망 [0, 2] []` | DECIDED | D76.3, D46.2 | a valid count on nothing: the count gives the shape, with no elements |
| P4 | ``깊 `none [1, `none]`` | `!type` | DECIDED | D76.2, D47.5 | filling with absent fills nothing |
| P5 | `학 0 [1, 2]` | `!type` | DECIDED | D76.2 | a window holds at least one element |
| P6 | ``닝 `none [1, 2, 3]`` | `!type` | DECIDED | D76.2, D47.5 | an absent width would make the criterion absent |
| P7 | `첟 [1, 2] [1, 2, 3]` | `!type` | DECIDED | D76.2 | a session's limit is one number |
| P9 | ``닝 `a [1, 2, 3]`` | `!type` | DECIDED | D76.2 | a width counts σ: a Sym was read as 0 |
| P10 | `닝 1 [1, 2, 3]` | `[2]` | DERIVED | D47.5 | the healthy control: within one σ of the mean |
| P8 | ``냄 [`a, `none] [`a, `b] [1, 2]`` | `!type` | DECIDED | D76.2, D75.3 | a membership list holds no absent value |

## T. Types before counts (D76.2)

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| T1 | ``냄 [1] [`a, `b] [1, 2]`` | `!type` | DECIDED | D75.3, D76.2 | Sym keys against Int values |
| T2 | ``냄 [`a] [`a, `b, `c] [1, 2]`` | `!domain` | DECIDED | D45.8 | three keys for two rows: a count is data |
| T3 | ``댇 [[`a], [`b]] [1, 2]`` | `!type` | DECIDED | D76.2 | a key matrix, though it has one key per row |
| T4 | ``댇 [`a] 5`` | `!type` | DECIDED | D76.2 | a scalar has no rows to key |
| T5 | ``댇 [`a, `b, `c] [1, 2]`` | `!domain` | DECIDED | D45.8 | |
| T6 | ``첮 [`a, `none] [1, 2, 3]`` | `!type` | DECIDED | D76.2, D56 | an absent key, before the count |
| T7 | ``첮 [`a, `b] [1, 2, 3]`` | `!domain` | DECIDED | D45.8 | |
| T8 | ``앰 [1] [`a, `a] [10, 20]`` | `!type` | DECIDED | D76.2 | the query's type, before the duplicate keys |
| T9 | ``앰 [`a] [`a, `a] [10, 20]`` | `!domain` | DECIDED | D50.4 | duplicate keys are data |
| T10 | `[true] + [1, 2]` | `!type` | DECIDED | D76.2, D45.6 | Bools and Ints, before the shapes |
| T11 | `[1] + [1, 2]` | `!domain` | DECIDED | D45.8 | |
| T12 | `{x}방 [true] [1, 2]` | `!type` | DECIDED | D76.2 | interpolation needs numbers |
| T13 | `할 3 [Days 1, Days 2]` | `!type` | DECIDED | D76.2, §5.3 | a product of durations, though no window fills |
| T14 | `할 3 [1, 2]` | ``[`none, `none]`` | DECIDED | D52.2 | the healthy control: no window fills |
| T15 | `짐 (Table {a: [1, 2]}) (Table {a: [3]})` | `!type` | DECIDED | D76.2, D57.2 | a name on both sides, before the row counts |
| T16 | `짐 (Table {a: [1, 2]}) (Table {b: [3]})` | `!domain` | DECIDED | D45.8 | |
| T17 | `증 (Table {a: [1]}) (Table {m: [[1, 2]]})` | ``Table {a: [1, `none], m: [[`none, `none], [1, 2]]}`` | DECIDED | D62.4, D76.3 | a missing column is absent in the other side's cell shape |
| T18 | `[1, 2] + [[1, 2], [3, 4]]` | `!type` | DECIDED | D76.2 | ranks 1 and 2: a rank is a type, so no length could make them meet |
| T19 | `[1, 2] + [1, 2, 3]` | `!domain` | DECIDED | D45.8 | one rank, different lengths: data |
| T20 | `+구 [1, 2] [[10, 20], [30, 40]]` | `!type` | DECIDED | D76.2 | 구 pairs arrays of one rank |
| T21 | `+구 5 [1, 2]` | `[6, 7]` | DERIVED | §5.2 | a scalar extends |
| T22 | `극 [1, 0] [[1, 2], [3, 4]]` | `!type` | DECIDED | D76.2 | ㅡ meets the whole array with p: ranks 2 and 1 |
| T23 | `각 [[1]] [[1, 2], [3, 4]]` | `!type` | DECIDED | D76.2 | each lane is a vector, and p is a matrix |
| T24 | ``걱 [`b, `a] (Table {k: [`x, `y, `x], a: [1, 2, 3]})`` | `!type` | DECIDED | D76.2 | the column a is Ints, though k's length fails first |
| T25 | ``+대 [1, 2, 3] [`a, `b]`` | `!type` | DECIDED | D76.2 | a sum of Syms, before the key count |
| T26 | ``앰 `a [1, 2] [10, 20, 30]`` | `!type` | DECIDED | D76.2 | a Sym query against Int keys, before the item count |
| T27 | ``+개 [1, 2, 3] [`a, `b]`` | `!type` | DECIDED | D76.2 | + on Int keys and Sym rows, before the key count |
| T28 | ``+받 [1, 2, 3] [`a, `b]`` | `!type` | DECIDED | D76.2 | + on Ints and Syms, before the tiling |
| T29 | ``둗 [1, 2, 3] [`a, `b]`` | `!type` | DECIDED | D76.2 | an inner product of Syms, before the lengths |
| T30 | ``[`none, 1] ÷ [0, 1]`` | ``[`none, 1.0]`` | DECIDED | D76.2, §17.5 | the type check applies nothing: the 1 and the 0 never meet |
| T31 | `즘 [[true, false]] [[1]]` | `!type` | DECIDED | D76.2 | Bools and Ints, before the item lengths |
| T32 | `앰 [1, 2] [1, 2] (Table {v: [10, 20]})` | `Table {v: [10, 20]}` | DECIDED | D50.4 | a vector of queries gives a table, one query a row |
| T33 | `긍 [∞, 1.0]` | `!domain` | DECIDED | D45.8 | σ has no value with ∞ in the data: Garo has no NaN |
| T34 | `닝 1 [∞, 1.0]` | `!domain` | DECIDED | D45.8 | |
| T35 | `÷다 [8, 0]` | `!domain` | SPEC | §17.3 | the rule marks a ÷ fold !err |
| T36 | `긍 [1.7 × 10.0 × 10.0, -1.7 × 10.0 × 10.0]` | `[1.0, -1.0]` | DERIVED | §3.3 | the healthy control for T37 |
| T37 | `긍 [179000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000.0, -179000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000.0, -179000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000.0]` | `!domain` | DECIDED | D45.8 | finite values whose squared deviations overflow: σ has no Float result |
| T38 | `즘 (Table {a: [[1, 2]], b: [true]}) (Table {a: [[3]], b: [4]})` | `!type` | DECIDED | D76.2 | column b's Bool and Int, before column a's item lengths |

## L. Types never read from lengths (D76.3)

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| L1 | `{x + y}방 [1, 2] [10, 20]` | `[11.0, 22.0]` | DECIDED | D76.3 | equal lengths still interpolate in Floats |
| L2 | `{x + y}방 [1, 2] [10, 20, 30]` | `[11.0, 21.5, 32.0]` | DERIVED | D53 | |
| L3 | `닫 []` | `0` | DECIDED | D76.3, D45.3 | the sum of nothing is the Int 0 |
| L4 | `달 []` | `1` | DECIDED | D76.3 | the product of nothing is the Int 1 |
| L5 | `÷다 [8]` | `8.0` | DECIDED | D76.3 | a ÷ fold is a Float fold, one element or many |
| L6 | `÷라 [[8], [2]]` | `[[8.0], [2.0]]` | DECIDED | D76.3 | one-element lanes too |
| L7 | `<다 [3]` | `!type` | DECIDED | D76.3 | a comparison does not give back an Int |
| L8 | `<다 [true, false]` | `false` | DERIVED | D76.3 | on Bools a comparison does |
| L9 | `-다 [Date [2026, 1, 3], Date [2026, 1, 1]]` | `!type` | DECIDED | D76.3 | a date minus a date is a duration |
| L10 | ``{x > 0}대 [`a, `b, `a] [1, 2, 3]`` | `!type` | DERIVED | D45 | a block's per-group results keep their types: a Bool and an Int do not mix |

## O. Operands before data (D76.2)

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| O1 | `+기 []` | `!type` | DECIDED | D76.2, D20 | `+` is dyadic, though nothing is mapped |
| O2 | `+니 []` | `!type` | DECIDED | D76.2 | a criterion takes one argument |
| O3 | `+트 0` | `!type` | DECIDED | D76.2 | generate's function takes one argument |
| O4 | `-사 [1]` | `!type` | DECIDED | D76.2, D48.4 | a sort's operand compares, though one element needs no comparison |
| O5 | `<사 [2, 1]` | `[1, 2]` | DERIVED | D48.4 | the healthy control |

## G. Groups take the grouped vowel (D76.4)

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| G1 | ``암 0 ([10, 20, 30][칮 [`a, `b, `a]])`` | `!type` | DECIDED | D76.4 | picking a group by position is no cell's meaning |
| G2 | ``엠 0 ([10, 20, 30][칮 [`a, `b, `a]])`` | ``Table {key: [`a, `b], value: [10, 20]}`` | SPEC | D56.2 | a pick within each group |

## F. The pivot's fold (D76.3)

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| F0 | ``enum Q = `q1 \| `q2`` | — | FIXTURE | | |
| F1 | `` <매 [`r, `q, `a] (Table {r: [`x, `y], q: Q기 [0, 1], a: [1, 2]}) `` | `!type` | DECIDED | D76.3 | `<` gives no Int back, though no pair repeats to be folded |
| F2 | `` ÷매 [`r, `q, `a] (Table {r: [`x, `y], q: Q기 [0, 1], a: [8, 2]}) `` | `` Table {r: [`x, `y], q1: [8.0, `none], q2: [`none, 2.0]} `` | DECIDED | D76.3 | a ÷ fold is Floats, though no pair repeats |
| F3 | `` +매 [`r, `q, `a] (Table {r: [`x, `x], q: Q기 [0, 0], a: [1, 2]}) `` | `` Table {r: [`x], q1: [3], q2: [`none]} `` | SPEC | D65.1 | the healthy control: a repeated pair folds |

## E. Empty arrays keep their type (D108)

An array that holds nothing present keeps the element type it was made
with. Only the literals `[]` and `` [`none] `` have no type yet, and they
take the type of what they meet.

| ID | Expression | Result | Status | Source | Note |
|---|---|---|---|---|---|
| E1 | `즘 ({x > 5.0}니 [1.0, 2.0]) [3]` | `[3.0]` | DECIDED | D108 | a filter that keeps nothing is still Float, so the Int joins it as a Float |
| E2 | `즘 ({x > 1.5}니 [1.0, 2.0]) [3]` | `[2.0, 3.0]` | DECIDED | D108 | the same type when the filter keeps something |
| E3 | `닫 [(먼 0 [0.0]), (먼 0 [0.0])]` | `[0.0, 0.0]` | DECIDED | D108 | an array of typed empty rows is Float: its row sums are 0.0 |
| E4 | `닫 (금 1 (먼 0 [0.0]))` | `[0.0]` | DECIDED | D108 | so is a replicated one |
| E5 | `닫 (즘 (먼 0 [0.0]) (먼 0 [1]))` | `0.0` | DECIDED | D108 | two typed empties unify as non-empty arrays do |
| E6 | `닫 (즘 (먼 0 [1]) (먼 0 [0.0]))` | `0.0` | DECIDED | D108 | in either order |
| E7 | `즘 [] ["a"]` | `["a"]` | DECIDED | D45, D108 | `[]` has no type yet, so it takes Text |
| E8 | `` 즘 [`none, `none] ["a", "b"] `` | `` [`none, `none, "a", "b"] `` | DECIDED | D45, D108 | nor has an array of bare absents |
| E9 | ``즘 (먼 0 [`x]) [1]`` | `!type` | DECIDED | D108 | a typed empty array is checked like any other: Syms and Ints do not mix |
| E10 | `닫 (먼 0 [true])` | `!type` | DECIDED | D108 | nor do Bools sum, with or without a cell |
| E11 | ``즘 (닉 (`a) []) [1]`` | `!type` | DECIDED | D108 | data with no type takes a typed parameter's: compared with a Sym, `[]` is Syms |
| E12 | ``즘 (닉 (`a) []) [`b]`` | `` [`b] `` | DECIDED | D108 | the healthy control |
| E13 | ``깊 (`a) (먼 0 [1])`` | `!type` | DECIDED | D108 | 깊's value must share the array's type before any cell is filled |
| E14 | `<다 (Table {a: 먼 0 [0.5]})` | `!type` | DECIDED | D76.3, D108 | a fold by `<` gives no Float back, though the table has no rows |
| E15 | ``싲 ([`x]) (먼 0 [1])`` | `!type` | DECIDED | D108 | Sym boundaries do not compare with Ints, with or without a cell |
| E16 | `닞 (먼 0 [1])` | `!type` | DECIDED | D108 | 닞 takes Bools |
| E17 | ``닉 (`none) []`` | `!type` | DECIDED | D47.5, D108 | an absent parameter makes every criterion absent |
| E18 | `{x > 0}니 (먼 0 [1])` | `[]` | DECIDED | D108, #68 | a function's mask over no units has no type to check |
| E19 | ``즘 (긎 [`none]) [`x]`` | `!type` | DECIDED | D108 | positions are Ints whatever the data holds |
| E20 | ``건 (`a) (Table {v: []})`` | ``Table {v: 만 0 [`a]}`` | DECIDED | D108 | a table's untyped column takes a typed parameter's type too: an empty Sym column |
| E21 | `즘 (<구 (먼 0 [1]) (먼 0 [2])) [3]` | `!type` | DECIDED | D108 | `<` on two empty Int arrays is an empty Bool array |
| E22 | `깃 (먼 0 ["a"])` | `!type` | DECIDED | D108 | flip's types are checked before any unit |
| E23 | `즘 (+방 (먼 0 [1]) (먼 0 [2])) [3]` | `[3.0]` | DECIDED | D64, D108 | an empty interpolating lift is still Floats |
| E24 | `닫 (<고 (먼 0 [1]) [2])` | `!type` | DECIDED | D108 | an outer `<` with no pairs gives Bools, which do not sum |
| E25 | ``+밴 (Table {key: 먼 0 [`a], value: 먼 0 [true]}) (Table {key: 먼 0 [`a], value: 먼 0 [true]})`` | `!type` | DECIDED | D108 | a keyed merge checks its values' types before any key is merged |
