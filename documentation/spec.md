> **MIRROR SNAPSHOT (2026-12-10).** The canonical, actively-edited spec is the
> slate-and-sprite doc titled **"Garo Spec"** (body sha256 0a98ee6e…). This file is a
> git-tracked mirror captured after the D14–D131 sweeps (see spec.decisions.md and
> the SnS doc "Design queue"). Edit the SnS doc, not this file; refresh this mirror when
> committing spec-affecting decisions.

# 가로 (Garo) Language Specification — v0.1

## 0. Notation Conventions

This spec contains three kinds of text that use Korean script. They serve different purposes
and are formatted differently to avoid confusion.

### Korean language examples

When demonstrating how Korean grammar works (to motivate a design choice), examples appear
with interlinear glossing: the Korean text, a word-by-word English translation with grammatical annotations, and a natural English reading.

```
배송된         비싼          주문
baesong-doen   bissan        jumun
shipped-PAST   expensive     orders
[MODIFIER]     [MODIFIER]    [NOUN]

→ "shipped expensive orders"
```

Grammatical role abbreviations:

- `SUBJ` — subject marker (이/가, i/ga)
- `OBJ` — object marker (을/를, eul/reul)
- `TOPIC` — topic marker (은/는, eun/neun)
- `LOC` — location (에, e)
- `METHOD` — method/axis (로, ro)
- `CONJ` — conjunction (와/과, wa/gwa)
- `POSS` — possessive/field access (의, ui)
- `REL` — relative clause ending (는/은/ㄴ, neun/eun/n)
- `PAST` — past tense marker

### Garo code

Garo operator syllables are written in Hangul and always accompanied by an English reading
showing the three-slot decomposition:

```
닫   — Garo operator: reduce + trailing-axis + sum
닫 M — row-sum of M
```

**Variable names are always English.** Even though real Garo programs could use Korean
nouns as identifiers, all examples in this spec use English names for readability. Korean
appears in Garo code examples only for:

- **Garo operators** (syllable operators like 닫, 닥, 란) — these are Hangul by design

- **Structural keywords** (particles and verb endings like 은, 를, 이다) — these are the
  grammatical skeleton of the language

  Example Garo program:

```
total_revenue은 닫 shipped_orders.amount 이다.
              -TOP r.sum                 -is

→ total_revenue := maintain(reduce_sum(shipped_orders.amount))
```

### English pseudocode

Desugared or equivalent expressions in English use standard programming notation:

```
total_revenue := maintain(reduce_sum(shipped_orders.amount))
```

### General rules

- **All Hangul in the spec has an English translation nearby.** If you see Hangul without a
  gloss, that's a bug in the document.
- **Variable names are English**, always. Korean appears only for operators and grammar.
- **Romanization** (e.g., `dat` for `닫`) appears on first use of a Garo operator or
  Korean grammatical term, but is not repeated once established.

## 1. Language Identity & Goals

가로 (Garo) is an array-relational language for data work — querying, transforming, and
maintaining derived views over structured data. It targets the same computational territory
currently split between array languages (APL, K, NumPy), relational query languages (SQL),
and reactive/incremental systems (spreadsheets, FRP, DBSP). The claim is that this split is
a historical accident of tooling, not a fundamental division in the mathematics, and that a
single notation can serve all three.

### 1.1 What 가로 is

An array-relational incremental calculus whose syntax is structurally derived from Korean.

"Structurally derived" is the key phrase. This is not localization — replacing English
keywords with Korean words. Korean grammar has three properties that map onto three layers
of computation:

**Layer 1 — Jamo composition → operator construction.** A Hangul syllable block has three
slots: initial consonant (초성), vowel (중성), and optional final consonant (종성). Each slot
carries computational meaning. A syllable is not an arbitrary keyword; it is a structured
composition of *what kind of operation*, *how it traverses structure*, and *what semantic
closure it takes*. This gives the language a compact operator algebra where each glyph is a
well-typed product of three dimensions — something no existing language does, including APL,
whose glyphs are atomic symbols without internal structure.

**Layer 2 — Sentence structure → computation pipelines.** Korean is SOV (subject-object-verb)
and head-final: data comes first, operation comes last. Case particles (을/를, 에, 로, 와/과)
mark the role each argument plays — not by position, but by explicit labeling. Verb chaining
(~하고) expresses sequential composition. This maps directly to postfix dataflow pipelines
where arguments are labeled and transformations are chained.

**Layer 3 — Topic-comment and relative clauses → maintained dependencies and deferred
queries.** Korean topic markers (은/는) introduce a persistent context ("as for X, ...") that
maps to reactive signal declarations. Relative clause modifiers (verb-는 noun) describe
subsets without executing — a natural syntax for lazy query descriptions. Together, these
give the language a native way to express dependency graphs and deferred collection
pipelines using the grammar itself, not bolted-on keywords.

These three layers are not independent features. They compose: syllable operators appear
inside sentences, which appear inside topic-comment declarations. The language has
multi-scale compositionality — jamo compose into operators, operators compose into
pipelines, pipelines compose into maintained dependency graphs.

### 1.2 The computational niche

가로 is for data work. Specifically:

- **Querying data**: filtering, grouping, joining, aggregating collections — the work SQL
  and K do today. A data analyst writing dashboard queries is a target user.

- **Transforming data**: dense array operations, reshaping, scans, reductions — the work
  APL/NumPy/pandas do today. An ML engineer or quantitative analyst working with matrices
  and tensors is a target user.

- **Maintaining derived views**: reactive cells, incremental aggregations, live dashboards —
  the work spreadsheets and FRP systems do today. Declarations are standing relationships,
  not one-shot computations.

  The unifying insight is that tables are collections of records (or equivalently, dictionaries
  of column arrays), and relational operations are special cases of array operations with
  grouping and keying as first-class concepts. K/kdb+ proved this unification is possible.
  가로 aims to make it syntactically natural by using Korean grammatical structure to express
  the different modes of data traversal.

### 1.3 What 가로 is not

- **Not a general-purpose programming language.** No I/O, no mutable state beyond signal
  updates, no classes, no concurrency primitives. It is a notation for data transformations
  and maintained views, embedded in or compiled from a host environment.
- **Not "Korean APL."** APL's glyphs are atomic and arbitrary. 가로's syllables are
  internally structured with compositional semantics. The language would lose something real
  if transliterated into Latin characters, because the three-slot structure of Hangul is
  load-bearing.
- **Not localization.** Replacing `filter` with `고른다` would be shallow. The design
  exploits structural properties of Korean grammar — head-final ordering, explicit case
  particles, topic-comment framing, relative clause modification — that do not exist in
  English and cannot be replicated by keyword substitution.

### 1.4 Design priorities

In order:

1. **Compositional predictability.** A user who knows the meaning of an initial consonant, a
   vowel, and a final consonant should be able to predict the meaning of their combination.
   If meanings drift across contexts, the language fails. Predictability dominates mnemonic
   cleverness.

2. **Array-first semantics.** Scalars are rank-0 arrays. Most primitives are bulk operations.
   The language thinks in arrays by default, not in scalar loops.

3. **Declarative over imperative.** Programs describe what a result *is* (maintained
   relationships, derived views), not what steps to perform. This aligns with Korean
   topic-comment grammar, which naturally expresses standing properties rather than
   sequential commands.

4. **Incremental by default.** Top-level declarations create nodes in a dependency graph.
   Updates propagate as deltas where possible, not as full recomputation.

5. **Glyph-level density.** A single Hangul syllable should encode as much as a two-glyph
   APL expression (operator + modifier). Expert-mode code should be terse. But a readable
   Korean-verb mode must coexist for teaching and exploration.

### 1.5 Runtime targets

Native machine code and WebAssembly. The execution model must support three modes:

- **Batch array kernels** for dense numerical transforms (eager, fusible).

- **Incremental maintained views** for reactive declarations (delta-propagating).

- **Lazy collection pipelines** for deferred queries (materialized on demand).

  How these three modes interact — and whether they share a unified execution substrate — is
  an open design question addressed in §10.

### 1.6 Mechanical Sympathy Algebra (MSA)

Performance tuning is a separate concern from correctness, but not an afterthought. The
language supports a second notation layer — the Mechanical Sympathy Algebra — that describes
how operations interact with memory: layout, traversal order, materialization, and
parallelism. This is modeled after the grand staff in musical notation: the intent voice
(what you compute) and the mechanical voice (how the machine does it) are co-equal, parallel
notations read together. A beginner writes only the intent voice. A fluent programmer writes
both. The mechanical voice never affects correctness; it affects performance visibility.

MSA is a pro-level concern. The language must be fully functional without it. Its design is
specified in §11.

## 2. Data Objects

Garo programs compute over three kinds of data objects. These are the things that
operations (§3) act on, combinators (§4) wire together, and types (§5) constrain.

### 2.1 Values — scalars and arrays

A **value** is a piece of data with a known type and shape. Values are immutable — once
computed, they don't change. Operations on values produce new values.

```
42                      — scalar (rank 0)
[1, 2, 3]              — vector (rank 1)
[[1, 2], [3, 4]]       — matrix (rank 2)
```

Scalars are rank-0 arrays. There's no separate scalar type — a scalar is just an array
with no axes. This means every array operation generalizes to scalars (and vice versa)
via rank polymorphism (§5.2).

**A value's type is its rank, its element type, and whether it may hold absent elements**
(§5.10, D76). Its lengths are not part of its type, because lengths are data: `[1, 2, 3]`
and `[7]` are both `[1] Int`, and `[[1, 2], [3, 4]]` is `[2] Int`. A literal's element type
is what it holds: `42` is an Int, `3.5` a Float, `true` a Bool, `` `east`` a Sym, `"x"` a
Text, `Date [2026, 11, 27]` a Date and `Days 3` a Duration (§5.1); Ints and Floats together
are Floats. The empty literal `[]` and `` [`none] `` hold nothing present, so they have no
element type yet: each takes the type its use gives it, and the sum of `[]` is the Int 0
(§5.11). They are the only values without one. An array computed from typed data keeps its
element type when it holds nothing present: `먼 0 [0.0]` is an empty Float array, so
`즘 ({x > 5.0}니 [1.0, 2.0]) [3]` is `[3.0]` whether or not the filter keeps a cell (D108). Two things follow from leaving lengths out of a type. No result's type depends on a
length: interpolation (`방`) gives Floats whether or not the two lengths differ, since the checker
cannot know they are equal (D64). And each rank has its own empty value, as each element type
has its own zero: `[]` is an empty vector, and the empty matrix with m's width is `먼 0 m`, so
`즘 [] m` is a type error for a matrix m (§6.8).

Values are the domain of the **array layer** — the APL/NumPy territory. Syllable operators
(§3) transform values: reduce collapses an axis, map applies a function elementwise, sort
reorders elements. The result is always a new value.

### 2.2 Collections — tables and keyed records

A **collection** is an ordered sequence of records with a shared schema — named columns,
each containing an array of a single type. This is the table/DataFrame model. Row order
is part of the value (D35, §5.7): list semantics, not SQL's bag — the columns are
arrays, and arrays are ordered.

```
employees = Table {
  name:       ["alice", "bob", "carol"]        — Sym column
  department: [`engineering, `sales, `engineering]  — Enum column
  salary:     [95000, 72000, 105000]           — Float column
}
```

A table is concretely a dictionary of column arrays. Each column is a value (§2.1) — an
array that syllable operators can act on independently. The particle 의 (POSS) selects
a column: `employees의 salary` produces the salary array.

**The formal model (D62).** A table is Garo's dataframe. Petersohn et al.'s dataframe
algebra writes a dataframe as an array of values with row labels, column labels and one
domain per column; Garo keeps the array and the typed columns:

```
Table = n rows, and the columns (c₁ : t₁ [s₁]) … (c_k : t_k [s_k]), in order
        column cⱼ : Array[(n) ++ sⱼ] tⱼ          — its leading axis is the rows
```

The **schema** is the ordered list of (name, element type, cell shape). A cell is
usually a scalar (sⱼ = []), and a table whose cells all are is **flat**. Whether a column
may hold absent cells is part of its element type: `t`, or `Absent t` (D21's Option-style
variant). An outer join (for the side with no partner), padding, a lookup that finds
nothing and a pivot's empty pairs give `Absent t` columns; 깊 fills them, and 닢 on a
column or 낲 on a table's rows drops them (§17.5, D62). Garo's table
differs from the dataframe in three ways, each for a reason:

- **No row labels.** A row is identified by its position, and a key is an ordinary
  column, named where an operation needs it (D35, D57.1). An index outside the columns
  would be a second, hidden identity.
- **Declared column types.** A column's type is part of the schema, not inferred from
  its data, so every operation's output schema is known before any data is read (§5.7,
  D64).
- **A cell may have a shape,** and arrays stay rectangular (D45.10): a column of
  2-vectors is an `Array[(n, 2)] t`.

A table therefore has two axes: the **rows**, its leading axis, numbered by position and
ordered (D35), and the **columns**, its trailing axis, named and each typed. A
**record** is one row, `Record {c₁: v₁, …}`, each field that row's cell; picking one row
gives a record (`엄 i t`, `t[i]`, D55.3). A **key-value series** is a table {key, value}
with distinct keys: what keyed and grouped aggregation return (D56.2), and what the keyed
merges take (D22). A **partition** holds row positions per group, and `col[p]` gives its
value groups (§5.7, §6.7).

Collections are the domain of the **relational layer** — the SQL/pandas territory:
joining tables by key (ㅈ), partitioning rows into groups (ㅊ), aggregating per group.
But a table is not outside the array layer. Every family acts on a table, along its two
axes (§2.2.1).

The bridge between values and collections is the particle system (§7). Particles select
which column to operate on, turning a table operation into a column operation:

```
employees의 salary를 닫한다     — sum the salary column (value operation on a collection)
첮 department employees         — partition by department (collection operation)
댇 department salaries          — sum salaries by department (keyed aggregation, fused)
```

#### 2.2.1 The vowels on a table (D63)

A vowel names the same units on a table as on a matrix, because a table's two axes are a
matrix's two axes (§3.2: ㅏ the trailing axis, ㅓ the leading axis):

| Vowel | On a matrix             | On a table                 | Needs one shared column type          |
| ----- | ----------------------- | -------------------------- | ------------------------------------- |
| ㅣ    | each element            | each cell                  | no: each column keeps its own type    |
| ㅏ    | each row                | each row, as a record      | when the family needs the row as an array |
| ㅓ    | each column             | each column, as an array   | no                                    |
| ㅡ    | the flat run            | every cell, row-major      | yes                                   |
| ㅐ ㅔ | by a key, value groups  | rows grouped by a key      | no                                    |

What each family gives back on a table:

| Family        | ㅓ: each column                                   | ㅏ: each row                                   | Otherwise                                 |
| ------------- | ------------------------------------------------- | ---------------------------------------------- | ----------------------------------------- |
| reduce        | a record of column aggregates (`덛 t`)            | an array of row aggregates (shared type)       | `듣 t`: one scalar (shared type)          |
| scan, local   | a table, each column run down                     | a table, run across each row (shared type)     |                                           |
| map           | F of each column: a table if F keeps the length, a record if F gives a scalar | F of each row's record: an array, or a table if F gives records | `기 F t`, each cell: a table |
| select        | the first n columns (`넘 n t`)                    | the rows F keeps (나), the first n (남), the complete ones (낲) | `니` is a type error: keeping cells would be ragged (D47.6) |
| order         | each column sorted on its own                     | each row's cells sorted (shared type)          | `샌 k t`, `색 k t`: the rows, by a key    |
| ref           | `엄 i t`: row i, a record (D55.3)                 | `암 j t`: column j, by position or by name; a vector of them projects, giving a table | `앰 q k t`: the row whose key is q |
| shape         | the rows: padded with absent rows (먹), the first p (먼), repeated (멈) | the first p columns (만); padding (막) or tiling (맘) columns would invent names, a type error | merging, splitting and transposing (맏 망 맛, 먿 멍 멋) are type errors: rows and columns are not interchangeable |
| group, ㅐ, ㅔ | partitions of the rows (§5.7); a table's value groups are its groups of rows, each a sub-table, and `F게` gives one row per group: the key and F's record fields, or `{key, value}` when F gives a value (§9.8.2); dispatch, `F개 k t`, puts each group's rows back in their places (D73) | | |
| combine       | rows joined, zipped, concatenated, or as sets (§9.4, D57, D59) |                                   |                                           |
| lift          | the keyed merges of key-value series (D22); another table is a type error |                         |                                           |
| generate      | arrays only                                       |                                                |                                           |

Several aggregates per group are one grouped map whose function returns a record, SQL's
`SELECT month, SUM(amount), MAX(amount) … GROUP BY month`:

```
p = 첮 orders.month orders
{Record {total: 닫 x.amount, top: 닥 x.amount}}게 orders[p]
                                    — Table {key: …, total: …, top: …}, one row per month
```

Records stack into a table field by field. A field with no present value keeps its values'
own type, as a map's results do, rather than becoming Int as an array literal of absent
cells does: in `{Record {b: 닥 (만 0 [x.a])}}가 (Table {a: [1.5, 2.5]})`, column b is a Float
column of absent cells (D81).

Each one's output schema is stated in §5.7 (D64).

#### 2.2.2 Matrices and tables

A flat table whose columns share an element type holds the same cells as an n × k
matrix, column j as the matrix's column j, and every syllable means the same on both
(§2.2.1). Only the results differ, by keeping names: reducing a table's rows gives a
record where the matrix gives a vector, and a result with the table's schema is a table.
Converting is explicit (principle 17):

```
Table {a: 암 0 m, b: 암 1 m}      — a matrix's columns, named
맛 [t.a, t.b]                      — a table's columns, stacked and transposed: its n × 2 matrix
```

An array of rank 3 or more has no table of the same shape. Its **long form**, one column
of positions per axis and one column of values, is a table, written with 맷 (§2.2.3).

#### 2.2.3 Wide and long (D65)

A long table has one row per observation. A wide table spreads one key's values across
columns. The shape family's keyed cells (shape + ㅐ, "reshape by key", §3.2) convert
between them, and each takes its three column names in one parameter (principle 33):

```
맴 [`region, `quarter, `amount] sales     — pivot: one row per region, one column per quarter
+매 [`region, `quarter, `amount] sales    — the same, summing a pair's values
맷 [`region, `quarter, `amount] wide      — unpivot: one row per (region, quarter) cell
맷 [`i, `j, `value] m                     — an array's long form: positions, then the value
```

- **Pivot** (맴, and the bare form `F매`). Rows come in the first-appearance order of the
  row key (D35). The columns are the column key's values, so the column key must be an
  Enum or a Bool, whose declared values give the schema without the data (D24, D64). A
  cell is the value for its pair, absent where there is none (D21). 맴 is strict: a pair
  with two values is a `domain` error. `F매` folds a pair's values with F, left to right
  (D43). A pivot reads one value per row from each of its three columns, so a column
  with shaped cells is a type error (D74).
- **Unpivot** (맷) undoes a pivot. The row key column stays; the other columns, which must
  share a type, become rows, in row-major order, with their names as Syms in the new
  key column. On an array of rank r, 맷 takes r + 1 names and gives each element's
  positions along the axes and its value.
- **Round trips** (D95). On a long table with every (row key, column value) pair once, in
  key-major order, unpivot after pivot gives the table back, with the column key as its
  names, Syms. The column key's value names must differ from the three column names,
  since they become the wide table's columns: with ``enum Q = `quarter | `q2``, unpivot
  refuses the new name `quarter`. A long table in another order, or with pairs missing, comes back complete
  and key-major (keys by first appearance, then the declared values), a missing pair's
  value absent. Pivot after unpivot is a type error: the key column is now a Sym, not an
  Enum or a Bool. A dispatch literal with one arm per value and an else arm turns the
  names back into the enum; no Enum decoder reads names yet (Design queue #75). *The first
  and third claims are proved (D95), for an Enum or Bool column key and a row key of one
  key type.*
- The long form of an array goes back to an array by scattering its values to their
  positions. That waits for a later slice (principle 19's named door).

### 2.3 Signals — maintained reactive views

A **signal** is a value or collection that persists and updates automatically when its
dependencies change. Signals are declared, not computed — they describe a standing
relationship rather than a one-shot calculation.

Two binding forms say which names change (D120):

```
amounts := [120, 80]           — a source: its versions come from outside
total = 닫 amounts             — another name for 닫 amounts: 200
amounts := 즘 amounts [250]    — the source's next version; total is now 450
```

A **source**, bound with `:=`, is where the program meets the outside world: a spreadsheet
cell, user input, a feed. It keeps a history of versions. Each `:=` line works out its right
side at that moment and stores the result as the next version, so nothing is updated in
place. A name bound with `=` is another name for its formula, fixed in its scope as in
Haskell. When a source its formula reads gets a new version, so does the name: a signal is
an `=` name whose formula reads a source. Nothing marks a name as maintained, and how the
engine keeps it current never reaches the program (§10).

Signals are the domain of the **reactive layer**, the spreadsheet's territory: a source is a
cell you type a value into, and an `=` name is a cell whose formula starts with `=`. The
sentence layer's topic-comment form (`total_revenue은 닫 shipped_orders.amount 이다`, §7.2)
predates D120 and waits for the §7 rewrite.

The reactive layer builds on both the array and relational layers — a signal's value is
computed using array operations on collections, but the signal itself is a persistent
entity that the runtime maintains.

### 2.4 How the three layers compose

The three data objects form a stack:

```
Signal      — "this relationship is maintained"
  │           an `=` name whose formula reads a `:=` source (D120)
  │           persists, updates when a source does
  ▼
Collection  — "this is a table of records"
  │           operated on by every family, along rows and columns (§2.2.1)
  │           columns selected by particles (의, 를)
  ▼
Value       — "this is a piece of data"
              operated on by syllable operators (§3)
              immutable, produced by operations
```

Each layer uses the layer below it:

- A signal's current value is a value or collection

- A collection's columns are values

- Values are the atomic computational unit

  Operations at each layer correspond to different parts of the language:

| Layer      | Data object | Operations come from                | Grammar                          |
| ---------- | ----------- | ----------------------------------- | -------------------------------- |
| Array      | Value       | syllable operators (§3)             | RTL expressions, trains          |
| Relational | Collection  | every family on rows and columns (§2.2.1); combine (ㅈ), group (ㅊ), particles | sentence grammar, 하고 pipelines |
| Reactive   | Signal      | `:=` sources and the `=` names over them (D120) | `:=` and `=` bindings |

This layering is why a single Garo program can express what currently requires three
separate tools (NumPy + SQL + a spreadsheet). The three layers share the same operator
vocabulary — `닫` (reduce-sum) works on a value, on a table column, and inside a
maintained signal. The difference is the context it appears in.

## 3. The Operator Lattice

A Hangul syllable block has three slots:

```
초성 (choseong)  — initial consonant
중성 (jungseong) — vowel
종성 (jongseong) — final consonant (optional)
```
In Garo, each slot carries computational meaning. A syllable is a structured composition:
```
Op = Family(initial) × Flow(vowel) × Final(optional)
```
The initial consonant determines **what kind of operation**. The vowel determines **how it
traverses structure**. The optional final consonant determines **how it completes** — either
as an aggregation quality (for reduce/scan) or as a combinator (for map/sort/combine).

The bare form (no final) takes an explicit function argument from the sentence layer.

### 3.1 Initial consonants — Operation families

The initial consonant defines the broad computational family. Families are organized
into four groups by what they do and how their quality finals behave.

**Aggregation** — collapse/summarize a dimension. Quality finals are *complete* (no extra
argument needed — the syllable is self-contained):

| Initial | Family | Meaning                           |
| ------- | ------ | --------------------------------- |
| ㄷ      | reduce | collapse a dimension / aggregate  |
| ㄹ      | scan   | cumulative / prefix / incremental |
| ㅎ      | local  | window, neighborhood, stencil     |

**Reduce** consumes all elements along an axis and produces a single value per slice.
This is how you get totals, counts, averages — any time you need to summarize many values
into one. SQL's `SUM()`, `COUNT()`, `AVG()` are all reduces. NumPy's `np.sum(a, axis=1)`.
Pandas `df.groupby('region').sum()`. APL's `+/` (plus-reduce). The most common operation
in data work.

**Scan** is the running/cumulative version of reduce — it produces an output for every
input element, where each output is the aggregation of all elements up to that point.
Running totals, cumulative maxima, prefix sums. Excel's running-sum column. NumPy's
`np.cumsum`. SQL's `SUM() OVER (ORDER BY date ROWS UNBOUNDED PRECEDING)`. Essential for
time-series: "total revenue up to each day", "highest stock price seen so far."

**Local** applies a reduce-like operation over a sliding window of fixed size. Max-pooling
in CNNs (`학 3` = max-pool with window 3), moving averages in finance (`항 20` = 20-day
moving average), blurring in image processing. NumPy's `np.convolve`, pandas
`df.rolling(20).mean()`. Any time you need "the aggregate of nearby elements."

**Transform** — modify elements by applying a function. Quality finals are *partially
applied* (need a value argument to complete):

| Initial | Family | Meaning                |
| ------- | ------ | ---------------------- |
| ㄱ      | map    | pointwise transform    |
| ㄴ      | select | filter / choose / mask |

**Map** applies a function independently to each element, producing an output of the same
shape. Adding a constant, scaling, clamping, applying ReLU. NumPy's `np.clip(a, 0, None)`,
pandas `df['price'] * 1.1`, APL's `f¨` (each). The second most common operation after
reduce — any time you need "do this to every element."

**Select** keeps or discards elements based on a predicate, producing a subset. SQL's
`WHERE` clause, NumPy's boolean indexing `a[a > 0]`, pandas `df[df.price > 100]`, APL's
`(pred)⌿`. Filtering rows by condition, removing outliers, taking the top N, sampling.

**Structure** — change shape or arrangement of data:

| Initial | Family | Meaning                          |
| ------- | ------ | -------------------------------- |
| ㅁ      | shape  | reshape, merge, split, pad, trim |
| ㅂ      | lift   | broadcast, align, expand         |
| ㅅ      | order  | sort, rank, reorder              |

**Shape** changes the dimensionality or extent of data without changing the elements
themselves. Reshaping a flat vector into a matrix, merging two axes into one, splitting one
axis into two, padding sequences to uniform length, trimming to a window. NumPy's
`reshape`, `np.pad`, einops `rearrange`. Common in ML pipelines where every layer expects a
specific tensor shape.

**Lift** (broadcast) is a higher-order function: it takes another function as its argument
and returns a modified version that resolves shape mismatches before applying. When you
write `matrix + bias_vector`, the vector must be stretched to match the matrix's shape —
that's broadcasting. NumPy does this implicitly; Garo makes it explicit via lift. The
quality final encodes the alignment *policy* (extend, clip, tile, strict, interpolate),
and the function argument encodes *what operation to perform* on the aligned data. This
means lift finals are never complete on their own — they always need a function operand,
glued on the left (D14). `+박 A B` = "extend-broadcast, then add." `⌈박 A B` =
"extend, then elementwise max." Covers resampling (aligning time series of different
frequencies) and tiling (`np.tile`).

**Order** rearranges elements by sorting or permutation. Sorting a table by a column
(`df.sort_values('date')`), ranking students by score, reversing a sequence, getting the
sort indices (grade/argsort) for indirect sorting. SQL's `ORDER BY`, NumPy's `np.sort` and
`np.argsort`, APL's `⍋` (grade up).

**Relational** — combine or project across datasets:

| Initial | Family  | Meaning                         |
| ------- | ------- | ------------------------------- |
| ㅈ      | combine | zip, join, align, merge         |
| ㅊ      | group   | partition, split by key         |
| ㅇ      | ref     | identity, projection, reference |

**Combine** merges two datasets by aligning on keys, handling conflicts when the same key
appears in both. SQL's `JOIN` operations, pandas `pd.merge(left, right, on='key')`, lookup
tables, matching rows between two tables. The conflict-resolution final determines what
happens when both sides have a value for the same key: keep the max, sum them, average
them, etc.

**Group** splits a dataset into a partition — a first-class value holding, per key, the
row positions of each group's members (index lists, K's `=` group). SQL's `GROUP BY`
before any aggregate is chosen; pandas' `df.groupby('region')` object. Finals encode the
*keying mode* (by key, by runs, by session, by buckets, by quantiles — §3.3); per-group
aggregation lives in the aggregation families via the relational vowels (§3.2, D17). The
inverse of combine: combine merges multiple datasets into one, group splits one dataset
into many. ㅊ is the aspirated form of ㅈ, reinforcing this inverse relationship.

**Ref** (reference/identity) is element selection and projection — picking a specific
element, indexing into data, accessing a field. APL's `⊃` (pick), NumPy's `a[3]`, SQL's
column projection (`SELECT name FROM ...`). The "reach in and grab one thing" operation,
as opposed to bulk transforms.

**Creation** — produce new data from a specification:

| Initial | Family   | Meaning                            |
| ------- | -------- | ---------------------------------- |
| ㅌ      | generate | create arrays: range, fill, random |

**Generate** creates arrays from a description rather than from existing data. Making a
range (`튿 10` = [0..9]), filling a matrix with zeros or ones, creating an identity matrix,
generating random tensors for initialization. NumPy's `np.arange`, `np.zeros`, `np.eye`,
`np.random.randn`. APL's `⍳` (iota). The inverse of reduce: reduce consumes arrays into
scalars, generate expands specifications into arrays. ㅌ is the aspirated form of ㄷ.

Two families use aspirated consonants derived from existing families:

- ㅌ (aspirated ㄷ/reduce): reduce collapses arrays → generate expands specifications
  into arrays. Inverse relationship.

- ㅊ (aspirated ㅈ/combine): combine joins datasets → group splits datasets into
  partitions. Inverse relationship.

  This aspiration-as-inverse mnemonic applies only to these two pairs — it is not a general
  rule for all aspirated consonants.

### 3.2 Vowels — Flow / structural traversal

The vowel determines how the operation relates to the data's structure. Hangul vowels have
visual geometry (vertical/horizontal strokes) that maps to spatial/structural intuitions.

| Vowel | Geometric intuition | Computational meaning          |
| ----- | ------------------- | ------------------------------ |
| ㅣ    | vertical stroke     | elementwise / per-item         |
| ㅡ    | horizontal line     | whole extent / flattened       |
| ㅏ    | rightward           | trailing axis (last dimension) |
| ㅓ    | leftward            | leading axis (first dimension) |
| ㅗ    | upward              | outer / cross / expand rank    |
| ㅜ    | downward            | inner / pairwise / contract    |
| ㅐ    | bridged (rung links both rails) | keyed / aligned / matched — dyadic |
| ㅔ    | split (rails stand apart)       | grouped / per-partition — monadic  |
| ㅢ    | layered             | unassigned (D129: rank is the combinator `F'k`) |

The vowel meaning is uniform across all families. ㅏ (trailing axis) means the same thing
whether applied to reduce, map, or sort. This is the most stable dimension of the lattice.

Note: ㅐ (keyed) and ㅔ (grouped) extend the geometric metaphor to relational structure.
These are what bridge the array world and the relational/SQL world — keyed and grouped
operations are where array algebra meets relational algebra. The assignment follows
arity mirrored in stroke topology (D16 in spec.decisions.md): keyed forms are dyadic —
key and data both in hand, and ㅐ's rung links its two rails; grouped forms are monadic —
the split already happened, and ㅔ's rails stand unconnected.

For higher-dimensional tensors (3D+), the vowel can only reach the first and last axes.
Korean particles can name axes explicitly, overriding the vowel — see §8 for the full
named-axis mechanism and einops-like tensor operations.

#### Vowel × family legality matrix

How each vowel affects each family. ✓ = valid, ~ = possible but niche, — = invalid.

##### Aggregation families

| Vowel       | Reduce (ㄷ)                    | Scan (ㄹ)                    | Local (ㅎ)                            |
| ----------- | ------------------------------ | ---------------------------- | ------------------------------------- |
| ㅣ elem     | — (scalars can't reduce)       | —                            | —                                     |
| ㅡ whole    | ✓ total over all elements      | ✓ cumulative over flat order | ~ window over flat array              |
| ㅏ trailing | ✓ row sums / row max           | ✓ prefix sum along rows      | ✓ 1D pooling along rows               |
| ㅓ leading  | ✓ column sums                  | ✓ prefix sum along columns   | ✓ pool along columns                  |
| ㅗ outer    | —                              | —                            | ~ 2D window (image convolution; takes (h, w) when earned, D52.4) |
| ㅜ inner    | ✓ inner product 둗 (dyadic, D54) | —                            | —                                     |
| ㅐ keyed    | ✓ keyed reduce — GROUP BY + agg, fused (댇 key data) | ✓ keyed scan — running total per key | ✓ keyed window |
| ㅔ grouped  | ✓ per-group reduce, consumes a partition (덷 p) | ✓ running total within each group (렏 p) | ✓ window within each group |
| ㅢ          | — rank is `F'k` (D129) | — | — |

Notable: reduce + ㅜ (inner) is the **inner product** — dot product and matrix multiply
live here. This is a dyadic operation requiring two inputs: `둗 A B` (D54).

##### Transform families

| Vowel       | Map (ㄱ)                                   | Select (ㄴ)                               |
| ----------- | ------------------------------------------ | ----------------------------------------- |
| ㅣ elem     | ✓ apply f to each element                  | ✓ filter elements by predicate            |
| ㅡ whole    | ✓ apply f to entire array                  | ~ keep/drop entire array (boolean gate)   |
| ㅏ trailing | ✓ apply f to each row                      | ✓ keep/drop rows by predicate             |
| ㅓ leading  | ✓ apply f to each column                   | ✓ keep/drop columns                       |
| ㅗ outer    | ✓ outer product (dyadic: every pair; D46.1) | —                                         |
| ㅜ inner    | ✓ zip-map (dyadic: pairwise; D46.1)         | —                                         |
| ㅐ keyed    | ✓ keyed map / dispatch (F개 key data; operand `Key → Group → r`, §4.8) | ✓ filter by key membership (SQL WHERE IN): `F내 k d`, and 냄 p k d (D75) |
| ㅔ grouped  | ✓ map per group (F게 p)                    | ✓ filter groups (SQL HAVING)              |
| ㅢ          | — rank is `F'k` (D129) | — |

Map has the **most valid vowels** — nearly all 9 work. "Apply function at [this level]"
is meaningful for any structural level.

Notable: map + ㅗ (outer) is the **outer product / table** — `고f A B` applies f to every
pair. Map + ㅜ (inner) is **zip-map** — `구f A B` applies f to paired elements.

##### Structure families

| Vowel       | Shape (ㅁ)                       | Lift (ㅂ)                   | Order (ㅅ)                |
| ----------- | -------------------------------- | --------------------------- | ------------------------- |
| ㅣ elem     | — (elements have no shape)       | — empty until earned (scalars extend implicitly, D45.9)          | — (scalars have no order) |
| ㅡ whole    | ✓ flatten / reshape entire array | ~ broadcast whole           | ✓ sort all elements flat  |
| ㅏ trailing | ✓ shape trailing axis            | ✓ align by trailing dim     | ✓ sort within rows        |
| ㅓ leading  | ✓ shape leading axis             | ✓ align by leading dim      | ✓ sort within columns     |
| ㅗ outer    | — not minted (unsqueeze is a split, D49.5) | — not minted (an outer combination is map's 고, D53.4) | —                         |
| ㅜ inner    | — not minted (squeeze is a merge, D49.5)    | ~ inner broadcast           | —                         |
| ㅐ keyed    | ✓ pivot and unpivot (맴, `F매`, 맷; D65) | ✓ align by key matching (백/밴/뱀, D22) | ✓ sort by key             |
| ㅔ grouped  | ~ reshape per group              | ~ broadcast per group       | ✓ sort within groups (섹/센 p) |
| ㅢ          | — rank is `F'k` (D129) | — | — |

Notable: shape + ㅗ and shape + ㅜ are not minted (D49.5). Unsqueeze (add a length-1
axis) is a split, `망 [1, n] x`, and squeeze (remove one) is a merge, `먿 m`.

##### Relational families

| Vowel       | Combine (ㅈ)                       | Group (ㅊ)                  | Ref (ㅇ)                  |
| ----------- | ---------------------------------- | --------------------------- | ------------------------- |
| ㅣ elem     | ✓ zip elementwise                  | ✓ group by element value    | — not minted: a vector of positions picks per element (D50.5) |
| ㅡ whole    | ✓ combine as whole units           | — (single group is trivial) | ✓ identity / pass-through |
| ㅏ trailing | — empty until earned (D57.5)       | ✓ group by trailing key     | ✓ project trailing field  |
| ㅓ leading  | — empty until earned (D57.5)       | ✓ group by leading key      | ✓ project leading field   |
| ㅗ outer    | ✓ cross join (every pair)          | —                           | —                         |
| ㅜ inner    | — (deprecated by D21; contraction = reduce+ㅜ) | —                           | —                         |
| ㅐ keyed    | ✓ join by key (SQL JOIN)           | ✓ group by key (GROUP BY)   | ✓ lookup by key           |
| ㅔ grouped  | — empty until earned (D57.5)       | ~ nested grouping           | ✓ pick from each group    |
| ㅢ          | — rank is `F'k` (D129) | — | — |

Combine has the **second-most valid vowels** after map. "Combine two things at [this
level]" is always meaningful.

Notable: combine + ㅗ (outer) is **cross join** — every row of A with every row of B.
Combine + ㅐ (keyed) is the standard **SQL JOIN**, with the final selecting the join
policy (inner/left/right/outer/anti/index — §3.3, D21). The former combine + ㅜ
"inner join with contraction" cell is deprecated: contraction is reduce/einsum
territory (resolves ⚠ item 5).

##### Creation family

| Vowel       | Generate (ㅌ)                                        |
| ----------- | ---------------------------------------------------- |
| ㅣ elem     | ~ generate a single scalar                           |
| ㅡ whole    | ✓ generate flat array (iota, zeros; randomness enters as data, D51.3)          |
| ㅏ trailing | ✓ generate with trailing-axis pattern                |
| ㅓ leading  | ✓ generate with leading-axis pattern                 |
| ㅗ outer    | — minted once as 틈 (D51.2) |
| ㅜ inner    | —                                                    |
| ㅐ keyed    | — empty until earned (D58.4)                           |
| ㅔ grouped  | ~ generate per group                                 |
| ㅢ          | — rank is `F'k` (D129) |

#### Vowel universality

How many families each vowel is valid for. The counts predate D45–D58; where they disagree
with the per-family tables (§3.3), the tables are authoritative:

| Vowel       | Valid    | Notes                                         |
| ----------- | -------- | --------------------------------------------- |
| ㅏ trailing | 12/12    | universal — the default for most work         |
| ㅓ leading  | 12/12    | universal — column-wise operations            |
| ㅐ keyed    | 11/12    | nearly universal — the JOIN vowel (dyadic: key in hand) |
| ㅔ grouped  | 10/12    | nearly universal — the GROUP BY vowel (monadic: consumes a partition) |
| ㅡ whole    | 10/12    | global operations — "everything at once"      |
| ㅣ elem     | 8/12     | elementwise — strong for transform/relational |
| ㅗ outer    | 7/12     | outer products, expand rank, cross joins      |
| ㅜ inner    | 4/12     | inner products, contraction — specialized     |
| ㅢ          | 0/12     | unassigned: rank is the combinator `F'k` (D129) |

On a matrix, ㅓ is ㅏ on the transpose: the lanes of m along its first axis are the lanes of
`맛 m` along its last, in order, so a reduce gives `덛 m = 닫 (맛 m)`, and a form that keeps the
axis comes back transposed: `럳 m = 맛 (랃 (맛 m))`, and the same for 선, 섯 and `헏 w`. Selecting,
padding, trimming, tiling and picking columns is doing it to the rows of the transpose
(`너 P m = 맛 (나 P (맛 m))`, `먹 p m = 맛 (막 p (맛 m))`, `암 n m = 엄 n (맛 m)`), and `{닫 x}가 = 닫`,
`{닫 x}거 = 덛` and `{닫 x}그 m = 닫 m`. A pointwise final with a scalar parameter means the same
at ㅣ, ㅏ, ㅓ and ㅡ; with a vector parameter it does not, since each lane pairs with the
parameter along its own axis (`갇 [10, 20] [[1, 2], [3, 4]]` is `[[11, 22], [13, 24]]`, and 걷
gives `[[11, 12], [23, 24]]`). The vowel picks the vector's axis, and the duality still holds:
`걷 q m = 맛 (갇 q (맛 m))` for q with one entry per row of m, so `맛 (갇 [10, 20] (맛 [[1, 2], [3, 4]]))`
is also `[[11, 12], [23, 24]]` (D106). On a 3 × 2 matrix, `걷 [10, 20, 30] [[1, 2], [3, 4], [5, 6]]`
is `[[11, 12], [23, 24], [35, 36]]` both ways, and `걷 [10, 20]` fails on the shapes. 맛 on a matrix swaps entry (i, j) with (j, i). *Proved (D102) for matrices, at the kernels the
terms call, for per-lane functions that do not fail and give one shape and one type per lane,
on a matrix with a lane.*

#### Cells needing design attention (⚠)

Cells marked **⚠** in the tables above have unresolved design questions:

1. **Reduce + ㅜ inner**: RESOLVED (D54) — `둗 A B` is the inner product: A's last
   axis is contracted with B's first, each output the sum of the products along them
   (dot product, matrix product). Only 둗 is minted on ㅜ.
2. **Map + ㅗ outer / Map + ㅜ inner**: RESOLVED (D46.1) — both are dyadic, with two
   data arguments (`고f A B`); a final's second argument comes from the second array:
   `곧 A B` is the addition table, `굳 A B` adds pairwise.
3. **Local + ㅗ outer**: RESOLVED (D52.4) — the 2D window is "~" niche and stays empty
   until earned; when earned, it takes (h, w) as its one parameter.
4. **Shape + ㅗ unsqueeze / Shape + ㅜ squeeze**: RESOLVED (D49.5) — neither needs a
   syllable: adding a length-1 axis is a split (`망 [1, n] x`) and removing one is a
   merge (`먿 m`), so shape + ㅗ and ㅜ stay unminted.
5. **Combine + ㅜ inner**: RESOLVED (D21) — the cell is deprecated. Contraction
   belongs to reduce + ㅜ (inner product / einsum territory); relational inner join
   lives on combine + ㅐ with the ㅁ final (잼).
6. **ㅢ ranked (all families)**: RESOLVED (D129) — rank is a combinator, `F'k`, not a
   vowel row, as APL's ⍤, J's `"` and BQN's ⎉ are. In reduce, scan and select the vowel
   already names the path, so no vowel can also name the piece. ㅢ is unassigned; its
   candidate meaning is one step back (D125.8).

### 3.3 Final consonants — Hierarchical quality

The final consonant encodes a **conceptual direction** that adapts to the family context.
Each jamo carries a consistent underlying meaning, but the specific behavior is determined
by the initial consonant (family). This is hierarchical — the initial sets the
interpretation context for the final.

#### The nine quality finals

| Final | Conceptual direction    | Mnemonic                              |
| ----- | ----------------------- | ------------------------------------- |
| ㄱ    | toward greater/more     | ㄱ/ㄴ symmetric pair                  |
| ㄴ    | toward lesser/less      | ㄱ/ㄴ symmetric pair                  |
| ㄷ    | additive/accumulate     | ㄷ/ㄹ parallel pair                   |
| ㄹ    | multiplicative/chain    | ㄷ/ㄹ parallel pair                   |
| ㅁ    | cardinality/exact       |                                       |
| ㅅ    | flip (type-polymorphic) | flip values, structure, or predicates |
| ㅇ    | balanced/normalized     |                                       |
| ㅈ    | index/position mode     | ㅈ looks like a pointer               |
| ㅍ    | absence-aware (over the present) | ㅍ is a sieve — the absent fall through (D42) |
| none  | bare: takes argument    | supply function explicitly            |

#### How quality adapts to each family

The final encodes a conceptual direction. Whether that direction produces a complete
operation (no extra arguments) or a partially applied function (needs one more argument)
depends on the family. For reduce, `sum` is complete. For filter, `> _` needs a threshold.
For map, `max(x, _)` needs a value. Same direction, different completeness.

One final deserves special note: **ㅅ (flip)** is type-polymorphic. "Flip" adapts to the
family it's applied in — at the value level in map (깃: negate numbers, NOT booleans,
conjugate complex; it never reverses, D46.3), and at the structure level in shape (맛:
transpose, D49.4) and order (삿: reverse the existing arrangement, D48.2). Select has no
flip: 닛 is unminted (D47.4). At the value level, the type of the data determines the
specific flip.

Argument order: **[function operand →] operator → value parameter → data**. Function
operands — which *complete* an open operator — precede the syllable, glued (D14): this
mirrors readable mode's 로-phrase (`+로 다한다` ↔ `+다`) and unifies with the ASCII
modifiers `~` and `|` (`-~`, `×|`), which also bind leftward. Value parameters — arguments to an
already-complete operator — and the data follow to the right. The arity patterns:

```
Complete finals (arity 1 — just data):
닫 matrix              — reduce+trailing+sum. No parameter needed.

Complete finals with value parameter (arity 2 — parameter, then data):
긱 0 data              — (긱 0) applied to data. "clamp below 0" is the partial fn.
닉 100 data            — (닉 100) applied to data. "keep > 100" is the partial fn.
막 10 matrix           — (막 10) applied to matrix. "pad trailing to 10" is the partial fn.
학 3 data              — (학 3) applied to data. Local always takes a window size.

Higher-order finals (function operand precedes, then two data):
+박 A B                — (+박) applied to A, B. "extend-broadcast, then add."
×반 A B                — (×반) applied to A, B. "clip-broadcast, then multiply."
⌈박 A B                — (⌈박) applied to A, B. "extend, then elementwise max."

Bare form (function operand precedes, then data):
+다 matrix             — (+다) applied to matrix. "reduce trailing by +" is the partial fn.
F기 data               — (F기) applied to data. "map f elementwise" is the partial fn.
```

Formation binds left and tight: an *open* syllable (any bare form, or any lift form)
grabs the function expression to its immediate left, producing a derived function; the
derived function then consumes value parameters and data to its right. Precedence:
value-binding > compose > formation > application. Glued steps make one *word* whose steps
run left to right, and an open syllable glued to a word takes the whole word as its operand:
words read head-last, phrases head-first (D112, §7.7). The key distinction: most families
take values as parameters, but open syllables take function operands — bare forms
because their final slot is empty, lift (ㅂ) because it is intrinsically higher-order.

| Family group | Final behavior | Parameter | Example |
| --- | --- | --- | --- |
| Aggregation (ㄷ,ㄹ) | complete — arity 1 | none | `닫 matrix` |
| Local (ㅎ) | complete + required window size | value (window) | `학 3 data` |
| Transform (ㄱ,ㄴ), Structure (ㅁ,ㅅ), Ref (ㅇ), Creation (ㅌ) | partially applied — arity 2 | value | `긱 0 data` |
| Combine (ㅈ) | policy finals — dyadic; the key, then two tables (D57.1); bare takes a match predicate | value (the key: ``잼 `id A B``) or function (`F재 A B`) | ``잼 `id A B`` |
| Group (ㅊ) | keying mode; key/parameter then data | value | `첮 region t` |
| Lift (ㅂ) | higher-order — function operand precedes | function | `+박 A B` |

#### Per-family tables

Tables are grouped following §3.1 (aggregation → transform → structure → relational).
Each table shows: the final consonant, the resulting syllable, the meaning in that
family's context, and an example. Each family has its own default vowel: ㅏ (trailing)
for reduce/scan/local/shape/order, ㅣ (elementwise) for map/filter, ㅓ (leading) for
group and ref, ㅏ and ㅓ for lift (D53.4), ㅡ (whole) for generate, ㅐ (keyed) for combine.

##### Aggregation families — quality finals are complete (arity 1)

**Reduce (ㄷ)** — collapse a dimension:

| Final | Syllable | Meaning                             | Example                             |
| ----- | -------- | ----------------------------------- | ----------------------------------- |
| ㄱ    | 닥       | max                                 | `닥 matrix` = row maxima            |
| ㄴ    | 단       | min                                 | `단 matrix` = row minima            |
| ㄷ    | 닫       | sum                                 | `닫 matrix` = row sums              |
| ㄹ    | 달       | product                             | `달 matrix` = row products          |
| ㅁ    | 담       | count                               | `담 matrix` = row lengths           |
| ㅅ    | —        | (use ㅓ vowel for other direction)  |                                     |
| ㅇ    | 당       | mean                                | `당 matrix` = row means             |
| ㅈ    | —        | (retired, D45.7: arg-max is the first entry of a descending grade) |                                     |
| none  | 다       | bare: reduce by function f          | `+다 matrix`                        |

**Scan (ㄹ)** — running/cumulative aggregation:

| Final | Syllable | Meaning                                   | Example    |
| ----- | -------- | ----------------------------------------- | ---------- |
| ㄱ    | 락       | running max                               | `락 data`  |
| ㄴ    | 란       | running min                               | `란 data`  |
| ㄷ    | 랃       | prefix sum                                | `랃 data`  |
| ㄹ    | 랄       | running product                           | `랄 data`  |
| ㅁ    | 람       | running count                             | `람 data`  |
| ㅅ    | —        | (retired, D45.7: a reverse scan is `삿 (랃 (삿 x))`) |            |
| ㅇ    | 랑       | running mean                              | `랑 data`  |
| ㅈ    | —        |                                           |            |
| none  | 라       | bare: scan by function f                  | `+라 data` |

**Local / Window (ㅎ)** — aggregate within sliding window (pooling):

| Final | Syllable | Meaning                            | Example      |
| ----- | -------- | ---------------------------------- | ------------ |
| ㄱ    | 학       | local max (max pooling)            | `학 3 data`  |
| ㄴ    | 한       | local min (min pooling)            | `한 3 data`  |
| ㄷ    | 핟       | local sum (sum pooling)            | `핟 3 data`  |
| ㄹ    | 할       | local product                      | `할 3 data`  |
| ㅁ    | 함       | local count                        | `함 3 data`  |
| ㅅ    | —        | (use ㅓ vowel for other direction) |              |
| ㅇ    | 항       | local mean (average pooling)       | `항 3 data`  |
| ㅈ    | —        |                                    |              |
| none  | 하       | bare: apply function f over window | `F하 3 data` |

##### Transform families — quality finals are partially applied (arity 2)

**Map (ㄱ)** — element-wise function (needs value arg):

| Final | Syllable | Meaning                                                   | Example              |
| ----- | -------- | --------------------------------------------------------- | -------------------- |
| ㄱ    | 긱       | `max(x, arg)` — clamp below / ReLU                        | `긱 0 data`          |
| ㄴ    | 긴       | `min(x, arg)` — clamp above / cap                         | `긴 255 data`        |
| ㄷ    | 긷       | `x + arg` — shift / bias                                  | `긷 bias data`       |
| ㄹ    | 길       | `x × arg` — scale / multiply                              | `길 2 data` = double |
| ㅁ    | 김       | replicate each unit arg times as a new axis (D46.5)       | `김 3 [1, 2]` = [[1, 1, 1], [2, 2, 2]] |
| ㅅ    | 깃       | flip values only (negate numbers, NOT bools, conjugate complex); never reverses (D46.3) | `깃 data`            |
| ㅇ    | 긍/강/겅 | normalize the whole array / each row / each column to mean 0, variance 1 (깅 unminted: an element has no spread; D46.4) | `강 data`            |
| ㅈ    | 긎/갖/겆 | positions 0, 1, 2… of the flat run / each row / each column (깆 unminted: an element has no position; D46.4) | `긎 data`            |
| ㅍ    | 깊       | discharge absents with arg (fill; §17.5, D42)             | `깊 0 data`          |
| none  | 기       | bare: apply function f                                    | `F기 data`           |

Note: `긱 0` = ReLU, `길 2` = double, `긷 bias` = add bias — common ML ops in single
syllables.

**Select / Filter (ㄴ)** — predicate filter (needs threshold/count arg):

| Final | Syllable | Meaning                                         | Example             |
| ----- | -------- | ----------------------------------------------- | ------------------- |
| ㄱ    | 닉       | `x > arg` — keep above threshold                | `닉 100 data`       |
| ㄴ    | 닌       | `x < arg` — keep below threshold                | `닌 0 data`         |
| ㄷ    | 닏       | leading items while running sum < arg — budget-take | `닏 budget data`    |
| ㄹ    | 닐       | leading items while running product < arg — product-take | `닐 threshold data` |
| ㅁ    | 님       | keep the first N (at most N, SQL's LIMIT; D47.2) | `님 5 data`         |
| ㅅ    | —        | (unminted, D47.4: complement inside a block, `{깃 (x > 3)}니`) |                     |
| ㅇ    | 닝       | within arg σ of mean — outlier removal          | `닝 2 data`         |
| ㅈ    | 닞       | where — positions of the true elements of a Bool vector (D47.3) | `닞 (x > 3)`        |
| ㅍ    | 닢       | keep only present elements (skip; arity 1 — §17.5, D42) | `닢 data`  |
| none  | 니       | bare: filter by predicate f                     | `F니 data`         |

*Proved (D100), at the kernels the select terms call, a comparison, then the true positions,
then the gather:* 닉 p and 닌 p keep what `{x > p}니` and `{x < p}니` keep; a criterion and its
complement split the count; 님 n keeps the first n; 닞 m has as many positions as `{x}니 m` keeps
items; and 냄 v k d keeps what `{x = v}내 k d` keeps. 닏 p keeps the leading items while the
running sum stays below p, so it stops at the first overrun (D110): it is `님 k x` for k the
number of leading running sums below p, `x[닞 (란 ((랃 x) < p))]`. On non-negative Ints the
running sums never fall, so k is the count of all of them below p, `님 (담 (닌 p (랃 x))) x`. With
a negative element the running sum can fall back below p, but the take has stopped:
`닏 2 [3, -2, 1]` is `[]`, while the count form gives `[3]`. 닐 is the same for the running
product. *For lanes of one ordered type (not Float or Result) or one
key lane, and predicates that do not fail.*

Note: spoken/romanized readability is a non-goal — finals like ㄷ/ㅅ/ㅈ neutralize in speech and share RR romanization ("t"), but the design is symbolic; the glyphs are distinct on the page.

**The ㅍ final across the families (D42).** 깊 and 닢 are ㅍ's only minted
cells. Reduce, order, and group are *displaced* — their final slot already
carries the operation kind (닫 is sum via final ㄷ), so the absence-aware
forms are compositions: `닫 (닢 x)` (sum over present), a multi-key sort
with a presence key, discharge-before-grouping. Lift, ref, and combine are
already absence-native (D21 join tagging, D22 keyed policies, D38
lookups-return-Option). Scan and local are the documented gap:
gap-preserving running aggregates and rolling-over-gaps are expressible
only via compound-state scan + projection or the prefix-sum trick, gated on
binding patterns (Design queue); a dedicated mapAccum-class glyph was DECLINED —
lattice syllables are the parallel bulk operations, and mapAccum is
inherently sequential (words for the sequential escape hatch). Shape's ㅍ
question — pad-with-`none, the deliberate unification of manufactured-cell
fill with absence — is decided: padding adds absent cells, so shape needs no
ㅍ syllable (D49.2). Generate's 틒 (array of `none) is
empty until earned.

##### Structure families — quality finals encode transformation type, direction, or alignment policy

**Shape (ㅁ)** — reshape/rearrange (needs size/target arg):

| Final | Syllable | Meaning                                      | Example                |
| ----- | -------- | -------------------------------------------- | ---------------------- |
| ㄱ    | 막       | pad / extend axis with absent cells (D49.2)  | `막 128 matrix`        |
| ㄴ    | 만       | trim / truncate axis                         | `만 64 matrix`         |
| ㄷ    | 맏       | merge / flatten axes                         | `맏 matrix`            |
| ㄹ    | 말       | —                                            |                        |
| ㅁ    | 맘       | tile / repeat axis N times                   | `맘 3 matrix`          |
| ㅅ    | 맛       | transpose (reversal is order's 삿; D49.4)    | `맛 matrix`            |
| ㅇ    | 망       | split / unflatten into parts                 | `망 [4, 8] matrix`     |
| ㅈ    | —        |                                              |                        |
| none  | 마       | bare: permute named axes (with 에 LOC for destination) — §8's design (D49.5) | `t의 ch를 끝에 마한다` |

**Lift / Broadcast (ㅂ)** — higher-order: takes a function, aligns shapes, applies it.
Quality finals encode alignment *policy*; the function operand (glued on the left,
per D14) is always required. The vowel aligns ranks — ㅏ from the right (a vector meets
a matrix's last axis, NumPy's rule), ㅓ from the left (the first axis, APL's) — and the
final aligns lengths (D53.1). The policies are spelled on ㅏ and ㅓ, not ㅗ, which means
outer in every family: an outer combination is map's 고 (D53.4):

| Final | Syllable | Policy                               | Example                          |
| ----- | -------- | ------------------------------------ | -------------------------------- |
| ㄱ    | 박 / 벅  | extend to match larger shape (pads with absent cells) | `+박 A B` = extend, then add     |
| ㄴ    | 반 / 번  | clip to match smaller shape          | `×반 A B` = clip, then multiply  |
| ㄷ    | 받 / 벋  | tile to fill target shape            | `+받 A B` = tile, then add       |
| ㄹ    | —        | —                                    |                                  |
| ㅁ    | 밤 / 범  | strict — error if shapes don't align | `+밤 A B` = add or error         |
| ㅅ    | —        |                                      |                                  |
| ㅇ    | 방 / 벙  | interpolate / resample to match      | `+방 A B` = resample, then add   |
| ㅈ    | —        |                                      |                                  |
| none  | —        | (unminted, D53.5: a policy passed as a function would be a second function operand) |                                  |

*Proved (D103), at the kernels the terms call, for Int arrays and a primitive that takes two Ints
to an Int (+ - × ⌈ ⌊):* on equal shapes every policy but interpolation is the primitive
pointwise, `+밤 a b = a + b`, and so is the zip, `+구 a b = a + b`. Interpolation works in Floats
whatever the lengths, so on equal shapes it is the zip of the two Float conversions:
`+방 [1, 2] [3, 4]` is `+구 [1.0, 2.0] [3.0, 4.0]`, `[4.0, 6.0]`, where `[1, 2] + [3, 4]` is
`[4, 6]` (proved for any function, D107). The flipped operand meets
each pair in order, `(F~)박 b a = F박 a b`, for any F on two vectors under extend or clip. From
the right a lift is a map over rows, `+박 m row = {x + row}가 m`, when the row is as long as a
row of m and m has a row. From the left it is a map over columns, `+벅 m col = {x + col}거 m`,
when the column is as long as a column of m and m has a column. The length condition is
needed: with a longer row the lift extends, `+박 [[1, 2]] [10, 20, 30]` is `` [[11, 22, `none]] ``,
while the map's `+` fails on shapes [2] and [3]. With no rows both keep m's shape [0, 2], since
the map learns a row's result from one run on a stand-in row (D109); the proof still assumes
a row. On vectors extend is pad then apply,
`+박 a b = (막 n a) + 막 n b` for n the longer length, and clip is trim then apply. And `둗 a b = 닫 (a × b)` on two Int
vectors of one length, and `둗 m (틈 c) = m` for an r × c Int matrix.

The function operand can be any function — a math symbol (`+`, `×`, `⌈`), a
Capitalized named function, or an anonymous function (`{x + y}`):

```
+박 matrix vector        — extend vector to match matrix, then add
⌈박 A B                  — extend to matching shape, then elementwise max
×반 A B                  — clip to smaller shape, then multiply
+밤 A B                  — add, but error if shapes don't match (strict)
```

**Keyed lift (ㅐ vowel) — merging keyed series.** On the keyed vowel, the same
finals align *key sets* instead of array shapes (D22, filling the matrix's
"align by key matching ✓" cell): 밴 = shared keys only (ㄴ clip), 백 = union of
keys (ㄱ extend; the unmatched side is absence-tagged, never silently filled), 뱀 =
strict (error unless key sets match). The absence policy rides in the operand via
@ (over, §4.4) — "transform both sides, then combine":

```
+밴 east west               — inner merge: add where both keys present
(+ @ 깊 0)백 east west      — union merge: fill absence with 0, then add
(⌈ @ 깊 -∞)백 A B           — max-merge
+백 A B                      — type error: + rejects Option — absence stays loud

SumMerge = (+ @ 깊 0)백      — name it once (D20); then: east SumMerge west
```

깊 (map+ㅣ+ㅍ, §17.5) is the absence-discharge operation, curried. Keyed
lift is the *series* route; multi-column tables merge via the join route
(§9.4.4).

**Order / Sort (ㅅ)** — sorting direction:

| Final | Syllable | Meaning                                              | Example    |
| ----- | -------- | ---------------------------------------------------- | ---------- |
| ㄱ    | 삭       | descending (greatest first)                          | `삭 data`  |
| ㄴ    | 산       | ascending (least first)                              | `산 data`  |
| ㄷ    | —        |                                                      |            |
| ㄹ    | 살       | —                                                    |            |
| ㅁ    | —        |                                                      |            |
| ㅅ    | 삿       | flip order — reverse existing arrangement (not sort) | `삿 data`  |
| ㅇ    | —        |                                                      |            |
| ㅈ    | 샂       | ascending grade — the positions that would sort the unit, stably (D48.3) | `샂 data`  |
| none  | 사       | bare: sort by comparison function f                  | `F사 data` |

Keyed sorts (ㅐ, D48.6): `샌 k d` and `색 k d` sort the items of d (its major cells)
ascending and descending by the keys k, one key per item (a length mismatch is a
`domain` error); `F새 k d` sorts by a comparison on the keys. Bins (ㅣ + ㅈ, D56.7):
`싲 bounds x` is each element's bin among ascending boundaries, a boundary belonging
to the bin it opens.

##### Relational families — quality finals encode join policy or selection

**Combine (ㅈ)** — align two tables by key. Finals encode the **unmatched-row
policy** — what happens to rows that pair with nothing (D21). Output keeps both
sides' columns; unmatched-side columns are absence-tagged (no silent fills — §17).
In the expression layer a join names its key as its value parameter, a symbol naming a
column both tables have (SQL's USING), written prefix: ``잼 `id A B`` (D57.1). When the
key is named differently on each side, the parameter is a pair, A's key then B's:
``잼 (`customer, `id) orders customers`` (D66). The result keeps the key once, under A's
name. The infix
`A 잼 B` has no slot for a key, so it is not an expression-layer form:

| Final | Syllable | Join policy                                          | Example   |
| ----- | -------- | ---------------------------------------------------- | --------- |
| ㄱ    | 잭       | right join — keep partner(와)-side unmatched         | ``잭 `id A B`` |
| ㄴ    | 잰       | left join — keep primary(를)-side unmatched          | ``잰 `id A B`` |
| ㄷ    | —        | (empty until earned)                                 |           |
| ㄹ    | —        | (empty until earned; cross join lives on ㅗ: 좀, D57.5)     |           |
| ㅁ    | 잼       | inner join — exactly the matched rows                | ``잼 `id A B`` |
| ㅅ    | 잿       | anti-join — primary rows with NO match (NOT EXISTS)  | ``잿 `id A B`` |
| ㅇ    | 쟁       | full outer — keep both sides' unmatched              | ``쟁 `id A B`` |
| ㅈ    | 쟂       | index-pair join — matching (row,row) indices         | ``쟂 `id A B`` |
| none  | 재       | bare: theta-join by match predicate F                | `F재 A B` |

Cardinality ladder: 잼 ⊂ 잰/잭 ⊂ 쟁. Mnemonic: ㄴ's upright stands on the LEFT —
the preserved side (relational algebra's ⟕); ㄱ's leg hangs on the RIGHT (⟖). This
is the one ㄱ/ㄴ pair read on the horizontal axis; every other pair reads vertical —
ㄱ ≈ ⌈ (top bar, toward greater), ㄴ ≈ ⌊ (bottom bar, toward lesser). Old
conflict-resolution merges (sum-merge etc.) are compositions now: align, then zip
the paired columns (§6.8, §9.4.4).

The other structures carry a policy final only where a policy means something (D57.5).
Cross join (ㅗ) has no unmatched rows, so only 좀 (every pair) is minted; a filtered
cross join is 재. Zip by position (ㅣ): 짐 requires equal counts, 진 keeps A's rows, 직
B's, 징 both, absent-padded. Concatenation (ㅡ, UNION ALL): 즘 requires the same columns
(and also concatenates arrays), 증 takes the union of columns, a column one side lacks
being absent there.

**Group / Partition (ㅊ)** — split a dataset into a partition. Finals encode the
**keying mode** — *how* to split, the policy intrinsic to partitioning. The partition
value is index lists per group (§5.7): membership only, content stays in the source
columns. Value groups materialize by indexing: `amount[p]`.

| Final | Syllable | Keying mode                                          | Example                              |
| ----- | -------- | ---------------------------------------------------- | ------------------------------------ |
| ㄱ    | —        | (empty until earned)                                 |                                      |
| ㄴ    | —        | (empty until earned)                                 |                                      |
| ㄷ    | 첟       | sessionize — new group when running sum exceeds arg  | `첟 30 amounts`                      |
| ㄹ    | —        |                                                      |                                      |
| ㅁ    | 첨       | N equal-count chunks, in order (D56.7)               | `첨 4 data` = 4 same-size chunks     |
| ㅅ    | 첫       | runs — cut where the key value changes               | `첫 statuses`                        |
| ㅇ    | 청       | quantile bins — equal-frequency by value             | `청 4 scores` = quartile bins        |
| ㅈ    | 첮       | partition by key — index lists per group             | `첮 region t`                        |
| none  | —        | (retired — see note)                                 |                                      |

Note: per-group **aggregation** is not in this family. Keyed forms — fused, dyadic,
key alongside data — live in the aggregation families on the ㅐ vowel (`댇 key data`
= GROUP BY + SUM; an arbitrary f per group is the grouped form, `F게 data[첮 key data]`,
since `F개 key data` is dispatch, each group's result back in its rows, §4.8, D73). Grouped forms — monadic, consuming a
partition — live there on the ㅔ vowel (`덷 p`; arbitrary f: `F게 p`). See D17: the
old aggregating finals (group+ㄷ = group-sum, etc.) duplicated reduce's menu and made
raw partition inexpressible; the bare form 처f is retired with them. Group (ㅊ)
remains the inverse of combine (ㅈ): combine joins datasets by key; group splits a
dataset by key. ㅊ is the aspirated form of ㅈ, reinforcing the inverse relationship.

**Ref / Identity (ㅇ)** — element selection:

| Final | Syllable | Meaning                              | Example     |
| ----- | -------- | ------------------------------------ | ----------- |
| ㄱ    | —        | (deleted — duplicated 닥/닺; D15)    |             |
| ㄴ    | —        | (deleted — duplicated 단/닺; D15)    |             |
| ㄷ    | —        |                                      |             |
| ㄹ    | —        |                                      |             |
| ㅁ    | 엄       | pick position n along the leading axis — the nth of every lane; absent when outside (D50.1, D50.3) | `엄 3 data` |
| ㅅ    | —        |                                      |             |
| ㅇ    | —        |                                      |             |
| ㅈ    | —        |                                      |             |
| none  | —        | (D63: F of each row of a table is map's 가, `{x.name}가 t`; 어 is unminted) |             |

##### Creation family — quality finals specify what to fill with

**Generate (ㅌ)** — create arrays from a specification:

| Final | Syllable | Meaning                             | Example                        |
| ----- | -------- | ----------------------------------- | ------------------------------ |
| ㄱ    | 특       | filled with ones / max identity     | `특 [3, 4]` = 3×4 ones         |
| ㄴ    | 튼       | filled with zeros / min identity    | `튼 [3, 4]` = 3×4 zeros        |
| ㄷ    | 튿       | iota / range (additive sequence)    | `튿 10` = [0,1,...,9]          |
| ㄹ    | 틀       | geometric sequence (multiplicative) | `틀 [2, 10]` = [1,2,4,...,512] |
| ㅁ    | 틈       | identity matrix / one-hot           | `틈 5` = 5×5 identity          |
| ㅅ    | —        |                                     |                                |
| ㅇ    | —        | (unminted, D51.3: randomness enters through ground tables) |                                |
| ㅈ    | —        |                                     |                                |
| none  | 트       | bare: generate by function f        | `F트 10` = 10 elements by f    |

Note: generate (ㅌ) is the inverse of reduce (ㄷ). Reduce collapses arrays into scalars;
generate expands specifications into arrays. ㅌ is the aspirated form of ㄷ, reinforcing
the inverse relationship.

#### Types per family (D76)

What each family gives, from its inputs' types and its parameter's value, never from the
data, in §5.10's notation; §18 lists every minted cell. α is the data's element type, κ a
keyed form's key type, n the data's rank, p the value parameter and F the function operand.
A rank is part of a type and a length is not, so every family checks ranks and element
types before it looks at a length (§5.12), and fails on data only where its rule says `!err`.
Division is `!err` everywhere, since it fails on zero, and so is Float arithmetic, since ∞ − ∞
and 0 × ∞ have no result (D45.8): a Float sum, product or mean, a shift or scale of Floats,
and a fold, pair or alignment by + − × with a Float side.

- **Map (ㄱ)** — each unit's result takes the unit's place: an element (ㅣ), a row (ㅏ), a
  column (ㅓ), or the whole array (ㅡ). The row and column forms need an axis, `[n≥1]`.
  - Over an array with no units (a matrix with no rows, an empty vector), a function operand
    runs once on a stand-in made of absent cells, as long as a unit would be, and only the
    shape and type of its result are kept (D109): `{x + [10, 20]}가` on a matrix with no rows is
    a 0 × 2 matrix. If the function fails on the stand-in, the map fails. **Open question
    (#77):** whether it should instead give zero lengths with the rank the function's type
    gives, once function operands are typed (#68). A map over a table with no rows is not
    covered yet: it still gives an empty Int array.
  - ㄱ ㄴ ㄷ ㄹ meet each unit and p with ⌈ ⌊ + ×: `[n] α → [n] β`, where β is what the
    primitive gives α and p's type (§5.3). ⌈ and ⌊ take any α, and p of the same type; +
    takes numbers, durations, and a date moved by a duration; × takes numbers, and a
    duration scaled by an Int. On ㅣ, a p of rank r adds r axes (`[n+rank p]`); on a row
    or column, p is a scalar or one vector; on ㅡ, p has the array's rank or none. An
    absent p makes the result `Absent`.
  - ㅁ repeats each unit p times along a new axis: p an Int ≥ 0, `[n] α → [n+1] α`.
  - ㅅ flips each element (D46.3): `[n] α → [n] α` for numbers and durations (negation)
    and Bools (not). ㅇ normalizes numbers to `[n] Float !err` (σ = 0 fails). ㅈ gives each
    element's position, `[n] Int`. ㅍ fills absent elements with p, one present value:
    `[n] α → [n] α'`, never `Absent`, where α' is the type α and p share.
  - The bare form `F기` gives F's result type, unit by unit; a primitive is dyadic, so it
    is refused (D20).
  - ㅗ pairs every element of x with every element of y, `[n] α, [m] β → [n+m] γ`. ㅜ pairs
    corresponding elements of two arrays of one rank, or a scalar with any array,
    `[n] γ !err`, since the lengths must agree. γ is the primitive's type, or F's.
  - ㅐ is dispatch, `F개 k d`: `[1] κ, [n≥1] α → [n] β !err`, each group's result back in its
    rows (D73). ㅔ's `F게 g` gives `Table {key, value}`, or the key and a record's fields
    (D63.5).
- **Select (ㄴ)** — keeps units, so types never change. ㅣ keeps elements of a vector,
  `[1] α → [1] α`; ㅏ keeps rows and ㅓ columns of a matrix, `[2] α → [2] α`. The criteria:
  ㄱ `> p` and ㄴ `< p`, p an α; ㄷ and ㄹ a running sum or product below p, of numbers (ㄷ
  also of texts and durations); ㅇ within p σ, p a number, of numbers, `!err`; ㅁ the first
  p, an Int ≥ 0; ㅍ the present elements. 닞 gives the positions of a Bool vector's trues,
  `[1] Int`. `F니` needs F : α → Bool, and a criterion that may be absent is refused (D47.5).
  On a table, ㅏ keeps rows (the schema, §5.7), ㅓ keeps columns by position or name only
  (D64.2), and ㅣ is refused. ㅐ keeps the items whose keys pass, `F내 k d` and `냄 p k d`
  (p a κ or a vector of κ, none absent, D75): `[1] κ, [n≥1] α → [n] α !err`. ㅔ keeps whole
  groups.
- **Reduce (ㄷ)** — collapses the vowel's axis, `[n≥1] α → [n−1] β`; ㅡ collapses every
  axis, `[0] β`. β by final:
  - ㄱ max and ㄴ min: α, any α, `Absent`, since a lane may have no elements (D45.3);
  - ㄷ sum: an Int, Float, Text (concatenation) or Duration;
  - ㄹ product: a number;
  - ㅁ count: an Int;
  - ㅇ mean: a Float for numbers (an Int mean is a Float, D45.5), α for dates and
    durations, `Absent`.

  The bare form: a primitive with a twin final is that final (D45.2). Another primitive
  folds with the type it gives two elements, which every step must give back (§5.11): `÷다`
  on Ints is a Float fold, and `<다` on Ints is refused. A fold of nothing is `Absent`. ㅜ
  is the inner product, `둗 x y`, of numbers: `[n≥1] α, [m≥1] β → [n+m−2] γ !err`. On a
  table (D63): ㅓ, down each column, gives a Record of each column's β; ㅏ across each
  row and ㅡ need one shared column type, and give `[1] β` and `[0] β`.
- **Scan (ㄹ)** — reduce's finals, running: `[n≥1] α → [n] β`, never `Absent` for
  emptiness, since every prefix has an element.
- **Local (ㅎ)** — the same over windows of p elements, p an Int ≥ 1:
  `[n≥1] α → [n] Absent β`, since the first p − 1 outputs have no full window (D52.2).
- **Shape (ㅁ)** — elements never change type. Along the vowel's axis, p an Int ≥ 0:
  ㄱ pads to length p with absent cells, `Absent`, and ㄴ trims to p, each `!err`, since an
  axis may already be longer than a pad or shorter than a trim (D49.3); ㅁ tiles p times.
  ㄷ merges an axis into the next, `[n≥2] α → [n−1] α`; ㅅ transposes, `[n≥2] α → [n] α`;
  ㅇ splits the axis into the dimensions p names, `[n−1+#p] α !err`, since their product
  must be the axis's length. On ㅡ the forms work on the flat run, so they give `[1] α`, and 믕 gives
  `[#p] α`. ㅐ pivots a table (D65): `맴 [r, c, v] t` and `F매`, whose column key is an Enum
  or a Bool; `맷` unpivots a table, or gives an array's long form.
- **Lift (ㅂ)** — aligns two arrays, then applies F to the aligned pairs:
  `[n] α, [m] β → [max(n, m)] γ`, γ F's type. The vowel says which axes correspond (ㅏ from
  the right, ㅓ from the left), and the final what unequal lengths do (D53): ㄱ extends
  (`Absent`), ㄴ clips, ㄷ tiles and ㅁ is strict (both `!err`), ㅇ interpolates numbers as
  Floats (`!err`). ㅐ merges two tables {key, value} by key (D22): 백 the union (`Absent`),
  밴 the shared keys, 뱀 strictly the same keys (`!err`).
- **Order (ㅅ)** — rearranges units, so types never change: `[n≥1] α → [n] α`. ㅈ gives the
  grade, `[n] Int`, and 싲 each element's bin among ascending boundaries p, a vector of α,
  `[n] Int !err`. A sort compares, so an absent element is refused, and an operand must be
  `<` or `>` (D48.4). ㅐ sorts d's items by the keys, `[1] κ, [n≥1] α → [n] α !err`; ㅔ sorts
  within each group.
- **Ref (ㅇ)** — gathers by position, and a position may be past the end (D50.3): p an Int
  or Ints, `[n≥1] α → [n−1+rank p] Absent α` along ㅏ or ㅓ, and `[rank p] Absent α` from
  the flat run on ㅡ. On a table, ㅓ's 암 picks columns, which are the schema, so a column
  past the last is refused, not absent (D76.2). ㅐ looks up by key, `앰 q k d` with q a κ
  or a vector of κ; ㅔ picks within each group, `엠`.
- **Combine (ㅈ)** — on arrays, 즘 concatenates items of one rank, and the set operations
  즏 즌 즛 compare items, none absent (D59): `[n≥1] α, [n] α → [n] α !err`. On tables it
  joins by a named key (ㅐ, D57, D66), zips by position (ㅣ: 짐 equal counts, `!err`; 진
  A's rows; 직 B's; 징 both), pairs every row (좀), concatenates tables with the same
  columns (즘), and takes the union of columns (증). The schemas are §5.7's; no name may be
  on both sides of a join or a zip (D57.2), and a key column may not be absent.
- **Group (ㅊ)** — gives a partition, `Partition κ` (D17): 칮 by each element's value,
  `[1] α → Partition α`; 첮 by a key vector p, one key per row, keyed by p's type, and
  `!err`, the only grouping a key count can fail; 첨 into p chunks; 첫 into runs; 첟 into
  sessions, p a number; 청 into p quantile bins, of numbers. A table's rows group by 첨 and
  첮.
- **Generate (ㅌ)** — from p alone: ones, zeros or positions in the dimensions p names,
  `[#p] Int`; 틈 an identity matrix, `[2] Int`; 틀 powers, `[1] Int`; `F트` F of each
  position.

**Keyed (ㅐ) and grouped (ㅔ) forms, in every family.** A keyed form takes keys first: an
array with one key per row of its data, `[1] κ`, none absent (D56). It is `!err`, since a key
count that differs from the row count fails on data. A grouped form takes groups, `col[p]`
or `t[p]` (§6.7), and a Groups value takes no other vowel (D76.4). A reduction gives
`Table {key: κ, value: β}`, one row per group in first-appearance order (D35); over an Enum
key every declared value has a row, so max, min and mean are `Absent` there (D67). Over the
rows of a table, a group's result is the key, then each column's aggregate (D63.5), and a
count is `{key, value: Int}`. Scans, windows and sorts keep each row in place.

**The finals whose meaning changes with the vowel.** A final means what its family says,
whatever the vowel, except in 24 places, where the vowel makes a different cell:

- map's bare form and pointwise finals ㄱ ㄴ ㄷ ㄹ on ㅗ (every pair) and ㅜ (corresponding
  pairs), and the bare form on ㅐ (dispatch);
- select's bare form and ㅁ on ㅐ (by key);
- reduce's ㄷ on ㅜ (the inner product, 둗);
- shape's ㅁ and ㅅ on ㅐ (the pivot and unpivot);
- lift's ㄱ ㄴ ㅁ on ㅐ (the keyed merges);
- order's bare form, ㄱ and ㄴ on ㅐ (by key), and ㅈ on ㅣ (싲's bins);
- ref's ㅁ on ㅐ and ㅔ (a lookup, a pick within each group);
- combine's ㄱ ㄴ ㅁ ㅅ ㅇ: a zip on ㅣ, a concatenation, set operation or union of columns on
  ㅡ, the cross join on ㅗ, and a join on ㅐ;
- group's ㅈ, by value on ㅣ and by a key vector on ㅓ.

`garo cells` prints each with its core term (§3.7).

#### Conceptual thread

The quality finals form a consistent set of directions across all families:

| Final | Direction               | Across families                                              |
| ----- | ----------------------- | ------------------------------------------------------------ |
| ㄱ    | toward greater          | max, clamp-below, descending, pad, max-resolve, ones         |
| ㄴ    | toward lesser           | min, clamp-above, ascending, truncate, min-resolve, zeros    |
| ㄷ    | additive                | sum, shift/bias, merge, sum-merge, range, sessionize (running-sum cut) |
| ㄹ    | multiplicative          | product, scale, product-merge, geometric sequence            |
| ㅁ    | cardinality             | count, replicate, tile, first-N, identity matrix, N buckets |
| ㅅ    | flip (type-polymorphic) | negate values, NOT bools, reverse arrays, transpose axes, runs (cut where value flips) |
| ㅇ    | balanced                | mean, normalize, split, interpolate, quantile bins   |
| ㅈ    | index/position          | positions, where, grade, bins, partition-to-indices    |

You learn the direction once and apply it to each family.

**How to read ㄱ/ㄴ — one rule, two tempting misreadings.** The rule: a ㄱ-form is
*built from max* — it pushes values toward the greater, keeps the greater, or leads
with the greatest (닥 outputs it, 긱 IS max curried, 닉 keeps above, 삭 puts it
first). ㄴ mirrors with min. Read "toward greater" as the operation's *push or
preference*, never as: (a) a static barrier — 긱 installs a floor, but its *action*
is pushing values UP, which is why APL/BQN spell the same operation `0⌈x` with the
max/ceiling glyph, and why math's ceiling *function* ⌈2.3⌉=3 rounds upward; or
(b) direction of travel along the output — "ascending" travels upward as a word,
but 산's operation *leads with the least*, so it is ㄴ. Visual anchor: ㄱ ≈ ⌈,
ㄴ ≈ ⌊ — read as the rounding functions (push up / push down), not as lids and
floors. (The one documented exception to this vertical axis is the join pair 잰/잭. The
vertical rule still does half the work — it places the pair on the cardinality
ladder, 잼 ⊂ 잰/잭 ⊂ 쟁, both members keeping *more than the exact matches* — but
left and right are pure mirrors, and mirrors contain no magnitude, so the vertical
rule is silent on which member is which. There, and only there, the horizontal axis
decides: upright position = preserved side (잰's upright stands left, ⟕; 잭's leg
hangs right, ⟖). See D21.)

### 3.4 The bare form as bridge

The bare form (initial + vowel, no final) is the universal escape hatch. It takes an
explicit function operand — glued on its left, per D14 — turning the syllable operator
into a BQN-style modifier, with the operand order matching BQN's exactly:

```
+다  ≈  +´   in BQN     (reduce trailing by +)
⌈다  ≈  ⌈´   in BQN     (reduce trailing by max)
F다  ≈  f´   in BQN     (reduce trailing by any f)
+라  ≈  +`   in BQN     (scan trailing by +)
F가  ≈  f¨   in BQN     (map each by f)
```

Garo folds left for both reduce and scan (D43), so `F다` matches BQN's `f´`, a right
fold, only for associative f; `F라` matches `` f` `` for every f. A bare form whose operand
is a primitive with a quality-final twin is that final: `+다` is 닫, `×다` is 달, `⌈다` is
닥, `⌊다` is 단, and the same on scan (D45.2): one operation, not two that agree (*proved,
D99*). A block is its own operation: `{x + y}다` folds left step by step.

The function operand is supplied either:

- **As a named function**: `+다 matrix` or `F가 matrix`

- **As an anonymous function**: `{x × y}다 matrix` or `{(x × x) + 1}기 data`

- **Via particle syntax**: `matrix를 +로 다한다` (readable mode, "reduce matrix
  by-method +") — the glued dense operand is exactly this 로-phrase with the particle
  elided; the two modes agree on where the function sits.

  Anonymous functions use braces with default arguments `x`, `y`, `z`, or named parameters
  with `⇒` (see §7.8 for full details):

```
{x × x}기 data                   — map square over data
{price ⇒ price × 1.1}기 prices   — map 10% markup over prices
{x + y}다 matrix                  — reduce rows by custom binary function
```

This is the bridge between the syllable layer and the sentence layer. The syllable defines
the structural operation; the function argument — whether a named function, a math symbol,
or an anonymous block — supplies the specific computation.

Note: lift (ㅂ) has no bare form (D53.5), but its policy forms also take a function
operand (`+박 A B`), and produce a
dyadic function that operates on two data arguments. The mechanism is the same — the
open syllable binds the function to its immediate left — but the result takes two
inputs instead of one. See §3.3 for the higher-order arity pattern.

### 3.5 Validity rules

Not every combination of initial × vowel × final is valid. Validity is determined by:

```
valid(initial, vowel, final) iff
  family(initial) admits flow(vowel)
  AND family(initial) admits quality(final)
  AND the combination has defined semantics
```

Rules:

0'. **Quality finals are ㄱㄴㄷㄹㅁㅅㅇㅈㅍ** (nine as of D42; ㅍ =
   absence-aware). Where older text says "the eight quality finals," read
   nine.
0. **The compositional law (D39).** A syllable operator's meaning IS the
   composition of its initial, vowel, and final — nothing else. Any
   resemblance to a Korean word is coincidental; no syllable may be minted
   whose meaning derives from a word-pun rather than its decomposition
   (no word-glyphs, ever — one reading system). Enforcement: the
   decomposition verifier, run on every mint.
1. **Quality finals** (ㄱㄴㄷㄹㅁㅅㅇㅈ) are valid where the family has a natural interpretation
   for that quality direction. Not every family × quality pair is valid — the legality
   matrix (§3.2) specifies which combinations are admitted.
2. **Bare form** (no final) is valid with all families.
3. Not all family × flow pairs are valid — e.g., reduce+elementwise (ㄷ+ㅣ) is questionable,
   shape+grouped (ㅁ+ㅔ) is likely nonsense. The legality matrix (§3.2) specifies which pairs
   are admitted.

### 3.6 Design rationale and boundaries

#### Why three slots

The three-slot structure mirrors the three most fundamental parameters of a data operation:

1. **What** kind of computation (initial = family)

2. **Over what** structural dimension (vowel = flow)

3. **Completed how** (final = quality direction, adapted to context)

The final is hierarchical — its specific meaning depends on the initial. But it's not an
   arbitrary lookup table. Each jamo carries a consistent conceptual direction (ㄱ=toward
   greater, ㄴ=toward lesser, ㄷ=additive, ㄹ=multiplicative, ㅁ=cardinal, ㅅ=flip, ㅇ=balanced, ㅈ=index/position) that adapts to the family
   context. You learn the direction once and apply it everywhere. See `spec.decisions.md` for
   the alternatives considered and rationale.

   The optional final consonant in Hangul (종성) is structurally optional in the script
   itself — a syllable is complete without it. This maps perfectly to the design: the bare
   form is a complete, generic operation, and the final is an optional specialization.

#### Compositional predictability

The most important property of the lattice: **a user who knows the parts can predict the
whole**.

- If you know ㄷ=reduce, ㅏ=trailing axis, ㄷ(final)=additive, you can predict
  닫=row-sum (reduce + trailing + additive = sum along trailing axis).

- If you know ㅅ=sort, ㅏ=trailing axis, ㄱ(final)=toward-greater, you can predict
  삭=descending sort (sort + trailing + greatest-first).

- If you know ㅁ=shape, ㅡ=merge, ㄱ(final)=toward-greater, you can predict
  믁=merge-and-pad-to-larger (shape + merge + extend to fit).

  The conceptual direction provides the thread. The family provides the context. Together
  they're predictable without memorizing a per-cell lookup table.

#### What the lattice does NOT encode

The syllable lattice handles **single-operation semantics** — one operation, one axis,
one quality. Everything else lives outside the lattice:

| Concern                  | Where it lives                            | Why not the lattice                                   |
| ------------------------ | ----------------------------------------- | ----------------------------------------------------- |
| Composition / plumbing   | ASCII combinators (§4): `.` `~` `\|` `@`  | Combinators are a flat list, not a 3-axis concept     |
| Named axes (3D+ tensors) | Particle system (§7, §8)                  | Axis names are open-ended, not a closed set of vowels |
| Multi-step pipelines     | Sentence grammar: 하고 chaining (§7.3)    | Sequential composition is a sentence-level concern    |
| Reactive dependencies    | Topic-comment: 은/는 ... 이다 (§7.3)      | Maintained signals are a different evaluation mode    |
| Shape alignment policy   | Lift (ㅂ) as higher-order function (§3.3) | Policy applies to another operation, not standalone   |
| Performance tuning       | MSA second voice (§11)                    | Performance never affects correctness                 |

The lattice is one layer of a multi-layer system. It encodes what a single operation does.
How operations connect (combinators), what data they name (particles), and how results
persist (reactive declarations) are handled by the layers above it.

### 3.7 What every syllable is made of — the core (D61)

Every syllable is a composition of a few core operations, and the reference interpreter
writes each minted cell as exactly that composition. The core has two layers:

- **Positions (L1).** Operations that compute where values are and never move one: the
  grade (the positions that would sort), where (the positions of the true elements), the
  partitions (positions per group), lookup (where each key is), bins, and the row pairs
  that a join, a zip or a cross join produces. Positions are ordinary Int values (§6.7:
  "every ㅈ-final operator returns positions").
- **Data (L2).** `gather` reads values at positions, absent outside the data (D50.3).
  `each` runs a function on every unit a vowel names and puts the results back in place.
  `pairs` runs one on pairs of units from two data. `aggregate` collapses a lane along a
  relation: all of it (reduce), each prefix (scan), or each window (local). And
  concatenation puts one datum's rows after another's.

So a sort is a gather along a grade, a filter a gather at a criterion's true positions,
and a join the pairs of matching rows gathered from both tables; reduce, scan and local
are one operation with three relations. In a cell's term the vowel appears only as its
units, and the final only as a role: a monoid (ㄷ is +), an order, a criterion, or a
policy for rows with no partner. That makes D39 checkable. No two cells share a term, and
the finals whose term changes with the vowel are exactly these, each by a recorded
decision:

| Family  | Finals          | Why the term depends on the vowel                                        |
| ------- | --------------- | ------------------------------------------------------------------------ |
| map     | bare, ㄱ ㄴ ㄷ ㄹ | on ㅗ and ㅜ the second argument comes from the second array (D46.1); ㅐ hands F the key |
| reduce  | ㄷ              | 둗 is the inner product (D54)                                             |
| select  | bare, ㅁ        | `F내 k d` keeps d's rows whose key passes F (D56.5); 냄 those whose key is one of p, ㅁ reading an exact key match on ㅐ as in 앰 and 잼 (D75) |
| order   | bare, ㄱ ㄴ, ㅈ  | sorting by keys (D48.6); 싲's bins on ㅣ (D56.7)                          |
| ref     | ㅁ              | 앰 looks up by key (D50.4); 엠 picks within each group (D56)              |
| lift    | ㄱ ㄴ ㅁ        | the keyed merges (D22)                                                   |
| group   | ㅈ              | 칮 groups by value, 첮 by a key (D56.1)                                   |
| combine | ㄱ ㄴ ㅁ ㅅ ㅇ  | each structure's policies for unmatched rows (D21, D57, D59)              |

The core is the meaning, not the evaluation strategy (principle 6). Each relation has its
own kernel (a prefix runs in one pass), and an engine may fuse or reorder core operations
wherever the laws allow (§6).

## 4. Combinators — Function Composition and Plumbing

Combinators wire functions together without naming intermediate values. They are the
plumbing between operations. In Garo, combinators use **ASCII symbols**, visually distinct
from Hangul syllable operators. This separation is deliberate: Korean syllables are
operations (what you compute), ASCII symbols are wiring (how you connect computations).

### 4.1 The combinators

| Symbol    | Name         | Definition                  | What it does                               |
| --------- | ------------ | --------------------------- | ------------------------------------------ |
| `.`       | compose ("then") | `f.g x = g(f(x))`       | chain left-to-right: do f, then g          |
| `~`       | swap         | `x f~ y = y f x`            | swap the two arguments                     |
| `\|`      | self         | `f\| x = f(x, x)`           | one argument on both sides                 |
| `@`       | over         | `f @ g x y = f(g(x), g(y))` | transform both sides, then combine         |
| `'k`      | rank         | `F'k x`: F once per rank-k piece | F sees pieces made of the last k axes (D129) |
| `(F G H)` | fork/train   | `(F G H) x = (F x) G (H x)` | apply outer functions, combine with middle |
| `(G H)`   | atop/2-train | `(G H) x = G(H x)`          | math-order composition (≡ `H.G`)           |

Trains are parenthesized groups, not ASCII symbols — they're inherited from BQN's train
semantics (see §14.3). Constant (K combinator) uses anonymous blocks: `{v}` ignores its
argument and returns `v`.

The combinator tier has one further member: **?** (Try — error
reification, BQN ⎊ lineage; minted D42) — `?F` yields the function that
applies F and returns `` `ok v`` / `` `err kind`` instead of entering the
error state. Full model: §17.6.

The **rank** combinator `'` (D129) joins the tier for the same reason: it modifies a
function, and it varies along one axis, a number. `F'k` is F taking pieces of rank k, and
`F'(1, 0)` gives each argument its own rank. It cannot be built from the other
combinators, because it depends on its argument's shape, not only on the wiring. §5.2.2
states what each family hands a function and how the rank cuts that down.

**Types (D76)**, in §5.10's notation:

```
.        : (α → β) → (β → γ) → (α → γ)                 F.G x = G (F x)
<<       : (β → γ) → (α → β) → (α → γ)                 G << F = F.G (§4.7)
~        : (α → β → γ) → (β → α → γ)                   x F~ y = y F x
|        : (α → α → β) → (α → β)                       F| x = x F x
@        : (β → β → γ) → (α → β) → (α → α → γ)         x F@G y = (G x) F (G y)
(F G H)  : (α → β) → (β → γ → δ) → (α → γ) → (α → δ)   (F G H) x = (F x) G (H x)
(G H)    : (β → γ) → (α → β) → (α → γ)                 (G H) x = G (H x)
?        : (α → β) → (α → Result β)                    ?F x = `ok (F x), or `err kind
{k ⇒ v}  : κ → τ                                       a keyed-arm literal (§4.8)
```

The combinators are unconstrained: each works on any types its inner functions take, and
composition carries their constraints inward, so `(긱 0).닫` needs a type both 긱 and 닫
take (Ord and Add: a number). Applied to two arguments, a fork applies F and H to both.
`?` turns data errors into values, never type errors (D70). A keyed-arm literal's arms all
give one type τ, and a function arm takes the value its key carries (D68).

### 4.2 Compose (`.`) — "then" (the Q combinator)

The dot feeds the left into the right — read every dot as **"then"**. The leftmost
function applies first (D19):

```
당.닫 data               — mean, then sum         = 닫(당 data)
깃.닫 data               — negate, then sum       = 닫(깃 data)
(긱 0).달 data           — clamp below 0, then product
```

This is diagrammatic (method-chain) order — the same direction as `orders.amount`
("orders, then project amount") and the same direction 하고 reads at the statement
level. Math/Haskell-order composition (rightmost first) has its own spelling: the
2-train atop `(닫 당)` — mathematics' composition-by-juxtaposition, fg(x) = f(g(x)).

Chains read left-to-right in execution order — the first function acts first:

```
(긱 0).당.닫 data        — clamp below 0, then mean, then sum
```

Compose binds tighter than function application: `당.닫 data` = `(당.닫)(data)`, not
`당.(닫 data)`.

**One rule, not two**: `.` is also field access (`orders.amount`) — and under the
"then" reading these are the same operation, not homonyms. `orders.amount` = "orders,
then project amount." Every dot feeds its left side into its right side:

```
당.닫                    — Function.Function → composition ("mean, then sum")
orders.amount            — value.field → projection ("orders, then amount")
data.닫                  — value.Function → pipe: 닫 data, the data first (D113)
```

A value before a dot followed by a function is a **pipe** (D113, which lifts D19's ban):
the value, then the function, so `amounts.{x > 1}니산님3` is amounts, then filter, sort,
take 3, and a query names its table first. The function after the dot is a whole word
(D112), so one dot heads a chain. The statement layer's 하고 (§7.3) is the readable form
of the same left-to-right flow. (Lexer note: after a digit, `.` followed by Hangul or `(`
is the dot operator, not a decimal point; a value-parameterized form is parenthesized,
`(긱 0).닫`, or has its parameter glued, `긱0.닫` (D112).)

**Passing composed functions to bare forms** — the composed operand precedes the open
syllable (D14), and an open syllable glued to a word takes the whole word (D112), so the
parentheses are optional:

```
(당.닫)기 rows           — map (mean, then sum) over rows
당.닫기 rows             — the same: 기 takes the whole word 당.닫
((긱 0).당)기 rows       — map (clamp below 0, then mean) over rows
긱0.당기 rows            — the same, the parameter glued
```

### 4.3 Swap (`~`) and self (`|`) — the C and W combinators

`~` and `|` are glued after the function they modify, and each fixes how many arguments the
result takes (D8, D131).

**Swap (`~`, C)** takes two arguments and passes them to the function in the other order.

```
x -~ y                   — y - x (swap subtraction)
x ÷~ y                   — y ÷ x (swap division)
n ÷~ 닫 xs               — (닫 xs) ÷ n: the longer argument stays on the right, unparenthesized
```

**Self (`|`, W)** takes one argument and passes it to both sides of a two-argument function.

```
×| x                     — x × x = square
+| x                     — x + x = double
×|기 data                — map square over data (× → | → 기: one leftward modifier chain)
+|기 data                — map double over data
```

Swap is common because evaluation runs right to left (§14.2): it lets the longer argument
sit on the right with no parentheses. Self is common in numeric code: `×|` (square) and `+|`
(double) are two-character idioms for operations that would otherwise need a block
(`{x × x}`, `{x + x}`).

A call with the wrong number of arguments is an error that names the other mark: `×~ 4`
points to `×| 4`, and `3 ×| 4` is refused because self takes one argument. Swapping twice
gives the function back, so `F~~` is `F`, never self.

### 4.4 Over (`@`) — the Ψ combinator

Over takes three functions: a combining function `f`, a transformation `g`, and applies
`g` to both arguments before combining with `f`:

```
f @ g x y  =  f (g x) (g y)
```

The intuition: "transform both sides the same way, then compare/combine the results."
This is useful whenever you want to compare or combine values after normalizing them
to a common basis.

```
         x ─── g ───┐
                     f ──→ result
         y ─── g ───┘
```

**Examples:**

```
- @ 닫 A B               — 닫(A) - 닫(B) = difference of sums
                            "how much bigger is the sum of A than the sum of B?"

÷ @ 당 A B               — 당(A) ÷ 당(B) = ratio of means
                            "how do the averages compare?"

- @ 긍 A B               — 긍(A) - 긍(B) = difference after normalizing
                            "are these datasets similar after normalization?"

= @ 산 A B               — 산(A) = 산(B) = are they equal when sorted?
                            "do these contain the same elements?"
```

Over differs from compose in that it's inherently **dyadic** — it takes two data arguments
and applies the same transformation to each before combining. Compose chains two functions
on a single data path; over splits two data paths through the same function, then merges.

Without over, you'd write `(닫 A) - (닫 B)` with explicit parens, or use a block:
`{(닫 x) - (닫 y)}`. Over eliminates the repetition of `닫` and makes the symmetry
visible: both sides get the same treatment.

### 4.5 Trains — the fork and atop combinators

Trains are parenthesized groups of functions that compose tacitly — no variable names,
no explicit arguments. They follow BQN's train semantics.

#### 3-train (fork)

Three functions in parentheses form a **fork**: apply the outer two functions to the
argument, then combine with the middle function.

```
(F G H) x  =  (F x) G (H x)
```

```
              ┌─── F ───┐
         x ───┤         G ──→ result
              └─── H ───┘
```

The middle function `G` is dyadic (takes two arguments). The outer functions `F` and `H`
are monadic (each takes the input). This is the S/Φ combinator from combinatory logic.

**Examples:**

```
(닫 ÷ 담) x              — (닫 x) ÷ (담 x) = sum ÷ count = average
                            three characters for the most common statistical operation

(닥 - 단) x              — (닥 x) - (단 x) = max - min = range

×|.(닫 ÷ 담) x           — average of squares = mean(x²)
                            square first, then average (dot = "then")
```

#### 2-train (atop)

Two functions in parentheses form an **atop**: apply the right function, then the left.
```
(G H) x  =  G (H x)
```
```
         x ─── H ─── G ──→ result
```
The atop is **math-order** composition — the same function as `H.G` spelled in the
opposite direction. `(G H)` reads like mathematics' fg(x) = f(g(x)) (composition by
juxtaposition, as with composed linear maps AB); `H.G` reads the same function in
execution order ("H, then G"). Use whichever reads better: the train form when you're
thinking in math order or already inside parens, the dot form when you're thinking in
pipeline order.

**Examples:**
```
(깃 닫) x                — 깃(닫 x) = negate(sum(x)) = negative sum

(닫 당)기 data            — map (reduce-sum after reduce-mean) over rows
                            2-train passed as function operand to map
```
#### Longer trains

Trains longer than 3 elements are parsed by grouping from the **right** in chunks of 3,
with an atop at the left end if the length is even — matching BQN/APL (D15):

```
(A B C D E) x            — 5-train: (A B (C D E)) x
                            = (A x) B ((C x) D (E x))

(A B C D) x              — 4-train: (A (B C D)) x
                            = A ((B x) C (D x))
```

```
5-train: (A B (C D E)) x

         x ─────── A ───────┐
                             B ──→ result
              ┌─── C ───┐    │
         x ───┤         D ───┘
              └─── E ───┘


4-train: (A (B C D)) x

              ┌─── B ───┐
         x ───┤         C ──→ A ──→ result
              └─── D ───┘
```

In practice, trains longer than 3 are rare. Most Garo idioms use 3-trains (fork) or
2-trains (atop), occasionally nested: `(Id - (닫 ÷ 담))` = deviation from mean —
each element minus the mean. (`Id` is the standard-library identity function; it is
capitalized because Capitalized identifiers are function-class — see the
classification rules below.) If a
composition is complex enough to need a 4+ train, a pipeline (`하고` chaining) or a
named block is usually clearer.

#### Disambiguating trains from grouped expressions

Since parentheses are used for both trains and expression grouping, the parser must
distinguish them. The rule: **parens containing only functions = train. Parens containing
any values = grouped expression.**

```
(닫 ÷ 담)              — function, function, function → TRAIN (fork)
(닫 scores × weights)   — function, value, function, value → EXPRESSION
```

This requires every token to be lexically classified as a function or a value:

| Classification | Tokens                                   |
| -------------- | ---------------------------------------- |
| **function**   | syllable operators (닫, 담, 기, 삭, ...) |
|                | math symbols (+, ×, ÷, ⌈, ⌊, <, >, ...)  |
|                | composed functions (당.닫, ×\|)          |
|                | **Capitalized identifiers** (F, Avg, Id) |
| **value**      | lowercase identifiers (scores, weights)  |
|                | literals (1, 3.5, true)                  |

This is the same approach BQN uses — lexical role classification determines whether
parenthesized groups form trains or grouped expressions, and identifier **casing**
carries the role for names, exactly as in BQN (D20).

#### Named functions — casing and curried application

**Capitalized identifiers are function-class; lowercase identifiers are value-class.**
One rule, everywhere an identifier appears: formation operands (`F기 data`),
application heads, train elements, combinator operands. This gives Latin identifiers
the property the Hangul operators already have — role visible in the form itself.

Named functions apply **curried**, exactly like the syllable layer's own
partially-applied forms (`긱 0` is the model — the spec has always called it "a
partially applied function"):

```
F n          — partial application: a function value, F with its first slot bound
F n x        — full application
F~ n         — swap, then curry: binds F's SECOND argument
```

The `F~ n` idiom recovers BQN's ⊸/⟜ bind pair from existing machinery — bind-left
is currying, bind-right is swap-then-curry — with no new symbols. Blocks (§7.8) are
thereby reserved for genuinely arbitrary expressions, not routine partial
application.

Function-valued variables work in trains and composition:

```
Avg = (닫 ÷ 담)          — bind a train to a Capitalized name
Avg.닫                    — compose it: average, then sum
(Id - Avg)                — use it as a fork leg: deviation from mean
```

### 4.6 Design rationale and boundaries

#### Why ASCII, not Korean syllables

Combinators are a flat list of ~5 items. The syllable lattice (initial × vowel × final)
encodes concepts with three independent dimensions of variation. Operations like reduce
genuinely vary along three axes (family × axis × quality), making the lattice a good fit.
Combinators don't vary along multiple axes — there's no "compose × trailing × additive."
Using a 3-axis encoding for a 1-axis concept wastes design space and obscures the
language's structure.

ASCII symbols also create a visual layer separation: Korean syllables = data operations,
ASCII = plumbing. A reader scanning Garo code can immediately tell which parts are
computing and which parts are wiring.

#### Why only these combinators

Compose (B), swap (C), self (W), and constant (K) form a **complete combinator basis** —
every combinator in the classical table (B₁ blackbird, B₃ becard, D dove, E eagle, Φ₁
pheasant, etc.) decomposes into compositions of these four. Trains already cover fork
(S/Φ). So four ASCII symbols + trains + blocks can express any combinator.

The higher-arity combinators (dove, eagle, pheasant — 4-7 argument plumbing) are
compositions of the basics and essentially never appear in data work. If you need one,
compose the primitives or write a block.

**Why not before/after (BQN's ⊸/⟜)?** BQN's before (`f⊸g x y = (f x) g y`) and after
(`f⟜g x y = x g (f y)`) bind one argument of a dyadic function. In Garo, quality finals
already handle this: `긱 0` = "clamp below 0" is `max⟜0` in BQN. Particles handle the
remaining cases: `A를 B와 f한다` explicitly labels which argument goes where. Before/after
would be a third mechanism for a problem already solved twice.

#### Why `.` means "then" (D19)

The dot has two traditions: Haskell's compose (right-to-left, an ASCII stand-in for
math's ∘) and method chaining (left-to-right — `data.filter(f).sum()` — the dominant
dot idiom in programming at large). Early drafts used the Haskell reading for
composition while field access used the chain reading — the same glyph reading in two
opposite directions, patched by lexical classification. D19 resolved it: **every dot
feeds its left side into its right side.** Field access and composition become one
rule ("then"), not two homonyms.

Math-order composition loses nothing: the 2-train atop `(F G)` is exactly f∘g, and
it matches mathematics' *other* standard notation — composition by juxtaposition
(AB for composed linear maps, fg(x) = f(g(x))). Each direction owns one idiom:
juxtaposition and trains read math-order; the dot and 하고 read execution-order.

A value before a dot followed by a function is a pipe, the data first (D113): every dot
feeds its left side into its right side. The classification is syntactic, based on token form: syllable
operators, math symbols, composed expressions, and **Capitalized identifiers** are
function-class; lowercase identifiers and literals are value-class (D20). So
`Avg = (닫 ÷ 담)` followed by `Avg.닫` composes, while `orders.amount` projects —
both read "then."

The alternative — a Unicode symbol like `∘` — avoids overloading but adds a third
script (Korean + ASCII math + Unicode combinators); Korean input already requires an
IME, and switching input methods mid-expression is a real workflow cost. `.` is on
every keyboard, in every font, and its chain reading is familiar to more programmers
than its Haskell reading ever was.

#### Relationship to other composition mechanisms

Garo has multiple ways to compose functions, at different syntactic levels:

| Mechanism      | Level      | Example                  | When to use                                |
| -------------- | ---------- | ------------------------ | ------------------------------------------ |
| quality finals | syllable   | `긱 0` = clamp-below     | built-in partially applied ops             |
| `.` compose    | expression | `당.닫` = mean-then-sum  | chaining two+ functions point-free, LTR    |
| `<<` compose   | expression | `닫 << 당` = sum-of-mean | math-order chains: name a concept result-first (§4.7) |
| `~` swap       | expression | `-~` = y - x             | swap two args point-free                   |
| `\|` self      | expression | `×\|` = square           | one arg on both sides point-free           |
| `@` over       | expression | `- @ 닫` = diff-of-sums  | transform both sides, then combine         |
| trains         | expression | `(닫 ÷ 담)` = average    | fork: apply two functions, combine results |
| `{...}` blocks | expression | `{x × x + 1}`            | arbitrary expressions                      |
| 하고 pipelines | sentence   | `data를 F기 하고 닫한다` | multi-step data flow                       |

Use the simplest mechanism that fits. Quality finals and trains cover most cases. Compose
and self handle point-free chaining and common numeric idioms. Blocks are the escape hatch
for anything the terser forms can't express.

### 4.7 Math-order composition: `<<`

Dot builds the flat **process-order** chain — each link feeds left into right,
narrating how the answer is computed. Its mirror — naming a concept by its
composition, result first — is `<<` (D26):

```
Fee = { `small ⇒ 5, `medium ⇒ 2, `large ⇒ 1 } << Tier << Bucket [100, 1000]
Fee = (Bucket [100, 1000]).Tier.{ `small ⇒ 5, `medium ⇒ 2, `large ⇒ 1 }
```

Same function, two reading modes. Law: `A << B ≡ B.A`. Right-associative, same
precedence tier as dot, written **spaced** (dot stays glued for field access).
Read `<<` aloud as "of": *fee is arms, of Tier, of Bucket.*

`<<` is **punctuation**, like dot — not an operator glyph and not a named
function. The constraint is structural: any infix token between two
function-class expressions parses as a fork's middle tine (that is how
`(닫 ÷ 담)` works, and must keep working), so composition connectives must live
at the syntax level, below train grammar. The same constraint rules out infix
named functions (`A Of B` would be a fork) for this job — check it before
proposing any future infix-on-functions form.

The honest accounting of what `<<` adds: with data in hand, whitespace already
reads math-order (`F G x` = F (G x) — Garo's rightward application is Haskell's
`$`, built into the grammar, which is also why no application operators `$`/`<|`
exist). A delayed *pair* is already the 2-train `(F G)`. `<<` earns its keep on
delayed chains of **three or more**, where `(F G H)` is claimed by forks forever —
and it is accepted that `F << G` gives pairs a redundant third spelling, in
exchange for one uniform math-order habit at every chain length. There is no
forward `>>`: dot owns that direction, and a synonym would be pure duplication.

### 4.8 Conditionals — the keyed-arm literal

Garo has exactly **one branching construct**: a function written as labeled
cases (§7.8 for the full syntax; §5.1 for the checking):

```
{ `pending ⇒ Reserve, `approved ⇒ Ship, `denied ⇒ Refund }   : Status → (Order → r)
```

Its type is a plain function `K → V`. For a finite domain, a total lookup table
and a function carry the same information (tabulation) — Garo keeps the
function **interface**: apply-only. No iterating, merging, storing, or comparing
arms; each of those affordances is precisely what would break parse-role
integrity (a lowercase collection holding functions), relational hygiene
(functions in columns have no Eq, Ord, or serialization), or static
exhaustiveness (a runtime-assembled key set the compiler cannot see).
Precedent: Elixir's multi-clause `fn` with atom heads, Haskell's `\case`,
Scala's pattern-matching anonymous functions, the piecewise definition.

What the one construct subsumes:

- **`if`** — Bool is a 2-value enum: `{ `true ⇒ 0, `false ⇒ 5 } customer.member`.
- **Null policies** — absence is a variant: `{ `some v ⇒ v, `none ⇒ 0 }` is what
  `깊 0` (D22/D42) means; arbitrary Option policies are two-arm literals. Since every
  arm's type counts whether or not the arm runs (D91), `{ `some v ⇒ v, `none ⇒ 2.5 }기 [1, 2]`
  is `[1.0, 2.0]`, as `깊 2.5 [1, 2]` is, though no element is absent. Proved for every Int
  and Float pairing (D87, D91), and checked by example for an enum and a Sym fill.
- **Lookup tables** — value arms: `Rates = { `weekday ⇒ 0.8, `weekend ⇒ 1.2 }`.
- **N-way case** — one literal, N arms; no default cascade needed when the enum
  is covered.
- **Choose (BQN ◶), reconstructed from grammar** — a curried literal is dyadic
  (key first, value second), so it sits in a fork's *middle* tine, predicate on
  the left computing the key, Id on the right feeding the value:
  `Abs = ({x < 0} { `true ⇒ Neg, `false ⇒ Id } Id)`. No combinator minted.
- **Ranges — classify, then dispatch.** Predicate/range arms do not exist:
  overlapping predicates would force ordered arms and undecidable coverage
  (ordered branching lives at the statement layer, §7.10). Instead, ranges
  become keys first — bucketize into an enum-labeled key column
  (`첮 (Tier기 (싲 [100, 1000] amounts)) amounts`; cardinality checked, §5.1), then dispatch; or
  compose the scalar route point-free:
  `(Bucket [100, 1000]).Tier.{ `small ⇒ 5, `medium ⇒ 2, `large ⇒ 1 }`.
  The classification is first-class data — group by it, join on it, audit it.
- **Strict selection** — when both alternatives are already-computed columns:
  `Pick mask xs ys` (stdlib), *defined in-language* as dispatch with projection
  arms over the zipped pair. Framed as selection, never as a conditional — both
  arguments are evaluated before Pick runs (the np.where trap, made explicit).
  If one side must not execute, you wanted the dispatch, not the pick.

**Over a column, dispatch is the keyed map cell**: `F개 key data`, operand type
`Key → Group → r` — key-first, curried, exactly the literal's shape; partial
application on the key extracts an arm. Execution: partition rows by key, run
each arm **once, vectorized, over its whole partition**, scatter back through
the same index lists (which are simultaneously the partition and the
inverse-permutation witness — §3's 첮 representation is what makes restoration
exact). Arms are length-preserving (map preserves structure; aggregation is
keyed reduce 댇, dropping rows is select). A key-*ignoring* per-group transform
was never ㅐ's business — that is the ㅔ grouped vowel (`F게 (첮 key t)`), per
D16's split. Laws, the purity precondition, and if-conversion: §6.11. An arm that does
not return its group's rows is a `domain` error, and a group with no rows never runs its
arm, so an untaken arm never executes (D73, amending D56.2's listing of `F개` with the
forms that give one value per group).

**What a key's type says (D68).** The domain an arm's keys come from is the key's type: a
declared enum; Bool (`` `true``, `` `false``); a Result (`` `ok``, `` `err``, §17.6); or
Option, `` `some`` and `` `none``, when those are the literal's only keys, so `` `some``
matches any present value. Every arm's key is in the domain, and the arms cover it or
have an else arm; open Syms always need one, and so does a non-exhaustive enum such as
`Kind` (§17.3). So with no else arm, a key whose checks pass always has an arm (proved,
D87). The literal has one result type, `r` in `Key → r`: the meet of every arm's type its
form gives (a literal's, or the carried value's when the arm gives it back), whether or not
the arm runs, and the taken arm's result is met to it (D91). Arms of no one type are a type
error: `` { `a ⇒ 1, k ⇒ k } `` gives an Int or a Sym. An arm whose type its form does not
give waits for a static pass (D74.5). Applied to one key, a value arm is its value and a function arm takes the
value the key carries: a Result's payload, or the present value under `` `some``. Applied
dyadically, key first (`Key → Group → r`), a function arm takes the second argument and a
value arm is a type error. A pattern may name the carried value, `` `ok v ⇒ v × 2``, as
`` `some v ⇒ v`` does above. An absent key passes through unless the literal has a
`` `none`` arm (§17.5).

## 5. Type System

### 5.1 Base types

Garo has three type domains, corresponding to the three computational modes (§1.2):

| Type           | What it is                                      | Examples                                                  |
| -------------- | ----------------------------------------------- | --------------------------------------------------------- |
| `Scalar t`     | a single value of type `t`                      | `42`, `3.14`, `true`, `` `north_america``                 |
| `Array[r] t`   | a ranked collection of `t` values with rank `r` | `[1,2,3]` is `Array[1] Int`, a matrix is `Array[2] Float` |
| `Table {cols}` | a collection of named columns (keyed records)   | `Table { name: Sym, age: Int, salary: Float }`            |

Scalars are rank-0 arrays: `Scalar t = Array[0] t`. This means every scalar operation
generalizes to arrays via rank polymorphism — there's no separate scalar/array distinction
in the type system.

#### Numeric types

| Type      | Description                                | Type classes                   |
| --------- | ------------------------------------------ | ------------------------------ |
| `Int`     | arbitrary-precision integer                | Eq, Ord, Add, Mul, Num, Negate |
| `Float`   | IEEE 754 double                            | Eq, Ord, Add, Mul, Num, Negate |
| `Complex` | complex number (pair of floats)            | Eq, Add, Mul, Num, Negate      |
| `Bool`    | true / false (not numeric: no 0/1 coercion, D45.6) | Eq, Ord, Not                   |

`÷` on two Ints is a Float: the double nearest to the exact quotient, rounded once
(`7 ÷ 2` is 3.5; D45.5, D60.2). An Int is never converted to a Float first, which
would round twice and overflow past the largest double. An exact zero quotient is
0.0 (`0 ÷ -5`), as an exact zero sum is (§6.1).

An Int and a Float compare by their exact values (D90): `1 = 1.0` is true, and
`9007199254740993 = 9007199254740992.0` is false, though the Int would round to that Float.
So `=` is transitive across Int and Float, and `<`, `⌈` and `⌊` agree with it. Arithmetic
still makes the Int a Float, and `⌈` and `⌊` give a Float, so a chosen Int past 2⁵³ rounds.

#### Symbol and text

Garo distinguishes two string-like types, following K's insight that data work uses strings
in two fundamentally different ways:

| Type   | What it is                         | Type classes             | Examples                              |
| ------ | ---------------------------------- | ------------------------ | ------------------------------------- |
| `Sym`  | atomic label — opaque, indivisible | Eq, Ord                  | `` `north_america``, `` `pending``    |
| `Text` | character sequence, one element (D71) | Eq, Ord, Concat, Reverse | `"hello world"`, `"user@example.com"` |

**Symbol (`Sym`)** is the default for categorical data: region names, product IDs,
department codes, status labels. Symbols support equality (for grouping/joining), ordering
(for sorting), and nothing else. You can't index into a symbol, split it, or reverse it.
This is deliberate — most data work treats string columns as labels, not as character
sequences. Symbols are interned (stored as integer codes internally) for efficient
comparison and grouping.

**Text (`Text`)** is for when you need to decompose: extracting domains from emails,
parsing log messages, searching for patterns. A text is one element (D71): arrays are
rectangular (D45.10), so a column of texts of different lengths could not be an
`Array[1] Char` each. It has equality and order (by code point) and concatenation, which
is its sum (`닫 ["ab", "cd"]` is `"abcd"`, §5.5). Taking a text apart into characters,
and the pattern predicates below, wait for their own design (Design queue #59).

In practice, most table columns are `Sym`. You reach for `Text` when you need to look
*inside* a string, not just compare or group by it.

#### Enum (categorical)

Enums are symbols with a declared finite set of valid values:

```
enum Status = `pending | `approved | `denied
enum Region = `north_america | `europe | `asia | `latam
```

Enums satisfy `Eq` and `Ord`, and the order is the declaration order (D24).
They enable:

- **Exhaustiveness checking**: a keyed-arm literal (§4.8) over an enum is checked
  at its formation site — arm keys must cover the declared value set (or include
  an identifier else-arm), and duplicate keys are a formation error. Coverage is
  **exhaustiveness**; no-duplicates is **nonredundancy**. Both reduce to set
  comparisons precisely because patterns are flat enum literals — the
  restriction is what makes checking decidable. Totality is then carried in the
  arrow type: checked once, never re-verified downstream

- **Efficient storage**: stored as integer codes, not strings

- **Ordered categories**: `Status` could be ordered by severity; `Region` might not have
  a meaningful order

  Enums are subtypes of `Sym` — anywhere a `Sym` is accepted, an enum value works. The
  reverse is not true: `Sym` is open (any atomic string), enums are closed (fixed set).
  So an enum value equals the Sym of its name, and an array mixing the two is a Sym
  array; but a Sym has no place in the declaration, so the two have no order between
  them, and two different enums never mix (D67). `` `none`` cannot be declared: it is
  absence (D33).

**Enum names are function-class ordinal decoders (D24).** An enum is stored as
integer codes with declaration order defining Ord — and the capitalized name
denotes that bijection: `Tier : Ordinal → Tier`, so `Tier 0` evaluates to
`` `small``. This rides D20's casing rule with no exception (enum names were
already capitalized), and it is what lets a classifier label buckets: boundary
bucketing is bins, then the enum decode, then 첮 (D56.7) —
`첮 (Tier기 (싲 [100, 1000] amounts)) amounts`. N boundaries must yield exactly
|enum| buckets (checked at compile time), and 첮 over an enum-typed key keeps every
declared value as a group, in declaration order, empty ones included, because the
key set comes from the type, not the data (D24, D56.7; contrast SQL GROUP BY
silently dropping empty groups).

Classifier boundaries are **left-closed** (D35): a boundary belongs to the
bucket it opens — in `싲 [100, 1000]`, the value 100 is mid-tier ("100 and
up"). This matches np.digitize, the histogram convention, the half-open-range
tradition, and the APL/J interval index; pandas cut's right-closed default is
rejected as a known gotcha. The same ruling governs the bins operation 싲
(D56.7): boundaries belong to the bucket they open, everywhere.

#### Date and duration

Date/time types extend the numeric tower with non-standard arithmetic:

| Type       | Description                                | Type classes         |
| ---------- | ------------------------------------------ | -------------------- |
| `Date`     | calendar date                              | Eq, Ord              |
| `Time`     | timestamp (date + time of day)             | Eq, Ord              |
| `Duration` | time span (difference between dates/times) | Eq, Ord, Add, Negate |

Garo writes no date literal, since `2026-11-27` already reads as two subtractions:
`Date [2026, 11, 27]` makes a date, and `Days 30` a duration of whole days (D72). A date
is a day count on the proleptic Gregorian calendar, so `Date [2026, 2, 30]` is a `domain`
error, not March 2nd. `Time` waits for its own design.

The arithmetic rules:

```
Date - Date = Duration          — subtraction produces a duration
Date + Duration = Date          — shift a date forward/backward
Duration + Duration = Duration  — durations are additive
Duration × Int = Duration       — scaling a duration
Date + Date = ✗ (type error)    — adding two dates is nonsense
```

This means:

- `당 dates` (mean of dates) is valid — mean is defined as sum-of-durations-from-epoch
  ÷ count, which produces a Date, rounded down to a whole day (D72)
- `닫 dates` (sum of dates) is a type error — dates are not `Add`
- `닫 durations` (sum of durations) is valid — durations ARE `Add`
- `닥 dates` (max date) is valid — dates are `Ord` (latest date)
- `산 dates` (sort dates) is valid — chronological ordering

#### Pattern matching on text

Pattern matching is a predicate, not a syllable operator. It composes with the select
family (ㄴ) via bare form:

```
니 {x matches "^[A-Z]"} names          — filter names starting with uppercase
니 {x contains "smith"} names           — filter names containing "smith"
니 {x ends_with ".com"} emails          — filter .com emails
```

`matches`, `contains`, `starts_with`, `ends_with` are named predicate functions in the
standard library. They produce `Bool`, which feeds into select's bare form. No new
syllable operator needed — the bare form + predicate function covers pattern matching.

For text decomposition, existing families apply because `Text = Array[1] Char`:

```
만 5 text                 — take first 5 characters (shape + trim)
맏 texts                  — concatenate array of texts (shape + merge)
망 "@" email              — split email on "@" → ["user", "example.com"]
```

The `망` (shape + split) with a string delimiter argument is a natural extension of the
shape family — instead of splitting an axis at a numeric position, split a text at a
pattern. This reuses the shape family's "split" final (ㅇ) with a text-appropriate
parameter.

### 5.2 Rank polymorphism

Most syllable operators are rank-polymorphic — they operate at a specific rank relative
to the input, not at a fixed rank. The vowel determines which axis, and the operation
applies along that axis regardless of the total rank:

```
닫 : Array[n] t → Array[n-1] t    (where n ≥ 1, t : Add)

닫 [1,2,3]       : Array[1] → Scalar       — vector → scalar
닫 matrix         : Array[2] → Array[1]     — matrix → vector (row sums)
닫 tensor         : Array[3] → Array[2]     — 3-tensor → matrix
```

The general pattern for reduce:

```
reduce(vowel) : Array[n] t → Array[n-1] t
scan(vowel)   : Array[n] t → Array[n] t       — same rank (running aggregation)
map(vowel)    : (t → t) → Array[n] t → Array[n] t   — same rank
select(vowel) : (t → Bool) → Array[n] t → Array[n] t — same or fewer elements
```

The vowel selects the axis, but the rank relationship is fixed by the family:

| Family        | Rank change               | Notes                          |
| ------------- | ------------------------- | ------------------------------ |
| reduce (ㄷ)   | n → n-1 (ㅡ: n → 0; ㅜ: n, m → n+m-2) | collapses one axis; ㅡ collapses all of them (D45); ㅜ is the inner product |
| scan (ㄹ)     | n → n                     | same shape, running values     |
| local (ㅎ)    | n → n                     | same shape, windowed values    |
| map (ㄱ)      | n → n (ㅁ: n+1; ㅗ: n, m → n+m) | a unit's result takes its place; ㅁ repeats each unit along a new axis |
| select (ㄴ)   | n → n (or fewer elements) | same rank, subset of elements  |
| shape (ㅁ)    | n → m                     | rank may change (merge, split) |
| lift (ㅂ)     | (n, m) → max(n,m)         | broadcast alignment            |
| order (ㅅ)    | n → n                     | same shape, reordered          |
| combine (ㅈ)  | (n, n) → n                | arrays of one rank; tables by §5.7's schema rule |
| group (ㅊ)    | n → Partition             | index lists per group — membership only, content stays in source (D17) |
| keyed agg (ㅐ vowel) | (key, n) → per-key     | fused partition + aggregate, e.g. 댇 |
| grouped agg (ㅔ vowel) | Partition → per-group | consumes a partition, e.g. 덷 |
| generate (ㅌ) | specification → n         | creates new array              |
| ref (ㅇ)      | n → n-1+rank p (ㅡ: rank p) | positions in, items out; a position past the end is absent |

#### 5.2.1 A function's item (D124)

A vowel names an axis counted in the array the operator receives. When that array gains
axes on the left, as one order becomes a log of orders, ㅏ still names the same axis, but ㅓ
and ㅡ do not. `듣 [30, 20, 10]` is 60, the size of one order; `듣` over two orders' sides,
`[[30, 20, 10], [50, 40, 25]]`, is 175, every side of both, where `닫` gives `[60, 115]`.

A function may declare what one item of each argument looks like: a rank, written `'k`
(D129), or a record type for one row of a table. A call lines the item up with the right end of the argument's shape;
what is left over on the left is the stack, and the function runs once per position in it.

```
Size = {듣 x}'1              — one item is one vector, of any length (D129)

Size [30, 20, 10]            — shape (3), nothing left over: runs once, 60
Size m                       — m of shape (2, 3), (2) left over: runs twice, [60, 115]
Size w                       — w of shape (7, 2, 3), (7, 2) left over: a 7 × 2 array
Size 30                      — shape (), smaller than one item: a type error
```

Inside the function its parameter is exactly one item, so the vowels count in one item and
stacking cannot move them. A function that declares nothing treats its whole argument as one
item. With several arguments, equal leftovers pair up, an argument with no leftover is reused
for every item of the other's (D45.9's rule, from one value to one item), and any other
mismatch is a `domain` error. Declare functions that are reused; mark a one-off block with
`'k`, or wrap it with `가`, which is `'1`.

A signature line may declare the same item as a type, for a reader who wants to see the shape
the function takes (D130):

```
Size : [1] Float → Float     — means the same as Size = {듣 x}'1
Size = {듣 x}
```

If a definition has both a signature and `'k`, they must agree, or the program has a type
error. A rank variable, as in `Avg : [n] Float → Float`, means the whole argument. A signature
also says what a rank cannot, such as element types and one row of a table, and it never
writes `!err`, which stays inferred (§17.2). A mark where the function is used cannot change a
declared item: `Size'0` is a type error, and `Size'2` changes nothing.

#### 5.2.2 What a function operand receives (D129)

An operation that calls a function makes three choices, each in its own place:

- **the path**, the axis it travels along, is named by its vowel;
- **the pattern of calls** is its family's: map calls F once per piece; reduce calls F on
  the running total and the next slice; scan does the same and keeps every running total;
  order compares two slices; local hands F a window of p slices;
- **the piece**, how much of the data F receives, is F's rank.

The operation sets the largest piece: 그 the whole argument, 가 one lane, 기 one number, and
reduce and scan the whole slice along their path. The rank only cuts that piece down. On a
week of shipping boxes, shape (7, 2, 3) for day, box and side, with → for the axis travelled,
■ for the axes inside one piece, and · for the axes F runs across:

```
                           day  box  side
F'0더 week                  →    ·    ·      fold over days; F sees two numbers
F'1더 week                  →    ·    ■      fold over days; F sees two boxes
F'2더 week                  →    ■    ■      fold over days; F sees two whole days
F'2 week                         ■    ■      F runs once per day
F'1 week    = F가 week            ·    ■      once per box
F'0 week    = F기 week            ·    ·      once per number
F'2가 week                  a type error: 가 hands F one box, smaller than a day
```

An unmarked block sees the whole slice, as an undeclared function sees its whole argument
(§5.2.1), and `'0` asks for single numbers. `+`, the reduce finals, and every function that
works number by number give the same results at any piece size. The size matters for a
function that looks at a whole piece at once: `Heavier'2더 week`, where `Heavier` keeps the
heavier of two days, is a fold only with pieces of rank 2. Generate calls its function on
indices, not data, and lift, ref and group call no function; they run at a rank by wrapping,
`{…}'2 week`. Which slice select receives on arrays of rank 3 and up, and the exact slices
for local, order, shape's pivot and combine, are open (D129.11).

### 5.3 Type classes

Quality finals impose constraints on the element type. These constraints are expressed as
type classes (traits):

| Type class | What it requires                 | Types that satisfy it                                   |
| ---------- | -------------------------------- | ------------------------------------------------------- |
| `Eq`       | equality comparison              | all types                                               |
| `Ord`      | total ordering (>, <, max, min)  | Int, Float, Sym, Enum, Bool, Date, Time, Duration, Text |
| `Add`      | addition, subtraction, zero      | Int, Float, Complex, Duration                           |
| `Mul`      | multiplication, one              | Int, Float, Complex                                     |
| `Num`      | `Add` + `Mul` + numeric coercion | Int, Float, Complex                                     |
| `Concat`   | concatenation, empty             | Text, Array                                             |
| `Negate`   | additive inverse                 | Int, Float, Complex, Duration                           |
| `Not`      | logical complement               | Bool                                                    |
| `Reverse`  | structural reversal              | Array, Text                                             |
| `Flip`     | type-polymorphic flip (§3.3)     | `Negate` ∪ `Not` ∪ `Reverse`                            |

`Flip` is special — it's a union class. The ㅅ final dispatches to `Negate` for numbers,
`Not` for booleans, `Reverse` for arrays/text. The type system resolves which one applies
based on the element type.

`Concat` is separate from `Add` — string concatenation is not addition. `닫` (reduce +
additive) on text concatenates; on numbers it sums. The final (ㄷ = additive) dispatches
to `Add` for numeric types and `Concat` for text/arrays. Both are monoidal (associative
with identity), but they're distinct operations.

The type class membership determines which syllable operators are valid on which types:

| Type     | Eq   | Ord  | Add  | Mul  | Num  | Concat | Flip    |
| -------- | ---- | ---- | ---- | ---- | ---- | ------ | ------- |
| Int      | ✓    | ✓    | ✓    | ✓    | ✓    |        | Negate  |
| Float    | ✓    | ✓    | ✓    | ✓    | ✓    |        | Negate  |
| Complex  | ✓    |      | ✓    | ✓    | ✓    |        | Negate  |
| Bool     | ✓    | ✓    |      |      |      |        | Not     |
| Sym      | ✓    | ✓    |      |      |      |        |         |
| Enum     | ✓    | ✓*   |      |      |      |        |         |
| Text     | ✓    | ✓    |      |      |      | ✓      | Reverse |
| Date     | ✓    | ✓    |      |      |      |        |         |
| Time     | ✓    | ✓    |      |      |      |        |         |
| Duration | ✓    | ✓    | ✓    |      |      |        | Negate  |

*An enum's order is its declaration order (D24).

This table is the bridge between types and operations. A data analyst can read it as:
"what can I do with a column of dates?" → Eq (filter for equality), Ord (sort, max, min,
compare), and nothing else. No sum, no mean, no scale. But durations — differences between
dates — unlock Add, so `닫 (dates - start_date)` (sum of durations from a reference) works.

### 5.4 Quality final constraints

Each quality final requires specific type classes. This table shows the constraint each
final imposes on the element type:

| Final | Direction      | Required class    | Why                                                          |
| ----- | -------------- | ----------------- | ------------------------------------------------------------ |
| ㄱ    | toward greater | `Ord`             | max, clamp-below, descending — all need ordering             |
| ㄴ    | toward lesser  | `Ord`             | min, clamp-above, ascending — all need ordering              |
| ㄷ    | additive       | `Add` or `Concat` | sum, shift — need addition; text concat dispatches to `Concat` |
| ㄹ    | multiplicative | `Mul`             | product, scale — need multiplication                         |
| ㅁ    | cardinality    | (none)            | count, first-N, tile — structural, not element-dependent; count still propagates absence (D45.4) |
| ㅅ    | flip           | `Flip`            | negate, NOT, reverse — depends on element type               |
| ㅇ    | balanced       | `Num`, or affine over a `Num` duration | mean is an affine combination (weights sum to 1) — valid on Date/Time, returning the input type (D15); normalize (긍/강/겅, D46.4) stays `Num`-only |
| ㅈ    | index/position | (none)            | enumerate, where, grade — return indices, not values         |

The bare form (no final) inherits its constraint from the function operand: `+다 matrix`
requires whatever `+` requires (`Add`).

### 5.5 Operation type signatures

Combining family, rank change, and quality constraints gives each syllable its signature:
§3.3 states the rule per family, and §18 lists every minted cell's, printed from the rule
the reference interpreter checks (§5.11). Representative ones, in §5.10's notation:

```
— Aggregation (complete — arity 1)
닫 : [n≥1] t → [n-1] t                  t : Int, Float, Text (concatenation) or Duration
닥 : [n≥1] t → [n-1] Absent t           any t; a lane of nothing has no max (D45.3)
담 : [n≥1] t → [n-1] Int                (count)
당 : [n≥1] t → [n-1] Absent u           u : Float for numbers (an Int mean is a Float,
                                          D45.5), t for Date and Duration

— Transform (partially applied — arity 2)
긱 : t → [n] t → [n] t                  any t (clamp below); a vector p adds an axis
긷 : p → [n] t → [n] u                  u : what t + p gives (§5.3): numbers,
                                          durations, a date moved by a duration
길 : p → [n] t → [n] u                  u : what t × p gives: numbers, a duration
                                          scaled by an Int
깃 : [n] t → [n] t                      t : Int, Float, Bool or Duration (negate or
                                          NOT; never reverses, D46.3)

— Structure
막 : Int≥0 → [n≥1] t → [n] Absent t !err   (pad with absent cells, D49.2)
산 : [n≥1] t → [n] t                    any t, none absent (a sort compares, D48)

— Bare form (takes function)
다 : (t → t → t) → [n≥1] t → [n-1] Absent t   (fold; a lane of nothing is absent)
기 : (t → u) → [n] t → [n] u                  (map — can change element type)

— Higher-order (lift)
박 : (a → b → c) → [n] a → [m] b → [max(n,m)] Absent c   (extend pads with absent cells)
```

### 5.6 Combinator types

The combinators' types are §4.1's: compose, `<<`, swap, self, over, the fork and atop
trains, Try and the keyed-arm literal.

These are unconstrained — they work on any types that satisfy the inner function's
constraints. Composition propagates constraints inward: `(긱 0).닫` requires
`t : Add ∩ Ord` because 긱 requires `Ord` and 닫 requires `Add`.

### 5.7 Collection types

A table's type is its schema (§2.2, D62):

```
Table { name: Sym, age: Int, salary: Float, position: [2] Float }
```

**The schema rule (D64, principle 15).** Every operation computes its output schema from
its inputs' schemas and the values of its parameters, never from the data. This is the
rule §9.17.7 found unstated. It is what lets a pipeline be typed before it runs, and what
licenses an optimizer to reorder its steps (§6.3, §6.8).

| Operation                                        | Output schema                                                    |
| ------------------------------------------------ | ---------------------------------------------------------------- |
| `t.c`, `t의 c`                                   | the column: `Array[(n) ++ s_c] t_c`                               |
| `암 names t`, `암 positions t` (projection)      | those columns, in the parameter's order                          |
| `엄 i t`, `t[i]`                                 | a record of t's names, every column `Absent`; for a vector of positions, likewise a table (a position may be past the rows, D50.3, D74) |
| 나 남, 샌 색, 먼 멈 (rows)                        | t's schema                                                       |
| 먹 (rows padded with absent rows)                | t's names, every column `Absent`                                 |
| 낲 (the complete rows)                           | t's names, no column `Absent`                                    |
| `덛 t` and every reduction down the columns      | a record: each column's aggregate type (count Int; mean Float for an Int column and the column's type otherwise, §5.5; else the column's); max, min and mean `Absent`, since a table may have no rows (D45.3, D74) |
| `닫 t` (ㅏ), `듣 t` (ㅡ)                           | an array of the shared type, or a scalar                          |
| scans and windows down the columns, `기 F t`     | t's names, each with its result type; a window's columns `Absent` (D52.2, D74) |
| keyed and grouped aggregation, `F게`             | `Table {key: k, value: v}` (D56.2); when F gives a record per group, the key and the record's fields (§9.8.2) |
| joins                                            | the key under A's name, A's other columns, B's other columns (B's key is dropped when it is named differently, D66); one name on both sides is a type error (D57.2) |
| `잿`, the set operations, `즘`                   | A's schema; for the set operations and 즘, B's must be the same   |
| `증`                                             | the union of the columns, A's first                              |
| `맴`, `F매` (pivot)                              | the row key, then one column per declared value of the column key |
| `맷` (unpivot)                                   | the row key, the key-names column (Sym), the value column        |

An operation whose schema would depend on the data is refused, as the rule's direct
consequence: selecting columns by a predicate on their values (`F너 t`, `넢 t`), and
pivoting over a key that is not an Enum or a Bool, are type errors. Selecting columns by
position (`넘 n t`, `암 j t`) or by name (`암 names t`) is allowed, since the parameter
states the schema.

The schema also says which columns may be absent (§2.2): 잰, 잭 and 쟁 make the side
without a partner `Absent t`, as do 막 and 먹 (padding), 앰 (a key not found), the
pivots (a pair with no value), a gather by position, reductions to max, min or mean,
windows, a map final whose parameter is absent, and a keyed max, min or mean over an
Enum key, whose unused values are empty groups (D74). `깊 p` makes a column present
again, of the type the column and p share (§5.3), whether or not any cell was present.
An aggregation over no groups gives the same columns and types it gives over some.

The reference interpreter checks the rule (D64): a second path computes each table or
record result's schema from the input schemas and the parameters' values alone, and every
example's result, and every minted cell on tables with absent cells, no rows and shaped
cells, must conform: the same names, types and cell shapes, and no absent cell in a column
the rule calls present.

Column access via 의 (POSS) projects a column as an array:

```
employees의 salary : Array[1] Float
```

Combine (ㅈ) requires matching key types and concatenates schemas; policy finals
that keep unmatched rows absence-tag the missing side (D21):

```
잼 `key A B : Table {key: k | s} → Table {key: k | t} → Table {key: k | s ⊎ t}
              (inner join — matched rows only, both sides' columns)

잰 `key A B : Table {key: k | s} → Table {key: k | t} → Table {key: k | s ⊎ Absent t}
              (left join — unmatched A-rows carry absence-tagged t-columns)
```

Group (ㅊ) produces a partition — index lists per key. The key is a **value** (a column
or array of key values; computed keys are expressions like `date의 month`), not an
extractor function (D17):

```
첮 key t   : Array[n] k → Table t → Partition k
             where Partition k = per key, Array[1] Int (row positions)

col[p]     : Array[n] v → Partition k → per key, Array[1] v   (materialize value groups)
```

Keyed and grouped aggregation forms constrain the aggregated column, not the key:

```
댇 key col : Array[n] k → Array[n] v → Table {key: k, value: v}   where v : Add
덷 col[p]  : per key, Array[1] v → Table {key: k, value: v}       where v : Add
```

**Row order is semantic (D35).** A table is an ordered sequence of rows — list,
not bag. Equality is ordered equality; scans, take/drop, window functions
(§9.14), and positional alignment (첮 index lists, scatter-back, §10.2's oracle
comparison) are well-defined because order is part of the value. The
array-relational fusion forces this (columns are arrays; arrays are ordered;
kdb+/q precedent) — SQL's order-undefined-until-ORDER-BY is rejected.
§18 states each operation's output order: by default the input's; a group-by's
keys in first-appearance order (an Enum key's in declaration order); a join's
left-major.

How the vowels act on a table, and so which units each operation above runs over, is
§2.2.1 (D63). The quality finals impose the same type classes on a table's columns as on
arrays (§5.3, §5.4).

### 5.8 Named axis types (sketch)

Named axes allow the particle system (§8) to refer to specific dimensions of a tensor
by name. The type system must support declaring and tracking these names:

```
images : Array[batch, channel, height, width] Float32
```

When an operation targets a named axis, the result type drops or transforms that axis:

```
images의 channel를 닫한다 : Array[batch, height, width] Float32
```

The full design — how axis names are declared, how they propagate through operations, how
they interact with rank polymorphism, and whether they're structural or nominal — is
deferred. The particle system (§8) specifies the syntax for using named axes; this section
will eventually specify the type-level semantics.

### 5.9 Inferred error-possibility — the `!err` channel (D36)

Every signal's type carries an inferred, never-written error-possibility
channel: `revenue : Float` (total body — can never error) vs `avg_price :
Float !err` (a partial operation in the body) vs consumers inheriting it.
Computed by the totality analysis §10.6 mandates; the static shadow of
§10.5's error contagion. Full treatment: §17.2.

### 5.10 The type language (D76)

A **value's type** is its kind and, for an array, its rank, its element type, and whether it
may hold absent elements. Its lengths are not part of its type: they are data (D64).

| Form | What it is |
| --- | --- |
| `[n] α` | an array of rank n whose elements are α (§5.1's `Array[n] α`); `[0] α` is a scalar |
| `Absent α` | elements that may be absent, `` `none`` (§17.5, D62.4): `[n] Absent α` |
| `Table {c: t, …}`, `Record {…}` | a schema (§5.7): names, cell types, the columns that may be absent |
| `Partition κ` | a grouping's index lists, keyed by κ (D17) |
| `Groups of [n] α`, `Groups of Table` | value groups `col[p]`, or row groups `t[p]` (§6.7, D63.5) |
| `t → u` | a function: a block, a named function, or a syllable with its operand (§4) |
| `!err` | may fail on data although well typed: a `domain` error (§5.9, §17.3) |

A signature reads `p → x → result`, the parameter first and the data last, as they are
written (§3.3). In §3.3 and §18:

- α is the data's element type, and κ a keyed form's key type. "Any α" is every element
  type: Int, Float, Bool, Sym, an Enum, Text, Date and Duration.
- n and m are input ranks: `[n≥1]` needs an axis, and `[1]` takes a vector only.
- p is the value parameter: `rank p` is its rank, and `#p` its number of entries (a scalar
  has one).
- F is the function operand. "F decides" means the result's type is F's result type.

**What is a type, and what is data.** An element type, a rank, a cell's shape and an enum's
values are types. Lengths, which elements are present, and the values themselves are data.
A rule may branch on the first and never on the second (D64, D76). So two arrays of ranks 1
and 2 never pair element by element, whatever their lengths, while two vectors of lengths 2
and 3 fail on data (`!err`).

### 5.11 The type rule (D76.1)

Every minted cell has a type rule: §3.3 states it per family, and §18 lists it per cell. The
rule computes a cell's result type from its inputs' types and its parameters' values, and
never from the data, so a program is typed before it runs. §17.9's production profile
refuses one that has a static error.

1. **A closed program gets a type or a static error.** Without a function operand, an
   application the rule gives no type is a type error. Only a function operand's result
   type can leave a result open ("F decides"), until F itself is typed.
2. **What a cell takes holds whatever its operand.** A function cannot make a table into an
   array. A join or a keyed merge takes tables; keys, pairs of elements and lift take
   arrays; a grouped (ㅔ) form takes groups, and only it does, except `F그`, F of the whole
   value. A row or column form needs an axis, and a form that needs a table's rows as
   arrays needs one shared column type (D63.1).
3. **Element types follow §5.3 and §5.4.** A final requires its type class of every
   element, and a primitive gives the type §5.3 says for its two element types. Ints and
   Floats meet as Floats, and no other types convert (D45).
4. **Nothing present takes its use's type.** `[]` and `` [`none] `` have no element type
   yet. The sum and product of nothing are the Ints 0 and 1; the mean, max and min of
   nothing are absent.
5. **Absence is part of the type.** A result may be absent where a lane may be empty (max,
   min, mean, a fold), where a window is not full, where a pad, a gather by position, an
   unmatched key or row, or an extending alignment supplies no element, and where a
   parameter may be absent. A fill (깊) or a skip (닢) gives a present type.
6. **A fold keeps its type** (D76.3). A fold by a primitive with no quality twin has the type
   the primitive gives two elements, and every step must give that type back. `÷다` on Ints
   is a Float fold, so `÷다 [8]` is 8.0. `<다` on Ints is refused: `<다 [3]` would be 3,
   `<다 [1, 2]` true, and `<다 [1, 2, 3]` an error, a type that depended on the length.
7. **`!err` marks where data can fail.** A count, length or value the types cannot settle:
   a key count against the rows, two lengths that must agree, a division by zero, Float
   arithmetic with no result (∞ − ∞, 0 × ∞, and σ with ∞ or overflow, D45.8), a reshape
   that must use every element. §5.9 carries it through a program.

**The rule is checked against evaluation.** The reference interpreter holds the rule in
executable form (`lean/Garo/Types.lean`). Its type sweep, `garo types`, runs every minted
cell on arrays, tables, groups and partitions of every element type, rank and absence, with
parameters and operands: tens of thousands of programs. A result must have the type the rule gives.
The rule must reject exactly what evaluation refuses as a type error. A program that fails
on data must be one the rule marks `!err`. §18 is printed from the same rule, by `garo
signatures`, so the index cannot drift from what is checked.

### 5.12 Types and parameters before data (D76.2)

A program that is wrong is wrong on every input. So the interpreter checks, in this order:

1. a parameter's value: a count, a window, names, boundaries;
2. the operand's arity: a primitive is dyadic, so `+기 []` is refused, though nothing is
   mapped;
3. the inputs' kinds and ranks;
4. the element types, once an element is present;
5. only then counts, lengths and values.

Keys of the wrong type are a type error whatever their count, while a key count that
differs from the row count is a `domain` error. `[1, 2] + [[1, 2], [3, 4]]` is a type error,
since ranks 1 and 2 never meet, and `[1, 2] + [1, 2, 3]` is a `domain` error.

An array keeps its element type when it holds nothing present (D108), so the interpreter
type-checks a typed empty array like any other: `` 긱 `a (만 0 [1]) `` is a type error, as
``즘 (먼 0 [`x]) [1]`` is. Only `[]` and `` [`none] `` have no type yet, and they take the type of
what they meet.

## 6. Algebraic Laws

Algebraic laws are identities that hold for Garo operations. They serve three purposes:

1. **Optimization**: the compiler can rewrite expressions to equivalent but faster forms
   (fusing two passes into one, eliminating redundant operations).
2. **Reasoning**: the programmer can refactor code knowing which transformations preserve
   meaning and which don't.
3. **Incrementalization**: the reactive runtime (§10) uses these laws to decide whether a
   maintained signal can be updated with a delta or must be recomputed from scratch. This
   is the most important use for Garo specifically — without knowing which operations are
   associative, commutative, or invertible, the runtime can't propagate changes efficiently.

Three rules decide the edge cases, and the laws below are stated within them (D107).

- **Lengths are data** (§2, §5.10). A type fixes a value's rank and element type, never its
  lengths. So no result's type depends on a length, and each rank has its own empty value: a
  law with an identity names the empty value of the operand's rank.
- **Of two equal values, Garo keeps the first.** Union, intersection and difference, grouping,
  a stable sort and a join's key keep the value that came first. Max and min are the
  exception, because their contract is that order does not matter: they pick by D89's order,
  -0.0 below 0.0. A law that mixes the two holds up to `=`, not bit for bit. A sorted Float lane
  need not be its own running max (§6.4), and a join on Float keys is symmetric up to which zero
  a key holds (§6.8).
- **Ints and Floats together are Floats** (§5.1, §5.3), in literals, arithmetic and
  concatenation alike. Past 2⁵³ the conversion rounds, so a law that splits a collection holds on
  parts of the result's type (§6.10). Comparison is the exception: an Int and a Float compare by
  exact value (D90).

The interpreter once broke the first and third rules on arrays that hold nothing: it could not
tell an empty array made from typed data, such as `먼 0 [0.0]`, from the untyped `[]`. A value
now records whether it has a type yet (D108), so `즘 (먼 0 [0.0]) [1]` is `[1.0]`, and
`[(먼 0 [0.0]), (먼 0 [0.0])]` and `금 1 (먼 0 [0.0])` are Float arrays.

### 6.1 Algebraic properties of operations

Each operation has algebraic properties that determine what transformations are safe and
what incremental strategies are available. The key properties:

| Property        | Definition                                    | Why it matters                                    |
| --------------- | --------------------------------------------- | ------------------------------------------------- |
| **associative** | `f(f(a, b), c) = f(a, f(b, c))`               | enables parallel reduction and incremental update |
| **commutative** | `f(a, b) = f(b, a)`                           | order of elements doesn't affect result           |
| **idempotent**  | `f(a, a) = a`                                 | duplicate elements don't change result            |
| **identity**    | `f(a, e) = a` for some `e`                    | there's a "zero" element that doesn't contribute  |
| **invertible**  | `a` can be recovered from `f(a, b)` given `b` | deletions can be handled incrementally            |
| **monotone**    | `a ≤ b → f(a, c) ≤ f(b, c)`                   | result can only grow/shrink in a known direction  |

Property classification for quality finals:

| Final | Operation | Assoc | Comm | Idemp | Identity | Invertible    | Monotone |
| ----- | --------- | ----- | ---- | ----- | -------- | ------------- | -------- |
| ㄱ    | max       | ✓     | ✓    | ✓     | -∞       | ✗             | ✓        |
| ㄴ    | min       | ✓     | ✓    | ✓     | +∞       | ✗             | ✓        |
| ㄷ    | sum       | ✓     | ✓    | ✗     | 0        | ✓ (subtract)  | ✗        |
| ㄹ    | product   | ✓     | ✓    | ✗     | 1        | ✓* (divide)   | ✗        |
| ㅁ    | count     | ✓     | ✓    | ✗     | 0        | ✓ (decrement) | ✗        |
| ㅇ    | mean      | ✗     | ✓    | ✓     | —        | ✗             | ✗        |

*Product is invertible except when a factor is zero.

*Types and level (D44): surface. Checked by `garo laws`: commutativity of ㄱ ㄴ ㄷ ㄹ ㅁ for
Int; order-independence of a Float sum (against `math.fsum`); idempotence of ㄱ and ㄴ
for Int and Float, and of ㅇ for Int: a doubled Float sum can overflow to ∞, so
`당 (x ++ x)` need not be `당 x` for Floats. Product's properties hold for Int only: a
Float product rounds at each step (D43). ㅇ's idempotence is proved (D82) for Int, Date and
Duration: doubling an Int division's sum and count gives the same double, and the same mean
day rounded down. Float max and min are proved commutative, associative, idempotent and
independent of order, bit for bit (D105): they order -0.0 below 0.0 (D89), and the only two
different Floats that `<` ties are the two zeros.*

Sum's associativity and commutativity hold for Float as well as Int: a Float sum is the
exact sum of its elements, rounded once (D45.1). The exact sum has no signed zero:
`닫 [-0.0]` is 0.0 (D60.1). The two laws hold inside one sum, not across rounded sums. With
h = 2⁻⁵³, `닫 [1.0, h, h]` is 1.0000000000000002, but adding the rounded totals of `[1.0, h]`
and `[h]` gives 1.0, because each total rounds first. So a sum built from other Float sums is
exact only when it merges their exact states, the units and which infinities appeared. That
covers a rollup of groups, a running total across batches, and a tiled lane. *Proved (D104),
at the sum kernel: a concatenation's state is the merge of its parts' states, for any number
of parts. The rounded forms fail on the values above, by evaluating Lean's Float model.* A Duration's sum is an Int's: a whole number of days.

A Text's sum is its concatenation (D71.1), and the ㄷ row's commutativity and inverse do not
hold for it. Concatenation is associative, with `""` as its identity, but `닫 ["a", "b"]` is
`"ab"` and `닫 ["b", "a"]` is `"ba"`, and no text can be subtracted back out. So an engine
may regroup a Text sum but never reorder it, and sorting a column of texts can change its
sum (D77).

For Floats, max and min order -0.0 below 0.0, as IEEE 754-2019's maximum and minimum do
(D89): `닥 [-0.0, 0.0]` and `닥 [0.0, -0.0]` are both 0.0, and `단` of either is -0.0. So ㄱ and
ㄴ are commutative for Floats bit for bit. `<` and `=` still tie the two zeros.

Mean is notably NOT associative: `mean(mean(A), mean(B)) ≠ mean(A ++ B)` unless
`|A| = |B|`. This is a common source of errors in data analysis — you can't compute the
mean of a partitioned dataset by averaging the partition means (unless you weight by size).

### 6.2 Reduce/scan correspondence

Every reduce has a corresponding scan, and the last element of the scan equals the reduce:

```
last (랃 data) = 닫 data          — last prefix-sum = total sum
last (락 data) = 닥 data          — last running-max = overall max
last (란 data) = 단 data          — last running-min = overall min
last (랄 data) = 달 data          — last running-product = total product
```

General law:

```
last (scan_f data) = reduce_f data     for every f: both fold left (D43)
```

*Surface; Int and Float, every final including mean; checked.*

This correspondence is bidirectional — if you have the scan, the reduce is free (just take
the last element). If you need both the running values and the total, compute the scan and
derive the reduce from it.

The scan also gives you a way to "undo" a prefix: if `랃 data = [s₀, s₁, s₂, ...]`, then
`data[i] = s[i] - s[i-1]`. This is the basis for range-sum queries: `sum(data[i..j]) =
s[j] - s[i-1]`. *Surface; Int only (a Float difference rounds); provisional, unchecked
(D44.2).*

### 6.3 Fusion laws

When a map feeds into a reduce, the engine MAY run the two passes as one loop. This is an
engine law (D44): stated in the engine's own notation, never a source identity. Its
precise form is a fold with a starting value — start at g's identity, step acc g F(y) —
folded left (D43), so the single loop performs the same operations in the same order and
results are identical, Float included. "May", because D30 keeps performance out of the
semantic contract; a guarantee belongs to §16. The law has no surface spelling: `F다`
means something else.

This is the most important optimization law. A pipeline like `data를 F기 하고 닫한다`
(map f, then sum) can be compiled as a single pass that applies f and accumulates in one
traversal, rather than materializing the intermediate mapped array.

One surface law (both sides writable Garo) covers max, for non-decreasing F and non-empty
data (D44):
```
닥 (F기 data) = F (닥 data)          — max of mapped = F of the max; F runs once, not n times
```

*Surface; Int; checked for non-decreasing F (긷 3, 길 2, 긱 0); proved for every ordered type
(D78).*

**Map-map fusion**: consecutive maps compose:

```
G기 (F기 data) = {G기 (F x)}기 data   — map G after map F = one map of G's map of F's result
G기 (F기 data) = (F.G)기 data         — the same, when F gives one scalar per element
```

The outer map hands G one element of F's result at a time. So when F returns an array, G runs
on that array's elements, not on the array, and only the first line holds:
`{[x, x]}기 ({[x, x × 2]}기 [1, 2])` is `[[[1, 1], [2, 2]], [[2, 2], [4, 4]]]`, but
`({[x, x × 2]}.{[x, x]})기 [1, 2]` is `[[[1, 2], [1, 2]], [[2, 4], [2, 4]]]`. When F returns a
scalar, G's map of it is G of it, so the first line becomes the second (D78). A pipeline of N
maps becomes a single pass with a composed function. *Surface; Int and Float; checked as
written, with blocks, the first line with array-valued F and G; proved (D78).*

**Select-select fusion**: consecutive filters compose:

```
G니 (F니 data) = {(F x) ⌊ (G x)}니 data   — filter F then filter G = filter by both (⌊ is AND on Bools, D45.6)
```

Two filters become one pass with a conjunctive predicate. *Surface; Int; checked, writing
the conjunction as ⌊, which is AND on Bools (false < true); proved (D78).*

**Select-map ordering**: filter before map avoids transforming elements that will be
discarded:

```
F기 (P니 data) = P니 (F기 data)     — ONLY when P doesn't depend on F
```

This law is conditional — it only holds when the predicate p is independent of the
transformation f. When it holds, filtering first reduces the work for the map. *Surface,
under the condition P (F x) = P x; Int; checked for P = {x > 0}, F = {x × 2}; proved under
that condition when the term gives F's map of nothing F's result type (D78).* When P keeps
nothing, both sides are empty arrays of F's result type, since an empty map learns it from one
run of F on a stand-in (D109): `{x ÷ 2}기 ({false}니 [2])` and `{false}니 ({x ÷ 2}기 [2])` are both
empty Float arrays.

**When fusion is an identity (D78).** These laws hold for functions that do not fail, and
whose results have one shape and one element type. Fusion reorders evaluation: unfused, F
runs on every element before G runs on any; fused, the two alternate. So with a failing F
or G, the two forms can report different first errors: `` {x + `a}기 ({1 ÷ x}기 [1, 0]) ``
fails on `1 ÷ 0`, while `` ({1 ÷ x}.{x + `a})기 [1, 0] `` fails first on `` 1.0 + `a ``. An
engine that fuses must still report the unfused form's first error (§17.7), as a packed
dispatch must (§6.11). And the unfused form stacks F's results before G sees them, which
refuses results of different shapes and widens Ints among Floats to Floats; a fused pass hands
G each result unstacked, so the two agree when F's results have one shape and one type.

**Fusion on lanes, rows and groups (D81).** Map-map fusion holds on the other units too,
for every G: on a matrix's rows, `G가 (F가 m) = {G (F x)}가 m` (and 거 on its columns); on a
table's rows, each a record; and for dispatch on value groups,
`G개 k (F개 k d) = {G k (F k g)}개 k d`. Both forms hand G the same units, in the same order,
with the same keys, so the law needs no condition on G: even a failing G fails at the same
unit. The input must have at least one unit (a lane, a row, a group), and F must not fail.
Its result for each unit must be what the next pass cuts back into that unit:
- on lanes, F gives every lane a vector of one length and one type. A scalar per lane drops
  the axis: `{닫 x}가 ({닫 x}가 [[1, 2], [3, 4]])` is `10`, while `{닫 (닫 x)}가 [[1, 2], [3, 4]]`
  refuses a scalar;
- on a table's rows, F gives every row a record with the same fields, at least one, each
  holding values of one shape and one type. With no field the stacked table has no rows:
  `{1}가 ({Record {}}가 (Table {a: [1, 2]}))` is `[]`, while
  `{ {1} (Record {}) }가 (Table {a: [1, 2]})` is `[1, 1]`;
- for dispatch, some group has a row, and F gives each group that has one an array with one
  item per row of the group, of one item shape and one type. Empty groups are allowed: an enum
  key's partition has one for every declared value no row holds, F never runs on it, and the
  scatter never reads its placeholder (D84).

On an empty input the first pass gives an empty array, which the next pass cuts differently:
`{1}가 ({Record {b: x.a}}가 (Table {a: []}))` is `1`, while
`{ {1} (Record {b: x.a}) }가 (Table {a: []})` is `[]`. Dispatch over a table's rows is
covered too (D86), when F gives each group that has a row a table of its rows, with the same
distinct column names, each column of one cell shape and one type. *Engine; proved (D81, D86).*

**One rule behind the map-map conditions.** A map cuts its input into units, runs its
function on each unit, and stacks the results. Two consecutive maps equal one map of the
composed function when the second map's cut hands back exactly what the first map's stack
put in, that is, when F returns the same kind of unit the map cuts into: a scalar for 기,
a lane of one length for 가 and 거, a record with the same fields for a table's rows, and a
group's own rows for dispatch. The conditions above are this rule applied to each unit. A list
map in a language like Haskell never needs it, because a list of results stays a list of
those results. An array stack merges F's results into one shape, so a result of another kind
loses the seams between results: for 기, stacking pairs makes a matrix, and the next 기 cuts
it into numbers, not pairs. The general form, `{G기 (F x)}기 data`, holds for an F of any result kind,
because G's map runs on each of F's results before anything is stacked. *A restatement of
D78 and D81; adds no law.*

### 6.4 Sort laws

```
산.산 data = 산 data                — sort is idempotent (sorting twice = sorting once)
삭.삭 data = 삭 data                — descending sort is also idempotent
산.삭 data = 삭 data                — ascending then descending = just descending
삭.산 data = 산 data                — descending then ascending = just ascending

산 (F기 data) ≠ F기 (산 data)       — sort does NOT commute with map in general
산 (P니 data) = P니 (산 data)       — sort DOES commute with filter
```

Sort idempotence means the compiler can eliminate redundant sorts in a pipeline. Sort
commutes with filter (filtering a sorted array produces a sorted subset) but NOT with
map (mapping can change the sort order). *Surface; Int and Float; idempotence,
absorption and commuting with filter checked. The ≠ line is not a law: it records that
sort and map do not commute.* *Proved for Floats (D105), from Lean's Float model: `<` is a
strict weak order on Floats with no NaN, which Garo never makes, and it ties two different
Floats only at the zeros. A stable sort keeps tied zeros in their order, so
`산 [0.0, -0.0, 0.0]` is `[0.0, -0.0, 0.0]`, and the laws hold bit for bit.* So a sorted Float
lane need not be its own running max: `락 (산 [0.0, -0.0])` is `[0.0, 0.0]`, because max
orders -0.0 below 0.0 (D89) while the sort keeps the zeros as they came.

**Grade correspondence**: grade (샂) produces sort indices. Applying the grade as a
permutation gives the sorted array:

```
data[샂 data] = 산 data             — indexing by grade = sorting
```

*Surface; Int and Float; checked. For Floats the grade is proved (D105): the positions in
order of value, tied zeros by position.*

A sort by key, `샌 k t`, gathers t's rows at the key's grade, which is stable: equal keys
keep their rows' order. So two sorts compose, the last as the primary key (§9.11.1):
`샌 (s.a) s` with `s = 샌 t.b t` orders t's rows by a, ties by b, ties by their original
position, every row once, and that order is the only one. *Proved (D94) for key types with a
strict weak order (every type but Result), ascending or descending; for Float keys,
ascending, by D105.*

### 6.5 Shape laws

```
맛.맛 data = data                   — transpose twice = identity (D49.4)
맏 (망 [r, c] v) = v                — split then merge = identity (when r × c is v's length)
망 [r, c] (맏 m) = m                — merge then split = identity (for an r × c matrix m)

만 k (막 n data) = data             — pad to n, then trim back to original length k (k ≤ n)
```

Transposition is an involution (its own inverse). Split and merge are inverses when the
dimensions align. These laws let the compiler eliminate round-trip shape operations.
*Surface; Int; checked (transpose, split and merge, trim after pad); proved (D80) for every
element type, on arrays that hold as many elements as their shape says: transpose on every
vowel (two axes or more; 믓 needs one), split and merge on ㅏ's and ㅓ's axes whatever the
other axes are, and trim after pad along either axis. ㅡ's split, merge, pad and trim read the
flat run, so there the laws hold for a vector, and merge then split for an r × c matrix:
`믄 4 (믁 6 [[1, 2], [3, 4]])` is `[1, 2, 3, 4]`, and `믕 [2, 3] (믇 x)` gives a [2, 3, 1] array
back as [2, 3].*

Gathers on a vector keep their own laws. Tiling multiplies an Int sum, `닫 (맘 p x) = p × 닫 x`,
and padding with absent cells and filling them with 0 keeps it, `닫 (깊 0 (막 p x)) = 닫 x` for p
at least x's length and x with no absent cell. 깊 fills x's own absent cells too, so
`` 닫 (깊 0 (막 3 [1, `none])) `` is 1, while `` 닫 [1, `none] `` is absent (§17.5). For a Float sum the
padding law holds, since a zero of either sign adds nothing, but the tiling law does not. With h = 2⁻⁵³, `닫 (맘 3 [1.0, h])` is
3.0000000000000004, while `3.0 × 닫 [1.0, h]` is 3.0: the first rounds the tripled sum once,
the second rounds twice (D104). Picking every position in order gives the vector back, `엄 (긎 x) x = x`,
and picking at the grade is sorting, `엄 (샂 x) x = 산 x` (§6.4). The positions 튿 dims are the
row-major positions 0, 1, 2, …, so `F트 n = F기 (튿 n)`, and `닫 (튿 n) = n(n − 1)/2`. After a
window sum only the full windows are present: `담 (닢 (핟 w x)) = n + 1 − w` for x of length n
and w ≥ 1 (none when w > n). *Surface; checked; proved (D101) on vectors, at the kernels the
terms call: the sums and windows for Ints, the picks for any element type.*

### 6.6 Distributive laws

Sum distributes over concatenation:

```
닫 (A ++ B) = (닫 A) + (닫 B)       — sum distributes (Int only: for Float the right side rounds twice, D44, D45.1; Float sum states merge exactly, D104)
담 (A ++ B) = (담 A) + (담 B)       — count distributes
달 (A ++ B) = (달 A) × (달 B)       — product distributes (multiplicatively)
```

*Surface; Int; checked. Sum and product hold for Int only (D44).* The mean does not
distribute (§6.12), but its two parts do: `당 (A ++ B) = ((닫 A) + 닫 B) ÷ ((담 A) + 담 B)`
when A ++ B has an element (with both empty, 당 is absent and the right side is 0 ÷ 0, a
`domain` error). *Surface; Int; checked; proved (D99).*

Max and min distribute too, when A and B are both nonempty:

```
닥 (A ++ B) = max(닥 A, 닥 B)       — max distributes (A, B nonempty)
단 (A ++ B) = min(단 A, 단 B)       — min distributes (A, B nonempty)
```

The max of nothing is absent (D45.3), and absence propagates, so with A empty the right side
is absent while the left is `닥 B`. *Surface; Int, checked (as `(닥 A) ⌈ 닥 B` and
`(단 A) ⌊ 단 B`); proved for every ordered type (D77); Float provisional.*

Mean does NOT distribute:

```
당 (A ++ B) ≠ (당 A + 당 B) ÷ 2    — WRONG (unless |A| = |B|)
당 (A ++ B) = (닫 A + 닫 B) ÷ (담 A + 담 B)   — correct: weighted by count
```

This is why mean is not associative — computing the mean of a partitioned dataset requires
carrying both the sum and the count, not just the partial means. *The weighted identity:
surface; Int; checked.*

### 6.7 Partition-aggregate fusion (keyed ↔ grouped correspondence)

Keyed aggregation (ㅐ, dyadic) is fusion sugar for partition-then-grouped-aggregate
(첮 then ㅔ):

```
댇 key col = 덷 (첮 key t)의 col    — keyed sum = per-group sum over the partition
댁 key col = 덱 (첮 key t)의 col    — keyed max
댐 key t   = 뎀 (첮 key t)          — keyed count
```

General law:

```
keyed_f key data = grouped_f (data[첮 key data])
```

The keyed forms are canonical for one-shot aggregation; the grouped forms are
compositional — partition once (첮), consume many times (덷, 덱, 렏, 섹, `F게`). The
law licenses the compiler to fuse the right side into a single pass, and conversely to
share one partition node across several grouped consumers in a maintained dependency
graph (§6.10). *Surface; Int; checked for every aggregation final, mean included, as a
keyed reduce and as a keyed scan. For programs that succeed it holds by construction (D56.5):
both forms are one aggregation over one partition, since `칮 key` and `첮 key data` are both the
key's classification (proved, D83). The two can report different errors, because the keyed
form checks the aggregation's type before grouping: `` 댇 [`none] [`a] `` refuses the Sym sum,
while `` 덷 [`a][첮 [`none] [`a]] `` refuses the absent key. So an engine that rewrites one form
into the other must still report the written form's first error (§17.7). A partition of a
column that holds as many elements as its shape says holds every row once, whatever the
keying (첮 칮 첨 첫 첟 청), and the grouped sums of an Int column add up to its sum (D56;
proved, D83).*

**Indexing closes the ㅈ loop**: every ㅈ-final operator returns positions, and bracket
indexing turns positions back into values — the partition is the third instance of a
pattern grade and where already follow:

```
data[샂 data]      = 산 data           — indexing by grade = sorting
data[닞 (Pred기 data)] = Pred니 data   — indexing by where = filtering
col[첮 key t]      = the value groups  — indexing by partition = materialization
```

*Surface; checked for grade and where (Int); where proved (D83) on a nonempty vector, for a predicate
that does not fail, and grade by construction, since both sides gather at the grade; the
partition line defines value groups.*

### 6.8 Combine laws

Alignment itself is symmetric — full-outer alignment commutes (modulo column order),
and inner join is associative:

```
A 쟁 B ≅ B 쟁 A                    — outer alignment is symmetric
(A 잼 B) 잼 C = A 잼 (B 잼 C)     — inner join is associative
A 잰 B ≅ B 잭 A                    — left and right joins are mirrors
```

**Merge fusion**: the align-then-zip composition (§9.4.4) fuses into a single pass:

```
(A를 B와 k로 쟁하고 va와 vb를 F구한다)  executes as one keyed traversal
```

The same law covers the keyed-lift route: `(F @ G)백 a b` fuses key-union, per-side
policy G, and combine F into one keyed traversal. When the combining function F is
associative and commutative (+, ⌈, ⌊) and the policy fills with F's identity, the
fused merge is itself associative and commutative — this is what enables
**incremental merges**:
when a new dataset arrives, merge it with the existing result without recomputing
from the original inputs. Mean-merging is NOT associative (§6.1) — maintain it as
sum-merge and count, then divide (§6.10). Note the incremental story runs through
쟂 (index pairs): a row insertion updates the pair set by index edits, and only the
affected keys' zips recompute.

*The three alignment laws: surface, ≅ meaning equal as sets of rows and columns; Sym
keys and Int values; checked on random keyed tables, with the join cardinalities (D57); proved
(D79) for keys of one type whose `=` is equality (Int, Sym, Text, Bool, Date, Duration, an
enum), one key value per row (a key column of arrays is refused, D79), well-formed columns,
and no column name on two tables but the key. The join cardinalities are proved under the
same conditions (D83): `|잰| = |잼| + |잿|`, `|쟁| = |잰| + |B 잿 A|`, `|쟂| = |잼|` and
`|A 잰 B| = |B 잭 A|`; and `|좀| = |A| · |B|` for tables that share no column name. Merge fusion:
engine (D44), an execution choice with no surface identity.*

Inner join stays associative when Int and Float keys meet, because they compare by exact
value (§5.1, D90). With A keyed `9007199254740992.0`, B `9007199254740993` and C
`9007199254740992`, both `(A 잼 B) 잼 C` and `A 잼 (B 잼 C)` keep no row; when `=` rounded the
Int, the first kept one.

A key named on each side, `잼 [ka, kb] A B` (D66), is the one-name join after B's key is
renamed ka, so the laws above hold for it. A mirror's key keeps its own A side's name:
``잰 (`buyer, `cust) buyers customers`` names it buyer, and
``잭 (`cust, `buyer) customers buyers`` names it cust. The anti join `A 잿 B` keeps A's
rows whose key is in no row of B, in A's order. So `(A 잿 B) 잿 C` is A's anti join against
B's and C's keys together, `A 잿 A` is empty, and `A 잿 (A 잿 B)` is the semi join, A's rows
that have a match. 쟂 gives the inner join's pairs of rows, in the inner join's order. A
predicate join `F재` keeps the pairs F gives true for, left-major: on key equality they are
the inner join's pairs, and on `true` the cross join's. *Proved (D96) for keys of one type
whose `=` is equality, and for an F that gives one Bool per pair.*

How tables and arrays combine has its own algebra. `즘` is associative. Its identity is the
empty array of the same item shape and type (`먼 0 x`), or the table with the same columns and
no rows; a bare `[]` is not one for a matrix, whose rank differs, and two tables need the same
columns in the same order. `좀` is associative, the same rows in the same order, and has no
identity. The identity would be a table with one row and no columns, but a table's rows are its
columns' cells, so a table with no columns has no rows. `짐` on tables of one row count puts their
columns side by side, so it is associative. And `A 잼 B ≅ B 잼 A`. *Proved (D97) for columns
of one element type and cell shape, and names that differ across tables; the join's symmetry,
like D79's laws, for keys of one type whose `=` is equality, which leaves out Float keys.* On
Float keys the join is symmetric up to which zero a key holds. The joined key is the left
table's (§6's second rule), so joining a -0.0 key to a 0.0 key gives -0.0 with the -0.0 table
on the left, and 0.0 with it on the right.

The set operations 즏 즌 즛 give distinct rows in first-appearance order (D59), comparing rows as
each side holds them (D90). *Proved (D93):* union keeps exactly the first appearances among A's
rows then B's; intersection keeps A's first appearances that some row of B equals, and
difference those that no row of B equals. When each row equals itself, A ∪ A and A ∩ A are A's
distinct rows and A ∖ A is empty; and when equality among the input's rows is also transitive,
union loses no row. Those two properties are hypotheses, because across types `=` is not
transitive (two enums' values can each equal one Sym, D67). For rows of Floats they are proved
(D105), so the laws hold there with no hypothesis. The two zeros are `=`, so `즏 [0.0] [-0.0]`
is `[0.0]`.
Distinct means no two kept rows compared equal as their sides held them. The result takes the
concatenated type, so two kept rows can still print alike: `즏 [9007199254740993]
[9007199254740992.0]` is `[9007199254740992.0, 9007199254740992.0]`.

### 6.9 Scan laws

Scans have a richer algebraic structure than reduces because they preserve intermediate
results:

```
랃 (A ++ B) = (랃 A) ++ ({x + 닫 A}기 (랃 B))
```

In words: the prefix-sum of a concatenation is the prefix-sum of A, followed by the
prefix-sum of B with each element shifted by the total of A. This is the basis for
parallel prefix-sum algorithms — the array can be split into chunks, each chunk scanned
independently, then the chunk results are combined by shifting. *Surface; Int (the
shift adds two sums, which rounds for Floats); checked.*

**Scan-reduce derivation**: any reduce can be expressed as a scan followed by last:

```
닫 data = last (랃 data)
닥 data = last (락 data)
```

This means if you've already computed the scan (for a maintained running total), the
reduce is free. *Surface; checked as §6.2.*

### 6.10 Incrementalization classes

The algebraic properties classify operations into incrementalization strategies for the
reactive runtime (§10):

| Strategy                    | Requirements             | Example operations   | Delta handling                                    |
| --------------------------- | ------------------------ | -------------------- | ------------------------------------------------- |
| **fully incremental**       | associative + invertible | sum, count, product* | insert: add delta; delete: subtract delta         |
| **insert-only incremental** | associative + monotone   | max, min             | insert: compare with current; delete: must rescan |
| **decomposable**            | associative              | concat, merge        | insert: merge delta; delete: recompute from parts |
| **must recompute**          | none of the above        | mean, median, mode   | any change triggers full recomputation            |

*Product is fully incremental except when a factor is zero (division by zero on delete).

*Proved (D92), at the aggregate kernels.* Sum, count and product are fully incremental for
Ints, product except at a zero factor: `[0, 0]` and `[0, 5]` both have product 0, and deleting
a 0 leaves 0 and 5. A Float sum is fully incremental through the exact sum's state (D45.1): an
insert adds its units, and deleting a finite element subtracts them, so the kept sum equals a
recompute (D30). That state records whether an ∞ appeared, not how many, so a lane holding +∞
once and one holding it twice have the same state while deleting one +∞ leaves different
ones: an engine counts the infinities. The state also carries a sum across groups and
batches, since a concatenation's state is the merge of its parts' states (D104). So a rollup
or a running total kept as states equals a recompute, and one kept as rounded totals need not. A Float product rounds at each step and is not
incremental (§6.1): `달 [0.1, 0.2, 0.3]` and `달 [0.1, 0.3, 0.2]` differ, which is proved by
evaluating Lean's Float model. Max and min insert by comparing with the current value: anywhere,
for every ordered type, Floats included (D105). A delete cannot be done from the max alone, since `[3, 3]` and `[3, 1]` have max 3 and
deleting a 3 leaves 3 and 1: an engine rescans, or keeps more than the max. A Text sum joins
its parts in order, and a delete needs the element's place, not only its text. Every
aggregate but a fold is absent while its lane holds an absent element, so an engine counts
those as well.

A Text sum, which is concatenation (D71.1), is only decomposable: an append at the end extends
it, and any other change recomputes from the parts, since its order matters and nothing
undoes a concatenation (D77).

Mean is listed as "must recompute" but can be made incremental by maintaining it as a
derived quantity: `mean = sum ÷ count`, where both sum and count are fully incremental.
The runtime can exploit this decomposition if it recognizes the `(닫 ÷ 담)` train as
a derived aggregation. This is why the algebraic laws matter for the reactive layer —
they tell the runtime which decompositions are legal.

**Compound incrementalization**: some operations that aren't directly incrementalizable
become so when decomposed:

```
당 data = (닫 ÷ 담) data           — mean = sum ÷ count, for data with an element
                                      sum and count are both fully incremental
                                      → mean is incrementalizable via decomposition

variance = (×|.닫 ÷ 담) - 당.×|    — sum-of-squares/count - mean²
                                      all components are incrementalizable
                                      → variance is incrementalizable via decomposition
```

The compiler can recognize train-based definitions of compound aggregations and decompose
them into their incrementalizable components, maintaining each component separately and
recomputing the derived quantity on demand. *`당 = (닫 ÷ 담)`: surface; Int and Float;
checked; proved (D99) for both, on a lane with an element and nothing absent (an empty lane's
mean is absent, while 0 ÷ 0 is a `domain` error): a Float lane's sum is the exact
sum rounded once, so no Float fact is used. The variance line is a definition the engine may maintain: engine level (D44).*

**Deltas through the operators.** Between the aggregates, a pipeline's maps, filters and
joins pass new rows along without touching the old ones. A map or a filter of `x 즘 y` is the
map or filter of x, then of y. New rows of A give the old join's rows, then the new rows'
join: `(A 즘 ΔA) 잼 B` is `(A 잼 B) 즘 (ΔA 잼 B)`, in order and column by column. New rows of
B give the same rows as the old join's followed by the new rows' join, but in another order,
since each new pair lands beside its A row. A delete is the same law read backward, applied on
each side of the removed block: removing a block of a map's or filter's input, or of A's rows,
removes their results from the same place. These need the old and new rows to have one element
type: when an Int part meets a Float one, 즘 converts the Ints, which can round them, so
`{x = 9007199254740993}니 (즘 [9007199254740993] [0.0])` is empty while the parts' filters keep
the Int. An engine computes a delta on the new rows as the table holds them, after any
conversion. So a batch that turns an Int column into a Float one changes the old rows too, and
an engine recomputes instead of applying a delta (§6's third rule). *Proved (D98) for parts of one element type, an F or P that does not fail and gives
one result of one type per element, and D79's keys. Not covered: a grouping's delta, and the outer joins', where a new B row can turn an
unmatched A row into a matched one.*

### 6.11 Dispatch laws — factorization, purity, if-conversion

The dispatch-over-columns law, stated denotationally (D23 + Addendum II):

```
lifted [arms]  ≡  unpartition ∘ branchwise-apply ∘ partition
F개 key data   ≡  scatter-back (per-key apply F) (첮 key t)
```

*Engine (D44): the left side is the semantics, and the right a factorization an engine
may run; scatter-back has no surface spelling. Proved (D85) for arms that work row by row:
when an arm's result on a group is its results on the group's rows alone, the grouped run
gives each row what its arm gives that row alone. An arm gets its whole group (§4.8,
`Key → Group → r`), so an arm that reads the group, like `{x ÷ (닫 x)}`, sees it, and for such
an arm the grouped form is the meaning: on keys ``[`east, `west, `east]`` and data `[1, 2, 3]`
it gives `[0.25, 2.0, 0.75]`, where each east row alone would give `1.0`. A dispatch reports
the first failing group's error, in partition order (§17.7, D88). The same laws hold
for dispatch over a table's rows, where each group gives back a table of its rows (D86).*

The **left** side — every row independently receives its arm — is the semantics.
The **right** side — branch-packed bulk execution — is a legal *factorization*
(precedent: NESL's flattening of conditionals; Futhark's match-flattening). The
factorization **reorders evaluation** (all of one key's rows before any of
another's), which is unobservable only because expression-layer arms are pure —
the only write path in the language is a script statement (§7.11). **The
factorization's legality rests on expression purity**; this is a stated
precondition, not an accident. Even pure arms can error or diverge, and packing
changes which partition's error surfaces first — resolved by §17.7: a
dispatch's points are its groups, so the observable error is the first failing
group's, in partition order (D88), and an engine that runs the groups in
another order must still report that one (a min-reduce over failing group
indices; cheap, error-path-only).

**If-conversion is engine-only**: a dispatch whose arms are all total may be
lowered to a single vectorized select (mask-merge). It is an optimization below
the language — never a second conditional; `Pick` (§4.8) is its packaged stdlib
face, and the user-facing framing stays "selection," never "branching." Proved
(D85) for total arms that work row by row on the whole column: row r takes row r
of its key's arm run on the whole column. An arm a row never takes must still
not fail, since the select runs every arm on every row.

**Constant-in-key dispatch is grouped map**: if the 개 operand ignores its key
argument, the ㅐ form was the wrong vowel — the computation is
`scatter-back (G게) (첮 key data)`, and the spec's guidance is to write the ㅔ
form directly (D16's keyed/grouped split doing the routing). Proved (D85): such a
dispatch depends only on the partition's rows, not its keys. And only taken arms
matter: two operands that agree on every group with a row give the same dispatch,
whatever they do on the others.

### 6.12 Summary of key laws

For quick reference, the laws most likely to be applied:

| Law                   | Identity                        | Use                                | Types, level (D44) |
| --------------------- | ------------------------------- | ---------------------------------- | ------------------ |
| Map-reduce fusion     | engine law: a reduce consuming a map MAY run as one loop (§6.3, D44) | eliminate intermediate array       | engine |
| Map-map fusion        | `G기 (F기 data) = (F.G)기 data` | compose into single pass           | Int, Float; surface, checked |
| Filter-filter fusion  | `G니 (F니 data) = {(F x) ⌊ (G x)}니 data` | single-predicate pass              | Int; surface, checked |
| Sort idempotence      | `산.산 = 산`                    | eliminate redundant sorts          | Int, Float; surface, checked |
| Transpose involution  | `맛.맛 = id`                    | eliminate round-trip transposition (D49.4) | Int; surface, checked |
| Sum distribution      | `닫 (A++B) = 닫A + 닫B` (Int only, D44) | parallel/incremental sum           | Int; surface, checked |
| Mean non-distribution | `당 (A++B) ≠ (당A+당B)÷2`       | AVOID this common error            | not a law |
| Scan-reduce           | `last (랃 data) = 닫 data`      | derive reduce from scan            | Int, Float; surface, checked |
| Partition-aggregate   | `댇 k col = 덷 (첮 k t)의 col`  | fuse partition + aggregate         | every final; surface, checked |
| ㅈ-indexing           | `X[ㅈ-form] = value-form`       | grade/where/partition close under indexing | grade, where; surface, checked |
| Mean decomposition    | `당 = 닫 ÷ 담`, on a lane with an element | incrementalize mean via components | Int, Float; surface, checked; proved (D99) |
| Dispatch factorization | `F개 k d = scatter-back (per-key F) (첮 k t)` | branch-pack vectorized arms (pure arms only, §6.11) | engine |
| Math-order mirror     | `A << B = B.A`                  | two spellings, one composition (§4.7) | Int; surface, checked |
| Update desugaring     | `t에서 P한 것의 c를 v로 바꾼다 = swap(t, dispatch)` | delta witness = the mask (§7.11) | statement layer; provisional |

## 7. Particles & Sentence Grammar — the Statement Layer

Korean uses **particles** (조사, josa) — short suffixes attached to nouns — to mark the
grammatical role of each argument in a sentence. English relies on word order ("the dog
bit the man" vs "the man bit the dog"). Korean doesn't — particles label who did what
to whom, so word order is flexible.

Garo adopts the mechanism, but at a specific altitude. The language has **two grammars**,
and this section defines the second:

- The **expression grammar** (§3–§4) computes values: syllable operators, formation
  (operand on the left, D14), right-to-left application, trains, blocks. No particles.
- The **statement grammar** (this section) makes statements *about* expressions: it
  names them, decides when they evaluate, defers them, sends them to sinks, and leaves
  slots open for later binding. SOV order, particle-marked roles, verb-final endings.

A sentence's slots contain expressions; the sentence itself contributes no computation.
This is the **desugaring law**: every sentence reduces to one §3–§4 expression wrapped
in statement semantics (naming, evaluation mode, deferral). Anything that computes
lives below that boundary; anything that binds, schedules, or persists lives above it.

### 7.1 The boundary marker 하 and the statement endings

Statement machinery is marked by 하 (ha). Historically this is Korean's light verb
하다 ("to do"), which turns nouns into verbs. Garo reinterprets it: a syllable operator
is *already* a verb — it needs no verbing. What 하 marks is the **seam between the two
grammars**: everything before it is expression vocabulary; the ending after it is
statement vocabulary — the same self-delimiting move as the ASCII→Hangul boundary
inside expressions (D14).

| Ending | Reading | Statement role |
| ------ | ------- | -------------- |
| …한다 (handa) | "does" | execute — evaluate the body now, one-shot |
| 은/는 … 이다 (ida) | "is" | declare — maintain the body as a signal (§2.3) |
| …하고 (hago) | "and then" | stage connector — pipe the result into the next stage |
| …한 / …된 / …인 (han/doen/in) | modifier | defer — form a lazy query modifying a noun (§7.2) |
| …하면 (hamyeon) | "if" | guard — condition the sentence on a Bool body (§7.9) |
| …아니면 (animyeon) | "otherwise" | else-clause / else-if chain; discharges absence (§7.9) |
| …이고 (igo) | "is, and…" | connective 이다 — chains ordered branches within one sentence (§7.10) |

The boundary does double duty for the tokenizer. Many grammar words are glyph-identical
to operators (가 is bare map, 다 is bare reduce, 하 itself is bare local). The resolving
rule: **inside an expression, a glyph is an operator; at a statement position — after a
complete stage body — 하-initial words and endings are statement machinery.** The parser
already tracks expression positions for train disambiguation (§4.5); this is the same
mode distinction, one level up.

### 7.2 Statement kinds

*D120 moved naming and maintenance out of the endings: `=` names a value, and `:=` marks a
source (§2.3). The declare and execute kinds below predate it and wait for the §7 rewrite.*

The execution model first (D25): a program is an **unordered constellation of
declarations** — a dependency graph, like spreadsheet cells: any textual order,
forward references legal, one definition per name, and no assignment (a signal
changes only because its inputs change) — plus a thin **ordered script** of
executions and sinks, where sequence is meaningful because effects care about
order. Declarations are maintained; script statements run once, top to bottom.
All writes originate in the script (§7.11); the constellation never writes.

Four things a sentence can do with an expression — none of which are computation:

**Execute (…한다)** — evaluate now, produce a value, done:

```
data를 F기 하고 닫한다.
data-OBJ [f-map]-and reduce.sum-does.

→ 닫 (F기 data)              — one-shot evaluation
```

**Declare (은/는 … 이다)** — name the body and maintain it as a signal. Not an
assignment; a standing relationship (§2.3):

```
total_revenue은 닫 shipped_orders.amount 이다.
total_revenue-TOPIC reduce.sum shipped_orders.amount is.

→ total_revenue := maintain(닫 shipped_orders.amount)
```

The topic (은/는) persists across subsequent sentences (§9.7) — a declared name is the
default context until the topic shifts.

**Defer ([…한/된/인] noun)** — a relative clause forms a **lazy collection**: a query
description that does not run until consumed. This is Korean's modifier-before-noun
order doing reactive-layer work — the "past tense" reading of these endings is
historical, not semantic:

```
[shipped된] orders                 — orders that are shipped: a deferred filter
[tier가 `enterprise인] customers   — customers whose tier is enterprise
[최근 접속한] users                — recently-connected users (choegeun jeopsok-han)
```

된 (passive), 인 (copula), and 한 (active) close the clause; 이/가 marks the subject
*inside* the clause. Deferred collections compose with everything: piped, declared,
nested (§9.6).

**Sink (…를 보인다 / 저장한다)** — send a value out of the dataflow world:

```
total_revenue를 보인다.        — display it (for a signal: a live view)
total_revenue를 저장한다.      — persist / materialize it
```

보인다 (boinda) = "displays"; 저장한다 (jeojang-handa) = "stores". Sinks are the only
statements with effects; their precise semantics on signals (continuous view vs
snapshot) is owed a full treatment in §10. Mutation statements — 바꾼다 (bakkunda,
change), 넣는다 (neonneunda, insert), 지운다 (jiunda, delete) — are sinks with a
dedicated grammar and desugaring laws: §7.11.

### 7.3 Pipelines — stages as functions with holes

하고 chains stages left-to-right, in execution order (D6's sentence-level choice). It
is **defined by desugaring** — it has no semantics of its own:

```
a를 F하고 G한다   ≡   G (F a)
```

A **stage** is a function with one hole. The pipe fills the hole with the previous
stage's output; 를 marks what enters the first hole. Particles fill a stage's
*remaining* slots:

```
matrix를 weights와 ×하고 닫한다
matrix-OBJ weights-CONJ multiply-and reduce.sum-does

stage 1: ×(_, weights)      — 와 fills ×'s second slot; the pipe fills the first
stage 2: 닫(_)

→ 닫 (× matrix weights)
```

This slot-filling is the language's argument-binding mechanism — the reason Garo has
no BQN-style bind combinators (⊸/⟜): particles do that job at stage boundaries (§4.6).

Division of labor, stated once: **compose when you want a function; pipe when you
want a body.**

The same two-step computation — "map f, then sum" — can be written both ways, and
the two spellings are different *kinds* of things:

```
(F기).닫                      — COMPOSE: builds a function VALUE
                                 doesn't run; reusable; nameable; passable —
                                 e.g. ((F기).닫)게 p applies it to every group

data를 F기 하고 닫한다.        — PIPE: lays out one statement's BODY
                                 concrete dataflow over data, read in execution
                                 order; desugars to 닫 (F기 data); builds nothing
```

Choose by asking what you're making. A **reusable operation** — something applied
more than once, passed as an operand, given a name? Compose; that's what expression
combinators are for. **This sentence's dataflow** — one concrete source, already in
hand, that you want readable left-to-right? Pipe.

The consequences of the split:

- 하고 exists only inside a statement body. There is no free-floating value
  `(F기 하고 닫)` — a source-less pipeline is not a thing. To make a reusable
  function, write the composition or a train.
- There is no expression-level pipe, by design. Wanting left-to-right dataflow
  *means* you're writing a body, and bodies are sentences — that's what the
  statement layer is for.
- The categories don't overlap, so a computation never has two spellings of the
  same *kind*: compose is the only function-builder, pipe is the only body-layout.
  (Compare Elm's `<<` vs `|>`, or ML's composition vs `let`-sequencing — one builds
  values, the other structures a program around values; neither duplicates the
  other.)

### 7.4 The particle inventory

| Particle | Role | Statement job |
| -------- | ---- | ------------- |
| 를/을 (reul/eul) | OBJ | the piped operand — what flows through the stage holes |
| 의 (ui) | POSS | projection: field access, axis access, relationship navigation (§9.4) |
| 로/으로 (ro/euro) | METHOD | fills the operator's declared parameter slot: the key of a keyed (ㅐ) form, a bare form's function (readable mode), a sort key, a split target |
| 와/과 (wa/gwa) | CONJ | fills a dyadic operator's second slot; conjoins axes or keys |
| 은/는 (eun/neun) | TOPIC | statement-level: names a declared signal; persists as context (§9.7) |
| 이/가 (i/ga) | SUBJ | subject inside relative clauses: `[tier가 `enterprise인]` |
| 에 (e) | LOC | destination slot — motion toward: permutation target (`끝에` "to the end"), insert target (`t에 rows를 넣는다`, §7.11) |
| 에서 (eseo) | LOC-EFFECT | locative of effectful statements acting at/from their target: delete, targeted update (§7.11). Directionality rule (D35): toward = 에, at/from = 에서. Queries keep topic-based sources |

Two glosses are corrections to earlier drafts: 이/가 does not mark "the result being
produced" (no such construct exists) — its real job is clause-internal subjects. And
로 is not "the grouping axis" in general — it fills whatever parameter slot the
operator declares, which is the subject of the next rule.

### 7.5 Slot-binding rules — particles bind holes, never drill them

A particle may fill an argument slot the operator already has. It may never add a
slot or change the operation's shape (D18). Two kinds of vowels make this concrete:

**Spatial vowels (ㅏ trailing / ㅓ leading / ㅡ whole) are defaults.** Every array
operation has an axis slot; the spatial vowel pre-fills it. A named axis overrides
that default — binding an existing hole (§8.1):

```
닫 matrix                 — axis slot defaulted by ㅏ: trailing
t의 channel를 닫한다       — axis slot bound by name: channel
```

**Structural vowels (ㅐ keyed / ㅔ grouped / ㅗ outer / ㅜ inner) are contracts.**
They define the operation's arity and dataflow shape. No particle changes them:

```
amount를 month로 댇한다    — ✓ keyed sum: 댇 has a key slot; 로 binds it
amount를 month로 닫한다    — ✗ type error: 닫 has no key slot — write 댇
```

Slogan: **spatial vowels are defaults; structural vowels are contracts.**

The worked example, in full — "sum the amounts of shipped orders, by month":

```
[shipped된] orders의 amount를 month로 댇한다
[shipped-PASSIVE] orders-POSS amount-OBJ month-METHOD keyed.sum-does

→ 댇 month ([shipped된]orders.amount)
```

- `[shipped된] orders` — deferred filter (§7.2 defer)
- 의 — projects the amount column
- 를 — amount is the piped operand
- 로 — month binds 댇's key slot

Every role explicit; no positional ambiguity; and each glyph still says exactly what
it does.

### 7.6 Templates — sentences with unbound slots (sketch)

A deferred sentence whose slot is bound to a free name is a **template** — a prepared
statement. Binding the name instantiates it:

```
regional은 [region이 ?r인] orders의 amount를 닫한 이다.
              — a maintained query with one open slot: which region

regional (r: `asia)        — instantiate: maintained sum of asia's orders
```

Two properties fall out rather than being bolted on:

- **Injection-safe by construction**: a slot holds a *typed value* (here an enum
  `Region`), never spliced text. There is no string context to escape.
- **Composition via topic persistence** (§9.7): related queries share a topic and
  differ by one slot binding.

The slot syntax (`?r`) is a placeholder sketch; the full design — slot types, partial
binding, whether instantiation is a statement or an expression — is an open question
for the §9 revision.

### 7.7 Whitespace rules

One table, replacing the old "dense mode: whitespace optional" claim (retired — too
many grammar words are operator homoglyphs: 가 is bare map, 다 bare reduce, 하 bare
local, 이/에/의 are ref-family cells):

| Context | Rule | Why |
| ------- | ---- | --- |
| particle after its noun | glued, always (`orders를`, never `orders 를`) | particles are enclitic; attachment IS the disambiguator against operator homoglyphs |
| function operand before an open syllable | glued. An open syllable takes the whole glued word before it (`닫거`, `+다가`; `긎닫가` is (positions, then sum) for each row; `맛.닫가` is `(맛.닫)가`), and a symbol, block, group or name directly before it is its whole operand (`+다`, `긱0+다`, `{x×x}기`) | D14 formation, D112; spaced `f 기` does not form |
| complete syllables, spaced | RTL application: `닫 닥 m` = 닫(닥 m) | expression grammar: phrases read head-first |
| complete syllables, glued (a word) | one function whose steps run left to right: `닫닥 m` = 닥(닫 m), and `(닫닥)` is the atop `(닥 닫)` | D112: words read head-last, like Korean and English compounds |
| value parameter and data | a parameter may glue to its syllable (`긱0 data`) and must inside a word (`깃님3 data`; `깃님 3` is a syntax error, since either order could be meant); a syllable takes at most one parameter, and several values travel as one array (`망[2, 2]`); data is spaced from a word | arguments, not operands (D112) |
| dot | glued: a field (`t.price`), a composition (`닫.닥`), and after a value a pipe (`amounts.{x > 1}니산님3`). Every dot reads "then"; between ASCII names, which cannot glue, the dot is the visible glue and `<<` the math-order spelling | D19, D113 |
| math symbol | a bare symbol takes two arguments, so it is never a word's step: glued to an open syllable it is that syllable's operand (`+다`), otherwise it ends the word (`x+1`; `(닫÷담)` is a fork) | D112 |
| 하-words (하고/한다/한/이다) | glue to a bare-operator stage (`닫한다`) or stand alone after a parameterized stage (`님 5 한다`) | statement position disambiguates (§7.1); both spellings tokenize identically |
| between stages | 하고 is always space-separated from the next stage | a stage boundary is a statement boundary |

Fully whitespace-free sentences are **not** guaranteed parseable. Where the enclitic
rule and the 하-boundary rule cover every adjacent pair, spaces may be dropped;
elsewhere they are load-bearing. The precise dense-mode grammar is deferred to §12
(tokenization).

### 7.8 Anonymous functions

Braces `{ }` create anonymous functions. The default argument names are `x`, `y`, `z`
(first, second, third argument) when unnamed:

```
{x × x}                — monadic: square
{(x × x) + 1}          — monadic: square plus one
{x + y}                — dyadic: add two arguments
{x × x}기 data          — map square over data
{x × y}다 data          — reduce by multiplication (product)
```

For named parameters, use `⇒` (double arrow) to bind names before the body:

```
{price ⇒ price × 1.1}                  — named monadic: apply 10% markup
{base, exp ⇒ base ⋆ exp}               — named dyadic: exponentiation
{row, col ⇒ row × col + 1}             — named dyadic
{price ⇒ price × 1.1}기 prices          — map markup over prices
```

The double arrow separates parameter names (left) from the body (right). Multiple
parameters are comma-separated.

#### Pattern literals — the left of ⇒ generalizes (D24)

The position left of ⇒ is a **pattern**: an identifier (binds; matches anything)
or a Sym literal (matches that value). Comma-separated arms make one function
written as labeled cases — the **keyed-arm literal**, Garo's single branching
construct (§4.8):

```
{ `pending ⇒ Reserve, `approved ⇒ Ship, `denied ⇒ Refund }
{ `pending ⇒ Reserve, other ⇒ LogWeird other }   — identifier arm = else; binds the key
{ `pending ⇒ Reserve, _ ⇒ Refund }               — `_`: the discard identifier
```

Rules: arm keys come from ONE enum; arms are **unordered**, and a duplicate key is
a formation error (nonredundancy); covering the enum's declared values — or an
identifier else-arm — makes the literal total (exhaustiveness, §5.1). The
named-parameter lambda above is the degenerate one-arm literal whose pattern is
a variable. Newlines are free inside the braces, commas separate arms, trailing
comma legal — one arm per line is the expected style for 3+ arms. Disambiguation:
a Sym literal left of any ⇒ makes the brace a pattern literal; identifiers-then-⇒
is a parameter list; neither marker means an implicit-arg block.

Arm bodies: a bare expression is a **value arm** (`{ `weekday ⇒ 0.8, `weekend ⇒
1.2 } : DayKind → Float` — a lookup table as a function); an inner block is a
**function arm** (`{ `card ⇒ {0.029 × x.amount}, … }`) — the inner braces are
what visibly mark the arm as a function, and they own their implicit `x`/`y`/`z`
(nested blocks shadow; name the outer binding with ⇒ when both are needed).
Bare implicit-`x` arm bodies are rejected: they would make value arms and
constant-function arms syntactically ambiguous.

#### When to use blocks vs other anonymous function forms

Garo has several ways to create anonymous functions. Use the simplest one that fits:

```
긱 0                    — quality final + arg: for directional partially-applied ops
(닫 ÷ 담)              — train: for point-free forks and compositions
당.닫                    — compose: mean, then sum (dot = "then")
×|                       — self: one arg on both sides (square, double)
-~                       — swap: two args in the other order
- @ 닫                   — over: transform both sides, then combine
{x × x + 1}            — block: for arbitrary expressions that don't fit the above
{ `a ⇒ F, _ ⇒ G }      — pattern literal: branch by key (§4.8)
A << B << C              — math-order composition: name a concept result-first (§4.7)
```

Blocks are the escape hatch — use them when trains, combinators, and quality finals
can't express what you need. For most data work, the terser forms cover the common cases.
See §4 for the full combinator inventory and when to use each.

### 7.9 Guards — 하면 and 아니면

A guard is a stage whose ending is 하면 (hamyeon, "if") instead of 한다: the body
is ordinary expression grammar evaluating to Bool; the ending marks its statement
role — "what follows holds only if this does."

**The temporality rule (D25): a guard never changes what kind of sentence it is
attached to.**

- Guarded **execute** (한다): check once when the script reaches it; run or skip.
  Still at-most-once.
- Guarded **declare** (이다): the formula's value holds only WHILE the condition
  holds — still maintained, self-updating.
- "Every time X happens, do Y" is NEITHER — its output is occurrences, not a
  value you can look up at any moment (a doorbell, not a spreadsheet formula).
  It is not spelled 하면. A dedicated **trigger** statement kind is reserved for
  it (하자마자 hajamaja "as soon as", 마다 mada "on each"), to be designed
  together with its occurrence machinery: what counts as a firing, the
  debounce/throttle toolbox, missed-occurrence policy. Until then a guarded 한다
  that reads like a standing alert means run-or-skip-once; the compiler should
  recognize the shape and suggest the trigger form.

**A false condition on a declaration leaves the signal explicitly ABSENT** —
type `Option t`; absence is loud, and consumers choose the policy at the use
site:

```
mode는 market이 open하면 `live이다     — at 9am (market closed): mode is absent

깊 `replay mode        — substitute a default and keep flowing (D22/D42)
Require mode           — absence is exceptional here: error loudly (stdlib)
Hold mode              — keep the last value (FUTURE: history-dependent; shelved
                         with the trigger kind — when it exists, staleness is
                         visible because the word Hold is in the code)
```

Rejected: silent latching (a stale value indistinguishable from a live one) and
erroring (makes conditional formulas useless). The full absence API —
aggregation propagation, 닢, the one-깊 rule, Require as partial
primitive — is §17.5.

**아니면 (animyeon, "otherwise")** is the else-clause; chained (`아니면 …하면`)
it is else-if. On a declaration it is the totality move — an 아니면 branch
covers all remaining cases, discharging the Option to plain `t`:

```
mode는 market이 open하면 `live이다 아니면 `replay이다     — never absent
```

**Attachment** mirrors written Korean (subordinate clauses precede the predicate;
postposed conditionals are colloquial afterthought only): the guard sits
sentence-initial or after the topic — identical meaning, only framing differs —
and after the body is illegal:

```
market이 open하면 mode는 `live이다     — legal
mode는 market이 open하면 `live이다     — legal, same meaning
mode는 `live이다 market이 open하면     — ILLEGAL (postposed)
```

Mid-pipeline guards do not exist — a sentence runs or it doesn't; dropping
non-qualifying ROWS is the expression layer's filter job. Conditions are plain
Bool; binding forms ("if there is a pending one, cancel IT") are deferred to the
binding-patterns design (Design queue).

### 7.10 Multi-clause definitions

One signal may be defined by several guarded clauses. Two forms, distinguished
entirely by their **endings**.

**The unordered clause set** — separate sentences, each ending 이다, claiming
DISJOINT territories. Reordering changes nothing; 아니면 means "none of the
above" (a fact about the set, not a position). Two guards true at once is a
LOUD RUNTIME ERROR — the author claimed disjointness; the world disagreed; the
language surfaces the contradiction instead of silently picking (§17 owes the
error-state mechanics). Special case, checked at COMPILE time: when every guard
is an equality test on one enum, the clause set is a statement-level dispatch
literal — disjointness and coverage are decidable, mirroring §7.8's arm rules
exactly:

```
mode는 market이 open하면 `live이다
       maintenance가 running하면 `frozen이다
       아니면 `replay이다
```

**The ordered chain** — ONE sentence: non-final branches end in 이고 (igo, the
connective form of 이다, "is-and-continuing"), the final branch ends 이다. First
match wins; reordering is the intended tool. This is principled, not ad hoc:
the unordered-constellation rule (§7.2) applies BETWEEN sentences; within one
sentence, sequence is syntax:

```
mode는 market이 open하면 `live이고
       아니면 maintenance가 running하면 `frozen이고
       아니면 `replay이다
```

Reader's test: many 이다s under one topic = order-blind disjoint set; an
이고-ladder closing in one 이다 = order-bearing priority chain. The distinction
Prolog leaves implicit ("these can't overlap" vs "check these in order") is
spelled by the grammar, per sentence.

Clauses must be **adjacent** — one contiguous block is one definition.
Scattering clauses across files (Prolog-style open predicates, AOP weaving) is
rejected: injected behavior makes definitions unreadable in place, and deleting
a feature file silently changes a distant signal. Cross-cutting concerns are
served by the dependency graph itself — a feature file defines ITS OWN signals
and the home definition references them; the one-line coupling at the
definition site is the feature, and deleting the feature file becomes a loud
compile error at the referencing clause instead of a silent semantic shift.
Within a block, continuation clauses may **elide the topic** (§9.7's
persistence rule at the statement layer); a topicless guarded declaration is
legal only as a continuation.

### 7.11 Ground tables and mutation

**Ground vs derived — the EDB/IDB split.** A declaration with a schema and no
body is a **ground table**: raw facts, the data cells of the spreadsheet:

```
orders는 Table { id: Sym, status: Status, amount: Float }이다
```

Everything with a body is **derived**. D120 generalizes ground tables to sources of any
type, bound with `:=`; a `:=` line is the swap below, spelled as a binding. Mutation targets
ground tables only; a
write aimed at a derived signal is a compile error — permanently rejected, not
deferred (spreadsheets let you overwrite formula cells, and it is a famous
corruption source; SQL's updatable views are its messiest corner).

**The one-way write rule.** All writes originate in the ordered script; the
constellation is read-only. Script writes ground → the graph propagates →
derived signals update; the script may read anything. Two consequences: the
expression layer's purity (which §6.11's factorization law rests on) holds by
construction, and feedback loops through mutation are unrepresentable — a
formula can never write what it watches.

**Swap is the sole mutation primitive.** `t를 expr로 바꾼다` (bakkunda,
"changes") replaces ground table t with the value of a pure expression —
type-checked against t's declared schema (rows may change; shape may not).
Atomic per statement: the write lands, the graph propagates to full glitch-free
consistency (§10), then the next script statement runs against a settled world.

**The targeted sentence is sugar, defined by desugaring** (≡ is spec
metalanguage — the left side has no independent meaning):

```
t에서 P한 것의 col를 v로 바꾼다
  ≡  t를 ({ `true ⇒ SetCol col v, `false ⇒ Id }개 (P가 t) t)로 바꾼다
```

Reading the sugar: 에서 marks the target table; P한 (deferred modifier, §7.2) is
the WHERE; 것의 "of the matching ones"; 를 the column acted on; 로
(change-of-state) the new value; 바꾼다 the execute verb — "at t, of the ones
that are P, change col to v." Reading the primitive: the mask `P가 t` (predicate
mapped per row) partitions via 개; `SetCol col v` (stdlib, curried,
length-preserving) rewrites the matching partition; Id passes the rest; the
outer 를…로 바꾼다 is the swap. **The mask is the delta witness** — the engine
learns exactly which rows changed, syntactically, no diffing.

Both forms are writable programs (sugar ⊂ primitive): the sentence covers the
SQL shape — one predicate, one column, one constant — while the primitive covers
everything, because its middle is arbitrary pure expression:

```
orders를 ({ `true ⇒ {ApplyLateFee x}, `false ⇒ Id }개 (Overdue가 orders) orders)로 바꾼다
orders를 (Reprice orders)로 바꾼다        — multi-column, named transform
```

**Insert and delete**, same pattern: `t에 rows를 넣는다` (neonneunda, "puts in")
≡ swap with `t ++ rows`; `t에서 P한 것을 지운다` (jiunda, "erases") ≡ swap with
the not-P filter. The particle split is Korean directionality (D35): 넣는다
takes 에 (motion toward — put INTO the table); 지운다 and 바꾼다 take 에서
(act AT/FROM it). The locative family marks every mutation target; the
particle encodes the direction of dataflow.

Deferred with names: multi-statement transactions (the per-statement atom is the
v0 unit) and concurrent-writer merge semantics (a dedicated future session
alongside §10); generated keys (a sequence that hands each insert a fresh
identifier: like randomness it is not a function of the ground state, so it is a
script-side source, D51.3); and per-table security policies (which rows a reader
may see and a writer may change, checked on every access and write). Acadia, a
functional language over Postgres, has all three as precedents: all-or-nothing
transactions, sequences, and row-level security policies.

## 8. Advanced Syllable Patterns

How the syllable layer (§3) and the particle/sentence layer (§7) combine for advanced

use cases: named-axis tensor operations, einops-like reshaping, and multi-axis pipelines.

### 8.1 Particle override for named axes

For 1D and 2D data, the vowel (ㅏ trailing, ㅓ leading) is sufficient to specify which
axis. For higher-dimensional tensors (3D+), the vowel can only reach the first and last
axes — middle axes are unreachable.

The solution: **Korean particles name axes explicitly, overriding the vowel.** Tensors
carry named axes (like PyTorch named tensors or xarray), and the particle 를 (OBJ) marks
which named axis to operate on:

```
닫 matrix                       — no particle: vowel decides (ㅏ = trailing axis)

t의 channel를 닫한다             — particle names axis: "channel"
t-POSS channel-OBJ r.sum-do       vowel overridden by particle

images의 height와 width를 닫한다 — 와 (CONJ) conjoins two named axes
```

The vowel always means "which axis." In particle mode, the particle provides a more
specific answer, and the vowel becomes a default/hint that the particle overrides. The
syllable's initial (family) and final (quality) still apply.

### 8.2 Particle roles for tensor operations

| Particle         | Tensor role                                           |
| ---------------- | ----------------------------------------------------- |
| 의 (ui, POSS)    | access a named axis of a tensor                       |
| 를 (reul, OBJ)   | axis being operated on (reduced, shaped, etc.)        |
| 로 (ro, METHOD)  | grouping key, or target for split/resize              |
| 와/과 (wa, CONJ) | conjoin multiple axes, or combine with another tensor |
| 에 (e, LOC)      | destination position for permutation                  |

### 8.3 Einops-like tensor operations

This gives Garo einops-like capability using Korean grammar instead of a string DSL:

| Operation       | einops                                      | Garo                             |
| --------------- | ------------------------------------------- | -------------------------------- |
| Sum out channel | `reduce(t, 'b c h w -> b h w', 'sum')`      | `t의 channel를 닫한다`           |
| Merge h and w   | `rearrange(t, 'b c h w -> b c (h w)')`      | `t의 h와 w를 맏한다`             |
| Split features  | `rearrange(t, 'b (h d) w -> b h d w', h=8)` | `t의 features를 망 [h, d] 한다`   |
| Pad channel     | `F.pad(t, ..., 128)`                        | `t의 channel를 막 128 한다`      |
| Permute to end  | `rearrange(t, 'b c h w -> b h w c')`        | `t의 channel를 끝에 마한다`      |
| Weighted sum    | `einsum('bchw,bc->bhw', t, w)`              | `t의 channel를 w와 ×하고 닫한다` |

### 8.4 Dense mode — particles as delimiters

In dense mode, Korean's agglutinative grammar means particles act as delimiters without
spaces:

```
Readable:   t의 channel를 w와 ×하고 닫한다
Dense:      t의channel를w와×하고닫한다

Both parse identically — particles mark argument boundaries.
```

### 8.5 Multi-axis pipelines

Complex multi-axis operations decompose into pipeline stages chained with 하고:

```
t의 h와 w를 맏하고 channel를 끝에 마한다
              merge-and           to-end move-does

→ merge h and w, then move channel to the end
```

Each stage has one syllable operation. Complex transformations become readable pipelines
rather than overloaded single expressions.

### 8.6 Summary

- **1D/2D data work**: use vowel shortcuts (ㅏ trailing, ㅓ leading) — dense and sufficient
- **Multi-dimensional ML work**: use particle-based named axes — explicit and general
- **Shape operations**: the final consonant encodes the transformation type (pad, trim,
  merge, tile, split) — see §3.3
- **No new mechanism**: the particle system from §7 already labels argument roles; named
  axes are just another kind of argument

## 9. Relational Semantics

Garo's relational layer is not a separate query language bolted onto the array layer. It's
the same operators, particles, and pipelines from §3-§8, applied to collections (§2.2).
The relational semantics emerge from Korean grammar: SOV ordering gives LINQ-style
broad-to-specific queries, particles label argument roles without positional conventions,
and relative clauses express filters as adjectives.

### 9.1 Design philosophy — broad to specific

SQL puts the projection first (`SELECT`), then the source (`FROM`), then the filter
(`WHERE`), then the grouping (`GROUP BY`), then the group filter (`HAVING`), then the
sort (`ORDER BY`). This ordering requires you to know the entire query plan before you
write the first word — you must name the output columns before you've said where they
come from.

Garo queries flow **broad to specific**, like LINQ and Datalog. You start with the
source tables (the broadest context), progressively narrow with joins and filters,
structure with grouping, and project/aggregate last. Korean SOV grammar gives this
ordering for free — subject/object first, verb last, 하고 chains the stages
left-to-right.

The design has two goals:

1. **Progressive disclosure.** At each pipeline stage, you only need to know the schema
   of what's in front of you — not the whole query. This makes queries writable without
   holding the full schema in your head.
2. **Composability.** Each stage transforms a collection into another collection. Stages
   can be added, removed, or reordered (when semantically valid) without rewriting the
   rest of the query.

### 9.2 Query pipelines — table-first 하고 chaining

A relational query is a 하고 pipeline (§7.3) whose source is a collection (§2.2).
Each stage consumes a collection and produces a collection. The verb at each stage
comes from the relational families (combine ㅈ, group ㅊ), the transform families
(select ㄴ, map ㄱ), or the structure family (order ㅅ).

**Example: "total shipped order amounts by month, for customers in Asia"**

SQL:

```sql
SELECT month, SUM(o.amount)
FROM orders o
JOIN customers c ON o.customer_id = c.id
WHERE o.status = 'shipped' AND c.region = 'asia'
GROUP BY month
ORDER BY month
```

Garo:

```
orders를
  customers와 customer_id로 잼하고
  [shipped된] [region이 `asia인] 하고
  month로 댇하고
  amount를 닫하고
  month로 산한다.

orders-OBJ
  customers-CONJ customer_id-METHOD combine-and
  [shipped-PAST] [region-SUBJ `asia-is]-and
  month-METHOD group.sum-and
  amount-OBJ reduce.sum-and
  month-METHOD sort.asc-does.
```

Reading top to bottom:

1. `orders를` — start with orders (broadest context)

2. `customers와 customer_id로 잼하고` — join with customers by customer_id

3. `[shipped된] [region이 `asia인] 하고` — filter: shipped AND region is asia

4. `month로 댇하고` — group by month, sum per group

5. `amount를 닫하고` — sum the amount column

6. `month로 산한다` — sort ascending by month

   Each line narrows or restructures. No line requires knowledge of what comes after it.

### 9.3 Particle roles in relational operations

The particle system (§7) labels argument roles in relational operations. The same
particles used for array operations carry consistent meaning in the relational context:

| Particle           | Array role (§7, §8)      | Relational role                          |
| ------------------ | ------------------------ | ---------------------------------------- |
| 를/을 (reul, OBJ)  | data being operated on   | primary table / column being aggregated  |
| 와/과 (wa, CONJ)   | second operand, co-axis  | join partner table                       |
| 로 (ro, METHOD)    | grouping key, split axis | join key, group-by key, sort key         |
| 의 (ui, POSS)      | field/axis access        | column access, relationship navigation   |
| 은/는 (eun, TOPIC) | signal declaration       | query context (persistent working table) |
| 이/가 (i, SUBJ)    | subject inside relative clauses (§7.4) | predicate subject in filters             |

The critical design choice: **로 (METHOD) is the universal "structuring dimension"
particle.** It consistently means "by this key" across all relational operations:

```
month로 댇한다            — group by month
month-METHOD group.sum-does

date로 산한다              — sort by date
date-METHOD sort.asc-does

customer_id로 잼한다       — join by customer_id
customer_id-METHOD combine-does
```

One particle, one concept. Whenever you see 로, it marks the key or axis that structures
the operation. This reduces the cognitive load of the relational layer — you don't need
separate syntax for join keys, group keys, and sort keys.

### 9.4 Joins — two mechanisms for two cases

Garo provides two join mechanisms: **의-chain implicit joins** for declared relationships
(the common 80% of joins) and **explicit combine-family joins** (잼 and friends) for
arbitrary keys (the remaining 20%). No implicit name matching — if there's no declared relationship, you must specify
the key with 로.

#### 9.4.1 의-chain implicit joins (declared relationships)

When a table schema declares a relationship to another table, the possessive particle
의 (POSS) follows the foreign key automatically:

```
— Schema declarations (see §9.5 for full syntax)
orders = Table {
  id:          Int
  amount:      Float
  customer:    → customers       — foreign key relationship
  status:      Enum(`pending | `shipped | `denied)
  month:       Sym
}

customers = Table {
  id:          Int
  name:        Sym
  region:      Sym
}
```

The arrow `→ customers` declares that `customer` is a foreign key referencing the
`customers` table. With this declaration, 의 chains navigate relationships:

```
orders의 customer의 region
orders-POSS customer-POSS region

→ orders.customer.region (follow FK, project region)
```

This is **path navigation through foreign keys**. Each 의 step follows a declared
relationship and projects a field. The system resolves the join — the programmer
describes the path they want, not the join plan.

의-chains compose naturally with the rest of the language:

```
— Filter by a related table's field
[orders의 customer의 region이 `asia인] orders
[orders-POSS customer-POSS region-SUBJ `asia-is] orders

→ orders WHERE orders.customer.region = 'asia'

— Aggregate through a relationship
orders의 customer의 region로 댇하고 amount를 닫한다
orders-POSS customer-POSS region-METHOD group.sum-and amount-OBJ reduce.sum-does

→ GROUP BY orders.customer.region, SUM(amount)
```

The 의-chain makes relationships **discoverable at each step**. At `orders의`, you see
the fields of orders — including `customer`, which is a relationship. At
`orders의 customer의`, you see the fields of customers — including `region`. You never
need to hold the full join graph in your head; you navigate one hop at a time.

**Implementation note**: the runtime resolves 의-chain joins. `orders의 customer의 region`
compiles to a join between orders and customers on the declared foreign key, followed by
a projection of region. The join strategy (hash join, sort-merge, index lookup) is a
runtime decision, not a language concern. The MSA layer (§11) can annotate join strategy
if needed.

#### 9.4.2 Explicit joins with 잼 (combine) + 로 (METHOD)

When there is no declared relationship — ad-hoc analysis, denormalized data, joining
tables from different sources — use the combine family (ㅈ) with 로 marking the key:

```
orders를 returns와 order_id로 잼한다
orders-OBJ returns-CONJ order_id-METHOD combine-does

→ JOIN orders, returns ON order_id
```

The particle roles:

- `orders를` (OBJ) — the primary table being acted on

- `returns와` (CONJ) — the table being joined with

- `order_id로` (METHOD) — the key to join on

  **No implicit name matching.** Garo rejects SQL's `NATURAL JOIN` semantics. If two
  tables happen to share a column name, that is not sufficient to infer a join — you must
  either declare a relationship (§9.5) or specify the key explicitly with 로. Name
  coincidence is a source of bugs, not a feature. A key named differently on each side
  is a pair in the expression layer, ``잼 (`customer, `id) orders customers`` (D66).

#### 9.4.3 Join structure via vowel

The combine family's vowel (§3.2) determines the alignment *structure*:

| Vowel    | Structure    | SQL equivalent       | Garo example                       |
| -------- | ------------ | -------------------- | ---------------------------------- |
| ㅐ keyed | equi-join    | `JOIN ... ON key`    | `orders를 customers와 id로 잼한다` |
| ㅗ outer | cross join   | `CROSS JOIN`         | `A를 B와 좀한다`                   |
| ㅣ elem  | zip          | positional alignment | `A를 B와 짐한다`                   |
| ㅡ whole | concatenate  | `UNION ALL`          | `A를 B와 즘한다`                   |

The keyed vowel ㅐ is the workhorse; its finals select the join *policy* (§9.4.5).
(The former ㅜ "inner + contract" cell is deprecated — contraction is reduce/einsum
territory, D21.)

In the expression layer a join names its key as its value parameter, ``잼 `key A B``
(D57.1), and the complete cross, zip and concatenate forms carry a policy final: 좀;
짐/진/직/징; 즘/증 (D57.5).

#### 9.4.4 Merging is a composition, not a join mode

A join keeps **both sides' columns** — it never resolves anything (SQL semantics).
The old dict-merge behavior (collide on key, combine values) is expressed by shape:

**Keyed series** merge via keyed lift (§3.3, D22) — the dense route:

```
+밴 east west               — inner merge: add where both present
(+ @ 깊 0)백 east west      — union merge: fill absence with 0, then add (old sum-merge)
```

**Multi-column tables** merge via the join route — align keeping both sides, then
zip the paired columns:

```
east를 west와 region로 쟁하고  val_a와 val_b를 +구한다
— full-outer align by region, then add the paired value columns

east를 west와 region로 쟁하고  val_a와 val_b를 ⌈구한다
— keep the greater on collision
```

A fusion law (§6.8) guarantees both routes execute as one keyed pass. Either way,
the missing-data decision is the programmer's visible choice: after 쟁 (or 백),
one-sided keys carry absence-tagged partners, and the fill/skip policy appears
explicitly in the expression — exactly the decision the old one-glyph merges made
silently (they baked in fill-with-identity, the behavior §9.4.5 abolishes).

#### 9.4.5 Join policy via quality final

What happens to unmatched rows is the final's job (§3.3, D21):

```
orders를 customers와 key로 잼한다     — inner: exactly the matched rows (ㅁ exact)
orders를 customers와 key로 잰한다     — left: all orders kept (ㄴ upright-left = preserved side)
orders를 customers와 key로 잭한다     — right: all customers kept (ㄱ leg-right)
orders를 customers와 key로 쟁한다     — full outer: both sides kept (ㅇ balanced)
orders를 customers와 key로 잿한다     — anti-join: orders with NO match (ㅅ complement)
orders를 customers와 key로 쟂한다     — index pairs: matching (row,row) positions (ㅈ)
orders를 customers와 {x.date < y.date}재한다 — theta-join: arbitrary match predicate
```

The cardinality ladder 잼 ⊂ 잰/잭 ⊂ 쟁 mirrors the finals' thread (exact → toward
more → balanced/all). Semi-join has no final — relative clauses already express
EXISTS (`[orders의 customer인] customers`, §9.13.4). Index-pair joins (쟂) are the
delta-native form for maintained views: membership changes are index edits, and
indexing the sources by the pairs materializes the join (the ㅈ-loop law, §6.7).

**Missing values are loud.** When 잰/잭/쟁 keep an unmatched row, the absent side's
columns come back **absence-tagged** — an explicit variant, never a silent fill.
(The old rule — fill with the type's identity, 0 for `Add` — is abolished: a 0-filled
missing revenue is indistinguishable from real zero revenue and silently corrupts
every downstream aggregate.) Consuming an absence-tagged column requires an explicit
move: fill with a chosen value, drop, or aggregate with a skip-absent policy. The
full missing-data model is §17's; the loudness principle is fixed here.

### 9.5 Schema declarations and relationships

Tables declare their column schemas and relationships to other tables. Relationships
are the foundation for 의-chain implicit joins (§9.4.1).

```
orders = Table {
  id:          Int          [key]
  amount:      Float
  customer:    → customers          — FK: orders.customer references customers
  status:      Enum(`pending | `shipped | `denied)
  created_at:  Date
  month:       Sym
}

customers = Table {
  id:          Int          [key]
  name:        Sym
  region:      Sym
  tier:        Enum(`free | `pro | `enterprise)
}

line_items = Table {
  id:          Int          [key]
  order:       → orders             — FK: line_items.order references orders
  product:     → products           — FK: line_items.product references products
  quantity:    Int
  unit_price:  Float
}
```

The `[key]` annotation marks the primary key column. The arrow `→ table_name` declares
a foreign key relationship — this column's values are keys into the referenced table.

Relationships are **directional but navigable in both directions**. `line_items.order`
is declared as `→ orders`, meaning each line item references one order. But the reverse
is also navigable: `orders의 line_items` produces the collection of line items for each
order (a one-to-many navigation). The schema declaration determines the cardinality:

| Declaration              | Forward (의)     | Reverse (의) |
| ------------------------ | ---------------- | ------------ |
| `customer: → customers`  | many-to-one (FK) | one-to-many  |
| with `[unique]` modifier | one-to-one       | one-to-one   |

Forward navigation (following the arrow) always produces a single record — it's a lookup.
Reverse navigation (going against the arrow) produces a collection — it's a fan-out.
This distinction matters for type checking: `orders의 customer의 name` is a scalar per
row (lookup), but `customers의 orders의 amount` is an array per row (fan-out, requiring
aggregation to collapse back to a scalar).

### 9.6 Relative clauses as filters

Korean relative clauses (§7.4) place a modifying verb phrase BEFORE the noun, using
participial endings (된/는/한/인). In relational queries, relative clauses act as
**inline filters** that narrow a collection without requiring an explicit select (ㄴ)
operator.

#### 9.6.1 Basic relative clause filters

```
[shipped된] orders
[shipped-PAST] orders

→ orders WHERE status = 'shipped'
```

The relative clause `shipped된` modifies `orders`, producing a filtered subset. The
past participial ending 된 (doen) turns the predicate into a noun modifier — "orders
that have been shipped."

#### 9.6.2 Stacking relative clauses

Korean adjectives and relative clauses stack before the noun. Each clause narrows
further:

```
[shipped된] [닉 100 한] orders
[shipped-PAST] [above-100-did] orders

→ orders WHERE status = 'shipped' AND amount > 100
```

Multiple clauses compose conjunctively (AND). The stacking order doesn't affect
semantics — `[shipped된] [닉 100 한]` and `[닉 100 한] [shipped된]` produce the same
result, though the runtime may evaluate them in different order for efficiency.

#### 9.6.3 Relative clauses with relationships

Relative clauses can reference fields through 의-chain navigation:

```
[customer의 region이 `asia인] orders
[customer-POSS region-SUBJ `asia-is] orders

→ orders WHERE orders.customer.region = 'asia'
```

The particle 이/가 (SUBJ) marks the predicate subject within the relative clause.
인 (in) is the adnominal form of 이다 (is) — "orders whose customer's region is asia."

#### 9.6.4 Relative clauses in pipelines

In a 하고 pipeline, a relative clause in pipeline position narrows the flowing
collection directly:

```
orders를
  customers와 customer_id로 잼하고
  [shipped된] 하고
  month로 댇한다

→ join, then filter to shipped, then group by month
```

The `[shipped된] 하고` stage applies the filter and passes the result forward. No
explicit select operator needed — the relative clause IS the filter.

#### 9.6.5 Relationship to explicit select (ㄴ)

Relative clauses and the select family (ㄴ) are two ways to filter. They have
different strengths:

| Mechanism                 | Syntax                       | Best for                            |
| ------------------------- | ---------------------------- | ----------------------------------- |
| Relative clause           | `[shipped된] orders`         | simple predicates, readable queries |
| Select with quality final | `닉 100 orders의 amount`     | threshold comparisons               |
| Select with bare form     | `{x.amount > 100}나 orders` | complex predicates                  |

Relative clauses desugar to select operations internally. `[shipped된] orders` is
equivalent to `{x.status = `shipped}나 orders` (a table's rows are its ㅏ units, D63). The relative clause form is preferred
for readability when the predicate is simple; the select form is preferred when the
predicate is a computed expression.

### 9.7 Topic persistence as query context

Korean topic markers (은/는) establish a persistent context — "as for X, ..." — that
subsequent sentences continue without re-stating. In the reactive layer (§10), 은/는
declares maintained signals. In the relational layer, 은/는 scopes multi-line queries
by establishing a **working dataset** that subsequent lines refine.

```
orders은
  customers와 customer_id로 잼하고
  [shipped된] 하고
  joined_orders라 한다.

orders-TOPIC
  customers-CONJ customer_id-METHOD combine-and
  [shipped-PAST]-and
  joined_orders-QUOT does.

joined_orders은
  month로 댇하고
  amount를 닫한다.

joined_orders-TOPIC
  month-METHOD group.sum-and
  amount-OBJ reduce.sum-does.
```

The first 은 establishes `orders` as the working context. The pipeline refines it and
binds the result to `joined_orders` (using the quotative particle 라, "called"). The
second 은 establishes `joined_orders` as the new context for further refinement.

This is the bridge between the relational layer and the reactive layer. When 은/는
appears with 이다 at the end, the result is a **maintained signal** (§10) — a live view
that updates when the source tables change:

```
monthly_revenue은
  orders를
    customers와 customer_id로 잼하고
    [shipped된] 하고
    month로 댇하고
    amount를 닫한
  이다.

→ monthly_revenue := maintain(
    orders |> join(customers, on: customer_id)
           |> filter(shipped)
           |> group_by(month)
           |> sum(amount)
  )
```

The 이다 (is) ending turns the whole pipeline into a standing declaration — not a
one-shot query but a maintained view.

### 9.8 Grouping and aggregation

The group family (ㅊ) with 로 (METHOD) marking the grouping key covers SQL's
`GROUP BY` + aggregate:

```
orders의 amount를 month로 댇한다
orders-POSS amount-OBJ month-METHOD group.sum-does

→ SELECT month, SUM(amount) FROM orders GROUP BY month
```

These are the keyed aggregation forms — reduce family, ㅐ (keyed) vowel; the quality
final picks the aggregate (§3.3, D17):

| Syllable | Aggregation | SQL equivalent                  |
| -------- | ----------- | ------------------------------- |
| 댇       | sum         | `GROUP BY key, SUM(col)`        |
| 댁       | max         | `GROUP BY key, MAX(col)`        |
| 댄       | min         | `GROUP BY key, MIN(col)`        |
| 댐       | count       | `GROUP BY key, COUNT(*)`        |
| 댕       | mean        | `GROUP BY key, AVG(col)`        |
| `F게 col[p]` | custom f | `GROUP BY key, custom_agg(col)`; `F개` dispatches instead (D73) |

#### 9.8.1 Multi-column grouping

Multiple grouping keys are conjoined with 와 (CONJ):

```
orders의 amount를 region와 month로 댇한다
orders-POSS amount-OBJ region-CONJ month-METHOD group.sum-does

→ GROUP BY region, month, SUM(amount)
```

와 conjoins grouping keys the same way it conjoins tensor axes (§8.1) — consistent
particle semantics across layers.

#### 9.8.2 Multiple aggregations per group

When you need multiple aggregations (e.g., both sum and count), use a pipeline with
the grouped collection:

```
orders를 month로 첮하고
  {group ⇒ Record {
    total:   닫 group의 amount,
    count:   담 group의 amount,
    average: 당 group의 amount
  }}게 한다.

→ GROUP BY month, then compute sum, count, and mean per group
```

The partition operator `첮` splits without aggregating — it produces the partition
(index lists per key; §3.3, §5.7). The grouped map (게, ㅔ vowel) then applies multiple
aggregations to each group of orders' rows, a sub-table, and returns one record per group:
the result is a table with the key and the record's fields, one row per month (D63.5). This is the
partition-once-consume-many pattern: the same 첮 node can feed several grouped
consumers, and in a maintained pipeline it becomes one shared node in the dependency
graph.

#### 9.8.3 Having (group-level filter)

SQL's `HAVING` filters groups after aggregation. In Garo, this is a relative clause
or select applied after grouping:

```
orders를
  month로 댇하고
  [닉 10000 한] 한다.

→ GROUP BY month, SUM(amount) HAVING SUM(amount) > 10000
```

The `[닉 10000 한]` relative clause filters the grouped result — keeping only groups
whose summed amount exceeds 10000. No separate HAVING keyword needed; filtering after
grouping IS HAVING.

### 9.9 Projection (column selection)

Projection — selecting which columns appear in the output — uses the ref family (ㅇ)
or 의 (POSS) access:

```
— Project specific columns
orders의 (month, amount, status)를 어한다
orders-POSS (month, amount, status)-OBJ ref-does

→ SELECT month, amount, status FROM orders

— Rename columns during projection
orders의 (month, total: amount)를 어한다

→ SELECT month, amount AS total FROM orders
```

In the expression layer, projection is a gather along the column axis (§2.2.1, D63):
`암 [`month, `amount, `status] orders` keeps those columns, in that order, and
`Table {month: orders.month, total: orders.amount}` renames as it projects.

In practice, projection is often implicit — the final aggregation or map determines
which columns survive. Explicit projection is used when you need to narrow columns
before a join (to reduce data size) or to rename columns for clarity.

### 9.10 로 as the universal structuring dimension

로 (METHOD, "by means of / via") is the single particle for the structuring dimension
across all relational and structural operations. This is a deliberate unification —
one particle, one concept:

| Operation  | Example                     | 로 means            |
| ---------- | --------------------------- | ------------------- |
| Group      | `month로 댇한다`            | group BY month      |
| Sort       | `date로 산한다`             | sort BY date        |
| Join       | `customer_id로 잼한다`      | join BY customer_id |
| Split axis | `features를 [h, d]로 망한다` | split INTO (h,d)    |

A Garo user learns 로 once and applies it everywhere. This reduces the relational
layer's learning curve — you don't need to know which keyword goes with which
operation (SQL's `ON` for joins, `BY` for groups, `ORDER BY` for sorts). It's always 로.

### 9.11 Sorting and ordering

The order family (ㅅ) sorts a collection by one or more keys. The quality final
determines sort direction. 로 (METHOD) marks the sort key — the same particle used for
group keys and join keys.

```
orders를 date로 산한다             — sort ascending by date
orders-OBJ date-METHOD sort.asc-does

orders를 amount로 삭한다           — sort descending by amount
orders-OBJ amount-METHOD sort.desc-does
```

| Syllable | Direction  | Mnemonic                  |
| -------- | ---------- | ------------------------- |
| 산       | ascending  | by its parts: order + ㅏ + ㄴ — ascending, least first |
| 삭       | descending | ㄱ final = toward greater: greatest first |

#### 9.11.1 Multi-key sorting

Multiple sort keys are conjoined with 와 (CONJ), like multi-column grouping (§9.8.1).
The leftmost key is the primary sort, with ties broken by subsequent keys:

```
orders를 region와 date로 산한다
orders-OBJ region-CONJ date-METHOD sort.asc-does

→ ORDER BY region ASC, date ASC
```

When sort directions differ per key, chain separate sort stages. Each stage is a stable
sort — the relative order from the previous stage is preserved for equal elements:

```
orders를
  date로 산하고                   — first: sort ascending by date
  amount로 삭한다                 — then: sort descending by amount (stable)

→ ORDER BY amount DESC, date ASC
```

Stable sorting means the pipeline order is **reversed** relative to SQL's comma-separated
ORDER BY — the LAST sort stage is the primary key. This matches how stable sorts compose
in functional pipelines (same as Python's `sort` or Haskell's `sortOn`).

#### 9.11.2 Sorting by navigated fields

Sort keys can be 의-chains, just like grouping keys:

```
orders를 customer의 name로 산한다
orders-OBJ customer-POSS name-METHOD sort.asc-does

→ ORDER BY customer.name ASC (with implicit join)
```

#### 9.11.3 Limiting results (take / drop)

After sorting, 님 keeps the first N (at most N, SQL's LIMIT; D47.2):

```
orders를
  amount로 삭하고                 — sort descending by amount
  님 10 한다                      — take top 10

→ ORDER BY amount DESC LIMIT 10
```

Drop (SQL's OFFSET) has no syllable: it composes as `엄 (닉 (p − 1) (긎 x)) x`, the
positions after the first p, then a pick (D50.2). So OFFSET 100 LIMIT 20 on a sorted x is
`님 20 (엄 (닉 99 (긎 x)) x)`. 닝 is not drop: it keeps the values within p σ of the mean
(D47.1).

님 (take) is the select family's (ㄴ) prefix selection, and drop is the composition above.
Both work on any collection — sorted or not — but are most useful after sorting to
implement top-N, pagination, and windowed retrieval.

### 9.12 Set operations

Collections support set-algebraic operations. These use the combine family (ㅈ) with
whole-axis vowel ㅡ (which operates on the collection as a whole, not per-key). Union,
intersect and except act on distinct rows, in first-appearance order, and both sides need
the same columns; except takes ㅅ, the complement final of the anti-join 잿 (D59):

| Syllable | Operation | SQL equivalent | Semantics                           |
| -------- | --------- | -------------- | ----------------------------------- |
| 즘       | union all | `UNION ALL`    | concatenate both collections        |
| 즏       | union     | `UNION`        | concatenate, then deduplicate (sum) |
| 즌       | intersect | `INTERSECT`    | rows present in both                |
| 즛       | except    | `EXCEPT`       | rows in first but not second        |

```
active_orders를 archived_orders와 즘한다
active_orders-OBJ archived_orders-CONJ combine.whole-does

→ UNION ALL: all rows from both collections

active_orders를 archived_orders와 즌한다
active_orders-OBJ archived_orders-CONJ combine.whole.min-does

→ INTERSECT: only rows in both collections
```

**Deduplication** uses the select family — 니 with a uniqueness predicate, or the
dedicated `distinct` as syntactic sugar:

```
orders의 region를 니 distinct 한다
orders-POSS region-OBJ select distinct does

→ SELECT DISTINCT region FROM orders
```

Set operations compose with the rest of the pipeline:

```
[shipped된] orders를
  [returned된] orders와 즛하고          — except: shipped minus returned
  month로 댇한다                         — group by month, sum

→ (shipped orders EXCEPT returned orders) grouped by month
```

### 9.13 Subqueries and derived tables

Garo has no special subquery syntax. Instead, three existing mechanisms cover all
subquery patterns:

#### 9.13.1 Derived tables via topic binding

A 은/는 topic block that binds a result with 라 (quotative, "called") produces a named
intermediate collection — equivalent to SQL's `WITH` (CTE) or inline subquery:

```
high_value_customers은
  orders를
    customer로 댇하고                    — sum by customer
    [닉 10000 한]하고                    — keep customers with total > 10000
  high_value라 한다.                     — bind result as 'high_value'

high_value_customers-TOPIC
  orders-OBJ
    customer-METHOD group.sum-and
    [above-10000-did]-and
  high_value-QUOT does.

→ WITH high_value AS (
    SELECT customer, SUM(amount)
    FROM orders GROUP BY customer
    HAVING SUM(amount) > 10000
  )
```

The bound name `high_value` is a regular collection that can be used in subsequent
pipeline stages or topic blocks.

#### 9.13.2 Scalar subqueries via aggregation

A scalar subquery (SQL's `WHERE amount > (SELECT AVG(amount) FROM orders)`) is expressed
by binding an aggregation result and referencing it in a filter:

```
avg_amount은 orders의 amount를 당한 이다.     — avg_amount := mean(orders.amount)

[닉 avg_amount 한] orders                      — orders where amount > avg_amount
[above-avg_amount-did] orders

→ orders WHERE amount > (SELECT AVG(amount) FROM orders)
```

The first line binds the scalar. The second line uses it in a relative clause. No nested
SELECT — the scalar is just a named value.

#### 9.13.3 Correlated subqueries via 의-chains

SQL's correlated subqueries (referencing the outer row) are expressed through 의-chain
navigation and inline aggregation:

```
— SQL: SELECT *, (SELECT COUNT(*) FROM line_items li WHERE li.order_id = o.id) as item_count
—      FROM orders o

orders를
  {o ⇒ o + Table { item_count: 담 o의 line_items }}기 한다

→ for each order, count its line_items (reverse navigation) and add as column
```

The reverse 의-chain `o의 line_items` navigates the one-to-many relationship (§9.5),
producing the collection of line items for that order. `담` counts them. The map (기)
adds the result as a new column.

#### 9.13.4 EXISTS and IN

SQL's `EXISTS` and `IN` subqueries are relative clause filters over navigated
relationships:

```
— SQL: SELECT * FROM customers WHERE EXISTS (SELECT 1 FROM orders WHERE customer_id = c.id)
[orders의 customer인] customers             — customers who have orders (via reverse nav)

— SQL: SELECT * FROM orders WHERE customer_id IN (SELECT id FROM customers WHERE region = 'asia')
[customer의 region이 `asia인] orders        — orders whose customer's region is asia
```

Both cases are relationship navigation + filtering — no special EXISTS/IN syntax needed.
The 의-chain follows the relationship, and the relative clause checks the condition.

### 9.14 Window functions

SQL window functions (`OVER(PARTITION BY ... ORDER BY ...)`) compute aggregations
**without collapsing groups** — each row retains its identity while gaining access to
aggregate values computed over a window of related rows.

Garo handles window functions through lift (ㅂ) — which broadcasts an operation across
aligned shapes — combined with grouping and ordering.

#### 9.14.1 Partition-level aggregations (no collapse)

To add a group aggregate as a column without collapsing the group, use lift to broadcast
the aggregate back:

```
orders를
  {o ⇒ o + Table {
    region_total: 닫벅 [customer의 region이 o의 customer의 region인] orders의 amount
  }}기 한다

→ SELECT *, SUM(amount) OVER (PARTITION BY customer.region) as region_total FROM orders
```

This computes a per-region sum and attaches it to each order row. The relative clause
selects orders in the same region — the equivalent of `PARTITION BY`.

For common cases, a dedicated windowed grouping pattern avoids the verbose map:

```
orders를 customer의 region로 첮하고           — partition by region (no collapse)
  닫벅 amount 한다                            — broadcast sum of amount back to each row

→ SUM(amount) OVER (PARTITION BY customer.region)
```

The partition operator `첮` (§9.8.2) splits without collapsing. The lifted reduce `닫벅`
computes the aggregate per partition and extends the result back to each row (§3.3 lift
policy).

#### 9.14.2 Running aggregates (ordered windows)

Running totals, moving averages, and ranked results use the scan/prefix families (ㄹ)
which naturally produce per-row results:

```
orders를 date로 산하고                        — sort by date
  amount를 랃한다                              — prefix sum of amount

→ SUM(amount) OVER (ORDER BY date ROWS UNBOUNDED PRECEDING)
```

The prefix sum 랃 (scan.sum) is already a windowed operation — it produces a running
total without collapsing. Combined with sorting, it covers SQL's `ROWS UNBOUNDED
PRECEDING` window frames.

Other scan variants:

```
amount를 락한다                   — running max (prefix max)
amount를 란한다                   — running min (prefix min)
amount를 랃 / 담한다              — running average (prefix sum / prefix count) via train
```

#### 9.14.3 Row numbering and ranking

Row numbering and ranking are generated through the scan family applied to a sorted
collection:

```
orders를 amount로 삭하고                      — sort descending by amount
  랜한다                                       — number each row (rank)

→ ROW_NUMBER() OVER (ORDER BY amount DESC)

orders를 customer의 region로 첮하고           — partition by region
  amount로 삭하고                              — sort descending within partition
  랜한다                                       — number each row within partition

→ ROW_NUMBER() OVER (PARTITION BY customer.region ORDER BY amount DESC)
```

### 9.15 Worked examples

#### 9.15.1 Revenue by region for enterprise customers

SQL:

```sql
SELECT c.region, SUM(o.amount) as total
FROM orders o
JOIN customers c ON o.customer_id = c.id
WHERE c.tier = 'enterprise'
GROUP BY c.region
ORDER BY total DESC
```

Garo (with declared relationship):

```
[customer의 tier가 `enterprise인] orders를
  customer의 region로 댇하고
  amount를 닫하고
  total로 삭한다.

→ filter orders to enterprise customers,
  group by their region, sum amounts,
  sort descending by total
```

Garo (without declared relationship):

```
orders를
  customers와 customer_id로 잼하고
  [tier가 `enterprise인] 하고
  region로 댇하고
  amount를 닫하고
  total로 삭한다.
```

Both produce the same result. The 의-chain version is shorter because the join is
implicit. The explicit version is clearer about what tables are involved.

#### 9.15.2 Top 5 products by order count

SQL:

```sql
SELECT p.name, COUNT(*) as order_count
FROM line_items li
JOIN products p ON li.product_id = p.id
GROUP BY p.name
ORDER BY order_count DESC
LIMIT 5
```

Garo:

```
line_items를
  product의 name로 댐하고
  order_count로 삭하고
  님 5 한다.

→ count line items by product name,
  sort descending by count,
  take top 5
```

#### 9.15.3 Running total of daily revenue (maintained view)

```
daily_revenue은
  [shipped된] orders를
    date로 댇하고
    amount를 닫한
  이다.

daily_revenue-TOPIC
  [shipped-PAST] orders-OBJ
    date-METHOD group.sum-and
    amount-OBJ reduce.sum-did
  is.

cumulative_revenue은 랃 daily_revenue 이다.
cumulative_revenue-TOPIC prefix.sum daily_revenue is.

→ daily_revenue := maintain(shipped_orders |> group_by(date) |> sum(amount))
  cumulative_revenue := maintain(prefix_sum(daily_revenue))
```

Both are maintained signals. When new orders arrive or existing orders change status
to shipped, `daily_revenue` updates incrementally (sum is fully incremental per §6.10),
and `cumulative_revenue` propagates the delta through the prefix sum.

### 9.16 Design rationale

#### Why not SQL ordering

SQL's SELECT-FROM-WHERE-GROUP BY-HAVING-ORDER BY ordering is historically arbitrary — it
reflects how the language was designed in the 1970s, not the logical execution order.
The actual execution order is FROM → WHERE → GROUP BY → HAVING → SELECT → ORDER BY.
Garo's pipeline ordering matches the execution order because Korean SOV grammar naturally
puts the source first and the operation last. You never need to know the full query before
writing the first word.

#### Why not Datalog syntax

Datalog's declarative style (describe relationships, let the engine figure out joins) is
appealing. Garo achieves the same effect through 의-chains — you describe the path through
relationships, and the runtime resolves the joins. But Garo avoids Datalog's rule-based
syntax, which requires learning a separate logical programming paradigm. Garo's relational
queries use the same particles, pipelines, and operators as array queries.

#### Why no NATURAL JOIN

Implicit join by shared column name is fragile. Two tables might share `id`, `name`,
`status`, `created_at` — most of which are not the intended join key. And the most common
pattern (`orders.customer_id` joining `customers.id`) doesn't even share a name. Garo
requires either a declared relationship (의-chain) or an explicit key (로). No guessing.

#### The particle system as relational syntax

The key design insight: Korean particles already label argument roles. Relational
operations are just another set of roles:

- "What am I querying?" → 를 (OBJ)

- "What am I joining with?" → 와 (CONJ)

- "By what key?" → 로 (METHOD)

- "Following what relationship?" → 의 (POSS)

- "Keep which ones?" → relative clause modifier

  No new keywords, no new syntax. The relational layer is the particle system applied to
  collections.

#### Implicit vs explicit join: when to use each

| Mechanism       | When to use                               | Example                                |
| --------------- | ----------------------------------------- | -------------------------------------- |
| 의-chain        | navigating declared foreign keys          | `orders의 customer의 region`           |
| 재 + 로         | ad-hoc joins, self-joins, computed keys   | `orders를 returns와 order_id로 잼한다` |
| 잼 + 와 (no 로) | join on ALL shared declared relationships | `orders를 customers와 잼한다`          |

The third form — combine with 와 but no 로 — joins on the declared relationship between
the two tables. This is NOT name matching (no NATURAL JOIN). The schema must declare
the relationship. If no relationship exists and no 로 key is provided, it's a type error.

### 9.17 Open design problems

The following problems are identified but not yet resolved. They must be addressed before
the relational layer's semantics are complete.

#### 9.17.1 Window functions are verbose and underspecified

The partition-level aggregation in §9.14.1 is more verbose and harder to read than
SQL's `SUM(amount) OVER (PARTITION BY region)`:

```
{o ⇒ o + Table {
    region_total: 닫벅 [customer의 region이 o의 customer의 region인] orders의 amount
  }}기 한다
```

The shorter form (`첮하고 닫벅 amount 한다`) exists but the spec doesn't define:

- When the short form is valid vs when the verbose map is required

- What the semantics of `닫벅` after a partition are (per-partition broadcast? global?)
  — note the D17 grouped forms (렏 for per-group running sum, 덷 broadcast back via
  lift) likely subsume this; revisit when §9.14 is rewritten

- Whether an explicit unflatten/recombine step is needed after group-then-operate

  **Decision needed**: either specify the short-form window semantics precisely, or provide
  a dedicated windowed-operation mechanism that avoids the group/ungroup ceremony.

#### 9.17.2 Multiple aggregations per group require foreign syntax

§9.8.2 introduces `{group ⇒ Table { ... }}` syntax for multiple per-group aggregations.
This drops out of the syllable+particle system entirely into lambda/constructor syntax
that appears nowhere else in the relational layer. How does `Table { ... }` relate to
the data object definitions in §2? Is it a constructor, a literal, or a structural
pattern?

**Decision needed**: either formalize the inline table constructor syntax and its
relationship to §2, or find a particle-based alternative for multi-aggregation.

#### 9.17.3 HAVING filter target is ambiguous

After `month로 댇하고` (group by month, sum), the HAVING filter `[닉 10000 한]` compares
against... what column? The implicit "result of the previous aggregation" is not
specified. The output schema of grouped aggregation — what columns exist, what they're
named, what the aggregated column is called — is not defined.

**Decision needed**: specify the output schema of each group+quality combination. At
minimum: does `month로 댇하고` produce `{month, sum}`, `{month, amount_sum}`, or
something else? What does the filter bind to?

#### 9.17.4 재 + 와 (no 로) with multiple relationships is ambiguous

§9.16 states that `orders를 customers와 잼한다` joins on "ALL shared declared
relationships." But if a table has multiple foreign keys to the same target (e.g.,
`billing_customer → customers` and `shipping_customer → customers`), the behavior is
unspecified. Is this ambiguous? A type error? Does it join on both?

**Decision needed**: specify the resolution rule for multiple declared relationships
between the same table pair.

#### 9.17.5 Stable sort composition reverses mental model

§9.11.1 acknowledges that pipeline sort order is reversed relative to SQL's ORDER BY:
the LAST sort stage is the primary key. While correct for stable sort composition, this
fights the intuition of anyone who has written SQL or used most programming languages'
sort APIs.

**Decision needed**: either lean into this with prominent warnings and examples, or
provide a multi-key sort syntax (e.g., `region와 date로 산한다` with per-key direction
markers) that doesn't require the programmer to think in reverse.

#### 9.17.6 Array-relational boundary: the fundamental integration question

§9.17 claims "columns are values, array operators work on columns" but the spec never
defines what this means. The relational layer and the array layer (§3-§8) are currently
specified as parallel systems with no formal integration point.

The root question: **what is a table, algebraically, relative to an array?**

Three candidate models exist:

1. **Row-collection**: a table is a collection of records. Operations navigate "into"
   rows via column names. (SQL's model.)

2. **Column-record**: a table is a record of columns, each column an array. Operations
   apply to columns as arrays. (pandas/R's model.)

3. **Named 2D array**: a table is a tensor with a row axis and named column axes.
   (The "it's just a tensor" view — but this erases heterogeneous column types.)

   The current spec implicitly uses model 1 (pipelines process rows) but the promise of
   array-relational integration requires at least model 2's capabilities. The resolution
   proposed here is that **the programmer doesn't choose globally — each expression chooses
   locally, and the particle system signals which mode applies**:

| Particle pattern              | Programmer's perspective | Mode   |
| ----------------------------- | ------------------------ | ------ |
| `orders를 [predicate] 하고`   | rows (which to keep)     | record |
| `orders의 amount를 닫한다`    | a column (aggregate it)  | array  |
| `orders의 customer의 region`  | a path through records   | record |
| `orders의 amount를 긱 0 한다` | a column (transform it)  | array  |
| `orders를 customers와 잼한다` | row-level alignment      | record |

The physical layout (row-major, column-major, hybrid) is an MSA concern (§11), not a
language semantics concern. The logical model only needs to specify what each operation
means, not how data is arranged in memory.

**Sub-problems that follow from this**:

**A. Column replacement vs augmentation.** If `amount를 긱 0 하고` (clamp amount) operates
within the table context, does it *replace* the amount column (losing the original) or
*add* a new column? Replacement is simpler and matches pipeline semantics (each stage
transforms what the previous produced), but augmentation requires either lambda syntax
(`{o ⇒ o + Table { clamped: 긱 0 o의 amount }}기`) or a new particle-based naming
mechanism. Currently no particle means "store result as this name."

Worked example (replacement model):

```
orders를
  amount를 긱 0 하고                 — clamp amount below 0 (replaces column)
  [amount가 닉 100 한] 하고           — filter: keep rows where clamped amount > 100
  customers와 customer_id로 잼한다    — join with customers
```

**B. Nesting ambiguity with array-valued columns.** When a column contains arrays (e.g.,
`tags: [Sym]`), the particle 를 targeting that column doesn't disambiguate whether the
operation applies per-row (to each row's array) or cross-row (to the column of arrays
as a whole):

```
orders의 tags를 담한다    — count per row? or count all tags across all rows?
```

Per-row count produces a column of integers (one per order). Cross-row count produces a
single scalar. The particle 를 says "this is the target" but not "at which nesting level."

One candidate resolution: **the vowel disambiguates nesting level**, consistent with how
vowels select axes on multi-dimensional arrays:

```
orders의 tags를 딤한다    — ㅣ (elementwise) → count per row
orders의 tags를 듬한다    — ㅡ (whole) → count across all rows
```

This would make the row axis and the within-row axis two axes of a nested structure,
with vowels selecting between them. But it may overload the vowel system.

**C. Group-then-operate-then-ungroup ceremony.** Normalizing a column within partitions
currently requires three explicit steps:

```
orders를
  region로 첮하고                    — partition (bare group)
  amount를 기 normalize 하고         — normalize within each partition
  펴한다                             — recombine partitions into flat table
```

SQL window functions are single expressions. The three-step pipeline is more explicit
(honest about what's happening) but adds ceremony for the most common window pattern.

**D. Scoping of 를 through map.** In `amount를 기 normalize 하고`, the 를 targets a
column name, but 기 (map) maps over partitions (after bare group). The `amount를` must
reach *through* the map to tell the function which column to target within each
partition. Whether this is a scoping rule, a special interaction between 를 and 기, or
syntactic sugar for a more explicit form needs to be defined.

**Decision needed**: resolve sub-problems A through D. The particle-as-mode-selector
model is the leading candidate, but it requires specifying how each particle combination
interacts with array operators applied to table columns.

#### 9.17.7 The relational layer has no Δ class

Garo groups relational operations by **family** — combine (ㅈ), group (ㅊ) — not by what an
operation does to a *schema*. The lattice's three axes are family, axis and quality; none of
them is a schema transition, so the gap is invisible from inside the design.

An external framing ([[doc:01a209f6417b77ffab73abde01beb114|What Category Theory Teaches Us About DataFrames]]) sorts the same operations by exactly that question and finds a tier structure the families cut across:

- **Δ — restrict and relabel.** Projection, column-subset, rename. The property that defines
  the tier: the output schema is computable from the input schema and the arguments
  *without looking at any data*.
- **Σ — collapse along the mapping.** Group then aggregate, or group then collect.
- **Π — pair across schemas.** Join, with the missing-match policy as a variant of one rule.

Below those sit two operations that change only which rows are present and preserve the
schema outright — set difference as subobject complement, deduplication as image
factorization. Garo files them under combine+whole (`즛`) and select (`니 distinct`, `즏`),
which is where they behave correctly and where nothing records that they are a *different
kind* of operation from the ones above them.

Two consequences worth deciding rather than inheriting:

1. **§9.17.6's sub-problem A is a Δ question with no home.** "Does `amount를 긱 0 하고` replace
   the column or augment it?" asks what a Δ step does to a schema. Under the tier reading the
   answer is forced — Δ never invents a column, so replacement — and the augmentation case is
   a Σ-shaped or derive-shaped operation belonging somewhere else.
2. **The design rule is stated nowhere.** §5.7 gives table types and §6 gives laws, but no
   section says *each operation states how its output schema is computed from its input
   schema*. That rule is what licenses the optimizer's reordering (§6.3, §6.8) and what makes
   the typed pipeline checkable at all; today it is emergent rather than stated, and §18's
   operator table should carry it as a column.

Deferred as a **grouping, not an operator**: no syllable is proposed, no family changes. If
the tier structure earns adoption it belongs in §9's prose and §18's table, not in the
lattice's validity rules.

**Resolved in part (D64, D61).** §5.7 now states the schema rule and every operation's
output schema, the rule consequence 2 asks for. The tiers themselves are §3.7's core: Δ is
a gather along an index map (projection, rename, the row-subset operations), Σ is a
partition then an aggregation (D56.4: the grouped forms consume value groups, a fold on
top), and Π is a row pairing gathered from both sides. Sub-problem A stays with §9.17.6.

### 9.18 Summary

The relational layer adds no new operators to the syllable lattice. It uses the existing
combine (ㅈ), group (ㅊ), select (ㄴ), map (ㄱ), order (ㅅ), ref (ㅇ), scan (ㄹ),
and lift (ㅂ) families with the existing particle system. The new concepts are:

| Concept                   | Mechanism                          | Section  |
| ------------------------- | ---------------------------------- | -------- |
| Table-first pipeline      | 하고 chaining (broad → specific)   | §9.2     |
| Implicit joins            | 의-chain on declared FKs           | §9.4.1   |
| Explicit joins            | 잼 + 와 + 로 (policy via final)    | §9.4.2   |
| Join types & conflict     | vowel = join type, final = merge   | §9.4.3-4 |
| Schema declarations       | `→ table` FK syntax, `[key]`       | §9.5     |
| Inline filters            | relative clauses (된/한/인)        | §9.6     |
| Query context             | 은/는 topic persistence            | §9.7     |
| Projection                | ref (ㅇ) + column tuple            | §9.9     |
| Universal structuring key | 로 for group, sort, join           | §9.10    |
| Sorting & pagination      | 산/삭 + 님/닝                      | §9.11    |
| Set operations            | combine + whole vowel ㅡ           | §9.12    |
| Subqueries                | topic binding + 의-chain + agg     | §9.13    |
| Window functions          | lift + bare group + scan           | §9.14    |
| No implicit name matching | explicit keys or declared FKs only | §9.4.2   |

The relational layer composes with the array layer (columns are values, array operators
work on columns) and the reactive layer (queries become maintained views with 은/는 ...
이다). A single Garo program can query tables, transform columns, and maintain live
dashboards — three tools collapsed into one notation.

----



## 10. Reactive & Incremental Semantics

What a program states is which names change (D120, §2.3). `:=` marks a source, whose
versions come from outside the program; `=` names a value, which changes when a source its
formula reads does. Each `:=` line is one epoch. This section is how that meaning is kept:
the dependency graph, the epochs, absence and error. How the engine keeps a name current
(§6.10's incrementalization laws, the fusion laws, or a DBSP-style engine) never reaches
the program.

### 10.1 Ancestry and the two-type doctrine (D29)

**Ancestry.** The reactive layer descends from the lineage that won for
application state: spreadsheet recalculation → SQL materialized views →
incremental computation (self-adjusting computation, Salsa, DBSP). It does NOT
descend from FRP's signal traditions, and this spec does not claim that
ancestry. Conal Elliott's continuous-time behaviors are a rigorous theory whose
force is domain-scoped to time-as-subject-matter (animation, audio, physics); a
table of orders is a ledger, not a trajectory — between two writes there is no
information for sampling to preserve. Elm removed signals in 0.17 not because
of continuous time (Elm's signals were always discrete and first-order) but
because signals-as-user-facing-model failed — users wrote whole applications
without touching them. Rx is an event algebra mis-sold as an application
architecture; its pathologies (hot/cold subscription semantics, the
flatten-policy operator zoo) are what happens when state questions are answered
with occurrence plumbing.

**The one insight borrowed from FRP** is Fran's original two-type split
(Elliott & Hudak 1997): **Behavior** — a value defined at every moment — and
**Event** — a stream of discrete timed occurrences — are distinct types with
distinct algebras. Every failed tradition collapsed the pair. 가로 separates them
by grammar: `=` names over `:=` sources are Behaviors (D120); the reserved trigger kind
(하자마자/마다, Design queue) is the Event type, undesigned until it gets its own
algebra. D25's temporality rule is this doctrine, stated grammatically.

**The two algebras.** The Behavior algebra is the value algebra lifted
pointwise — its complete operator list is constant, map/apply, and sample; no
operator mentions time, order, or occurrence. Consequently the reactive layer
adds ZERO new vocabulary: the entire §3–§6 operator lattice lifts into
maintained declarations unchanged (the spreadsheet's learnability, by
construction). Reading a signal is idempotent and passive; a signal has no
multiplicity and no memory of intermediate states; combination is total and
policy-free. The Event algebra is genuinely temporal: occurrences have
identity and count (a doorbell rung twice ≠ once), merging requires
ordering/simultaneity policy, durations appear in operator signatures
(debounce, throttle, once), accumulation is order-dependent. Each algebra has
a characteristic disease: a **glitch** (a half-propagated diamond, where
`a - a ≠ 0` momentarily) VIOLATES the Behavior algebra's pointwise semantics —
so this section's glitch-freedom guarantee is a soundness condition, not a
quality-of-implementation nicety — while a **race** is the Event algebra's
native pathology, a policy question rather than a violation.

**Bridge operators are filed on the Event side**, reserved with the trigger
kind: hold/stepper (latch the last occurrence as a current value — §7.9's
shelved Hold policy), changes/edges (fire when a value changes — `some↔`none
transitions consumed as occurrences), snapshot (an occurrence reads signals at
its moment). Each bridge is a deliberate, named crossing; none exists in v0.

**The boundary doctrine: one clock inside; foreign clocks serialize at ground
tables.** Everything inside a program runs on one clock — the epoch sequence
(§7.11: write lands → graph settles → next statement). The constellation can
be synchronous and glitch-free because it owns its clock. Event thinking
becomes mandatory exactly where an autonomous clock enters (user input,
network arrivals, other writers) — and foreign clocks never touch the
constellation directly: an external occurrence enters as a script run that
writes a ground table. The ground table is the system's built-in
Event→Behavior bridge — it latches occurrences into current state. v0 leaves
occurrence plumbing (when scripts run) to the host environment; the future
trigger kind is in-language authoring of those handlers, with the debounce
toolbox imported to that side of the boundary; concurrent-writer merge (Design queue)
is more occurrence sources serialized at the same point. The Event subsystem's
future scope is asynchronous ingress only. Outbound effects are drivers that make an
outside system match a value the program describes (D121, §10.7).

### 10.2 The semantic contract — value semantics per epoch (D30)

For every derived signal S and every epoch:

```
value(S)  =  eval(body(S), ground-state)
```

This equation is the definition of an epoch's meaning, not a property to
verify. Whether the engine patched S incrementally (§6.10), recomputed it,
vectorized it, or evaluated it lazily is unobservable — the purity license
(D28's one-way write rule: bodies are pure, so no body can observe HOW it
was evaluated), used for the third time after the D23 factorization and the
D24 if-conversion.

**A pure-recompute engine is fully conforming.** Incrementality is an
optimization license, never a mandate — and recompute is the conformance
ORACLE: any cleverer engine is property-testable against from-scratch
evaluation (patched ≡ recomputed). Performance is explicitly not part of the
semantic contract; §11 (MSA) is where performance gets a voice without a
veto. The delta interface lives engine-side: §6.10's incrementalization
classes are the engine's decision table, and D28's desugaring mask (the
delta witness) is an engine input — their mechanics belong to §16/§11.

Rejected: deltas as first-class values ("rows added this epoch" — a delta is
an occurrence; §10.1 bars the Event type from the constellation; audit logs
belong to the script or the future trigger kind) and the restricted dialect
that guarantees incremental maintainability by construction (the
Oracle-REFRESH-FAST approach — it leaks engine limitations into language
semantics).

### 10.3 The dependency graph — static, from the text (D31)

A signal's dependency set is the free signal names in its body — all
branches, fixed at compile time. The visible graph is the true graph: naming
a signal is the edge; the wiring is the grammar. Acyclicity is therefore a
compile-time, whole-program property.

**Dependency is not demand.** A static edge marks staleness; it does not
force evaluation. Within a re-evaluation, unchosen branches are never forced
— their errors and absences cannot poison the signal. Per-form contract for
multi-clause definitions (§7.10): the ordered 이고-chain evaluates guards
top-down and stops at the first true one (nothing below the winner is
forced; error exposure is positional); the unordered 이다-set forces ALL
guards every epoch — the disjointness check is the semantics purchased —
except the compile-proven case (all guards equality tests on one enum),
which forces only the scrutinee and compiles to a dispatch. In an unordered
set, a guard error makes disjointness unverifiable: the signal errors even
when another clause is cleanly true (§10.5, §17).

**Equality cutoff is an engine license**: when re-evaluation yields an
unchanged value, propagation stops — unobservable (the constellation has no
effects and no occurrences), hence pure engine freedom.

**Functions are signal-blind.** A signal name may appear only in a
declaration body at the constellation layer; anything a function needs
arrives as an argument. Dependency extraction is thereby lexically complete
per declaration — no chasing through definitions, and refactoring cannot
silently rewire the graph (precedent avoided: Svelte 3's static extraction
broke at function-call boundaries and drove Svelte 5 back to runtime
tracking). The declared door, if threading pain ever emerges: capture lists
(`{mode | …}` — declared capture, extraction stays lexical), then inferred
effect-polymorphic rows (Koka-style). Dynamic dependency discovery is
rejected: its payoffs (library blindness, scalar-granularity topology,
demand ≫ space) do not apply to a compiled language with grammatical reads
and collection-valued signals.

### 10.4 Cycles and recursion — the constellation stays a DAG (D32)

Constellation cycles are illegal permanently, self-reference included.
Recursion lives at the expression layer as a convergence operator —
`Converge step seed` (placeholder name; surface deferred, Design queue): Kleene
iteration inside one declaration's body, invisible to the graph.
Array-lineage precedent: APL's power-to-convergence ⍣≡ — the fixpoint as
combinator, not as self-reference. `Converge` is a placeholder: the founder ruled out a word
for it (D129.7), so convergence is to be an idiom of a power combinator, as `f⍣≡` is in APL.

```
under_kim은 Converge {x ∪ Bosses x} (Bosses `kim)이다
```

Two fragments, split by a syntax-shaped check ("by operation, not by
proof"): steps built only from whitelisted monotone operations (union, join,
project, filter-against-frozen; §6.1 gains a monotonicity column) get
guaranteed termination (a growing chain in a finite universe) and
least-fixpoint meaning (every answer has a finite derivation from ground
facts — no self-supporting junk). All other steps run as honest iteration
under a fuel cap; exhaustion is a loud §17 error.

Stratification holds by construction: during an epoch every other signal is
a frozen constant, and the DAG's topological order is the strata — anything
a declaration negates against is upstream and settled. Cross-signal
negation-through-recursion is unrepresentable; within-node non-monotone
steps are contained (one node, fuel, loud). Semi-naive evaluation (feed only
the frontier through the step — BFS generalized) is the operator's delta
rule, licensed engine-side; the naive loop is the oracle. The Datalog clause
surface (self-referential rules) is rejected — 가로 keeps the mathematics, not
the surface; §7.10's clause sets stay non-self-referential.

### 10.5 Absence and error in the graph (D33)

A signal holds one of three states: a value, absent (`none), or error — with
a load-bearing asymmetry. Absence is IN the type (`Option t`, guarded
declarations only, §7.9): expected, visible, dischargeable
(깊/Require/아니면), auto-lifting pointwise until discharged. Error is NOT
in the type: a runtime graph state any signal can enter (division by zero,
§7.10 overlap, guard error, fuel). The declarative tradition's split,
adopted deliberately: SQL gives NULL rich recovery (COALESCE) and errors
none; spreadsheets propagated #DIV/0! uncatchably for two decades.

Error propagates unconditionally with provenance (root signal, error kind,
epoch); dependents of an errored node do not run their bodies. There is no
in-constellation error recovery in v0 — you cannot 깊 an error. Node
evaluation is all-or-nothing: errors originate in expression evaluation but
live at the graph level; the expression layer has no error values (IEEE NaN
remains an ordinary float value — orthogonal machinery). Known wrinkle,
filed to §17: one bad row poisons a whole collection-valued signal (coarser
than the scalar-grained spreadsheet); the refinement path is per-row tagging
(D21's absence-tagged rows are the precedent).

**The epoch commits anyway.** A write whose propagation errors some signals
stands — ground tables are facts, and rollback would invert authority (a
distant formula bug vetoing data entry into a table it merely observes).
Settled ≠ healthy; a script statement that reads an errored signal fails at
that point, loudly. Glitch-freedom covers all three states — `some↔`none and
value↔error are ordinary propagated changes under the same topological
discipline.

**Recovery is reification at a marked point, never control flow — now
designed (§17.6)**: `Try` is a combinator-tier modifier; `Try F` applies F
and yields `ok v / `err kind instead of the error state, consumed by
ordinary dispatch (§4.8); `(Try F)기` turns failing rows into tagged rows,
making recovery a query. Unmarked recovery is forbidden permanently (the
Hold visibility doctrine: if it exists, the word is in the code). Full
model, taxonomy, and identity rules: §17.

### 10.6 Epoch lifecycle (D34)

**Epoch 0**: ground tables start empty; the constellation is well-defined
over the empty state from statement zero (sums 0, filters empty, guarded
signals possibly absent). Seeding is ordinary insert statements — no
first-epoch magic, no uninitialized state anywhere in the language.

**Eager is the semantics.** The program means AS IF every declared signal
were evaluated every epoch. Observable and contractual: the value any
consumer gets, and every error evaluation would surface — consumed or not.
An unordered clause set's disjointness is checked whether or not anyone
reads the signal; "nobody was looking" never suppresses a failure. The
engine evaluates however it likes (incremental, lazy, skipping) provided the
observables match: cutoff stands, and skipping an unconsumed node entirely
is legal only when the skip is provably unobservable (inputs unchanged, or a
total body — no division, no fuel-bearing Converge, no disjointness
obligation). Eager semantics deliberately narrows engine freedom relative to
§10.2 alone: errors are part of what recompute-from-scratch means. A signal
nothing consumes is a compile warning (dead code), never silent semantics.

**Timing**: the epoch sequence is the script's statement sequence (§7.11), and each
`:=` line is one epoch (D120);
foreign clocks serialize into it via ground-table writes at the boundary
(§10.1); v0 has a single writer. Between statements the world is quiescent.
A transaction spanning several statements, and so several epochs, waits with
§7.11's multi-statement transactions.

### 10.7 Sinks and drivers (D121)

Garo never performs an effect. A value sent to an outside system describes the state that
system should be in, and a **driver** outside Garo makes the system match, as Haskell's
runtime runs the IO action a pure program describes. Charts work this way (§10A.1). Sinks come
in three kinds, by what the sink allows when the value changes:

| Kind | Examples | On a new version | Needs |
| ---- | -------- | ---------------- | ----- |
| replace | a terminal view, a file, a status light | show the latest; skipping versions does no harm | nothing |
| reconcile | the DOM, a chart's zoom, a mirror table in another database | patch only what differs; leave the sink's own state alone | row identity |
| act once | an email, a payment, a post | act once per new key; a key that leaves undoes nothing | row identity, and the keys already acted on |

What the outside system knows (delivery status, a zoom level, typed text) comes back as a
`:=` source that the driver writes (D120), so a bounced email is a row a formula can read. A
driver holds its last good state while its value is an error: it never reads an error as an
empty desired state, which for a reconcile driver would delete everything it mirrors. Drivers
stay small, since the logic lives in the pure core.

Not decided: where drivers come from (written in Garo, or supplied by the host); how a
program names a value's sink; row identity; and what counts as a version (D120.7).

### 10.8 Sources: state and log (D122, D125)

A source is one of two kinds, and the program declares which. The test: when a new report
arrives, is the old one still true?

- **State** (D122's replace): no, the new report supersedes the old. The outside reports what
  it holds now (a text box's contents, a stock level, a window's size). Each write is a new
  version and a step; a version equal to the last changes nothing. A state offers its current
  value and its value one step back (§10.9). The engine may skip writes only where no
  formula can observe the difference (D125).
- **Log** (D122's append): yes, both stay true. The outside reports what happened (clicks,
  messages, placed orders). Each event is a new row in a log that only grows, so two clicks
  are two rows even when they land in one step.

The same feed can be either, by use: a cursor is a state, the points of a drawn stroke are a
log.

An interactive state machine is a fold over a log, incremental for any update function
because the log only grows. A request is a row for an act-once sink (§10.7) whose answer
comes back as a row in a log, keyed by the request; a formula reads the answer to the
current request, so a late answer to an old one is read by nothing. Values that change
together are one state holding a record.

A source's first `:=` line gives its version 0 (D123), so no source is uninitialized. Where
a real starting value exists the program writes it (`query := ""`); where none exists until
the outside reports, the first version is `` `none `` under an `Option` type
(`` price := `none ``), and absence flows through the formulas that read it until one decides
its meaning (§17.5). A log starts empty.

Not decided: the syntax for a kind and for a source's type; a way to read earlier versions;
keys on table sources; and the text box that is both a sink and a source (D122.4). Time is
§10.10.

### 10.9 Triggers: one step back (D125)

A trigger depends on the path, not only on where things ended up: stock that reads
12, 8, 12, 8, 12 drops below 10 twice, and stock that stays at 12 never does, though both end
at 12. A trigger reads one step back and no further:

- **A crossing** compares a condition now with its value one step back, such as reorder when
  stock drops below 10, or email when an order's status becomes `shipped`. Every write to a
  state is a step, so the 8 in 12, 8, 12 is seen. Over a log, a crossing is a fold over its
  rows. Acting at that moment is an act-once sink (§10.7).
- **Debounce and timeouts** remember only a log's newest row: search 300 ms after the last
  keystroke, alert when no heartbeat has arrived for five minutes.

Anything further back is history and needs a log: the price an hour ago, the last ten
readings, when stock went below 10, or the totals as of the last click. A remembered value
must be recomputable from the sources' contents (D30), and no formula writes a source (D28).

No rule can see a change the outside never reported: a level polled once a minute has one
version per minute. Open (D125.8): program memory, meaning a value kept from a past moment
such as the totals as of the last click; the spelling of the words that read one step back;
and several sources set in one step. Time is §10.10.

### 10.10 Time (D126)

`now` is a source, written by a clock driver (D29). A value that depends on time changes only
when the clock is written, and the engine writes it only at the moments some formula could
notice.

`now` may appear only as one side of a comparison, against an expression that does not
mention `now`:

```
overdue = orders where now > placed + 3 days and no shipment yet     — illustrative syntax
```

A comparison exactly equivalent to one with `now` alone on a side is accepted and rewritten:
`now - placed > 3 days` is read as `now > placed + 3 days`. Anything else, such as `now`
appearing twice or `now - placed` with no comparison, is refused with a hint (D126.13).

The other side is a deadline. For an order placed Monday at 9:00 it is Thursday at 9:00, and
the engine writes the clock exactly then. It keeps the deadlines sorted and sleeps until the
earliest, so between deadlines nothing runs. Writing the clock at any other instant would
change no answer, so skipping those instants is D125's license extended to time. Debounce is
a deadline that moves:

| Keystroke at | Deadline for "send once `now ≥` the newest keystroke's time + 300 ms" |
|---|---|
| 0 ms | 300 ms |
| 120 ms | 420 ms |
| 250 ms | 550 ms, when the search goes out |

A value that flows, such as a progress bar filling over two seconds, has no deadline, and the
rule refuses computing it from `now`. The test is whether the exact moment matters. If only a
rate matters, a driver supplies it: a source's driver polls, a sink's driver animates a
description ("fill from 0 to 1 over 2 seconds"), and a frame driver appends one row per frame
to a log when the program must compute each frame. Reading a row's time is not reading `now`.

Every log row carries two stamps, supplied with the clock: when it arrived, stamped by the
engine, and when it happened, which defaults to the arrival and which a driver supplies when
it knows better (a carrier's reported delivery time). The stamps sit beside the row's
columns, not among them; a program that wants them in its data copies them into columns.
There is one clock, and the two kinds of time exist only as data.

Each run picks the clock's driver. A live run uses the machine's clock. A backfill uses a
replay driver that feeds the logs' rows in order and moves `now` along their stamps. In the
order things happened, it shows what was true then; in the order they arrived, what was known
then. A decision that must not act on late data compares with a driver's report of how far
its data is complete, an ordinary state, instead of `now`.

Calendars and zones are §10.11 (D127), and clock jumps §10.12 (D128). Open (D126.12): the
syntax.

### 10.11 Calendars (D127)

The core keeps absolute time: instants, durations, and dates with no zone (D72). In the core a
day is 24 hours, so `placed + 3 days` means 72 hours.

Human calendars live in a library: zones, local dates and times, rounding an instant to the
start of its minute, hour, day, week or month in a zone, and calendar arithmetic such as the
same local time three calendar days later. Calendar math is pure once the zone rules are
given. The library pins one release of the IANA time zone database, so every run gives the
same answers. Garo has no modules yet, so how a program imports the library is open.

A function may take `now` if it also declares when its result next changes. The library's
functions come in pairs: `start_of_day(t, zone)`, and a partner giving the next midnight
after t. The engine calls the partner to set its deadline, as it reads a comparison's other
side (§10.10). Each pair obeys a law: the result stays the same from t until the partner's
answer.

```
today        = start_of_day(now, Berlin)                       — illustrative
placed_today = orders where placed ≥ today
label        = start_of_minute(now) - placed, in minutes
report       = once now ≥ at_time(today, 9:00, Berlin), one report keyed by today
```

The report sink acts once per new key, so it sends one report a day. The library puts 9:00
right on the day clocks spring forward, where `today + 9 hours` would give 10:00.

Open (D127.11): programs writing their own pairs, imports, a default zone, and the first day
of a week.

### 10.12 Clock jumps (D128)

Two things move a machine's clock. **Sleep** means real time passed while nothing watched. On
waking, the engine writes the clock at each missed deadline in order, as a replay does, so a
laptop that sleeps from Monday evening to Wednesday morning still sends Tuesday's 9:00
report, late. Collapsing the gap would make results depend on whether the machine slept.

**A correction** means the clock was wrong and no time passed. The engine keeps two clocks:
an elapsed clock that never jumps and counts through sleep, and the wall clock. Every arrival
stamp also records the elapsed clock. A comparison anchored on an arrival stamp plus a
duration is measured in elapsed time since that stamp; everything else, including calendar
moments and times from other systems, uses the wall clock. Say a sync moves the clock forward
an hour one minute after a heartbeat:

- "alert once `now ≥` the heartbeat's arrival + 5 minutes" still waits four more minutes;
- "send the report once `now ≥` today at 9:00" follows the corrected wall clock.

Users see one `now`. The engine can choose a clock per comparison because `now` appears only
in comparisons and in functions that declare when their result next changes. The visible
arrival stamp stays the wall reading, so after a backward correction a later row can show an
earlier arrival; the order of steps stays the true order of arrival.

None of this closes off decentralized systems. The clock policy belongs to the engine, and
stamps that put causes before effects across machines, hybrid logical clocks, would be a later
change to the happened stamp. Open (D128.11): whether a late action is still worth taking, and
who acts when two machines both see a deadline.

## 10A. Visual Operators — the Visual Table

*Status: a first design, worked out on 2026-12-04. Every part is marked. **Decided** parts
cite their decision (D114–D119). **Proposed** parts are the agent's, and wait for the
founder's ruling. **Kept** parts follow from rules the spec already has. §10A.13 lists what
was considered and dropped, and §10A.14 the open questions. The survey this design starts
from is `packages/garo/documentation/visual_grammar_survey.md`. A prototype that draws 38
charts from it is `packages/garo/documentation/chart_specimens/index.html`.*

### 10A.1 What the visual layer is

**Decided (D114).** Garo gets operators whose result describes a picture instead of computing
a value. The description is data: declarative, inspectable, and transformable like any other
value. It is not an image. Renderers draw it: a terminal in ASCII, a browser in SVG, or a
hand-off to Mermaid, Vega-Lite or Graphviz, which do their own drawing.

These operators form a second periodic table, the **visual table**, built from jamo the
computing table leaves free. A chart is composed from small parts, not named by one
syllable. So the parts that make a bar chart also make a bar-and-line chart, sibling bars or
a scatter plot. Common charts are **idioms**: short, known phrases built from those parts.

**Proposed.** The description has two levels:

1. The **semantic spec**: marks, encodings, scales and view settings, and for diagrams the
   items, links and the name of a layout. Translators to Vega-Lite, Mermaid and Graphviz read
   this level.
2. The **scene table**: every mark positioned, one row per mark and one column per channel
   (`mark`, `x`, `x2`, `y`, `y2`, `fill`, `text`, …). SVG and terminal renderers read this
   level. Because it is a table, Garo's own operators work on the picture: a program can
   filter marks, join labels onto them or count them.

Lowering a chart from the first level to the second is scales plus adjustments, which Garo
computes itself. Lowering a diagram needs a layout algorithm, from a library or from the
target.

### 10A.2 Rules the design keeps

**Kept.** These follow from rules the spec already has:

1. **A syllable means what its parts mean** (D39, the compositional law). Resemblance to a
   Korean word is a coincidence, and no syllable is a word-glyph. So 색 (saek, "color")
   cannot mean color: it is ㅅ ㅐ ㄱ, an order operator. A Korean word may help pick a letter,
   as a memory aid, but it never supplies the meaning.
2. **A vowel means the same in both tables.** On a table it names the units it names on a
   matrix (D63). With a list parameter, it picks the axis the list runs along (D106).
3. **Converting is explicit** (§2.2.2, principle 17). The visual layer never infers a reshape
   from the data.
4. **Types come before data** (D76). One rule per syllable computes the result's type from
   the input types and the parameter values, never from the data.
5. **The expression grammar has no particles** (§7; D18, particles fill declared slots and
   never make new ones). So a channel cannot be a particle phrase such as `c.pop를 크기로`.
6. **Application runs rightward** (§14.2): `F G x = F (G x)`, so a syllable's data is
   everything to its right.

**Decided.** Two more rules come from the founder:

7. **Drawing never computes** (D115). Sums, counts, bins, ranks and running totals are data
   work, done in Garo before the chart.
8. **What every layer must agree on belongs to the whole chart** (D117). Layers share axes, a
   coordinate system, guides and panels. A per-layer setting would let two layers disagree
   about one axis, so these are view operators (§10A.9), not finals.

### 10A.3 Three levels

**Decided.** Channels (D116) and view operators (D117) are apart from the syllables that draw.

| Level | Written as | Acts on | Example |
| --- | --- | --- | --- |
| Layer | a mark syllable: initial, vowel, final | data, giving a layer | `때 t.region t.total`: a bar per key |
| Channel | a ㅉ syllable | a layer, giving a layer | `쯫 c.region …`: a color per mark |
| View | a name, for now | a chart, giving a chart | `Flip …`, `Facet …` |

**Proposed.** Layer and Chart are separate types. `&` joins layers on shared axes, and view
operators come last. So an idiom (a named phrase, such as a dumbbell) returns a layer, which
stays open to channels and to more layers.

### 10A.4 The slots of a mark syllable

**Decided (D115).** The initial picks the mark. The vowel keeps its computing meaning. The
final adjusts the marks, and keeps its quality's meaning where one fits: ㄷ (additive)
stacks, and ㅇ (normalized) stacks to 100%. No final does data work, so the cardinality final
ㅁ (count) has no visual meaning.

**Proposed.** ㅈ (index) sets siblings side by side, and ㅍ (absence-aware) connects a series
across absent values. The finals a pair takes follow from what it draws. Stacking needs
several series at one position. ㅈ needs siblings to set apart. ㅍ needs a connected series:
a line or an area.

| Final | On a mark | Its quality in the computing table | Status |
| --- | --- | --- | --- |
| none | drawn as is | | decided (D115) |
| ㄷ | stacked | additive | decided (D115) |
| ㅇ | stacked to 100% | normalized | decided (D115) |
| ㅈ | siblings side by side | index (position) | proposed |
| ㅍ | connected across absent values | absence-aware | proposed |

The quality finals ㄱ ㄴ ㄹ ㅁ ㅅ have no visual meaning. ㄹ (multiplicative) first meant log
scale, and D117 moved log to the whole chart.

### 10A.5 Initials: six marks and the channel family

D11 kept seven consonants out of the computing table as reserved design space: the tense
ㄲ ㄸ ㅃ ㅆ ㅉ and the aspirated ㅋ ㅍ. The visual table uses all seven.

**Decided (D116).** ㅉ is the channel family (§10A.7). There is no arc mark. An arc is a rect
drawn under `Polar`, as in Wilkinson's grammar and ggplot2. A pie is one bar stacked to
100%, drawn in polar coordinates: `Polar 뜽 os.name os.share`. Donut, rose and sunburst
charts follow the same way.

**Proposed.** The other six initials are the marks, grouped by how much of the plane one mark
covers:

| Initial | Mark | Group |
| --- | --- | --- |
| ㅆ | point | marks at a spot |
| ㅋ | text | marks at a spot |
| ㄲ | line | marks along a path |
| ㅍ | rule: a straight segment between two positions | marks along a path |
| ㄸ | rect: a bar, a cell or a tile | marks that fill |
| ㅃ | area | marks that fill |

### 10A.6 Vowels on a mark

**Decided (D115, D119).** The vowels keep their computing meanings (D115). Under ㅔ a mark
draws one series per group, on one chart (D119).

| Vowel | Word | On a mark |
| --- | --- | --- |
| ㅣ | each | one mark per element |
| ㅡ | whole | everything as one series |
| ㅏ | rows | one series per row |
| ㅓ | columns | one series per column |
| ㅗ | outer | the row × column grid |
| ㅜ | inner | matched items of two arrays: x and y, or two ends |
| ㅐ | keyed | key → category position |
| ㅔ | grouped | one series per group, on one chart (§10A.8) |
| ㅢ | unassigned (D129) | unassigned |

**Proposed.** Which pairs have a meaning, and which finals each takes. Initials run down and
vowels across; a dot marks a pair with no meaning yet. There are 42 live pairs, 36 for marks
and 6 for channels. With their finals they make 129 syllables: 93 that draw and 36 that set a
channel.

| | ㅣ each | ㅡ whole | ㅏ rows | ㅓ columns | ㅗ outer | ㅜ inner | ㅐ keyed | ㅔ grouped | ㅢ |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| point ㅆ | 씨 | 쓰 | 싸 | 써 | 쏘 | 쑤 | 쌔 | 쎄 | · |
| text ㅋ | 키 | · | · | · | 코 | 쿠 | 캐 | 케 | · |
| line ㄲ | · | 끄 | 까 | 꺼 | · | 꾸 | 깨 | 께 | · |
| rule ㅍ | 피 | · | · | · | · | 푸 | 패 | 페 | · |
| rect ㄸ | 띠 | 뜨 | 따 | 떠 | 또 | · | 때 | 떼 | · |
| area ㅃ | · | 쁘 | 빠 | 뻐 | · | 뿌 | 빼 | 뻬 | · |
| channel ㅉ | 찌 | 쯔 | 짜 | 쩌 | · | · | 째 | 쩨 | · |

| Pair | Draws | With finals |
| --- | --- | --- |
| 씨 (ssi) | a dot per element, placed by its value or by a layout | 씾 (siblings side by side) |
| 쓰 (sseu) | the whole array as one series of dots | none |
| 싸 (ssa) | one series of dots per row | 싿 (stacked), 쌎 (siblings side by side) |
| 써 (sseo) | one series of dots per column | 썯 (stacked), 썾 (siblings side by side) |
| 쏘 (sso) | a dot in every cell of the row × column grid | none |
| 쑤 (ssu) | x from one array, y from the other: a scatter plot | none |
| 쌔 (ssae) | a dot per key, at its category | 쌛 (stacked), 쌪 (siblings side by side) |
| 쎄 (sse) | one series of dots per group, on one chart | 쎋 (stacked), 쎚 (siblings side by side) |
| 키 (ki) | a label per element, placed by a layout | 킺 (siblings side by side) |
| 코 (ko) | a value written in every grid cell; alone, a table | none |
| 쿠 (ku) | a label at each matched pair of items | 쿶 (siblings side by side) |
| 캐 (kae) | a label per key, at its category | 캦 (siblings side by side) |
| 케 (ke) | one series of labels per group | 켖 (siblings side by side) |
| 끄 (kkeu) | one line through the whole array | 끞 (connected across absent values) |
| 까 (kka) | one line per row | 깓 (stacked), 깡 (stacked to 100%), 깦 (connected across absent values) |
| 꺼 (kkeo) | one line per column | 껃 (stacked), 껑 (stacked to 100%), 껖 (connected across absent values) |
| 꾸 (kku) | a line through matched (x, y) pairs, in row order | 꿒 (connected across absent values) |
| 깨 (kkae) | a line across the keys, in key order | 깯 (stacked), 깽 (stacked to 100%), 꺂 (connected across absent values) |
| 께 (kke) | one line per group, on one chart | 껟 (stacked), 껭 (stacked to 100%), 껲 (connected across absent values) |
| 피 (pi) | a rule per element, across the whole plot | none |
| 푸 (pu) | a rule between matched items of two arrays: an edge | none |
| 패 (pae) | a rule per key, between its values | 팾 (siblings side by side) |
| 페 (pe) | one series of rules per group | 펮 (siblings side by side) |
| 띠 (tti) | a bar per element, in order | none |
| 뜨 (tteu) | the whole array as one bar | 뜯 (stacked), 뜽 (stacked to 100%) |
| 따 (tta) | one series of bars per row | 딷 (stacked), 땅 (stacked to 100%), 땆 (siblings side by side) |
| 떠 (tteo) | one series of bars per column | 떧 (stacked), 떵 (stacked to 100%), 떶 (siblings side by side) |
| 또 (tto) | a cell for every row × column pair: a heatmap | none |
| 때 (ttae) | a bar per key | 땓 (stacked), 땡 (stacked to 100%), 땢 (siblings side by side) |
| 떼 (tte) | one series of bars per group, on one chart | 뗃 (stacked), 뗑 (stacked to 100%), 뗒 (siblings side by side) |
| 쁘 (ppeu) | the area under the whole array | 쁲 (connected across absent values) |
| 빠 (ppa) | one area per row | 빧 (stacked), 빵 (stacked to 100%), 빺 (connected across absent values) |
| 뻐 (ppeo) | one area per column | 뻗 (stacked), 뻥 (stacked to 100%), 뻪 (connected across absent values) |
| 뿌 (ppu) | the area under matched (x, y) pairs | 뿦 (connected across absent values) |
| 빼 (ppae) | an area across the keys, in key order | 뺃 (stacked), 뺑 (stacked to 100%), 뺖 (connected across absent values) |
| 뻬 (ppe) | one area per group, on one chart | 뻳 (stacked), 뼁 (stacked to 100%), 뼆 (connected across absent values) |

### 10A.7 Channels: the ㅉ family

**Decided (D116).** The initial ㅉ says the syllable sets a channel. Its final says which
channel, and its vowel says how the values line up with the marks. A channel syllable takes
one parameter, then a layer, as `긷 1 x` takes 1 and then x. Its data is everything to its
right, so channels stack in front of a layer with no parentheses:

```
쯫 c.region 쯬 c.pop 쑤 c.income c.life   — bubble chart: color and size per point
찣 `pink 찥 0.3 쑤 cars.weight cars.mpg   — every point pink, at 30% opacity
짳 [`green, `orange, `blue] 꺼 sales      — one color per product's line
쨏 highlight 때 t.region t.total          — the bar keyed south in pink
```

| Final | Channel | Memory aid for the letter only |
| --- | --- | --- |
| ㅊ | color | 칠 (chil, "paint") |
| ㅋ | size | 크기 (keugi, "size") |
| ㅌ | opacity | 투명 (tumyeong, "transparent") |
| ㅎ | shape | 형태 (hyeongtae, "form") |
| ㅆ | texture | 씨줄 (ssijul, "weft") |
| ㅂ | angle | 방향 (banghyang, "direction") |

None of these is a quality final, so none clashes with a computing meaning.

Six channels are enough. Bertin's visual variables are position, size, value (lightness),
texture, color, orientation and shape; transparency was added later, and Vega-Lite's
encodings agree. The others are covered elsewhere:

- Position comes from the mark's vowel and its arguments.
- Lightness and saturation are part of color. The color scale chooses between them, and
  scales belong to the chart.
- Label text is the text mark's own data.
- Stroke width is size on a line or a rule. Fill versus stroke is decided by the mark.
- Tooltip and link are interaction, out of scope for now.
- Key, order and detail come from the vowels and from the data's order. A keyed (ㅐ) layer's
  key is the identity a live view needs to match a mark across updates (§10).

The cost: at the end of a syllable ㅊ, ㅌ, ㅎ and ㅆ all sound like t. So 찣 (color),
찥 (opacity), 찧 (shape) and 찠 (texture) are all pronounced jjit. The computing table has the
same problem with ㄷ, ㅅ and ㅈ. The family also uses six of the seven simple finals that
were free.

**Decided (D118).** The vowel follows the computing table's rule for a list parameter (D106),
as the interpreter's signatures give it:

| Vowel | The parameter | Computing precedent |
| --- | --- | --- |
| ㅣ | a single value, which every mark gets. A list is refused, since a mark takes one value. | `긷 [10, 20] [1, 2]` is `[[11, 21], [12, 22]]`: under ㅣ each element meets the whole list, which adds an axis |
| ㅡ | shaped like the data: one value per mark | `귿 q x` pairs q with the whole array |
| ㅏ | one row's worth, repeated down every row: entry j goes to every mark in column j | `갇 [10, 20] m` adds the list along each row |
| ㅓ | one column's worth, repeated across every column: entry i goes to every mark in row i | `걷 [10, 20] m` adds the list down each column |
| ㅐ | a key → value table; keys it does not name keep the default | keyed forms look up by key |
| ㅔ | one value per group | grouped forms give one result per group |

A single value means the same under ㅣ, ㅏ, ㅓ and ㅡ. ㅗ, ㅜ and ㅢ have no channel meaning.
The ㅏ row reads backwards at first, since `짳` gives one color per column. It is the reading
of `갇`, so there is one rule to learn.

**Proposed.** Set on joined layers, a channel fills every layer that has not set its own, like
a chart-wide aesthetic in ggplot2.

### 10A.8 Groups and long data

**Decided (D119).** Query results usually arrive long: one row per observation. Under ㅔ a
mark reads groups and draws one series per group, on one chart, so long data needs no pivot.
The groups come from a partition, as in the computing table:

```
p = 첮 long.product long             — partition the rows by product
께 long.month[p] long.amount[p]      — one line per product
뗒 long.region[p] long.sales[p]      — with p = 첮 long.year long: each year's bars side by side
```

The partition's keys name the series, which gives the legend. Only ㅔ forms take groups (D76),
so an ungrouped array under ㅔ is a type error. ㅔ takes the same finals as ㅏ and ㅓ, since it
too puts several series on one plane.

Small multiples are the view operator `Facet`, which gives each group its own panel:
`Facet 께 byRegion`. `Facet` belongs to the chart by rule 8: every layer must agree on which
panel it is in. A layer with no groups is drawn in every panel.

**Proposed.** A form with two group arguments takes x first and y second, as ㅜ's two-array
form does.

### 10A.9 View operators

**Decided (D117, D119).** `Log` is a view operator, beside the coordinate systems (D117).
`Flip` stays a name for now; it is not respelled as a syllable (D117). `Facet` gives each
group its own panel (D119).

**Proposed.** The full set, every name a placeholder:

| Kind | Operators |
| --- | --- |
| Coordinates and scales | `Flip`, `Polar`, `Log` |
| Guides | `Bare`: no axes, gridlines or legend |
| Panels | `Facet` |
| Diagram layouts | `Layered`, `Sankey` |

A view operator takes everything to its right: `Flip 때 plan.task plan.start plan.end`.
`Log` names its axis by what the axis measures, not by direction, so it commutes with `Flip`.
Layouts stay names: the set is open (tree, force, treemap, …), and each is an algorithm, not
a slot.

### 10A.10 Layering and application

**Kept (§14.2).** A syllable's data is everything to its right, so every layer but the last
needs parentheses:

```
(때 m.month m.revenue) & 깨 m.month m.target                              — bar and line
Flip (패 c.city c.y2016 c.y2026) & (쌔 c.city c.y2016) & 쌔 c.city c.y2026   — dumbbell
Layered (쯯 steps.kind 씨 steps.id) & 푸 flow.from flow.to                — flowchart
```

Without the parentheses, `패 c.city sides & 쌔 …` parses as `패 c.city (sides & 쌔 …)`.

**Kept.** An idiom cannot take modifiers glued to it, the way an open syllable takes a
function operand (`+다`). That gluing forms a syllable, and it is defined only for Hangul open
syllables. An idiom takes channels and view operators by ordinary prefix application, or by a
pipe (D113: a value before a dot is a pipe, the data first).

**Proposed.** `&` is the layering symbol. It is a placeholder.

### 10A.11 Types

**Proposed.** A visual syllable gets a signature in §5.10's notation, like a computing cell.
Its vowel fixes the shape it reads, as §2.2.1 says for the computing side:

```
까 : [n≥1] α → Layer               — each row is one line; x is the position in the row
까 : Table {…} → Layer             — each row is one line; x is the column names; one shared column type
때 : [1] κ → [1] α → Layer !err    — keys, then values; their lengths must agree
께 : Groups of [1] α → Groups of [1] β → Layer
짳 : [1] γ → Layer → Layer !err    — one value per position in a row
```

To check a channel, a layer remembers its data's kind and rank, and its partition when it is
grouped: `Layer [2]`, not just `Layer`.

The rule branches on types (kind, rank, element type, schema) and never on data. So one
syllable can take both a matrix and a wide table, which hold the same cells (§2.2.2). It never
guesses a reshape. A long table (team: Sym, week: Int, rank: Int) under `까` is a static type
error, because ㅏ reads a row as an array only when the columns share one type. The fix is
explicit: pivot it, `까 (맴 [`team, `week, `rank] long)`, or read its groups under ㅔ.

There is no single standard data shape, such as Vega-Lite's long table. The vowels are Garo's
shape vocabulary. One standard shape would leave ㅏ ㅓ ㅗ ㅜ with nothing to say about charts,
and every chart would name its columns as strings.

### 10A.12 Specimens and a first slice

The prototype at `packages/garo/documentation/chart_specimens/index.html` draws 38 charts and
the whole visual table. Some of its spellings:

| Chart | Spelling |
| --- | --- |
| Bar chart | `때 t.region t.total` |
| Stacked bars | `땓 t.region t.sales` |
| Sibling bars | `땢 t.region t.sales` |
| Lines, one per column | `꺼 sales` |
| Lines from a long table | `께 long.month[p] long.amount[p]` |
| Scatter plot | `쑤 cars.weight cars.mpg` |
| Bubble chart | `쯫 c.region 쯬 c.pop 쑤 c.income c.life` |
| Heatmap | `또 traffic` |
| Pie | `Polar 뜽 os.name os.share` |
| Gantt chart | `Flip 때 plan.task plan.start plan.end` |
| Small multiples | `Facet 께 byRegion` |
| Sparklines | `Bare Facet 께 byStock` |
| Log scale | `Log 꺼 cases` |
| Sankey | `Sankey 쯬 f.amount 푸 f.from f.to` |
| Sequence diagram | `(피 actors) & (푸 msgs.from msgs.to) & 쿠 msgs.from msgs.to msgs.text` |

**Proposed.** A first slice to build:

- Marks: point, text, line, rule, rect and area.
- Finals: stacked (ㄷ), stacked to 100% (ㅇ) and side by side (ㅈ).
- Channels: color, size and opacity (ㅊ ㅋ ㅌ), under ㅣ ㅡ ㅏ ㅓ ㅐ.
- Scales: linear, log, time, band, categorical color and sequential color.
- Composition: layering with `&`, and `Facet`.
- View operators: `Flip`, `Log`, `Polar` and `Bare`.
- Renderers: a terminal renderer and Vega-Lite JSON.

That slice draws most charts in the survey's §5.1–§5.4. Four wait on statistics transforms
Garo lacks (Design queue, TODO list): the density plot, the box plot, the violin and the trend line. Others need
what the slice leaves out: the stream graph's centered stack, the step interpolation of step
lines and ECDFs, a combo chart's independent y scales, the scatter-plot matrix's repeat over
pairs of fields, and a strip plot's jitter, which needs randomness. Pies come with `Polar`.
Diagrams and layouts come after.

### 10A.13 Alternatives considered and dropped

| Alternative | Why it was dropped |
| --- | --- |
| A channel as a particle phrase, `c.pop를 크기로` | The expression grammar has no particles (§7, D18). |
| Channels in sentence syntax | It works, but it cannot define an idiom, and it needs channel names. The founder was "not a huge fan of it". |
| Modifiers glued onto an idiom, as `+다` glues an operand | Gluing forms a syllable, and it is defined only for Hangul open syllables. |
| Korean words as glyphs, such as 색 (saek) for color | D39: meaning comes from the slots. |
| One or two "draw" initials, with the mark on a compound vowel | One reserved initial per mark fits (D115). |
| A vowel of its own to mark a syllable as visual | The initial already does; the vowels keep their meanings (D115). |
| An arc mark on ㅉ | An arc is a rect under `Polar` (D116). |
| A count final ㅁ | Counting is data work (D115). |
| A log final ㄹ on each layer | Every layer shares the scale (D117). |
| `Flip` spelled 맛 (mat, transpose) | Deferred: "Keep Flip for now" (D117). |
| Channel vowels as "which marks share one value" (ㅏ each row, ㅡ a fixed style) | It contradicted D106 (D118). |
| ㅔ as one small chart per group, on a layer | Layers must agree on panels (D119). |
| One standard data shape, as in Vega-Lite | The vowels are the shape vocabulary (proposed, §10A.11). |

### 10A.14 Open questions

1. **Record or table.** Is a chart a record (the semantic spec) or a table (the scene)? The
   proposal says both, at the two levels, with lowering as an ordinary function between them.
2. **Guides.** How do axes and legends get defaults? Vega-Lite derives them from the encodings
   and scales, so they appear only when overridden. Garo should too.
3. **First renderer.** A terminal renderer needs no dependency and suits the CLI. Vega-Lite
   JSON reaches the browser quickly. Both read the same description.
4. **Diagram layout.** Write a layered layout in Lean, or hand diagrams to Graphviz, D2 or
   Mermaid and accept their coverage?
5. **Statistics.** Quantiles, density and regression are missing (Design queue, TODO list). Density plots, box
   plots, violins and trend lines wait on them.
6. **The six marks.** Which consonant draws which mark is proposed, not ruled (§10A.5).
7. **The live pairs.** Which pairs have a meaning, and which finals each takes, is a first
   guess (§10A.6). ㅡ on a rule and ㅗ on a line (contours) have none yet.
8. **ㅢ**, unassigned since D129, has no visual meaning.
9. **Argument order.** Forms with two arguments take x first and y second, copying ㅜ. No
   rule in either table settles it. Forms with three, such as a Gantt bar's key, start and
   end, need the same rule.
10. **View operators.** Every name is a placeholder. Do any get syllables, such as `Flip` as
    맛? Can a channel follow a view operator?
11. **`Log` on a scatter plot**, where both axes measure: which axis does it mean?
12. **Color scales.** Hue or lightness, sequential or diverging. A scale belongs to the chart,
    but no view operator sets one yet.
13. **The `&` symbol** is a placeholder.
14. **Rank 3 and up** under a mark: refuse it, or draw one series per lane?
15. **Homophone channels.** Accept that 찣, 찥, 찧 and 찠 sound alike, or move some channels to
    cluster finals?
16. **Layer and Chart types.** What exactly a Layer's type carries, and how a view operator's
    type is written.
17. **Labels in diagrams.** `쿠 msgs.from msgs.to msgs.text` writes each label at its arrow's
    middle, by analogy with `푸`. That is a guess.
18. **Defining idioms.** An idiom such as a dumbbell is a function of its data that returns a
    layer. 하고 pipelines exist only in statement bodies, so an idiom would be a block or a
    named function. Neither has been tried.
19. **What is still free.** No initial is free. The vowel ㅢ, the twelve compound vowels
    (ㅑ ㅕ ㅛ ㅠ ㅒ ㅖ ㅘ ㅙ ㅚ ㅝ ㅞ ㅟ), the final ㄲ, the eleven cluster finals
    (ㄳ ㄵ ㄶ ㄺ ㄻ ㄼ ㄽ ㄾ ㄿ ㅀ ㅄ) and the quality finals ㄱ ㄴ ㄹ ㅁ ㅅ on a mark remain.
    What should they be kept for?
20. **The other marks.** The survey lists thirteen marks. A tick is a short rule, an arc a
    rect under `Polar`, a straight link a rule (`푸`), and a diagram node a point with a shape
    channel (`쯯`). Polygon (maps and contours), image, curved links and group (a container
    such as a swimlane) have no initial, and every initial is taken.

## 11. Mechanical Sympathy Algebra (MSA)

*The "second voice": Layout, Traversal, Materialization, Parallelism. Mechanical
signatures, composition rules, and the grand staff rendering. A pro-level concern
that never affects correctness, only performance visibility.*

TODO

## 12. Lexical Analysis & Tokenization

*How the lexer breaks input into tokens. Hangul syllable decomposition: distinguishing
operator syllables from Korean words. Agglutinative particle detection in dense mode
(whitespace-optional). The function/value lexical classification that drives train
disambiguation (§4.5) and compose disambiguation (§4.2). IME interaction: how Korean
input methods affect the editing and parsing experience.*

TODO

## 13. Parsing

*How the token stream becomes an AST. Precedence-free RTL expression parsing.
Two-level parse: sentence layer (하고-delimited pipeline stages) then expression layer
(RTL within each stage). Particle-delimited argument binding. Train detection via lexical
classification. How bare-form operators consume their function argument. How lift (ㅂ)
determines whether its next token is a function or a value.*

TODO

## 14. Evaluation Model

How Garo expressions are evaluated. The language has two evaluation directions at
different syntactic levels, plus trains for tacit composition.

### 14.1 Left-to-right pipelines (sentence layer)

Korean verb chaining with 하고 (hago, "do, and then...") provides left-to-right
pipeline evaluation. Data comes first, transformations follow in order of application:

```
data를 filter하고 닫한다
data-OBJ filter-do-and reduce.sum-does

→ reduce_sum(filter(data))
```

This matches Korean's head-final grammar: the subject/object comes first, verbs come last,
and chained verbs execute left-to-right. It also matches the natural data-flow intuition:
"take data, filter it, then sum it."

### 14.2 Right-to-left expressions (expression layer)

Within a single expression, evaluation is **right-to-left, no precedence** — the same rule
as APL/BQN. Each function consumes everything to its right:

```
A + B × C  =  A + (B × C)          — right-to-left, NOT PEMDAS
A × B + C  =  A × (B + C)          — also right-to-left (breaks PEMDAS here)
```

The critical benefit: **prefix syllable operators naturally consume the full expression
to their right**, eliminating parens in the most common patterns:

```
닫 x × x    =  닫 (x × x)          — sum of squares, no parens needed
닫 A + B     =  닫 (A + B)          — sum of (A + B), no parens needed
F기 x + 1    =  F기 (x + 1)         — map f over (x + 1), no parens needed
```

To apply an operator to just the first term, use parens: `(닫 A) + B`.

RTL applies within expressions. Pipeline chaining (하고) is still left-to-right. These
operate at different syntactic levels — pipelines sequence verbs at the sentence layer,
RTL evaluates within a single expression:

```
                    ┌─ RTL: × first, then 닫 ─┐
                    │                          │
                (닫 scores × weights)를 삭하고 보인다.
                                        │           │
                                        └─ LTR: 삭 then 보인다 ─┘
```

### 14.3 Trains / tacit composition

Trains (parenthesized groups of functions) enable tacit programming — point-free function
composition. See §4.5 for the full specification of 2-trains (atop), 3-trains (fork),
longer trains, and the disambiguation rule for trains vs grouped expressions.

In the context of evaluation, the key rule is: **trains are evaluated at the expression
level, not the pipeline level.** A train produces a function, which can then be applied
to data or passed to a bare-form operator:

```
(닫 ÷ 담) data          — apply the average train to data
기 (닫 ÷ 담) rows       — map the average train over rows
data를 (닫 ÷ 담)한다     — apply average in pipeline mode
```

Garo trains can be denser than BQN's: `(닫÷담)` (3 chars) vs BQN's `(+´÷≢)` (4 chars),
because syllable operators pack the modifier into the operator.

### 14.4 Prefix syllable operators

Syllable operators are prefix — they appear before their argument:

```
닫 x             — reduce-sum of x
F기 x            — map f over x
```

A syllable operator consumes one argument to its right. When a syllable operator appears
in a pipeline, the pipeline feeds data into it:

```
data를 F기 하고 닫한다
data-OBJ map.f-do-and reduce.sum-does

→ reduce_sum(map(f, data))
```

### 14.5 Particles as disambiguation and named-axis binding

Korean particles serve two roles in evaluation:

**Disambiguation**: when expression structure is ambiguous or complex, particles make
argument roles explicit, overriding positional evaluation:

```
matrix를 weights와 ×하고 닫한다
matrix-OBJ weights-CONJ multiply-and reduce.sum-does

→ reduce_sum(matrix × weights)
```

**Named-axis binding**: for multi-dimensional data, particles name which axes to operate
on, overriding the vowel's default axis selection (see §3.2):

```
images의 channel를 닫한다
images-POSS channel-OBJ reduce.sum-does

→ reduce_sum(images, axis="channel")
```

Particles override positional evaluation and vowel-based axis selection. This is the
bridge between dense mode (vowel shortcuts, positional arguments) and readable mode
(named axes, explicit roles). Both are valid Garo; the same computation can be written
either way.

### 14.6 Monadic and dyadic operations (D8)

Every Garo function takes a fixed number of arguments, and context never changes it (D8,
amended 2026-12-10):

- **Syllables** each have one form, listed in §18. Most take one data argument (`닫 x`,
  `긱 0 x`). Keyed syllables (except shape's pivot and unpivot), outer and zip syllables,
  and every lift and combine syllable take two (`골 x y`, `댇 key col`). Generate syllables
  take only a parameter (`탇 4`). A syllable is written before its arguments, two-argument
  syllables included: `골 x y`, never `x 골 y`.
- **The vowel picks the related form.** Where APL gives one glyph a one-argument and a
  two-argument meaning, Garo gives the second meaning a neighboring syllable whose vowel names
  how the two relate: `닫 x` sums, and `댇 key x` sums per key.
- **Primitives** are dyadic and sit between their arguments: `A + B`.
- **Explicit roles**: particles label arguments: `A를 B와 잼한다` (A-OBJ B-CONJ combine-do)

Combinators follow the same rule (D131): swap, `x F~ y`, takes two arguments and is
`y F x`, and self, `F| x`, takes one and is `x F x` (§4.3).

### 14.7 Summary of evaluation rules

1. **Pipelines** (하고 chaining): left-to-right. Each stage consumes the result of the
   previous stage.
2. **Trains** (parenthesized groups): fork/atop semantics. `(F G H) x = (F x) G (H x)`.
3. **Syllable operators**: prefix, each with a fixed number of arguments (§14.6). Each
   argument is a whole value, so a first argument that starts with a syllable runs to the
   end: write `골 (턷4) 턷4`, not `골 턷4 턷4`.
4. **Infix functions**: right-to-left, no precedence. Each function consumes everything
   to its right. Use parens to isolate subexpressions.
5. **Particles**: override positional evaluation. Explicit argument binding and named-axis
   binding.

### 14.8 MSA evaluation (TODO)

*How the evaluator uses MSA annotations (§11) to modify execution strategy. The MSA
"second voice" doesn't change what gets computed — it influences how the runtime executes
it: memory layout choices, traversal order, materialization points, parallelism strategy.
This subsection specifies how MSA annotations compose with the intent-voice evaluation
rules above, and what happens when an MSA annotation conflicts with the default execution
strategy.*

TODO

## 15. Surface Grammar

*The full formal grammar: expression forms, modified nouns, declarations, sinks.
How the particle system from §7 combines with the operator lattice from §3,
advanced patterns from §8, and the evaluation model from §14. Formal EBNF grammar.*

TODO

## 16. Runtime Model

*How the three execution modes from §1.5 work and interact: batch array kernels (eager,
fusible), incremental maintained views (delta-propagating via §10), and lazy collection
pipelines (materialized on demand). How the runtime decides which mode to use for a given
expression. Array memory layout. How fusion laws from §6.3 are applied at runtime.*

TODO

## 17. Error Model

Designed in session #38 (D36–D41). The through-line, set by D37: **correctness
is what silence means; every availability affordance is a word in the text.**

### 17.1 The failure ontology — three tiers (D36)

"Something went wrong" means three different things in three places, each
with one honest response:

- **Tier 1 — constellation error states.** A formula with no answer (÷0,
  fuel, overlap) enters an error state — the spreadsheet's red cell. It
  propagates to dependents (which do not run their bodies), carries
  provenance, and the epoch COMMITS (§10.5): facts stand, unrelated signals
  stay healthy, the system is settled-but-not-healthy. Display, contain,
  live.
- **Tier 2 — script statement failure.** A statement that cannot complete
  (reads an errored signal; Require meets absence; an external effect
  fails) HALTS the script at that statement. Nothing is undone (committed
  epochs are history); nothing continues (statement N+1 assumed N worked).
  The Tier-1 provenance chain flows into the halt report.
- **Tier 3 — panics.** Engine/compiler bugs, resource exhaustion below the
  language (OOM). Outside the semantics entirely: no program can observe,
  catch, or depend on one — this sentence is the spec's whole treatment.
  (Rust's split: rich vocabulary for recoverable problems, none for broken
  machinery.)

**No silent conversion.** Tier 1 → Tier 2 only at an actual read (an error
never touched never halts anything). Tier 2 never → Tier 1 (a halted
statement cannot poison a signal; signals get states only from their own
evaluation). Tier 3 touches nothing programmable (no error kind will ever
mean "engine malfunctioned", so no handler can ever catch one).

### 17.2 The error-possibility channel — `!err`, inferred (D36)

Error-possibility is part of a signal's type, and is NEVER written. The
totality analysis that §10.6 already mandates (an engine may skip an
unconsumed node only by proving its body cannot error) surfaces its verdict
in the type:

```
revenue   : Float          — body total: can never error, checked not hoped
avg_price : Float !err     — ÷ in the body
dashboard : Text !err      — inherits it from avg_price
```

The channel is the STATIC SHADOW of Tier-1 contagion, propagated along the
same graph edges. One analysis, three uses: engine skip-legality, type
display (tooling shows the why-chain), and Try's typing (§17.6). Costs
accepted: conservative verdicts (÷ ⇒ fallible even with a provably nonzero
divisor — the decidability price) and, once consumers exist, type-level
blast radius when a formula gains a partial operation — which is exactly
the information worth surfacing. Lesson encoded (Java's checked
exceptions): error information hand-written and viral fails; the writing
was the problem, not the knowing.

### 17.3 The taxonomy — absence boundary, seven kinds (D38)

**Expected failures are absence, not error.** Partial LOOKUPS — parse, key
lookup, unmatched join — return `Option`: designed outcomes with their own
vocabulary (§17.5). `Parse : Text → Option Float`; there is no parse-error
kind. The error taxonomy covers only wrong-program/wrong-data conditions:

| Kind | Meaning | Source |
| ---- | ------- | ------ |
| `domain | a partial primitive outside its domain (÷0, log of a negative), including a shape mismatch and a Float operation with no defined result (∞ − ∞, 0 × ∞: Garo has no NaN); the operation rides in the payload | D33, D45.8 |
| `fuel | a general-fragment Converge hit its iteration cap | §10.4 |
| `overlap | two guards true in an unordered clause set | §7.10 |
| `guard | a guard's own evaluation failed; disjointness unverifiable | §10.3 |
| `require | Require met absence | §17.5 |
| `unhandled_case | reserved — sketch profile (§17.9) | D37 |
| `hole | reserved — sketch profile (§17.9) | D37 |

Deliberately absent: engine-malfunction kinds (Tier 3 is unrepresentable)
and external-effect kinds (effects fail at Tier 2; no signal ever holds
one). Payload: (kind, root signal, epoch, operation/site, kind-specific
detail). The kind enum is marked NON-EXHAUSTIVE: dispatch over it always
requires an else-arm, so adding a kind later breaks no handler.

### 17.4 Inspectability — kind in-contract, provenance diagnostic-only (D38)

Two consumers, two rules. **The system** — halt reports, logs, tooling,
orchestrating hosts — sees everything: root, epoch, operation, details.
**Program text** may branch on KIND only: recovery logic may ask WHAT went
wrong (`fuel ⇒ retry bigger; `domain ⇒ fallback), never WHERE or WHEN —
branching on graph location couples handlers to constellation topology
(rename a signal, silently break a handler) and is the recognized
auto-remediation anti-pattern. Engine payoff: blame attribution through
incremental evaluation may be computed best-effort, because no program can
observe it. Oracle refinement: error PRESENCE and KIND are observables;
ATTRIBUTION is quality-of-diagnostics. The ratchet: widening inspectability
later breaks nothing; narrowing would break every handler — start narrow.

### 17.5 The absence API (D40)

Pointwise operations auto-lift absence (§7.9, D33): `none in, `none out.
**Aggregation propagates** — the same rule extended uniformly to folds:

```
닫 amounts             — Option Float: absent if anything was absent
닫 (깊 0 amounts)      — Float: absences count as 0, visibly
닫 (닢 amounts)        — Float: absences dropped, visibly (SQL's aggregate, marked)
당 (닢 amounts)        — AVG with its shrunken denominator WRITTEN
```

SQL's contrasting choice is recorded as the foil: NULL means "unknown"
(propagation is the consistent reading, honored by SQL's own scalar
arithmetic), but propagate-in-aggregates makes every report over sparse
data NULL — so SQL silently skips, buying usefulness with incoherence
(three NULL theories at once: scalars propagate, aggregates skip, GROUP
BY/DISTINCT treat NULLs as equal) plus the shrunken-denominator AVG trap.
**SQL had two options because it lacks an Option type.** 가로's Option-typed
result is the third door: the missing-data fact travels in the type to
wherever someone must decide, and deciding costs one visible word. Choice
always visible: in the value (깊), the word (닢), or the type (Option
demanding discharge downstream).

Vocabulary (minted D42, ninth quality final ㅍ = absence-aware): **깊**
(gip; map+ㅣ+ㅍ — discharge absents with the value arg: `깊 0 data`),
**닢** (nip; select+ㅣ+ㅍ — keep the present: `닢 data`; length-changing —
a skipped column leaves its table's row-space deliberately), **Require**
(a PARTIAL PRIMITIVE function, the ÷ species: Option t → t, erroring
`require on `none; BQN's `!` assert is the precedent; a Latin word — it is
an assertion, not an array operation). The Latin placeholders Fill/Skip
are RETIRED. **One discharge everywhere**: the 깊 in D22's keyed-lift
policy slot (`((-) @ 깊 0)백`) is the same operation as direct application
— no operation-specific fill mechanism may ever be introduced.

### 17.6 Try and recovery — reification at a marked point (D39/D41)

`Try` is a COMBINATOR-TIER MODIFIER (BQN ⎊ Catch lineage), not a keyword
and not applied to expressions. It cannot be an ordinary function — by the
time a function receives an argument, Tier-1 contagion has already poisoned
the application; Try must intercept evaluation, and the interception is
packaged inside a modifier so the result is first-class:

```
Try : (a → b !err) → (a → Result b)      Result b = `ok b | `err Kind
```

`Try F` applies F and returns `ok v — or `err kind where F's evaluation
would have errored. It composes, rides trains, curries. Try on a
provably-total function is dead-code-flaggable (the inverse of Rust's
unused-Result lint). Consumption is ordinary dispatch (§4.8) — no new
control flow. Try reifies only the kinds a program can see (§17.3); a type or syntax
error is a formation error (§17.9) and is never caught. The kind is a `Kind` value, and
`Kind` is non-exhaustive, so dispatch over it needs an else arm:
`` { `ok v ⇒ v, `err k ⇒ { `domain ⇒ 0, _ ⇒ -1 } k } ``. `?` modifies the function
after it, as `~` and `|` modify the one before (D70).

**Row-scoped errors are an idiom, not a construct**: `Try F` is total, so
mapping it can never poison a signal —

```
F기 prices          — one bad row: the whole signal errors (the dark default)
(?F)기 prices       — Array (Result Float): errors became DATA, per row
```

— and recovery is a QUERY with existing machinery (filter the `err rows,
깊 them, 첮 by tag, 담 failures). **Unmarked recovery is forbidden
permanently** (the Hold visibility doctrine: if it exists, the word is in
the code). 가로 has no keywords: Try joins the combinator tier (. ~ | @ trains
<<), spelled **?** (D42): `?F ≡ Try F`; "Try" remains its prose name.

### 17.7 Error identity — deterministic first-error (D41)

When a whole signal errors, THE error (kind and payload) is the FIRST
failing point in the pinned traversal order: **row-major within a bulk
operation** (well-defined — row order is semantic, D35), **RTL/inside-out
across subexpressions**. Every conforming engine reports the same error. A form that runs
a function per unit has its units as its points, in the order it walks them (D88): an
elementwise form's elements in row-major order, and a grouped form's groups in the order
its partition gives them (for a partition by value, an enum key's declaration order,
otherwise the order of each key's first row; a quantile partition's bins in order). A group
fails as one point, because its function sees the group whole (§4.8).
Why: kind is in-contract (§17.4), so a Try branch must be
engine-independent; the §10.2 oracle stays an exact equality; semantics
stays a FUNCTION of ground state (cutoff, lineage recovery, memoization
lean on functionhood); debugging reproduces. Purity makes error identity
the only observable through which evaluation order could leak — pinning it
completes "evaluation strategy is unobservable." (Java's deterministic
order vs C++'s unspecified: the tax is judged worth it; Rust agrees.) Cost:
parallel engines lose early-exit-on-any-failure and min-reduce failing
indices instead — cheap, vectorizable, error-path-only. Programs wanting
ALL errors use `(?F)기`.

### 17.8 The script layer — halt-only; the handler slot stays empty (D41)

Script statement failures are NOT values in v0: no script-level Result, no
script-level Try, no rescue, no accumulate. A failing statement halts
(Tier 2); the report — kind in-contract, full diagnostics — goes to the
HOST, which is the v0 handler. This is the mature orchestrator pattern
(runtime outside, jobs inside; retry/dead-letter/alert is orchestration),
not a stopgap. Future: statement-level rescue + triggers + retry/accumulate
policies are ONE effects-shaped handler design (a trigger is a handler for
occurrences; rescue is a handler for failures), gated on the
product-identity question (Design queue). Non-foreclosure: the Tier-2 wall IS a
handler boundary with nobody standing at it — a future construct installs
there additively.

### 17.9 Compile-time errors and the sketch profile (D37)

Static errors (type mismatches, non-exhaustive dispatch, undefined names,
cycles) block the build — in the default, production profile. The SKETCH
profile (committed direction; designed with §12–§16) demotes selected
static errors to warnings + inferred `!err` + contained runtime error
states: non-exhaustive dispatch runs until the missing case arrives
(`unhandled_case), an undefined name evaluates as a typed hole (`hole) —
Hazel lineage, GHC -fdefer-type-errors precedent. The runtime semantics
NEVER differs between profiles; the dial only moves violations between
compile-time and runtime — which is why this is not gradual typing and
punches no soundness holes. The exploratory affordance is the error-state
machinery itself: red cells, live neighbors, healing on edit.

## 18. v0 Operator Table

*Derived, not written by hand. This table is the reference interpreter's
`lean/signatures.txt`, printed from the type rule (§5.11) by `garo signatures`, and
`lean/check.sh` fails when the two differ. Regenerate it; do not edit it.*

Every minted syllable, in family order: its coordinate (family · vowel · final), its
written form, what its parameter may be, and its type on arrays and on a table, in §5.10's
notation. The type columns summarize the rule on fixed inputs, which are vectors,
matrices, tables, groups and pairs of each element type, with each kind of parameter; §3.3
is the rule's prose. An open cell's type is F's ("F decides"), and where the rule types a
primitive operand the line shows that instance.

Output order (D35): a cell keeps its input's row order; a group-by gives its keys in
first-appearance order, and an Enum key's in declaration order; a join is left-major.

| syllable | coordinate | form | parameter | on arrays | on a table |
| --- | --- | --- | --- | --- | --- |
| 기 | map · ㅣ · bare | `F기 x` | — | F decides | F decides |
| 긱 | map · ㅣ · ㄱ greater | `긱 p x` | α or [α], or absent | [n] α → [n+rank p] α, any α | Table |
| 긴 | map · ㅣ · ㄴ lesser | `긴 p x` | α or [α], or absent | [n] α → [n+rank p] α, any α | Table |
| 긷 | map · ㅣ · ㄷ additive | `긷 p x` | a number or a duration, or Ints, or absent | [n] α → [n+rank p] α, α : Int Date Duration; [n] α → [n+rank p] α !err, α : Float | Table |
| 길 | map · ㅣ · ㄹ multiplicative | `길 p x` | a number or a duration, or Ints, or absent | [n] α → [n+rank p] α, α : Int Duration; [n] α → [n+rank p] α !err, α : Float | Table |
| 김 | map · ㅣ · ㅁ cardinality | `김 p x` | an Int ≥ 0 | [n] α → [n+1] α, any α | Table |
| 깃 | map · ㅣ · ㅅ flip | `깃 x` | — | [n] α → [n] α, α : Int Float Bool Duration | Table |
| 깊 | map · ㅣ · ㅍ absence | `깊 p x` | α | [n] α → [n] α, any α | Table |
| 그 | map · ㅡ · bare | `F그 x` | — | F decides | F decides |
| 극 | map · ㅡ · ㄱ greater | `극 p x` | α or [α], or absent | [n] α → [max(n, rank p)] α !err, any α | Table |
| 근 | map · ㅡ · ㄴ lesser | `근 p x` | α or [α], or absent | [n] α → [max(n, rank p)] α !err, any α | Table |
| 귿 | map · ㅡ · ㄷ additive | `귿 p x` | a number or a duration, or Ints, or absent | [n] α → [max(n, rank p)] α !err, α : Int Float Date Duration | Table |
| 글 | map · ㅡ · ㄹ multiplicative | `글 p x` | a number or a duration, or Ints, or absent | [n] α → [max(n, rank p)] α !err, α : Int Float Duration | Table |
| 금 | map · ㅡ · ㅁ cardinality | `금 p x` | an Int ≥ 0 | [n] α → [n+1] α, any α | [3] Int |
| 긋 | map · ㅡ · ㅅ flip | `긋 x` | — | [n] α → [n] α, α : Int Float Bool Duration | Table |
| 긍 | map · ㅡ · ㅇ balanced | `긍 x` | — | [n] α → [n] Float !err, α : Int Float | Table !err |
| 긎 | map · ㅡ · ㅈ index | `긎 x` | — | [n] α → [n] Int, any α | Table |
| 긒 | map · ㅡ · ㅍ absence | `긒 p x` | α | [n] α → [n] α, any α | Table |
| 가 | map · ㅏ · bare | `F가 x` | — | F decides | F decides |
| 각 | map · ㅏ · ㄱ greater | `각 p x` | α or [α], or absent | [n≥1] α → [n] α !err, any α | Table |
| 간 | map · ㅏ · ㄴ lesser | `간 p x` | α or [α], or absent | [n≥1] α → [n] α !err, any α | Table |
| 갇 | map · ㅏ · ㄷ additive | `갇 p x` | a number or a duration, or Ints, or absent | [n≥1] α → [n] α !err, α : Int Float Date Duration | Table |
| 갈 | map · ㅏ · ㄹ multiplicative | `갈 p x` | a number or a duration, or Ints, or absent | [n≥1] α → [n] α !err, α : Int Float Duration | Table |
| 감 | map · ㅏ · ㅁ cardinality | `감 p x` | an Int ≥ 0 | [n≥1] α → [n+1] α, any α | [3] Int |
| 갓 | map · ㅏ · ㅅ flip | `갓 x` | — | [n≥1] α → [n] α, α : Int Float Bool Duration | Table |
| 강 | map · ㅏ · ㅇ balanced | `강 x` | — | [n≥1] α → [n] Float !err, α : Int Float | Table !err |
| 갖 | map · ㅏ · ㅈ index | `갖 x` | — | [n≥1] α → [n] Int, any α | Table |
| 갚 | map · ㅏ · ㅍ absence | `갚 p x` | α | [n≥1] α → [n] α, any α | Table |
| 거 | map · ㅓ · bare | `F거 x` | — | F decides | F decides |
| 걱 | map · ㅓ · ㄱ greater | `걱 p x` | α or [α], or absent | [n≥1] α → [n] α !err, any α | Table |
| 건 | map · ㅓ · ㄴ lesser | `건 p x` | α or [α], or absent | [n≥1] α → [n] α !err, any α | Table |
| 걷 | map · ㅓ · ㄷ additive | `걷 p x` | a number or a duration, or Ints, or absent | [n≥1] α → [n] α !err, α : Int Float Date Duration | Table |
| 걸 | map · ㅓ · ㄹ multiplicative | `걸 p x` | a number or a duration, or Ints, or absent | [n≥1] α → [n] α !err, α : Int Float Duration | Table |
| 검 | map · ㅓ · ㅁ cardinality | `검 p x` | an Int ≥ 0 | [n≥1] α → [n+1] α, any α | Record |
| 것 | map · ㅓ · ㅅ flip | `것 x` | — | [n≥1] α → [n] α, α : Int Float Bool Duration | Table |
| 겅 | map · ㅓ · ㅇ balanced | `겅 x` | — | [n≥1] α → [n] Float !err, α : Int Float | Table !err |
| 겆 | map · ㅓ · ㅈ index | `겆 x` | — | [n≥1] α → [n] Int, any α | Table |
| 겊 | map · ㅓ · ㅍ absence | `겊 p x` | α | [n≥1] α → [n] α, any α | Table |
| 고 | map · ㅗ · bare | `F고 x y` | — | F decides; with +: [n] α, [m] α → [n+m] α, α : Int Duration; [n] α, [m] α → [n+m] α !err, α : Float | ✗ |
| 곡 | map · ㅗ · ㄱ greater | `곡 x y` | — | [n] α, [m] α → [n+m] α, any α | ✗ |
| 곤 | map · ㅗ · ㄴ lesser | `곤 x y` | — | [n] α, [m] α → [n+m] α, any α | ✗ |
| 곧 | map · ㅗ · ㄷ additive | `곧 x y` | — | [n] α, [m] α → [n+m] α, α : Int Duration; [n] α, [m] α → [n+m] α !err, α : Float | ✗ |
| 골 | map · ㅗ · ㄹ multiplicative | `골 x y` | — | [n] α, [m] α → [n+m] α, α : Int; [n] α, [m] α → [n+m] α !err, α : Float | ✗ |
| 구 | map · ㅜ · bare | `F구 x y` | — | F decides; with +: [n] α, [m] α → [max(n, m)] α !err, α : Int Float Duration | ✗ |
| 국 | map · ㅜ · ㄱ greater | `국 x y` | — | [n] α, [m] α → [max(n, m)] α !err, any α | ✗ |
| 군 | map · ㅜ · ㄴ lesser | `군 x y` | — | [n] α, [m] α → [max(n, m)] α !err, any α | ✗ |
| 굳 | map · ㅜ · ㄷ additive | `굳 x y` | — | [n] α, [m] α → [max(n, m)] α !err, α : Int Float Duration | ✗ |
| 굴 | map · ㅜ · ㄹ multiplicative | `굴 x y` | — | [n] α, [m] α → [max(n, m)] α !err, α : Int Float | ✗ |
| 개 | map · ㅐ · bare | `F개 x y` | — | F decides | F decides |
| 게 | map · ㅔ · bare | `F게 x` | — | F decides | F decides |
| 니 | select · ㅣ · bare | `F니 x` | — | [1] α → [1] α, any α | ✗ |
| 닉 | select · ㅣ · ㄱ greater | `닉 p x` | α | [1] α → [1] α, any α | ✗ |
| 닌 | select · ㅣ · ㄴ lesser | `닌 p x` | α | [1] α → [1] α, any α | ✗ |
| 닏 | select · ㅣ · ㄷ additive | `닏 p x` | α | [1] α → [1] α, α : Int Text Duration; [1] α → [1] α !err, α : Float | ✗ |
| 닐 | select · ㅣ · ㄹ multiplicative | `닐 p x` | a number | [1] α → [1] α, α : Int; [1] α → [1] α !err, α : Float | ✗ |
| 님 | select · ㅣ · ㅁ cardinality | `님 p x` | an Int ≥ 0 | [1] α → [1] α, any α | ✗ |
| 닝 | select · ㅣ · ㅇ balanced | `닝 p x` | a number | [1] α → [1] α !err, α : Int Float | ✗ |
| 닞 | select · ㅣ · ㅈ index | `닞 x` | — | [1] α → [1] Int, α : Bool | ✗ |
| 닢 | select · ㅣ · ㅍ absence | `닢 x` | — | [1] α → [1] α, any α | ✗ |
| 나 | select · ㅏ · bare | `F나 x` | — | [2] α → [2] α, any α | Table !err |
| 남 | select · ㅏ · ㅁ cardinality | `남 p x` | an Int ≥ 0 | [2] α → [2] α, any α | Table !err |
| 낲 | select · ㅏ · ㅍ absence | `낲 x` | — | [2] α → [2] α, any α | Table !err |
| 너 | select · ㅓ · bare | `F너 x` | — | [2] α → [2] α, any α | ✗ |
| 넘 | select · ㅓ · ㅁ cardinality | `넘 p x` | an Int ≥ 0 | [2] α → [2] α, any α | Table !err |
| 넢 | select · ㅓ · ㅍ absence | `넢 x` | — | [2] α → [2] α, any α | ✗ |
| 내 | select · ㅐ · bare | `F내 x y` | — | [1] κ, [n≥1] α → [n] α !err, any α | Table !err |
| 냄 | select · ㅐ · ㅁ cardinality | `냄 p x y` | κ or [κ] | [1] κ, [n≥1] α → [n] α !err, any α | Table !err |
| 네 | select · ㅔ · bare | `F네 x` | — | Groups of [n≥1] α → Groups of [1] α, any α | Groups of Table |
| 드 | reduce · ㅡ · bare | `F드 x` | — | F decides; with +: [n≥1] α → [0] α, α : Int Text Duration; [n≥1] α → [0] α !err, α : Float | F decides; with +: [0] Int |
| 득 | reduce · ㅡ · ㄱ greater | `득 x` | — | [n≥1] α → [0] Absent α, any α | [0] Absent Int |
| 든 | reduce · ㅡ · ㄴ lesser | `든 x` | — | [n≥1] α → [0] Absent α, any α | [0] Absent Int |
| 듣 | reduce · ㅡ · ㄷ additive | `듣 x` | — | [n≥1] α → [0] α, α : Int Text Duration; [n≥1] α → [0] α !err, α : Float | [0] Int |
| 들 | reduce · ㅡ · ㄹ multiplicative | `들 x` | — | [n≥1] α → [0] α, α : Int; [n≥1] α → [0] α !err, α : Float | [0] Int |
| 듬 | reduce · ㅡ · ㅁ cardinality | `듬 x` | — | [n≥1] α → [0] Int, any α | [0] Int |
| 등 | reduce · ㅡ · ㅇ balanced | `등 x` | — | [n≥1] α → [0] Absent Float, α : Int; [n≥1] α → [0] Absent α !err, α : Float; [n≥1] α → [0] Absent α, α : Date Duration | [0] Absent Float |
| 다 | reduce · ㅏ · bare | `F다 x` | — | F decides; with +: [n≥1] α → [n-1] α, α : Int Text Duration; [n≥1] α → [n-1] α !err, α : Float | F decides; with +: [1] Int |
| 닥 | reduce · ㅏ · ㄱ greater | `닥 x` | — | [n≥1] α → [n-1] Absent α, any α | [1] Absent Int |
| 단 | reduce · ㅏ · ㄴ lesser | `단 x` | — | [n≥1] α → [n-1] Absent α, any α | [1] Absent Int |
| 닫 | reduce · ㅏ · ㄷ additive | `닫 x` | — | [n≥1] α → [n-1] α, α : Int Text Duration; [n≥1] α → [n-1] α !err, α : Float | [1] Int |
| 달 | reduce · ㅏ · ㄹ multiplicative | `달 x` | — | [n≥1] α → [n-1] α, α : Int; [n≥1] α → [n-1] α !err, α : Float | [1] Int |
| 담 | reduce · ㅏ · ㅁ cardinality | `담 x` | — | [n≥1] α → [n-1] Int, any α | [1] Int |
| 당 | reduce · ㅏ · ㅇ balanced | `당 x` | — | [n≥1] α → [n-1] Absent Float, α : Int; [n≥1] α → [n-1] Absent α !err, α : Float; [n≥1] α → [n-1] Absent α, α : Date Duration | [1] Absent Float |
| 더 | reduce · ㅓ · bare | `F더 x` | — | F decides; with +: [n≥1] α → [n-1] α, α : Int Text Duration; [n≥1] α → [n-1] α !err, α : Float | F decides; with +: Record |
| 덕 | reduce · ㅓ · ㄱ greater | `덕 x` | — | [n≥1] α → [n-1] Absent α, any α | Record |
| 던 | reduce · ㅓ · ㄴ lesser | `던 x` | — | [n≥1] α → [n-1] Absent α, any α | Record |
| 덛 | reduce · ㅓ · ㄷ additive | `덛 x` | — | [n≥1] α → [n-1] α, α : Int Text Duration; [n≥1] α → [n-1] α !err, α : Float | Record |
| 덜 | reduce · ㅓ · ㄹ multiplicative | `덜 x` | — | [n≥1] α → [n-1] α, α : Int; [n≥1] α → [n-1] α !err, α : Float | Record |
| 덤 | reduce · ㅓ · ㅁ cardinality | `덤 x` | — | [n≥1] α → [n-1] Int, any α | Record |
| 덩 | reduce · ㅓ · ㅇ balanced | `덩 x` | — | [n≥1] α → [n-1] Absent Float, α : Int; [n≥1] α → [n-1] Absent α !err, α : Float; [n≥1] α → [n-1] Absent α, α : Date Duration | Record |
| 둗 | reduce · ㅜ · ㄷ additive | `둗 x y` | — | [n≥1] α, [m≥1] α → [n+m-2] α !err, α : Int Float | ✗ |
| 대 | reduce · ㅐ · bare | `F대 x y` | — | F decides; with +: [1] κ, [n≥1] α → Table !err, α : Int Float Text Duration | F decides; with +: Table !err |
| 댁 | reduce · ㅐ · ㄱ greater | `댁 x y` | — | [1] κ, [n≥1] α → Table !err, any α | Table !err |
| 댄 | reduce · ㅐ · ㄴ lesser | `댄 x y` | — | [1] κ, [n≥1] α → Table !err, any α | Table !err |
| 댇 | reduce · ㅐ · ㄷ additive | `댇 x y` | — | [1] κ, [n≥1] α → Table !err, α : Int Float Text Duration | Table !err |
| 댈 | reduce · ㅐ · ㄹ multiplicative | `댈 x y` | — | [1] κ, [n≥1] α → Table !err, α : Int Float | Table !err |
| 댐 | reduce · ㅐ · ㅁ cardinality | `댐 x y` | — | [1] κ, [n≥1] α → Table !err, any α | Table !err |
| 댕 | reduce · ㅐ · ㅇ balanced | `댕 x y` | — | [1] κ, [n≥1] α → Table !err, α : Int Float Date Duration | Table !err |
| 데 | reduce · ㅔ · bare | `F데 x` | — | F decides; with +: Groups of [n≥1] α → Table, α : Int Text Duration; Groups of [n≥1] α → Table !err, α : Float | F decides; with +: Table |
| 덱 | reduce · ㅔ · ㄱ greater | `덱 x` | — | Groups of [n≥1] α → Table, any α | Table |
| 덴 | reduce · ㅔ · ㄴ lesser | `덴 x` | — | Groups of [n≥1] α → Table, any α | Table |
| 덷 | reduce · ㅔ · ㄷ additive | `덷 x` | — | Groups of [n≥1] α → Table, α : Int Text Duration; Groups of [n≥1] α → Table !err, α : Float | Table |
| 델 | reduce · ㅔ · ㄹ multiplicative | `델 x` | — | Groups of [n≥1] α → Table, α : Int; Groups of [n≥1] α → Table !err, α : Float | Table |
| 뎀 | reduce · ㅔ · ㅁ cardinality | `뎀 x` | — | Groups of [n≥1] α → Table, any α | Table |
| 뎅 | reduce · ㅔ · ㅇ balanced | `뎅 x` | — | Groups of [n≥1] α → Table, α : Int Date Duration; Groups of [n≥1] α → Table !err, α : Float | Table |
| 르 | scan · ㅡ · bare | `F르 x` | — | F decides; with +: [n≥1] α → [n] α, α : Int Text Duration; [n≥1] α → [n] α !err, α : Float | F decides; with +: Table |
| 륵 | scan · ㅡ · ㄱ greater | `륵 x` | — | [n≥1] α → [n] α, any α | Table |
| 른 | scan · ㅡ · ㄴ lesser | `른 x` | — | [n≥1] α → [n] α, any α | Table |
| 륻 | scan · ㅡ · ㄷ additive | `륻 x` | — | [n≥1] α → [n] α, α : Int Text Duration; [n≥1] α → [n] α !err, α : Float | Table |
| 를 | scan · ㅡ · ㄹ multiplicative | `를 x` | — | [n≥1] α → [n] α, α : Int; [n≥1] α → [n] α !err, α : Float | Table |
| 름 | scan · ㅡ · ㅁ cardinality | `름 x` | — | [n≥1] α → [n] Int, any α | Table |
| 릉 | scan · ㅡ · ㅇ balanced | `릉 x` | — | [n≥1] α → [n] Float, α : Int; [n≥1] α → [n] α !err, α : Float; [n≥1] α → [n] α, α : Date Duration | Table |
| 라 | scan · ㅏ · bare | `F라 x` | — | F decides; with +: [n≥1] α → [n] α, α : Int Text Duration; [n≥1] α → [n] α !err, α : Float | F decides; with +: Table |
| 락 | scan · ㅏ · ㄱ greater | `락 x` | — | [n≥1] α → [n] α, any α | Table |
| 란 | scan · ㅏ · ㄴ lesser | `란 x` | — | [n≥1] α → [n] α, any α | Table |
| 랃 | scan · ㅏ · ㄷ additive | `랃 x` | — | [n≥1] α → [n] α, α : Int Text Duration; [n≥1] α → [n] α !err, α : Float | Table |
| 랄 | scan · ㅏ · ㄹ multiplicative | `랄 x` | — | [n≥1] α → [n] α, α : Int; [n≥1] α → [n] α !err, α : Float | Table |
| 람 | scan · ㅏ · ㅁ cardinality | `람 x` | — | [n≥1] α → [n] Int, any α | Table |
| 랑 | scan · ㅏ · ㅇ balanced | `랑 x` | — | [n≥1] α → [n] Float, α : Int; [n≥1] α → [n] α !err, α : Float; [n≥1] α → [n] α, α : Date Duration | Table |
| 러 | scan · ㅓ · bare | `F러 x` | — | F decides; with +: [n≥1] α → [n] α, α : Int Text Duration; [n≥1] α → [n] α !err, α : Float | F decides; with +: Table |
| 럭 | scan · ㅓ · ㄱ greater | `럭 x` | — | [n≥1] α → [n] α, any α | Table |
| 런 | scan · ㅓ · ㄴ lesser | `런 x` | — | [n≥1] α → [n] α, any α | Table |
| 럳 | scan · ㅓ · ㄷ additive | `럳 x` | — | [n≥1] α → [n] α, α : Int Text Duration; [n≥1] α → [n] α !err, α : Float | Table |
| 럴 | scan · ㅓ · ㄹ multiplicative | `럴 x` | — | [n≥1] α → [n] α, α : Int; [n≥1] α → [n] α !err, α : Float | Table |
| 럼 | scan · ㅓ · ㅁ cardinality | `럼 x` | — | [n≥1] α → [n] Int, any α | Table |
| 렁 | scan · ㅓ · ㅇ balanced | `렁 x` | — | [n≥1] α → [n] Float, α : Int; [n≥1] α → [n] α !err, α : Float; [n≥1] α → [n] α, α : Date Duration | Table |
| 래 | scan · ㅐ · bare | `F래 x y` | — | F decides; with +: [1] κ, [n≥1] α → [n] α !err, α : Int Float Text Duration | F decides; with +: Table !err |
| 랙 | scan · ㅐ · ㄱ greater | `랙 x y` | — | [1] κ, [n≥1] α → [n] α !err, any α | Table !err |
| 랜 | scan · ㅐ · ㄴ lesser | `랜 x y` | — | [1] κ, [n≥1] α → [n] α !err, any α | Table !err |
| 랟 | scan · ㅐ · ㄷ additive | `랟 x y` | — | [1] κ, [n≥1] α → [n] α !err, α : Int Float Text Duration | Table !err |
| 랠 | scan · ㅐ · ㄹ multiplicative | `랠 x y` | — | [1] κ, [n≥1] α → [n] α !err, α : Int Float | Table !err |
| 램 | scan · ㅐ · ㅁ cardinality | `램 x y` | — | [1] κ, [n≥1] α → [n] Int !err, any α | Table !err |
| 랭 | scan · ㅐ · ㅇ balanced | `랭 x y` | — | [1] κ, [n≥1] α → [n] Float !err, α : Int; [1] κ, [n≥1] α → [n] α !err, α : Float Date Duration | Table !err |
| 레 | scan · ㅔ · bare | `F레 x` | — | F decides; with +: Groups of [n≥1] α → [n] α, α : Int Text Duration; Groups of [n≥1] α → [n] α !err, α : Float | F decides; with +: Table |
| 렉 | scan · ㅔ · ㄱ greater | `렉 x` | — | Groups of [n≥1] α → [n] α, any α | Table |
| 렌 | scan · ㅔ · ㄴ lesser | `렌 x` | — | Groups of [n≥1] α → [n] α, any α | Table |
| 렏 | scan · ㅔ · ㄷ additive | `렏 x` | — | Groups of [n≥1] α → [n] α, α : Int Text Duration; Groups of [n≥1] α → [n] α !err, α : Float | Table |
| 렐 | scan · ㅔ · ㄹ multiplicative | `렐 x` | — | Groups of [n≥1] α → [n] α, α : Int; Groups of [n≥1] α → [n] α !err, α : Float | Table |
| 렘 | scan · ㅔ · ㅁ cardinality | `렘 x` | — | Groups of [n≥1] α → [n] Int, any α | Table |
| 렝 | scan · ㅔ · ㅇ balanced | `렝 x` | — | Groups of [n≥1] α → [n] Float, α : Int; Groups of [n≥1] α → [n] α !err, α : Float; Groups of [n≥1] α → [n] α, α : Date Duration | Table |
| 믁 | shape · ㅡ · ㄱ greater | `믁 p x` | an Int ≥ 0 | [n≥1] α → [1] Absent α !err, any α | ✗ |
| 믄 | shape · ㅡ · ㄴ lesser | `믄 p x` | an Int ≥ 0 | [n≥1] α → [1] α !err, any α | ✗ |
| 믇 | shape · ㅡ · ㄷ additive | `믇 x` | — | [n≥1] α → [1] α, any α | ✗ |
| 믐 | shape · ㅡ · ㅁ cardinality | `믐 p x` | an Int ≥ 0 | [n≥1] α → [1] α, any α | ✗ |
| 믓 | shape · ㅡ · ㅅ flip | `믓 x` | — | [n≥1] α → [n] α, any α | ✗ |
| 믕 | shape · ㅡ · ㅇ balanced | `믕 p x` | an Int ≥ 0, or Ints | [n≥1] α → [#p] α !err, any α | ✗ |
| 막 | shape · ㅏ · ㄱ greater | `막 p x` | an Int ≥ 0 | [n≥1] α → [n] Absent α !err, any α | ✗ |
| 만 | shape · ㅏ · ㄴ lesser | `만 p x` | an Int ≥ 0 | [n≥1] α → [n] α !err, any α | Table !err |
| 맏 | shape · ㅏ · ㄷ additive | `맏 x` | — | [n≥2] α → [n-1] α, any α | ✗ |
| 맘 | shape · ㅏ · ㅁ cardinality | `맘 p x` | an Int ≥ 0 | [n≥1] α → [n] α, any α | ✗ |
| 맛 | shape · ㅏ · ㅅ flip | `맛 x` | — | [n≥2] α → [n] α, any α | ✗ |
| 망 | shape · ㅏ · ㅇ balanced | `망 p x` | an Int ≥ 0, or Ints | [n≥1] α → [n−1+#p] α !err, any α | ✗ |
| 먹 | shape · ㅓ · ㄱ greater | `먹 p x` | an Int ≥ 0 | [n≥1] α → [n] Absent α !err, any α | Table !err |
| 먼 | shape · ㅓ · ㄴ lesser | `먼 p x` | an Int ≥ 0 | [n≥1] α → [n] α !err, any α | Table !err |
| 먿 | shape · ㅓ · ㄷ additive | `먿 x` | — | [n≥2] α → [n-1] α, any α | ✗ |
| 멈 | shape · ㅓ · ㅁ cardinality | `멈 p x` | an Int ≥ 0 | [n≥1] α → [n] α, any α | Table !err |
| 멋 | shape · ㅓ · ㅅ flip | `멋 x` | — | [n≥2] α → [n] α, any α | ✗ |
| 멍 | shape · ㅓ · ㅇ balanced | `멍 p x` | an Int ≥ 0, or Ints | [n≥1] α → [n−1+#p] α !err, any α | ✗ |
| 매 | shape · ㅐ · bare | `F매 p x` | three names | ✗ | F decides; with +: Table !err |
| 맴 | shape · ㅐ · ㅁ cardinality | `맴 p x` | three names | ✗ | Table !err |
| 맷 | shape · ㅐ · ㅅ flip | `맷 p x` | Syms | [n] α → Table, any α | Table !err |
| 박 | lift · ㅏ · ㄱ greater | `F박 x y` | — | F decides; with +: [n] α, [m] α → [max(n, m)] Absent α, α : Int Duration; [n] α, [m] α → [max(n, m)] Absent α !err, α : Float | ✗ |
| 반 | lift · ㅏ · ㄴ lesser | `F반 x y` | — | F decides; with +: [n] α, [m] α → [max(n, m)] α, α : Int Duration; [n] α, [m] α → [max(n, m)] α !err, α : Float | ✗ |
| 받 | lift · ㅏ · ㄷ additive | `F받 x y` | — | F decides; with +: [n] α, [m] α → [max(n, m)] α !err, α : Int Float Duration | ✗ |
| 밤 | lift · ㅏ · ㅁ cardinality | `F밤 x y` | — | F decides; with +: [n] α, [m] α → [max(n, m)] α !err, α : Int Float Duration | ✗ |
| 방 | lift · ㅏ · ㅇ balanced | `F방 x y` | — | F decides; with +: [n] α, [m] α → [max(n, m)] Float !err, α : Int Float | ✗ |
| 벅 | lift · ㅓ · ㄱ greater | `F벅 x y` | — | F decides; with +: [n] α, [m] α → [max(n, m)] Absent α, α : Int Duration; [n] α, [m] α → [max(n, m)] Absent α !err, α : Float | ✗ |
| 번 | lift · ㅓ · ㄴ lesser | `F번 x y` | — | F decides; with +: [n] α, [m] α → [max(n, m)] α, α : Int Duration; [n] α, [m] α → [max(n, m)] α !err, α : Float | ✗ |
| 벋 | lift · ㅓ · ㄷ additive | `F벋 x y` | — | F decides; with +: [n] α, [m] α → [max(n, m)] α !err, α : Int Float Duration | ✗ |
| 범 | lift · ㅓ · ㅁ cardinality | `F범 x y` | — | F decides; with +: [n] α, [m] α → [max(n, m)] α !err, α : Int Float Duration | ✗ |
| 벙 | lift · ㅓ · ㅇ balanced | `F벙 x y` | — | F decides; with +: [n] α, [m] α → [max(n, m)] Float !err, α : Int Float | ✗ |
| 백 | lift · ㅐ · ㄱ greater | `F백 x y` | — | ✗ | F decides; with +: Table |
| 밴 | lift · ㅐ · ㄴ lesser | `F밴 x y` | — | ✗ | F decides; with +: Table |
| 뱀 | lift · ㅐ · ㅁ cardinality | `F뱀 x y` | — | ✗ | F decides; with +: Table !err |
| 싲 | order · ㅣ · ㅈ index | `싲 p x` | [α], ascending | [n] α → [n] Int !err, any α | ✗ |
| 스 | order · ㅡ · bare | `F스 x` | — | F decides; with <: [n≥1] α → [n] α, any α | F decides; with <: Table |
| 슥 | order · ㅡ · ㄱ greater | `슥 x` | — | [n≥1] α → [n] α, any α | Table |
| 슨 | order · ㅡ · ㄴ lesser | `슨 x` | — | [n≥1] α → [n] α, any α | Table |
| 슷 | order · ㅡ · ㅅ flip | `슷 x` | — | [n≥1] α → [n] α, any α | Table |
| 슺 | order · ㅡ · ㅈ index | `슺 x` | — | [n≥1] α → [n] Int, any α | Table |
| 사 | order · ㅏ · bare | `F사 x` | — | F decides; with <: [n≥1] α → [n] α, any α | F decides; with <: Table |
| 삭 | order · ㅏ · ㄱ greater | `삭 x` | — | [n≥1] α → [n] α, any α | Table |
| 산 | order · ㅏ · ㄴ lesser | `산 x` | — | [n≥1] α → [n] α, any α | Table |
| 삿 | order · ㅏ · ㅅ flip | `삿 x` | — | [n≥1] α → [n] α, any α | Table |
| 샂 | order · ㅏ · ㅈ index | `샂 x` | — | [n≥1] α → [n] Int, any α | Table |
| 서 | order · ㅓ · bare | `F서 x` | — | F decides; with <: [n≥1] α → [n] α, any α | F decides; with <: Table |
| 석 | order · ㅓ · ㄱ greater | `석 x` | — | [n≥1] α → [n] α, any α | Table |
| 선 | order · ㅓ · ㄴ lesser | `선 x` | — | [n≥1] α → [n] α, any α | Table |
| 섯 | order · ㅓ · ㅅ flip | `섯 x` | — | [n≥1] α → [n] α, any α | Table |
| 섲 | order · ㅓ · ㅈ index | `섲 x` | — | [n≥1] α → [n] Int, any α | Table |
| 새 | order · ㅐ · bare | `F새 x y` | — | F decides; with <: [1] κ, [n≥1] α → [n] α !err, any α | Table !err |
| 색 | order · ㅐ · ㄱ greater | `색 x y` | — | [1] κ, [n≥1] α → [n] α !err, any α | Table !err |
| 샌 | order · ㅐ · ㄴ lesser | `샌 x y` | — | [1] κ, [n≥1] α → [n] α !err, any α | Table !err |
| 섹 | order · ㅔ · ㄱ greater | `섹 x` | — | Groups of [n≥1] α → [n] α, any α | ✗ |
| 센 | order · ㅔ · ㄴ lesser | `센 x` | — | Groups of [n≥1] α → [n] α, any α | ✗ |
| 음 | ref · ㅡ · ㅁ cardinality | `음 p x` | an Int, or Ints, or absent | [n≥1] α → [rank p] Absent α, any α | [0] Absent Int |
| 암 | ref · ㅏ · ㅁ cardinality | `암 p x` | an Int, or Ints, or absent | [n≥1] α → [n−1+rank p] Absent α, any α | [1] Int !err |
| 엄 | ref · ㅓ · ㅁ cardinality | `엄 p x` | an Int, or Ints, or absent | [n≥1] α → [n−1+rank p] Absent α, any α | Record !err |
| 앰 | ref · ㅐ · ㅁ cardinality | `앰 p x y` | κ or [κ], or absent | [1] κ, [n≥1] α → [n−1+rank p] Absent α !err, any α | Record !err |
| 엠 | ref · ㅔ · ㅁ cardinality | `엠 p x` | an Int, or Ints, or absent | Groups of [n≥1] α → Table, any α | Table |
| 직 | combine · ㅣ · ㄱ greater | `직 x y` | — | ✗ | Table |
| 진 | combine · ㅣ · ㄴ lesser | `진 x y` | — | ✗ | Table |
| 짐 | combine · ㅣ · ㅁ cardinality | `짐 x y` | — | ✗ | Table !err |
| 징 | combine · ㅣ · ㅇ balanced | `징 x y` | — | ✗ | Table |
| 즌 | combine · ㅡ · ㄴ lesser | `즌 x y` | — | [n≥1] α, [n≥1] α → [n] α !err, any α | Table !err |
| 즏 | combine · ㅡ · ㄷ additive | `즏 x y` | — | [n≥1] α, [n≥1] α → [n] α !err, any α | Table !err |
| 즘 | combine · ㅡ · ㅁ cardinality | `즘 x y` | — | [n≥1] α, [n≥1] α → [n] α !err, any α | Table !err |
| 즛 | combine · ㅡ · ㅅ flip | `즛 x y` | — | [n≥1] α, [n≥1] α → [n] α !err, any α | Table !err |
| 증 | combine · ㅡ · ㅇ balanced | `증 x y` | — | ✗ | Table |
| 좀 | combine · ㅗ · ㅁ cardinality | `좀 x y` | — | ✗ | Table |
| 재 | combine · ㅐ · bare | `F재 x y` | — | ✗ | F decides |
| 잭 | combine · ㅐ · ㄱ greater | `잭 p x y` | a Sym | ✗ | Table !err |
| 잰 | combine · ㅐ · ㄴ lesser | `잰 p x y` | a Sym | ✗ | Table !err |
| 잼 | combine · ㅐ · ㅁ cardinality | `잼 p x y` | a Sym | ✗ | Table !err |
| 잿 | combine · ㅐ · ㅅ flip | `잿 p x y` | a Sym | ✗ | Table !err |
| 쟁 | combine · ㅐ · ㅇ balanced | `쟁 p x y` | a Sym | ✗ | Table !err |
| 쟂 | combine · ㅐ · ㅈ index | `쟂 p x y` | a Sym | ✗ | Table !err |
| 칮 | group · ㅣ · ㅈ index | `칮 x` | — | [1] α → Partition α, any α | ✗ |
| 첟 | group · ㅓ · ㄷ additive | `첟 p x` | a number | [1] α → Partition Int, α : Int; [1] α → Partition Int !err, α : Float | ✗ |
| 첨 | group · ㅓ · ㅁ cardinality | `첨 p x` | an Int ≥ 1 | [n≥1] α → Partition Int, any α | Partition Int |
| 첫 | group · ㅓ · ㅅ flip | `첫 x` | — | [1] α → Partition Int, any α | ✗ |
| 청 | group · ㅓ · ㅇ balanced | `청 p x` | an Int ≥ 1 | [1] α → Partition Int, α : Int Float | ✗ |
| 첮 | group · ㅓ · ㅈ index | `첮 p x` | Ints, or Syms | [n≥1] α → Partition (p's type) !err, any α | Partition (p's type) !err |
| 트 | generate · ㅡ · bare | `F트 p` | an Int ≥ 0, or Ints | F decides | — |
| 특 | generate · ㅡ · ㄱ greater | `특 p` | an Int ≥ 0, or Ints | [#p] Int, one axis per dimension p names | — |
| 튼 | generate · ㅡ · ㄴ lesser | `튼 p` | an Int ≥ 0, or Ints | [#p] Int, one axis per dimension p names | — |
| 튿 | generate · ㅡ · ㄷ additive | `튿 p` | an Int ≥ 0, or Ints | [#p] Int, one axis per dimension p names | — |
| 틀 | generate · ㅡ · ㄹ multiplicative | `틀 p` | Ints | [1] Int | — |
| 틈 | generate · ㅡ · ㅁ cardinality | `틈 p` | an Int ≥ 0 | [2] Int | — |
| 탇 | generate · ㅏ · ㄷ additive | `탇 p` | an Int ≥ 0, or Ints | [#p] Int, one axis per dimension p names | — |
| 턷 | generate · ㅓ · ㄷ additive | `턷 p` | an Int ≥ 0, or Ints | [#p] Int, one axis per dimension p names | — |
| 하 | local · ㅏ · bare | `F하 p x` | an Int ≥ 1 | F decides; with +: [n≥1] α → [n] Absent α, α : Int Text Duration; [n≥1] α → [n] Absent α !err, α : Float | F decides; with +: Table |
| 학 | local · ㅏ · ㄱ greater | `학 p x` | an Int ≥ 1 | [n≥1] α → [n] Absent α, any α | Table |
| 한 | local · ㅏ · ㄴ lesser | `한 p x` | an Int ≥ 1 | [n≥1] α → [n] Absent α, any α | Table |
| 핟 | local · ㅏ · ㄷ additive | `핟 p x` | an Int ≥ 1 | [n≥1] α → [n] Absent α, α : Int Text Duration; [n≥1] α → [n] Absent α !err, α : Float | Table |
| 할 | local · ㅏ · ㄹ multiplicative | `할 p x` | an Int ≥ 1 | [n≥1] α → [n] Absent α, α : Int; [n≥1] α → [n] Absent α !err, α : Float | Table |
| 함 | local · ㅏ · ㅁ cardinality | `함 p x` | an Int ≥ 1 | [n≥1] α → [n] Absent Int, any α | Table |
| 항 | local · ㅏ · ㅇ balanced | `항 p x` | an Int ≥ 1 | [n≥1] α → [n] Absent Float, α : Int; [n≥1] α → [n] Absent α !err, α : Float; [n≥1] α → [n] Absent α, α : Date Duration | Table |
| 허 | local · ㅓ · bare | `F허 p x` | an Int ≥ 1 | F decides; with +: [n≥1] α → [n] Absent α, α : Int Text Duration; [n≥1] α → [n] Absent α !err, α : Float | F decides; with +: Table |
| 헉 | local · ㅓ · ㄱ greater | `헉 p x` | an Int ≥ 1 | [n≥1] α → [n] Absent α, any α | Table |
| 헌 | local · ㅓ · ㄴ lesser | `헌 p x` | an Int ≥ 1 | [n≥1] α → [n] Absent α, any α | Table |
| 헏 | local · ㅓ · ㄷ additive | `헏 p x` | an Int ≥ 1 | [n≥1] α → [n] Absent α, α : Int Text Duration; [n≥1] α → [n] Absent α !err, α : Float | Table |
| 헐 | local · ㅓ · ㄹ multiplicative | `헐 p x` | an Int ≥ 1 | [n≥1] α → [n] Absent α, α : Int; [n≥1] α → [n] Absent α !err, α : Float | Table |
| 험 | local · ㅓ · ㅁ cardinality | `험 p x` | an Int ≥ 1 | [n≥1] α → [n] Absent Int, any α | Table |
| 헝 | local · ㅓ · ㅇ balanced | `헝 p x` | an Int ≥ 1 | [n≥1] α → [n] Absent Float, α : Int; [n≥1] α → [n] Absent α !err, α : Float; [n≥1] α → [n] Absent α, α : Date Duration | Table |
| 해 | local · ㅐ · bare | `F해 p x y` | an Int ≥ 1 | F decides; with +: [1] κ, [n≥1] α → [n] Absent α !err, α : Int Float Text Duration | F decides; with +: Table !err |
| 핵 | local · ㅐ · ㄱ greater | `핵 p x y` | an Int ≥ 1 | [1] κ, [n≥1] α → [n] Absent α !err, any α | Table !err |
| 핸 | local · ㅐ · ㄴ lesser | `핸 p x y` | an Int ≥ 1 | [1] κ, [n≥1] α → [n] Absent α !err, any α | Table !err |
| 핻 | local · ㅐ · ㄷ additive | `핻 p x y` | an Int ≥ 1 | [1] κ, [n≥1] α → [n] Absent α !err, α : Int Float Text Duration | Table !err |
| 핼 | local · ㅐ · ㄹ multiplicative | `핼 p x y` | an Int ≥ 1 | [1] κ, [n≥1] α → [n] Absent α !err, α : Int Float | Table !err |
| 햄 | local · ㅐ · ㅁ cardinality | `햄 p x y` | an Int ≥ 1 | [1] κ, [n≥1] α → [n] Absent Int !err, any α | Table !err |
| 행 | local · ㅐ · ㅇ balanced | `행 p x y` | an Int ≥ 1 | [1] κ, [n≥1] α → [n] Absent Float !err, α : Int; [1] κ, [n≥1] α → [n] Absent α !err, α : Float Date Duration | Table !err |
| 헤 | local · ㅔ · bare | `F헤 p x` | an Int ≥ 1 | F decides; with +: Groups of [n≥1] α → [n] Absent α, α : Int Text Duration; Groups of [n≥1] α → [n] Absent α !err, α : Float | F decides; with +: Table |
| 헥 | local · ㅔ · ㄱ greater | `헥 p x` | an Int ≥ 1 | Groups of [n≥1] α → [n] Absent α, any α | Table |
| 헨 | local · ㅔ · ㄴ lesser | `헨 p x` | an Int ≥ 1 | Groups of [n≥1] α → [n] Absent α, any α | Table |
| 헫 | local · ㅔ · ㄷ additive | `헫 p x` | an Int ≥ 1 | Groups of [n≥1] α → [n] Absent α, α : Int Text Duration; Groups of [n≥1] α → [n] Absent α !err, α : Float | Table |
| 헬 | local · ㅔ · ㄹ multiplicative | `헬 p x` | an Int ≥ 1 | Groups of [n≥1] α → [n] Absent α, α : Int; Groups of [n≥1] α → [n] Absent α !err, α : Float | Table |
| 헴 | local · ㅔ · ㅁ cardinality | `헴 p x` | an Int ≥ 1 | Groups of [n≥1] α → [n] Absent Int, any α | Table |
| 헹 | local · ㅔ · ㅇ balanced | `헹 p x` | an Int ≥ 1 | Groups of [n≥1] α → [n] Absent Float, α : Int; Groups of [n≥1] α → [n] Absent α !err, α : Float; Groups of [n≥1] α → [n] Absent α, α : Date Duration | Table |

## 19. Open Questions

Open questions, deferred design sessions and the log of contradictions found in this spec moved on 2026-12-10 to [[doc:01a263f8112b79019186d406c48b697b]], in the Garo binder.
