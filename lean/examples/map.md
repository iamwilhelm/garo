# Map (ㄱ)

Map applies a function to each unit the vowel names (§3.1, §3.2): each element
(ㅣ), each row (ㅏ), each column (ㅓ), or the whole array (ㅡ). On the dyadic
vowels it combines two arrays: every pair (ㅗ, the outer product) or
corresponding elements (ㅜ, zip-map). Statuses are as in `reduce-scan.md`.

## Decisions this table rests on (D46)

1. **The final names one function; the vowel says what it applies to.** 긱 is
   max(·, p), 긴 min, 긷 +, 길 ×, with the value parameter p as the second
   argument. On ㅗ and ㅜ the second argument comes from the second array
   instead: 곧 A B is the addition table, 굳 A B adds pairwise.
2. **Results take the unit's place.** A function returning a scalar per row
   gives one value per row, as reduce does (`{닫 x}가 m` is 닫 m); one returning
   a row of the same length keeps the shape; one returning a vector per element
   adds an axis (`김 3 [1, 2]` is [[1, 1, 1], [2, 2, 2]]). Every result must
   have one shape, since arrays are rectangular (D45.10).
3. **깃 flips values** (negate numbers, NOT Bools) at every vowel. Reversing
   structure is shape's 맛 and order's 삿, so map never reverses (one
   spelling, principle 16).
4. **Normalize (ㅇ) and indices (ㅈ) need a unit with positions**, so they live
   on ㅡ, ㅏ and ㅓ: 긍 normalizes the whole array, 강 each row; 갖 numbers
   each row's elements 0, 1, 2…, 긎 numbers the flat array. On ㅣ the unit is
   one element, with no spread to normalize and no position, so 깅 and 깆 are
   unminted (D39: the meaning is the composition; §3.3's table placed them on
   the default vowel). Normalize divides by the population σ, so the result
   has mean 0 and variance 1; a unit with σ = 0 is a `domain` error.
5. **김 p replicates each unit p times, as a new axis**; flatten with 맏 for
   APL's replicate.
6. **On ㅗ and ㅜ, only the two-argument finals are minted** (ㄱ ㄴ ㄷ ㄹ and the
   bare form). Flip, normalize and indices take one argument, replicate would
   be ragged, and a pairwise fill (COALESCE) stays empty until earned.

## L. The lattice

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| L1 | `깅 [1.0, 2.0]` | `!unminted` | DECIDED | D46.4 | one element has no spread; 긍 normalizes the whole array |
| L2 | `깆 [5, 6]` | `!unminted` | DECIDED | D46.4 | one element has no position; 갖 numbers a row |
| L3 | `곰 [1] [2]` | `!unminted` | DECIDED | D46.6 | |
| L4 | `곳 [1] [2]` | `!unminted` | DECIDED | D46.6 | flip takes one argument |
| L5 | `궆 [1] [2]` | `!unminted` | DECIDED | D46.6 | pairwise fill: empty until earned |
| L6 | `긔 [1]` | `!deferred` | DECIDED | D129.4 | ㅢ is unassigned; rank is the combinator `F'k` |
| L7 | `기 [1, 2]` | `!type` | SPEC | §3.4, D14 | the bare form needs a function |
| L8 | `{y}개 [1, 1] [2, 3]` | `[2, 3]` | DECIDED | D73 | F of each (key, group), the result back in the group's rows; see `group.md` |
| L9 | `{x}게 [1]` | `!type` | DECIDED | D56 | grouped map takes value groups |

## E. Each element (ㅣ)

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| E1 | `긱 0 [-2, 3, -1]` | `[0, 3, 0]` | SPEC | §3.3 (`긱 0` = ReLU) | |
| E2 | `긴 255 [100, 300]` | `[100, 255]` | SPEC | §3.3 (clamp above) | |
| E3 | `긷 10 [1, 2]` | `[11, 12]` | SPEC | §3.3 (shift) | |
| E4 | `길 2 [1, 2, 3]` | `[2, 4, 6]` | SPEC | §3.3 (`길 2` = double) | |
| E5 | `길 0.5 [1, 2]` | `[0.5, 1.0]` | DERIVED | §5.3 (coercion) | |
| E6 | `김 3 [1, 2]` | `[[1, 1, 1], [2, 2, 2]]` | DECIDED | D46.5 | each element becomes three |
| E7 | `깃 [1, -2]` | `[-1, 2]` | SPEC | §3.3 (negate numbers) | |
| E8 | `깃 [true, false]` | `[false, true]` | SPEC | §3.3 (NOT bools) | |
| E9 | `` 깃 [`a] `` | `!type` | SPEC | §5.3 (Sym has no Flip) | |
| E10 | `` 깊 0 [1, `none] `` | `[1, 0]` | SPEC | §17.5 | |
| E11 | `{x × x}기 [1, 2, 3]` | `[1, 4, 9]` | SPEC | §3.4 ("map square over data") | |
| E12 | `{x + 1}기 [[1, 2], [3, 4]]` | `[[2, 3], [4, 5]]` | DERIVED | §3.2 (ㅣ = each element, any rank) | |
| E13 | `×\|기 [1, 2, 3]` | `[1, 4, 9]` | DERIVED | §4.3 (`\|`, self: x × x), D131 | |
| E14 | `+기 [1, 2]` | `!type` | DERIVED | §4.5 | math symbols are dyadic |
| E15 | `{x > 1}기 [1, 2]` | `[false, true]` | SPEC | §5.5 (기 : (t → u)) | map may change the element type |
| E16 | `{[x, x]}기 [1, 2]` | `[[1, 1], [2, 2]]` | DECIDED | D46.2 | a vector per element adds an axis |
| E17 | `` 긱 0 [1, `none] `` | `` [1, `none] `` | SPEC | §17.5 ("`none in, `none out") | |
| E18 | `긷 [10, 20] [1, 2]` | `[[11, 21], [12, 22]]` | DECIDED | D46.1, D46.2 | each element plus the whole parameter |
| E19 | `긱 0 5` | `5` | DERIVED | §2.1 (a scalar is an array) | |

## R. Rows, columns, the whole (ㅏ ㅓ ㅡ)

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| R1 | `{닫 x}가 [[1, 2], [3, 4]]` | `[3, 7]` | SPEC | §3.2 ("apply f to each row") | the same as 닫 |
| R2 | `{닫 x}거 [[1, 2], [3, 4]]` | `[4, 6]` | SPEC | §3.2 ("apply f to each column") | the same as 덛 |
| R3 | `{닫 x}그 [[1, 2], [3, 4]]` | `[3, 7]` | SPEC | §3.2 ("apply f to entire array") | 닫 of the matrix itself |
| R4 | `{랃 x}가 [[1, 2], [3, 4]]` | `[[1, 3], [3, 7]]` | DERIVED | §3.2 | a row in, a row out |
| R5 | `{랃 x}거 [[1, 2], [3, 4]]` | `[[1, 2], [4, 6]]` | DECIDED | D46.2 | a column in, a column out, in place |
| R6 | `{닫 x}가 [1, 2, 3]` | `6` | DERIVED | §3.2 | a vector is one row |
| R7 | `각 0 [[-1, 2], [3, -4]]` | `[[0, 2], [3, 0]]` | DERIVED | D39 | a pointwise final means the same at every vowel |
| R8 | `긍 [1.0, 2.0, 3.0]` | `[-1.224744871391589, 0.0, 1.224744871391589]` | DECIDED | D46.4 | mean 0, variance 1 |
| R9 | `강 [[1, 3], [2, 6]]` | `[[-1.0, 1.0], [-1.0, 1.0]]` | DECIDED | D46.4 | each row on its own |
| R10 | `긍 [2, 2]` | `!domain` | DECIDED | D46.4 | σ = 0 |
| R11 | `긎 [[5, 6], [7, 8]]` | `[[0, 1], [2, 3]]` | DECIDED | D46.4 | flat positions |
| R12 | `갖 [[5, 6], [7, 8]]` | `[[0, 1], [0, 1]]` | DECIDED | D46.4 | position within the row |
| R13 | `겆 [[5, 6], [7, 8]]` | `[[0, 0], [1, 1]]` | DECIDED | D46.4 | position within the column |
| R14 | `갖 [5, 6, 7]` | `[0, 1, 2]` | DECIDED | D46.4 | enumerate a vector |
| R15 | `감 2 [1, 2]` | `[[1, 2], [1, 2]]` | DECIDED | D46.5 | the row, twice |
| R16 | `{[닫 x, 1]}가 [[1, 2], [3, 4]]` | `[[3, 1], [7, 1]]` | DECIDED | D46.2 | a 2-vector per row |
| R17 | `` 긍 [1.0, `none] `` | `` [`none, `none] `` | DERIVED | §17.5 | the unit's mean is absent |
| R18 | `덛 (감 0 [1, 2])` | `[0, 0]` | DERIVED | D46.5, D45.3 | zero copies of a 2-row keep its columns |
| R19 | `갇 10 [[1, 2], [3, 4]]` | `[[11, 12], [13, 14]]` | DERIVED | D39 | a scalar parameter has no axis: every vowel gives this |
| R20 | `갇 [10, 20] [[1, 2], [3, 4]]` | `[[11, 22], [13, 24]]` | DERIVED | D39 | a vector parameter runs along each row at ㅏ |
| R21 | `걷 [10, 20] [[1, 2], [3, 4]]` | `[[11, 12], [23, 24]]` | DERIVED | D39 | and down each column at ㅓ |
| R22 | `맛 (갇 [10, 20] (맛 [[1, 2], [3, 4]]))` | `[[11, 12], [23, 24]]` | DECIDED | D102, D106 | so ㅓ is still ㅏ on the transpose (`pointwise_columns_is_transposed_rows`) |
| R23 | `걷 [10, 20, 30] [[1, 2], [3, 4], [5, 6]]` | `[[11, 12], [23, 24], [35, 36]]` | DERIVED | D39 | on a 3 × 2 matrix, one entry per row |
| R24 | `맛 (갇 [10, 20, 30] (맛 [[1, 2], [3, 4], [5, 6]]))` | `[[11, 12], [23, 24], [35, 36]]` | DECIDED | D106 | the same through the transpose |
| R25 | `걷 [10, 20] [[1, 2], [3, 4], [5, 6]]` | `!domain` | DERIVED | §3.1 | one entry per column is the wrong length down a column |
| R26 | `{x + [10, 20]}가 (먼 0 [[1, 2]])` | `먼 0 [[0, 0]]` | DECIDED | D109 | a map over no rows is a 0 × 2 matrix: the function ran once on a row of absent cells, and only its result's shape and type are kept |
| R27 | `즘 ({x + [10, 20]}가 ({(닫 x) > 100}나 [[1, 2], [3, 4]])) [[5, 6]]` | `[[5, 6]]` | DECIDED | D109 | so a filter that keeps no rows still concatenates |
| R28 | `덛 ({x ÷ 2}가 (먼 0 [[1, 2]]))` | `[0.0, 0.0]` | DECIDED | D109 | and the stand-in gives the type: ÷ makes Floats |
| R29 | `덛 ({[x, x]}기 (먼 0 [1]))` | `[0, 0]` | DECIDED | D109 | 기 over an empty vector keeps the function's result shape the same way |
| R30 | `{x + [1, 2, 3]}가 (먼 0 [[1, 2]])` | `!domain` | DECIDED | D109, #77 | when the function fails on the stand-in, the shape is not known and the map fails (an open question, #77) |
| R31 | `` 즘 ({`none}기 (먼 0 [1])) ["a"] `` | `!type` | DECIDED | D108, D109 | the map's result is computed, so it is typed Int with or without units, as `` 즘 ({`none}기 [1]) ["a"] `` is |
| R32 | `` 즘 ({`none}가 (먼 0 [[1]])) ["a"] `` | `!type` | DECIDED | D108, D109 | the same for a map over a matrix's rows, with or without rows |
| R33 | `` 즘 ({Record {b: `none}}가 (먼 0 [[1]])).b ["a"] `` | `!type` | DECIDED | D108, D109 | and for a record's field over no rows: the empty table's column is typed Int |

## D. Two arrays (ㅗ ㅜ)

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| D1 | `×고 [1, 2] [3, 4]` | `[[3, 4], [6, 8]]` | SPEC | §3.2 ("`고f A B` applies f to every pair") | |
| D2 | `곧 [1, 2] [10, 20, 30]` | `[[11, 21, 31], [12, 22, 32]]` | DECIDED | D46.1 | the addition table |
| D3 | `골 [1, 2, 3] [1, 2, 3]` | `[[1, 2, 3], [2, 4, 6], [3, 6, 9]]` | DECIDED | D46.1 | |
| D4 | `+구 [1, 2] [10, 20]` | `[11, 22]` | SPEC | §3.2 ("`구f A B` applies f to paired elements") | |
| D5 | `{x - y}구 [5, 6] [1, 2]` | `[4, 4]` | DERIVED | §3.2 | |
| D6 | `+구 [1, 2] [1, 2, 3]` | `!domain` | DECIDED | D45.8 | |
| D7 | `굳 [1, 2] [10, 20]` | `[11, 22]` | DECIDED | D46.1 | |
| D8 | `국 [1, 5] [3, 3]` | `[3, 5]` | DECIDED | D46.1 | pairwise max |
| D9 | `+구 [1, 2] 10` | `[11, 12]` | DECIDED | D45.9 | a scalar extends |
| D10 | `{[x, y]}고 [1, 2] [3]` | `[[[1, 3]], [[2, 3]]]` | DECIDED | D46.2 | shape A ++ shape B ++ the result's shape |
| D11 | `{x}고 [1, 2] []` | `[[], []]` | DERIVED | §3.2 | no pairs |
| D12 | `9007199254740993 = 9007199254740992.0` | `false` | DECIDED | D90 | an Int and a Float compare by exact value |
| D13 | `[1, 2, 3] = [1.0, 2.5, 3.0]` | `[true, false, true]` | DECIDED | D90 | below 2⁵³ nothing changes |
| D14 | `9007199254740992.0 < 9007199254740993` | `true` | DECIDED | D90 | the order agrees with `=` |
| D15 | `9007199254740993 ⌈ 9007199254740992.0` | `9007199254740992.0` | DECIDED | D90 | picked exactly, given as a Float, so it rounds |
| D16 | `0 ⌈ -0.0` | `0.0` | DECIDED | D89, D90 | a tie is Float max: -0.0 below 0.0 |
| D17 | `0 ⌊ -0.0` | `-0.0` | DECIDED | D89, D90 | |

## Z. Found by the core refactor's review

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| Z1 | `` 것 [[], []] `` | `[[], []]` | DECIDED | D46.2 | a unit's result takes its place, even with no units |
| Z2 | `` 겊 0 [[], []] `` | `[[], []]` | DECIDED | D46.2 | fill keeps the shape with no lanes |
| Z3 | `` 닫 (겊 1.5 [[], []]) `` | `[0.0, 0.0]` | DECIDED | D46.2, D42 | two empty Float rows: the fill's type |
| Z4 | `` 갚 0 (망 [0, 3] []) `` | `` 망 [0, 3] [] `` | DECIDED | D46.2 | along rows too |
| Z5 | `` 각 0 (망 [0, 3] []) `` | `` 망 [0, 3] [] `` | DECIDED | D46.2 | a pointwise final keeps the shape |
