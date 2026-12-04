import Garo.Value
import Garo.Lattice

/-
Traversal: the vowel splits an array into units, and the family acts on each
unit (§3.2: "the vowel meaning is uniform across all families").

  ㅣ  each element                      (map applies f to each element)
  ㅏ  each lane along the last axis     (a row of a matrix: row sums, sort each row)
  ㅓ  each lane along the first axis    (a column: column sums, sort each column)
  ㅡ  the whole array, in flat order    (sum of everything, sort flat)

NOTE: one pair of functions serves every family. `lanes` cuts an array into
lanes along an axis; `assemble` puts per-lane results back, at the place the
axis was. A reduce returns a scalar per lane, so the axis disappears (row sums
of an n×m matrix have shape [n]); a scan or a sort returns a lane of the same
length, so the shape is unchanged; a map may return any shape s, which takes
the axis's place. So "ㅏ is the last axis" is written exactly once, here, and
a family cannot disagree with another about what a vowel means.
-/
namespace Garo

/-- The axis a vowel's lanes run along: ㅏ the last, ㅓ the first. -/
def laneAxis (v : Vowel) (rank : Nat) : Option Nat :=
  match v with
  | .trailing => some (rank - 1)
  | .leading => some 0
  | _ => none

/-- Lanes along axis k, in row-major order of the other axes.
Lane (o, j) holds the elements at positions (o, i, j) for i < n. -/
def lanes (shape : List Nat) (k : Nat) (elems : List Scalar) : List (List Scalar) :=
  let arr := elems.toArray
  let outer := prodNat (shape.take k)
  let n := shape.getD k 0
  let inner := prodNat (shape.drop (k + 1))
  (List.range outer).flatMap fun o =>
    (List.range inner).map fun j =>
      (List.range n).map fun i => arr.getD ((o * n + i) * inner + j) .absent

/-- Put one result per lane back in place: each result (all of shape `cell`)
takes the place axis k had in `shape`. The inverse of `lanes` when `cell` is
the lane's own shape. -/
def assemble (shape : List Nat) (k : Nat) (cell : List Nat) (results : List (List Scalar)) :
    List Nat × List Scalar :=
  let frame := shape.eraseIdx k
  let outShape := frame.take k ++ cell ++ frame.drop k
  let inner := prodNat (frame.drop k)
  let size := prodNat cell
  let table := (results.map List.toArray).toArray
  let elems := (List.range (prodNat outShape)).map fun idx =>
    let o := idx / (size * inner)
    let c := (idx / inner) % size
    let j := idx % inner
    (table.getD (o * inner + j) #[]).getD c .absent
  (outShape, elems)

end Garo
