# Value kinds and branching: Text, dates, enums, keyed arms, Try (§5.1, §4.8, §17.6)

The element types beyond numbers, Bools and Syms, the one branching construct
that consumes them, and the decisions that pin them. Statuses are as in
`reduce-scan.md`.

## Decisions this table rests on

1. **Text is one element** (D71). §5.1 calls Text `Array[1] Char`, but arrays
   are rectangular (D45.10), so a column of texts of different lengths could
   not exist. A text is atomic: equality and order (by code point), and
   concatenation as its sum (§5.5's `t : Add | Concat`). Taking a text apart
   into characters, and the pattern predicates, wait for their own design
   (Design queue #59).
2. **Dates are built by functions, not literals** (D72). `2026-11-27` already
   reads as two subtractions, so a date is `Date (2026, 11, 27)` and a span of
   days is `Days 30`. A date is a day count on the proleptic Gregorian
   calendar; `Date (2026, 2, 30)` is a domain error, not March 2nd. The mean
   of dates is a date and the mean of durations a duration (§5.5), rounded
   down to a whole day, so the mean of two adjacent days is the earlier one.

3. **An enum is a closed set of Syms** (D67). `enum Tier = `small | `medium |
   `large` declares one; its name decodes an ordinal (`Tier 0` is `` `small``,
   D24), and its order is its declaration order. An enum is a subtype of Sym
   (§5.1), so its value equals the Sym of the same name and an array mixing
   the two is a Sym array; but a Sym has no place in the declaration, so the
   two have no order between them. Two different enums do not mix. Grouping
   by an enum key gives one group per declared value, in order, empty ones
   included (D24). The compile-time check that a classifier's N boundaries
   make |enum| buckets waits for a static pass; at run time an ordinal outside
   the enum is a domain error. A declaration row's outcome is `true` when it
   declares, or its error.

4. **A keyed-arm literal is checked where it is applied** (D68). Its keys
   come from the key's type: a declared enum, Bool (`` `true``, `` `false``),
   a Result (`` `ok``, `` `err``), or Option (`` `some``, `` `none``) when
   those are its only keys, so `` `some `` matches any present value. Every
   key must be in that domain, and the arms must cover it or have an else
   arm; open Syms always need one. A static pass would make these checks once
   at formation (§5.1); this interpreter has none, so it makes them at each
   application, the same verdicts at a later time. A key named twice, two
   else arms, or a bare body that uses `x` are formation errors, found when
   the literal is read. A value arm is its value; a function arm (an inner
   block, a named function) takes the value the key carries, or the second
   argument when the literal is applied dyadically, key first (§4.8). An
   absent key passes through unless there is a `` `none `` arm (§17.5). A
   pattern may name the value its key carries, `` `ok v ⇒ v ``, as §4.8's
   `` `some v ⇒ v `` does. Value arms are evaluated only when taken, but the
   type every arm's form gives counts whether or not the arm runs (D91).
5. **`?F` reifies the errors a program can see** (D70). `?F x` is
   `` `ok v `` when `F x` is v, and `` `err k `` when it fails with a §17.3
   kind (`` `domain `` is the one this interpreter raises); `k` is a `Kind`,
   which is non-exhaustive, so dispatch over it needs an else arm. Type and
   syntax errors are formation errors (§17.9) and pass through. `?` modifies
   the function atom after it, as `~` and `|` do the one before. A Result holds an
   array, of any shape.

## T. Text

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| T1 | `"hello"` | `"hello"` | SPEC | §5.1 | |
| T2 | `산 ["b", "a", "c"]` | `["a", "b", "c"]` | SPEC | §5.1 (Text is Ord) | |
| T3 | `닫 ["ab", "cd"]` | `"abcd"` | SPEC | §5.5 (닫 needs Add or Concat) | concatenation |
| T4 | `랃 ["a", "b", "c"]` | `["a", "ab", "abc"]` | DERIVED | §5.5, §3.1 | running concatenation |
| T5 | `닫 (만 0 ["a"])` | `""` | DECIDED | D71 | the empty concatenation |
| T6 | `"a" + "b"` | `!type` | DECIDED | D71 | Text has no arithmetic |
| T7 | `당 ["a"]` | `!type` | DERIVED | §5.3 | no mean of texts |
| T8 | `` [`a, "a"] `` | `!type` | SPEC | §5.1 (Sym and Text are distinct) | |
| T9 | `칮 ["x", "y", "x"]` | `Partition {"x": [0, 2], "y": [1]}` | DERIVED | §5.1 (Eq) | |
| T10 | `닥 ["pear", "apple"]` | `"pear"` | DERIVED | §5.1 (Ord) | |

## D. Dates and durations

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| D1 | `Date [2026, 11, 27]` | `Date [2026, 11, 27]` | DECIDED | D72 | |
| D2 | `Date [2026, 2, 30]` | `!domain` | DECIDED | D72 | no such day |
| D3 | `Date [1900, 2, 29]` | `!domain` | DECIDED | D72 | 1900 is not a leap year |
| D4 | `Date [2000, 2, 29]` | `Date [2000, 2, 29]` | DECIDED | D72 | 2000 is |
| D5 | `Date [2026, 11]` | `!type` | DECIDED | D72 | three Ints |
| D6 | `(Date [2026, 12, 25]) - Date [2026, 11, 27]` | `Days 28` | SPEC | §5.1 (Date − Date = Duration) | |
| D7 | `(Date [2026, 11, 27]) + Days 35` | `Date [2027, 1, 1]` | SPEC | §5.1 (Date + Duration = Date) | crosses a year |
| D8 | `(Date [2026, 3, 1]) - Days 1` | `Date [2026, 2, 28]` | DERIVED | §5.1 | |
| D9 | `(Date [2026, 1, 1]) + Date [2026, 1, 2]` | `!type` | SPEC | §5.1 (Date + Date is a type error) | |
| D10 | `(Days 3) + Days 4` | `Days 7` | SPEC | §5.1 (durations add) | |
| D11 | `(Days 3) × 4` | `Days 12` | SPEC | §5.1 (Duration × Int) | |
| D12 | `(Date [2026, 1, 2]) > Date [2026, 1, 1]` | `true` | DERIVED | §5.1 (Date is Ord) | |
| D13 | `산 [Date [2026, 3, 1], Date [2025, 3, 1]]` | `[Date [2025, 3, 1], Date [2026, 3, 1]]` | DERIVED | §5.1 (Ord) | |
| D14 | `닥 [Date [2026, 3, 1], Date [2025, 3, 1]]` | `Date [2026, 3, 1]` | DERIVED | §5.1 (Ord) | the latest |
| D15 | `당 [Date [2026, 1, 1], Date [2026, 1, 4]]` | `Date [2026, 1, 2]` | DECIDED | D72, §5.5 | 1.5 days rounds down |
| D16 | `닫 [Date [2026, 1, 1]]` | `!type` | SPEC | §5.1 (a sum of dates is a type error) | |
| D17 | `닫 [Days 1, Days 2]` | `Days 3` | SPEC | §5.1 | |
| D18 | `당 [Days 1, Days 2]` | `Days 1` | DECIDED | D72 | 1.5 rounds down |
| D19 | `Days` | `!type` | DECIDED | D20 | a function is not a value |
| D20 | `Date [1969, 12, 31]` | `Date [1969, 12, 31]` | DECIDED | D72 | before the epoch |
| D21 | `깃 (Days 3)` | `Days -3` | SPEC | §5.1 (Duration is Negate) | |
| D22 | `깃 (Date [2026, 1, 1])` | `!type` | SPEC | §5.1 (Date has no Negate) | |

## E. Enums

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| E0 | ``enum Tier = `small \| `medium \| `large`` | — | FIXTURE | | |
| E1 | ``[Tier 0, Tier 1, Tier 2] = [`small, `medium, `large]`` | `[true, true, true]` | SPEC | §5.1, D24 (`Tier 0` is `` `small``) | the ordinal decoder |
| E2 | `Tier 3` | `!domain` | DECIDED | D67 | three values, ordinals 0 to 2 |
| E3 | ``Tier `small`` | `!type` | DECIDED | D67 | it decodes an Int |
| E4 | `Tier기 [0, 2, 0]` | ``[Tier 0, Tier 2, Tier 0]`` | SPEC | D24 | |
| E5 | `(Tier 0) < Tier 2` | `true` | SPEC | D24 (declaration order defines Ord) | not alphabetical |
| E6 | `산 (Tier기 [2, 0, 1])` | `Tier기 [0, 1, 2]` | SPEC | D24 | |
| E7 | `닥 (Tier기 [2, 0, 1])` | `Tier 2` | DERIVED | D24 | the last declared |
| E8 | ``(Tier 2) = `large`` | `true` | SPEC | §5.1 (an enum is a subtype of Sym) | |
| E9 | ``(Tier 2) < `small`` | `!type` | DECIDED | D67 | a Sym is outside the declaration |
| E10 | ``[Tier 0, `x]`` | ``[`small, `x]`` | DECIDED | D67, §5.1 | a Sym array |
| E11 | `(Tier 1) + Tier 1` | `!type` | SPEC | §5.3 (Enum has no arithmetic) | |
| E12 | `Tier` | `!type` | DECIDED | D20 | a function is not a value |
| E13 | `첮 (Tier기 [2, 2, 0]) [10, 20, 30]` | ``Partition {`small: [2], `medium: [], `large: [0, 1]}`` | SPEC | D24 (empty buckets are retained) | declaration order |
| E14 | `댇 (Tier기 [2, 2, 0]) [10, 20, 30]` | `Table {key: Tier기 [0, 1, 2], value: [30, 0, 30]}` | DERIVED | D24 ("aggregations see their zeros") | |
| E15 | `amounts := [50, 150, 2000, 70]` | — | FIXTURE | | |
| E16 | `첮 (Tier기 (싲 [100, 1000] amounts)) amounts` | ``Partition {`small: [0, 3], `medium: [1], `large: [2]}`` | SPEC | §5.1, D56.7 (bins, decode, group) | the classifier idiom |
| E17 | `Tier기 (싲 [100, 1000] [100])` | `[Tier 1]` | SPEC | D35 (boundaries are left-closed) | 100 opens the middle tier |
| E18 | ``enum Size = `s \| `l`` | — | FIXTURE | | |
| E19 | `[Tier 0, Size 0]` | `!type` | DECIDED | D67 | two enums do not mix |
| E20 | `(Tier 0) = Size 0` | `!type` | DECIDED | D67 | |
| E21 | ``enum Pair = `a \| `b`` | `true` | SPEC | §5.1 | it declares |
| E22 | ``enum Twice = `a \| `a`` | `!syntax` | DECIDED | D67 | a value declared twice |
| E23 | ``enum lower = `a`` | `!syntax` | SPEC | D20 (an enum's name is capitalized) | |
| E24 | ``enum Tier = `x`` | `!syntax` | DECIDED | D67 | Tier is already declared |
| E25 | ``enum Maybe = `none`` | `!syntax` | DECIDED | D67, D33 | `` `none `` is absence |
| E26 | ``enum Bare = small`` | `!syntax` | DECIDED | D67 | values are Syms |

## K. Keyed-arm literals (§4.8)

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| K1 | ``{ `small ⇒ 5, `medium ⇒ 2, `large ⇒ 1 } (Tier 1)`` | `2` | SPEC | §4.8 (lookup tables are value arms) | |
| K2 | ``{ `small ⇒ 5, `medium ⇒ 2, `large ⇒ 1 }기 (Tier기 [0, 2, 1])`` | `[5, 1, 2]` | SPEC | §4.8, §3.1 | over a column, mapped |
| K3 | ``{ `small ⇒ 5, `medium ⇒ 2 } (Tier 1)`` | `!type` | SPEC | §5.1 (exhaustiveness), D23.5 | `large has no arm |
| K4 | ``{ `small ⇒ 5, other ⇒ 0 } (Tier 2)`` | `0` | SPEC | §7.8 (an identifier arm is the else arm) | |
| K5 | ``{ `small ⇒ 5, `huge ⇒ 0, _ ⇒ 1 } (Tier 2)`` | `!type` | SPEC | D23.3 (keys come from one enum) | `huge is not a Tier |
| K6 | ``{ `small ⇒ 5, `small ⇒ 6, _ ⇒ 0 } (Tier 0)`` | `!syntax` | SPEC | §7.8 (a duplicate key is a formation error) | |
| K7 | ``{ `a ⇒ 1, x ⇒ 2, y ⇒ 3 } `a`` | `!syntax` | DECIDED | D68 | two else arms |
| K8 | ``{ `true ⇒ 0, `false ⇒ 5 } true`` | `0` | SPEC | §4.8 (Bool is a two-value enum) | `if` |
| K9 | ``{ `true ⇒ 0 } false`` | `!type` | SPEC | §4.8, D23.5 | Bool is not covered |
| K10 | ``{ `a ⇒ 1 } `a`` | `!type` | SPEC | D23.5 (open keys need an else arm) | |
| K11 | ``{ `a ⇒ `z, k ⇒ k } `b`` | `` `b `` | SPEC | §7.8 (the else arm binds the key) | arms of one type (§4.8: `Key → r`); K46 mixes them |
| K12 | ``{ `a ⇒ x, _ ⇒ 0 } `a`` | `!syntax` | SPEC | §7.8 (bare implicit-x bodies are rejected) | |
| K13 | ``{ `a ⇒ 1, _ ⇒ 0 } 5`` | `!type` | SPEC | D23.6 (classify a number first) | |
| K14 | `` `a { `a ⇒ {x × 2}, _ ⇒ {x} } 5 `` | `10` | SPEC | §4.8 (curried: key first, value second) | a function arm |
| K15 | `` `b { `a ⇒ {x × 2}, _ ⇒ {x} } 5 `` | `5` | SPEC | §4.8 | |
| K16 | `` `a { `a ⇒ 1, _ ⇒ 2 } 5 `` | `!type` | DECIDED | D68 | a value arm takes no argument |
| K17 | ``{ `a ⇒ {x × 2}, _ ⇒ {x} } `a`` | `!type` | DECIDED | D68 | a function arm needs a value |
| K18 | ``({x < 0} { `true ⇒ {0 - x}, `false ⇒ {x} } {x})기 [3, -2, 0]`` | `[3, 2, 0]` | SPEC | §4.8 (Choose, reconstructed: `Abs`) | the literal in a fork's middle tine |
| K19 | ``{ `some v ⇒ v × 2, `none ⇒ 0 }기 [1, `none, 3]`` | `[2, 0, 6]` | SPEC | §4.8 (null policies: absence is a variant) | |
| K20 | ``{ `some v ⇒ v } `none`` | `!type` | DERIVED | §4.8, D23.5 | `none is not covered |
| K21 | ``{ `small ⇒ 1, other ⇒ 0 }기 (Tier기 [0, `none])`` | `` [1, `none] `` | DECIDED | D68, §17.5 | an absent key passes through |
| K22 | ``{ `a ⇒ 1, _ ⇒ 0 }`` | `!type` | DECIDED | D20 | a function is not a value |
| K23 | `{price ⇒ price × 1.1} 10` | `11.0` | SPEC | §7.8 (named parameters) | the one-arm literal |
| K24 | `3 {a, b ⇒ a - b} 1` | `2` | SPEC | §7.8 | |
| K25 | `{a, b ⇒ a} 1` | `!type` | DECIDED | D68 | it takes two arguments |
| K26 | `{a, b, c ⇒ a} 1` | `!syntax` | SPEC | D24.4 (value arity caps at two) | |
| K27 | `{a ⇒ x + a} 1` | `!syntax` | DECIDED | D68, §7.8 | name x as a parameter |
| K28 | `{x ⇒ x + 1} 1` | `2` | DERIVED | §7.8 | a parameter may be named x |
| K29 | ``{ `a ⇒ 1, `none ⇒ 0, _ ⇒ 2 } `none`` | `0` | DECIDED | D68, §17.5 | a `none arm takes absence beside other keys |
| K30 | ``{ `small ⇒ 1, `none ⇒ 0, other ⇒ 2 }기 (Tier기 [0, `none, 2])`` | `[1, 0, 2]` | DECIDED | D68 | beside an enum's keys too |
| K33 | ``{ `small ⇒ 1, `none ⇒ 0 } ([Tier 0, `none][1])`` | `!type` | DECIDED | D68, D23.5 | an absent Tier is still a Tier: the arms must cover it |
| K34 | ``{ `small ⇒ 1, `none ⇒ 0, _ ⇒ 2 } ([Tier 0, `none][1])`` | `0` | DECIDED | D68 | covered by the else arm |
| K35 | ``{ `true ⇒ 1, `none ⇒ 0 } ([true, `none][1])`` | `!type` | DECIDED | D68 | Bool too: `false has no arm |
| K36 | ``{ `a ⇒ 1, `none ⇒ 0 } ([`a, `none][1])`` | `!type` | DECIDED | D68, D23.5 | an absent Sym still needs an else arm |
| K37 | ``{ `some v ⇒ v, `none ⇒ 2.5 }기 [1, 2]`` | `[1.0, 2.0]` | DECIDED | D91 | every arm's type counts, run or not: Floats, as K38 |
| K38 | `깊 2.5 [1, 2]` | `[1.0, 2.0]` | DECIDED | D64 | 깊's type is the one the array and the fill share, whatever is present |
| K39 | ``{ `some v ⇒ v, `none ⇒ 0 }기 ([`none, `none] + 0.5)`` | `[0.0, 0.0]` | DECIDED | D91 | no present cell, still the array's Float, as K40 |
| K40 | `깊 0 ([`none, `none] + 0.5)` | `[0.0, 0.0]` | DECIDED | D64 | |
| K41 | ``{ `some v ⇒ v, `none ⇒ 0 }기 [1.5, `none]`` | `[1.5, 0.0]` | DERIVED | D87 | the same as `깊 0 [1.5, `none]`: an Int fill in a Float array with a present cell |
| K42 | ``({ `some v ⇒ v, `none ⇒ 2.5 }기 [9007199254740993]) - 9007199254740992`` | `[0.0]` | DECIDED | D91 | the literal makes the Int a Float, rounded, as 깊 does (K43) |
| K43 | `(깊 2.5 [9007199254740993]) - 9007199254740992` | `[0.0]` | DECIDED | D64 | 깊 makes it a Float, rounded |
| K44 | ``{ `small ⇒ 1, `medium ⇒ 2, `large ⇒ 3 }기 ({ `some v ⇒ v, `none ⇒ `other }기 (Tier기 [0]))`` | `!type` | DECIDED | D91 | the literal gives Syms, as 깊 does (K45), and open Syms need an else arm |
| K45 | ``{ `small ⇒ 1, `medium ⇒ 2, `large ⇒ 3 }기 (깊 `other (Tier기 [0]))`` | `!type` | DECIDED | D64 | 깊 makes a Sym, and open Syms need an else arm |
| K46 | ``{ `a ⇒ 1, k ⇒ k } `b`` | `!type` | DECIDED | D91, §4.8 | an Int arm and a Sym arm have no one result type |
| K47 | ``{ `true ⇒ 1, `false ⇒ 2.5 }기 [true, true]`` | `[1.0, 1.0]` | DECIDED | D91 | the `false arm never runs, and its Float still counts |
| K48 | ``{ `some v ⇒ v × 2, `none ⇒ 0 }기 [1, `none, 3]`` | `[2, 0, 6]` | DERIVED | D91 | an arm whose type its form does not give (v × 2) adds nothing; the rest meet as before |
| K49 | ``{ `true ⇒ [1], `false ⇒ [2.5] } true`` | `[1.0]` | DECIDED | D91 | an array literal's type counts too |
| K50 | ``{ `some ⇒ {v ⇒ v}, `none ⇒ 0 }기 ([`none, `none] + 0.5)`` | `[0.0, 0.0]` | DECIDED | D91 | a named identity gives back its value, as `some v ⇒ v` does |
| K51 | ``{ `some v ⇒ v, `none ⇒ `fallback } `none`` | `` `fallback `` | DECIDED | D91 | a bare `none has only a default type, which yields to the arms', as `깊 `fallback `none` |
| K52 | ``{ `some v ⇒ v, `none ⇒ `fallback }기 [1, `none]`` | `!type` | DECIDED | D91 | an Int array's type is real: no one type, as `깊 `fallback [1, `none]` |
| K31 | `3 {x, b ⇒ x - b} 1` | `2` | SPEC | §7.8 (named parameters) | every parameter is bound |
| K32 | ``{ `a ⇒ 1, _ ⇒ 0, } `a`` | `1` | SPEC | §7.8 (trailing comma legal) | |

## Y. Try (§17.6)

| id | expression | expected | status | source | note |
| --- | --- | --- | --- | --- | --- |
| Y1 | `(?{1 ÷ x}) 4` | `` `ok 0.25 `` | SPEC | §17.6 (`Try F` returns `ok v) | |
| Y2 | `(?{1 ÷ x}) 0` | `` `err `domain `` | SPEC | §17.6, §17.3 | |
| Y3 | `(?{1 ÷ x})기 [1, 0, 4]` | `` [`ok 1.0, `err `domain, `ok 0.25] `` | SPEC | §17.6 ("errors became data, per row") | |
| Y4 | `{1 ÷ x}기 [1, 0, 4]` | `!domain` | SPEC | §17.6 ("one bad row: the whole signal errors") | |
| Y5 | ``{ `ok v ⇒ v, `err k ⇒ 0 }기 ((?{1 ÷ x})기 [1, 0, 4])`` | `[1.0, 0.0, 0.25]` | SPEC | §17.6 (consumption is dispatch) | |
| Y6 | ``{ `ok ⇒ {x}, `err ⇒ {-1} } ((?{1 ÷ x}) 0)`` | `-1` | DECIDED | D68, D70 | function arms take the payload |
| Y7 | ``{ `ok v ⇒ 1, `err k ⇒ { `domain ⇒ 2, _ ⇒ 3 } k } ((?{1 ÷ x}) 0)`` | `2` | SPEC | §17.4 (branch on the kind) | |
| Y8 | ``{ `ok v ⇒ 1, `err k ⇒ { `domain ⇒ 2 } k } ((?{1 ÷ x}) 0)`` | `!type` | SPEC | §17.3 (Kind is non-exhaustive) | needs an else arm |
| Y9 | ``{ `ok v ⇒ v } ((?{1 ÷ x}) 2)`` | `!type` | DERIVED | D23.5 | `err is not covered |
| Y10 | ``(?{x + `a}) 1`` | `!type` | DECIDED | D70, §17.9 | a type error is not caught |
| Y11 | `(?산) [3, 1, 2]` | `` `ok [1, 2, 3] `` | DECIDED | D70 | a Result holds an array |
| Y12 | `?{1 ÷ x} 0` | `` `err `domain `` | DECIDED | D70 | `?` binds to the function after it |
| Y13 | `Kind 0` | `!type` | DECIDED | D70 | a non-exhaustive enum has no decoder |
