# Group (ㅊ), and the keyed (ㅐ) and grouped (ㅔ) vowels

Group splits rows into a partition, the row positions of each group (§3.1,
§5.7). `col[p]` turns a partition into value groups (§6.7), which the grouped
(ㅔ) forms of the other families consume; the keyed (ㅐ) forms take the key
and the data in hand and are the fused shorthand (§6.7: keyed_f key data =
grouped_f (data[첮 key data])). Statuses are as in `reduce-scan.md`.

## Decisions this table rests on (D56)

1. **Partitions keep first-appearance order** (D35, #44), and an absent key is
   a type error: discharge it before grouping (D42 rejected SQL's null group).
   The numbered modes (첟 sessions, 첨 chunks, 첫 runs, 청 bins) key their groups
   0, 1, …; chunks and bins keep all n groups, empty ones too, since their key
   set comes from n (D24's rule for typed key sets).
2. **One value per group comes back as a table {key, value}**: grouped and
   keyed aggregation, `F게`, 엠. This states the output schema (principle
   15) and resolves #43 (keyed output had no column names).
3. **One value per row comes back aligned to the rows**: running totals (렏,
   랟), windows (헫, 핻) and sorts (섹, 센) within each group, and dispatch,
   `F개 key data` (D73, amending D56.2's listing of `F개` with item 2): F gets
   each (key, group), the operand `Key → Group → r` (§3.2), and each group's
   result goes back in its rows' places (§4.8, §6.11). A result of another
   length is a domain error; a group with no rows never runs F.
4. **A partition holds positions only**; aggregating needs values, so
   `덷 p` is a type error and `덷 col[p]` is the sum per group. Counting needs no
   values: `뎀 p` counts each group (§6.7: 댐 key t = 뎀 (첮 key t)).
5. **`F네 g` keeps groups (HAVING); `F내 k d` keeps the rows whose key passes F
   (WHERE on the key).**
6. **The keyed merges 백 / 밴 / 뱀 align two tables {key, value}** (D22): the
   union of keys (a key one side lacks pairs with absence), the shared keys,
   or strictly equal key sets; keys in left-major order.
7. **The founder's mint-pass rulings, recorded here:** 첨 n is n equal-count
   chunks; 싲 b x gives each element's bin among ascending boundaries, a
   boundary belonging to the bin it opens (D35's left-closed rule).

## F. Fixtures

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| F1 | `` region := [`east, `west, `east, `north, `west] `` | — | FIXTURE | | |
| F2 | `amount := [10, 20, 30, 40, 50]` | — | FIXTURE | | |
| F3 | `p := 첮 region amount` | — | FIXTURE | | |
| F4 | `` east := 댇 [`a, `b] [1, 2] `` | — | FIXTURE | | |
| F5 | `` west := 댇 [`b, `c] [10, 20] `` | — | FIXTURE | | |

## G. Partitioning

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| G1 | `첮 region amount` | `` Partition {`east: [0, 2], `west: [1, 4], `north: [3]} `` | SPEC | §5.7 (index lists per key), D35 (first appearance) | |
| G2 | `amount[p]` | `` Groups {`east: [10, 30], `west: [20, 50], `north: [40]} `` | SPEC | §6.7 ("indexing by partition = materialization") | |
| G3 | `칮 [3, 1, 3]` | `Partition {3: [0, 2], 1: [1]}` | DECIDED | D56.1 | by the values themselves |
| G4 | `첟 15 [10, 4, 3, 9, 1]` | `Partition {0: [0, 1], 1: [2, 3, 4]}` | SPEC | §3.3 (첟: "new group when running sum exceeds arg") | 10 + 4 + 3 would pass 15 |
| G5 | `첨 2 [5, 6, 7]` | `Partition {0: [0, 1], 1: [2]}` | DECIDED | D56.7 | equal-count chunks, larger first |
| G6 | `첨 4 [5, 6]` | `Partition {0: [0], 1: [1], 2: [], 3: []}` | DECIDED | D56.1, D56.7 | empty chunks are kept |
| G7 | `` 첫 [`a, `a, `b, `a] `` | `Partition {0: [0, 1], 1: [2], 2: [3]}` | SPEC | §3.3 (첫: "cut where the key value changes") | |
| G8 | `청 2 [40, 10, 30, 20]` | `Partition {0: [1, 3], 1: [0, 2]}` | SPEC | §3.3 (청: quantile bins, equal-frequency) | the two smallest, the two largest |
| G9 | `싲 [10, 20] [5, 10, 15, 25]` | `[0, 1, 1, 2]` | DECIDED | D56.7 | 10 opens bin 1 |
| G10 | `` 첮 [`a, `none] [1, 2] `` | `!type` | DECIDED | D56.1 | discharge the absent key first |
| G11 | `` 첮 [`a] [1, 2] `` | `!domain` | DECIDED | D45.8 | one key per row |
| G12 | `싲 [20, 10] [5]` | `!type` | DECIDED | D56.7, D76.2 | boundaries must ascend: a parameter, known before the data |
| G13 | `첟 9007199254740992 [9007199254740992, 1]` | `Partition {0: [0], 1: [1]}` | DECIDED | D56.1, D45.1 | the running sum is exact: 2⁵³ + 1 passes 2⁵³ |

## A. One value per group

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| A1 | `덷 amount[p]` | `` Table {key: [`east, `west, `north], value: [40, 70, 40]} `` | SPEC | §3.2 ("per-group reduce, consumes a partition"), D56.2 | |
| A2 | `댇 region amount` | `` Table {key: [`east, `west, `north], value: [40, 70, 40]} `` | SPEC | §6.7 (댇 key col = 덷 of the partition), D56.2 | |
| A3 | `뎀 p` | `` Table {key: [`east, `west, `north], value: [2, 2, 1]} `` | SPEC | §6.7 (댐 key t = 뎀 (첮 key t)) | |
| A4 | `댐 region amount` | `` Table {key: [`east, `west, `north], value: [2, 2, 1]} `` | SPEC | §6.7 | |
| A5 | `덱 amount[p]` | `` Table {key: [`east, `west, `north], value: [30, 50, 40]} `` | DERIVED | §6.7 (keyed max), D39 | |
| A6 | `뎅 amount[p]` | `` Table {key: [`east, `west, `north], value: [20.0, 35.0, 40.0]} `` | DERIVED | D39, D45.5 | means are Floats |
| A7 | `+데 amount[p]` | `` Table {key: [`east, `west, `north], value: [40, 70, 40]} `` | DECIDED | D45.2, D56.2 | `+데` is 덷 |
| A8 | `{닫 x}게 amount[p]` | `` Table {key: [`east, `west, `north], value: [40, 70, 40]} `` | SPEC | §3.2 ("map per group (F게 p)") | |
| A9 | `{x}개 region amount` | `!domain` | DECIDED | D73 | dispatch keeps each group's rows; one value per group is 게 |
| A10 | `엠 0 amount[p]` | `` Table {key: [`east, `west, `north], value: [10, 20, 40]} `` | SPEC | §3.2 ("pick from each group") | |
| A11 | `덷 p` | `!type` | DECIDED | D56.4 | positions only: index a column by p |
| A12 | `t := Table {r: [`x, `y, `x], v: [1, 2, 3]}` | — | FIXTURE | | |
| A13 | `덷 t.v[첮 t.r t]` | `` Table {key: [`x, `y], value: [4, 2]} `` | SPEC | §6.7 (col[첮 key t]) | grouping a table's rows |
| A14 | `댐 t.r t` | `` Table {key: [`x, `y], value: [2, 1]} `` | SPEC | §6.7 (댐 key t = 뎀 (첮 key t)) | counts a table's rows |
| A15 | `댇 [0.0, -0.0] [1, 2]` | `Table {key: [0.0], value: [3]}` | DECIDED | D107 | the zeros are one group, keyed by the first seen |
| A16 | `댇 [-0.0, 0.0] [1, 2]` | `Table {key: [-0.0], value: [3]}` | DECIDED | D107 | so the key's sign follows the data's order |

## R. One value per row

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| R1 | `렏 amount[p]` | `[10, 20, 40, 40, 70]` | SPEC | §3.2 ("running total within each group (렏 p)"), D56.3 | in the rows' places |
| R2 | `랟 region amount` | `[10, 20, 40, 40, 70]` | SPEC | §3.2 ("keyed scan — running total per key") | |
| R3 | `헫 2 amount[p]` | `` [`none, `none, 40, `none, 70] `` | DECIDED | D56.3, D52.2 | windows within each group |
| R4 | `핻 2 region amount` | `` [`none, `none, 40, `none, 70] `` | DECIDED | D56.3 | |
| R5 | `섹 amount[p]` | `[30, 50, 10, 40, 20]` | DECIDED | D56.3 | each group sorted descending, in its own rows |
| R6 | ``{ `east ⇒ {x × 10}, _ ⇒ {x} }개 region amount`` | `[100, 20, 300, 40, 50]` | SPEC | §4.8 ("scatter back through the same index lists"), D73 | dispatch over a column |
| R7 | `{y × 2}개 region amount` | `[20, 40, 60, 80, 100]` | DERIVED | §3.2 (`Key → Group → r`), D73 | a dyadic block: x the key, y the group |
| R8 | ``{ `east ⇒ {x × 10}, `west ⇒ {x}, `north ⇒ {x ÷ 0}, _ ⇒ {x} }개 region amount`` | `!domain` | SPEC | §6.11, D23.1 | the `north arm runs, and divides by zero |
| R9 | ``{ `east ⇒ {x × 10}, `nowhere ⇒ {x ÷ 0}, _ ⇒ {x} }개 region amount`` | `[100, 20, 300, 40, 50]` | SPEC | D23.1 ("only taken arms execute") | no row is `nowhere, so its arm never runs |
| F6 | ``enum Size = `s \| `m \| `l`` | — | FIXTURE | | |
| R10 | `뎀 (첮 (Size기 [0, 0]) [1, 2])` | `Table {key: [Size 0, Size 1, Size 2], value: [2, 0, 0]}` | DECIDED | D24, D67 | an enum key's groups are its declared values, empty ones included |
| R11 | `{y × 2}개 (Size기 [2, 0]) ({y + 1}개 (Size기 [2, 0]) [1, 2])` | `[4, 6]` | DERIVED | D81, D84 | G after F with an empty group (`m) is still G of F, as R12 |
| R12 | `{(y + 1) × 2}개 (Size기 [2, 0]) [1, 2]` | `[4, 6]` | DERIVED | D81, D84 | |
| R13 | ``{ `east ⇒ {1 ÷ (x - 3)}, `west ⇒ {x + `a}, _ ⇒ {x} }개 [`east, `west, `east] [1, 2, 3]`` | `!domain` | DECIDED | D88 | the first failing group's error (east, row 2), not row order's west `!type` (row 1) |
| R14 | ``{ `east ⇒ {x ÷ (닫 x)}, _ ⇒ {x} }개 [`east, `west, `east] [1, 2, 3]`` | `[0.25, 2.0, 0.75]` | DERIVED | D85 | an arm sees its whole group; each east row alone would give 1.0 |
| R15 | ``{ `s ⇒ {1 ÷ (x - 2)}, `l ⇒ {x + `a}, _ ⇒ {x} }개 (Size기 [2, 0]) [1, 2]`` | `!domain` | DECIDED | D88 | an enum key's groups run in declaration order: `s (row 1) before `l (row 0), whose arm gives `!type` |
| R16 | ``{{ `true ⇒ 1 ÷ 0, `false ⇒ 1 + `a } ((닫 x) > 40)}게 ([40, 10, 30, 20][청 2 [40, 10, 30, 20]])`` | `!type` | DECIDED | D88 | bin 0 (rows 1 and 3) runs before bin 1, which holds row 0 and would give `!domain` |

## S. Selecting groups and rows

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| S1 | `{(닫 x) > 50}네 amount[p]` | `` Groups {`west: [20, 50]} `` | SPEC | §3.2 ("filter groups (SQL HAVING)") | |
| S2 | `` {x = `east}내 region amount `` | `[10, 30]` | DECIDED | D56.5 | the rows whose key passes |

## M. Keyed merges (D22)

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| M1 | `+밴 east west` | `` Table {key: [`b], value: [12]} `` | SPEC | §3.3 ("inner merge: add where both keys present") | |
| M2 | `+백 east west` | `` Table {key: [`a, `b, `c], value: [`none, 12, `none]} `` | SPEC | §3.3 (`+백`: the unmatched side is absent) | |
| M3 | `{(깊 0 x) + 깊 0 y}백 east west` | `` Table {key: [`a, `b, `c], value: [1, 12, 20]} `` | SPEC | §3.3 ("union merge: fill absence with 0, then add") | D22's sum-merge, as a block |
| M4 | `+뱀 east west` | `!domain` | SPEC | §3.3 ("strict (error unless key sets match)") | |
| M5 | `+뱀 east east` | `` Table {key: [`a, `b], value: [2, 4]} `` | DERIVED | §3.3 | |
