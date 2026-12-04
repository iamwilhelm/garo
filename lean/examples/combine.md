# Combine (ㅈ)

Combine puts two tables together (§3.1, §9.4). The vowel names the structure
(§9.4.3: ㅐ equi-join, ㅗ cross join, ㅣ zip, ㅡ concatenate) and the final the
policy for what has no partner (§9.4.5, D21). Statuses are as in
`reduce-scan.md`.

## Decisions this table rests on (D57)

1. **A join names its key: `잼 `cust A B`.** §9.4.2 requires the key to be
   explicit (no implicit name matching), and the sentence layer gives it with
   로. In the expression layer it is the value parameter, a symbol naming a
   column both tables have (SQL's USING), so §3.3's infix `A 잼 B`, which has
   no slot for a key, is not an expression-layer form.
2. **A join keeps both sides' columns and the key once** (§9.4.4), in the
   order key, A's columns, B's columns. The same name on both sides is a type
   error; renaming silently would hide which side a column came from.
3. **Rows are left-major** (D35): each A row in order, with its matches in B's
   order; a right or full join appends B's unmatched rows. A side without a
   partner is absent-tagged (§9.4.5). An absent key is a type error, as in
   grouping (D56.1).
4. **The finals are the unmatched-row policies** (D21): 잼 inner, 잰 left, 잭
   right, 쟁 full outer, 잿 anti (A's rows with no match, A's columns), 쟂 index
   pairs (a table {left, right} of matched row positions). The bare form `F재
   A B` keeps the pairs of rows for which F is true.
5. **The other structures reuse the policy finals where a policy means
   something.** Cross join has no unmatched rows, so only 좀 (every pair) is
   minted. Zip by position has them when the row counts differ: 짐 requires
   equal counts, 진 keeps A's rows, 직 keeps B's, 징 keeps both (absent-padded).
   Concatenation (UNION ALL) can disagree on columns: 즘 requires the same
   columns (and concatenates arrays), 증 takes the union of columns.

## F. Fixtures

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| F1 | `` orders := Table {id: [1, 2, 3], cust: [`a, `b, `z], amount: [5, 20, 7]} `` | — | FIXTURE | | |
| F2 | `` customers := Table {cust: [`a, `b, `c], region: [`east, `west, `east]} `` | — | FIXTURE | | |
| F3 | `p := Table {a: [1, 5]}` | — | FIXTURE | | |
| F4 | `q := Table {b: [3, 4]}` | — | FIXTURE | | |

## J. Joins on a key (ㅐ)

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| J1 | `` 잼 `cust orders customers `` | `` Table {cust: [`a, `b], id: [1, 2], amount: [5, 20], region: [`east, `west]} `` | SPEC | §9.4.5 ("inner: exactly the matched rows"), D57.2 | |
| J2 | `` 잰 `cust orders customers `` | `` Table {cust: [`a, `b, `z], id: [1, 2, 3], amount: [5, 20, 7], region: [`east, `west, `none]} `` | SPEC | §9.4.5 ("left: all orders kept"), D21 | the missing side is absent |
| J3 | `` 잭 `cust orders customers `` | `` Table {cust: [`a, `b, `c], id: [1, 2, `none], amount: [5, 20, `none], region: [`east, `west, `east]} `` | SPEC | §9.4.5 ("right: all customers kept") | B's unmatched rows come last |
| J4 | `` 쟁 `cust orders customers `` | `` Table {cust: [`a, `b, `z, `c], id: [1, 2, 3, `none], amount: [5, 20, 7, `none], region: [`east, `west, `none, `east]} `` | SPEC | §9.4.5 ("full outer: both sides kept"), D57.3 | |
| J5 | `` 잿 `cust orders customers `` | `` Table {id: [3], cust: [`z], amount: [7]} `` | SPEC | §9.4.5 ("anti-join: orders with NO match") | A's columns only |
| J6 | `` 쟂 `cust orders customers `` | `Table {left: [0, 1], right: [0, 1]}` | SPEC | §9.4.5 ("index pairs: matching (row,row) positions") | |
| J7 | `{x.a < y.b}재 p q` | `Table {a: [1, 1], b: [3, 4]}` | SPEC | §9.4.5 ("theta-join: arbitrary match predicate") | |
| J8 | `{x.cust = y.cust}재 orders customers` | `!type` | DECIDED | D57.2 | both sides have a cust column |
| J9 | `` 잼 `nope orders customers `` | `!type` | DERIVED | §9.4.2 | no such key column |
| J10 | `잼 1 orders customers` | `!type` | DECIDED | D57.1 | the key is named by a symbol |
| J11 | `orders 잼 customers` | `!syntax` | DECIDED | D57.1 | the infix form has no slot for the key |
| J12 | `` 잼 `cust (Table {cust: [`a, `none]}) customers `` | `!type` | DECIDED | D57.3 | discharge an absent key first |
| J13 | `` 잼 `cust (Table {cust: [`a, `a]}) (Table {cust: [`a], n: [7]}) `` | `` Table {cust: [`a, `a], n: [7, 7]} `` | DERIVED | §9.4.5 | each A row meets its matches |
| J14 | `` buyers := Table {buyer: [`a, `z, `b], spent: [3, 4, 5]} `` | — | FIXTURE | | |
| J15 | `` 잼 [`buyer, `cust] buyers customers `` | `` Table {buyer: [`a, `b], spent: [3, 5], region: [`east, `west]} `` | DECIDED | D66 | a key per side; the result keeps A's name |
| J16 | `` 잰 [`buyer, `cust] buyers customers `` | `` Table {buyer: [`a, `z, `b], spent: [3, 4, 5], region: [`east, `none, `west]} `` | DECIDED | D66, D21 | |
| J17 | `` 잭 [`buyer, `cust] buyers customers `` | `` Table {buyer: [`a, `b, `c], spent: [3, 5, `none], region: [`east, `west, `east]} `` | DECIDED | D66 | B's unmatched key lands in A's key column |
| J18 | `` 잼 [`cust, `cust] orders customers `` | `` Table {cust: [`a, `b], id: [1, 2], amount: [5, 20], region: [`east, `west]} `` | DECIDED | D66 | a pair of one name is that name (J1) |
| J19 | `` 잼 [`buyer, `nope] buyers customers `` | `!type` | DERIVED | §9.4.2 | B has no such key column |
| J20 | `` 잼 [`a, `b, `c] orders customers `` | `!type` | DECIDED | D66 | one symbol or a pair |
| J22 | `` 잼 `k (Table {k: [2, 1], a: [10, 11]}) (Table {k: [[1, 2]], b: [20]}) `` | `!type` | DECIDED | D79 | a key is one value per row |
| J21 | `` 잼 [`buyer, `cust] buyers (Table {cust: [`a], buyer: [1]}) `` | `!type` | DECIDED | D66, D57.2 | B's other column has A's key name |
| J23 | `` 잼 `k (잼 `k (Table {k: [9007199254740992.0], a: [1]}) (Table {k: [9007199254740993], b: [2]})) (Table {k: [9007199254740992], c: [3]}) `` | `Table {k: 만 0 [1.0], a: 만 0 [1], b: 만 0 [1], c: 만 0 [1]}` | DECIDED | D90 | an Int and a Float key compare exactly |
| J24 | `` 잼 `k (Table {k: [9007199254740992.0], a: [1]}) (잼 `k (Table {k: [9007199254740993], b: [2]}) (Table {k: [9007199254740992], c: [3]})) `` | `Table {k: 만 0 [1.0], a: 만 0 [1], b: 만 0 [1], c: 만 0 [1]}` | DECIDED | D90 | the same rows as J23: inner join is associative across Int and Float keys |
| J25 | `` 잼 `k (Table {k: [1.0], a: [1]}) (Table {k: [1], b: [2]}) `` | `Table {k: [1.0], a: [1], b: [2]}` | DECIDED | D90 | 1 = 1.0 still |
| J26 | `` 잼 `buyer buyers (Table {buyer: customers.cust, region: customers.region}) `` | `` Table {buyer: [`a, `b], spent: [3, 5], region: [`east, `west]} `` | DECIDED | D96 | J15 with B's key renamed: a pair of names is a rename |
| J37 | `` 잭 [`cust, `buyer] customers buyers `` | `` Table {cust: [`a, `b, `z], region: [`east, `west, `none], spent: [3, 5, 4]} `` | DECIDED | D66, D96 | J16's rows, the key under this side's A name |
| J38 | `` 잼 `k (Table {k: [-0.0], a: [1]}) (Table {k: [0.0], b: [2]}) `` | `Table {k: [-0.0], a: [1], b: [2]}` | DECIDED | D107 | the joined key is the left table's: of two equal values Garo keeps the first |
| J39 | `` 잼 `k (Table {k: [0.0], b: [2]}) (Table {k: [-0.0], a: [1]}) `` | `Table {k: [0.0], b: [2], a: [1]}` | DECIDED | D107 | swapped, the other zero: the join is symmetric up to which zero a key holds |
| J27 | `` ord4 := Table {id: [1, 2, 3, 4], cust: [`a, `b, `z, `y], amount: [5, 20, 7, 9]} `` | — | FIXTURE | | |
| J28 | `` 잿 `cust (잿 `cust ord4 customers) (Table {cust: [`y]}) `` | `` Table {id: [3], cust: [`z], amount: [7]} `` | DECIDED | D96 | two anti joins |
| J29 | `` 잿 `cust ord4 (즘 customers (Table {cust: [`y], region: [`north]})) `` | `` Table {id: [3], cust: [`z], amount: [7]} `` | DECIDED | D96 | are one, against both tables' keys |
| J30 | `` 잿 `cust orders orders `` | `` Table {id: 만 0 [1], cust: 만 0 [`a], amount: 만 0 [1]} `` | DECIDED | D96 | A 잿 A is empty |
| J31 | `` 잿 `cust ord4 (잿 `cust ord4 customers) `` | `` Table {id: [1, 2], cust: [`a, `b], amount: [5, 20]} `` | DECIDED | D96 | the semi join: A's rows with a match |
| J35 | `` 잿 [`buyer, `cust] buyers customers `` | `` Table {buyer: [`z], spent: [4]} `` | DECIDED | D66, D96 | |
| J36 | `` 쟂 [`buyer, `cust] buyers customers `` | `Table {left: [0, 2], right: [0, 1]}` | DECIDED | D66, D96 | the inner join's pairs (J15) |
| J32 | `` {x.cust = y.c}재 orders (Table {c: customers.cust, region: customers.region}) `` | `` Table {id: [1, 2], cust: [`a, `b], amount: [5, 20], c: [`a, `b], region: [`east, `west]} `` | DECIDED | D96 | J1's pairs of rows, both keys kept |
| J33 | `{true}재 p q` | `Table {a: [1, 1, 5, 5], b: [3, 4, 3, 4]}` | DECIDED | D96 | the cross join's pairs, 좀 p q |

## S. Cross join, zip, concatenation (ㅗ ㅣ ㅡ)

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| S1 | `좀 p q` | `Table {a: [1, 1, 5, 5], b: [3, 4, 3, 4]}` | DECIDED | D57.5 | every pair (§9.4.3's cross join) |
| S2 | `짐 p q` | `Table {a: [1, 5], b: [3, 4]}` | DECIDED | D57.5 | positional alignment (§9.4.3's zip) |
| S3 | `짐 p (Table {b: [1]})` | `!domain` | DECIDED | D57.5 | unequal row counts |
| S4 | `진 p (Table {b: [9]})` | `` Table {a: [1, 5], b: [9, `none]} `` | DECIDED | D57.5 | keep A's rows |
| S5 | `직 p (Table {b: [9]})` | `Table {a: [1], b: [9]}` | DECIDED | D57.5 | keep B's rows |
| S6 | `징 (Table {a: [1]}) q` | `` Table {a: [1, `none], b: [3, 4]} `` | DECIDED | D57.5 | keep both |
| S7 | `즘 p (Table {a: [9]})` | `Table {a: [1, 5, 9]}` | DECIDED | D57.5 | UNION ALL (§9.4.3's concatenate) |
| S8 | `즘 p q` | `!type` | DECIDED | D57.5 | different columns |
| S9 | `증 p q` | `` Table {a: [1, 5, `none, `none], b: [`none, `none, 3, 4]} `` | DECIDED | D57.5 | the union of columns |
| S10 | `즘 [1, 2] [3.5]` | `[1.0, 2.0, 3.5]` | DECIDED | D57.5, §5.3 | arrays concatenate too |
| S11 | `즘 [1, 2] [[3]]` | `!type` | DECIDED | D57.5, D76.2 | items of different ranks: a rank is a type |
| S11b | `즘 [[1, 2]] [[3]]` | `!domain` | DECIDED | D57.5 | items of one rank and different lengths |
| S12 | `즘 (즘 [1, 2] [3]) [4, 5]` | `[1, 2, 3, 4, 5]` | DECIDED | D97 | 즘 is associative |
| S13 | `즘 [1, 2] (즘 [3] [4, 5])` | `[1, 2, 3, 4, 5]` | DECIDED | D97 | the same either way |
| S14 | `즘 [[1, 2]] (먼 0 [[3, 4]])` | `[[1, 2]]` | DECIDED | D97 | the empty array of one item shape is the identity |
| S15 | `즘 (먼 0 [[3, 4]]) [[1, 2]]` | `[[1, 2]]` | DECIDED | D97 | on either side |
| S16 | `즘 [[1, 2]] []` | `!type` | DECIDED | D76.2, D97 | a bare [] is not one for a matrix: its rank differs |
| S17 | `즘 p (먼 0 (Table {a: [9]}))` | `Table {a: [1, 5]}` | DECIDED | D97 | a table with p's columns and no rows is the identity |
| S18 | `` 즘 (Table {a: [1], b: [`x]}) (Table {b: [`y], a: [2]}) `` | `!type` | DECIDED | D57.5, D97 | the same columns in the same order |
| S19 | `좀 (좀 p q) (Table {c: [7]})` | `Table {a: [1, 1, 5, 5], b: [3, 4, 3, 4], c: [7, 7, 7, 7]}` | DECIDED | D97 | 좀 is associative |
| S20 | `좀 p (좀 q (Table {c: [7]}))` | `Table {a: [1, 1, 5, 5], b: [3, 4, 3, 4], c: [7, 7, 7, 7]}` | DECIDED | D97 | the same rows in the same order |
| S21 | `좀 p (Table {})` | `Table {a: 만 0 [1]}` | DECIDED | D97 | no identity: a table with no columns has no rows |
| S22 | `짐 (짐 p q) (Table {c: [7, 8]})` | `Table {a: [1, 5], b: [3, 4], c: [7, 8]}` | DECIDED | D97 | 짐 is associative |
| S23 | `짐 p (짐 q (Table {c: [7, 8]}))` | `Table {a: [1, 5], b: [3, 4], c: [7, 8]}` | DECIDED | D97 | |
| S24 | `` 잼 `cust customers orders `` | `` Table {cust: [`a, `b], region: [`east, `west], id: [1, 2], amount: [5, 20]} `` | DECIDED | D97 | J1's rows, the columns in this side's order: 잼 is symmetric |

## X. New rows (§6.10, D98)

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| X1 | `{x × 2}기 (즘 [1, 2] [3])` | `[2, 4, 6]` | DECIDED | D98 | a map of a concatenation |
| X2 | `즘 ({x × 2}기 [1, 2]) ({x × 2}기 [3])` | `[2, 4, 6]` | DECIDED | D98 | is the concatenation of the maps |
| X3 | `{x > 1}니 (즘 [1, 2] [3])` | `[2, 3]` | DECIDED | D98 | a filter of a concatenation |
| X4 | `즘 ({x > 1}니 [1, 2]) ({x > 1}니 [3])` | `[2, 3]` | DECIDED | D98 | is the concatenation of the filters |
| X5 | `` 잼 `cust (즘 orders (Table {id: [4], cust: [`b], amount: [9]})) customers `` | `` Table {cust: [`a, `b, `b], id: [1, 2, 4], amount: [5, 20, 9], region: [`east, `west, `west]} `` | DECIDED | D98 | new rows of A |
| X6 | `` 즘 (잼 `cust orders customers) (잼 `cust (Table {id: [4], cust: [`b], amount: [9]}) customers) `` | `` Table {cust: [`a, `b, `b], id: [1, 2, 4], amount: [5, 20, 9], region: [`east, `west, `west]} `` | DECIDED | D98 | the old join, then the new rows' join |
| X7 | `` 잼 `cust orders (즘 customers (Table {cust: [`a], region: [`north]})) `` | `` Table {cust: [`a, `a, `b], id: [1, 1, 2], amount: [5, 5, 20], region: [`east, `north, `west]} `` | DECIDED | D98 | new rows of B land beside their A row |
| X8 | `` 즘 (잼 `cust orders customers) (잼 `cust orders (Table {cust: [`a], region: [`north]})) `` | `` Table {cust: [`a, `b, `a], id: [1, 2, 1], amount: [5, 20, 5], region: [`east, `west, `north]} `` | DECIDED | D98 | X7's rows, in another order |
| X9 | `{x = 9007199254740993}니 (즘 [9007199254740993] [0.0])` | `만 0 [1.0]` | DECIDED | D98 | 즘 converts the Int part to Floats, which rounds it |
| X10 | `즘 ({x = 9007199254740993}니 [9007199254740993]) ({x = 9007199254740993}니 [0.0])` | `[9007199254740992.0]` | DECIDED | D98, D108 | so parts of two types break the filter's delta: the Float part is empty but still Float (D108), and the Int part rounds to join it |

## L. The lattice

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| L1 | `줃 p q` | `!illegal` | SPEC | §3.2, D21 (combine + ㅜ deprecated) | |
| L2 | `` 잗 `a p q `` | `!unminted` | SPEC | §3.3 combine table, ㄷ "empty until earned" | |
| L3 | `족 p q` | `!unminted` | DECIDED | D57.5 | a cross join has no unmatched rows |
| L4 | `{x}조 p q` | `!unminted` | DECIDED | D57.5 | a filtered cross join is 재 |

## U. Set operations on distinct rows (ㅡ, D59)

`즏` is union, `즌` intersection and `즛` difference (SQL's UNION, INTERSECT,
EXCEPT, §9.12), on distinct rows in first-appearance order; the two sides
must have the same columns, as for 즘. §9.12's 즑 uses ㄺ, which is not a
quality final, so except takes ㅅ, the complement final of the anti-join 잿.

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| U1 | `즏 [1, 2, 2] [2, 3]` | `[1, 2, 3]` | SPEC | §9.12 ("concatenate, then deduplicate") | |
| U2 | `즌 [3, 1, 2, 1] [1, 3]` | `[3, 1]` | SPEC | §9.12 ("rows present in both"), D59 | A's order |
| U3 | `즛 [3, 1, 2, 1] [1]` | `[3, 2]` | DECIDED | D59 | except: §9.12's 즑, spelled with ㅅ |
| U4 | `즌 (Table {a: [1, 2], b: [3, 4]}) (Table {a: [2], b: [4]})` | `Table {a: [2], b: [4]}` | SPEC | §9.12 | whole rows compare |
| U5 | `즏 p q` | `!type` | DECIDED | D59, D57.5 | different columns |
| U6 | `` 즏 [1, `none] [1] `` | `!type` | DECIDED | D59 | discharge absence first |
| U7 | `즑 [1] [2]` | `!illegal` | DECIDED | D59 | ㄺ is not a quality final |
| U8 | `즏 (Table {a: [[1, 2], [1, 3]]}) (Table {a: [[1, 2], [1, 3]]})` | `Table {a: [[1, 2], [1, 3]]}` | DERIVED | D59 | a row's cell is its whole item |
| U9 | `즌 [9007199254740993] [9007199254740992.0]` | `만 0 [1.0]` | DECIDED | D90 | rows compare as each side holds them, exactly |
| U10 | `즛 [9007199254740993] [9007199254740992.0]` | `[9007199254740992.0]` | DECIDED | D90 | A's row survives, given as a Float |
| U11 | `즏 [9007199254740993] [9007199254740992.0]` | `[9007199254740992.0, 9007199254740992.0]` | DECIDED | D90 | two different rows, which print alike once the Int is a Float |
| U12 | `즌 [1, 2] [2.0, 3.0]` | `[2.0]` | DECIDED | D90 | below 2⁵³ nothing changes |
| U13 | `즏 [1, 2, 1] [1, 2, 1]` | `[1, 2]` | DECIDED | D93 | A ∪ A is A's distinct rows |
| U14 | `즌 [1, 2, 1] [1, 2, 1]` | `[1, 2]` | DECIDED | D93 | so is A ∩ A |
| U15 | `즛 [1, 2, 1] [1, 2, 1]` | `[]` | DECIDED | D93 | A ∖ A is empty |
| U16 | `즏 [3, 1, 3] [2, 1]` | `[3, 1, 2]` | DECIDED | D93 | first appearances, in order |
| U17 | `즌 [3, 1, 3, 2] [2, 3]` | `[3, 2]` | DECIDED | D93 | A's first appearances that B has, in A's order |
| U18 | `즛 [3, 1, 3, 2] [2]` | `[3, 1]` | DECIDED | D93 | A's first appearances that B lacks |
| U19 | `즏 [0.0] [-0.0]` | `[0.0]` | DECIDED | D90, D105 | the two zeros are `=`, so the union keeps the first: equal rows can differ in bits (`float_union_covers`) |
