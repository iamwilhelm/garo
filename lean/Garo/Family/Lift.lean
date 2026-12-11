import Garo.Core.Term

/-
Lift (ㅂ): align two arrays' shapes by a stated policy, then apply the
function operand to the aligned pairs (§3.1, D13). `+박 m v` adds a vector to
each row of a matrix.

NOTE: alignment is two independent questions, and each has its own slot
(D53.1):
- Which axes correspond when the ranks differ? The vowel: ㅏ aligns from the
  right (NumPy's rule), ㅓ from the left (APL's). The axes the lower-rank side
  lacks are broadcast: its values repeat across them.
- What if two corresponding axes have different lengths? The final: ㄱ extend
  (pad the shorter with absent cells), ㄴ clip (trim the longer), ㄷ tile (the
  shorter repeats; it must divide the longer), ㅁ strict (an error), ㅇ
  interpolate (resample the shorter linearly).
A real axis of length 1 is not broadcast (D53.2): stretching it silently is
NumPy's bug class; tile stretches it visibly.

Every policy but interpolation is a gather (Core.align): extend reads past
the end, clip a prefix, tile the positions round again, and a broadcast
reads one value n times. Then the operand runs on corresponding elements,
map's 구. The keyed merges 백 / 밴 / 뱀 pair the values with equal keys in
two tables {key, value} (D22).
-/
namespace Garo.Lift

def cell (v : Vowel) (q : Option Quality) : Cell :=
  match v with
  | .trailing | .leading =>
    match q with
    | none => .refused .unminted "D53.5: with the final empty there is no alignment policy, and a policy given as a function would be a second function operand (D14)"
    | some .greater | some .lesser | some .additive | some .cardinality | some .balanced =>
      .minted { operand := true, data := 2 }
    | some _ => .refused .unminted "§3.3: lift has no syllable for this final"
  | .outer => .refused .unminted "D53.4: an outer combination (every pair) needs no alignment: it is map's 고 (`+고 A B`); lift's policies are spelled on ㅏ and ㅓ"
  | .elem => .refused .unminted "D45.9: scalars already extend implicitly, so lift + ㅣ is empty until earned"
  | .whole | .inner | .grouped => .refused .unminted "§3.2 marks this lift cell \"~\": empty until earned"
  | .keyed =>
    match q with
    | some .greater | some .lesser | some .cardinality => .minted { operand := true, data := 2 }
    | _ => .refused .unminted "D22, D56: the keyed merges are 백 (union), 밴 (shared keys) and 뱀 (strict)"
  | .ranked => .refused .deferred "D129: ㅢ is unassigned; rank is the combinator F'k (§5.2.2), and what ㅢ means is open"

open Core Term

def policyOf : Quality → Policy
  | .greater => .extend
  | .lesser => .clip
  | .additive => .tile
  | .cardinality => .strict
  | _ => .interpolate

/-- 백 the union of keys, 밴 the shared keys, 뱀 strictly equal key sets. -/
def mergeOf : Quality → Merge
  | .lesser => .shared
  | .cardinality => .strict
  | _ => .union

def desugar (v : Vowel) (q : Option Quality) : Term :=
  match v, q with
  | .keyed, some q => .pairs (.byKey (mergeOf q)) (.call2 .unit .other) (.data 0) (.data 1)
  | _, some q => .pairs (.aligned v (policyOf q)) (.call2 .unit .other) (.data 0) (.data 1)
  | _, none => .refuse .unminted "no alignment policy for this final"

end Garo.Lift
