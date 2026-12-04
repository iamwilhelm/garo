/*
Arbitrary-precision Nat and Int: the "big" halves of lean.h's arithmetic.

lean.h handles numbers that fit a boxed scalar inline and calls these functions when an
operand is a big number or a result overflows. Behavior follows Lean v4.36.0's
src/runtime/object.cpp (Nat and Int sections) with its GMP-backed mpz (src/runtime/mpz.cpp),
which is what native Lean runs.

Representation. A big number is a LeanMPZ object: a sign and a magnitude of 32-bit limbs,
least significant first, with no leading zero limb. lean.h never looks inside it, so the layout
is this file's alone.

NOTE: every result is normalized. A Nat that fits a scalar (≤ LEAN_MAX_SMALL_NAT) is boxed and
an Int in [LEAN_MIN_SMALL_INT, LEAN_MAX_SMALL_INT] is boxed; only values outside those ranges are
big. lean.h relies on this: it compares two scalars by pointer and assumes a scalar never equals
a big number. Lean's runtime skips the check where a caller's precondition already guarantees a
big result; normalizing everywhere costs a comparison and removes the precondition.

NOTE: 32-bit limbs keep every intermediate product in uint64_t on both targets; WebAssembly's
32-bit pointers make many more values big (an Int beyond ±2^30), so this path runs often there.
*/
#include "garort.h"

#include <limits.h>
#include <stdlib.h>
#include <string.h>

typedef uint32_t limb;
typedef uint64_t dlimb;

typedef struct {
  lean_object m_header;
  int m_sign;    /* 1 or -1; a big number is never zero */
  size_t m_size; /* limbs, at least 1 */
  limb m_limbs[];
} garo_mpz;

static inline garo_mpz *to_mpz(b_lean_obj_arg o) { return (garo_mpz *)o; }

/* A number being computed with. `d` points into `buf` for a scalar's limbs, into a LeanMPZ for
   a view of an object, or to the heap when `owned`. NOTE: never copied by value, since `d` may
   point into its own `buf`. */
typedef struct {
  int sign; /* -1, 0 or 1 */
  size_t n; /* limbs in use; 0 exactly when sign is 0 */
  limb *d;
  limb buf[2];
  int owned;
} big;

static void big_free(big *b) {
  if (b->owned) free(b->d);
  b->owned = 0;
}

static void big_set_u64(big *b, uint64_t v) {
  b->d = b->buf;
  b->owned = 0;
  b->buf[0] = (limb)v;
  b->buf[1] = (limb)(v >> 32);
  b->n = b->buf[1] ? 2 : (b->buf[0] ? 1 : 0);
  b->sign = b->n ? 1 : 0;
}

static void big_set_i64(big *b, int64_t v) {
  big_set_u64(b, v < 0 ? (uint64_t)0 - (uint64_t)v : (uint64_t)v);
  if (v < 0) b->sign = -1;
}

/* An empty number with room for `cap` limbs, zeroed. */
static void big_alloc(big *b, size_t cap) {
  b->d = (limb *)calloc(cap ? cap : 1, sizeof(limb));
  if (b->d == NULL) lean_internal_panic_out_of_memory();
  b->owned = 1;
  b->n = 0;
  b->sign = 0;
}

static void big_trim(big *b) {
  while (b->n && b->d[b->n - 1] == 0) b->n--;
  if (b->n == 0) b->sign = 0;
}

static void view_nat(big *b, b_lean_obj_arg o) {
  if (lean_is_scalar(o)) {
    big_set_u64(b, lean_unbox(o));
    return;
  }
  garo_mpz *m = to_mpz(o);
  b->sign = m->m_sign;
  b->n = m->m_size;
  b->d = m->m_limbs;
  b->owned = 0;
}

static void view_int(big *b, b_lean_obj_arg o) {
  if (lean_is_scalar(o)) {
    big_set_i64(b, lean_scalar_to_int64(o));
    return;
  }
  view_nat(b, o);
}

static lean_object *mpz_alloc(int sign, limb const *d, size_t n) {
  garo_mpz *m = (garo_mpz *)lean_alloc_small_object(sizeof(garo_mpz) + n * sizeof(limb));
  lean_set_st_header((lean_object *)m, LeanMPZ, 0);
  m->m_sign = sign;
  m->m_size = n;
  memcpy(m->m_limbs, d, n * sizeof(limb));
  return (lean_object *)m;
}

static int fits_u64(big const *b, uint64_t *out) {
  if (b->n > 2) return 0;
  *out = (b->n > 0 ? b->d[0] : 0) | ((uint64_t)(b->n > 1 ? b->d[1] : 0) << 32);
  return 1;
}

/* The Nat that `b` holds (not negative), as a scalar when it fits. Frees `b`. */
static lean_object *to_nat(big *b) {
  big_trim(b);
  lean_object *r;
  uint64_t v;
  if (b->sign < 0)
    r = lean_box(0);
  else if (fits_u64(b, &v) && v <= LEAN_MAX_SMALL_NAT)
    r = lean_box((size_t)v);
  else
    r = mpz_alloc(1, b->d, b->n);
  big_free(b);
  return r;
}

/* The Int that `b` holds, as a scalar when it fits. Frees `b`. */
static lean_object *to_int(big *b) {
  big_trim(b);
  lean_object *r = NULL;
  uint64_t v;
  if (fits_u64(b, &v) && v <= (uint64_t)INT64_MAX) {
    int64_t s = b->sign < 0 ? -(int64_t)v : (int64_t)v;
    if ((int64_t)LEAN_MIN_SMALL_INT <= s && s <= (int64_t)LEAN_MAX_SMALL_INT) r = lean_box((unsigned)(int)s);
  }
  if (r == NULL) r = mpz_alloc(b->sign, b->d, b->n);
  big_free(b);
  return r;
}

/* Magnitudes: limb arrays, least significant first. */

static int mag_cmp(limb const *a, size_t an, limb const *b, size_t bn) {
  if (an != bn) return an < bn ? -1 : 1;
  for (size_t i = an; i-- > 0;) {
    if (a[i] != b[i]) return a[i] < b[i] ? -1 : 1;
  }
  return 0;
}

/* out (room for max(an, bn) + 1) = a + b; returns the limbs written. */
static size_t mag_add(limb const *a, size_t an, limb const *b, size_t bn, limb *out) {
  if (an < bn) {
    limb const *t = a; a = b; b = t;
    size_t tn = an; an = bn; bn = tn;
  }
  dlimb carry = 0;
  size_t i = 0;
  for (; i < bn; i++) {
    carry += (dlimb)a[i] + b[i];
    out[i] = (limb)carry;
    carry >>= 32;
  }
  for (; i < an; i++) {
    carry += a[i];
    out[i] = (limb)carry;
    carry >>= 32;
  }
  out[an] = (limb)carry;
  return an + 1;
}

/* out (room for an) = a - b, where a ≥ b; returns the limbs written. */
static size_t mag_sub(limb const *a, size_t an, limb const *b, size_t bn, limb *out) {
  dlimb borrow = 0;
  size_t i = 0;
  for (; i < bn; i++) {
    dlimb t = (dlimb)a[i] - b[i] - borrow;
    out[i] = (limb)t;
    borrow = (t >> 63) & 1;
  }
  for (; i < an; i++) {
    dlimb t = (dlimb)a[i] - borrow;
    out[i] = (limb)t;
    borrow = (t >> 63) & 1;
  }
  return an;
}

/* out (an + bn limbs, zeroed) = a * b. */
static void mag_mul(limb const *a, size_t an, limb const *b, size_t bn, limb *out) {
  for (size_t i = 0; i < an; i++) {
    dlimb carry = 0;
    for (size_t j = 0; j < bn; j++) {
      carry += (dlimb)a[i] * b[j] + out[i + j];
      out[i + j] = (limb)carry;
      carry >>= 32;
    }
    out[i + bn] = (limb)carry;
  }
}

/* q (an - bn + 1 limbs) and r (bn limbs) from a = q*b + r, where an ≥ bn and b's top limb is
   nonzero. Knuth's algorithm D (TAOCP vol. 2, 4.3.1), as in Hacker's Delight's divmnu. */
static void mag_divmod(limb const *a, size_t an, limb const *b, size_t bn, limb *q, limb *r) {
  if (bn == 1) {
    dlimb rem = 0;
    for (size_t i = an; i-- > 0;) {
      dlimb cur = (rem << 32) | a[i];
      q[i] = (limb)(cur / b[0]);
      rem = cur % b[0];
    }
    r[0] = (limb)rem;
    return;
  }
  /* Normalize so the divisor's top bit is set; then each quotient digit estimate is at most
     two too large. */
  unsigned s = (unsigned)__builtin_clz(b[bn - 1]);
  limb *vn = (limb *)malloc(bn * sizeof(limb));
  limb *un = (limb *)malloc((an + 1) * sizeof(limb));
  if (vn == NULL || un == NULL) lean_internal_panic_out_of_memory();
  for (size_t i = bn - 1; i > 0; i--) vn[i] = (b[i] << s) | (limb)((dlimb)b[i - 1] >> (32 - s));
  vn[0] = b[0] << s;
  un[an] = (limb)((dlimb)a[an - 1] >> (32 - s));
  for (size_t i = an - 1; i > 0; i--) un[i] = (a[i] << s) | (limb)((dlimb)a[i - 1] >> (32 - s));
  un[0] = a[0] << s;

  dlimb const base = (dlimb)1 << 32;
  for (size_t j = an - bn + 1; j-- > 0;) {
    dlimb num = ((dlimb)un[j + bn] << 32) | un[j + bn - 1];
    dlimb qhat = num / vn[bn - 1];
    dlimb rhat = num % vn[bn - 1];
    while (qhat >= base || qhat * vn[bn - 2] > ((rhat << 32) | un[j + bn - 2])) {
      qhat--;
      rhat += vn[bn - 1];
      if (rhat >= base) break;
    }
    /* Multiply and subtract qhat * vn from un[j .. j + bn]. */
    int64_t k = 0, t;
    for (size_t i = 0; i < bn; i++) {
      dlimb p = qhat * vn[i];
      t = (int64_t)un[i + j] - k - (int64_t)(p & 0xffffffffu);
      un[i + j] = (limb)t;
      k = (int64_t)(p >> 32) - (t >> 32);
    }
    t = (int64_t)un[j + bn] - k;
    un[j + bn] = (limb)t;
    q[j] = (limb)qhat;
    if (t < 0) {
      /* The estimate was one too large: add the divisor back. */
      q[j]--;
      dlimb carry = 0;
      for (size_t i = 0; i < bn; i++) {
        carry += (dlimb)un[i + j] + vn[i];
        un[i + j] = (limb)carry;
        carry >>= 32;
      }
      un[j + bn] += (limb)carry;
    }
  }
  for (size_t i = 0; i + 1 < bn; i++) r[i] = (un[i] >> s) | (limb)((dlimb)un[i + 1] << (32 - s));
  r[bn - 1] = un[bn - 1] >> s;
  free(vn);
  free(un);
}

/* Signed arithmetic on `big`s. Each result is freshly allocated. */

static void big_copy(big *r, big const *a, int sign) {
  big_alloc(r, a->n);
  memcpy(r->d, a->d, a->n * sizeof(limb));
  r->n = a->n;
  r->sign = a->n ? sign : 0;
}

/* r = a + sgn * b, sgn being 1 or -1. */
static void big_add(big *r, big const *a, big const *b, int sgn) {
  int bs = b->sign * sgn;
  if (b->sign == 0) {
    big_copy(r, a, a->sign);
    return;
  }
  if (a->sign == 0) {
    big_copy(r, b, bs);
    return;
  }
  big_alloc(r, (a->n > b->n ? a->n : b->n) + 1);
  if (a->sign == bs) {
    r->n = mag_add(a->d, a->n, b->d, b->n, r->d);
    r->sign = bs;
  } else if (mag_cmp(a->d, a->n, b->d, b->n) >= 0) {
    r->n = mag_sub(a->d, a->n, b->d, b->n, r->d);
    r->sign = a->sign;
  } else {
    r->n = mag_sub(b->d, b->n, a->d, a->n, r->d);
    r->sign = bs;
  }
  big_trim(r);
}

static void big_mul(big *r, big const *a, big const *b) {
  big_alloc(r, a->n + b->n);
  if (a->sign == 0 || b->sign == 0) return;
  mag_mul(a->d, a->n, b->d, b->n, r->d);
  r->n = a->n + b->n;
  r->sign = a->sign * b->sign;
  big_trim(r);
}

/* Truncating division: q = a / b rounded toward zero, r = a - q*b (sign of a). b ≠ 0. */
static void big_tdivmod(big *q, big *r, big const *a, big const *b) {
  if (mag_cmp(a->d, a->n, b->d, b->n) < 0) {
    big_alloc(q, 1);
    big_copy(r, a, a->sign);
    return;
  }
  big_alloc(q, a->n - b->n + 1);
  big_alloc(r, b->n);
  mag_divmod(a->d, a->n, b->d, b->n, q->d, r->d);
  q->n = a->n - b->n + 1;
  q->sign = a->sign * b->sign;
  r->n = b->n;
  r->sign = a->sign;
  big_trim(q);
  big_trim(r);
}

static int big_cmp(big const *a, big const *b) {
  if (a->sign != b->sign) return a->sign < b->sign ? -1 : 1;
  int c = mag_cmp(a->d, a->n, b->d, b->n);
  return a->sign < 0 ? -c : c;
}

static size_t big_log2(big const *b) {
  if (b->sign <= 0) return 0;
  return (b->n - 1) * 32 + (31 - (size_t)__builtin_clz(b->d[b->n - 1]));
}

/* The low 64 bits of the two's complement of b. */
static uint64_t big_low64(big const *b) {
  uint64_t v = (b->n > 0 ? b->d[0] : 0) | ((uint64_t)(b->n > 1 ? b->d[1] : 0) << 32);
  return b->sign < 0 ? (uint64_t)0 - v : v;
}

/* Nat */

lean_object *lean_nat_big_succ(lean_object *a) {
  big x, one, r;
  view_nat(&x, a);
  big_set_u64(&one, 1);
  big_add(&r, &x, &one, 1);
  return to_nat(&r);
}

lean_object *lean_nat_big_add(lean_object *a1, lean_object *a2) {
  big x, y, r;
  view_nat(&x, a1);
  view_nat(&y, a2);
  big_add(&r, &x, &y, 1);
  return to_nat(&r);
}

lean_object *lean_nat_big_sub(lean_object *a1, lean_object *a2) {
  big x, y, r;
  view_nat(&x, a1);
  view_nat(&y, a2);
  if (big_cmp(&x, &y) <= 0) return lean_box(0);
  big_add(&r, &x, &y, -1);
  return to_nat(&r);
}

lean_object *lean_nat_big_mul(lean_object *a1, lean_object *a2) {
  big x, y, r;
  view_nat(&x, a1);
  view_nat(&y, a2);
  big_mul(&r, &x, &y);
  return to_nat(&r);
}

lean_object *lean_nat_overflow_mul(size_t a1, size_t a2) {
  big x, y, r;
  big_set_u64(&x, a1);
  big_set_u64(&y, a2);
  big_mul(&r, &x, &y);
  return to_nat(&r);
}

/* NOTE: division by zero is zero and `mod 0` is the identity, as Lean defines them. */
lean_object *lean_nat_big_div(lean_object *a1, lean_object *a2) {
  big x, y, q, r;
  view_nat(&x, a1);
  view_nat(&y, a2);
  if (y.sign == 0) return lean_box(0);
  big_tdivmod(&q, &r, &x, &y);
  big_free(&r);
  return to_nat(&q);
}

lean_object *lean_nat_big_mod(lean_object *a1, lean_object *a2) {
  big x, y, q, r;
  view_nat(&x, a1);
  view_nat(&y, a2);
  if (y.sign == 0) {
    lean_inc(a1);
    return a1;
  }
  big_tdivmod(&q, &r, &x, &y);
  big_free(&q);
  return to_nat(&r);
}

bool lean_nat_big_eq(lean_object *a1, lean_object *a2) {
  big x, y;
  view_nat(&x, a1);
  view_nat(&y, a2);
  return big_cmp(&x, &y) == 0;
}

bool lean_nat_big_le(lean_object *a1, lean_object *a2) {
  big x, y;
  view_nat(&x, a1);
  view_nat(&y, a2);
  return big_cmp(&x, &y) <= 0;
}

bool lean_nat_big_lt(lean_object *a1, lean_object *a2) {
  big x, y;
  view_nat(&x, a1);
  view_nat(&y, a2);
  return big_cmp(&x, &y) < 0;
}

lean_object *lean_nat_big_land(lean_object *a1, lean_object *a2) {
  big x, y, r;
  view_nat(&x, a1);
  view_nat(&y, a2);
  size_t n = x.n < y.n ? x.n : y.n;
  big_alloc(&r, n);
  for (size_t i = 0; i < n; i++) r.d[i] = x.d[i] & y.d[i];
  r.n = n;
  r.sign = 1;
  return to_nat(&r);
}

lean_object *lean_nat_big_lor(lean_object *a1, lean_object *a2) {
  big x, y, r;
  view_nat(&x, a1);
  view_nat(&y, a2);
  size_t n = x.n > y.n ? x.n : y.n;
  big_alloc(&r, n);
  for (size_t i = 0; i < n; i++) r.d[i] = (i < x.n ? x.d[i] : 0) | (i < y.n ? y.d[i] : 0);
  r.n = n;
  r.sign = 1;
  return to_nat(&r);
}

/* Shifts. Lean panics on a shift amount that does not fit an unsigned int, except where the
   answer is zero anyway. */

lean_obj_res lean_nat_shiftl(b_lean_obj_arg a1, b_lean_obj_arg a2) {
  if (lean_is_scalar(a1) && lean_unbox(a1) == 0) return lean_box(0);
  if (!lean_is_scalar(a2) || lean_unbox(a2) > UINT_MAX) lean_internal_panic("Nat.shiftl exponent is too big");
  big x, r;
  view_nat(&x, a1);
  size_t k = lean_unbox(a2), w = k / 32;
  unsigned s = k % 32;
  big_alloc(&r, x.n + w + 1);
  limb carry = 0;
  for (size_t i = 0; i < x.n; i++) {
    r.d[w + i] = (x.d[i] << s) | carry;
    carry = (limb)((dlimb)x.d[i] >> (32 - s));
  }
  r.d[w + x.n] = carry;
  r.n = x.n + w + 1;
  r.sign = 1;
  return to_nat(&r);
}

lean_obj_res lean_nat_big_shiftr(b_lean_obj_arg a1, b_lean_obj_arg a2) {
  if (!lean_is_scalar(a2)) return lean_box(0);
  big x, r;
  view_nat(&x, a1);
  size_t k = lean_unbox(a2);
  if (k > UINT_MAX) {
    if (big_log2(&x) >= k) lean_internal_panic("Nat.shiftr exponent is too big");
    return lean_box(0);
  }
  size_t w = k / 32;
  unsigned s = k % 32;
  if (w >= x.n) return lean_box(0);
  size_t n = x.n - w;
  big_alloc(&r, n);
  for (size_t i = 0; i < n; i++) {
    dlimb hi = i + 1 < n ? x.d[w + i + 1] : 0;
    r.d[i] = (x.d[w + i] >> s) | (limb)(hi << (32 - s));
  }
  r.n = n;
  r.sign = 1;
  return to_nat(&r);
}

lean_obj_res lean_nat_pow(b_lean_obj_arg a1, b_lean_obj_arg a2) {
  if (!lean_is_scalar(a2) || lean_unbox(a2) > UINT_MAX) {
    if (lean_is_scalar(a1) && lean_unbox(a1) <= 1) return lean_box(lean_unbox(a1));
    lean_internal_panic("Nat.pow exponent is too big");
  }
  size_t e = lean_unbox(a2);
  big x, base, acc;
  view_nat(&x, a1);
  big_copy(&base, &x, x.sign); /* own the base, since squaring replaces it */
  big_alloc(&acc, 1);
  acc.d[0] = 1;
  acc.n = 1;
  acc.sign = 1;
  /* NOTE: assigning one `big` to another is safe here only because big_mul's results are
     always heap-owned, never pointing into their own `buf`. */
  while (e) {
    big t;
    if (e & 1) {
      big_mul(&t, &acc, &base);
      big_free(&acc);
      acc = t;
    }
    e >>= 1;
    if (e) {
      big_mul(&t, &base, &base);
      big_free(&base);
      base = t;
    }
  }
  big_free(&base);
  return to_nat(&acc);
}

lean_obj_res lean_nat_log2(b_lean_obj_arg a) {
  if (lean_is_scalar(a)) {
    size_t n = lean_unbox(a), r = 0;
    while (n >= 2) {
      r++;
      n /= 2;
    }
    return lean_box(r);
  }
  big x;
  view_nat(&x, a);
  return lean_box(big_log2(&x));
}

/* A decimal literal too large for a scalar; the compiler emits these. */
lean_obj_res lean_cstr_to_nat(char const *s) {
  size_t len = strlen(s);
  big r;
  big_alloc(&r, len / 9 + 2);
  r.sign = 1;
  for (size_t i = 0; i < len;) {
    limb chunk = 0, mult = 1;
    for (int k = 0; k < 9 && i < len; k++, i++) {
      chunk = chunk * 10 + (limb)(s[i] - '0');
      mult *= 10;
    }
    dlimb carry = chunk;
    for (size_t j = 0; j < r.n; j++) {
      carry += (dlimb)r.d[j] * mult;
      r.d[j] = (limb)carry;
      carry >>= 32;
    }
    if (carry) r.d[r.n++] = (limb)carry;
  }
  return to_nat(&r);
}

lean_obj_res lean_big_usize_to_nat(size_t n) {
  big r;
  big_set_u64(&r, n);
  return to_nat(&r);
}

lean_obj_res lean_big_uint64_to_nat(uint64_t n) {
  big r;
  big_set_u64(&r, n);
  return to_nat(&r);
}

/* Fixed-width conversions wrap: the low bits of the number (mpz.cpp: mod8 … mod64). */

uint8_t lean_uint8_of_big_nat(b_lean_obj_arg a) {
  big x;
  view_nat(&x, a);
  return (uint8_t)big_low64(&x);
}

uint16_t lean_uint16_of_big_nat(b_lean_obj_arg a) {
  big x;
  view_nat(&x, a);
  return (uint16_t)big_low64(&x);
}

uint32_t lean_uint32_of_big_nat(b_lean_obj_arg a) {
  big x;
  view_nat(&x, a);
  return (uint32_t)big_low64(&x);
}

uint64_t lean_uint64_of_big_nat(b_lean_obj_arg a) {
  big x;
  view_nat(&x, a);
  return big_low64(&x);
}

size_t lean_usize_of_big_nat(b_lean_obj_arg a) {
  big x;
  view_nat(&x, a);
  return (size_t)big_low64(&x);
}

/* Int */

lean_object *lean_big_int_to_int(int n) {
  big r;
  big_set_i64(&r, n);
  return to_int(&r);
}

lean_object *lean_big_size_t_to_int(size_t n) {
  big r;
  big_set_u64(&r, n);
  return to_int(&r);
}

lean_object *lean_big_int64_to_int(int64_t n) {
  big r;
  big_set_i64(&r, n);
  return to_int(&r);
}

/* Int.toNat on a big Int the caller knows is not negative. Consumes `a`. */
lean_obj_res lean_big_int_to_nat(lean_obj_arg a) {
  big x, r;
  view_int(&x, a);
  big_copy(&r, &x, x.sign);
  lean_dec(a);
  return to_nat(&r);
}

lean_object *lean_int_big_neg(lean_object *a) {
  big x, r;
  view_int(&x, a);
  big_copy(&r, &x, -x.sign);
  return to_int(&r);
}

lean_object *lean_int_big_add(lean_object *a1, lean_object *a2) {
  big x, y, r;
  view_int(&x, a1);
  view_int(&y, a2);
  big_add(&r, &x, &y, 1);
  return to_int(&r);
}

lean_object *lean_int_big_sub(lean_object *a1, lean_object *a2) {
  big x, y, r;
  view_int(&x, a1);
  view_int(&y, a2);
  big_add(&r, &x, &y, -1);
  return to_int(&r);
}

lean_object *lean_int_big_mul(lean_object *a1, lean_object *a2) {
  big x, y, r;
  view_int(&x, a1);
  view_int(&y, a2);
  big_mul(&r, &x, &y);
  return to_int(&r);
}

/* Euclidean division (mpz.cpp: ediv, emod): the remainder is never negative. Division by zero
   is zero, and `emod 0` is the identity. */

lean_object *lean_int_big_ediv(lean_object *a1, lean_object *a2) {
  big x, y, q, r;
  view_int(&x, a1);
  view_int(&y, a2);
  if (y.sign == 0) return lean_box(0);
  big_tdivmod(&q, &r, &x, &y);
  if (r.sign < 0) {
    big one, q2;
    big_set_u64(&one, 1);
    big_add(&q2, &q, &one, y.sign > 0 ? -1 : 1);
    big_free(&q);
    big_free(&r);
    return to_int(&q2);
  }
  big_free(&r);
  return to_int(&q);
}

lean_object *lean_int_big_emod(lean_object *a1, lean_object *a2) {
  big x, y, q, r;
  view_int(&x, a1);
  view_int(&y, a2);
  if (y.sign == 0) {
    lean_inc(a1);
    return a1;
  }
  big_tdivmod(&q, &r, &x, &y);
  big_free(&q);
  if (r.sign < 0) {
    big r2;
    big_add(&r2, &r, &y, y.sign > 0 ? 1 : -1);
    big_free(&r);
    return to_int(&r2);
  }
  return to_int(&r);
}

bool lean_int_big_eq(lean_object *a1, lean_object *a2) {
  big x, y;
  view_int(&x, a1);
  view_int(&y, a2);
  return big_cmp(&x, &y) == 0;
}

bool lean_int_big_le(lean_object *a1, lean_object *a2) {
  big x, y;
  view_int(&x, a1);
  view_int(&y, a2);
  return big_cmp(&x, &y) <= 0;
}

bool lean_int_big_lt(lean_object *a1, lean_object *a2) {
  big x, y;
  view_int(&x, a1);
  view_int(&y, a2);
  return big_cmp(&x, &y) < 0;
}

/* IntN conversions wrap as two's complement (mpz.cpp: smod32, smod64). */

int32_t lean_int32_of_big_int(b_lean_obj_arg a) {
  big x;
  view_int(&x, a);
  return (int32_t)(uint32_t)big_low64(&x);
}

int64_t lean_int64_of_big_int(b_lean_obj_arg a) {
  big x;
  view_int(&x, a);
  return (int64_t)big_low64(&x);
}

ptrdiff_t lean_isize_of_big_int(b_lean_obj_arg a) {
  big x;
  view_int(&x, a);
  return (ptrdiff_t)(size_t)big_low64(&x);
}
