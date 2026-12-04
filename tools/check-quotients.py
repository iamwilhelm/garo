"""Check the interpreter's Int ÷ Int against Python's int true division.

Reads `garo quotients` output on stdin: each line is x, y and Garo's x ÷ y.
Python's int / int is correctly rounded to the nearest double (and raises
OverflowError past the largest one, where Garo gives ∞), so the two must agree
bit for bit (D45.5, D60.2), signed zeros included. The one mapped difference:
Python gives 0 / -5 as -0.0, and Garo gives an exact zero quotient as 0.0,
since an exact zero has no sign (D60.1, D60.2). Exits 1 on the first
disagreement.
"""

import struct
import sys


def bits(value: float) -> bytes:
    return struct.pack(">d", value)


def main() -> int:
    sys.set_int_max_str_digits(0)  # the pairs run past 10^4300 on purpose
    count = 0
    for line in sys.stdin:
        x, y, result = line.split()
        try:
            expected = 0.0 if int(x) == 0 else int(x) / int(y)
        except OverflowError:
            expected = float("inf") if (int(x) < 0) == (int(y) < 0) else float("-inf")
        got = float(result.replace("∞", "inf"))
        if bits(got) != bits(expected):
            print(f"FAIL {x} ÷ {y}: garo {result}, python {expected!r}")
            return 1
        count += 1
    if count == 0:
        print("FAIL no lines to check: did the garo command run?")
        return 1
    print(f"PASS Int ÷ Int agrees with Python's correctly rounded division on { count } pairs")
    return 0


if __name__ == "__main__":
    sys.exit(main())
