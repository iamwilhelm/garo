import Garo.Syntax

/-
The evaluator: walks the syntax tree, turns function operands into `Op`s, and
hands each syllable to its family (Families.applyCell), which dispatches on
coordinates only (D39).

NOTE: evaluation is all-or-nothing (D33), so a run returns a datum or one
error. Right operands evaluate before left ones, matching right-to-left
evaluation (§14.2); that fixes which error is reported first, which D41's
deterministic first-error rule needs.
-/
namespace Garo

/-- What an expression is evaluated in: the bound values, and the declared
enums. An enum's name is function-class (D20), its ordinal decoder (D24), so
it lives apart from the values. -/
structure Env where
  vars : List (String × Datum) := []
  enums : List EnumTy := []
  deriving Inhabited

def Env.bind (env : Env) (name : String) (d : Datum) : Env :=
  { env with vars := (name, d) :: env.vars }

def builtinNames : List String := ["Date", "Days", "Table", "Record", "Kind"]

/-- `enum Tier = `small | `medium | `large` (§5.1). The values are distinct
Syms, at least one, and not `none, which is absence (D33); the name is
capitalized (D20) and new. -/
def trimSpace (s : String) : String :=
  String.ofList ((s.toList.dropWhile Char.isWhitespace).reverse.dropWhile Char.isWhitespace).reverse

def isEnumDecl (line : String) : Bool := (trimSpace line).startsWith "enum "

def Env.declareEnum (env : Env) (line : String) : R Env := do
  let body := String.ofList ((trimSpace line).toList.drop 4)
  let (name, rhs) : String × String ← match body.splitOn "=" with
    | [n, r] => pure (trimSpace n, r)
    | _ => fail .syntaxErr "an enum declaration is `enum Name = `a | `b`"
  unless isFunctionName name && name.all isIdentChar do
    fail .syntaxErr s!"an enum's name is capitalized (D20): {name}"
  if builtinNames.contains name || env.enums.any (·.name == name) then
    fail .syntaxErr s!"{name} is already declared"
  let values : List String ← (rhs.splitOn "|").mapM fun v => do
    let v := trimSpace v
    let word := String.ofList (v.toList.drop 1)
    unless v.startsWith "`" && !word.isEmpty && word.all isIdentChar do
      fail .syntaxErr s!"an enum's values are symbols, `like_this: {v}"
    if word == "none" then fail .syntaxErr "`none is absence (D33), not a value an enum can declare"
    pure word
  unless values.eraseDups.length == values.length do
    fail .syntaxErr s!"{name} declares a value twice"
  pure { env with enums := env.enums ++ [{ name, values }] }

/-- `x[i]` (§6.7): positions pick items of an array or rows of a table, and a
partition turns a column into value groups, a table into groups of rows
(D63.5). -/
def indexInto (base ix : Datum) : R Datum := do
  match base, ix with
  | .arr _, .arr positions | .table _, .arr positions => Core.gatherLeading base positions
  | .arr _, .partition p | .table _, .partition p => Core.groupsOf p base
  | b, i => fail .typeErr s!"cannot index {b.kindName} by {i.kindName}"

def fieldOf (d : Datum) (name : String) : R Datum :=
  match d with
  | .table t =>
    match t.cols.lookup name with
    | some c => pure (.arr c)
    | none => fail .typeErr s!"the table has no column {name}"
  | .record fs =>
    match fs.lookup name with
    | some v => pure (.arr v)
    | none => fail .typeErr s!"the record has no field {name}"
  | other => fail .typeErr s!".{name} needs a table or a record, not {other.kindName}"

def tableOf (cols : List (String × Datum)) : R Datum := do
  let cs ← cols.mapM fun (n, d) => do
    let v ← d.asArray s!"the column {n}"
    if v.isScalar then fail .typeErr s!"the column {n} must be an array, one cell per row"
    pure (n, v)
  match cs with
  | [] => pure (.table { cols := [] })
  | (_, c) :: _ =>
    let n := c.shape.headD 0
    unless cs.all (fun (_, v) => v.shape.headD 0 == n) do
      fail .domain "a table's columns must all have the same number of rows"
    pure (.table { cols := cs })

/-- The built-in named functions. `Date [y, m, d]` makes a date and `Days n` a
duration (§5.1, D72): the spec writes no literal for either, and `2026-11-27`
already reads as two subtractions. -/
def namedOp (env : Env) (n : String) : R Op := do
  let one (what : String) (d : Datum) : R Scalar := do
    let v ← d.asArray what
    unless v.isScalar do fail .typeErr s!"{what} takes one value; map it over an array (기)"
    pure v.first
  let unary (f : Datum → R Datum) : Op :=
    { label := n, monadD := f, dyadD := fun _ _ => fail .typeErr s!"{n} takes one argument" }
  -- A declared enum's name decodes an ordinal to its value (D24).
  if let some t := env.enums.find? (·.name == n) then
    return unary fun d => do
      match ← one n d with
      | .int k =>
        if k < 0 || k ≥ t.values.length then
          fail .domain s!"{n} has {t.values.length} values, so its ordinals are 0 to {t.values.length - 1}, not {k}"
        pure (.arr (Value.scalar (.enm t k.toNat)))
      | .absent => pure (.arr (Value.scalar .absent))
      | _ => fail .typeErr s!"{n} decodes an ordinal, an Int (D24)"
  match n with
  | "Date" => pure <| unary fun d => do
    let v ← d.asArray "Date"
    let ints := v.elems.filterMap fun | .int i => some i | _ => none
    unless v.rank == 1 && ints.length == 3 && v.elems.length == 3 do
      fail .typeErr "Date takes (year, month, day), three Ints"
    let (y, m, dd) := (ints.getD 0 0, ints.getD 1 0, ints.getD 2 0)
    let days := daysFromCivil y m dd
    unless civilFromDays days == (y, m, dd) do
      fail .domain s!"there is no date {y}-{m}-{dd}"
    pure (.arr (Value.scalar (.date days)))
  | "Days" => pure <| unary fun d => do
    match ← one "Days" d with
    | .int k => pure (.arr (Value.scalar (.duration k)))
    | _ => fail .typeErr "Days takes a whole number of days"
  | "Kind" => fail .typeErr "Kind is non-exhaustive (§17.3), so its ordinals are not a contract and it has no decoder"
  | _ => fail .unimplemented s!"{n}: a named function needs a declaration, a statement (§7)"

/-- What a dispatch key's type says the keys can be (D23.3): a closed set,
or any Sym. -/
inductive KeyDomain where
  | closed (name : String) (values : List String) (exhaustive : Bool)
  | openSym
  /-- An absent key, which only a `` `none `` arm takes; with no value there
  is no type to check the other arms against. -/
  | absence

/-- A dispatched key: its tag, the value it carries (a Result's, or the
present value under `` `some ``), and its domain. -/
structure Scrutinee where
  tag : String
  payload : Option Datum
  domain : KeyDomain

/-- Read a key for a keyed-arm literal whose keys are `keys`. `none` means
the key is absent and the literal has no `` `none `` arm, so the absence
passes through (§17.5). The Option reading wins when every key is `some or
`none: then any present value is `some, carrying itself (§4.8). -/
def scrutinize (keys : List String) (d : Datum) : R (Option Scrutinee) := do
  let v ← match d with
    | .arr v => pure v
    | other => fail .typeErr s!"a keyed-arm literal's key is a value, not {other.kindName}"
  unless v.isScalar do fail .typeErr "a keyed-arm literal takes one key; map it over an array (기)"
  let option := KeyDomain.closed "Option" ["some", "none"] true
  if keys.all (fun k => k == "some" || k == "none") then
    return some (if v.first.isAbsent then { tag := "none", payload := none, domain := option }
      else { tag := "some", payload := some d, domain := option })
  match v.first with
  -- An explicit `none arm takes an absent key beside any other arms (§17.5).
  -- An absent cell of a typed array still has its array's type, so the
  -- arms are checked against that type's domain; only an absence with no
  -- key type (a bare `none) skips the checks.
  | .absent =>
    if !keys.contains "none" then return none
    let domain : KeyDomain := match v.ty with
      | .enm t => .closed t.name t.values t.exhaustive
      | .bool => .closed "Bool" ["true", "false"] true
      | .result => .closed "Result" ["ok", "err"] true
      | .sym => .openSym
      | _ => .absence
    pure (some { tag := "none", payload := none, domain })
  | .result ok shape ty es =>
    let payload := Datum.arr { shape, ty, elems := es }
    pure (some { tag := if ok then "ok" else "err", payload := some payload, domain := .closed "Result" ["ok", "err"] true })
  | .enm t i => pure (some { tag := t.values.getD i "", payload := none, domain := .closed t.name t.values t.exhaustive })
  | .bool b => pure (some { tag := if b then "true" else "false", payload := none, domain := .closed "Bool" ["true", "false"] true })
  | .sym s => pure (some { tag := s, payload := none, domain := .openSym })
  | s => fail .typeErr s!"a keyed-arm literal's keys are Syms; a {(s.ty?.map ElemTy.name).getD "?"} is not one: classify it into an enum first (D23.6)"

/-- The checks a static pass would make once at formation, made here at each
application, where the key's type is known (D23.3, D23.5): every arm's key
is in the domain, and the arms cover it or an else arm catches the rest. -/
def checkArms (keys : List String) (hasElse : Bool) : KeyDomain → R Unit
  | .closed name values exhaustive => do
    -- A `none arm handles absence, so it stands beside any domain's keys.
    for k in keys do
      unless values.contains k || k == "none" do fail .typeErr s!"`{k} is not a {name} value: a literal's keys come from one enum (D23.3)"
    unless hasElse do
      unless exhaustive do fail .typeErr s!"{name} is non-exhaustive, so dispatch over it needs an else arm (§17.3)"
      for v in values do
        unless keys.contains v do fail .typeErr s!"no arm for `{v}, and no else arm: the arms must cover {name} (D23.5)"
  | .openSym =>
    unless hasElse do fail .typeErr "the keys are open Syms, so the literal needs an else arm (D23.5)"
  | .absence => pure ()

/-- `?F`'s `` `ok v ``: F's value, kept whole. -/
def okOf (d : Datum) : R Scalar :=
  match d with
  | .arr v => pure (.result true v.shape v.ty v.elems)
  | other => fail .unimplemented s!"a Result holding {other.kindName}: this interpreter's Results hold arrays"

/-- `?F`'s `` `err kind ``. Only an error a program can see is caught
(§17.3); a type or syntax error is a formation error, which no program
catches (§17.9), and the lattice's refusals are not runtime errors either. -/
def errOf (e : KErr) : R Scalar :=
  match kindEnum.values.idxOf? e.kind.name with
  | some i => pure (.result false [] (.enm kindEnum) [.enm kindEnum i])
  | none => throw e

def tryOp (f : Op) : Op :=
  let caught (r : R Datum) : R Datum :=
    match r with
    | .ok d => do pure (.arr (Value.scalar (← okOf d)))
    | .error e => do pure (.arr (Value.scalar (← errOf e)))
  { label := "?" ++ f.label, monadD := fun a => caught (f.monadD a), dyadD := fun a b => caught (f.dyadD a b) }

mutual
/-- A literal's element type, when the expression is a literal: a scalar, or
an array of literals, their types met (an absent item adds none). The outer
`none` means the expression is not a literal. -/
def literalTy : Expr → Option (Option ElemTy)
  | .lit s => some s.ty?
  | .arr items => literalsTy items
  | _ => none

def literalsTy : List Expr → Option (Option ElemTy)
  | [] => some none
  | e :: es => do
    let a ← literalTy e
    let b ← literalsTy es
    match a, b with
    | none, t | t, none => pure t
    | some x, some y => (unifyTy x y).toOption.map some
end

/-- The carried value's type, when an arm gives back the value it binds
(`` `some v ⇒ v ``, `k ⇒ k`, `{x}`, `{v ⇒ v}`), whether or not the arm runs
(D91). A literal arm's type is `literalTy`'s; other arms wait for a static
pass (D74.5). -/
def armFormTy (carried : Option ElemTy) (binder : Option String) (body : Expr) : Option ElemTy :=
  match binder, body with
  | some b, .var n => if n == b then carried else none
  | none, .block (.var "x") => carried
  | none, .lambda [p] (.var n) => if n == p then carried else none
  | _, _ => none

mutual

partial def eval (env : Env) : Expr → R Datum
  | .lit s => pure (.arr (Value.scalar s))
  | .arr items => do
    let vs ← items.mapM fun e => do (← eval env e).asArray "an array literal's item"
    pure (.arr (← stack vs))
  | .var n =>
    match env.vars.lookup n with
    | some v => pure v
    | none => fail .syntaxErr s!"unbound name {n}"
  | .prim p => fail .typeErr s!"{p.symbol} is a function, not a value"
  | .named n => fail .typeErr s!"{n} is a function, not a value"
  | .lambda .. | .keyed .. | .tryF _ => fail .typeErr "a function is not a value; apply it, or glue it to a syllable"
  | .block _ | .flip _ | .over _ _ | .compose _ _ | .train _ | .partialSyl _ _ _ =>
    fail .typeErr "a function is not a value; apply it, or glue it to a syllable"
  | .monadic f x => do
    let a ← eval env x
    (← operandOf env f).monadD a
  | .dyadic f l r => do
    let b ← eval env r
    let a ← eval env l
    (← operandOf env f).dyadD a b
  | .app c operand params data => do
    let xs ← (data.reverse.mapM (eval env)) >>= fun vs => pure vs.reverse
    let ps ← params.mapM fun e => do (← eval env e).asArray "a value parameter"
    let op ← operand.mapM (operandOf env)
    applyCell c { op, params := ps, data := xs }
  | .table cols => do tableOf (← cols.mapM fun (n, e) => do pure (n, ← eval env e))
  | .record fields => do
    pure (.record (← fields.mapM fun (n, e) => do pure (n, ← (← eval env e).asArray s!"the field {n}")))
  | .field e name => do fieldOf (← eval env e) name
  | .index e i => do
    let ix ← eval env i
    indexInto (← eval env e) ix

/-- A function expression as the families see it. A block binds x (monadic) or
x and y (dyadic), §7.8. -/
partial def operandOf (env : Env) : Expr → R Op
  | .prim p => pure (Op.ofPrim p)
  | .named n => namedOp env n
  | .tryF f => do pure (tryOp (← operandOf env f))
  | .lambda params body =>
    let bind (env : Env) (name : String) (d : Datum) : Env := if name == "_" then env else env.bind name d
    match params with
    | [p] => pure {
        label := s!"\{{p} ⇒ …}"
        monadD := fun a => eval (bind env p a) body
        dyadD := fun _ _ => fail .typeErr s!"\{{p} ⇒ …} takes one argument" }
    | [p, q] => pure {
        label := s!"\{{p}, {q} ⇒ …}"
        monadD := fun _ => fail .typeErr s!"\{{p}, {q} ⇒ …} takes two arguments"
        dyadD := fun a b => eval (bind (bind env p a) q b) body }
    | _ => fail .syntaxErr "a function takes one or two values (D24.4)"
  | .keyed arms other => pure {
      label := "{" ++ ", ".intercalate (arms.map fun (k, _, _) => s!"`{k} ⇒ …") ++ "}"
      monadD := fun k => dispatch env arms other k none
      dyadD := fun k v => dispatch env arms other k (some v) }
  | .block body => pure {
      label := "{…}"
      monadD := fun a => eval (env.bind "x" a) body
      dyadD := fun a b => eval ((env.bind "y" b).bind "x" a) body }
  | .flip f => do
    let g ← operandOf env f
    pure {
      label := g.label ++ "~"
      monadD := fun a => g.dyadD a a
      dyadD := fun a b => g.dyadD b a }
  | .over f g => do
    let (f, g) := (← operandOf env f, ← operandOf env g)
    pure {
      label := s!"{f.label} @ {g.label}"
      monadD := fun x => do f.monadD (← g.monadD x)
      dyadD := fun x y => do f.dyadD (← g.monadD x) (← g.monadD y) }
  | .compose f g => do
    let (f, g) := (← operandOf env f, ← operandOf env g)
    pure {
      label := s!"{f.label}.{g.label}"
      monadD := fun x => do g.monadD (← f.monadD x)
      dyadD := fun x y => do g.monadD (← f.dyadD x y) }
  | .train [f, g] => do
    let (f, g) := (← operandOf env f, ← operandOf env g)
    pure {
      label := s!"({f.label} {g.label})"
      monadD := fun x => do f.monadD (← g.monadD x)
      dyadD := fun x y => do f.monadD (← g.dyadD x y) }
  | .train (f :: g :: rest@(_ :: _)) => do
    let (f, g, h) := (← operandOf env f, ← operandOf env g, ← operandOf env (.train rest))
    pure {
      label := s!"({f.label} {g.label} {h.label})"
      monadD := fun x => do g.dyadD (← f.monadD x) (← h.monadD x)
      dyadD := fun x y => do g.dyadD (← f.dyadD x y) (← h.dyadD x y) }
  | .train [f] => operandOf env f
  | .partialSyl c operand params => do
    let op ← operand.mapM (operandOf env)
    let ps ← params.mapM fun e => do (← eval env e).asArray "a value parameter"
    pure {
      label := s!"({(encode c)} …)"
      monadD := fun x => applyCell c { op, params := ps, data := [x] }
      dyadD := fun x y => applyCell c { op, params := ps, data := [x, y] } }
  | _ => fail .typeErr "expected a function"

/-- Apply a keyed-arm literal (§4.8). Monadic, it dispatches a key, and a
function arm takes the value the key carries; dyadic, it is curried, key
first, and the arm takes the second argument (`Key → Group → r`, D23.7). A
value arm is the arm's value, and takes no argument. -/
partial def dispatch (env : Env) (arms : List (String × Option String × Expr))
    (other : Option (String × Expr)) (key : Datum) (arg : Option Datum) : R Datum := do
  let keys := arms.map (·.1)
  -- An absent key with no `none arm passes through (§17.5). The literal's
  -- type is its arms', not the key's, so the absent value takes its type
  -- from context, as one with no type yet does (D91, D108).
  let some s ← scrutinize keys key
    | return (match key with | .arr v => .arr { v with typed := false } | d => d)
  checkArms keys other.isSome s.domain
  if arg.isSome && s.payload.isSome && s.domain matches .closed "Result" .. then
    fail .typeErr "a Result carries its own value: dispatch it with one argument"
  let input := arg <|> s.payload
  -- NOTE: the literal's result type is the meet of every arm's type its form
  -- gives, whether or not the arm runs, so a map of the literal has one type
  -- whatever the data holds (D91, under D64): `{ `some v ⇒ v, `none ⇒ 2.5 }`
  -- gives Floats on [1, 2] as on [1, `none], as 깊 2.5 does.
  let tyOf : Datum → Option ElemTy := fun | .arr v => some v.ty | _ => none
  let keyTy := tyOf key
  -- A key that holds nothing present may have only a default type (a bare
  -- `none is an Int, D45), so a type read from it is soft: it counts only if
  -- it meets the others, as 깊 takes its fill's type then (Core.fill).
  let keySoft : Bool := match key with | .arr v => !v.typed | _ => false
  -- What an arm keyed `tag` would be given: the second argument, the value
  -- this key carries, or, under an Option literal, a present value of the
  -- key's type (an absent key's array still has its type), and whether that
  -- type is soft.
  let carried (tag : String) : Option ElemTy × Bool :=
    match arg with
    | some a => (tyOf a, false)
    | none =>
      if tag == s.tag then (s.payload.bind tyOf, false)
      else if s.domain matches .closed "Option" .. then (keyTy, keySoft)
      else (none, false)
  let formTy (c : Option ElemTy × Bool) (binder : Option String) (body : Expr) : Option (ElemTy × Bool) :=
    match (literalTy body).join with
    | some t => some (t, false)
    | none => (armFormTy c.1 binder body).map (·, c.2)
  let formTys := arms.filterMap (fun (k, b, body) => formTy (carried k) b body)
    ++ (other.toList.filterMap fun (name, body) => formTy (keyTy, keySoft) (some name) body)
  let hardTy ← match formTys.filterMap (fun (t, soft) => if soft then none else some t) with
    | [] => pure none
    | t :: ts => some <$> ts.foldlM (fun a b => match unifyTy a b with
        | .ok u => pure u
        | .error _ => fail .typeErr s!"the arms give values of no one type, {a.name} and {b.name} (D23.4, D91)") t
  let armsTy := (formTys.filterMap fun (t, soft) => if soft then some t else none).foldl
    (fun acc t => match acc with
      | none => some t
      | some a => some ((unifyTy a t).toOption.getD a)) hardTy
  let meetArms (r : Datum) : R Datum := do
    match armsTy, r with
    | some τ, .arr v =>
      if !v.typed then return .arr { v with ty := τ }
      match unifyTy v.ty τ with
      | .ok t => pure (.arr (v.coerceTo t))
      | .error _ => fail .typeErr s!"the arm for `{s.tag} gives {v.ty.name}, which the other arms' {τ.name} does not meet (D23.4, D91)"
    | _, r => pure r
  let bind (env : Env) (name : String) (d : Datum) : Env := if name == "_" then env else env.bind name d
  let (env, binder, body) ← match arms.find? (·.1 == s.tag) with
    | some (_, binder, body) => pure (env, binder, body)
    | none => match other with
      | some (name, body) => pure (bind env name key, none, body)
      | none => fail .typeErr s!"no arm for `{s.tag}"
  meetArms (← match binder with
    | some b =>
      let some v := input | fail .typeErr s!"the arm `{s.tag} {b} names a value, but `{s.tag} carries none here"
      eval (bind env b v) body
    | none =>
      if body.isFunctionForm then
        let some v := input
          | fail .typeErr s!"the arm for `{s.tag} is a function, so it needs a value: write key Literal value (§4.8)"
        (← operandOf env body).monadD v
      else
        if arg.isSome then fail .typeErr s!"the arm for `{s.tag} is a value, so it takes no second argument (§4.8)"
        eval env body)

end

/-- A program: enum declarations, one per line, then one expression. -/
def runIn (env : Env) (src : String) : R Datum := do
  let lines := src.splitOn "\n"
  let env ← (lines.filter isEnumDecl).foldlM Env.declareEnum env
  let e ← parse ("\n".intercalate (lines.filter (!isEnumDecl ·)))
  eval env e

def run (src : String) : R Datum := runIn {} src

/-- For the law checks, which compare arrays. -/
def runValue (src : String) : R Value := do
  (← run src).asArray "the expression"

end Garo
