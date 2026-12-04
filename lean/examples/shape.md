# Shape (ㅁ)

Shape changes an array's extent or dimensionality without changing its
elements (§3.1): along the last axis (ㅏ), the first axis (ㅓ), or the array as
one flat run of elements (ㅡ). Statuses are as in `reduce-scan.md`.

## Decisions this table rests on (D49)

1. **The final names the change; the vowel names the axis.** 막 p pads to
   length p, 만 p trims to length p, 맏 merges two axes into one, 맘 p tiles p
   times along the axis, 맛 transposes, 망 dims splits the axis into dims. On ㅏ
   the axis is the last (and 맏/맛 act on the last two); on ㅓ it is the first
   (and the first two); on ㅡ the array is read as its flat elements, so 믇
   flattens, 믕 dims reshapes the flat elements, 믁/믄/믐 pad, trim and tile the
   flat run, and 믓 reverses the order of all axes.
2. **Padding adds absent cells** (§3.3 ⚠ for shape's ㅍ, flagged to §8 by D42).
   A padded 0 would be a manufactured value indistinguishable from a real
   one, the silent fill D21 abolished; `깊 0 (막 p x)` pads with zeros, visibly.
   So shape needs no ㅍ syllable.
3. **Extents are exact.** 막 cannot shorten and 만 cannot lengthen; 망 and 믕
   must account for every element. Each mismatch is a `domain` error rather
   than a silent no-op or a cycled fill (APL's ⍴ repeats elements to fill a
   shape; Garo does not).
4. **맛 is transposition**, the structural flip no other cell provides. §3.3's
   "mirror / reverse along axis" duplicated order's 삿 (D48.2).
5. **Unsqueeze and squeeze (§3.2 ⚠4) need no syllable of their own**: adding a
   length-1 axis is a split (`망 [1, 3] x`), removing one is a merge (`먿 m`).
   ㅗ and ㅜ stay unminted, as do the "~" cells ㅐ and ㅔ, and the bare form
   마, whose permutation by named axes is §8's design.

## L. The lattice

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| L1 | `믹 3 [1]` | `!illegal` | SPEC | §3.2 shape ㅣ "—" | elements have no shape |
| L2 | `몸 [1, 2]` | `!unminted` | DECIDED | D49.5 | unsqueeze is a split |
| L3 | `뭄 [[1, 2]]` | `!unminted` | DECIDED | D49.5 | squeeze is a merge |
| L4 | `{x}마 [1, 2]` | `!unresolved` | DECIDED | D49.5 | permutation by named axes is §8 |
| L5 | `말 [1, 2]` | `!unminted` | SPEC | §3.3 shape table, ㄹ "—" | |
| L6 | `맢 [1, 2]` | `!unminted` | DECIDED | D49.2 | padding already adds absent cells |
| L7 | `맞 [1, 2]` | `!unminted` | SPEC | §3.3 shape table, ㅈ "—" | |

## P. Pad and trim

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| P1 | `막 4 [1, 2]` | `` [1, 2, `none, `none] `` | DECIDED | D49.2 | |
| P2 | `깊 0 (막 4 [1, 2])` | `[1, 2, 0, 0]` | DECIDED | D49.2 | zero padding, visibly |
| P3 | `막 3 [[1], [2]]` | `` [[1, `none, `none], [2, `none, `none]] `` | SPEC | §3.3 ("pad / extend axis"), §3.2 (ㅏ = trailing) | |
| P4 | `먹 3 [[1, 2]]` | `` [[1, 2], [`none, `none], [`none, `none]] `` | DERIVED | §3.2 (ㅓ = leading) | |
| P5 | `막 1 [1, 2]` | `!domain` | DECIDED | D49.3 | pad cannot shorten |
| P6 | `만 2 [1, 2, 3]` | `[1, 2]` | SPEC | §3.3 ("trim / truncate axis") | |
| P7 | `만 1 [[1, 2], [3, 4]]` | `[[1], [3]]` | SPEC | §3.3, §3.2 | |
| P8 | `먼 1 [[1, 2], [3, 4]]` | `[[1, 2]]` | DERIVED | §3.2 | |
| P9 | `만 5 [1, 2]` | `!domain` | DECIDED | D49.3 | trim cannot lengthen |
| P10 | `믄 3 [[1, 2], [3, 4]]` | `[1, 2, 3]` | DECIDED | D49.1 | the flat run, trimmed |

## M. Merge, split, tile, transpose

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| M1 | `맏 [[1, 2], [3, 4]]` | `[1, 2, 3, 4]` | SPEC | §3.3 ("merge / flatten axes") | |
| M2 | `믇 [[[1, 2]], [[3, 4]]]` | `[1, 2, 3, 4]` | DECIDED | D49.1 | flatten everything |
| M3 | `맏 [[[1, 2], [3, 4]]]` | `[[1, 2, 3, 4]]` | DECIDED | D49.1 | the last two axes merge |
| M4 | `먿 [[[1, 2], [3, 4]]]` | `[[1, 2], [3, 4]]` | DECIDED | D49.1, D49.5 | the first two axes merge (a squeeze) |
| M5 | `맏 [1, 2]` | `!type` | DECIDED | D49.1 | one axis cannot merge |
| M6 | `망 [2, 2] [1, 2, 3, 4]` | `[[1, 2], [3, 4]]` | SPEC | §3.3 ("split / unflatten into parts") | |
| M7 | `망 [2, 2] [1, 2, 3, 4]` | `[[1, 2], [3, 4]]` | SPEC | §3.3 (`망 (4,8) matrix`) | the spec's tuple syntax |
| M8 | `망 [3, 2] [1, 2, 3, 4]` | `!domain` | DECIDED | D49.3 | 6 cells for 4 elements |
| M9 | `믕 [3] [[1, 2, 3]]` | `[1, 2, 3]` | DECIDED | D49.1 | reshape the flat elements |
| M10 | `망 [1, 3] [1, 2, 3]` | `[[1, 2, 3]]` | DECIDED | D49.5 | an unsqueeze |
| M11 | `맘 3 [1, 2]` | `[1, 2, 1, 2, 1, 2]` | SPEC | §3.3 ("tile / repeat axis N times") | |
| M12 | `맘 2 [[1, 2], [3, 4]]` | `[[1, 2, 1, 2], [3, 4, 3, 4]]` | DERIVED | §3.2 | along each row |
| M13 | `멈 2 [[1, 2], [3, 4]]` | `[[1, 2], [3, 4], [1, 2], [3, 4]]` | DERIVED | §3.2 | along the columns |
| M14 | `맛 [[1, 2, 3], [4, 5, 6]]` | `[[1, 4], [2, 5], [3, 6]]` | DECIDED | D49.4 | transpose |
| M15 | `맛 [1, 2]` | `!type` | DECIDED | D49.4 | a vector has no pair of axes to swap |
| M16 | `믓 [1, 2]` | `[1, 2]` | DECIDED | D49.4 | reversing one axis order changes nothing |
| M17 | `` 맏 [[1, `none], [3, 4]] `` | `` [1, `none, 3, 4] `` | DERIVED | §3.1 | shape never looks at values |
| M18 | `맘 0 [1, 2]` | `[]` | DERIVED | §3.3 | zero copies |

## Z. Found by the core refactor's review

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| Z1 | `` 만 1 (Table {a: [1], b: [2]}) `` | `Table {a: [1]}` | DECIDED | D63 | the first column; `tables.md` has the rest |
