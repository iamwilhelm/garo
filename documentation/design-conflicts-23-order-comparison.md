# #23 Comparison — Bare-Form Operand Order: Current vs Flipped

Side-by-side rewrite of real spec code in both conventions, to decide #23 by eye
rather than by argument. Companion to item #23 of the slate-and-sprite doc "Design queue"
(formerly `design-conflicts.md`).

**Current (function-reading):** the bare syllable is a *function*; its function
operand comes AFTER, glued (`다+`, `기f`), Haskell-curry style. Value parameters
and data follow rightward.

**Flipped (modifier-reading):** the bare syllable is a *modifier*; its function
operand comes BEFORE, glued (`+다`, `f기`), BQN/`~` style. Value parameters and
data still follow rightward. Final-bearing forms (`긱 0`, `학 3`, `첟 key`) are
unchanged.

Gluing convention in both: single-token operands (math symbols, identifiers,
blocks) glue to the syllable; composed operands (`닫.당`) sit adjacent with a
space, binding by precedence (value-binding > compose > formation > application).

## Glyph reminders used on this page

| Glyph | Slots | Meaning |
|---|---|---|
| 다 / 라 / 기 / 니 / 사 / 하 / 처 / 제 / 보 / 터 | bare (no final) | reduce / scan / map / filter / sort / window / group / join / lift / generate — each needs a function operand |
| 닫 / 닥 / 당 / 담 | ㄷ reduce + ㅏ + final | row sum / max / mean / count (complete) |
| 랃 | scan + sum | prefix sum |
| 긱 0 | map + clamp-below | ReLU at 0 (value param) |
| 복 | lift + extend policy | takes a function operand despite its final |
| 첟 / 첨 / 삭 / 님 5 | group-sum / group-count / sort-desc / take-N | complete forms |
| ×~ | ASCII self-modifier | square (operand already on the LEFT today) |

---

## A. Primitive bare forms

```
meaning                        CURRENT              FLIPPED
reduce rows by +               다+ matrix           +다 matrix
reduce rows by max             다⌈ matrix           ⌈다 matrix
scan by +                      라+ data             +라 data
map f                          기f data             f기 data
map square (block)             기{x × x} data       {x × x}기 data
map with named param           기{p ⇒ p × 1.1} ps   {p ⇒ p × 1.1}기 ps
filter above 100               니{x > 100} data     {x > 100}니 data
reduce by custom binary        다{x + y} matrix     {x + y}다 matrix
sort by comparator             사f data             f사 data
join by f (infix)              A 제f B              A f제 B
window fn, size 3              하f 3 data           f하 3 data
group + apply f per group      처f key data         f처 key data
generate 10 elements by f      터f 10               f터 10
lift (bare)                    보 f A B             f보 A B
lift extend-then-add           복 + A B             +복 A B
lift extend-then-sum-merge     복 졷 A B            졷복 A B      ← Hangul-Hangul glue
```

## B. Modifier stacking — the unification case

Map the square function over data, where "square" is itself built by a modifier:

```
CURRENT   기 ×~ data        — prefix modifier (기) wrapping a postfix-modified fn (×~)
                              two modifier systems, two directions
FLIPPED   ×~기 data         — × then ~ then 기: one uniform leftward modifier chain
                              read left-to-right: "times — self — map"
```

This is the clearest structural win for the flip: today `~` binds left while bare
syllables bind right; flipped, every operator-builder in the language binds left.

## C. The §6 laws that change

```
Map-reduce fusion
  CURRENT   닫 (기f data)  =  다f data
  FLIPPED   닫 (f기 data)  =  f다 data

Map-map fusion
  CURRENT   기g (기f data)  =  기(g.f) data
  FLIPPED   g기 (f기 data)  =  (g.f)기 data

Filter-filter fusion
  CURRENT   니g (니f data)  =  니{f(x) and g(x)} data
  FLIPPED   g니 (f니 data)  =  {f(x) and g(x)}니 data

Max-of-mapped fusion
  CURRENT   닥 (기f data)  =  다{max(f(x), y)} data
  FLIPPED   닥 (f기 data)  =  {max(f(x), y)}다 data

Group-reduce correspondence (with the #7 identity-partition fix)
  CURRENT   기 닫 (처{x} key data)  =  첟 key data
  FLIPPED   닫 기 (({x}처 key data))… better glued:  닫기 ({x}처 key data)  =  첟 key data
```

**Note the last row.** A syllable operand glued to 기 produces a two-syllable
Hangul compound: 닫기. In real Korean, verb + 기 is the *nominalizer* (닫기 =
"closing" — the act of closing, as a noun). So `닫기` literally reads as "the
summing" — a derived function named as a noun. The flip accidentally reproduces
genuine Korean derivational morphology, but *only* for 기 (map); `+다` has no such
reading. Decide whether that's a delightful coincidence or a misleading one —
readers of Korean will strongly parse 닫기 as one word.

## D. The §6 laws that DON'T change (most of them)

No bare forms → identical in both conventions:

```
산.산 data = 산 data                sort idempotence
맛.맛 data = data                   reverse involution
닫 (A ++ B) = (닫 A) + (닫 B)      sum distributes
last (랃 data) = 닫 data           scan-reduce
data[샂 data] = 산 data            grade correspondence
당 = (닫 ÷ 담)                     mean decomposition (train)
(닫.×~ ÷ 담) - ×~.당               variance (train + compose + ~)
A 젝 B = B 젝 A                    combine commutativity
```

Roughly 80% of §6 is untouched — the flip is narrower than it first appears.

## E. Dense pipeline

Sum of squares of the positive elements (RTL expression mode):

```
CURRENT   닫 기{x × x} 니{x > 0} data
FLIPPED   닫 {x × x}기 {x > 0}니 data
```

Scan the flipped line: every unit *ends* in Hangul — `…기`, `…니` — the
ASCII→Hangul boundary delimits units. In the current line the Hangul *starts* each
unit and the ASCII trailing edge (`…}` `…0}`) abuts the next unit's Hangul.
Which rhythm does your eye segment faster?

The same computation in sentence mode:

```
CURRENT   data를 니{x > 0} 하고 기{x × x} 하고 닫한다
FLIPPED   data를 {x > 0}니 하고 {x × x}기 하고 닫한다
```

## F. Readable / particle mode — unchanged

The 로-marked method already precedes the verb; both conventions produce the same
sentence:

```
BOTH      matrix를 +로 다한다          — "matrix-OBJ, by +, reduce-do"
```

The flip makes dense mode *converge* toward this (`+로 다한다` ↔ `+다`); the
current order diverges from it (`+로 다한다` ↔ `다+`).

And the §9.15.1 worked example (revenue by region) uses only final-bearing forms +
particles — **identical in both conventions**:

```
BOTH      [customer의 tier가 `enterprise인] orders를
            customer의 region로 첟하고
            amount를 닫하고
            total로 삭한다.
```

Sentence-mode relational code is essentially untouched by #23.

## G. Hairy cases — where each convention needs care

```
Composed operand for map
  CURRENT   기 닫.당 rows            — space needed; 기 grabs the maximal fn to its right
  FLIPPED   닫.당 기 rows            — trailing bare 기 after a space; easy to misread
            (닫.당)기 rows           — parens variant; heavier but unambiguous

Window sandwich (function + value param + data)
  CURRENT   하f 3 data               — syllable, fn, size, data
  FLIPPED   f하 3 data               — fn, syllable, size, data
            (both are sandwiches; neither obviously wins)

Lift with syllable operand
  CURRENT   복 졷 A B                — spaced; two Hangul in a row either way
  FLIPPED   졷복 A B                 — glued compound; or spaced 졷 복
```

## H. Assessment summary

| Dimension | Current (function-reading) | Flipped (modifier-reading) |
|---|---|---|
| Consistency with `~` combinator | two directions coexist | unified: all builders bind left (`×~기`) |
| Relation to readable mode | diverges from `+로 다한다` | converges (glued 로-phrase) |
| Haskell/Elm curry familiarity | matches (`map f xs`) | foreign |
| Dense-mode uniformity | one rule: head-initial everywhere | two categories, BQN-style |
| Unit boundaries in dense code | ragged ASCII trailing edge | units end in Hangul (self-delimiting) |
| Korean morphology | none | 기-nominalizer bonus; risk: 닫기 reads as one word |
| Composed operands | needs space + maximal-grab rule | trailing modifier easy to miss; may want parens |
| Migration cost | zero | every bare-form example + ~20% of §6 laws |

**Eyeball prompts:** (1) In section E, which dense line do you segment faster?
(2) In section C, does `f다` read as one unit or a typo? (3) In section G, does the
trailing `기` in `닫.당 기` get lost? (4) Does `닫기`-as-Korean-word help or hurt?
