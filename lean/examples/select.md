# Select (ㄴ)

Select keeps or drops the units the vowel names (§3.1, §3.2): elements of a
vector (ㅣ), rows of a matrix (ㅏ), columns of a matrix (ㅓ). The final names
the criterion. Statuses are as in `reduce-scan.md`.

## Decisions this table rests on (D47)

1. **The final names a criterion on each unit.** 닉 p keeps units above p, 닌 p
   below p, 닏 p the leading units while the running sum (through the unit)
   stays below p, stopping at the first overrun (D110), 닐 p the same for the
   running product, 님 p the first p units, 닝 p those within
   p population σ of the mean, 닢 the present ones, and `F니` those for which F
   returns true.
2. **님 p keeps the first p units** (at most p, like SQL's LIMIT). The spec's
   "sample" would be random, and a random result is not a function of the
   data, which D30 forbids (Design queue #42, #55).
3. **닞 returns the positions of the true elements of a Bool vector** ("where",
   APL's ⍸). The ㅈ final means "positions, not values" (§3.3), and the
   criterion is the element itself. `닞 pred data`, a predicate passed as a
   value, is not a form Garo has: functions are operands glued on the left
   (D14).
4. **닛 is unminted.** ㅅ would flip the criterion, but a complete syllable has
   none to flip. Complement a predicate inside the block: `{깃 (x > 3)}니`.
5. **A criterion that is absent is a type error.** `닉 3 [1, `none]` must say
   what the absent element means: skip it (`닉 3 (닢 x)`) or fill it
   (`닉 3 (깊 0 x)`). SQL drops such rows silently; Garo makes the choice
   visible (D40, principle 10).
6. **Comparison and running criteria need a scalar unit**, so on ㅏ and ㅓ
   select has the bare form (a predicate returning one Bool per row), 남/넘
   (the first p rows or columns) and 낲/넢 (rows or columns with no absent
   cell, pandas' dropna). Selecting elements of a matrix with ㅣ would be
   ragged; selecting rows needs a matrix. ㅡ (keep or drop the whole array) is
   "~ niche" in §3.2 and stays empty.

## L. The lattice

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| L1 | `닛 [1, 2]` | `!unminted` | DECIDED | D47.4 | |
| L2 | `늗 3 [1, 2]` | `!unminted` | SPEC | §3.2 select ㅡ "~" | niche: empty until earned |
| L3 | `녿 [1] [2]` | `!illegal` | SPEC | §3.2 select ㅗ "—" | |
| L4 | `눋 [1] [2]` | `!illegal` | SPEC | §3.2 select ㅜ "—" | |
| L5 | `낙 3 [[1, 2], [3, 4]]` | `!unminted` | DECIDED | D47.6 | a row is not compared to a number |
| L6 | `니 [1, 2]` | `!type` | SPEC | §3.4, D14 | |
| L7 | `{x > 1}네 [1]` | `!type` | DECIDED | D56 | grouped select takes value groups |

## E. Elements of a vector (ㅣ)

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| E1 | `닉 100 [50, 150, 200]` | `[150, 200]` | SPEC | §3.3 (keep above threshold) | |
| E2 | `닌 0 [-1, 2, -3]` | `[-1, -3]` | SPEC | §3.3 (keep below threshold) | |
| E3 | `닉 2 [1, 2, 3]` | `[3]` | SPEC | §3.3 (`x > arg`) | strictly above |
| E4 | `닏 10 [3, 4, 5, 1]` | `[3, 4]` | SPEC | §3.3 ("running sum < arg — budget-take") | running sums 3, 7, 12, 13 |
| E5 | `닐 100 [2, 5, 20]` | `[2, 5]` | SPEC | §3.3 ("running product < arg") | running products 2, 10, 200 |
| E6 | `님 2 [7, 8, 9]` | `[7, 8]` | DECIDED | D47.2 | the first two |
| E7 | `님 5 [7, 8]` | `[7, 8]` | DECIDED | D47.2 | at most five |
| E8 | `님 0 [7, 8]` | `[]` | DECIDED | D47.2 | |
| E9 | `닝 1 [1.0, 2.0, 3.0, 10.0]` | `[1.0, 2.0, 3.0]` | DECIDED | D47.1 | mean 4, σ ≈ 3.5: 10 is outside |
| E10 | `닞 [false, true, true]` | `[1, 2]` | DECIDED | D47.3 | where |
| E11 | `닞 [1, 2]` | `!type` | DECIDED | D47.3 | positions of true elements need Bools |
| E12 | `` 닢 [1, `none, 3] `` | `[1, 3]` | SPEC | §17.5, D42 | |
| E13 | `{x > 1}니 [1, 2, 3]` | `[2, 3]` | SPEC | §3.3 (bare: filter by predicate f) | |
| E14 | `{x}니 [1, 2]` | `!type` | DERIVED | §3.3 | a predicate must return Bool |
| E15 | `` 닉 3 [1, `none, 5] `` | `!type` | DECIDED | D47.5 | say what the absent element means |
| E16 | `` 닉 3 (닢 [1, `none, 5]) `` | `[5]` | DECIDED | D47.5 | skip it |
| E17 | `` 닉 3 (깊 4 [1, `none, 5]) `` | `[4, 5]` | DECIDED | D47.5 | or fill it |
| E18 | `` 님 2 [`none, 1, 2] `` | `` [`none, 1] `` | DECIDED | D47.2 | position needs no value |
| E19 | `닉 1 [[1, 2], [3, 4]]` | `!type` | DECIDED | D47.6 | the elements of a matrix would not stay rectangular |
| E20 | `닉 1 5` | `!type` | DERIVED | §5.2 | a scalar has no units to select |
| E21 | `{x = `b}니 [`a, `b, `a]` | `` [`b] `` | DERIVED | §9.6 (`=` is equality) | |
| E22 | `담 닉 3 [1, 5, 4]` | `2` | DECIDED | D45.6 | count the matches |
| E23 | `닏 6 [1, 2, 3, 4]` | `[1, 2]` | DECIDED | D100, D110 | on non-negative data 닏 p is 님 m (`budget_take_nonneg`) |
| E24 | `님 (담 (닌 6 (랃 [1, 2, 3, 4]))) [1, 2, 3, 4]` | `[1, 2]` | DECIDED | D100 | m is the count of running sums below p |
| E25 | `닏 2 [3, -2, 1]` | `[]` | DECIDED | D110 | the running sums are 3, 1, 2: the first already overruns, so the take stops there |
| E26 | `님 (담 (닌 2 (랃 [3, -2, 1]))) [3, -2, 1]` | `[3]` | DECIDED | D100, D110 | the count of all running sums below p is not 닏 on negative data |
| E27 | `[3, -2, 1][닞 (란 ((랃 [3, -2, 1]) < 2))]` | `[]` | DECIDED | D110 | the leading running sums below p are 닏 for every Int (`budget_take`) |
| E28 | `닏 5 [1, 2, 3, -10, 1]` | `[1, 2]` | DECIDED | D110 | 3 brings the total to 6; the later fall back below 5 does not resume the take |
| E29 | `닐 10 [2, 5, 1, -1, 2]` | `[2]` | DECIDED | D110 | the same for the running product: 2, 10, … stops at 10 |

## R. Rows and columns of a matrix (ㅏ ㅓ)

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| R1 | `{(닫 x) > 4}나 [[1, 2], [3, 4], [5, 0]]` | `[[3, 4], [5, 0]]` | SPEC | §3.2 ("keep/drop rows by predicate") | |
| R2 | `{(닫 x) > 4}너 [[1, 2, 9], [3, 4, 0]]` | `[[2, 9], [4, 0]]` | SPEC | §3.2 ("keep/drop columns") | column sums 4, 6, 9 |
| R3 | `남 2 [[1, 2], [3, 4], [5, 6]]` | `[[1, 2], [3, 4]]` | DECIDED | D47.2, D47.6 | the first two rows |
| R4 | `넘 1 [[1, 2], [3, 4]]` | `[[1], [3]]` | DECIDED | D47.2, D47.6 | the first column |
| R5 | `` 낲 [[1, `none], [3, 4]] `` | `[[3, 4]]` | DECIDED | D47.6 | drop rows with an absent cell |
| R6 | `` 넢 [[1, `none], [3, 4]] `` | `[[1], [3]]` | DECIDED | D47.6 | drop columns with an absent cell |
| R7 | `덤 ({(닫 x) > 100}나 [[1, 2], [3, 4]])` | `[0, 0]` | DERIVED | §3.2 | no row is kept: a 0×2 matrix |
| R8 | `{x > 1}나 [1, 2]` | `!type` | DECIDED | D47.6 | a vector is one row: select its elements with ㅣ |
| R9 | `{x}나 [[1, 2], [3, 4]]` | `!type` | DERIVED | §3.3 | a row predicate must return one Bool |

## K. By key (ㅐ)

`F내 k d` keeps the items whose key passes F (D56.5). `냄 p k d` keeps the
items whose key is one of the values p (D75): SQL's `WHERE k IN p`, and
`WHERE k = v` when p is one value. ㅁ on the keyed vowel is an exact key
match, as in 앰 (the item whose key is q) and 잼 (rows whose keys match).

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| K0 | `` orders := Table {id: [1, 2, 3], amount: [5.0, 20.0, 12.5], status: [`pending, `shipped, `shipped]} `` | — | FIXTURE | | |
| K1 | ``냄 `shipped orders.status orders`` | `` Table {id: [2, 3], amount: [20.0, 12.5], status: [`shipped, `shipped]} `` | DECIDED | D75, Design queue TODO item 2 | WHERE status = `shipped |
| K2 | `냄 [1, 3] orders.id orders` | `` Table {id: [1, 3], amount: [5.0, 12.5], status: [`pending, `shipped]} `` | SPEC | §3.2 (select + ㅐ: "filter by key membership (SQL WHERE IN)") | |
| K3 | ``냄 [`lost] orders.status orders`` | `먼 0 orders` | DERIVED | D75, D64 | no key matches: no rows, the same columns and types |
| K4 | `냄 5 [1, 2, 5] [10, 20, 30]` | `[30]` | DECIDED | D75 | the items of an array, too |
| K5 | ``냄 `x [1, 2] [1, 2]`` | `!type` | DECIDED | D75, D45 | a key and a value of different types |
| K6 | `` 냄 1 [1, `none] [1, 2] `` | `!type` | DECIDED | D75, D47.5 | an absent key is not silently dropped |
| K7 | `냄 [1] [1, 2, 3] [1, 2]` | `!domain` | DECIDED | D45.8 | one key per row |
| K9 | ``냄 `x (만 0 [1]) (만 0 [10])`` | `!type` | DECIDED | D75, D45 | the types must meet with no key to compare |
| K8 | `` {x = `shipped}내 orders.status orders `` | `` Table {id: [2, 3], amount: [20.0, 12.5], status: [`shipped, `shipped]} `` | DERIVED | D56.5, D75 | 냄's bare-form twin |

## Z. Found by the core refactor's review

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| Z1 | `` {1 ÷ x}니 [1, 0] `` | `!type` | DECIDED | D47.5, D41 | the first unit's non-Bool is the first error |
