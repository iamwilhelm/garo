import Garo.Core.Term

/-
Combine (ㅈ): put two tables together (§3.1, §9.4). The vowel names the
structure and the final the unmatched-row policy (D21, D57):

  ㅐ joins on a key column named by the parameter:  잼 `id A B
       잼 inner · 잰 left · 잭 right · 쟁 full outer · 잿 anti · 쟂 index pairs
       F재 A B: the pairs of rows for which F (row of A) (row of B) is true
  ㅗ cross join, every pair: 좀 A B
  ㅣ zip by position: 짐 equal row counts · 진 keep A's rows · 직 keep B's · 징 keep both
  ㅡ concatenate rows: 즘 the same columns · 증 the union of columns
     and the set operations on distinct rows: 즏 union · 즌 intersect · 즛 except

NOTE: every structure pairs rows, (row of A, row of B) positions from L1
(Core.joinPairs, zipPairs, crossPairs), and gathers both tables at them, so
the finals are only policies for the rows with no partner. A join keeps both
sides' columns, the key once (§9.4.4: "it never resolves anything"). Rows come left-major, A's order and then each A row's
matches in B's order, with B's unmatched rows appended (D35). A side that
has no partner is absent-tagged, never filled (D21, §9.4.5). The key is always
named (§9.4.2: no implicit name matching), and the same column name on both
sides is an error rather than a silent rename.
-/
namespace Garo.Combine

def joinForm : Form := { params := 1, data := 2 }
def pairForm : Form := { data := 2 }

def cell (v : Vowel) (q : Option Quality) : Cell :=
  match v with
  | .keyed =>
    match q with
    | none => .minted .bareDyadic
    | some .cardinality | some .lesser | some .greater | some .balanced | some .flip | some .index =>
      .minted joinForm
    | some _ => .refused .unminted "§3.3, D21: combine + ㄷ/ㄹ are empty until earned; ㅍ is already absence-native"
  | .outer =>
    if q == some .cardinality then .minted pairForm
    else .refused .unminted "D57: in a cross join every pair matches, so only 좀 (every pair) is minted"
  | .elem =>
    match q with
    | some .cardinality | some .lesser | some .greater | some .balanced => .minted pairForm
    | _ => .refused .unminted "D57: zip is 짐 (equal lengths), 진 (keep A's rows), 직 (keep B's), 징 (keep both)"
  | .whole =>
    match q with
    | some .cardinality | some .balanced | some .additive | some .lesser | some .flip => .minted pairForm
    | _ => .refused .unminted "D57, D59: on ㅡ, 즘 and 증 concatenate; 즏, 즌, 즛 are union, intersect, except"
  | .inner => .refused .illegal "§3.2, D21: combine + ㅜ is deprecated; contraction is the inner product 둗"
  | .trailing | .leading | .grouped => .refused .unminted "D57: this combine cell is empty until earned"
  | .ranked => .refused .deferred "D129: ㅢ is unassigned; rank is the combinator F'k (§5.2.2), and what ㅢ means is open"

open Core Term

/-- 잼 inner, 잰 left, 잭 right, 쟁 full outer, 잿 anti, 쟂 index pairs (D21, D57.4). -/
def joinPolicyOf : Quality → JoinPolicy
  | .cardinality => .inner
  | .lesser => .left
  | .greater => .right
  | .balanced => .full
  | .flip => .anti
  | _ => .pairs

/-- 짐 equal row counts, 진 keep A's rows, 직 keep B's, 징 keep both (D57.5). -/
def zipPolicyOf : Quality → ZipPolicy
  | .cardinality => .equal
  | .lesser => .keepA
  | .greater => .keepB
  | _ => .keepBoth

def desugar (v : Vowel) (q : Option Quality) : Term :=
  let (a, b) := (Term.data 0, Term.data 1)
  match v, q with
  -- ㅡ: 즏 union, 즌 intersect, 즛 except of distinct rows (D59); 즘 / 증 concatenate.
  | .whole, some .additive => .setOp .union a b
  | .whole, some .lesser => .setOp .intersect a b
  | .whole, some .flip => .setOp .except a b
  | .whole, some .cardinality => .concat .same a b
  | .whole, _ => .concat .union a b
  -- ㅐ: an equi-join on the named key (D57.1), or `F재 A B` by a predicate.
  | .keyed, none => .thetaJoin a b
  | .keyed, some q => .joinOnKey (joinPolicyOf q) .param a b
  -- ㅗ: every pair (the cross join 좀).
  | .outer, _ => .crossJoin a b
  -- ㅣ: by position.
  | _, q => .zipRows (zipPolicyOf (q.getD .cardinality)) a b

end Garo.Combine
