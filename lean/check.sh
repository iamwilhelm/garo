#!/usr/bin/env bash
# Build the Garo reference interpreter and run every check.
# NOTE: four independent checks, because each catches what the others cannot:
# the example tables pin absolute meaning (닫 is sum, ㅏ is the last axis), the
# laws catch two paths that should agree but don't, the decoder diff catches
# drift between this lattice registry and tools/verify-syllable.py, and the sum
# check compares the exact Float sum with Python's independent math.fsum. The
# cells table (garo cells) is every minted syllable's core term: duplicates
# fail, and cells.txt makes any change to a syllable's meaning a reviewed diff.
# The type sweep (garo types) runs every minted cell against the static type
# rule in Garo/Types.lean: a result must have the type the rule gives, and the
# rule must reject exactly what evaluation refuses as a type error.
# signatures.txt is the §18 index, printed from that rule by probing it: a
# change to any cell's type is a reviewed diff, and the spec's §18 is a copy.
# The REPL's checks (garo repl-check) drive its pure core with scripted keys
# and clicks and read the screen as text.
# `lake build` also checks the theorems in Garo/Proofs/ (the fold and sort
# kernels' §6 laws per element type, §6.3's fusion laws about eachUnit, and
# §6.8's join laws, §6.5's shape laws, fusion on lanes, rows and groups,
# §6.1's mean idempotence, §6.7's partition laws, §6.8's row counts, and
# §6.11's dispatch laws, on value groups and on a table's rows, and §4.8's
# keyed-arm coverage and Option literal, §6.10's incrementalization laws, and
# the set operations' laws, and composed sorts by key, and the pivot round trips,
# and the anti, index-pair and predicate joins, and the structure and delta laws,
# and the spot-checked laws proved so far, and Float sums made of sums, and Float order,
# sorting, max and min and set rows, and the decoder):
# a change that breaks one fails the build.
# GARO=<path> runs every check against another build of this interpreter, such as
# ../runtime's (./build.py native), which links our C runtime in place of Lean's.
set -euo pipefail
garo=${GARO:+$(cd "$(dirname "$GARO")" && pwd)/$(basename "$GARO")}
cd "$(dirname "$0")"
lake build
garo=${garo:-.lake/build/bin/garo}
status=0
"$garo" examples examples/*.md || status=1
"$garo" laws || status=1
if diff <("$garo" decode-all) <(python3 ../tools/dump-syllables.py) > /dev/null; then
  echo "PASS decoder agrees with tools/verify-syllable.py on all 11172 syllables"
else
  echo "FAIL decoder and tools/verify-syllable.py disagree (diff the two decode-all outputs)"
  status=1
fi
"$garo" sums | python3 ../tools/check-sums.py || status=1
"$garo" quotients | python3 ../tools/check-quotients.py || status=1
"$garo" schemas || status=1
"$garo" types || status=1
"$garo" repl-check || status=1
if [ -n "${GARO:-}" ]; then
  # Both builds must exit 0 and print the same, nonempty output: two empty outputs would
  # compare equal, and a build that prints everything and then fails is broken too.
  if expected=$(.lake/build/bin/garo runtime-check) && actual=$("$garo" runtime-check) \
      && [ -n "$expected" ] && [ "$expected" = "$actual" ]; then
    echo "PASS runtime-check: $(printf '%s\n' "$actual" | wc -l | tr -d ' ') big-number and string results match Lean's runtime"
  else
    echo "FAIL runtime-check failed, printed nothing, or differs from Lean's runtime: diff the two builds' garo runtime-check"
    status=1
  fi
fi
if "$garo" cells > /dev/null; then
  echo "PASS no two minted cells desugar to the same core term"
else
  "$garo" cells | grep DUPLICATE
  status=1
fi
if diff <("$garo" cells) cells.txt > /dev/null; then
  echo "PASS every cell's core term matches the reviewed table cells.txt"
else
  echo "FAIL a cell's meaning changed: run 'garo cells > cells.txt' and review the diff"
  status=1
fi
if diff <("$garo" signatures) signatures.txt > /dev/null; then
  echo "PASS every cell's signature matches the reviewed index signatures.txt (spec §18)"
else
  echo "FAIL a cell's type changed: run 'garo signatures > signatures.txt', review the diff, and update spec §18"
  status=1
fi
if diff <(awk '/^\| syllable \| coordinate/{on=1} on && /^$/{exit} on' ../documentation/spec.md) signatures.txt > /dev/null; then
  echo "PASS the spec mirror's §18 is signatures.txt"
else
  echo "FAIL the spec's §18 differs from signatures.txt: copy the table into the SnS spec, then replay the mirror"
  status=1
fi
exit $status
