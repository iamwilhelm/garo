# Local (ㅎ)

Local aggregates over a sliding window (§3.1): `항 20 prices` is a 20-day
moving average. The window size is the value parameter; the vowel names the
axis (ㅏ along each row, ㅓ down each column); the final names the
aggregation, as for reduce. Statuses are as in `reduce-scan.md`.

## Decisions this table rests on (D52)

1. **Output i aggregates the window of w elements ending at i.** This keeps the
   shape (§5.2: local is n → n) and uses only the past, as a moving average
   over time does (pandas' `rolling`).
2. **Where the window is incomplete, the output is absent.** The first w − 1
   positions have no full window. Aggregating a shorter window would answer a
   different question silently (a mean of 2 for "the mean of 20"), and a fill
   value would be invented data (principles 9, 10). Absence is the expected
   failure's shape (D38 §1): skip it with 닢 or fill it with 깊.
3. **The finals are reduce's** (D45): sum exact, folds left, absence inside a
   window propagates, max/min/mean as in D45.3. So `핟 1 x` is x, and `항 w x`
   is `(핟 w x) ÷ w`, checked as laws.
4. **The 2D window (ㅗ, §3.2 ⚠3) and the flat window (ㅡ) are "~" niche and stay
   empty.** A 2D window would take (h, w) as its parameter, which resolves ⚠3's
   "two window sizes" when it is earned. The keyed (ㅐ) and grouped (ㅔ)
   windows arrive with the group family.

## L. The lattice

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| L1 | `혿 2 [[1, 2], [3, 4]]` | `!unminted` | DECIDED | D52.4 | the 2D window is niche |
| L2 | `흗 2 [1, 2]` | `!unminted` | SPEC | §3.2 local ㅡ "~" | niche |
| L3 | `힏 2 [1, 2]` | `!illegal` | SPEC | §3.2 local ㅣ "—" | |
| L4 | `핫 2 [1, 2]` | `!unminted` | SPEC | §3.3 local table, ㅅ "—" | use ㅓ for the other direction |
| L5 | `핟 [1, 2]` | `!syntax` | DERIVED | §3.3 ("local always takes a window size") | the parameter is missing |
| L6 | `{x}헤 2 [1]` | `!type` | DECIDED | D56 | a grouped window takes value groups; see `group.md` |

## W. Windows

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| W1 | `핟 2 [1, 2, 3, 4]` | `` [`none, 3, 5, 7] `` | DECIDED | D52.1, D52.2 | sums of each pair ending here |
| W2 | `학 3 [1, 3, 2, 5, 4]` | `` [`none, `none, 3, 5, 5] `` | SPEC | §3.3 (학 = max pooling), D52 | |
| W3 | `한 2 [4, 1, 3]` | `` [`none, 1, 1] `` | SPEC | §3.3 (한 = min pooling), D52 | |
| W4 | `항 2 [1.0, 3.0, 5.0]` | `` [`none, 2.0, 4.0] `` | SPEC | §3.3 (항 = average pooling), D52 | a moving average |
| W5 | `할 2 [2, 3, 4]` | `` [`none, 6, 12] `` | SPEC | §3.3 (할 = local product), D52 | |
| W6 | `함 2 [7, 8, 9]` | `` [`none, 2, 2] `` | SPEC | §3.3 (함 = local count), D52 | |
| W7 | `핟 1 [1, 2, 3]` | `[1, 2, 3]` | DECIDED | D52.1 | a window of one |
| W8 | `핟 5 [1, 2]` | `` [`none, `none] `` | DECIDED | D52.2 | no full window anywhere |
| W9 | `핟 0 [1, 2]` | `!type` | DECIDED | D52.1 | a window holds at least one element |
| W10 | `핟 2 [[1, 2, 3], [4, 5, 6]]` | `` [[`none, 3, 5], [`none, 9, 11]] `` | SPEC | §3.2 ("1D pooling along rows") | |
| W11 | `헏 2 [[1, 2, 3], [4, 5, 6]]` | `` [[`none, `none, `none], [5, 7, 9]] `` | SPEC | §3.2 ("pool along columns") | |
| W12 | `` 핟 2 [1, `none, 3, 4] `` | `` [`none, `none, `none, 7] `` | DERIVED | §17.5 | an absent element spoils its windows |
| W13 | `{x - y}하 2 [10, 3, 1]` | `` [`none, 7, 2] `` | SPEC | §3.3 (bare: apply f over window), D43 | |
| W14 | `깊 0 (핟 2 [1, 2, 3])` | `[0, 3, 5]` | DECIDED | D52.2 | fill the incomplete windows, visibly |
| W15 | `핟 2 [0.1, 0.2, 0.3]` | `` [`none, 0.30000000000000004, 0.5] `` | DECIDED | D45.1, D52.3 | exact window sums |

## Z. Found by the core refactor's review

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| Z1 | `` 헏 1 [[], []] `` | `[[], []]` | DERIVED | §5.2, D52.1 | no lanes: the shape still comes back |
| Z2 | `` 핻 0 [] [] `` | `!type` | DECIDED | D52.1 | the window size is checked even with no groups |
