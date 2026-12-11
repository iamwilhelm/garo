# Order (ㅅ)

Order rearranges the elements of each unit without changing the shape (§3.1,
§5.2): within each row (ㅏ), each column (ㅓ), or the flat array (ㅡ). On the
keyed vowel (ㅐ) it reorders data by a second array of keys. Statuses are as
in `reduce-scan.md`.

## Decisions this table rests on (D48)

1. **Sorts are stable.** 산 puts the least first, 삭 the greatest first, and
   equal elements keep their original order in both (§9.17.5's stable-sort
   composition needs it). So 삭 is not 삿 of 산 when there are ties: it is
   `삿 (산 (삿 x))`, checked as a law.
2. **삿 reverses the existing arrangement**, along each row, each column, or
   the flat order. It is the one spelling of reverse (principle 16); shape's
   ㅅ final becomes transposition (D49).
3. **샂 is the ascending grade**: the positions that would sort the unit
   (APL's ⍋, NumPy's argsort), stable. "Sort" without a direction means least
   first in every precedent, so ㅈ's grade is unambiguous, unlike 닺's
   extremum (D45.7). A descending grade of numbers is `샂 (깃 x)`.
4. **The bare form sorts by a comparison function**: `F사` puts x before y when
   F x y is true, stably. A primitive with a twin is that final (as D45.2):
   `<사` is 산, `>사` is 삭.
5. **Sorting compares values, so an absent element is a type error**: where it
   goes is a policy the program states (skip with 닢, fill with 깊). 삿 moves
   elements without comparing them, so it reverses absent elements too.
6. **Keyed sorts are minted: 샌 k d and 색 k d** reorder d by the keys k,
   ascending or descending, stably (the verifier-checked candidates in the Design queue's TODO list, the
   §3.2 "sort by key ✓" cell). `F새 k d` sorts by a comparison on the keys.
   The keys are a vector as long as d's first axis; a matrix's rows move
   together.
7. **ㅣ, ㅗ, ㅜ are invalid** (§3.2: a scalar has no order). The finals ㄷ ㄹ ㅁ ㅇ ㅍ
   are "—" in §3.3 and stay unminted (D42 displaced ㅍ: sort with a presence
   key instead).

## L. The lattice

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| L1 | `식 [1, 2]` | `!illegal` | SPEC | §3.2 order ㅣ "—" | scalars have no order |
| L2 | `속 [1] [2]` | `!illegal` | SPEC | §3.2 order ㅗ "—" | |
| L3 | `삳 [1, 2]` | `!unminted` | SPEC | §3.3 order table, ㄷ "—" | |
| L4 | `삶 [1, 2]` | `!illegal` | DERIVED | §3.5, D39 | ㄻ is not a quality final |
| L5 | `샆 [1, 2]` | `!unminted` | SPEC | D42 | displaced: sort with a presence key |
| L6 | `{x}섹 [1]` | `!type` | DECIDED | D56 | 섹 is complete; see `group.md` |

## S. Sorting (ㅏ ㅓ ㅡ)

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| S1 | `산 [3, 1, 2]` | `[1, 2, 3]` | SPEC | §3.3 (산 = ascending) | |
| S2 | `삭 [3, 1, 2]` | `[3, 2, 1]` | SPEC | §3.3 (삭 = descending) | |
| S3 | `산 [[3, 1], [2, 4]]` | `[[1, 3], [2, 4]]` | SPEC | §3.2 ("sort within rows") | |
| S4 | `선 [[3, 1], [2, 4]]` | `[[2, 1], [3, 4]]` | SPEC | §3.2 ("sort within columns") | |
| S5 | `슨 [[3, 1], [2, 4]]` | `[[1, 2], [3, 4]]` | SPEC | §3.2 ("sort all elements flat") | the shape is kept |
| S6 | `` 산 [`b, `c, `a] `` | `` [`a, `b, `c] `` | DERIVED | §5.3 (Sym is Ord) | |
| S7 | `산 [true, false]` | `[false, true]` | DECIDED | D45.6 | false < true |
| S8 | `산 [2, 1.5]` | `[1.5, 2.0]` | DERIVED | §5.3 (coercion) | |
| S9 | `산 []` | `[]` | DERIVED | §5.2 | |
| S10 | `` 산 [2, `none, 1] `` | `!type` | DECIDED | D48.5 | where does the absent element go? |
| S11 | `` 산 (닢 [2, `none, 1]) `` | `[1, 2]` | DECIDED | D48.5 | |
| S12 | `산 5` | `!type` | DERIVED | §3.2 | a scalar has no order |
| S13 | `산 [-∞, 3.0, ∞, 0.5]` | `[-∞, 0.5, 3.0, ∞]` | DERIVED | §5.3 (Float is Ord) | |
| S14 | `산 [0.0, -0.0, 0.0]` | `[0.0, -0.0, 0.0]` | DECIDED | D48.1, D89 | `<` ties the zeros, so the stable sort keeps their order (`float_sort_twice`) |
| S15 | `삭 [0.0, -0.0, 1.0, -0.0]` | `[1.0, 0.0, -0.0, -0.0]` | DECIDED | D48.1, D89 | descending keeps the tied zeros' order too |
| S16 | `산.삭 [0.0, -0.0, 1.0, -0.0]` | `[1.0, 0.0, -0.0, -0.0]` | DECIDED | D48.1, D89 | 산.삭 = 삭 bit for bit: both sorts keep the zeros' order (`float_sort_desc_absorbs`) |

## G. Grades and reversal

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| G1 | `샂 [30, 10, 20]` | `[1, 2, 0]` | DECIDED | D48.3 | positions in ascending order |
| G2 | `샂 [2, 1, 2, 1]` | `[1, 3, 0, 2]` | DECIDED | D48.1, D48.3 | ties keep their order |
| G3 | `샂 (깃 [30, 10, 20])` | `[0, 2, 1]` | DECIDED | D48.3 | a descending grade |
| G4 | `샂 [[3, 1], [2, 4]]` | `[[1, 0], [0, 1]]` | DECIDED | D48.3 | each row's grade |
| G5 | `삿 [1, 2, 3]` | `[3, 2, 1]` | SPEC | §3.3 (삿 = reverse the existing arrangement) | |
| G6 | `삿 [[1, 2], [3, 4]]` | `[[2, 1], [4, 3]]` | DERIVED | §3.2 (ㅏ: within rows) | |
| G7 | `섯 [[1, 2], [3, 4]]` | `[[3, 4], [1, 2]]` | DERIVED | §3.2 (ㅓ: within columns) | |
| G8 | `슷 [[1, 2], [3, 4]]` | `[[4, 3], [2, 1]]` | DERIVED | §3.2 (ㅡ: the flat order) | |
| G9 | `` 삿 [1, `none] `` | `` [`none, 1] `` | DECIDED | D48.5 | reversing compares nothing |
| G10 | `(-~)다 (삿 [1, 2, 3])` | `2` | SPEC | D43 | the right-fold idiom |
| G11 | `샂 [0.0, -0.0, -1.0, 0.0]` | `[2, 0, 1, 3]` | DECIDED | D48.1, D48.3, D89 | the tied zeros by position (`float_grade_is`) |

## B. Bare forms (comparison functions)

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| B1 | `{x > y}사 [1, 3, 2]` | `[3, 2, 1]` | SPEC | §3.3 (bare: sort by comparison function f) | x before y when x > y |
| B2 | `<사 [3, 1, 2]` | `[1, 2, 3]` | DECIDED | D48.4 | `<사` is 산 |
| B3 | `>사 [3, 1, 2]` | `[3, 2, 1]` | DECIDED | D48.4 | `>사` is 삭 |
| B4 | `{(x ⌈ 깃 x) < y ⌈ 깃 y}사 [-3, 1, -2]` | `[1, -2, -3]` | DECIDED | D48.4 | by absolute value |
| B5 | `{x + y}사 [1, 2]` | `!type` | DECIDED | D48.4 | a comparison must return Bool |

## K. Keyed sorts (ㅐ)

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| K1 | `` 샌 [3, 1, 2] [`c, `a, `b] `` | `` [`a, `b, `c] `` | DECIDED | D48.6 | data in key order |
| K2 | `` 색 [3, 1, 2] [`c, `a, `b] `` | `` [`c, `b, `a] `` | DECIDED | D48.6 | |
| K3 | `샌 [2, 1] [[1, 2], [3, 4]]` | `[[3, 4], [1, 2]]` | DECIDED | D48.6 | rows move together |
| K4 | `샌 [1, 2] [5, 6, 7]` | `!domain` | DECIDED | D48.6, D45.8 | one key per item |
| K5 | `{x > y}새 [1, 3] [`a, `b]` | `` [`b, `a] `` | DECIDED | D48.6 | |
| K6 | `` 샌 [1, `none] [5, 6] `` | `!type` | DECIDED | D48.5 | |
| K7 | `` st := Table {a: [2, 1, 2, 1], b: [`x, `y, `y, `x], i: [0, 1, 2, 3]} `` | — | FIXTURE | | |
| K8 | `샌 st.b st` | `` Table {a: [2, 1, 1, 2], b: [`x, `x, `y, `y], i: [0, 3, 1, 2]} `` | DECIDED | D94 | stable: equal keys keep their order |
| K9 | `샌 (샌 st.b st).a (샌 st.b st)` | `` Table {a: [1, 1, 2, 2], b: [`x, `y, `x, `y], i: [3, 1, 0, 2]} `` | DECIDED | D94, §9.17.5 | by b, then by a: ordered by a, ties by b, ties by position |
| K10 | `샌 (샌 st.a st).b (샌 st.a st)` | `` Table {a: [1, 2, 1, 2], b: [`x, `x, `y, `y], i: [3, 0, 1, 2]} `` | DECIDED | D94, §9.17.5 | the last sort is the primary key |
| K11 | `ft := Table {a: [1.0, 0.0, 1.0, -0.0], b: [2.0, 1.0, 1.0, 1.0], i: [0, 1, 2, 3]}` | — | FIXTURE | | |
| K12 | `샌 (샌 ft.b ft).a (샌 ft.b ft)` | `Table {a: [0.0, -0.0, 1.0, 1.0], b: [1.0, 1.0, 1.0, 2.0], i: [1, 3, 2, 0]}` | DECIDED | D94, D105 | Float keys compose too: by a, whose zeros tie, then by b, then by position (`float_keys_sort_order`) |

## Z. Found by the core refactor's review

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| Z1 | `` 선 [[], []] `` | `[[], []]` | DERIVED | §5.2 (sorting keeps the shape) |  |
