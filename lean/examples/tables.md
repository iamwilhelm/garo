# Tables

A table is named columns of one length (§2.2), written `Table {name: [..],
…}`. `t.col` is a column (§4.2), `x[i]` picks by position (§6.7), and a
function over a table's rows sees each row as a record (§9.6). Statuses are as
in `reduce-scan.md`; a FIXTURE row binds a name for the rows after it.

## Decisions this table rests on (D63, superseding D55.1 and D55.2)

1. **A table is a matrix with names** (D63): a vowel names the same units on
   both. ㅣ is each cell and ㅓ each column, each column keeping its own type;
   ㅏ is each row, as a record to a function and as an array to a family that
   folds or sorts it, and ㅡ every cell, row-major; those two need one shared
   column type, Int and Float sharing Float as in an array literal. A result
   with the matrix's shape keeps the names, and a reduction down the columns
   gives a record (`덛 t`). So select keeps rows with ㅏ (`{x.amount > 10}나
   t`, `남 2 t`, `낲 t`), 니 on a table is a type error, and F of each row is
   map's 가, leaving 어 unminted.
2. **Columns by position or name** (§2.2.1): `암 j t` is column j, and a
   vector of positions or names projects, in its order; `넘 n t` and `만 n t`
   keep the first n. Keeping columns by their values (`F너 t`, `넢 t`) would
   make the schema depend on the data, and is refused (D64.2).
3. **엄 picks rows** (one position gives a record, a vector of positions a
   table; a position outside gives a row of absent cells, D50.3), and **샌/색
   sort rows** by a key per row (D48.6). Shape's ㅓ forms pad (`먹`), trim
   (`먼`) and tile (`멈`) rows; padding or tiling columns, and merging,
   splitting or transposing a table, are type errors.
4. **`x[i]` picks along the leading axis** (§6.7: `data[샂 data]` = 산 data),
   for arrays and tables alike; indexing by a partition is in `group.md`.
5. **A table literal's columns are arrays of one length**; a scalar column or
   a length mismatch is an error (`type`, `domain`).
6. **A table's value groups are its groups of rows**, `t[p]` (D63.5), each a
   sub-table: an aggregation runs down each column of a group (`덷 t[p]`, one
   row per group), a function returning a record gives the key and its
   fields, and dispatch (`F개 k t`) puts each group's rows back.
7. **Every table result here is checked against its schema rule** (D64,
   D62.4): the runner computes each table or record result's schema a
   second way, from the input schemas and the parameters' values only, and
   compares names, element types, cell shapes and absence; `garo schemas`
   runs every minted cell on tables with absent cells, no rows, shaped cells
   and an enum column. A column the rule calls present must hold no absent
   cell. That made three rules explicit (D74): a gather by position types
   every column `Absent t`, since a position may be past the rows and the row
   count is data (D50.3); a reduction to max, min or mean may be absent, since
   a table may have no rows (D45.3); and a window's column is `Absent t`
   (D52.2).

## T. Rows

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| T0 | `` orders := Table {id: [1, 2, 3], amount: [5.0, 20.0, 12.5], status: [`pending, `shipped, `shipped]} `` | — | FIXTURE | §2.2 | |
| T1 | `orders.amount` | `[5.0, 20.0, 12.5]` | SPEC | §4.2 (`orders.amount`) | a column is an array |
| T2 | `닫 orders.amount` | `37.5` | SPEC | §2.4 ("닫 works on … a table column") | |
| T3 | `` {x.status = `shipped}나 orders `` | `` Table {id: [2, 3], amount: [20.0, 12.5], status: [`shipped, `shipped]} `` | DECIDED | D63.4, §9.6 | rows, with ㅏ |
| T4 | `남 1 orders` | `` Table {id: [1], amount: [5.0], status: [`pending]} `` | DECIDED | D63.4, D47.2 | |
| T5 | `{x.amount × 2}가 orders` | `[10.0, 40.0, 25.0]` | DECIDED | D63.4 | F of each row is map's 가 |
| T6 | `엄 1 orders` | `` Record {id: 2, amount: 20.0, status: `shipped} `` | DECIDED | D55.3 | one row, as a record |
| T7 | `엄 [2, 0] orders` | `` Table {id: [3, 1], amount: [12.5, 5.0], status: [`shipped, `pending]} `` | DECIDED | D55.3 | |
| T8 | `색 orders.amount orders` | `` Table {id: [2, 3, 1], amount: [20.0, 12.5, 5.0], status: [`shipped, `shipped, `pending]} `` | DECIDED | D55.3, D48.6 | sort rows by a column |
| T9 | `orders[샂 orders.amount]` | `` Table {id: [1, 3, 2], amount: [5.0, 12.5, 20.0], status: [`pending, `shipped, `shipped]} `` | SPEC | §6.7 ("indexing by grade = sorting") | |
| T10 | `orders.price` | `!type` | DERIVED | §2.2 | no such column |
| T11 | `Table {a: [1, 2], b: [3]}` | `!domain` | DECIDED | D55.5 | |
| T12 | `Table {a: 1}` | `!type` | DECIDED | D55.5 | a column is an array |
| T13 | `` 낲 Table {a: [1, `none], b: [3, 4]} `` | `Table {a: [1], b: [3]}` | DECIDED | D63.4 | rows with no absent cell |
| T14 | `닫 orders` | `!type` | DECIDED | D63.1 | row sums need one shared column type |
| T15 | `orders[1]` | `` Record {id: 2, amount: 20.0, status: `shipped} `` | DECIDED | D55.3, D55.4 | indexing is 엄: one position, one record |
| T16 | `orders[1].amount` | `20.0` | DECIDED | D55.4 | |
| T17 | `m := Table {a: [[1, 2], [3, 4]], b: [5, 6]}` | — | FIXTURE | | |
| T18 | `m[1]` | `Record {a: [3, 4], b: 6}` | DERIVED | D55.3, D55.4 | a cell is the row's whole item |
| T19 | `엄 1 m` | `Record {a: [3, 4], b: 6}` | DERIVED | D55.3 | |
| T20 | `{닫 x.a}가 m` | `[3, 7]` | DERIVED | D63.1 | a block sees whole cells |
| T21 | `{(닫 x.a) > 4}나 m` | `Table {a: [[3, 4]], b: [6]}` | DERIVED | D63.4 | |
| T23 | `` {x.status = `shipped}니 orders `` | `!type` | DECIDED | D63.4, D47.6 | keeping cells would be ragged |
| T24 | `{x}어 orders` | `!unminted` | DECIDED | D63.4 | F of each row is 가 |
| T25 | `깊 0 ({Record {b: 닥 (만 0 [x.a])}}가 (Table {a: [1.5, 2.5]})).b` | `[0.0, 0.0]` | DECIDED | D81 | a field with no present value keeps its own type |
| T26 | `{1}가 ({Record {b: x.a}}가 (Table {a: []}))` | `1` | DERIVED | D81 | no rows give an empty array, whose one lane G sees: fusion needs a row |

## M. A table is a matrix with names (D63)

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| M0 | `n := Table {a: [1, 2, 3], b: [10, 20, 30]}` | — | FIXTURE | | |
| M1 | `덛 n` | `Record {a: 6, b: 60}` | SPEC | §2.2.1 ("a record of column aggregates (`덛 t`)") | down the columns |
| M2 | `닫 n` | `[11, 22, 33]` | SPEC | §2.2.1 ("an array of row aggregates") | across each row |
| M3 | `듣 n` | `66` | SPEC | §2.2.1 (`듣 t`: one scalar) | every cell |
| M4 | `럳 n` | `Table {a: [1, 3, 6], b: [10, 30, 60]}` | SPEC | §2.2.1 (scan: each column run down) | |
| M5 | `랃 n` | `Table {a: [1, 2, 3], b: [11, 22, 33]}` | SPEC | §2.2.1 (run across each row) | |
| M6 | `헏 2 n` | `` Table {a: [`none, 3, 5], b: [`none, 30, 50]} `` | DERIVED | §2.2.1, D52.2 | a window down each column |
| M7 | `삭 n` | `Table {a: [10, 20, 30], b: [1, 2, 3]}` | SPEC | §2.2.1 (each row's cells sorted) | descending across each row |
| M8 | `긷 10 n` | `Table {a: [11, 12, 13], b: [20, 30, 40]}` | SPEC | §2.2.1 (`기 F t`, each cell: a table) | |
| M9 | `{닫 x}거 n` | `Record {a: 6, b: 60}` | SPEC | §2.2.1 (map ㅓ: a record if F gives a scalar) | |
| M10 | `{x × 2}거 n` | `Table {a: [2, 4, 6], b: [20, 40, 60]}` | SPEC | §2.2.1 (a table if F keeps the length) | |
| M11 | `{x.a + x.b}가 n` | `[11, 22, 33]` | SPEC | §2.2.1 (F of each row's record) | |
| M12 | `갇 1 n` | `Table {a: [2, 3, 4], b: [11, 21, 31]}` | DERIVED | D63.2 | a final takes the row as an array |
| M13 | `닫 (맛 [n.a, n.b])` | `[11, 22, 33]` | SPEC | §2.2.2 (the table's n × 2 matrix) | the same sums, by the matrix |
| M14 | `덛 orders` | `!type` | DERIVED | §5.3 | a Sym column has no sum |
| M15 | `덤 orders` | `Record {id: 3, amount: 3, status: 3}` | DERIVED | D63.2 | counts need no arithmetic |
| M16 | `{닫 x}기 (Table {a: [[1, 2], [3, 4]]})` | `Table {a: [3, 7]}` | SPEC | §2.2.1 (ㅣ: each cell) | a shaped cell is one unit |
| M17 | `긷 [10, 20] (Table {a: [[1, 2], [3, 4]]})` | `Table {a: [[11, 22], [13, 24]]}` | DERIVED | §2.2.1, §5.2 | a cell meets a parameter of its shape |

## C. Columns by position or name (§2.2.1)

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| C1 | `암 1 orders` | `[5.0, 20.0, 12.5]` | SPEC | §2.2.1 (`암 j t`: column j) | |
| C2 | ``암 `amount orders`` | `[5.0, 20.0, 12.5]` | SPEC | §2.2.1 ("by position or by name") | |
| C3 | ``암 [`status, `id] orders`` | `` Table {status: [`pending, `shipped, `shipped], id: [1, 2, 3]} `` | SPEC | §2.2.1 ("a vector of them projects"), §5.7 | in the parameter's order |
| C4 | ``암 [`id, `id] orders`` | `!type` | DECIDED | D57.2, D63 | one name, once |
| C5 | ``암 `price orders`` | `!type` | DERIVED | §2.2 | no such column |
| C6 | `암 5 orders` | `!type` | DECIDED | D63, D76.2 | there is no column 5: the columns are the schema |
| C7 | `넘 1 orders` | `Table {id: [1, 2, 3]}` | SPEC | §2.2.1 (`넘 n t`: the first n columns) | |
| C8 | `만 2 orders` | `Table {id: [1, 2, 3], amount: [5.0, 20.0, 12.5]}` | SPEC | §2.2.1 ("the first p columns (만)") | |
| C9 | `{x}너 orders` | `!type` | SPEC | D64.2 (selecting columns by their values) | |
| C10 | `넢 orders` | `!type` | SPEC | D64.2 | |
| C11 | `음 4 n` | `3` | DERIVED | D63.1 | cell 4, row-major |

## S. Shape on rows (§2.2.1)

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| S1 | `먹 4 n` | `` Table {a: [1, 2, 3, `none], b: [10, 20, 30, `none]} `` | SPEC | §2.2.1 ("padded with absent rows (먹)") | |
| S2 | `먼 2 n` | `Table {a: [1, 2], b: [10, 20]}` | SPEC | §2.2.1 ("the first p (먼)") | |
| S3 | `멈 2 n` | `Table {a: [1, 2, 3, 1, 2, 3], b: [10, 20, 30, 10, 20, 30]}` | SPEC | §2.2.1 ("repeated (멈)") | |
| S4 | `막 3 n` | `!type` | SPEC | §2.2.1 (padding columns would invent names) | |
| S5 | `맘 2 n` | `!type` | SPEC | §2.2.1 | tiling columns, likewise |
| S6 | `맛 n` | `!type` | SPEC | §2.2.1 (transposing is a type error) | |
| S7 | `맏 n` | `!type` | SPEC | §2.2.1 | merging, likewise |
| S8 | `앰 20 n.b n` | `Record {a: 2, b: 20}` | SPEC | §2.2.1 (`앰 q k t`: the row whose key is q) | |
| S9 | `앰 99 n.b n` | `` Record {a: `none, b: `none} `` | DECIDED | D50.4, D64.3 | a key not found: absent |

## G. Groups of rows (D63.5)

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| G0 | `` o := Table {r: [`x, `y, `x], v: [1, 2, 3], w: [10.0, 20.0, 30.0]} `` | — | FIXTURE | | |
| G1 | `o[칮 o.r]` | `` Groups {`x: Table {r: [`x, `x], v: [1, 3], w: [10.0, 30.0]}, `y: Table {r: [`y], v: [2], w: [20.0]}} `` | SPEC | D63.5 ("its groups of rows, each a sub-table") | |
| G2 | ``덷 (암 [`v, `w] o)[칮 o.r]`` | `` Table {key: [`x, `y], v: [4, 2], w: [40.0, 20.0]} `` | DECIDED | D63.5 | a sum per group, down each column |
| G3 | ``댇 o.r (암 [`v, `w] o)`` | `` Table {key: [`x, `y], v: [4, 2], w: [40.0, 20.0]} `` | DERIVED | §6.7 (keyed = grouped of the partition) | |
| G4 | `{Record {total: 닫 x.v, top: 닥 x.w}}게 o[칮 o.r]` | `` Table {key: [`x, `y], total: [4, 2], top: [30.0, 20.0]} `` | SPEC | D63.5, §9.8.2 | several aggregates per group |
| G5 | `댐 o.r o` | `` Table {key: [`x, `y], value: [2, 1]} `` | SPEC | §6.7 (댐 key t = 뎀 (첮 key t)) | rows counted |
| G6 | ``렏 (암 [`v, `w] o)[칮 o.r]`` | `Table {v: [1, 2, 4], w: [10.0, 20.0, 40.0]}` | DERIVED | D56.3, D63.5 | running totals within each group, in the rows' places |
| G7 | `엠 0 o[칮 o.r]` | `` Table {key: [`x, `y], r: [`x, `y], v: [1, 2], w: [10.0, 20.0]} `` | DERIVED | §3.2 ("pick from each group"), D63.5 | each group's first row |
| G8 | `{(닫 x.v) > 3}네 o[칮 o.r]` | `` Groups {`x: Table {r: [`x, `x], v: [1, 3], w: [10.0, 30.0]}} `` | SPEC | §3.2 ("filter groups (SQL HAVING)") | |
| G9 | ``{ `x ⇒ {t ⇒ 길 10 (암 [`v, `w] t)}, _ ⇒ {t ⇒ 암 [`v, `w] t} }개 o.r o`` | `Table {v: [10, 2, 30], w: [100.0, 20.0, 300.0]}` | SPEC | §4.8, D73 | dispatch over a table: each group's rows back |
| G10 | `{닫 y.v}개 [1, 2, 1] o` | `!type` | DECIDED | D73 | a group's rows give back rows |
| G11 | ``{ `true ⇒ {g ⇒ 암 [`v] g}, `false ⇒ {g ⇒ 암 [`w] g} }개 [true, false, true] o`` | `!type` | DECIDED | D23.4, D64 | the arms give one schema |
| G15 | ``{ `x ⇒ {t ⇒ 암 [`v] (길 (1 ÷ (t.v - 3)) t)}, `y ⇒ {t ⇒ 암 [`v] (길 `a t)}, _ ⇒ {t ⇒ 암 [`v] t} }개 o.r o`` | `!domain` | DECIDED | D88 | the first failing group's error (`x, from row 2), not row order's `y `!type` (row 1) |
| G12 | `` 댇 (만 0 [`x]) (Table {a: 만 0 [1], b: 만 0 [1.5]}) `` | `` Table {key: 만 0 [`x], a: 만 0 [1], b: 만 0 [1.5]} `` | DECIDED | D64, D63.5 | no groups: the columns are still the table's |
| G13 | `` 댕 (만 0 [`x]) (만 0 [1]) `` | `` Table {key: 만 0 [`x], value: 만 0 [1.0]} `` | DECIDED | D64, D45.5 | no groups: the mean's type is still Float |
| G14 | `` 댇 (만 0 [1]) (먼 0 [[1, 2]]) `` | `` Table {key: 만 0 [1], value: 만 0 [1]} `` | DECIDED | D64 | a value group collapses to one value, rows or none |
| G15 | `` 댇 [1] [[1, 2]] `` | `Table {key: [1], value: [3]}` | DERIVED | D56.2 | the same schema with a row |
| G16 | `fl := Table {a: [1.5]}` | — | FIXTURE | | |
| G17 | `깊 0 (엄 [9] fl)` | `Table {a: [0.0]}` | DECIDED | D64, §5.3 | a Float column filled with 0 stays Float, present or not |
| G18 | `fl := {x}그 (Table {b: fl.a})` | — | FIXTURE | | rebinding to a schema the checker cannot infer (F's result) |
| G19 | `fl` | `Table {b: [1.5]}` | DERIVED | D64 | the old schema is forgotten, not checked |
| T22 | `{(닫 x.a) = y.c}재 m (Table {c: [7, 3]})` | `Table {a: [[1, 2], [3, 4]], b: [5, 6], c: [3, 7]}` | DERIVED | D57.4 | |

## X. Indexing (§6.7)

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| X0 | `data := [30, 10, 20]` | — | FIXTURE | | |
| X1 | `data[샂 data]` | `[10, 20, 30]` | SPEC | §6.7 ("indexing by grade = sorting") | |
| X2 | `data[닞 ({x > 15}기 data)]` | `[30, 20]` | SPEC | §6.7 ("indexing by where = filtering"), D47.3 | |
| X3 | `data[1]` | `10` | DECIDED | D55.4 | |
| X4 | `data[9]` | `` `none `` | DECIDED | D55.4, D50.3 | |
| X5 | `[[1, 2], [3, 4]][1]` | `[3, 4]` | DECIDED | D55.4 | the leading axis |

## L. Record literals (D69)

`Record {…}` writes one row, each field a value: a scalar, or an array for a shaped cell (D62). A name appears once in a record or a table. Records returned by a function stack into a table's rows (D62.3), when the units lie along one axis and every record has the same fields (D64); one per group gives the key, then the fields (D63.5).

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| L1 | `Record {a: 1, b: [2, 3]}` | `Record {a: 1, b: [2, 3]}` | DECIDED | D69 |  |
| L2 | `(Record {a: 1, b: [2, 3]}).b` | `[2, 3]` | DECIDED | D69 | field access, as on a row |
| L3 | `Record {a: 1, a: 2}` | `!syntax` | DECIDED | D69 | one name, once |
| L4 | `Table {a: [1], a: [2]}` | `!syntax` | DECIDED | D69, D57.2 | no two columns share a name |
| L5 | `{Record {a: x, b: x × 2}}기 [1, 2]` | `Table {a: [1, 2], b: [2, 4]}` | DECIDED | D69, D62.3 | a record per unit stacks into a table's rows |
| L6 | `{Record {lo: 닥 x, hi: 닥 x}}가 [[1, 2], [3, 4]]` | `Table {lo: [2, 4], hi: [2, 4]}` | DECIDED | D69 | one row per lane of a matrix |
| L7 | `{Record {a: x}}기 [[1, 2], [3, 4]]` | `!type` | DECIDED | D69 | a 2 × 2 frame of records is not a table |
| L8 | ``{ `a ⇒ Record {z: 1}, _ ⇒ Record {y: 2} }기 [`a, `b]`` | `!type` | DECIDED | D64 | the results share one schema |
| L9 | ``{Record {total: 닫 x, n: 담 x}}게 [10, 20, 30][칮 [`a, `b, `a]]`` | `` Table {key: [`a, `b], total: [40, 20], n: [2, 1]} `` | SPEC | D63.5 (several aggregates per group are one grouped map) | SQL's SELECT k, SUM(a), COUNT(*) |
| L10 | ``{Record {key: 닫 x}}게 [10, 20, 30][칮 [`a, `b, `a]]`` | `!type` | DECIDED | D57.2, D63.5 | the key column takes the name key |

## P. Wide and long (D65)

`맴 (r, c, v) t` pivots, `F매` pivots folding a pair's values, `맷` unpivots
(§2.2.3). The column key is an Enum or a Bool, so its declared values name
the columns before any row is read (D64).

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| P0 | ``enum Q = `q1 \| `q2 \| `q3`` | — | FIXTURE | | |
| P1 | `` sales := Table {region: [`east, `west, `east, `west], quarter: Q기 [0, 0, 1, 2], amount: [10, 20, 30, 40]} `` | — | FIXTURE | | |
| P2 | ``맴 [`region, `quarter, `amount] sales`` | `` Table {region: [`east, `west], q1: [10, 20], q2: [30, `none], q3: [`none, 40]} `` | SPEC | §2.2.3, D65.1 | one column per declared quarter; absent where no pair |
| P3 | `` 맴 [`region, `quarter, `amount] (Table {region: [`east, `east], quarter: Q기 [0, 0], amount: [1, 2]}) `` | `!domain` | SPEC | D65.1 (맴 is strict) | two values for one pair |
| P4 | `` +매 [`region, `quarter, `amount] (Table {region: [`east, `east], quarter: Q기 [0, 0], amount: [1, 2]}) `` | `` Table {region: [`east], q1: [3], q2: [`none], q3: [`none]} `` | SPEC | D65.1 (`F매` folds a pair's values) | |
| P5 | ``맴 [`quarter, `region, `amount] sales`` | `!type` | SPEC | D64.2 (pivoting over a key that is not an Enum or a Bool) | region is a Sym |
| P6 | `` 암 1 (맴 [`k, `flag, `v] (Table {k: [`a, `b], flag: [true, false], v: [1, 2]})) `` | `` [`none, 2] `` | DECIDED | D65.1, D67 | Bool's columns, false first |
| P7 | `` 암 `true (맴 [`k, `flag, `v] (Table {k: [`a, `b], flag: [true, false], v: [1, 2]})) `` | `` [1, `none] `` | DECIDED | D65.1, D67 | then true |
| P14 | ``맴 [`region, `quarter] sales`` | `!type` | SPEC | D65.3 (three names in one parameter) | |
| P8 | `` 맷 [`region, `q, `amount] (Table {region: [`east, `west], q1: [1, 2], q2: [3, 4]}) `` | `` Table {region: [`east, `east, `west, `west], q: [`q1, `q2, `q1, `q2], amount: [1, 3, 2, 4]} `` | SPEC | §2.2.3, D65.2 (row-major, names as Syms) | |
| P9 | `` 맷 [`region, `q, `amount] (Table {region: [`east], a: [1], b: [`x]}) `` | `!type` | SPEC | D65.2 (the other columns share a type) | |
| P10 | ``맷 [`i, `j, `value] [[1, 2], [3, 4]]`` | `Table {i: [0, 0, 1, 1], j: [0, 1, 0, 1], value: [1, 2, 3, 4]}` | SPEC | §2.2.3 (an array's long form) | |
| P11 | ``맷 [`i, `value] [[1]]`` | `!type` | SPEC | D65.2 (rank k takes k + 1 names) | |
| P12 | `` 맷 [`r, `q1, `v] (Table {r: [1], q1: [2]}) `` | `!type` | DECIDED | D57.2, D65.2 | the new names must be new |
| P13 | ``맴 [`a, `b, `c] [1, 2]`` | `!type` | DERIVED | D65.1 | a pivot takes a table |
| P15 | `` 맷 [`r, `kind, `v] (Table {r: [[1, 2], [3, 4]], a: [10, 20]}) `` | `` Table {r: [[1, 2], [3, 4]], kind: [`a, `a], v: [10, 20]} `` | DERIVED | §2.2.3 ("the row key column stays") | a shaped key stays whole |
| P16 | `` 맴 [`r, `e, `v] (Table {r: [[1, 2]], e: [true], v: [1]}) `` | `!type` | DECIDED | D65.1 | one value per row from each column |
| P17 | `` long := Table {region: [`east, `east, `east, `west, `west, `west], quarter: Q기 [0, 1, 2, 0, 1, 2], amount: [1, 2, 3, 4, 5, 6]} `` | — | FIXTURE | | every (region, quarter) pair once, key-major |
| P18 | ``맴 [`region, `quarter, `amount] long`` | `` Table {region: [`east, `west], q1: [1, 4], q2: [2, 5], q3: [3, 6]} `` | DECIDED | D95 | |
| P19 | ``맷 [`region, `quarter, `amount] (맴 [`region, `quarter, `amount] long)`` | `` Table {region: [`east, `east, `east, `west, `west, `west], quarter: [`q1, `q2, `q3, `q1, `q2, `q3], amount: [1, 2, 3, 4, 5, 6]} `` | DECIDED | D95 | long again, the quarters as Syms |
| P20 | ``맴 [`region, `quarter, `amount] (맷 [`region, `quarter, `amount] (맴 [`region, `quarter, `amount] long))`` | `!type` | DECIDED | D95, #75 | a Sym column key: pivot cannot undo unpivot |
| P21 | `` 맷 [`k, `flag, `v] (맴 [`k, `flag, `v] (Table {k: [`a, `a, `b, `b], flag: [false, true, false, true], v: [1, 2, 3, 4]})) `` | `` Table {k: [`a, `a, `b, `b], flag: [`false, `true, `false, `true], v: [1, 2, 3, 4]} `` | DECIDED | D95 | a Bool key comes back as Syms |
| P22 | ``맷 [`region, `quarter, `amount] (맴 [`region, `quarter, `amount] sales)`` | `` Table {region: [`east, `east, `east, `west, `west, `west], quarter: [`q1, `q2, `q3, `q1, `q2, `q3], amount: [10, 30, `none, 20, `none, 40]} `` | DERIVED | D65, D95 | completed and key-major; no theorem covers this case |
| P23 | `` u := 맷 [`region, `quarter, `amount] (맴 [`region, `quarter, `amount] long) `` | — | FIXTURE | | |
| P24 | `` 맴 [`region, `quarter, `amount] (Table {region: u.region, quarter: { `q1 ⇒ Q 0, `q2 ⇒ Q 1, `q3 ⇒ Q 2, other ⇒ `none }기 u.quarter, amount: u.amount}) `` | `` Table {region: [`east, `west], q1: [1, 4], q2: [2, 5], q3: [3, 6]} `` | DERIVED | D23, D95, #75 | the names read back as the enum by hand |
| P25 | ``enum QN = `quarter \| `q2`` | — | FIXTURE | | a value named like the column key |
| P26 | `` 맷 [`region, `quarter, `amount] (맴 [`region, `quarter, `amount] (Table {region: [`east, `east], quarter: QN기 [0, 1], amount: [1, 2]})) `` | `!type` | DECIDED | D57.2, D95 | the wide table has a column quarter, so unpivot cannot make one |
