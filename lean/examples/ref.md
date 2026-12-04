# Ref (ㅇ)

Ref reaches in and picks (§3.1). 엄 n x picks position n along the leading
axis (a vector's nth element, a matrix's nth row), 암 n along the trailing axis
(each row's nth element: a column), 음 n from the flat run, and 앰 q k d looks q
up among the keys k and returns the matching item of d. Statuses are as in
`reduce-scan.md`.

## Decisions this table rests on (D50)

1. **Picking position n along an axis takes the nth element of every lane
   along that axis**, as a reduce collapses every lane (Axis.lean). So 엄 n m
   is row n (each column's nth element), 암 n m is column n, and ref agrees with
   reduce and map about what each vowel means. Positions start at 0 (§3.1:
   `튿 10` = [0..9]).
2. **A vector of positions gathers**: `엄 [2, 0] x` is [x₂, x₀], and the
   positions' shape takes the axis's place (D46.2's assembly rule). So
   `엄 (샂 x) x` is 산 x, checked as a law, and D47's "drop" composes:
   `엄 (닉 1 (긎 x)) x` drops the first two.
3. **A position outside the array gives absence**, not an error: a lookup that
   finds nothing is an expected failure, and D38 §1 makes expected failures
   absence (lookups return Option). Negative positions do not count from the
   end; they are outside too (principle 17).
4. **앰 q k d looks q up among the keys k** (§3.2 "lookup by key ✓"): the item of
   d at the position where k equals q, absent if no key matches. Keys must be
   unique; a repeated key makes a lookup ambiguous, a `domain` error. q may be
   a vector of queries.
5. **임 (ㅣ) is unminted**: an element is not a lane, so it has nothing to pick
   from, and "index per element" is what a vector of positions already does
   (principle 16). The bare form, projection by a function, is field access
   on tables and arrives with them. The finals other than ㅁ are §3.3's "—"
   (ㄱ and ㄴ deleted by D15).

## L. The lattice

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| L1 | `임 0 [1, 2]` | `!unminted` | DECIDED | D50.5 | |
| L2 | `억 [1, 2]` | `!unminted` | SPEC | §3.3, D15 | deleted: duplicated 닥/닺 |
| L3 | `옴 0 [1] [2]` | `!illegal` | SPEC | §3.2 ref ㅗ "—" | |
| L4 | `{x}어 [1, 2]` | `!unminted` | DECIDED | D63.4 | F of each row is map's 가 |
| L5 | `엠 0 [1]` | `!type` | DECIDED | D56 | picking per group takes value groups |

## P. Picking by position

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| P1 | `엄 1 [10, 20, 30]` | `20` | SPEC | §3.3 ("pick by index / nth") | positions start at 0 |
| P2 | `엄 0 [[1, 2], [3, 4]]` | `[1, 2]` | DECIDED | D50.1 | the first row |
| P3 | `암 1 [[1, 2], [3, 4]]` | `[2, 4]` | DECIDED | D50.1 | each row's second element: a column |
| P4 | `음 3 [[1, 2], [3, 4]]` | `4` | DECIDED | D50.1 | the flat run |
| P5 | `엄 5 [10, 20]` | `` `none `` | DECIDED | D50.3 | outside: absent |
| P6 | `엄 -1 [10, 20]` | `` `none `` | DECIDED | D50.3 | no counting from the end |
| P7 | `엄 [2, 0] [10, 20, 30]` | `[30, 10]` | DECIDED | D50.2 | gather |
| P8 | `엄 [1, 0] [[1, 2], [3, 4]]` | `[[3, 4], [1, 2]]` | DECIDED | D50.2 | rows reordered |
| P9 | `암 [1, 1] [[1, 2], [3, 4]]` | `[[2, 2], [4, 4]]` | DECIDED | D50.2 | |
| P10 | `엄 [[0, 1], [1, 0]] [10, 20]` | `[[10, 20], [20, 10]]` | DECIDED | D50.2 | the positions' shape takes the axis's place |
| P11 | `엄 (샂 [30, 10, 20]) [30, 10, 20]` | `[10, 20, 30]` | DECIDED | D50.2 | the grade sorts |
| P12 | `엄 (닉 1 (긎 [7, 8, 9, 10])) [7, 8, 9, 10]` | `[9, 10]` | DECIDED | D50.2 | drop the first two |
| P13 | `엄 0 (샂 (깃 [3, 9, 4]))` | `1` | DECIDED | D45.7, D50.2 | arg-max: the first entry of a descending grade |
| P14 | `엄 1.5 [10, 20]` | `!type` | DERIVED | §3.3 | a position is a whole number |
| P15 | `엄 0 5` | `!type` | DERIVED | §5.2 | a scalar has no axis |
| P16 | `` 엄 [0, `none] [10, 20] `` | `` [10, `none] `` | DERIVED | §17.5 | an absent position picks nothing |

## K. Lookup by key (ㅐ)

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| K1 | `` 앰 `b [`a, `b] [10, 20] `` | `20` | DECIDED | D50.4 | |
| K2 | `` 앰 `z [`a, `b] [10, 20] `` | `` `none `` | DECIDED | D50.4, D38 | not found: absent |
| K3 | `` 앰 [`b, `a, `z] [`a, `b] [10, 20] `` | `` [20, 10, `none] `` | DECIDED | D50.4 | several queries |
| K4 | `` 앰 `a [`a, `a] [10, 20] `` | `!domain` | DECIDED | D50.4 | which `a? |
| K5 | `` 앰 `b [`a, `b] [[1, 2], [3, 4]] `` | `[3, 4]` | DECIDED | D50.4 | the matching row |
| K6 | `` 앰 `a [`a] [10, 20] `` | `!domain` | DECIDED | D50.4, D45.8 | one key per item |
