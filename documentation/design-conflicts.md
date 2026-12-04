# Garo Design Conflicts — Working Tracker

Working list of design conflicts/inconsistencies found during the 2026-07-21 review
of spec sections 1–6. The canonical spec is the slate-and-sprite doc **"Garo"**
(local `spec.md` is a frozen snapshot). Append newly discovered conflicts at the end;
mark items resolved as we go. Numbering follows the review conversation.

## HOW CONTRADICTIONS ARE RESOLVED (adopted 2026-11-27)

When two parts of the spec disagree, the one lower in this list is the bug:

1. Ratified decisions (D-entries) — where two collide, the later one wins.
2. Laws that pass `garo laws` for the types they claim (D44). Unchecked laws
   do not count: #54 and §6.6's Float sum distribution were false.
3. Stated priorities and standing doctrines: §1.4's order (compositional
   predictability > array-first > declarative > incremental by default >
   density); D30 (recompute is the oracle); D37 (correctness over
   availability); D39 (a syllable means what its three parts compose to);
   "empty until earned" (a cell gets no syllable until a meaning composes).
4. Prose definitions.
5. Tables and type signatures.
6. Examples and glosses — lowest, because they go stale first (#41, #43, #48
   are examples left behind by later decisions).

Only when this order leaves several readings standing is an item a genuine
choice for the founder. Items settled this way are still recorded as
PROPOSED until the founder accepts them.

## STATUS DASHBOARD (updated 2026-07-24, post D23)

**Decided + committed to spec**: #1–#24 (all), #27–#29, #32, #33 (D20), #35 (D19),
**#21 fully closed (D21 — combine finals = join policy: 잼/잰/잭/쟁/잿/쟂, bare F재
theta-join; absence-tagged unmatched rows; merges = composition + fusion law; swept
through §3.2/§3.3/§5.7/§6.8/§9.4)**. #34 superseded by #35. Decisions D14–D21 in
spec.decisions.md AND applied to the SnS doc. §3.2 ⚠ item 5 resolved by D21.
**#30 expression layer FULLY PINNED (D23 semantics + addendum + D24 surface — in
spec.decisions.md, NOT yet swept to SnS: one sweep after the statement layer
closes #30). Only doctrine D (하면 / guarded declarations / amend placement)
remains.**

**Awaiting user ruling**: none.

**Open design sessions needed (non-blocking)**: #30 remainder (개 signature wrinkle;
dispatch-literal + merge-primitive surface syntax/glyphs; 첨 labeling seam; statement
layer 하면/guarded declarations — doctrine D); #25 residual (tokenizer rules, §12 —
digit-dot-vs-float, glued-formation-then-dot); #26 ranking glyph (with §9.14 rewrite);
template slot design (§7.6 sketch); 에서 semantics-or-cut; §8 einops expansion (user
itch #5); §9.14 deep rewrite onto 렏/렘; §17 missing-data model (direction pinned by
D21: absence as variant, no silent fills; D23 adds: arbitrary Option policies =
dispatch over `some/`none).

**Glyph-verification note**: D21's index-pair join was initially minted as 잦
(ㅈ+ㅏ+ㅈ — wrong vowel!); caught by the decomposition script before it shipped,
corrected to 쟂 (ㅈ+ㅐ+ㅈ) everywhere. Always run the verifier on newly minted
syllables.

**D19/D20 sweep log (2026-07-23)**: §4.1 table (dot def + atop gloss), §4.2 rewritten
("then"; unified field-access rule; value.Function illegal; lexer note; composed-
operand examples), §4.5 (avg-of-squares flipped; 2-train = math-order prose; #32 Id
fix; classification table + new "Named functions — casing and curried application"
subsection with F n / F~ n), §4.6 rationale rewritten ("Why `.` means then"; Avg.닫
now legal), §5.6 ((.) type + constraint example), §6.3/6.4/6.7/6.10/6.11 laws flipped
+ cased (G기 (F기 d) = (F.G)기 d; sort-law LHS swap; variance; Pred니), §7.3
((F기).닫 examples; desugar law G (F a)), §7.8 list. Casing batch: f기/하/사/니/보/
재/개/게/어/트/다/가 → F-forms doc-wide. Known collateral fixed: desugar law's f하고.

---

## Resolved

**#1 — 랗 wrong final consonant.** Scan+trailing+sum was written 랗 (final ㅎ, not a
quality final). Fixed to 랃 (ㄹ+ㅏ+ㄷ) everywhere. ✅ 2026-07-21

**#2 — §3.5 cited "§18" for the legality matrix.** §18 is a TODO stub; the real matrix
is §3.2. References fixed. ✅ 2026-07-21

**#3 — Shape pad/split used vowel ㅐ.** 맥/맹 (ㅁ+ㅐ+ㄱ/ㅇ) broke the table's ㅏ vowel.
Fixed to 막/망. ✅ 2026-07-21

**#4 — Combine sum-merge used vowel ㅓ.** 젇 (ㅈ+ㅓ+ㄷ) vs siblings on ㅔ. Fixed to 졷.
✅ 2026-07-21

**#6 — Phonetic coda neutralization (WITHDRAWN).** Finals ㄷ/ㅅ/ㅈ neutralize in speech,
but spoken form is an explicit non-goal — the design is symbolic/visual. Remaining
cleanup: delete the leftover note "ㅅ on filter may collide with ㄷ on filter (닛)"
(§3.3 Select table); optionally add a one-line "spoken/romanized readability is a
non-goal" design note. Caveat recorded: RR romanization collides on these finals
(맏/맛 both "mat"), so romanization can't be a teaching handle for finals.

---

## In progress

**#7 — Group family can't express raw partition. (RESOLVED 2026-07-22 — all four pinned decisions confirmed; recorded as D17. Index lists confirmed as the partition value; keying-mode finals confirmed; ㅐ/ㅔ locked per D16; combine staged. Also resolves #9: key is a value. Spec application = the sweep, now in progress.)**
- The bare-form rule ("no final ⇒ must take a function") is universal; every Group
  form bundles a per-group aggregation (첟 group+sum, 처f group+apply-f). "Partition
  only, give me the intermediate" is inexpressible — but §6.7's group-reduce law
  (`기 닫 (처 key data) = 첟 key data`) is written in exactly that inexpressible form,
  and §5.2's rank table (`group: n → n+1, adds a grouping dimension`) describes raw
  partition, not the collapsed forms that actually exist.
- Root cause: Group is the only family whose final holds a **fused stage-2 operation**
  (the aggregation) instead of an intrinsic parameter of the operation itself. The
  bare-form rule assumes final ≡ intrinsic parameter; group breaks the assumption.
- **Redesign direction (proposed, not yet written into spec):**
  1. Group finals become **structural keying modes** (stage-1 policies): ㅈ=index
     partition (첮), ㅅ=runs/cut-at-change, ㄷ=running-sum threshold (sessionize),
     ㅁ=N equal-count buckets, ㅇ=quantile bins. ㄱ/ㄴ left empty until earned.
  2. Per-group aggregation moves to the aggregation families with the **ㅐ (grouped)
     vowel** (댇 = per-group sum), which the legality matrix already defines.
  3. Aggregating group finals (첟/척/천/철/첨/청) are deleted as redundant.
- **Four decisions to pin in spec.decisions.md before writing:**
  1. Partition output representation — REOPENED 2026-07-22 after review. Candidates:
     (A) opaque `Grouped k t` (ㅐ-ops the only interface; firewall for raggedness but
     pays the wrapper-type expressiveness tax), (B) naked ragged array (max
     expressiveness; raggedness leaks into every family's semantics), (C) K-style
     index lists — 첮's output (list of Int vectors + key column) is THE canonical
     partition value; value groups materialize via gather on demand. Leaning C.
     Note: the type's real job is bounding where raggedness flows in a §5 built on
     rectangular arrays — NOT policing duplicate spellings (see #21 recalibration).
  2. ㅐ vs ㅔ division of labor — RESOLVED via #22 lock + #24/D16 swap: ㅐ = keyed
     (dyadic fused, 댇 key data); ㅔ = grouped (monadic, consumes the partition:
     덷 p, 렏 p, 섹 p). CONFIRMED 2026-07-22.
  3. Keying-mode finals — CONFIRMED by user 2026-07-22: ㅈ=indices (첮), ㅅ=runs,
     ㄷ=sessionize, ㅁ=N buckets, ㅇ=quantiles; ㄱ/ㄴ empty until earned.
  4. Combine migrates under the same principle **later** (staged; see #21) — its
     conflict-resolution finals are the same smell, but §9.4 rewrite waits.
- Pitfalls identified: (1) without the opaque type, per-group sum becomes spellable
  3–4 ways (댇 / 기 닫 / plain 닫 via rank polymorphism on ragged data); (2) ragged
  data must enter §5 as `Grouped`; (3) ㅐ/ㅔ near-identical glyphs become load-bearing
  (#22); (4) consistency drags combine in (#21) — staged.
- Sequencing note: #8, #9, #14 describe the *current* design; land this redesign
  first so they're resolved by it, not patched twice.

---

## Open — design decisions needed

**#5 — Generate family vowel contradicts its own legality matrix.** The table
(턱/턴/턷/털/텀/텅/터) is built on ㅓ (leading axis), but §3.2 assigns flat-array
generation (iota/zeros/random) to ㅡ and outer-product structure (identity matrix)
to ㅗ; ㅓ's meaning ("leading-axis pattern") matches none of the rows. Either the
table moves to ㅡ (ㅡ-forms: 특/튼/튿/틀/틈/틍/트) or ㅓ is a deliberate choice that
needs §3.2's Generate row rewritten. USER DECISION PENDING.

**#8 — Combine misfiled in the arity table.** §3.3's grouping table puts Relational
in "partially applied — arity 2 — value parameter" (like `긱 0 data`), but Combine
(`A 젝 B`) takes two data arguments, no parameter, and is written **infix** —
contradicting "argument order is always operator → parameter → data." Needs its own
category row + an explicit infix exception. Likely resolved by the #7/#21 redesign.

**#9 — Group's key parameter: function or value?** §5.7 types the key as `(a → k)`
(a function); §2.2's example `첟 department employees` passes a bare column name —
value-class per §4.7's own lexical classification. Both readings live in the spec.
Unifying option: column name denotes its projection function in relational context —
requires an explicit carve-out in §4.7. Likely reshaped by the #7 redesign.

**#10 — "Default vowel" claim false for 4 families.** §3.3's intro says tables use
ㅏ (or ㅣ for map/filter), but Ref uses ㅓ, Group uses ㅓ, Lift uses ㅗ, Generate uses
ㅓ. Ref/Group/Lift look deliberate (just undocumented); Generate is #5. Fix intro to
state actual per-family defaults once #5 is decided.

**#14 — Local (ㅎ) contradicts its group's arity claim.** §3.3 files Aggregation
(ㄷ,ㄹ,ㅎ) as "complete — arity 1 — no parameter," but every Local example takes a
window size (`학 3 data`). Local needs its own row: complete final + required value
parameter. Related: §3.2 ⚠ item 3 (2D windows need two sizes).

**#15 — Train grouping contradicts the BQN claim.** §4.5 says trains "follow BQN's
train semantics," but longer trains group from the LEFT (`(A B C D E)` = `((A B C) D E)`)
while BQN/APL group from the RIGHT (`(A B (C D E))`). Different functions from 5
elements up. Either flip the rule or own the deviation explicitly with rationale.

**#16 — Ref 억/언 ambiguous and duplicative.** "pick greatest / argmax" names two
different operations; value-reading duplicates 닥 (reduce max), index-reading
duplicates 닺 (arg-reduce). Decide what Ref+ㄱ distinctly means or delete the rows.

**#17 — Date mean contradicts the ㅇ-final constraint.** §5.1 blesses `당 dates`
(mean of dates → Date, via durations-from-epoch); §5.4 requires `Num` for ㅇ and
§5.5 types 당 as returning Float. Date is not Num. ㅇ needs an affine-type
dispensation (like ㄷ's Add-or-Concat dispatch) or date-mean is out.

---

## Resolved — mechanical fixes (applied to the SnS doc 2026-07-22)

All six items below applied: #11 both stale lists → eight finals; #12 mean-merge
carved out of the associativity claim with the decomposition pointer; #13 law
corrected to `만 k (막 n data) = data (k ≤ n)`; #18 reference → "Pattern matching
on text"; #19 §4.7 → §4.6 (no inbound refs existed); #20 stale collision note
replaced with the explicit spoken-form-non-goal note (also discharges #6's
optional item).

**#11 — Stale five-final lists.** §3.5 rule 1 says "Quality finals (ㄱㄴㄷㅁㅇ)" and
§3.6 lists the same five conceptual directions — both predate D12 (which added
ㄹ/ㅅ/ㅈ; there are eight). Update both lists.

**#12 — §6.8 claims mean-merge (젱) is associative.** Contradicts §6.1's own table
(mean: NOT associative): ((a+b)/2+c)/2 ≠ (a+(b+c)/2)/2. Remove 젱 from the
associativity claim; give it the sum+count decomposition treatment (§6.10) instead.

**#13 — §6.5 pad/trim round-trip law is false.** `막 n (만 n data) = data (if
original ≤ n)`: comment order contradicts the expression, and identity only holds at
length exactly n — otherwise you get `data ++ fill`. Correct law: `만 k (막 n data)
= data` where k = original length ≤ n (trim undoes pad at the original length).

**#18 — Broken reference "(see §5.1.1)".** No such heading; pattern matching is an
unnumbered subsection of §5.1. Number it or fix the reference.

**#19 — §4 numbering jumps 4.5 → 4.7.** No §4.6. Renumber 4.7 → 4.6 (no inbound
references to §4.7 found).

**#20 — Delete leftover phonetic-collision note.** §3.3 Select table: "ㅅ on filter
may collide with ㄷ on filter (닛) — syllable verification needed." Resolved by #6's
non-goal ruling; visually 닛/닏 are distinct.

---

## Calls APPROVED by user 2026-07-22 (recorded as D15 in spec.decisions.md; spec edits ride the sweep)

Status: #5, #14, #15, #17 RESOLVED; #16 RESOLVED (deletion explicitly approved);
#10 becomes mechanical post-#5. Details:

- **#5 → ㅡ.** Generate moves to the ㅡ vowel (특/튼/튿/틀/틈/틍/트), matching the
  family's own legality-matrix semantics (flat generation). §3.2's ㅗ cell keeps
  identity-matrix-style outer structure as a *non-default* form.
- **#15 → right-grouping.** Longer trains group from the right, matching the claimed
  BQN semantics; no rationale for the left-grouping deviation exists in the spec.
- **#17 → affine dispensation.** ㅇ (mean) accepts `Num` OR affine types (Date/Time):
  mean is an affine combination (weights sum to 1), returns the input type.
  Normalize (깅) stays Num-only. Mirrors ㄷ's Add-or-Concat dispatch.
- **#14 → own arity row.** Local leaves the "complete — arity 1" group; its finals
  are complete but require a window-size value parameter (`학 3 data`).
- **#16 → delete 억/언** (Ref+ㄱ/ㄴ). Both readings duplicate existing syllables
  (닥/단 for values, 닺 for indices); empty cells are legitimate. Flagged for a nod
  rather than silent action since it deletes inventory.
- **#10** resolves mechanically once #5 lands (rewrite the per-family-default intro).

## Discovered during #7 redesign discussion (append new ones below)

**#21 — Group (and Combine) finals duplicate the reduce menu; 첟 vs 댇 double-spelling.**
The lattice defines groupwise aggregation twice: 첟 (group family + ㄷ final) and 댇
(reduce family + ㅐ grouped vowel, per §3.2's own matrix: "GROUP BY + agg"). Same
computation, two syllables — violates single-source-of-truth. Combine's
conflict-resolution finals (젝/젠/졷/젤/젱) are the same transplanted reduce menu;
factoring is bare 제 (align, keep both = SQL join output) + ㅔ/ㅜ-voweled maps
(게f/구f) for resolution. Resolution: the #7 redesign deletes group's aggregating
finals; combine staged as follow-up (§9.4 blast radius; §7–9 under revision anyway).
- RECALIBRATED 2026-07-22: strict "one spelling per computation" was overstated —
  emergent algebraic equivalences are LAWS (§6 exists to celebrate them), not
  defects. The load-bearing motivations for the redesign are (a) raw partition is
  inexpressible (#7) and (b) group's finals are wasted hosting reduce's menu instead
  of group's own keying policies. The systematic duplication (group-ness encoded in
  BOTH an initial axis ㅊ and a vowel axis ㅐ → whole rows of duplicates, violating
  the "three independent dimensions" claim in §4.7) remains a design smell, but a
  softer resolution is acceptable: pick a canonical form, document the other as
  sugar via a law.

**#22 — ㅐ vs ㅔ cells describe the same computation. (RESOLVED 2026-07-22 — division of labor LOCKED, vowels per D16 swap: ㅐ = keyed = dyadic fused, key alongside data (댇 key data); ㅔ = grouped = monadic, consumes an existing partition (덷 p, 렏 p, 섹 p). Deciding rationale in D16: arity mirrored in stroke topology.)**
Original finding: §3.2:
reduce+ㅐ = "GROUP BY + agg", reduce+ㅔ = "reduce by key" — these are one operation
in every cited system (K, pandas, SQL). Proposed split (pinned decision 2 under #7):
ㅔ = keys alongside data (fused, dyadic); ㅐ = consumes `Grouped` (monadic). Note:
ㅐ/ㅔ are visually near-identical, and this distinction becomes load-bearing —
eyes-open acceptance required.

**#24 — ㅐ/ㅔ geometric labels are backwards relative to the glyphs (RESOLVED 2026-07-22 — SWAP chosen, recorded as D16. ㅐ = keyed, ㅔ = grouped; combine renames 제→재/졷→잳/…; #22's division of labor keeps its structure with vowels exchanged.)**
The spec labels ㅐ "split → grouped" and ㅔ "bridged → keyed", but the glyphs say the
opposite: ㅐ draws an H — two rails CONNECTED by an internal rung (a literal bridge),
while ㅔ's tick sits OUTSIDE its two unconnected verticals. The user independently
reversed the labels from memory — evidence learners will too. Options: (a) SWAP the
meanings — ㅐ = keyed/join (combine family renames 제→재, 젝→잭, 졷→잳, 젱→쟁 …;
keyed-reduce = 댇 key data, grouped-reduce = 덷 partition), riding the sweep at
near-zero extra cost pre-launch; (b) keep assignments, demote the geometric story
for these two vowels to "conventional". Interacts with #22's division of labor
(unaffected structurally — only which vowel wears which role).

**#23 — Bare-form function argument: prefix or postfix? (RESOLVED 2026-07-22 — FLIPPED. See D14 in spec.decisions.md. Spec-text application deferred to the #7 sweep.)**
Decision: modifier-reading. Function operands precede the syllable, glued
(`+다`, `f기`, `{x×x}기`, `+복`); value parameters and data stay rightward
(`긱 0 data`, `f하 3 data` — flip functions only). Precedence: value-binding >
compose > formation > application. Composed operands spaced or parenthesized
(`(닫.당)기`). History of the question below.
Current rule: the syllable binds its immediate RIGHT neighbor (`기f data`,
`다+ matrix`). Proposal: function precedes the syllable (`{x+1}기`, `+다`), supported
by TWO of the language's own inspirations: (a) Korean head-finality — readable mode
already places the function first (`+로 다한다`, method-then-verb); (b) BQN/APL
modifier order — the spec's analogy table says 다+ ≈ +´, but BQN writes
function-THEN-modifier (`+´`), so the analogy silently reverses the order it cites.
The current function-after order is consistent with neither inspiration; it follows
"prefix operator, curried application" instead. Costs of flipping: breaks the
"binds right neighbor" RTL rule; raises the same question for value parameters
(`긱 0` → `0긱`?); nudges toward full postfix, which D6 explicitly rejected
(Forth/stack-based). Decide alongside the #7 redesign — bare forms are central to
the group refactor.
- FOLLOW-UP 2026-07-22 (partial application analysis): the flip is viable — formation
  (bare syllable grabs function operand, binds LEFT and tight) is separable from
  application (derived fn consumes data RIGHT); precedence ladder mirrors cleanly
  (compose > formation > application), no new ambiguity. Three new observations:
  (1) UNIFICATION: the ASCII combinator layer already uses operand-before-modifier
  (`×~`, D3) — flipping bare forms to `f기` makes ALL operator-builders bind leftward,
  resolving a live inconsistency between the two modifier systems. (2) GLYPH-ANATOMY
  RULE: function operands attach only to bare (final-less) syllables — they fill the
  empty final's role; value params attach only to final-bearing syllables — the
  operator is complete, values are arguments. "What completes the operator precedes
  it; what it consumes follows." Readable off the glyph. (3) SELF-DELIMITING: with
  prefix operands every unit ENDS in Hangul (`+다`, `{x×x}기`); the ASCII→Hangul
  script boundary marks unit ends in dense code. Sub-decision: flip functions only
  (BQN-exact, keeps 긱 0 data; LEANING) vs flip values too (`0긱 data`; single rule,
  stronger Korean echo, but relitigates D6-adjacent postfix territory). Blast radius:
  every 다+/기f example and §6 law rewrites — land with the #7 sweep.
- FOLLOW-UP 2 (multi-operand analysis): (1) CORRECTION to the glyph-anatomy rule:
  lift is final-bearing yet takes a function operand (복 + A B) — the modifier class
  is "syllables with an unfilled function hole" = all bare forms + the whole lift
  family, not "bare vs final-bearing". (2) INVARIANT: at most ONE function operand
  per syllable, by design — multi-function plumbing is exiled to combinators/trains
  (D3). The only ~two-function case is bare group 처f key (aggregator + key-extractor,
  see #9), and the #7 redesign dissolves it. (3) FRAMING: the real question is
  whether a bare syllable is a FUNCTION (head-initial, Haskell curry — current) or a
  MODIFIER (operand-left, BQN/~ — flip). BQN itself splits these two categories with
  two orders; a partial flip is category-consistent, not inconsistent. (4) Particle-
  mode consistency is ROLE-based, not position-based: the glued prefix operand is an
  incorporated 로-phrase (`+로 다한다` ↔ `+다`); data-position divergence between
  modes is the standing D6 compromise either way. (5) DECIDER: prototype — rewrite a
  page of real examples (§6 laws, a §9 pipeline) in both orders and compare.
  → Comparison page written: `design-conflicts-23-order-comparison.md` (2026-07-22).
  Key data points from producing it: ~80% of §6 laws contain no bare forms and are
  untouched; sentence-mode/relational code (§9.15) is entirely untouched; the flip's
  strongest showing is modifier stacking (기 ×~ → ×~기, one leftward chain) and
  dense-pipeline self-delimiting; its weakest is composed operands (닫.당 기 —
  trailing modifier easy to miss) and the 닫기 Hangul-compound ambiguity (real
  Korean word "closing" — 기-nominalizer coincidence, could delight or mislead).

**#25 — Ref family (ㅇ initial) is homoglyphic with the particle inventory (OPEN, found 2026-07-22)**
ㅇ-initial syllables with pure-vowel bodies ARE the particles: 이 (SUBJ), 에 (LOC),
의 (POSS), 와 (CONJ) — and with finals, 은 (TOPIC = ㅇ+ㅡ+ㄴ) and 을 (OBJ = ㅇ+ㅡ+ㄹ)
are also well-formed ref-family syllables. The current ref column (어/엄, vowel ㅓ)
dodges the collisions, but the legality matrix marks ref+ㅣ, ref+ㅔ, ref+ㅢ as valid
cells whose bare forms would collide outright. Possible resolution: particles are
enclitic (glued rightward onto a preceding noun: orders를) while operators stand
alone — tokenizer disambiguates by attachment — but D14's leftward operand gluing
complicates exactly that boundary in dense mode. Needs an explicit tokenization
rule or a restriction on ref's legal vowels. Discovered while considering what a
grouped ref (materializer) would be: ref bare + ㅔ = 에, a particle homoglyph.

**#26 — §9.14.3 ranking uses an undefined syllable 랜 (OPEN, found during sweep 2026-07-22)**
Row numbering/ranking is written `랜한다` twice in §9.14.3. 랜 = ㄹ+ㅐ+ㄴ — under the
new vowel assignments that's "keyed running-min," not row numbering. Never defined in
any table. Candidates: unpartitioned row number = 람 (running count); within-partition
row number = 렘 (ㄹ+ㅔ+ㅁ, grouped running count over a partition). True SQL RANK
(ties share a number) needs its own design. Sibling typo 랔 ("running max" — final ㅋ
isn't a quality final) was corrected to 락 during the sweep. Resolve when §9.14 is
rewritten on the D17 grouped forms (렏/렘).

---

## SWEEP LOG (2026-07-22) — decisions applied to the SnS doc

Phase 1 (global renames, pre-audited): combine ㅔ→ㅐ (제→재, 젝→잭, 젠→잰, 졷→잳,
젤→잴, 젬→잼, 젱→쟁); generate ㅓ→ㅡ (특/튼/튿/틀/틈/틍/트); old group-aggregation
forms → keyed reduce (첟→댇, 척→댁, 천→댄, 철→댈, 첨→댐, 청→댕).

Phase 2 (sectional): §3.2 ㅐ/ㅔ swap through vowel table, note (arity-topology
rationale), all five matrix blocks, universality table. §3.3 arity section rewritten
(D14 operand order; formation-binds-left; Local/Combine/Group/Lift rows corrected);
group family table → keying modes (첟 sessionize / 첨 buckets / 첫 runs / 청
quantiles / 첮 indices; bare 처 retired); ref 억/언 deleted; per-family default-vowel
intro fixed (#10); lift examples flipped; conceptual-thread table extended. §3.4
rewritten (operand precedes; BQN order now matches). §3.5 ㅁ+ㅐ→ㅁ+ㅔ. §2.2/§3.1 group
descriptions → partition framing. §4: composed-operand examples, ×~기 chains, 2-train
operand, trains right-grouping with new 5-train diagram (D15). §5: rank table split
(첮 n→Partition; ㅐ/ㅔ agg rows), affine mean (§5.4/5.5), §5.7 rewritten (첮/gather/
keyed/grouped signatures; key is a value). §6: fusion laws flipped to D14 order; §6.7
→ partition-aggregate fusion + "indexing closes the ㅈ loop" law; §6.11 summary updated.
§7–9: bare-form flips ({…}기 한다 forms), 처하고→첮하고, §9.8 keyed-forms table
(f개 row), §9.8.2 rewritten on 첮+게, §9.14 prose updated minimally (deep rewrite
deferred to the §7–9 revision), stale "keyed vowel ㅔ" prose → ㅐ, 랔→락 typo.

Still open / deliberately deferred: combine stage-2 factoring (#21, staged); #25
(ref/particle homoglyphs); #26 (ranking glyphs); §9.14 deep rewrite on 렏/렘; §12–14
evaluation-model sections are sketch-level and were only touched where they cited
bare forms.

**#27 — Is there a left-to-right pipe at the expression level? (OPEN QUESTION, raised by user 2026-07-22)**
User asked whether glued syllable juxtaposition (당닫) could mean |>-style pipe
(당 first, then 닫), i.e. 닫.당 ?= 당닫. Today 당닫 is ill-formed: glued
Hangul-Hangul only means formation (operand + OPEN syllable, e.g. 닫기), which is
parameterization, not sequential application. Spaced 당 닫 data = 당(닫 data) — RTL,
same as `.`. Defining glued complete-complete pairs as pipe would make a SPACE flip
dataflow direction (당닫 vs 당 닫 reversed) — a severe footgun — and add a third
composition direction, blurring D6's two-level split (expression RTL / sentence LTR
via 하고). Cheaper candidates if a dense LTR pipe is wanted: an ASCII combinator per
D3 (e.g. define `.~` = flipped compose, or a dedicated symbol). Unresolved.

**#28 — §7.5's worked example contradicts D17: does a 로-key auto-promote plain reduce to keyed reduce? (OPEN, found 2026-07-22)**
§7.5 writes `[shipped된] orders의 amount를 month로 닫한다` and glosses it as
GROUP BY month + SUM — but 닫 is plain reduce (trailing axis); under D17 the grouped
sum is 댇 (keyed vowel), and §9.8 now correctly writes `month로 댇한다`. Two possible
rulings: (a) the 로-key PROMOTES a plain aggregation to its keyed form in readable
mode (닫 + 로 ⇒ 댇 semantics — convenient, but the syllable no longer says what it
does, violating priority #1); (b) the keyed vowel is mandatory and §7.5's example is
simply stale (predictable, but readable mode loses the "vowel is a default the
particle overrides" story of §8.1 — note the same tension exists for named axes,
where particles DO override the vowel). This is the bridge question between the
particle layer and the D17 redesign; resolve at the start of the §7 revision.

**#25-EXPANDED — Full grammar-word homoglyph audit (2026-07-23): the clash is systemic, not ref-only.**
Programmatic decomposition of every §7 grammar word against the lattice. Active
clashes (glyph = defined or plausible operator cell): 가 SUBJ = map bare (the sweep's
§3.4 cites `f가 ≈ f¨`!); 다 = reduce bare (inside 하다/한다/이다/보인다); 하 = local
bare, 한 = local-min (`한 3 data`); 고 = map+ㅗ outer ✓ (inside 하고); 이 = ref+ㅣ ✓;
에 = ref+ㅔ ✓ "pick from each group"; 서 = order+ㅓ bare (inside 에서); 보 = lift
bare (inside 보인다); 를 = scan+ㅡ+ㄹ (plausible flat running-product); 는 =
select+ㅡ (~ cell). Now-empty-by-luck (D15 deletions): 은/을/인 (ref ㄴ/ㄹ finals
gone). Truly safe (vowel outside the 9): 와/과/된/하면's 면. Consequence: the
"particles are enclitic, operators stand alone" tokenization story cannot survive
dense mode (no spaces = no attachment signal), and even readable mode needs an
explicit rule for 하-initial words (하고 connector vs 하 windowed-apply formation).
Resolution axes: (a) kill dense mode's no-whitespace claim; (b) reserve the
grammar-word syllable set (operators may not use those exact glyphs bare); (c)
positional/morphological tokenizer rules. Interacts with #29's 하-as-boundary
reinterpretation, which would RESOLVE most of it: after 하, ending-vocabulary;
elsewhere, operator-vocabulary.

**#29 — §7 root-cause reframe: sentence layer re-skins expression semantics instead of owning statement semantics (OPEN — direction proposed 2026-07-23)**
User named the itch: §7 feels bolted-on. Diagnosis: §7 was written as "readable
mode" — a second SYNTAX for the same computations §1–6 already express (를=apply,
로=formation operand, 하고=compose, 하다=verb-ize an operator). But §2's stack
promises a second SEMANTICS: signals, laziness, naming, persistence. Proposed
reframe: sentences are STATEMENTS about expressions — declare (은/는…이다), execute
(…한다), defer ([…한/된/인]), sink (보인다), template (unbound slots) — whose slots
CONTAIN §1–6 expressions. Two grammars, one boundary: expression grammar =
D14 formation-left/apply-right RTL + trains, no particles; statement grammar = SOV,
particles fill stage-function holes, LTR via 하고. Under this: 하 is NOT a dummy
verbalizer — it is the visible expression→statement boundary marker (like the
ASCII→Hangul seam in D14), which also defuses most of #25-EXPANDED; 하고 is THE
pipe (resolves #27: no expression-level pipe); 한/된/인 are the lazy-query formers
(layer-3, not "past tense"); a stage is a function with one hole, 를 marks what
flows through, 와/로/에 fill remaining holes (`matrix를 weights와 ×하고 닫한다` =
닫(×(matrix, weights))). Templating: a sentence with unbound particle slots is a
prepared statement — typed slot binding, injection-safe by construction; topic
persistence (§9.7) composes related queries. PENDING user confirmation before §7
rewrite.

**#30 — No conditional execution exists anywhere in the language (PART 1 DECIDED as D23 2026-07-24; statement layer still open)**
하면 is listed in §7.2 and specified nowhere; no expression-level branch primitive
exists either (no if/match; enums promise exhaustiveness checking with nothing to
check). Candidate shapes: 하면 as statement-level stage guard; expression-level
match on enums; or FP-style "conditionals are filters" doctrine stated explicitly.
Needs design.

*Resolution, part 1 (D23 — expression layer)*: four-doctrine survey (A merge / B
function-indexing / C closed-sum match / D guards); J+BQN precedent — choose in
expressions, guards in blocks — matches Garo's two-grammar split. Chosen: B+C
unified as **keyed-arm function literals** (`{ `pending → Reserve, … } : Status →
V`) — syntax not data (Elixir multi-clause fn / Haskell \case precedent; tabulation
isomorphism, apply-only interface), function-class, exhaustiveness checked at
formation vs the enum's closed set, totality carried in the arrow type. Dispatch
semantics primary (partition→per-arm vectorized→scatter-back over 첮); merge is an
engine-side if-conversion rewrite when arms total, AND a user primitive framed as
selection (ㄴ-adjacent zip-pick, np.where-class), never as conditional. Arms
deduped + unordered; else-arm binds the unmatched key; open types require else.
Ranges-become-keys: classify (첨 + enum labels, cardinality-checked) then dispatch.
`if` = 2-key Bool dispatch; Option policies = `some/`none dispatch. Function-valued
collections REJECTED (role integrity / relational hygiene / exhaustiveness). Kay
stance: early-bound in code, late-bound in DATA; doors open for totality-typed
partial dispatch + Erlang-style per-name rebinding. Lattice home: keyed map 개.
*Part 1 addendum (ratified 2026-07-25)*: 개 operand = `Key → Group → r` key-first
curried; no arity overloading (currying makes modes indistinguishable); key-ignoring
functions are a VOWEL error — D16 routes them to ㅔ (`F게 (첮 key t)`); law
`{\k G}개 key data ≡ scatter-back (G게) (첮 key data)`; arms length-preserving
(scatter-back replays 첮 indices; map = structure-preserving; aggregation→댇,
filtering→select).
*Part 2 (D24, ratified 2026-07-25 — surface)*: dispatch literal = the existing
⇒-lambda generalized (pattern position: Sym literal | identifier; identifier arm =
else, binds key; no keyword — dodges #25); *(2026-07-27 additions)* newlines are
free inside literal braces (commas separate arms, trailing comma legal — multi-line
is the expected spelling for 3+ arms); `_` is the conventional discard identifier
(an identifier pattern that binds nothing — else-arm without using the key);
implicit-arg blocks (`{x + y}`) are the terse arm-body idiom — nested blocks:
inner x/y/z SHADOW outer (name the outer via ⇒ when both are needed) — state in
§7.8 at sweep; bare implicit-x arm bodies (no inner braces) REJECTED — would make
value-arms vs constant-function-arms syntactically ambiguous; Pick = stdlib idiom over dispatch with
projection arms (mask-merge leaves the semantics; if-conversion is engine-only
lowering; ONE branching construct); enum names = function-class ordinal decoders
(`Tier 0 = `small`), 첨 stays partition-valued with operand labeling keys
(cardinality check, empty buckets retained vs SQL GROUP BY); **arity doctrine
(general scope): value arity caps at two; tables absorb arity** — steering column
→ ㅐ key slot, payload columns → one table; configured unaries → currying;
clip/between/lerp → composition. Watch-list: amend/UPDATE (the genuine 4-ary) →
statement layer.
*Statement layer, ruling 1 (ratified 2026-07-27) — the temporality rule*: **a
condition (하면) never changes what kind of sentence it's attached to.** Guarded
한다 = check once when reached, run or skip (still one-shot). Guarded 이다 = the
formula's value holds only while the condition holds (still maintained). The third
reading — "every time X happens, do Y" (standing alert / trigger / doorbell) — is
NOT spelled 하면 and is DEFERRED to a dedicated future statement kind (Korean
vocabulary reserved: 하자마자 "as soon as", 마다 "on each"), to be designed with
its occurrence machinery (what counts as a firing, debounce/throttle toolbox,
missed-occurrence policy). Rationale: sentence endings stay trustworthy (한다
always at-most-once, 이다 always maintained); the occurrence subsystem is a real
subsystem, not something an "if" should smuggle in; formulas structurally avoid
the half-updated-world bugs that fire-on-change constructs breed (cf. CRH-0032).
Accepted wart: the natural-reading standing-alert sentence (`price가 100을 넘하면
Alert한다`) means run-or-skip-once until the trigger kind exists; compiler should
recognize the shape and suggest the right form.
*Statement layer, D25 (ratified 2026-07-27) — 하면 fully designed*: temporality
rule + false-case = explicit absence with use-site policies (Fill now / Require now
/ Hold future) + two pre-body attachment slots (Korean grammar match; postposed
illegal; mid-pipeline rejected) + plain-Bool conditions (binding guards deferred)
+ 아니면 else (chainable; discharges Option) + **program model: unordered
declaration constellation + ordered execution script; no assignment** + grammar-
vocabulary division (Korean = grammar, expression layer = vocabulary; policies are
stdlib functions, not particles).
*D27 (ratified 2026-07-28) — multi-clause definitions*: adjacency required
(scattering = AOP/plugin door, rejected; cross-cutting = signal composition with
deliberate one-line coupling; loud-vs-silent deletion failure modes decisive);
two forms distinguished by endings — unordered 이다-set (disjoint claims,
overlap = loud runtime error, compile-checked in the one-enum special case) vs
ordered 이고-chain (one sentence, first-match, order legal because
within-sentence); topic elision in contiguous clause blocks (§9.7 topic
persistence at statement layer). Overlap-error mechanics → §17 IOU.
*D28 (ratified 2026-07-28) — the update statement*: ground/derived split (ground
= schema-only declaration, sole mutation target; writes to derived REJECTED
permanently); one-way write rule (script writes ground; constellation read-only;
feedback loops unrepresentable; purity license holds by construction); swap
(`t를 expr로 바꾼다`) = sole mutation primitive, schema-preserving, atomic per
statement with full propagation between statements; targeted sentence
(`t에서 P한 것의 col를 v로 바꾼다`) = sugar by desugaring law, mask (P가 t) =
delta witness, both forms writable (sugar ⊂ primitive); **에서 RESOLVED** =
locative of effectful statements; insert(넣는다)/delete(지운다) same pattern.
Deferred: transactions, concurrent-writer merge (PowerSync/CRDT session, with
§10).

**#30 CLOSED (2026-07-28). SWEEP DONE (2026-07-29).** Conditionals complete:
D23+addenda / D24 / D25 / D26 / D27 / D28 — all applied to the SnS doc in one
pass (17 edits): §3 keyed-map gloss; §4.7 `<<` + §4.8 conditionals (new); §5.1
exhaustiveness/nonredundancy + enum decoders; §6.11 dispatch laws (new; old
summary renumbered 6.12, three law rows added); §7.1 endings (하면/아니면/이고);
§7.2 program model + mutation-sink pointer; §7.4 에서 resolved; §7.8 pattern
literals; §7.9 guards / §7.10 multi-clause / §7.11 ground tables & mutation
(new); §19 populated from this tracker. Local spec.md mirror refreshed with the
identical edits (banner → 2026-07-29, D14–D28).
*D26 (ratified 2026-07-27)*: math-order compose minted as `<<` (punctuation-class
— the fork-middle-tine constraint kills any infix-function/operator route; law
`A << B ≡ B.A`; right-assoc; dot NOT flipped — field access rides dot's
left-feeds-right rule; `$`/`<|` rejected as application ops, redundant with RTL
grammar; no `>>`). Sweep with §4 material.
*New open surface item (2026-07-27)*: the scalar/elementwise bucketizer ("Bucket
boundaries x" in D24-era sketches) should likely be a LATTICE operation, not
stdlib — it is interval-index/bins, precedented as the DYADIC reading of grade
(BQN dyadic ⍋ = Bins), i.e., a candidate cell in the order family (ㅅ) with the
index final (ㅈ). Check the §3 matrix for the cell's status; mint the glyph ONLY
via the decomposition verifier (standing rule). 첨 then factors as
bins→group-by-ordinal→label. Stdlib `Bucket` was a search-before-building miss.
*D23 Addendum II (2026-07-28, external-review pass)*: fusion law restated
denotationally (pointwise = semantics; branch-packed partition = legal
factorization) with its now-explicit PURITY PRECONDITION (legal only because
expression arms are pure; error-order under packing filed to §17); 첮 index
lists = partition + inverse-permutation witness; precedent anchors added (NESL,
Futhark match-flattening, rank polymorphism, window-fn vs GROUP BY);
"coherent lifting" replaces "same denotation across carriers"; nonredundancy vs
exhaustiveness named. **NEW OPEN QUESTION: payload-carrying variants** — D23
text already binds Option payloads (`{ `some m ⇒ m }`) but enums are bare Syms;
general ADTs + typed heterogeneous arm binding undesigned (interacts with
deferred binding guards + §17 Option API).
*New open questions spawned by the conditionals sessions*: trigger statement kind
(occurrence subsystem: 하자마자/마다, firing definition, debounce toolbox,
missed-occurrence policy, Hold); **BINDING PATTERNS (consolidated 2026-07-28)** —
one future design unit merging (a) binding guards at the statement layer (D25
deferral: "if there's a pending order, cancel IT" — test + bind the witness) and
(b) payload binding in expression arms (Addendum II gap: `{ `some m ⇒ m }` —
match + bind the payload; general ADTs/heterogeneous arm typing) — same
primitive, "a pattern that binds," surfacing at both layers; the shipped
else-arm-binds-key rule is its degenerate case; design ONCE with one syntax or
risk two incompatible binding forms; pressure sources: Option-consumption
friction (D25) + payload variants (Addendum II); stdlib naming language
(Latin vs Korean — tokenizer safety vs aesthetics); 첨 boundary inclusivity
(left-closed default vs pandas right-closed).

## SPEC BLIND SPOTS (structural TODOs — added 2026-07-27)

Distinct from design conflicts: these are spec sections that are a header + sketch
+ TODO, i.e., never designed at all. Ordered by dependency/urgency:

1. **§10 Reactive & Incremental Semantics — RESOLVED (#37, D29–D34, swept
   2026-08-04).** §10.1–§10.6 now written; deferrals filed in §19 (trigger
   kind, §17 queue, convergence-operator surface, concurrent writers).
2. **§17 Error Model — RESOLVED (#38, D36–D41, swept 2026-08-10).**
   §17.1–§17.9 now written; deferrals filed in §19 (product identity,
   trigger/effects cluster, mint pass, sketch-profile design).
3. **§18 v0 Operator Table.** The consolidation gate: the authoritative list of
   legal syllables + type signatures. Needs §5 precision. Also where the standing
   glyph-verification rule gets a permanent artifact.
4. **Implementation-gate trio**: §12 Lexing (tracked as #25 residual — homoglyphs,
   digit-dot, IME interaction), §13 Parsing (two-level parse, train detection),
   §15 Surface Grammar (formal EBNF unifying §3/§7/§8/§14).
5. **§16 Runtime Model.** Mode selection (batch/incremental/lazy), memory layout,
   where fusion laws and the D24 if-conversion lowering actually apply.
6. **§11 MSA + §14.8 MSA evaluation.** The "second voice" — performance
   annotations. Explicitly correctness-neutral, so deferrable furthest.
7. **§19 Open Questions.** Meta: the spec's own open-questions section is an empty
   TODO while this tracker holds everything — populate from this file at sweep
   time.
8. **14 ⚠ matrix cells** — mostly the ranked-vowel (ㅢ) row across families
   ("map/reduce/scan/filter at rank-k"): marked plausible, never specified.
   Needs one ruling: are ranked forms v0 or explicitly deferred?

**#31 — Whitespace semantics underspecified (OPEN, raised by user 2026-07-23)**
What's pinned: particles glue to their noun (enclitic); D14 single-token operands
glue to their syllable; composed operands sit spaced, bound by precedence
(value-binding > compose > formation > application); spaced complete-complete
juxtaposition = RTL application (당 닫 data). What's NOT pinned: whether `f 기`
(spaced identifier before open syllable) forms or errors — identifiers are
value-class per §4.6, so unglued formation may be unresolvable for identifier
operands (gluing may be SEMANTIC there, not style); whether 하-initial grammar
words require preceding glue (닫하고 vs 닫 하고); dense mode's no-whitespace claim
(dead per #25-EXPANDED?). Needs one authoritative table in the §7 rewrite.
*Partly settled 2026-12-02 by D112 and D113:* glue between complete syllables now has a
meaning (a word, run left to right), an open syllable takes the whole glued word before it
in every position, a parameter glues to its syllable (and must inside a word), and a value
before a dot is a pipe. §7.7's table carries these rows. Still open: identifier operands
(`f 기`), the 하-words' glue, and dense mode.

**#29 addendum (2026-07-23) — 하고 justified against the duplication knife; desugaring principle pinned.**
User challenged: if the reframe kills 하다 for re-skinning, why keep 하고 (≈ flipped
compose)? Resolution: 하고 is DEFINED by desugaring (`a를 f하고 g한다 ≡ g (f a)`) —
no independent semantics, fusion laws apply through the desugaring. What it uniquely
provides is category, not computation: (1) stages are where particle slot-filling
binds non-piped arguments — the mechanism the language chose INSTEAD of BQN's ⊸/⟜
bind combinators (§4.6/D3 rationale); deleting stages forces bind combinators back
or kills einops-style multi-axis pipelines. (2) LTR bodies are D6's explicit choice
(RTL-everything rejected as inside-out). (3) Compose builds function VALUES
(nameable, passable); 하고 builds statement BODIES (no free-floating value) — the
Elm <<-vs-|> / ML compose-vs-let category split. Principle for the rewrite:
"Compose when you want a function; pipe when you want a body." Corollary: #27
CLOSED (no expression-level pipe, ever). Sub-decision: tacit pipelines (source-less
하고 chains as function values) REJECTED — that niche belongs to compose/trains;
pipeline requires a bound source or topic.

## §7 REWRITE LOG (2026-07-23) — statement-layer reframe applied to the SnS doc

#28 RESOLVED as D18 ("particles bind holes, never drill them"; spatial vowels =
defaults, structural vowels = contracts; 로-promotion rejected; §7.5 example now 댇).
#29 APPLIED: §7 rewritten as the statement layer — new structure: intro (two
grammars + desugaring law), 7.1 하-boundary + endings table, 7.2 statement kinds
(execute/declare/defer/sink; 한·된·인 reframed as lazy-query formers), 7.3 stages as
functions-with-holes + "compose for functions, pipe for bodies" (#27 closed in-spec),
7.4 honest particle inventory (이/가 gloss corrected; 에서 marked reserved), 7.5
slot-binding rules (D18) + fixed worked example, 7.6 templates sketch (?slot syntax
PLACEHOLDER — full design open), 7.7 whitespace rules table (#31 addressed; dense
no-whitespace claim retired per #25). 7.8 anonymous functions kept as-is. Old
7.6 named-axes content folded into 7.5/§8.1 pointer.
Remaining §7-adjacent open items: #30 conditionals (하면 reserved), template slot
design (types/partial binding/instantiation form), 에서 semantics-or-cut, #25
residual (닫하 formation vs 닫+하고 needs the expression/statement mode rule stated
in §12's tokenizer spec), §8 einops expansion still owed (user itch #5).

**#32 — §4.5's nested-train example is wrong, and exposes the missing identity function (OPEN, found 2026-07-23 while writing BQN comparisons)**
§4.5 glosses `((닫 ÷ 담) - ×~)` as "deviation from mean." As a fork it computes
(mean x) − (x·x) — mean minus square, not deviation. Correct deviation-from-mean is
(identity − mean): the fork needs an identity function (BQN's ⊢), which no Garo
table defines — BUT the §3.2 matrix already marks ref+ㅡ = "identity / pass-through ✓",
i.e. 으 is the natural glyph, just never promoted into an operator table or example.
(BQN sidesteps identity here via bind: -⟜(+´÷≠).) Fix: correct the example to
(으 - (닫 ÷ 담)), add 으 to the ref family table. Caveat: 으 adjacency to 으로/은/을
homoglyph territory (#25) — check tokenization before promoting.

**#33 — Curried application for named functions (OPEN, raised by user 2026-07-23)**
User wants `{f n x}` → just `f n` (definition knows the arity; partial application
implicit). The syllable layer is ALREADY curried — "긱 0 is a partially applied
function" is the spec's own language, and §5.5 signatures are curried types. The
blocker for named functions: identifiers are value-class in the lexical
classification (§4.6), so `f n` can't be recognized as application, and `(f g)`
couldn't be train-vs-application disambiguated. BQN solves this exact problem with
identifier casing (lowercase=value, Uppercase=function); Garo variable names are
English-only by notation rule, so casing is available: `F n` = partial application.
Payoff: closes the D3 bind gap almost entirely — `F config` replaces `{f config x}`,
and `F~ n` (flip, then curry) binds the SECOND argument — the ⊸/⟜ pair recovered
from existing machinery, no new symbols. Cost: a casing convention with semantic
weight. NEEDS DECISION.

**#34 — LTR compose `.~` — arguably already derivable; bless it? (OPEN, 2026-07-23)**
User wants function-value composition that reads left-to-right. Observation: the
dyadic-~ rule (`x f~ y = y f x`) applied to `.` — which §5.6 types as a first-class
dyadic function — gives `f .~ g = g . f` with NO new rules, exactly parallel to
`x -~ y`. Chained: `f기.~긱 0.~닫` = map f, then clamp, then sum — one LTR function
value (composition is associative, so grouping is moot). Combinatorially it's the
Q combinator (C B), derivable in the BCKW basis — consistent with D3. Does NOT
violate the §7.3 fence: the fence is value-vs-body, not reading direction — `.~`
builds a VALUE, so it lives on the compose side; #27's rejection targeted glued
juxtaposition (space-flips-dataflow footgun), which `.~` avoids via explicit symbol.
Also enables dense single-stage sentences: `data를 (f기.~긱 0.~닫) 한다`. Open
sub-question: does ~ modifying a combinator need an explicit grammar blessing
(currently ~ is specified as modifying "functions"; `.` qualifies by its §5.6 type)?
NEEDS DECISION (lean: bless, show in §4.3).

**#32 addendum — 으 as identity hits the bare-form rule.** Promoting 으 (ref+ㅡ,
"identity/pass-through ✓" in the matrix) as a niladic identity function violates
the universal bare-form rule (no final ⇒ must take a function operand) — the exact
exception shape we just eliminated for bare 처 (D17). Options: (a) identity as a
final-bearing ref form (which final means "everything"? none cleanly); (b) stdlib
named function — requires #33's casing to be usable in trains (`(Id - (닫÷담))`);
(c) accept 으 as the one sanctioned niladic bare form (bad precedent). Note D15
right-grouping already removes the INNER parens: `(으-닫÷담)` is the correct
5-train for x − mean(x). Interlocks with #33.

**#34 addendum — implicit juxtaposition-as-LTR-compose REJECTED (2026-07-23).**
User asked if `.~` could be omitted (juxtaposed function values = LTR chain).
Rejected: juxtaposition is fully spent — open adjacency = RTL application (D6),
paren adjacency = trains (forks would be destroyed; same surface, irreconcilable
reading), glued adjacency = formation (D14). A fourth delimiter context would make
`A B C` mean three different things by enclosure — priority-#1 violation (mode
bookkeeping over compositional reading). Precedent: juxtaposition-as-composition is
the defining commitment of concatenative languages (Joy/Factor) = the pure-postfix
paradigm D6 already rejected. Implicit LTR already exists at exactly one altitude,
guarded by its delimiter: 하고 in statement bodies. Expression-level LTR stays
explicit as `.~` — the symbol is the direction marker.

**#34 addendum 2 — chirality framing (2026-07-23).** Trains cannot be LTR by
construction: a train is an expression with the data deleted (erasure identity:
`(닫 ÷ 담) x` ≡ `(닫 x) ÷ (담 x)`), so it inherits the expression grammar's hand;
LTR trains under RTL application would make parens reverse execution order and
break erasure. The only free choice is per-grammar handedness (which side data
sits): right hand = prefix/RTL/math/APL, left hand = postfix/LTR/concatenative,
where juxtaposition-as-composition comes free. Garo is deliberately HETEROCHIRAL:
expression layer right-handed (APL grain), sentence layer left-handed (Korean SOV
grain), 하 marks the seam. Under this framing `.~` is the left hand's composition —
the point-free image of 하고 (delete the data from a pipeline, `.~` chains remain) —
exactly as trains are the point-free image of RTL expressions. Use this framing in
§4.3/§7.3 when #34 is blessed.

**#35 — The dot is already bidirectional: compose reads RTL, field access reads LTR (LATENT CONFLICT, named 2026-07-23; proposal attached)**
`닫.당` = 당 first (dot reads right-to-left); `orders.amount` = orders first (dot
reads left-to-right). Same glyph, opposite reading directions, patched by lexical
classification. Likely the root of the user's recurring LTR discomfort (#27, #34).
PROPOSAL (Option D, "dot means then"): redefine `f.g` = g∘f (diagrammatic /
method-chain order). Consequences: (1) field access UNIFIES with compose — every
dot reads "feed left into right"; (2) RTL compose keeps its own spelling — the
2-train atop `(당 닫)`, juxtaposition being the right hand's territory (chirality:
trains = erased RTL expressions); each direction ends with exactly one idiom;
(3) `.~` never enters the language — #34 SUPERSEDED; (4) 하고 becomes dot's
statement-altitude sibling; (5) map-map fusion reads as `(f.g)기`. Costs:
Haskell/math ∘ defectors misread initially (D3 rationale amended: method-chain
audience ≫ Haskell audience; glyph unchanged, tradition swapped); full `.`-example
sweep (pre-launch); lexer must split digit-dot-Hangul from floats. CRUX
SUB-DECISION: `value.function` (UFCS-style `data.닫`) stays ILLEGAL (recommended) —
dot = {value.field projection, fn.fn LTR compose} only, preserving the §7.3 fence
(LTR dataflow is statement-only). Full-LTR postfix expressions re-examined and
re-rejected (RPN arithmetic cliff, D6 stands). Modifier-left/application-right
tension resolved by reframe: formation is MORPHOLOGY (word-internal order),
application is SYNTAX — "bird-watcher" precedent; typologically normal, BQN
precedent. USER DECISION PENDING.

**#35 addendum — where Haskell-order composition lives after the flip.** Not ∘ (D3
bars Unicode) and no new glyph: the 2-train atop `(f g)` IS math/Haskell-order
composition — and it matches mathematics' other standard notation for composition,
plain juxtaposition (AB for composed linear maps, fg(x)=f(g(x))). Haskell's `f . g`
⇄ Garo `(f g)`; in applied position bare juxtaposition already does it (당 닫 data).
The train form is needed only for the unapplied function value.

**#21 — RESOLVED 2026-07-23 (D21).** Combine finals = unmatched-row policy: 잼 inner
(ㅁ exact), 잰 left (ㄴ upright-left = preserved side, ⟕), 잭 right (ㄱ leg-right,
⟖), 쟁 outer (ㅇ balanced), 잿 anti (ㅅ complement), 쟂 index-pairs (ㅈ); bare F재 =
theta-join match predicate; ㄷ/ㄹ empty (cross stays on ㅗ). TWO directional finals
kept per user (symmetry; decisive argument: pipelines lock the primary positionally,
so role-swap isn't free mid-pipeline). Mnemonic survey recorded: all other ㄱ/ㄴ
pairs read the VERTICAL axis (ㄱ≈⌈ ceiling, ㄴ≈⌊ floor); the join pair is the one
documented horizontal-axis use. Absence-tagged unmatched columns (no silent identity
fill — abolished); merges = align+zip composition with fusion law; semi-join not
minted (relative clauses = EXISTS). SWEPT: §3.2 (ㅜ cell deprecated, ⚠5 resolved),
§3.3 (combine table + header + arity row + lift example), §5.7 (join signatures),
§6.8 (rewritten), §9.4.2-9.4.5 (rewritten; 왼/오른/양 dead), 로 재하/재한→잼, §9.17.4
and §14.6 examples, summary tables. §17 owes the full missing-data model (direction
pinned: absence as variant).

**#36 — ㄱ/ㄴ mnemonic lens-ambiguity surfaced and DOCUMENTED (2026-07-23).** User
read ㄱ's bar as a static barrier (making 긱 clamp-below "feel backwards") and
asc/desc via travel-direction (making 산=ㄴ feel backwards). Ruling: assignments
KEPT — the governing rule is operation-identity: ㄱ-forms are BUILT FROM max
(push toward / keep / lead with the greater; 긱 is literally max curried, matching
닥/락/학 — the learn-once consistency that must not break; APL precedent `0⌈x`;
math's ceiling FUNCTION = round up). Confounds named and warded off in a new §3.3
"How to read ㄱ/ㄴ" paragraph (barrier-reading and travel-reading explicitly called
out; ⌈/⌊ anchored as rounding functions, not lids). Third mnemonic-ambiguity
incident (after ㅐ/ㅔ, join pair) — standing lesson: every glyph mnemonic must have
its ONE reading rule stated in the spec, or readers confabulate their own.

**D21 ratification log (2026-07-24).** Rulings 2 (쟂 index-pair join), 3 (잿
anti-join, no semi), 4 (absence-as-variant, silent fills abolished) explicitly
RATIFIED by user. Ruling 1 previously ruled (two finals, 잰/잭 stroke assignment).
Ruling 5 pending final nod after dict-merge walkthrough — key clarifications
recorded: dense/expression composition works (not sentence-only; 쟁 infix on keyed
series + fill + zip); the old 잳 baked a silent identity-fill INTO the glyph (the
behavior ruling 4 abolishes — rulings 4 and 5 are one decision, two views); the
one-word form returns via D20 named functions (stdlib SumMerge/MaxMerge candidates —
library cost, not lattice cost); fill/skip vocabulary (채 placeholder) lands with
§17.

**D22 minted + ruling 5 RATIFIED (2026-07-24).** #21 now closed in full. Keyed lift
백/밴/뱀 (glyphs verifier-checked) fill the matrix's lift+ㅐ "align by key matching
✓" cell; null policy = the @ over-slot ((+ @ Fill 0)백); Fill stdlib curried;
SumMerge-style named merges = library not lattice. Applied: §3.3 lift section
(keyed-lift block), §3.2 matrix cell annotated, §9.4.4 restructured (series route
dense / table route sentence), §6.8 fusion law extended to the lift route. D22
recorded in spec.decisions.md. Deferred hooks: §17 Option API (Fill's home,
propagate/left-wins policies), #30 branching for arbitrary policies.

**#37 — §10 Reactive & Incremental Semantics (design session OPENED 2026-07-29)**
The most urgent blind spot (SPEC BLIND SPOTS item 1): D25 (guard flips →
`some↔`none propagation, glitch-freedom), D27 (overlap-error graph mechanics),
D28 (per-statement epochs, delta witness, §6.10 classes) all issue IOUs here.
Session agenda: (1) semantic contract — value semantics per epoch, deltas
engine-only; (2) graph construction — static vs dynamic (active-branch)
dependencies; (3) cycle policy & recursion (stratified Datalog-style fixpoint
vs acyclic-only v0); (4) absence & error in the graph (Option contagion, what
an errored signal holds); (5) epoch lifecycle (epoch 0, external inputs, eager
vs demand); (6) delta interface (D28 witness + §6.10 + DBSP completeness).
*D29 (ratified 2026-07-29) — preamble, part 0*: ancestry = spreadsheet →
materialized views → incremental computation, NOT the FRP signal traditions
(research pass: Elm 0.17 removed signals-as-user-model, not continuous time —
Elm was always discrete/first-order; Rx = event algebra mis-sold as app
architecture — hot/cold + flatten-policy zoo = the do-not-import checklist;
Conal's continuous-time claim correct but domain-scoped to time-as-subject;
ledger ≠ trajectory). Borrowed insight = Fran's two-type split: Behavior
(이다 signals; algebra = value algebra lifted pointwise, ZERO new vocabulary;
glitch = soundness violation) vs Event (trigger kind; temporal/policy algebra —
multiplicity, merge policy, debounce; race = native pathology). Bridges filed
event-side with the trigger kind: hold/stepper (= D25's shelved Hold, now
principled), changes/edges, snapshot. Boundary doctrine: ONE internal clock
(epoch sequence); autonomous external clocks serialize ONLY via script writes
to ground tables — the ground table IS the built-in event→behavior latch (D28
shipped it unnamed); v0 leaves occurrence plumbing to the host; trigger kind
later = in-language authoring; concurrent writers = more sources at the same
serialization point; Event subsystem's future scope = asynchronous ingress only.
Applied as §10.1 (SnS + mirror).
*D30 (ratified 2026-07-30) — semantic contract, part 1*: value semantics per
epoch — `value(S) = eval(body(S), ground-state)` is the DEFINITION; incremental/
vectorized/lazy execution unobservable (purity license, third use). A pure-
recompute engine is fully conforming; recompute = the conformance oracle
(patched ≡ recomputed, property-testable — the oracle IVM systems lacked).
Performance explicitly NOT in the semantic contract. Rejected: B deltas-as-
values (= occurrences = Event type, D29 bars it; audit logs → script or future
trigger kind) and C restricted-dialect guaranteed-IVM (Oracle REFRESH FAST /
pg_ivm approach — leaks engine limits into semantics). Agenda item 6 DEMOTED to
§16/§11 (§10 keeps the licensing clause only); item 3 flagged: recursion stays
stratified regardless of ruling. Remaining agenda: (2) static vs dynamic deps,
(3) cycles/recursion, (4) absence/error propagation, (5) epoch lifecycle.
*D31 (ratified 2026-08-04) — static dependencies, part 2*: deps = free signal
names in the body, ALL branches, compile-time (visible graph = true graph;
acyclicity decidable; conservative — cycle through never-co-active branches
still errors). Dependency ≠ demand: unchosen branches never forced; per-form
contract — ordered 이고-chain short-circuits (positional error exposure);
unordered 이다-set forces ALL guards (disjointness IS the semantics) except
the compile-proven enum case (forces scrutinee only, compiles to dispatch,
cheaper than the ladder); unordered guard-error ⇒ disjointness unverifiable ⇒
signal error state even with a clean winner (mechanics → item 4); unordered =
commutative/parallelizable. Equality cutoff = engine license (unobservable
under D29/D30). Functions SIGNAL-BLIND (lexically complete extraction;
Svelte-3 leak avoided; shippable); door specified: capture lists
`{mode | …}` → inferred effect-polymorphic rows (Koka-style; array langs are
typed-via-inference — Futhark/Dex/Remora — so no ML-ward drift). REJECTED:
dynamic discovery (its 3 payoffs — library blindness, scalar-granularity
topology, demand≫space — all fail here; dynamic graphs = scalar granularity's
compensation; collections relocate selectivity to the data plane).
*D32 (ratified 2026-08-04) — cycles & recursion, part 3*: constellation cycles
illegal PERMANENTLY (self-reference included; no asterisk on D31); recursion =
node-local convergence operator at the EXPRESSION layer (`Converge step seed`
placeholder; surface deferred to §4/§18 session; APL ⍣≡ precedent — fixpoint
as combinator, not self-reference). Two fragments split by a syntax-shaped
check: MONOTONE (whitelisted ops on the accumulator — union/join/project/
filter-vs-frozen; "by operation, not proof"; §6.1 gains a monotonicity
column) ⇒ guaranteed termination + least fixpoint (no self-supporting junk);
GENERAL (non-monotone steps) ⇒ Kleene iteration under FUEL, exhaustion = loud
§17 error (win-move oscillation contained, not prevented). Stratification BY
CONSTRUCTION: frozen inputs during the epoch + DAG topological order = the
strata; cross-signal negation-through-recursion structurally unrepresentable.
Semi-naive (frontier Δ; BFS generalized) = the operator's delta rule, engine
license under D30; naive loop = oracle. REJECTED: Datalog self-referential
clause surface (cost model handed to invisible engine strategy; global
stratification; asterisk on the DAG) — keep the mathematics, not the surface;
D27 clause sets stay non-self-referential. Remaining agenda: (4) absence &
error in the graph, (5) epoch lifecycle.
*D33 (ratified 2026-08-04) — absence & error, part 4*: three-state discipline
— value / absent / error; absence IN the type (Option t, guarded declarations
only, dischargeable Fill/Require/아니면, auto-lifts pointwise), error NOT in
the type (graph state; any signal; div-zero/D27 overlap/D31 guard-error/D32
fuel). Error propagates unconditionally WITH PROVENANCE (root, kind, epoch);
dependents don't run bodies; NO in-constellation recovery in v0 (SQL/spread-
sheet precedent: COALESCE for NULL, nothing for errors; IFERROR arrived 2007).
Node eval all-or-nothing: errors originate in expressions, LIVE at graph
level; named wrinkle — one bad row poisons a collection signal (coarser than
scalar spreadsheet) → §17 refinement axis, D21 tagged rows precedent. Epoch
COMMITS on error (facts stand; rollback inverts authority); settled ≠ healthy;
script read of errored signal fails loudly. Glitch-freedom covers all state
transitions. Recovery door SPECIFIED: reification at a marked point — Try →
`ok/`err + D23 dispatch (scalar), tagged-row lifted form (collection; errors
become data, recovery is a query); Rescue = sugar; unmarked recovery forbidden
permanently; blocked on §17 taxonomy (payload shape). Try = FUNCTION not
particle (D25 vocabulary division; particles mark roles, closed lexer class);
Korean attemptive 보다 (해 보다) noted as statement-level door; spelling →
stdlib-naming pin. Remaining agenda: (5) epoch lifecycle.
*D34 (ratified 2026-08-04) — epoch lifecycle, part 5, AGENDA COMPLETE*: epoch
0 dissolves (grounds start EMPTY; constellation well-defined over empty state;
seeding = ordinary inserts; no uninitialized state); EAGER as semantics — the
as-if contract with error surfacing as a new observable (every error
evaluation would surface, consumed or not; disjointness checked unread;
demand-as-semantics rejected as silent-until-read); engine free in strategy,
must match observables — skips require provable unobservability (unchanged
inputs or total body); deliberately narrows D30 freedom (errors are part of
recompute-from-scratch); unconsumed signal = compile warning. Timing
restated: epoch sequence = script statement sequence; single writer v0.

*D35 (ratified 2026-08-04) — small-pins pass*: (1) ROW ORDER SEMANTIC —
tables are lists not bags (kdb precedent; array fusion forces it; equality
ordered; D30 oracle plain comparison; §18 obligation: per-op output order —
preserve / first-appearance keys / left-major joins); (2) 에/에서 by Korean
DIRECTIONALITY — insert 에 (toward), delete/targeted-update 에서 (at/from);
D28 gloss refined to the locative-family rule; (3) 첨 LEFT-CLOSED — boundary
opens its bucket (np.digitize/histogram/APL-J interval index; pandas
right-closed rejected); covers the future bins op; (4) ㅢ ROW EXPLICITLY
DEFERRED to §8 — all 14 ⚠ cells out of v0, §18 built without the row,
row-vs-rank-combinator decided there, no ㅢ mints until then. Swept: §2.2,
§5.1, §5.7, §7.4, §7.11, §3.2 ⚠6, §19 (SnS + mirror).

**#38 — §17 Error Model (design session OPENED 2026-08-06)**
The dependency bottleneck (see §19 item 2's queue). Agenda: (1) failure
ontology; (2) taxonomy + inspectability; (3) absence API completion (Fill/
Require/채; aggregate-over-`none ruling); (4) Try reification; (5) row-scoped
errors; (6) error identity under packing; (7) script layer.
*D36 (ratified 2026-08-06) — failure ontology, part 1*: THREE TIERS —
constellation error states (D33; display/contain/live) / script statement
failure (halt at statement; nothing undone, nothing continues; provenance
chain flows into the halt report) / panics (outside the semantics; no program
can observe one; Rust's recoverable/unrecoverable split). NO SILENT
CONVERSION: T1→T2 only at a read; T2 never→T1; T3 touches nothing
programmable. Unification of error with absence REJECTED after honest
consideration (IEEE NaN precedent; R's NA/NaN muddle; ruling: market-closed ≠
divide-by-zero is load-bearing). ERROR-POSSIBILITY IN TYPES, INFERRED — the
`!err` channel: computed by the totality analysis D34 already mandates,
propagated along graph edges (static shadow of D33 contagion), never written,
tooling shows the why-chain; Try consumes it later; conservative verdicts
accepted. One analysis, three uses (skips/display/Try). Suppressed-tradeoffs
audit recorded; items dark-vs-degraded, halt-vs-accumulate, partial script
effects, provenance fork, error identity, resource line = agenda 2–7, OPEN.
*New open door (2026-08-06) — SKETCH PROFILE / demotion dial*: exploratory-vs-
production strictness raised by user; insight: the runtime is ALREADY sketch-
friendly (error states = red cells, epoch commits, rest lives — the
spreadsheet affordance); "gradual" in Garo would be a COMPILE-BLOCKING dial,
not gradual typing — demote selected static errors (non-exhaustive dispatch,
undefined names as Hazel-style typed holes) to inferred-!err runtime error
states in a sketch profile; promote back to compile errors in production.
One semantics, two profiles. Taxonomy hook: reserve error kinds
`unhandled_case, `hole. NOT designed now; filed with §17 taxonomy + §12–§16
compiler workflow.
*D38 (ratified 2026-08-07) — taxonomy, part 3*: expected failures are
absence not error (Parse : Text → Option Float; no `parse_error); closed
NON-EXHAUSTIVE kind enum `domain/`fuel/`overlap/`guard/`require + reserved
`unhandled_case/`hole (else-arm always required in kind dispatch); payload =
(kind, root, epoch, site, detail); KIND IN-CONTRACT, provenance
DIAGNOSTIC-ONLY (programs branch on what, never where/when; system/logs/
hosts see everything — orchestrator practice; auto-remediation
anti-pattern; widen-later ratchet; engines free to compute blame
best-effort; oracle: presence+kind observable, attribution
quality-of-diagnostics).
*D39 (ratified 2026-08-10) — vocabulary stratification, part 4*:
COMPOSITIONAL LAW ratified (syllable meaning = f(initial,vowel,final);
word-puns coincidental; no word-glyphs ever) → 채 RETIRED (ㅊ+ㅐ reads
keyed-group; 채우다 pun rejected). Fill/Skip = LATTICE-CLASS: Fill → ㄱ map
(generate ㅌ rejected by input-shape test — spec consumed vs data consumed;
caution: absence-fill ≠ manufactured-cell fill for pad/overtake, BQN
fill-element precedent — same English word, keep apart); Skip → ㄴ select
(by presence). GLYPHS NOT YET MINTED — deferred to a verifier-gated MINT
PASS (needs §3.3 finals table; Latin names are placeholders; queue with
§18/Converge-surface/bucketizer mints). Require = partial primitive
FUNCTION (÷ species; BQN `!`); Try = COMBINATOR-TIER MODIFIER on functions
(BQN ⎊ Catch; `Try F` first-class; consumes !err; supersedes "Try expr"
form; punctuation-class spelling candidate per D26). ZERO-KEYWORD property
named: infix primitives / lattice / combinator tier / named functions /
grammar — no keywords anywhere.
*D40 (ratified 2026-08-10) — absence API, part 5*: ONE FILL everywhere
(D22's @-slot Fill ≡ direct Fill; glyph swap = pure renaming, syllables are
function-class); AGGREGATION PROPAGATES over Option (`닫 amounts : Option
Float` — D33 auto-lift extended uniformly to folds; SQL's silent skip
rejected with its history as foil: no Option type = two-option menu, three
NULL theories, AVG denominator trap; 가로's third door = propagate + typed
one-word discharge: Fill/Skip/type). Skip is length-changing (leaves the
row-space deliberately).
*D41 (ratified 2026-08-10) — parts 6–9, AGENDA COMPLETE*: Try SHIPS in v0
(all blockers discharged; Try : (a → b !err) → (a → Result b)); row-scoped
errors = the `(Try F)기` IDIOM, zero new constructs (compound-interest
ledger: 4th occurrence); ERROR IDENTITY = deterministic first-error in
pinned traversal order (row-major per D35, RTL/inside-out across
subexpressions; in-contract — completes evaluation-order unobservability;
Java-not-C++; cost = error-path min-reduce); SCRIPT LAYER halt-only,
unreified (host = handler; future = ONE effects-shaped design gated on the
PRODUCT-IDENTITY question, now pinned as §19 large item 1; Tier-2 wall =
pre-built handler boundary).

**#38 CLOSED (2026-08-10). SWEEP DONE (2026-08-10).** §17 designed
end-to-end: D36 (ontology + !err) / D37 (correctness + holes) / D38
(taxonomy + inspectability) / D39 (vocabulary stratification) / D40
(absence API) / D41 (Try/identity/script). Swept to the SnS doc: §17.1–§17.9
written; §3.5 gains rule 0 (compositional law); §4.1 gains the Try
combinator note; §5.9 added (!err channel pointer); §6.11 error-order IOU
discharged (→§17.7); §7.9 absence-API pointer; §10.5 recovery paragraph
updated (door → designed); §19 rewritten (§17 resolved; product-identity =
new large item 1; MINT PASS consolidated — Fill/Skip/bucketizer/Converge-
surface/Try-spelling + naming pin; sketch profile → medium; 보다 attemptive
folded into trigger item). Mirror refreshed identically (banner →
2026-08-10, D14–D41). SPEC BLIND SPOTS item 2 resolved.

*D37 (ratified 2026-08-06) — correctness over availability, part 2*: dark
over degraded (whole-signal poison default; tagged-row form = the marked
opt-in); halt over accumulate (make -k tradition rejected as default; future
accumulate = marked construct); partial-script-effects hazard accepted
pending transactions; TYPED HOLES promoted door→direction (one semantics,
two compiler profiles; demotion to !err error states; Hazel/-fdefer lineage;
lands with §12–§16). Through-line: availability is always a word in the
text; correctness is what silence means.

**#39 — The mint pass (OPENED 2026-08-10; PARTIAL SWEEP 2026-09-05)**
*D42 (partial, ratified through 2026-09-05)*: `?` MINTED as Try's spelling
(`?F ≡ Try F`); NINTH QUALITY FINAL ㅍ minted (pieup; absence-aware/over-
the-present; sieve mnemonic; ㅋ/ㅌ/ㅎ/clusters rejected — confusability +
the 랗-typo-legitimization argument) with cells 깊 (gip; map+ㅣ+ㅍ, fill,
arity 2) and 닢 (nip; select+ㅣ+ㅍ, skip, arity 1 — first arity-1 select
final); Latin Fill/Skip RETIRED; D22 slot → (+ @ 깊 0)백; skip-aggregation
= 닫 (닢 x) composition. D40 objection dissolved twice (markedness ≠
multi-token; reduce's final slot makes one-glyph skip-reduce impossible).
FAMILY WALK ratified: reduce/order/group displaced (compositions are the
spelling); lift/ref/combine already absence-native; scan/local = documented
gap AMENDED — expressible via compound-state scan + projection & the
prefix-sum trick, GATED ON BINDING PATTERNS (3rd pressure source);
mapAccum glyph DECLINED (glyphs = parallel bulk; words = sequential escape
hatch); shape pad-with-`none unification flagged to §8; generate 틒 empty
until earned. Verifier script = permanent artifact
(packages/garo/tools/verify-syllable.py), registry includes ㅍ.
Swept: §3.3 (nine finals + ㅍ rows in map/select + walk paragraph), §3.5
rule 0', §4.1 (? row), §7.9, §17.5/§17.6/§17.7, keyed-lift examples, §19
(SnS + mirror; banner → 2026-09-05, D14–D42). REMAINING in #39: 샞 bins /
Converge word / Latin naming (each presented once, discussion owed);
future thread: scan/local ergonomics post-binding-patterns.

**#37 CLOSED (2026-08-04). SWEEP DONE (2026-08-04).** §10 designed end-to-end:
D29 (preamble/ancestry) / D30 (semantic contract) / D31 (static graph) / D32
(recursion) / D33 (absence & error) / D34 (lifecycle). Swept to the SnS doc:
§10.2–§10.6 written (contract, graph, recursion, states, lifecycle); §19
rewritten from this tracker (large item 1 resolved; §17 entry enriched with
the session's queue — Try payload, tagged rows, fuel, guard-error, script-side
reads; NEW large item: convergence-operator surface; concurrent-writers item
gains distributed sequencing; medium items gain delta-interface demotion +
§6.1 monotonicity column; small pins gain bag-vs-list + Try spelling; doors
gain capture-lists→effect-rows, content-addressed identity, 보다 attemptive).
Local mirror refreshed identically (banner → 2026-08-04, D14–D34). SPEC BLIND
SPOTS item 1 resolved. Blog-outline doc "Blog Outlines/Reactivity: dynamic
tracking, granularity, closures" created in SnS from the session's static-vs-
dynamic Q&A (linked from Blog Posts index).
*Small pin (2026-07-30) — bag vs list: is row order semantic?* Tables read as
ordered (산 sort, 님 take, positional alignment — 첮 index lists, scatter-back,
D28's mask all assume shared column length AND order), but the spec never rules
it. Needs one sentence: tables are list-semantic (order is part of the value)
or bag-semantic with order only after 산. Affects equality, set ops (§9.12),
dedup, and the D30 conformance oracle (recompute must reproduce ORDER to be
comparable). File with §5.7/§9 sweep.
*Note (2026-07-30) — distributability audit (hypothetical only, NO scope
change).* Farming constellation evaluation over a network needs: purity/
determinism (FULFILLED — D28/D30), failure recovery by recompute (FULFILLED —
D30's recompute clause IS Spark-style lineage), partitionable ops (FULFILLED —
§6 laws are distribution contracts; §6.10 marks the non-decomposable), static
dep graph (FULFILLED — pending #37 item 2), confined effects (FULFILLED — the
boundary doctrine's natural cut: constellation ships, script stays home with
the clock), shippable code identity (UNDEFINED — Unison-style content
addressing is the door; nothing forecloses it), distributed epoch sequencing
(UNDEFINED — v0 implies a single sequencer; multi-writer = the deferred
concurrent-writer session), error/timeout semantics (UNDEFINED — §17). Five
fulfilled (four as side effects of decisions made for other reasons), three
undefined, zero violated.

---

## Found 2026-11-23 — dense-rewrite experiment and the Lean feasibility check

Seven problems found while rewriting the §9.15 programs in the dense register
(#41–#46) and while checking what a Lean reference implementation would surface
(#40). None is decided; each needs a ruling or a sweep.

**#40 — Float sum is neither associative nor invertible, so maintaining it by deltas breaks D30 (RESOLVED 2026-11-27 → D45.1: the exact sum, rounded once; found 2026-11-23)**
- §6.1 marks sum (ㄷ) associative and invertible ("✓ (subtract)"); §6.10 files
  sum as "fully incremental" (insert: add delta; delete: subtract delta).
- §5.1 defines `Float` as an IEEE 754 double and gives it `Add`; §7.11 and §9.15
  use `amount: Float`.
- In doubles, `(1e16 + 1) − 1e16 = 0`. Insert 1e16, insert 1, delete 1e16: the
  maintained sum is 0, a recompute over the remaining `[1]` gives 1.
- D30 (value semantics per epoch: `value(S) = eval(body(S), ground-state)`, and
  incrementality must be unobservable) is violated the moment the §10 engine uses
  the §6.10 strategy on a Float column. The §6.2 reduce/scan law has the same
  exposure if reduce is ever tree-shaped (parallel) while scan folds left.
- The spec never mentions rounding, summation order or compensated summation.
- Options to weigh: (a) §6.1/§6.10 properties are per type, and Float sum is
  "must recompute" (or decomposable with a fixed order); (b) fix a canonical
  summation order and make the incremental engine reproduce it; (c) a decimal or
  exact-rational numeric type for money columns, Float kept for measurements.
- Why examples miss it: small exact inputs (1.0 + 2.0 + 3.0) round-trip
  exactly. A property test with random floats finds it at once; a Lean proof
  cannot start, because Lean's `Float` operations are opaque.
- **Pinned 2026-11-27, alongside D43** (fold order ruled left for every
  operand whose result depends on grouping). D43 leaves one question here:
  what the sum family (닫, 랃, 당; `+다` if a primitive `+` reads as 닫) means
  on Float. The two live answers:
  - *Plain Float sum, folded left.* Familiar last digits, no extra cost.
    Appends stay exact (one step, bit-identical to recompute). Deletes and
    mid-sequence edits recompute; no parallel or sharded Float sums, since
    any regrouping changes the result.
  - *The exact sum, rounded once* (Python's `math.fsum`; Kulisch's long
    accumulator). Every double is an integer multiple of 2^-1074, so the sum
    is kept as a ~2,100-bit integer: integer addition is associative,
    commutative and invertible, so inserts, deletes, shard merges and any
    regrouping give the same integer, and one rounding at the end gives the
    result. Checked in Python 2026-11-27: `[0.1, 0.2, 0.3]` → 0.6 (left fold
    0.6000000000000001); this item's insert 1e16 / insert 1 / delete 1e16 → 1.0
    (Float deltas 0.0). Cost: a few hundred bytes per running sum instead of 8,
    and a constant-factor slowdown; infinities and NaN tracked as counts.
  - Bearing on MSA (§11): only the exact answer leaves an engine free to pick
    a traversal for Float sums without changing results.
  - Evidence added 2026-11-27 (D44): §6.6's `닫 (A ++ B) = (닫 A) + (닫 B)`
    fails for Float in about 23% of 20,000 random pairs of short lists under
    BOTH answers — plain sums group the additions differently on each side
    (A = [0.1], B = [0.2, 0.3]: 0.6000000000000001 vs 0.6); exact sums round
    once on the left and three times on the right. With exact sums the law
    holds one level down, for the running exact sums before rounding — an
    engine law in D44's terms.
  - Option (c) above, an exact decimal type for money columns, works with
    either answer.

**#41 — §9 examples sum twice, stale since D18 (OPEN, found 2026-11-23)**
- 댇 (daet) is already "sum per key" (D17: per-group aggregation lives on the
  ㅐ/ㅔ vowels). D18 (particles bind slots, never change the operation) leaves the
  following `amount를 닫하고` as a second sum.
- Occurrences: §9.2 (the pipeline and its step list, items 4–5), §9.4
  (`…region로 댇하고 amount를 닫한다`), §9.7 (both examples), §9.15.1 and the
  example after it, §9.15.3.
- Corrected form: `orders의 amount를 month로 댇한다` (the amount is the data
  slot of the keyed sum). Mechanical sweep, no design question, except that
  §9.15.3's `랃 daily_revenue` then needs a column (`daily_revenue의 total`),
  which depends on #43.

**#42 — 님 (nim) / 닝 (ning) mean different things in §3.3 and §9.11 (OPEN, found 2026-11-23)**
- §3.3's select table: 님 = "keep exactly N elements — sample"; 닝 = "within
  arg σ of mean — outlier removal".
- §9.11: 님 = take (prefix), 닝 = drop/skip (`닝 100 하고` — skip first 100);
  §9.15.2 and the §9 summary table use 님 as take.
- D39 (a syllable's meaning is the composition of its initial, vowel and final,
  nothing else) favors §3.3 for 닝: ㄴ+ㅣ+ㅇ is select + elem + balanced; "drop"
  has no derivation from ㅇ. Whether 님 (select + elem + cardinality) is take or
  sample is the open question, and take/drop need their own seats.

**#43 — Keyed aggregation output has no column names; §9.15.2 sorts by a column nothing creates (RESOLVED 2026-11-27 → D56.2: the output is a table {key, value}; found 2026-11-23; instance of §9.17.3)**
- `line_items를 product의 name로 댐하고 order_count로 삭하고` — no step creates
  `order_count`. §9.15.1 sorts by `total`, also never created.
- §9.17.3 already asks for the output schema of each group+quality combination
  (`{month, sum}` vs `{month, amount_sum}`). This item adds the evidence: two of
  the three worked examples depend on the answer.

**#44 — Keyed aggregation output row order is unstated (RESOLVED 2026-11-27 → D56.1: first-appearance order, D35; found 2026-11-23)**
- What order do 댇/댐's output rows come in: first appearance of the key, sorted
  key, or unspecified? An implementation must pick one, and §9.15.3's running
  total (`랃` over the daily sums) is only meaningful if the rows are in date
  order.
- Tied to the 2026-07-30 small pin "bag vs list: is row order semantic?" (#37
  notes) and to D24 (enum names are ordinal decoders; empty buckets are kept),
  which suggests ordinal order for enum keys but says nothing for other keys.

**#45 — No select syllable tests equality; sort-by-key cell unminted (OPEN, found 2026-11-23; recorded as spec §19.1 item 2)**
- `WHERE col = v` has no syllable (select ㄴ has no equality final); the matrix's
  select+ㅐ "filter by key membership" cell is ✓ but unminted. Order+ㅐ "sort by
  key" is ✓ but unminted; verifier-checked candidates 샌 (saen) / 색 (saek).
- Tracker pointer only; the design lives in §19.1.

**#46 — Bool is "0/1 in numeric context" but has no Add (RESOLVED 2026-11-27 → D45.6: Bool is not numeric; found 2026-11-23)**
- §5.1's base-type table: `Bool` — "true / false (also 0/1 in numeric
  context)", classes Eq, Ord, Not. §5.3's Add row omits Bool, and 닫 (dat, sum)
  requires Add.
- So `닫 (x > 3)` (BQN's `+´` count-trues idiom) is both legal and a type error.
- A pun-free route already exists: `담 (닉 3 x)` — count (담, dam) the elements
  kept by "keep above 3" (닉, nik). Deciding against the pun means deleting the
  §5.1 parenthetical; deciding for it means Bool joins Add.

---

## Found 2026-11-23 — writing the slice-1 example table (reduce and scan)

Seven contradictions found while writing `lean/examples/reduce-scan.md`, the
example table the Lean reference interpreter runs. The table's open questions
(U1–U13) hold the gaps where the spec says nothing; these are the places where
it says two things.

**#47 — Reduce's rank rule vs the ㅡ vowel (RESOLVED 2026-11-27 by precedence, recorded in D45: §5.2 gains a ㅡ exception; found 2026-11-23)**
- §5.2: "the rank relationship is fixed by the family: reduce (ㄷ) n → n-1".
- §3.2: reduce + ㅡ is "total over all elements", so `듣 [[1, 2, 3], [4, 5, 6]]`
  = 21 goes from rank 2 to rank 0.
- The interpreter follows §3.2 (example M3). Fix: §5.2's table gets a ㅡ
  exception, or ㅡ means "flatten then reduce" and the table says n → 0 for it.

**#48 — `{x × x + 1}` is glossed "square plus one" but evaluates to x × (x + 1) (RESOLVED 2026-11-27 by precedence, recorded in D45: the glosses are fixed; found 2026-11-23)**
- §7.8 ("`{x × x + 1}` — monadic: square plus one") and §3.4
  (`{x × x + 1}기 data`) read it in school order.
- §14.2: right-to-left, no precedence; `A × B + C = A × (B + C)`. So the body
  is x × (x + 1). Example P1 (`2 × 2 + 1` = 6).
- Fix: the glosses change to `{(x × x) + 1}`, or the gloss changes to
  "x times x-plus-one".

**#49 — The type of a mean: §5.5 vs §6.12 (RESOLVED 2026-11-27 → D45.5: Int ÷ Int is a Float; found 2026-11-23)**
- §5.5: 당 "returns the input type: Float for Float, Date for Date", and
  `t : Num` admits Int, so `당 [1, 2]` would be an Int.
- §6.12: 당 = 닫 ÷ 담. If Int ÷ Int is a Float (APL, BQN), the mean of Ints is a
  Float, contradicting §5.5; if it is an Int, `당 [1, 2]` = 1.
- The interpreter refuses Int ÷ Int and Int means until ruled.

**#50 — Counting absent elements: §5.4 vs §17.5 (RESOLVED 2026-11-27 → D45.4: count propagates absence; found 2026-11-23)**
- §5.4: ㅁ (cardinality) is "structural, not element-dependent".
- §17.5: aggregation propagates absence, "the same rule extended uniformly to
  folds". So `담 [1, `none, 3]` is 3 by §5.4 and `none by §17.5.
- Counting every element keeps `당 = 닫 ÷ 담` propagating (닫 already does).

**#51 — ㅅ and ㅈ do not compose on the aggregation families (RESOLVED 2026-11-27 → D45.7: 닺 and 랏 retired; found 2026-11-23)**
- 닺 (reduce + ㅈ) is "arg-reduce (return index of result)", "index of row
  extremum": ㅈ says "return the index" but nothing says max or min, and the
  index base and tie rule are unstated.
- 랏 (scan + ㅅ) is "flip scan direction (accumulate from end)" with no
  aggregation named; reduce + ㅅ is "—" ("use ㅓ vowel for other direction").
- Both are D39 strain points: a second quality (direction, or "give me the
  index") competes with the aggregation for the one final slot. In the
  interpreter, these are the only reduce/scan finals that are not shared by
  both families. Candidate: retire both (arg-max = first index of a descending
  grade; reverse scan = reverse, scan, reverse).

**#52 — Implicit scalar extension vs explicit broadcasting (RESOLVED 2026-11-27 → D45.9: scalars extend, nothing else; found 2026-11-23)**
- §14.2's examples extend a scalar implicitly: `F기 x + 1`.
- §3.1: "NumPy does this implicitly; Garo makes it explicit via lift", and
  §3.2 gives lift + ㅣ the meaning "scalar broadcast".
- Either scalar extension is implicit and the lift + ㅣ cell is redundant, or
  `x + 1` needs a lift. The interpreter extends scalars (example P4) and
  refuses other shape mismatches (example P5).

**#53 — `=` has three roles (RESOLVED 2026-11-27 in D45: by layer, `=` is equality in an expression; found 2026-11-23)**
- Binding: §3.3 `SumMerge = (+ @ 깊 0)백`, §4.5 `Avg = (닫 ÷ 담)`.
- Enum declaration: §5.1 ``enum Status = `pending | …``.
- Equality: §9.6 `` {x.status = `shipped}니 orders ``.
- Under §14.2's right-to-left rule, `Avg = (닫 ÷ 담)` would also parse as
  "Avg equals the train". Not in slice 1; found while choosing which symbols to
  lex.

---

## Found 2026-11-26 — checking the laws that fold order touches

**#54 — §6.3's map-reduce fusion law is mis-stated (RESOLVED 2026-11-27 → D44: option A; laws typed, levelled, checked)**
- §6.3 and §6.12 state `닫 (F기 data) = F다 data` — "sum of mapped = reduce
  by f".
- The right side reduces with F as the combining operation, so it is not the
  sum of the mapped values. With F = ×~ (monadic: square; dyadic: flipped ×),
  the left side is 1 + 4 + 9 = 14, while `(×~)다 [1, 2, 3]` applies ×~
  dyadically, folding flipped multiplication: 6.
- The fused form is a seeded fold — start at 0, step with acc + F(y) — whose
  step takes an accumulator and an element of different roles. A bare `F다`
  cannot express it (its operand combines two elements). Under D43 the seeded
  fold is a left fold, so the fix is a seeded-fold spelling, or restating the
  law as an engine rewrite rather than a source identity.
- **Widened 2026-11-27: all three map-reduce equations in §6.3 are wrong.**
  - The max line, `닥 (F기 data) = {max(F x, y)}다 data` for monotone F,
    applies F to the accumulator, not to each element. With F = ×2 on
    [1, 2, 3]: left side 6; right side 4 folded either way. The true identity
    for non-decreasing F is `닥 (F기 data) = F (닥 data)` (non-empty data), a
    real rewrite: F runs once instead of n times.
  - The general form, `reduce_g (map_f data) = reduce_{g ∘ f} data`, does not
    type-check: g ∘ f is not a binary operation. The true form is the seeded
    fold above, seeded with g's identity.
  - §6.12's "Map-reduce fusion" row repeats the sum line.
- Options (no ruling yet):
  - (A) Split what §6.3 mixes. Single-pass evaluation of a reduce over a map
    is engine behavior (not materializing the mapped array). It is always
    legal under D30, because the fused pass performs the same operations in
    the same order, so even Float results are identical, and it needs no
    source identity. Keep only true source identities: the corrected max
    law. Delete the sum line and the g ∘ f form; §6.12's row becomes the
    engine statement.
  - (B) Add a seeded fold so the general law can be written. A new primitive;
    by D42's stratification (sequential operations get words, not glyphs)
    a Latin word. Overlaps D42's deferred scan/local ergonomics thread.
  - (C) Prepend the seed: `{x + F y}다 (0 ++ data)` is correct under D43's
    left fold, but only when F returns the element type, and it reads as a
    trick, not a law.

---

## Ruled 2026-11-27 — fold order (U1 → D43)

**U1 RULED → D43: left fold for both reduce and scan.** Scope: every operand
whose result depends on grouping (non-associative primitives, blocks, Float
product). The Float sum family is excluded and pinned as #40 (see its
2026-11-27 bullet). Sweep owed: §3.4 analogy note, §6.2 hedge removed. The
slice-1 example table and interpreter still treat U1 as open until updated
(rows B8, B9, B13, B16 → SPEC; F2, S12 → cite #40).

**#54 RESOLVED → D44 (2026-11-27).** Option A: single-pass evaluation of a
reduce over a map is an engine law ("may"); the sum equation and the g ∘ f
form are deleted; the max law is corrected to `닥 (F기 data) = F (닥 data)`.
D44 also rules that every §6 law states its types and level (surface or
engine) and enters the spec only after passing `garo laws` for those types.

---

## Proposed by precedence 2026-11-27 — awaiting founder accept/reject

Each item below is settled by the order in "HOW CONTRADICTIONS ARE RESOLVED";
none is a new design choice. Status stays PROPOSED until accepted line by line.

1. **#47 (reduce rank vs ㅡ).** D39 and §3.2 (ㅡ = every axis) outrank §5.2's
   summary table: §5.2 gains a ㅡ exception, rank n → 0. PROPOSED.
2. **#48 (`{x × x + 1}` gloss).** D6's right-to-left rule outranks a gloss:
   the glosses become `{(x × x) + 1}` where "square plus one" is meant.
   PROPOSED.
3. **#41 (§9 sums twice).** D17/D18 outrank the examples: mechanical sweep;
   §9.15.3 waits on #43. PROPOSED.
4. **#44 (keyed output row order).** Already answered: D35 pin 1 and the
   spec's sentence "group-by yields keys in first-appearance order". Buckets
   keyed by an enum (D24: the key set comes from the type) follow the enum's
   order — inferred, confirm. PROPOSED.
5. **#51 / U7, U8 (닺, 랏).** D39 + "empty until earned": retire both; arg-max
   is the first index of a descending grade, a reverse scan is reverse, scan,
   reverse. PROPOSED.
6. **U6 / #50 (count over absent elements).** D40 §2: aggregation over Option
   propagates, "one absence rule everywhere", with SQL's COUNT(*) vs
   COUNT(col) split named as the mess rejected. So `담 [1, `none, 3]` is
   `none; counting the present elements is `담 (닢 x)`. This REVERSES the
   slice-1 table's proposal (count every element), which contradicts D40.
   PROPOSED.
7. **#42, half (님/닝).** D39: 닝 composes to select + elem + balanced, so it
   stays "within σ of the mean". 님 (select + elem + cardinality) is "take the
   first N": a random sample is not a function of the ground state, which D30
   forbids (see #55). Drop still needs a seat — that part stays a genuine
   choice. PROPOSED.
8. **#52 (scalar extension).** By intent, not a ratified sentence: §3.1's
   "explicit via lift" targets NumPy-style broadcasting between arrays of
   different shapes, and every spec example extends scalars implicitly. So
   scalars extend implicitly and the lift + ㅣ cell ("scalar broadcast") is
   empty until earned. Confirm separately, since it rests on reading intent.
   PROPOSED.

**Also corrected by precedence (not settled):** U2 + U12 (aggregating an empty
array). The slice-1 table proposes a `domain error; that collides with D24
(empty buckets are retained and "aggregations see their zeros") and D41 (a
script halts on its first error) — every per-status max with an empty status
would halt — and with D38 §1 (expected failures are absence). The live answer
is absent (Option), which leaves one follow-on: the mean of an empty array,
0 ÷ 0 under 당 = 닫 ÷ 담. Genuine choice, narrowed.

## Found 2026-11-27 — randomness

**#55 — Random primitives break D30's recompute oracle (RESOLVED 2026-11-27 → D51.3: randomness enters through ground tables; found 2026-11-27)**
- D30: `value(S) = eval(body(S), ground-state)` — an epoch's value is a
  function of the ground state, and recompute is the conformance oracle.
- §3.3 mints 텅 (generate + ㅇ: "random normal / uniform", `텅 (3,4)`), and
  §3.3's 님 gloss ("keep exactly N elements — sample") reads as random
  sampling. Neither is a function of its inputs, so a recompute need not equal
  the maintained value, and `patched ≡ recomputed` cannot be tested.
- The spec never addresses randomness. Candidates: randomness takes an
  explicit seed (a value, so a function of inputs again); random draws are
  ground inputs (an occurrence, D29's Event side); or no random primitives in
  the constellation, only in scripts.

## Resolved 2026-11-27 — slice-1 rulings (D45)

The founder delegated the open slice-1 questions, #40 included, to decisions
made under the Garo Design Principles. D45 in spec.decisions.md records
each with its reasons. Resolved here: #40 (D45.1), #46 (D45.6), #47 and #48 (by
precedence), #49 (D45.5), #50 (D45.4), #51 (D45.7), #52 (D45.9), #53 (by
layer). The "Proposed by precedence" items 1, 2, 5, 6 and 8 are accepted
through D45; items 3 (#41), 4 (#44) and 7 (#42, half) are taken up with the
families they concern (the §9 sweep, keyed aggregation, select).

## Found 2026-11-27 — extracting the design principles

Three spec passages contradict the rest of the spec, found while extracting
the slate-and-sprite doc "Garo Design Principles".

**#56 — §9.11 glosses 산 as "mountain (going up)" (RESOLVED 2026-11-27 in the D45–D59 spec sweep: gloss by parts; found 2026-11-27)**
- D39 and §3.5 rule 0 forbid meanings from word puns, and §3.3 warns against
  this very reading ("'ascending' travels upward as a word, but 산's
  operation leads with the least, so it is ㄴ"). Fix: gloss 산 by its parts
  (order + ㅏ + ㄴ: ascending, least first).

**#57 — §9.11 glosses 삭's final as "ㄱ final = reverse / flip" (RESOLVED 2026-11-27 in the D45–D59 spec sweep: toward greater: greatest first; found 2026-11-27)**
- ㄱ means "toward greater" (§3.3); flip is ㅅ. 삭 is descending (greatest
  first) because of ㄱ, not a reversal. Fix the gloss.

**#58 — §9.3 gives 이/가 the array role "result being produced" (RESOLVED 2026-11-27 in the D45–D59 spec sweep: subject inside relative clauses, §7.4; found 2026-11-27)**
- §7.4 says "이/가 does not mark 'the result being produced' (no such construct
  exists)". The §9.3 table row is stale; by the precedence order, prose
  outranks a table.

## Found 2026-11-27 — slice 3: values, branching and tables in the interpreter

**#59 — Text is `Array[1] Char` in §5.1, but arrays are rectangular (OPEN; found 2026-11-27)**
- §5.1 called Text a character array so that every array operation would work
  on it. D45.10 keeps arrays rectangular, so a column of texts of different
  lengths could not be one array, and §5.1's own examples ("user@example.com"
  in a column) need exactly that. D71 makes a text one element, with
  equality, order and concatenation. Open: how a text is taken apart (a
  conversion to an `Array[1] Char` per text, a text-family of syllables, or
  pattern predicates), and whether `Reverse` in §5.1's class table survives.

**#60 — `F개` was two operations (RESOLVED by D73, ratified by the founder 2026-11-27; found 2026-11-27)**
- §4.8, §6.11, §7.11's update desugaring and D24's Pick read `F개 key data` as
  dispatch, each group's result scattered back into its rows. D56.2 and the
  §9.8 SQL table read it as a custom aggregate, one value per group. Both
  could not hold: a function per group either returns the group's rows or one
  value. D73 takes dispatch, which four sections and the only branching
  construct rely on; the custom per-group aggregate is `F게` on value groups,
  which D56.2 already gives.

**#61 — `납` in D62.4, D63.4, §2.2, §2.2.1 and §5.7 (RESOLVED 2026-11-27 in the D67–D75 sweep: it is 낲; found 2026-11-27)**
- The absence final is ㅍ (D42), so "keep the complete rows" is 낲; 납 has the
  final ㅂ, which is no quality final, and decodes as illegal.

**#62 — §5.7's schema rule was not sound for gathers, reductions and windows (RESOLVED by D74; found 2026-11-27)**
- The interpreter's schema checker ran every minted cell on a table with no
  rows and found columns the rule called present holding absent cells: a
  gather by position past the rows (D50.3), max, min and mean of no rows
  (D45.3), and a window's first rows (D52.2). D74 types them `Absent t`.

## Found 2026-11-27 — writing the types into the spec (D76)

**#63 — A table's row is a record to F but an array to a final (OPEN; found 2026-11-27)**
- `F가 t` gives F each row as a record (D63.1), while `닫 t` and every other
  final on ㅏ need the rows as arrays of one shared column type. So a table with
  an Int and a Sym column can be mapped row by row with F, but not summed row
  by row. Open: whether the row's two readings should be one, and if so, which.

**#64 — An enum and a Sym in one array widen to Sym (OPEN; found 2026-11-27)**
- D67 makes an enum a subtype of Sym, so `[Tier 0, `x]` is a Sym array. The
  widening drops the enum's order and its declared values silently, and the
  two have no order between them. Open: whether the mix should be a type error,
  as two different enums are.

**#65 — Option's keys and an enum's (OPEN; found 2026-11-27)**
- D68 reads a keyed-arm literal whose only keys are `` `some`` and `` `none`` as
  Option, so `` `some`` matches any present value. An enum that declares a
  value named `some` or `none` collides with that reading. Open: whether
  Option's keys are reserved, or the reading needs the key's type.

**#66 — Interpolating dates and durations (OPEN; found 2026-11-27)**
- 방 and 벙 interpolate numbers only, as Floats (D76.3). A date could be
  resampled as a weighted mean, rounded down to a day as D72's mean of dates
  is. Widening later breaks no program.

**#67 — A typed empty array's element type is invisible to the evaluator (RESOLVED by D108, 2026-11-29; found 2026-11-27)**
- The literal `[]` has no element type, so the interpreter checks element
  types only once an element is present (D76.2). `` 긱 `a (만 0 [1]) `` evaluates
  to `[]`, though the static rule refuses it; the type sweep counts 313 such
  programs. A value that carried "no type yet" would let evaluation check typed
  empty arrays too.

**#68 — Function operands are not typed (OPEN; found 2026-11-27)**
- The rule leaves a result open where F's result type decides (1,334 of the
  type sweep's programs). Typing a block needs inference over its body (§5.11
  point 1); until then, the production profile cannot check those cells.

**#69 — The sink gate (PROPOSED, not adopted; found 2026-11-27)**
- A proposal from the 2026-11-27 discussion of REPL flexibility against
  production correctness: at the boundary where pure computation meets an
  effect (a sink, the imperative shell), an `!err` type must be handled or
  accepted explicitly. §17's handler model and §17.9's profiles would host it.


## Found 2026-11-28 — proving the laws by element type (D77)

**#70 — Float max and min depend on the order of two tied zeros (RESOLVED by D89, 2026-11-29; found 2026-11-28)**
- `닥 [-0.0, 0.0]` is -0.0 and `닥 [0.0, -0.0]` is 0.0; `단 [-0.0, 0.0]` is 0.0
  and `단 [0.0, -0.0]` is -0.0. The two zeros tie under `<`. Max steps with
  `if x < y then y else x`, so it keeps the first of them; min steps with
  `if x < y then x else y`, so it keeps the last. They compare equal, so §6.1's
  commutativity of ㄱ and ㄴ holds for Floats only up to `=`: the sign a result
  prints depends on the lane's order. D60.1 already gave
  sums no signed zero.
- Options:
  - (a) in max and min only, order -0.0 below 0.0, as IEEE 754-2019's
    maximum and minimum do. Max and min become commutative bit for bit.
  - (b) keep today's behavior, and state §6.1's commutativity for Floats up
    to `=`.
  - (c) give max and min no signed zero, as D60.1 does for sums: a -0.0
    result becomes 0.0.
- Resolved by D89 (founder, 2026-11-29): option (a). Max and min order -0.0
  below 0.0; `<` and `=` still tie the zeros.

**#71 — Map-map fusion fails when F returns an array (RESOLVED by D78, 2026-11-28; found 2026-11-28)**
- §6.3 states `G기 (F기 data) = (F.G)기 data` with no condition. When F
  returns an array, `F기` stacks F's results into a higher-rank array, and
  the outer `G기` hands G one element of it at a time:
  `{닫 x}기 ({[x, x]}기 [1, 2])` is a type error (a scalar has no axis), while
  `({[x, x]}.{닫 x})기 [1, 2]` is `[2, 4]`. `garo laws` checks the law only
  with F and G that give one number per element, so it never sees this.
- The form that held in every case tried is `G기 (F기 d) = {G기 (F x)}기 d`,
  which is `(F.G)기 d` when F returns one scalar per element (or G is
  elementwise). Open: amend §6.3 to that form, or state the condition.
- Resolved: §6.3 now states the general form first and `(F.G)기` as its scalar
  case, both proved (D78). The two forms differ even when both succeed:
  `({[x, x × 2]}.{[x, x]})기 [1, 2]` is `[[[1, 2], [1, 2]], [[2, 4], [2, 4]]]`,
  while the general form gives `[[[1, 1], [2, 2]], [[2, 2], [4, 4]]]`.

## Found 2026-11-28 — proving the join laws (D79)

**#72 — Int–Float key equality is not transitive, so inner join is not associative (RESOLVED by D90, 2026-11-29; found 2026-11-28)**
- `=` between an Int and a Float rounds the Int to a Float first, so
  `9007199254740993 = 9007199254740992.0` is true, while
  `9007199254740993 = 9007199254740992` is false. A join matches keys with
  that `=`. With A keyed `9007199254740992.0`, B `9007199254740993` and C
  `9007199254740992`, `(A 잼 B) 잼 C` keeps one row (A's Float key meets B's
  Int, and the joined key, A's, meets C's), while `A 잼 (B 잼 C)` keeps none
  (B's and C's Ints differ).
- Options:
  - (a) compare an Int and a Float exactly: equal only when the Float is a
    whole number equal to the Int. Equality becomes transitive, and so does
    the join.
  - (b) refuse a join whose key columns are Int on one side and Float on
    the other, as a type error.
  - (c) keep today's behavior, and state §6.8's laws for keys of one type.
- The same `=` serves grouping and lookups (`keysEqual`), so (a) or (b)
  reaches past joins.
- Resolved by D90 (founder, 2026-11-29): option (a). An Int and a Float
  compare by exact value in `=`, the order, `⌈` and `⌊`.

## Found 2026-11-28 — proving the dispatch laws (D85)

**#73 — Dispatch reports the first failing group's error, not the first failing row's (RESOLVED by D88, 2026-11-29; found 2026-11-28)**
- §17.7 pins THE error as the first failing point in row order, and §6.11
  says a packed dispatch must report the row-order-first error. The
  interpreter runs the groups in partition order and stops at the first that
  fails. Partition order is an enum key's declaration order, and otherwise
  the order of each key's first row. So with keys `` [`east, `west, `east] ``,
  data `[1, 2, 3]`, east's arm `{1 ÷ (x - 3)}` and west's `{x + `a}`, it
  reports east's division by zero (row 2), where row order would report
  west's type error (row 1). With `` enum Size = `s | `m | `l ``, keys
  `Size기 [2, 0]` and data `[1, 2]`, `` `s ``'s arm `{1 ÷ (x - 2)}` runs
  before `` `l ``'s `{x + `a}`, so it reports the division by zero (row 1),
  not the type error (row 0). Examples R13 and R15 in `group.md` pin today's
  answers, and `dispatch_first_failing_group` proves the rule. Dispatch over a
  table's rows follows the same rule (D86, `table_first_failing_group`,
  example G15 in `tables.md`).
- Options:
  - (a) report the first failing row, as the spec says. A failing group's
    error has to be tied to a row, by running its arm on the group's rows
    one at a time on the error path. That is exact for arms that work row by
    row, and a choice for arms that read the whole group. It also costs D81's
    fusion "for every G": the two forms then tie a failing G to rows through
    different arrays, unless F works row by row.
  - (b) amend §6.11 and §17.7: a dispatch's error is the first failing
    group's, in partition order (declaration order for an enum key, and
    otherwise each key's first row). That is today's behavior,
    and it keeps D81 for every G. An engine still has one pinned answer.
- Resolved by D88 (founder, 2026-11-29): option (b), generalized. A form
  that runs a function per unit reports its first failing unit, in the order
  it walks its units; a dispatch's units are its groups.

## Found 2026-11-28 — proving the Option literal is a fill (D87)

**#74 — A keyed-arm literal's result type follows the arms that ran (RESOLVED by D91, 2026-11-29; found 2026-11-28)**
- §4.8 says `{ `some v ⇒ v, `none ⇒ 0 }` is what `깊 0` means. Mapped over
  an array, the literal's result type is the meet of the results' types, so
  an arm that never runs adds nothing (D68.5). 깊's type is the one the array
  and the fill share, whatever is present (D64). So they differ whenever
  that shared type is not the type of the results the literal gave. For
  example:
  - an Int array with no absent cell and a Float fill:
    `{ `some v ⇒ v, `none ⇒ 2.5 }기 [1, 2]` is `[1, 2]`, and `깊 2.5 [1, 2]`
    is `[1.0, 2.0]` (K37, K38);
  - a Float array with no present cell and an Int fill: the literal gives
    `[0, 0]`, and 깊 gives `[0.0, 0.0]` (K39, K40);
  - an enum array with no absent cell and a Sym fill: the literal keeps the
    enum, and 깊 makes a Sym (enum meets Sym as Sym, §5.1).
- The values can differ too, not only the types. 깊 converts an Int past 2⁵³
  to a Float and rounds it: subtracting 9007199254740992 from each result
  gives `[1]` for the literal on `[9007199254740993]` and `[0.0]` for 깊
  (K42, K43). An enum and a Sym dispatch differently: a literal with one arm
  per Tier value takes the literal's `Tier 0` and refuses 깊's Sym, which
  needs an else arm (K44, K45).
- So the literal's result type depends on the data, which D64 forbids for an
  operation's output schema.
- Options:
  - (a) type a keyed-arm literal's result by all its arms, as a static pass
    would (D74.5, D76), and coerce each result to that type. The literal
    then always matches 깊, and its type never depends on the data.
  - (b) keep today's behavior, and amend §4.8: the literal is 깊 only when
    the fill's type and the data's meet at the type of the results the
    literal gives, as when the fill has the data's type or the data has both
    present and absent cells. Elsewhere they differ in type, and can differ
    in value.
- Resolved by D91 (founder, 2026-11-29): option (a), for the arms whose form
  gives their type (literals, and the bound value given back); other arms
  wait for a static pass (D74.5). Examples K37–K48 pin it.

## Found 2026-11-29 — proving the pivot round trips (D95)

**#75 — Pivot cannot undo unpivot, and no enum decoder reads names (OPEN, option (c) for now; found 2026-11-29)**
- §2.2.3 said unpivot's Sym names go back to the enum by "an Enum decode"
  (D24). An enum's decoder reads ordinals only, so `Q기 u.quarter` on unpivot's
  Syms is a type error. Pivot after unpivot is a type error as well, because
  the key column is a Sym (D64.2; example P20, `pivot_unpivot_sym`).
- Today's way back is a dispatch literal with one arm per value and an else
  arm (example P24). Its length grows with the enum, and the else arm has to
  say what an unknown name becomes.
- The same need comes up outside pivots. Enum data can be written only by
  position today: `quarter: Q기 [0, 1, 2]`, since ``Q기 [`q1]`` is a type
  error. (Garo has no file input, so names arrive as Syms only from a host
  program, or from a form such as unpivot.)
- Options:
  - (a) an enum's decoder also reads names: `Q `q1` is `Q 0`, and a Sym
    that names no value is a `domain` error. The decoder then takes an
    ordinal or a name, by the argument's type. This amends D24.3, and it
    makes §2.2.3's old sentence true.
  - (b) unpivot takes the key's type, so its key column comes back as the
    enum. That needs a fourth parameter, or a way to name a type in the
    three-name parameter.
  - (c) keep today's behavior, and document the dispatch literal as the way
    back.
- The agent leans to (a). It is the smallest change, it matches what §2.2.3
  first said, and it lets every program write enum data by name. It changes
  how enums read, so it is the founder's call.
- Costs of (c), for when this is revisited: the literal grows with the
  enum, and its required else arm decides what an unknown name becomes.
  Adding a value to the enum leaves every such literal stale: the new name
  falls into the else arm and becomes absent. A pivot then refuses it ("an
  absent key in a pivot"); anywhere else it flows on as an absent value,
  with no error.
- Founder, 2026-11-29: keep option (c) for now, and leave #75 open with (a)
  recorded as the agent's recommendation. §2.2.3 already describes (c).

## Found 2026-11-29 — writing down the three rules (D107)

**#76 — A typed empty array can lose its element type (RESOLVED by D108, option (a), 2026-11-29; found 2026-11-29)**
- `즘 (먼 0 [0.0]) [1]` gives the Int `[1]`, while `즘 [0.5] [1]` gives
  `[0.5, 1.0]`. The same happens with table columns:
  `즘 (Table {v: 먼 0 [0.0]}) (Table {v: [1]})` has an Int column `v`.
- Building an array from arrays does it too (found by the second review):
  `[(먼 0 [0.0]), (먼 0 [0.0])]` and `금 1 (먼 0 [0.0])` are Int arrays (their
  row sums are `[0, 0]` and `[0]`, where Float rows give 0.0).
  `즘 (먼 0 [0.0]) []` is Int as well. Two typed empty arrays of one type
  keep it when concatenated, and so do 깊 and a table's empty column. Two of
  different types take the right one's (found by the third review):
  `즘 (먼 0 [0.0]) (먼 0 [1])` is Int and `즘 (먼 0 [1]) (먼 0 [0.0])` is Float,
  where §6's third rule gives Float both ways.
- Cause: `concatType` (`Core/Data.lean`) unifies types only when both arrays
  have a present cell; otherwise it takes the type of the one that has one,
  or, when neither does, the right one's. `stack` (`Value.lean`, which array
  literals and 금 use) takes a type only from arrays with a present cell, and
  defaults to Int when none has one. That is how
  the untyped `[]` and `` [`none] `` take the type of what they meet (§2).
  But an empty array made from typed data, like `먼 0 [0.0]`, is typed Float,
  and the interpreter cannot tell it from `[]`.
- Why it matters: the result's type then depends on a length, against D64
  and D107's first rule. And the static type rule (`Types.lean`) gives the
  expression the type `[1] Float`, while the evaluator returns Int.
- Options:
  - (a) carry "has a type yet" in the value: only the literals `[]` and
    `` [`none] `` start without one, and every operation's result has a
    type. Then `즘` unifies a typed empty array's type, and
    `즘 (먼 0 [0.0]) [1]` is `[1.0]`. This touches the value model, and
    every place that chooses a type from present cells (`concatType`,
    `stack`) or skips a check on an array with none.
  - (b) keep today's behavior, and state the exception in the rules.
- The agent leans to (a): it makes the evaluator agree with the type rule.
  It changes results on empty inputs, so it is the founder's call. Until
  then §6 states the exception (b).

## Found 2026-11-29 — an empty map's stand-in (D109)

**#77 — What an empty map does when the function fails on its stand-in (OPEN, held for the founder; found 2026-11-29)**
- A map with a function operand over no units runs the function once on a
  stand-in of absent cells to learn its result's shape (D109). When that run
  fails, the shape is not known.
- Today the map fails, naming D109 and #77:
  `{x + [1, 2, 3]}가 (먼 0 [[1, 2]])` is a `domain` error, as it would be on
  any row of that width.
- Other systems fall back silently: J continues "as if the verb had returned
  the scalar 0", BQN assumes a scalar cell, pandas returns a copy of the
  input. In Garo those give a rank the type does not promise.
- Options:
  - (a) fail, as today.
  - (b) once function operands are typed (#68), give zero lengths with the
    rank and element type the function's type gives.
  - (c) fall back to scalar cells, as J and BQN do. This breaks the type's
    promise of a rank.
- The founder chose (a) for now and asked to come back to it (2026-11-29).
