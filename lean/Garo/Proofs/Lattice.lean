import Garo.Lattice

/-
The syllable lattice's decoder (§3, `Garo/Lattice.lean`): every coordinate,
a family, a vowel and a quality final or none (the bare form), encodes to a
Hangul syllable that decodes back to it. `garo laws` checks the 1080
coordinates by running them; this proves the same by evaluating each one in
the kernel.

NOTE: the proof is a case split into the 1080 coordinates, each closed by
`decide`. It uses no axioms. `garo decode-all` still compares the decoder
with `tools/verify-syllable.py` on all 11172 syllables, which this does not
cover: it proves the round trip from coordinates, not that every other
syllable decodes to nothing.
-/
namespace Garo.Proofs.Lattice

open Garo

/-- `decode (encode c) = c` for every coordinate of the lattice. -/
theorem decode_encode (c : Coord) : decode (encode c) = some c := by
  obtain ⟨f, v, q⟩ := c
  cases f <;> cases v <;> (cases q with
    | none => decide
    | some q => cases q <;> decide)

end Garo.Proofs.Lattice
