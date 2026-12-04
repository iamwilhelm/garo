/-
`garo runtime-check`: big-number and string results, printed one per line, for comparing
two builds of this command line that link different runtimes.

../runtime replaces Lean's C++ runtime with its own C. check.sh, given GARO=<other build>,
diffs this output from Lean's build and from the other one; any difference is a runtime that
computes differently. The cases sit where a runtime is most likely to slip: around the edges
of a boxed scalar (2^30 and 2^31 on 32-bit WebAssembly, 2^63 natively), around 32- and
64-bit limbs, on numbers of several limbs, and on string positions that are out of range or
inside a character.

NOTE: it prints only what both pointer widths agree on, so no USize or ISize. It uses only
operations Garo itself reaches, so that ../runtime defines nothing the interpreter does not
need (../runtime/lean-dep-probe.py would list it), with one exception: ByteArray.mk, to write
malformed UTF-8 that no valid string's bytes contain.
-/
namespace Cli

/-- splitmix64: a fixed stream of numbers, the same in every build. -/
def mix (s : UInt64) : UInt64 × UInt64 :=
  let s := s + 0x9e3779b97f4a7c15
  let z := (s ^^^ (s >>> 30)) * 0xbf58476d1ce4e5b9
  let z := (z ^^^ (z >>> 27)) * 0x94d049bb133111eb
  (z ^^^ (z >>> 31), s)

/-- Numbers of `limbs` random 64-bit limbs. -/
def randomNats (seed : UInt64) (limbs count : Nat) : List Nat := Id.run do
  let mut s := seed
  let mut out := []
  for _ in [0:count] do
    let mut n := 0
    for _ in [0:limbs] do
      let (r, s') := mix s
      s := s'
      n := n * 2 ^ 64 + r.toNat
    out := out ++ [n]
  pure out

def edgeNats : List Nat :=
  [0, 1, 2, 3, 7, 10, 255, 256, 65535, 65536,
   2 ^ 30 - 1, 2 ^ 30, 2 ^ 30 + 1, 2 ^ 31 - 1, 2 ^ 31, 2 ^ 31 + 1,
   2 ^ 32 - 1, 2 ^ 32, 2 ^ 32 + 1, 2 ^ 62, 2 ^ 63 - 1, 2 ^ 63, 2 ^ 63 + 1,
   2 ^ 64 - 1, 2 ^ 64, 2 ^ 64 + 1, 2 ^ 96 - 1, 2 ^ 96, 2 ^ 128 + 12345,
   1000000000000000000000000000000, 340282366920938463463374607431768211455]

def nats : List Nat :=
  edgeNats ++ randomNats 1 1 6 ++ randomNats 2 2 4 ++ randomNats 3 3 3 ++ randomNats 4 5 2

def ints : List Int :=
  nats.flatMap fun n => [Int.ofNat n, -Int.ofNat n] |>.eraseDups

def natLines : List String := Id.run do
  let mut out := []
  for a in nats do
    out := out ++ [s!"log2 {a} = {a.log2}; succ = {a + 1}; u8 {a.toUInt8} u16 {a.toUInt16} u32 {a.toUInt32} u64 {a.toUInt64}",
      s!"{a} <<< [0, 1, 31, 32, 33, 63, 64, 65, 100] = {[0, 1, 31, 32, 33, 63, 64, 65, 100].map (a <<< ·)}",
      s!"{a} >>> [0, 1, 31, 32, 33, 63, 64, 65, 100] = {[0, 1, 31, 32, 33, 63, 64, 65, 100].map (a >>> ·)}",
      s!"{a} ^ [0, 1, 2, 3, 5, 9] = {[0, 1, 2, 3, 5, 9].map (a ^ ·)}"]
    for b in nats do
      out := out ++ [s!"{a} {b}: + {a + b} - {a - b} * {a * b} / {a / b} % {a % b} &&& {a &&& b} ||| {a ||| b} = {a == b} < {decide (a < b)} ≤ {decide (a ≤ b)}"]
  pure out

def intLines : List String := Id.run do
  let mut out := []
  for a in ints do
    out := out ++ [s!"{a}: neg {-a} natAbs {a.natAbs} toNat {a.toNat} i32 {a.toInt32} i64 {a.toInt64}"]
    for b in ints do
      out := out ++ [s!"{a} {b}: + {a + b} - {a - b} * {a * b} / {a / b} % {a % b} = {a == b} < {decide (a < b)} ≤ {decide (a ≤ b)}"]
  pure out

def strings : List String :=
  ["", "a", "abc", "결", "닫닥 m", "깃님3", "é", "𝔸x", "Garo 결 ∑ 𝔸", "\u0000z"]

/-- Bytes that are not UTF-8: a lone continuation byte, a truncated sequence, an overlong
encoding, a surrogate, and a code point past U+10FFFF. -/
def badBytes : List (List UInt8) :=
  [[0x80], [0xea, 0xb2], [0xc0, 0xaf], [0xed, 0xa0, 0x80], [0xf4, 0x90, 0x80, 0x80], [0x61, 0xff, 0x62]]

def stringLines : List String := Id.run do
  let mut out := []
  for s in strings do
    out := out ++ [s!"{repr s}: length {s.length} bytes {s.utf8ByteSize} chars {repr s.toList} ofList {repr (String.ofList s.toList)}",
      s!"{repr s}: take/drop {[0, 1, 2, 5].map fun n => (repr (s.take n).copy, repr (s.drop n).copy)} push {repr (s.push '결')} utf8 {s.toUTF8.toList}",
      s!"{repr s}: fromUTF8 {repr (String.fromUTF8? s.toUTF8)} splitOn {repr (s.splitOn "결")}"]
    for t in strings do
      out := out ++ [s!"{repr s} {repr t}: ++ {repr (s ++ t)} = {s == t} < {decide (s < t)} compare {repr (compare s t)}"]
  for bs in badBytes do
    out := out ++ [s!"bytes {bs}: fromUTF8 {repr (String.fromUTF8? (ByteArray.mk bs.toArray))}"]
  pure out

def runRuntimeCheck : IO UInt32 := do
  for line in natLines ++ intLines ++ stringLines do
    IO.println line
  pure 0

end Cli
