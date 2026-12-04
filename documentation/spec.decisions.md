# Garo Spec Design Decisions

This document records the design alternatives we considered and why we chose or rejected
each one. It's a companion to `spec.md` — the spec says *what*, this says *why not the
other things*.

---

## D1: What do the three syllable slots encode?

**The question**: Given Hangul's three-slot structure (initial + vowel + final), what
computational concepts map to each slot?

### Chosen: Family × Flow × Hierarchical Quality Direction

- Initial consonant → **operation family** (reduce, scan, map, sort, combine, shape...)
- Vowel → **structural traversal** (trailing axis, leading axis, elementwise, grouped,
  keyed...) — in particle mode, encodes **axis fate** instead
- Final consonant → **quality direction** — a conceptual direction (toward-greater,
  toward-lesser, additive, cardinal, balanced) whose specific behavior is determined by
  the family context
- Bare form (no final) → takes an explicit function argument

The final is hierarchical: ㄱ always means "toward greater," but what that means depends
on the initial. For reduce, toward-greater = max. For sort, toward-greater = descending.
For shape, toward-greater = pad to larger. The conceptual thread makes it learnable
without memorizing a per-cell lookup table.

Not every family × quality combination is valid. Some combinations are strained or
nonsensical. The legality matrix (§3.2) defines which cells are admitted.

Function composition happens outside the syllable via ASCII operators (e.g., `f.g`) and
trains `(F G H)`, not via syllable finals.

**Why**: This model was reached iteratively. We started with a two-regime model (quality
finals for aggregation, combinator finals for transformation), then discovered that:
1. Combinators work better as standalone operators than as syllable finals
2. Quality directions DO have natural meanings for most families (sort: ascending/descending,
   combine: conflict resolution, shape: size-mismatch handling, filter: top-N/bottom-N)
3. The conceptual direction (not the specific behavior) is what the jamo encodes — the
   family provides the interpretation context

### Rejected: Two-regime model (quality + combinator finals)

**What it was**: Quality finals (ㄱㄴㄷㅁㅇ) for aggregation families, combinator finals
(ㅂㅅㅈㅎ) for transformation families.

**Why rejected**: Combinators as finals had input friction (standalone jamos are hard to
type on Korean keyboards), produced awkward syntax for arguments (`깁(g,f)`), and were
redundant with trains and ASCII composition operators. Quality directions turned out to
have natural meanings across more families than initially expected (sort, combine, shape,
filter). The hierarchical model is simpler — one kind of final, adapted by context.

### Rejected: Flat universal mode (same meaning for all families)

**What it was**: ㄷ(final) means "sum" for every family. No family-dependent interpretation.

**Why rejected**: "Sum" for map is nonsensical. "Sum" for sort is meaningless. The flat
model produces too many invalid cells and requires strained reinterpretations. The
hierarchical model accepts that specific behavior is family-dependent while keeping the
conceptual direction universal.

### Rejected: Narrow scope (syllables only for aggregation)

**What it was**: Only use syllable operators for reduce, scan, and grouped aggregation.
Use Korean verb phrases for map, filter, sort, join, reshape.

**Why rejected**: Defeats the purpose of the language. The syllable layer's density is the
core innovation — restricting it to aggregation alone makes Garo just "a Korean notation
for GROUP BY."

---

## D2: Final consonant assignment — ㄱ/ㄴ as symmetric extremal pair

**The question**: Which final consonants map to which qualities?

### Chosen: ㄱ=max, ㄴ=min (symmetric pair), ㄷ=sum

**Why**: ㄱ and ㄴ are the first two consonants in the Korean consonant order, making them a
natural symmetric pair for max/min (extremal high/low). ㄷ (the third consonant) gets sum,
the most common aggregation.

| Final | Quality |
|---|---|
| ㄱ | max (extremal-high) |
| ㄴ | min (extremal-low) |
| ㄷ | sum (additive) |
| ㅁ | count (cardinal) |
| ㅇ | mean (normalized) |

### Rejected: ㄱ=max, ㄴ=sum, ㄷ=min (original sketch)

**Why rejected**: No mnemonic relationship between ㄱ/ㄴ. Having the first two consonants
be max and sum (unrelated operations) wastes the opportunity for a symmetric pair. ㄷ=min
was arbitrary.

---

## D3: Where do combinators live — ASCII operators, not syllable finals or syllable initials

**The question**: BQN's compositional power comes from combinators (∘, ⊸, ⟜, trains). Where
should these appear in Garo?

### Chosen: Three ASCII symbols + trains, outside the syllable system

| Symbol | Combinator | Definition |
|---|---|---|
| `.` | compose (B) | `f.g x = f(g(x))` |
| `~` | self/flip (W/C) | monadic: `f~ x = f(x,x)`, dyadic: `x f~ y = y f x` |
| `@` | over (Ψ) | `f @ g x y = f(g(x), g(y))` |
| `(F G H)` | fork (S/Φ) | `(F G H) x = (F x) G (H x)` — train |
| `(G H)` | atop | `(G H) x = G(H x)` — 2-train |

Pipelines (`data를 g하고 f한다`) handle sequential composition at the sentence layer.
Constant (K) uses blocks: `{v}`.

**Why ASCII**: Combinators are plumbing between operations — they wire functions together.
Korean syllables are operations — they compute on data. ASCII symbols create a visual
layer separation: the reader can instantly tell which parts of an expression are computing
(Hangul) and which are wiring (ASCII). This separation aids readability.

**Why not Korean syllables (ㅋ-initial)**: We considered using ㅋ (aspirated ㄱ/map) as a
combinator initial, with vowels distinguishing compose/flip/self/over/constant. This was
rejected because combinators are a flat list of ~5 items, but the syllable lattice (initial
× vowel × final) is designed for concepts with three independent dimensions of variation.
Operations like reduce genuinely vary along three axes — combinators don't. Using an 81-cell
lattice for 5 items is a structural mismatch. See `rubber-ducking.md` for the full reasoning.

**Why these three symbols**:
- `.` — Haskell's compose operator, widely recognized in FP.
  Disambiguated from field access (orders.amount) via lexical classification: function.function
  = compose, value.identifier = field access.
- `~` — BQN's swap/self modifier (˜). Postfix placement. Arity-determined: monadic = self
  (duplicate arg), dyadic = flip (swap args). Two common idioms: `×~` = square, `+~` = double.
- `@` — less established, but visually distinct from `.` and `~`. Reads as "f at g" = "f
  applied at the g-transformed level."

**Why not more combinators**: B, C, K, W form a complete combinator basis — any combinator
from the full table (B₁, B₃, D, D₂, E, Φ₁, etc.) decomposes into these primitives. The
higher-arity combinators (dove, eagle, etc.) are compositions of the basics and essentially
never appear in data work. Trains already cover fork (S/Φ). Three ASCII symbols + trains +
blocks cover everything practical.

**Why combinator finals were rejected**: Combinator finals were tried and rejected for
several reasons:
1. **Input friction**: Standalone jamos (ㅂ, ㅅ) are hard to type on Korean 2-set keyboards.
   The IME automatically composes jamos into syllables, fighting standalone use.
2. **Awkward argument syntax**: Combinator finals required tuple arguments like `깁(g,f)`,
   which looks like a different language entirely.
3. **Redundancy with trains**: Φ (fork) as a final is exactly what trains already do.
   B (compose) is what `f.g` does. There's no need for two mechanisms.
4. **Quality finals turned out to work**: Once we recognized that quality directions are
   hierarchical (D1), most transformation families got useful finals anyway (sort:
   ascending/descending, combine: conflict resolution, shape: size handling, filter: top-N).
   The combinator finals were solving a problem that no longer existed.

### Rejected: Combinator finals in syllable (ㅂ=compose, ㅅ=flip, ㅈ=sub, ㅎ=fork)

**Why rejected**: See reasons above. The two-regime model (quality for aggregation,
combinator for transformation) was more complex and less useful than the hierarchical
quality model with external composition.

### Rejected: Standalone floating jamos as combinators (ㅂ between functions)

**Why rejected**: Elegant in theory (`fㅂg` for compose), but Korean input methods fight
standalone jamo output. Every combinator use would require fighting the IME. ASCII
operators avoid this entirely.

### Rejected: ㅋ-initial syllables as combinator family

**What it was**: Use ㅋ (aspirated ㄱ/map) as a combinator initial consonant. ㄱ maps
functions over data; ㅋ maps functions over functions. Vowels encode which combinator:
카=compose, 커=flip, 키=self, 코=over, 크=constant.

**Why rejected**: Structural mismatch. The syllable lattice (initial × vowel × final)
encodes concepts with three independent dimensions of variation. Combinators are a flat
list of ~5 items — they don't vary along multiple axes. Using ㅋ would create an 81-cell
lattice (9 vowels × 9 finals) with 6% utilization. The unused 94% can never be filled
because there aren't more useful combinators, and the ㅋ-initial claim prevents
repurposing.

Additionally, vowel meanings (ㅏ=trailing, ㅓ=leading, ㅗ=outer) don't carry over to
combinators — the assignments (ㅏ=compose, ㅓ=flip) would be arbitrary, breaking the
predictability that makes the vowel system work for operation families.

### Rejected: BQN's Unicode combinators (∘, ○, ˜, ⊸, ⟜)

**What it was**: Import BQN's combinator symbols directly.

**Why rejected**: Adds a third script (Korean + ASCII math + BQN Unicode). Korean input
already requires an IME; adding BQN symbols means switching input methods mid-expression.
The marginal benefit over ASCII (more precise — over vs atop distinction) doesn't justify
the typing workflow cost. ASCII `.` `~` `@` cover the same ground with familiar symbols.

### Rejected: bind combinators specifically (⊸/⟜) — the fuller comparison (2026-07-23)

The bind pair deserves its own analysis beyond the input-mode argument, because binds
solve a problem every dataflow language must solve: dyadic function + one known
argument → monadic function ("subtract 1", "clamp below 0", "join with customers").
BQN encodes *which side* gets pre-filled in symbol shape: `2⊸×` = 2×x (left),
`-⟜1` = x−1 (right). The result is a first-class function value.

Garo solves the same problem twice, at two altitudes:

1. **Quality finals are a curated bind menu.** Read the map-family finals through BQN
   eyes: 긱 0 ≈ `⌈⟜0`, 길 2 ≈ `×⟜2`, 긷 b ≈ `+⟜b`, 닉 100 ≈ filter by `>⟜100`. The
   final slot IS a bind combinator, restricted to the eight quality directions — with
   the side-selection problem *deleted*, because each final's semantics fixes which
   slot the parameter fills. One glyph, no mirror-image symbols to memorize.
2. **Particles bind at stage boundaries.** Open-ended cases: `weights와 ×하고` builds
   the stage ×(_, weights) — the role is *named*, not encoded in symbol shape. And
   particles scale past arity 2, where ⊸/⟜ saturate: `A를 B와 key로 재한다` fills
   three labeled slots flat; the bind-combinator equivalent is nested modifier soup.
3. Blocks catch the tail: `{f 5 x}` partially applies an arbitrary function at
   expression level.

**The thesis argument**: ⊸/⟜ encode argument position in symbol shape — famously the
hardest part of BQN for learners (mirror-image glyphs carrying left/right semantics =
positional convention at its most compressed). The language's founding bet (§1.1
layer 2) is that explicit role labels beat positional convention. Adopting binds
would maintain both a named-role system and a positional-symbol system for the same
job.

**The honest cost**: Garo has no terse spelling for open-ended partial application
*as a function value*. BQN passes `5⊸f` anywhere; Garo's options are the finals menu
(if the operation is on it) or a block (`{f 5 x}` — correct, wordier). Particle
binding produces stages, never free-standing functions. Judged acceptable because
data work overwhelmingly uses the menu ops; the reopening signal is block-heavy real
code — if `{f n x}` shows up on every page, revisit.

---

## D4: Quality finals ARE valid on most families (hierarchical model)

**The question**: Can quality finals appear on transformation families like sort, combine,
shape, and filter?

### Chosen: Yes — quality finals are valid wherever the family has a natural interpretation

This reverses our earlier decision. Quality finals encode a conceptual direction (ㄱ=toward
greater, ㄴ=toward lesser, etc.) that adapts to family context. The key insight: the final
is a **partially applied function** whose completeness depends on the family.

For aggregation families (reduce, scan, local), the quality fully specifies the operation
— sum needs no extra argument. For transformation families, the quality is partial — it
needs one more argument:

- Filter: ㄱ=`(> arg)`, ㄴ=`(< arg)`, ㄷ=budget-take, ㅁ=sample-N, ㅇ=within-σ
- Map: ㄱ=`max(x, arg)` (clamp below / ReLU), ㄴ=`min(x, arg)` (clamp above),
  ㄷ=`x+arg` (shift), ㅁ=repeat-N, ㅇ=normalize
- Sort: ㄱ=descending, ㄴ=ascending
- Combine: ㄱ=max-resolve, ㄴ=min-resolve, ㄷ=sum-merge, ㅁ=count-matches
- Shape: ㄱ=pad-to-larger, ㄴ=truncate, ㅁ=strict/error

ALL families now have valid quality finals. Map was initially rejected because we thought
of finals as "aggregation modes," but as "partially applied directional functions," map
finals produce useful element-wise operations: `긱 0` = ReLU (one syllable for the most
common ML activation function).

**Why reversed**: The earlier rejection was based on thinking of quality as "an aggregation
mode" which doesn't apply to map. The partially-applied-function reframing unlocked all
families — the same conceptual direction (ㄱ = toward greater) produces `max` for reduce,
`max(x, arg)` for map, `(> arg)` for filter, and `descending` for sort.

---

## D5: Should the bare form (no final) take a function argument?

**The question**: What does a syllable with no final consonant mean?

### Chosen: Bare form takes an explicit function argument from the sentence layer

**Why**: This makes the bare form equivalent to a BQN modifier — `다f` ≈ `f´` (reduce by f),
`가f` ≈ `f¨` (map by f). It provides a universal escape hatch: any operation can take any
function, not just the predefined quality/combinator options. And it matches Hangul's own
structure, where 종성 is optional — a syllable without a final is phonologically complete,
and an operator without a final is computationally complete (given its argument).

### Rejected: Bare form as "default behavior"

**What it was**: Each family has a default behavior when no final is present — e.g., bare
reduce defaults to sum, bare sort defaults to ascending.

**Why rejected**: "Default" is per-family, which means the user has to memorize what "no
final" means for each family. With the explicit-argument model, bare *always* means "supply
a function" — one rule, universally applied.

---

## D6: Evaluation direction — left-to-right, not right-to-left

**The question**: APL/BQN evaluate right-to-left. Should Garo follow suit, or go
left-to-right?

### Chosen: Two-level system — LTR pipelines (sentence layer) + RTL expressions (expression layer)

**Why**:

The two levels serve different purposes and don't conflict:

**Sentence layer (LTR)**: Korean verb chaining with 하고 (hago, "do, and then...") is
inherently left-to-right: `data를 filter하고 닫한다` = reduce_sum(filter(data)). This
matches data-flow intuition: "take data, filter it, then sum it."

**Expression layer (RTL)**: Within a single expression, right-to-left evaluation (the
APL/BQN rule) lets prefix syllable operators consume everything to their right without
parens:
```
닫 x × x  =  닫 (x × x)    — sum of squares, no parens needed
```
With LTR this would be `(닫 x) × x` — wrong, requiring explicit parens.

These two directions don't conflict because they operate at different syntactic levels.
Pipeline stages are separated by 하고; within each stage, RTL applies. This is the same
pattern as Unix pipes (LTR between stages, each command is its own syntax).

Trains (tacit composition) are preserved via parenthesized groups: `(닫 ÷ 담) x` = average.
Trains are position-based pattern matching, independent of surrounding evaluation direction.

### Rejected: Left-to-right for everything (including expressions)

**What it was**: Both pipelines and infix expressions evaluate left-to-right.

**Why rejected**: LTR infix means prefix syllable operators consume only the immediately
adjacent term: `닫 x × x = (닫 x) × x`. This is wrong for "sum of squares" — you'd need
parens everywhere: `닫 (x × x)`. Since syllable-operator-applied-to-expression is the most
common Garo pattern, LTR infix creates a parens tax on nearly every expression.

### Rejected: Right-to-left for everything (including pipelines)

**What it was**: All evaluation is RTL, including verb chaining.

**Why rejected**: RTL pipelines read backwards from data flow: you'd write the final
operation first and the data source last. This fights Korean's head-final grammar where
data comes first and verbs follow. The LTR pipeline via 하고 is too natural in Korean to
give up.

### Rejected: Pure postfix (Forth/stack-based)

**What it was**: All operations come after their arguments: `A B +`, `x 닫`.
Evaluation is stack-based.

**Why rejected**: While postfix matches Korean SOV word order for simple expressions,
it breaks down for compositional patterns. Fork/average in postfix requires explicit
stack manipulation (`x dup 닫 swap 담 ÷`), which is unreadable. Trains are impossible
without stack combinators (dup, swap, over) that don't exist in Korean grammar.

Postfix also makes expressions hard to read at a glance — you have to mentally simulate
the stack to understand what `A B C × +` does, whereas `A + (B × C)` is visually
structured.

### Rejected: Pure particle-based (everything labeled)

**What it was**: Every argument is labeled with a Korean particle (를, 와, 로, etc.) in
every expression. No positional evaluation.

**Why rejected**: Too verbose for common operations. `A를 B와 +한다` for simple addition
is painful. Dense expert code — the "implementation is the name" idiom power — requires
positional terseness. Particles are valuable as a disambiguation layer for complex
expressions, not as the only evaluation mechanism.

### Rejected: Hybrid with PEMDAS for arithmetic

**What it was**: RTL for Garo operators, but standard PEMDAS precedence for basic
arithmetic (+, -, ×, ÷).

**Why rejected (for now)**: Two precedence systems is complexity. APL proved that
programmers adapt to uniform no-precedence rules and use parens for clarity. A single rule
(RTL, no precedence) is simpler. However, this decision may be revisited — `A × B + C =
A × (B + C)` (instead of PEMDAS `(A × B) + C`) is a genuine surprise for anyone with
math education.

---

## D7: Tacit programming — trains via parenthesized groups

**The question**: How does Garo support point-free / tacit function definition? This is
where the "implementation is the name" idiom power comes from in BQN.

### Chosen: BQN-style trains triggered by parenthesized juxtaposition

```
(F G H) x  =  (F x) G (H x)       — 3-fork
(G H) x    =  G (H x)              — 2-atop
```

Examples:
```
(닫 ÷ 담)           — average (sum ÷ count)
(닥 - 단)           — range (max - min)
```

**Why**: Trains are the most proven mechanism for tacit composition in array languages.
They're simple (two rules: 3-fork and 2-atop), powerful (most statistical operations are
natural forks), and compositionally dense.

Garo's syllable operators make trains even denser than BQN — `(닫÷담)` is 3 characters
vs BQN's `(+´÷≢)` at 4 characters, because the syllable packs the modifier into the
operator.

**Why parenthesized**: Unlike BQN where trains are detected by context (the parser knows
whether something is a function or a value), Garo's mixed syntax (Korean words, operators,
infix arithmetic) makes contextual train detection fragile. Explicit parens make train
boundaries unambiguous. This is a small cost for a large clarity win.

### Rejected: No tacit programming (explicit variables only)

**Why rejected**: Without tacit forms, every composed function needs a variable:
`{(닫 𝕩) ÷ (담 𝕩)}` instead of `(닫÷담)`. The whole point of Garo's syllable density
is that implementations should be short enough to serve as idioms. Requiring explicit
variables for every composition defeats this.

### Rejected: Korean relative clauses as the only tacit mechanism

**What it was**: Use Korean grammar for all point-free definitions. Relative clauses are
already point-free (`[shipped된]` = λx. shipped(x)).

**Why partially adopted, partially rejected**: Relative clauses ARE a tacit mechanism and
Garo uses them for predicate-based filtering at the sentence layer. But they can't express
arithmetic forks like average — you can't write "the sum divided by the count" as a relative
clause in a useful way. Trains fill this gap for function-level composition.

---

## D8: Monadic/dyadic — context-determined, with particle override

**The question**: How does Garo determine whether a function takes one argument or two?

### Chosen: Positional context (like BQN), with Korean particles as explicit override

- **Monadic**: prefix syllable operator with one argument: `닫 x`
- **Dyadic**: infix between two arguments: `A + B`, `x 조+ y`
- **Particle-labeled**: particles specify roles regardless of position:
  `A를 B와 제한다` (A-OBJ B-CONJ combine-do)

**Why**: Context-determined monadic/dyadic is proven in APL/BQN — it doubles the
vocabulary without adding symbols. Korean particles provide what APL/BQN lack: an explicit
escape hatch when context is ambiguous. The particle system means Garo never has to guess
at argument binding — if the positional rules are insufficient, particles make it explicit.

### Rejected: Always explicit arity (separate monadic and dyadic operators)

**Why rejected**: Would require doubling the operator vocabulary or adding arity markers.
The whole point of syllable density is packing meaning into few characters.

---

## D9: Named axes via Korean particles, not a string DSL

**The question**: How does Garo handle multi-dimensional (3D+) tensor operations where
the vowel-based axis shortcuts (ㅏ trailing, ㅓ leading) can't reach middle axes?

### Chosen: Particle-based named axes — Korean grammar as einops

Tensors carry named axes. Korean particles label which axes to operate on:

```
images의 channel를 닫한다        — 를 (OBJ) marks the axis being reduced
images의 height와 width를 닫한다  — 와 (CONJ) conjoins two axes
orders의 amount를 month로 닫한다  — 로 (METHOD) marks the grouping key
```

When a particle names an axis, it overrides the vowel's axis selection. The syllable's
initial (family) and final (quality/combinator) still apply; only the vowel's axis
meaning becomes vestigial.

**Why**: Korean particles already label argument roles — that's their grammatical function.
Axis names are just another kind of argument. This gives Garo einops-like named-axis
tensor algebra using its existing particle system, with no new mechanism needed.

It also degrades gracefully:
- 1D/2D: vowel shortcuts (닫 matrix = trailing axis sum)
- 3D+: particle-named axes (images의 channel를 닫한다 = sum along channel)

Dense mode remains readable because Korean is agglutinative — particles act as delimiters
without needing spaces: `t의channel를w와×하고닫한다`

### Rejected: Numeric axis parameter (NumPy style)

**What it was**: Specify axis by number: `다[1]+ tensor` = reduce axis 1 by +.

**Why rejected as primary mechanism**: Axis numbers are opaque — `axis=1` means nothing
without counting dimensions. Named axes ("channel") carry semantic meaning. However,
numeric axis specification could coexist as a fallback for unnamed tensors.

### Rejected: String DSL (einops style)

**What it was**: A mini-language inside strings: `reduce(t, 'b c h w -> b h w', 'sum')`.

**Why rejected**: Garo's particle system already does what the string DSL does — labels
axis roles. Building a second syntax inside strings would be redundant and lose the
benefits of the particle system (type checking, compositional integration).

### Rejected: New vowels for middle axes

**What it was**: Add vowels for "second axis", "third axis", etc.

**Why rejected**: Doesn't scale. A 5D tensor would need 5 axis vowels. Named axes
scale to any dimensionality.

### Deferred: Named axes in the type system

How axis names are declared, validated, and propagated through operations is a type
system question deferred to §8. The particle syntax for using named axes is specified
here; the type system for defining and tracking them is future work.

---

## D10: Shape transformation type — in the final, not the vowel

**The question**: For shape operations (merge, split, permute, pad, trim), where does the
transformation type get encoded — in the vowel or the final?

### Chosen: Final consonant encodes shape transformation type

Shape finals follow the same hierarchical quality model as all other families:

| Final | Direction | Shape meaning |
|---|---|---|
| ㄱ | toward greater | pad / extend |
| ㄴ | toward lesser | trim / truncate |
| ㄷ | additive | merge / flatten |
| ㅁ | cardinality | tile / repeat |
| ㅇ | balanced | split / unflatten |

Permute uses bare form + particle 에 (LOC) for destination.

**Why**: This keeps the vowel consistent — it always means "which axis" in every family,
in both default and particle mode. The transformation type is the "how to complete" slot,
which is what the final consonant handles everywhere else (reduce: sum/max/min, sort:
ascending/descending, combine: conflict resolution). Shape fits the same pattern:
the final says what kind of transformation, using the same conceptual directions.

This also aligns with the partially-applied-function model: `막 128` (shape+trailing+pad
with size 128) is a partially applied function, just like `긱 0` (map+elem+clamp-below
with value 0). The parameter (size) comes after the syllable, before the data.

### Rejected: Vowel encodes axis fate in particle mode

**What it was**: In particle mode, the vowel shifts meaning from "which axis" to "what
happens to the axis" — ㅡ=merge, ㅏ=move-to-end, ㅐ=split, etc.

**Why rejected**: This gave the vowel a dual meaning (axis selection in default mode, axis
fate in particle mode), which was inconsistent. The final consonant is the natural home for
"how to complete the operation" — that's what it does for every other family. Moving shape
transformation type to the final keeps the vowel single-purpose and the final consistent.

Also: with shape transformation in the final, the argument ordering is consistent with
other partially-applied finals. `막 128 matrix` (pad to 128) follows the same
operator → parameter → data pattern as `긱 0 data` (clamp below 0).

### Rejected: Separate verbs for each shape operation

**What it was**: Use Korean verbs (묶다=merge, 나누다=split, 옮기다=move) instead of
encoding shape type in the syllable at all.

**Why rejected**: Loses syllable-level density. `맏 matrix` (merge trailing axes, one
syllable) is denser than `묶한다` (a Korean verb). And it breaks the pattern — every other
family uses the three-slot syllable system; shape should too.

### Design note: complex multi-axis operations decompose into pipeline stages

```
t의 h와 w를 맏하고 channel를 끝에 마한다
              merge-and           to-end move-does
```

Each stage has one syllable with one shape operation in its final. Complex operations
become readable pipelines rather than overloaded single syllables.

---

## D11: New families — generate (ㅌ) and group (ㅊ) via aspirated consonants

**The question**: The 10 initial families cover most operations, but two are genuinely
missing: creating data from specifications (generate) and partitioning data by key (group).
Which consonants should they use?

### Chosen: ㅌ for generate, ㅊ for group — aspirated forms of their inverse families

- **Generate (ㅌ)** = aspirated ㄷ (reduce). Reduce collapses arrays → generate expands
  specifications into arrays. Inverse relationship.
- **Group (ㅊ)** = aspirated ㅈ (combine). Combine joins datasets → group splits datasets
  into partitions. Inverse relationship.

**Why these consonants**: The aspirated forms are phonologically "heavier" versions of the
base consonants, and in both cases the new family is the semantic inverse of the base.
This makes the mnemonic natural: if you know ㄷ = reduce (collapse), ㅌ = generate (expand)
follows. If you know ㅈ = combine (join), ㅊ = group (split) follows.

**Why these operations**: We audited all common array/data operations against the existing
10 families. Most fit via bare form + function (encode/decode = map with specific functions,
reverse = sort variant, unique = filter variant, etc.). Only generate and group were
genuinely unrepresented:
- Generate: all existing families transform data; none create it from nothing.
- Group: order (ㅅ) with ㅐ vowel partially covers it, but "sort into groups" is not the
  same as "partition into separate collections with per-group aggregation."

### Rejected: Aspiration-as-inverse as a general rule

We considered making ALL aspirated consonants mean "inverse of base family." This was
rejected because:
- ㅋ (aspirated ㄱ/map): "inverse of map" is not a meaningful operation
- ㅍ (aspirated ㅂ/lift): "inverse of broadcast" is not a meaningful operation
- Only 2 of 4 aspirated pairs have clean inverse relationships

Aspiration-as-inverse is a mnemonic that works for ㄷ→ㅌ and ㅈ→ㅊ specifically, not a
general rule. The remaining aspirated (ㅋ, ㅍ) and tense (ㄲ, ㄸ, ㅃ, ㅆ, ㅉ) consonants
are reserved design space.

### Rejected: Encode/decode as a separate family

We initially considered encode/decode (one-hot, embedding, base conversion) as a new
family. On analysis, all encode/decode operations decompose into existing families:
- One-hot encoding = map (ㄱ) with a specific function
- Argmax decoding = reduce (ㄷ) with argmax
- Label encoding = map (ㄱ) with a lookup function
- Embedding lookup = map (ㄱ) with a table lookup

No new family needed — bare form covers all these cases.

---

## D12: Three additional quality finals — ㄹ (multiplicative), ㅈ (index/position), ㅅ (reverse)

**The question**: The original 5 quality finals (ㄱㄴㄷㅁㅇ) leave many common operations
requiring bare form + named functions (grade, reverse, product, scale, enumerate, where).
Are any of the 9 remaining single finals worth assigning?

### Chosen: ㄹ, ㅈ, ㅅ — bringing the total to 8 quality finals

**ㄹ = multiplicative/product** — forms a parallel pair with ㄷ (additive):
- Reduce: product (달). Scan: running product (랄). Map: scale/multiply (길).
- `길 2 data` (multiply by 2) parallels `긷 2 data` (add 2). Clean symmetry.
- Product is the 6th most common aggregation after sum/max/min/count/mean.

**ㅈ = index/position mode** — "return positions, not values":
- Order + ㅈ = grade: return sort indices (샂). Eliminates `사(grade) data`.
- Select + ㅈ = where: return positions where true (닞). Eliminates `어(where) mask`.
- Map + ㅈ = enumerate: pair elements with indices (깆). Common in iteration.
- ㅈ looks like a pointer/indicator — geometric match for "pointing to positions."

**ㅅ = flip (type-polymorphic)** — "the natural opposite":
- ㅅ adapts to what it's applied to: at the value level (negate numbers, NOT booleans,
  conjugate complex), at the structure level (reverse arrays, mirror axes), and at the
  predicate level (complement / keep non-matching).
- Map + ㅅ = flip each value (깃). Filter + ㅅ = complement predicate (닛).
- Scan + ㅅ = flip scan direction (랏). Shape + ㅅ = mirror axis (맛).
- Order + ㅅ = reverse existing arrangement, not sort (삿).
- Reduce + ㅅ = invalid (direction is an axis/vowel concern, not a final).
- The type system (§11) specifies which types support flip.

**Why these three**: They were identified by auditing which bare-form patterns recurred
most across families. Grade/where (ㅈ), product/scale (ㄹ), and reverse/negate (ㅅ) came
up in 4+ families each — frequent enough to earn single-syllable density rather than
always requiring bare form + named function.

### Superseded: ㅂ (boolean/logical) as quality final

Originally deferred as a potential quality final for boolean AND/OR. This is now moot —
ㅂ is used as an initial consonant for the lift/broadcast family (see D13), not as a
quality final. Boolean operations are handled via bare form + function argument.

### Design note: remaining finals

After this assignment, 6 single finals remain unassigned: ㅂ, ㅊ, ㅋ, ㅌ, ㅍ, ㅎ. Plus 13
double finals (겹받침). These are reserved design space for future expansion.

---

## D13: Lift (ㅂ) as a higher-order function family, not a separate grammatical category

**The question**: Lift/broadcast resolves shape mismatches between two arrays. NumPy does
this implicitly. Should Garo make it explicit? And if so, is it a standalone operation
(verb), a modifier on operations (adverb/higher-order function with its own grammatical
category), or a regular function family that happens to take functions as arguments?

### Chosen: Lift is a regular function family whose parameter is a function

Lift (ㅂ) stays in the operator lattice as one of the 12 initial families. It follows the
same syllable structure as every other family (initial × vowel × final). The only
difference: its parameter slot takes a **function** instead of a **value**.

```
긱 0 data              — map(clamp-below) → value(0) → data
복 + A B               — lift(extend) → function(+) → data, data
복 졷 sales_east sales_west — lift(extend) → function(sum-merge) → data, data
```

The quality final encodes alignment *policy* (extend, clip, tile, strict, interpolate).
The function argument encodes *what operation to perform* on the aligned data. Lift finals
are never complete on their own — they always require a function argument.

This creates a third arity pattern:

| Family group | Final behavior | Parameter type | Example |
|---|---|---|---|
| Aggregation (ㄷ,ㄹ,ㅎ) | complete — arity 1 | none | `닫 matrix` |
| Transform, Structure, Relational, Creation | partial — arity 2 | value | `긱 0 data` |
| Lift (ㅂ) | partial — arity 3 | function | `복 + A B` |

**Why**: Broadcasting is meaningless in isolation — you always broadcast *in service of*
some other operation. Making the operation an explicit argument reflects this: `복 +`
means "add with extend-broadcast," not "broadcast and then somehow add."

### Rejected: Lift as a separate grammatical category (adverb/modifier)

**What it was**: ㅂ-initial syllables are "adverbs" — a distinct grammatical category from
verb families. They modify other operations rather than operating on data directly. This
would parallel BQN's 1-modifiers (`˘`, `¨`, `` ` ``, `´`), which are lexically distinct
from functions.

**Why rejected**: This creates a two-category system (verbs and adverbs) that doesn't
exist in the current design. The question "how does the parser tell adverbs from verbs?"
has no clean answer — either you need context-dependent disambiguation (look at what
follows), or you permanently assign ㅂ to a different category. More fundamentally,
combinators (compose, flip, fork) are also higher-order functions, and we already decided
(D3) they don't need a special grammatical category — they use ASCII operators and trains.
If combinators don't need a separate category, neither does broadcast. The simpler model:
all syllable operators are functions, and some take functions as arguments.

### Rejected: Implicit broadcasting (NumPy style)

**What it was**: Shape mismatches resolve automatically using a fixed rule (extend from
the right). No explicit lift operation needed.

**Why rejected**: Implicit broadcasting is a major source of silent bugs in NumPy — when
shapes don't match, the result has a shape the programmer didn't expect. More importantly,
there are multiple valid alignment policies (extend, clip, tile, interpolate, strict-error),
and the "right" choice depends on what the axes mean semantically. A single implicit rule
papers over a genuine design decision. Making the policy explicit via the quality final
forces the programmer to choose.

### Design note: lift's function argument in RTL evaluation

In RTL evaluation, the parser determines whether 복's next token is a function argument
(higher-order mode) or data (standalone mode) via lexical classification — the same
mechanism used for train disambiguation (D7):

```
복 + A B          — + is a function → higher-order: extend, then add
복 졷 A B         — 졷 is a function → higher-order: extend, then sum-merge
복 target data    — target is a value → standalone: extend data to match target
```

This is context-dependent on the next token's lexical class, but the classification is
syntactic (determined by token form), not semantic (not dependent on runtime types).

## D14: Bare-form operand order — function operand precedes the syllable

**Decided**: 2026-07-22. **Applies to**: all bare (final-less) syllables and the lift
family. **Spec-text migration**: deferred to the group-family redesign sweep (see
design-conflicts.md #7/#21) so examples rewrite once.

### Chosen: Modifier-reading — operand glued on the LEFT

The bare syllable is a *modifier* (BQN's `´`, our own `~`), not a head function. Its
function operand precedes it, glued:

```
+다 matrix          — (was 다+) reduce rows by +
f기 data            — (was 기f) map f
{x × x}기 data      — (was 기{x × x}) map square
+복 A B             — (was 복 +) lift: extend, then add
×~기 data           — (was 기 ×~) map square via self-modifier
```

Value parameters and data are unchanged — they follow rightward (`긱 0 data`,
`f하 3 data`). Only function operands flip. Precedence ladder: value-binding >
compose > formation > application. Composed operands take a space or parens:
`(닫.당)기 rows`.

**Why**:
1. **Unifies the two modifier systems.** The ASCII combinator `~` has always bound its
   operand leftward (`×~`, D3). Bare syllables bound rightward. One language, two
   modifier conventions — the flip collapses them to one: every operator-builder binds
   left. Modifier chains become uniform left-to-right pipelines of construction:
   `×~기` = times → self → map.
2. **Converges with readable mode.** `matrix를 +로 다한다` already puts the method
   before the verb; `+다` is that 로-phrase with the particle elided and incorporated.
   The old order (`다+`) diverged from the language's own sentence grammar.
3. **The BQN analogy was silently reversed.** The spec cites 다+ ≈ +´, but BQN writes
   the function BEFORE the modifier. The old order followed neither Korean nor BQN —
   it was Haskell currying, unchosen.
4. **Self-delimiting dense code.** Operands are ASCII; syllables are Hangul. With
   operands prefixed, every operation unit ends at an ASCII→Hangul script boundary.

### Rejected: Function-reading (the original order — operator then operand)

**What it was**: `다+`, `기f` — the syllable as a curried head function, Haskell-style
(`map f xs`). **Why rejected**: familiar to FP programmers, and uniform with
final-bearing syllables — but consistent with neither of the language's structural
inspirations (Korean head-finality, BQN modifier grammar), and leaves `~` and bare
forms binding in opposite directions. Evaluated side-by-side in
design-conflicts-23-order-comparison.md; the flipped forms read better in dense
pipelines and modifier chains.

### Rejected: Flipping value parameters too (`0긱 data`)

**What it was**: one uniform rule — everything that builds the verb precedes it.
**Why rejected**: value parameters attach to *complete* operators (final-bearing
syllables) as arguments, not as builders; flipping them re-fights D6's rejection of
postfix and destroys the glyph-anatomy cue (open function hole → look left; complete
operator → arguments right).

### Design notes

- **One-function-operand invariant**: no syllable takes two function operands.
  Multi-function plumbing stays in combinators/trains (D3). The near-exception —
  bare group `처f key` under the #9 function-typed-key reading — dissolves with the
  group-family redesign.
- **Hangul-Hangul compounds**: a syllable operand glued to 기 forms a real Korean
  nominalization (닫기 = "the summing" — V+기 is Korean's gerund suffix). Accepted as
  a feature; the spec should note it so readers aren't surprised. For other bare
  syllables (`졷복`) the compound has no dictionary reading — glue or space freely.
- Lift's arity-3 forms flip their function operand like everything else (`+복 A B`);
  the lexical-classification rule from D13's design note is unchanged, mirrored left.

## D15: Consistency-review rulings (batch) — Generate vowel, train grouping, affine mean, Local arity, Ref dedup

**Decided**: 2026-07-22 (review conversation; user-approved). **Spec-text migration**:
rides the group-redesign sweep. Tracker: design-conflicts.md #5/#15/#17/#14/#16.

### Generate family moves to ㅡ (#5)

**Chosen**: 특/튼/튿/틀/틈/틍 (bare 트) — vowel ㅡ (whole/flat), matching §3.2's own
Generate row ("generate flat array: iota, zeros, random"). **Rejected**: the ㅓ forms
(턱/턴/턷/…) — ㅓ means leading-axis, which describes none of the operations; the
table contradicted the legality matrix. ㅓ stays available for genuine
leading-axis-pattern generation; ㅗ keeps outer-structure generation (identity
matrix may migrate to ㅗ during the sweep).

### Trains group from the right (#15)

**Chosen**: `(A B C D E)` = `(A B (C D E))` — matches the BQN/APL semantics §4.5
already claims to follow. **Rejected**: the previous left-grouping rule
(`((A B C) D E)`) — no rationale existed anywhere for the deviation, and it silently
computes a different function than array-language readers expect. Only trains of
length ≥ 5 change (4-trains parse identically under both rules).

### ㅇ (mean) gets an affine dispensation (#17)

**Chosen**: ㅇ requires `Num` OR an affine type over a `Num` duration (Date, Time);
mean returns the input type. Rationale: mean is an affine combination (weights sum
to 1) — precisely the operation affine spaces support. Resolves the §5.1 ("당 dates
is valid") vs §5.4/§5.5 ("ㅇ requires Num, returns Float") contradiction in favor of
§5.1. Mirrors ㄷ's Add-or-Concat dispatch. Normalize (깅) stays Num-only.

### Local gets its own arity row (#14)

**Chosen**: Local (ㅎ) leaves the "complete — arity 1" aggregation group; its quality
finals are complete in meaning but require a window-size value parameter
(`학 3 data`). The 2D two-parameter window question remains open (§3.2 ⚠ item 3).

### Ref 억/언 deleted (#16)

**Chosen**: delete 억/언 ("pick greatest / argmax") — explicitly approved deletion.
Both readings duplicate existing syllables: value-reading = 닥/단 (reduce max/min),
index-reading = 닺 (arg-reduce, the ㅈ final's purpose per D12). Ref keeps 엄
(pick-by-index) and bare 어f. Empty ㄱ/ㄴ cells are legitimate lattice vacancies.

## D16: ㅐ/ㅔ meanings swapped — ㅐ = keyed, ㅔ = grouped

**Decided**: 2026-07-22 (user call; tracker #24). **Spec-text migration**: rides the
group-redesign sweep.

### Chosen: swap the two relational vowels' meanings

ㅐ = **keyed / aligned / matched** (was grouped). ㅔ = **grouped / per-partition**
(was keyed). Deciding rationale — **arity mirrored in stroke topology**, not glyph
resemblance: keyed forms are dyadic (key and data both in hand, being brought
together right now) and ㅐ's rung touches both rails — two elements, currently
linked. Grouped forms are monadic (the split already happened; one partition value
in hand) and ㅔ's verticals stand unconnected — the link is over. This is a
structural correspondence in the same style as every other vowel intuition (ㅏ
rightward = trailing, ㅗ upward = expand rank); resemblance stories were explicitly
disqualified after review confabulated both directions with equal ease ("ㅐ is
connected = grouped" and "ㅔ looks like a key at a door = keyed" are just as
constructible as the bridge reading). Secondary tiebreak: anchor the univocal
concept — join/keyed always means "link two things" — to the matching topology;
"grouped" is conceptually ambivalent (split apart AND bound within) and absorbs
whichever glyph remains.

Consequences (all ride the sweep):
- Combine (join) family moves ㅔ → ㅐ: 제→재, 젝→잭, 젠→잰, 졷→잳, 젤→잴,
  젬→잼, 젱→쟁. (Note: 2026-07-21's 젇→졷 vowel fix is superseded by 잳.)
- Keyed-fused aggregation (dyadic, key alongside data) sits on ㅐ: 댇 key data.
- Grouped forms (monadic, consume an existing partition) sit on ㅔ: 덷 / 덱 / 뎀 /
  뎅, grouped scan 렏, sort-within-groups 섹/센.
- The group family's own partition operators stay on ㅓ (첮 unchanged).

### Rejected: keep the assignments, demote the geometric story to convention

Cheaper (no renames), but decides the pair by inertia with no recorded reason — and
an unreasoned choice this swappable gets relitigated every time someone stares at
the vowels.

### Rejected: deciding by object-resemblance readings

"ㅐ is connected, so grouped" and "ㅔ looks like a key at a door, so keyed" (and
equally, "ㅐ is a bridge, so keyed") — all constructible, therefore none probative.
Recorded so the question isn't reopened from a fresh confabulation. Note the style
rule this surfaces: every §3.2 vowel mnemonic is structural/directional; none work
by "looks like an object." Keep it that way — admitting one object-resemblance
mnemonic invites the next.

## D17: Group-family redesign — partition as a value, keying-mode finals, aggregation via relational vowels

**Decided**: 2026-07-22, user-confirmed piecewise (tracker #7, #21, #22, #24).
Supersedes the original group (ㅊ) operator table. Combine's parallel stage-2
factoring remains STAGED (#21) — but its D16 vowel renames apply now.

### Chosen

1. **Partition is first-class, represented as index lists.** 첮 (ㅊ+ㅓ+ㅈ) splits a
   table/array by key and returns, per key, the list of row positions (K-style).
   Content stays in the source columns; the partition holds membership only. Value
   groups materialize via bracket indexing: `amount[p]`. New §6 law: `X[ㅈ-form] =
   value-form` — grade (샂), where (닞), and partition (첮) all close under indexing.
   Why index lists: raggedness is confined to Int vectors (no invasion of §5's
   rectangular arrays); membership and content become independent delta channels
   for the reactive layer (insert/delete/re-key = integer-set edits; content edits
   bypass the partition entirely); indices double as row identity, the currency of
   delta propagation (DBSP-style (row, ±1) deltas).

2. **Group finals encode keying modes — stage-1 policies intrinsic to partitioning:**
   ㅈ = partition to index lists (첮); ㅅ = runs, cut where the key value changes;
   ㄷ = running-sum threshold / sessionize; ㅁ = N equal-count buckets; ㅇ =
   quantile bins. ㄱ/ㄴ left empty until earned.

3. **Per-group aggregation lives in the aggregation families via the relational
   vowels** (assignments per D16): keyed/fused/dyadic on ㅐ — 댇/댁/댄/댈/댐/댕
   `key data` (arbitrary f: `f개 key data`); grouped/monadic on ㅔ consuming a
   partition — 덷/덱/덴/델/뎀/뎅 `p` (running-sum-per-group 렏, sort-within-group
   섹/센; arbitrary f: `f게 p`). The aggregating group finals 첟/척/천/철/첨/청 and
   bare 처f are **deleted**.

4. **Fusion law (replaces §6.7's group-reduce correspondence):** keyed forms are
   fusion sugar for partition-then-grouped: `댇 key col ≡ 덷 (첮 key t)의 col`.
   Stated as a law, the compiler fuses it into one pass; the two spellings are
   canonical (keyed) and compositional (grouped), not synonyms.

5. **Key parameter is a value** (resolves tracker #9): the key is a column/array of
   key values (computed keys are expressions, e.g. `date의 month`). §5.7's
   `(a → k)` extractor-function signature is dead.

### Rejected

- **Bare 처 with no function = raw partition**: breaks the universal bare-form rule
  in exactly one family; context-dependent grammar violates priority #1.
- **처{x} identity idiom as the partition primitive**: grammatical but
  undiscoverable; superseded by 첮 + keying-mode finals.
- **Keeping 첟-style aggregating finals as sugar**: they duplicate reduce's menu in
  the final slot AND the ㅐ/ㅔ vowel mechanism — group-ness encoded on two lattice
  axes at once (the #21 smell). One canonical spelling per role instead.
- **Opaque `Grouped` type / naked ragged arrays**: wrapper expressiveness tax
  (pandas GroupBy cautionary tale) / raggedness leaking into every family's
  semantics. Index lists take the middle path.

## D18: Particles bind holes; they never drill them (#28)

**Decided**: 2026-07-23. A particle may fill an argument slot the operator already
has; it may never change an operator's shape or arity. Every array operation has an
implicit axis slot, defaulted by the spatial vowels (ㅏ/ㅓ/ㅡ) — named axes via
의/를 bind that existing slot, so §8.1's particle-override of spatial vowels stands.
The structural vowels (ㅐ keyed / ㅔ grouped / ㅗ outer / ㅜ inner) are contracts,
not defaults: they define the operation's arity and dataflow shape, and no particle
overrides them. `month로 닫한다` is a type error (닫 has no key slot — write 댇).
Slogan: spatial vowels are defaults; structural vowels are contracts.

**Rejected — 로-key promotion**: letting a key particle promote 닫 to 댇 semantics
in readable mode. Convenient, but the syllable stops saying what it does (priority
#1), and stage functions would change arity based on which particles appear —
destroying the stage-as-function-with-holes desugaring model.

## D19: The dot means "then" — diagrammatic composition (#35)

**Decided**: 2026-07-23. `f.g x = g(f x)` — feed the left into the right, uniformly:
`value.field` = projection (orders.amount = orders, then amount), `Fn.Fn` = LTR
composition. Resolves the latent bidirectionality (#35): compose previously read RTL
while field access read LTR in the same glyph — the language's most-used symbol had
two opposed reading directions, patched by lexical classification.

Math/Haskell-order composition keeps its own spelling: the 2-train atop `(F G)` —
mathematics' own composition-by-juxtaposition (fg(x) = f(g(x))); in applied position
bare juxtaposition already applies RTL. Each hand owns exactly one idiom:
juxtaposition & trains = right hand (math grain); dot & 하고 = left hand ("then" at
expression and statement altitude respectively).

**`value.Function` is ILLEGAL.** Dot chains never carry dataflow — `data.닫` does not
exist. This preserves the §7.3 fence: LTR dataflow is the statement layer's exclusive
job. Dot = {value.field projection, Fn.Fn composition} only.

Lexer note: digit-dot-Hangul/paren is the dot operator, not a float; spec examples
parenthesize for clarity (`(긱 0).닫`).

**Rejected**: keep Haskell-order dot (leaves the glyph bidirectional; the
method-chain reading is the world's dominant dot idiom and field access already
imported it); new glyph `|>`/`>>` (`|>` means application-pipe to the FP audience,
`>>` is one char from comparison; D3 familiarity favors keeping the period);
implicit juxtaposition-composition (see #34 addenda — juxtaposition is fully spent);
UFCS `value.Function` (two application spellings in one layer; kills the fence).
Supersedes #34 — `.~` never enters the language.

## D20: Identifier casing carries lexical role; named functions curry (#33)

**Decided**: 2026-07-23. **Capitalized identifiers (F, Avg, Id) are function-class;
lowercase identifiers are value-class.** One rule, no positional exceptions — it
applies wherever an identifier appears: formation operands (`F기 data`), application
heads, train elements, combinator operands. This gives the Latin-identifier
subsystem the same property the Hangul operators have: role visible in the form.

Named functions apply **curried**, like the syllable layer's own partially-applied
forms (`긱 0` is the spec's model): `F n` = partial application (a function value),
`F n x` = full application, and `F~ n` — flip, then curry — binds the SECOND
argument. This recovers BQN's ⊸/⟜ bind pair from existing machinery (closing the
gap recorded in D3); blocks retreat to genuinely arbitrary expressions.

Function-valued variables become usable in trains and compose: `Avg = (닫 ÷ 담)`
then `Avg.닫` is legal — superseding the earlier BQN-style limitation ("a variable
holding a function is still value-class"). The standard library gains `Id`
(identity), which unblocks the #32 fix: deviation-from-mean = `(Id - (닫 ÷ 담))`.

**Rejected**: blocks-only status quo (density tax on the tail of partial
applications); glue-position-only casing exemption (reintroduces context-dependent
rules — priority #1); sigils (new syntax where convention suffices); runtime-type-
driven parsing (classification must stay lexical or train disambiguation dies).

## D21: Combine-family factoring — finals encode unmatched-row policy; resolution leaves the family (#21)

**Decided**: 2026-07-23 (user-confirmed piecewise). Completes the D17 principle:
finals are intrinsic stage-1 policies everywhere; no family hosts another family's
menu. Combine's intrinsic operation is ALIGNMENT; its intrinsic policy is what
happens to unmatched rows.

### Chosen: the join-policy finals

| Final | Syllable | Join | Thread reading |
|---|---|---|---|
| ㅁ | 잼 | inner — matched rows only | exact/strict (봄, 님 precedent) |
| ㄴ | 잰 | left — keep primary(를)-side unmatched | upright stands on the LEFT (⟕; L=left) |
| ㄱ | 잭 | right — keep partner(와)-side unmatched | leg hangs on the RIGHT (⟖) |
| ㅇ | 쟁 | full outer — keep both sides | balanced |
| ㅈ | 쟂 | index-pair join — matching (row,row) indices, no materialization | positions-not-values (첮/닞/샂); delta-native for §10 |
| ㅅ | 잿 | anti-join — primary rows with NO match (NOT EXISTS) | flip/complement (닛 precedent) |
| ㄷ/ㄹ | — | empty until earned (cross join stays on the ㅗ vowel, 조) | |
| bare | F재 | theta-join — F is the MATCH PREDICATE (`{x.a < y.b}재`) | the bare hole is finally intrinsic |

Ladder: 잼 ⊂ 잰/잭 ⊂ 쟁 (cardinality grows). Semi-join deliberately NOT minted —
relative clauses already spell EXISTS (§9.13.4); one idiom per operation.

**Mnemonic note (recorded)**: every other ㄱ/ㄴ pair reads on the VERTICAL axis —
ㄱ ≈ ⌈ ceiling/top-bar = toward-greater, ㄴ ≈ ⌊ floor/bottom-bar = toward-lesser
(닥/단, 닉/닌, 긱/긴, 막/만, 특/튼, 삭/산). The join pair is the one HORIZONTAL-axis
use (upright position = preserved side). A deliberate, documented fork: pair-ness
(D2's core property) is preserved; the axis differs.

**Missing data pinned**: unmatched-side columns are absence-tagged (Option-style
variant). NO silent identity fill (the old "fill 0 for Add types" rule is abolished —
it silently corrupts aggregates). Explicit fill/drop/skip is the consumer's move.
Full model deferred to §17; this direction is fixed.

**Resolution = composition**: the old conflict-resolution merges (잳 sum-merge etc.)
are re-expressed as align-then-zip: `A를 B와 key로 쟁하고 va와 vb를 +구한다`, with a
fusion law so the compiler executes one pass. §6.8's incremental-merge laws restate
over the composition. The old glyphs are re-meant, so no sugar survives.

### Rejected

- **Word modifiers 왼/오른/양** for join type: the only word-modified operator in the
  language; policy belongs in the final slot.
- **Single directional final** (right join = role swap / ~): defeated by pipelines —
  the piped table is positionally locked as primary, so the mirror is not freely
  reachable mid-pipeline; and a lone ㄱ would break the ㄱ⇔ㄴ pairing every other
  family maintains.
- **Silent identity fill** on unmatched rows: 0-filled missing revenue is
  indistinguishable from real zeros; loud absence or nothing.
- **Keeping merge finals as sugar**: the final slot is re-meant; and the menu
  transplant is the disease D17/D21 exist to cure.
- **Combine + ㅜ "inner join with contraction"**: deprecated; contraction is
  reduce/einsum territory (resolves §3.2 ⚠ item 5).

## D22: Keyed lift — dict-merge via 백/밴/뱀, null policy in the over-slot

**Decided**: 2026-07-24 (completes D21 ruling 5, ratified with this refinement).
Fills the legality matrix's lift+ㅐ cell ("✓ align by key matching"), which had a
checkmark and no glyphs since the matrix was written.

### Chosen: keyed-vowel lift forms

Merging two keyed series is lift's job description — resolve the operand mismatch
(here: differing key sets), then apply the function. Same finals as spatial lift,
same vertical rule:

| Glyph | ㅂ+ㅐ+final | Key policy |
|---|---|---|
| 밴 | ㄴ clip | shared keys only (intersection) — absence never arises |
| 백 | ㄱ extend | union of keys — unmatched side is absence-tagged (D21 r.4) |
| 뱀 | ㅁ strict | error unless key sets identical |

**Null policy = the over-slot.** The lift operand carries both the combining op and
the absence policy via @ (§4.4, "transform both sides, then combine"):

```
+밴 east west              — inner merge; nothing to fill
(+ @ Fill 0)백 east west   — union merge: fill absence with 0, then add (old 잳)
(⌈ @ Fill -∞)백 a b        — max-merge
+백 a b                     — TYPE ERROR: + rejects Option; absence stays loud
```

`Fill : t → Option t → t` is stdlib, curried (D20); named merges are library, not
lattice: `SumMerge = (+ @ Fill 0)백`, used infix `east SumMerge west`. Fusion law
(§6.8) executes the formation as one keyed pass. Division of labor vs the join
route: 백/밴 = keyed SERIES (lift's array world); 쟁-then-zip = TABLES
(multi-column, schema-concatenating). One concept per shape, no double spelling.

**Rejected**: implicit K-style dict arithmetic (`d1 + d2` auto-aligning — implicit
broadcasting was already rejected in D13; alignment policy must be visible);
fill-policy as a lift final (finals are key policies; the fill value is open-ended
data, and @ already provides the slot); reviving a single merge glyph (re-creates
the transplanted-menu disease with the silent fill baked in).

**Deferred**: Option-aware policies beyond constant fill (propagate-absence,
left-wins) need §17's Option API and #30's branching.

## D23: Conditionals I (expression layer) — keyed-arm function literals; dispatch semantics with merge as selection (#30, part 1)

**Decided**: 2026-07-24. Covers the expression-level branch design; the statement
layer (하면, guarded declarations — doctrine D) remains open under #30.

### The doctrine survey that framed it

Four answers to "what is a conditional": (A) data selection — merge two computed
columns by mask (APL/K `?[b;x;y]`, SQL CASE); (B) index into a list of functions
(J agenda `@.`, BQN Choose ◶, K dict-dispatch); (C) case analysis on a closed sum
with exhaustiveness (ML/Haskell/Elm match); (D) guarded alternatives — clause
selection (Prolog/Datalog rules, Haskell guards, APL/BQN block guards). J and BQN
both split conditionals across the exact two-grammar boundary Garo has: choose-
combinator in tacit expressions, guards in blocks. Garo follows: B+C unified in
the expression grammar (this decision); D at the statement layer (open).

### Chosen

**1. Dispatch is the semantics; merge is a legal rewrite (if-conversion law).**
Branch = partition rows by key, run each taken arm vectorized over its own
partition, scatter back by the same indices ("indexing closes the loop," D17
machinery). Only taken arms execute — safe-division works because the divide is
never run on the zero partition. The engine MAY lower dispatch to mask-merge
(compute both sides full-width, pick per row) exactly when all arms are total —
stated as a §6-style rewrite law, direction engine-only.

**2. Merge IS exposed as a user primitive — framed as selection, never as a
conditional.** Plumbing alongside porcelain: `np.where`/CASE-WHEN-class usage
(pick elementwise from two computed columns) is too common to force through
dispatch ceremony. It lives conceptually with ㄴ select (a data op: zip-pick by
mask), not with branching, so the eager-both-sides trap (`np.where(y≠0, x/y, 0)`
still divides by zero) never inherits conditional intuitions. Glyph/placement
deferred to the surface-syntax pass.

**3. Branch selection is by named key from a closed enum (B+C).** Positional
`⟨F,G⟩` indexing rejected: anonymous slots, no coverage story, awkward N-way.
Named keys buy exhaustiveness (arm set vs declared enum values = compile-time set
inclusion), self-documentation, N-way for free. Bool is a 2-value enum; `if` is
its degenerate dispatch. Option policies are dispatch over `` `some/`none ``
(subsumes D22's Fill as one hardcoded table).

**4. The arm-bundle is SYNTAX, not data: the keyed-arm function literal.**
`{ `pending → Reserve, `approved → Ship, `denied → Refund }` is an anonymous-
function syntax variant (sibling of `{\x …}`), precedented by Elixir multi-clause
`fn` with atom heads / Haskell `\case` / Scala pattern-matching anonymous
functions / piecewise definitions. Type: plain `K → V` (tabulation isomorphism —
a total dict on a finite domain and a function are the same information; we keep
the function INTERFACE: apply-only). Function-class (capitalized), so D14/D20
untouched. Arms may be values (`Rates : DayKind → Float` — lookup-as-function) or
functions (dispatch — V is an arrow). Typing: keys from one enum; arms unify to
one V; coverage ⇒ totality, checked once at the formation site, carried in the
arrow type thereafter.

Function-valued COLLECTIONS rejected — three independent reasons: (i) parse-role
integrity (a lowercase dict holding functions makes application invisible to the
reader; BQN's subject-role-function confusion imported); (ii) relational-substrate
hygiene (functions in collections are one step from columns/signals, where Eq,
Ord, serialization all fail — no stratified type split needed if they never
enter); (iii) exhaustiveness (a runtime-assembled key set is invisible to the
compiler; ML gets checking precisely because match arms are syntax).

**5. Arm-set properties**: duplicate key = formation error; arms are UNORDERED
(no first-match-wins — an anti-footgun vs ML match ordering). Open key types
(bare Sym) and incomplete arm sets require an explicit else-arm, which BINDS the
unmatched key (loggable/wrappable). Closed + covered needs no else.

**6. Ranges become keys before branching: the classify-then-dispatch idiom.**
No range/predicate arms (that's doctrine D's turf). Numeric branching = bucketize
into an enum column first (첨 with the enum as labeling operand — pandas.cut
precedent; N boundaries + enum of N+1 values = compile-time cardinality check),
then dispatch on the key column. The classification is first-class data (group,
join, audit) instead of evanescent control flow. Exact 첨-labeling seam open.

**7. Lattice home: the keyed map cell.** `F개 key data` — dispatch over a column
is keyed map fed a function written in tabular form; no new operation. Fusion-law
semantics: `F개 key data ≡ scatter-back (per-key apply F) (첮 key t)`.

### The late-binding stance (Kay objection, answered)

What is given up: runtime-assembled dispatch — plugin registries, swap-a-handler
mocking, behavior stored in data, arm introspection (softened: the ENUM is
introspectable; only bodies are opaque). Smalltalk message-send is literally the
rejected construct (method dict, runtime lookup, doesNotUnderstand as else-arm);
Kay chose it for systems that evolve while running, and paid with coverage
unknowability. Garo's position: **early-bound in code because late-bound in
data** — in a data language the runtime-varying thing is data; variability lives
in TABLES (lookup + join = late binding through the substrate that syncs,
persists, audits, and re-fires maintained signals). Expression-problem axis: data
work grows operations weekly, cases yearly — and exhaustiveness turns "new case
breaks every literal" into a compiler-guided todo list. Doors left open, not
walked through: (a) formation-time totality typing for dynamically-assembled
partial dispatch; (b) Erlang-style coarse-grained rebinding (per-name/per-module
hot swap re-firing dependent signals) — late binding at a granularity that never
puts a function in a collection.

### Addendum (2026-07-25, ratified): 개 operand signature

**개's operand is `Key → Group → r` — key-first, curried. No arity overloading.
Key-ignoring functions belong to ㅔ, not ㅐ. Arms are length-preserving.**

The wrinkle: "apply same transform per group" wants `Group → r`; dispatch wants
`Key → Group → r`. Arity-overloading rejected — currying makes the modes visually
indistinguishable (`H = G cfg` produces a 1-arg function; whether 개 feeds it the
key would depend on types defined elsewhere — the type-dependent-parsing sin,
third strike). Mandatory key-discarding wrappers rejected — "accept and discard"
ceremony marks an operation in the wrong place.

Resolution comes from D16's own line: a key-ignoring per-group transform doesn't
consume the key, which is the DEFINITION of the ㅔ grouped vowel — so it was never
ㅐ's business. Spec guidance: "if your operand ignores the key, you wanted ㅔ":
`Normalize게 (첮 region t)`. Connecting law (mirrors D17's fusion-law
architecture): `{\k G}개 key data ≡ scatter-back (G게) (첮 key data)`. Consistency
with the else-arm rule: within a literal's `` `east `` arm the key is statically
known (no binding needed); only the else-arm binds it. Hand-written key-first
functions fit the slot identically (`TaxFn : Region → Group → r`).

Length preservation: scatter-back replays 첮's index lists, so each arm must
return exactly |Group| results — definitional for the map family (structure in,
same structure out). Cardinality-changing shapes keep their own families:
one-row-per-key = keyed reduce 댇; dropping rows = select. Shape law:
`Group → Group'` with `|Group'| = |Group|`, checkable.

### Deferred (still open under #30)

Surface syntax and glyphs (dispatch literal spelling incl. else-arm, merge-
primitive placement, 첨 labeling seam); statement layer — 하면 guards and
Datalog-style guarded declarations (doctrine D).

## D24: Conditionals II (surface) — ⇒-pattern literals, Pick as idiom, enum decoders, "tables absorb arity" (#30 part 2)

**Decided**: 2026-07-25. Completes the expression layer of #30 (semantics = D23).
Statement layer (하면, doctrine D) remains the only open piece of #30.

### 1. The dispatch literal is the existing ⇒-lambda, generalized

No new syntax class. §7.8's named-arg lambda `{price ⇒ price × 1.1}` generalizes:
the left of ⇒ is a PATTERN — a Sym literal or an identifier — and commas separate
arms:

```
{ `pending ⇒ Reserve, `approved ⇒ Ship, `denied ⇒ Refund }
{ `pending ⇒ Reserve, other ⇒ LogWeird other }     — identifier arm = else, binds key
```

The existing named-arg lambda is revealed as the degenerate keyed-arm literal (one
arm, variable pattern = total match). Else-arm needs NO keyword — an identifier in
pattern position is the else-arm and binds the unmatched key (ML variable-pattern
rule); this also avoids a multi-syllable Hangul keyword in expression grammar
(#25 homoglyph risk). Disambiguation inside braces: `:` = record/schema syntax,
`⇒` = arms, neither = implicit-arg lambda (x/y/z). D23's typing rules attach when
a Sym-literal pattern appears (one enum, coverage-or-else, type K → V). D23's
provisional `→` in arm sketches is superseded by `⇒`.

### 2. Pick is a stdlib IDIOM, not a builtin — mask-merge leaves the semantics

Ternary rules out a train (trains are 1–2 argument functions; no fork grammar is
ternary). But Pick is definable in-language as dispatch with projection arms:

```
Pick mask xs ys =
  { `true ⇒ {g ⇒ g.x}, `false ⇒ {g ⇒ g.y} }개 mask (Table {x: xs, y: ys})
```

Typechecks against the whole stack: literal is Bool → Group → col (D23 addendum),
projections total + length-preserving (shape law), Bool covered (no else-arm),
capitalized curried stdlib (D20). Strictness holds by CALLING CONVENTION — xs/ys
are arguments, evaluated before Pick runs. Consequence (amends D23 item 2's
framing, exposure ruling unchanged): the language has exactly ONE branching
construct — dispatch. If-conversion stops being a language-level rewrite and
becomes engine-only lowering: "dispatch whose arms are total may lower to a
vectorized select." Rejected as the definition: the arithmetic idiom
(mask×x + (1−mask)×y) — numeric-only, detonates on Option (absence stays loud).

### 3. Enum names are function-class ordinal decoders; 첨 stays partition-valued

An enum name denotes its ordinal→value bijection: `Tier : Ordinal → Tier`,
`Tier 0 = `small`. Justified independently: enums are stored as integer codes
with declaration order defining Ord (§5.5), and enum names are already
capitalized = function-class (D20, no casing exception). Then classify is
ordinary operand formation:

```
Tier첨 [100, 1000] amounts     — labeled partition: `small→[0,2,4], `medium→[1], `large→[3]
```

The operand applies to the partition's KEYS, not rows — O(#buckets), the same
key-space/row-space division of labor as every formation. Cardinality check at
compile time: N boundaries → N+1 ordinals must equal |enum|. Empty buckets are
RETAINED (key set comes from the type, not the data — contrast 첮 keyed on data,
and SQL GROUP BY silently dropping empty groups); dispatch runs every arm, and
aggregations see their zeros. Key COLUMN when needed = close-the-loop scatter.
Unlabeled bucketing = `Id첨`. To pin later: boundary inclusivity convention
(default left-closed [lo, hi); note pandas.cut is right-closed).

### 4. Arity doctrine (discovered): value arity caps at two; tables absorb arity

Audit: no ternary syllables exist. A formed syllable touches up to four slots —
operand (D14) + over (D22) + two value args — but operand/over are FUNCTION-class
formation slots, not value arity. The wild's "ternary" data ops classify:

1. **Configured unaries** (replace(pat,new), slice(start,stop), clip(lo,hi),
   between, interp, date_range): two config params + one data flow. Currying
   dissolves them: `(Replace pat new)기 col`. Most of the catalog.
2. **Compositions in disguise** (clip = two caps composed; between = a fork of
   two comparisons; lerp = arithmetic): needed composition, not arity.
3. **True multi-data** (np.where, np.select, K amend @[x;i;f;y]): several
   same-length columns meeting positionally. The lattice's answer already
   exists — the STEERING column takes the ㅐ key slot (that is what "keyed"
   means), and multi-column PAYLOAD packs into ONE table. K needed bracket
   forms and J smuggled nouns into operand slots because pure array languages
   hand operations separate vectors with nowhere to put the third; the
   relational substrate absorbs arity by construction. np.select = the
   multi-arm dispatch literal.

Rejected: data in the operand slot (J's amend move — destroys the glued-left =
function reading D14/D20 bought); a dedicated Pick/merge glyph (re-spells an
existing composition — D21's transplanted-menu disease).

Watch-list: amend/scatter-update (K's 4-ary @[x;i;f;y] = SQL UPDATE…SET…WHERE)
is the one genuine high-arity survivor; SQL's precedent says it is plausibly
STATEMENT-layer business — filed to the doctrine D session, not pre-decided.

### Deferred (all that remains of #30)

Statement layer: 하면 guards, guarded declarations (doctrine D); amend/UPDATE
placement. Sweep plan: one coherent SnS sweep after the statement layer closes
#30 (so §7 is touched once).

## D25: Conditionals III (statement layer) — 하면 guards, the temporality rule, program model (#30 part 3)

**Decided**: 2026-07-27. Covers the guard ending 하면 (hamyeon) completely. Remaining
under #30: multi-clause guarded declarations; amend/UPDATE statement.

### 1. The temporality rule: a condition never changes what kind of sentence it's attached to

Garo statements have kinds with lifecycles: 한다 (handa) executes once when reached;
이다 (ida) installs a maintained formula. The guard inherits its host's mode:

- Guarded 한다 = check once, run or skip. Still at-most-once.
- Guarded 이다 = the formula's value holds only while the condition holds. Still
  maintained, self-updating (the "declare a relationship, system keeps it true"
  default — automatically, because that is what 이다 already is).
- The third reading — "every time X happens, do Y" (standing alert / trigger) — is
  NOT spelled 하면. It is neither sentence kind: its output is occurrences, not a
  value you can look up (a doorbell, not a spreadsheet formula). Deferred to a
  dedicated future statement kind (Korean reserved: 하자마자 hajamaja "as soon as",
  마다 mada "on each") designed together with its occurrence machinery: what counts
  as a firing (wobble 99→101→99→101), debounce/throttle/once toolbox, missed-
  occurrence policy (restart semantics, at-least/at-most-once).

Rationale: sentence endings stay locally trustworthy (한다 always at-most-once,
이다 always maintained — a guard that transmuted its host would be a modifier
changing its host's category, the same reading-opacity we killed in D14/D20/D24);
the occurrence subsystem is a genuine subsystem (Rx-scale algebra) that an "if"
must not smuggle in; formulas structurally avoid the half-updated-world bugs that
fire-on-change constructs breed (CRH-0032: two shipped bugs from effect predicates
observing between-write states; SolidJS consensus: derived values as bulk, effects
as thin boundary; Elm abandoned FRP events entirely). Accepted wart: the natural
reading of `price가 100을 넘하면 Alert한다` is the trigger; until the trigger kind
exists it means run-or-skip-once — compiler should recognize the shape and suggest
the trigger form.

### 2. False condition: explicit absence is the primitive; policies are spelled at the use site

한다: skip (nothing to represent). 이다: the signal is explicitly absent — a
guarded formula has type Option t, and consumers must handle absence. Rejected:
silent latch (stale value indistinguishable from live — the D21 disease applied to
time), error (makes conditional formulas useless).

All three real-world needs are served as EXPLICIT downstream spellings, per the
user's standing principle "defer a default's value freely, never its failure
signal":

```
Fill `replay mode     — substitute a default, keep flowing (D22 stdlib, exists)
Require mode          — absence is exceptional here: error loudly (stdlib, trivial)
Hold mode             — keep last value (FUTURE: history-dependent, shelved with
                        the trigger subsystem; when it arrives, staleness is
                        visible in the code because the word Hold is there)
```

아니면 (else) on a maintenance sentence discharges the Option: an otherwise-clause
makes the formula total (plain t).

### 3. Attachment: two pre-body slots, matching Korean grammar

The guard clause may appear sentence-initial or after the topic — same meaning
(framing/emphasis differs, truth conditions identical), mirroring natural Korean
(head-final: subordinate clauses precede the predicate; pre-verbal scrambling is
free; post-verbal conditionals are colloquial afterthought only):

```
market이 open하면 mode는 `live이다     — legal
mode는 market이 open하면 `live이다     — legal, same meaning
mode는 `live이다 market이 open하면     — ILLEGAL (postposed)
```

Mid-pipeline guards (`…하고 cond하면 …`) rejected for v0: an abandoned half-
pipeline needs its own semantics; the common need (drop non-qualifying rows) is
expression-layer filtering.

### 4. Conditions are plain Bool; binding guards deferred

No pattern/binding form ("if there's a pending one, cancel IT") in v0. Deferred,
not rejected — the pressure gauge is ruling 2: absent-able signals make
"check-then-re-extract" pairs common; if real programs hurt, design the binding
form (Rust/Swift if-let precedent) against observed need.

### 5. 아니면 (animyeon) — otherwise

`cond하면 A이다 아니면 B이다`; chains as else-if (`아니면 cond2하면 …`). On
maintenance sentences, the totality move (see ruling 2).

### 6. Program model (recorded as decided; surfaced during this session)

A Garo program = an UNORDERED constellation of maintenance declarations + a thin
ORDERED script of executions. Declarations form a dependency graph (spreadsheet
cells / Datalog rules): any textual order, forward references legal, one
definition per name, NO assignment — a signal changes only because its inputs
change, never because something re-sets it. Executions are sequential (effects
care about order). Functional core / imperative shell, expressed as grammar.

### 7. Grammar-vocabulary division (clarified, consistent with D18/D20/D22)

Korean supplies GRAMMAR (particles, endings, sentence shapes); the expression
layer supplies VOCABULARY (operator syllables + capitalized identifiers).
Absence policies are stdlib functions, not particles or endings: D18 (particles
bind holes, never carry semantics), policies take open-ended arguments (Fill's
value), and policies must be first-class (composable, passable). Same
computation, both grains: `shown은 Fill `replay mode이다` (expression body) /
`mode를 Fill `replay하고 Render한다` (pipeline stages, SOV grain).

### Open design questions spawned

Trigger statement kind (the occurrence subsystem, incl. Hold); binding guards;
**stdlib naming language** — Latin-only today is partly tokenizer safety (Hangul
in expression position is operator territory, #25 homoglyphs; multi-syllable
Korean words would parse as operator trains), partly unexamined aesthetics — open.

### Deferred (remaining under #30)

Multi-clause guarded declarations (one formula, several guarded clauses: overlap
policy, disjointness checking, clause locality); amend/UPDATE statement (+ the
에서 locative connection).

## D26: Math-order composition minted as `<<` (punctuation-class; dot unchanged)

**Decided**: 2026-07-27. Motivation (user): some operations read best as a
composition treated as an implicitly-named CONCEPT (result-first, math order);
others read best as a PROCESS (step-by-step). Dot owns the flat process-order
chain (D19); math order previously paid one paren pair per link beyond two.

### Ruled

`A << B` = math-order composition: `A << B ≡ B.A`. Right-associative, same
precedence tier as dot, written SPACED (dot stays glued for field access).
`Fee = {arms} << Tier << Bucket [100, 1000]` — read `<<` aloud as "of".

**Parse class is the load-bearing constraint (new finding):** `<<` must be
PUNCTUATION (a syntactic connective like dot), NOT a function or operator glyph —
any infix token between two function-class expressions otherwise parses as a
fork's middle tine (`(F Of G)` = fork applying Of to results; that is how
`(닫 ÷ 담)` works and must keep working). This kills the zero-cost route (infix
stdlib `Of` per the D22 SumMerge precedent — only legal between VALUE operands)
and any dyadic-syllable route. Every future infix-on-functions proposal trips
here; check first.

### Rejected

- **Flipping dot to math-order compose (Haskell reading)**: field access rides
  dot's one rule — every dot feeds LEFT into RIGHT (`order.status`, `x.amount`,
  `Passed.Grade` — same dataflow). Flipping forces either projection-first field
  access (`status.order`) or one glyph with class-dependent flow direction (the
  type-dependent-reading sin). Mainstream chaining-dot (method chains) reads
  D19's way; Elm/F# faced the same fork and gave dot to fields, arrows to compose.
- **`$` and `<|`**: APPLICATION operators, not composition (`f $ x = f x`;
  `<|` is Elm/F# backward pipe — same operator). Composition delays; application
  acts. Also redundant: Garo's RTL juxtaposition IS built-in `$` — `F G x`
  already parses F (G x) (Haskell needs `$` only because its application
  associates left). `|>` stays dead (#27: piping data is the statement layer's
  job — 하고).
- **`\`** (semantically mute; Haskell lambda-head reading), **`^`** (exponent
  connotation), **`>>`** (dot already owns forward flat — pure duplication).

### Accounting accepted with eyes open

With data present, whitespace already reads math-order (`F G x` = F (G x)) — the
mint serves only DELAYED chains. Pairs were already covered by the 2-train
(`(F G)` = math-order compose, D19), so `F << G` is a THIRD pair-spelling —
accepted for habit-uniformity (one spelling of a math-order concept at every
chain length; no length threshold at which the notation changes). The mint's
real payload: flat chains of 3+ (impossible by juxtaposition — `(F G H)` is a
fork, forever). Sweep target: §4 (with the D19 material) when #30's sweep runs.

## D23 Addendum II (2026-07-28): theoretical framing, purity license, and the payload gap

Source: external review pass (GPT 5.5 handoff + 5.6 corrections, relayed by the
user). Three items adopted; the rest was already encoded in D17/D23/D24 or is
noted as frame, not design.

### 1. The fusion law's precise form, and its PURITY PRECONDITION (new, load-bearing)

The dispatch-over-columns law is henceforth stated denotationally:

```
lifted [arms]  ≡  unpartition ∘ branchwise-apply ∘ partition
(Garo spelling: F개 key data ≡ scatter-back (per-key apply F) (첮 key t))
```

The LEFT side (pointwise: each row independently gets its arm) is the semantics;
the RIGHT side (branch-packed bulk execution) is a legal FACTORIZATION. The
factorization REORDERS EVALUATION (all `card rows before any `bank row), which is
unobservable ONLY because expression-layer arms are PURE — effects live at the
statement layer. This precondition was implicit; it is now explicit: **the
partition factorization's legality rests on expression-layer purity.** If arms
could ever perform effects, the law breaks. Filed to §17: even pure arms can
error/diverge, and the factorization changes which partition's error surfaces
first — the error model must define observable error order under branch packing.

Note: 첮's K-style index lists are simultaneously the partition AND the
inverse-permutation witness — D17's representation choice is what makes
scatter-back exact restoration rather than approximate reassembly.

### 2. Precedent anchors for §10/§16 (execution-side; D23's were surface-side)

NESL flattening (Blelloch — nested data parallelism; conditionals via branch
packing); Futhark match-flattening (generalizes flattening from if to match via
partitioning); rank polymorphism / AUTOMAP (scalar-to-array lifting); SQL window
functions vs GROUP BY (the lattice already separates these: 댇 = aggregating
path, cardinality-reducing; 개 = cardinality-preserving path with row-identity
restoration — "match ≈ GROUP BY" is a slogan, the spec's operators are precise).

### 3. Framing correction adopted: "coherent lifting," not "same denotation"

The scalar case-function and its lifted forms have DIFFERENT types; the invariant
is the arm meanings plus the lifting laws, not one mathematical object across
carriers. Scalar application = the identity-carrier case. Carrier generalization
(GPU/distributed/product-traversal) is noted as the theoretical frame for
§10/§16, deliberately not designed (ocean). Product-structure traversal (complex
numbers, records) is a SEPARATE axis from positional lifting — do not conflate.

### 4. Terminology upgrade

The two checks D24 already performs get their classical names: duplicate-key
formation error = NONREDUNDANCY; coverage vs the enum's value set =
EXHAUSTIVENESS. They are separate properties that our restricted pattern syntax
(flat enum literals only) lets one set comparison decide jointly — the
restriction is the feature (general patterns make coverage a pattern-space
problem, which is why we don't have general patterns).

### 5. NEW OPEN QUESTION (real gap caught by the review): payload-carrying variants

D23's own text writes `{ `some m ⇒ m, `none ⇒ 0 }` — that arm BINDS a payload.
But enums are bare Syms and D24 patterns are flat literals; nothing in the
decided design says an arm can bind a variant's payload, with what syntax, or
how heterogeneous payload types type-check (Circle vs Rectangle arms). Option
has been quietly special-cased. General sum types (ADTs) + typed payload binding
in arms = undesigned. Added to the open list; interacts with the deferred
binding-guards item (D25) and the §17 Option API.

## D27: Multi-clause definitions — unordered clause sets, ordered 이고-chains, adjacency (#30, doctrine D item 2)

**Decided**: 2026-07-28. One signal defined by several guarded maintenance
sentences. Everything from D25 (하면 semantics) applies per clause.

### 1. Coverage: inherited from D25

No guard true → absent (Option t); an 아니면 clause discharges to plain t. A
clause set behaves exactly like one guarded sentence — nothing new.

### 2. Clauses must be ADJACENT; cross-cutting is served by composition, not scattering

One contiguous block = one definition. Prolog-style scattered clauses REJECTED:
they are runtime-assembled dispatch in statement clothes (D23's plugin door,
third appearance), and the AOP experiment already ran at industry scale —
weaving/injection lost to explicit composition (Redux root-reducer, registered
middleware) because injected behavior makes definitions unreadable in place.
The cross-cutting NEED is real and served natively by the dependency graph: a
feature file defines ITS OWN signals; the home definition references them:

```
— maintenance.garo:  frozen은 maintenance가 running이다
— mode.garo:         mode는 frozen하면 `frozen이다  (+ other clauses)
```

The one-line coupling at the definition site is deliberate — it keeps "everything
that affects this signal" enumerable at the definition. Decisive failure-mode
comparison: deleting a feature file under composition = COMPILE ERROR at the
referencing clause (loud, guided); under scattering = silent semantic shift
(the silent-fill disease class). 

### 3. Two forms, distinguished by sentence endings

**Unordered clause set** — separate sentences, each ending 이다:

```
mode는 market이 open하면 `live이다
       maintenance가 running하면 `frozen이다
       아니면 `replay이다
```

Clauses claim DISJOINT territories; reordering changes nothing; 아니면 = "none of
the above" (a set fact, not a position). Overlap (two guards true at once) = LOUD
RUNTIME ERROR — the author claimed disjointness, the world disagreed; the
language surfaces the contradiction instead of silently picking. (Mechanics of a
signal in error state = §17 IOU.) Special case checked at COMPILE time: when
every guard is an equality test on one enum, the clause set is a statement-level
dispatch literal — disjointness AND coverage decidable, mirroring D24
nonredundancy/exhaustiveness exactly.

**Ordered chain** — ONE sentence: non-final branches end in 이고 (igo, the
connective form of 이다, "is-and-continuing"), the final branch ends 이다:

```
mode는 market이 open하면 `live이고
       아니면 maintenance가 running하면 `frozen이고
       아니면 `replay이다
```

First-match-wins; reordering is the intended tool. Legality is principled, not
ad hoc: D25's unordered-constellation rule applies BETWEEN sentences; within one
sentence, sequence is syntax — so a priority ladder inside a single sentence
breaks nothing. The 이고 connective is the one newly minted surface piece.

Reader's test: many 이다s under one topic = order-blind disjoint set; an
이고-ladder closing in one 이다 = order-bearing priority chain. The
implicit-in-Prolog distinction ("can't overlap" vs "check in order") is spelled
by the grammar per sentence.

### 4. Topic elision in clause blocks

Within a contiguous clause block, continuation clauses may OMIT the topic; a
topicless guarded declaration is legal ONLY as a continuation (adjacency makes
the antecedent unique). This is §9.7's topic-persistence rule at the statement
layer. Both forms thus state the topic once; the endings alone carry the
contract.

### Deferred / remaining under #30

Update statement (doctrine D item 3: effectful targeted mutation as a sink
statement; 에서 connection) — the LAST item before #30 closes and the D23–D27
sweep runs. Overlap-error propagation mechanics → §17.

## D28: The update statement — ground tables, the one-way write rule, swap + desugared sugar (#30 CLOSED)

**Decided**: 2026-07-28. Doctrine D item 3, the last piece of #30.

### 1. Ground vs derived: the EDB/IDB split becomes explicit

Garo has two kinds of named tables. **Ground tables** (Datalog's EDB): declared
with a schema and NO formula body (`orders는 Table { id: Sym, status: Status,
amount: Float }이다`) — raw facts, the data cells of the spreadsheet. **Derived
signals** (IDB): everything with a body. Mutation targets ground tables ONLY.
Writes to derived signals are a compile error — REJECTED PERMANENTLY, not
deferred (spreadsheets allow overwriting formula cells and it is a famous
corruption source; SQL's updatable views are its messiest corner).

### 2. The one-way write rule

All writes originate in the ordered script (한다-statements); the declaration
constellation is read-only. Water flows one way: script writes ground → graph
propagates → derived signals; the script may read anything. Consequences:
(a) Addendum II's purity license holds BY CONSTRUCTION — the only write path in
the language is a script statement; (b) feedback loops through mutation are
unrepresentable — a formula can never write what it watches (also retroactive
justification #2 for deferring triggers: a trigger watches AND writes, and must
negotiate with this rule when designed).

### 3. Swap is the sole mutation primitive; atomic per statement

`t를 expr로 바꾼다` (bakkunda, "changes") — replace ground table t with the value
of a pure expression. **Schema-preservation type check**: expr's type must match
t's declared schema — you can change rows, never shape (a schema change is a
different operation, not designed here). Atomicity: one statement = write lands →
dependency graph propagates to full glitch-free consistency (§10 IOU) → next
statement runs against a settled world.

### 4. The targeted sentence is sugar, DEFINED by desugaring

```
t에서 P한 것의 col를 v로 바꾼다
  ≡  t를 ({ `true ⇒ SetCol col v, `false ⇒ Id }개 (P가 t) t)로 바꾼다
```

Reading (left): 에서 (eseo) = target; P한 (han, deferred modifier) = WHERE;
것의 (geot-ui) = "of the matching ones"; 를 = the column acted on; 로 (ro,
change-of-state) = the new value; 바꾼다 = execute-verb. "At t, of the ones that
are P, change col to v." Reading (right): mask = P가 t (predicate mapped per
row — NOT 니, which filters); 개 partitions by the mask; SetCol col v (stdlib,
curried, length-preserving) rewrites the matching partition; Id passes the rest;
outer 를…로 바꾼다 is the swap. **The mask is the delta witness** — the engine
gets changed-row identity syntactically, no diffing.

BOTH forms are writable programs (sugar ⊂ primitive): the sentence covers
the SQL shape (one predicate, one column, one value); the primitive covers
everything (computed per-row values, multi-column updates, named transforms —
`orders를 (Reprice orders)로 바꾼다`), because its middle is arbitrary pure
expression. ≡ is spec metalanguage, not Garo syntax; the left side has no
independent meaning.

### 5. 에서 RESOLVED (long-open item closed)

에서 = the locative of effectful statements — where the action lands. Queries
keep topic-based sources. One particle, one job.

### 6. Insert and delete: same pattern

`t에 rows를 넣는다` (neonneunda, put-in) ≡ swap with `t ++ rows`;
`t에서 P한 것을 지운다` (jiunda, erase) ≡ swap with the not-P filter. Surface
verbs + desugaring laws; no new semantics. 에 vs 에서 for insert-target: pin the
convention at sweep time.

### 7. Deferred with names

Multi-statement transactions (per-statement atomicity is the v0 unit);
concurrent writers / merge semantics (the PowerSync-CRDT question — a dedicated
future session alongside §10, not v0 statement grammar).

**#30 IS CLOSED.** Conditionals complete across both layers: D23 (expression
semantics) + addenda, D24 (surface), D25 (하면 + program model), D26 (<<), D27
(multi-clause), D28 (mutation). Next: the single coherent sweep of D23–D28 into
the SnS spec.

## D29: Reactivity preamble — ancestry, the two-type doctrine, the boundary doctrine (#37, part 0)

**Date**: 2026-07-29. **Status**: RATIFIED. Opens the §10 design session (#37).
Ratified before the section's technical decisions, because it fixes which
tradition 가로's "signal" descends from — every later §10 ruling leans on this
framing. Grounded in a research pass on the FRP history (sources: Evan
Czaplicki's "A Farewell to FRP" (elm-lang.org, Elm 0.17, 2016) and "Controlling
Time and Space" (Strange Loop 2014); Conal Elliott's "Why program with
continuous time?" and "The essence and origins of FRP"; Rx pedagogy literature
on hot/cold observables and the flatten-operator zoo).

### 1. Ancestry ruling — NOT FRP

가로's reactive layer descends from the lineage that won for application state:
**spreadsheet recalculation → SQL materialized views → incremental computation**
(self-adjusting computation, Salsa, DBSP). It does NOT descend from the FRP
signal traditions, and the spec must not cite them as ancestry. The history,
disentangled:

- **Conal Elliott (Fran, 1997)** owns a rigorous theory of CONTINUOUS-time
  behaviors (denotation `Time → a`): resolution independence
  (continuous:discrete :: vector:bitmap), temporal modularity, discretize once
  at the output boundary. The claim is correct and essentially unrebutted — IN
  domains where time is the subject matter (animation, audio, physics,
  robotics). It is inapplicable to application/database state: a table of
  orders is a LEDGER, not a trajectory — between two writes there is no
  information for sampling to preserve; "revenue at epoch 3.7" is not a
  question. (Conal would say 가로's signals "aren't FRP"; by his definition he's
  right, and we don't care — but we also don't claim him.)
- **Elm never had Conal-FRP** (its signals were always discrete, first-order,
  static-graph — Czaplicki's thesis chose that corner deliberately). The 0.17
  retreat was from *signals as the user-facing application model*: with The
  Elm Architecture + start-app, users became expert without ever touching
  signals — the abstraction wasn't load-bearing; the hand-wiring (foldp,
  addresses, mailboxes, ports) was pure cost. The graph moved INTO the runtime.
- **Rx** is Conal's Event type industrialized, with no Behavior type — an
  event algebra mis-sold as an application architecture. Its documented
  pathologies are a checklist of what 가로 must never import: subscription
  lifecycle as semantics (hot/cold — whether consumers see the same values
  depends on invisible plumbing), the flatten-policy zoo
  (flatMap/switchMap/concatMap/exhaustMap = concurrency policies disguised as
  map variants; picking wrong = race bugs, not type errors), and state
  questions forced into temporal plumbing (scan-over-merge). Rx's legitimate
  domain is async coordination at the boundary (cancel-stale-request IS
  switchMap), where it survives.

### 2. The one borrowed insight: Fran's two-type split

Fran had TWO types from day one: **Behavior** (a value defined at every moment)
and **Event** (a stream of discrete timed occurrences), each with its own
algebra. Every subsequent tradition's signature failure is collapsing the pair
(Rx: everything an Event → state via scan; Elm: one Signal type carrying both →
no teachable mental model; modern signal runtimes: everything a cell → the
residue is the effect-observing-between-states class, CRH-0032). 가로 keeps them
separate BY GRAMMAR: 은/는 (eun/neun) … 이다 (ida) declarations are Behaviors;
the reserved trigger kind (하자마자 hajamaja / 마다 mada) is the Event type,
undesigned until it gets its own algebra. D25's temporality rule was this
doctrine, found independently; D29 names its ancestry.

### 3. The two algebras (the technical content of the split)

**Behavior algebra = the value algebra lifted pointwise.** Complete operator
list: constant, map/apply (lift any function), sample ("what is it now?"). NO
operator mentions time, order, or occurrence. Consequences: the reactive layer
adds ZERO new vocabulary — the whole §3–§6 lattice lifts into 이다 declarations
unchanged (the spreadsheet's learnability, by construction); reading is
idempotent and passive (no "consuming"); no multiplicity, no identity, no
memory of intermediate states (3-all-day ≡ 3→5→3-and-back, now); combination
is total and policy-free (price × qty needs no ordering ruling).

**Event algebra = genuinely temporal, all policy.** Occurrences have identity
and count (doorbell rung twice ≠ once); merge requires simultaneity/ordering
policy; durations appear in signatures (debounce 300ms, throttle, once);
accumulation (fold/scan) is order-dependent; occurrences carrying processes
force the flatten-policy zoo.

**Characteristic diseases:** a GLITCH (half-propagated diamond; `a - a ≠ 0`
momentarily) VIOLATES the Behavior algebra's pointwise semantics — hence §10's
glitch-freedom obligation is not a quality-of-implementation nicety but a
soundness condition. A RACE is the Event algebra's native pathology — not a
violation, a policy question. One promise per algebra.

**Bridge operators — each filed on the EVENT side, reserved with the trigger
kind:** hold/stepper (latch last occurrence as current value — this IS D25's
shelved Hold policy; its shelving is now principled, not ad hoc), changes/edges
(fire when a value changes — `some↔`none transitions consumed as occurrences),
snapshot (occurrence reads signals at its moment). None exists in v0.

### 4. The boundary doctrine: one clock inside; foreign clocks serialize at ground tables

Everything inside a program runs on ONE clock — the epoch sequence (D28: write
lands → graph settles → next statement). The constellation can be synchronous
and glitch-free BECAUSE it owns its clock. Event thinking becomes mandatory
exactly where an AUTONOMOUS clock enters (user input, network arrivals, other
writers) — "coordination" means managing processes whose timing you don't own,
and its concepts (identity of in-flight requests, stale-response ordering,
cancellation, debounce) have no Behavior-algebra encoding at all.

The rule: **foreign clocks never touch the constellation directly.** An
external occurrence enters as a script run that writes a ground table. The
ground table is the system's BUILT-IN Event→Behavior bridge — it latches
occurrences into current state (it is the hold/stepper of the architecture,
already shipped by D28 without the name). v0 leaves occurrence plumbing (when
scripts run) to the host environment; the future trigger kind is merely
in-language authoring of those handlers (with the debounce toolbox imported to
THAT side of the boundary); concurrent-writer merge (deferred, with §10's
follow-on session) is more occurrence sources serialized at the same point.
Corollary: outbound synchronous effects need no events — the script already
sequences them; the Event subsystem's future scope is ASYNCHRONOUS INGRESS
only.

### 5. Applied

Recorded as §10.1 in the SnS doc + mirror (the section's remaining subsections
stay TODO under session #37). Tracker entry #37 opened with the session agenda:
(1) semantic contract, (2) static vs dynamic dependencies, (3) cycle policy &
recursion, (4) absence/error propagation, (5) epoch lifecycle, (6) delta
interface.

## D30: The semantic contract — value semantics per epoch; incrementality is a license, not a mandate (#37, part 1)

**Date**: 2026-07-30. **Status**: RATIFIED.

### 1. The recompute clause

For every derived signal S and every epoch:

```
value(S)  =  eval(body(S), ground-state)
```

This equation is the DEFINITION of an epoch's meaning, not a property to
verify. Whether the engine patched S incrementally (per §6.10), recomputed it,
vectorized it, or evaluated it lazily is unobservable. Checkable only because
of D28's one-way write rule (bodies are pure; no body can observe HOW it was
evaluated) — the purity license, used for the third time (D23 factorization,
D24 if-conversion, now the whole reactive contract).

### 2. A pure-recompute engine is fully conforming

Incrementality is an OPTIMIZATION LICENSE, never a mandate. v0 may ship a
brute-force recompute engine and conform. Corollary with teeth: **recompute is
the conformance oracle** — any cleverer engine is property-testable against
from-scratch evaluation (`patched ≡ recomputed`, for free, forever). The
IVM industry's error-proneness (retraction bugs, cache invalidation) came from
lacking exactly this oracle. Performance is explicitly NOT part of the
semantic contract — the tradeoff accepted with this ruling.

### 3. Rejected alternatives (both real positions in shipping systems)

- **B — deltas as first-class values** ("the rows added this epoch" as a
  consumable value; Materialize SUBSCRIBE, streaming SQL). Rejected: a delta
  is an occurrence; deltas-as-values smuggle the Event type through the
  engine, violating D29. The need it serves (audit logs, history tables) is
  real and is EXPRESSLY not expressible in the constellation — it belongs to
  the script (a write) or the future trigger kind.
- **C — the restricted dialect** (only incrementally-maintainable formulas
  are legal; Oracle REFRESH FAST, pg_ivm). The IVM-industry default.
  Rejected: it leaks engine limitations into language semantics, and every
  engine improvement becomes a language version change.

### 4. Consequences for the session agenda

Agenda item 6 (delta interface) DEMOTED out of §10 → §16 (runtime) + §11
(MSA); §10 keeps only the licensing clause (§6.10 classes as the engine's
decision table; D28's mask/delta-witness as engine input). Agenda item 3
(cycles/recursion) flagged as the ONE remaining §10 decision that could
foreclose incrementality: unstratified recursion through non-monotone ops
breaks the known incremental theory (DBSP handles stratified recursion) —
whatever item 3 rules, recursion stays stratified. Execution-strategy
questions raised in ratification (SIMD-first recompute, GPU residency, why
interaction nets don't fit an already-flat bulk-parallel lattice) are §11/§16
material, noted there when those sections open.

## D31: Static dependency graph — deps from the text, demand inside evaluation, signal-blind functions (#37, part 2)

**Date**: 2026-08-04. **Status**: RATIFIED.

### 1. The static graph

A signal's dependency set = the free signal names in its body — ALL branches,
fixed at compile time. The visible graph is the true graph: naming a signal is
the edge; the wiring is the grammar. Corollary: acyclicity is a compile-time,
whole-program, decidable property. Conservative ruling carried to item 3: a
cycle through branches that could never be simultaneously active is STILL a
compile error ("legal on Tuesdays' data" is not a property we accept).

### 2. Dependency is not demand

A static edge ("when x changes, S is stale") does not force strict evaluation
("S always computes x's branch"). Within a re-evaluation, unchosen branches
are NEVER forced — their errors and absences cannot poison the signal.
Per-form evaluation contract for multi-clause definitions (D27):

- **Ordered 이고-chain**: guards evaluated top-down, stop at first true;
  nothing below the winner is forced (guards or bodies). Error exposure is
  positional — only clauses at-or-above the winner can hurt you.
- **Unordered 이다-set**: ALL guards forced every epoch — not an
  implementation wart; the disjointness check IS the semantics purchased.
  EXCEPTION: the compile-proven case (all guards equality tests on one enum)
  erases the runtime check — evaluation forces only the scrutinee and
  compiles to a dispatch (cheaper than the ordered ladder). Guard-error
  coupling: if any guard errors, disjointness is unverifiable (the erroring
  guard might also have been true) → the signal enters error state even when
  another clause is cleanly true; mechanics owed to item 4. Compensating
  virtue: all-guards evaluation is commutative — parallelizable, reorderable
  — the same freedom-vs-sequence trade as constellation-vs-script itself.
  Pricing is user-legible from the endings: the form that checks more, costs
  more.

### 3. Equality cutoff is an engine license

When re-evaluation yields an unchanged value, propagation stops. Unobservable
under D29/D30 (no effects, no occurrences in the constellation — nothing can
witness the wakeup), hence pure engine freedom. This is what reduces static's
classic cost (spurious wakeups on inactive-branch changes) to bounded wasted
work; MSA (§11) is where that waste becomes visible; the remedy is
refactoring, never a semantics change.

### 4. Functions are signal-blind

A signal name may appear only in a declaration body at the constellation
layer; anything a function needs arrives as an argument. This makes
"deps = free names" LEXICALLY COMPLETE per declaration — no chasing through
definitions, no higher-order over-approximation, and refactoring cannot
silently rewire the graph (moving a signal read into a function is a loud
compile error, not a silent edge). Precedent for the failure mode avoided:
Svelte 3's static extraction broke at every function-call boundary (helper
extraction silently killed reactivity) and drove Svelte 5 back to runtime
tracking — static extraction is sound only where the language makes reads
lexically visible. Side payoff: signal-blind functions close over nothing
ambient → shippable (distributability audit).

**The door (specified, not vague)**: if combinator-scale functions ever grow
into threading pain, the upgrade path is (a) **capture lists** — C++-lambda
style, `{mode | x × mode}`: implicit threading, declared capture, one token
per signal, definition-site visibility, extraction stays lexical; then (b)
**inferred effect-polymorphic rows** (Koka-style: `F : Float → Float !
{mode}`, lattice operators row-polymorphic, rows discharge into graph edges
at declaration sites). Context: the Iverson lineage's signature-less feel is
absence of ANNOTATION, not of types — modern array languages (Futhark, Dex,
Remora) are statically typed with inference carrying the weight, and 가로
already lives there (§5 + the lattice as signature discipline). Neither step
moves the surface toward ML; both preserve exact static extraction. v0 pins
the effect row to ∅.

### 5. Rejected: dynamic dependency discovery

Its three genuine payoffs each fail here: (a) no-compiler blindness — UI
libraries can't read function bodies, so runtime read-logging is their only
graph; 가로 has a compiler and grammatical reads (Elm proved static works given
first-order references). (b) Data-determined topology — the signals-of-
signals/bind shape; dynamic graphs are SCALAR granularity's compensation, and
가로's collection-valued signals relocate selectivity into the data plane where
relational/array algebra owns the delta math (10k stocks = one table + filter,
two static edges, row-precision via §6.10 or brute recompute). (c) Demand ≫
space (Salsa/rust-analyzer) — the constellation is a finite, declared,
all-live node set. Dynamic would also demote cycle detection to a
data-dependent runtime error, require dynamic height maintenance, and erode
the distribution audit's "known graph" property, while making the true graph
diverge from the text — a legibility inversion in a language whose bet is
that the text shows the structure.

## D32: Recursion is a node-local convergence operator; the constellation stays a DAG (#37, part 3)

**Date**: 2026-08-04. **Status**: RATIFIED.

### 1. The two-level rule

Constellation cycles are illegal PERMANENTLY, self-reference included — no
asterisk on D31's compile-time acyclicity. Recursion lives at the EXPRESSION
layer as a convergence operator: `Converge step seed` (placeholder stdlib
name; surface — word vs glyph vs @-family combinator — deferred to its own
session with §4/§18; verifier rule applies if it ever gets a syllable).
Semantics: Kleene iteration — seed, step, repeat until the value stops
changing — inside ONE declaration's body, invisible to the graph. Array-
lineage precedent: APL's power-to-convergence ⍣≡ (fixpoint as combinator,
not as self-reference). The flagship use:

```
under_kim은 Converge {x ∪ Bosses x} (Bosses `kim)이다
```

### 2. Two fragments, split by a syntax-shaped check

**Monotone fragment — guaranteed.** If the step is built only from
WHITELISTED operations applied to the iteration variable (union, join,
project, filter-against-frozen-inputs; composition of monotone is monotone),
the compiler certifies it "by operation, not by proof" — a decidable check,
same species as type checking, with the same known cost (some
monotone-but-oddly-written steps get falsely rejected). Guarantees:
termination (a growing chain in a finite universe stops within |universe|
steps) and LEAST-fixpoint meaning (everything in the answer has a finite
derivation from the ground facts — no self-supporting junk; a data cycle
cannot smuggle itself in without a path from the seed). §6.1's algebraic
table gains a monotonicity column — the lattice already tags operation
properties; this is one more.

**General fragment — honest iteration.** Non-monotone steps (complement/
count/subtraction involving the accumulator) are legal but uncertified:
plain Kleene iteration under a FUEL cap; exhaustion is a loud §17 error.
The win-move oscillation ("winning ⟸ ∃ move to a non-winning position")
is expressible only here and fails by fuel — locally, loudly.

### 3. Stratification by construction (the negation ruling, stated precisely)

Datalog's global stratification analysis is unnecessary because the
architecture already IS the stratification: (a) during an epoch every other
signal is a frozen constant (D28 atomicity; D31 signal-blind functions — the
step iterates on exactly one thing, its accumulator, and can write nothing);
(b) the DAG's topological order is the strata — anything a declaration
negates against is upstream and fully settled. Therefore CROSS-SIGNAL
negation-through-recursion is structurally unrepresentable. The refinement
D32 adds over the session's first phrasing: WITHIN-NODE non-monotone steps
remain expressible — that disease is contained (one node, fuel, loud), not
prevented. Trade accepted: no well-founded semantics for win-move-shaped
programs (stratified Datalog can't express them either).

### 4. Semi-naive is the operator's delta rule

Only-new-facts-flow-through (the frontier Δ; BFS generalized from graphs to
monotone rules; each base fact fires exactly once across the run) is licensed
engine-side under D30 — the same principle as §6.10's only-changed-rows. The
naive loop remains the conformance oracle. Valid only in the monotone
fragment (the "anything new must use a new fact" argument requires
monotonicity).

### 5. Rejected: Datalog-style self-referential clauses

The descriptive surface (`under(B,W) :- reports(B,M), under(M,W)` — recursion
that reads as description, fixpoint implicit in the semantics) is genuinely
elegant and REJECTED with eyes open: it hands over the cost model (slow =
debugging an invisible engine strategy), makes stratification a global
program property, and would put an asterisk on "no definition refers to
itself." 가로's doctrine is the opposite: sequence inside an expression is fine
(the 이고 precedent); cycles between declarations never. D27's unordered
clause sets LOOK like Datalog clauses; self-reference in them stays illegal —
the resemblance is skin-deep by design. What is kept from Datalog is the
mathematics (least fixpoints, semi-naive), not the surface.

## D33: Absence and error in the graph — three states, two contagions, epochs commit (#37, part 4)

**Date**: 2026-08-04. **Status**: RATIFIED.

### 1. The three-state discipline (with the load-bearing asymmetry)

At any epoch a signal holds ONE of: a value, absent (`none), or error.
**Absence is in the type** — only guarded declarations are `Option t` (D25);
absence is expected, visible in the signature, dischargeable.
**Error is NOT in the type** — any signal can error at runtime (divide-by-
zero, D27 overlap, D31 unordered-guard error, D32 fuel exhaustion); it is a
graph STATE. Precedent: spreadsheet #DIV/0! and SQL — the declarative
tradition consistently gives the designed no-value rich recovery (COALESCE =
Fill for NULL) and gives errors none (a query that errors, errors). Putting
error in every type would make every signature Result t and drown the
language in discharge ceremony for conditions that are definitionally bugs
or bad data. (IEEE NaN remains an ordinary float value at the numeric layer
— orthogonal machinery, not part of this discipline.)

### 2. Two contagions

**Absence auto-lifts pointwise** (functorial map: an operator applied to
`none yields `none); Option-ness propagates in types until discharged at a
use site (Fill / Require / 아니면). The type system shows every place absence
can flow and exactly where it stops.
**Error propagates unconditionally with provenance** — reading an errored
signal makes the reader errored, carrying (root signal, error kind, epoch).
Dependents of an errored node do not run their bodies; they inherit the
state along the edge. NO in-constellation error handling in v0 — you cannot
Fill an error; converting bugs into silently-flowing values is D25's
rejected silent-latch in a new hat.

### 3. Levels: errors originate in expressions, live at the graph

Node evaluation is all-or-nothing: a body yields a value or the evaluation
aborts, and the abort becomes the node's state for the epoch. The expression
layer has NO error values in v0. Named wrinkle (the granularity argument
turned against us): one bad row poisons a whole collection-valued signal —
COARSER than the scalar-grained spreadsheet, where one #DIV/0! cell leaves
neighbors healthy. This is §17's designated refinement axis, with D21's
absence-tagged rows as the established per-row-tagging precedent.

### 4. The epoch commits anyway

A write whose propagation errors some derived signals STANDS. Ground tables
are facts; a fact that breaks a formula is still a fact (typing a bad value
into a spreadsheet doesn't undo the typing; the formula cell shows the
error). Rollback rejected: it inverts authority — a bug in a distant formula
would veto data entry into a table it merely observes. Sequence: write lands
→ propagation → some values, some errors → epoch SETTLED (settled ≠ healthy)
→ next statement. A script statement that READS an errored signal fails at
that point, loudly (§17 owns script-side response). Glitch-freedom covers
all three states: `some↔`none, value↔error are ordinary propagated changes
under the same topological discipline — no special paths.

### 5. The recovery door: reification at a marked point (specified, not built)

Future error recovery is NEVER control flow (no catch, no handler stacks) —
an error becomes an ordinary VALUE exactly where a visible word says so;
thereafter existing machinery does everything. Scalar-shaped: `Try expr` →
`ok v / `err e, consumed by D23 dispatch (`Rescue fallback` = sugar over
Try + dispatch, sitting in D25's policy-word slot). Collection-shaped (the
one-bad-row fix, most 가로-native): a marked lifted form where failing ROWS
yield tagged rows — errors become a column of Results and recovery is a
QUERY (filter/Fill/join-provenance). Unmarked recovery is forbidden
PERMANENTLY (the Hold visibility doctrine: if it exists, the word is in the
code). Four ratified hinges make this drop-in: provenance already defined
(the `err payload), the D25 policy-word slot (where Try/Rescue sit), sum
types + dispatch (recovery compiles to existing machinery), glitch rules
already covering error transitions. Blocked on §17's taxonomy — shipping Try
first would freeze an error-payload shape by accident.

### 6. Try's grammatical class: function, not particle

Ruled by D25's vocabulary division (Korean = grammar; expression layer =
vocabulary; policies are stdlib functions, not particles). Particles mark
operand ROLES (D18: bind holes); Try changes what a computation MEANS —
vocabulary. Its family (Fill/Require) is already function-class; splitting
the family across grammar/vocabulary breaks the doctrine. Practical guard:
particles are a closed lexer class (§12). Noted door: Korean's attemptive
auxiliary 보다 (해 보다, "try doing") is the grammar-shaped form if §17 ever
wants a STATEMENT-level attemptive; expression-level Try stays a function;
its spelling (Latin vs Korean) lands with the open stdlib-naming-language
pin.

## D34: Epoch lifecycle — empty epoch 0, eager as semantics (#37, part 5, AGENDA COMPLETE)

**Date**: 2026-08-04. **Status**: RATIFIED.

### 1. Epoch 0 dissolves

Ground tables start EMPTY — the schema-only declaration is the empty table.
Epoch 0 = the constellation evaluated over the empty ground state: sums are
0, filters empty, guarded signals possibly `none. Seeding is ordinary insert
statements at the top of the script (each an epoch like any other). No
first-epoch magic; no uninitialized state exists anywhere in the language.
Precedent: SQL — a freshly created table is empty and every view over it is
already well-defined.

### 2. Eager is the semantics (the as-if contract, D30's with one new observable)

The program means AS IF every declared signal were evaluated every epoch.
Observable and contractual: (a) the value any consumer gets, and (b) EVERY
ERROR evaluation would surface — consumed or not. An unordered clause set's
disjointness claim is checked whether or not anyone reads the signal;
"nobody was looking" never suppresses a failure. Demand-as-semantics
REJECTED because D33 made error surfacing observable — a demand engine's
silence on unconsumed nodes would be silent-until-read, the failure mode
this language keeps refusing.

Engine freedom: evaluate however it likes (incremental, lazy, out of order,
skipping) provided observables match. Cutoff stands (unchanged inputs ⇒ last
result stands, including its error-or-health). Skipping an unconsumed node
ENTIRELY is legal only when provably unobservable: inputs unchanged, or a
total body (no division, no fuel-bearing Converge, no disjointness
obligation). This deliberately NARROWS engine freedom relative to D30 alone
— errors are part of what recompute-from-scratch means — at the price that
engines need totality analysis to earn their skips. A signal nothing
consumes is a compile WARNING (dead code), never silent semantics.

### 3. Timing (restatement, no new rulings)

The epoch sequence IS the script's statement sequence (D28); foreign clocks
serialize into it via ground-table writes at the boundary (D29); v0 has a
single writer (the distributability audit's honest sequencer). Between
statements the world is quiescent.

**#37 AGENDA COMPLETE.** D29 (preamble) / D30 (semantic contract) / D31
(static graph) / D32 (recursion) / D33 (absence & error) / D34 (lifecycle).
Next: sweep into SnS §10.2–§10.6 + mirror + §19.

## D35: Small-pins pass — row order, 에/에서 directionality, 첨 inclusivity, ㅢ deferral

**Date**: 2026-08-04. **Status**: RATIFIED (pins 1–3 as recommended; pin 4
ruled "defer to §8").

### 1. Row order is semantic — tables are lists, not bags

A table value is an ORDERED sequence of rows. Equality is ordered equality;
D30's conformance oracle stays a plain comparison. The array-relational
fusion forces this: columns are arrays, arrays are ordered, and scans (ㄹ),
take/drop (님/닝), window functions (§9.14), and positional alignment
(첮 index lists, scatter-back, the D28 mask) are all order-dependent.
Precedent: kdb+/q (tables ordered), pandas, Polars. REJECTED: SQL's bag
semantics (order undefined until ORDER BY) — it would make core lattice
operations ill-defined on tables. Obligation created, discharged in §18:
every operation's table entry states its output order — default "preserves
input order"; group-by = first-appearance order of keys (kdb convention);
joins = left-major. Engine parallelism must restore order (routine).

### 2. 에/에서 by Korean directionality

Insert takes 에 (e): motion TOWARD — 가방에 넣다, put INTO. Delete and the
targeted update take 에서 (eseo): act AT/FROM. D28's gloss ("에서 = the
locative of effectful statements") is refined to the family rule: effectful
statements mark their target with a LOCATIVE-FAMILY particle, chosen by
Korean directionality — toward = 에, at/from = 에서. The particle encodes
direction of dataflow relative to the table, matches Korean case grammar
(넣다+에서 is ungrammatical to a Korean ear), and costs nothing (spec text
already used the right particles; the ruling makes the convention law).

### 3. 첨 boundaries are left-closed

A boundary belongs to the bucket it OPENS: `Tier첨 [100, 1000]` puts 100 in
the middle tier ("100 and up"). Matches np.digitize, the histogram
convention, half-open-range tradition (C/Rust/Python slicing), and the APL/J
interval index (count of boundaries ≤ x). REJECTED: pandas cut's
right-closed default (a famous gotcha). The ruling covers the future bins
lattice operation (첨 factors through it): boundaries belong to the bucket
they open, everywhere, forever.

### 4. The ㅢ ranked row: explicitly deferred to §8

One ruling clears all 14 ⚠ cells: the entire ㅢ row is OUT of v0 and §18 is
built without it. The §8 (einops/multi-axis) session decides between a
ranked vowel row and a rank combinator (APL ⍤ / J "n) — rank polymorphism
(§5.2) may make the row redundant. No ㅢ syllable may be minted until that
session; both options stay open.

Applied: §2.2, §5.1, §5.7, §7.4 (에/에서 rows), §7.11, §3.2 ⚠ item 6, §19
(SnS + mirror).

## D36: The failure ontology — three tiers; error ≠ absence; error-possibility inferred in types (#38, part 1)

**Date**: 2026-08-06. **Status**: RATIFIED. Opens session #38 (§17 Error
Model).

### 1. Three tiers of wrongness, one honest response each

- **Tier 1 — constellation error states** (D33, confirmed): a formula with no
  answer enters an error state; propagates with provenance; the epoch
  commits; everything not downstream stays healthy. Display, contain, live.
- **Tier 2 — script statement failure**: a statement that cannot complete
  (reads an errored signal; Require fails; an external effect fails) HALTS
  the script at that statement. Nothing undone (committed epochs are
  history), nothing continues (statement N+1 assumed N worked). The Tier-1
  provenance chain flows into the halt report.
- **Tier 3 — panics**: engine/compiler bugs, resource exhaustion below the
  language (OOM). OUTSIDE the semantics entirely — no program can observe,
  catch, or depend on one; the spec's single sentence is that they exist
  beyond its edge (Rust's recoverable/unrecoverable split: rich vocabulary
  for recoverable problems, none for broken machinery).

**No silent conversion**: Tier 1 → Tier 2 only at an actual read (an error
never touched never halts anything); Tier 2 never → Tier 1 (a halted
statement cannot poison a signal — signals get states only from their own
evaluation); Tier 3 touches nothing programmable (no error kind will ever
mean "engine malfunctioned", so no Try can ever catch one).

### 2. Unification with absence REJECTED (considered, not defaulted)

The one-poison-state design (error = `none with a reason; IEEE NaN's forty
years; one contagion rule, one discharge vocabulary) was put on the table
and rejected: conflating market-closed (designed, expected, typed) with
divide-by-zero (bug/bad data) is the disease D25/D33 diagnosed; NaN's forty
years include forty years of silent-NaN-propagation bugs; R's confusing
NA-vs-NaN corner reads as evidence about R's muddled split, not against
having one. Absence and error remain two states with two mechanisms.

### 3. Error-possibility is in the type — inferred, never written

Java's checked exceptions failed because error information was HAND-WRITTEN
and VIRAL; the writing was the problem, not the knowing (the D31 lesson
again: types don't make code wordy, declaration does). Ruling: every
signal's type carries an inferred error-possibility channel — `revenue :
Float` (body total: can never error, checked not hoped) vs `avg_price :
Float !err` (÷ in the body) vs `dashboard : Text !err` (inherits it) — the
STATIC SHADOW of the D33 contagion rule, propagated along the same edges.
Computed by the totality analysis D34 ALREADY MANDATES for skip-legality:
one analysis, three uses (engine skips, type display, future Try typing).
No v0 surface syntax touches it; tooling displays it with the why-chain;
Try will consume it (`Try` on a provably-total expression = dead-code
warning, the inverse of Rust's unused-Result lint). Costs accepted: a
second inferred channel in §5; conservative verdicts (÷ ⇒ fallible even
with a provably nonzero divisor — the decidability price, same species as
the monotone-whitelist false rejections); future type-level blast radius
once consumers exist (adding ÷ deep in a formula flips downstream types —
which is exactly the information worth surfacing).

### 4. Still open (the suppressed-tradeoffs audit, undecided)

Dark-vs-degraded collection errors; halt-vs-accumulate scripts; partial
script effects without transactions; provenance in-contract vs
diagnostic-only; error identity under packing (deterministic first-row vs
presence-only); the fuel-in/memory-out resource line. These are #38 agenda
items 2–7.

## D37: Correctness over availability — with typed holes as the sketching valve (#38, part 2)

**Date**: 2026-08-06. **Status**: RATIFIED.

The Section-B dial (from the suppressed-tradeoffs audit) is set to
CORRECTNESS across the board, with the sketch profile as the deliberate,
marked exception:

1. **Dark over degraded.** A collection-valued signal with one failing row
   is WHOLLY errored (D33 confirmed knowingly against the on-call
   engineer's preference for 99%-with-a-badge). Degraded results exist only
   via the MARKED tagged-row form (#38 agenda item 5) — availability is
   opt-in and visible in the text, never a default.
2. **Halt over accumulate.** Script failure halts at the failing statement
   (D36 Tier 2 confirmed knowingly against the make -k / batch-ETL
   tradition). Error accumulation, if ever wanted, is a future marked
   construct — not the default.
3. **Partial script effects accepted** as the known price of deferring
   multi-statement transactions; the hazard stands recorded, mitigated by
   nothing in v0 except statement-grain atomicity (D28).
4. **Typed holes COMMITTED as the sketching mechanism** (promoted from door
   to direction): one semantics, two compiler profiles. Sketch profile
   demotes selected static errors (non-exhaustive dispatch, undefined
   names) to warnings + inferred `!err` + contained runtime error states
   (Hazel lineage; GHC -fdefer-type-errors precedent); production profile
   blocks the build on the same violations (Rust warn/deny dial). The
   runtime semantics NEVER differs between profiles — the dial only moves
   violations between compile-time and runtime, which is why this is not
   gradual typing and punches no soundness holes. Design lands with
   §12–§16; §17's taxonomy reserves `unhandled_case and `hole now.

The through-line: every availability affordance in 가로 is a WORD IN THE TEXT
(tagged-row form, future accumulate construct, sketch profile flag) — never
an ambient default. Correctness is what silence means.

## D38: The taxonomy — absence boundary, seven kinds, kind-in-contract (#38, part 3)

**Date**: 2026-08-07. **Status**: RATIFIED.

### 1. Expected failures are absence, not error

Partial LOOKUPS (parse, key lookup, unmatched join) return `Option` — the
designed-outcome half of failure already has its vocabulary (D21/D25:
Fill/Require/아니면). The error taxonomy covers only wrong-program/wrong-data
conditions. `Parse : Text → Option Float`; there is no `parse_error kind.

### 2. The kind set — closed, coarse, seven entries, non-exhaustive-marked

`domain (partial primitive outside its domain; the OPERATION rides in the
payload, not the kind), `fuel (D32), `overlap (D27), `guard (D31), `require
(D25), and reserved for the sketch profile: `unhandled_case, `hole (D37).
Deliberately absent: any engine-malfunction kind (Tier 3 unrepresentable,
D36) and any external-effect kind (effects fail at Tier 2 — no signal ever
holds an effect failure). Payload: (kind, root signal, epoch,
operation/site, kind-specific detail — fuel: iterations; overlap: clashing
clause identities; domain: operation + operand). The kind enum is marked
NON-EXHAUSTIVE: dispatch over it always requires an else-arm, so adding a
kind later breaks no handler.

### 3. Kind is in-contract; provenance is diagnostic-only

Two consumers, two rules. THE SYSTEM (halt reports, logs, tooling,
orchestrating hosts) sees everything — root, epoch, operation, details;
that is where pipeline robustness lives (orchestrator practice: the runtime
knows which node failed in order to retry/resume/dead-letter it; USER
recovery logic branches on error class). THE PROGRAM TEXT may branch on
KIND only — Try's future `err payload exposes the kind and nothing more.
Branching on where/when couples recovery logic to constellation topology
(rename a signal, silently break a handler) and is the recognized
auto-remediation anti-pattern (a shadow rule-engine encoding yesterday's
incidents; ops doctrine: log, alert on symptoms, humans triage causes).
Engine payoff: provenance stays out of the observable contract, so
incremental engines may compute blame best-effort (exact attribution
through delta evaluation is research-grade). Oracle refinement: error
PRESENCE and KIND are observables; ATTRIBUTION is quality-of-diagnostics.
Ratchet: widening inspectability later breaks nothing; narrowing would
break every handler — start narrow.

## D39: Vocabulary stratification — compositional law, lattice seats for Fill/Skip, Require as partial primitive, Try as modifier (#38, part 4)

**Date**: 2026-08-10. **Status**: RATIFIED.

### 1. The compositional-reading rule is standing law

A syllable operator's meaning IS the composition of its initial, vowel, and
final — nothing else. Any resemblance to a Korean word is coincidental; no
syllable may be minted whose meaning derives from a word-pun rather than
from its decomposition. (Codifies incident #36's lesson as law; the D21 잦
mis-mint and the verifier rule are its enforcement arm.) Consequence: 채
(chae) is RETIRED as a fill glyph — ㅊ+ㅐ reads "group family, keyed vowel"
in the grid; its appeal was only the 채우다 (chaeuda, "fill") pun, which
would have been the language's first word-glyph and two reading systems.

### 2. Fill and Skip are lattice-class; families fixed, finals to the mint pass

The D25 vocabulary division ("policies are functions, not particles") ruled
out GRAMMAR, not the lattice — syllables ARE expression-layer vocabulary,
and bulk array manipulations belong there (the compactness/composition
argument, accepted). Membership test: compositional coordinates + bulk
operation + closed-class discipline. **Skip** = selection by presence: ㄴ
(select) family. **Fill** = elementwise absence-discharge: ㄱ (map) family —
`Fill v` is literally a scalar discharge function mapped. Generate (ㅌ)
REJECTED for Fill by the input-shape test: generate consumes a
specification (documented inverse of reduce); Fill consumes data. Named
caution for the mint pass: absence-fill (map) ≠ manufactured-cell fill for
pad/overtake (shape/generate territory; BQN's fill-element system) — two
concepts sharing an English word; keep apart or unify only deliberately.
Minting is verifier-gated, deferred to a mint pass with §18; Latin names
are placeholders until then.

### 3. Require is a partial primitive function — the ÷ species

Implementation probe: Require takes an evaluated Option value and either
returns the payload or enters error state `require — exactly division's
shape (partial domain; out-of-domain = error state). No evaluation
interception, no binding forms, no keyword. Stdlib primitive; spelling
rides the naming pin. BQN precedent: assert is `!`, a plain partial
function glyph.

### 4. Try is a combinator-tier MODIFIER on functions (BQN ⎊ lineage)

Try cannot be an ordinary function: by the time a function receives an
argument, D33 contagion has already poisoned the application — Try must
intercept EVALUATION. Keyword-hood is escaped the BQN way: the
interception is packaged inside a modifier. `Try F` yields an ordinary
first-class function that applies F and returns `ok v, or `err kind where
F's evaluation would have errored. Composes, trains, curries — everything
a special form cannot. Typing rides D36's channel:
`Try : (a → b !err) → (a → Result b)`; Try on a provably-total function is
dead-code-flaggable. Supersedes the "Try expr" surface sketched in
D33/D38 (same meaning, function-operand form). Compact spelling: a
punctuation-class candidate later (D26 `<<` precedent); the word is a
placeholder.

### 5. The zero-keyword property, named

가로's complete vocabulary stratification: scalar infix primitives (+ × ÷) —
lattice syllables (bulk data ops; compositional law) — combinator tier
(plumbing over functions: . ~ @ trains << Try) — named functions
(stdlib/user; Require) — grammar (particles, endings). Every semantic
construct is a function or a function-modifier; the language has NO
keywords (BQN's property, kept).

## D40: The absence API — one Fill everywhere; aggregation propagates with marked escapes (#38, part 5)

**Date**: 2026-08-10. **Status**: Section 1 RATIFIED; section 2 RATIFIED (its
heading says so, §17.5 states it as the rule, and the Garo Design
Principles carry it as principle 12; this status line said "pending" until
D45 corrected it).

### 1. One Fill, two positions (RATIFIED)

The Fill in D22's keyed-lift policy slot (`((-) @ Fill 0)백` — over-combinator
preprocessing each side before the operation) is THE SAME operation as
direct-application Fill (`닫 (Fill 0 amounts)`). One absence-discharge, no
keyed-lift-specific variant, nothing to drift. When the mint pass gives Fill
its ㄱ-family syllable, the swap is pure renaming: syllables are
function-class, so the glyph drops into the @ slot (and every other function
position) unchanged — expressions get shorter, never restructured. This
ruling exists to forbid a second fill mechanism from ever being invented at
an operation-specific policy slot.

### 2. Aggregation over Option PROPAGATES; escapes are marked words (RATIFIED)

`닫 amounts : Option Float` — absent if any element is absent. This is D33's
pointwise auto-lift extended uniformly to folds: ONE absence rule everywhere,
Codd's logic kept coherent where SQL abandoned it. SQL's history, recorded as
the design's foil: NULL officially means "unknown" (propagation is the
consistent reading, and SQL's scalar arithmetic honors it), but
propagate-in-aggregates makes every report over sparse real data NULL — so
SQL chose silent skipping, buying usefulness at the price of THREE
simultaneous NULL theories (scalars propagate; aggregates skip; GROUP
BY/DISTINCT treat NULLs as equal) plus the AVG shrunken-denominator trap,
SUM-of-all-NULL = NULL, COUNT(*) vs COUNT(col). pandas (skipna=True) faced
the same two-option menu and chose the same. **SQL's menu had two options
because SQL has no Option type** — the result column couldn't announce
missing-data involvement. 가로 has the third door: propagate + typed discharge.
The Option Float result cannot be consumed bare; discharge costs one visible
word:

```
닫 amounts             — Option Float (absent if anything was)
닫 (Fill 0 amounts)    — Float; absences count as 0, visibly
닫 (Skip amounts)      — Float; absences dropped, visibly (SQL's aggregate, as a word)
당 (Skip amounts)      — AVG with its shrunken denominator WRITTEN
```

Choice always visible: in the value (Fill), the word (Skip), or the type
(Option demanding discharge downstream). The AVG gotcha is unwritable by
accident. Skip is length-changing (leaves the source table's row-space —
deliberate; row-aligned handling uses Fill or presence-filtering the TABLE).

**Decision 3 (#38 agenda item 3) is CLOSED**: D39 (vocabulary) + D40 (this).

## D41: Try ships; row errors are an idiom; first-error is the error; scripts halt (#38, parts 6–9, AGENDA COMPLETE)

**Date**: 2026-08-10. **Status**: RATIFIED.

### 1. Try ships in v0 (agenda item 4)

Every blocker discharged: payload (D38: kind only), form (D39: combinator-
tier modifier), typing channel (D36). Assembled:
`Try : (a → b !err) → (a → Result b)` where `Result b = `ok b | `err Kind`.
The "specified, not built" hedge is retired.

### 2. Row-scoped errors are `(Try F)기` — an idiom, not a construct (item 5)

D33's imagined "marked lifted form" dissolves into composition: Try F is
TOTAL (returns Result), so mapping it can never poison the signal — each row
carries its own `ok/`err. `F기 prices` = dark on one bad row (D33/D37
default); `(Try F)기 prices : Array (Result Float)` = errors became data,
and recovery is a QUERY with existing machinery (filter `err rows, Fill,
첮 by tag, 담 failures). Zero new constructs; the one-bad-row wrinkle
closes. (Compound-interest ledger: fourth occurrence.)

### 3. Error identity is deterministic first-error, in-contract (item 6)

When a whole signal errors, THE error (kind + payload) = the first failing
point in the spec-pinned traversal order: row-major within a bulk operation
(well-defined since D35), RTL/inside-out across subexpressions. Rationale:
kind is in-contract (D38), so a Try handler's branch must be
engine-independent; the D30 oracle stays an exact equality (differential
testing keeps its teeth); semantics stays a FUNCTION of ground state
(cutoff on error states, lineage recovery, memoization all lean on
functionhood); debugging reproduces. Purity makes error identity the ONLY
observable through which evaluation order could leak — pinning it completes
"evaluation strategy is unobservable." Precedent: Java's deterministic
left-to-right (tax judged worth it) vs C++'s unspecified order (chronic bug
source); Rust sided with Java. Cost accepted: parallel engines lose
early-exit-on-any-failure and min-reduce failing indices instead (cheap,
vectorizable, error-path-only; the index bookkeeping already exists for
D35 results). Spec artifact owed at sweep: the pinned traversal-order
paragraph. Programs wanting ALL errors use (Try F)기.

### 4. Script layer: halt-only, unreified; the handler slot stays empty (item 7)

Script statement failures are NOT values in v0 — no script-level
Result/Try/rescue/accumulate. A failing statement halts (D36 Tier 2); the
report (kind in-contract, full diagnostics per D38) goes to the HOST, which
is the v0 handler — the mature orchestrator pattern, not a stopgap. Future:
statement-level rescue + triggers + retry/accumulate policies are ONE
effects-shaped handler design (a trigger is a handler for occurrences;
rescue is a handler for failures), gated on the PRODUCT-IDENTITY question
(dataflow tool vs workflow language — pinned in the tracker; the deferred
gauntlet is its empirical instrument). Non-foreclosure: the Tier-2 wall IS
a handler boundary with nobody standing at it — a future construct installs
there additively; nothing ratified needs unwinding. Honest note: this item
was a bookkeeping obligation, not a live decision — the only decision
content was declining the scope expansion now.

**#38 AGENDA COMPLETE.** D36 (ontology + !err channel) / D37 (correctness +
holes) / D38 (taxonomy + inspectability) / D39 (vocabulary stratification) /
D40 (absence API) / D41 (this). Next: sweep into SnS §17 + touched sections
+ mirror + §19.

## D42 (in progress): The mint pass (#39)

**Ratified so far (2026-08-11):** `?` is minted as Try's punctuation-class
spelling — prefix modifier: `?F ≡ Try F`; `(?F)기 prices` is the row-error
idiom. Iconography: cross-language "may fail" association (Rust ?, optional
types); ASCII unclaimed; use-site frequency earns one character. Remaining
items (Fill/Skip vs ninth final, 샞 bins, Converge tier, naming language)
under discussion.

### D42 completed rulings (2026-09-05) — the ㅍ final, 깊/닢, the family walk

**The ninth quality final ㅍ (pieup, unreleased [p̚] as a final) = "absence-
aware / over the present."** Mnemonic, in the ㅈ-looks-like-a-pointer style:
ㅍ is a sieve — the absent fall through. Korean admits 27 finals; eight was
가로's choice, not a constraint. Consonant selection rationale: ㅋ rejected
(one stroke from ㄱ), ㅌ rejected (one stroke from high-traffic ㄷ — 닫/닽
proofreading trap), ㅎ rejected (incident #1's typo 랗 was CAUGHT because ㅎ
wasn't a quality final; minting it would retroactively legitimize
typo-shapes), clusters rejected (visual density). 깊/닢 resemble Korean
words ("deep", "leaf") — coincidental, permitted by the compositional law.

**Minted cells (both verifier-checked):**
- 깊 (gip) = ㄱ+ㅣ+ㅍ: map, elementwise, absence-aware — discharge absents
  with the value arg. Arity 2: `깊 0 data`. Replaces Latin Fill.
- 닢 (nip) = ㄴ+ㅣ+ㅍ: select, elementwise, absence-aware — keep the
  present. Arity 1 (`닢 data`) — the first arity-1 select final, noted.
  Replaces Latin Skip.
Latin Fill/Skip RETIRED (one spelling per operation). D22's policy slot
becomes `(+ @ 깊 0)백`; skip-aggregation is the composition `닫 (닢 x)`.

**The D40 objection dissolved, twice:** (a) markedness ≠ multi-token-ness —
one-final distinctions are the lattice's entire legibility model (잼/잰/잿
distinguish join semantics); a ㅍ in the slot IS the mark; (b) the feared
one-glyph skip-reduce CANNOT EXIST — reduce's final slot already carries the
aggregation kind (닫 is sum VIA final ㄷ), so sum-and-skip compete for one
slot. The grid enforces D40's explicitness structurally.

**The family walk (every family × ㅍ):** map 깊 / select 닢 MINTED. Reduce,
order, group DISPLACED (final slot carries operation kind; compositions are
the spelling: `닫 (닢 x)`; multi-key sort with presence key; discharge-
before-grouping — SQL's null-group noted as a deliberately-absent third
option). Lift, ref, combine ALREADY ABSENCE-NATIVE (D21/D22 keyed policies;
D38 lookups-return-Option; D21 join tagging). Scan, local = THE DOCUMENTED
GAP, amended: gap-preserving running aggregates and rolling-over-gaps are
NOT inexpressible (earlier overclaim corrected) — mapAccum ≡ compound-state
scan + projection (standard derivation; record accumulator {total, out},
project 의 out), and rolling-over-gaps has the prefix-sum trick (rolling
sum = cumsum diffs; mean-over-present = filled-cumsum diffs ÷ presence-
cumsum diffs) — but both are GATED ON BINDING PATTERNS (the step function
must dispatch on `some/`none binding the payload), making that session's
third pressure source. mapAccum GLYPH DECLINED on vocabulary-stratification
grounds: lattice syllables are the parallel bulk operations; mapAccum-class
ops are inherently sequential (APL's arbitrary-scan performance trap) —
glyphs for parallel bulk, words for the sequential escape hatch; ergonomics
revisited on usage evidence once binding patterns land. Shape: the
pad-with-`none unification question (manufactured cells born absent; 깊
then covers pad-fill compositionally) FLAGGED to §8 by name. Generate: 틒
(array of `none) empty until earned. Verifier registry gains ㅍ.

**Still open in #39 (discussion owed):** 샞 bins mint; Converge = word
ruling; Latin-stdlib naming ruling; (future thread: scan/local ergonomics
after binding patterns).

## D43: Fold order — left, for both reduce and scan (U1)

**Date**: 2026-11-27. **Status**: RATIFIED (founder: "semantically correct";
notation to be dealt with separately).

### 1. The question

When an aggregation's result depends on how its elements are grouped, which
grouping does Garo use? `-다 [1, 2, 3]` is −4 folded left and 2 folded right;
`÷다 [8, 2, 2]` is 2 or 8; `-라 [1, 2, 3]` is [1, −1, −4] or APL's [1, −1, 2].
The spec said two things: §3.4 points reduce at BQN's `´` (folds from the right)
and scan at BQN's `` ` `` (folds from the left), while §3.1 defines a scan's
output i as the aggregation of the first i elements, which forces one order for
both families. Open question U1 in the slice-1 example table.

### 2. Ruling

**Left fold for both families.** Reduce is `((x₁ f x₂) f …) f xₙ`. Scan's output
i is the left fold of the first i elements, computed with a running state. The
§6.2 correspondence (last of the scan = the reduce) then holds for every f, not
only associative ones.

**Scope.** Every operand whose result depends on grouping: bare forms with
non-associative primitives (`-다`, `÷다`, `-라`), bare forms with blocks
(`{x - y}다`, whose associativity the engine cannot know), and Float product
(달, 랄 — no affordable exact form exists, so this holds whatever #40 rules).
Int sums are unaffected (arbitrary precision: exact and associative).

**Excluded — pinned as tracker #40.** What the sum family means on Float
(닫, 랃, 당, and `+다` if a primitive `+` operand is read as 닫): a plain
left-folded Float sum, or the exact sum rounded once. Until #40 is ruled the
interpreter keeps refusing Float sums whose candidate readings disagree.

### 3. Why left — semantics over notation

- **Appends.** Ordered tables (D35) grow at the end. Under a left fold the
  newest element is outermost, so an append is one step, `new = f(old, xₙ)`,
  bit-identical to recompute even for Float — D30's oracle is met for free.
  Under a right fold the newest element is innermost and every append
  recomputes.
- **Batch scan cost.** A left scan reuses the previous output: O(n) for any f.
  APL's scan (right fold of each prefix) cannot reuse anything for a
  non-associative f: O(n²) — the "arbitrary-scan performance trap" D42 already
  cited when declining a mapAccum glyph.
- **Streaming and lazy pipelines (§1.5).** A left fold starts before the input
  ends, in constant memory; a right fold must reach the last element first.
- **Running state is a left fold.** Running balances, sessionization, D42's
  compound-state scan + projection, and the corrected map-reduce fusion law
  (tracker #54: start at 0, step with acc + F(y)) are all left folds.
- **Precedent in Garo's niche.** q/kdb, NumPy's ufunc reduce/accumulate,
  Python's `functools.reduce`, JavaScript's `reduce`.

The only force pointing right is notation: §14.2's right-to-left rule makes
`1 - 2 - 3` read as 1 − (2 − 3), so "insert f between the items" reads as a
right fold (APL's reasoning, and the source of §3.4's BQN analogy). Ruled
secondary to semantics.

### 4. Rejected alternatives

- **BQN's split (reduce right, scan left).** Contradicts §3.1; last(scan) ≠
  reduce for `-` and for Float sums.
- **Unspecified (engines may regroup).** D30 needs one answer per input; an
  engine has no license to regroup an operand it cannot prove associative.
- **Right for both, scan as reduce of each prefix (APL, J).** O(n²) scans,
  recompute on every append, whole-input buffering.

### 5. Consequences

- **Right fold idiom.** `foldr f xs = foldl (flip f) (reverse xs)`, so a right
  fold is spelled with existing machinery: `(-~)다 (삿 [1, 2, 3])` = 2
  (`x -~ y = y - x`; 삿 reverses the existing arrangement).
- **Sweep owed (SnS + mirror):** §3.4's analogy table gets a note (`F다` matches
  BQN's `f´` only for associative f; `+라` matches `` +` `` for every f); §6.2
  drops "where f is associative".
- **Example table (slice 1):** rows B8, B9, B13 and B16 become SPEC (−4, −4,
  [1, −1, −4], 2.0) once the interpreter folds left; rows F2 and S12 (Float
  sums) re-cite #40 instead of U1.

## D44: Laws are typed, levelled and checked; map-reduce fusion is an engine law (#54)

**Date**: 2026-11-27. **Status**: RATIFIED (founder: "that sounds like a good
proposal").

### 1. The question

§6.3's map-reduce fusion laws were false (#54): `닫 (F기 data) = F다 data` gives
14 vs 6 for F = ×~ on [1, 2, 3], the max line applies F to the accumulator, and
the general `reduce_g (map_f data) = reduce_{g ∘ f} data` does not type-check.
Underneath: the spec wanted equational reasoning — simplify a program before
running it — but wrote an equation whose cheap side has no Garo spelling, and
nothing checked it.

### 2. Ruling

1. **Every §6 law states its types and its level.** Types: which element types
   it holds for (Int exactly; Float only where checked). Level: *surface* —
   both sides are writable Garo; programmers and engines may substitute either
   for the other — or *engine* — stated in the engine section's own notation;
   it licenses an execution choice and is never a source identity.
2. **Admission by check.** No law enters the spec until it passes the
   reference interpreter's randomized check (`garo laws`) for every type it
   claims. Laws already in the spec without a check are provisional until
   checked.
3. **#54 resolved.**
   - Deleted: the sum equation and the general g ∘ f form.
   - Engine law: when a reduce consumes a map, the engine MAY run them as one
     loop. "May", because D30 keeps performance out of the semantic contract;
     a guarantee belongs to §16 (runtime). Its precise statement is a fold
     with a starting value — start at g's identity, step acc g F(y) — folded
     left (D43), so the single loop performs the same operations in the same
     order and results are identical, Float included.
   - Surface law (corrected max line): `닥 (F기 data) = F (닥 data)` for
     non-decreasing F and non-empty data. F runs once instead of n times.
   - §6.12's "Map-reduce fusion" row becomes the engine statement.

### 3. Why

Equations serve two readers. A programmer substituting by hand needs both
sides writable. An optimizer may use equations in its own internal language,
which has forms the surface lacks (GHC's fusion rules use `build`; SQL
optimizers rewrite into hash joins). Fusion is an optimizer equation; forcing
it into surface syntax picked the nearest-looking form, `F다`, which means
something else. A false equation is worse than none: an engine applying it
changes answers silently, and D30 requires every rewrite to give identical
results. Evidence beyond #54: §6.6's `닫 (A ++ B) = (닫 A) + (닫 B)` holds for
Int but fails for Float in about 23% of random cases under both #40 answers
(recorded under #40).

### 4. Rejected / deferred

- **Option B — a fold with a starting value as a surface primitive**, so the
  fusion law becomes writable. Not added to make a law printable; revisit only
  if programmers need it in their own programs — D42's deferred scan/local
  ergonomics thread. By D42's stratification it would be a word, not a glyph.
- **Option C — prepend the seed**, `{x + F y}다 (0 ++ data)`. Correct under
  D43 only when F returns the element type; a trick, not a law.

### 5. Consequences

- Sweep owed (SnS + mirror): §6.3 and §6.12 as above; a types-and-level tag on
  every §6 law; §6.6's sum distribution marked Int-only at the surface.
- Interpreter: add `garo laws` checks for the corrected max law and for every
  surface law slice 1 can express; Float law checks follow #40's ruling.

## D45: Slice-1 rulings — exact Float sums, empty lanes, count, division, Bool, retirements, shapes (#40, U2–U13)

**Date**: 2026-11-27. **Status**: DECIDED (agent, under the Garo Design
Principles; the founder delegated these rulings, including #40, on
2026-11-27, and may revisit any of them). Principle numbers below refer to
the slate-and-sprite doc "Garo Design Principles".

These close the open questions of the slice-1 example table
(`lean/examples/reduce-scan.md`), which now cites each item as D45.n.

1. **A Float sum is the exact sum of its elements, rounded once (#40).** Covers
   닫, 랃, 당 (through 닫 ÷ 담), and `+다`/`+라` (item 2). Product stays a left
   fold (D43).
   - Why: principle 5 (recompute is the oracle). An exact sum is associative,
     commutative and invertible, so an engine may maintain it by adding and
     subtracting deltas, split it across cores, or recompute it, and every
     strategy gives the same bits; a step-rounded sum makes
     (1e16 + 1) − 1e16 = 0 and breaks §6.10's delta maintenance. Principle 9
     (loud over silent): step rounding loses precision silently; the exact sum
     is the most accurate double there is. Principle 6: what an exact sum
     costs is a performance matter, below the semantics.
   - Cost accepted: an exact accumulator is slower than a plain loop (a small
     constant factor), and results can differ from NumPy or pandas in the last
     bit, Garo's being the correctly rounded one. Precedent: Python's
     `math.fsum`. The interpreter checks itself against `math.fsum` bit for
     bit (`tools/check-sums.py`).
   - Laws: §6.1's associativity and commutativity of sum now hold for Float
     and are checked. §6.6's `닫 (A ++ B) = (닫 A) + (닫 B)` stays Int-only at
     the surface (D44), because its right side rounds twice.
2. **A bare form whose operand is a primitive with a quality-final twin is that
   final.** `+다` is 닫, `×다` is 달, `⌈다` is 닥, `⌊다` is 단, and the same on
   scan. §3.4's law becomes a definition (principles 1 and 16: one meaning,
   one operation). A block is its own operation: `{x + y}다` folds left
   step by step (D43).
3. **An empty lane.** Sum 0, product 1, count 0: the true values. Max, min, mean,
   and a fold with a block are absent, for every element type.
   - Why: there is no true max of nothing. A stand-in (−∞, or a 0) would be a
     silent fill (principles 9 and 10, the disease D21 abolished). An error
     would halt any script that aggregates a retained empty group (D24 keeps
     empty buckets; D41 halts on the first error), and an empty group is an
     expected failure, which D38 §1 makes absence (principle 11).
   - §6.1's identity column (−∞ for max) stays an algebraic fact about seeded
     folds; it is not the result of an empty max.
4. **Count propagates absence, like every aggregation.** `담 [1, `none, 3]` is
   absent; `담 (닢 x)` counts the present elements. D40 §2 is in force (its
   stale "pending" status line is corrected above), and principle 12 (one
   absence rule everywhere) outranks §5.4's "structural" gloss by the
   tracker's precedence order. This reverses the slice-1 table's own
   proposal.
5. **Int ÷ Int is a Float**, so `7 ÷ 2` is 3.5 and the mean of Ints is a Float.
   §6.12's law 당 = 닫 ÷ 담 (a checked law) outranks §5.5's "returns the input
   type", which is amended: Float and Date means keep their type; an Int mean
   is a Float. Principle 9: integer division truncates silently. Precedent:
   APL, BQN, q, Python 3.
6. **Bool is not numeric.** No 0/1 coercion: `true + 1` and `닫 (x > 3)` are type
   errors; count the matches with `담 닉 3 x`. Principle 17 (explicit over
   inferred) and §5.3's class table outrank §5.1's gloss "also 0/1 in
   numeric context", which is removed. Bool stays ordered, false < true, so
   its max and min are "any" and "all".
7. **닺 and 랏 are retired** (#51). Each put a second meaning in the one final
   slot: 닺's ㅈ ("return the index") left the extremum unnamed, and 랏's ㅅ
   ("from the end") named no aggregation. Principles 2 and 4 (empty until
   earned); D42 displaced reduce + ㅍ for the same reason. Compositions cover
   both: a reverse scan is `삿 (랃 (삿 x))`; arg-max is the first entry of a
   descending grade.
8. **A shape mismatch is a `domain` error**, and so is a Float operation with no
   defined result (∞ − ∞, 0 × ∞: Garo has no NaN, which would spread
   silently). §17.3 defines `domain` as "a partial primitive outside its
   domain"; pointwise + on two lengths is exactly that. No new error kind
   (principle 16); the kind enum is non-exhaustive, so one can be added
   later without breaking a handler (principle 19).
9. **A scalar extends over any shape; nothing else does without a lift** (T1,
   #52). D13 rejected implicit broadcasting because several policies (extend,
   clip, tile, interpolate, strict) compete and one rule would hide the
   choice. For a rank-0 value no choice exists: it has no axes to clip, tile
   or interpolate. So §14.2's `F기 x + 1` stands, every other mismatch needs
   ㅂ, and lift + ㅣ ("scalar broadcast") would duplicate the implicit rule,
   so it stays empty until earned (principle 16).
10. **Interpreter syntax, not spec:** arrays are rectangular (a ragged literal
    is a type error; partitions and tables are their own kinds of value, so
    nothing needs nested arrays yet, principle 19); `[]` is an Int array
    (amended by D108: `[]` has no type yet, takes the type of what it meets,
    and reads as Int on its own); `-`
    glued to a digit where a value is expected is a negative literal;
    `` `none `` writes an absent element in tests.

Also settled by the precedence order (the tracker's "Proposed by precedence"
list, items 1, 2, 5, 6 and 8): #47 (§5.2 gains a ㅡ exception, rank n → 0),
#48 (the "square plus one" glosses become `{(x × x) + 1}`), #51 (item 7),
#50 (item 4), #52 (item 9). #53 (`=`'s three roles) is resolved by layer: in
an expression `=` is equality (§9.6); binding and enum declaration are
statement forms (principle 24, the layer fence).

Sweep owed (SnS + mirror, with the other families' decisions): §5.1 (Bool
gloss), §5.2 (ㅡ exception), §5.4 (count), §5.5 (mean type), §6.1 (Float
sum properties), §3.3 (닺, 랏 rows), §3.2 (lift + ㅣ cell), §3.4 and §7.8
(glosses), §17.3 (`domain` covers shape mismatches and NaN).

## D46: Map (ㄱ) — the final names one function, the vowel names its unit

**Date**: 2026-11-27. **Status**: DECIDED (agent, under the Garo Design
Principles, delegated 2026-11-27). Example table: `lean/examples/map.md`.

1. **The final names one function; the vowel says what it applies to.** 긱 is
   max(·, p), 긴 min(·, p), 긷 · + p, 길 · × p, with the value parameter p as the
   second argument (§3.3). On the dyadic vowels the second argument comes from
   the second array instead: 곧 A B is the addition table (ㅗ, every pair), 굳
   A B adds pairwise (ㅜ). This is §3.3's "same direction, different
   completeness" applied to the vowel, and it resolves ⚠2 (map + ㅗ/ㅜ are
   dyadic: two data arguments, `고f A B`). Principles 1–3.
2. **A unit's result takes the unit's place** (the one assembly rule in
   Axis.lean). A function returning a scalar per row gives one value per row:
   `{닫 x}가 m` is 닫 m and `{닫 x}거 m` is 덛 m, checked as a law. One
   returning a row of the same length keeps the shape; one returning a
   vector per element adds an axis. Results must share one shape (D45.10).
   §5.2's "map: n → n" holds when the function keeps its unit's shape.
3. **깃 flips values (negate numbers, NOT Bools) at every vowel.** §5.3's Flip
   class also lists Reverse for arrays, but reversing structure is shape's 맛
   and order's 삿; map never reverses (principle 16, one spelling per
   operation; principle 3, the family interprets the final).
4. **Normalize (ㅇ) and positions (ㅈ) are minted on ㅡ, ㅏ and ㅓ, not on ㅣ.**
   긍 normalizes the whole array, 강 each row, 겅 each column; 긎 numbers the
   flat array's elements 0, 1, 2…, 갖 each row's, 겆 each column's. On ㅣ the
   unit is one element: it has no spread to normalize and no position, so
   깅 and 깆 are unminted (principle 2: the meaning is the composition, and
   principle 4: a cell stays empty until a meaning composes). §3.3's map table
   listed them on the default vowel; by the precedence order, D39 outranks a
   table row. Normalize divides by the population σ, so the result has mean 0
   and variance 1 exactly; σ = 0 is a `domain` error (D45.8's kind for a
   partial primitive). "Enumerate" returns positions rather than (index,
   value) pairs, because ㅈ means "return indices, not values" (§3.3's
   conceptual thread) and a pair would mix element types; pair them with
   구 if needed.
5. **김 p replicates each unit p times as a new leading axis of the unit**
   (`김 3 [1, 2]` = [[1, 1, 1], [2, 2, 2]]); APL's flat replicate is 맏 of that.
6. **On ㅗ and ㅜ only the two-argument finals (ㄱ ㄴ ㄷ ㄹ) and the bare form are
   minted.** Flip, normalize and positions take one argument; replicating by
   a second array would be ragged; a pairwise fill (SQL's COALESCE) would
   compose but stays empty until a program needs it (principles 4, 19).
7. **Function operands** (§4, needed by the map examples): `f~` flips a dyadic
   function's arguments and duplicates a monadic one's (`×~ x` = x × x), and a
   function term applied to an expression on its right is monadic
   application. Math symbols have no monadic meaning (`- 3` is a type error;
   negate is 깃).

Keyed (ㅐ) and grouped (ㅔ) map arrive with the group family.

## D47: Select (ㄴ) — the final names a criterion on each unit

**Date**: 2026-11-27. **Status**: DECIDED (agent, under the Garo Design
Principles). Example table: `lean/examples/select.md`.

1. **The final names a criterion on each unit**, as §3.3 lists: 닉 p above p,
   닌 p below p, 닏 p running sum through the unit below p (amended by D110: the
   leading units while it stays below p), 닐 p running
   product below p, 닝 p within p population σ of the mean (σ as in D46.4),
   닢 present, `F니` where F returns true. Strict comparisons, as §3.3 writes
   them (`x > arg`, `running sum < arg`).
2. **님 p keeps the first p units** — at most p, like SQL's LIMIT and pandas'
   `head`. §3.3's "sample" would be random, and a random result is not a
   function of the ground state (D30, principle 5; tracker #42 half, #55).
   Accepts the "Proposed by precedence" item 7's 님 half. Drop (skip the first
   p) still has no seat; it composes as positions-then-pick once ref (ㅇ)
   picks by index vectors.
3. **닞 returns the positions of the true elements of a Bool vector** (APL's ⍸,
   NumPy's `nonzero`). ㅈ means "positions, not values" (§3.3), and the
   criterion is the element itself, as 닢's is "present". §3.3's `닞 pred
   data` passes a function as a value parameter, a form D14 does not have
   (function operands are glued on the left; principle 31's slot rule).
4. **닛 is unminted.** ㅅ would flip the criterion, but a complete syllable
   carries none to flip, the same strain as 랏 (D45.7). Complement inside a
   block: `{깃 (x > 3)}니`. Principles 2, 4.
5. **An absent criterion is a type error.** `닉 3 [1, `none]` must first say
   what the absent element means (`닢` skips, `깊` fills). SQL's WHERE drops
   such rows silently; Garo makes the choice visible (D40: Option must be
   discharged with a visible word; principles 9, 10).
6. **Units stay rectangular.** ㅣ selects elements of a vector; ㅏ and ㅓ select
   rows and columns of a matrix. Comparison and running criteria need a scalar
   unit, so on ㅏ/ㅓ only the bare form (one Bool per row), 남/넘 (the first p
   rows or columns) and 낲/넢 (rows or columns with no absent cell, pandas'
   `dropna`) are minted. ㅡ (keep or drop the whole array) is §3.2's "~ niche"
   and stays empty until earned. Selecting elements of a matrix with ㅣ is a
   type error rather than a silent flatten (principle 17).

Keyed (ㅐ, SQL WHERE IN) and grouped (ㅔ, HAVING) select arrive with the group
family.

## D48: Order (ㅅ) — stable sorts, one reverse, the ascending grade, keyed sorts

**Date**: 2026-11-27. **Status**: DECIDED (agent, under the Garo Design
Principles). Example table: `lean/examples/order.md`.

1. **Sorts are stable.** 산 puts the least first and 삭 the greatest first, and
   equal elements keep their original order in both, which §9.17.5's
   composition of sorts requires. So 삭 x = 삿 (산 (삿 x)), not 삿 (산 x), when
   there are ties; checked as a law.
2. **삿 is the one reverse**: it reverses the existing arrangement within each
   row (ㅏ), each column (ㅓ) or the flat order (ㅡ). §3.3 also gives shape's 맛
   "mirror / reverse along axis", a second spelling of the same operation
   (principle 16); shape's ㅅ becomes transposition (D49).
3. **샂 is the ascending grade**: the positions that would sort the unit,
   stably (APL's ⍋, NumPy's argsort). Unlike 닺's "index of the extremum"
   (D45.7), "the sort indices" has one reading, because a sort without a
   direction means least first in every precedent. A descending grade of
   numbers is `샂 (깃 x)`.
4. **The bare form sorts by a comparison**: `F사` puts x before y when F x y is
   true. The result is defined as a stable insertion under that relation, so
   it is one value even for a comparison that is not a consistent order (D30).
   A primitive with a twin is that final (D45.2's rule): `<사` is 산, `>사`
   is 삭.
5. **Sorting compares values, so an absent element is a type error**; its place
   (first, last) is a policy the program writes (principles 9, 10; D42's
   "multi-key sort with a presence key"). 삿 compares nothing and reverses
   absent elements with the rest.
6. **The keyed sorts 샌 k d and 색 k d are minted** (§19.1 item 2's
   verifier-checked candidates for §3.2's "sort by key ✓" cell, ascending and
   descending by key), with `F새 k d` for a comparison on the keys. The keys
   are a vector with one key per item of d (its major cells: a matrix's rows
   move together); a length mismatch is a `domain` error (D45.8). Sorting a
   table by a column arrives with tables.
7. **ㅣ, ㅗ, ㅜ are invalid** (§3.2), the finals ㄷ ㄹ ㅁ ㅇ are §3.3's "—", and ㅍ
   is displaced (D42).

## D49: Shape (ㅁ) — pad with absence, exact extents, 맛 is transposition

**Date**: 2026-11-27. **Status**: DECIDED (agent, under the Garo Design
Principles). Example table: `lean/examples/shape.md`.

1. **The final names the change; the vowel names the axis.** 막 p pad to p, 만
   p trim to p, 맏 merge two axes, 맘 p tile p times, 맛 transpose, 망 dims split
   the axis into dims (§3.3's table). ㅏ acts on the last axis (merge and
   transpose: the last two), ㅓ on the first (the first two), and ㅡ reads the
   array as its flat run of elements (§3.2: "whole extent / flattened"): 믇
   flattens, 믕 dims reshapes the flat elements, 믁/믄/믐 pad, trim and tile the
   flat run, 믓 reverses the order of all axes. Principles 1–3.
2. **Padding adds absent cells.** This decides the question D42 flagged to §8
   ("shape's ㅍ: pad-with-`none, the deliberate unification of
   manufactured-cell fill with absence"). A padded 0 is a manufactured value
   that reads as data, the silent fill D21 abolished (principles 9, 10);
   `깊 0 (막 p x)` writes zero padding visibly. So shape needs no ㅍ syllable.
3. **Extents are exact.** Pad cannot shorten, trim cannot lengthen, a split or
   reshape must use every element. Each is a `domain` error (D45.8's kind),
   not a silent no-op and not APL's ⍴, which cycles elements to fill a shape
   (principle 9).
4. **맛 is transposition.** §3.3's "mirror / reverse along axis" is order's 삿
   (D48.2, principle 16). Transposition is the structural flip no other cell
   provides; on a vector, 맛 is a type error (one axis, no pair to swap) and
   믓 is the identity.
5. **No syllables for unsqueeze, squeeze, or the bare form.** §3.2 ⚠4 asked
   whether unsqueeze/squeeze need a final: they need nothing, since adding a
   length-1 axis is a split (`망 [1, n] x`) and removing one is a merge
   (`먿 m`), so ㅗ and ㅜ stay unminted (principles 4, 16). The "~" cells ㅐ and
   ㅔ stay empty until earned. The bare form 마 permutes named axes, which is
   §8's design: `unresolved`.
6. **Interpreter syntax:** `(4, 8)` is a short vector literal, as §3.3 writes
   `망 (4,8) matrix`.

## D50: Ref (ㅇ) — pick the nth of every lane; absent when outside; lookup by key

**Date**: 2026-11-27. **Status**: DECIDED (agent, under the Garo Design
Principles). Example table: `lean/examples/ref.md`.

1. **Picking position n along an axis takes the nth element of every lane
   along that axis** (Axis.lean's lanes, the same units reduce collapses).
   So 엄 n m is row n (each column gives up its nth element), 암 n m is column
   n, 음 n x is the nth element of the flat run, and ref agrees with reduce,
   scan, map and order about what a vowel means (principle 3). Positions start
   at 0 (§3.1: `튿 10` = [0..9]).
2. **A vector of positions gathers** (APL's select), and the positions' shape
   takes the axis's place (D46.2's assembly rule): `엄 [2, 0] x` = [x₂, x₀],
   `엄 [1, 0] m` swaps two rows. Laws: `엄 (샂 x) x` = 산 x, and arg-max is
   `엄 0 (샂 (깃 x))` (D45.7). D47's "drop" composes: `엄 (닉 1 (긎 x)) x`
   drops the first two.
3. **A position outside the array gives absence.** A lookup that finds nothing
   is an expected failure, and D38 §1 makes those absence ("lookups return
   Option"). Negative positions are outside: no counting from the end
   (principle 17, explicit over inferred).
4. **앰 q k d looks q up among the keys k** (§3.2's "lookup by key ✓"): the item
   of d (its major cell) whose key equals q, absent if none does; q may be a
   vector of queries. Keys must be unique, since a repeated key makes the
   lookup ambiguous (`domain`, principle 9), and there must be one key per
   item (D45.8).
5. **임 is unminted**: an element is not a lane, so it has nothing to pick
   from, and "index per element" (§3.2's ㅣ cell) is what a vector of
   positions already does (principle 16). The bare form, "project / access by
   function f", is field access on tables and arrives with them; ㅔ (pick from
   each group) with the group family. ㄱ and ㄴ stay deleted (D15); the other
   finals are §3.3's "—".

## D51: Generate (ㅌ) — positions along an axis; randomness enters as data

**Date**: 2026-11-27. **Status**: DECIDED (agent, under the Garo Design
Principles). Example table: `lean/examples/generate.md`.

1. **The final names what fills the array; the vowel names the pattern's
   axis.** 특 dims ones, 튼 dims zeros, 틈 n the n×n identity, 틀 (r, n) the n
   powers 1, r, r², …, 튿 dims the positions 0, 1, 2, … in row-major order,
   and `F트 n` F of each position (§3.3's table). A count is a one-axis shape.
   On ㅏ and ㅓ the positions run along one axis, numpy's `indices`: 탇 [2, 3]
   numbers each row 0, 1, 2, 턷 [2, 3] each column (§3.2's "trailing / leading
   axis pattern"). Laws: 튿 = 긎, 탇 = 갖, 턷 = 겆 of a zero array, so generate
   and map agree on what a position is.
2. **A fill has no axis pattern**, so ones, zeros, the identity and powers are
   minted on ㅡ only; ㅗ's "outer-product structure (identity matrix)" is the
   same meaning as 틈 and is minted once (principles 4, 16).
3. **틍 (random) is unminted, and randomness enters as data** (tracker #55). A
   random result is not a function of the ground state, which D30 requires
   of every value (principle 5). The boundary doctrine (D29 §4, principle 28)
   already says how outside sources come in: through ground tables, where
   they are recorded facts. A random stream is such a source; recorded, the
   oracle can replay it. Seeded generation inside the language would need
   one specified generator for every engine; it stays empty until earned
   (principle 19).
4. **ㅣ ("a single scalar") and ㅔ are "~" niche and stay empty; ㅐ (key-value
   pairs) waits for tables; ㅜ is invalid** (§3.2).

## D52: Local (ㅎ) — trailing windows, absent until a window is full

**Date**: 2026-11-27. **Status**: DECIDED (agent, under the Garo Design
Principles). Example table: `lean/examples/local.md`.

1. **Output i aggregates the window of w elements ending at i**, along each row
   (ㅏ) or down each column (ㅓ). This keeps the shape, as §5.2 states for local
   (n → n), and uses only the past, as a moving average over time does
   (pandas' `rolling`, the finance convention §3.1 cites).
2. **Where the window is incomplete, the output is absent.** The first w − 1
   positions have no full window. Aggregating a shorter window would answer a
   different question silently (a mean of 2 under the name "the mean of 20"),
   and a fill value would be invented data (principles 9, 10). An incomplete
   window is an expected failure, which D38 §1 makes absence; `깊 0` fills it
   and `닢` skips it, visibly.
3. **The finals and the bare form are reduce's**, with D45's rules: exact sums,
   left folds, absence inside a window propagates. Laws: `핟 1 x` = x, `항 w x`
   = `(핟 w x) ÷ w`, and a window as long as the array ends in the reduce.
4. **The 2D window (ㅗ, §3.2 ⚠3) and the flat window (ㅡ) are "~" niche and stay
   empty until earned.** When earned, the 2D window takes (h, w) as its one
   parameter, which answers ⚠3's "two window sizes". ㅅ and ㅈ are §3.3's
   "—"; ㅍ is D42's documented gap. Keyed and grouped windows come with the
   group family.

## D53: Lift (ㅂ) — the vowel aligns ranks, the final aligns lengths

**Date**: 2026-11-27. **Status**: DECIDED (agent, under the Garo Design
Principles). Example table: `lean/examples/lift.md`.

1. **Alignment is two independent questions, one per slot.** The vowel says
   which axes correspond when the ranks differ: ㅏ aligns from the right (a
   vector meets a matrix's last axis, NumPy's rule), ㅓ from the left (the first
   axis, APL's). The final says what happens when corresponding axes have
   different lengths (§3.3's policies): ㄱ extend pads the shorter with absent
   cells (as 막 pads, D49.2), ㄴ clip trims the longer, ㄷ tile repeats the
   shorter (it must divide the longer: exact extents, D49.3), ㅁ strict is a
   `domain` error, ㅇ interpolate resamples the shorter linearly with the
   endpoints kept. Principle 1: two dimensions of variation, two slots.
2. **Only an axis one side lacks is broadcast.** A vector's missing row axis
   repeats across the rows. A real axis of length 1 follows the policy like
   any other; NumPy's implicit stretching of length-1 axes is the silent-bug
   class D13 rejected (principle 17). Tile stretches one visibly.
3. **After aligning, the operand applies to aligned pairs** (map's 구), so lift
   is "align, then zip", and every lift syllable is open (§3.3: "lift finals
   are never complete on their own").
4. **The policies are spelled on ㅏ and ㅓ, not on §3.3's ㅗ.** ㅗ means outer
   (every pair) in every family (§3.2, D39), and an outer combination needs
   no alignment: it is map's 고 (D46.1). By the precedence order, D39 and the
   uniform-vowel rule (principle 3) outrank the lift table, so §3.3's
   복/본/볻/봄/봉 become 박/반/받/밤/방 (from the right) and 벅/번/벋/범/벙 (from
   the left), and lift + ㅗ is unminted (principle 16). This resolves the
   tension in the table, whose own example (`+복 matrix vector` = "extend
   vector to match matrix, then add") is right-aligned broadcasting, not an
   outer product.
5. **The bare form 바 is unminted.** With the final empty there is no policy,
   and a policy passed as a function would be a second function operand,
   which D14's one-function-operand invariant forbids (principle 33). Lift +
   ㅣ is empty until earned (D45.9: scalars already extend); ㅡ, ㅜ and ㅔ are
   "~". The keyed merges 백/밴/뱀 (D22) arrive with keyed values.

## D54: Reduce + ㅜ — the inner product 둗 (§3.2 ⚠1)

**Date**: 2026-11-27. **Status**: DECIDED (agent, under the Garo Design
Principles). Rows in `lean/examples/reduce-scan.md`, section I.

§3.2 ⚠1 asked how a reduce takes two arguments. **둗 A B is the inner product**:
A's last axis is contracted with B's first, each output being the sum of the
products along them. Two vectors give their dot product, two matrices their
matrix product (`+.×`). The syllable is complete and dyadic: reduce
(collapse) × ㅜ (inner: pair two arrays and contract) × ㄷ (additive: the
sum); the pairing is the product because that is what an inner product is.
The sum is exact (D45.1). The contracted lengths must match (D45.8).

Only 둗 is minted on ㅜ. Another reduction (max of products) or another
pairing (the tropical max-plus product) would need a second function, and a
bare form `F두` would need two function operands, which D14 forbids
(principle 33). They stay empty until earned (principle 4). Laws: `둗 a b` =
`닫 (a × b)`, and `둗 m (틈 c)` = m.

## D55: Tables in the expression layer — rows are units, projection is ref's bare form

**Date**: 2026-11-27. **Status**: DECIDED (agent, under the Garo Design
Principles). Example table: `lean/examples/tables.md`.

1. **A table's units are its rows**, the records it is a collection of (§1.2,
   §2.2). So the elementwise vowel ㅣ acts on rows: `{x.status = `shipped}니 t`
   keeps rows (§9.6's own example), `님 n t` the first n, `닢 t` the rows with
   no absent cell (D47.6's dropna, for tables). A block over a table's rows
   receives each row as a record with fields (`x.amount`).
2. **Projection by a function is ref's bare form**, `{x.name}어 t`: F of each
   row, stacked (§3.3's "bare: project / access by function f"). On an array
   the same job is map's (기 per element, 가 per row), so 어 on an array is a
   type error rather than a second spelling of map (principle 16).
3. **엄 picks rows and 샌/색 sort them.** One position gives a record, a vector
   of positions a table, and a position outside gives a row of absent cells
   (D50.3). A keyed sort of a table takes one key per row (D48.6).
4. **`x[i]` indexes along the leading axis** (§6.7: `data[샂 data]` = 산 data,
   `data[닞 pred]` filters), for arrays and tables; it is 엄 written as
   indexing. Indexing by a partition gives value groups (D56).
5. **A table literal's columns are arrays of one length** (§2.2), written
   `Table {name: [..], …}`; a scalar column is a type error and a length
   mismatch a `domain` error.

Interpreter notes: the evaluator carries a datum (an array, table, record,
partition or value groups); none needs a nested array (D45.10). Example
tables gain FIXTURE rows, `name := expr`, so rows can share a table.

## D56: Group (ㅊ) and the keyed (ㅐ) / grouped (ㅔ) vowels

**Date**: 2026-11-27. **Status**: DECIDED (agent, under the Garo Design
Principles; items 7 record founder rulings from the D42 mint pass). Example
table: `lean/examples/group.md`.

1. **Partitions keep first-appearance order** (D35; resolves #44, keyed output
   row order), and an absent key is a type error: discharge it before grouping
   (D42 rejected SQL's null group; principle 10). 첮 key d groups by a key per
   row, 칮 d by the values themselves (group + ㅣ: "group by element value"),
   첟 p d into sessions (a new group when adding the next value would push the
   running sum past p), 첨 n d into n equal-count chunks in order, 첫 d into
   runs, 청 n d into n equal-frequency bins by rank. The numbered modes key
   their groups 0, 1, …; chunks and bins keep all n groups, empty ones too,
   since their key set comes from n (D24's rule for typed key sets). Group +
   ㅐ would be 첮 again (principle 16), and the bare form stays retired (D17).
2. **One value per group comes back as a table {key, value}**: grouped and
   keyed aggregation (덷, 댇, …), `F게`, `F개`, and 엠. This states the output
   schema (principle 15; resolves #43, keyed output had no column names). A
   {key, value} table is the keyed series the keyed merges take.
3. **One value per row comes back aligned to the rows**: running aggregates
   (렏, 랟), windows (헫, 핻) and sorts within groups (섹, 센).
4. **Grouped forms consume value groups, `col[p]`** (§6.7). A partition holds
   positions only, so `덷 p` is a type error; counting needs no values, so
   `뎀 p` counts each group (§6.7: 댐 key t = 뎀 (첮 key t)).
5. **Keyed forms are the fused shorthand**, keyed_f key data = grouped_f
   (data[첮 key data]) (§6.7), implemented as exactly that and checked as a law
   for every aggregation final. `F개 k d` applies F to each (key, group), the
   operand §3.2 types `Key → Group → r`. `F네 g` keeps groups (SQL's HAVING),
   `F내 k d` keeps the rows whose key passes F.
6. **The keyed merges 백 / 밴 / 뱀** (D22) align two {key, value} tables: the
   union of keys (a key one side lacks pairs with absence, D21's tagging),
   the shared keys, or strictly equal key sets (`domain` otherwise); keys in
   left-major order, A's then B's new ones. D22's sum-merge is
   `{(깊 0 x) + 깊 0 y}백 a b`, or `(+ @ 깊 0)백` once `@` is implemented.
7. **Founder rulings from the D42 mint pass, recorded:** 첨 n is n equal-count
   chunks; 싲 bounds x (order + ㅣ + ㅈ) is each element's bin among ascending
   boundaries, a boundary belonging to the bin it opens (D35's left-closed
   rule), so boundary bucketing is 싲, then an enum decode, then 첮.

## D57: Combine (ㅈ) — joins name their key; the finals are unmatched-row policies

**Date**: 2026-11-27. **Status**: DECIDED (agent, under the Garo Design
Principles). Example table: `lean/examples/combine.md`.

1. **A join names its key: `잼 `cust A B`.** §9.4.2 requires an explicit key (no
   implicit name matching; principle 17). The sentence layer gives it with 로;
   in the expression layer it is the value parameter, a symbol naming a column
   both tables have (SQL's USING), written prefix like every syllable with a
   parameter (§3.3's arity pattern). §3.3's infix `A 잼 B` has no slot for a
   key, so it is not an expression-layer form. Joins on differently named key
   columns once had to rename one first; D66 lets the parameter be a pair.
2. **A join keeps both sides' columns and the key once** (§9.4.4: "it never
   resolves anything"): key, A's other columns, B's other columns. The same
   name on both sides is a type error; a silent rename would hide which side a
   column came from (principle 9).
3. **Rows are left-major** (D35: "joins are left-major"): each A row in order
   with its matches in B's order; a right or full join appends B's unmatched
   rows in B's order. A side without a partner is absent-tagged (§9.4.5, D21).
   An absent key is a type error, as in grouping (D56.1).
4. **The ㅐ finals are D21's policies**: 잼 inner, 잰 left, 잭 right, 쟁 full
   outer, 잿 anti (A's unmatched rows with A's columns; semi-join stays with
   relative clauses, §9.4.5), 쟂 index pairs as a table {left, right} of
   matched positions (the ㅈ loop, §6.7). The bare `F재 A B` keeps the pairs of
   rows (records) for which F is true. Laws: |잰| = |잼| + |잿|, |쟁| = |잰| +
   |B 잿 A|, |A 잰 B| = |B 잭 A| (§6.8's mirror), |쟂| = |잼|.
5. **The other structures reuse a policy final only where a policy means
   something** (principles 2, 4). Cross join (ㅗ) has no unmatched rows, so
   only 좀 (every pair) is minted; a filtered cross join is 재. Zip by
   position (ㅣ) has unmatched rows when the counts differ: 짐 requires equal
   counts, 진 keeps A's rows, 직 B's, 징 both, absent-padded. Concatenation
   (ㅡ, UNION ALL) can disagree on columns: 즘 requires the same columns and
   also concatenates arrays (items of one shape, types unified), 증 takes the
   union of columns, a column one side lacks being absent there. §9.4.3 wrote
   these bare (`조`, `지`, `즈`), but a bare form takes a function operand
   (§3.4), so the complete forms carry their policy final. ㅏ, ㅓ and ㅔ stay
   empty until earned; ㅜ is deprecated (D21).

## D58: Function operands — derived syllables, @, compose, trains; the last empty cells

**Date**: 2026-11-27. **Status**: DECIDED (agent, under the Garo Design
Principles). Example table: `lean/examples/combinators.md`.

1. **A syllable with its operand and parameters is a function of its data**
   where a function is expected: inside parentheses and after `@` or `.`
   (`(깊 0)`, `(긱 0).닫`, `(+고)`). At the start of an expression a syllable is
   applied (§14.4). A syllable that takes no data (generate) is a value once
   it has its parameter, so `(튿 3)` is [0, 1, 2].
2. **`F @ G`** applies G to each argument, then F (§4.4, §5.6's type); **`F.G`**
   is F then G (§4.2, D19's "then"; value.Function stays illegal); **`(F G)`**
   is F of G and **`(F G H)`** is (F x) G (H x), longer trains nesting from the
   right (§4.3, BQN). These make the spec's own examples run as written:
   D22's `(+ @ 깊 0)백`, §4.5's `Avg = (닫 ÷ 담)`, §5.6's `(긱 0).닫`.
3. **Parentheses holding only functions are a function**; anything else in them
   makes them an expression.
4. **The last two cells that waited for tables are now decided empty**: generate
   + ㅐ ("key-value pairs": a {key, value} table is a literal or a keyed
   aggregation), and ref + ㅐ's bare form (lookup by key is 앰, projection by
   a function is 어, D55). Both are empty until earned (principle 4). No
   cell of any family is left `unimplemented`; named functions need a
   declaration, a statement (§7), outside the expression layer this
   interpreter covers.

## D59: Set operations on combine + ㅡ — union, intersect, except on distinct rows

**Date**: 2026-11-27. **Status**: DECIDED (agent, under the Garo Design
Principles). Rows in `lean/examples/combine.md`, section U.

§9.12 lists set operations on combine + ㅡ that D57.5 did not cover. **즏 is
union (ㄷ additive), 즌 intersection (ㄴ toward fewer), 즛 difference (ㅅ
complement)**, each on distinct rows in first-appearance order (D35), with
both sides needing the same columns, as 즘 does. §9.12 spelled except 즑,
whose final ㄺ is not a quality final, so the syllable is off the lattice
(principle 2); ㅅ is combine's complement final already (잿, the anti-join).
An absent cell is a type error, as in grouping and joins (D56.1, D57.3): rows
compare whole, and absence has no equality. 즘 (UNION ALL) and 증 (the union
of columns) are unchanged. Applied to the spec's §9.12 with the sweep, which
also gave §9.4.3's table the complete forms 좀, 짐, 즘 (D57.5).

## D60: Review fixes — the sign of a zero sum, exact Int division, negative literals by position

**Date**: 2026-11-27. **Status**: DECIDED (agent, under the Garo Design
Principles), after an opposite-provider review of PR #1138 found nine
defects, all reproduced and fixed. Three of the fixes needed a ruling the
earlier decisions left implicit:

1. **An exact sum has no signed zero**: `닫 [-0.0]` is 0.0, as Python's
   `math.fsum` gives. The exact sum is an integer count of units (D45.1), and
   an integer zero has no sign. A single IEEE operation keeps IEEE's sign
   (`-0.0 + -0.0` is -0.0). This was decided by the arithmetic before it was
   decided by anyone; it is now a table row.
2. **Int ÷ Int is the double nearest to the exact quotient**, rounded once
   (D45.5 made it a Float; this says which Float). An exact zero quotient is
   0.0, as in item 1 (`0 ÷ -5` is 0.0, where IEEE and Python give -0.0); a
   nonzero quotient too small for a double keeps its sign (`-1 ÷ 10⁴⁰⁰` is
   -0.0). Converting each side to a
   Float first rounded twice and overflowed for Ints past the largest double,
   so 10⁴⁰⁰ ÷ 10⁴⁰⁰ gave NaN, which D45.8 forbids. Checked bit for bit
   against Python's correctly rounded `int / int` (`tools/check-quotients.py`).
3. **A negative literal is decided by position** (D45.10 says "where a value is
   expected"): `-` glued to a number is a literal in a value position (`긷 1
   -2` adds −2) and a subtraction after a value (`5 -1` is 4). The lexer had
   approximated this from the previous token alone.

The other six findings were implementation bugs against decisions already
made: session sums rounded through Float (D56.1, now 닫's exact sum); scan and
fold results mixing Ints and Floats in one array (§5.3, now unified); set
operations comparing flattened cells instead of whole rows (D59); zero
replication losing the unit's shape (D46.5); keyed count rejecting a table
(§6.7: 댐 key t = 뎀 (첮 key t)); one position into a table giving a table
instead of a record (D55.3–4).

Swept (SnS + mirror, hash-checked): §5.1 gains item 2, §6.1 item 1. §5.7's
aggregation signatures said `{key, total}` and typed the grouped form's input
as a raw partition, and §6.7's general law passed the partition itself; all
three now follow D56.2 and D56.4–5. Item 3 is interpreter syntax, as D45.10
is, so the spec does not carry it.

## D61: The semantic core — every cell is a term over positions and four data operations

**Date**: 2026-11-27. **Status**: DECIDED (agent, under the Garo Design
Principles; the founder asked for a core every family is built on). Code:
`lean/Garo/Core/`. Spec: §3.7.

1. **Two layers.** L1 computes positions and never moves a value: the grade,
   where, the partitions, lookup, bins, and the row pairs of joins, zips and
   cross joins. L2 moves values: gather (absent outside, D50.3), each (the
   vowel's units and their assembly, once for every family), pairs,
   aggregate along a relation (all, prefix, window), and concatenation.
2. **Every minted cell is one term** over these, written in its family's
   file, with one evaluator. The vowel enters a term only as its units and
   the final only as a role (a monoid, an order, a criterion, a policy).
3. **The table is checked.** `garo cells` prints every cell's term; check.sh
   fails if two cells share one (principle 16, "one spelling per
   operation") or if a term differs from the reviewed `lean/cells.txt`.
4. **D39 is measured, not asserted.** With the vowel's own parts erased, 21
   finals still change their term with the vowel, each by a recorded
   decision (the table in §3.7). One did not have a reason: 튿 used iota
   while 탇 and 턷 numbered each lane of ones, so 튿 now has their term.

Accepted cost: the term layer and its evaluator are new code (about 330
lines), so the interpreter grew from 3,872 to about 4,300 lines while the
family files shrank from about 1,850 to 790. The gain is that each family is
its cell table plus a desugaring a reader can check line by line.

## D62: The data model — a table is Garo's dataframe

**Date**: 2026-11-27. **Status**: DECIDED (agent; scope set by the founder:
arrays, matrices and dataframes in this pass, records as documents, sum types
and versioning later). Spec: §2.2.

1. **A table is n ordered rows and an ordered list of typed columns;**
   column c is an array whose leading axis is the rows,
   `Array[(n) ++ s_c] t_c`. The schema is the ordered (name, element type,
   cell shape) list; a flat table has scalar cells.
2. **After the dataframe algebra (Petersohn et al.), with three
   differences:** no row labels (a row's identity is its position, and keys
   are ordinary columns, D35, D57.1); declared column types, so schemas are
   known without the data (D64); a cell may have a shape, arrays staying
   rectangular (D45.10).
3. **A table has two axes:** the rows (leading, by position) and the columns
   (trailing, by name). A record is one row; a key-value series is a table
   {key, value} with distinct keys (D56.2, D22); a partition holds row
   positions (D17).
4. **Whether a column may be absent is part of its type** (amended
   2026-11-27, after reading Acadia, which types an optional column
   `Maybe t`): `t` or `Absent t`, D21's Option-style variant. Outer joins
   (the side with no partner), padding, a missed lookup and a pivot's empty
   pairs give `Absent t`; 깊 fills it, and 닢 (a column) or 낲 (a table's
   rows) drops it.

## D63: The vowels on a table are their meaning on a matrix

**Date**: 2026-11-27. **Status**: DECIDED (agent, under principles 1, 3 and
the at-risk A6). Supersedes D55.1 (a table's units for select are its rows on
ㅣ) and D55.2 (어 is F of each row). Spec: §2.2.1, §2.2.2.

1. **ㅣ each cell, ㅏ each row (as a record), ㅓ each column (as an
   array), ㅡ every cell row-major; ㅐ ㅔ group rows by a key.** ㅏ and ㅡ need
   one shared column type when the family needs the row, or all cells, as an
   array.
2. **So a flat table whose columns share a type is a matrix with names:**
   every syllable means the same on both, and results keep the names (a
   reduction down the columns gives a record, `덛 t`).
3. **The other reading was rejected:** a table as a vector of records (kdb+'s
   view, and §2.2's old wording) makes `닫` give row sums on a matrix and
   column sums on the same numbers as a table, since it would fold the
   records field by field. Every lane-wise syllable would flip its axis
   across the matrix–table correspondence, which principle 1 (compositional
   predictability) and principle 3 (one meaning per slot) forbid.
4. **Consequences:** select keeps a table's rows with ㅏ (나, 남, 낲), as it
   keeps a matrix's rows (D47.6), and 니 on a table is a type error; F of each
   row is map's 가, so 어 is unminted; 암 picks columns by position or by name,
   and a vector of them is a projection.
5. **The grouped forms on a table** (amended 2026-11-27): a table's value
   groups are its groups of rows, each a sub-table, and `F게` gives one row
   per group: the key and F's record fields when F returns a record, or
   {key, value} when it returns a value. So several aggregates per group are
   one grouped map, `{Record {total: 닫 x.amount, top: 닥 x.amount}}게
   orders[p]`, SQL's `SELECT k, SUM(a), MAX(a) … GROUP BY k` and §9.8.2's
   pattern. Precedent: Acadia composes reducers (`Reducer.map2 Range (min .h)
   (max .h)`) for the same result.

Accepted cost: the spec's row filters change from 니 to 나 (§9.6, swept), and
the interpreter's table rows in `examples/tables.md` (T3–T5, T13) change in
Phase C. Reversible until Phase C implements it.

## D64: The schema rule — an output schema never depends on the data

**Date**: 2026-11-27. **Status**: DECIDED (agent, under principle 15; resolves
§9.17.7's consequence 2). Spec: §5.7.

1. **Every operation computes its output schema from its inputs' schemas and
   its parameters' values,** never from the data. §5.7 gives each
   operation's schema.
2. **What would break the rule is refused:** selecting columns by a predicate
   on their values (`F너 t`, `넢 t`), and pivoting over a key that is not an
   Enum or a Bool. Selecting by position or by name is allowed, because the
   parameter states the schema.
3. **The schema says which columns may be absent** (D62.4): 잰 잭 쟁 for the
   side without a partner, 막 and 먹, 앰, and the pivots make `Absent t`;
   깊 makes a column present.

## D65: Wide and long — pivot and unpivot on shape + ㅐ

**Date**: 2026-11-27. **Status**: DECIDED (agent; mints three cells of the
"~ reshape by key" row §3.2 reserved). Spec: §2.2.3.

1. **맴 (r, c, v) t pivots,** strict (two values for one pair are a `domain`
   error); **`F매 (r, c, v) t`** folds a pair's values with F, left to right
   (D43). Rows in the row key's first-appearance order (D35); one column per
   declared value of the column key, which must be an Enum or a Bool (D24,
   D64); absent where a pair has no value (D21).
2. **맷 (r, c, v) t unpivots:** the row key stays, the other columns (one
   shared type) become rows in row-major order, their names as Syms in the
   new key column. On an array of rank k, 맷 takes k + 1 names and gives each
   element's positions and value: the long form of §2.2.2.
3. **The three names come in one parameter** (principle 33). ㅁ is strict,
   the bare form folds, and ㅅ flips the direction, as in 맛.
4. **Deferred, as a named door (principle 19):** turning a long form back
   into an array, by scattering values to their positions.

**Owed by Phase C (the interpreter):** tables under D63's vowels, the grouped
forms over a table's rows with records per group (D63.5), the schema rule's
refusals and absence tracking (D64), and 맴, `F매` and 맷 (D65), each with
example rows.

## D66: A join may name its key differently on each side

**Date**: 2026-11-27. **Status**: DECIDED (founder, on the agent's proposal
after reading Acadia). Amends D57.1. Spec: §3.3, §5.7, §9.4.2.

1. **The key parameter is a symbol, or a pair of symbols, A's key then B's:**
   ``잼 (`customer, `id) orders customers``. One symbol is both sides' key,
   as D57.1 has it.
2. **The result keeps the key once, under A's name,** in first place (D57.2);
   B's key column is dropped, since its cells are A's on every matched row
   and A's name is the one the left-major result is read by (D35). For a
   right or full join, B's unmatched rows put B's key value in A's key
   column.
3. **Why:** the commonest join, a foreign key to a primary key (orders'
   `customer` to customers' `id`, §9.5), had needed a rename first. Acadia
   joins by a key function per side (`intersect .location animals .id
   zoos`), and the cost here is only that the parameter may be a pair; it is
   still one parameter (principle 33), and no name is inferred (§9.4.2).

## D67: An enum is a closed set of Syms with a declared order

**Date**: 2026-11-27. **Status**: DECIDED (agent, under principles 1, 15 and 17;
implements D24's decoder). Spec: §5.1.

1. **`enum Tier = `small | `medium | `large` declares one.** The name is
   capitalized (D20) and new; the values are distinct Syms, at least one, and
   not `` `none``, which is absence (D33).
2. **The name decodes an ordinal** (D24): `Tier 0` is `` `small``; an ordinal
   outside the enum is a `domain` error, and a non-Int a type error. `Kind`,
   which is non-exhaustive (§17.3), has no decoder, since its ordinals are not
   a contract.
3. **The order is the declaration order** (D24), which supersedes §5.1's
   class-table footnote ("Ord only if declared with an ordering").
4. **An enum is a subtype of Sym** (§5.1): its value equals the Sym of its
   name, and an array mixing the two is a Sym array. A Sym has no place in
   the declaration, so `<` between an enum value and a Sym is a type error.
   Two different enums never mix, in an array or a comparison.
5. **Grouping by an enum key gives one group per declared value**, in
   declaration order, empty ones included (D24), for 칮, 첮 and the keyed
   forms alike.

The compile-time cardinality check (a classifier's N boundaries make |enum|
buckets) waits for a static pass; at run time an ordinal outside the enum is
the domain error of item 2.

## D68: A keyed-arm literal reads its keys from the key's type

**Date**: 2026-11-27. **Status**: DECIDED (agent, under D23 and D24).
Spec: §4.8, §7.8.

1. **The domain is the key's type:** a declared enum; Bool (`` `true``,
   `` `false``); a Result (`` `ok``, `` `err``); or Option, `` `some`` and
   `` `none``, when those are the literal's only keys, so `` `some`` matches any
   present value. Every arm's key is in the domain, and the arms cover it or
   have an else arm; open Syms and a non-exhaustive enum always need one.
2. **A value arm is its value; a function arm (by form, D20) takes a value.**
   Applied to one key, it takes the value the key carries: a Result's payload,
   or the present value under `` `some``. Applied dyadically, key first, it
   takes the second argument (`Key → Group → r`, D23.7), and a value arm is a
   type error there.
3. **A pattern may name the carried value**, `` `ok v ⇒ v × 2``, as §4.8's
   `` `some v ⇒ v`` does. An absent key passes through unless the literal has
   a `` `none`` arm (§17.5).
4. **Formation errors found when the literal is read:** a key named twice,
   two else arms, and a bare arm body that uses x, y or z. A
   named-parameter function (`{a, b ⇒ …}`) takes at most two values (D24.4).
5. **In the reference interpreter the type checks run at each application**,
   where the key's type is known: the same verdicts a static pass would give
   once at formation, given later. Value arms run only when taken, so their
   types meet only where results meet. (Amended by D91: arms still run only
   when taken, but every arm's type its form gives meets the others.)

## D69: Records are literals, and records as results stack into rows

**Date**: 2026-11-27. **Status**: DECIDED (agent, under D62.3). Spec: §2.2.

1. **`Record {a: 1, b: [2, 3]}` writes one row**, each field a value; a name
   appears once in a record or a table (D57.2).
2. **Records returned per unit stack into a table's rows** (a record is one
   row, D62.3), when the units lie along one axis and every record has the
   same fields in the same order (D64). One per group gives the key, then the
   fields (D63.5).

## D70: Try reifies the errors a program can see

**Date**: 2026-11-27. **Status**: DECIDED (agent, under D41 and §17.3).
Spec: §17.6.

1. **`?F x` is `` `ok v`` when `F x` is v, and `` `err k`` when it fails with a
   §17.3 kind.** `k` is a `Kind` value; `Kind` is non-exhaustive, so dispatch
   over it needs an else arm.
2. **Type and syntax errors pass through**: they are formation errors (§17.9),
   which no program catches; nor are the lattice's refusals runtime errors.
3. **`?` modifies the function atom after it**, as `~` modifies the one before.
4. **A Result is one element holding a value of any shape**, so
   `(?F)기 xs` is an array of Results: errors as data, per row (§17.6). A
   Result holding a table waits for Results of non-array data.

## D71: A text is one element

**Date**: 2026-11-27. **Status**: DECIDED (agent, under D45.10). Spec: §5.1.
Opens tracker #59.

1. **A text is atomic**: equality and order by code point, and concatenation
   as its sum (`닫 ["ab", "cd"]` is `"abcd"`; the empty sum is `""`). Text has
   no arithmetic and no mean.
2. **Why:** §5.1 called Text `Array[1] Char`, but arrays are rectangular, so a
   column of texts of different lengths could not exist.
3. **Taking a text apart, and the pattern predicates, wait for their own
   design** (#59).

## D72: Dates and durations are made by functions

**Date**: 2026-11-27. **Status**: DECIDED (agent, under principle 17).
Spec: §5.1.

1. **`Date (y, m, d)` makes a date and `Days n` a duration** of whole days. The
   spec writes no literal, and `2026-11-27` already reads as two
   subtractions.
2. **A date is a day count on the proleptic Gregorian calendar**, so an
   invalid day (`Date (2026, 2, 30)`) is a `domain` error, not a rollover.
3. **§5.1's arithmetic holds as written**: Date − Date is a duration, a date
   moves by ± a duration, durations add and scale by an Int, and Date + Date
   and the sum of dates are type errors.
4. **The mean of dates is a date and of durations a duration** (§5.5),
   rounded down to a whole day, so the mean of two adjacent days is the
   earlier one. `Time` waits for its own design.

## D73: `F개` is dispatch, each group's result back in its rows

**Date**: 2026-11-27. **Status**: RATIFIED (founder, 2026-11-27, on the
agent's decision). Amends D56.2. Spec: §3.3, §4.8, §9.8. Resolves tracker #60.

1. **`F개 key data` applies F to each (key, group) and scatters each result
   back into the group's rows** (§4.8, §6.11, D23.7). A result of another
   length is a `domain` error; a group with no rows never runs F, so an arm no
   row takes never executes (D23.1). On a table, each group is a sub-table and
   gives back a table of its rows (D63.5).
2. **D56.2 had listed `F개` with the forms that give one value per group**, and
   §9.8's SQL table called it a custom aggregate. Both cannot hold. Dispatch
   is what §4.8, §6.11, §7.11's update desugaring and D24's Pick rely on, and
   the map family's meaning is structure-preserving; the custom per-group
   aggregate is `F게` on value groups, which D56.2 already gives.
3. **Cost:** a key-aware custom aggregate has no syllable. It is rare, and a
   record per group (`F게`, D63.5) covers the common case.

## D74: The schema rule, made sound by its checker

**Date**: 2026-11-27. **Status**: DECIDED (agent, under D64 and D62.4).
Spec: §5.7. Resolves tracker #62.

1. **The reference interpreter computes every table or record result's schema
   a second way**, from the input schemas and the parameters' values only,
   and checks it against every example and against every minted cell on
   tables with absent cells, no rows, shaped cells and an enum column. A
   column the rule calls present must hold no absent cell.
2. **Rules the checker made explicit, each a column that may be absent:** a
   gather by position (`엄 i t`, `t[i]`), since a position may be past the
   rows and the row count is data (D50.3); a reduction to max, min or mean,
   since a table may have no rows (D45.3); a window's columns (D52.2); a map
   final whose parameter is absent (§17.5); and a keyed max, min or mean over
   an Enum key, whose unused values are empty groups (D67).
3. **Results the interpreter now types without the data:** `깊 p` takes the
   type the column and p share (§5.3), whether or not any cell was present; an
   aggregation over no groups gives the columns and types it gives over some;
   ㅣ on a table is each cell, a shaped cell whole, and keeps that cell's shape
   on an empty column; and a pivot reads one value per row from each of its
   three columns, so a column with shaped cells is a type error.
4. **The checker never reads bound data:** an expression that reads no bound
   name is a constant of the program and is evaluated; a bound name's schema
   is inferred from its source when it is bound.
5. **Where the schema depends on a function operand's result type**, the
   check waits for a static pass.

## D75: 냄 p k d keeps the items whose key is one of p

**Date**: 2026-11-27. **Status**: DECIDED (agent; mints a cell §3.2 marks
✓ and §19.1 item 2 asks for). Spec: §3.2, §3.3, §19.1.

1. **냄 = select + ㅐ + ㅁ**: the items of d whose key in k is one of the
   values p. SQL's `WHERE k IN p`, and `WHERE k = v` when p is one value.
2. **ㅁ on the keyed vowel is an exact key match**, as in 앰 (the item whose
   key is q) and 잼 (rows whose keys match); 냄 is the semi-join against a
   written set of keys.
3. **An absent key or value is an error, not a silent false** (D47.5), and a
   key of another type than p is a type error (D45).
4. A law ties it to its bare-form twin: `냄 v k d = {x = v}내 k d`.

## D76: Types are checked before data, by one rule per cell

**Date**: 2026-11-27. **Status**: DECIDED (agent, on the founder's direction to
write the types into the spec, 2026-11-27, under D64 and the Garo Design
Principles). Spec: §2.1, §3.3, §4.1, §5.2, §5.5, §5.10–§5.12, §18. Example
table: `lean/examples/types.md`.

1. **Every minted cell has a static type rule** (§5.11). It gives a cell's
   result type from its inputs' types and its parameters' values, never from
   the data. Without a function operand, an application the rule gives no type
   is a type error; only a function operand's result type leaves a result open.
   §3.3 states the rule per family, and §18 lists it per cell.
   - The reference interpreter holds the rule (`lean/Garo/Types.lean`). `garo
     types` checks it against evaluation on tens of thousands of generated programs,
     and `garo signatures` prints §18 from it. check.sh compares
     `signatures.txt` with the program's output and with the mirror's §18.
   - Why: the founder's goal is fast, permissive feedback while writing and
     compile-time correctness in production (§17.9). That needs a rule a
     checker can run before the data exists. Checking the first draft of the
     rule found 8,233 programs it left open, 352 of which evaluated.
2. **Types and parameters before data** (§5.12). The interpreter checks a
   parameter's value, then the operand's arity, then the inputs' kinds and
   ranks, then their element types once an element is present, and only then
   counts, lengths and values.
   - Consequences: a keyed form checks its aggregation's type before its key
     count, a lookup its query's type before the item count, and a map final
     its parameter against every column before any length. A rank mismatch in
     a pointwise primitive, 구, 즘 or a set operation is a type error, and only
     a length mismatch is data. 싲's boundaries that do not ascend, and a
     column position past a table's columns, are type errors: the boundaries
     are a parameter and the columns are the schema. A primitive operand
     where a cell applies its function to one argument (`+기 []`) is refused
     before any unit.
   - Why: a program that is wrong is wrong on every input. A data failure
     that hides a type error makes the error come and go with the data.
   - Limit: an array with nothing present carries no element type the
     interpreter can trust, since `[]` has none, so an element-type error on
     a typed empty array is the static rule's alone (tracker #67). Resolved
     by D108: a value records whether it has a type yet.
3. **No result's type is read from its lengths or presence** (D64, extended
   from schemas to every value).
   - Interpolation computes in Floats at equal lengths too.
   - The sum and product of nothing are the Ints 0 and 1.
   - A fold by a primitive with no quality twin has the type the primitive
     gives two elements, and every step must give it back: `÷다` on Ints is a
     Float fold, so `÷다 [8]` is 8.0, and `<다` on Ints is refused. The pivot's
     fold, `F매`, likewise.
   - A table's shared column type comes from every column's type; a lane
     result gets the names back only when the term keeps each row; a
     replicate gives its shape with no units.
4. **A Groups value takes the grouped vowel ㅔ.** A pick by position with ㅏ,
   ㅓ or ㅡ on groups fell through to the gather `F네` uses to keep whole
   groups. No decision gave it that meaning, and three vowels would have meant
   one thing. `엠` picks within each group, and `F그`, F of the whole value,
   still takes anything.
5. **Bugs the rule found in the evaluator**, fixed: 닝 read a non-number
   width as 0 (`닝 `a [1, 2, 3]` gave `[2]`), 증 could not pad a shaped column
   one side lacked, and the schema rule read a column position of −1 as 0.
   With ∞ in the data, 긍 gave `[nan, nan]`: σ has no value there, nor when
   finite values' squared deviations overflow, so 긍 and 닝 are domain errors
   then (D45.8). A table concatenation checks every column's type before any
   column's lengths.
6. **`!err` covers Float arithmetic and division** (§5.11 point 7). Division
   fails on zero, and + − × with a Float side can have no result (∞ − ∞, 0 ×
   ∞), so a Float sum, product or mean, a shift or scale of Floats, a fold,
   pair or alignment by those primitives, and select's running totals and
   첟's sessions on Floats are `!err`. A type check never applies a
   primitive to data: it compares element types, so `[`none, 1] ÷ [0, 1]`
   is `[`none, 1.0]`, not a division by zero between elements that never
   meet.
7. **Cost accepted.** Programs master's interpreter ran are now refused. Of
   65,061 generated programs, 1,894 domain errors became type errors, 396
   results became type errors, and 24 results changed type, each by items 2–4;
   one domain error now evaluates, by item 5. Interpolating dates is refused
   with the rest of the non-numbers (tracker #66).

## D77: The algebraic laws by element type

**Date**: 2026-11-28. **Status**: item 1 DECIDED (founder, 2026-11-28); items
2–3 DECIDED (agent, recording what the proofs establish); item 4 OPEN
(tracker #70). Spec: §6.1, §6.10. Proofs: `lean/Garo/Proofs/Order.lean`,
`lean/Garo/Proofs/FoldTypes.lean`.

1. **A Text's sum is associative, but not commutative and not invertible.**
   D71.1 made it concatenation, while §6.1's table and §6.10's classes read
   sum as commutative and invertible for every type. Concatenation regroups
   freely, with `""` as its identity, but `닫 ["a", "b"]` is `"ab"` and
   `닫 ["b", "a"]` is `"ba"`, and no text can be subtracted back out. So:
   - an engine may regroup a Text sum, but never reorder it;
   - sorting a column of texts can change its sum;
   - §6.10 classes a Text sum as decomposable, not fully incremental.

   A Duration's sum is an Int's, with every property of §6.1's ㄷ row.
2. **A law holds for an element type only where a proof or a check says so.**
   What a law looks at decides where it holds:
   - count looks only at how many elements there are;
   - max, min and sorting look only at the order;
   - sum and mean use each type's arithmetic.

   The proofs establish, per type:
   - §6.4's sort laws, D48.1's 삭 x = 삿 (산 (삿 x)), and the grade's exact
     order (by value, ties by position), for every type with an order Lean
     can reason about: Int, Date, Duration, Bool, Sym, Text and an enum's
     values;
   - count's laws, for every type;
   - for the same ordered types, max's and min's order independence,
     idempotence and distribution over `A ++ B` when both are nonempty (the
     max of nothing is absent), and that a sort keeps them;
   - the order independence of a Duration's sum and of a Date's or a
     Duration's mean;
   - for Floats, with no fact about Floats needed: the order independence of
     the exact sum (D45.1) and of the mean, and §6.2's oracle claim (D30),
     that the incremental scan gives each prefix's reduce, for every final.
3. **Not proved, and still checked by `garo laws`:** whatever needs a fact
   about Float comparison or arithmetic, which Lean's Float does not give.
   That covers sorting Floats, Float max and min, and mean idempotence. The
   plumbing (`each`, and the evaluator) is not proved either.
4. **Float max and min when both zeros appear: settled by D89 (#70).** Max kept the
   first of two tied zeros and min the last, so they were commutative only
   up to `=`. D89 orders -0.0 below 0.0 in both.

## D78: The fusion laws, and when fusion is an identity

**Date**: 2026-11-28. **Status**: DECIDED (agent, on the founder's direction to
prove the fusion laws, 2026-11-28, taking #71's corrected form as the
default). Spec: §6.3. Proofs: `lean/Garo/Proofs/Fusion.lean`; the
interpreter's `eachUnit` is now total so they can reason about it.

1. **Map-map fusion's general form is `G기 (F기 d) = {G기 (F x)}기 d`** (#71).
   The outer map hands G one element of F's result at a time, so when F
   returns an array, `(F.G)기` differs from the unfused form, even when both
   succeed. `(F.G)기 d` is the general form's case for an F that returns one
   scalar per element, since G's map of a scalar is G of it. §6.3 now states
   both lines.
2. **The fusion laws are identities for functions that do not fail, and
   whose results have one shape and one element type.**
   - **Failure:** fusion reorders evaluation. Unfused, F runs on every element
     before G runs on any; fused, they alternate. So a failing F or G can make
     the two forms report different first errors:
     `` {x + `a}기 ({1 ÷ x}기 [1, 0]) `` fails on `1 ÷ 0`, but
     `` ({1 ÷ x}.{x + `a})기 [1, 0] `` fails first on `` 1.0 + `a ``. An engine
     that fuses must still report the unfused form's first error (§17.7), as
     §6.11 requires of a packed dispatch.
   - **Shape and type:** the unfused form stacks F's results before G sees
     them, which refuses different shapes and widens Ints among Floats; a fused
     pass does neither.
3. **What is proved.** Each law is proved about `eachUnit` (the code that
   cuts an array into units and stacks the results), for every F and G under
   item 2's conditions, asked only of the values each function is given:
   - map-map in both forms, on arrays of any shape and element type;
   - select-select, `G니 (F니 d) = {F x ⌊ G x}니 d`, on vectors;
   - select-map ordering, under `P (F x) = P x`, on vectors, when the term
     gives an empty map F's result type (`elementResult`, D64). Without that,
     when P keeps nothing and F changes the element type, the two empty
     results differ in type: `{x ÷ 2}기 ({false}니 [2])` is an empty Int array,
     `{false}니 ({x ÷ 2}기 [2])` an empty Float one (#68);
   - `닥 (F기 d) = F (닥 d)` for a non-decreasing F, on a nonempty lane of any
     ordered type (D77).

   The map laws take arrays with elements and an F whose results are
   nonempty, so an empty array, whose result shape comes from the term (D64),
   does not arise.
4. **Not proved:** the evaluator around `eachUnit` (it is a `partial def`),
   so the closures it hands `eachUnit` are taken as given functions; and the
   laws for the other units (lanes, rows, groups), which go through the
   same function but different branches.

## D79: The join laws, for keys of one type

**Date**: 2026-11-28. **Status**: DECIDED (agent, recording what the proofs
establish, on the founder's direction to prove the join laws, 2026-11-28);
item 3 settled by D90 (tracker #72); the pair of names (item 2) and the anti
join, index pairs and predicate join (item 4) proved since by D96. Spec: §6.8.
Proofs: `lean/Garo/Proofs/Join.lean`.

1. **What is proved**, about `joinPairs`, `joinOnKey`, `pairedRows` and
   `Table.pick`:
   - inner join is associative, `(A 잼 B) 잼 C = A 잼 (B 잼 C)`, exactly: the
     same rows in the same order, the same columns in the same order, the
     same key column;
   - full outer alignment is symmetric, `A 쟁 B ≅ B 쟁 A`;
   - left and right joins are mirrors, `A 잰 B ≅ B 잭 A`.

   ≅ is the same column names, and the same rows each read as a function
   from names to cells, both in any order.
2. **Under these conditions**, which the proofs need:
   - the keys are of one type whose `=` is equality: Int, Sym, Text, Bool,
     Date, Duration, or one enum's values;
   - each row has one key value (see item 5);
   - each column of n rows holds n cells of one shape;
   - no column name is on two tables, the key aside (a shared one is
     refused, D57.2, and which refusal is reported can depend on the
     grouping);
   - the key has one name on both sides; a pair of names (D66) is not
     covered.
3. **Mixed Int and Float keys: settled by D90 (#72).** `=` between them
   rounded the Int, so it was not transitive, and inner join was not
   associative: `9007199254740993 = 9007199254740992.0` but
   `9007199254740993 ≠ 9007199254740992`. D90 compares them exactly.
4. **Not proved:** Float keys (Lean has no lemmas about its Float model's
   `==`); the anti
   join, index pairs and predicate join; the evaluator around `joinOnKey`.
5. **A join's key column holds one value per row, and a key column of arrays
   is refused** (a type error, in the evaluator and in the static rule). The
   join matched a shaped key element by element, as if each element were a
   row: `` 잼 `k (Table {k: [2, 1], a: [10, 11]}) (Table {k: [[1, 2]], b:
   [20]}) `` gave `Table {k: [2, 1], a: [10, 11], b: [20]}`, whose `b` column
   claims two rows and holds one element. Found by the review of the join
   proofs. Refusing is the default taken; comparing each row's whole key
   cell is the alternative the founder may choose.

## D80: The shape laws, proved for every vowel

**Date**: 2026-11-28. **Status**: DECIDED (agent, recording what the proofs
establish, on the founder's direction to prove the shape laws, 2026-11-28).
Spec: §6.5. Proofs: `lean/Garo/Proofs/Shape.lean`, on
`lean/Garo/Proofs/Lanes.lean`.

1. **What is proved**, about `reshapeAxes`, `permute`, `gatherAlong`,
   `padPositions` and `trimPositions`, for every element type:
   - transpose is an involution on every vowel: `맛.맛 x = x` (the last two
     axes), `멋.멋 x = x` (the first two) and `믓.믓 x = x` (every axis
     reversed). The first two need two axes, 믓 one. Under them sits
     `permute_permute`: permuting an array's axes twice by any involution of
     the axes gives it back;
   - split and merge are inverses on ㅏ's and ㅓ's axes, whatever the other
     axes are: `맏 (망 [r, c] v) = v` when r × c is the axis's length, and
     `망 [r, c] (맏 m) = m` when the two merged axes are r and c long. On the
     flat run (ㅡ) they hold for a vector (split then merge) and an r × c
     matrix (merge then split), see item 3;
   - trim undoes pad along any axis, `만 n (막 p x) = x` when the axis is n
     long and n ≤ p, with pad's and trim's own length checks passing; on the
     flat run, for a vector.
2. **Under these conditions**, which the proofs need:
   - the array holds as many elements as its shape says. The kernels read a
     position past the end as absent, so on a malformed array transpose and
     pad can invent cells;
   - the dimensions fit: a split's dimensions multiply to the axis's length,
     and pad's length is at least the axis's (D49.3). Otherwise the first
     step fails, and there is nothing to undo.
3. **On the flat run, split, merge, pad and trim read every axis as one.**
   So `믄 4 (믁 6 [[1, 2], [3, 4]])` is `[1, 2, 3, 4]`, and `믕 [2, 3] (믇 x)`
   gives a [2, 3, 1] array back as [2, 3]. On ㅡ, §6.5's laws hold for a
   vector, and merge then split for an r × c matrix. Found by the review of
   the shape proofs.
4. **Not proved:** the evaluator around the kernels, which reads the
   operand and the length parameter. A table refuses all three (D63), so
   the laws are about arrays.
5. **On the way:** `lanes` and `assemble`, which every unit along an axis
   goes through, are inverses (`assemble_lanes`, `lanes_assemble`). The
   fusion proofs on lanes can build on them.

## D81: Fusion on lanes, rows and groups

**Date**: 2026-11-28. **Status**: DECIDED (agent, recording what the proofs
establish, on the founder's direction to prove fusion on the other units,
2026-11-28); item 3 is a default the founder may overrule. Spec: §6.3, §2.2.1.
Proofs: `lean/Garo/Proofs/UnitFusion.lean`.

1. **What is proved**, about `eachUnit`'s lanes, rows and groups branches,
   for every G:
   - on lanes, `G가 (F가 m) = {G (F x)}가 m` on a matrix's rows, and 거 on its
     columns, along any axis a vowel names (`map_map_lanes`);
   - on a table's rows, each a record (`map_map_table_rows`);
   - for dispatch on value groups, `G개 k (F개 k d) = {G k (F k g)}개 k d`,
     each group's result back in its rows' places (`map_map_groups`).

   Both forms hand G the same units, in the same order, with the same keys,
   so G needs no condition, and a failing G fails at the same unit with the
   same error.
2. **Under these conditions**: the input has at least one unit (a lane, a
   row, a group), and F does not fail. On an empty input the first pass gives
   an empty array, which the next pass cuts differently: `{1}가 ({Record {b:
   x.a}}가 (Table {a: []}))` is `1`, while `{ {1} (Record {b: x.a}) }가
   (Table {a: []})` is `[]` (example T26). Found by the review of the proofs.
   And F's results must be what the next pass cuts back into the units:
   - on lanes, F gives every lane a vector of one length and one type. A
     scalar per lane drops the axis, so the next pass's lanes are other
     lanes: `{닫 x}가 ({닫 x}가 [[1, 2], [3, 4]])` is `10`, while
     `{닫 (닫 x)}가 [[1, 2], [3, 4]]` refuses a scalar;
   - on a table's rows, F gives every row a record with the same fields, at
     least one, each holding values of one shape and one type. With no field,
     the stacked table has no rows: `{1}가 ({Record {}}가 (Table {a: [1,
     2]}))` is `[]`, while `{ {1} (Record {}) }가 (Table {a: [1, 2]})` is
     `[1, 1]`;
   - for dispatch, every group has a row, the groups' rows are distinct
     positions inside the data, and F gives each group an array with one
     item per row of the group, of one item shape and one type. A partition
     by value over keys that are not an enum meets the first two (D83). An
     enum key's partition has a group for every declared value, empty ones
     included, so it can fail the first. (This item first said every
     partition by value has no empty group; D83 corrects it. D84 drops the
     first condition: some group must have a row, and the others may be
     empty.)
3. **A record field with no present value keeps its values' own type** when
   records stack into a table, as a map's array results do (the interpreter's
   `stackAfter`). It used to become Int, as an array literal of absent cells
   does, so `G가 (F가 t)` and `{G (F x)}가 t` differed in type: after a fill,
   `깊 0 ({x.b + 1}가 ({Record {b: 닥 (만 0 [x.a])}}가 (Table {a: [1.5, 2.5]})))`
   was `[0, 0]` and the fused form `[0.0, 0.0]`. Found while proving the law
   on a table's rows. Both now give `[0.0, 0.0]` (example T25). Keeping the
   Int column is the alternative; the law would then need each field to hold
   a present value.
4. **Not proved:** dispatch over a table's rows (`scatterTableRows`), the
   grouped forms that give one row per group (`F게`), and the evaluator
   around `eachUnit`, which recomputes the partition from k on each pass.

## D82: Mean idempotence, proved for Ints, Dates and Durations

**Date**: 2026-11-28. **Status**: DECIDED (agent, recording what the proofs
establish, on the founder's direction to prove mean idempotence,
2026-11-28). Spec: §6.1. Proofs: `lean/Garo/Proofs/Mean.lean`.

1. **What is proved**, about the reduce kernel (`aggregate`):
   - `당 (x ++ x) = 당 x` on Ints (`mean_idempotent`), for every lane, the
     empty one included;
   - the same on Dates and Durations (`date_mean_idempotent`,
     `duration_mean_idempotent`): the mean day rounded down, the floor of
     sum ÷ count, is unchanged when both double.
2. **The Int case is a fact about the rounding:** `ratioToFloat (2x) (2y) =
   ratioToFloat x y` for y ≠ 0 (`ratio_double`), proved with no fact about
   Floats. `ratioToFloat` takes the exact quotient with 60 bits to spare, and
   a sticky bit for any remainder, then builds the double's bits
   (`ofScaledUnits`). The doubled division computes one more quotient bit and
   its own sticky bit, and the original's sticky bit is set exactly when
   either is. With at least two bits dropped, both pick the same kept bits
   and make the same rounding decision (`osu_double`).
3. **Not proved:** Floats. Their mean divides an exact sum, rounded once, by
   the count in Lean's `Float` division, which Lean models but has no
   lemmas about;
   and a doubled Float sum can overflow to ∞ (§6.1).

## D83: The partition laws and the join row counts

**Date**: 2026-11-28. **Status**: DECIDED (agent, recording what the proofs
establish, on the founder's direction to prove §6.7 and §6.8, 2026-11-28).
Spec: §6.7, §6.8, §6.3. Proofs: `lean/Garo/Proofs/Partition.lean`,
`lean/Garo/Proofs/JoinRows.lean`.

1. **Every partition holds every row once** (D56), whatever the keying: 첮
   and 칮 (by key and by value), 첨 (chunks), 첫 (runs), 첟 (sessions) and 청
   (quantile bins). Each kernel's groups, joined, are the positions of its
   input, 0 … n − 1. That is the partition's rows when the column holds as
   many elements as its shape says, since the partition records its size
   from the shape (`{shape := [2], elems := [7]}` would give runs over one
   position and a size of 2). The positions come in row order for chunks,
   runs and sessions, and in some order for the others. This needs no fact about `=`. The grouping loop puts each row in
   exactly one group whatever the key comparison says, so it holds for
   Float keys too, though which rows share a group depends on `=`.
   An enum key must hold only its enum's values.
2. **The groups add up** (D56): their sizes add up to the row count, and
   the grouped sum of an Int column, `덷 d[p]`, has values that add up to
   `닫 d`, for any partition that covers every row once.
3. **Keyed is grouped of the partition** (§6.7). `댇 k d` groups d by
   `칮 k`, its core term, and `덷 d[첮 k d]` by `첮 k d`. Both are k's
   classification, once k is a vector with a key per row. So for programs
   that succeed the law holds by construction (D56.5): both forms are one
   aggregation over that partition. The forms can report different errors,
   because the keyed form checks the aggregation's type before grouping:
   `` 댇 [`none] [`a] `` refuses the Sym sum, while `` 덷 [`a][첮 [`none] [`a]] ``
   refuses the absent key. An engine that rewrites one form into the other
   must still report the written form's first error (§17.7). Found by the
   review of the proofs.
4. **Indexing by where is filtering** (§6.7): `x[닞 (P기 x)] = P니 x` on a
   nonempty vector, for a predicate that does not fail. P's map and the filter's
   criterion give the same mask, and both gather at its true positions.
   Indexing by grade is sorting holds by construction: both sides gather at
   the grade.
5. **The join row counts** (§6.8, D57), for keys of one type whose `=` is
   equality and tables that share only the key's name: `|잰| = |잼| + |잿|`,
   `|쟁| = |잰| + |B 잿 A|`, `|쟂| = |잼|` and `|A 잰 B| = |B 잭 A|`. And
   `|좀| = |A| · |B|` for tables that share no column name.
6. **D81's group law, discharged and corrected.** A partition by value
   over keys that are not an enum, and not empty, has one key per group, no
   empty group, and distinct positions inside the data. So it meets the
   partition hypotheses of D81's group law, for dispatch over value groups
   (an array's rows). F's own conditions remain, and dispatch over a
   table's rows is a separate kernel the law does not cover. An enum key's
   partition can have empty groups (`뎀 (첮 (Size기 [0, 0]) [1, 2])` has
   counts `[2, 0, 0]`), which D81.2's first version wrongly excluded.
   Evaluation shows fusion still holds there (examples R11 and R12 in
   `group.md`), and D84 proves it.
7. **Not proved:** the evaluator around the kernels; partition laws for
   Float group sums; and the predicate join (`F재`).

## D84: Group fusion with empty groups

**Date**: 2026-11-28. **Status**: DECIDED (agent, recording what the proof
establishes, on the founder's direction to prove fusion over empty groups,
2026-11-28). Spec: §6.3. Proofs: `lean/Garo/Proofs/UnitFusion.lean`,
`lean/Garo/Proofs/Partition.lean`.

1. **What is proved:** D81's group law, `G개 k (F개 k d) = {G k (F k g)}개 k
   d` over value groups, now allows empty groups (`map_map_groups`). Its
   conditions:
   - some group has a row (D81 required every group to);
   - the groups' rows are distinct positions inside the data;
   - F gives each group that has a row an array with one item per row of
     the group, of one item shape and one type.
2. **Why empty groups are harmless.** Dispatch never runs F on an empty
   group; it gives the group a placeholder of no rows. The two forms build
   that placeholder from different arrays, the intermediate result on one
   side and the input on the other. But the scatter reads only the groups
   that have a row (`scatterRows_congr`), so the placeholders never reach
   the result.
3. **Every partition by value meets the conditions** when it has a row
   (`partition_meets_dispatch`), an enum key's included. So the law covers
   every dispatch over value groups whose F meets its own conditions.
   Examples R11 and R12 in `group.md` show it on an enum key with an unused
   value.
4. **Not proved:** dispatch over a table's rows (`scatterTableRows`), and
   the evaluator around the kernels.

## D85: The dispatch laws over value groups

**Date**: 2026-11-28. **Status**: DECIDED (agent, recording what the proofs
establish, on the founder's direction to prove §6.11's laws, 2026-11-28);
item 4 is a reading the founder may overrule, and item 5 is settled by D88
(#73).
Spec: §6.11, §4.8. Proofs: `lean/Garo/Proofs/Dispatch.lean`.

1. **What is proved**, about dispatch over value groups, `F개 k d`, for a
   partition that meets the group fusion law's conditions (D81, D84):
   - **restoration is exact** (§4.8): row j of group i's rows holds item j
     of group i's result;
   - **factorization, for arms that work row by row**: when F's result on a
     group is its results on the group's rows alone, stacked, the dispatch
     gives each row what F gives that row alone with its group's key;
   - **if-conversion**: when every key's arm, run on the whole column,
     succeeds and works row by row there, row r takes row r of its key's
     arm's run on the whole column, a select;
   - **only taken arms matter** (D23.1, D73): two operands that agree on
     every group with a row give the same dispatch, failing or not on the
     others;
   - **an operand that ignores its key** gives a dispatch that depends only
     on the partition's rows.
2. **The value laws need arms that do not fail.** Untaken arms and the
   key-ignoring law hold for any operand.
3. **If-conversion needs every arm to be total**, the ones a row never takes
   included, because the select runs every arm on every row.
4. **An arm that reads its whole group sees the group** (§4.8, `Key → Group
   → r`), so for it the grouped form is the meaning, and §6.11's "every row
   independently receives its arm" holds only for arms that work row by
   row. On keys `` [`east, `west, `east] `` and data `[1, 2, 3]`,
   `` { `east ⇒ {x ÷ (닫 x)}, _ ⇒ {x} }개 `` gives `[0.25, 2.0, 0.75]`; each
   east row alone would give `1.0` (example R14). Reading §4.8 as the
   meaning is the default taken; the alternative is to require arms to work
   row by row.
5. **Error order: settled by D88 (#73).** The interpreter reports the first failing
   group's error, in partition order (`dispatch_first_failing_group`):
   declaration order for an enum key, and otherwise the order of each key's
   first row. §17.7 asks for the first failing row's (examples R13, R15).
6. **Not proved:** dispatch over a table's rows (`scatterTableRows`), and
   the evaluator around the kernels.

## D86: The dispatch laws over a table's rows

**Date**: 2026-11-28. **Status**: DECIDED (agent, recording what the proofs
establish, on the founder's direction to prove the same laws for dispatch
over a table's rows, 2026-11-28). Spec: §6.3, §6.11, §4.8. Proofs:
`lean/Garo/Proofs/DispatchTables.lean`.

1. **What is proved**, about dispatch over a table's rows, `F개 k t`, where
   each group is a sub-table and gives back a table of its rows (D73), for a
   partition that meets D81's and D84's conditions:
   - **restoration is exact**: a group's rows of the result are that group's
     result table, and the result has the data's rows;
   - **factorization, for arms that work row by row**: when F's result on a
     group is its results on the group's rows alone, stacked, each row of the
     dispatch is what F gives that row alone, with its group's key;
   - **if-conversion**: when every key's arm, run on the whole table,
     succeeds and works row by row there, row r is row r of its key's arm's
     run on the whole table;
   - **only taken arms matter**, and **an operand that ignores its key**
     depends only on the partition's rows;
   - **D81's group fusion, for every G**: dispatching F, then G on the
     result's groups, is dispatching F then G per group.
2. **The conditions on F's results**: each group's result table has the same
   column names, distinct, and each column one cell shape and one type
   across the groups (D23.4, D64). A result with no columns has no rows, so
   it cannot meet D73.
3. **The scatter reads the data table only when no group has a result.** A
   group with a row finds its own column, and the empty groups'
   placeholders, built from the data table's columns, are never read. That
   is what lets fusion hold for every G.
4. **Error order: as D85.5, settled by D88 (#73).** The first failing group's error in
   partition order (`table_first_failing_group`), where §17.7 asks for the
   first failing row's (example G15 in `tables.md`).
5. **Not proved:** the evaluator around the kernels.

## D87: Keyed-arm coverage, key readings, and the Option literal as a fill

**Date**: 2026-11-28. **Status**: DECIDED (agent, recording what the proofs
establish, on the founder's direction to prove coverage and the literal laws,
2026-11-28); item 4 is settled by D91 (#74). Spec: §4.8, D23.5, D68. Proofs:
`lean/Garo/Proofs/Arms.lean`.

1. **Coverage is sound.** A keyed-arm literal with no else arm whose checks
   pass (`checkArms`) has an arm for its key (`arms_cover`), so "no arm for"
   never follows a passed check. With no else arm, a closed domain is
   exhaustive and every declared value has an arm, every arm's key is a
   declared value or `` `none``, and open Syms need an else arm. An enum key's
   index is in range, which the interpreter checks when it makes one.
2. **How a key is read (D68.1–D68.3)**, proved about `scrutinize`: under an
   Option literal a present value is `` `some``, carrying itself, and an
   absent one `` `none``; a Bool is `` `true`` or `` `false``; a Result is
   `` `ok`` or `` `err``, carrying its value; an absent key passes through
   unless the literal has a `` `none`` arm.
3. **The Option literal is a fill**, values and type, at the element map and
   the fill kernel: `{ `some v ⇒ v, `none ⇒ p }기 x` is `깊 p x` when p has
   x's type, and when x is Float with a present cell and p an Int
   (examples K41, C9). The evaluator's dispatch is partial, so the theorems
   take the literal's per-element results as a hypothesis on the operand;
   that dispatch gives those results is read from the code.
4. **Outside those cases they could differ: settled by D91 (#74).** An arm that never
   runs adds no type to the result, while 깊's type is the one the array and
   the fill share (D64). `{ `some v ⇒ v, `none ⇒ 2.5 }기 [1, 2]` is `[1, 2]`
   and `깊 2.5 [1, 2]` is `[1.0, 2.0]` (K37, K38); an Int fill of a Float
   array with no present cell gives Ints where 깊 gives Floats (K39, K40); a
   Sym fill of an enum array with no absent cell keeps the enum where 깊
   makes a Sym. The values can differ with the type: 깊 rounds an Int past
   2⁵³ (K42, K43), and an enum and a Sym dispatch differently (K44, K45).
5. **Not proved:** the evaluator's dispatch itself; the Choose fork (`Abs`,
   K18), which runs through it; and `Pick`, which the interpreter does not
   have.

## D88: A form's first error is its first failing unit

**Date**: 2026-11-29. **Status**: DECIDED (founder, 2026-11-29, taking the
agent's recommendation). Spec: §17.7, §6.11. Resolves tracker #73; settles
D85.5 and D86.4.

1. **A form that runs a function per unit reports the first failing unit,
   in the order it walks its units.** An elementwise form's units are
   elements, in row-major order, as §17.7 had it. A grouped form's units are
   groups, in the order its partition gives them. For a partition by value
   that is an enum key's declaration order, otherwise the order of each
   key's first row; a quantile partition's bins come in order, whichever
   holds the first row (example R16). Dispatch (`F개`) is a grouped form.
2. **A group fails as one point.** Its function sees the group whole
   (§4.8, D85.4), so a failure such as dividing by a group's zero sum belongs
   to no single row. Reporting the first failing row would have to invent
   one.
3. **Why not the first failing row.** Its cost is not time: an engine runs
   the remaining groups, which success runs anyway, and min-reduces. The
   cost is meaning, as item 2 says, and it would break D81's group fusion
   for every G when F is not row by row. Every other grouped form already
   reports its first failing group.
4. **What changes:** the spec's wording only. The interpreter already
   behaves this way; `dispatch_first_failing_group` and
   `table_first_failing_group` prove it, and examples R13, R15, R16 and G15
   pin it.

## D89: Float max and min order -0.0 below 0.0

**Date**: 2026-11-29. **Status**: DECIDED (founder, 2026-11-29, taking the
agent's recommendation). Spec: §6.1. Resolves tracker #70; settles D77.4.

1. **Max and min order -0.0 below 0.0**, as IEEE 754-2019's maximum and
   minimum do, and as Java and Julia do. Of two tied zeros, max gives 0.0
   and min gives -0.0, in either order: `닥 [-0.0, 0.0]` and
   `닥 [0.0, -0.0]` are 0.0, and `단` of either is -0.0. So ㄱ and ㄴ are
   commutative for Floats bit for bit, not only up to `=`.
2. **Only max and min change.** `<` and `=` still tie the two zeros, so
   comparison and sorting are as before. Garo has no NaN (D45), so the
   zeros are the only tie of different bits.
3. **Rejected:** keeping today's behavior, which made the zero a result
   prints depend on the lane's order; and giving max and min no signed
   zero, as D60.1 does for sums. A sum loses its sign because the exact sum
   counts whole units, and a count of zero has none. Max and min pick an
   element, so a lone `-0.0` should come back as itself.

## D90: An Int and a Float compare by their exact values

**Date**: 2026-11-29. **Status**: DECIDED (founder, 2026-11-29, taking the
agent's recommendation). Spec: §5.1, §6.8. Resolves tracker #72; settles
D79.3.

1. **`=`, `≠`, `<`, `>`, `≤`, `≥`, `⌈` and `⌊` between an Int and a Float
   compare their exact values**, as Python does. `1 = 1.0` is still true;
   `9007199254740993 = 9007199254740992.0` is now false, though the Int
   would round to that Float. Below 2⁵³ in size nothing changes, because
   such an Int is a Float exactly.
2. **So `=` is transitive across Int and Float**, and every use of it with
   it: join keys, lookups, and the order of mixed comparisons. Inner join on
   mixed keys is associative (example J-rows in `combine.md`). An order must
   agree with `=`, or two values could be neither equal nor ordered.
3. **Arithmetic is unchanged**: it makes the Int a Float (§5.3). `⌈` and `⌊`
   pick by the exact order and give a Float, so a chosen Int past 2⁵³
   rounds: `9007199254740993 ⌈ 9007199254740992.0` is 9007199254740992.0. On
   an exact tie they are Float max and min, so the zeros order as D89 says.
   Set operations compare rows as each side holds them, then give the
   concatenated type: the union of `[9007199254740993]` and
   `[9007199254740992.0]` keeps both rows, which then print alike (U9–U12).
4. **How:** an Int of at most 2⁵³ in size compares as a Float; a larger one
   is compared as a count of units of 2⁻¹⁰⁷⁴, which every finite Float is
   (the exact sum's representation, D45.1). Infinities sit beyond every
   Int.
5. **Rejected:** refusing a join on an Int key and a Float key, which would
   make users convert keys that already match; and keeping `=` rounding,
   which leaves joins non-associative.

## D91: A keyed-arm literal's type is every arm's, run or not

**Date**: 2026-11-29. **Status**: DECIDED (founder, 2026-11-29, taking the
agent's recommendation). Spec: §4.8. Resolves tracker #74; amends D68.5;
settles D87.4.

1. **A literal has one result type, `r` in `Key → r`** (§4.8): the meet of
   every arm's type its form gives, whether or not the arm runs. The taken
   arm's result is met to it (an Int becomes a Float, an enum a Sym, §5.3).
   So a map of the literal has one type whatever the data holds, as D64
   asks: `{ `some v ⇒ v, `none ⇒ 2.5 }기 [1, 2]` is `[1.0, 2.0]`, as
   `깊 2.5 [1, 2]` is (K37).
2. **An arm's form gives its type** when it is a literal (a scalar, or an
   array of literals, K49), or when it gives back the value it binds:
   `` `some v ⇒ v ``, an else arm `k ⇒ k`, `{x}`, or `{v ⇒ v}` (K50). Such
   an arm's type is known without running it, so an untaken arm still never
   runs (D23.1). A type read from a key that holds nothing present is soft:
   it counts only if it meets the others, since such a key may have only a
   default type, as 깊 takes its fill's type then. So
   `` { `some v ⇒ v, `none ⇒ `fallback } `none `` is `` `fallback `` (K51),
   while an Int array's absent cell keeps its array's type (K52). An arm whose type its form does not give, such
   as `` `some v ⇒ v × 2 ``, adds nothing until a static pass types it
   (D74.5); its result meets the others where it runs, as before (K48).
3. **Arms of no one type are a type error**, as `Key → r` says:
   `` { `a ⇒ 1, k ⇒ k } `b `` gives an Int or a Sym (K46). Example K11,
   which showed the else arm binding the key with such arms, now uses arms
   of one type.
4. **What follows:** the Option literal is `깊 p` for every Int and Float
   pairing, whatever the data holds (`option_literal_fill_met`), and for an
   enum array with a Sym fill (K44, K45, by example). D68.5's "value arms
   run only when taken, so their types meet only where results meet" keeps
   its first half: arms still run only when taken, but their types meet
   whether or not they run.

## D92: The incrementalization laws, at the aggregate kernels

**Date**: 2026-11-29. **Status**: DECIDED (agent, recording what the proofs
establish, on the founder's direction to prove §6.10, 2026-11-29). Spec:
§6.10, §6.1. Proofs: `lean/Garo/Proofs/Incremental.lean`.

1. **Sum, count and product are fully incremental for Ints.** Inserting a
   batch anywhere adds its sum and count, or multiplies by its product;
   deleting an element subtracts it, and one, or divides by it exactly. A
   zero factor is the exception §6.1 marks: `[0, 0]` and `[0, 5]` have
   product 0, and deleting a 0 leaves 0 and 5.
2. **A Float sum is fully incremental through the exact sum's state**
   (D45.1): the finite elements' units of 2⁻¹⁰⁷⁴, and whether +∞ or −∞
   appeared. Inserting a batch merges its state, deleting a finite element
   subtracts its units, and the sum is the state's result. So D30's promise
   holds: a running total kept by additions and subtractions equals a
   recompute.
3. **Deleting an infinity cannot be done from that state.** It records
   whether an infinity appeared, not how many: a lane holding +∞ once and one
   holding it twice have the same state, and deleting one +∞ leaves
   different ones. An engine that deletes keeps the counts of +∞ and −∞. The
   interpreter never deletes, so its state is unchanged.
4. **Max and min are insert-only:** an insert continues the fold from the
   current value. Appending holds for every type, Floats included; inserting
   anywhere holds for every ordered type, and for Floats needs their order
   independence (D89), which needs lemmas about Lean's Float model that Lean
   does not ship. A delete cannot be
   done from the max alone, since `[3, 3]` and `[3, 1]` have the same max and
   deleting a 3 leaves 3 and 1: an engine rescans, or keeps more than the max.
5. **A Text sum is decomposable:** a batch's sum joins its parts' sums in
   order. A delete cannot be done from the sum and the deleted text alone: it
   needs the element's place.
6. **A mean is its sum over its count** for Ints and Floats, and a Date or
   Duration mean is the day sum's floor over the count, so a mean is kept as
   the two.
7. **Absence is counted:** every aggregate but a fold is absent while its
   lane holds an absent element, so an engine counts those too.
8. **A Float product is not incremental:** it rounds at each step (§6.1).
   `달 [0.1, 0.2, 0.3]` is 0.006000000000000001, the same in another order
   is 0.006, and dividing 0.2 back out gives 0.030000000000000002, not 0.03
   (`float_prod_order`, `float_prod_delete`, proved by evaluating Lean's
   Float model; examples F21–F24).
9. **Not proved:** median and mode, which the interpreter does not have; and
   the engine itself, which the reference interpreter does not have.
10. **Correction (2026-11-29):** these notes, and earlier ones, said Lean's
   `Float` has no facts. Lean 4.36 defines `Float` in Lean, as an IEEE 754
   binary64 model, so a fact about given Floats is proved by evaluating it.
   What Lean lacks is lemmas about the model, which a law over all Floats
   would need.

## D93: The set operations' laws

**Date**: 2026-11-29. **Status**: DECIDED (agent, recording what the proofs
establish, on the founder's direction to prove them, 2026-11-29). Spec:
§6.8, D59, D90. Proofs: `lean/Garo/Proofs/SetOps.lean`.

1. **Exactly what each keeps**, among A's rows then B's: 즏 the first
   appearances; 즌 A's first appearances that some row of B equals; 즛 A's
   first appearances that no row of B equals.
2. **Every result is in first-appearance order, with no two rows that
   compared equal:** the kept positions ascend, and no two kept rows are
   equal as their sides held them. The result takes the concatenated type,
   so two kept rows can still print alike: `즏 [9007199254740993]
   [9007199254740992.0]` keeps both, and both become 9007199254740992.0
   (U11).
3. **Idempotence:** when each row equals itself, A ∪ A and A ∩ A keep the
   positions of A's distinct rows, and A ∖ A keeps none.
4. **Union loses no row:** when equality among the input's rows is also
   transitive, every row of A and B equals a kept row at or before it.
5. **An absent cell is a type error**, as D59 says.
6. **The conditions:** "equal" is `=` on every cell (`keysEqual`). Its
   reflexivity and transitivity on the input's rows are hypotheses: a
   Lean has no lemmas about its Float model's `=`, and across types `=` is not transitive,
   since two enums' values can each equal one Sym without being comparable
   (D67). D90 made Int and Float compare exactly. D105 proves both for rows
   of Floats with no NaN (`float_set_self`, `float_union_covers`).

## D94: Sorting a table by key, and composed sorts

**Date**: 2026-11-29. **Status**: DECIDED (agent, recording what the proofs
establish, on the founder's direction to prove them, 2026-11-29). Spec:
§6.4, §9.11.1, §9.17.5. Proofs: `lean/Garo/Proofs/TableSort.lean`.

1. **A sort by key is stable:** `샌 k t` gathers t's rows at k's grade, which
   orders by key and keeps equal keys' rows in their order (`grade_is`, D48).
2. **Two sorts compose, the last as the primary key** (§9.11.1): a sort by
   key 1, then by key 2, puts every row once, ordered by key 2, ties by key 1,
   ties by original position, and no other order of the rows is that one.
   This holds at the interpreter's grade, with the second key's column
   gathered at the first grade, and the two gathers are one gather at those
   positions.
3. **The conditions:** each key's comparison is a strict weak order, so
   equal keys tie: every element type but Float and Result, ascending or
   descending. D105 adds Float keys, ascending (`float_keys_sort_order`). The
   evaluator's term for `샌` is read, not proved, to be the gather at the
   grade.
4. **§9.17.5 stays open** as a question of syntax (a multi-key sort, or
   warnings): the semantics it rests on is now proved.

## D95: The pivot and unpivot round trips

**Date**: 2026-11-29. **Status**: DECIDED (agent, recording what the proofs
establish, on the founder's direction to prove them, 2026-11-29). Spec:
§2.2.3. Proofs: `lean/Garo/Proofs/Reshape.lean`. Opens tracker #75.

1. **Pivot on a complete long table:** when every (row key, column value)
   pair has one row, in key-major order, `맴 (r, c, v)` gives the wide table:
   the row keys, then one column per declared value, each holding its keys'
   values in order.
2. **Unpivot after pivot gives the table back,** with the column key as its
   names, Syms: an enum value becomes the Sym that names it, and a Bool
   becomes `` `false `` or `` `true ``.
3. **Pivot after unpivot is a type error:** the key column unpivot gives is a
   Sym, and a pivot's column key must be an Enum or a Bool (D64.2). So §2.2.3's
   "an Enum decode turns them back" was not true: an enum's decoder reads
   ordinals only (D24.3). A dispatch literal with one arm per value and an
   else arm does turn the names back (example P24). Tracker #75 asks whether
   an enum's decoder should read names too.
4. **The conditions:** the column key is an enum or a Bool; the row key has
   one key type (Int, Sym, Text, Bool, Date, Duration or one enum, not Float);
   the three names differ; the column key's value names differ from the
   three names, since they become the wide table's columns (pivot refuses a
   value named like the row key, and unpivot one named like the column key or
   the value, example P26); the values share one type. A long
   table in another order, or with pairs missing, comes back complete and
   key-major (example P22); no theorem covers that case.

## D96: The join laws D79 left open

**Date**: 2026-11-29. **Status**: DECIDED (agent, recording what the proofs
establish, on the founder's direction to prove them, 2026-11-29). Spec: §6.8.
Proofs: `lean/Garo/Proofs/JoinGaps.lean`. Covers D79.2's pair of names and
D79.4's anti join, index pairs and predicate join.

1. **A pair of key names is a rename** (D66): `잼 (ka, kb) A B` is the
   one-name join on ka after B's key column is renamed ka, for every policy.
   That needs B's key to be a key column and B to have no other column named
   ka, which the join refuses anyway (D57.2, example J21). So D79's and
   D83's laws hold for a pair of names.
2. **A mirror's key keeps its A side's name.** `잰 (`buyer, `cust) buyers
   customers` names the key buyer, and `잭 (`cust, `buyer) customers buyers`
   names it cust (examples J16, J37). D79's mirror law holds for a pair of
   names once the key column is renamed.
3. **The anti join:** `A 잿 B` keeps A's rows whose key is in no row of B,
   with A's columns, in A's order. `(A 잿 B) 잿 C` is A's anti join against
   B's and C's keys together; `A 잿 A` is empty; `A 잿 (A 잿 B)` keeps A's
   rows that have a match, the semi join; and those rows and the anti join's
   are all of A's rows.
4. **The index pairs:** 쟂 gives the inner join's pairs of rows, A's position
   then B's, in the order the inner join reads them.
5. **The predicate join:** `F재 A B` keeps the pairs of rows F gives true
   for, A's rows in order and each one's B rows in order. On key equality
   those are the inner join's pairs, in its order; F재 keeps both key
   columns, and so needs two names (D57.2, example J8). On `true` they are
   the cross join's.
6. **The conditions:** D79's, keys of one type whose `=` is equality. The
   predicate join's F is taken as given, since the evaluator that runs it is
   not proved: the theorems assume F gives one Bool per pair. The loop that
   asks F moved out of the evaluator into `thetaPairs`, unchanged.

## D97: The structure laws of concatenation, cross join and zip

**Date**: 2026-11-29. **Status**: DECIDED (agent, recording what the proofs
establish, on the founder's direction to prove the basic structure laws,
2026-11-29). Spec: §6.8. Proofs: `lean/Garo/Proofs/Structure.lean`.

1. **즘 is associative,** on arrays of one element type and item shape, and on
   tables with the same columns in the same order, each of one type and cell
   shape.
2. **Its identity is the empty array of that item shape and type** (`먼 0 x`),
   or the table with those columns and no rows, on either side. A bare `[]`
   is not one for a matrix: its rank differs, and 즘 refuses it (example
   S16). Two tables whose columns come in another order are refused (S18).
3. **좀 is associative,** the same rows in the same order (A's rows, each with
   B's, each with C's). It has no identity: a table with no columns has no
   rows, so a cross join with it is empty (S21).
4. **짐 on tables of one row count is their columns side by side,** so it is
   associative.
5. **Inner join is symmetric for D79's keys,** `A 잼 B ≅ B 잼 A`: the same columns and rows,
   each in another order. D79 proved the other two alignment laws.
6. **The conditions:** typed columns, so 즘 converts nothing; names that
   differ across tables where a form puts columns side by side (D57.2); and
   for the inner join's symmetry, D79's keys, of one type whose `=` is
   equality, which leaves out Float keys. The
   evaluator's 좀 and 짐 are `pairedRows` at `crossPairs` and `zipPairs`, read
   from the evaluator, not proved. Not covered: 즘 across Int and Float, which
   converts the Ints, and the other zip policies (진 직 징).

## D98: The delta laws of maps, filters and joins

**Date**: 2026-11-29. **Status**: DECIDED (agent, recording what the proofs
establish, on the founder's direction to prove the delta laws, 2026-11-29).
Spec: §6.10. Proofs: `lean/Garo/Proofs/Delta.lean`. Extends D92 from the
aggregates to the operators between them.

1. **A map or a filter of a concatenation is the concatenation of the maps or
   filters:** `F기 (x 즘 y) = (F기 x) 즘 (F기 y)` and `P니 (x 즘 y) = (P니 x) 즘
   (P니 y)`, for an F or P that does not fail and gives one result of one type
   per element.
2. **New rows of A, appended, give the old join's rows, then the new rows'
   join,** in order and column by column: `(A 즘 ΔA) 잼 B = (A 잼 B) 즘 (ΔA 잼
   B)`. An engine joins only the new rows.
3. **New rows of B give the same rows, in another order:** the old join's and
   the new rows' join, but each new pair lands beside its A row (examples X7,
   X8). An engine that keeps the result in the evaluator's order inserts each
   A row's new pairs after its old ones (`innerPairs_append_right_rows`).
4. **A delete is the same law read backward,** applied on each side of the
   removed block, for a map's or filter's input and for A's rows.
5. **The conditions:** the old and new parts of one element type; D79's
   keys; the joined tables' columns well formed, and A's two parts with the
   same columns, each pair of one cell shape. On typed columns 즘 is that
   column-by-column concatenation (`concat_is_catRows`). When an Int part
   meets a Float one, 즘 converts the Ints, which can round them:
   `{x = 9007199254740993}니 (즘 [9007199254740993] [0.0])` is empty, and the
   parts' filters, concatenated, keep the Int (examples X9, X10; found by
   the review). So an engine computes a delta on the new rows as the table
   holds them, after any conversion. A ground table declares its columns'
   types (§7.11), so an engine can convert new rows to them first; the
   statement layer that would do so is not in the interpreter yet.
6. **Not covered:** a grouping's delta, where a new row joins its key's
   group (D83 proved that each row lands in one group, not the groups'
   order); and the outer joins', where a new B row can turn an unmatched A
   row into a matched one, which removes a row as well as adding one.

## D99: The spot-checked laws, proved: resolution, the mean, the decoder

**Date**: 2026-11-29. **Status**: DECIDED (agent, recording what the proofs
establish, on the founder's direction to prove the laws `garo laws` only
spot-checks, filed by group, 2026-11-29). Spec: §3.4, §6.6, §6.10. Proofs:
`lean/Garo/Proofs/Fold.lean`, `FoldTypes.lean`, `Order.lean`, `Lattice.lean`.
The first of several groups; a survey of the 60 checks in `Garo/Laws.lean`
found 17 proved, 10 partly proved and 33 not.

1. **A bare form with a twin primitive is the final** (§3.4, D45.2): `+다`,
   `×다`, `⌈다` and `⌊다`, and the same on scan, resolve to the aggregation
   닫, 달, 닥 and 단 name: one operation, not two that agree
   (`bare_prim_is_final`).
2. **The sort twins** (D48.4): `<사` and `>사` resolve to the comparison 산 and
   삭 use (`twin_comparison`).
3. **A mean is its sum over its count, for Ints and Floats** (§6.12), on a
   lane with an element and nothing absent (`mean_is_sum_div_count_num`).
   A Float lane's sum is the exact sum rounded once, so no Float fact is
   used.
4. **The mean's parts distribute** (§6.6): `당 (A ++ B) = ((닫 A) + 닫 B) ÷
   ((담 A) + 담 B)`, for Ints, when A ++ B has an element (`mean_append`).
   Both items 3 and 4 need an element: an empty lane's mean is absent
   (D45.3), while 0 ÷ 0 is a `domain` error (found by the review).
5. **The decoder inverts the encoder** on all 1080 coordinates
   (`decode_encode`), by evaluating each one, with no axioms.
6. **Not proved here:** the Float form of "the last of a scan is the
   reduce", which needs a lemma about how a failing prefix fails every
   longer one (the scan's equality with each prefix's reduce is proved,
   D77). The later groups take the select, gather, generate, shape, window,
   lift and vowel laws. Two checks cannot be proved as stated: the
   combinators (D58) and `<<` (§4.7) run only through the evaluator and the
   parser, which are `partial def`s.

## D100: The spot-checked laws, proved: the select family

**Date**: 2026-11-29. **Status**: DECIDED (agent, recording what the proofs
establish, on the founder's direction to prove the spot-checked laws, filed
by group, 2026-11-29). Spec: §3.3 (select). Proofs:
`lean/Garo/Proofs/Select.lean`. The second group after D99.

1. **The criterion finals are their bare forms:** 닉 p and 닌 p keep what
   `{x > p}니` and `{x < p}니` keep (D47), for a predicate that does not fail
   and says the same.
2. **A criterion and its complement split the count** (D47).
3. **님 n keeps the first n items** (D47.2), every item when there are fewer.
4. **닞 m has as many positions as `{x}니 m` keeps items** (D47.3).
5. **On non-negative Ints, 닏 p is `님 (담 (닌 p (랃 x))) x`** (D47; D110 makes 닏 a prefix for
   every Int, so the negative case below now gives `[]`): the
   running sums never fall, so the items below p are the first ones. A
   negative element breaks it: `닏 2 [3, -2, 1]` is `[-2]`, and the other
   form gives `[3]` (examples E23–E26).
6. **냄 v k d keeps what `{x = v}내 k d` keeps** (D75): the membership mask is
   each key's membership in the values.
7. **How they are stated:** about the kernels the select terms call, a
   comparison (`pointwise`), the true positions (`whereTrue`), then the
   gather (`gatherItems`). The terms are read from `Garo/Family/Select.lean`,
   not proved, since the evaluator that runs them is a `partial def`. Lanes
   are of one ordered type (not Float or Result) or one key lane.
8. **Not proved here:** 닐 (the running product), 닝 (within σ of the mean)
   and how many windows 닢 keeps after 핟 (D52.2), which goes with the
   window group.

## D101: The spot-checked laws, proved: gathers, generate and windows

**Date**: 2026-11-29. **Status**: DECIDED (agent, recording what the proofs
establish, on the founder's direction to prove the spot-checked laws, filed
by group, 2026-11-29). Spec: §6.5. Proofs: `lean/Garo/Proofs/Gather.lean`,
`Generate.lean`, `Select.lean`. The third group after D99 and D100.

1. **A vector's gather along its axis is its item gather** at positions
   inside it (`gatherAlong_is_items`): a vector has one lane.
2. **Picks:** `엄 (긎 x) x = x`, and `엄 (샂 x) x = 산 x`, for any element type
   (D50.2): the grade's positions are the vector's.
3. **Tiling multiplies the sum** (`닫 (맘 p x) = p × 닫 x`), and **zero padding
   keeps it** (`닫 (깊 0 (막 p x)) = 닫 x`, p at least x's length), for Ints
   (D49, D49.3), all present (D104.4).
4. **Generate:** `튿 dims` is `iota dims`, the row-major positions, so
   `F트 n = F기 (튿 n)`; and `튿 n` has n positions summing to n(n − 1)/2 (D51).
5. **Windows:** after a window sum only the full windows are present,
   `담 (닢 (핟 w x)) = n + 1 − w` for w ≥ 1 (D52.2).
6. **How they are stated:** about the kernels the terms call, on vectors,
   read from the family files. Not proved here: arg-max (D45.7), lookup by
   position keys (D50.4, whose duplicate check runs range loops), the
   identity's row sums and 탇, 턷 (D51). Matrices' lanes are the vowel
   group's.

## D102: The spot-checked laws, proved: the vowel duality on matrices

**Date**: 2026-11-29. **Status**: DECIDED (agent, recording what the proofs
establish, on the founder's direction to prove the spot-checked laws, filed
by group, 2026-11-29). Spec: §3.2 (vowel universality). Proofs:
`lean/Garo/Proofs/Vowels.lean`. The fourth group after D99–D101.

1. **The shared fact:** on an r × c matrix m, the lanes along its first axis
   are the lanes of `맛 m` along its last, in order (`lanes_transpose_leading`),
   and `assemble` commutes with the transpose (`assemble_tr_*`).
2. **ㅓ is ㅏ on the transpose** (D39): `덛 m = 닫 (맛 m)` for a reduce, and
   `럳 m = 맛 (랃 (맛 m))` for a form that keeps the axis, which also covers 선,
   섯 and `헏 w`.
3. **Columns are the transpose's rows** for selecting (너, 넢, 넘), shape
   changes (먹, 먼, 멈) and picking (`암 n m = 엄 n (맛 m)`).
4. **Maps of a reduce:** `{닫 x}가 = 닫`, `{닫 x}거 = 덛`, `{닫 x}그 m = 닫 m`.
5. **A pointwise final with a scalar parameter means the same at ㅣ, ㅏ, ㅓ
   and ㅡ**, shown for 긱 긴 긷 길 on an Int matrix. With a vector parameter it
   does not: each lane pairs with the parameter along its own axis, so
   `갇 [10, 20] [[1, 2], [3, 4]]` is `[[11, 22], [13, 24]]` and 걷 gives
   `[[11, 12], [23, 24]]` (found by the review). And `맛` on a matrix swaps
   entry (i, j) with (j, i)
   (D49.4). Merging then reducing reads the flat run (`담 (믇 m) = 듬 m`, for
   every reduce).
6. **The conditions:** matrices (rank 2) with a lane; per-lane functions that
   do not fail and give one shape and one type per lane; the kernels in the
   order the terms call them, read from the family files. The `require`
   guards and the window-size check are not covered.

## D103: The spot-checked laws, proved: zip, lift and the inner product

**Date**: 2026-11-29. **Status**: DECIDED (agent, recording what the proofs
establish, on the founder's direction to prove the spot-checked laws, filed
by group, 2026-11-29). Spec: §3.3 (lift). Proofs: `lean/Garo/Proofs/Lift.lean`.
The fifth group after D99–D102.

1. **On equal shapes a lift is pointwise** for every policy but
   interpolation (`+밤 a b = a + b`, D53), and so is the zip (`+구 a b = a + b`).
   Interpolation resamples: `+방 [1, 2] [3, 4]` is `[4.0, 6.0]`, where
   `[1, 2] + [3, 4]` is `[4, 6]`.
2. **The flipped operand:** `(F~)박 b a = F박 a b` for every F, on two vectors
   under extend or clip; the alignment is symmetric.
3. **Rows and columns** (D53.1): `+박 m row = {x + row}가 m` when the row is
   as long as a row of m and m has a row, and `+벅 m col = {x + col}거 m` when
   the column is as long as a column of m and m has a column. Both conditions
   are needed: a longer row makes the lift extend while the map's `+` fails,
   and with no rows the lift keeps m's shape [0, c] while the map gives [0],
   having no row to learn its result's shape from.
4. **Extend and clip on vectors** (D53.1): pad then apply, trim then apply.
5. **The inner product** (D54): `둗 a b = 닫 (a × b)` on two Int vectors of one
   length, and `둗 m (틈 c) = m` for an r × c Int matrix.
6. **The conditions:** Int arrays (absent cells allowed, for the padding) and
   a primitive that takes two Ints to an Int (+ - × ⌈ ⌊); operands as
   hypotheses; the kernels in the order the terms call them, with 둗's and
   닫's bodies written out from the evaluator's branches. The checks the
   `pairs` term runs before `pairUnits` are not covered.

## D104: Float sums regroup through their exact state

**Date**: 2026-11-29. **Status**: DECIDED (agent, recording what the proofs
establish, on the founder's direction to prove the Float sum laws first,
2026-11-29). Spec: §6.1, §6.5, §6.10. Proofs: `lean/Garo/Proofs/FloatSum.lean`.

1. **A concatenation's state is the merge of its parts' states**, for any
   number of parts (`stateOf_append`, `stateOf_flatten`). The state is the
   exact sum's units of 2⁻¹⁰⁷⁴ and which infinities appeared (D45.1). Merging
   adds the units and joins the flags. It is associative and commutative,
   with the empty state as its identity.
2. **So a sum built from Float sums is exact through their states.** The sum
   of a lane cut into groups is the groups' merged states, rounded once
   (`float_sum_rollup`). A running sum in a second batch continues from the
   first batch's state (`float_running_sum_append`). And p copies of a lane
   have p times its units (`float_sum_tile`).
3. **Through rounded totals it is not.** With h = 2⁻⁵³, `닫 [1.0, h, h]` is
   1.0000000000000002, but adding the rounded totals of `[1.0, h]` and `[h]`
   gives 1.0 (`float_sum_of_totals`, examples F25–F27). `닫 (맘 3 [1.0, h])`
   is 3.0000000000000004, but `3.0 × 닫 [1.0, h]` is 3.0
   (`float_sum_tile_rounded`, F28, F29). So §6.5's tiling law is for Ints. An
   engine that keeps Float totals for groups or batches keeps their states.
4. **Zeros of either sign, inserted anywhere, leave a Float sum alone**
   (`float_sum_zeros`, F30). So §6.5's padding law holds for Floats: padding
   a lane with absent cells and filling them with 0 keeps its sum
   (`pad_fill_sum_float`), for p at least its length. The lane must have no
   absent cell, for Ints as for Floats: 깊 fills x's own absent cells too, so
   `` 닫 (깊 0 (막 3 [1, `none])) `` is 1, while `` 닫 [1, `none] `` is
   absent (F31, F32). `닫 [-0.0]` is 0.0 (`float_sum_neg_zero`, D60.1).
5. **The mean's idempotence fails at the top of the Float range.** `[2¹⁰²³]`
   has mean 2¹⁰²³, and `[2¹⁰²³, 2¹⁰²³]` has mean ∞ (`float_mean_doubled`).
   That is why `garo laws` checks 당's idempotence on Ints only.
6. **The conditions:** none about Floats. The true forms are integer
   arithmetic on the units. The rounded forms are evaluated on Lean's Float
   model with `decide +kernel`, so the kernel computes them, and only Lean's
   standard axioms are used.

## D105: Float order, proved from Lean's Float model

**Date**: 2026-11-29. **Status**: DECIDED (agent, recording what the proofs
establish, on the founder's direction to build a Float order library,
2026-11-29). Spec: §6.1, §6.4, §6.8, §6.10, §9.17.5. Proofs:
`lean/Garo/Proofs/FloatOrder.lean`, `FloatSort.lean`, `FloatMaxMin.lean`,
`FloatSets.lean`.

1. **Float `<` is a strict weak order on Floats with no NaN**, and `==` holds
   exactly when neither is below the other (`float_lt_trans`,
   `float_not_lt_trans`, `float_beq_iff_tie`). The proof gives each unpacked
   Float a key of three Ints and shows the model's comparison compares the
   keys, so it needs no fact about real numbers. Garo never makes a NaN
   (D45), so this covers every Garo Float.
2. **Two tied Floats are the same bits, or are 0.0 and -0.0** (`float_tie`).
   It rests on the model's unpacking being one to one, apart from NaN
   (`unpack_inj`).
3. **Sorting Floats** (§6.4): 산 and 삭 are idempotent, absorb each other,
   commute with a filter, and 삭 is 산 reversed around a reversal (D48.1), bit
   for bit, since a stable sort keeps tied zeros in their order. The grade is
   the positions in order of value, tied zeros by position
   (`float_grade_is`). Two key sorts compose for Float keys, ascending, as
   D94 proved for other key types (`float_keys_sort_order`).
4. **Float max and min** (§6.1, D89): binary ⌈ and ⌊ are commutative and
   associative bit for bit, and 닥 and 단 are independent of order,
   idempotent, split over a concatenation, and take an insert anywhere
   (§6.10). D89's order, -0.0 below 0.0, is a strict total order.
5. **Float rows in the set operations** (D93): `=` is reflexive and
   transitive among rows of Floats, so A ∪ A, A ∩ A, A ∖ A and "union loses no
   row" hold there with no hypothesis. The zeros are `=`, so
   `즏 [0.0] [-0.0]` is `[0.0]` (U19).
6. **One law fails for Floats: a sorted lane need not be its own running
   max.** `락 (산 [0.0, -0.0])` is `[0.0, 0.0]`, because the sort keeps the
   tied zeros as they came while max orders -0.0 below 0.0
   (`float_running_max_of_sort_differs`). `garo laws` checks that law on Ints
   only. It holds for Floats up to `=`.
7. **The conditions:** no NaN in any operand, which Garo guarantees. The
   theorems are about Lean's Float model, which Lean's `extern` tags say the
   compiled binary's doubles agree with. Comparison between an Int and a
   Float (D90) is not covered. Descending Float keys in a table sort are not
   stated, though the same proof applies.

## D106: The vowel duality holds with a vector parameter

**Date**: 2026-11-29. **Status**: DECIDED (agent, recording what the proof
establishes, on the founder's direction, 2026-11-29). Spec: §3.2. Proofs:
`lean/Garo/Proofs/VowelParam.lean`. Extends D102.

1. **The vowel picks a vector parameter's axis.** With a scalar parameter a
   pointwise map final means the same at every vowel (D102). With a vector it
   does not, by design: `갇 [10, 20] [[1, 2], [3, 4]]` adds the vector along
   each row and gives `[[11, 22], [13, 24]]`, and `걷` adds it down each
   column and gives `[[11, 12], [23, 24]]` (examples R19–R21 in `map.md`).
2. **The duality still holds:** `걷 q m = 맛 (갇 q (맛 m))`, for a well-formed
   matrix m with a column and q with one entry per row of m
   (`pointwise_columns_is_transposed_rows`, R22, and R23–R25 on a 3 × 2
   matrix, where `걷 [10, 20]` fails on the shapes). It is D102's general lane
   theorem, with the pointwise final as the per-lane function: on each lane
   it gives the primitive on each pair, a vector as long as the lane
   (`pointwise_vectors`).
3. **The conditions:** the primitive does not fail on any element of m paired
   with any element of q, and gives absent or the result type. With a q of
   another length, `pointwise` fails on both sides, and the law says
   nothing.

## D107: Three rules decide the edge cases

**Date**: 2026-11-29. **Status**: DECIDED (agent's call, which the founder
asked for on 2026-11-29 to make the edge cases consistent; the founder
then said to do it). Spec: §2, §3.3, §6 (introduction), §6.8, §6.10.
Proofs: `lean/Garo/Proofs/Lift.lean` (`lift_interpolate_same`).

The proofs of D97–D105 turned up several edge cases that looked
inconsistent. Each follows from one of three rules. This decision writes the
rules down and restates the laws within them; no behavior changes.

1. **Lengths are data.** A type fixes rank and element type, never lengths
   (§5.10, D64). So:
   - interpolation (`방`) gives Floats on equal shapes too, and is the zip of
     the two Float conversions: `+방 [1, 2] [3, 4]` is
     `+구 [1.0, 2.0] [3.0, 4.0]`, `[4.0, 6.0]` (`lift_interpolate_same`,
     proved for any function; examples P11, P12);
   - each rank has its own empty value: `[]` is an empty vector, and a
     matrix's is `먼 0 m`, so `즘 [] m` is a type error for a matrix (S14–S16).
2. **Of two equal values, Garo keeps the first:** union, intersection and
   difference, grouping, a stable sort, and a join's key. Max and
   min are the exception, picking by D89's order. So:
   - a join on Float keys is symmetric up to which zero a key holds, since
     the key is the left table's (J38, J39);
   - grouping keys the zeros by the first seen (A15, A16);
   - a sorted Float lane need not be its own running max (D105.6).
3. **Ints and Floats together are Floats**, in literals, arithmetic and
   concatenation. Past 2⁵³ the conversion rounds, so a law that splits a
   collection holds on parts of the result's type (D98's mixed-type
   counterexample). A batch that turns an Int column into a Float one
   changes the old rows too, so an engine recomputes. Comparison is the
   exception (D90).
4. **The cross join has no identity.** It would be a table with one row and
   no columns, and a table's rows are its columns' cells. Changing that would
   change what a table is, for a fold of cross joins nobody writes.
5. **One exception was open** (design-conflicts #76, found by this
   decision's review; resolved by D108, which makes a value record whether
   it has a type yet): an empty array made from typed data, such as
   `먼 0 [0.0]`, can lose its element type, because the interpreter cannot
   yet tell it from the untyped `[]`. Building an array from arrays takes
   the type only from arrays with a present cell, and with none defaults to
   Int: `[(먼 0 [0.0]), (먼 0 [0.0])]` and `금 1 (먼 0 [0.0])` are Int arrays,
   and `즘 (먼 0 [0.0]) [1]` gives the Int `[1]`, where rules 1 and 3 give
   `[1.0]`. Fixing it changes what
   programs return, so it is held for the founder with the two other
   behavior changes the proofs found.
6. **Rejected:** normalizing -0.0 to 0.0 to make Float `=` equality. It would
   reverse D89, which keeps a lone -0.0 as itself. And making `[]` take its
   rank from its use: its brackets state rank 1, and a literal whose rank came
   from its context would need rank inference and a default, for a case
   `먼 0 m` already covers.

## D108: A value records whether it has a type yet

**Date**: 2026-11-29. **Status**: DECIDED (founder, 2026-11-29, taking the
agent's option (a) for design-conflicts #76). Spec: §2, §5.12, §6.
Resolves #67 and #76; amends D45's "an array whose elements are all absent
(or which is empty) takes its type from context".

1. **Only the literals that hold nothing have no type yet:** `[]`, a bare
   `` `none ``, and arrays built only from them. They take the type of what
   they meet, and on their own read as Int (D45). Every other value keeps
   its element type when it holds no present cell, all-absent arrays
   included. So `먼 0 [0.0]` is an empty Float array, and
   `즘 ({x > 5.0}니 [1.0, 2.0]) [3]` is `[3.0]`, as it is when the filter
   keeps a cell (examples E1–E6 in `types.md`).
2. **Why:** a result's type must not depend on whether a cell is present
   (D64, D107's first rule). pandas ran the old rule, ignoring empty and
   all-NA parts when choosing a concatenation's dtype, and reversed it in
   2.1 and 3.0 because a column's type changed with an empty batch. APL and
   BQN keep a type on empty arrays through their prototype or fill.
3. **A side with no type takes the other's**, wherever two meet: in
   pointwise arithmetic and comparison, in 즘 and in an array literal, and,
   for a typed parameter, before a cell runs (`닉 `a []` keeps Syms; a
   count, position or shape parameter is an Int, the type it reads as
   anyway). The check is made on that type, so `` 긷 `none [true] `` is a
   type error: Bools have no `+`.
4. **A typed empty array is type-checked like any other:**
   ``즘 (먼 0 [`x]) [1]`` and `닫 (먼 0 [true])` are type errors (E9, E10).
   They were accepted before, because the check needed a present cell. The
   checks a cell makes before its first unit now see such an array too:
   깊's value must share its type, a lane aggregation must apply to it (`<다`
   on a table with no rows still folds Floats by `<`), 싲's boundaries must
   compare with it, and 닞's data must be Bools. And 닉 닌 닏 닐 require a
   present parameter, since an absent one makes every criterion absent
   (D47.5): ``닉 `none []`` is now a type error, as ``닉 `none [1]`` was
   (`cells.txt` gains ⟨p present⟩ on the four). These are the ways D108
   makes a program fail that ran before.
5. **The type rule agrees:** its reading of a value's type uses the same
   flag, an untyped side takes the other's type, and when no input gives a
   result a type the untyped inputs read as Int. A keyed scan or window over
   no rows takes its element type from the term (a mean over no rows is an
   empty Float array), and the max or min of two Dates is a Date (only their
   difference is a Duration). The type sweep now compares the types of
   results that hold nothing, too: 0 of 79,379 cases disagree, and the
   programs whose type errors no evaluation sees fell from 309 to 1.
7. **One check still waits on a typed function operand** (#68): a filter's
   mask over no units is a function's result that never ran, so its type is
   not known, and an empty mask passes whatever its type. Item 1 of the held
   work, the empty map, gives such results a type by running the function
   once on a stand-in.
6. **A dispatch literal's pass-through** of an absent key with no `` `none ``
   arm has no type of its own, since the literal's type is its arms' (D91).

## D109: A map over no units learns its result's shape from a stand-in

**Date**: 2026-11-29. **Status**: DECIDED (founder, 2026-11-29: run the
function on a stand-in, fail when it fails, and hold that failure as an open
question, #77). Spec: §3.3 (Map), §6.3. Builds on D108.

1. **The problem.** A map with a function operand over no units (a matrix
   with no rows, an empty vector) had no unit to run the function on, so it
   could not know a unit's result shape, and gave a rank too few:
   `{x + [10, 20]}가 (먼 0 [[1, 2]])` was a rank-1 `[]`. Its type promised a
   matrix, so `즘` of it with `[[5, 6]]` failed at run time on a program
   the checker accepts. `기` with a function returning a vector did the same.
2. **The rule.** When the term cannot say a unit's result (a function
   operand), the function runs once on a stand-in made of absent cells, as
   long as a unit would be and of the data's type, and only the shape and
   type of its result are kept (`standIn` in `Core/Data.lean`). So the map
   above is a 0 × 2 Int matrix, and the concatenation is `[[5, 6]]`
   (examples R26–R29 in `map.md`). A record result, from a matrix's rows,
   gives a table with no rows and the record's fields. The result is
   computed, so it has a type even when the stand-in's result had none, as
   a map with units does (R31).
3. **Why this way.** APL, J, BQN and pandas learn an empty result's shape
   by running the function on a fill or prototype. Garo's expression
   functions are pure (§10's one-way write rule), so the run cannot be seen.
   An absent stand-in passes through most operations, so it rarely fails.
4. **When the function fails on the stand-in, the map fails**, naming D109
   and #77 (R30). Every other system falls back silently (J and BQN to
   scalar cells, pandas to a copy of the input), which in Garo would give a
   rank the type does not promise. **This is an open question** (#77): once
   function operands are typed (#68), the fallback could be zero lengths
   with the rank the function's type gives.
5. **Consequences.** D103's map-over-rows law now holds with no rows too
   (R12: the map keeps [0, 2] as the lift does), though its proof still
   assumes a row. §6.3's select-then-map law holds when the filter keeps
   nothing: both sides are empty arrays of F's result type.
6. **Not covered:** the items unit, which a map over a table's rows, a
   filter's mask and a table's shaped cells use, and the grouped forms.
   Over no units they still give the data's type, or an empty Int array for
   a table's rows, in place of F's result: ``{Record {b: x.a}}가`` on a table
   with no rows is an empty Int array. The same stand-in would apply there;
   it would also change the filter's mask and its proofs, so it waits.

## D110: The budget take stops at the first overrun

**Date**: 2026-11-29. **Status**: DECIDED (founder, 2026-11-29: "isn't
stopping at the first overrun what it's supposed to do?"). Spec: §3.3.
Amends D47 and D100.5.

1. **닏 p x keeps the leading items while the running sum stays below p.**
   It stops at the first overrun, so it is a take, as its name "budget-take"
   says: `닏 2 [3, -2, 1]` is `[]`, and `닏 5 [1, 2, 3, -10, 1]` is `[1, 2]`
   (examples E25, E28 in `select.md`). 닐 is the same for the running
   product (E29).
2. **What changed.** D47 defined 닏 as the items whose running sum, through
   the item, is below p: a filter on running totals. On non-negative data
   the totals only grow, so the two agree, and every earlier example holds.
   With a negative element the filter kept items past an overrun because the
   total fell back: `닏 2 [3, -2, 1]` was `[-2]`, a total that counts the 3 it
   had dropped.
3. **The term:** the running total below p, then its running min, which on
   Bools is a running AND, so the mask stays false after the first false.
   `cells.txt` shows the new term for 닏 and 닐.
4. **The law for every Int:** `닏 p x = 님 k x` for k the number of leading
   running sums below p, written `x[닞 (란 ((랃 x) < p))]` (`budget_take`,
   E27; `garo laws` checks it for 닏 and 닐). On non-negative data k is the
   count of all running sums below p, `님 (담 (닌 p (랃 x))) x`
   (`budget_take_nonneg`, D100.5).
5. **Rejected:** the filter (D47 as written), and "the longest prefix whose
   final total is below p", which allows a temporary overrun and gives
   `[3, -2]`. Both stay writable with a running-sum mask.

## D111: Arrays are written in brackets; parentheses only group

**Date**: 2026-12-02. **Status**: DECIDED (founder, 2026-12-02: "parentheses with comma
separation should stop meaning array, we should only use brackets for array"). Spec: §2.1,
§3.3, §5.1, §7.7.

1. **`[4, 8]` is the only array literal.** `(4, 8)` was a second spelling. Glued to its
   syllable, `망(4, 8)`, it also read like a C-style call, which hides that a syllable takes
   one parameter and is curried (D58). A comma inside parentheses is now a syntax error that
   names the bracket form.
2. **What moved:** the spec's examples (`특 [3, 4]`, `틀 [2, 10]`, `망 [4, 8]`, the pivot's
   `[`region, `quarter, `amount]`, the two-name key `잼 [ka, kb] A B`), the example tables,
   the sweeps' probe strings, and the date printer, which writes `Date [2026, 1, 1]` so that
   a printed value reads back as input.
3. **Not moved:** the sentence layer's projection lists (`orders의 (month, amount)를
   어한다`, §9.9). They are not arrays, since an item can rename (`total: amount`), and they
   wait for the §7 rewrite.

## D112: Glued steps make a word that runs left to right

**Date**: 2026-12-02. **Status**: DECIDED (founder, 2026-12-02: "Yes, let's do
little-endian"). Spec: §3.3, §4.2, §7.7. Amends D14 and D58; settles part of #31.

1. **Words read head-last, phrases head-first.** A glued run of steps is one function, a
   *word*, whose steps run left to right: `닫닥` is sum, then max. Words apply to their data
   right to left, as single syllables always have: `닫닥 m` is 닥 (닫 m), while the spaced
   `닫 닥 m` is 닫 (닥 m). This is the mixed headedness of English and Korean compounds (a
   *steamboat* is a boat) inside a head-first phrase grammar, and of APL's operators (long
   left scope) beside its functions (long right scope).
2. **An open syllable takes the whole word before it.** Inside a word each step acts on
   everything before it: a complete syllable runs after it, an open one takes it as its
   operand. `긎닫가` is (positions, then sum) for each row, and `맛.닫가` is `(맛.닫)가`, which
   is what §3.3's precedence line (compose binds tighter than formation) always said.
   Formation now works in every position: `닫거 m` at the start of a line, `+다가`,
   `(닫닥)가`. A symbol, block, group or name directly before an open syllable is its whole
   operand, a step of its own: `긱0+다` is clamp, then reduce by +.
3. **A bare math symbol is never a step**, since it takes two arguments. Glued to an open
   syllable it is the operand (`+다`); otherwise it ends the word, so `x+1` is infix and
   `(닫÷담)` is a fork.
4. **A syllable takes at most one parameter**, and several values travel as one array
   (`망[2, 2]`, D111). So a step always ends right after its parameter, and the parameter can
   glue: `긱0`, `갇b1`. Inside a word the parameter must glue (`깃님3`); a spaced one (`깃님 3`)
   is a syntax error, because it could mean either order. A syllable whose parameter is
   spaced is no word, so `님 2산 x` keeps its meaning, 님 2 (산 x). Named functions still
   curry with any number of arguments (D20).
5. **Data never glues into a word**: `둗 xs`, not `둗xs`.
6. **The dot is the visible glue.** Between ASCII names, which cannot glue (`TierBucket` is
   one name), `Bucket.Tier` is the word; D19's dot already reads "then". `<<` stays the
   math-order spelling for chains of names (D26).
7. **Cost:** a space can now reverse a program without an error: `갇b2깃샂암0 y` adds b2
   first, `갇b2 깃샂암0 y` last. The REPL's explainer shows a word's run order
   ("깃 → 샂 → 암0") against it. No example glued two complete syllables, so no row changed
   meaning (rows W1–W15, W18, W19 in `combinators.md`).
8. **Rejected:** today's head-first glue (it read against Korean compound order and against
   sentences); a fully data-first expression layer (a rewrite of every expression, and it
   gives up writing a function before its argument); splitting ASCII names at capitals
   (breaks `SumMerge` and acronyms, and fights CamelCase); `∘` for `<<`.

## D113: A value before a dot is a pipe, the data first

**Date**: 2026-12-02. **Status**: DECIDED (founder, 2026-12-02: "let's do the dot with the
value on the left, if user so wishes to express more pipeline, but we can also do more
math-like where the input is on the right"). Spec: §4.2, §4.6, §7.7. Amends D19.

1. **Every dot reads "then".** `t.price` is t, then its price; `닫.닥` is sum, then max; and
   now `amounts.{x > 1}니산님3` is amounts, then filter, sort, take 3. D19's ban on a value
   followed by a dot and a function is lifted.
2. **Why:** a query can name its table first and narrow from there, as LINQ, dplyr, PRQL
   and Acadia's `|>` do. The function after the dot is a whole word (D112), so one dot heads
   a chain.
3. **Two spellings, one meaning.** `amounts.닫` and `닫 amounts` are the same application.
   Style: the pipe when the data is the subject (a query), math order for a formula.
4. **Parameters take no pipe:** `긱0.깃` is a word, not 깃 of 0.
5. **Rejected:** a separate `|>`, which would mark data flow apart from composition at the
   cost of a second "then" symbol.
