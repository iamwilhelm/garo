# Lift (ㅂ)

Lift is higher-order (§3.1): it takes a dyadic function, aligns two arrays'
shapes by a policy the program states, then applies the function to the
aligned pairs. `+박 m v` adds a vector to each row of a matrix. Statuses are
as in `reduce-scan.md`.

## Decisions this table rests on (D53)

1. **Alignment has two independent parts, and each has its own slot.** The
   vowel says which axes correspond when the ranks differ: ㅏ aligns from the
   right (a vector matches a matrix's last axis, NumPy's rule), ㅓ from the
   left (a vector matches the first axis, APL's). The final says what happens
   when two corresponding axes have different lengths: ㄱ extends (the shorter
   is padded with absent cells, as 막 pads), ㄴ clips (the longer is trimmed),
   ㄷ tiles (the shorter repeats, and must divide the longer), ㅁ is strict
   (an error), ㅇ interpolates (the shorter is resampled linearly).
2. **Only an axis one side lacks is broadcast.** A vector's missing row axis
   stretches across every row; a real axis of length 1 is a real axis, and
   follows the policy like any other. NumPy's implicit stretching of length-1
   axes is the silent-bug class D13 rejected; tile (ㄷ) stretches one visibly.
3. **The function then applies to aligned pairs**, as map's 구 does: lift is
   "align, then zip". The function is an operand, so every lift syllable is
   open: `+박`, `{x - y}박`.
4. **The policy forms live on ㅏ and ㅓ, not on §3.3's ㅗ.** ㅗ means "outer:
   every pair" in every family (D39, principle 3), and an outer combination
   needs no alignment: it is map's 고 (D46.1). So §3.3's 복/본/볻/봄/봉 are
   spelled 박/반/받/밤/방 (aligned from the right) and 벅/번/벋/범/벙 (from the
   left), and ㅗ is unminted for lift (principle 16).
5. **The bare form 바 is unminted**: with the final empty there is no policy,
   and a policy given as a function would be a second function operand,
   which D14's one-function-operand invariant forbids. Lift + ㅣ ("scalar
   broadcast") is empty until earned, since scalars extend implicitly
   (D45.9). The keyed merges 백/밴/뱀 arrive with keyed values (tables).

## L. The lattice

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| L1 | `+복 [1, 2] [3, 4]` | `!unminted` | DECIDED | D53.4 | an outer combination is map's 고 |
| L2 | `+바 [1] [2]` | `!unminted` | DECIDED | D53.5 | |
| L3 | `+빅 [1] [2]` | `!unminted` | DECIDED | D45.9, D53.5 | scalars already extend |
| L4 | `박 [1] [2]` | `!type` | DERIVED | §3.3 ("lift finals are never complete") | lift needs its function |
| L5 | `+불 [1] [2]` | `!unminted` | SPEC | §3.3 lift table, ㄹ "—" | |
| L6 | `+밴 [1] [2]` | `!type` | DECIDED | D56 | a keyed merge takes tables {key, value}; see `group.md` |

## R. Rank alignment (ㅏ from the right, ㅓ from the left)

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| R1 | `+박 [[1, 2], [3, 4]] [10, 20]` | `[[11, 22], [13, 24]]` | SPEC | §3.3 ("extend vector to match matrix, then add"), D53.4 | §3.3's 복, spelled 박 |
| R2 | `+벅 [[1, 2], [3, 4]] [10, 20]` | `[[11, 12], [23, 24]]` | DECIDED | D53.1 | the vector runs down the first axis |
| R3 | `+밤 [[1, 2], [3, 4]] [10, 20]` | `[[11, 22], [13, 24]]` | DECIDED | D53.1, D53.2 | strict lengths; the missing axis still broadcasts |
| R4 | `+밤 [[1, 2], [3, 4]] [10, 20, 30]` | `!domain` | SPEC | §3.3 ("strict — error if shapes don't align") | |
| R5 | `{x - y}박 [[5, 5]] [1, 2]` | `[[4, 3]]` | DERIVED | §3.3 (any function operand) | |
| R6 | `⌈박 [[1, 9]] [5, 5]` | `[[5, 9]]` | SPEC | §3.3 ("extend to matching shape, then elementwise max") | |
| R7 | `+박 [[1, 2]] [[10], [20]]` | `` [[11, `none], [`none, `none]] `` | DECIDED | D53.2 | a real length-1 axis is padded, not stretched |
| R8 | `{x + [10, 20]}가 [[1, 2], [3, 4]]` | `[[11, 22], [13, 24]]` | DECIDED | D103 | R1 is the map over rows |
| R9 | `+박 [[1, 2]] [10, 20, 30]` | `` [[11, 22, `none]] `` | DECIDED | D103 | a longer row extends the matrix |
| R10 | `{x + [10, 20, 30]}가 [[1, 2]]` | `!domain` | DECIDED | D103 | where the map's `+` fails, so R9 is not a map |
| R11 | `닫 (+박 (먼 0 [[1, 2]]) [10, 20])` | `[]` | DECIDED | D103 | with no rows the lift keeps the shape [0, 2]: no row sums |
| R12 | `닫 ({x + [10, 20]}가 (먼 0 [[1, 2]]))` | `[]` | DECIDED | D103, D109 | the map keeps the shape [0, 2] too, as R11's lift does: it learns a row's result from a stand-in row (D109) |

## P. Length policies

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| P1 | `+박 [1, 2, 3] [10, 20]` | `` [11, 22, `none] `` | DECIDED | D53.1 | extend: the shorter is padded with absent cells |
| P2 | `+반 [1, 2, 3] [10, 20]` | `[11, 22]` | SPEC | §3.3 ("clip to match smaller shape") | |
| P3 | `+받 [1, 2, 3, 4] [10, 20]` | `[11, 22, 13, 24]` | SPEC | §3.3 ("tile to fill target shape") | |
| P4 | `+받 [1, 2, 3] [10, 20]` | `!domain` | DECIDED | D53.1, D49.3 | 2 does not tile 3 |
| P5 | `+받 [[1, 2], [3, 4]] [[10, 20]]` | `[[11, 22], [13, 24]]` | DECIDED | D53.2 | tile stretches a length-1 axis, visibly |
| P6 | `+방 [0.0, 0.0, 0.0] [0.0, 10.0]` | `[0.0, 5.0, 10.0]` | SPEC | §3.3 ("interpolate / resample to match") | [0, 10] resampled to three points |
| P7 | `+방 [1, 1, 1, 1, 1] [0, 4, 8]` | `[1.0, 3.0, 5.0, 7.0, 9.0]` | DECIDED | D53.1 | linear, endpoints kept |
| P8 | `+박 [1, 2] [10, 20]` | `[11, 22]` | DERIVED | §3.3 | equal shapes need no policy |
| P9 | `깊 0 (+박 [1, 2, 3] [10, 20])` | `[11, 22, 0]` | DECIDED | D53.1 | then fill, visibly |
| P10 | `` +방 [`a, `b] [`c] `` | `!type` | DECIDED | D53.1 | interpolation needs numbers |
| P11 | `+방 [1, 2] [3, 4]` | `[4.0, 6.0]` | DECIDED | D64, D107 | on equal shapes, interpolation is still Floats: the type cannot depend on the lengths |
| P12 | `+구 [1.0, 2.0] [3.0, 4.0]` | `[4.0, 6.0]` | DECIDED | D107 | it is the zip of the two Float conversions (`lift_interpolate_same`) |
