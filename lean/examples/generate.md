# Generate (ㅌ)

Generate makes an array from a specification and takes no data (§3.1): 튿 10
is [0, 1, …, 9]. The parameter is a count or a shape. Statuses are as in
`reduce-scan.md`.

## Decisions this table rests on (D51)

1. **The final names what fills the array; the vowel names the pattern's
   axis.** 특 dims is all ones, 튼 dims all zeros, 틈 n the n×n identity, 틀 (r,
   n) the n powers 1, r, r², …, 튿 dims the positions 0, 1, 2, … in row-major
   order, and `F트 n` is F of each position. On ㅏ and ㅓ the positions run
   along one axis: 탇 [2, 3] numbers each row 0, 1, 2 and 턷 [2, 3] each
   column, the arrays map's 갖 and 겆 would number (checked as laws).
2. **A fill has no axis pattern**, so ones, zeros, the identity and the
   geometric sequence are minted on ㅡ only (principle 4: one cell per
   meaning that differs).
3. **틍 (random) is unminted, and randomness enters as data** (Design queue #55). A
   random result is not a function of the ground state, which D30 requires of
   every value (principle 5). By the boundary doctrine (principle 28),
   anything from outside the program's clock, randomness included, arrives
   through a ground table, where it is a recorded fact the oracle can
   replay.
4. **ㅣ ("generate a single scalar") is "~" niche, and ㅐ (key-value pairs)
   waits for tables;** ㅗ and the identity are one meaning, minted once as 틈.

## L. The lattice

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| L1 | `틍 [2, 2]` | `!unminted` | DECIDED | D51.3 | randomness arrives through ground tables |
| L2 | `틷 3` | `!unminted` | SPEC | §3.2 generate ㅣ "~" | niche |
| L3 | `툳 3` | `!illegal` | SPEC | §3.2 generate ㅜ "—" | |
| L4 | `탁 [2, 2]` | `!unminted` | DECIDED | D51.2 | a fill has no axis pattern: 특 |
| L5 | `틋 3` | `!unminted` | SPEC | §3.3 generate table, ㅅ "—" | |

## G. Generating

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| G1 | `튿 10` | `[0, 1, 2, 3, 4, 5, 6, 7, 8, 9]` | SPEC | §3.3, §3.1 (`튿 10` = [0..9]) | |
| G2 | `튿 0` | `[]` | DERIVED | §3.3 | |
| G3 | `튿 [2, 3]` | `[[0, 1, 2], [3, 4, 5]]` | DECIDED | D51.1 | positions in row-major order |
| G4 | `탇 [2, 3]` | `[[0, 1, 2], [0, 1, 2]]` | DECIDED | D51.1 | along each row |
| G5 | `턷 [2, 3]` | `[[0, 0, 0], [1, 1, 1]]` | DECIDED | D51.1 | along each column |
| G6 | `특 [2, 3]` | `[[1, 1, 1], [1, 1, 1]]` | SPEC | §3.3 (`특 (3,4)` = ones) | |
| G7 | `튼 3` | `[0, 0, 0]` | SPEC | §3.3 (`튼 (3,4)` = zeros) | a count is a one-axis shape |
| G8 | `틈 3` | `[[1, 0, 0], [0, 1, 0], [0, 0, 1]]` | SPEC | §3.3 (`틈 5` = identity) | |
| G9 | `틀 [2, 10]` | `[1, 2, 4, 8, 16, 32, 64, 128, 256, 512]` | SPEC | §3.3 (`틀 (2, 10)`) | |
| G10 | `틀 [0.5, 3]` | `[1.0, 0.5, 0.25]` | DERIVED | §3.3, §5.3 | |
| G11 | `{x × x}트 4` | `[0, 1, 4, 9]` | SPEC | §3.3 (bare: generate by function f) | F of each position |
| G12 | `튿 -1` | `!type` | DERIVED | §3.3 | a count is ≥ 0 |
| G13 | `닫 튿 5` | `10` | DERIVED | §14.2 | the syllable to the right is the parameter |
| G14 | `튿 2.5` | `!type` | DERIVED | §3.3 | a count is a whole number |

## Z. Found by the core refactor's review

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| Z1 | `` 탇 [] `` | `!type` | DERIVED | §5.2 | a scalar has no rows to number |
