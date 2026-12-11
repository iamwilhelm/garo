import Garo.Error

/-
The operator lattice (spec §3): a syllable is family (initial consonant) ×
flow (vowel) × quality (final consonant, optional).

NOTE: D39 says a syllable's meaning IS the composition of its three parts,
nothing else. So nothing in this interpreter maps a syllable to a function.
`decode` turns a syllable into coordinates, each family's `cell` rules on
the coordinates, and evaluation dispatches on coordinates only
(Families.apply). A syllable that needed special handling would have no
place to put it, so a violation of D39 would show up as a change to this
structure, not as a quiet special case.
-/
namespace Garo

inductive Family where
  | map | select | reduce | scan | shape | lift | order | ref | combine | group | generate
  /-- local (ㅎ); `local` is a Lean keyword. -/
  | local_
  deriving Repr, BEq, DecidableEq, Inhabited

inductive Vowel where
  -- `ranked` names the ㅢ slot, unassigned since D129: rank is the combinator F'k.
  | elem | whole | trailing | leading | outer | inner | keyed | grouped | ranked
  deriving Repr, BEq, DecidableEq, Inhabited

inductive Quality where
  | greater | lesser | additive | multiplicative | cardinality | flip | balanced | index | absence
  deriving Repr, BEq, DecidableEq, Inhabited

structure Coord where
  family : Family
  vowel : Vowel
  /-- `none` is the bare form (§3.4), which takes a function operand. -/
  quality : Option Quality
  deriving Repr, BEq, DecidableEq, Inhabited

def Family.all : List Family :=
  [.map, .select, .reduce, .scan, .shape, .lift, .order, .ref, .combine, .group, .generate, .local_]
def Vowel.all : List Vowel :=
  [.elem, .whole, .trailing, .leading, .outer, .inner, .keyed, .grouped, .ranked]
def Quality.all : List Quality :=
  [.greater, .lesser, .additive, .multiplicative, .cardinality, .flip, .balanced, .index, .absence]

def Family.name : Family → String
  | .map => "map" | .select => "select" | .reduce => "reduce" | .scan => "scan"
  | .shape => "shape" | .lift => "lift" | .order => "order" | .ref => "ref"
  | .combine => "combine" | .group => "group" | .generate => "generate" | .local_ => "local"

/-! ### Unicode decomposition (same arithmetic as tools/verify-syllable.py) -/

def hangulBase : Nat := 0xAC00
def hangulCount : Nat := 11172

def initialJamo : Array String :=
  #["ㄱ", "ㄲ", "ㄴ", "ㄷ", "ㄸ", "ㄹ", "ㅁ", "ㅂ", "ㅃ", "ㅅ", "ㅆ", "ㅇ", "ㅈ", "ㅉ", "ㅊ", "ㅋ", "ㅌ",
    "ㅍ", "ㅎ"]
def medialJamo : Array String :=
  #["ㅏ", "ㅐ", "ㅑ", "ㅒ", "ㅓ", "ㅔ", "ㅕ", "ㅖ", "ㅗ", "ㅘ", "ㅙ", "ㅚ", "ㅛ", "ㅜ", "ㅝ", "ㅞ", "ㅟ",
    "ㅠ", "ㅡ", "ㅢ", "ㅣ"]
def finalJamo : Array String :=
  #["", "ㄱ", "ㄲ", "ㄳ", "ㄴ", "ㄵ", "ㄶ", "ㄷ", "ㄹ", "ㄺ", "ㄻ", "ㄼ", "ㄽ", "ㄾ", "ㄿ", "ㅀ", "ㅁ",
    "ㅂ", "ㅄ", "ㅅ", "ㅆ", "ㅇ", "ㅈ", "ㅊ", "ㅋ", "ㅌ", "ㅍ", "ㅎ"]

def isHangulSyllable (c : Char) : Bool :=
  c.toNat ≥ hangulBase && c.toNat < hangulBase + hangulCount

/-- Indices of (initial, vowel, final) in the Unicode jamo orders. -/
def jamoIndices (c : Char) : Option (Nat × Nat × Nat) :=
  if isHangulSyllable c then
    let code := c.toNat - hangulBase
    some (code / 588, (code % 588) / 28, code % 28)
  else none

/-! ### The lattice registry (§3.1 families, §3.2 vowels, §3.3 finals) -/

def familyOfInitial : Nat → Option Family
  | 0 => some .map | 2 => some .select | 3 => some .reduce | 5 => some .scan
  | 6 => some .shape | 7 => some .lift | 9 => some .order | 11 => some .ref
  | 12 => some .combine | 14 => some .group | 16 => some .generate | 18 => some .local_
  | _ => none

def vowelOfMedial : Nat → Option Vowel
  | 0 => some .trailing | 1 => some .keyed | 4 => some .leading | 5 => some .grouped
  | 8 => some .outer | 13 => some .inner | 18 => some .whole | 19 => some .ranked
  | 20 => some .elem
  | _ => none

/-- `some none` is the empty final (bare form); `none` is a final with no lattice meaning. -/
def qualityOfFinal : Nat → Option (Option Quality)
  | 0 => some none
  | 1 => some (some .greater) | 4 => some (some .lesser) | 7 => some (some .additive)
  | 8 => some (some .multiplicative) | 16 => some (some .cardinality) | 19 => some (some .flip)
  | 21 => some (some .balanced) | 22 => some (some .index) | 26 => some (some .absence)
  | _ => none

def decode (c : Char) : Option Coord := do
  let (l, v, t) ← jamoIndices c
  let family ← familyOfInitial l
  let vowel ← vowelOfMedial v
  let quality ← qualityOfFinal t
  pure { family, vowel, quality }

def Family.initialIndex : Family → Nat
  | .map => 0 | .select => 2 | .reduce => 3 | .scan => 5 | .shape => 6 | .lift => 7
  | .order => 9 | .ref => 11 | .combine => 12 | .group => 14 | .generate => 16 | .local_ => 18

def Vowel.medialIndex : Vowel → Nat
  | .trailing => 0 | .keyed => 1 | .leading => 4 | .grouped => 5 | .outer => 8 | .inner => 13
  | .whole => 18 | .ranked => 19 | .elem => 20

def finalIndex : Option Quality → Nat
  | none => 0
  | some .greater => 1 | some .lesser => 4 | some .additive => 7 | some .multiplicative => 8
  | some .cardinality => 16 | some .flip => 19 | some .balanced => 21 | some .index => 22
  | some .absence => 26

def encode (c : Coord) : Char :=
  Char.ofNat (hangulBase
    + (c.family.initialIndex * 21 + c.vowel.medialIndex) * 28 + finalIndex c.quality)

/-! ### Cells

What a coordinate denotes. Each family file has one function from (vowel,
final) to `Cell`, its row of §3.2's legality matrix and its §3.3 table in code,
and `Families.cellOf` dispatches to it. Nothing else decides whether a syllable
exists, so the registry and the spec's tables can be compared line by line.
-/

/-- How a minted syllable takes its arguments (§3.3's arity patterns). -/
structure Form where
  /-- An open syllable (a bare form, or any lift form) takes a function operand
  glued on its left (D14): `+다`, `{x × y}다`, `+복`. -/
  operand : Bool := false
  /-- Value parameters, written after the syllable and before the data:
  `긱 0 data`, `학 3 data`. -/
  params : Nat := 0
  /-- Data arguments: 1, or 2 for a dyadic syllable (`+복 A B`). -/
  data : Nat := 1
  /-- Written between its two data arguments, `A 잼 B` (combine, §3.3). -/
  isInfix : Bool := false
  deriving Repr, Inhabited

/-- The common forms. -/
def Form.complete : Form := {}
def Form.withParam : Form := { params := 1 }
def Form.bare : Form := { operand := true }
def Form.bareDyadic : Form := { operand := true, data := 2 }

inductive Cell where
  | minted (form : Form)
  | refused (kind : ErrKind) (why : String)
  deriving Inhabited

end Garo
