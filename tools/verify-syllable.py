#!/usr/bin/env python3
"""Hangul syllable decomposition verifier for Garo glyph minting.

NOTE: The standing rule (spec §3.5 rule 0, D39's compositional law) says a
syllable operator's meaning must equal the composition of its parts, and
every mint must be checked here BEFORE it enters the spec — this script
exists because hand-decomposition shipped a wrong-vowel mint once (잦 for
쟂, D21) and nearly shipped a word-pun glyph (채, D39).

Usage:
  verify-syllable.py 샂            # decompose a syllable into L/V/T
  verify-syllable.py ㅅ ㅐ ㅈ      # compose parts into a syllable
  verify-syllable.py ㅅ ㅐ         # compose with no final (bare form)
"""

import sys

BASE = 0xAC00
INITIALS = ["ㄱ", "ㄲ", "ㄴ", "ㄷ", "ㄸ", "ㄹ", "ㅁ", "ㅂ", "ㅃ", "ㅅ",
            "ㅆ", "ㅇ", "ㅈ", "ㅉ", "ㅊ", "ㅋ", "ㅌ", "ㅍ", "ㅎ"]
VOWELS = ["ㅏ", "ㅐ", "ㅑ", "ㅒ", "ㅓ", "ㅔ", "ㅕ", "ㅖ", "ㅗ", "ㅘ",
          "ㅙ", "ㅚ", "ㅛ", "ㅜ", "ㅝ", "ㅞ", "ㅟ", "ㅠ", "ㅡ", "ㅢ", "ㅣ"]
FINALS = ["", "ㄱ", "ㄲ", "ㄳ", "ㄴ", "ㄵ", "ㄶ", "ㄷ", "ㄹ", "ㄺ", "ㄻ",
          "ㄼ", "ㄽ", "ㄾ", "ㄿ", "ㅀ", "ㅁ", "ㅂ", "ㅄ", "ㅅ", "ㅆ",
          "ㅇ", "ㅈ", "ㅊ", "ㅋ", "ㅌ", "ㅍ", "ㅎ"]

# Garo lattice registry (spec §3): which parts carry operator meaning.
FAMILIES = {"ㄱ": "map", "ㄴ": "select", "ㄷ": "reduce", "ㄹ": "scan",
            "ㅁ": "shape", "ㅂ": "lift", "ㅅ": "order", "ㅇ": "ref",
            "ㅈ": "combine", "ㅊ": "group", "ㅌ": "generate", "ㅎ": "local"}
FLOWS = {"ㅣ": "elementwise", "ㅡ": "whole", "ㅏ": "trailing", "ㅓ": "leading",
         "ㅗ": "outer", "ㅜ": "inner", "ㅐ": "keyed(dyadic)",
         "ㅔ": "grouped(monadic)", "ㅢ": "ranked(DEFERRED §8, D35)"}
QUALITIES = {"": "bare(open: takes function operand)", "ㄱ": "toward-greater",
             "ㄴ": "toward-lesser", "ㄷ": "additive", "ㄹ": "multiplicative",
             "ㅁ": "cardinality/exact", "ㅅ": "flip", "ㅇ": "balanced/normalized",
             "ㅈ": "index/position", "ㅍ": "absence-aware/over-the-present (D42)"}


def decompose(ch):
    code = ord(ch) - BASE
    if not (0 <= code < 11172):
        sys.exit(f"NOT a Hangul syllable: {ch}")
    l, v, t = code // 588, (code % 588) // 28, code % 28
    return INITIALS[l], VOWELS[v], FINALS[t]


def compose(l, v, t=""):
    return chr(BASE + (INITIALS.index(l) * 21 + VOWELS.index(v)) * 28
               + FINALS.index(t))


def report(l, v, t, ch):
    fam = FAMILIES.get(l, f"NOT A FAMILY ({l})")
    flow = FLOWS.get(v, f"NOT A LATTICE VOWEL ({v})")
    qual = QUALITIES.get(t, f"NOT A QUALITY FINAL ({t})")
    ok = l in FAMILIES and v in FLOWS and t in QUALITIES
    print(f"{ch}  =  {l} + {v}" + (f" + {t}" if t else " (no final)"))
    print(f"   family:  {fam}")
    print(f"   flow:    {flow}")
    print(f"   quality: {qual}")
    print(f"   lattice: {'VALID coordinATES' if ok else '*** INVALID — not mintable ***'}")


if __name__ == "__main__":
    args = sys.argv[1:]
    if len(args) == 1 and len(args[0]) == 1 and ord(args[0]) >= BASE:
        l, v, t = decompose(args[0])
        report(l, v, t, args[0])
    elif len(args) in (2, 3):
        l, v = args[0], args[1]
        t = args[2] if len(args) == 3 else ""
        ch = compose(l, v, t)
        report(l, v, t, ch)
    else:
        sys.exit(__doc__)
