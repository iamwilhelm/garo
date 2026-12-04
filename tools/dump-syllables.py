#!/usr/bin/env python3
"""Print verify-syllable.py's verdict on every Hangul syllable, one per line.

NOTE: this exists so the Lean decoder (lean/: `garo decode-all`) can be diffed
against the verifier, the one other implementation of the lattice registry.
Two registries that must agree are a drift risk; the diff makes drift a test
failure instead of a silent mis-mint. Format per line:
syllable, initial, vowel, final (- when none), family (- when none), valid (1/0).
"""

import importlib.util
import pathlib

HERE = pathlib.Path( __file__ ).resolve().parent


def load_verifier():
    """Import verify-syllable.py, whose hyphenated name blocks a plain import."""
    spec = importlib.util.spec_from_file_location( "verify_syllable", HERE / "verify-syllable.py" )
    module = importlib.util.module_from_spec( spec )
    spec.loader.exec_module( module )
    return module


def main() -> None:
    vs = load_verifier()
    for code in range( 11172 ):
        ch = chr( vs.BASE + code )
        l, v, t = vs.decompose( ch )
        family = vs.FAMILIES.get( l, "-" )
        valid = l in vs.FAMILIES and v in vs.FLOWS and t in vs.QUALITIES
        print( f"{ch}\t{l}\t{v}\t{t or '-'}\t{family}\t{1 if valid else 0}" )


if __name__ == "__main__":
    main()
