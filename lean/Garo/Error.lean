/-
Errors.

NOTE: an evaluation either returns a value or fails with one error (D33: the
expression layer has no error values; D41: the first error is the error).
The kinds split in two:

- Answers the spec gives. `domain` is §17.3's kind for a partial primitive
  outside its domain: ÷0, a shape mismatch (D45), a Float operation with no
  defined result. `type` and `syntax` are compile-time formation errors
  (§17.9): wrong rank, wrong element type, a malformed expression.
- The lattice saying no. `illegal`: the family does not admit this vowel or
  final (§3.2's "—"). `unminted`: the cell could exist but no syllable has
  been minted there (retired, or "empty until earned"). `unresolved`: a ⚠
  cell whose design is still open. `deferred`: the ㅢ row, unassigned since D129
  closed it as "ranked"; what it means is open.
  `unimplemented`: the spec defines it, this interpreter does not yet.
-/
namespace Garo

inductive ErrKind where
  | domain | typeErr | syntaxErr
  | illegal | unminted | unresolved | deferred | unimplemented
  deriving Repr, BEq, DecidableEq, Inhabited

def ErrKind.name : ErrKind → String
  | .domain => "domain" | .typeErr => "type" | .syntaxErr => "syntax"
  | .illegal => "illegal" | .unminted => "unminted" | .unresolved => "unresolved"
  | .deferred => "deferred" | .unimplemented => "unimplemented"

def ErrKind.all : List ErrKind :=
  [.domain, .typeErr, .syntaxErr, .illegal, .unminted, .unresolved, .deferred, .unimplemented]

def ErrKind.ofName? (s : String) : Option ErrKind :=
  ErrKind.all.find? (·.name == s)

structure KErr where
  kind : ErrKind
  msg : String
  deriving Repr, Inhabited

abbrev R := Except KErr

def fail (k : ErrKind) (msg : String) : R α :=
  throw { kind := k, msg }

def KErr.render (e : KErr) : String :=
  s!"!{e.kind.name}: {e.msg}"

end Garo
