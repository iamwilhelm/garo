# Mechanical Sympathy Algebra (MSA) — First Pass

## Core Idea

A program has two voices: **intent** (what you compute) and **mechanism** (how the machine does it). These are not a primary layer and a secondary annotation — they are two parallel, co-equal notations describing the same computation, like the treble and bass clefs of a grand staff in musical notation.

In a grand staff, neither clef is subordinate. The treble clef is not "the music" with the bass clef as "optional commentary." Together, they *are* the composition. A beginner pianist may learn the right hand first, but fluency means reading both staves simultaneously as a unified whole. Dissonances and harmonies between the voices are visible at the vertical slice where they occur.

The Mechanical Sympathy Algebra (MSA) applies this principle to array programming. Every array operation has a **mechanical signature** describing how it interacts with memory. When you compose operations, their signatures compose too. Performance problems become visible as **mismatches** between the two voices — like a dissonance at a specific beat — analogous to type errors, but for cache behavior instead of correctness.

The mechanical voice has four dimensions: **Layout**, **Traversal**, **Materialization**, and **Parallelism**. Each dimension has its own composition rules, and together they predict whether a composed expression is cache-friendly.

This framing resolves a longstanding disagreement in programming language philosophy. One camp (represented by Sean Parent) argues that code should express *intent* through named, composable operations. Another (represented by Jonathan Blow and Casey Muratori) argues that code should make the *mechanism* — memory layout, traversal order, cache behavior — explicit and visible. The grand staff says both are right. Intent and mechanism are two voices in the same composition, and writing both is the full act of programming.

---

## The Four Dimensions

### 1. Layout (ℓ) — How data sits in memory

For a rank-*n* array, layout is a permutation of axes `{0, …, n-1}`, where the **last** axis in the permutation is **contiguous** in memory.

```
ℓ⟨0,1⟩   row-major     (axis 1 is contiguous)
ℓ⟨1,0⟩   column-major  (axis 0 is contiguous)
ℓ⟨0,1,2⟩ rank-3, axis 2 contiguous (C-style)
```

Blocked layouts add a chunk size to the contiguous axis:

```
ℓ⟨0,1⟩[64]   row-major, tiled in 64-element blocks
```

**Identity layout**: `ℓ⟨0,1,…,n-1⟩` (C-order / row-major). This is the "default" — no annotation means this.

### 2. Traversal (τ) — How an operation walks memory

```
τ(k)       innermost loop is along axis k
τ(k)[n]    innermost loop along axis k, in chunks of n
τ(k,j)     nested: k innermost, then j
```

**The golden rule**: An operation is cache-friendly when `τ`'s innermost axis matches `ℓ`'s contiguous axis.

```
ℓ⟨0,1⟩ + τ(1)  →  sequential access  ✓  (walking contiguous axis)
ℓ⟨0,1⟩ + τ(0)  →  strided access     ✗  (walking non-contiguous axis)
```

### 3. Materialization (μ) — Whether intermediate results exist in memory

```
μ:full       entire intermediate array allocated
μ:stream     elements consumed as produced, no allocation
μ:block(n)   materialized in blocks of n elements
μ:none       operation is fused, no intermediate exists
```

### 4. Parallelism (π) — How work is distributed

```
π:seq        sequential
π:simd(w)    SIMD vectorized, vector width w (e.g., 8 for AVX-256 float32)
π:par(k)     multi-threaded, partitioned along axis k
π:simd·par   SIMD within threads, threaded across an axis
```

**Constraint**: `π:simd` requires the vectorized axis to be contiguous in layout. You can't SIMD across a strided axis without a gather, which kills the benefit.

---

## Mechanical Signatures

Each array operation `f` has a signature with four components:

```
f : (demand, traversal, produce, materialization)
```

- **demand(f)**: the input layout `f` wants for cache-friendly operation
- **trav(f)**: how `f` actually walks memory
- **produce(f)**: the layout of `f`'s output
- **mat(f)**: how `f`'s output is materialized

Think of `demand` and `produce` as the "input type" and "output type" of the mechanical signature.

### Signatures of BQN-like Primitives

**Element-wise map** (`f¨` or `f⌜`):
```
f¨ : (ℓ:any, τ:any, ℓ:same, μ:full)
```
Preserves layout. Traversal order doesn't matter because every element is visited exactly once. Can always be fused with neighbors.

**Reduce along axis k** (`+´ᵏ`):
```
+´ᵏ : (ℓ:k-contiguous, τ(k), ℓ:k-removed, μ:full)
```
Wants the reduction axis contiguous. Output has one fewer axis. Cache-friendly only if you're reducing along the fast axis.

**Scan along axis k** (`` +`ᵏ ``):
```
+`ᵏ : (ℓ:k-contiguous, τ(k), ℓ:same, μ:full)
```
Like reduce but preserves shape. Same demand: wants the scan axis contiguous.

**Transpose** (`⍉`):
```
⍉ : (ℓ:any, τ:all-axes, ℓ:reversed, μ:full)
```
Reverses the layout permutation. Touches all memory. This is where layout mismatches get *paid for* — it's the mechanical "coercion."

**Replicate/Filter** (`/`):
```
/ : (ℓ:contiguous, τ(last), ℓ:contiguous, μ:full)
```
Data-dependent output size. Sequential read, sequential write. Cache-friendly by nature but output size is unpredictable (relevant for allocation).

**Select/Gather** (`⊏`):
```
⊏ : (ℓ:any, τ:random, ℓ:contiguous, μ:full)
```
Random access on the input — cache-unfriendly by nature. This is the primitive the algebra flags as inherently expensive.

---

## Composition Rules

### Rule 1 — Layout Compatibility (the main rule)

For `g ∘ f`:

```
If produce(f) matches demand(g):
    → cache-coherent composition, cost = 0
    → no relayout needed

If produce(f) ≠ demand(g):
    → implicit relayout (a hidden transpose/copy)
    → cost = O(n), and the relayout itself may be cache-unfriendly
    → the algebra flags this as a MECHANICAL MISMATCH ⚠️
```

This is the analog of a type error. The program is still correct, but the algebra warns you that there's a hidden cost at this composition boundary.

### Rule 2 — Fusion Eligibility

`g ∘ f` can be **fused** (single pass, `μ:none` for the intermediate) if:

1. `g` is **streaming** w.r.t. `f`'s output — it consumes elements in the order `f` produces them, without needing random access to the full intermediate.
2. `g`'s traversal is compatible with `f`'s production order.

```
Fusible pairs:
  (f¨) ∘ (g¨)           element-wise ∘ element-wise     always fusible
  (+´ᵏ) ∘ (f¨)          reduce ∘ element-wise            fusible (consume-as-produced)
  (f¨) ∘ (+´ᵏ)          element-wise ∘ reduce            fusible (map over reduced output)

Non-fusible:
  (⍉) ∘ (f¨)            transpose ∘ element-wise         NOT fusible (⍉ needs full input)
  (⊏) ∘ (f¨)            gather ∘ element-wise            NOT fusible (random access pattern)
```

When fused, the intermediate array is never allocated, and both operations share a single traversal of memory → one cache miss pattern instead of two.

### Rule 3 — Parallelism Compatibility

```
π:simd(w) requires:
    trav(f) innermost axis = layout contiguous axis
    contiguous extent ≥ w

π:par(k) requires:
    axis k has independent iterations (no cross-lane dependencies)
    → reduce along k: NOT parallelizable without atomics
    → map along k: always parallelizable
```

### Rule 4 — Composition of Parallelism

```
(π:simd ∘ π:simd)     →  π:simd if fused, otherwise two SIMD passes
(π:par(k) ∘ π:par(k)) →  π:par(k) if same axis, otherwise nested parallelism
(π:simd ∘ π:par(k))   →  π:simd·par (SIMD within each thread's partition)
```

---

## Worked Examples

### Example 1: Column sums of a row-major matrix

**Intent**: `+´˘ ⍉ M` (transpose, then reduce each row = column sums of original)

**Mechanical analysis**:
```
M has layout ℓ⟨0,1⟩ (row-major, axis 1 contiguous)

⍉ M:
  demand: any
  traversal: all axes
  produce: ℓ⟨1,0⟩ (now axis 0 contiguous)
  cost: O(n²), cache-unfriendly (strided reads or writes)

+´˘ (⍉ M):
  demand: reduction axis contiguous → axis 1 of transposed = axis 0 of original
  produce(⍉) = ℓ⟨1,0⟩, so axis 0 IS contiguous ✓
  traversal: τ(1) on transposed shape = sequential along contiguous axis ✓
  cost: O(n²), cache-friendly
```

**Algebra verdict**: Layout mismatch is *paid* at `⍉`, but `+´˘` afterward is cache-friendly. Total: one expensive relayout + one cheap pass.

**Alternative**: `+˝ M` (reduce axis 0 directly)
```
M has layout ℓ⟨0,1⟩

+˝ M (reduce along axis 0):
  demand: axis 0 contiguous → ℓ⟨1,0⟩
  actual layout: ℓ⟨0,1⟩ (axis 1 contiguous)
  MISMATCH ⚠️ — reducing along the non-contiguous axis
  traversal: τ(0) = strided access
  cost: O(n²) but with cache misses proportional to n/cache_line_size
```

**Algebra verdict**: No explicit transpose, but the mismatch is still there — it's just hidden. The algebra makes it visible.

### Example 2: Fused map-reduce

**Intent**: `+´ f¨ xs` (map f over elements, then sum)

```
f¨ xs:
  produce: ℓ:same as input (contiguous)
  mat: μ:full (intermediate array allocated)

+´ (f¨ xs):
  demand: contiguous ✓ (matches f¨ output)
  traversal: τ(0), sequential
```

**Without fusion**: Two passes through memory. First pass writes intermediate, second pass reads it. If `xs` is larger than L2 cache, the intermediate is evicted before `+´` reads it.

**With fusion** (annotated `⟅+´ ∘ f¨⟆ xs`):
```
  mat: μ:none — no intermediate allocated
  single pass: f applied to each element, accumulated immediately
  one cache miss pattern instead of two
```

**Algebra verdict**: Fusion eliminates the intermediate and halves the cache pressure. The `⟅⟆` bracket makes this explicit.

### Example 3: Matrix multiply

**Intent**: `+˝ ∘ ×⎉1‿∞` (or equivalently `+´˘ a ×⌜˘ b`)

This is where it gets interesting. Naive matrix multiply has three nested loops, and the order matters enormously for cache behavior.

```
For C = A × B, where A is m×k, B is k×n:

Naive (ijk order):
  A accessed row-wise: ℓ⟨0,1⟩ + τ(1) ✓ sequential
  B accessed column-wise: ℓ⟨0,1⟩ + τ(0) ✗ strided!

Reordered (ikj order):
  A accessed element-broadcast: each A[i,k] used n times ✓
  B accessed row-wise: ℓ⟨0,1⟩ + τ(1) ✓ sequential

Tiled (blocked):
  Both accessed in cache-sized blocks ✓✓
```

In the algebra, the BQN expression `+˝ ∘ ×⎉1‿∞` doesn't specify traversal order. The mechanical annotation would:

```
+˝ ∘ ×⎉1‿∞  ⟜tile[64‿64] ⟜order[i,k,j]

meaning: tile both matrices into 64×64 blocks,
         use ikj loop order within each tile
```

Without the annotation, the algebra flags the B access pattern as a mismatch. With the annotation, all accesses are within cache-sized blocks → cache-friendly.

---

## Dynamics — The Warning System

The key insight: **mechanical mismatches are not errors, they're dissonances.** The program is always correct regardless of mechanical annotations. But the algebra gives you three levels of feedback, like dynamic markings that emerge from how the two voices interact:

### Level 1 — Mismatch Detection
```
produce(f) ≠ demand(g)  →  ⚠️ layout mismatch at composition boundary
```
"These two operations want different memory layouts. There's a hidden cost here."

### Level 2 — Fusion Opportunity
```
g ∘ f where both are streaming  →  💡 fusible
```
"These could be a single pass. Mark with ⟅⟆ to guarantee fusion."

### Level 3 — Parallelism Viability
```
trav(f) innermost ≠ layout contiguous  →  ⚠️ SIMD not viable
axis k has dependencies                →  ⚠️ parallel partition on k not safe
```

In the grand staff rendering, these appear as:
- **Yellow marks between the staves** for layout mismatches (dissonances)
- **Blue marks between the staves** for fusion opportunities (potential harmonies)
- **The mechanical staff itself** showing the inferred signature of each subexpression

---

## Composition Table (Summary)

| f ∘ g          | Layout compatible? | Fusible? | Notes                           |
|----------------|-------------------|----------|---------------------------------|
| map ∘ map      | always ✓          | yes      | trivially fusible               |
| reduce ∘ map   | if axes match ✓   | yes      | classic fuse opportunity        |
| map ∘ reduce   | always ✓          | yes      | map over smaller output         |
| reduce ∘ ⍉     | depends           | no       | ⍉ needs full materialization    |
| ⊏ ∘ anything   | n/a               | no       | gather is inherently random     |
| / ∘ map        | always ✓          | yes      | filter-map fusion               |
| ⍉ ∘ anything   | any → reversed    | no       | ⍉ is the layout "coercion"     |

---

## Open Design Questions

1. **Should layout be inferred or declared?** The algebra could work either way — layouts propagate through expressions via the rules, so you could infer everything from the input layout and the operations used. But explicit layout declarations on inputs would make the mechanical properties visible at the call site.

2. **How do you notate the second voice?** The mechanical staff needs its own compact notation — not prose annotations, not compiler output, but authored symbols that a programmer writes and reads with the same fluency as the intent voice. Just as bass clef has its own conventions (different clef sign, often different rhythmic patterns) while sharing the same note vocabulary, the mechanical notation should share BQN's compositional structure while being visually distinct. This is a notation design problem, not an IDE problem — though an IDE can help with rendering (color, weight, spatial positioning).

3. **What about data-dependent shapes?** Filter (`/`) and Group (`⊔`) produce arrays whose size depends on the data. The algebra can describe their access patterns but can't predict cache behavior precisely because the output size is unknown statically. This might need a probabilistic extension.

4. **Interaction with rank polymorphism**: BQN's `⎉` (rank) operator changes which axes an operation applies to, which changes the mechanical signature. The algebra needs to describe how `⎉k` transforms a mechanical signature — essentially remapping which axis is "innermost."

5. **Can the mechanical voice be as compositionally elegant as the intent voice?** BQN's beauty is that a small set of combinators (`∘`, `⊸`, `⟜`, `˘`, `¨`, `⎉`) compose to express complex array operations. Can the mechanical notation have similarly clean composition? Or is the mechanical domain inherently messier? In musical terms: does the bass voice have its own counterpoint, or is it always reactive to the treble?

6. **What is the learning path?** The grand staff metaphor implies a specific pedagogy: learn the intent voice first, become fluent, then add the mechanical voice. This means the language must be fully functional with only the intent staff — like a piano piece that sounds complete as a melody, but gains depth with the bass. The mechanical voice should never be *required* for correctness, only for performance. But the culture of the language should treat single-staff programs the way musicians treat a lead sheet: fine for sketching, but not the finished composition.

---

## The Grand Staff

In musical notation, a grand staff has two staves synchronized along a shared horizontal axis (time). The treble clef sits above, the bass clef below, and both are read together as a single unified score. A vertical line through any point in the score shows you both voices at that moment.

The MSA rendering follows the same principle:

```
   ┌─ intent staff (treble) ─────────────────────────────┐
   │                                                      │
   │      +´˘          ⍉              M                   │
   │                                                      │
   ├─ mechanical staff (bass) ───────────────────────────-┤
   │                                                      │
   │      τ(1)✓        ℓ⟨0,1⟩→⟨1,0⟩   ℓ⟨0,1⟩            │
   │      μ:full       μ:full          given              │
   │      π:simd(8)    π:seq                              │
   │                                                      │
   ├─ dynamics (warnings between the staves) ────────────-┤
   │                                                      │
   │                    ⚠️ O(n²) relayout                  │
   │                                                      │
   └──────────────────────────────────────────────────────┘
```

### Reading the score

A **vertical slice** through any operation shows both voices at that point: what the operation computes (intent) and how it touches memory (mechanism). You read across to see how the voices interact.

A **warning** between the staves is like a dynamic marking — *ff*, *pp*, *crescendo* — that emerges from the relationship between the voices. It's not part of either voice; it's a property of their interaction. Layout mismatches, fusion opportunities, and parallelism constraints all live in this interstitial space.

### Skill progression

A beginning programmer reads only the intent staff. The program is correct and complete — it runs, it produces the right answer. This is like a pianist who plays only the right hand: recognizable, functional, but thin.

An intermediate programmer reads the mechanical staff when debugging performance. They look at the warnings, check for mismatches, and learn to anticipate which compositions will be cache-friendly.

A fluent programmer reads and writes both staves simultaneously. They don't think of the mechanical voice as "optimization" applied after the fact — they hear both voices as they compose, the way a pianist's hands move together. Choosing `+˝` over `+´˘ ⍉` isn't a performance annotation; it's a different voicing of the same musical idea, chosen because it sounds better on this instrument.

### Not an annotation — a voice

The critical distinction: the mechanical staff is not metadata *about* the intent staff. It is not a type signature, not a profiler report, not a pragma. It is a parallel notation that the programmer *authors*, with its own vocabulary, its own composition rules, and its own aesthetic. A program with only the intent staff is a lead sheet. A program with both staves is a score.
