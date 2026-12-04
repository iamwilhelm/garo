/*
Strings, UTF-8, and byte arrays (Lean v4.36.0 src/runtime/object.cpp, Strings and ByteArray
sections; src/runtime/utf8.cpp).

A Lean string is UTF-8 with a trailing NUL: m_size counts bytes including the NUL, m_length
counts code points. Positions are byte offsets, and the functions here define what happens at
an offset that is out of range or inside a character: Lean's reference implementation decides
it, and these follow it case by case.
*/
#include "garort.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

/* Validation and encoding (utf8.cpp) */

/* Whether one well-formed code point starts at s[*pos]; advances *pos past it if so. */
static int validate_one(uint8_t const *s, size_t size, size_t *pos) {
  unsigned c = s[*pos];
  if ((c & 0x80) == 0) {
    *pos += 1;
  } else if ((c & 0xe0) == 0xc0) {
    if (*pos + 1 >= size) return 0;
    unsigned c1 = s[*pos + 1];
    if ((c1 & 0xc0) != 0x80) return 0;
    if ((((c & 0x1f) << 6) | (c1 & 0x3f)) < 0x80) return 0;
    *pos += 2;
  } else if ((c & 0xf0) == 0xe0) {
    if (*pos + 2 >= size) return 0;
    unsigned c1 = s[*pos + 1], c2 = s[*pos + 2];
    if ((c1 & 0xc0) != 0x80 || (c2 & 0xc0) != 0x80) return 0;
    unsigned r = ((c & 0x0f) << 12) | ((c1 & 0x3f) << 6) | (c2 & 0x3f);
    if (r < 0x800 || (r >= 0xd800 && r <= 0xdfff)) return 0;
    *pos += 3;
  } else if ((c & 0xf8) == 0xf0) {
    if (*pos + 3 >= size) return 0;
    unsigned c1 = s[*pos + 1], c2 = s[*pos + 2], c3 = s[*pos + 3];
    if ((c1 & 0xc0) != 0x80 || (c2 & 0xc0) != 0x80 || (c3 & 0xc0) != 0x80) return 0;
    unsigned r = ((c & 0x07) << 18) | ((c1 & 0x3f) << 12) | ((c2 & 0x3f) << 6) | (c3 & 0x3f);
    if (r < 0x10000 || r > 0x10ffff) return 0;
    *pos += 4;
  } else {
    return 0;
  }
  return 1;
}

/* Validates from *pos, counting code points into *count; stops at the first bad byte. */
static int validate(uint8_t const *s, size_t size, size_t *pos, size_t *count) {
  while (*pos < size) {
    if (!validate_one(s, size, pos)) return 0;
    (*count)++;
  }
  return 1;
}

/* The byte length of the character a first byte starts, or 1 for a byte that starts none. */
static unsigned utf8_size(unsigned char c) {
  if ((c & 0x80) == 0) return 1;
  if ((c & 0xe0) == 0xc0) return 2;
  if ((c & 0xf0) == 0xe0) return 3;
  if ((c & 0xf8) == 0xf0) return 4;
  if ((c & 0xfc) == 0xf8) return 5;
  if ((c & 0xfe) == 0xfc) return 6;
  return 1;
}

static size_t utf8_strlen(char const *s, size_t sz) {
  size_t r = 0;
  for (size_t i = 0; i < sz; i += utf8_size((unsigned char)s[i])) r++;
  return r;
}

static unsigned encode(char *d, unsigned code) {
  if (code < 0x80) {
    d[0] = (char)code;
    return 1;
  }
  if (code < 0x800) {
    d[0] = (char)(0xc0 | (code >> 6));
    d[1] = (char)(0x80 | (code & 0x3f));
    return 2;
  }
  if (code < 0x10000) {
    d[0] = (char)(0xe0 | (code >> 12));
    d[1] = (char)(0x80 | ((code >> 6) & 0x3f));
    d[2] = (char)(0x80 | (code & 0x3f));
    return 3;
  }
  d[0] = (char)(0xf0 | (code >> 18));
  d[1] = (char)(0x80 | ((code >> 12) & 0x3f));
  d[2] = (char)(0x80 | ((code >> 6) & 0x3f));
  d[3] = (char)(0x80 | (code & 0x3f));
  return 4;
}

static int is_first_byte(unsigned char c) {
  return (c & 0x80) == 0 || (c & 0xe0) == 0xc0 || (c & 0xf0) == 0xe0 || (c & 0xf8) == 0xf0;
}

/* Making strings */

lean_object *garort_mk_string_unchecked(char const *s, size_t sz, size_t len) {
  lean_object *r = lean_alloc_string(sz + 1, sz + 1, len);
  memcpy(lean_to_string(r)->m_data, s, sz);
  lean_to_string(r)->m_data[sz] = 0;
  return r;
}

lean_object *garort_mk_string_valid(char const *s, size_t sz) {
  return garort_mk_string_unchecked(s, sz, utf8_strlen(s, sz));
}

/* Invalid input is not rejected: each bad sequence becomes U+FFFD, as Lean's
   lean_mk_string_lossy_recover does. */
lean_obj_res lean_mk_string_from_bytes(char const *s, size_t sz) {
  size_t pos = 0, count = 0;
  if (validate((uint8_t const *)s, sz, &pos, &count)) return garort_mk_string_unchecked(s, sz, count);
  /* At most three replacement bytes stand in for each bad byte. */
  char *out = (char *)malloc(3 * sz + 1);
  if (out == NULL) lean_internal_panic_out_of_memory();
  size_t n = 0, start = 0;
  memcpy(out, s, pos);
  n = pos;
  start = pos;
  while (pos < sz) {
    if (!validate_one((uint8_t const *)s, sz, &pos)) {
      memcpy(out + n, s + start, pos - start);
      n += pos - start;
      n += encode(out + n, 0xfffd);
      do pos++;
      while (pos < sz && (s[pos] & 0xc0) == 0x80);
      start = pos;
    }
    count++;
  }
  memcpy(out + n, s + start, pos - start);
  n += pos - start;
  lean_object *r = garort_mk_string_unchecked(out, n, count);
  free(out);
  return r;
}

lean_obj_res lean_mk_string(char const *s) { return lean_mk_string_from_bytes(s, strlen(s)); }

/* String.mk : List Char → String */
lean_obj_res lean_string_mk(lean_obj_arg cs) {
  size_t n = 0, len = 0;
  for (lean_object *o = cs; !lean_is_scalar(o); o = lean_ctor_get(o, 1)) len++;
  char *buf = (char *)malloc(4 * len + 1);
  if (buf == NULL) lean_internal_panic_out_of_memory();
  for (lean_object *o = cs; !lean_is_scalar(o); o = lean_ctor_get(o, 1)) {
    n += encode(buf + n, lean_unbox_uint32(lean_ctor_get(o, 0)));
  }
  lean_dec(cs);
  lean_object *r = garort_mk_string_unchecked(buf, n, len);
  free(buf);
  return r;
}

lean_obj_res lean_string_of_usize(size_t n) {
  char buf[32];
  int k = snprintf(buf, sizeof buf, "%zu", n);
  return garort_mk_string_unchecked(buf, (size_t)k, (size_t)k);
}

/* Growing */

/* A copy of `s` with capacity `cap`; consumes `s`. */
static lean_object *copy_string(lean_object *s, size_t cap) {
  size_t sz = lean_string_size(s);
  lean_object *r = lean_alloc_string(sz, cap, lean_string_len(s));
  memcpy(lean_to_string(r)->m_data, lean_string_cstr(s), sz);
  lean_dec_ref(s);
  return r;
}

/* An exclusive `s` with room for `extra` more bytes; consumes `s`. */
static lean_object *ensure_capacity(lean_object *s, size_t extra) {
  size_t sz = lean_string_size(s), cap = lean_string_capacity(s);
  if (sz + extra <= cap) return s;
  lean_object *r = lean_alloc_string(sz, cap + sz + extra, lean_string_len(s));
  memcpy(lean_to_string(r)->m_data, lean_string_cstr(s), sz);
  lean_free_object(s);
  return r;
}

/* lean.h's lean_string_push falls back here when `s` is shared or full. */
lean_obj_res lean_string_push_cold(lean_obj_arg s, uint32_t c) {
  size_t sz = lean_string_size(s);
  lean_object *r = lean_is_exclusive(s) ? ensure_capacity(s, 5) : copy_string(s, 2 * (sz + 5));
  return lean_string_push(r, c);
}

lean_obj_res lean_string_append(lean_obj_arg s1, b_lean_obj_arg s2) {
  size_t sz1 = lean_string_size(s1), sz2 = lean_string_size(s2);
  size_t new_sz = sz1 + sz2 - 1, new_len = lean_string_len(s1) + lean_string_len(s2);
  lean_object *r = lean_is_exclusive(s1) ? ensure_capacity(s1, sz2 - 1) : copy_string(s1, 2 * new_sz);
  lean_string_object *o = lean_to_string(r);
  memcpy(o->m_data + sz1 - 1, lean_string_cstr(s2), sz2 - 1);
  o->m_size = new_sz;
  o->m_length = new_len;
  o->m_data[new_sz - 1] = 0;
  return r;
}

/* Comparing */

bool lean_string_eq_cold(b_lean_obj_arg s1, b_lean_obj_arg s2) {
  return memcmp(lean_string_cstr(s1), lean_string_cstr(s2), lean_string_size(s1)) == 0;
}

/* Byte order, which for UTF-8 is code point order. */
static int bytes_cmp(void const *p1, size_t n1, void const *p2, size_t n2) {
  int r = memcmp(p1, p2, n1 < n2 ? n1 : n2);
  if (r != 0) return r < 0 ? -1 : 1;
  return n1 < n2 ? -1 : (n1 > n2 ? 1 : 0);
}

bool lean_string_lt(b_lean_obj_arg s1, b_lean_obj_arg s2) {
  return bytes_cmp(lean_string_cstr(s1), lean_string_size(s1) - 1, lean_string_cstr(s2), lean_string_size(s2) - 1) < 0;
}

/* Ordering's constructors: lt = 0, eq = 1, gt = 2. */
uint8_t lean_string_compare(b_lean_obj_arg s1, b_lean_obj_arg s2) {
  return (uint8_t)(1 + bytes_cmp(lean_string_cstr(s1), lean_string_size(s1) - 1, lean_string_cstr(s2), lean_string_size(s2) - 1));
}

uint8_t lean_string_memcmp(b_lean_obj_arg s1, b_lean_obj_arg s2, b_lean_obj_arg lstart, b_lean_obj_arg rstart, b_lean_obj_arg len) {
  return memcmp(lean_string_cstr(s1) + lean_unbox(lstart), lean_string_cstr(s2) + lean_unbox(rstart), lean_unbox(len)) == 0;
}

/* Positions */

/* The code point at byte i, or 0 if no well-formed one starts there. */
static int get_core(char const *str, size_t size, size_t i, uint32_t *result) {
  unsigned c = (unsigned char)str[i];
  if ((c & 0x80) == 0) {
    *result = c;
    return 1;
  }
  *result = lean_string_utf8_get_fast_cold(str, i, size, (unsigned char)c);
  /* get_fast_cold answers the default character for a malformed sequence; a well-formed
     multi-byte character is never the default, which is ASCII. */
  return *result != lean_char_default_value();
}

uint32_t lean_string_utf8_get_fast_cold(char const *str, size_t i, size_t size, unsigned char c) {
  if ((c & 0xe0) == 0xc0 && i + 1 < size) {
    unsigned c1 = (unsigned char)str[i + 1];
    uint32_t r = ((c & 0x1f) << 6) | (c1 & 0x3f);
    if (r >= 0x80) return r;
  }
  if ((c & 0xf0) == 0xe0 && i + 2 < size) {
    unsigned c1 = (unsigned char)str[i + 1], c2 = (unsigned char)str[i + 2];
    uint32_t r = ((c & 0x0f) << 12) | ((c1 & 0x3f) << 6) | (c2 & 0x3f);
    if (r >= 0x800 && (r < 0xd800 || r > 0xdfff)) return r;
  }
  if ((c & 0xf8) == 0xf0 && i + 3 < size) {
    unsigned c1 = (unsigned char)str[i + 1], c2 = (unsigned char)str[i + 2], c3 = (unsigned char)str[i + 3];
    uint32_t r = ((c & 0x07) << 18) | ((c1 & 0x3f) << 12) | ((c2 & 0x3f) << 6) | (c3 & 0x3f);
    if (r >= 0x10000 && r <= 0x10ffff) return r;
  }
  return lean_char_default_value();
}

/* A position past the end, or one that a Nat too big for a scalar names, gets the default
   character; so does a position inside a character. */
uint32_t lean_string_utf8_get(b_lean_obj_arg s, b_lean_obj_arg i0) {
  if (!lean_is_scalar(i0)) return lean_char_default_value();
  size_t i = lean_unbox(i0), size = lean_string_size(s) - 1;
  if (i >= size) return lean_char_default_value();
  uint32_t r;
  return get_core(lean_string_cstr(s), size, i, &r) ? r : lean_char_default_value();
}

/* next s p = p + (get s p).utf8ByteSize, where an invalid position counts as size 1. */
lean_obj_res lean_string_utf8_next(b_lean_obj_arg s, b_lean_obj_arg i0) {
  if (!lean_is_scalar(i0)) return lean_nat_add(i0, lean_box(1));
  size_t i = lean_unbox(i0), size = lean_string_size(s) - 1;
  if (i >= size) return lean_usize_to_nat(i + 1);
  unsigned c = (unsigned char)lean_string_cstr(s)[i];
  if ((c & 0x80) == 0) return lean_box(i + 1);
  return lean_string_utf8_next_fast_cold(i, (unsigned char)c);
}

lean_obj_res lean_string_utf8_next_fast_cold(size_t i, unsigned char c) {
  if ((c & 0xe0) == 0xc0) return lean_box(i + 2);
  if ((c & 0xf0) == 0xe0) return lean_box(i + 3);
  if ((c & 0xf8) == 0xf0) return lean_box(i + 4);
  return lean_box(i + 1);
}

/* The bytes [b, e). A start that is out of range or inside a character gives ""; an end
   inside a character extends to the end of the string. */
lean_obj_res lean_string_utf8_extract(b_lean_obj_arg s, b_lean_obj_arg b0, b_lean_obj_arg e0) {
  size_t b = lean_is_scalar(b0) ? lean_unbox(b0) : SIZE_MAX;
  size_t e = lean_is_scalar(e0) ? lean_unbox(e0) : SIZE_MAX;
  char const *str = lean_string_cstr(s);
  size_t sz = lean_string_size(s) - 1;
  if (b >= e || b >= sz) return garort_mk_string_unchecked("", 0, 0);
  if (!is_first_byte((unsigned char)str[b])) return garort_mk_string_unchecked("", 0, 0);
  if (e > sz) e = sz;
  if (e < sz && !is_first_byte((unsigned char)str[e])) e = sz;
  return garort_mk_string_valid(str + b, e - b);
}

/* The caller has proved both positions valid. */
lean_object *lean_string_utf8_extract_fast(lean_object *s, lean_object *b0, lean_object *e0) {
  size_t b = lean_unbox(b0), e = lean_unbox(e0);
  if (b >= e) return garort_mk_string_unchecked("", 0, 0);
  return garort_mk_string_valid(lean_string_cstr(s) + b, e - b);
}

/* String.set: the character at byte i replaced by c. A position out of range or inside a
   character leaves the string as it is. Consumes `s`. */
lean_obj_res lean_string_utf8_set(lean_obj_arg s, b_lean_obj_arg i0, uint32_t c) {
  if (!lean_is_scalar(i0)) return s;
  size_t i = lean_unbox(i0), sz = lean_string_size(s) - 1;
  if (i >= sz) return s;
  unsigned char old = (unsigned char)lean_string_cstr(s)[i];
  if (old < 0x80 && c < 0x80) {
    lean_object *r = lean_is_exclusive(s) ? s : copy_string(s, lean_string_capacity(s));
    lean_to_string(r)->m_data[i] = (char)c;
    return r;
  }
  if (!is_first_byte(old)) return s;
  char enc[4];
  unsigned new_n = encode(enc, c), old_n = utf8_size(old);
  if (i + old_n > sz) old_n = (unsigned)(sz - i);
  size_t new_sz = sz - old_n + new_n;
  lean_object *r = lean_alloc_string(new_sz + 1, new_sz + 1, lean_string_len(s));
  char *d = lean_to_string(r)->m_data;
  char const *src = lean_string_cstr(s);
  memcpy(d, src, i);
  memcpy(d + i, enc, new_n);
  memcpy(d + i + new_n, src + i + old_n, sz - i - old_n);
  d[new_sz] = 0;
  lean_dec(s);
  return r;
}

/* Strings and bytes */

lean_object *lean_string_to_utf8(lean_object *s) {
  size_t sz = lean_string_size(s) - 1;
  lean_object *r = lean_alloc_sarray(1, sz, sz);
  memcpy(lean_sarray_cptr(r), lean_string_cstr(s), sz);
  lean_dec(s);
  return r;
}

lean_object *lean_string_from_utf8_unchecked(lean_object *a) {
  lean_object *r = garort_mk_string_valid((char const *)lean_sarray_cptr(a), lean_sarray_size(a));
  lean_dec(a);
  return r;
}

uint8_t lean_string_validate_utf8(lean_object *a) {
  size_t pos = 0, count = 0;
  return (uint8_t)validate(lean_sarray_cptr(a), lean_sarray_size(a), &pos, &count);
}

/* Byte arrays */

/* ByteArray.mk : Array UInt8 → ByteArray. NOTE: Garo never calls it; `garo runtime-check`
   does, to write malformed UTF-8 that no valid string's bytes contain. */
lean_obj_res lean_byte_array_mk(lean_obj_arg a) {
  size_t sz = lean_array_size(a);
  lean_object *r = lean_alloc_sarray(1, sz, sz);
  uint8_t *dst = lean_sarray_cptr(r);
  for (size_t i = 0; i < sz; i++) dst[i] = (uint8_t)lean_unbox(lean_array_get_core(a, i));
  lean_dec(a);
  return r;
}

bool lean_sarray_eq_cold(b_lean_obj_arg a1, b_lean_obj_arg a2) {
  return memcmp(lean_sarray_cptr(a1), lean_sarray_cptr(a2), lean_sarray_elem_size(a1) * lean_sarray_size(a1)) == 0;
}

bool lean_byte_array_lt(b_lean_obj_arg a1, b_lean_obj_arg a2) {
  return bytes_cmp(lean_sarray_cptr(a1), lean_sarray_size(a1), lean_sarray_cptr(a2), lean_sarray_size(a2)) < 0;
}

uint8_t lean_byte_array_compare(b_lean_obj_arg a1, b_lean_obj_arg a2) {
  return (uint8_t)(1 + bytes_cmp(lean_sarray_cptr(a1), lean_sarray_size(a1), lean_sarray_cptr(a2), lean_sarray_size(a2)));
}

lean_object *garort_sarray_ensure_capacity(lean_object *a, size_t min_size, int exact) {
  size_t cap = lean_sarray_capacity(a);
  if (lean_is_exclusive(a) && min_size <= cap) return a;
  size_t new_cap = min_size > cap ? (exact ? min_size : 2 * min_size + 1) : cap;
  unsigned esz = lean_sarray_elem_size(a);
  size_t sz = lean_sarray_size(a);
  lean_object *r = lean_alloc_sarray(esz, sz, new_cap);
  memcpy(lean_sarray_cptr(r), lean_sarray_cptr(a), esz * sz);
  lean_dec(a);
  return r;
}

/* copySlice src srcOff dest destOff len exact: src[srcOff, srcOff+len) over dest from destOff,
   both clamped to what exists. Consumes dest. */
lean_object *lean_byte_array_copy_slice(lean_object *src, lean_object *o_src_off, lean_object *dest, lean_object *o_dest_off, lean_object *o_len, uint8_t exact) {
  size_t ssz = lean_sarray_size(src), dsz = lean_sarray_size(dest);
  size_t src_off = garort_nat_to_size_t(o_src_off);
  if (src_off > ssz) return dest;
  size_t len = garort_nat_to_size_t(o_len);
  if (len > ssz - src_off) len = ssz - src_off;
  size_t dest_off = garort_nat_to_size_t(o_dest_off);
  if (dest_off > dsz) dest_off = dsz;
  size_t new_dsz = dest_off + len > dsz ? dest_off + len : dsz;
  lean_object *r = garort_sarray_ensure_capacity(dest, new_dsz, exact);
  lean_to_sarray(r)->m_size = new_dsz;
  memmove(lean_sarray_cptr(r) + dest_off, lean_sarray_cptr(src) + src_off, len);
  return r;
}
