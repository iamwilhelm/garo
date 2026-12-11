# Reduce (ㄷ) and scan (ㄹ)

This table is both spec and test. Each row is a Garo expression, the result
the spec gives for it, and the sentence or decision that fixes that result.
`garo examples` runs every row and checks each row's status against what it
expects.

## How to read a row

| Status | Meaning |
| --- | --- |
| SPEC | The cited text or ratified decision states this result. |
| DERIVED | One stated step from the cited text, usually D39's rule that a syllable means what its three parts compose to. |
| DECIDED | Settled by an agent decision under the Garo Design Principles (D45 onward), cited in the source column. |
| SCOPE | The spec defines it; the interpreter does not implement it yet (`!unimplemented`). |

Error expectations: `!domain` is §17.3's kind for a primitive outside its
domain (÷0, a shape mismatch, ∞ − ∞). `!type` and `!syntax` are formation
errors (§17.9). `!illegal`, `!unminted`, `!unresolved` and `!deferred` are the
lattice saying no: the family does not admit the vowel or final, no syllable
is minted at the cell, the ⚠ cell's design is open, or the ㅢ row, unassigned
since D129.

## Decisions this table rests on

- **D43 (ratified): folds are left, for both families.** `-다 [1, 2, 3]` is
  (1 − 2) − 3 = −4, and a scan's output i is the left fold of its first i
  elements, so a scan's last element always equals the reduce.
- **D45 (slice 1), decided under the principles:**
  1. A Float sum is the exact sum rounded once (ruling #40), so it never
     depends on order: `닫 [0.1, 0.2, 0.3]` is 0.6.
  2. A bare form whose operand is a primitive with a quality-final twin is
     that final: `+다` is 닫, `⌈라` is 락.
  3. An empty lane: sum 0, product 1, count 0. Max, min, mean and a block's
     fold are absent: there is no true value, and a stand-in like −∞ would be
     a silent fill.
  4. Count propagates absence like every aggregation (D40 §2): count the
     present elements with `담 (닢 x)`.
  5. Int ÷ Int is a Float, so the mean of Ints is a Float.
  6. Bool is not numeric. It stays ordered, false < true.
  7. 닺 and 랏 are retired: ㅈ and ㅅ named no aggregation.
  8. A shape mismatch is a `domain` error.
  9. A scalar extends over any shape; nothing else does without a lift.
  10. Arrays are rectangular: a ragged literal is a type error. `[]` is an Int
      array, `-` glued to a digit is a negative literal, and `` `none `` writes
      an absent element (interpreter syntax for tests).

## L. The lattice

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| L1 | `딛 [1, 2]` | `!illegal` | SPEC | §3.2 reduce ㅣ "—" | scalars can't reduce |
| L2 | `돋 [1, 2]` | `!illegal` | SPEC | §3.2 reduce ㅗ "—" | |
| L3 | `둑 [1, 2] [3, 4]` | `!unminted` | DECIDED | D54 | only the inner product 둗 is minted on ㅜ |
| L4 | `듿 [1, 2]` | `!deferred` | DECIDED | D129.4 | ㅢ is unassigned; rank is the combinator `F'k` |
| L5 | `닷 [1, 2]` | `!unminted` | SPEC | §3.3 reduce table, ㅅ "—" | "use ㅓ vowel for other direction" |
| L6 | `닾 [1, 2]` | `!unminted` | SPEC | D42 | displaced: write 닫 (닢 x) |
| L7 | `랒 [1, 2]` | `!unminted` | SPEC | §3.3 scan table, ㅈ "—" | |
| L8 | `릳 [1, 2]` | `!illegal` | SPEC | §3.2 scan ㅣ "—" | |
| L9 | `룯 [1, 2]` | `!illegal` | SPEC | §3.2 scan ㅜ "—" | |
| L10 | `까 [1]` | `!illegal` | DERIVED | §3.5, D39 | ㄲ is not a family, so the syllable is off the lattice |
| L11 | `다 [1, 2]` | `!type` | DERIVED | §3.4, D14 | a bare form needs a glued function operand |
| L12 | `+닫 [1, 2]` | `!type` | DERIVED | §3.3 | a complete syllable takes no operand |
| L13 | `닺 [3, 1, 4]` | `!unminted` | DECIDED | D45.7 | retired |
| L14 | `랏 [1, 2, 3]` | `!unminted` | DECIDED | D45.7 | retired; a reverse scan is 삿 (랃 (삿 x)) |

## I. The inner product (ㅜ, D54)

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| I1 | `둗 [1, 2, 3] [4, 5, 6]` | `32` | DECIDED | D54 | the dot product |
| I2 | `둗 [[1, 2], [3, 4]] [[5, 6], [7, 8]]` | `[[19, 22], [43, 50]]` | DECIDED | D54 | the matrix product |
| I3 | `둗 [[1, 2], [3, 4]] [1, 1]` | `[3, 7]` | DECIDED | D54 | matrix times vector |
| I4 | `둗 [1, 2] [1, 2, 3]` | `!domain` | DECIDED | D54, D45.8 | the contracted lengths differ |
| I5 | `둗 [0.1, 0.2] [1.0, 1.0]` | `0.30000000000000004` | DECIDED | D54, D45.1 | an exact sum of the products |
| I6 | `` 둗 [1, `none] [1, 1] `` | `` `none `` | DERIVED | §17.5 | |

## R. Reduce over vectors

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| R1 | `닫 [1, 2, 3]` | `6` | SPEC | §3.3 (닫 = sum), §5.2 | |
| R2 | `달 [2, 3, 4]` | `24` | SPEC | §3.3 (달 = product) | |
| R3 | `닥 [3, 1, 4, 1, 5]` | `5` | SPEC | §3.3 (닥 = max) | |
| R4 | `단 [3, 1, 4, 1, 5]` | `1` | SPEC | §3.3 (단 = min) | |
| R5 | `담 [5, 6, 7]` | `3` | SPEC | §3.3 (담 = count), §5.5 (count returns Int) | |
| R6 | `닫 []` | `0` | SPEC | §6.1 (identity 0) | |
| R7 | `달 []` | `1` | SPEC | §6.1 (identity 1) | |
| R8 | `담 []` | `0` | DERIVED | §3.3 | the count of nothing |
| R9 | `닥 []` | `` `none `` | DECIDED | D45.3 | no element, no max |
| R10 | `단 []` | `` `none `` | DECIDED | D45.3 | |
| R11 | `닫 [9223372036854775807, 1]` | `9223372036854775808` | SPEC | §5.1 (Int is arbitrary-precision) | past the 64-bit limit |
| R12 | `닫 5` | `!type` | SPEC | §5.2 (Array[n], n ≥ 1) | a scalar has no axis |
| R13 | `덛 [1, 2, 3]` | `6` | DERIVED | §3.2 | a vector's one axis is both leading and trailing |
| R14 | `듣 [1, 2, 3]` | `6` | SPEC | §3.2 ("total over all elements") | |
| R15 | `닥 [`b, `a, `c]` | `` `c `` | DERIVED | §5.3 (Sym is Ord) | |
| R16 | `닫 [`a, `b]` | `!type` | SPEC | §5.3 (Sym has no Add) | |

## M. Reduce over matrices and tensors

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| M1 | `닫 [[1, 2, 3], [4, 5, 6]]` | `[6, 15]` | SPEC | §3.3 ("row sums"), §5.2 | |
| M2 | `덛 [[1, 2, 3], [4, 5, 6]]` | `[5, 7, 9]` | SPEC | §3.2 ("column sums") | |
| M3 | `듣 [[1, 2, 3], [4, 5, 6]]` | `21` | SPEC | §3.2 ("total over all elements") | rank 2 → 0: §5.2's n → n−1 gains a ㅡ exception (#47) |
| M4 | `닥 [[1, 9], [8, 2]]` | `[9, 8]` | SPEC | §3.3 ("row maxima") | |
| M5 | `덕 [[1, 9], [8, 2]]` | `[8, 9]` | DERIVED | D39, §3.2 | leading axis + max |
| M6 | `담 [[1, 2, 3], [4, 5, 6]]` | `[3, 3]` | SPEC | §3.3 ("row lengths") | |
| M7 | `덤 [[1, 2, 3], [4, 5, 6]]` | `[2, 2, 2]` | DERIVED | D39 | column lengths |
| M8 | `듬 [[1, 2, 3], [4, 5, 6]]` | `6` | DERIVED | D39 | count of all elements |
| M9 | `닫 [[[1, 2], [3, 4]], [[5, 6], [7, 8]]]` | `[[3, 7], [11, 15]]` | SPEC | §5.2 (3-tensor → matrix), §3.2 (ㅏ = last axis) | |
| M10 | `덛 [[[1, 2], [3, 4]], [[5, 6], [7, 8]]]` | `[[6, 8], [10, 12]]` | DERIVED | §3.2 (ㅓ = first axis) | |
| M11 | `닫 [[], []]` | `[0, 0]` | DERIVED | §6.1 (identity per row) | a 2×0 matrix |
| M12 | `덛 [[], []]` | `[]` | DERIVED | §3.2 | zero columns, so zero column sums |
| M13 | `닫 [[1], [2, 3]]` | `!type` | DECIDED | D45.10 | a ragged literal |
| M15 | `긷 1 -2` | `-1` | DECIDED | D45.10, D60.3 | a value position: a negative literal |
| M16 | `5 -1` | `4` | DECIDED | D60.3 | after a value: a subtraction |
| M14 | `닥 [[], []]` | `` [`none, `none] `` | DECIDED | D45.3 | each empty row has no max |

## F. Reduce over Floats

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| F1 | `닫 [0.5, 0.25, 0.125]` | `0.875` | SPEC | §3.3 | |
| F2 | `닫 [0.1, 0.2, 0.3]` | `0.6` | DECIDED | D45.1 | a left fold rounding at each step gives 0.6000000000000001 |
| F3 | `닫 [10000000000000000.0, 1.0, -10000000000000000.0]` | `1.0` | DECIDED | D45.1 | Design queue #40's example: step-by-step rounding gives 0.0 |
| F4 | `닫 [0.3, 0.2, 0.1]` | `0.6` | DECIDED | D45.1 | the same sum in any order |
| F5 | `당 [1.0, 2.0, 3.0, 4.0]` | `2.5` | SPEC | §3.3 (당 = mean), §6.12 | |
| F6 | `당 [1, 2, 3, 4]` | `2.5` | DECIDED | D45.5 | the mean of Ints is a Float |
| F7 | `당 []` | `` `none `` | DECIDED | D45.3 | |
| F8 | `달 [0.5, 4.0]` | `2.0` | SPEC | §3.3 | |
| F9 | `닥 [1.5, -∞, 2.5]` | `2.5` | DERIVED | §5.3 (Float is Ord) | |
| F10 | `닫 [1, 2.5]` | `3.5` | DERIVED | §5.3 (Num: "numeric coercion") | the Int becomes a Float |
| F11 | `닫 [∞, 1.0]` | `∞` | DERIVED | §5.1 (Float is IEEE 754) | |
| F12 | `닫 [∞, -∞]` | `!domain` | DECIDED | D45.8 | no defined result; Garo has no NaN |
| F13 | `닥 [1, 2.5]` | `2.5` | DERIVED | §5.3 | |
| F14 | `닫 [-0.0]` | `0.0` | DECIDED | D60.1 | an exact sum has no signed zero, as math.fsum gives |
| F15 | `-0.0 + -0.0` | `-0.0` | DERIVED | §5.1 (Float is IEEE 754) | one operation keeps IEEE's sign |
| F16 | `닥 [-0.0, 0.0]` | `0.0` | DECIDED | D89 | max orders -0.0 below 0.0, as IEEE 754-2019's maximum does |
| F17 | `닥 [0.0, -0.0]` | `0.0` | DECIDED | D89 | in either order |
| F18 | `단 [-0.0, 0.0]` | `-0.0` | DECIDED | D89 | min gives -0.0 |
| F19 | `단 [0.0, -0.0]` | `-0.0` | DECIDED | D89 | in either order |
| F20 | `닥 [-0.0]` | `-0.0` | DECIDED | D89 | a lone -0.0 comes back as itself, unlike a sum (F14) |
| F21 | `달 [0.1, 0.2, 0.3]` | `0.006000000000000001` | DERIVED | §6.1, D43, D92.8 | a Float product rounds at each step, left to right (`float_prod_order`) |
| F22 | `달 [0.1, 0.3, 0.2]` | `0.006` | DERIVED | §6.1, D92.8 | so its order matters, unlike a Float sum (F4) |
| F23 | `(달 [0.1, 0.2, 0.3]) ÷ 0.2` | `0.030000000000000002` | DERIVED | D92.8 | dividing out a deleted element |
| F24 | `달 [0.1, 0.3]` | `0.03` | DERIVED | D92.8 | is not the recompute: a Float product is not incremental (`float_prod_delete`) |
| F25 | `닫 [1.0, 0.00000000000000011102230246251565, 0.00000000000000011102230246251565]` | `1.0000000000000002` | DERIVED | D45.1, D104 | the exact sum: two halves of the gap after 1.0 (2⁻⁵³ each) make the next double (`float_sum_exact`) |
| F26 | `닫 [닫 [1.0, 0.00000000000000011102230246251565], 닫 [0.00000000000000011102230246251565]]` | `1.0` | DERIVED | D104 | the groups' rounded totals added: the first group's tie rounds back to 1.0, and so does the second step (`float_sum_of_totals`) |
| F27 | `(닫 [1.0, 0.00000000000000011102230246251565]) + 닫 [0.00000000000000011102230246251565]` | `1.0` | DERIVED | D104 | a running total kept as its rounded value does the same, so an engine keeps the exact state |
| F28 | `닫 (맘 3 [1.0, 0.00000000000000011102230246251565])` | `3.0000000000000004` | DERIVED | D49, D104 | three copies summed exactly: three times the units, rounded once (`float_sum_tile_rounded`) |
| F29 | `3.0 × 닫 [1.0, 0.00000000000000011102230246251565]` | `3.0` | DERIVED | D104 | three times the rounded sum, so D49's tiling law holds for Ints, not Floats |
| F30 | `닫 [1.0, 0.0, 0.00000000000000011102230246251565, -0.0, 0.00000000000000011102230246251565]` | `1.0000000000000002` | DERIVED | D49.2, D104 | zeros of either sign leave a Float sum alone (`float_sum_zeros`) |
| F31 | `` 닫 (깊 0 (막 3 [1.0, `none])) `` | `1.0` | DERIVED | D49.3, D104 | 깊 fills the lane's own absent cell too |
| F32 | `` 닫 [1.0, `none] `` | `` `none `` | SPEC | §17.5 | so the padding law needs a lane with no absent cell |

## A. Absence (D40, §17.5)

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| A1 | `` 닫 [1, `none, 3] `` | `` `none `` | SPEC | §17.5 ("absent if anything was absent") | |
| A2 | `` 닫 깊 0 [1, `none, 3] `` | `4` | SPEC | §17.5 ("absences count as 0, visibly") | |
| A3 | `` 닫 닢 [1, `none, 3] `` | `4` | SPEC | §17.5 ("absences dropped, visibly") | |
| A4 | `` 당 닢 [1.0, `none, 3.0] `` | `2.0` | SPEC | §17.5 ("AVG with its shrunken denominator WRITTEN") | |
| A5 | `` 당 [1.0, `none, 3.0] `` | `` `none `` | DERIVED | §17.5 (aggregation propagates) | |
| A6 | `` 닥 [1, `none, 3] `` | `` `none `` | DERIVED | §17.5 ("the same rule extended uniformly to folds") | |
| A7 | `` 담 [1, `none, 3] `` | `` `none `` | DECIDED | D45.4 | count propagates too |
| A8 | `` 담 닢 [1, `none, 3] `` | `2` | DECIDED | D45.4 | count the present elements |
| A9 | `` 닫 [[1, `none], [3, 4]] `` | `` [`none, 7] `` | DERIVED | §17.5, per lane | only the row with an absent cell is absent |
| A10 | `` [1, `none, 3] + 1 `` | `` [2, `none, 4] `` | SPEC | §17.5 ("`none in, `none out") | |
| A11 | `` 랃 [1, `none, 3] `` | `` [1, `none, `none] `` | DERIVED | §3.1 (each output aggregates its prefix), §17.5 | |
| A12 | `` 깊 0 [1.5, `none] `` | `[1.5, 0.0]` | DERIVED | §17.5, §5.3 (coercion) | |

## S. Scan over vectors

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| S1 | `랃 [1, 2, 3, 4]` | `[1, 3, 6, 10]` | SPEC | §3.3 (랃 = prefix sum) | |
| S2 | `랄 [1, 2, 3, 4]` | `[1, 2, 6, 24]` | SPEC | §3.3 (랄 = running product) | |
| S3 | `락 [3, 1, 4, 1, 5]` | `[3, 3, 4, 4, 5]` | SPEC | §3.3 (락 = running max) | |
| S4 | `란 [3, 1, 4, 1, 5]` | `[3, 1, 1, 1, 1]` | SPEC | §3.3 (란 = running min) | |
| S5 | `람 [5, 6, 7]` | `[1, 2, 3]` | DERIVED | §3.3 ("running count") | |
| S6 | `랑 [1.0, 2.0, 3.0]` | `[1.0, 1.5, 2.0]` | DERIVED | §3.3 ("running mean") | |
| S7 | `랑 [1, 2, 3]` | `[1.0, 1.5, 2.0]` | DECIDED | D45.5 | |
| S8 | `랃 []` | `[]` | DERIVED | §5.2 (scan keeps the shape) | |
| S9 | `랃 5` | `!type` | DERIVED | §5.2 | no axis to run along, as with reduce |
| S10 | `륻 [1, 2, 3]` | `[1, 3, 6]` | DERIVED | §3.2 ("cumulative over flat order") | |
| S11 | `랃 [0.1, 0.2, 0.3]` | `[0.1, 0.30000000000000004, 0.6]` | DECIDED | D45.1 | each running total is exact, rounded once |
| S12 | `÷라 [8, 2, 2]` | `[8.0, 4.0, 2.0]` | DERIVED | §5.3 (coercion), D45.5 | the first prefix is an Int; the array is Floats |
| S13 | `닫 (÷라 [8, 2, 2])` | `14.0` | DERIVED | §5.3, D45.5 | |
| S14 | `락 (산 [0.0, -0.0])` | `[0.0, 0.0]` | DECIDED | D89 | not `산 [0.0, -0.0]`: unlike an Int lane, a sorted Float lane need not be its own running max (`float_running_max_of_sort_differs`) |

## T. Scan over matrices

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| T1 | `랃 [[1, 2, 3], [4, 5, 6]]` | `[[1, 3, 6], [4, 9, 15]]` | SPEC | §3.2 ("prefix sum along rows") | |
| T2 | `럳 [[1, 2, 3], [4, 5, 6]]` | `[[1, 2, 3], [5, 7, 9]]` | SPEC | §3.2 ("prefix sum along columns") | |
| T3 | `륻 [[1, 2, 3], [4, 5, 6]]` | `[[1, 3, 6], [10, 15, 21]]` | DERIVED | §3.2, §5.2 | shape kept; flat order is the literal's reading order |
| T4 | `락 [[1, 9], [8, 2]]` | `[[1, 9], [8, 8]]` | DERIVED | §3.2, §3.3 | |

## B. Bare forms (§3.4)

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| B1 | `+다 [1, 2, 3]` | `6` | SPEC | §3.4 ("reduce trailing by +") | |
| B2 | `×다 [2, 3, 4]` | `24` | DERIVED | §3.4 | |
| B3 | `⌈다 [3, 1, 4]` | `4` | SPEC | §3.4 ("reduce trailing by max") | |
| B4 | `+다 [[1, 2], [3, 4]]` | `[3, 7]` | SPEC | §3.4 ("reduce trailing by +") | |
| B5 | `+더 [[1, 2], [3, 4]]` | `[4, 6]` | DERIVED | D39 | |
| B6 | `{x × y}다 [2, 3, 4]` | `24` | SPEC | §7.8 ("reduce by multiplication") | |
| B7 | `{x + y}다 [[1, 2], [3, 4]]` | `[3, 7]` | SPEC | §3.4 ("reduce rows by custom binary function") | |
| B8 | `-다 [1, 2, 3]` | `-4` | SPEC | D43 | (1 − 2) − 3 |
| B9 | `{x - y}다 [1, 2, 3]` | `-4` | SPEC | D43 | x is the running value |
| B10 | `-다 [5]` | `5` | DERIVED | §3.4 | one element: the function is never applied |
| B11 | `+다 []` | `0` | DECIDED | D45.2 | `+다` is 닫 |
| B12 | `{x + y}다 []` | `` `none `` | DECIDED | D45.3 | no element to start a block's fold |
| B13 | `+라 [1, 2, 3]` | `[1, 3, 6]` | SPEC | §3.4 ("scan trailing by +") | |
| B14 | `-라 [1, 2, 3]` | `[1, -1, -4]` | SPEC | D43 | |
| B15 | `⌈라 [3, 1, 4, 1, 5]` | `[3, 3, 4, 4, 5]` | DERIVED | §3.4 | |
| B16 | `÷다 [8.0, 2.0, 2.0]` | `2.0` | SPEC | D43 | (8 ÷ 2) ÷ 2 |
| B17 | `+다 [0.1, 0.2, 0.3]` | `0.6` | DECIDED | D45.2 | `+다` is 닫, so it is exact too |
| B18 | `{x + y}다 [0.1, 0.2, 0.3]` | `0.6000000000000001` | DECIDED | D45.2, D43 | a block is its own operation, folded left step by step |

## P. Arithmetic

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| P1 | `2 × 2 + 1` | `6` | SPEC | §14.2 (right-to-left: 2 × (2 + 1)) | §7.8's "square plus one" gloss is fixed to `{(x × x) + 1}` (#48) |
| P2 | `닫 [1, 2, 3] × [1, 2, 3]` | `14` | SPEC | §14.2 (`닫 x × x` = sum of squares) | |
| P3 | `(닫 [1, 2, 3]) + 1` | `7` | SPEC | §14.2 ("use parens: (닫 A) + B") | |
| P4 | `[1, 2, 3] + 1` | `[2, 3, 4]` | DECIDED | D45.9 | a scalar extends |
| P5 | `[1, 2] + [1, 2, 3]` | `!domain` | DECIDED | D45.8, D45.9 | only a scalar extends |
| P6 | `1 ÷ 0` | `!domain` | SPEC | §17.3 | |
| P7 | `1.0 ÷ 0.0` | `!domain` | SPEC | §17.3 | IEEE would give ∞; ÷0 is an error for every type |
| P8 | `7 ÷ 2` | `3.5` | DECIDED | D45.5 | |
| P9 | `7.0 ÷ 2` | `3.5` | DERIVED | §5.3 (coercion) | |
| P10 | `(닫 [1.0, 2.0, 3.0]) ÷ 담 [1.0, 2.0, 3.0]` | `2.0` | SPEC | §6.12 (당 = 닫 ÷ 담) | |
| P11 | `닫 [1, 5, 2] > 3` | `!type` | DECIDED | D45.6 | count the matches with 담 닉 3 x instead |
| P12 | `닥 [1, 5, 2] > 3` | `true` | DECIDED | D45.6 | Bool is ordered, false < true |
| P13 | `true + 1` | `!type` | DECIDED | D45.6 | |
| P14 | `2 - 3` | `-1` | SPEC | §4.5 (`-` is a math symbol) | |
| P15 | `∞ - ∞` | `!domain` | DECIDED | D45.8 | Garo has no NaN |
| P16 | `3 = 3.0` | `true` | DERIVED | §9.6 (`=` is equality in an expression), §5.3 | |
| P17 | `` `a < `b `` | `true` | DERIVED | §5.3 (Sym is Ord) | |
| P18 | `1 ÷ 3` | `0.3333333333333333` | DECIDED | D60.2 | the nearest double to the exact quotient |
| P19 | `10000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000 ÷ 10000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000` | `1.0` | DECIDED | D60.2 | Ints past the largest double still divide exactly |

## Z. Found by the core refactor's review

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| Z1 | `` 럳 [[], []] `` | `[[], []]` | DERIVED | §5.2 (scan keeps the shape) | no lanes: the shape still comes back |
| Z2 | `` 닫 (덩 [[], []]) `` | `0.0` | DERIVED | D45.5 (a mean is a Float) | an empty mean result is still Float |
