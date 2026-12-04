import Garo.Lattice

/-
The input line: its characters, the cursor, and the edits a key makes.

NOTE: a syllable can be built one jamo at a time, by clicking the grapheme bar
or by typing a lone jamo. Both go through `insertJamo`: an initial is inserted
on its own (ㄷ), a vowel after a lone initial joins it (다), and a final after
a syllable with no final completes it (닫). Backspace takes a syllable apart
in the same steps, last jamo first, so changing a syllable's final is one
backspace and one click. A syllable typed whole through an input method is
inserted as it comes.
-/
namespace Cli

open Garo

structure Line where
  chars : List Char := []
  /-- How many characters are before the cursor. -/
  cursor : Nat := 0
  deriving Repr, BEq, Inhabited

def Line.text (l : Line) : String := String.ofList l.chars
def Line.ofString (s : String) : Line := { chars := s.toList, cursor := s.length }
def Line.before (l : Line) : Option Char := if l.cursor == 0 then none else l.chars[l.cursor - 1]?

def Line.insert (l : Line) (c : Char) : Line :=
  { chars := l.chars.take l.cursor ++ [c] ++ l.chars.drop l.cursor, cursor := l.cursor + 1 }

/-- Replace the character before the cursor. -/
def Line.replaceBefore (l : Line) (c : Char) : Line :=
  { l with chars := l.chars.take (l.cursor - 1) ++ [c] ++ l.chars.drop l.cursor }

def Line.deleteBefore (l : Line) : Line :=
  if l.cursor == 0 then l
  else { chars := l.chars.take (l.cursor - 1) ++ l.chars.drop l.cursor, cursor := l.cursor - 1 }

def Line.deleteAfter (l : Line) : Line :=
  { l with chars := l.chars.take l.cursor ++ l.chars.drop (l.cursor + 1) }

def Line.left (l : Line) : Line := { l with cursor := l.cursor - 1 }
def Line.right (l : Line) : Line := { l with cursor := min l.chars.length (l.cursor + 1) }
def Line.home (l : Line) : Line := { l with cursor := 0 }
def Line.end_ (l : Line) : Line := { l with cursor := l.chars.length }
def Line.killBefore (l : Line) : Line := { chars := l.chars.drop l.cursor, cursor := 0 }
def Line.killAfter (l : Line) : Line := { l with chars := l.chars.take l.cursor }

/-- Delete the word before the cursor, and the spaces after it. -/
def Line.deleteWord (l : Line) : Line :=
  let before := (l.chars.take l.cursor).reverse
  let spaces := before.takeWhile (· == ' ')
  let word := (before.drop spaces.length).takeWhile (· != ' ')
  let n := spaces.length + word.length
  { chars := l.chars.take (l.cursor - n) ++ l.chars.drop l.cursor, cursor := l.cursor - n }

/-! ### Jamo

The lattice tables hold Hangul compatibility jamo (ㄱ is U+3131), the code
points a keyboard types and the grapheme bar shows. -/

/-- Where a jamo goes in a syllable. -/
inductive Role where
  | initial | vowel | final
  deriving Repr, BEq, Inhabited

def initialIndexOf (c : Char) : Option Nat := initialJamo.findIdx? (· == c.toString)
def medialIndexOf (c : Char) : Option Nat := medialJamo.findIdx? (· == c.toString)
/-- 0 is the empty final, so it is no jamo's index. -/
def finalIndexOf (c : Char) : Option Nat := (finalJamo.findIdx? (· == c.toString)).filter (· > 0)

def syllableOf (l v t : Nat) : Char := Char.ofNat (hangulBase + (l * 21 + v) * 28 + t)

/-- A syllable with no final: one a final can still join. -/
def isOpenSyllable (c : Char) : Bool :=
  match jamoIndices c with
  | some (_, _, 0) => true
  | _ => false

/-- Insert a jamo in its role, joining the syllable before the cursor when it
can: a vowel joins a lone initial, a final joins an open syllable. Otherwise
the jamo goes in on its own. -/
def Line.insertJamo (l : Line) (role : Role) (j : Char) : Line :=
  match role with
  | .initial => l.insert j
  | .vowel =>
    match l.before.bind initialIndexOf, medialIndexOf j with
    | some i, some v => l.replaceBefore (syllableOf i v 0)
    | _, _ => l.insert j
  | .final =>
    match l.before.bind jamoIndices, finalIndexOf j with
    | some (i, v, 0), some t => l.replaceBefore (syllableOf i v t)
    | _, _ => l.insert j

/-- A typed character. A lone vowel or consonant is composed as a click would
be; a consonant after an open syllable is its final, since a new syllable
cannot follow one directly. -/
def Line.typeChar (l : Line) (c : Char) : Line :=
  if (medialIndexOf c).isSome then l.insertJamo .vowel c
  else if (finalIndexOf c).isSome && (l.before.map isOpenSyllable).getD false then l.insertJamo .final c
  else l.insert c

/-- Backspace: a syllable loses its last jamo (닫 → 다 → ㄷ); anything else is
deleted. -/
def Line.backspace (l : Line) : Line :=
  match l.before.bind jamoIndices with
  | some (i, v, t) =>
    if t != 0 then l.replaceBefore (syllableOf i v 0)
    else match initialJamo[i]?.bind (·.toList.head?) with
      | some j => l.replaceBefore j
      | none => l.deleteBefore
  | none => l.deleteBefore

/-! ### Display width

Hangul syllables, jamo and other East Asian wide characters take two columns
in a terminal, so the cursor's column is not its character count. -/

def charWidth (c : Char) : Nat :=
  let n := c.toNat
  if (n ≥ 0x1100 && n ≤ 0x115F) || (n ≥ 0x2E80 && n ≤ 0xA4CF) || (n ≥ 0xAC00 && n ≤ 0xD7A3)
      || (n ≥ 0xF900 && n ≤ 0xFAFF) || (n ≥ 0xFE30 && n ≤ 0xFE4F) || (n ≥ 0xFF00 && n ≤ 0xFF60)
      || (n ≥ 0xFFE0 && n ≤ 0xFFE6) || (n ≥ 0x1F300 && n ≤ 0x1F64F) || (n ≥ 0x1F900 && n ≤ 0x1F9FF)
      || (n ≥ 0x20000 && n ≤ 0x3FFFD) then 2
  else 1

def widthOf (cs : List Char) : Nat := cs.foldl (fun w c => w + charWidth c) 0
def strWidth (s : String) : Nat := widthOf s.toList

end Cli
