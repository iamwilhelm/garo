import Garo.Core.Term

/-
Group (ㅊ): split rows into a partition, per key, the row positions of each
group's members (§3.1, §5.7). The final names the keying mode (D56):

  첮 key d  by a key per row, groups in first-appearance order (D35)
  칮 d      by the values themselves
  첟 p d    sessions: a new group when the running sum would exceed p
  첨 n d    n equal-count chunks, in order (the founder's mint-pass ruling)
  첫 d      runs: a new group where the value changes
  청 n d    n quantile bins, equal-frequency by value

NOTE: group is L1 only: each keying mode computes a partition (Core.partitionBy),
positions per group, and moves no value. Content stays in the source columns
(D17); `col[p]` turns a partition into value groups for the grouped (ㅔ)
forms. The numbered modes (sessions, chunks, runs, bins) key their groups 0,
1, …, and chunks and bins keep all n groups even when some are empty, since
their key set comes from n, not from the data (D24's rule for typed key sets).
-/
namespace Garo.Group

def cell (v : Vowel) (q : Option Quality) : Cell :=
  match v with
  | .leading =>
    match q with
    | some .index | some .additive | some .cardinality | some .balanced => .minted .withParam
    | some .flip => .minted .complete
    | none => .refused .unminted "§3.3, D17: group's bare form is retired with the aggregating finals"
    | some _ => .refused .unminted "§3.3: group has no syllable for this final (empty until earned)"
  | .elem =>
    if q == some .index then .minted .complete
    else .refused .unminted "D56: on ㅣ only 칮 (group by the values themselves) is minted"
  | .whole => .refused .illegal "§3.2: group with ㅡ is invalid (a single group is trivial)"
  | .outer | .inner => .refused .illegal "§3.2: group with ㅗ or ㅜ is invalid"
  | .keyed => .refused .unminted "D56: grouping by a key in hand is 첮 itself (principle 16)"
  | .trailing | .grouped => .refused .unminted "§3.2 marks this group cell niche: empty until earned"
  | .ranked => .refused .deferred "D129: ㅢ is unassigned; rank is the combinator F'k (§5.2.2), and what ㅢ means is open"

open Core Term

def desugar (v : Vowel) (q : Option Quality) : Term :=
  match v, q with
  | .elem, _ => .partition .byValue (.data 0)
  | _, some .index => .partition .byKey (.data 0)
  | _, some .additive => .partition .sessions (.data 0)
  | _, some .cardinality => .partition .chunks (.data 0)
  | _, some .flip => .partition .runs (.data 0)
  | _, some .balanced => .partition .quantiles (.data 0)
  | _, _ => .refuse .unminted "no keying mode for this final"

end Garo.Group
