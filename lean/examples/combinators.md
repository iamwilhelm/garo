# Combinators (§4), as far as the families' examples need them

The families take function operands (§3.4). Besides primitives, blocks,
`f~` and `f|` (D46.7, D131), the spec's own examples use `@` (over), `.` (compose), trains,
and a syllable with its parameters as a function. Statuses are as in
`reduce-scan.md`.

## Decisions this table rests on (D58)

1. **A syllable with its operand and parameters, inside parentheses or after
   `@` or `.`, is a function of its data**: `(깊 0)`, `(긱 0).닫`, `(+고)`. At
   the start of an expression a syllable is applied, as before (§14.4).
2. **`F @ G` applies G to each argument, then F** (§4.4, §5.6); **`F.G` is F
   then G** (§4.2, D19: "every dot feeds its left side into its right side");
   **`(F G)` is F of G** and **`(F G H)` is (F x) G (H x)** (§4.3, BQN's trains;
   a longer train nests from the right).
3. **Parentheses holding only functions are a function**; anything else in
   them makes them an expression, so `(닫 [1, 2])` is still 3.

## S. Swap and self (D131)

`~` swaps two arguments and `|` gives one argument to both sides; each takes a
fixed number of arguments (D8), and a call with the other count is an error.

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| S1 | `3 -~ 10` | `7` | DECIDED | D131.1 | swap: 10 - 3 |
| S2 | `4 ÷~ 닫 [2, 4, 6]` | `3.0` | SPEC | §4.3 | the longer argument stays on the right: 12 ÷ 4 |
| S3 | `×\| 4` | `16` | DECIDED | D131.2 | self: 4 × 4 |
| S4 | `+\|기 [1, 2, 3]` | `[2, 4, 6]` | SPEC | §4.3 | map double |
| S5 | `×~ 4` | `!type` | DECIDED | D131.4 | swap takes two arguments; the error names `×\|` |
| S6 | `3 ×\| 4` | `!type` | DECIDED | D131.4 | self takes one argument; the error names `×~` |
| S7 | `3 -~~ 10` | `-7` | DECIDED | D131.5 | swapping twice gives - back: 3 - 10 |
| S8 | `× \| 4` | `!syntax` | DECIDED | D131.3 | a mark is glued to its function |
| S9 | `+\|'0 [1, 2]` | `[2, 4]` | DECIDED | D131.3, D129 | self stacks with a rank mark |
| S10 | `(+~)박 [1, 2] [3, 4]` | `[4, 6]` | DECIDED | D131.3, D53 | a swapped operand gets two arguments from the lift |
| S11 | `+'0\| [1, 2]` | `[2, 4]` | DECIDED | D131.3, D129 | the rank mark, then self |
| S12 | `(+\|)다 [1]` | `!type` | DECIDED | D131.4, §5.12 | a fold gives two arguments: refused before the data, though one item needs no step |
| S13 | `(+\|)다 []` | `!type` | DECIDED | D131.4, §5.12 | and with nothing to fold |
| S14 | `-~기 []` | `!type` | DECIDED | D131.4, §5.12 | a map gives one argument: refused with nothing mapped |
| S15 | `{p ⇒ p}다 [1]` | `!type` | DECIDED | D8, §5.12 | a one-name block takes one argument, so a fold refuses it before the data |
| S16 | `{a, b ⇒ a + b}기 []` | `!type` | DECIDED | D8, §5.12 | a two-name block takes two, so a map refuses it |
| S17 | `(닫)다 [1]` | `!type` | DECIDED | D8, §5.12 | a one-data syllable takes one argument |
| S18 | `{a, b ⇒ a + b}다 [1, 2, 3]` | `6` | DECIDED | D8 | a two-name block folds |

## F. Fixtures

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| F1 | `` east := 댇 [`a, `b] [1, 2] `` | — | FIXTURE | | |
| F2 | `` west := 댇 [`b, `c] [10, 20] `` | — | FIXTURE | | |

## C. Combinators

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| C1 | `(+ @ 깊 0)백 east west` | `` Table {key: [`a, `b, `c], value: [1, 12, 20]} `` | SPEC | §3.3 ("union merge: fill absence with 0, then add"), D22 | the spec's sum-merge, as written |
| C2 | `(⌈ @ 깊 -∞)백 east west` | `` Table {key: [`a, `b, `c], value: [1.0, 10.0, 20.0]} `` | SPEC | §3.3 ("max-merge") | the fill makes the values Floats |
| C3 | `(닫 ÷ 담) [1, 2, 3, 4]` | `2.5` | SPEC | §4.5 (`Avg = (닫 ÷ 담)`), §4.3 (fork) | |
| C4 | `(긱 0).닫 [-1, 2, 3]` | `5` | SPEC | §5.6 (`(긱 0).닫`) | clamp, then sum |
| C5 | `(깃 닫) [1, 2]` | `-3` | DECIDED | D58.2 | an atop |
| C6 | `3 (+ @ ×\|) 4` | `25` | DECIDED | D58.2, D131 | 3² + 4² |
| C7 | `(닫 [1, 2])` | `3` | DECIDED | D58.3 | a value in parentheses |
| C8 | `[1, 2] (+고) [10, 20]` | `[[11, 21], [12, 22]]` | DECIDED | D58.1 | a derived dyadic function, written infix |
| C9 | `(깊 0) [1, `none]` | `[1, 0]` | DECIDED | D58.1 | |
| C10 | `[1, 2].닫` | `3` | DECIDED | D113 | a value before a dot is a pipe, the data first: 닫 [1, 2] |
| C11 | `당.닫 [[1, 2], [3, 4]]` | `5.0` | SPEC | §4.2 (`당.닫 data` = `(당.닫)(data)`) | compose binds tighter than application |
| C12 | `깃.닫 [1, 2]` | `-3` | SPEC | §4.2 (`깃.닫 data`) | |
| C13 | `(긱 0).당.닫 [[-1, 2], [3, 4]]` | `4.5` | SPEC | §4.2 (a chain reads left to right) | |
| C14 | `산.삭 [3, 1, 2]` | `[3, 2, 1]` | SPEC | §6.4 (`산.삭 data = 삭 data`) | |

## Z. Found by the core refactor's review

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| Z1 | `` [1, 2] (닫) [10, 20] `` | `!type` | DERIVED | §5.5 (reduce is unary) | a unary syllable used as a function takes one argument |

## O. Math-order composition (`<<`)

`A << B` is `B.A`, read result first (§4.7, D26): "A of B". It is right-associative, and everything to its right is the inner chain.

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| O1 | `({x × 2} << {x + 1}) 3` | `8` | SPEC | §4.7 (`A << B ≡ B.A`) | +1 first, then ×2 |
| O2 | `({x × 2}.{x + 1}) 3` | `7` | SPEC | §4.2 | dot reads in process order |
| O3 | `({x × 10} << {x × 2} << {x + 1}) 3` | `80` | SPEC | §4.7 (right-associative) |  |
| O4 | `(닫 << {x × 2}) [1, 2]` | `6` | SPEC | §4.7 | a syllable is a function atom here |

## W. Words, the pipe, and brackets-only arrays (D111–D113)

Glued steps make one word, and a word runs left to right: `닫닥` is sum, then max. Words apply
right to left, as single syllables do, so `닫닥 m` is 닥 (닫 m) while the spaced `닫 닥 m` is
닫 (닥 m): words read head-last, phrases head-first (D112). An open syllable glued to a word takes
the whole word as its operand. A value before a dot is a pipe, the data first (D113). Arrays are
written in brackets; parentheses only group (D111).

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| W1 | `닫닥 [[1, -2], [-3, 4]]` | `1` | DECIDED | D112 | a word: sum, then max |
| W2 | `닫 닥 [[1, -2], [-3, 4]]` | `5` | DECIDED | D112 | spaced, right to left: 닫 of 닥; the space reverses the order |
| W3 | `(닫닥) [[1, -2], [-3, 4]]` | `1` | DECIDED | D112 | a word is a function anywhere |
| W4 | `(닥 닫) [[1, -2], [-3, 4]]` | `1` | DECIDED | D112 | the spaced atop is the same function |
| W5 | `닫거 [[1, -2], [-3, 4]]` | `[-2, 2]` | DECIDED | D112 | a syllable is an open syllable's operand at the start of a line too |
| W6 | `+다가 [[1, -2], [-3, 4]]` | `[-1, 1]` | DECIDED | D112 | formation chains: (reduce by +) for each row |
| W7 | `긎닫가 [[1, -2], [-3, 4]]` | `[1, 1]` | DECIDED | D112 | 가 takes the whole word: (positions, then sum) for each row |
| W8 | `닫가 긎 [[1, -2], [-3, 4]]` | `[1, 5]` | DECIDED | D112 | positions of the whole matrix, then each row's sum |
| W9 | `맛.닫가 [[1, -2], [-3, 4]]` | `!type` | DECIDED | D112 | 가 takes the whole word 맛.닫, and a row has one axis to transpose |
| W10 | `긱0.깃.닫 [[1, -2], [-3, 4]]` | `[-1, -4]` | DECIDED | D112 | a dot chain at the start of a line, its first step's parameter glued |
| W11 | `긱0+다 [[1, -2], [-3, 4]]` | `[1, 4]` | DECIDED | D112 | a symbol glued to an open syllable is its whole operand: clamp, then reduce by + |
| W12 | `(닫÷담) [1, 2, 3, 4]` | `2.5` | DECIDED | D112 | a bare symbol takes two arguments, so it ends a word: a fork |
| W13 | `깃님3 [1, -2, 3, 4]` | `[-1, 2, -3]` | DECIDED | D112 | a parameter glued inside a word |
| W14 | `깃님 3 [1, 2, 3, 4]` | `!syntax` | DECIDED | D112 | a spaced parameter inside a word could mean either order |
| W15 | `님 2산 [3, -1, 2]` | `[-1, 2]` | DECIDED | D112 | 님's parameter is spaced, so 님 is no word: 님 2 of (산 …) |
| W20 | `(님 2산) [3, -1, 2]` | `[-1, 2]` | DECIDED | D112 | inside parentheses too: 님's parameter is spaced, so this is the atop of 님 2 and 산 |
| W16 | `[3, 1, 4, 1, 5].{x > 1}니산님3` | `[3, 4, 5]` | DECIDED | D113 | the pipe: the data first, then one word |
| W17 | `[3, 1, 4, 1, 5].산.님3` | `[1, 1, 3]` | DECIDED | D113 | a dot chain after a value |
| W18 | `망 (2, 2) [1, 2, 3, 4]` | `!syntax` | DECIDED | D111 | parentheses only group |
| W19 | `망[2, 2] [1, 2, 3, 4]` | `[[1, 2], [3, 4]]` | DECIDED | D111, D112 | an array parameter, glued |
| W21 | `(맛).닫가 [[1, -2], [-3, 4]]` | `!type` | DECIDED | D112 | a dot continues the word whatever heads it: ((맛).닫)가, as W9 |
| W22 | `닫.곧\| [1, 2]` | `6` | DECIDED | D112, D131 | `\|` modifies the step before it: sum, then 곧 with the sum on both sides |
| W23 | `깃.+다 [1, 2]` | `-3` | DECIDED | D112 | after a dot, a symbol glued to an open syllable is its operand: negate, then reduce by + |
| W24 | `긷0.5깃 [1, 2]` | `[-1.5, -2.5]` | DECIDED | D112 | a decimal parameter glued in a word: add 0.5, then negate |
| W25 | `굳\|깃 [1, 2]` | `[-2, -4]` | DECIDED | D112, D131 | a \| on the first step of a word: x + x item by item, then negate |
| W26 | `굳\| [1, 2]` | `[2, 4]` | DECIDED | D112, D131 | a syllable marked with self at the start of a line is a function, as `(굳\|)` |
