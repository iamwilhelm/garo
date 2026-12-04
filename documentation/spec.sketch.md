Good. Now we can stop hand-waving and make the idea precise.

The language should not merely be “Korean-flavored syntax.” That would be shallow. The interesting move is to make **three different layers of Korean structure correspond to three different layers of computation**:

**jamo composition → operator construction**
**relative-clause syntax → dataset/query pipelines**
**topic-comment sentences → reactive dependency declarations**

That gives you a language that is not just written in Korean, but whose **grammar mirrors the structure of array/dataflow computation**.

I’ll sketch a mini-language. Let’s call it **결** for now, because it suggests grain, pattern, and flow.

---

# 1. Core design goals

The language should optimize for four things.

First, **array-first semantics**. Scalars are just rank-0 arrays. Most primitives are bulk operations.

Second, **declarative pipeline syntax**. Korean grammar is good at describing what a result is derived from, not merely what to do step by step.

Third, **incremental / reactive execution**. A declaration should mean a maintained relationship unless explicitly forced.

Fourth, **glyph-level compositionality**. A Hangul syllable should be a structured operator, not an arbitrary keyword.

So the language has three layers:

* **syllable operators**: compact array transforms like APL primitives
* **noun phrases**: deferred dataset descriptions, like query pipelines
* **sentences**: maintained dependency rules

---

# 2. Semantic model

Every expression denotes one of these:

* a **value**: scalar, vector, matrix, tensor, table
* a **collection description**: deferred query over a dataset
* a **maintained signal**: a reactive derived value
* an **effectful sink**: display, save, emit, notify

Evaluation defaults to **lazy for collection descriptions** and **incremental for sentence-level declarations**.

That is the first important constraint. You do **not** want eager execution everywhere, because then the Korean-relative-clause syntax loses its natural fit.

---

# 3. The three grammatical layers

## Layer 1: operator syllables

Each operator syllable has this shape:

**초성** (choseong, "initial consonant") = operator family
**중성** (jungseong, "vowel") = axis / flow / orientation
**종성** (jongseong, "final consonant") = reducer / modifier / mode

Formally:

```text
Op ::= Initial Vowel [Final]
```

Interpret it as roughly:

```text
Op(data) = Mode(Axis(Family, data))
```

Not every combination is valid. That is crucial. Like real Hangul phonotactics, the language should permit only meaningful combinations.

## Layer 2: noun phrases

A Korean-style modified noun phrase denotes a **deferred collection**.

```text
[Clause Clause ...] Noun
```

Example shape:

```text
[배송된]        [비싼]       주문
[baesong-doen]  [bissan]     jumun
[shipped-PAST]  [expensive]  orders
[MODIFIER]      [MODIFIER]   NOUN
```

This does not yet “run.” It denotes the set of shipped expensive orders.

## Layer 3: topic-comment declarations

A sentence declares a maintained relationship.

```text
Topic은 Comment이다           Topic-TOPIC Comment is         (pure maintained equality)
Topic은 Comment를 계산한다     Topic-TOPIC Comment-OBJ compute (derived computation)
Topic은 Comment를 보인다       Topic-TOPIC Comment-OBJ display (display sink)
```
은 (eun) = topic marker, 이다 (ida) = “is” copula, 를 (reul) = object marker,
계산한다 (gyesan-handa) = “computes”, 보인다 (boinda) = “displays”

This means “as for X, Y is derived/displayed/emitted.”

This is your reactive / incremental layer.

---

# 4. The operator system

Now we need a concrete, minimal algebra. Keep it small. If you make it huge, it becomes a bad clone of APL with Korean paint.

## 4.1 Initial consonants: operator families

Use the initial consonant to define the broad computational family.

| Initial | Family                             | Meaning                                    |
| ------- | ---------------------------------- | ------------------------------------------ |
| ㅇ       | identity / selection               | pass through, reference, pick              |
| ㄱ       | map / elementwise transform        | apply pointwise                            |
| ㄴ       | filter / mask                      | select subset                              |
| ㄷ       | fold / reduce                      | collapse dimension                         |
| ㄹ       | scan / accumulate                  | prefix/incremental accumulation            |
| ㅁ       | shape                              | reshape, flatten, transpose-like shape ops |
| ㅂ       | broadcast / expand / pairwise lift | align shapes                               |
| ㅅ       | ordering / grouping                | sort, partition, group                     |
| ㅈ       | join / zip / relational combine    | combine collections                        |
| ㅎ       | window / neighborhood / local      | rolling, stencil, local aggregation        |

That is already enough to express a lot.

## 4.2 Vowels: axis / orientation / flow

Use vowel geometry to define how the operator flows over data.

| Vowel | Geometric intuition | Computational meaning                   |
| ----- | ------------------- | --------------------------------------- |
| ㅣ     | vertical stroke     | elementwise / per-item                  |
| ㅡ     | flat line           | flatten / whole extent                  |
| ㅏ     | rightward           | operate across last axis / row-wise     |
| ㅓ     | leftward            | operate across first axis / column-wise |
| ㅗ     | upward              | outer / cross / expand upward in rank   |
| ㅜ     | downward            | inner / pairwise / contract             |
| ㅐ     | split               | each-group / partitioned                |
| ㅔ     | bridged             | aligned / by-key / matched              |
| ㅢ     | layered             | ranked / per-rank / nested              |

This is the part that makes the script non-arbitrary. The vowel should depict **how the data is traversed or shaped**.

## 4.3 Final consonants: reducer / modifier / mode

Use the final consonant as the closing semantic slot: how the family+axis action is finalized.

| Final | Meaning                          |
| ----- | -------------------------------- |
| none  | default behavior for that family |
| ㄱ     | max / greatest / top             |
| ㄴ     | min / least                      |
| ㄷ     | sum / accumulate total           |
| ㄹ     | product / concatenate / chain    |
| ㅁ     | count / size                     |
| ㅂ     | boolean / predicate mode         |
| ㅅ     | stable / sorted / grouped mode   |
| ㅇ     | mean / normalized / centered     |
| ㅈ     | index / arg / position           |
| ㅎ     | windowed / approximate / relaxed |

Not all finals make sense for all initials. For example, a shape operator with a “sum” final may be nonsense. That is fine. Invalid combinations should be rejected.

---

# 5. Example operator syllables

Now we can define some concrete ones.

## 5.1 Reduction family

Because `ㄷ` means reduce:

* **닫** = reduce along last axis with sum
* **닥** = reduce along last axis with max
* **단** = reduce along last axis with min
* **담** = reduce along last axis with count
* **덩** = reduce along first axis with mean
* **등** = reduce whole flattened extent with mean

Examples:

```text
닫 M
```

means row-sum if the last axis is row-oriented.

```text
닥 M
```

means row-max.

```text
등 M
```

means overall mean over all elements.

## 5.2 Scan family

Because `ㄹ` means scan:

* **랗** = prefix sum along last axis
* **락** = running max along last axis
* **란** = running min along last axis
* **렁** = prefix mean along first axis
* **릉** = full cumulative over flattened order

## 5.3 Filter family

Because `ㄴ` means select/filter:

* **닙** = elementwise predicate filter
* **냅** = groupwise filter
* **넵** = key-aligned filter
* **눕** = pairwise predicate screen

But here you have to be careful: filter needs a predicate argument. So it is better to treat these as operators that accept a predicate clause.

For example:

```text
[가격이       100보다    큰]     주문
[gagyek-i     100-boda   keun]   jumun
[price-SUBJ   100-than   big]    orders
[PREDICATE CLAUSE............]   NOUN

→ "orders where price is greater than 100"
```

already denotes a filtered collection. So the `ㄴ` family may be more useful for lower-level masks than for human-facing syntax.

## 5.4 Shape family

Because `ㅁ` means shape:

* **믈** = flatten / ravel
* **맣** = transpose-like axis flip
* **맹** = normalize shape / pad-align
* **멜** = reshape by specification

## 5.5 Ordering/grouping family

Because `ㅅ` means sort/group:

* **삭** = sort descending by default axis
* **산** = sort ascending / least-first order
* **샘** = group and count
* **셍** = group and mean
* **섯** = stable partition

## 5.6 Join family

Because `ㅈ` means combine:

* **젱** = keyed mean join
* **젣** = keyed sum join
* **젠** = keyed min join
* **족** = outer/top match
* **줍** = zipped pairwise combine

You can see the risk already: if you try to lexicalize too many combinations manually, this becomes opaque. Better to define the **algebra** and let valid combinations be computed, with docs showing the most common idioms.

---

# 6. Surface grammar

Now the sentence-level syntax.

## 6.1 Nouns and values

Nouns denote named collections, tensors, or signals. In a real Garo program, these
could be Korean words, but in this spec we use English for readability:

```text
orders, revenue, users, matrix, temperature
```

## 6.2 Relative clauses denote deferred queries

General form:

```text
Clause ::= Expr-는(neun) | Expr-은(eun) | Expr-ㄴ(n) | Expr-을(eul) | Expr-ㄹ(l)
NP ::= Clause* Noun
```

Interpretation (these are Korean relative clause endings):

* `-는` (neun): ongoing / present filter or transform
* `-은/-ㄴ` (eun/n): completed / materialized / already-derived subset
* `-을/-ㄹ` (eul/l): potential / future / pending target

Examples:

```text
배송된       주문
baesong-doen jumun
shipped-PAST orders
→ "shipped orders" — orders for which shipped(order) is true
```

```text
서울에     사는       사용자
seoul-e    sa-neun    sayongja
Seoul-LOC  live-REL   users
→ "users living in Seoul" — users filtered by lives_in(user, Seoul)
```

```text
정렬된          행렬
jeongryeol-doen haengryeol
sorted-PAST     matrix
→ "sorted matrix" — matrix after sort-transform has been applied
```

These are lazy descriptions until consumed by a sentence or forcing operator.

## 6.3 Topic-comment declarations

General form:

```text
Decl ::= Topic 은(eun) Comment 이다(ida)
       | Topic 은(eun) Comment 를(reul) 계산한다(gyesan-handa)
       | Topic 은(eun) Comment 를(reul) 보인다(boinda)
       | Topic 은(eun) Comment 를(reul) 저장한다(jeojang-handa)
```

Interpretation:

* `이다` (ida, "is"): pure maintained equality
* `계산한다` (gyesan-handa, "computes"): derived computation
* `보인다` (boinda, "displays"): display sink
* `저장한다` (jeojang-handa, "stores"): materialized sink

Examples:

```text
total_revenue은 [shipped된] orders.amount 합이다.
             -TOP       -PAST          sum-is

→ total_revenue := maintain(sum(shipped_orders.amount))
```

```text
dashboard는 recent orders count를 보인다.
         -TOP                   -OBJ displays

→ dashboard subscribes to: display(count(recent_orders))
```

## 6.4 Particles as argument-role markers

This is where Korean becomes useful computationally.

| Particle      | Romanization | Computational role                        |
| ------------- | ------------ | ----------------------------------------- |
| 은/는 (eun/neun) | TOPIC        | source topic / maintained context         |
| 이/가 (i/ga)     | SUBJ         | produced subject / focal result           |
| 을/를 (eul/reul) | OBJ          | direct operand / consumed collection      |
| 에 (e)          | LOC          | target location / key space / index space |
| 에서 (eseo)      | SOURCE       | source location / origin grouping         |
| 로/으로 (ro/euro) | METHOD       | axis / method / conversion mode           |
| 와/과 (wa/gwa)   | CONJ         | join / paired dependency                  |
| 의 (ui)         | POSS         | field access / projection                 |

Examples:

```text
matrix를 rows로 닫한다
      -OBJ  -METHOD r.sum-do

→ reduce_sum(matrix, axis=rows) — 닫(dat) is Garo operator: reduce+trailing-axis+sum
```

```text
orders를 users와 젣한다
      -OBJ     -CONJ k.sum.join-do

→ keyed_sum_join(orders, users) — 젣(jet) is Garo operator: combine+keyed+sum
```

```text
revenue.monthly 합
                sum

→ sum(group_by(revenue, month)) — field projection plus grouped sum
```

---

# 7. Core expression forms

Here is a practical minimal grammar.

```ebnf
Program      := Statement*

Statement    := Decl "."
              | Sink "."
              | Assign "."

Decl         := Name TopicParticle Expr Copula
              | Name TopicParticle Expr VerbCompute

Assign       := Name "=" Expr

Sink         := Expr VerbShow
              | Expr VerbStore

Expr         := NounPhrase
              | Op Expr
              | Expr FieldAccess
              | Expr Particle Expr Verb
              | "(" Expr ")"
              | Literal

NounPhrase   := Modifier* Noun

Modifier     := Expr RelEnding

FieldAccess  := "의"(ui, POSS) Name

Op           := HangulOp                         -- a Garo syllable operator

TopicParticle := "은"(eun) | "는"(neun)            -- TOPIC markers
Copula       := "이다"(ida, "is")
VerbCompute  := "계산한다"(gyesan-handa, "computes")
VerbShow     := "보인다"(boinda, "displays")
VerbStore    := "저장한다"(jeojang-handa, "stores")
RelEnding    := "는"(neun) | "은"(eun) | "ㄴ"(n) | "을"(eul) | "ㄹ"(l)
```

This is intentionally hybrid. Purely natural syntax will get ambiguous fast. You need a little discipline.

---

# 8. Semantics of common patterns

## 8.1 Pure array transform

```text
matrix를 rows로 닫한다
     -OBJ    -METHOD r.sum-do
```

Desugars to:

```text
닫(matrix, axis=rows)       — 닫 = reduce+trailing-axis+sum
```

## 8.2 Deferred query (Korean grammar demonstration)

```text
[배송된]      [비싼]       주문
[shipped-PAST] [expensive]  orders
```

Desugars to:

```text
orders |> filter(shipped) |> filter(expensive)
```

Still lazy.

## 8.3 Maintained declaration

```text
total_revenue은 [shipped된] orders.amount 합이다.
             -TOP       -PAST           sum-is
```

Desugars to a maintained signal:

```text
total_revenue := maintain(sum(map(.amount, filter(shipped, orders))))
```

## 8.4 Sink

```text
total_revenue를 보인다.
             -OBJ displays
```

Desugars to a subscription/display sink.

---

# 9. A small standard library of nouns and verbs

You cannot make this feel natural without a narrow verb inventory.

## Field projection

Use `의` (ui, POSS — field access):

```text
orders.amount       — 주문의 금액 (jumun-ui geum-aek) in full Korean
users.city          — 사용자의 도시 (sayongja-ui dosi)
matrix.col_count    — 행렬의 열수 (haengryeol-ui yeolsu)
```

## Common relational verbs

These are Korean verbs used in the readable/literate mode of Garo:

| Korean                       | Meaning        |
| ---------------------------- | -------------- |
| 고른다 (goreunda)              | filter/select  |
| 합한다 (habhanda)              | sum            |
| 센다 (senda)                   | count          |
| 묶는다 (mukkneunda)            | group          |
| 정렬한다 (jeongryeol-handa)    | sort           |
| 잇는다 (inneunda)              | join           |
| 바꾼다 (bakkunda)              | map/transform  |
| 펼친다 (pyeolchinda)           | flatten/expand |
| 줄인다 (jurinda)               | reduce         |
| 보인다 (boinda)                | display        |
| 저장한다 (jeojang-handa)       | materialize    |

These coexist with syllable operators. The syllables are for terse expert code. The verbs are for readability and teaching.

---

# 10. Example programs

Now let’s make it concrete.

## Example 1: total revenue

```text
total_revenue은 [shipped된] orders.amount 합이다.
             -TOP       -PAST            sum-is
total_revenue를 보인다.
             -OBJ displays
```

→ maintain total_revenue as sum of shipped orders' amounts, then display it.

## Example 2: active Seoul users (Korean grammar demonstration)

This example uses full Korean to show how relative clauses stack:

```text
서울에     사는     최근       접속한           사용자는         활성사용자이다.
Seoul-LOC  live-REL recently   connected-PAST   users-TOPIC     active_users-is
→ "users who live in Seoul and recently connected are active_users"
```

```text
active_users count를 보인다.
                  -OBJ displays
```

Interpretation:
```text
active_users = users |> filter(lives_in_seoul) |> filter(recently_active)
display(count(active_users))
```

## Example 3: matrix row sums with compact operator

```text
row_sums은 닫 matrix 이다.        — 닫(dat) = reduce+trailing-axis+sum
        -TOP r.sum        -is
row_sums를 보인다.
        -OBJ displays
```

→ `row_sums = row_sum(matrix)` — here `닫` acts as a prefix operator.

## Example 4: running total

```text
cumulative_revenue은 랗 revenue 이다.     — 랗(rat) = scan+trailing-axis+sum
                  -TOP p.sum        -is
```

→ `cumulative_revenue = prefix_sum(revenue)`

## Example 5: grouped revenue by month

```text
monthly_revenue은 orders를 month로 묶은    amount.합 이다.
               -TOP     -OBJ     -METHOD group-PAST sum  -is
```

묶은 (mukk-eun) = "grouped" (past form of 묶는다, "to group")

→ `monthly_revenue = group_by(orders, month) |> sum(.amount)`

Later you can introduce a compact grouped operator syllable if it is common enough.

---

# 11. Reactive and incremental semantics

This is the part that matters most for your interests.

A declaration of the form:

```text
X은 Y 이다.       — "X-TOPIC Y is" — X is maintained as Y
 -TOP   -is
```

does **not** mean assign once. It means:

```text
maintain X as the current value of Y
```

So every top-level declaration creates a node in a dependency graph.

Example:

```text
shipping_revenue은 [shipped된] orders.amount 합이다.
                -TOP       -PAST            sum-is
avg_order_amount은 shipping_revenue를 order_count로 나눈       값이다.
                -TOP               -OBJ           -METHOD divide-PAST value-is
```

나눈 (na-nun) = "divided" (past form of 나누다, "to divide")

This creates maintained nodes:

```text
orders -> shipped_orders -> shipping_revenue -> avg_order_amount
```

Updates propagate incrementally if the runtime can derive deltas.

That means the language is naturally closer to:

* spreadsheets
* FRP
* differential dataflow / DBSP-like maintained views

than to one-shot scripts.

## 11.1 Default evaluation strategy

* noun phrases: lazy relational descriptions
* syllable operators on arrays: eager inside a derived node, unless fused
* declarations: maintained incrementally
* sinks: subscribed to maintained nodes

## 11.2 Delta semantics

Each primitive should define a delta rule where possible.

Examples:

* sum: additive delta
* count: ±1 updates
* max/min: requires maintained structure or recomputation
* grouped aggregations: per-key delta maintenance
* joins: incremental relational delta

That is where the language could become genuinely novel instead of just pretty.

---

# 12. Typing

Keep the type system simple at first.

Base kinds (Korean type names with English equivalents):

* `수` (su) — number
* `불` (bul) — boolean
* `문자` (munja) — string
* `배열[T, shape]` (baeyeol) — Array[T, shape]
* `집합[T]` (jiphap) — Collection[T]
* `표[Schema]` (pyo) — Table[Schema]
* `신호[T]` (sinho) — Signal[T], maintained reactive value

Particles and verbs can constrain expected kinds.

Examples:

* `의` (ui, POSS) expects record/table field access
* `묶는다` (mukkneunda, "group") expects keyable collection
* `닫` (dat, Garo: reduce+trailing-axis+sum) expects numeric array
* `보인다` (boinda, "display") accepts any displayable signal/value

You do not want full natural-language ambiguity. Types help prune parses.

---

# 13. Validity rules for syllable operators

This is essential. Otherwise the language becomes a gimmick.

Define validity as:

```text
valid(initial, vowel, final) iff
  family(initial) admits axis(vowel)
  and family(initial) admits mode(final)
  and combination has defined semantics
```

Examples:

* `ㄷ + ㅏ + ㄷ` valid: row-sum reduction
* `ㄷ + ㅗ + ㄷ` valid if outer/expand reduction semantics exist
* `ㅁ + ㅏ + ㄷ` maybe invalid if “shape + row + sum” is incoherent
* `ㅈ + ㅣ + ㄱ` valid if “elementwise join with max resolution” exists

The compiler should say not just “invalid operator,” but why the composition is semantically ill-formed.

That mirrors your original instinct: not every jamo combination should be allowed computationally.

---

# 14. Two syntactic modes

You should almost certainly support both.

## 14.1 Literate / readable mode

More Korean-like, explicit verbs, good for notebook-style work.

```text
total_revenue은 [shipped된] orders.amount 합이다.
             -TOP       -PAST            sum-is
```

## 14.2 Dense expert mode

More APL-like, compact operator syllables.

```text
total_revenue은 닫 [shipped된] orders.amount 이다.
             -TOP r.sum     -PAST            -is
```

Or even:

```text
total_revenue = 닫([shipped된] orders.amount)
                r.sum       -PAST
```

This dual-mode design matters. Otherwise newcomers drown and experts get bored.

---

# 15. Compilation model

A plausible compilation pipeline:

1. **Parse Korean-like syntax** into a typed AST
2. **Lower noun phrases** into relational/dataflow pipelines
3. **Lower syllable ops** into primitive array algebra nodes
4. **Build dependency graph** from topic-comment declarations
5. **Choose execution strategy**:

   * eager array kernel
   * incremental maintained view
   * stream sink
6. **Fuse adjacent transforms** where possible

This could target:

* a relational incremental runtime
* a tensor runtime
* or a hybrid notebook/dataflow engine

That hybrid target is actually the interesting part for you.

---

# 16. A tiny initial spec, version 0.1

Here is what I would actually implement first, instead of fantasizing.

## Data kinds

* scalars
* vectors/matrices
* tables

## Operator initials

* `ㄱ` map
* `ㄷ` reduce
* `ㄹ` scan
* `ㅁ` shape
* `ㅅ` group/sort
* `ㅈ` join

## Vowels

* `ㅣ` elementwise
* `ㅡ` whole / flattened
* `ㅏ` last-axis
* `ㅓ` first-axis
* `ㅐ` grouped
* `ㅔ` keyed/aligned

## Finals

* none default
* `ㄱ` max
* `ㄴ` min
* `ㄷ` sum
* `ㅁ` count
* `ㅇ` mean

## Supported sentences

* `X은 Y 이다.`          — X-TOPIC Y is (maintained equality)
* `X은 Y를 계산한다.`     — X-TOPIC Y-OBJ compute (derived)
* `Y를 보인다.`           — Y-OBJ display (sink)

## Supported noun phrase modifiers

* predicate-relative clauses only
* field access with `의` (ui, POSS)
* grouping with `~로 묶은` (~ro mukk-eun, "grouped by ~ via METHOD")

That is enough to build something real.

---

# 17. Example v0.1 program

Literate mode:
```text
shipped_orders은 [shipped된] orders 이다.
              -TOP       -PAST       -is
shipping_revenue은 shipped_orders.amount 합이다.
                -TOP                    sum-is
avg_shipping_revenue은 shipping_revenue를 shipped_orders count로 나눈     값이다.
                    -TOP               -OBJ                  -METHOD divide-PAST value-is
shipping_revenue를 보인다.
                -OBJ displays
avg_shipping_revenue를 보인다.
                    -OBJ displays
```

나눈 (na-nun) = "divided", 값 (gap) = "value"

Dense operator version:
```text
shipped_orders은 [shipped된] orders 이다.
shipping_revenue은 닫 shipped_orders.amount 이다.       — 닫(dat) = reduce+trailing+sum
avg_shipping_revenue은 shipping_revenue / 담 shipped_orders 이다.  — 담(dam) = reduce+trailing+count
shipping_revenue를 보인다.
avg_shipping_revenue를 보인다.
```

Here `담` (dam) denotes count along default axis (reduce+trailing-axis+count).

---

# 18. The hard questions you should not dodge

This is where most language sketches become unserious.

The real questions are:

How much natural Korean do you actually want?
Too much, and parsing becomes messy theater.

Should syllable operators be learned as a strict algebra or as a bag of idioms?
If the latter, it collapses into arbitrary notation.

What is the primary runtime: arrays, relations, or maintained signals?
You probably want relations + arrays + incremental signals, but that is a real implementation burden.

Are noun phrases values or queries?
They should be queries by default, or else the relative-clause idea is wasted.

What are the update semantics for max/min/grouped joins?
That is where the runtime becomes technically serious.

---

# 19. My blunt critique

The strongest part of the idea is **not** “Korean programming language.” That framing is too shallow.

The strongest part is this:

**Use Hangul syllable structure as a compact operator algebra, and use Korean topic/relative-clause grammar as a syntax for maintained query pipelines.**

That is a real idea. It is not just localization.

But the language becomes interesting only if it is grounded in an actual computational niche:

* incremental view maintenance
* reactive notebooks
* array-relational hybrid pipelines

Without that, it is a clever art project.

With that, it could become a genuinely novel notation for maintained dataflow.

The next thing worth doing is to define a **small formal core calculus** for 10–15 operators and show 5 example programs lowered into a dependency graph.

================

You can do it, but only if you stop thinking of Hangul syllables as “characters that happen to contain three slots” and start treating them as a **typed operator lattice**.

That is the real move.

The naive version is:

* initial = operator
* vowel = axis
* final = reducer

The better version is:

* **initial = operator family**
* **vowel = traversal / shape relation**
* **final = completion mode**

Then a valid syllable is not an arbitrary mnemonic. It is a **well-typed composition**.

So the goal is not “300–400 primitives” in the sense of a giant bag of builtins. The goal is:

**a finite space of legal operator forms generated from a small algebra.**

That is much better.

---

# 1. The core idea: syllables as a product type

A Hangul operator block has this abstract form:

```text
Op = Family × Flow × Mode
```

Where:

* `Family` comes from the initial consonant
* `Flow` comes from the vowel
* `Mode` comes from the final consonant, or lack of one

So one syllable is a compact encoding of:

```text
what kind of operation?
over what structural relation?
finished in what way?
```

That is already richer than most APL glyphs, which are mostly atomic.

---

# 2. A workable family system

You do not want all 19 initials active at first. That is too unconstrained. Start with 8–10 families.

## Initial consonants = operator families

| Initial | Family  | Meaning                         |
| ------- | ------- | ------------------------------- |
| ㄱ       | map     | pointwise transform             |
| ㄴ       | select  | filter, mask, choose            |
| ㄷ       | reduce  | collapse a dimension            |
| ㄹ       | scan    | prefix / cumulative             |
| ㅁ       | shape   | reshape, flatten, transpose     |
| ㅂ       | lift    | broadcast, align, expand        |
| ㅅ       | order   | sort, rank, group, partition    |
| ㅇ       | id/ref  | identity, projection, reference |
| ㅈ       | combine | zip, join, pair, merge          |
| ㅎ       | local   | window, neighborhood, stencil   |

That is already enough to cover a lot of array and relational work.

---

# 3. Vowels should not mean “rows vs columns” only

That would be too narrow. You want the vowel slot to describe a more general notion:

**how the operation relates to structure.**

## Vowels = flow / traversal / structural relation

| Vowel | Meaning                          |
| ----- | -------------------------------- |
| ㅣ     | elementwise / per item           |
| ㅡ     | whole extent / flattened         |
| ㅏ     | trailing axis / right-associated |
| ㅓ     | leading axis / left-associated   |
| ㅗ     | outer / cross / expand rank      |
| ㅜ     | inner / pairwise / contract      |
| ㅐ     | partitioned / per-group          |
| ㅔ     | aligned / keyed / matched        |
| ㅢ     | ranked / nested / shape-aware    |

This is much stronger than “ㅏ means rows.” It lets the same operator family generalize across arrays, tables, grouped data, and joins.

---

# 4. Finals should be completion modes, not just reducers

If finals are only sum/max/min, the system becomes too reduction-centric. Better:

## Finals = completion mode

| Final | Meaning                          |
| ----- | -------------------------------- |
| none  | family default                   |
| ㄱ     | greatest / max / top             |
| ㄴ     | least / min / bottom             |
| ㄷ     | total / additive / accumulate    |
| ㄹ     | chained / concatenated / product |
| ㅁ     | counted / sized                  |
| ㅂ     | boolean / predicate              |
| ㅅ     | stable / grouped / ordered       |
| ㅇ     | normalized / mean / centered     |
| ㅈ     | indexed / arg / position         |
| ㅎ     | relaxed / approximate / windowed |

Now the same family+flow pair can finish in different ways.

---

# 5. This gives you a grid, not a bag

Suppose you use:

* 10 families
* 9 flows
* 11 modes

That gives a theoretical space of:

```text
10 × 9 × 11 = 990
```

possible syllabic operators.

Obviously most should be invalid.

If only 30–40% are meaningful, you still get roughly:

```text
300–400 legal operators
```

which is the number I was pointing at.

But again: these are not 300 unrelated primitives. They are 300 **generated forms** from a consistent lattice.

That is the important distinction.

---

# 6. What makes a syllable valid?

A syllable is valid only if:

```text
Family admits Flow
and Family×Flow admits Mode
```

So validity is type-driven.

For example:

## Valid

`ㄷ + ㅏ + ㄷ`

* reduce
* trailing axis
* additive total

This is a perfectly coherent operator: sum over the last axis.

## Valid

`ㄹ + ㅓ + ㄱ`

* scan
* leading axis
* running max

Also coherent.

## Invalid

`ㅁ + ㅗ + ㄷ`

* shape
* outer / cross
* additive total

This is probably nonsense unless you explicitly define “shape expansion then sum-shape metadata,” which you probably should not.

So the language needs a legality table.

---

# 7. Example lattice for one family

Take `ㄷ = reduce`.

Now apply different vowels and finals.

## Reduce family: `ㄷ`

| Op     | Meaning                       |
| ------ | ----------------------------- |
| 디      | reduce elementwise default    |
| 듣      | reduce whole by sum           |
| 득      | reduce whole by max           |
| 든      | reduce whole by min           |
| 담      | reduce trailing axis by count |
| 닫      | reduce trailing axis by sum   |
| 닥      | reduce trailing axis by max   |
| 단      | reduce trailing axis by min   |
| 덛      | reduce leading axis by sum    |
| 덕      | reduce leading axis by max    |
| 던      | reduce leading axis by min    |
| 대ㄷ-ish | grouped sum                   |
| 데ㅇ-ish | keyed mean                    |
| 둗      | inner contraction by sum      |
| 둑      | inner contraction by max      |
| 둔      | inner contraction by min      |

Some of these surface syllables need choosing that respects actual Hangul composition, but the abstract grid is clear.

That one family alone can yield 15–30 useful operators.

---

# 8. Another family: `ㄹ = scan`

## Scan family

| Op       | Meaning                                |
| -------- | -------------------------------------- |
| 릳        | elementwise cumulative additive update |
| 랗        | trailing-axis prefix sum               |
| 락/락-like | trailing-axis running max              |
| 란        | trailing-axis running min              |
| 럳        | leading-axis prefix sum                |
| 른        | flattened cumulative min               |
| 릇        | flattened cumulative total             |
| 랻        | grouped cumulative sum                 |
| 렝        | keyed incremental mean                 |
| 룯        | pairwise cumulative contraction        |

This family is especially interesting for your notebook/runtime interests because scans are where incremental semantics become visible.

---

# 9. Another family: `ㅅ = order/group`

## Order family

| Op | Meaning                            |
| -- | ---------------------------------- |
| 시  | per-item ordering key              |
| 산  | trailing-axis ascending order      |
| 삭  | trailing-axis descending/top order |
| 선  | leading-axis ascending             |
| 샘  | grouped count                      |
| 셍  | keyed mean by group                |
| 솟  | outer partitioning                 |
| 슷  | flattened stable order             |

This starts to bridge arrays and relational/grouped data.

---

# 10. Another family: `ㅈ = combine`

This is where array algebra meets relational algebra.

## Combine family

| Op     | Meaning                         |
| ------ | ------------------------------- |
| 지      | zip elementwise                 |
| 줃      | inner pairwise additive combine |
| 준      | inner pairwise min combine      |
| 죽      | inner pairwise max combine      |
| 잳      | grouped combine by key total    |
| 잰      | grouped combine by key min      |
| 젱      | keyed combine by mean           |
| 조ㅅ-ish | outer cross stable combine      |
| 제ㅈ-ish | keyed positional join           |

This family is dangerous because it can balloon into ad hoc join semantics. You need discipline here.

---

# 11. The key constraint: each family should have a law

If these are real operators, they must obey algebraic laws. Otherwise the whole thing is decorative.

For example:

## Reduce law

If `ㄷ` is reduce, then for compatible mode `m`:

```text
ㄷ(v,m) : Array[a] -> Summary[a]
```

and should satisfy something like:

```text
reduce(mode, concat(x,y)) = combine(mode, reduce(x), reduce(y))
```

for associative modes.

## Scan law

`ㄹ` should correspond to prefixing the associated reduce.

## Shape law

`ㅁ` should preserve element count unless explicitly padding/truncating.

## Lift law

`ㅂ` should preserve pointwise semantics under shape alignment.

If you do not define these laws, you do not have an operator algebra. You have a font trick.

---

# 12. A practical legality matrix

Here is the sort of thing you would actually implement.

## Family × Flow legality

| Family \ Flow |  ㅣ |  ㅡ |  ㅏ |  ㅓ |  ㅗ |  ㅜ |  ㅐ |  ㅔ |  ㅢ |
| ------------- | -: | -: | -: | -: | -: | -: | -: | -: | -: |
| ㄱ map         |  ✓ |  ~ |  ✓ |  ✓ |  ✓ |  ✓ |  ✓ |  ✓ |  ✓ |
| ㄴ select      |  ✓ |  ~ |  ✓ |  ✓ |  ~ |  ✓ |  ✓ |  ✓ |  ~ |
| ㄷ reduce      |  ~ |  ✓ |  ✓ |  ✓ |  ~ |  ✓ |  ✓ |  ✓ |  ✓ |
| ㄹ scan        |  ~ |  ✓ |  ✓ |  ✓ |  ~ |  ~ |  ✓ |  ✓ |  ✓ |
| ㅁ shape       |  ~ |  ✓ |  ✓ |  ✓ |  ✓ |  ✓ |  ~ |  ~ |  ✓ |
| ㅂ lift        |  ✓ |  ~ |  ✓ |  ✓ |  ✓ |  ✓ |  ~ |  ✓ |  ✓ |
| ㅅ order       |  ✓ |  ✓ |  ✓ |  ✓ |  ~ |  ~ |  ✓ |  ✓ |  ✓ |
| ㅇ ref         |  ✓ |  ✓ |  ✓ |  ✓ |  ~ |  ~ |  ✓ |  ✓ |  ✓ |
| ㅈ combine     |  ✓ |  ~ |  ~ |  ~ |  ✓ |  ✓ |  ✓ |  ✓ |  ✓ |
| ㅎ local       |  ✓ |  ~ |  ✓ |  ✓ |  ✓ |  ~ |  ✓ |  ✓ |  ✓ |

`~` means maybe, but only with special meaning.

Then each valid cell gets a smaller Mode compatibility table.

This is how you systematically get a few hundred valid operators.

---

# 13. How this differs from APL

APL glyphs are mostly primitive atoms plus operators like `/` and `\`.

Your Hangul design would instead make **many operators internally factored**.

APL style:

```text
+/   sum reduce
⌈/   max reduce
+\   prefix sum
```

Hangul style:

```text
닫   trailing-axis additive reduce
닥   trailing-axis max reduce
랗   trailing-axis additive scan
```

So what APL expresses by **composing two glyphs**, Hangul could often express by **one structured glyph**.

That is actually interesting. It is not merely cosmetic.

---

# 14. Where this becomes genuinely strong

The best use is not scalar math. It is **mixed array-relational work**.

Because some vowels like `ㅐ` and `ㅔ` can naturally mean:

* per-group
* keyed / aligned

That gives you operators that sit between:

* APL array algebra
* SQL group-by / join
* incremental maintained views

For example:

* grouped sum
* keyed mean
* aligned broadcast
* per-group running max

APL does not natively wear those relational distinctions on its face. Your system could.

That is one genuinely novel angle.

---

# 15. A tiny concrete starter set

If you were serious, I would not start with 300. I would start with 24–36 handpicked legal operators.

For example:

## Reduce

* 닫 = sum trailing axis
* 닥 = max trailing axis
* 단 = min trailing axis
* 덛 = sum leading axis
* 덕 = max leading axis
* 던 = min leading axis
* 듣 = sum whole extent
* 득 = max whole extent
* 든 = min whole extent
* 등 = mean whole extent

## Scan

* 랗 = prefix sum trailing axis
* 럳 = prefix sum leading axis
* 릇 = cumulative flattened sum

## Shape

* 믈 = flatten
* 맏 = transpose
* 맹 = normalize shape

## Order/group

* 산 = ascending sort trailing axis
* 삭 = descending/top order trailing axis
* 샘 = grouped count
* 셍 = grouped mean

## Combine

* 지 = zip elementwise
* 줃 = inner additive combine
* 젣 = keyed additive join
* 젱 = keyed mean join

## Lift

* 비 = broadcast elementwise
* 뱌/배-like = trailing-axis broadcast
* 벵 = keyed aligned lift

Now you have a real micro-language rather than a fantasy taxonomy.

---

# 16. The sharpest critique

The seductive mistake is to think “wow, Hangul gives me hundreds of operators.” No. Hangul gives you a **design space**.

The question is whether users can infer meaning from the structure.

If `ㄷ` always means reduce, `ㅏ` always means trailing axis, and `ㄷ` (final) always means additive total, then `닫` is learnable.

If the meanings drift, the language becomes unreadable immediately.

So the real requirement is:

**compositional predictability must dominate mnemonic cleverness.**

That is the whole game.

---

# 17. The strongest form of the idea

The most interesting version is this:

* initials encode **what kind of computation**
* vowels encode **how structure is traversed**
* finals encode **what semantic closure is taken**
* Korean noun phrases encode **deferred datasets**
* Korean topic-comment sentences encode **maintained dependencies**

That gives you one language spanning:

* arrays
* grouped tables
* incremental views
* reactive displays

In other words, not “Korean APL,” but something closer to:

**a Hangul-encoded array-relational incremental calculus**

That is a much better claim.

---

# 18. What I would do next

The right next step is not more brainstorming. It is to choose:

* 6 families
* 6 flows
* 6 modes

for a 216-cell space, then mark exactly which 40 are legal, and give each a denotational type signature and one law.

That will tell you very quickly whether this is a real notation system or just an attractive metaphor.

If you want, I’ll do that next: a **v0 operator table with 40 legal syllables, signatures, laws, and example programs**.

=============

Good. Now we can test whether this is a language or just a mood board.

I’ll define a **v0 core** with:

* **6 families**
* **6 flows**
* **6 modes**
* about **40 legal syllables**
* rough **type signatures**
* a few **algebraic laws**
* a handful of **example programs**

I am going to keep this biased toward your actual interests: **arrays + grouped tables + incremental/reactive computation**. If we optimize for “cute Hangul coverage,” the design gets worse.

---

# 1. Core semantic model

The language has three main semantic domains:

`Value`
: scalar, vector, matrix, tensor, record

`Collection[T]`
: deferred collection/table/query of `T`

`Signal[T]`
: maintained reactive/incremental value of `T`

Most operators work on `Array[T]` or `Collection[T]`.
Top-level declarations produce `Signal[T]`.

---

# 2. The v0 operator lattice

We will use:

## 2.1 Families (initial consonants)

| Initial | Family  | Meaning                           |
| ------- | ------- | --------------------------------- |
| ㄱ       | map     | pointwise transform               |
| ㄴ       | select  | filter / choose / mask            |
| ㄷ       | reduce  | collapse dimension / aggregate    |
| ㄹ       | scan    | cumulative / prefix / incremental |
| ㅅ       | order   | sort / group / partition          |
| ㅈ       | combine | zip / join / align                |

These six are enough. Leave shape/local/broadcast for v0.2.

---

## 2.2 Flows (vowels)

| Vowel | Meaning                  |
| ----- | ------------------------ |
| ㅣ     | elementwise / per-item   |
| ㅡ     | whole extent / flattened |
| ㅏ     | trailing axis            |
| ㅓ     | leading axis             |
| ㅐ     | grouped / per-partition  |
| ㅔ     | keyed / aligned          |

This is the right level of abstraction.
Do **not** hardcode “rows” and “columns.” Use leading/trailing axis so it generalizes.

---

## 2.3 Modes (final consonants)

| Final | Meaning                 |
| ----- | ----------------------- |
| none  | default family behavior |
| ㄱ     | max / top               |
| ㄴ     | min / bottom            |
| ㄷ     | additive / total        |
| ㅁ     | count / size            |
| ㅇ     | mean / normalized       |

This is intentionally small.
You do not yet need boolean/index/stable modes.

---

# 3. Denotational intuition

A syllable means:

`Family(Flow, Mode?)`

So for example:

`닫`
= `Reduce(TrailingAxis, Additive)`

`샘`
= `Order(Grouped, Count)`

`젣`
= `Combine(Keyed, Additive)`

This is the first compositional sanity check: the user should be able to guess roughly what a syllable does from its parts.

---

# 4. Type families

We need a minimal set of core type schemas.

## Arrays

`Array[T, Shape]`

Examples:

* `Array[Num, [n]]`
* `Array[Num, [m,n]]`

## Collections

`Collection[T]`

Examples:

* `Collection[Order]`
* `Collection[User]`

## Grouped collections

`Grouped[K, V]`

Conceptually a collection partitioned by key.

## Signals

`Signal[T]`

Maintained derived value.

---

# 5. Legal operator table

Now the actual set.

## 5.1 ㄱ = map family

Default meaning: apply a transform.

| Op | Meaning                      | Type sketch                                        |
| -- | ---------------------------- | -------------------------------------------------- |
| 기  | elementwise map              | `(T→U) → Array[T,s] → Array[U,s]`                  |
| 그  | whole-map / flatten-then-map | `(Array[T,s]→U) → Array[T,s] → U`                  |
| 가  | trailing-axis map            | `(Array[T,a]→U) → Array[T,s+a] → Array[U,s]`       |
| 거  | leading-axis map             | `(Array[T,a]→U) → Array[T,a+s] → Array[U,s]`       |
| 개  | grouped map                  | `(Collection[T]→U) → Grouped[K,T] → Collection[U]` |
| 게  | keyed align-map              | `(A,B→C) → Keyed[A] → Keyed[B] → Keyed[C]`         |

These are higher-order. In practice, many user-facing phrases will supply Korean predicate/verb clauses instead of lambdas.

---

## 5.2 ㄴ = select family

Default meaning: choose subset.

| Op | Meaning                                             | Type sketch                                          |
| -- | --------------------------------------------------- | ---------------------------------------------------- |
| 니  | elementwise filter/mask                             | `Array[Bool,s] → Array[T,s] → Array[T,*]`            |
| 느  | whole-select / choose one summary-satisfying object | `(Array[T,s]→Bool) → Array[T,s] → Array[T,s]?`       |
| 나  | trailing-axis filter                                | `(Array[T,a]→Bool) → Array[T,s+a] → Array[T,*+a]`    |
| 너  | leading-axis filter                                 | `(Array[T,a]→Bool) → Array[T,a+s] → Array[T,*+s]`    |
| 내  | grouped filter                                      | `(Collection[T]→Bool) → Grouped[K,T] → Grouped[K,T]` |
| 네  | keyed filter/alignment retain                       | `Keyed[A] → Keyed[B] → Keyed[(A,B)]`                 |

The keyed version starts to look join-like. That is okay; boundaries blur.

---

## 5.3 ㄷ = reduce family

Default meaning: collapse.

| Op | Meaning                  | Type sketch                                              |
| -- | ------------------------ | -------------------------------------------------------- |
| 듣  | sum over whole extent    | `Array[Num,s] → Num`                                     |
| 득  | max over whole extent    | `Array[Ord,s] → T`                                       |
| 든  | min over whole extent    | `Array[Ord,s] → T`                                       |
| 듬  | count over whole extent  | `Array[T,s] → Nat`                                       |
| 등  | mean over whole extent   | `Array[Num,s] → Num`                                     |
| 닫  | sum over trailing axis   | `Array[Num,s+a] → Array[Num,s]`                          |
| 닥  | max over trailing axis   | `Array[Ord,s+a] → Array[T,s]`                            |
| 단  | min over trailing axis   | `Array[Ord,s+a] → Array[T,s]`                            |
| 담  | count over trailing axis | `Array[T,s+a] → Array[Nat,s]`                            |
| 당  | mean over trailing axis  | `Array[Num,s+a] → Array[Num,s]`                          |
| 덛  | sum over leading axis    | `Array[Num,a+s] → Array[Num,s]`                          |
| 덕  | max over leading axis    | `Array[Ord,a+s] → Array[T,s]`                            |
| 던  | min over leading axis    | `Array[Ord,a+s] → Array[T,s]`                            |
| 덤  | count over leading axis  | `Array[T,a+s] → Array[Nat,s]`                            |
| 덩  | mean over leading axis   | `Array[Num,a+s] → Array[Num,s]`                          |
| 댇  | grouped sum              | `Grouped[K,Num] → Collection[(K,Num)]`                   |
| 댁  | grouped max              | `Grouped[K,T] → Collection[(K,T)]`                       |
| 댄  | grouped min              | `Grouped[K,Num] → Collection[(K,Num)]`                   |
| 댐  | grouped count            | `Grouped[K,T] → Collection[(K,Nat)]`                     |
| 댕  | grouped mean             | `Grouped[K,Num] → Collection[(K,Num)]`                   |
| 덷  | keyed additive collapse  | `Keyed[Num] → Num` or `Keyed[K,Num]→Collection[(K,Num)]` |
| 덴  | keyed min collapse       | `Keyed[Num] → Num` or `Keyed[K,Num]→Collection[(K,Num)]` |
| 뎅  | keyed mean collapse      | `Keyed[K,Num]→Collection[(K,Num)]`                       |

This family is already doing a lot of work. Good.

---

## 5.4 ㄹ = scan family

Default meaning: cumulative version of compatible reduce.

| Op | Meaning                              | Type sketch                       |
| -- | ------------------------------------ | --------------------------------- |
| 릇  | cumulative sum whole flattened order | `Array[Num,s] → Array[Num,s]`     |
| 륵  | cumulative max whole order           | `Array[Ord,s] → Array[T,s]`       |
| 른  | cumulative min whole flattened order | `Array[Ord,s] → Array[Ord,s]`     |
| 랗  | prefix sum trailing axis             | `Array[Num,s+a] → Array[Num,s+a]` |
| 락  | running max trailing axis            | `Array[Ord,s+a] → Array[T,s+a]`   |
| 란  | running min trailing axis            | `Array[Ord,s+a] → Array[Ord,s+a]` |
| 랑  | running mean trailing axis           | `Array[Num,s+a] → Array[Num,s+a]` |
| 럳  | prefix sum leading axis              | `Array[Num,a+s] → Array[Num,a+s]` |
| 럭  | running max leading axis             | `Array[Ord,a+s] → Array[T,a+s]`   |
| 런  | running min leading axis             | `Array[Ord,a+s] → Array[Ord,a+s]` |
| 랻  | grouped cumulative sum               | `Grouped[K,Num] → Grouped[K,Num]` |
| 렌  | grouped cumulative min               | `Grouped[K,Num] → Grouped[K,Num]` |
| 렝  | grouped cumulative mean              | `Grouped[K,Num] → Grouped[K,Num]` |

This family matters because it connects naturally to incremental computation.

---

## 5.5 ㅅ = order family

Default meaning: reorder, partition, group.

| Op | Meaning                                | Type sketch                                 |
| -- | -------------------------------------- | ------------------------------------------- |
| 시  | per-item ordering / rank key transform | `(T→Ord) → Array[T,s] → Array[Ord,s]`       |
| 스  | whole sort default                     | `Array[T,s] → Array[T,s]`                   |
| 산  | ascending sort trailing axis           | `Array[Ord,s+a] → Array[T,s+a]`             |
| 삭  | descending/top sort trailing axis      | `Array[Ord,s+a] → Array[T,s+a]`             |
| 선  | ascending sort leading axis            | `Array[Ord,a+s] → Array[T,a+s]`             |
| 석  | descending sort leading axis           | `Array[Ord,a+s] → Array[T,a+s]`             |
| 샘  | group and count                        | `Collection[(K,V)] → Collection[(K,Nat)]`   |
| 생  | group and mean                         | `Collection[(K,Num)] → Collection[(K,Num)]` |
| 셈  | keyed partition count                  | `Keyed[K,V] → Collection[(K,Nat)]`          |
| 셍  | keyed partition mean                   | `Keyed[K,Num] → Collection[(K,Num)]`        |

This family does double duty: ordering for arrays and grouping for collections.

---

## 5.6 ㅈ = combine family

Default meaning: combine two structures.

| Op | Meaning                         | Type sketch                                                   |
| -- | ------------------------------- | ------------------------------------------------------------- |
| 지  | zip elementwise                 | `Array[A,s] → Array[B,s] → Array[(A,B),s]`                    |
| 즈  | whole combine default           | `(Array[A,s],Array[B,s])→C`                                   |
| 자  | combine along trailing axis     | shape-aware pairwise combine                                  |
| 저  | combine along leading axis      | shape-aware pairwise combine                                  |
| 재  | grouped combine                 | `Grouped[K,A] → Grouped[K,B] → Grouped[K,(A,B)]`              |
| 제  | keyed align/join                | `Collection[(K,A)] → Collection[(K,B)] → Collection[(K,A,B)]` |
| 젣  | keyed additive join-aggregate   | `Collection[(K,Num)]×Collection[(K,Num)]→Collection[(K,Num)]` |
| 젠  | keyed min join-aggregate        | `Collection[(K,Ord)]×Collection[(K,Ord)]→Collection[(K,Ord)]` |
| 젱  | keyed mean join-aggregate       | same shape with mean                                          |
| 즉  | choose greater in keyed combine | keyed max-resolve merge                                       |
| 즘  | count-preserving keyed merge    | keyed union-count-like                                        |

This one is the weakest conceptually and easiest to screw up. Keep it narrow.

---

# 6. Count check

That gives us roughly 44 operators, depending on whether you keep a couple of the shakier combine variants.

That is enough for a v0.

---

# 7. Algebraic laws

Now the important part: this must obey laws, or it is nonsense.

## 7.1 Reduce / scan correspondence

For compatible modes:

`last(랗 x) = 닫 x`    — last of prefix-sum = trailing-axis sum
`last(락 x) = 닥 x`    — last of running-max = trailing-axis max
`last(란 x) = 단 x`    — last of running-min = trailing-axis min
`last(럳 x) = 덛 x`    — last of leading-prefix-sum = leading-axis sum

In words: scan ends in reduce. (랗=rat, 닫=dat, 락=rak, 닥=dak, 란=ran, 단=dan, 럳=reot, 덛=deot)

---

## 7.2 Associative reduce law

For additive/max/min modes:

`듣(x ++ y) = 듣(x) ⊕ 듣(y)`    — 듣(deut) = reduce+whole+sum

where `⊕` is the corresponding summary combiner:

* `+` for sum
* `max` for max
* `min` for min

Grouped versions obey the same law per key.

---

## 7.3 Grouped reduction distributes over partition

If `groupBy(k, xs) = G`, then:

`댇 G = mapValues(듣, G)`    — 댇(daet) = grouped sum, 듣(deut) = whole sum
`댐 G = mapValues(듬, G)`    — 댐(daem) = grouped count, 듬(deum) = whole count

This keeps grouped reduction definitionally tied to whole reduction.

---

## 7.4 Map / reduce fusion

For suitable `f` and additive reduction:

`닫 (기 f x)` can fuse into a single kernel. — 닫(dat)=r.sum, 기(gi)=elementwise map

Semantically it is still:
`reduce_sum(map(f, x))`

But the runtime is allowed to fuse.

---

## 7.5 Keyed combine compatibility

If `제 A B = J`, then: — 제(je) = keyed align/join

`keys(J) = keys(A) ∩ keys(B)`
for inner keyed join semantics.

If you want outer joins later, add a new mode, don’t overload this.

---

## 7.6 Sort idempotence

`산(산 x) = 산 x`    — 산(san) = ascending sort trailing axis
`선(선 x) = 선 x`    — 선(seon) = ascending sort leading axis

Obvious, but worth stating.

---

# 8. Surface syntax

Now the language around the operators.

---

## 8.1 Expressions

```ebnf
Expr :=
    Name
  | Literal
  | Op Expr
  | Expr Field
  | ModifiedNoun
  | Expr BinParticle Expr Verb
  | "(" Expr ")"
```

---

## 8.2 Modified nouns

Korean-style relative clauses denote deferred queries.

```ebnf
ModifiedNoun := Modifier* Noun
Modifier     := PredicateClause RelEnding
RelEnding    := "는"(neun) | "은"(eun) | "ㄴ"(n)    -- Korean relative clause endings
```

Examples (Korean grammar demonstrations):

`[배송된] orders` — shipped-PAST orders = "shipped orders"
`[서울에 사는] users` — Seoul-LOC live-REL users = "users living in Seoul"
`[최근 구매한] customers` — recently purchase-PAST customers = "recently purchasing customers"

최근 (choegeun) = "recently", 구매한 (gumae-han) = "purchased"

These are lazy collection descriptions.

---

## 8.3 Declarations

```ebnf
Decl :=
    Name TopicParticle Expr "이다"(ida, "is")
  | Name TopicParticle Expr "를"(reul, OBJ) "계산한다"(gyesan-handa, "compute")
  | Expr "를"(reul, OBJ) "보인다"(boinda, "display")
```

Examples:

`total_revenue은 [shipped된] orders.amount 합이다.` — total_revenue = sum(shipped_orders.amount)
`row_sums은 닫 matrix 이다.` — row_sums = reduce_sum(matrix)
`total_revenue를 보인다.` — display(total_revenue)

Each declaration creates or consumes a `Signal`.

---

# 9. Desugaring examples

## Example 1

`row_sums은 닫 matrix 이다.`

Desugars to:

`row_sums := maintain(닫(matrix))`    — 닫(dat) = reduce+trailing-axis+sum

If `matrix : Signal[Array[Num,[m,n]]]`, then

`row_sums : Signal[Array[Num,[m]]]`

---

## Example 2

`total_revenue은 [shipped된] orders.amount 합이다.`

Desugars to roughly:

`total_revenue := maintain(sum(project(.amount, filter(shipped, orders))))`

or in operator-ish form:

`total_revenue := maintain(듣(기 .amount ([shipped된] orders)))`
— 듣(deut) = reduce+whole+sum, 기(gi) = map+elementwise

---

## Example 3

`monthly_revenue은 orders를 month로 묶은 amount.합 이다.`
묶은 (mukk-eun) = "grouped"

Desugars to:

`monthly_revenue := maintain(grouped_sum(groupBy(month, project(.amount, orders))))`

which might later be rendered with `댇` (daet, grouped sum).

---

# 10. Example programs

Now a few concrete ones.

---

## 10.1 Matrix row sums and row maxes

```text
row_sums은 닫 matrix 이다.       — 닫(dat) = reduce+trailing+sum
row_maxes는 닥 matrix 이다.      — 닥(dak) = reduce+trailing+max
row_sums를 보인다.                — display(row_sums)
row_maxes를 보인다.               — display(row_maxes)
```

---

## 10.2 Running total over a vector

```text
cumulative_revenue은 랗 revenue_vector 이다.    — 랗(rat) = scan+trailing+sum
cumulative_revenue를 보인다.
```

---

## 10.3 Active users by city

```text
active_users는 [최근 접속한] users 이다.
            -TOP recently connected-PAST  -is
active_users_by_city는 active_users를 city로 묶은    count 이다.
                    -TOP            -OBJ   -METHOD group-PAST    -is
active_users_by_city를 보인다.
```

묶은 (mukk-eun) = "grouped", 최근 접속한 (choegeun jeopsok-han) = "recently connected"

A more operator-heavy version might lower grouped count to `샘` (saem) later.

---

## 10.4 Revenue by month

```text
shipped_orders은 [shipped된] orders 이다.
monthly_revenue은 shipped_orders.amount를 month로 묶은    합 이다.
                                      -OBJ    -METHOD group-PAST sum -is
monthly_revenue를 보인다.
```

This is the kind of sentence Korean handles nicely: topic/comment plus modified noun phrases.

---

## 10.5 Join users with orders

Dense version:
```text
order_user_pairs은 orders과 users를 제한다.     — 제(je) = combine+keyed+join
                        -CONJ     -OBJ je-do
order_user_pairs를 보인다.
```

Readable version:
```text
order_user_pairs은 orders를 users와 잇는다.
                        -OBJ     -CONJ join-do
```

잇는다 (inneunda) = "joins". The surface language should allow both.

---

# 11. Reactive semantics

This is where the design becomes worth caring about.

A declaration like:

`total_revenue은 [shipped된] orders.amount 합이다.`

means:

* build a dependency graph node for `total_revenue`
* subscribe it to changes in `orders`
* maintain it incrementally where possible

So if a new shipped order arrives, `total_revenue` updates by delta addition, not full recompute.

Likewise:

`cumulative_revenue은 랗 revenue_vector 이다.`  — 랗(rat) = scan+trailing+sum

means the runtime should update the cumulative signal when the vector changes, potentially incrementally depending on edit locality.

This is not just syntax sugar. The syntax is tuned to **standing relationships**, not one-shot procedures.

---

# 12. Where this maps to your interests

This design is strongest when interpreted as:

* **APL-like array kernels** for dense transforms
* **SQL-like grouped/keyed queries** for collections
* **FRP/DBSP-like maintained views** for top-level declarations

That triad is actually coherent.

What is still weak is the boundary between arrays and tables. You would need either:

* explicit collection/array conversion operators, or
* a unified model where tables are keyed collections of records and arrays are ordinal-keyed collections.

That is probably the right long-term move.

---

# 13. What is still missing

Several things.

First, no real treatment yet of **shape operators**.
You will want transpose, reshape, flatten, broadcast.

Second, no treatment of **boolean/predicate mode**.
That matters for masks and filtering.

Third, combine/join semantics are still underspecified.
This is the sloppiest part of the current sketch.

Fourth, no explicit formalization of **relative clauses as query ASTs**.
Right now I am describing them informally, but a true spec would define them as compositional predicates over collections.

Fifth, no Unicode/input-method story.
If you ever wanted this to be usable, input friction matters more than aesthetics.

---

# 14. My criticism of the current v0

The strongest part is the `ㄷ/ㄹ/ㅅ` region:

* reduce
* scan
* order/group

These are coherent and useful.

The weakest part is `ㅈ` combine. It is too easy to invent ad hoc meanings there. You should probably cut it down hard in a first prototype.

Also, `ㄴ` select is semantically redundant with Korean relative clauses, which already do a lot of filtering work. That means one of two things is true:

* either `ㄴ` should become a lower-level mask/select operator for arrays only, or
* you should reduce its prominence in the surface language

That is exactly the kind of tension you want to discover now rather than later.

---

# 15. The likely better v0

If I were tightening this for an actual prototype, I would bias toward:

* `ㄷ reduce`
* `ㄹ scan`
* `ㅁ shape`
* `ㅅ group/order`
* `ㅇ project/reference`

and let Korean relative clauses handle most selection/filtering.

That would make the language less symmetric, but more honest.

The cleanest first demo might be:

* matrix analytics
* grouped revenue queries
* maintained dashboard cells

not “general-purpose programming language.”

That narrower claim is much stronger.

---

# 16. The next worthwhile artifact

The right next step is not more ideation. It is one of these two:

Either define a **formal core calculus**:

* syntax
* static typing
* small-step or denotational semantics
* delta semantics for maintained nodes

Or define a **worked notebook** with 10 examples:

* matrix row sums
* grouped count
* keyed mean
* cumulative sum
* joined table
* reactive dashboard cell updates

The second is better for testing whether the notation actually helps.

The real question is not whether the operator lattice is clever.
It is whether, after ten examples, the structure feels **predictable** rather than merely novel.
