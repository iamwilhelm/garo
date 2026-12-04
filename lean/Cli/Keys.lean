/-
Terminal input, decoded: the bytes a terminal sends for a key press or a mouse
click, turned into one `Key`.

NOTE: the decoder is a pure function of the bytes read so far, so the terminal
loop can read one byte at a time and ask "is this a whole key yet?". A UTF-8
character, an arrow key's escape sequence and a mouse report all arrive as
several bytes, and a read can end in the middle of any of them.
-/
namespace Cli

inductive Key where
  | char (c : Char)
  | enter | backspace | delete | left | right | up | down | home | end_
  /-- Ctrl and a letter, as the lowercase letter. -/
  | ctrl (c : Char)
  /-- A left-button press at a 1-based column and row (SGR mouse reporting). -/
  | click (col row : Nat)
  | ignored
  deriving Repr, BEq, Inhabited

inductive Decoded where
  | key (k : Key) (rest : List UInt8)
  /-- The bytes so far begin a key that has not finished arriving. -/
  | incomplete
  deriving Repr, BEq

/-- The bytes of a CSI sequence after `ESC [`: parameter bytes, then one final
byte. -/
def splitCsi (bs : List UInt8) : Option (List UInt8 × UInt8 × List UInt8) :=
  let params := bs.takeWhile fun b => b.toNat ≥ 0x20 && b.toNat ≤ 0x3F
  match bs.drop params.length with
  | f :: rest => if f.toNat ≥ 0x40 && f.toNat ≤ 0x7E then some (params, f, rest) else none
  | [] => none

def asciiOf (bs : List UInt8) : String := String.ofList (bs.map fun b => Char.ofNat b.toNat)

def csiKey (params : List UInt8) (final : Char) : Key :=
  let p := asciiOf params
  match final with
  | 'A' => .up | 'B' => .down | 'C' => .right | 'D' => .left
  | 'H' => .home | 'F' => .end_
  | '~' => match p with
    | "3" => .delete | "1" | "7" => .home | "4" | "8" => .end_ | _ => .ignored
  | 'M' =>
    -- SGR mouse: `ESC [ < button ; col ; row M`; button 0 is a left press.
    match (String.ofList (p.toList.drop 1)).splitOn ";" with
    | [b, x, y] =>
      if p.startsWith "<" && b == "0" then
        match x.toNat?, y.toNat? with
        | some col, some row => .click col row
        | _, _ => .ignored
      else .ignored
    | _ => .ignored
  | _ => .ignored

/-- How many bytes a UTF-8 character starting with `b` has, or 0 for a byte
that cannot start one. -/
def utf8Length (b : Nat) : Nat :=
  if b < 0x80 then 1
  else if b >>> 5 == 0b110 then 2
  else if b >>> 4 == 0b1110 then 3
  else if b >>> 3 == 0b11110 then 4
  else 0

def utf8Char (bs : List UInt8) : Char :=
  match bs.map UInt8.toNat with
  | [a] => Char.ofNat a
  | [a, b] => Char.ofNat (((a &&& 0x1F) <<< 6) ||| (b &&& 0x3F))
  | [a, b, c] => Char.ofNat (((a &&& 0x0F) <<< 12) ||| ((b &&& 0x3F) <<< 6) ||| (c &&& 0x3F))
  | [a, b, c, d] =>
    Char.ofNat (((a &&& 0x07) <<< 18) ||| ((b &&& 0x3F) <<< 12) ||| ((c &&& 0x3F) <<< 6) ||| (d &&& 0x3F))
  | _ => '?'

/-- The first key in `bs`, and the bytes after it. -/
def decode (bs : List UInt8) : Decoded :=
  match bs with
  | [] => .incomplete
  | b :: rest =>
    let n := b.toNat
    if n == 0x1B then
      match rest with
      | [] => .incomplete
      | c :: rest' =>
        if c.toNat == 0x5B then -- `[`
          match splitCsi rest' with
          | some (params, f, after) => .key (csiKey params (Char.ofNat f.toNat)) after
          | none =>
            -- Unfinished while only parameter bytes have come; anything else is junk.
            if rest'.all fun x => x.toNat ≥ 0x20 && x.toNat ≤ 0x3F then .incomplete
            else .key .ignored ((rest'.dropWhile fun x => x.toNat ≥ 0x20 && x.toNat ≤ 0x3F).drop 1)
        else if c.toNat == 0x4F then -- `O`, as some terminals send Home, End and arrows
          match rest' with
          | [] => .incomplete
          | f :: after => .key (match Char.ofNat f.toNat with
            | 'A' => .up | 'B' => .down | 'C' => .right | 'D' => .left
            | 'H' => .home | 'F' => .end_ | _ => .ignored) after
        else .key .ignored rest' -- Alt and a key: nothing uses it
    else if n == 0x0D || n == 0x0A then .key .enter rest
    else if n == 0x7F || n == 0x08 then .key .backspace rest
    else if n < 0x20 then .key (.ctrl (Char.ofNat (n + 0x60))) rest
    else
      let len := utf8Length n
      if len == 0 then .key .ignored rest
      else if bs.length < len then .incomplete
      else .key (.char (utf8Char (bs.take len))) (bs.drop len)

end Cli
