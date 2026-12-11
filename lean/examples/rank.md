# A function's item, rank and signature (D124, D129, D130)

This table is both spec and test. Each row is a Garo expression, the result
the spec gives for it, and the decision that fixes that result. `garo
examples` runs every row and checks each row's status against what it
expects.

## How to read a row

| Status | Meaning |
| --- | --- |
| SPEC | The cited text or ratified decision states this result. |
| DERIVED | One stated step from the cited text. |
| DECIDED | Settled by a founder decision, cited in the source column. |

Error expectations: `!type` and `!syntax` are formation errors (§17.9), and
`!domain` a failure on data (§17.3). A row that defines a function or
declares a signature, outside the fixtures, checks that statement alone: it
is `true` when the statement is accepted, else its error.

## Decisions this table rests on

1. **A function may declare one item, and a call runs it once per item of a
   stack** (D124). Lined up with the right end of the argument's shape, what
   is left on the left is the stack; the results keep its shape. An argument
   smaller than one item is a type error. A function that declares nothing
   sees its whole argument.
2. **Rank is a combinator, `F'k`** (D129.1): F taking pieces made of the last
   k axes; `F'(a, b)` gives each argument its own rank.
3. **Every family that calls a function hands it slices along its path**
   (D129.2). Here: reduce and scan, whose ㅏ and ㅓ forms hand a function that
   is not a primitive the whole slice at each step. A primitive works number by
   number, so it gives the same result either way.
4. **The operation sets the largest piece, and rank only cuts it down**
   (D129.3, D130.5): 가 hands a lane, so `F'2가` is a type error, and a mark
   around a declared function cuts again.
5. **With two arguments, equal stacks pair up, an argument with no stack is
   reused, and any other mismatch is a domain error** (D124.4).
6. **A signature line may declare the item too** (D130): `Name : [1] Float →
   Float`. It must agree with a rank mark, a rank variable `[n]` is the whole
   argument, and it never writes `!err`.
7. **Names take no primes** (D129.6): `'` marks a function's rank.

## F. Fixtures

A week of shipping boxes: each box has three sides, and each day ships two
boxes.

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| F1 | `box := [30, 20, 10]` | — | FIXTURE | | one box |
| F2 | `day := [[30, 20, 10], [50, 40, 25]]` | — | FIXTURE | | two boxes, shape (2, 3) |
| F3 | `week := [[[30, 20, 10], [50, 40, 25]], [[10, 10, 10], [20, 20, 20]]]` | — | FIXTURE | | two days, shape (2, 2, 3) |
| F4 | `boxes := [[[1, 1, 1], [1, 1, 1]], [[9, 9, 9], [0, 0, 0]], [[2, 2, 2], [2, 2, 2]]]` | — | FIXTURE | | three days, shape (3, 2, 3) |
| F5 | `Size = {듣 x}'1` | — | FIXTURE | | one item is one vector |
| F6 | `Total : [n] Float → Float` | — | FIXTURE | | a rank variable: the whole argument |
| F7 | `Total = {듣 x}` | — | FIXTURE | | |
| F8 | `Scale : [1] Float → [0] Float → [1] Float` | — | FIXTURE | | one box and one number |
| F9 | `Scale = {x × y}` | — | FIXTURE | | |
| F10 | ``Heavier = {a, b ⇒ {`true ⇒ a, `false ⇒ b} ((듣 a) > (듣 b))}`` | — | FIXTURE | | keeps the heavier of two pieces; declares nothing |
| F11 | `Pending : [1] Float → Float` | — | FIXTURE | | a signature with no definition |
| F12 | `Ping = {Pong x}` | — | FIXTURE | | Ping and Pong call each other |
| F13 | `Pong = {Ping x}` | — | FIXTURE | | |

## R. A function's item (D124, D129.5)

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| R1 | `Size box` | `60` | DECIDED | D124.1 | one item, nothing left over |
| R2 | `Size day` | `[60, 115]` | DECIDED | D124.1 | a stack of (2): runs twice |
| R3 | `Size week` | `[[60, 115], [30, 60]]` | DECIDED | D124.1 | a stack of (2, 2) |
| R4 | `Size 30` | `!type` | DECIDED | D124.1 | smaller than one item |
| R5 | `{듣 x} day` | `175` | DECIDED | D124.3 | declaring nothing, it sees the whole argument |
| R6 | `{듣 x}'1 day` | `[60, 115]` | DECIDED | D129.1 | the mark where the function is used |
| R7 | `Size [30, 20]` | `50` | DECIDED | D129.5 | an item fixes a rank, not a length |
| R8 | `{x.a × 2}'1 (Table {a: [1, 2], b: [3, 4]})` | `[2, 4]` | DECIDED | D129.1, D63 | a table is rows × columns: rank 1 is each row, as 가 runs on rows |
| R9 | `{x × 10}'0 (Table {a: [1, 2], b: [3, 4]})` | `Table {a: [10, 20], b: [30, 40]}` | DECIDED | D129.1, D63 | rank 0 is each cell, as 기 runs on cells |
| R10 | `즘 ({x + [10, 20]}'1 (먼 0 [[1, 2]])) [[5, 6]]` | `[[5, 6]]` | DECIDED | D129.3, D109 | an empty stack learns its result's shape from a stand-in, as 가 does: a matrix of no rows |
| R11 | `{Record {a: 닫 x}}'1 [[1, 2], [3, 4]]` | `Table {a: [3, 7]}` | DECIDED | D129.3, D62.3 | record results stack into a table's rows, as 가's do |

## M. Marks only cut down (D129.3, D130.5)

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| M1 | `Size'2 day` | `[60, 115]` | DECIDED | D130.5 | a larger mark changes nothing: Size cuts each piece to one vector |
| M2 | `Size'0 day` | `!type` | DECIDED | D130.5 | a number is smaller than Size's item |
| M3 | `{x × 2}'0가 [[1, 2], [3, 4]]` | `[[2, 4], [6, 8]]` | DECIDED | D129.3 | 가 hands a lane, and '0 cuts it to numbers, as 기 does |
| M4 | `{듣 x}'2가 day` | `!type` | DECIDED | D129.3 | 가 hands one box, smaller than a rank-2 item |
| M5 | `{듣 x}'2그 week` | `[175, 90]` | DECIDED | D129.3 | 그 hands the whole week, and '2 cuts it into days |
| M6 | `{듣 x}'2 week` | `[175, 90]` | DECIDED | D129.3 | a plain call hands the whole argument, as 그 does |

## T. Two arguments (D124.4)

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| T1 | `day Scale [10, 20]` | `[[300, 200, 100], [1000, 800, 500]]` | DECIDED | D124.4, D130.4 | stacks (2) and (2) pair up |
| T2 | `day Scale 2` | `[[60, 40, 20], [100, 80, 50]]` | DECIDED | D124.4 | a number with no stack is reused for each box |
| T3 | `day Scale [1, 2, 3]` | `!domain` | DECIDED | D124.4 | stacks (2) and (3) |
| T4 | `[[1, 2], [3, 4]] {x + y}'(1, 0) [10, 20]` | `[[11, 12], [23, 24]]` | DECIDED | D129.1 | one rank per argument |
| T5 | `(Table {a: [1, 2]}) {x.a + y}'(1, 0) [10, 20]` | `[11, 22]` | DECIDED | D124.4, D63 | a table's rank-1 items are its rows |
| T6 | `(Table {a: [1, 2]}) {x.a}'(1, 0) [10, 20, 30]` | `!domain` | DECIDED | D124.4 | a table's rows are a stack too: (2) and (3) |

## S. Folds and scans hand whole slices (D129.2)

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| S1 | `{x + y}다 [[1, 2], [3, 4]]` | `[3, 7]` | DECIDED | D129.2 | along the last axis: each step adds a whole column |
| S2 | `{x + y}더 [[1, 2], [3, 4]]` | `[4, 6]` | DECIDED | D129.2 | along the first axis: each step adds a whole row |
| S3 | `{x + y}라 [[1, 2], [3, 4]]` | `[[1, 3], [3, 7]]` | DECIDED | D129.2 | each running value takes its slice's place |
| S4 | `{x + y}러 [[1, 2], [3, 4]]` | `[[1, 2], [4, 6]]` | DECIDED | D129.2 | |
| S5 | `Heavier더 boxes` | `[[9, 9, 9], [0, 0, 0]]` | DECIDED | D129.2 | declaring nothing, Heavier sees two whole days and keeps the heavier |
| S6 | `Heavier'1더 boxes` | `[[9, 9, 9], [2, 2, 2]]` | DECIDED | D129.2, D129.3 | '1 cuts each day into boxes: the heavier box in each slot |
| S7 | `{닫 x}다 [[1, 2], [3, 4]]` | `4` | DECIDED | D129.2 | the block sees whole columns, so 닫 sums the first |
| S8 | `{x + y}'0더 [[1, 2], [3, 4]]` | `[4, 6]` | DECIDED | D129.3 | '0 asks for single numbers |
| S9 | `+다 [[1, 2], [3, 4]]` | `[3, 7]` | DECIDED | D129.2, D45.2 | a primitive is 닫, number by number |
| S10 | `+'0다 [[], []]` | `[0, 0]` | DECIDED | D129.2, D45.3 | '0 changes nothing on a primitive: the sum of nothing is 0 |
| S11 | `+'0더 [[10000000000000000.0], [1.0], [-10000000000000000.0]]` | `[1.0]` | DECIDED | D129.2, D45.1 | and the sum stays exact |
| S12 | `+'1다 [1, 2, 3]` | `!type` | DECIDED | D129.3 | the slices are numbers, smaller than a rank-1 item |
| S13 | `+'1다 [[1, 2], [3, 4]]` | `[3, 7]` | DECIDED | D129.2 | a higher mark makes a derived function, folded step by step as a block is |

## D. Definitions and signatures (D129, D130)

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| D1 | `Total day` | `175` | DECIDED | D130.3 | a rank variable takes the whole argument |
| D2 | `Size : [1] Float → Float` | `true` | DECIDED | D130.2 | agrees with Size's mark '1 |
| D3 | `Size : [2] Float → Float` | `!type` | DECIDED | D130.2 | disagrees with Size's mark '1 |
| D4 | `Size : [1] Float → Float !err` | `!type` | DECIDED | D130.6 | !err is inferred, never written |
| D5 | `Size : [1] Floot → Float` | `!type` | DECIDED | D130 | not an element type |
| D6 | `Date = {x}` | `!type` | DECIDED | D129 | Date is built in |
| D7 | `Three = 3` | `!type` | DECIDED | D20, D129 | a capitalized name names a function |
| D8 | `Pending [1]` | `!type` | DECIDED | D130 | a signature with no definition yet |
| D9 | `x'` | `!syntax` | DECIDED | D129.6 | names take no primes |
| D10 | `{x}'` | `!syntax` | DECIDED | D129.1 | a rank mark needs a whole number |
| D11 | `Scale = {x × y}'1` | `!type` | DECIDED | D130.2 | Scale's signature declares (1, 0), and '1 gives both arguments rank 1 |
| D12 | `Ping 1` | `!type` | DECIDED | D32 | a definition cannot reach itself, here through Pong |
| D13 | `[1, 2]'1` | `!syntax` | DECIDED | D129.1 | a value takes no rank mark |
