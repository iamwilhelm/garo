"""Check the interpreter's exact Float sums against Python's math.fsum.

Reads `garo sums` output on stdin: each line is the summed elements separated
by spaces, a tab, then Garo's result. math.fsum is an independent exact
summation (Shewchuk's algorithm, rounded once), so the two must agree bit for
bit. Exits 1 on the first disagreement.
"""

import math
import sys


def main() -> int:
    count = 0
    for line in sys.stdin:
        elems, result = line.rstrip("\n").split("\t")
        expected = math.fsum(float(e) for e in elems.split(" "))
        if float(result) != expected:
            print(f"FAIL sum of [{ elems }]: garo {result}, math.fsum {expected!r}")
            return 1
        count += 1
    if count == 0:
        print("FAIL no lines to check: did the garo command run?")
        return 1
    print(f"PASS exact Float sums agree with math.fsum on { count } vectors")
    return 0


if __name__ == "__main__":
    sys.exit(main())
